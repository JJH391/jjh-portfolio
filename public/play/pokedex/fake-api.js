// 서버 없는 체험판: Spring Boot 서버가 하던 일을 브라우저 안에서 그대로 흉내 낸다.
// app.js는 원래처럼 fetch('/api/...')를 부르고, 여기서 그 요청을 가로채 같은 모양의 JSON으로 답한다.
// - DB(MySQL) 대신: data.js의 데이터 + localStorage(댓글 · 좋아요 · 질문 기록)
// - AI(Ollama) 대신: 도감 데이터로 문장을 만들고, 의미(벡터) 검색 대신 낱말(2글자 조각) 검색을 씀
(() => {
  'use strict';
  // 일부 환경(file:// 등)에서 crypto.randomUUID가 없을 때 대신 만들어 줌 (app.js가 익명 투표 id로 씀)
  if (window.crypto && !crypto.randomUUID) crypto.randomUUID = () => '10000000-1000-4000-8000-100000000000'.replace(/[018]/g, c => (c ^ (crypto.getRandomValues(new Uint8Array(1))[0] & (15 >> (c / 4)))).toString(16));

  /* ───────── 데이터 준비 (서버의 PokemonLoader · KnowledgeLoader 역할) ───────── */
  const REGIONS = ['관동', '성도', '호연', '신오', '하나', '칼로스', '알로라', '가라르', '팔데아'];
  const POKEMON = window.DEX_POKEMON.map(d => {
    const s = d.stats;
    return {
      number: d.number, name: d.name, genus: d.genus, generation: d.generation,
      region: (d.number >= 899 && d.number <= 905 ? '히스이' : REGIONS[d.generation - 1]) + '지방',
      type1: d.types[0], type2: d.types[1] ?? null, heightM: d.heightM, weightKg: d.weightKg,
      abilities: d.abilities.join(', '), hp: s.hp, attack: s.attack, defense: s.defense,
      specialAttack: s.specialAttack, specialDefense: s.specialDefense, speed: s.speed,
      total: s.hp + s.attack + s.defense + s.specialAttack + s.specialDefense + s.speed,
      category: d.legendary ? '전설' : d.mythical ? '환상' : d.baby ? '베이비' : '일반',
      evolvesFrom: d.evolvesFrom ?? null, description: d.descriptions.join('\n'),
    };
  });
  const BY_NUM = new Map(POKEMON.map(p => [p.number, p]));
  const K = window.DEX_KNOW;
  // INSERT IGNORE처럼 기본 키가 겹치면 처음 것만 남김
  const uniq = (list, key) => { const seen = new Set(); return list.filter(x => { const k = key(x); if (seen.has(k)) return false; seen.add(k); return true; }); };
  const ABILITY = new Map(); K.abilities.forEach(a => { if (!ABILITY.has(a.name)) ABILITY.set(a.name, a.effect); });
  const POKEMON_ABILITIES = uniq(K.pokemonAbilities, a => a.number + '|' + a.ability);
  const FORMS = K.forms.map((f, i) => ({ ...f, id: i + 1 }));
  const EVOLUTIONS = uniq(K.evolutions, e => e.fromNumber + '|' + e.toNumber);
  const PROFILE = new Map(K.profiles.map(p => [p.number, p]));
  const TYPE_CHART = K.typeChart;
  const MOVES = uniq(K.moves, m => m.name);
  const POKEMON_MOVES = uniq(K.pokemonMoves.map(([number, move, method, level]) => ({ number, move, method, level })), m => m.number + '|' + m.move + '|' + m.method);
  const PARADOX = new Map(K.paradoxes.map(p => [p.number, p.era]));
  const PARADOX_ORIGINALS = K.paradoxOriginals;
  const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

  /* ───────── 응답 도우미 ───────── */
  class ApiError extends Error { constructor(status, message) { super(message); this.status = status; } }
  const bad = m => new ApiError(400, m), notFound = m => new ApiError(404, m);
  const now = () => { const d = new Date(), z = n => String(n).padStart(2, '0'); return `${d.getFullYear()}-${z(d.getMonth() + 1)}-${z(d.getDate())}T${z(d.getHours())}:${z(d.getMinutes())}:${z(d.getSeconds())}`; };
  const page = (items, pg, size, total) => ({ items, page: pg, size, totalElements: total, totalPages: Math.ceil(total / size) });
  const int = (v, name, min, max, msg) => {
    if (v == null || v === '') return null;
    const n = Number(v);
    if (!Number.isInteger(n)) throw bad(`${name} 값이 올바르지 않습니다.`);
    if (n < min || n > max) throw bad(msg);
    return n;
  };

  /* ───────── 저장소 (MySQL 대신 localStorage) ───────── */
  const STORE_KEY = 'pokedexStatic_v1';
  let memory = null; // localStorage를 못 쓰면 메모리에만
  function load() {
    if (memory) return memory;
    try { memory = JSON.parse(localStorage.getItem(STORE_KEY)) || null; } catch { memory = null; }
    return (memory ??= { seq: 1, comments: [], votes: {}, questions: [] });
  }
  function save() { try { localStorage.setItem(STORE_KEY, JSON.stringify(memory)); } catch { /* 저장 불가면 메모리만 */ } }

  /* ───────── 포켓몬 목록 · 상세 (PokemonMapper) ───────── */
  const SORTS = { number: 'number', weight: 'weightKg', height: 'heightM', hp: 'hp', attack: 'attack', defense: 'defense', specialAttack: 'specialAttack', specialDefense: 'specialDefense', speed: 'speed', total: 'total' };
  function readPokemonQuery(q) {
    const keyword = q.get('keyword') || null;
    if (keyword && keyword.length > 20) throw bad('검색어는 20자 이내로 입력해 주세요.');
    const sort = q.get('sort') || 'number', order = q.get('order') || 'asc', paradox = q.get('paradox') || null;
    if (!SORTS[sort]) throw bad('지원하지 않는 정렬 기준입니다.');
    if (!['asc', 'desc'].includes(order)) throw bad('order는 asc 또는 desc입니다.');
    if (paradox && !['전체', '고대', '미래'].includes(paradox)) throw bad('paradox는 전체·고대·미래입니다.');
    return {
      keyword, type: q.get('type') || null, type2: q.get('type2') || null,
      generation: int(q.get('generation'), 'generation', 1, 9, '세대는 1~9입니다.'),
      region: q.get('region') || null, category: q.get('category') || null, sort, order, paradox,
      page: int(q.get('page'), 'page', 1, 2000, 'page는 1 이상입니다.') ?? 1,
      size: int(q.get('size'), 'size', 1, 50, 'size는 1~50입니다.') ?? 24,
    };
  }
  function searchPokemon(q) {
    const kw = q.keyword ? q.keyword.trim() : '';
    const hasType = (p, t) => p.type1 === t || p.type2 === t;
    const list = POKEMON.filter(p => (!kw || p.name.includes(kw)) && (!q.type || hasType(p, q.type)) && (!q.type2 || hasType(p, q.type2))
      && (q.generation == null || p.generation === q.generation) && (!q.region || p.region === q.region)
      && (!q.category || p.category === q.category)
      && (!q.paradox || (PARADOX.has(p.number) && (q.paradox === '전체' || PARADOX.get(p.number) === q.paradox))));
    const key = SORTS[q.sort], dir = q.order === 'desc' ? -1 : 1;
    list.sort((a, b) => (a[key] - b[key]) * dir || a.number - b.number);
    return page(list.slice((q.page - 1) * q.size, q.page * q.size), q.page, q.size, list.length);
  }
  function findPokemon(n) { const p = BY_NUM.get(Number(n)); if (!p) throw notFound('포켓몬을 찾을 수 없습니다.'); return p; }

  /* ───────── 버전 · 폼 · 패러독스 (FormService · KnowledgeMapper) ───────── */
  function searchForms(q) {
    const kind = q.get('kind') || null, type = q.get('type') || null, keyword = (q.get('keyword') || '').trim();
    if (kind && !['메가진화', '원시회귀', '거다이맥스', '리전폼', '테라스탈', '폼'].includes(kind)) throw bad('지원하지 않는 버전입니다.');
    if (keyword.length > 20) throw bad('검색어는 20자 이내로 입력해 주세요.');
    const pg = int(q.get('page'), 'page', 1, 2000, 'page는 1 이상입니다.') ?? 1, size = int(q.get('size'), 'size', 1, 50, 'size는 1~50입니다.') ?? 24;
    const list = FORMS.filter(f => (!kind || f.kind === kind) && (!type || f.types.includes(type))
      && (!keyword || BY_NUM.get(f.number).name.includes(keyword) || f.name.includes(keyword)))
      .sort((a, b) => a.number - b.number || a.id - b.id)
      .map(f => ({ number: f.number, speciesName: BY_NUM.get(f.number).name, name: f.name, kind: f.kind, types: f.types, total: f.total }));
    return page(list.slice((pg - 1) * size, pg * size), pg, size, list.length);
  }
  const formsOf = n => FORMS.filter(f => f.number === n).sort((a, b) => a.id - b.id)
    .map(({ number, name, kind, types, typeDiffers, total, stats, heightM, weightKg, abilities }) => ({ number, name, kind, types, typeDiffers, total, stats, heightM, weightKg, abilities }));
  function relativesOf(n) {
    const out = [];
    if (PARADOX.has(n)) out.push({ number: n, name: BY_NUM.get(n).name, relation: PARADOX.get(n) + ' 패러독스' });
    PARADOX_ORIGINALS.filter(o => o.paradoxNumber === n).forEach(o => out.push({ number: o.originalNumber, name: BY_NUM.get(o.originalNumber).name, relation: '닮은 원래 포켓몬' }));
    PARADOX_ORIGINALS.filter(o => o.originalNumber === n).forEach(o => out.push({ number: o.paradoxNumber, name: BY_NUM.get(o.paradoxNumber).name, relation: PARADOX.get(o.paradoxNumber) + ' 패러독스' }));
    return out;
  }

  /* ───────── 댓글 · 좋아요 (CommentService) ───────── */
  function commentView(c, voter) {
    const votes = load().votes[c.id] || {};
    const types = Object.values(votes);
    return { id: c.id, pokemonNumber: c.pokemonNumber, content: c.content, createdAt: c.createdAt,
      likes: types.filter(t => t === 'LIKE').length, dislikes: types.filter(t => t === 'DISLIKE').length, myVote: (voter && votes[voter]) || null };
  }
  function checkContent(body) {
    const content = body && typeof body.content === 'string' ? body.content : '';
    if (!content.trim()) throw bad('댓글을 입력해 주세요.');
    if (content.length > 100) throw bad('댓글은 100자 이내로 입력해 주세요.');
    return content.trim();
  }
  function findComment(id) { const c = load().comments.find(x => x.id === Number(id)); if (!c) throw notFound('댓글을 찾을 수 없습니다.'); return c; }
  function checkVoter(v) { if (!v || !/^[A-Za-z0-9-]{8,36}$/.test(v)) throw bad('X-Voter-Id 헤더를 확인해 주세요.'); }

  /* ───────── 질문에 답하기 (AnswerService · KnowledgeService · QuestionCondition) ───────── */
  const NO_AGE = '포켓몬은 공식 설정에 나이가 없어서 알려드릴 수 없어요. 몸무게, 키, 능력치는 알려드릴 수 있어요.';
  const NOT_FOUND = '도감에서 관련된 포켓몬을 찾지 못했어요. 이름, 도감번호, 조건(예: 8세대 중 가장 무거운 포켓몬)이나 특징으로 다시 물어봐 주세요.';
  const NO_AI = '※ 서버 없는 체험판이라 AI 대신 도감 정보로 답해요.';
  const AGE = /나이(?!킹)|몇살|최연장|(?:가장|제일)(?:늙|어린)/;
  const DEX_NUMBER = /(?:도감번호|no\.?|#)(\d{1,4})|(?<!\d)(\d{1,4})번(?!째)/i;
  const src = (p, method, score = null) => ({ number: p.number, name: p.name, method, score });
  const typesOf = p => (p.type2 ? `${p.type1}, ${p.type2}` : p.type1);

  function findByNames(compact) {
    const hits = POKEMON.filter(p => compact.includes(p.name))
      .sort((a, b) => b.name.length - a.name.length || compact.indexOf(a.name) - compact.indexOf(b.name));
    const result = []; let rest = compact;
    for (const p of hits) if (result.length < 3 && rest.includes(p.name)) { result.push(p); rest = rest.split(p.name).join(' '); }
    return result;
  }

  // 순위 · 조건 질문 → 검색 조건 (QuestionCondition.parse)
  const TYPES = ['노말', '불꽃', '물', '전기', '풀', '얼음', '격투', '독', '땅', '비행', '에스퍼', '벌레', '바위', '고스트', '드래곤', '악', '강철', '페어리'];
  const METRICS = [
    ['weight', '몸무게', /몸무게|무게|무거|무겁|가벼|가볍/], ['height', '키', /신장|크기|키(?:가|는|순|큰|작|제일|가장)|(?:제일|가장)(?:큰|작은|커|크)/],
    ['speed', '스피드', /스피드|속도|빠른|빠르|빨라|느린|느리|느려/], ['hp', 'HP', /hp|체력/],
    ['specialAttack', '특수공격', /특수공격|특공/], ['specialDefense', '특수방어', /특수방어|특방/],
    ['attack', '공격', /공격/], ['defense', '방어', /방어|단단/], ['total', '종족값 합계', /종족값|강한|강력|약한|(?:제일|가장)(?:강(?!철)|센|쎈|약)/],
  ];
  const RANKING = /가장|제일|최고|최저|순위|랭킹|top|상위|[은린운큰]순|\d마리/;
  const LOW = /가벼|가볍|작은|작아|느린|느리|느려|낮|적은|적게|약한|(?:제일|가장)(?:작|약)/;
  function parseCondition(question) {
    const text = question.replace(/\s/g, '').toLowerCase();
    const g = text.match(/([1-9])세대/), generation = g ? Number(g[1]) : null;
    const region = text.includes('하나지방') ? '하나지방' : (['관동', '성도', '호연', '신오', '칼로스', '알로라', '가라르', '팔데아', '히스이'].find(r => text.includes(r)) || null);
    const anotherType = `(?:(?:이랑|랑|와|과|,)?(?:${TYPES.join('|')}))?`;
    const types = TYPES.filter(t => new RegExp(t + anotherType + '(?:타입|속성|계열|포켓몬|중)').test(text));
    const category = ['전설', '환상', '베이비'].find(c => text.includes(c)) || null;
    const metric = RANKING.test(text) ? METRICS.find(m => m[2].test(text)) || null : null;
    if (generation == null && !region && !types.length && !category && !metric) return null;
    let count = metric && !/(?:순위|랭킹|순으로|top|목록)/.test(text) ? 1 : 10;
    const c = text.match(/(\d{1,3})(?:마리|개|위)|(?:top|상위)(\d{1,3})/);
    if (c) count = Math.min(10, Math.max(1, Number(c[1] ?? c[2])));
    const query = { keyword: null, type: types[0] || null, type2: types[1] || null, generation,
      region: region && !region.endsWith('지방') ? region + '지방' : region, category,
      sort: metric ? metric[0] : 'number', order: metric && !LOW.test(text) ? 'desc' : 'asc', page: 1, size: count, paradox: null };
    return { query, ranking: !!metric, label: metric ? metric[1] : '' };
  }
  function describeCondition(c) {
    const q = c.query, parts = [];
    if (q.generation != null) parts.push(q.generation + '세대');
    if (q.region) parts.push(q.region);
    if (q.type) parts.push(q.type + ' 타입');
    if (q.type2) parts.push(q.type2 + ' 타입');
    if (q.category) parts.push(q.category + ' 포켓몬');
    if (!parts.length) parts.push('전체');
    if (c.ranking) parts.push(c.label + (q.order === 'asc' ? ' 낮은 순' : ' 높은 순'));
    return parts.join(' · ');
  }
  function valueOf(c, p) {
    const s = c.query.sort, v = s === 'weight' ? p.weightKg + 'kg' : s === 'height' ? p.heightM + 'm' : s === 'number' ? '' : String(p[s]);
    return v ? `${c.label} ${v}` : '';
  }
  function answerByCondition(c) {
    const found = searchPokemon(c.query).items, header = `[${describeCondition(c)}] `;
    if (!found.length) return { answer: header + '조건에 맞는 포켓몬이 없어요.', sources: [] };
    const sources = found.map(p => src(p, '조건'));
    if (c.ranking && found.length === 1) return { answer: `${header}1위: ${found[0].name} (${valueOf(c, found[0])})\n\n${write(found)}`, sources };
    return { answer: header + found.length + '마리' + found.map((p, i) => `\n${i + 1}. ${p.name}${c.ranking ? ` (${valueOf(c, p)})` : ''}`).join(''), sources };
  }

  // AI 문장 대신 도감 정보 요약 (+ 두 마리 이상이면 물어본 능력치 비교)
  function write(found, question = '') {
    const lines = found.map(p => {
      const last = p.description.split('\n').pop();
      return `■ ${p.name} (No.${p.number}, ${p.genus}) — ${typesOf(p)} 타입, ${p.region}\n`
        + `  키 ${p.heightM}m · 몸무게 ${p.weightKg}kg · 특성 ${p.abilities}\n`
        + `  HP ${p.hp} / 공격 ${p.attack} / 방어 ${p.defense} / 특공 ${p.specialAttack} / 특방 ${p.specialDefense} / 스피드 ${p.speed} (합계 ${p.total})\n`
        + `  도감: ${last}`;
    });
    const compact = question.replace(/\s/g, '').toLowerCase();
    const metric = found.length >= 2 ? METRICS.find(m => m[2].test(compact)) : null;
    let head = '';
    if (metric) {
      const key = SORTS[metric[0]], low = LOW.test(compact);
      const sorted = [...found].sort((a, b) => (low ? a[key] - b[key] : b[key] - a[key]));
      const unit = metric[0] === 'weight' ? 'kg' : metric[0] === 'height' ? 'm' : '';
      head = `${metric[1]} 비교: ${sorted.map(p => `${p.name} ${p[key]}${unit}`).join(' > ')}\n`
        + (sorted[0][key] === sorted[1][key] ? '두 포켓몬이 같아요.\n\n' : `→ ${sorted[0].name}이(가) ${low ? '더 낮아요' : '더 높아요'}.\n\n`);
      if (low) head = head.replace(' > ', ' < ');
    }
    return `${head}${lines.join('\n\n')}\n\n${NO_AI}`;
  }

  // 도감 지식 (KnowledgeService)
  const TOPICS = [
    ['MOVE', /기술|배우|배울|배워|스킬/], ['FORM', /메가|거다이|리전|폼|모습|버전|원시|테라|패러독스|타입(?:을|이)?(?:변|바)/],
    ['MATCHUP', /약점|상성|약해|약한타입|반감|무효|잘통하|효과(?:가)?(?:좋|굉장|뛰어)/], ['EVOLUTION', /진화/], ['ABILITY', /특성/],
    ['PROFILE', /알그룹|교배|성비|암컷|수컷|성별|포획|부화|친밀도/],
  ];
  const TYPE_ABILITIES = ['변색', '변환자재', '리베로', '의태', '멀티타입', 'AR시스템', '기분파'];
  const TYPE_MOVES = ['텍스처', '텍스처2', '보호색', '미러타입', '변신'];
  const findMoveIn = text => MOVES.filter(m => m.name.length >= 2 && text.includes(m.name.replace(/ /g, ''))).sort((a, b) => b.name.length - a.name.length)[0] || null;
  const findAbilityIn = text => [...ABILITY.keys()].filter(n => text.includes(n)).sort((a, b) => b.length - a.length)[0] || null;
  const abilitiesOf = n => POKEMON_ABILITIES.filter(a => a.number === n && ABILITY.has(a.ability))
    .sort((a, b) => Number(a.hidden) - Number(b.hidden) || cmp(a.ability, b.ability)).map(a => ({ name: a.ability, effect: ABILITY.get(a.ability) }));
  const holdersOfAbility = name => POKEMON_ABILITIES.filter(a => a.ability === name).map(a => BY_NUM.get(a.number)).sort((a, b) => a.number - b.number).map(p => ({ number: p.number, name: p.name, detail: '' }));
  const formHolders = pred => FORMS.filter(pred).sort((a, b) => a.number - b.number || a.id - b.id).map(f => ({ number: f.number, name: BY_NUM.get(f.number).name, detail: `${f.name}|${f.types}` }));
  function learners(move) {
    const by = new Map();
    POKEMON_MOVES.filter(m => m.move === move).forEach(m => { if (!by.has(m.number)) by.set(m.number, []); by.get(m.number).push(m.method); });
    return [...by.keys()].sort((a, b) => a - b).map(n => ({ number: n, name: BY_NUM.get(n).name, detail: by.get(n).sort(cmp).join('·') }));
  }
  const movesOf = n => POKEMON_MOVES.filter(m => m.number === n).sort((a, b) => cmp(a.method, b.method) || a.level - b.level || cmp(a.move, b.move));
  const label = detail => { const [a, b] = detail.split('|'); return `${a}(${b})`; };
  const group = holders => { const m = new Map(); holders.forEach(h => { if (!m.has(h.name)) m.set(h.name, []); m.get(h.name).push(h); }); return m; };
  const names = holders => { const s = holders.slice(0, 60).map(h => h.name).join(', '); return holders.length > 60 ? `${s} 외 ${holders.length - 60}마리` : s; };
  const sources = holders => uniq(holders, h => h.number).slice(0, 10).map(h => ({ number: h.number, name: h.name, method: '도감', score: null }));
  const describeMove = m => `${m.name}: ${m.type} 타입, ${m.damageClass} 기술, 위력 ${m.power ?? '-'}, 명중 ${m.accuracy ?? '-'}, PP ${m.pp ?? '-'}`;
  const relativeText = p => relativesOf(p.number).map(r => `- ${r.relation}: ${r.name}`).join('\n');
  const abilityText = p => abilitiesOf(p.number).map(a => `- ${a.name}${p.abilities.includes(a.name + ' (숨겨진') ? ' (숨겨진 특성)' : ''}: ${a.effect}`).join('\n');
  function evolutionText(p) {
    let root = p.number;
    for (let e = EVOLUTIONS.find(x => x.toNumber === root); e; e = EVOLUTIONS.find(x => x.toNumber === root)) root = e.fromNumber;
    const lines = [];
    (function add(from) {
      EVOLUTIONS.filter(e => e.fromNumber === from).sort((a, b) => a.toNumber - b.toNumber).forEach(e => {
        lines.push(`- ${BY_NUM.get(e.fromNumber).name} → ${BY_NUM.get(e.toNumber).name} : ${e.method}`); add(e.toNumber);
      });
    })(root);
    return lines.length ? lines.join('\n') : `${p.name}은(는) 진화하지 않아요.`;
  }
  function formText(p) {
    const forms = formsOf(p.number);
    let text = `[${p.name}의 모습] 기본 타입: ${typesOf(p)}`;
    const changing = abilitiesOf(p.number).filter(a => TYPE_ABILITIES.includes(a.name)).map(a => `- 특성 ${a.name}: ${a.effect}`);
    if (changing.length) text += '\n타입이 바뀌는 특성이 있어요.\n' + changing.join('\n');
    const rel = relativeText(p); if (rel) text += '\n' + rel;
    if (!forms.length) return text + '\n메가진화·거다이맥스 같은 다른 모습은 도감에 없어요.';
    return text + '\n' + forms.map(f => `- ${f.name} [${f.kind}] 타입: ${f.types}, 종족값 합계 ${f.total}`).join('\n');
  }
  function matchupText(p) {
    const taken = new Map();
    TYPE_CHART.forEach(m => { if (m.defense === p.type1 || m.defense === p.type2) taken.set(m.attack, (taken.get(m.attack) ?? 1) * m.factor); });
    let text = `[${p.name}의 타입 상성] ${p.type1}${p.type2 ? ', ' + p.type2 : ''}`;
    [[4, '4배 약점'], [2, '2배 약점'], [0.5, '절반만 받음'], [0.25, '1/4만 받음'], [0, '효과 없음(받지 않음)']].forEach(([f, l]) => {
      const t = [...taken].filter(([, v]) => v === f).map(([k]) => k).join(', ');
      if (t) text += `\n- ${l}: ${t}`;
    });
    const strong = [...new Set(TYPE_CHART.filter(m => m.factor === 2 && (m.attack === p.type1 || m.attack === p.type2)).map(m => m.defense))].join(', ');
    if (strong) text += '\n- 자기 타입 기술이 효과가 좋은 상대: ' + strong;
    return text + '\n(특성에 의한 변화는 반영하지 않았어요.)';
  }
  function moveText(p, move) {
    const learned = movesOf(p.number);
    if (move) {
      const how = learned.filter(m => m.move === move.name).map(m => (m.method === '레벨업' ? '레벨 ' + m.level : m.method)).join(', ');
      return (how ? `${p.name}은(는) ${move.name} 기술을 배울 수 있어요. (${how})` : `${p.name}은(는) ${move.name} 기술을 배우지 못해요.`) + '\n' + describeMove(move);
    }
    const byLevel = learned.filter(m => m.method === '레벨업').map(m => `- Lv.${m.level} ${m.move}`).join('\n');
    const machines = learned.filter(m => m.method === '기술머신').map(m => m.move).join(', ');
    return `[${p.name}의 기술] 가장 최신 게임 기준\n${byLevel}${machines ? '\n기술머신: ' + machines : ''}`;
  }
  function profileText(p) {
    const f = PROFILE.get(p.number);
    return `[${p.name}의 육성 정보]\n- 알그룹: ${f.eggGroups}\n- 성비: ${f.gender}\n- 포획률: ${f.captureRate} (최대 255, 높을수록 잡기 쉬움)\n- 부화 주기: ${f.hatchCycles}\n- 기본 친밀도: ${f.happiness}`;
  }
  function knowledgeAbout(found, question) {
    let rest = question; found.forEach(p => { rest = rest.split(p.name).join(' '); });
    const move = findMoveIn(rest), topic = (TOPICS.find(t => t[1].test(rest)) || [])[0];
    if (!topic) return null;
    const answer = found.map(p => ({
      MOVE: () => moveText(p, move), FORM: () => formText(p), MATCHUP: () => matchupText(p),
      EVOLUTION: () => `[${p.name}의 진화]\n${evolutionText(p)}`, ABILITY: () => `[${p.name}의 특성]\n${abilityText(p)}`, PROFILE: () => profileText(p),
    })[topic]()).join('\n\n');
    return { answer, sources: found.map(p => src(p, '도감')) };
  }
  function formList(kind, region) {
    const found = formHolders(f => f.kind === kind).filter(h => !region || h.detail.includes(region)), g = group(found);
    const lines = [...g].map(([n, hs]) => `- ${n}: ${hs.map(h => label(h.detail)).join(', ')}`).join('\n');
    return { answer: `[${region ? region + ' ' : ''}${kind}] 포켓몬 ${g.size}종\n${lines}`, sources: sources(found) };
  }
  function knowledgeSearch(text) {
    if (text.includes('타입') && /(?:변경|바꾸|바꿀|바꿔|바뀌|바뀔|변화|변하|변할)/.test(text)) return typeChange();
    if (text.includes('메가진화') || text.includes('메가폼')) return formList('메가진화', '');
    if (text.includes('거다이')) return formList('거다이맥스', '');
    if (text.includes('패러독스')) {
      const era = text.includes('고대') || text.includes('과거') ? '고대' : text.includes('미래') ? '미래' : null;
      const found = POKEMON.filter(p => PARADOX.has(p.number) && (!era || PARADOX.get(p.number) === era)).map(p => ({ number: p.number, name: p.name, relation: PARADOX.get(p.number) + ' 패러독스' }));
      return { answer: `패러독스 포켓몬 ${found.length}마리 (고대는 스칼렛, 미래는 바이올렛의 모습)\n` + found.map(r => `- ${r.name} (${r.relation})`).join('\n'),
        sources: found.slice(0, 10).map(r => ({ number: r.number, name: r.name, method: '도감', score: null })) };
    }
    if (text.includes('원시회귀') || /원시(?:버전|폼|모습|의모습)/.test(text)) return formList('원시회귀', '');
    if (text.includes('테라스탈') || text.includes('테라타입')) {
      const s = formList('테라스탈', '');
      return { answer: '테라스탈은 9세대 팔데아지방의 현상으로, 모든 포켓몬이 사용할 수 있으며 타입이 자신의 테라타입 하나로 바뀌어요.\n특별한 모습이 따로 있는 경우:\n\n' + s.answer, sources: s.sources };
    }
    const region = text.match(/(알로라|가라르|히스이|팔데아)?(?:지방)?(?:의)?(?:리전)?(?:폼|모습)|리전폼/);
    if (region && (region[1] || text.includes('리전폼'))) return formList('리전폼', region[1] || '');
    if (text.includes('특성')) {
      const a = findAbilityIn(text);
      if (a) { const hs = holdersOfAbility(a); return { answer: `[특성 ${a}] ${ABILITY.get(a)} (${hs.length}마리)\n${names(hs)}`, sources: sources(hs) }; }
    }
    if (text.includes('기술') && /(?:가장|제일|순위)/.test(text) && /(?:많|적)/.test(text)) {
      const most = !text.includes('적'), count = new Map();
      uniq(POKEMON_MOVES, m => m.number + '|' + m.move).forEach(m => count.set(m.number, (count.get(m.number) || 0) + 1));
      const top = [...count].sort((a, b) => (most ? b[1] - a[1] : a[1] - b[1]) || a[0] - b[0]).slice(0, 10).map(([n, c]) => ({ number: n, name: BY_NUM.get(n).name, detail: String(c) }));
      return { answer: `배울 수 있는 기술이 ${most ? '많은' : '적은'} 포켓몬 TOP ${top.length} (가장 최신 게임 기준)` + top.map((h, i) => `\n${i + 1}. ${h.name} (${h.detail}개)`).join(''), sources: sources(top) };
    }
    if (/(?:배우|배울|배워|기술)/.test(text)) {
      const m = findMoveIn(text);
      if (m) { const hs = learners(m.name); return { answer: `[기술] ${describeMove(m)}\n배울 수 있는 포켓몬 (${hs.length}마리)\n${names(hs)}`, sources: sources(hs) }; }
    }
    if (text.includes('진화')) {
      const stone = text.match(/([가-힣]+의돌)/);
      const keyword = stone ? stone[1] : text.includes('교환') ? '통신교환' : text.includes('친밀') ? '친밀도' : null;
      if (keyword) {
        const found = EVOLUTIONS.filter(e => e.method.includes(keyword)).sort((a, b) => a.fromNumber - b.fromNumber || a.toNumber - b.toNumber)
          .map(e => ({ number: e.fromNumber, name: BY_NUM.get(e.fromNumber).name, detail: `${BY_NUM.get(e.toNumber).name}|${e.method}` }));
        if (!found.length) return { answer: `'${keyword}' 조건의 진화를 찾지 못했어요.`, sources: [] };
        return { answer: `'${keyword}' 조건으로 진화하는 경우 ${found.length}가지\n` + found.map(h => { const [to, how] = h.detail.split('|'); return `- ${h.name} → ${to} (${how})`; }).join('\n'), sources: sources(found) };
      }
    }
    return null;
  }
  function typeChange() {
    const shown = [];
    let text = '타입이 달라질 수 있는 포켓몬이에요.\n\n① 모습(폼)에 따라 타입이 다름';
    group(formHolders(f => f.kind === '폼' && f.typeDiffers)).forEach((forms, name) => {
      shown.push(forms[0]);
      text += `\n- ${name}: ${forms.length > 6 ? `타입별 모습 ${forms.length}가지` : forms.map(f => label(f.detail)).join(', ')}`;
    });
    text += '\n\n② 특성으로 타입이 바뀜';
    TYPE_ABILITIES.forEach(n => {
      if (!ABILITY.has(n)) return;
      const hs = holdersOfAbility(n);
      if (n === '변색') shown.unshift(...hs);
      text += `\n- ${n} (${names(hs)}): ${ABILITY.get(n)}`;
    });
    text += '\n\n③ 타입을 바꾸는 기술';
    TYPE_MOVES.forEach(n => { const ls = learners(n); if (ls.length) text += `\n- ${n}: ${names(ls)}`; });
    return { answer: text, sources: sources(shown) };
  }

  // 의미(벡터) 검색 대신: 질문의 낱말(조사를 뗀 줄기)이 도감 설명 한 문장에 얼마나 함께 나오는지로 비슷한 포켓몬을 찾음
  const STOP = new Set(['포켓몬', '뭐야', '뭐지', '뭔가요', '무엇', '무엇인가요', '알려줘', '알려', '주세요', '누구', '누구야', '어떤', '있어', '있나요', '찾아줘', '이름']);
  const ENDING = /(?:으로|에서|에게|이랑|하는|하고|이야|인가요|은|는|을|를|이|가|에|의|로|와|과|도|만|랑|한|된)$/;
  let DOCS = null;
  function keywordSearch(question) {
    DOCS ??= POKEMON.map(p => ({ p, all: (p.name + ' ' + p.genus + ' ' + p.type1 + ' ' + (p.type2 || '') + ' ' + p.description).replace(/\s/g, ''),
      parts: p.description.split('\n').map(d => d.replace(/\s/g, '')) }));
    const words = [...new Set(question.replace(/[.,!?~'"]/g, ' ').split(/\s+/).filter(w => w && !STOP.has(w))
      .map(w => (w.length > 1 ? w.replace(ENDING, '') : w)).filter(w => w && !STOP.has(w)))];
    const terms = words.map(w => ({ w, df: DOCS.filter(d => d.all.includes(w)).length })).filter(t => t.df > 0);
    if (!terms.length) return [];
    terms.forEach(t => { t.idf = Math.log(1 + POKEMON.length / t.df); });
    const total = words.reduce((s, w) => s + (terms.find(t => t.w === w)?.idf ?? Math.log(1 + POKEMON.length)), 0);
    const hit = text => terms.reduce((s, t) => s + (text.includes(t.w) ? t.idf : 0), 0) / total;
    return DOCS.map(d => { // 가장 잘 맞는 한 문장 + 전체 + 여러 문장에 걸쳐 반복되는 정도
      const ps = d.parts.map(hit).sort((x, y) => y - x);
      return { p: d.p, score: 0.6 * (ps[0] || 0) + 0.25 * hit(d.all) + 0.15 * ((ps[1] || 0) + (ps[2] || 0)) / 2 };
    })
      .filter(x => x.score >= 0.4).sort((a, b) => b.score - a.score || a.p.number - b.p.number).slice(0, 3);
  }

  function answer(question) {
    const compact = question.replace(/\s/g, '');
    if (AGE.test(compact)) return { answer: NO_AGE, sources: [] };
    const named = findByNames(compact);
    if (named.length) return knowledgeAbout(named, compact) || { answer: write(named, question), sources: named.map(p => src(p, '이름')) };
    const dn = compact.match(DEX_NUMBER);
    const numbered = dn ? BY_NUM.get(Number(dn[1] ?? dn[2])) : null;
    if (numbered) return knowledgeAbout([numbered], compact) || { answer: write([numbered], question), sources: [src(numbered, '번호')] };
    const known = knowledgeSearch(compact);
    if (known) return known;
    const cond = parseCondition(question);
    if (cond) return answerByCondition(cond);
    const similar = keywordSearch(question);
    if (!similar.length) return { answer: NOT_FOUND, sources: [] };
    return { answer: write(similar.map(x => x.p)), sources: similar.map(x => src(x.p, '낱말', x.score)) };
  }

  const SUGGESTIONS = ['타입을 변경할 수 있는 포켓몬', '리자몽 약점 알려줘', '이브이는 어떻게 진화해?', '8세대 중 가장 무거운 포켓몬 알려줘',
    '전설의 포켓몬 중 빠른 순위 5마리', '켈리몬 특성 알려줘', '로토무 폼 알려줘', '피카츄랑 라이츄 중 누가 더 빨라?',
    '전기를 볼에 모으는 포켓몬이 뭐야?', '메가진화할 수 있는 포켓몬'];
  const normalize = t => t.replace(/[\s\p{P}\p{S}]/gu, '');
  function popular() {
    const qs = load().questions, by = new Map();
    qs.forEach(q => { const k = normalize(q.content), e = by.get(k) || { content: q.content, askCount: 0, last: 0 }; e.askCount++; e.last = Math.max(e.last, q.id); if (q.content > e.content) e.content = q.content; by.set(k, e); });
    const list = [...by.values()].sort((a, b) => b.askCount - a.askCount || b.last - a.last).slice(0, 10).map(({ content, askCount }) => ({ content, askCount }));
    const seen = new Set(list.map(p => normalize(p.content)));
    for (const s of SUGGESTIONS) { if (list.length >= 10) break; if (!seen.has(normalize(s))) { seen.add(normalize(s)); list.push({ content: s, askCount: 0 }); } }
    return list;
  }

  /* ───────── 주소 → 처리 (Controller 역할) ───────── */
  function route(method, path, q, body, voter) {
    const db = load();
    let m;
    if (method === 'GET' && path === '/api/pokemon') return [200, searchPokemon(readPokemonQuery(q))];
    if ((m = path.match(/^\/api\/pokemon\/(\d+)$/)) && method === 'GET') return [200, findPokemon(m[1])];
    if (method === 'GET' && path === '/api/forms') return [200, searchForms(q)];
    if ((m = path.match(/^\/api\/pokemon\/(\d+)\/forms$/)) && method === 'GET') return [200, formsOf(findPokemon(m[1]).number)];
    if ((m = path.match(/^\/api\/pokemon\/(\d+)\/paradox$/)) && method === 'GET') return [200, relativesOf(findPokemon(m[1]).number)];
    if ((m = path.match(/^\/api\/pokemon\/(\d+)\/comments$/))) {
      const n = findPokemon(m[1]).number;
      if (method === 'GET') return [200, db.comments.filter(c => c.pokemonNumber === n).sort((a, b) => a.id - b.id).map(c => commentView(c, voter))];
      if (method === 'POST') { const c = { id: db.seq++, pokemonNumber: n, content: checkContent(body), createdAt: now() }; db.comments.push(c); save(); return [201, commentView(c, null)]; }
    }
    if ((m = path.match(/^\/api\/comments\/(\d+)\/vote$/))) {
      checkVoter(voter); const c = findComment(m[1]);
      if (method === 'PUT') {
        if (!body || !['LIKE', 'DISLIKE'].includes(body.type)) throw bad(body && body.type ? 'type은 LIKE 또는 DISLIKE입니다.' : 'type을 보내 주세요.');
        (db.votes[c.id] ||= {})[voter] = body.type; save(); return [200, commentView(c, voter)];
      }
      if (method === 'DELETE') { if (db.votes[c.id]) delete db.votes[c.id][voter]; save(); return [200, commentView(c, voter)]; }
    }
    if ((m = path.match(/^\/api\/comments\/(\d+)$/))) {
      const c = findComment(m[1]);
      if (method === 'PUT') { c.content = checkContent(body); save(); return [200, commentView(c, null)]; }
      if (method === 'DELETE') { db.comments = db.comments.filter(x => x !== c); delete db.votes[c.id]; save(); return [204, null]; }
    }
    if (path === '/api/questions/popular' && method === 'GET') return [200, popular()];
    if (path === '/api/questions') {
      if (method === 'GET') return [200, [...db.questions].sort((a, b) => b.id - a.id).slice(0, 20)];
      if (method === 'POST') {
        const content = body && typeof body.content === 'string' ? body.content.trim() : '';
        if (!content) throw bad('질문을 입력해 주세요.');
        if (content.length > 200) throw bad('질문은 200자 이내로 입력해 주세요.');
        const a = answer(content), saved = { id: db.seq++, content, answer: a.answer, createdAt: now(), sources: a.sources };
        db.questions.push(saved); save(); return [201, saved];
      }
    }
    if ((m = path.match(/^\/api\/questions\/(\d+)$/))) {
      const qn = db.questions.find(x => x.id === Number(m[1]));
      if (!qn) throw notFound('질문을 찾을 수 없습니다.');
      if (method === 'GET') return [200, qn];
      if (method === 'DELETE') { db.questions = db.questions.filter(x => x !== qn); save(); return [204, null]; }
    }
    throw notFound('없는 주소입니다.');
  }

  const realFetch = window.fetch ? window.fetch.bind(window) : null;
  window.fetch = async (input, options = {}) => {
    const url = typeof input === 'string' ? input : input.url;
    if (!url.startsWith('/api/')) return realFetch(input, options);
    const u = new URL(url, 'http://local'), method = (options.method || 'GET').toUpperCase();
    const headers = new Headers(options.headers || {});
    let body = null;
    try { body = options.body ? JSON.parse(options.body) : null; } catch { body = null; }
    await new Promise(r => setTimeout(r, 40)); // 진짜 요청처럼 아주 잠깐 기다림
    try {
      const [status, data] = route(method, u.pathname, u.searchParams, body, headers.get('X-Voter-Id'));
      return new Response(status === 204 ? null : JSON.stringify(data), { status, headers: { 'Content-Type': 'application/json' } });
    } catch (e) {
      const status = e instanceof ApiError ? e.status : 500;
      if (!(e instanceof ApiError)) console.error(e);
      return new Response(JSON.stringify({ message: e.message || '처리 중 오류가 났습니다.' }), { status, headers: { 'Content-Type': 'application/json' } });
    }
  };
  window.__dexAnswer = answer; // 확인용
})();
