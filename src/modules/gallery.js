// 프로젝트 스크린샷: 썸네일로 바꿔 보기 + 눌러서 크게 보기(라이트박스)
import { $ } from '../lib/util.js';
import { sound } from './sound.js';

export function initGalleries(lenis) {
  const lb = $('lb'), img = $('lbImg'), cap = $('lbCap');
  let list = [], idx = 0, lastFocus = null;

  function show(i) {
    idx = (i + list.length) % list.length;
    img.src = list[idx].src; img.alt = list[idx].label; cap.textContent = `${list[idx].label}  ·  ${idx + 1} / ${list.length}`;
  }
  function open(items, i) {
    list = items; lastFocus = document.activeElement; show(i);
    lb.hidden = false; document.documentElement.style.overflow = 'hidden'; if (lenis) lenis.stop();
    sound.play('open'); $('lbX').focus({ preventScroll: true });
  }
  function close() {
    if (lb.hidden) return;
    lb.hidden = true; document.documentElement.style.overflow = ''; if (lenis) lenis.start();
    if (lastFocus) lastFocus.focus({ preventScroll: true });
  }

  document.querySelectorAll('[data-gal]').forEach(g => {
    const main = g.querySelector('.gal-main img'), gcap = g.querySelector('.gal-cap');
    const thumbs = [...g.querySelectorAll('.gal-thumbs button')];
    // 썸네일 <img>가 이미 받아 둔 주소를 그대로 써서 다시 받지 않음
    const items = thumbs.map(b => ({ src: b.querySelector('img').currentSrc || b.querySelector('img').src, label: b.getAttribute('aria-label') }));
    let cur = 0;
    thumbs.forEach((b, i) => b.addEventListener('click', () => {
      cur = i; main.src = items[i].src; main.alt = items[i].label; gcap.textContent = items[i].label;
      thumbs.forEach(t => t.classList.toggle('on', t === b)); sound.play('click');
    }));
    g.querySelector('.gal-main').addEventListener('click', () => open(items, cur));
  });

  $('lbX').addEventListener('click', close);
  $('lbPrev').addEventListener('click', () => show(idx - 1));
  $('lbNext').addEventListener('click', () => show(idx + 1));
  lb.addEventListener('click', e => { if (e.target === lb || e.target.tagName === 'FIGURE') close(); });
  addEventListener('keydown', e => {
    if (lb.hidden) return;
    if (e.key === 'Escape') { e.preventDefault(); close(); }
    else if (e.key === 'ArrowLeft') show(idx - 1);
    else if (e.key === 'ArrowRight') show(idx + 1);
  });
}
