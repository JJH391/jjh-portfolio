// 섹션 내비게이터: 화면 오른쪽에 섹션마다 픽셀 점 하나. 지금 보는 곳이 켜지고, 누르면 그 섹션으로 간다.
// (넓은 화면에서만 보인다 — CSS .secnav)
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { $ } from '../lib/util.js';

export function initSideNav(labels) {
  const nav = document.createElement('nav');
  nav.className = 'secnav'; nav.setAttribute('aria-label', '섹션 바로가기');
  const ids = Object.keys(labels).filter(id => $(id));
  nav.innerHTML = ids.map((id, i) => `<a href="#${id}" data-cursor="GO" aria-label="${labels[id]}"><span>${String(i + 1).padStart(2, '0')} ${labels[id]}</span><i></i></a>`).join('');
  document.body.appendChild(nav);
  const links = [...nav.children];
  const setOn = i => links.forEach((a, k) => { a.classList.toggle('on', k === i); a.toggleAttribute('aria-current', k === i); });
  ids.forEach((id, i) => {
    const sec = $(id);
    const trigger = sec.parentElement && sec.parentElement.classList.contains('pin-spacer') ? sec.parentElement : sec;
    ScrollTrigger.create({ trigger, start: 'top 50%', end: 'bottom 50%', onToggle: s => { if (s.isActive) setOn(i); } });
  });
  setOn(0);
  // 맨 아래(연락)는 화면 가운데까지 못 올라오므로 끝에 닿으면 켠다
  ScrollTrigger.create({ start: () => ScrollTrigger.maxScroll(window) - 40, end: 'max', onEnter: () => setOn(ids.length - 1) });
}
