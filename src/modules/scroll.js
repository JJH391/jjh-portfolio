// 스크롤 연출: Lenis(부드러운 스크롤) + GSAP ScrollTrigger / SplitText / ScrambleText
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { SplitText } from 'gsap/SplitText';
import { ScrambleTextPlugin } from 'gsap/ScrambleTextPlugin';
import Lenis from 'lenis';
import { $, REDUCE, pad2 } from '../lib/util.js';
import { sound } from './sound.js';

gsap.registerPlugin(ScrollTrigger, SplitText, ScrambleTextPlugin);
if (import.meta.env.DEV) window.__ST = ScrollTrigger; // 개발 중 디버깅용
const STEP = 'steps(6)';

export function createScroll() {
  /* ---------- Lenis ↔ ScrollTrigger 연결 (하나의 gsap.ticker로 돈다) ---------- */
  const lenis = REDUCE ? null : new Lenis({ lerp: .09, smoothWheel: true });
  if (lenis) {
    lenis.on('scroll', ScrollTrigger.update);
    gsap.ticker.add(t => lenis.raf(t * 1000));
    gsap.ticker.lagSmoothing(0);
  }
  const navH = () => parseInt(getComputedStyle(document.documentElement).getPropertyValue('--nav-h')) || 68;
  function goTo(target, offset = 0, immediate = false) {
    if (lenis) lenis.scrollTo(target, { offset, duration: 1.6, immediate, force: true });
    else { const y = typeof target === 'number' ? target : target.getBoundingClientRect().top + scrollY; scrollTo({ top: y + offset, behavior: REDUCE || immediate ? 'auto' : 'smooth' }); }
    if (immediate) ScrollTrigger.update();
  }
  function goToId(id, immediate = false) {
    const t = $(id); if (!t) return;
    if (id === 'home') return goTo(0, 0, immediate);
    // 고정(pin)된 섹션은 pin-spacer 위치 기준
    const anchor = t.parentElement && t.parentElement.classList.contains('pin-spacer') ? t.parentElement : t;
    goTo(anchor, -navH() + 8, immediate);
  }

  // ※ 고정(pin) 섹션을 먼저 만들어야, 뒤에 만든 트리거들이 pin 여백을 포함해 위치를 계산한다
  /* ---------- 프로젝트: 데스크톱에선 고정 + 가로 스크롤 ---------- */
  const hs = $('projects'), track = $('hsTrack');
  const mm = gsap.matchMedia();
  mm.add({ desk: '(min-width: 821px) and (prefers-reduced-motion: no-preference)' }, ctx => {
    if (!ctx.conditions.desk) return;
    hs.classList.add('on');
    const dist = () => Math.max(0, track.scrollWidth - innerWidth);
    gsap.to(track, {
      x: () => -dist(), ease: 'none',
      scrollTrigger: {
        trigger: hs, pin: '.hs-pin', start: 'top top', end: () => '+=' + dist(), scrub: .6, invalidateOnRefresh: true,
        onUpdate(self) { $('hsBar').style.transform = `scaleX(${self.progress.toFixed(4)})`; $('hsIdx').textContent = pad2(Math.min(5, 1 + Math.floor(self.progress * 5.2))); },
      },
    });
    return () => { hs.classList.remove('on'); gsap.set(track, { clearProps: 'transform' }); };
  });

  /* ---------- 진행 바 / 네비 ---------- */
  const nav = $('nav'), progress = $('progress'), pct = $('pct'), sky = $('sky');
  const rArc = $('rArc'), rOrb = $('rOrb'), navMeta = $('navMeta');
  ScrollTrigger.create({
    start: 0, end: 'max',
    onUpdate(self) {
      progress.style.transform = `scaleX(${self.progress.toFixed(4)})`;
      pct.textContent = String(Math.round(self.progress * 100)).padStart(3, '0');
      // 원형 진행 게이지 + 오빗 모티프: 호가 시계 방향으로 차오르고, 끝의 점이 궤도를 따라 이동
      const p = self.progress * 100;
      rArc.style.strokeDashoffset = (100 - p).toFixed(2);
      rOrb.style.transform = `rotate(${(p * 3.6).toFixed(1)}deg)`;
      navMeta.classList.toggle('done', p > 99.5);
      nav.classList.toggle('scrolled', self.scroll() > 10);
      sky.style.opacity = (1 - Math.min(1, self.scroll() / (innerHeight * 1.1))).toFixed(3);
    },
  });
  const navAs = [...document.querySelectorAll('#navLinks a')];
  navAs.forEach(a => {
    const sec = $(a.getAttribute('href').slice(1)); if (!sec) return;
    ScrollTrigger.create({ trigger: sec, start: 'top 50%', end: 'bottom 50%', onToggle: s => { if (s.isActive) navAs.forEach(x => x.classList.toggle('active', x === a)); else a.classList.remove('active'); } });
    // 메뉴 글자 스크램블 (GSAP ScrambleText)
    const orig = a.textContent;
    a.addEventListener('mouseenter', () => { sound.play('hover'); if (!REDUCE) gsap.to(a, { duration: .45, scrambleText: { text: orig, chars: 'ABCDEFGHIJKLMNOPQRSTUVWXYZ#%&*', speed: .6 } }); });
  });

  /* ---------- 히어로 인트로 (SplitText) ---------- */
  const heroTitle = $('heroTitle');
  const split = new SplitText(heroTitle, { type: 'words,chars', charsClass: 'ch' });
  const intros = gsap.utils.toArray('.hero .intro');
  function heroIntro() {
    gsap.set([heroTitle, ...intros], { visibility: 'visible' });
    if (REDUCE) return;
    const tl = gsap.timeline();
    tl.from(split.chars, { yPercent: 60, autoAlpha: 0, duration: .5, ease: STEP, stagger: { each: .022 } })
      .from(intros, { y: 18, autoAlpha: 0, duration: .6, ease: 'power3.out', stagger: .08 }, .25)
      .to('.hero .eyebrow', { duration: .8, scrambleText: { text: '/ DEVELOPER PORTFOLIO', chars: '01#%', speed: .5 } }, .2);
  }
  // 스크롤하면 히어로 글은 위로 빠지며 흐려진다
  if (!REDUCE) {
    gsap.to('.hero-copy', { yPercent: -18, autoAlpha: .15, ease: 'none', scrollTrigger: { trigger: '.hero', start: 'top top', end: 'bottom top', scrub: true } });
  }

  /* ---------- 등장(reveal) — CSS 클래스는 그대로, 트리거만 ScrollTrigger.batch ---------- */
  ScrollTrigger.batch('.reveal, .fx-row', {
    start: 'top 90%', once: true,
    onEnter: els => els.forEach((el, i) => setTimeout(() => { el.classList.add('in'); setTimeout(() => el.classList.add('done'), 1300); }, i * 70)),
  });
  ScrollTrigger.create({ trigger: '.footer-logo', start: 'top 92%', once: true, onEnter: () => $('contact-h').classList.add('in') });
  // 섹션 라벨: 들어올 때 글자가 섞였다가 맞춰짐
  gsap.utils.toArray('.sec-label').forEach(el => {
    const text = el.textContent;
    ScrollTrigger.create({ trigger: el, start: 'top 88%', once: true, onEnter: () => { if (!REDUCE) gsap.to(el, { duration: .9, scrambleText: { text, chars: '01#%&*<>', speed: .4, revealDelay: .1 } }); } });
  });


  /* ---------- 로드맵: 선이 채워지고 점이 켜짐 ---------- */
  const roadItems = gsap.utils.toArray('.rd');
  if (REDUCE) { gsap.set('#roadFill', { scaleY: 1 }); roadItems.forEach(li => li.classList.add('lit')); }
  else {
    gsap.to('#roadFill', { scaleY: 1, ease: 'none', scrollTrigger: { trigger: '#roadList', start: 'top 60%', end: 'bottom 60%', scrub: true } });
    roadItems.forEach(li => ScrollTrigger.create({ trigger: li, start: 'center 60%', onEnter: () => li.classList.add('lit'), onLeaveBack: () => li.classList.remove('lit') }));
  }

  /* ---------- 앵커 링크 ---------- */
  return { lenis, goTo, goToId, heroIntro, refresh: () => ScrollTrigger.refresh() };
}
