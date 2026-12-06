const $ = selector => document.querySelector(selector);
const statusBox = $('#status');
const TYPE_COLORS = {
  노말: '#8f8f6e', 불꽃: '#e8672c', 물: '#3f7fe0', 전기: '#d9a300', 풀: '#4ea64a', 얼음: '#45aeb5',
  격투: '#bd3a31', 독: '#93409b', 땅: '#b8903c', 비행: '#7b79d1', 에스퍼: '#e0487a', 벌레: '#8a9a1f',
  바위: '#9c8a3a', 고스트: '#66538f', 드래곤: '#5b3ce0', 악: '#5f4b40', 강철: '#7d8ea3', 페어리: '#d870a0'
};
const STATS = { hp: 'HP', attack: '공격', defense: '방어', specialAttack: '특수공격', specialDefense: '특수방어', speed: '스피드' };

// ───────── 공통 ─────────
// 모든 API 호출이 지나가는 곳. 요청과 상태 코드를 오른쪽 아래 기록에 남김.
async function request(url, options = {}) {
  const response = await fetch(url, options);
  logApi(options.method || 'GET', url, response.status);
  const text = await response.text();
  let data;
  try { data = text ? JSON.parse(text) : null; }
  catch { throw new Error(`서버 응답을 읽을 수 없습니다. HTTP ${response.status}`); }
  if (!response.ok) throw new Error(data?.message || `HTTP ${response.status}`);
  return data;
}
function jsonOptions(method, content) {
  return { method, headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ content }) };
}
function logApi(method, url, status) {
  const row = element('li', `${method} ${decodeURIComponent(url)} → ${status}`, status >= 400 ? 'error' : '');
  const log = $('#api-log ol');
  log.prepend(row);
  while (log.children.length > 20) log.lastChild.remove();
}
// 사용자와 AI의 글은 textContent로만 넣어 HTML로 실행되지 않게 함.
function element(tag, text = '', className = '') {
  const node = document.createElement(tag);
  node.textContent = text;
  node.className = className;
  return node;
}
function button(text, onClick, className = '') {
  const node = element('button', text, className);
  node.type = 'button';
  node.addEventListener('click', onClick);
  return node;
}
function say(message, loading = false) {
  statusBox.textContent = message;
  statusBox.classList.toggle('loading', loading);
}
const dexNumber = number => `No.${String(number).padStart(4, '0')}`;
const dateTime = value => value.replace('T', ' ').slice(0, 16);

// ───────── 탭 ─────────
document.querySelector('nav').addEventListener('click', event => {
  const tab = event.target.dataset.tab;
  if (!tab) return;
  for (const node of document.querySelectorAll('nav button')) node.classList.toggle('active', node === event.target);
  $('#tab-dex').hidden = tab !== 'dex';
  $('#tab-ask').hidden = tab !== 'ask';
  say('');
  if (tab === 'ask') loadQuestions().catch(error => say(error.message));
});

// ───────── 도감 목록: GET /api/pokemon ─────────
const filterForm = $('#filter-form');
for (let g = 1; g <= 9; g++) filterForm.elements.generation.append(new Option(`${g}세대`, g));
for (const type of Object.keys(TYPE_COLORS)) filterForm.elements.type.append(new Option(type, type));
let page = 1;
let latestSearch = 0;

