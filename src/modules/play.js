// PLAY.EXE — 탭 / 핸드폰 마우스(예시) / 실제 작품 4개(Pixel Isle · 포켓몬 카드 · AI 도감 · 농구 커리어, iframe)
import { $, clamp, REDUCE } from '../lib/util.js';
import { ARROW, spriteSVG } from '../lib/sprites.js';
import { sound } from './sound.js';

export function createPlay() {
  /* ---------- 탭 ---------- */
  const tabs = [...document.querySelectorAll('[role="tab"]')];
  let current = 0;
  function select(i, focus) {
    current = i;
    tabs.forEach((t, k) => { const on = k === i; t.setAttribute('aria-selected', on); t.tabIndex = on ? 0 : -1; $(t.getAttribute('aria-controls')).hidden = !on; });
    if (focus) tabs[i].focus();
    // 좁은 화면에서 탭 줄이 가로로 넘치면, 고른 탭이 보이게 줄을 옮긴다
    const bar = tabs[i].parentElement, b = tabs[i];
    if (bar.scrollWidth > bar.clientWidth) bar.scrollTo({ left: b.offsetLeft - (bar.clientWidth - b.offsetWidth) / 2, behavior: 'smooth' });
    stopGames(document.querySelector(`#${tabs[i].getAttribute('aria-controls')} [data-game]`));
  }
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => { select(i); sound.play('click'); });
    t.addEventListener('keydown', e => { if (e.key === 'ArrowRight') select((i + 1) % tabs.length, true); if (e.key === 'ArrowLeft') select((i + tabs.length - 1) % tabs.length, true); });
  });
  /* ---------- 핸드폰 마우스 ---------- */
  const pad = $('pmPad'), screen = $('pmScreen'), cur = $('pmCur'), dot = $('pmDot'), win = $('pmWin');
  cur.innerHTML = spriteSVG(ARROW, { k: '#06070f', w: '#f4f5ff' });
  const icons = [...screen.querySelectorAll('.pm-icon')];
  const TEXT = { '작업': 'Pockipad · Pixel Isle · 포켓몬 카드 게임 · AI 포켓몬 도감 · 농구 커리어 게임', '게임': 'Pixel Isle — 개발 중', '음악': '혼자 누워서 노래 듣기 ♪' };
  const PM = { x: .55, y: .55, last: null, moved: 0, hov: null };
  const pmRender = () => { cur.style.left = (PM.x * 100) + '%'; cur.style.top = (PM.y * 100) + '%'; };
  function hit() {
    const sr = screen.getBoundingClientRect(), cx = sr.left + PM.x * sr.width, cy = sr.top + PM.y * sr.height;
    const prev = PM.hov;
    PM.hov = icons.find(ic => { const r = ic.getBoundingClientRect(); return cx >= r.left && cx <= r.right && cy >= r.top && cy <= r.bottom; }) || null;
    icons.forEach(ic => ic.classList.toggle('hov', ic === PM.hov));
    if (PM.hov && PM.hov !== prev) sound.play('hover');
  }
  function click(right) {
    const rp = document.createElement('i'); rp.className = 'pm-ripple' + (right ? ' r' : '');
    rp.style.left = (PM.x * 100) + '%'; rp.style.top = (PM.y * 100) + '%';
    screen.appendChild(rp); setTimeout(() => rp.remove(), 450);
    sound.play('click');
    icons.forEach(ic => ic.classList.toggle('sel', ic === PM.hov));
    if (PM.hov) { $('pmWinT').textContent = '■ ' + PM.hov.dataset.name; $('pmWinB').textContent = TEXT[PM.hov.dataset.name]; win.classList.add('show'); }
    else win.classList.remove('show');
  }
  const dotAt = e => { const r = pad.getBoundingClientRect(); dot.style.left = (e.clientX - r.left) + 'px'; dot.style.top = (e.clientY - r.top) + 'px'; };
  pad.addEventListener('pointerdown', e => { stopDemo(); e.preventDefault(); pad.setPointerCapture(e.pointerId); PM.last = [e.clientX, e.clientY]; PM.moved = 0; pad.classList.add('touch'); dotAt(e); });
  pad.addEventListener('pointermove', e => {
    if (!PM.last) return;
    const dx = e.clientX - PM.last[0], dy = e.clientY - PM.last[1]; PM.last = [e.clientX, e.clientY]; PM.moved += Math.abs(dx) + Math.abs(dy);
    PM.x = clamp(PM.x + dx * 1.9 / screen.clientWidth, .01, .96); PM.y = clamp(PM.y + dy * 1.9 / screen.clientHeight, .08, .92);
    dotAt(e); pmRender(); hit();
  });
  const pmEnd = () => { if (!PM.last) return; if (PM.moved < 6) click(false); PM.last = null; pad.classList.remove('touch'); };
  pad.addEventListener('pointerup', pmEnd); pad.addEventListener('pointercancel', pmEnd);
  document.querySelectorAll('.pm-btns button').forEach(b => b.addEventListener('click', () => click(b.dataset.b === 'R')));
  pmRender();

  /* 처음 보일 때 한 번: 가상 손가락이 패드를 드래그해 '작업' 폴더를 눌러 보임 (읽지 않아도 사용법이 보이게) */
  let demoDone = false, demoT = 0;
  function stopDemo() { clearInterval(demoT); pad.classList.remove('auto'); }
  function autoDemo() {
    if (demoDone || REDUCE) return; demoDone = true;
    const sr = screen.getBoundingClientRect(), ir = icons[0].getBoundingClientRect(), pr = pad.getBoundingClientRect();
    const sx = PM.x, sy = PM.y, tx = (ir.left + ir.width / 2 - sr.left) / sr.width, ty = (ir.top + ir.height * .4 - sr.top) / sr.height;
    const x0 = pr.width * .7, y0 = pr.height * .7, dx = (tx - sx) * sr.width / 1.9, dy = (ty - sy) * sr.height / 1.9;
    pad.classList.add('touch', 'auto');
    let k = 0; const N = 40;
    demoT = setInterval(() => {
      k++; const e = 1 - Math.pow(1 - k / N, 3);
      PM.x = sx + (tx - sx) * e; PM.y = sy + (ty - sy) * e;
      dot.style.left = clamp(x0 + dx * e, 8, pr.width - 8) + 'px'; dot.style.top = clamp(y0 + dy * e, 8, pr.height - 8) + 'px';
      pmRender(); hit();
      if (k < N) return;
      clearInterval(demoT);
      setTimeout(() => { if (!pad.classList.contains('auto')) return; click(false); pad.classList.remove('touch', 'auto'); }, 380);
    }, 30);
  }
  new IntersectionObserver(([en], io) => { if (en.isIntersecting && !$('panel-pm').hidden) { io.disconnect(); setTimeout(autoDemo, 500); } }, { threshold: .7 }).observe(pad);

  /* ---------- 실제 게임 (iframe, 누를 때만 불러옴) ---------- */
  const frames = [...document.querySelectorAll('[data-game]')];
  const posters = new Map(frames.map(f => [f, f.innerHTML]));
  function bindStart(f) { f.querySelector('.game-start').addEventListener('click', () => startGame(f)); }
  function startGame(f) {
    if (f.querySelector('iframe')) return;
    const ifr = document.createElement('iframe');
    ifr.src = f.dataset.game; ifr.title = f.dataset.name; ifr.allow = 'fullscreen; autoplay';
    f.innerHTML = ''; f.appendChild(ifr); f.classList.add('on');
    ifr.addEventListener('load', () => { try { ifr.contentWindow.focus(); } catch (e) { /* 다른 출처면 무시 */ } });
    sound.play('open');
  }
  function stopGames(except) {
    frames.forEach(f => { if (f !== except && f.querySelector('iframe')) { f.innerHTML = posters.get(f); f.classList.remove('on'); bindStart(f); } });
  }
  frames.forEach(bindStart);
  document.querySelectorAll('[data-game-full]').forEach(b => b.addEventListener('click', () => {
    const f = b.closest('.game').querySelector('[data-game]');
    const req = f.requestFullscreen || f.webkitRequestFullscreen;
    // 아이폰 사파리는 일반 요소의 전체 화면을 지원하지 않는다 → 새 창으로 연다
    if (!req) { window.open(f.dataset.game, '_blank', 'noopener'); return; }
    startGame(f);
    Promise.resolve(req.call(f)).catch(() => window.open(f.dataset.game, '_blank', 'noopener'));
  }));

  // 터미널 play 명령: i번째 탭의 게임을 바로 켠다
  function start(i) { const f = document.querySelector(`#${tabs[i].getAttribute('aria-controls')} [data-game]`); if (f) startGame(f); }
  return { select, start, setClock(s) { $('pmClock').textContent = s; } };
}
