// lib.js (copy of sfx_guns/lib.js): helpers for the sfx_guns / sfx_impacts plan videos (copied + adapted from tester_build world/wfx.js,
// combat/combat.js and sfx_guns/sfx_guns.js; the live NewCrossHair + InkHit number looks from the 10-27/10-28 captures).
// Every helper is a pure function of its inputs (no clocks, no Math.random).
import * as M from "../mk.js";
const { W, H, C, clamp, lerp, u01 } = M;
const K = M.K;
const oc = M.ease.outCubic;
export const GREY = "#9aa0b4", IMMUNE = "#b0bac6", INKRED = "#ff3a3a", GOLD = C.gold;

// ---------- camera over a still: image point (fx,fy) lands on screen (sx,sy) at zoom z. flip mirrors the still and
// p(x, y) then takes MIRRORED image coordinates (x measured from the mirrored image's left edge). ----------
export function camera(key, t, { z = 1.08, fx = 960, fy = 540, sx = 960, sy = 540, drift = 4, flip = false, shake = [] } = {}) {
  const im = M.img(key);
  const sh = M.shakeOffset(t, shake);
  let ox = sx - fx * z + Math.sin(t * 0.21) * drift + sh.x;
  let oy = sy - fy * z + Math.cos(t * 0.17) * drift * 0.5 + sh.y;
  const fit = (o, span) => { const lo = span - span * z; return lo > 0 ? lo / 2 : clamp(o, lo, 0); };
  ox = fit(ox, W); oy = fit(oy, H);
  return {
    z, ox, oy,
    p: (x, y) => [ox + x * z, oy + y * z],
    draw(g, { alpha = 1 } = {}) {
      if (!im) return; g.save(); g.globalAlpha *= alpha; g.translate(ox, oy);
      if (flip) { g.translate(W * z, 0); g.scale(-z, z); } else g.scale(z, z);
      g.drawImage(im, 0, 0, W, H); g.restore();
    },
  };
}
// full-screen image, cross-faded (for captured frame sequences)
export function full(g, key, alpha = 1, { z = 1, fx = 960, fy = 540 } = {}) {
  const im = M.img(key); if (!im || alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.drawImage(im, fx - fx * z, fy - fy * z, W * z, H * z); g.restore();
}

// ---------- characters ----------
// enemy: M.squidkid in the enemy ink with a front-facing face (ink hair + eyes), optional gun and a white hit flash.
// (x, y) is the squidkid origin; feet at y + 58 s.
export function enemy(g, x, y, s, { alpha = 1, lean = 0, flash = 0, flashColor = "#fff", gun = false, color = C.enemy, swell = 1 } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha = alpha * 0.32; g.beginPath(); g.ellipse(x, y + 58 * s, 46 * s, 9 * s, 0, 0, Math.PI * 2); g.fillStyle = "#0b1033"; g.fill(); g.restore();
  g.save();
  if (swell !== 1) { g.translate(x, y + 58 * s); g.scale(swell, swell); g.translate(-x, -(y + 58 * s)); }
  M.squidkid(g, x, y, s, color, { alpha, lean });
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(lean); g.scale(s, s);
  g.fillStyle = color;
  g.beginPath(); g.moveTo(-37, -114); g.bezierCurveTo(-44, -170, 44, -170, 37, -114); g.quadraticCurveTo(0, -134, -37, -114); g.fill();
  M.rrect(g, -46, -136, 15, 56, 7.5); g.fill(); M.rrect(g, 31, -136, 15, 56, 7.5); g.fill();
  g.fillStyle = "rgba(255,255,255,0.4)"; M.rrect(g, -18, -152, 20, 8, 4); g.fill();
  g.fillStyle = "#171a2e"; g.beginPath(); g.ellipse(-13, -95, 5.5, 8.5, 0, 0, Math.PI * 2); g.fill(); g.beginPath(); g.ellipse(13, -95, 5.5, 8.5, 0, 0, Math.PI * 2); g.fill();
  if (gun) { g.fillStyle = "#2a2d40"; M.rrect(g, 24, -46, 36, 20, 6); g.fill(); g.fillStyle = color; M.rrect(g, 52, -42, 12, 12, 4); g.fill(); }
  if (flash > 0) {
    g.globalAlpha *= clamp(flash, 0, 1); g.fillStyle = flashColor;
    M.rrect(g, -38, -166, 76, 108, 30); g.fill(); M.rrect(g, -40, -70, 80, 90, 22); g.fill(); M.rrect(g, -36, 18, 30, 40, 10); g.fill(); M.rrect(g, 6, 18, 30, 40, 10); g.fill();
  }
  g.restore(); g.restore();
}
export const chestOf = (x, y, s) => [x, y - 25 * s];
export const headOf = (x, y, s) => [x, y - 105 * s];
export const shoulderOf = (x, y, s) => [x - 50 * s, y - 62 * s];   // the enemy's screen-left shoulder

// ---------- effects ----------
export function muzzle(g, t, ts, x, y, color = C.ally, big = 1) {
  const d = t - ts; if (d < 0 || d > 0.07) return;
  const u = d / 0.07; M.glow(g, x, y, 54 * big, color, 0.85 * (1 - u)); M.dot(g, x, y, 11 * big * (1 - u), "#fff", 0.9);
}
// a fired round: streak from (ax, ay) to (bx, by) over [ts, ts + travel]
export function round(g, t, ts, travel, ax, ay, bx, by, { color = C.ally, width = 10, len = 0.6, big = 1 } = {}) {
  if (t < ts || t > ts + travel + 0.02) return;
  muzzle(g, t, ts, ax, ay, color, big);
  streak(g, ax, ay, bx, by, (t - ts) / travel, color, { width, len });
}
// an ink round's streak with a white core (reads on orange floors too)
export function streak(g, ax, ay, bx, by, u, color, { width = 10, len = 0.6 } = {}) {
  if (u <= 0 || u > 1.05) return;
  M.shot(g, ax, ay, bx, by, u, color, { width, len });
  const h = clamp(u, 0, 1), tl = clamp(u - len * 0.7, 0, 1);
  g.save(); g.strokeStyle = "rgba(255,255,255,0.85)"; g.lineWidth = Math.max(2, width * 0.28); g.lineCap = "round";
  g.beginPath(); g.moveTo(lerp(ax, bx, tl), lerp(ay, by, tl)); g.lineTo(lerp(ax, bx, h), lerp(ay, by, h)); g.stroke(); g.restore();
}
// a splat that lands at tl and stays (squash < 1 = lying on the floor)
export function splat(g, t, tl, x, y, r, { color = C.ally, seed = 1, squash = 0.36, drops = 4, alpha = 0.95, burst = true, rot = 0 } = {}) {
  const dt = t - tl; if (dt < 0) return;
  M.inkSplat(g, x, y, r, color, { seed, grow: K.land(dt, K.Presets.Splat, 1).s, squash, drops, alpha, rot });
  if (burst) M.burst(g, t, tl, x, y - 4, { n: 7, speed: 260 + r * 3, life: 0.35, size: Math.max(3, r * 0.16), color, seed: seed + 7, gravity: 1100, spread: 2.4 });
}
// annotation chip (white) with a leader line
export function chip(g, s, x, y, { fill = "#ffffff", color = C.ink, size = 26, alpha = 1, h = 44, align = "center" } = {}) {
  if (alpha <= 0) return 0;
  g.save(); g.font = `${size}px ${M.FONT}`; const w = g.measureText(s).width + 30; g.restore();
  const x0 = align === "center" ? x - w / 2 : align === "left" ? x : x - w;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - h / 2, w, h, 12); g.fillStyle = fill; g.fill(); g.restore();
  M.text(g, s, x0 + w / 2, y + 1, { size, color, alpha });
  return w;
}
export function leader(g, x0, y0, x1, y1, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 3;
  g.beginPath(); g.moveTo(x0, y0); g.lineTo(x1, y1); g.stroke(); M.dot(g, x1, y1, 5, "#fff"); g.restore();
}
// short dark dip between cuts
export function dip(g, t, cuts, w = 0.16) {
  let a = 0; for (const c of cuts) a = Math.max(a, 1 - Math.abs(t - c) / w);
  if (a > 0) { g.fillStyle = `rgba(4,6,16,${0.9 * a})`; g.fillRect(0, 0, W, H); }
}
// a keycap with a label beside it (bottom-centre hint row)
export function keyHint(g, key, label, pressed, x, y, { size = 64, alpha = 1 } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha;
  M.keycap(g, key, x, y, { size, pressed });
  M.text(g, label, x + size * 0.5 + 14, y + 4, { size: 28, align: "left", color: "#fff", stroke: 7 });
  g.restore();
}

