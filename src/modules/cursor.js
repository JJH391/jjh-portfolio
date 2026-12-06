// 픽셀 커서: 화살표/손 + 선택 박스 + 라벨 + 클릭 파편
// (클릭 효과는 안쪽 래퍼(.cf)만 줄였다 키워서, 박스가 왼쪽 위로 튀지 않음)
import { FINE, REDUCE } from '../lib/util.js';
import { ARROW, HAND, spriteSVG } from '../lib/sprites.js';
import { sound } from './sound.js';

export function createCursor(pointer, { onPress } = {}) {
  const enabled = FINE && !REDUCE;
  const C = { x: -100, y: -100, fx: 0, fy: 0, fw: 30, fh: 30, target: null, visible: false };
  if (!enabled) return { update() {}, hit() {} };

  const uri = s => `url("data:image/svg+xml;charset=utf-8,${encodeURIComponent(s)}")`;
  const root = document.documentElement;
  root.style.setProperty('--cur-default', `${uri(spriteSVG(ARROW, { k: '#06070f', w: '#f4f5ff' }, 'width="20" height="32"'))} 1 1`);
  root.style.setProperty('--cur-pointer', `${uri(spriteSVG(HAND, { k: '#06070f', w: '#c6f432' }, 'width="28" height="30"'))} 9 1`);
  root.classList.add('has-cursor');

  const frame = document.createElement('div'); frame.className = 'cur-frame'; frame.innerHTML = '<b class="cf"><i></i><i></i><i></i><i></i></b>';
  const label = document.createElement('div'); label.className = 'cur-label';
  document.body.append(frame, label);

  const SNAP = 'a, button, .tag, .like, .rd, .aw-row, .fx-t, .t-mk';
  let lastSnap = null;
  function hit(t) {
    const el = t && t.closest ? t : null;
    const snapEl = el && el.closest(SNAP);
    let labelEl = el && el.closest('[data-cursor]');
    if (labelEl && labelEl.closest('.hs:not(.on)') && labelEl.dataset.cursor === 'SCROLL') labelEl = null;
    C.target = snapEl && !snapEl.closest('.proj, .mmenu, .term-ov') ? snapEl : null;
    if (C.target && C.target !== lastSnap && C.target.matches('a, button')) sound.play('hover');
    lastSnap = C.target;
    frame.classList.toggle('snap', !!C.target);
    if (labelEl) { label.textContent = labelEl.dataset.cursor; label.classList.add('on'); } else label.classList.remove('on');
  }
  // 게임(iframe) 안으로 들어가면 바깥 문서는 마우스 움직임을 못 받는다 → 픽셀 커서를 숨겨서 가장자리에 멈춰 남지 않게
  const hide = () => { C.visible = false; pointer.on = false; frame.classList.remove('on'); label.classList.remove('on'); };
  addEventListener('pointerover', e => { if (e.target.tagName === 'IFRAME') hide(); }, { passive: true });
  addEventListener('blur', hide);
  addEventListener('pointermove', e => {
    if (e.pointerType === 'touch' || e.target.tagName === 'IFRAME') return;
    C.x = e.clientX; C.y = e.clientY; pointer.x = e.clientX; pointer.y = e.clientY; pointer.on = true;
    if (!C.visible) { C.visible = true; frame.classList.add('on'); C.fx = C.x - 15; C.fy = C.y - 15; }
    hit(e.target);
  }, { passive: true });
  root.addEventListener('pointerleave', hide);

  const bits = Array.from({ length: 16 }, () => { const b = document.createElement('div'); b.className = 'cur-bit'; document.body.appendChild(b); return b; });
  let bi = 0; const colors = ['#c6f432', '#7d6bff', '#4c7dff', '#f4f5ff'];
  addEventListener('pointerdown', e => {
    if (e.pointerType === 'touch') return;
    for (let i = 0; i < 8; i++) {
      const b = bits[bi++ % bits.length], a = (Math.PI * 2 * i) / 8;
      const dx = Math.round(Math.cos(a) * 26 / 4) * 4, dy = Math.round(Math.sin(a) * 26 / 4) * 4;
      b.style.background = colors[i % colors.length];
      b.animate([{ transform: `translate3d(${e.clientX - 2}px, ${e.clientY - 2}px, 0)`, opacity: 1 }, { transform: `translate3d(${e.clientX - 2 + dx}px, ${e.clientY - 2 + dy}px, 0)`, opacity: 0 }], { duration: 420, easing: 'steps(4)', fill: 'forwards' });
    }
    frame.firstChild.animate([{ transform: 'scale(1)' }, { transform: 'scale(.8)' }, { transform: 'scale(1)' }], { duration: 260, easing: 'steps(3)' });
    if (onPress) onPress(e.clientX, e.clientY);
  });

  return {
    hit() { if (C.visible) hit(document.elementFromPoint(C.x, C.y)); },
    update() {
      if (!C.visible) return;
      let tx, ty, tw, th;
      if (C.target) { const r = C.target.getBoundingClientRect(); tx = r.left - 6; ty = r.top - 6; tw = r.width + 12; th = r.height + 12; }
      else { tx = C.x - 15; ty = C.y - 15; tw = 30; th = 30; }
      const k = C.target ? .22 : .3;
      C.fx += (tx - C.fx) * k; C.fy += (ty - C.fy) * k; C.fw += (tw - C.fw) * k; C.fh += (th - C.fh) * k;
      frame.style.transform = `translate3d(${C.fx.toFixed(1)}px, ${C.fy.toFixed(1)}px, 0)`;
      frame.style.width = C.fw.toFixed(1) + 'px'; frame.style.height = C.fh.toFixed(1) + 'px';
      label.style.transform = `translate3d(${C.x + 20}px, ${C.y + 22}px, 0)`;
    },
  };
}
