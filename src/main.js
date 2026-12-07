// JJH.EXE — 진입점. 모듈을 엮고, 하나의 gsap.ticker 루프로 모든 그리기를 돌린다.
import './styles/main.css';

import gsap from 'gsap';
import { $, REDUCE, pad2, toast, copyText } from './lib/util.js';
import { createField } from './modules/field.js';
import { createScroll } from './modules/scroll.js';
import { createCursor } from './modules/cursor.js';
import { createMinis } from './modules/minis.js';
import { createPlay } from './modules/play.js';
import { initGalleries } from './modules/gallery.js';
import { drawIdArt, initLikes } from './modules/art.js';
import { createTerminal } from './modules/terminal.js';
import { createBoot } from './modules/boot.js';
import { sound } from './modules/sound.js';
import { burst } from './modules/fx.js';
import { initSideNav } from './modules/sidenav.js';
import { printResume } from './modules/resume.js';
import { initTextFx } from './modules/textfx.js';
import { initTheme } from './modules/theme.js';
import { createCaseStudy } from './modules/casestudy.js';
import { initExtras } from './modules/extras.js';
import { initMicroFx } from './modules/microfx.js';
import { EMAIL } from './content.js';
import { initMarquees, initCounters, initTilt, initMagnetic, initAwardPeek, initProcess, initParallax, createWipe } from './modules/motion.js';

const pointer = { x: -9999, y: -9999, on: false };
let T = 0;

/* ---------- 모듈 생성 ---------- */
const field = createField($('field'), pointer);
const scroll = createScroll();
const cursor = createCursor(pointer, { onPress: (x, y) => { if (scrollY < innerHeight * 1.2) field.ripple(x, y, T); } });
const minis = createMinis();
const play = createPlay();
initGalleries(scroll.lenis);
initLikes();
const boot = createBoot({ lenis: scroll.lenis, onReveal: () => { document.body.classList.add('loaded'); scroll.heroIntro(); } });
/* ---------- V2 모션 ---------- */
const marquees = initMarquees(scroll.lenis);
initCounters(); initProcess(); initParallax(); initTilt(); initMagnetic(); initAwardPeek();
const wipe = createWipe();
const LABELS = { home: 'HOME', brief: '30 SEC BRIEF', awards: 'AWARDS', projects: 'PROJECTS', play: 'PLAY', about: 'ABOUT', process: 'HOW I BUILD', logs: 'DEBUG LOG', road: 'ROADMAP', contact: 'CONTACT' };
// 메뉴 · 터미널 이동은 픽셀 타일 전환으로, 가까운 곳(한 화면 이내)은 부드러운 스크롤로
function navigate(id) {
  const t = $(id); if (!t) return;
  const near = Math.abs(t.getBoundingClientRect().top) < innerHeight * 1.2;
  // 점프로 도착한 섹션은 등장 애니메이션을 기다리지 않고 바로 보이게
  const sec = t.closest('section, footer') || t;
  const show = () => sec.querySelectorAll('.reveal').forEach(el => el.classList.add('in', 'done'));
  if (near) { scroll.goToId(id); show(); }
  else wipe(`> ${LABELS[id] || (id === 'cando' ? 'SKILL TREE' : id.replace('-', '_').toUpperCase())}`, () => { show(); scroll.goToId(id, true); });
  // 문제 해결 기록으로 바로 가면 그 기록 창을 잠깐 깜빡여 표시
  if (t.classList.contains('log')) { t.classList.remove('ping'); setTimeout(() => t.classList.add('ping'), near ? 700 : 1100); setTimeout(() => t.classList.remove('ping'), 3200); }
}
const theme = initTheme({ field, wipe });
const caseStudy = createCaseStudy({ lenis: scroll.lenis });
createTerminal({ openCase: () => caseStudy.open(), toggleTheme: () => theme.toggle(), goToId: navigate, lenis: scroll.lenis, replayBoot: () => replay(), playGame: i => { play.select(i); navigate('play'); setTimeout(() => play.start(i), 700); }, printResume });
initSideNav(LABELS);
// 한 파일 버전(서버 없이 여는 파일)에는 다른 페이지가 없으므로 링크를 숨김
if (import.meta.env.MODE === 'file') document.querySelectorAll('.web-only').forEach(el => el.remove());
initTextFx();
initExtras();
initMicroFx();

