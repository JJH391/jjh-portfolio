// /resume/ — 포트폴리오 페이지의 내용을 그대로 읽어 A4 한 장 이력서로 보여 준다 (내용을 두 번 쓰지 않도록)
import './styles/resume-page.css';
import { build } from './modules/resume.js';
import { copyText } from './lib/util.js';

const main = document.getElementById('rsMain');
async function load() {
  try {
    const html = await (await fetch(new URL('../', location.href))).text();
    const doc = new DOMParser().parseFromString(html, 'text/html');
    const el = build(doc);
    el.removeAttribute('aria-hidden');
    main.replaceChildren(el);
  } catch (e) {
    main.innerHTML = '<p class="rs-loading">이력서를 불러오지 못했어요. 포트폴리오 페이지에서 “이력서 PDF로 저장”을 눌러 주세요.</p>';
  }
}
load();
document.getElementById('rsPrint').addEventListener('click', () => print());
document.getElementById('rsCopy').addEventListener('click', async e => {
  const ok = await copyText(location.href.split('#')[0]);
  e.currentTarget.textContent = ok ? '복사됨 ✓' : '복사 실패';
  setTimeout(() => { e.currentTarget.textContent = '링크 복사'; }, 1500);
});
