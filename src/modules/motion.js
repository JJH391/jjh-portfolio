// V2 모션: 마키 · 카운트업 · 3D 틸트 · 마그네틱 버튼 · 수상 호버 프리뷰 · 스티키 프로세스 · 패럴렉스 · 화면 전환
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import VanillaTilt from 'vanilla-tilt';
import { $, REDUCE, FINE, isMobile, RAMP } from '../lib/util.js';
import { sound } from './sound.js';

/* ---------- 마키: 끝없이 흐르고, 스크롤 속도만큼 빨라지며 방향도 따라 바뀜 ---------- */
export function initMarquees(lenis) {
  const items = [...document.querySelectorAll('.marquee')].map((m, i) => {
    const track = m.querySelector('.mq-track'), set = track.querySelector('.mq-set');
    // 화면을 두 번 채울 만큼 복제
    const need = Math.ceil((innerWidth * 2) / Math.max(1, set.offsetWidth)) + 1;
    for (let k = 0; k < need; k++) track.appendChild(set.cloneNode(true)).setAttribute('aria-hidden', 'true');
    return { track, w: set.offsetWidth, x: 0, base: [1.1, -.8, .6][i] || 1, dir: 1, visible: true, m };
  });
  const io = new IntersectionObserver(ents => ents.forEach(en => { const it = items.find(x => x.m === en.target); if (it) it.visible = en.isIntersecting; }));
  items.forEach(it => io.observe(it.m));
  let lastY = scrollY;
  return {
    tick(dt) {
      if (REDUCE) return;
      const v = lenis ? lenis.velocity : scrollY - lastY; lastY = scrollY;
      items.forEach(it => {
        if (Math.abs(v) > .5) it.dir = v > 0 ? 1 : -1;
        if (!it.visible) return;
        const speed = it.base * it.dir * (60 + Math.min(600, Math.abs(v) * 14));
        it.x -= speed * dt;
        if (it.x <= -it.w) it.x += it.w; else if (it.x > 0) it.x -= it.w;
        it.track.style.transform = `translate3d(${it.x.toFixed(1)}px,0,0)`;
      });
    },
    resize() { items.forEach(it => { it.w = it.track.querySelector('.mq-set').offsetWidth; }); },
  };
}

/* ---------- 숫자 카운트업 ---------- */
export function initCounters() {
  document.querySelectorAll('[data-count]').forEach(el => {
    const to = +el.dataset.count, pad = +(el.dataset.pad || 0), fmt = n => String(Math.round(n)).padStart(pad, '0');
    if (REDUCE) { el.textContent = fmt(to); return; }
    const o = { n: 0 };
    ScrollTrigger.create({ trigger: el, start: 'top 90%', once: true, onEnter: () => gsap.to(o, { n: to, duration: 1.2, ease: 'steps(12)', onUpdate: () => { el.textContent = fmt(o.n); } }) });
  });
}

/* ---------- 3D 틸트 + 글레어 (vanilla-tilt) ---------- */
export function initTilt() {
  if (!FINE || REDUCE) return;
  const els = document.querySelectorAll('[data-tilt-on], .like, .proj, .dream .win, .fx-t');
  VanillaTilt.init([...els], { max: 7, speed: 500, perspective: 900, scale: 1.015, glare: true, 'max-glare': .18, gyroscope: false });
}

/* ---------- 마그네틱 버튼: 커서 쪽으로 살짝 끌려옴 ---------- */
export function initMagnetic() {
  if (!FINE || REDUCE) return;
  document.querySelectorAll('.btn, .nav-btn, .to-top, .nav-toggle, .contact-row .arr, .tabs button').forEach(el => {
    const xTo = gsap.quickTo(el, 'x', { duration: .5, ease: 'power3.out' }), yTo = gsap.quickTo(el, 'y', { duration: .5, ease: 'power3.out' });
    const pull = el.classList.contains('arr') ? .5 : .32;
    el.addEventListener('pointermove', e => {
      if (e.pointerType === 'touch') return;
      const r = el.getBoundingClientRect();
      xTo((e.clientX - (r.left + r.width / 2)) * pull); yTo((e.clientY - (r.top + r.height / 2)) * pull);
    });
    el.addEventListener('pointerleave', () => { gsap.to(el, { x: 0, y: 0, duration: .7, ease: 'elastic.out(1, .4)' }); });
  });
}