/* ---------- 메뉴 / 앵커 ---------- */
const mmenu = $('mmenu'), toggle = $('navToggle');
function closeMenu() { if (!mmenu.classList.contains('open')) return; mmenu.classList.remove('open'); toggle.textContent = 'MENU'; toggle.setAttribute('aria-expanded', 'false'); if (scroll.lenis) scroll.lenis.start(); }
toggle.addEventListener('click', () => {
  sound.play('click');
  if (mmenu.classList.contains('open')) return closeMenu();
  mmenu.classList.add('open'); toggle.textContent = 'CLOSE'; toggle.setAttribute('aria-expanded', 'true'); if (scroll.lenis) scroll.lenis.stop();
});
mmenu.querySelectorAll('[data-term], [data-resume], [data-theme-toggle]').forEach(b => b.addEventListener('click', closeMenu));
document.querySelectorAll('[data-resume]').forEach(b => b.addEventListener('click', () => { sound.play('click'); setTimeout(printResume, 60); }));
addEventListener('keydown', e => { if (e.key === 'Escape') closeMenu(); });
document.addEventListener('click', e => {
  const a = e.target.closest('a[href^="#"]'); if (!a) return;
  const id = a.getAttribute('href').slice(1); if (!$(id)) return;
  e.preventDefault(); closeMenu(); sound.play('click');
  if (a.dataset.tab) play.select(+a.dataset.tab);
  navigate(id);
});

/* ---------- 이메일 (원본에는 없고 여기서 채움) · 복사 / 사운드 / 다시 보기 ---------- */
document.querySelectorAll('[data-mail]').forEach(a => { a.href = 'mailto:' + EMAIL; });
document.querySelectorAll('[data-mail-text]').forEach(el => { el.textContent = EMAIL; });
document.querySelectorAll('[data-copy]').forEach(b => b.addEventListener('click', async () => {
  const ok = await copyText(b.dataset.copy === 'email' ? EMAIL : b.dataset.copy);
  toast(ok ? 'EMAIL COPIED ✓' : '복사하지 못했어요');
  if (ok) { sound.play('win'); burst(b, { count: 40, spread: 60 }); }
}));
const sndBtn = $('sndBtn');
sound.onChange(on => { sndBtn.setAttribute('aria-pressed', on); sndBtn.querySelector('b').textContent = on ? 'ON' : 'OFF'; });
sndBtn.addEventListener('click', () => sound.toggle());
function replay() { scroll.goTo(0); setTimeout(() => boot.run(true), scroll.lenis ? 1200 : 400); }
$('replay').addEventListener('click', replay);

/* ---------- 시계 ---------- */
const tick = () => { const d = new Date(); $('clock').textContent = `LOCAL ${pad2(d.getHours())}:${pad2(d.getMinutes())}:${pad2(d.getSeconds())}`; play.setClock(`${pad2(d.getHours())}:${pad2(d.getMinutes())}`); };
tick(); setInterval(tick, 1000);

/* ---------- 루프 (gsap.ticker 하나) ---------- */
let lastField = 0, lastMini = 0, lastY = -1;
gsap.ticker.add((time, deltaMs) => {
  if (!REDUCE) T += Math.min(.1, deltaMs / 1000);
  const now = time * 1000, y = scrollY;
  if (y !== lastY) cursor.hit();
  cursor.update();
  // 히어로에선 30fps, 그 아래(안개만 보일 때)는 15fps로 아껴 그림
  if (!document.hidden && now - lastField > (y < innerHeight * 1.2 ? 33 : 66)) { field.render(y, T); lastField = now; }
  if (now - lastMini > 66) { minis.draw(T); lastMini = now; }
  marquees.tick(Math.min(.05, deltaMs / 1000));
  lastY = y;
});

/* ---------- 크기 변화 / 폰트 로드 ---------- */
function rebuild() { field.resize(); minis.resize(); drawIdArt(); marquees.resize(); scroll.refresh(); }
let rT; addEventListener('resize', () => { clearTimeout(rT); rT = setTimeout(rebuild, 150); });
drawIdArt(); minis.draw(0, true);
document.fonts.ready.then(() => { rebuild(); minis.draw(T, true); });
boot.run(false);