// ---------- NewCrossHair (the live crosshair since 10-27): a small ring + centre dot, four diagonal spread lines,
// the ink arc on the right. hit = white snap-in, head = gold flash + dot pop, splat = the lines close into a red
// diamond round the ring and a ring of your ink flies out, immune = grey lines. ----------
export function xhair(g, x, y, { spread = 1, hit = 0, head = 0, splat = 0, immune = 0, ink = 1, inkFlash = 0, alpha = 1, charge = -1, lines = 1 } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.lineCap = "round";
  const outline = (draw, w, col) => { g.strokeStyle = "rgba(14,16,34,0.55)"; g.lineWidth = w + 3; draw(); g.stroke(); g.strokeStyle = col; g.lineWidth = w; draw(); g.stroke(); };
  const ringCol = splat > 0.05 ? INKRED : head > 0.05 ? GOLD : "#ffffff";
  outline(() => { g.beginPath(); g.arc(x, y, 19, 0, Math.PI * 2); }, 2.6 + 1.6 * Math.max(hit, head), ringCol);
  M.dot(g, x, y, 3.6 + 3 * head, "rgba(14,16,34,0.5)"); M.dot(g, x, y, 3 + 3 * head, splat > 0.05 ? INKRED : head > 0.05 ? GOLD : "#fff");
  // charge ring (sniper / splatling): a lime arc filling round the ring
  if (charge >= 0) {
    g.strokeStyle = "rgba(14,16,34,0.5)"; g.lineWidth = 9; g.beginPath(); g.arc(x, y, 27, 0, Math.PI * 2); g.stroke();
    if (charge > 0) { g.strokeStyle = charge >= 1 ? "#ffffff" : C.lime; g.lineWidth = 6; g.beginPath(); g.arc(x, y, 27, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * clamp(charge, 0, 1)); g.stroke(); }
  }
  // spread lines (diagonals)
  const lineCol = splat > 0.05 ? INKRED : immune > 0.05 ? IMMUNE : head > 0.05 ? GOLD : "#ffffff";
  const d = splat > 0.05 ? lerp(46, 40, splat) : (30 + 34 * spread) * lines - 12 * Math.max(hit, head, immune);
  const L = splat > 0.05 ? 24 : 16 * lines;
  if (lines > 0.02) for (let i = 0; i < 4; i++) {
    const a = Math.PI / 4 + i * Math.PI / 2, ca = Math.cos(a), sa = Math.sin(a);
    if (splat > 0.05) { // diamond: each line turns to run along the diamond's edge
      const cx = x + ca * d, cy = y + sa * d, ta = a + Math.PI / 2;
      outline(() => { g.beginPath(); g.moveTo(cx - Math.cos(ta) * L / 2, cy - Math.sin(ta) * L / 2); g.lineTo(cx + Math.cos(ta) * L / 2, cy + Math.sin(ta) * L / 2); }, 4.5, lineCol);
    } else outline(() => { g.beginPath(); g.moveTo(x + ca * d, y + sa * d); g.lineTo(x + ca * (d + L), y + sa * (d + L)); }, 3.2 + 1.5 * Math.max(hit, head, immune), lineCol);
  }
  // ink arc on the right
  const a0 = -0.62, a1 = 0.62, R = 33;
  g.strokeStyle = "rgba(14,16,34,0.85)"; g.lineWidth = 9; g.beginPath(); g.arc(x, y, R, a0, a1); g.stroke();
  if (inkFlash > 0) { g.strokeStyle = M.hexA(INKRED, inkFlash); g.lineWidth = 9; g.beginPath(); g.arc(x, y, R, a0, a1); g.stroke(); }
  if (ink > 0.01) { g.strokeStyle = C.lime; g.lineWidth = 5; g.beginPath(); g.arc(x, y, R, a1 - (a1 - a0) * clamp(ink, 0, 1), a1); g.stroke(); }
  g.restore();
  // your splat: a ring of your ink flies out
  if (splat > 0) { const u = 1 - splat; M.ring(g, x, y, 26 + 70 * oc(u), { lw: 8 * splat + 1, color: C.lime, alpha: splat * 0.9 }); }
}

