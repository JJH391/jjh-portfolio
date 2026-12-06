// 이력서 PDF 저장: 페이지에 이미 있는 내용(content.js + 프로젝트 카드)만 모아 한 장짜리 이력서로 인쇄한다.
// 브라우저 인쇄 창에서 "PDF로 저장"을 고르면 파일이 된다. 화면에서는 보이지 않는다(CSS @media print).
import QRCode from 'qrcode';
import { PROFILE, AWARDS, CERTS, LINKS } from '../content.js';

// 공개 주소(https)일 때만 사이트 주소 · 데모 링크 · QR을 넣는다 (내 컴퓨터 파일 · localhost는 의미 없음)
const siteUrl = doc => (/^https:/.test(location.protocol) ? (doc === document ? location.href.split('#')[0] : new URL('../', location.href).href) : '');

const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const txt = el => (el ? el.textContent.replace(/\s+/g, ' ').trim() : '');

function projects(doc) {
  return [...doc.querySelectorAll('#hsTrack .proj')].map(p => {
    const h = p.querySelector('.proj-info h3').cloneNode(true);
    const badge = h.querySelector('.badge'); if (badge) badge.remove();
    const rows = [...p.querySelectorAll('.proj-info dl > div')].map(d => [txt(d.querySelector('dt')), txt(d.querySelector('dd'))]);
    const stack = [...p.querySelectorAll('.p-stack .tag')].map(txt);
    const gh = p.querySelector('.proj-foot .gh');
    const tab = p.querySelector('.proj-foot .try[data-tab]');
    const panel = tab && doc.querySelectorAll('[role="tabpanel"]')[+tab.dataset.tab];
    const game = panel && panel.querySelector('[data-game]');
    const site = siteUrl(doc);
    return { demo: game && site ? new URL(game.dataset.game.replace(/index\.html.*$/, ''), site).href : '', kind: txt(p.querySelector('.p-num')), name: txt(h), badge: txt(badge), origin: txt(p.querySelector('.p-origin')), rows, stack, gh: gh ? gh.href : '' };
  });
}

// doc: 내용을 읽어 올 문서 (포트폴리오 페이지 자신, 또는 /resume/ 페이지가 불러온 포트폴리오)
export function build(doc = document) {
  const skills = [...doc.querySelectorAll('.stack-list li')].map(li => txt(li.firstChild));
  const goals = [...doc.querySelectorAll('.rd.goal .name')].map(txt);
  const want = txt(doc.querySelector('.footer-cta b'));
  const el = document.createElement('article');
  el.className = 'resume'; el.setAttribute('aria-hidden', 'true');
  el.innerHTML = `
    <header class="rs-head">
      <div><h1>${esc(PROFILE.name)}</h1><p class="rs-sub">${esc(PROFILE.school)} · ${esc(PROFILE.dream)} 지망</p></div>
      <div class="rs-qr" data-qr></div>
      <ul class="rs-contact">
        <li>Email ${esc(LINKS.email.label)}</li><li>GitHub github.com/${esc(LINKS.github.label)}</li><li>Instagram ${esc(LINKS.instagram.label)}</li>
      </ul>
    </header>
    <p class="rs-tag">${esc(PROFILE.tagline)}.${want ? ` <b>${esc(want)}</b>` : ''}</p>
    <section><h2>소개</h2>${PROFILE.intro.map(s => `<p>${esc(s)}</p>`).join('')}</section>
    <div class="rs-two">
      <section><h2>수상 · 대회</h2><ul>${AWARDS.map(([r, n]) => `<li><b>${esc(r)}</b> — ${esc(n)}</li>`).join('')}</ul></section>
      <section><h2>자격증</h2><ul>${CERTS.map(([ok, n, s]) => `<li>${ok ? '✓' : '○'} <b>${esc(n)}</b> — ${esc(s)}</li>`).join('')}</ul></section>
    </div>
    <section><h2>프로젝트</h2><div class="rs-projs">${projects(doc).map(p => `
      <div class="rs-proj">
        <h3>${esc(p.name)}${p.badge ? ` <small>(${esc(p.badge)})</small>` : ''}</h3>
        <p class="rs-meta">${esc(p.kind)} · ${esc(p.origin)}${p.gh ? ` · ${esc(p.gh.replace(/^https?:\/\//, ''))}` : ''}${p.demo ? ` · <b>데모</b> ${esc(p.demo.replace(/^https?:\/\//, ''))}` : ''}</p>
        ${p.rows.map(([k, v]) => `<p><b>${esc(k)}</b> ${esc(v)}</p>`).join('')}
        <p class="rs-stack">${p.stack.map(esc).join(' · ')}</p>
      </div>`).join('')}</div>
    </section>
    <div class="rs-two">
      <section><h2>써 본 기술</h2><p>${skills.map(esc).join(' · ')}</p></section>
      <section><h2>목표</h2><ul>${goals.map(g => `<li>${esc(g)}</li>`).join('')}</ul></section>
    </div>
    <p class="rs-foot">포트폴리오 사이트에서 저장한 이력서입니다.${siteUrl(doc) ? ' ' + esc(siteUrl(doc)) : ''}</p>`;
  const site = siteUrl(doc), qr = el.querySelector('[data-qr]');
  if (site) QRCode.toString(site, { type: 'svg', margin: 0, errorCorrectionLevel: 'M' }).then(svg => { qr.innerHTML = svg + '<span>포트폴리오</span>'; }).catch(() => qr.remove());
  else qr.remove();
  return el;
}

export function printResume() {
  document.querySelectorAll('.resume').forEach(r => r.remove());
  const el = build();
  document.body.appendChild(el);
  const done = () => { el.remove(); removeEventListener('afterprint', done); };
  addEventListener('afterprint', done);
  setTimeout(print, 150); // QR 그림이 그려질 시간
}