/* ---------- 수상 리스트 호버 프리뷰: 커서 옆에 ASCII 창이 따라다님 ---------- */
const AW_ART = [
  String.raw`   ___________
  '._==_==_=_.'
  .-\:      /-.
 | (|:.     |) |
  '-|:.     |-'
    \::.    /
     '::. .'
       ) (
     _.' '._
    '-------'`,
  String.raw`
    #       #
      #   #
    #########
   ## ##### ##
  #############
  # ######### #
  # #       # #
     ##   ##`,
  String.raw`
   .-----------.
   | >_ hack   |
   |   ideas   |
   |  [ ][ ]   |
   '-----------'
  /_____________\
   ME  +  TEAM`,
];
export function initAwardPeek() {
  if (!FINE || REDUCE) return;
  const peek = $('awPeek'), art = $('awPeekArt'), res = $('awPeekR'), title = $('awPeekT');
  const xTo = gsap.quickTo(peek, 'x', { duration: .45, ease: 'power3.out' }), yTo = gsap.quickTo(peek, 'y', { duration: .45, ease: 'power3.out' });
  let tm;
  document.querySelectorAll('.aw-row').forEach(row => {
    const n = +row.querySelector('.idx').textContent;
    row.addEventListener('pointerenter', e => {
      title.textContent = `AWARD_0${n}.TXT`; res.textContent = row.querySelector('.result').textContent;
      // 글자가 섞였다가 맞춰지며 등장
      const target = AW_ART[n - 1] || AW_ART[0]; let k = 0; clearInterval(tm);
      tm = setInterval(() => { k++; art.textContent = [...target].map(c => c === ' ' || c === '\n' ? c : Math.random() < k / 7 ? c : RAMP[(Math.random() * 12 | 0) + 1]).join(''); if (k >= 7) clearInterval(tm); }, 40);
      gsap.set(peek, { x: e.clientX + 24, y: e.clientY - 90 });
      peek.classList.add('on');
    });
    row.addEventListener('pointermove', e => { const w = peek.offsetWidth; xTo(e.clientX + 24 + w > innerWidth ? e.clientX - w - 24 : e.clientX + 24); yTo(e.clientY - 90); });
    row.addEventListener('pointerleave', () => peek.classList.remove('on'));
  });
}

