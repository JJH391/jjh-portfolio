// AI 포켓몬 도감 케이스 스터디 (CASE_STUDY.MD)
// 내용은 실제 프로젝트(pokedex-portfolio)의 코드 · schema.sql · 공부 노트(docs/물어보기흐름.md)에서 그대로 가져왔다.
// 처음 열 때 한 번만 화면을 만든다.
import gsap from 'gsap';
import { $, REDUCE, toast, copyText } from '../lib/util.js';
import { sound } from './sound.js';

const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

/* ---------- 코드 (원본에서 발췌, 줄임은 … 로 표시) ---------- */
const CODE = {
  app: { file: 'static/app.js', lang: 'js', hl: [7], src: String.raw`askForm.addEventListener('submit', async event => {
  event.preventDefault();
  if (!questionInput.value.trim()) { say('질문을 입력해 주세요.'); return; }
  ask.disabled = true;
  say('도감을 찾아 답변을 만들고 있어요…', true);
  try {
    await request('/api/questions', jsonOptions('POST', questionInput.value));
    questionInput.value = '';
    await loadQuestions();` },
  ctrl: { file: 'controller/QuestionController.java', lang: 'java', hl: [1, 2, 3], src: String.raw`@PostMapping
@ResponseStatus(HttpStatus.CREATED)
public Question create(@Valid @RequestBody QuestionRequest request) {
    return service.create(request.content());
}` },
  svc: { file: 'service/QuestionService.java', lang: 'java', hl: [4, 6], src: String.raw`public Question create(String content) {
    // ① AI 호출을 먼저 끝냄. 수십 초 동안 DB 연결을 붙잡지 않고, 실패하면 저장을 시작하지 않음.
    String question = content.strip();
    GeneratedAnswer generated = answerService.answer(question);
    // ② 질문과 근거를 한 트랜잭션으로 저장 (둘 다 성공하거나 둘 다 취소)
    long id = transaction.execute(status -> {
        Question saved = new Question(question, generated.answer(), generated.sources());
        mapper.insert(saved);
        List<Source> sources = generated.sources();
        for (int i = 0; i < sources.size(); i++) {
            mapper.insertSource(saved.getId(), i, sources.get(i));
        }
        return saved.getId();
    });
    // ③ 작성 시각까지 담긴 저장 결과를 돌려줌
    return findById(id);
}` },
  ans: { file: 'service/AnswerService.java', lang: 'java', hl: [4, 7, 11, 15, 19, 23], src: String.raw`public GeneratedAnswer answer(String question) {
    String compact = question.replaceAll("\\s", "");
    // 데이터에 없는 나이는 AI에게 묻지 않음 (지어내기 방지)
    if (AGE.matcher(compact).find()) return new GeneratedAnswer(NO_AGE, List.of());

    // 1순위: 질문에 적힌 이름
    List<Pokemon> named = findByNames(compact);
    if (!named.isEmpty()) return answerAbout(question, compact, named, "이름");

    // 2순위: 도감번호
    Optional<Pokemon> numbered = findByDexNumber(compact);
    if (numbered.isPresent()) return answerAbout(question, compact, List.of(numbered.get()), "번호");

    // 폼·특성·기술·진화 조건으로 찾는 질문 → 도감 지식 테이블
    Optional<GeneratedAnswer> known = knowledge.search(compact);
    if (known.isPresent()) return known.get();

    // 3순위: 세대·타입·순위 같은 조건 → SQL 검색
    Optional<QuestionCondition> condition = QuestionCondition.parse(question);
    if (condition.isPresent()) return answerByCondition(condition.get());

    // 4순위: 특징 설명 → 의미(벡터) 검색
    List<Source> similar = searchService.search(question);
    if (similar.isEmpty()) return new GeneratedAnswer(NOT_FOUND, List.of());
    …
}` },
  db: { file: 'service/AnswerService.java', lang: 'java', hl: [1, 2], src: String.raw`// 순위 계산은 DB가 하므로 틀리지 않음. 1마리를 묻는 순위 질문만 AI가 소개를 덧붙임.
private GeneratedAnswer answerByCondition(QuestionCondition condition) {
    List<Pokemon> found = pokemonService.search(condition.query()).items();
    String header = "[" + condition.describe() + "] ";
    if (found.isEmpty()) return new GeneratedAnswer(header + "조건에 맞는 포켓몬이 없어요.", List.of());
    …
}` },
  ai: { file: 'service/AiClient.java + AnswerService.isUsable', lang: 'java', hl: [3, 4, 15], src: String.raw`public String ask(String facts, String question) {
    try {
        return chatClient.prompt().system(systemPrompt)
                .user(u -> u.text("도감:\n{facts}\n\n질문:\n{question}")
                        .param("facts", facts).param("question", question))
                .call().content();
    } catch (RuntimeException error) {
        throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, …);
    }
}

// 빈 답, 코드 블록이나 지나치게 긴 답, 도감에 없는 숫자를 걸러냄
static boolean isUsable(String answer, String source) {
    return answer != null && !answer.isBlank() && answer.length() <= MAX_LENGTH
            && !answer.contains("${'`'.repeat(3)}") && numbers(source).containsAll(numbers(answer));
}` },
};

/* ---------- 구조도 노드 ---------- */
const NODES = [
  ['app', '화면', 'app.js', '물어보기 버튼을 누르면 입력한 글을 JSON으로 만들어 서버에 POST /api/questions 로 보냅니다.'],
  ['ctrl', 'Controller', 'QuestionController', '요청을 받아 검사하고 Service에 넘깁니다. @Valid 덕분에 빈 값이나 200자 넘는 질문은 여기서 400으로 막힙니다. 성공하면 새 데이터를 만들었으니 201.'],
  ['svc', 'Service', 'QuestionService', '전체 순서를 관리합니다. AI가 느려서 답을 먼저 만들고, 그다음 질문과 근거를 한 트랜잭션으로 저장합니다(둘 다 성공하거나 둘 다 취소).'],
  ['ans', 'Service', 'AnswerService', '질문을 나이 → 이름 → 도감번호 → 도감 지식 → 조건(SQL) → 의미 검색 순서로 가려서 자료를 찾습니다. 정답이 정해진 질문은 여기서 DB로 끝냅니다.'],
  ['db', 'Mapper · DB', 'MyBatis → MySQL', '포켓몬 1025종, 도감 지식, 질문 · 근거 · 댓글을 저장합니다. 순위와 수치는 SQL이 정하므로 틀리지 않습니다.'],
  ['ai', 'AI', 'AiClient → Ollama', 'Spring AI의 ChatClient가 내 컴퓨터의 Ollama에 "도감 자료 + 질문"을 보냅니다(RAG). 돌아온 답은 isUsable이 검사하고, 도감에 없는 숫자가 있으면 버립니다.'],
];

/* ---------- 요청이 흘러가는 길 (docs/물어보기흐름.md 의 표) ---------- */
const FLOWS = [
  { q: '피카츄는 뭐하는 포켓몬이야?', path: ['app', 'ctrl', 'svc', 'ans', 'db', 'ai', 'svc', 'db'],
    log: ['POST /api/questions', '@Valid 통과', 'answer() 호출', '1순위: 이름 "피카츄" 찾음', 'DB에서 피카츄 정보', '자료 + 질문 → AI가 설명', '트랜잭션으로 저장', 'questions · question_sources'],
    out: ['AI 호출 ○', 'DB 자료를 근거로 AI가 설명만 씁니다.'] },
  { q: '8세대 중 가장 무거운 포켓몬', path: ['app', 'ctrl', 'svc', 'ans', 'db', 'ai', 'svc', 'db'],
    log: ['POST /api/questions', '@Valid 통과', 'answer() 호출', '3순위: 조건 [8세대 · 무게 · 1위]', 'SQL 정렬로 1위 결정', '1위 포켓몬 소개만 AI가', '트랜잭션으로 저장', 'questions · question_sources'],
    out: ['순위는 SQL, 소개는 AI', '숫자는 AI가 정하지 않습니다.'] },
  { q: '리자몽 약점 알려줘', path: ['app', 'ctrl', 'svc', 'ans', 'db', 'svc', 'db'],
    log: ['POST /api/questions', '@Valid 통과', 'answer() 호출', '정답이 정해진 주제(약점)', 'KnowledgeService → DB', '트랜잭션으로 저장', 'questions · question_sources'],
    out: ['AI 호출 ✕', '타입 상성은 DB가 바로 답합니다.'] },
];

/* ---------- ERD ---------- */
const ERD = [
  ['questions', ['id PK', 'content', 'answer', 'created_at']],
  ['1 : N'],
  ['question_sources', ['question_id PK FK', 'source_order PK', 'pokemon_number FK', 'method · score']],
  ['N : 1'],
  ['pokemon', ['number PK', 'name UNIQUE', 'generation · type1 · type2', 'height_m · weight_kg', 'hp … speed · total']],
  ['1 : N'],
  ['comments', ['id PK', 'pokemon_number FK', 'content', 'created_at']],
  ['1 : N'],
  ['comment_votes', ['comment_id PK FK', 'voter PK', 'type']],
];
const KNOW = ['abilities', 'pokemon_abilities', 'pokemon_forms', 'evolutions', 'pokemon_profiles', 'type_chart', 'moves', 'pokemon_moves', 'paradox_pokemon', 'paradox_originals'];

/* ---------- 면접에서 받을 질문 (공부 노트) ---------- */
const QA = [
  ['왜 GET이 아니라 POST인가요?', '질문과 답이 DB에 새로 저장되기 때문입니다. 그래서 성공 코드도 201(Created)입니다.'],
  ['AI가 꺼져 있으면요?', 'AI가 필요한 질문은 503을 돌려주고 저장하지 않습니다. DB로 답하는 질문(약점, 순위 목록 등)은 그대로 동작합니다.'],
  ['왜 저장보다 AI 호출을 먼저 하나요?', 'AI가 느려서, 기다리는 동안 DB 연결을 붙잡지 않으려고요. 실패하면 저장을 아예 시작하지 않습니다.'],
  ['Ollama API를 직접 만들었나요?', '아니요. Spring AI의 ChatClient가 대신 호출합니다. AiClient로 분리해 두어서 테스트에서는 가짜 객체로 바꿔 끼울 수 있습니다.'],
  ['"나이가 가장 많은 포켓몬은?"', '도감 데이터에 나이가 없으므로 AI에게 묻지 않고, 알려 드릴 수 없다고 답합니다. 지어내지 않는 게 원칙입니다.'],
];

function highlight(src, lang) {
  return esc(src).split('\n').map(line => {
    let out = line;
    const ci = lang === 'java' || lang === 'js' ? out.indexOf('//') : -1;
    let tail = '';
    if (ci >= 0 && !/https?:$/.test(out.slice(0, ci))) { tail = `<i class="c-cm">${out.slice(ci)}</i>`; out = out.slice(0, ci); }
    out = out.replace(/(&quot;.*?&quot;|'[^']*')/g, '<i class="c-str">$1</i>')
      .replace(/(@\w+)/g, '<i class="c-an">$1</i>')
      .replace(/\b(public|private|static|return|if|for|try|catch|throw|new|long|int|boolean|String|await|async|const|final)\b/g, '<i class="c-kw">$1</i>');
    return out + tail;
  });
}
function codeBlock(key) {
  const c = CODE[key], lines = highlight(c.src, c.lang);
  return `<figure class="code" data-key="${key}">
    <figcaption><span>${esc(c.file)}</span><button type="button" class="code-copy" data-cursor="COPY">복사</button></figcaption>
    <pre><code>${lines.map((l, i) => `<span class="ln${c.hl.includes(i + 1) ? ' on' : ''}"><b>${i + 1}</b>${l || ' '}</span>`).join('')}</code></pre>
  </figure>`;
}

function build() {
  const el = document.createElement('div');
  el.className = 'cs-ov'; el.id = 'csOv'; el.hidden = true;
  el.innerHTML = `
  <div class="cs win" role="dialog" aria-modal="true" aria-labelledby="csTitle">
    <div class="win-bar"><span class="dots lit"><i></i><i></i><i></i></span><span class="win-title">C:\\JJH\\PROJECTS\\AI_POKEDEX\\CASE_STUDY.MD</span><button type="button" class="term-x" id="csX" aria-label="닫기">[ESC]</button></div>
    <div class="cs-scroll" id="csScroll" data-lenis-prevent>
      <header class="cs-head">
        <p class="p-num">CASE STUDY · PROJECT 04 · 학교 Spring 수업</p>
        <h2 id="csTitle">AI 포켓몬 도감 — <em>정확한 값은 DB가, 설명은 AI가</em></h2>
        <p class="cs-lede">포켓몬 1025종을 검색하고, 도감에게 질문하면 답해 주는 웹 서비스입니다. 수업 완성본을 주제를 바꿔 확장했어요. 이 페이지는 실제 코드와 제 공부 노트에서 그대로 가져왔습니다.</p>
        <ul class="cs-facts">
          <li><b>39</b>Java 파일 · 2,091줄</li><li><b>17</b>REST API</li><li><b>15</b>DB 테이블</li><li><b>11</b>테스트</li>
        </ul>
        <div class="p-stack"><span class="tag small">Java</span><span class="tag small purple">Spring Boot</span><span class="tag small">MyBatis</span><span class="tag small purple">MySQL</span><span class="tag small">Spring AI · Ollama</span></div>
      </header>
      <div class="cs-body">
        <nav class="cs-toc" aria-label="케이스 스터디 목차">
          <a href="#cs-1" data-cs>01 문제</a><a href="#cs-2" data-cs>02 구조와 흐름</a><a href="#cs-3" data-cs>03 핵심 코드</a><a href="#cs-4" data-cs>04 DB 설계</a><a href="#cs-5" data-cs>05 결과 · 설명</a>
        </nav>
        <div class="cs-main">
          <section id="cs-1" class="cs-sec">
            <p class="cs-k">01 · PROBLEM</p>
            <h3>AI는 숫자를 그럴듯하게 지어낼 수 있다</h3>
            <p>“8세대 중 가장 무거운 포켓몬” 같은 순위 · 수치 질문을 AI(언어 모델)에게 그대로 맡기면 틀린 답이 나올 수 있었습니다. 작은 로컬 모델은 묻지 않은 조건을 지어내기도 했어요.</p>
            <p class="cs-rule"><b>원칙</b> 정확해야 하는 값(수치 · 순위)은 DB와 코드가 정하고, AI에게는 <span class="mk">설명만</span> 맡긴다.</p>
          </section>

          <section id="cs-2" class="cs-sec">
            <p class="cs-k">02 · ARCHITECTURE</p>
            <h3>“물어보기”를 누르면 일어나는 일</h3>
            <p>블록을 누르면 설명과 그 부분 코드가 나와요. 질문을 골라 <b>요청 보내기</b>를 누르면 요청이 어디를 지나가는지 보여 줍니다.</p>
            <div class="arch" id="arch">
              ${NODES.map(([id, k, n], i) => `<button type="button" class="an an-${id}" data-node="${id}" data-cursor="OPEN"><small>${esc(k)}</small><b>${esc(n)}</b></button>${i < 3 ? '<i class="ar" aria-hidden="true">→</i>' : ''}`).join('')}
            </div>
            <div class="arch-run">
              <div class="arch-qs" role="group" aria-label="예시 질문">${FLOWS.map((f, i) => `<button type="button" data-flow="${i}"${i === 0 ? ' class="on"' : ''}>${esc(f.q)}</button>`).join('')}</div>
              <button type="button" class="btn sm" id="archGo" data-cursor="RUN">▶ 요청 보내기</button>
            </div>
            <div class="arch-out">
              <ol class="arch-log" id="archLog" aria-live="polite"><li class="dim">질문을 고르고 ▶ 요청 보내기를 눌러 보세요.</li></ol>
              <p class="arch-res" id="archRes"></p>
            </div>
            <div class="arch-detail" id="archDetail"></div>
          </section>

          <section id="cs-3" class="cs-sec">
            <p class="cs-k">03 · CORE CODE</p>
            <h3>질문을 가려서 보내는 메서드 하나</h3>
            <p>AnswerService.answer()가 이 프로젝트의 핵심이에요. 위에서부터 먼저 걸리는 길로 답합니다.</p>
            ${codeBlock('ans')}
            <ul class="cs-explain">
              <li><b>4줄</b> 데이터에 없는 나이는 AI에게 묻지도 않고 바로 “알려 드릴 수 없다”고 답합니다.</li>
              <li><b>7 · 11줄</b> 이름이나 도감번호가 있으면 그 포켓몬의 DB 정보를 근거로 씁니다.</li>
              <li><b>15줄</b> 특성 · 진화 · 상성처럼 정답이 정해진 질문은 도감 지식 테이블로 끝냅니다.</li>
              <li><b>19줄</b> “8세대 중 가장 무거운” 같은 문장은 코드(QuestionCondition)가 SQL 조건으로 바꿉니다.</li>
              <li><b>23줄</b> 마지막으로 특징 설명은 의미(벡터) 검색으로 비슷한 포켓몬을 찾습니다.</li>
            </ul>
            <p>AI의 답도 그냥 믿지 않아요. 도감 자료에 없는 숫자가 들어 있으면 버리고 도감 설명으로 대신합니다.</p>
            ${codeBlock('ai')}
          </section>

          <section id="cs-4" class="cs-sec">
            <p class="cs-k">04 · ERD</p>
            <h3>테이블 15개 중 핵심 5개</h3>
            <p>질문 하나에 근거 포켓몬이 여러 마리, 포켓몬 하나에 댓글이 여러 개, 댓글 하나에 투표가 여러 개예요. 투표는 기본 키가 (댓글, 투표자)라서 한 사람이 댓글마다 하나만 남길 수 있습니다.</p>
            <div class="erd">${ERD.map(x => x.length === 1 ? `<span class="erd-rel">${x[0]}</span>` : `<div class="erd-t"><p>${x[0]}</p><ul>${x[1].map(c => `<li${/PK/.test(c) ? ' class="pk"' : /FK/.test(c) ? ' class="fk"' : ''}>${esc(c)}</li>`).join('')}</ul></div>`).join('')}</div>
            <p class="cs-small">+ 도감 지식 테이블 10개: ${KNOW.join(' · ')}</p>
          </section>

          <section id="cs-5" class="cs-sec">
            <p class="cs-k">05 · RESULT</p>
            <h3>결과, 그리고 이렇게 설명할 수 있어요</h3>
            <p>순위는 SQL이 정하고, 데이터에 없는 질문은 지어내지 않습니다. 지금 이 사이트에서는 서버 없이 브라우저에서 돌아가게 옮긴 체험판을 바로 써 볼 수 있어요.</p>
            <dl class="cs-qa">${QA.map(([q, a]) => `<div><dt>Q. ${esc(q)}</dt><dd>${esc(a)}</dd></div>`).join('')}</dl>
            <div class="cs-acts">
              <a class="btn" href="#play" data-tab="3" data-cursor="PLAY">▶ 도감 직접 써 보기</a>
              <a class="btn ghost" href="https://github.com/JJH391/spring-ai-pokedex" target="_blank" rel="noopener noreferrer" data-cursor="OPEN">GitHub ↗</a>
            </div>
          </section>
        </div>
      </div>
    </div>
  </div>`;
  document.body.appendChild(el);
  return el;
}

export function createCaseStudy({ lenis }) {
  let ov = null, opened = false, lastFocus = null, running = null, flow = 0;

  function showNode(id) {
    const n = NODES.find(x => x[0] === id); if (!n) return;
    ov.querySelectorAll('.an').forEach(b => b.classList.toggle('sel', b.dataset.node === id));
    $('archDetail').innerHTML = `<p class="ad-h"><b>${esc(n[2])}</b> ${esc(n[3])}</p>${codeBlock(id)}`;
  }

  function run() {
    clearTimeout(running);
    const f = FLOWS[flow], log = $('archLog'), res = $('archRes'), nodes = [...ov.querySelectorAll('.an')];
    log.innerHTML = ''; res.textContent = ''; res.className = 'arch-res';
    nodes.forEach(b => b.classList.remove('hot', 'pass'));
    sound.play('open');
    let i = 0;
    const step = () => {
      nodes.forEach(b => b.classList.remove('hot'));
      if (i >= f.path.length) {
        res.innerHTML = `<b>${esc(f.out[0])}</b> ${esc(f.out[1])}`; res.classList.add('on', f.path.includes('ai') ? 'ai' : 'db');
        sound.play('win'); return;
      }
      const b = ov.querySelector(`.an-${f.path[i]}`); b.classList.add('hot', 'pass');
      const li = document.createElement('li'); li.innerHTML = `<span>${String(i + 1).padStart(2, '0')}</span> ${esc(b.querySelector('b').textContent)} — ${esc(f.log[i])}`; log.appendChild(li);
      sound.play('type'); i++;
      running = setTimeout(step, REDUCE ? 0 : 520);
    };
    step();
  }

  function setup() {
    ov = build();
    $('csX').addEventListener('click', close);
    ov.addEventListener('pointerdown', e => { if (e.target === ov) close(); });
    ov.querySelectorAll('.an').forEach(b => b.addEventListener('click', () => { showNode(b.dataset.node); sound.play('click'); }));
    ov.querySelectorAll('[data-flow]').forEach(b => b.addEventListener('click', () => {
      flow = +b.dataset.flow; ov.querySelectorAll('[data-flow]').forEach(x => x.classList.toggle('on', x === b)); run();
    }));
    $('archGo').addEventListener('click', run);
    ov.addEventListener('click', async e => {
      const cp = e.target.closest('.code-copy');
      if (cp) { const ok = await copyText(CODE[cp.closest('.code').dataset.key].src); toast(ok ? 'CODE COPIED ✓' : '복사하지 못했어요'); return; }
      const a = e.target.closest('a[data-cs]');
      if (a) { e.preventDefault(); e.stopPropagation(); const t = ov.querySelector(a.getAttribute('href')); $('csScroll').scrollTo({ top: t.offsetTop - 12, behavior: REDUCE ? 'auto' : 'smooth' }); return; }
      if (e.target.closest('a[href^="#"]')) close(); // 사이트 안 링크(도감 써 보기)는 닫고 이동
    }, true);
    // 목차: 지금 읽는 곳 표시
    const secs = [...ov.querySelectorAll('.cs-sec')], toc = [...ov.querySelectorAll('.cs-toc a')];
    $('csScroll').addEventListener('scroll', () => {
      const y = $('csScroll').scrollTop + 120; let k = 0;
      secs.forEach((s, i) => { if (s.offsetTop <= y) k = i; });
      toc.forEach((a, i) => a.classList.toggle('on', i === k));
    }, { passive: true });
    toc[0].classList.add('on');
    showNode('ans');
    ov.addEventListener('keydown', e => {
      if (e.key !== 'Tab') return;
      const f = [...ov.querySelectorAll('button, a')]; const i = f.indexOf(document.activeElement);
      if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
    });
  }

  function open() {
    if (!ov) setup();
    if (opened) return; opened = true; lastFocus = document.activeElement;
    ov.hidden = false; document.documentElement.style.overflow = 'hidden'; if (lenis) lenis.stop();
    $('csScroll').scrollTop = 0;
    sound.play('open');
    if (!REDUCE) gsap.fromTo(ov.querySelector('.cs'), { y: 30, autoAlpha: 0, scale: .98 }, { y: 0, autoAlpha: 1, scale: 1, duration: .45, ease: 'power3.out' });
    $('csX').focus({ preventScroll: true });
  }
  function close() {
    if (!opened) return; opened = false; clearTimeout(running);
    ov.hidden = true; document.documentElement.style.overflow = ''; if (lenis) lenis.start();
    if (lastFocus && lastFocus.focus) lastFocus.focus({ preventScroll: true });
  }
  addEventListener('keydown', e => { if (e.key === 'Escape' && opened) { e.preventDefault(); close(); } });
  document.querySelectorAll('[data-case]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); open(); }));
  // 공유용 주소: …/#case 로 들어오면 바로 열림
  if (location.hash === '#case') setTimeout(open, 600);
  addEventListener('hashchange', () => { if (location.hash === '#case') open(); });
  return { open, close, get opened() { return opened; } };
}
