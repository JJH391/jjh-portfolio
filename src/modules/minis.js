// 프로젝트 썸네일: 작은 ASCII 화면 (핸드폰 → 커서 / 회전하는 복셀 섬 / 뒤집히는 카드)
import { clamp, vnoise } from '../lib/util.js';

const COL = ['#c6f432', '#7d6bff', '#eceef8', '#4a4f8f'];

const VOX = (() => {
  const out = [];
  for (let i = 0; i < 9; i++) for (let j = 0; j < 9; j++) {
    const d = Math.hypot(i - 4, j - 4);
    if (d > 4.4) continue;
    const h = Math.max(0, Math.floor(2.4 - d * .45 + vnoise(i * .8, j * .8) * 1.4));
    for (let k = 0; k <= h; k++) out.push({ x: i - 4, y: k, z: j - 4, t: k === h ? 0 : 3, ch: k === h ? '##' : '==' });
    if ((i === 3 && j === 3) || (i === 5 && j === 6)) out.push({ x: i - 4, y: h + 1, z: j - 4, t: 2, ch: '||' }, { x: i - 4, y: h + 2, z: j - 4, t: 0, ch: '**' }, { x: i - 4, y: h + 3, z: j - 4, t: 0, ch: '**' });
    if (i === 6 && j === 4) out.push({ x: i - 4, y: h + 1, z: j - 4, t: 1, ch: '@@' });
  }
  return out;
})();

const SHAPES = {
  phone(u, v, t) {
    const px = -.45, hw = .27, hh = .62, lx = u - px;
    if (Math.abs(lx) <= hw && Math.abs(v) <= hh) {
      const ex = hw - Math.abs(lx) < .06, ey = hh - Math.abs(v) < .07;
      if (ex && ey) return ['+', 2]; if (ex) return ['|', 2]; if (ey) return ['-', 2];
      if (v > .45 && Math.abs(lx) < .07) return ['o', 3];
      if (v < .38) { if (Math.hypot(lx - .08 * Math.sin(t * 1.3), v + .05 - .12 * Math.cos(t)) < .07) return ['@', 0]; return ((u * 40 + v * 17) | 0) % 3 ? null : ['.', 3]; }
      return null;
    }
    const cx = .45 + .12 * Math.sin(t * .9), cy = -.18 + .2 * Math.cos(t * .7), ax = u - cx, ay = v - cy;
    if (ay >= 0 && ay < .4 && ax >= 0 && ax <= ay * .62 + .03) return [ax < .05 ? '|' : '#', 2];
    const x0 = px + hw, dx = cx - x0, dy = cy, L2 = dx * dx + dy * dy, s = clamp(((u - x0) * dx + v * dy) / L2);
    if (s > .05 && s < .92 && Math.hypot(u - (x0 + dx * s), v - dy * s) < .045 && ((s * 9 - t * 2.5) % 1 + 1) % 1 < .4) return ['.', 0];
    return null;
  },
  cards(u, v, t) {
    let res = null;
    for (let k = 0; k < 3; k++) {
      const cx = (k - 1) * .6, a = t * .8 + k * 1.15, c = Math.cos(a), hw = .25 * Math.abs(c) + .01, hh = .5, lx = u - cx;
      if (Math.abs(lx) > hw || Math.abs(v) > hh) continue;
      const ex = hw - Math.abs(lx) < .05, ey = hh - Math.abs(v) < .07;
      if (c > 0) {
        if (ex && ey) res = ['+', 2]; else if (ex) res = ['|', 2]; else if (ey) res = ['-', 2];
        else if (Math.abs(lx) < .07 * Math.abs(c) + .02 && Math.abs(v) < .09) res = [k === 1 ? '#' : '*', 0];
        else res = null;
      } else res = ex || ey ? ['+', 1] : [((u * 30 + v * 30) | 0) % 2 ? '/' : '\\', 1];
    }
    return res;
  },
};

class Mini {
  constructor(cv, kind) { this.cv = cv; this.kind = kind; this.g = cv.getContext('2d'); this.visible = false; this.resize(); }
  resize() {
    const r = this.cv.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1);
    this.w = r.width || 260; this.h = r.height || 180;
    this.cv.width = this.w * d; this.cv.height = this.h * d;
    this.g.setTransform(d, 0, 0, d, 0, 0);
    this.g.font = '11px "JetBrains Mono", monospace'; this.g.textBaseline = 'top';
    this.cw = this.g.measureText('M').width || 6.6; this.ch = 13;
    this.cols = Math.floor(this.w / this.cw); this.rows = Math.floor(this.h / this.ch);
  }
  draw(t) {
    const g = this.g; g.clearRect(0, 0, this.w, this.h);
    g.font = '11px "JetBrains Mono", monospace';
    const { cols, rows, cw, ch } = this;
    if (this.kind === 'voxel') {
      const k = Math.max(.8, Math.min(cols / 30, rows / 16));
      const buf = new Array(cols * rows).fill(null), zb = new Float32Array(cols * rows).fill(-1e9), a = t * .45, ca = Math.cos(a), sa = Math.sin(a);
      VOX.forEach(p => {
        const rx = p.x * ca - p.z * sa, rz = p.x * sa + p.z * ca;
        const c = Math.round(cols / 2 + rx * 2.1 * k - 1), r = Math.round(rows * .56 - p.y * 1.15 * k + rz * .62 * k);
        if (c < 0 || c + 1 >= cols || r < 0 || r >= rows) return;
        const key = rz + p.y * .05, i = r * cols + c;
        if (key > zb[i]) { zb[i] = zb[i + 1] = key; buf[i] = [p.ch[0], p.t]; buf[i + 1] = [p.ch[1], p.t]; }
      });
      for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
        let cell = buf[r * cols + c];
        if (!cell && r > rows * .6 && r < rows * .9 && ((c + r * 3 + ((t * 4) | 0)) % 6 === 0)) cell = ['~', 1];
        if (!cell) continue;
        g.fillStyle = COL[cell[1]]; g.fillText(cell[0], c * cw, r * ch);
      }
      return;
    }
    const fn = SHAPES[this.kind], asp = (rows * ch) / (cols * cw);
    for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
      const u = (c + .5) / cols * 2 - 1, v = ((r + .5) / rows * 2 - 1) * asp;
      const cell = fn(u, v, t);
      if (!cell) continue;
      g.fillStyle = COL[cell[1]]; g.fillText(cell[0], c * cw, r * ch);
    }
  }
}

export function createMinis() {
  const minis = [...document.querySelectorAll('[data-mini]')].map(cv => new Mini(cv, cv.dataset.mini));
  const io = new IntersectionObserver(ents => ents.forEach(en => { const m = minis.find(x => x.cv === en.target); if (m) m.visible = en.isIntersecting; }));
  minis.forEach(m => io.observe(m.cv));
  return {
    resize() { minis.forEach(m => m.resize()); },
    draw(t, force) { minis.forEach(m => { if (force || m.visible) m.draw(t); }); },
  };
}
