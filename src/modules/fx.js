// 픽셀 색종이 (canvas-confetti) — 네모 조각만, 사이트 팔레트로
import confetti from 'canvas-confetti';
import { REDUCE } from '../lib/util.js';

const COLORS = ['#c6f432', '#7d6bff', '#4c7dff', '#eceef8'];

export function burst(el, opts = {}) {
  if (REDUCE) return;
  let x = .5, y = .5;
  if (el) { const r = el.getBoundingClientRect(); x = (r.left + r.width / 2) / innerWidth; y = (r.top + r.height / 2) / innerHeight; }
  confetti({
    particleCount: opts.count || 60, spread: opts.spread || 70, startVelocity: opts.velocity || 32,
    origin: { x, y }, colors: opts.colors || COLORS, shapes: ['square'], scalar: .9, ticks: 160, gravity: 1.1,
    disableForReducedMotion: true, zIndex: 150,
  });
}
