// 히어로 배경: 원래 JJH.EXE의 밤 장면(달 · 도시 · 옥상 · 캐릭터 · 고양이)을 ASCII로 그린다
import { clamp, hash, vnoise, rng, RAMP, REDUCE } from '../lib/util.js';
import { SPRITE_HERO, SPRITE_CAT } from '../lib/sprites.js';

const GLITCH = '01#%&/\\<>*+=';
// 밤(다크)과 아침(라이트) 팔레트 — 아침엔 달 대신 해, 불 켜진 창 대신 맑은 하늘
const PALETTE = {
  dark: { levels: ['#262a55', '#3c4080', '#8f93c9', '#eceef8'], core: '#f3e7b0', crater: '#c9bd86', halo: null, win: ['#c6f432', '#ffd36a'], ledge: '#5a55a6' },
  light: { levels: ['#cfd8ee', '#a9b4dc', '#6a73a8', '#2b3060'], core: '#e0700f', crater: '#f08a1c', halo: '#f7bf63', win: ['#7d6bff', '#4c7dff'], ledge: '#8f86ff' },
};
const LO = [.03, .18, .36, .62], HI = [.18, .36, .62, 99];

export function createField(cvs, pointer) {
  const ctx = cvs.getContext('2d');
  const ripples = [];
  const par = { x: 0, y: 0 }; // 마우스 패럴렉스 (부드럽게 따라감)
  const sun = { x: 0, y: 0, r: 0, a: 0 };
  let lastY = 0, lastT = 0;
  let P = PALETTE[document.documentElement.dataset.theme === 'light' ? 'light' : 'dark'];
  let W, H, cw, chH, cols, rows, mobile, vals, accents, ovrStamp, ovrChar, frameId = 1;
  let farTop, nearTop, nearId, nearX0;
  const setChar = (i, ch, val) => { ovrStamp[i] = frameId; ovrChar[i] = ch; return val; };

  function genCity(seed, minW, maxW, minH, maxH) {
    const r = rng(seed), list = []; let x = -30, id = 0;
    while (x < W + 30) { const w = minW + r() * (maxW - minW); list.push({ x0: x, x1: x + w, h: minH + r() * (maxH - minH), id: id++ }); x += w + (r() < .3 ? cw * 1.5 : 0); }
    return list;
  }

  function resize() {
    W = innerWidth; H = innerHeight; mobile = W < 760;
    const dpr = Math.min(2, devicePixelRatio || 1), fontPx = mobile ? 11 : 13;
    cvs.width = Math.round(W * dpr); cvs.height = Math.round(H * dpr);
    cvs.style.width = W + 'px'; cvs.style.height = H + 'px';
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.font = `${fontPx}px "JetBrains Mono", ui-monospace, monospace`; ctx.textBaseline = 'top';
    cw = ctx.measureText('M').width || fontPx * .6; chH = Math.round(fontPx * 1.3);
    cols = Math.ceil(W / cw) + 1; rows = Math.ceil(H / chH) + 1;
    vals = new Float32Array(cols * rows); ovrStamp = new Int32Array(cols * rows); ovrChar = new Array(cols * rows); accents = [];
    const far = genCity(9, 40, 110, H * .16, H * (mobile ? .3 : .4)), near = genCity(21, 70, 150, H * .06, H * (mobile ? .15 : .2));
    farTop = new Float32Array(cols); nearTop = new Float32Array(cols); nearId = new Int16Array(cols); nearX0 = new Float32Array(cols);
    for (let c = 0; c < cols; c++) {
      const px = c * cw;
      const f = far.find(b => px >= b.x0 && px < b.x1); farTop[c] = f ? f.h : 0;
      const n = near.find(b => px >= b.x0 && px < b.x1); nearTop[c] = n ? n.h : 0; nearId[c] = n ? n.id : -1; nearX0[c] = n ? n.x0 : 0;
    }
  }

  const layout = () => mobile
    ? { mx: W * .76, my: H * .8, mr: W * .15, ledgeY: H * .96, ledgeX: W * .3, charX: W * .56, s: Math.max(3, Math.round(chH * .32)) }
    : { mx: W * .74, my: H * .34, mr: Math.min(W, H) * .17, ledgeY: H * .84, ledgeX: W * .46, charX: W * .64, s: Math.round(chH * .6) };

  function spriteAt(sp, px, py, x0, yBottom, s) {
    const h = sp.length, sx = Math.floor((px - x0) / s), sy = Math.floor((py - (yBottom - h * s)) / s);
    if (sy < 0 || sy >= h || sx < 0) return null;
    const ch = sp[sy][sx]; return ch && ch !== '.' ? ch : null;
  }

  function compute(y, t) {
    const L = layout(), M = pointer;
    // 층마다 다른 거리만큼 움직여 깊이감: 달 < 먼 도시 < 가까운 도시 < 옥상·캐릭터
    par.x += ((M.on ? M.x / W - .5 : 0) - par.x) * .06; par.y += ((M.on ? M.y / H - .5 : 0) - par.y) * .06;
    const dMoon = -par.x * 14, dFar = Math.round(-par.x * 26 / cw), dNear = Math.round(-par.x * 48 / cw), dFront = -par.x * 80, dyFront = -par.y * 14;
    L.mx += dMoon; L.my += -par.y * 8; L.ledgeX += dFront; L.charX += dFront; L.ledgeY += dyFront;
    const sa = clamp(1 - y / (H * 1.1)) * (mobile ? .55 : 1); // 모바일은 버튼 뒤가 덜 시끄럽게
    const fogA = .16 * (mobile ? .7 : 1);
    accents.length = 0; frameId++;
    const moonY = L.my - y * .3, farOff = y * .5, nearOff = y * .7, ledgeY = L.ledgeY - y * .9;
    sun.x = L.mx; sun.y = moonY; sun.r = L.mr; sun.a = sa;
    const charBottom = ledgeY + 2, catX = L.charX - L.s * 12, lensR = mobile ? 0 : 110;
    for (let r = 0; r < rows; r++) {
      const py = r * chH + chH / 2;
      for (let c = 0; c < cols; c++) {
        const px = c * cw + cw / 2, i = r * cols + c;
        let v = Math.max(0, vnoise(c * .06 + t * .03, (r + y / chH * .25) * .11 - t * .012) * .7 + vnoise(c * .15 - t * .05, r * .27) * .3 - .4) * fogA * 2.6;
        if (sa > 0) v *= 1 - sa * .7 * clamp(1 - (px / W - .2) / .35);
        if (sa > .01) {
          const d = Math.hypot(px - L.mx, py - moonY);
          if (d < L.mr) {
            const shade = Math.hypot(px - (L.mx - L.mr * .35), py - (moonY - L.mr * .4)) / (L.mr * 1.5);
            const crater = P.halo ? 0 : vnoise(px * .04, py * .04) > .66 ? .2 : 0;
            v = Math.max(v, (.84 - shade * .34 - crater) * sa);
            if (v > .45) accents.push(i, crater ? P.crater : P.core);
            else if (P.halo) accents.push(i, P.crater);
          } else {
            v = Math.max(v, Math.exp(-(d - L.mr) / (L.mr * .5)) * .3 * sa + v * .5);
            if (P.halo && d < L.mr * 1.9 && v > .06) accents.push(i, P.halo); // 아침 해: 따뜻한 빛무리
          }
          const cf = Math.min(cols - 1, Math.max(0, c + dFar)), fTop = H - farTop[cf] + farOff;
          if (farTop[cf] && py > fTop) {
            v = ((c + r) % 3 === 0 ? .12 : 0) * sa;
            if (py - fTop < chH) v = setChar(i, '-', .3 * sa);
            else if (hash(c, r, 3) < .025) { v = setChar(i, '▪', .42 * sa); if (hash(c, r, 7) < .3) accents.push(i, '#7d6bff'); }
          }
          const cn = Math.min(cols - 2, Math.max(1, c + dNear)), nTop = H - nearTop[cn] + nearOff;
          if (nearTop[cn] && py > nTop) {
            v = 0; ovrStamp[i] = 0;
            const cr = Math.floor((py - nTop) / chH), cc = Math.floor((px + dNear * cw - nearX0[cn]) / cw);
            if (cr === 0) v = setChar(i, '_', .5 * sa);
            else if (nearId[cn - 1] !== nearId[cn]) v = setChar(i, '|', .36 * sa);
            else if (nearId[cn + 1] !== nearId[cn]) v = setChar(i, '|', .36 * sa);
            else if (cc % 3 === 1 && cr % 2 === 0 && hash(nearId[cn], cc, cr) < .22) {
              v = setChar(i, '▪', .55 * sa);
              const hc = hash(cc, cr, nearId[cn]);
              if (hc < .05) accents.push(i, P.win[0]); else if (hc < .12) accents.push(i, P.win[1]);
            }
          }
          if (px > L.ledgeX && py >= ledgeY) {
            const lr = Math.floor((py - ledgeY) / chH);
            if (lr === 0) { v = setChar(i, '=', .62 * sa); accents.push(i, P.ledge); }
            else if ((c + (lr % 2) * 3) % 6 === 0) v = setChar(i, '|', .2 * sa);
            else if (lr % 2 === 0) v = setChar(i, '_', .14 * sa);
            else { v = 0; ovrStamp[i] = 0; }
          }
          const nearChar = Math.abs(px - (L.charX + L.s * 10)) < L.s * 14 && py > charBottom - L.s * 26 && py < charBottom + chH;
          if (nearChar) {
            const hc = spriteAt(SPRITE_HERO, px, py, L.charX, charBottom, L.s), ct = spriteAt(SPRITE_CAT, px, py, catX, charBottom, L.s);
            if (hc || ct) {
              v = setChar(i, ct ? (ct === 'C' ? '^' : '%') : hc === 'h' || hc === 'H' ? '#' : hc === 'j' || hc === 'J' ? '%' : hc === 's' || hc === 'S' ? '=' : '@', .3 * sa);
              if (hc === 'p' || hc === 'P') { v = setChar(i, '@', .6 * sa); accents.push(i, '#7d6bff'); }
              else if (hc === 'l') { v = setChar(i, '|', .7 * sa); accents.push(i, '#c6f432'); }
              else if (hc === 'k' || ct === 'k') v = setChar(i, '#', .2 * sa);
            }
          }
        }
        if (lensR && M.on) { const dl = Math.hypot(px - M.x, py - M.y); if (dl < lensR) { const f = 1 - dl / lensR; v += f * f * .5; } }
        for (let k = 0; k < ripples.length; k++) {
          const R = ripples[k], age = t - R.t0, dist = Math.abs(Math.hypot(px - R.x, py - R.y) - age * 520);
          if (dist < 24) v += (1 - dist / 24) * .55 * (1 - age / 1.1);
        }
        vals[i] = v;
      }
    }
    for (let k = ripples.length - 1; k >= 0; k--) if (t - ripples[k].t0 > 1.1) ripples.splice(k, 1);
  }

  function draw() {
    ctx.clearRect(0, 0, W, H);
    const M = pointer, lens = !mobile && M.on && !REDUCE, len = RAMP.length;
    // 아침: 글자 뒤에 따뜻한 해 빛을 깔아 준다
    if (P.halo && sun.a > .01) {
      const R = sun.r * 2.4, g = ctx.createRadialGradient(sun.x, sun.y, 0, sun.x, sun.y, R);
      g.addColorStop(0, `rgba(255,196,96,${.7 * sun.a})`); g.addColorStop(.4, `rgba(255,178,90,${.42 * sun.a})`); g.addColorStop(1, 'rgba(255,214,160,0)');
      ctx.fillStyle = g; ctx.fillRect(sun.x - R, sun.y - R, R * 2, R * 2);
    }
    for (let lv = 0; lv < 4; lv++) {
      ctx.fillStyle = P.levels[lv];
      const lo = LO[lv], hi = HI[lv];
      for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
        const ii = r * cols + c, v = vals[ii];
        if (v < lo || v >= hi) continue;
        let ch = ovrStamp[ii] === frameId ? ovrChar[ii] : RAMP[Math.min(len - 1, Math.max(1, Math.floor(v * len)))];
        if (lens && Math.random() < .05 && Math.hypot(c * cw - M.x, r * chH - M.y) < 60) ch = GLITCH[(Math.random() * GLITCH.length) | 0];
        ctx.fillText(ch, c * cw, r * chH);
      }
    }
    for (let k = 0; k < accents.length; k += 2) {
      const i = accents[k], c = i % cols, r = (i / cols) | 0, v = vals[i];
      if (v < .03) continue;
      ctx.fillStyle = accents[k + 1];
      ctx.fillText(ovrStamp[i] === frameId ? ovrChar[i] : RAMP[Math.min(len - 1, Math.max(1, Math.floor(v * len)))], c * cw, r * chH);
    }
  }

  resize();
  return {
    resize,
    render(y, t) { lastY = y; lastT = t; compute(y, t); draw(); },
    redraw() { compute(lastY, lastT); draw(); },
    ripple(x, y, t) { ripples.push({ x, y, t0: t }); },
    setTheme(name) { P = PALETTE[name] || PALETTE.dark; },
  };
}