// 버전을 고르면 GET /api/forms, 아니면 GET /api/pokemon
async function loadPokemon() {
  const params = new URLSearchParams({ page, size: 24 });
  const form = new FormData(filterForm);
  const version = filterForm.elements.version.value;
  const isForm = version !== '' && !version.startsWith('paradox:');
  // 버전 목록에서 쓰지 않는 조건은 비활성화
  for (const key of ['generation', 'category', 'sort']) filterForm.elements[key].disabled = isForm;
  const [sort, order] = filterForm.elements.sort.value.split(':');
  for (const key of ['keyword', 'type', ...(isForm ? [] : ['generation', 'category'])]) {
    if (form.get(key)) params.set(key, form.get(key));
  }
  if (isForm) params.set('kind', version);
  else {
    params.set('sort', sort);
    params.set('order', order);
    if (version) params.set('paradox', version.split(':')[1]);
  }
  const ticket = ++latestSearch;
  const data = await request(`/api/${isForm ? 'forms' : 'pokemon'}?${params}`);
  if (ticket !== latestSearch) return; // 늦게 도착한 이전 검색 결과는 버림
  $('#cards').replaceChildren(...data.items.map(item => isForm ? formCard(item) : pokemonCard(item, sort)));
  $('#version-note').textContent = version === '테라스탈'
    ? '테라스탈은 모든 포켓몬이 할 수 있어요. 아래는 테라스탈 전용 모습이 있는 포켓몬이에요.' : '';
  $('#total').textContent = data.totalElements ? `${data.totalElements}${isForm ? '가지 모습' : '마리'}` : '조건에 맞는 포켓몬이 없어요.';
  $('#page').textContent = `${data.totalPages ? data.page : 0} / ${data.totalPages}`;
  $('#prev').disabled = data.page <= 1;
  $('#next').disabled = data.page >= data.totalPages;
}
function formCard(f) {
  const types = f.types.split(', ');
  const card = button('', () => openDetail(f.number));
  card.style.setProperty('--type', TYPE_COLORS[types[0]]);
  // "알로라의 모습"처럼 이름만으로 알 수 없으면 포켓몬 이름을 함께 표시
  const title = f.name.includes(f.speciesName) ? f.name : f.speciesName;
  card.append(element('span', `${dexNumber(f.number)} · ${f.kind}`, 'no'), element('span', title, 'name'),
    cardChips(types),
    element('span', `${title === f.name ? '' : `${f.name} · `}합계 ${f.total}`, 'meta'));
  const row = element('li');
  row.append(card);
  return row;
}
function typeChips(types) {
  return types.map(type => {
    const chip = element('span', type, 'type');
    chip.style.setProperty('--chip', TYPE_COLORS[type]);
    return chip;
  });
}
function cardChips(types) {
  const box = element('span', '', 'chips');
  box.append(...typeChips(types));
  return box;
}
function pokemonCard(p, sort) {
  const values = { weight: `${p.weightKg}kg`, height: `${p.heightM}m`, speed: `스피드 ${p.speed}`,
    attack: `공격 ${p.attack}`, total: `합계 ${p.total}` };
  const card = button('', () => openDetail(p.number));
  card.style.setProperty('--type', TYPE_COLORS[p.type1]);
  card.append(element('span', dexNumber(p.number), 'no'), element('span', p.name, 'name'),
    cardChips([p.type1, p.type2].filter(Boolean)));
  if (values[sort]) card.append(element('span', values[sort], 'meta'));
  const row = element('li');
  row.append(card);
  return row;
}
const search = () => loadPokemon().catch(error => say(error.message));
filterForm.addEventListener('submit', event => { event.preventDefault(); page = 1; say(''); search(); });
filterForm.addEventListener('change', () => { page = 1; search(); });
$('#prev').addEventListener('click', () => { page--; search(); });
$('#next').addEventListener('click', () => { page++; search(); });

// ───────── 상세 + 댓글 ─────────
const detail = $('#detail');
const commentInput = $('#comment');
let current; // 지금 보고 있는 포켓몬 번호