// ---------- live "Ink" hit number (InkHit): red FredokaOne number beside the enemy's screen-left shoulder, counting
// up to the running total with a punch; red teardrop shards (3 body / 4 head / 5 splat). ----------
function shard(g, x, y, a, len, w, alpha) {
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(a);
  g.beginPath(); g.moveTo(len, 0); g.quadraticCurveTo(len * 0.25, -w, 0, -w * 0.55); g.arc(0, 0, w * 0.55, -Math.PI / 2, Math.PI / 2, true); g.quadraticCurveTo(len * 0.25, w, len, 0); g.closePath();
  g.fillStyle = INKRED; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(40,6,10,0.8)"; g.stroke(); g.restore();
}
// hits: [{ t, dmg, head?, kill? }] sorted; (sx, sy) where the number sits (right edge), (ox, oy) the shards' origin
export function hitNumber(g, t, hits, sx, sy, ox, oy, { size = 46, hold = 2.0, seed = 1 } = {}) {
  let total = 0, prev = 0, last = null;
  for (const h of hits) { if (t < h.t) break; prev = total; total += h.dmg; last = h; }
  if (!last) return;
  const age = t - last.t; if (age > hold + 0.45) return;
  const shown = Math.round(lerp(prev, total, clamp(age / 0.14, 0, 1)));
  const fade = 1 - u01(age, hold, hold + 0.45);
  const sc = K.punch(age, 1.3, 1) * (last.kill ? lerp(1, 0.8, u01(age, 0.5, 1.0)) : 1);
  g.save(); g.translate(sx, sy); g.scale(sc, sc);
  M.text(g, String(shown), 0, 0, { size, align: "right", color: INKRED, stroke: 10, strokeColor: "#1a0508", alpha: fade });
  g.restore();
  // shards from the latest hit
  for (const h of hits) {
    const d = t - h.t; if (d < 0 || d > 0.5) continue;
    const n = h.kill ? 5 : h.head ? 4 : 3, R = M.rand(seed + Math.round(h.t * 100));
    for (let i = 0; i < n; i++) {
      const a = -Math.PI / 2 + (i - (n - 1) / 2) * 0.9 + (R() - 0.5) * 0.4, dist = 18 + 70 * oc(clamp(d / 0.35, 0, 1));
      shard(g, ox + Math.cos(a) * dist, oy + Math.sin(a) * dist, a, 22 * (1 - d * 0.8), 7 * (1 - d), 1 - u01(d, 0.25, 0.5));
    }
  }
}
// grey sparks for a blocked (immune) hit, white ones for a body hit
export function sparks(g, t, h, x, y, { color = "#fff", seed = 1, n = 9 } = {}) { M.burst(g, t, h, x, y, { kind: "spark", n, speed: 480, life: 0.24, size: 8, color, seed, gravity: 300 }); }