/* ---------- 스티키 프로세스: 오른쪽 글이 들어올 때마다 왼쪽 화면이 바뀜 ---------- */
const PROC_ART = [
  String.raw`       .---.
      /  |  \
     |  \|/  |
      \  |  /
       |===|
       |===|
        '-'      IDEA`,
  String.raw`     | | | | |
    -+-------+-
    -|  A I  |-
    -|  ###  |-
    -|  ###  |-
    -+-------+-
     | | | | |   + ME`,
  String.raw`      .----.
     / .--. \
    | |  ? | |
     \ '--' /
      '----'\
             \\
              \\  FIND`,
  String.raw`    .--->----.
   /          \
  |  FEEDBACK  |
  |   + FIX    |
   \          /
    '----<---'
                 LOOP`,
];
const PROC_META = [['아이디어 기획', 'ME'], ['만들기', 'WITH AI'], ['수정할 점 찾기', 'ME'], ['피드백', 'ME']];
export function initProcess() {
  const items = [...document.querySelectorAll('.proc-item')], dots = [...document.querySelectorAll('.proc-dots li')];
  const num = $('procNum'), art = $('procArt'), name = $('procName'), title = $('procTitle'), who = $('procWho');
  let cur = -1, tm;
  function show(i) {
    if (i === cur) return; cur = i;
    items.forEach((it, k) => it.classList.toggle('on', k === i));
    dots.forEach((d, k) => d.classList.toggle('on', k <= i));
    num.textContent = '0' + (i + 1); name.textContent = PROC_META[i][0]; title.textContent = `STEP_0${i + 1}.EXE`; who.textContent = PROC_META[i][1];
    if (REDUCE) { art.textContent = PROC_ART[i]; return; }
    gsap.fromTo(num, { yPercent: 40, autoAlpha: 0 }, { yPercent: 0, autoAlpha: 1, duration: .4, ease: 'steps(4)' });
    const target = PROC_ART[i]; let k = 0; clearInterval(tm);
    tm = setInterval(() => { k++; art.textContent = [...target].map(c => c === ' ' || c === '\n' ? c : Math.random() < k / 8 ? c : RAMP[(Math.random() * 12 | 0) + 1]).join(''); if (k >= 8) clearInterval(tm); }, 38);
    sound.play('hover');
  }
  items.forEach((it, i) => ScrollTrigger.create({ trigger: it, start: 'top 60%', end: 'bottom 60%', onToggle: s => { if (s.isActive) show(i); } }));
  show(0);
}

/* ---------- 스크롤 패럴렉스: data-speed (1보다 작으면 느리게) ---------- */
export function initParallax() {
  if (REDUCE) return;
  document.querySelectorAll('[data-speed]').forEach(el => {
    const sp = +el.dataset.speed;
    gsap.fromTo(el, { y: () => (1 - sp) * -innerHeight * .25 }, { y: () => (1 - sp) * innerHeight * .25, ease: 'none', scrollTrigger: { trigger: el, start: 'top bottom', end: 'bottom top', scrub: true, invalidateOnRefresh: true } });
  });
  // 히어로 글은 마우스 반대쪽으로 살짝 (배경 ASCII 장면은 field.js에서 층마다 다르게)
  if (FINE) {
    const copy = document.querySelector('.hero-copy');
    const xTo = gsap.quickTo(copy, 'x', { duration: 1, ease: 'power3.out' });
    addEventListener('pointermove', e => { if (scrollY < innerHeight) xTo((e.clientX / innerWidth - .5) * -14); }, { passive: true });
  }
}

/* ---------- 화면 전환: 메뉴로 이동할 때 픽셀 타일이 덮였다 걷힘 ---------- */
export function createWipe() {
  const wipe = $('wipe'), tilesBox = $('wipeTiles'), label = $('wipeLabel');
  let busy = false;
  function build() {
    const cs = isMobile() ? 6 : 14, rs = isMobile() ? 12 : 8;
    tilesBox.style.gridTemplate = `repeat(${rs}, 1fr) / repeat(${cs}, 1fr)`;
    tilesBox.innerHTML = '<i></i>'.repeat(cs * rs);
    return [...tilesBox.children];
  }
  return function transition(text, jump) {
    if (REDUCE || busy) { jump(); return; }
    busy = true;
    const tiles = build();
    label.textContent = text;
    wipe.classList.add('on');
    sound.play('open');
    gsap.timeline({ onComplete: () => { wipe.classList.remove('on'); busy = false; } })
      .to(tiles, { scale: 1, duration: .32, ease: 'steps(3)', stagger: { each: .006, from: 'random' } })
      .to(label, { opacity: 1, duration: .12, ease: 'steps(2)' }, '-=.1')
      .call(jump)
      .to({}, { duration: .2 })
      .to(label, { opacity: 0, duration: .1, ease: 'steps(2)' })
      .to(tiles, { scale: 0, duration: .32, ease: 'steps(3)', stagger: { each: .006, from: 'random' } });
  };
}