async function openDetail(number) {
  try {
    const p = await request(`/api/pokemon/${number}`);
    current = p.number;
    renderDetail(p);
    commentInput.value = '';
    $('#comment-status').textContent = '';
    $('#comments').replaceChildren();
    $('#forms-section').hidden = true;
    $('#paradox-section').hidden = true;
    if (!detail.open) detail.showModal();
    detail.scrollTop = 0;
    await Promise.all([loadComments(), loadForms(p.number)]);
  } catch (error) { say(error.message); }
}
function renderDetail(p) {
  const hero = $('#hero');
  detail.style.setProperty('--type', TYPE_COLORS[p.type1]);
  const chips = typeChips([p.type1, p.type2].filter(Boolean));
  if (p.category !== '일반') chips.push(element('span', `★ ${p.category}의 포켓몬`, 'badge'));
  hero.replaceChildren(element('p', dexNumber(p.number)), element('h2', p.name), element('p', p.genus), ...chips);
  const info = [['지방', `${p.region} (${p.generation}세대)`], ['키', `${p.heightM} m`], ['몸무게', `${p.weightKg} kg`],
    ['진화 전', p.evolvesFrom ?? '없음'], ['종족값 합계', p.total], ['나이', '공식 설정 없음'], ['특성', p.abilities]];
  $('#info').replaceChildren(...info.map(([key, value]) => {
    const tile = element('div', '', key === '특성' ? 'wide' : '');
    tile.append(element('dt', key), element('dd', value));
    return tile;
  }));
  $('#stats').replaceChildren(...Object.entries(STATS).map(([key, label]) => {
    const row = element('div', '', 'stat');
    const track = element('div', '', 'track');
    const bar = element('div', '', 'bar');
    bar.style.width = `${p[key] / 255 * 100}%`;
    bar.style.setProperty('--color', p[key] >= 100 ? '#35a165' : p[key] >= 60 ? '#e3a008' : '#dd5252');
    track.append(bar);
    row.append(element('span', label), element('span', p[key]), track);
    return row;
  }));
  $('#description').replaceChildren(...p.description.split('\n').map(text => element('li', text)));
}

// GET /api/pokemon/{number}/forms, /paradox
async function loadForms(number) {
  const [forms, relatives] = await Promise.all([
    request(`/api/pokemon/${number}/forms`), request(`/api/pokemon/${number}/paradox`)]);
  if (number !== current) return;
  $('#forms-section').hidden = !forms.length;
  $('#forms-title').textContent = `다른 모습 ${forms.length}가지`;
  $('#forms').replaceChildren(...forms.map(f => {
    const row = element('li');
    const head = element('div', '', 'form-head');
    head.append(element('b', f.name), element('span', f.kind, 'kind'), ...typeChips(f.types.split(', ')));
    row.append(head,
      element('p', `키 ${f.heightM} m · 몸무게 ${f.weightKg} kg · 특성 ${f.abilities}`),
      element('p', `${f.stats} (합계 ${f.total})`));
    return row;
  }));
  $('#paradox-section').hidden = !relatives.length;
  $('#paradox').replaceChildren(...relatives.map(r => r.number === number
    ? element('span', `이 포켓몬은 ${r.relation}`, 'badge')
    : button(`${r.relation}: ${r.name}`, () => openDetail(r.number))));
}

// 로그인이 없어 브라우저마다 임의 번호를 만들어 투표자를 구분
function voterId() {
  try {
    let id = localStorage.getItem('voterId');
    if (!id) { id = crypto.randomUUID(); localStorage.setItem('voterId', id); }
    return id;
  } catch { return fallbackVoter; }
}
const fallbackVoter = `guest-${Math.random().toString(36).slice(2, 12)}`;
// 눌렀던 것을 다시 누르면 취소(DELETE), 아니면 선택(PUT)
function voteButton(comment, type, icon, count) {
  const chosen = comment.myVote === type;
  const node = button(`${icon} ${count}`, () => {
    const options = chosen
      ? { method: 'DELETE', headers: { 'X-Voter-Id': voterId() } }
      : { method: 'PUT', headers: { 'Content-Type': 'application/json', 'X-Voter-Id': voterId() }, body: JSON.stringify({ type }) };
    changeComment(`/api/comments/${comment.id}/vote`, options, '');
  }, chosen ? 'vote chosen' : 'vote');
  node.setAttribute('aria-label', type === 'LIKE' ? '좋아요' : '싫어요');
  node.setAttribute('aria-pressed', chosen);
  return node;
}

