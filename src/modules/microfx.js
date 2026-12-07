// 마이크로 인터랙션 모음 — 디자인 용어 릴스에서 본 기법들을 포트폴리오에 맞게 적용
//  · 완료 상태(Completed state): 고른 질문의 섹션까지 가면 그 버튼에 CLEAR 표시
//  · 스태거 + 보상 피드백(Stagger · Celebration): 4개를 모두 보면 왼쪽부터 0.12초 간격 글로우 플래시 2번
//  · 넛지(Nudge): 첫 화면에서 가만히 있으면 아직 안 본 버튼이 은은하게 숨 쉬듯 빛남
//  · 색수차 글리치(Chromatic aberration / RGB split): 이름에 마우스를 올리면 빨강·파랑이 잠깐 갈라짐
import { $, REDUCE, toast, store } from '../lib/util.js';
import { burst } from './fx.js';
import { sound } from './sound.js';

const KEY = 'jjh-quests';

export function initMicroFx() {
  const opts = [...document.querySelectorAll('.q-opt')];
  if (!opts.length) return;
  const ids = opts.map(o => o.getAttribute('href').slice(1));
  let done = new Set((store.sget(KEY) || '').split(',').filter(id => ids.includes(id)));

  const paint = () => opts.forEach((o, i) => {
    const on = done.has(ids[i]);
    o.classList.toggle('clear', on);
    o.setAttribute('aria-label', o.querySelector('b').textContent + (on ? ' (확인함)' : ''));
  });
  paint();

  // 스태거 글로우 플래시 — 왼쪽부터 차례로, 2번 반복
  const celebrate = () => {
    opts.forEach((o, i) => {
      o.style.setProperty('--sd', `${i * 0.12}s`);
      o.classList.remove('flash'); void o.offsetWidth; o.classList.add('flash');
      setTimeout(() => o.classList.remove('flash'), 1600);
    });
    toast('★ ALL CLEAR — 4개 다 둘러봤어요! 연락 기다릴게요');
    sound.play('win');
    if (!REDUCE) burst(opts[opts.length - 1], { count: 60, spread: 90 });
  };

  const mark = id => {
    if (done.has(id)) return;
    done.add(id); store.sset(KEY, [...done].join(','));
    paint();
    const o = opts[ids.indexOf(id)];
    o.classList.remove('pop'); void o.offsetWidth; o.classList.add('pop');
    if (done.size === ids.length) setTimeout(celebrate, 450);
    stopNudge();
  };

  // 섹션이 화면에 충분히 보이면 '확인함'
  const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) mark(e.target.id); }), { threshold: 0, rootMargin: '-35% 0px -35% 0px' });
  ids.forEach(id => { const el = $(id); if (el) io.observe(el); });

  // 넛지: 4초 동안 아무 입력이 없으면 아직 안 본 첫 버튼이 숨 쉬듯 빛남
  let nudgeT = 0;
  const stopNudge = () => { clearTimeout(nudgeT); opts.forEach(o => o.classList.remove('nudge')); };
  const armNudge = () => {
    stopNudge();
    if (REDUCE || scrollY > innerHeight * 0.5) return;
    nudgeT = setTimeout(() => { const o = opts.find((_, i) => !done.has(ids[i])); if (o) o.classList.add('nudge'); }, 4000);
  };
  ['pointerdown', 'keydown', 'wheel', 'touchstart'].forEach(ev => addEventListener(ev, armNudge, { passive: true }));
  armNudge();

  // 다시 해 보고 싶을 때: 터미널 등에서 쓸 수 있게
  window.__resetQuests = () => { done = new Set(); store.sset(KEY, ''); paint(); armNudge(); };

  // 색수차 글리치
  const name = document.querySelector('.hero h1 .name');
  if (name && !REDUCE) {
    const glitch = () => { name.classList.remove('rgb'); void name.offsetWidth; name.classList.add('rgb'); };
    name.addEventListener('pointerenter', glitch);
    name.addEventListener('animationend', () => name.classList.remove('rgb'));
    setTimeout(glitch, 2600);
  }
}
