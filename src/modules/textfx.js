// 텍스트 애니메이션 + 처음 온 사람을 위한 허브
// - Word Rotator(3D 플립): 히어로 "직접 만들어 본 것"이 돌아가며 바뀜
// - Marker Highlight / Underline Draw / Blur Reveal / Gradient Sweep / Wave 는 CSS(.hl .ul .sec-desc h2 em .footer-logo)
// - 할 수 있는 것(SKILL TREE) 아코디언, 히어로 1~4 키 바로가기
import gsap from 'gsap';
import { REDUCE } from '../lib/util.js';
import { sound } from './sound.js';

/* ---------- Word Rotator: 단어가 위로 뒤집히며 다음 단어로 ---------- */
function initRotators() {
  document.querySelectorAll('.rot[data-words]').forEach(el => {
    const words = el.dataset.words.split('|');
    if (REDUCE || words.length < 2) return;
    let i = 0, visible = true;
    new IntersectionObserver(([en]) => { visible = en.isIntersecting; }).observe(el);
    setInterval(() => {
      if (!visible || document.hidden) return;
      i = (i + 1) % words.length;
      gsap.timeline()
        .to(el, { rotateX: 90, autoAlpha: 0, y: -6, duration: .22, ease: 'power2.in' })
        .call(() => { el.textContent = words[i]; })
        .fromTo(el, { rotateX: -90, autoAlpha: 0, y: 6 }, { rotateX: 0, autoAlpha: 1, y: 0, duration: .34, ease: 'back.out(2)' });
    }, 2200);
  });
}

/* ---------- SKILL TREE: 한 번에 하나만 펼침 ---------- */
function initSkills() {
  const items = [...document.querySelectorAll('.sk')];
  const set = (li, on) => { li.classList.toggle('open', on); li.querySelector('.sk-head').setAttribute('aria-expanded', on); };
  items.forEach(li => li.querySelector('.sk-head').addEventListener('click', () => {
    const on = !li.classList.contains('open');
    items.forEach(x => set(x, x === li && on));
    sound.play(on ? 'open' : 'click');
  }));
}

/* ---------- 히어로에서 1~4 키로 바로 가기 ---------- */
function initQuestKeys() {
  const opts = [...document.querySelectorAll('.q-opt')];
  addEventListener('keydown', e => {
    if (e.metaKey || e.ctrlKey || e.altKey || scrollY > innerHeight * .6) return;
    const typing = /INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName) || document.activeElement.isContentEditable;
    const overlay = !document.getElementById('termOv').hidden || document.querySelector('.cs-ov:not([hidden])') || !document.getElementById('lb').hidden || document.querySelector('.mmenu.open') || document.documentElement.classList.contains('booting');
    const n = +e.key;
    if (typing || overlay || !(n >= 1 && n <= opts.length)) return;
    e.preventDefault();
    opts[n - 1].classList.add('hit'); setTimeout(() => opts[n - 1].classList.remove('hit'), 400);
    opts[n - 1].click();
  });
}

export function initTextFx() {
  initRotators();
  initSkills();
  initQuestKeys();
}
