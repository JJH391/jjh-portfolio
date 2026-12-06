// 부팅 화면 (세션당 한 번, 끝나면 픽셀 타일로 흩어짐)
import { $, clamp, REDUCE, isMobile, store } from '../lib/util.js';
import { sound } from './sound.js';

export function createBoot({ onReveal, lenis }) {
  const loader = $('loader');
  function finish() {
    loader.remove(); document.documentElement.classList.remove('booting');
    if (lenis) lenis.start();
  }
  function run(force) {
    if (!force && (REDUCE || store.sget('jjh-booted'))) { if (loader.isConnected) finish(); onReveal(); return; }
    store.sset('jjh-booted', '1');
    if (!loader.isConnected) document.body.appendChild(loader);
    loader.classList.remove('exit');
    document.documentElement.classList.add('booting'); if (lenis) lenis.stop();
    const tiles = $('ldTiles'), cs = isMobile() ? 6 : 12, rs = isMobile() ? 10 : 7;
    tiles.style.gridTemplate = `repeat(${rs}, 1fr) / repeat(${cs}, 1fr)`; tiles.innerHTML = '<i></i>'.repeat(cs * rs);
    const lines = [...$('bootLines').children]; lines.forEach(l => l.classList.remove('on'));
    let t0 = performance.now(), shown = 0; const DUR = 1500;
    // 아무 키 · 클릭이면 바로 끝으로 (건너뛰기)
    const skip = () => { t0 = performance.now() - DUR; removeEventListener('keydown', skip); loader.removeEventListener('pointerdown', skip); };
    addEventListener('keydown', skip); loader.addEventListener('pointerdown', skip);
    (function step(now) {
      const p = clamp((now - t0) / DUR), e = 1 - Math.pow(1 - p, 2);
      $('bootPct').textContent = String(Math.round(e * 100)).padStart(3, '0'); $('bootBar').style.width = (e * 100) + '%';
      lines.forEach((l, i) => { const on = p > i * .22; if (on && i >= shown) { shown = i + 1; sound.play('type'); } l.classList.toggle('on', on); });
      if (p < 1) return requestAnimationFrame(step);
      removeEventListener('keydown', skip); loader.removeEventListener('pointerdown', skip);
      loader.classList.add('exit');
      const ts = [...tiles.children].sort(() => Math.random() - .5);
      ts.forEach((tl, i) => setTimeout(() => tl.classList.add('off'), 250 + i * (420 / ts.length)));
      setTimeout(onReveal, 380);
      setTimeout(finish, 760);
    })(t0);
  }
  return { run };
}
