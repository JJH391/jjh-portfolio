// 8비트 효과음 — Web Audio API로 직접 합성 (파일 없음). 기본은 꺼짐.
import { store } from '../lib/util.js';

const PRESETS = {
  hover: [[880, .03, 'square', .025]],
  click: [[520, .05, 'square', .05], [780, .05, 'square', .04, .04]],
  lock: [[660, .06, 'square', .05], [990, .09, 'square', .05, .06]],
  type: [[300 + Math.random() * 40, .02, 'square', .02]],
  draw: [[440, .06, 'square', .05], [660, .06, 'square', .05, .06], [880, .1, 'square', .05, .12]],
  rare: [[523, .07, 'square', .05], [659, .07, 'square', .05, .07], [784, .07, 'square', .05, .14], [1047, .18, 'square', .05, .21]],
  win: [[784, .08, 'square', .05], [1047, .16, 'square', .05, .08]],
  lose: [[330, .1, 'square', .05], [220, .18, 'square', .05, .1]],
  capture: [[300, .05, 'triangle', .07], [600, .05, 'triangle', .07, .05], [1200, .12, 'triangle', .06, .1]],
  open: [[200, .05, 'square', .04], [400, .05, 'square', .04, .05], [800, .06, 'square', .04, .1]],
  err: [[140, .14, 'sawtooth', .04]],
};

let ctx = null, on = store.get('jjh-sound') === 'on', lastHover = 0;
const listeners = new Set();

function ensure() {
  if (!ctx) { const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return null; ctx = new AC(); }
  if (ctx.state === 'suspended') ctx.resume();
  return ctx;
}

export const sound = {
  get on() { return on; },
  set(v) { on = v; store.set('jjh-sound', v ? 'on' : 'off'); if (v) ensure(); listeners.forEach(f => f(on)); if (v) this.play('click'); },
  toggle() { this.set(!on); },
  onChange(f) { listeners.add(f); f(on); },
  play(name) {
    if (!on) return;
    if (name === 'hover') { const n = performance.now(); if (n - lastHover < 70) return; lastHover = n; }
    const ac = ensure(); if (!ac) return;
    const t0 = ac.currentTime;
    (PRESETS[name] || PRESETS.click).forEach(([f, dur, type, vol, delay = 0]) => {
      const o = ac.createOscillator(), g = ac.createGain();
      o.type = type; o.frequency.setValueAtTime(name === 'type' ? f + Math.random() * 60 : f, t0 + delay);
      g.gain.setValueAtTime(vol, t0 + delay);
      g.gain.exponentialRampToValueAtTime(.0001, t0 + delay + dur);
      o.connect(g).connect(ac.destination);
      o.start(t0 + delay); o.stop(t0 + delay + dur + .02);
    });
  },
};
