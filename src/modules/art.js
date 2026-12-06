// 프로필 ASCII 초상 + 좋아하는 것 ASCII 아이콘
import { REDUCE, RAMP, $ } from '../lib/util.js';
import { SPRITE_HERO, SPRITE_CAT } from '../lib/sprites.js';
import { sound } from './sound.js';

export function drawIdArt() {
  const cv = $('idArt'), r = cv.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1);
  const w = r.width || 240, h = r.height || 220;
  cv.width = w * d; cv.height = h * d;
  const g = cv.getContext('2d'); g.setTransform(d, 0, 0, d, 0, 0); g.clearRect(0, 0, w, h);
  const MAP = { k: ['#', '#3c4080'], h: ['#', '#eceef8'], H: ['%', '#eceef8'], p: ['@', '#7d6bff'], P: ['@', '#7d6bff'], S: ['=', '#a6a9cc'], s: ['=', '#a6a9cc'], J: ['%', '#4c7dff'], j: [':', '#4c7dff'], l: ['|', '#c6f432'], C: ['^', '#a6a9cc'], c: ['*', '#6f7299'] };
  const cell = Math.min(w / 34, h / 26), fs = Math.round(cell * 1.2);
  g.font = `${fs}px "JetBrains Mono", monospace`; g.textBaseline = 'top'; g.textAlign = 'center';
  const base = h - cell * 2.2;
  const put = (rows, ox) => rows.forEach((row, j) => [...row].forEach((c, i) => { const m = MAP[c]; if (!m) return; g.fillStyle = m[1]; g.fillText(m[0], ox + i * cell + cell / 2, base - (rows.length - j) * cell); }));
  put(SPRITE_CAT, w / 2 - 16.5 * cell); put(SPRITE_HERO, w / 2 - 4.5 * cell);
  g.fillStyle = '#5a55a6'; for (let x = 0; x < w; x += cell) g.fillText('=', x + cell / 2, base);
  g.fillStyle = '#3c4080'; for (let x = 0; x < w; x += cell * 2) g.fillText('|', x + cell / 2, base + cell);
  g.fillStyle = '#f3e7b0'; g.fillText('O', w * .86, h * .1);
  g.fillStyle = '#c6f432'; [[.12, .14, '+'], [.6, .08, '.'], [.3, .3, '.']].forEach(([x, y, c]) => g.fillText(c, w * x, h * y));
}

const ICON_DRAW = {
  ball(g, w, h) { g.beginPath(); g.arc(w / 2, h / 2, 62, 0, Math.PI * 2); g.fill(); g.globalCompositeOperation = 'destination-out'; g.lineWidth = 9; g.beginPath(); g.moveTo(w / 2, h / 2 - 64); g.lineTo(w / 2, h / 2 + 64); g.stroke(); g.beginPath(); g.moveTo(w / 2 - 64, h / 2); g.lineTo(w / 2 + 64, h / 2); g.stroke(); g.beginPath(); g.arc(w / 2 - 76, h / 2, 56, -0.9, 0.9); g.stroke(); g.beginPath(); g.arc(w / 2 + 76, h / 2, 56, Math.PI - 0.9, Math.PI + 0.9); g.stroke(); },
  phones(g, w, h) { g.lineWidth = 16; g.beginPath(); g.arc(w / 2, h / 2 + 14, 62, Math.PI * 1.06, Math.PI * 1.94); g.stroke(); g.fillRect(w / 2 - 82, h / 2 + 4, 32, 58); g.fillRect(w / 2 + 50, h / 2 + 4, 32, 58); },
  pad(g, w, h) { g.fillRect(w / 2 - 90, h / 2 - 40, 180, 86); g.globalCompositeOperation = 'destination-out'; g.fillRect(w / 2 - 64, h / 2 - 2, 38, 12); g.fillRect(w / 2 - 51, h / 2 - 15, 12, 38); [[40, -10], [62, 12]].forEach(([dx, dy]) => g.fillRect(w / 2 + dx - 8, h / 2 + dy - 8, 16, 16)); },
  chat(g, w, h) { g.fillRect(w / 2 - 86, h / 2 - 54, 172, 90); g.beginPath(); g.moveTo(w / 2 - 44, h / 2 + 34); g.lineTo(w / 2 - 62, h / 2 + 66); g.lineTo(w / 2 - 14, h / 2 + 34); g.fill(); g.globalCompositeOperation = 'destination-out'; [-36, 0, 36].forEach(dx => g.fillRect(w / 2 + dx - 9, h / 2 - 18, 18, 18)); },
  bolt(g, w, h) { g.beginPath(); g.moveTo(w / 2 + 18, h / 2 - 72); g.lineTo(w / 2 - 44, h / 2 + 10); g.lineTo(w / 2 - 4, h / 2 + 10); g.lineTo(w / 2 - 22, h / 2 + 74); g.lineTo(w / 2 + 46, h / 2 - 12); g.lineTo(w / 2 + 8, h / 2 - 12); g.closePath(); g.fill(); },
};

export function asciiIcon(kind, C = 30, R = 13) {
  const W0 = 240, H0 = 180, m = document.createElement('canvas'); m.width = W0; m.height = H0;
  const g = m.getContext('2d'); g.fillStyle = '#fff'; g.strokeStyle = '#fff'; ICON_DRAW[kind](g, W0, H0);
  const d = g.getImageData(0, 0, W0, H0).data, grid = [];
  const on = (x, y) => x >= 0 && y >= 0 && x < W0 && y < H0 && d[(y * W0 + x) * 4 + 3] > 128;
  for (let r = 0; r < R; r++) {
    let line = '';
    for (let c = 0; c < C; c++) {
      const x = Math.floor((c + .5) / C * W0), y = Math.floor((r + .5) / R * H0);
      if (!on(x, y)) { line += ' '; continue; }
      const sx = W0 / C, sy = H0 / R;
      const edge = !on(x - sx, y) || !on(x + sx, y) || !on(x, y - sy) || !on(x, y + sy);
      line += edge ? '#' : (r + c) % 2 ? '=' : ':';
    }
    grid.push(line);
  }
  return grid.join('\n');
}

export function initLikes() {
  document.querySelectorAll('[data-icon]').forEach(pre => {
    const base = asciiIcon(pre.dataset.icon); pre.textContent = base;
    let tm;
    pre.closest('.like, .tile').addEventListener('mouseenter', () => {
      sound.play('hover');
      if (REDUCE) return; let k = 0; clearInterval(tm);
      tm = setInterval(() => { k++; pre.textContent = [...base].map(ch => ch === ' ' || ch === '\n' ? ch : Math.random() < .5 - k * .06 ? RAMP[((Math.random() * 12) | 0) + 1] : ch).join(''); if (k > 8) { clearInterval(tm); pre.textContent = base; } }, 45);
    });
  });
}
