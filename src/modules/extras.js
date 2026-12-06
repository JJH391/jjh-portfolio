// 작은 연출 모음: 홀로그램 수상 카드 · 기술 칩 하이라이트 · 떠 있는 이력서 버튼 · 코나미 커맨드
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { $, FINE, REDUCE, toast } from '../lib/util.js';
import { sound } from './sound.js';
import { burst } from './fx.js';

/* ---------- 홀로그램 포일: 마우스 위치에 따라 무지개 반사가 움직임 ---------- */
function initHolo() {
  document.querySelectorAll('.holo').forEach(card => {
    if (!FINE || REDUCE) return;
    card.addEventListener('pointermove', e => {
      const r = card.getBoundingClientRect();
      card.style.setProperty('--mx', ((e.clientX - r.left) / r.width * 100).toFixed(1) + '%');
      card.style.setProperty('--my', ((e.clientY - r.top) / r.height * 100).toFixed(1) + '%');
      card.classList.add('lit');
    });
    card.addEventListener('pointerleave', () => card.classList.remove('lit'));
  });
}

/* ---------- 기술 칩에 올리면 그 기술을 쓴 프로젝트만 밝게 ---------- */
const KEY = t => t.replace(/\(.*?\)/g, '').split(/[·,]/)[0].trim().toLowerCase();
function initStackHighlight() {
  const cards = [...document.querySelectorAll('#hsTrack .proj')];
  const stacks = cards.map(c => [...c.querySelectorAll('.p-stack .tag')].map(t => t.textContent.toLowerCase()));
  const clear = () => cards.forEach(c => c.classList.remove('dim', 'match'));
  cards.forEach(c => c.querySelectorAll('.p-stack .tag').forEach(tag => {
    tag.setAttribute('tabindex', '0');
    const on = () => {
      const k = KEY(tag.textContent);
      cards.forEach((card, i) => { const hit = stacks[i].some(s => s.includes(k)); card.classList.toggle('dim', !hit); card.classList.toggle('match', hit); });
    };
    tag.addEventListener('pointerenter', on); tag.addEventListener('focus', on);
    tag.addEventListener('pointerleave', clear); tag.addEventListener('blur', clear);
  }));
}

/* ---------- 떠 있는 이력서 버튼: 첫 화면과 연락 영역에서는 숨김 ---------- */
function initFab() {
  const fab = $('fab'); if (!fab) return;
  let past = false, atEnd = false, inProj = false;
  const set = () => fab.classList.toggle('on', past && !atEnd && !inProj);
  // 프로젝트 가로 스크롤 중에는 카드의 PLAY · 진행 표시와 겹치므로 숨김
  const hs = document.getElementById('projects'), pin = hs.parentElement.classList.contains('pin-spacer') ? hs.parentElement : hs;
  ScrollTrigger.create({ trigger: pin, start: 'top 90%', end: 'bottom 10%', onToggle: s => { inProj = s.isActive; set(); } });
  // end: 'max' → 시작점을 지난 뒤로는 계속 활성
  ScrollTrigger.create({ trigger: '#brief', start: 'top 80%', end: 'max', onToggle: s => { past = s.isActive; set(); } });
  ScrollTrigger.create({ trigger: '#road', start: 'bottom 70%', end: 'max', onToggle: s => { atEnd = s.isActive; set(); } });
}

/* ---------- 코나미 커맨드 ↑↑↓↓←→←→BA ---------- */
function initKonami() {
  const seq = ['ArrowUp', 'ArrowUp', 'ArrowDown', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'ArrowLeft', 'ArrowRight', 'b', 'a'];
  let i = 0;
  addEventListener('keydown', e => {
    if (/INPUT|TEXTAREA/.test(document.activeElement.tagName)) return;
    const k = e.key.length === 1 ? e.key.toLowerCase() : e.key;
    i = k === seq[i] ? i + 1 : (k === seq[0] ? 1 : 0);
    if (i < seq.length) return;
    i = 0;
    sound.play('win');
    toast('★ SECRET UNLOCKED — 터미널에 sudo hire jjh');
    burst(null, { count: 140, spread: 160, velocity: 45 });
  });
}

export function initExtras() {
  initHolo();
  initStackHighlight();
  initFab();
  initKonami();
}
