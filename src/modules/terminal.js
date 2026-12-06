// SHELL.EXE — 명령어로 둘러보는 터미널. ` 키 / 네비 >_ 버튼으로 열기
import { $, pad2 } from '../lib/util.js';
import { PROFILE, PROJECTS, ROLE, AWARDS, CERTS, LIKES, FUTURE, LINKS, SKILLS } from '../content.js';
import { asciiIcon } from './art.js';
import { sound } from './sound.js';

const SECTIONS = { home: '처음', brief: '30초 요약 · 할 수 있는 것', awards: '수상 · 대회', projects: '프로젝트', play: '직접 눌러보기', about: '소개', process: '만드는 방식', logs: '문제 해결 기록', road: '로드맵', contact: '연락' };
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const link = (l, ext = true) => `<a href="${l.href}"${ext ? ' target="_blank" rel="noopener noreferrer"' : ''}>${esc(l.label)}</a>`;
const BANNER = String.raw`
     _     _   _   _
    | |   | | | | | |
 _  | |_  | | | |_| |
| |_| | |_| | |  _  |
 \___/ \___/  |_| |_|  SHELL v1.0`;

const GAMES = { mouse: [0, '핸드폰 마우스 (예시)'], pixel: [1, 'Pixel Isle'], tcg: [2, '포켓몬 카드 게임'], dex: [3, 'AI 포켓몬 도감'], bench: [4, '벤치에서 NBA MVP까지'] };