// GET /api/pokemon/{number}/comments
async function loadComments() {
  const number = current;
  const comments = await request(`/api/pokemon/${number}/comments`, { headers: { 'X-Voter-Id': voterId() } });
  if (number !== current) return;
  $('#comment-title').textContent = `익명 댓글 ${comments.length}개`;
  $('#comments').replaceChildren(...comments.map(commentRow));
}
function commentRow(comment) {
  const text = element('span', comment.content, 'text');
  text.append(element('small', `익명 · ${dateTime(comment.createdAt)}`));
  const row = element('li');
  row.append(text,
    voteButton(comment, 'LIKE', '👍', comment.likes),
    voteButton(comment, 'DISLIKE', '👎', comment.dislikes),
    // PUT /api/comments/{id}
    button('수정', () => {
      const content = prompt('수정할 댓글 (1~100자)', comment.content);
      if (content !== null) changeComment(`/api/comments/${comment.id}`, jsonOptions('PUT', content), '댓글을 수정했습니다.');
    }, 'sub'),
    // DELETE /api/comments/{id}
    button('삭제', () => {
      if (confirm('이 댓글을 삭제할까요?')) changeComment(`/api/comments/${comment.id}`, { method: 'DELETE' }, '댓글을 삭제했습니다.');
    }, 'sub'));
  return row;
}
// 댓글을 바꾼 뒤에는 목록을 다시 조회
async function changeComment(url, options, message) {
  const note = $('#comment-status');
  try {
    await request(url, options);
    await loadComments();
    note.textContent = message;
    return true;
  } catch (error) {
    note.textContent = error.message;
    return false;
  }
}
$('#comment-form').addEventListener('submit', async event => {
  event.preventDefault();
  const send = $('#comment-send');
  send.disabled = true;
  // POST /api/pokemon/{number}/comments
  if (await changeComment(`/api/pokemon/${current}/comments`, jsonOptions('POST', commentInput.value), '댓글을 등록했습니다.')) {
    commentInput.value = '';
  }
  send.disabled = false;
});
$('#close').addEventListener('click', () => detail.close());

// ───────── AI 질문: /api/questions ─────────
const askForm = $('#ask-form');
const questionInput = $('#question');
const ask = $('#ask');

// GET /api/questions/popular
async function loadPopular() {
  const popular = await request('/api/questions/popular');
  $('#popular').replaceChildren(...popular.map((item, index) => {
    const node = button('', () => askAgain(item.content));
    node.append(element('b', index + 1), element('span', item.content),
      element('small', item.askCount ? `${item.askCount}회` : '추천'));
    const row = element('li');
    row.append(node);
    return row;
  }));
}
function askAgain(text) {
  if (ask.disabled) return;
  questionInput.value = text;
  askForm.requestSubmit();
}
async function loadQuestions() {
  await loadPopular(); // 질문이 늘거나 지워지면 순위도 바뀜
  const questions = await request('/api/questions');
  $('#questions').replaceChildren(...questions.map(questionRow));
}
function questionRow(question) {
  const sources = element('div', '', 'sources');
  if (question.sources.length) {
    sources.append(element('span', '근거:', 'muted'), ...question.sources.map(s => button(
      `${s.name} · ${s.method} 검색${s.score === null ? '' : ` ${s.score.toFixed(2)}`}`, () => openDetail(s.number))));
  }
  const foot = element('div', '', 'foot');
  foot.append(element('span', dateTime(question.createdAt), 'muted'), button('삭제', async () => {
    if (!confirm('이 질문을 삭제할까요?')) return;
    try {
      await request(`/api/questions/${question.id}`, { method: 'DELETE' });
      await loadQuestions();
      say('삭제했습니다.');
    } catch (error) { say(error.message); }
  }, 'sub'));
  const row = element('li');
  row.append(element('p', `Q. ${question.content}`, 'q'), element('p', question.answer, 'a'), sources, foot);
  return row;
}
// POST /api/questions
askForm.addEventListener('submit', async event => {
  event.preventDefault();
  if (!questionInput.value.trim()) { say('질문을 입력해 주세요.'); return; }
  ask.disabled = true;
  say('도감을 찾아 답변을 만들고 있어요…', true);
  try {
    await request('/api/questions', jsonOptions('POST', questionInput.value));
    questionInput.value = '';
    await loadQuestions();
    say('');
  } catch (error) { say(error.message); }
  finally { ask.disabled = false; }
});
search();
