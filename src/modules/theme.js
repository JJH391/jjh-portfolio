// 밤(다크) ↔ 아침(라이트) 테마. 고른 값은 브라우저에 저장되고, 첫 화면 깜빡임을 막으려고 <head>에서 먼저 적용한다.
import { sound } from './sound.js';
import { REDUCE } from '../lib/util.js';

const KEY = 'jjh-theme';
const META = { dark: '#090a18', light: '#f1f4fb' };
const root = document.documentElement;

export const getTheme = () => (root.dataset.theme === 'light' ? 'light' : 'dark');

export function initTheme({ field, wipe }) {
  const btns = [...document.querySelectorAll('[data-theme-toggle]')];
  const meta = document.querySelector('meta[name="theme-color"]');

  function paint() {
    const light = getTheme() === 'light';
    btns.forEach(b => {
      b.setAttribute('aria-pressed', light);
      b.setAttribute('aria-label', light ? '밤 모드(다크)로 바꾸기' : '아침 모드(라이트)로 바꾸기');
      const ic = b.querySelector('.th-ic'), tx = b.querySelector('.th-tx');
      if (ic) ic.textContent = light ? '☾' : '☀';
      if (tx) tx.textContent = tx.dataset.long ? (light ? '밤 모드로 바꾸기' : '아침 모드로 바꾸기') : (light ? 'NIGHT' : 'MORNING');
    });
    if (meta) meta.setAttribute('content', META[getTheme()]);
  }

  function set(name) {
    if (name === 'light') root.dataset.theme = 'light'; else delete root.dataset.theme;
    try { localStorage.setItem(KEY, name); } catch (e) { /* 저장 안 돼도 동작 */ }
    field.setTheme(name); field.redraw();
    paint();
  }

  // 누른 곳에서 원이 퍼지며 바뀜 (View Transitions). 지원하지 않는 브라우저는 픽셀 타일 전환.
  function toggle(e) {
    const next = getTheme() === 'light' ? 'dark' : 'light';
    sound.play('click');
    if (REDUCE) return set(next);
    if (!document.startViewTransition) return wipe(next === 'light' ? '> GOOD MORNING ☀' : '> GOOD NIGHT ☾', () => set(next));
    const r = e && e.currentTarget && e.currentTarget.getBoundingClientRect && e.currentTarget.getBoundingClientRect();
    const x = e && e.clientX ? e.clientX : r ? r.left + r.width / 2 : innerWidth / 2;
    const y = e && e.clientY ? e.clientY : r ? r.top + r.height / 2 : 0;
    const R = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y));
    const vt = document.startViewTransition(() => set(next));
    vt.ready.then(() => {
      document.documentElement.animate(
        { clipPath: [`circle(0px at ${x}px ${y}px)`, `circle(${R}px at ${x}px ${y}px)`] },
        { duration: 650, easing: 'cubic-bezier(.16,1,.3,1)', pseudoElement: '::view-transition-new(root)' },
      );
    }).catch(() => {});
  }

  btns.forEach(b => b.addEventListener('click', toggle));
  field.setTheme(getTheme());
  paint();
  return { toggle, set, get: getTheme };
}