export function createTerminal({ goToId, replayBoot, lenis, playGame, printResume, toggleTheme, openCase }) {
  const ov = $('termOv'), out = $('termOut'), input = $('termInput'), form = $('termForm');
  const history = []; let hi = 0, opened = false, lastFocus = null;

  const print = (html, cls = '') => { const d = document.createElement('div'); d.className = 'ln ' + cls; d.innerHTML = html; out.appendChild(d); out.scrollTop = out.scrollHeight; };
  const list = arr => arr.map(x => `  ${x}`).join('\n');

  const CMDS = {
    help: { d: '명령어 목록', run: () => print(Object.entries(CMDS).filter(([, c]) => !c.hidden).map(([k, c]) => `  <span class="hl">${k.padEnd(9)}</span><span class="dim">${c.d}</span>`).join('\n') + '\n\n<span class="dim">Tab 자동완성 · ↑↓ 이전 명령 · Esc 닫기</span>') },
    whoami: { d: '나는 누구?', run: () => print(`<span class="hl">${esc(PROFILE.name)}</span>\n${esc(PROFILE.school)} · ${esc(PROFILE.dream)} 지망\n\n${esc(PROFILE.tagline)}.`) },
    about: { d: '자기소개', run: () => print(PROFILE.intro.map(esc).join('\n')) },
    skills: { d: '할 수 있는 것 + 증거', run: () => print(SKILLS.map(([k, t, ev]) => `<span class="pu">${k}</span> <span class="hl">${esc(t)}</span>\n   <span class="dim">증거 — ${esc(ev)}</span>`).join('\n')) },
    case: { d: 'AI 도감 케이스 스터디 (구조 · 코드 · ERD)', run: () => { print('CASE_STUDY.MD 를 엽니다…', 'dim'); setTimeout(() => { close(); openCase(); }, 250); } },
    projects: { d: '프로젝트 5개', run: () => print(PROJECTS.map((p, i) => `<span class="pu">${pad2(i + 1)}</span> <span class="hl">${esc(p.name)}</span>${p.badge ? ` [${p.badge}]` : ''}\n${p.why ? `   계기  ${esc(p.why)}\n` : ''}   만든 것 ${esc(p.what)}${p.fix ? `\n   고친 점 ${esc(p.fix)}` : ''}`).join('\n\n') + `\n\n<span class="dim">역할 — ${ROLE.join(' · ')}</span>`) },
    awards: { d: '수상 · 대회', run: () => print(AWARDS.map(([r, n]) => `<span class="hl">${esc(r)}</span>  ${esc(n)}`).join('\n')) },
    certs: { d: '자격증', run: () => print(CERTS.map(([ok, n, s]) => `${ok ? '<span class="hl">[✓]</span>' : '<span class="pu">[ ]</span>'} ${esc(n)} <span class="dim">— ${esc(s)}</span>`).join('\n')) },
    likes: { d: '좋아하는 것', run: () => print(`<pre>${esc(asciiIcon('ball', 22, 9))}</pre>` + list(LIKES.map(esc))) },
    future: { d: '앞으로의 나', run: () => print(FUTURE.map(esc).join('\n')) },
    contact: { d: '연락처', run: () => print(`Instagram  ${link(LINKS.instagram)}\nGitHub     ${link(LINKS.github)}\nEmail      ${link(LINKS.email, false)}`) },
    ls: { d: '섹션 목록', run: () => print(Object.entries(SECTIONS).map(([k, v]) => `  <span class="hl">${k}/</span>  <span class="dim">${v}</span>`).join('\n')) },
    goto: { d: '섹션으로 이동 (예: goto projects)', run: a => {
      const k = (a[0] || '').replace(/\/$/, '');
      if (!SECTIONS[k]) return print(`이동할 곳을 적어 주세요: ${Object.keys(SECTIONS).join(' ')}`, 'err');
      print(`→ ${SECTIONS[k]}(으)로 이동합니다…`, 'dim'); setTimeout(() => { close(); goToId(k); }, 250);
    } },
    play: { d: '작품 바로 켜기 (예: play dex)', run: a => {
      const g = GAMES[(a[0] || '').toLowerCase()];
      if (!g) return print(Object.entries(GAMES).map(([k, [, n]]) => `  <span class="hl">play ${k.padEnd(6)}</span><span class="dim">${esc(n)}</span>`).join('\n'));
      print(`▶ ${esc(g[1])}을(를) 켭니다…`, 'dim'); setTimeout(() => { close(); playGame(g[0]); }, 250);
    } },
    resume: { d: '이력서를 PDF로 저장', run: () => { print('인쇄 창에서 <span class="hl">PDF로 저장</span>을 고르세요.', 'dim'); setTimeout(() => { close(); printResume(); }, 300); } },
    theme: { d: '아침(라이트) ↔ 밤(다크) 바꾸기', run: () => { print('테마를 바꿉니다…', 'dim'); setTimeout(() => { close(); toggleTheme(); }, 250); } },
    sound: { d: '효과음 on / off', run: a => { const v = a[0] === 'on' ? true : a[0] === 'off' ? false : !sound.on; sound.set(v); print(`sound: <span class="hl">${v ? 'ON' : 'OFF'}</span>`); } },
    boot: { d: '부팅 화면 다시 보기', run: () => { close(); replayBoot(); } },
    date: { d: '지금 시각', run: () => print(new Date().toLocaleString('ko-KR')) },
    echo: { d: '따라 말하기', run: a => print(esc(a.join(' '))) },
    clear: { d: '화면 지우기', run: () => { out.innerHTML = ''; } },
    exit: { d: '닫기', run: () => close() },
    cd: { hidden: true, run: a => CMDS.goto.run(a) },
    sudo: { hidden: true, run: a => {
      if (a.join(' ').toLowerCase() === 'hire jjh') { print('[sudo] password for recruiter: ********\n<span class="hl">ACCESS GRANTED ✓</span>  연락처로 이동합니다 →', ''); sound.play('win'); return setTimeout(() => { close(); goToId('contact'); }, 900); }
      print('권한이 없어요. 대신 help 를 입력해 보세요 :)', 'pu');
    } },
    hello: { hidden: true, run: () => print('hello, world.', 'hl') },
  };
  const names = Object.keys(CMDS);

  function exec(line) {
    const raw = line.trim(); if (!raw) return;
    print(`<span class="cmdl">C:\\JJH&gt; <b>${esc(raw)}</b></span>`);
    history.push(raw); hi = history.length;
    const [cmd, ...args] = raw.split(/\s+/);
    const c = CMDS[cmd.toLowerCase()];
    if (!c) { sound.play('err'); return print(`'${esc(cmd)}' 은(는) 없는 명령어예요. <span class="hl">help</span> 를 입력해 보세요.`, 'err'); }
    sound.play('click');
    c.run(args);
  }

  form.addEventListener('submit', e => { e.preventDefault(); exec(input.value); input.value = ''; });
  input.addEventListener('keydown', e => {
    if (e.key === 'ArrowUp') { e.preventDefault(); if (hi > 0) input.value = history[--hi]; }
    else if (e.key === 'ArrowDown') { e.preventDefault(); hi = Math.min(history.length, hi + 1); input.value = history[hi] || ''; }
    else if (e.key === 'Tab') {
      e.preventDefault();
      const [c, a] = input.value.split(/\s+/, 2);
      if (a !== undefined && c === 'play') { const m = Object.keys(GAMES).filter(k => k.startsWith(a)); if (m.length === 1) input.value = `play ${m[0]}`; else if (m.length) print(m.join('  '), 'dim'); }
      else if (a !== undefined && (c === 'goto' || c === 'cd')) { const m = Object.keys(SECTIONS).filter(k => k.startsWith(a)); if (m.length === 1) input.value = `${c} ${m[0]}`; else if (m.length) print(m.join('  '), 'dim'); }
      else { const m = names.filter(n => !CMDS[n].hidden && n.startsWith(c)); if (m.length === 1) input.value = m[0] + ' '; else if (m.length) print(m.join('  '), 'dim'); }
    } else if (e.key.length === 1) sound.play('type');
  });
  // 자주 쓰는 명령 버튼 (모바일에서 타이핑 없이)
  ['help', 'whoami', 'skills', 'case', 'projects', 'play', 'awards', 'certs', 'contact', 'resume', 'clear'].forEach(c => {
    const b = document.createElement('button'); b.type = 'button'; b.textContent = c;
    b.addEventListener('click', () => { exec(c); input.focus({ preventScroll: true }); });
    $('termChips').appendChild(b);
  });
  out.addEventListener('click', () => { if (!getSelection().toString()) input.focus({ preventScroll: true }); });

  function open() {
    if (opened) return; opened = true; lastFocus = document.activeElement;
    ov.hidden = false; if (lenis) lenis.stop();
    document.documentElement.style.overflow = 'hidden';
    if (!out.childElementCount) { print(`<pre>${esc(BANNER)}</pre>`); print(`${esc(PROFILE.name)}의 포트폴리오 셸에 오신 걸 환영해요.\n<span class="hl">help</span> 를 입력하거나 아래 버튼을 눌러 보세요.`); }
    sound.play('open');
    setTimeout(() => input.focus({ preventScroll: true }), 30);
  }
  function close() {
    if (!opened) return; opened = false;
    ov.hidden = true; if (lenis) lenis.start();
    document.documentElement.style.overflow = '';
    if (lastFocus && lastFocus.focus) lastFocus.focus({ preventScroll: true });
  }
  document.querySelectorAll('[data-term]').forEach(b => b.addEventListener('click', open));
  $('termX').addEventListener('click', close);
  ov.addEventListener('pointerdown', e => { if (e.target === ov) close(); });
  addEventListener('keydown', e => {
    if (e.key === 'Escape' && opened) { e.preventDefault(); return close(); }
    const typing = /INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName) || document.activeElement.isContentEditable;
    const overlay = !$('lb').hidden || document.querySelector('.mmenu.open, .cs-ov:not([hidden])');
    if (!opened && !typing && !overlay && !e.metaKey && !e.ctrlKey && (e.key === '`' || e.key === '₩' || e.code === 'Backquote')) { e.preventDefault(); open(); }
  });
  // 포커스를 창 안에 가두기
  ov.addEventListener('keydown', e => {
    if (e.key !== 'Tab' || e.target === input) return;
    const f = [...ov.querySelectorAll('button, input, a')]; const i = f.indexOf(document.activeElement);
    if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
  });

  return { open, close, get opened() { return opened; } };
}
