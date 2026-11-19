// fxb.js — helpers for the gameplay SFX plan videos sfx_abilities + sfx_movement (agent B, 2026-10-30).
// Copied from reference/tester_build/preview/abilities/fx.js and world/wfx.js, plus: a posable stand-in kid (back view,
// same blocks as M.squidkid, with arms), a squid, the live emote wheel (EmoteConfig.Wheel), the live NewCrossHair ink
// arc, the live HP bar and a key-press hint. Every function is a pure function of its inputs (no Date / Math.random).
import * as M from "../mk.js";
const { W, H, C } = M;
export const SKIN = "#e2bf98";
export const LEGS = "#3a3d52";

// ---------- camera over a still: source pixel (fx,fy) lands on screen (sx,sy) at zoom z; optional mirror + shake ----
export function camera(key, t, { z = 1.06, fx = 960, fy = 540, sx = 960, sy = 540, drift = 6, flip = false, shake = [] } = {}) {
  const im = M.img(key);
  let ox = sx - (flip ? W - fx : fx) * z + Math.sin(t * 0.21) * drift;
  let oy = sy - fy * z + Math.cos(t * 0.17) * drift * 0.5;
  const fit = (o, span) => { const lo = span - span * z, hi = 0; return lo > hi ? (span - span * z) / 2 : M.clamp(o, lo, hi); };
  ox = fit(ox, W); oy = fit(oy, H);
  const sh = M.shakeOffset(t, shake);
  const c = {
    z, ox: ox + sh.x, oy: oy + sh.y, flip,
    p(x, y) { return [c.ox + (flip ? W - x : x) * z, c.oy + y * z]; },
    draw(g, { blur = 0, dark = 0 } = {}) {
      if (!im) return; g.save(); if (blur) g.filter = `blur(${blur}px)`;
      if (flip) { g.translate(c.ox + W * z, c.oy); g.scale(-z, z); } else { g.translate(c.ox, c.oy); g.scale(z, z); }
      g.drawImage(im, 0, 0, W, H); g.restore();
      if (dark) { g.fillStyle = `rgba(6,8,20,${dark})`; g.fillRect(0, 0, W, H); }
    },
  };
  return c;
}

// ---------- ground plane (rough perspective fitted to the arena stills) ----------
const HZ = 375, FOC = 1100, KPS = 0.085;
export const ppsAt = (cam, gy) => KPS * (gy - HZ) * cam.z;           // screen px per stud at source row gy
export const kidScale = (gy, z) => 0.002125 * (gy - HZ) * z;         // stand-in kid scale (5.2 studs tall) at source row gy
export function ground(cam, gx, gy, studs) {
  const [cx, cy] = cam.p(gx, gy); const pps = ppsAt(cam, gy); const sq = (gy - HZ) / FOC;
  return { cx, cy, rx: studs * pps, ry: studs * pps * sq, pps, sq };
}
export function ellipsePath(g, e, k = 1) { g.beginPath(); g.ellipse(e.cx, e.cy, Math.max(0.1, e.rx * k), Math.max(0.1, e.ry * k), 0, 0, Math.PI * 2); }
export function mixHex(a, b, u) {
  const pa = parseInt(a.slice(1), 16), pb = parseInt(b.slice(1), 16);
  const ch = (s) => Math.round((((pa >> s) & 255) * (1 - u)) + (((pb >> s) & 255) * u));
  return `rgb(${ch(16)},${ch(8)},${ch(0)})`;
}

// ---------- the posable stand-in kid (back view). Feet at (x, feetY); s = 1 is 208 px tall (as M.squidkid). ----------
// arm = [a, e]: upper arm angle a (0 = hanging down, PI/2 = straight out sideways, PI = straight up) + elbow bend e.
export const REST = { armL: [0.1, 0.06], armR: [0.1, 0.06], legL: 0, legR: 0, hop: 0, lean: 0, squashY: 1, reach: 1 };
export function blendPose(a, b, w) {
  const o = {};
  for (const k of Object.keys(REST)) {
    const va = a[k] ?? REST[k], vb = b[k] ?? REST[k];
    o[k] = Array.isArray(va) ? [M.lerp(va[0], vb[0], w), M.lerp(va[1], vb[1], w)] : M.lerp(va, vb, w);
  }
  return o;
}
function arm(g, side, [a, e], reach = 1) {
  const sx = side * 50, sy = -120, L1 = 40 * reach, L2 = 38 * reach;
  const ex = sx + side * Math.sin(a) * L1, ey = sy + Math.cos(a) * L1;
  const hx = ex + side * Math.sin(a + e) * L2, hy = ey + Math.cos(a + e) * L2;
  g.lineCap = "round"; g.lineJoin = "round";
  g.strokeStyle = "rgba(10,12,30,0.35)"; g.lineWidth = 27; g.beginPath(); g.moveTo(sx, sy); g.lineTo(ex, ey); g.lineTo(hx, hy); g.stroke();
  g.strokeStyle = SKIN; g.lineWidth = 23; g.beginPath(); g.moveTo(sx, sy); g.lineTo(ex, ey); g.lineTo(hx, hy); g.stroke();
  g.strokeStyle = "#e8e8ee"; g.lineWidth = 25; g.beginPath(); g.moveTo(sx, sy); g.lineTo(sx + side * Math.sin(a) * 16, sy + Math.cos(a) * 16); g.stroke(); // sleeve
}
export function kid(g, x, feetY, s, color, o = {}) {
  const p = { ...REST, ...o };
  const { alpha = 1, shadow = 1, flash = 0, flashColor = "#ffffff" } = o;
  if (alpha <= 0 || s <= 0) return;
  g.save(); g.globalAlpha *= alpha;
  if (shadow > 0) {
    const k = 1 - Math.min(0.6, p.hop / 260);
    g.save(); g.globalAlpha *= 0.35 * shadow * k; g.beginPath(); g.ellipse(x, feetY + 2 * s, 50 * s * k, 13 * s * k, 0, 0, Math.PI * 2); g.fillStyle = "#0a0c1e"; g.fill(); g.restore();
  }
  g.translate(x, feetY - p.hop * s); g.rotate(p.lean); g.scale(s, s * p.squashY);
  M.rrect(g, -36, -40 - p.legL, 30, 40 + p.legL * 0.2, 10); g.fillStyle = LEGS; g.fill();
  M.rrect(g, 6, -40 - p.legR, 30, 40 + p.legR * 0.2, 10); g.fill();
  M.rrect(g, -40, -128, 80, 90, 22); g.fillStyle = "#e8e8ee"; g.fill();
  M.rrect(g, -26, -120, 52, 64, 14); g.fillStyle = color; g.fill();
  M.rrect(g, -20, -114, 14, 50, 7); g.fillStyle = "rgba(255,255,255,0.45)"; g.fill();
  arm(g, -1, p.armL, p.reach); arm(g, 1, p.armR, p.reach);
  M.rrect(g, -34, -208, 68, 90, 30); g.fillStyle = "#f2d6b3"; g.fill();
  M.rrect(g, -34, -208, 68, 36, 18); g.fillStyle = "#3a2a22"; g.fill();   // hair, seen from behind
  if (flash > 0) {
    g.globalAlpha *= flash; g.fillStyle = flashColor;
    M.rrect(g, -40, -128, 80, 90, 22); g.fill(); M.rrect(g, -34, -208, 68, 90, 30); g.fill();
    M.rrect(g, -36, -40, 72, 40, 10); g.fill();
  }
  g.restore();
}
// a walk cycle pose at phase ph (radians), one step every PI
export function walkPose(ph, amp = 1) {
  const s = Math.sin(ph);
  return { legL: Math.max(0, s) * 14 * amp, legR: Math.max(0, -s) * 14 * amp, hop: Math.abs(Math.cos(ph)) * 5 * amp,
    armL: [0.12 + 0.32 * s * amp, 0.25], armR: [0.12 - 0.32 * s * amp, 0.25], lean: 0.03 * s * amp };
}

// ---------- squid (side view, nose to the right). s ~ 1 is about 90 px long ----------
export function squid(g, x, y, s, color, { rot = 0, alpha = 1, flipX = false } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(rot); g.scale(flipX ? -s : s, s);
  // tentacles
  g.fillStyle = M.shade(color, -0.12);
  for (const k of [-1, 0, 1]) { g.beginPath(); g.moveTo(-18, k * 6 - 4); g.quadraticCurveTo(-40, k * 12, -52, k * 15); g.quadraticCurveTo(-38, k * 9 + 3, -18, k * 6 + 4); g.fill(); }
  // mantle
  g.beginPath(); g.moveTo(44, 0); g.quadraticCurveTo(26, -24, -6, -15); g.quadraticCurveTo(-24, -10, -24, 0); g.quadraticCurveTo(-24, 10, -6, 15); g.quadraticCurveTo(26, 24, 44, 0); g.closePath();
  g.fillStyle = color; g.fill(); g.lineWidth = 3; g.strokeStyle = M.shade(color, -0.35); g.stroke();
  // fins
  g.beginPath(); g.moveTo(34, -6); g.lineTo(50, -20); g.lineTo(42, 0); g.lineTo(50, 20); g.lineTo(34, 6); g.closePath(); g.fillStyle = color; g.fill(); g.stroke();
  // gloss + eye
  g.beginPath(); g.ellipse(14, -8, 14, 4, -0.15, 0, Math.PI * 2); g.fillStyle = "rgba(255,255,255,0.45)"; g.fill();
  M.dot(g, 0, -3, 6.5, "#fff"); M.dot(g, 2, -3, 3.4, C.ink);
  g.restore();
}

// ---------- ink jet column (Tidal Slam rise), deterministic spray, ground shockwave (fx.js) ----------
export function inkJet(g, t, x, topY, baseY, w, color, a = 1) {
  if (a <= 0 || baseY - topY < 6) return;
  g.save(); g.globalAlpha *= a;
  const n = 18, L = [], R = [];
  for (let i = 0; i <= n; i++) {
    const u = i / n, y = M.lerp(baseY, topY, u);
    const ww = w * (1.3 - 0.65 * u) * (1 + 0.14 * Math.sin(t * 31 + u * 11));
    const off = Math.sin(t * 13 + u * 6) * w * 0.12 * u;
    L.push([x - ww / 2 + off, y]); R.push([x + ww / 2 + off, y]);
  }
  g.beginPath(); g.moveTo(L[0][0], L[0][1]); for (const p of L) g.lineTo(p[0], p[1]); for (let i = R.length - 1; i >= 0; i--) g.lineTo(R[i][0], R[i][1]); g.closePath();
  const lg = g.createLinearGradient(x - w, 0, x + w, 0);
  lg.addColorStop(0, M.shade(color, -0.35)); lg.addColorStop(0.42, M.shade(color, 0.25)); lg.addColorStop(0.58, M.shade(color, 0.1)); lg.addColorStop(1, M.shade(color, -0.35));
  g.fillStyle = lg; g.fill();
  g.beginPath(); g.ellipse(x, baseY, w * 1.5, w * 0.4, 0, 0, Math.PI * 2); g.fillStyle = color; g.fill();
  g.restore();
}
export function spray(g, t, t0, t1, rate, emit, { seed = 1, life = 0.6, speed = 300, gravity = 1500, size = 6, color = "#fff", spread = Math.PI, dir = -Math.PI / 2, alpha = 1 } = {}) {
  const R = M.rand(seed); const n = Math.max(0, Math.floor((t1 - t0) * rate));
  g.save();
  for (let i = 0; i < n; i++) {
    const tb = t0 + i / rate, a = dir + (R() - 0.5) * spread, v = speed * (0.5 + R() * 0.7), L = life * (0.6 + R() * 0.6), s = size * (0.6 + R() * 0.7), j = R();
    const dt = t - tb; if (dt < 0 || dt > L) continue;
    const [ex, ey] = emit(tb, j);
    const px = ex + Math.cos(a) * v * dt, py = ey + Math.sin(a) * v * dt + 0.5 * gravity * dt * dt;
    M.dot(g, px, py, s * (1 - 0.4 * dt / L), color, alpha * (1 - (dt / L) ** 2));
  }
  g.restore();
}
export function shockwave(g, t, t0, e, color, { dur = 0.6, lw = 26 } = {}) {
  const u = (t - t0) / dur; if (u < 0 || u > 1) return; const k = 0.08 + 0.92 * M.ease.outCubic(u);
  g.save(); g.globalAlpha = (1 - u) * (1 - u * 0.3);
  ellipsePath(g, e, k); g.lineWidth = lw * (1 - u) + 4; g.strokeStyle = color; g.stroke();
  ellipsePath(g, e, k * 0.97); g.lineWidth = 3; g.strokeStyle = "rgba(255,255,255,0.7)"; g.stroke();
  g.restore();
}
// expanding ripple rings (water / ink surface) since t0
export function ripples(g, t, t0, x, y, { n = 3, gap = 0.18, dur = 0.9, r0 = 10, r1 = 120, sq = 0.28, color = "#ffffff", lw = 5, alpha = 0.9 } = {}) {
  for (let k = 0; k < n; k++) {
    const u = (t - t0 - k * gap) / dur; if (u < 0 || u > 1) continue;
    const r = M.lerp(r0, r1, M.ease.outCubic(u));
    g.save(); g.globalAlpha *= alpha * (1 - u); g.beginPath(); g.ellipse(x, y, r, r * sq, 0, 0, Math.PI * 2); g.lineWidth = lw * (1 - u) + 1; g.strokeStyle = color; g.stroke(); g.restore();
  }
}
export function puff(g, x, y, r, a, color = "235,242,255") {
  if (a <= 0 || r <= 0) return;
  const rg = g.createRadialGradient(x - r * 0.25, y - r * 0.3, r * 0.1, x, y, r);
  rg.addColorStop(0, `rgba(${color},${a})`); rg.addColorStop(0.6, `rgba(${color},${a * 0.55})`); rg.addColorStop(1, `rgba(${color},0)`);
  g.fillStyle = rg; g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill();
}

// ---------- Ink Tempest cloud (fx.js), with a white flash amount ----------
const PUFFS = [[-150, 10, 62], [-85, -28, 78], [0, -48, 92], [92, -26, 80], [160, 12, 60], [-40, 18, 70], [60, 20, 72], [-110, 34, 52], [120, 36, 52]];
export function cloud(g, t, x, y, s, color, form, flash = 0) {
  g.save();
  PUFFS.forEach(([dx, dy, r], i) => {
    const u = M.clamp((form - i * 0.07) / 0.35, 0, 1); if (u <= 0) return;
    const k = M.ease.outBack(u, 2.2); const bob = Math.sin(t * 1.7 + i) * 3 * s;
    const px = x + dx * s, py = y + dy * s + bob, pr = r * s * k;
    const rg = g.createRadialGradient(px - pr * 0.35, py - pr * 0.45, pr * 0.1, px, py, pr);
    rg.addColorStop(0, M.shade(color, 0.55)); rg.addColorStop(0.45, color); rg.addColorStop(1, M.shade(color, -0.3));
    g.beginPath(); g.arc(px, py, pr, 0, Math.PI * 2); g.fillStyle = rg; g.fill();
    if (flash > 0) { g.save(); g.globalAlpha *= flash * 0.85; g.fillStyle = "#fffbe8"; g.fill(); g.restore(); }
  });
  g.restore();
}

// ---------- grenade (fx.js look, no red light: the fuse is a soft ink pulse of the band) ----------
export function grenade(g, x, y, s, rot, color, pulse = 0) {
  g.save(); g.translate(x, y); g.rotate(rot); const k = 1 + 0.08 * pulse; g.scale(k, 1 / k);
  g.shadowColor = "rgba(0,0,0,0.35)"; g.shadowBlur = 6;
  M.rrect(g, -0.42 * s, -0.5 * s, 0.84 * s, 1.0 * s, 0.3 * s); g.fillStyle = "#2b2e44"; g.fill(); g.shadowBlur = 0;
  g.lineWidth = Math.max(2, s * 0.07); g.strokeStyle = "#fff"; g.stroke();
  M.rrect(g, -0.42 * s, -0.12 * s, 0.84 * s, 0.3 * s, 0.06 * s); g.fillStyle = pulse > 0 ? M.shade(color, 0.35 * pulse) : color; g.fill();
  M.rrect(g, -0.18 * s, -0.72 * s, 0.36 * s, 0.26 * s, 0.08 * s); g.fillStyle = "#e9ebf3"; g.fill();
  g.restore();
  if (pulse > 0) M.glow(g, x, y, s * 1.3, color, 0.45 * pulse);
}

// ---------- key-press hint: a keycap + a word, under the header (annotation, not HUD) ----------
export function keyHint(g, t, key, word, presses, { x = 64, y = 262, a = 1, wide = false } = {}) {
  if (a <= 0) return;
  let pressed = 0; for (const p of presses) pressed = Math.max(pressed, M.pulse(t, p - 0.04, 0.24));
  const lit = presses.some((p) => t >= p - 0.04 && t < p + 0.5);
  g.save(); g.globalAlpha *= a;
  const size = 58, kw = wide ? 120 : size;
  g.font = `28px ${M.FONT}`; const tw = word ? g.measureText(word).width : 0;
  M.panel(g, x - 12, y - 42, kw + tw + (word ? 46 : 24), 84, { r: 22, fill: "rgba(12,14,30,0.72)", line: lit ? M.hexA(C.lime, 0.8) : "rgba(255,255,255,0.18)", lw: 2 });
  if (wide) { // wide cap (SHIFT / SPACE)
    const d = 6 * (1 - pressed);
    M.rrect(g, x, y - size / 2 + 6, kw, size, 13); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
    M.rrect(g, x, y - size / 2 + (6 - d), kw, size, 13); g.fillStyle = lit ? C.lime : "#fff"; g.fill();
    M.text(g, key, x + kw / 2, y + (6 - d) + 1, { size: 22, color: C.ink });
  } else M.keycap(g, key, x + size / 2, y, { size, pressed, color: lit ? C.lime : "#fff" });
  if (word) M.text(g, word, x + kw + 18, y + 2, { size: 28, align: "left", color: lit ? "#fff" : "rgba(255,255,255,0.8)" });
  g.restore();
}

// ---------- the live emote wheel (EmoteConfig.Wheel, 1920x1080 design px) ----------
export const EMOTES = ["Wave", "Cheer", "Dance", "Point", "Laugh", "Salute"];
export function emoteOption(g, x, y, i, { picked = 0, focus = 0, k = 1 } = {}) {
  const w = 150 * k, h = 64 * k;
  g.save();
  M.rrect(g, x - w / 2, y - h / 2, w, h, 18 * k);
  g.fillStyle = picked > 0 ? `rgba(30,30,30,${0.8 + 0.1 * picked})` : "rgba(0,0,0,0.8)"; g.fill();
  g.lineWidth = M.lerp(2, 4, picked) * k; g.strokeStyle = picked > 0 ? `rgba(255,255,255,${0.7 + 0.3 * picked})` : focus > 0 ? `rgba(255,255,255,${0.55 * focus + 0.45})` : "rgba(110,110,110,0.7)"; g.stroke();
  g.font = `${24 * k}px ${M.FONT}`; const nw = g.measureText(EMOTES[i]).width; const cw = 26 * k, gap = 10 * k; const x0 = x - (cw + gap + nw) / 2;
  const lg = g.createLinearGradient(0, y - cw / 2, 0, y + cw / 2); lg.addColorStop(0, "#ffffff"); lg.addColorStop(1, "#dedaf0");
  M.rrect(g, x0, y - cw / 2, cw, cw, 4 * k); g.fillStyle = lg; g.fill(); g.lineWidth = 2 * k; g.strokeStyle = "#000"; g.stroke();
  M.text(g, String(i + 1), x0 + cw / 2, y + 1, { size: 16 * k, color: "#000" });
  M.text(g, EMOTES[i], x0 + cw + gap, y + 1, { size: 24 * k, align: "left", stroke: 5 * k, strokeColor: "#0a0712" });
  g.restore();
}
export function emoteWheel(g, cx, cy, { s = 1, a = 1, picked = -1, pickedA = 0, focus = -1 } = {}) {
  if (a <= 0) return;
  g.save(); g.globalAlpha *= a; g.translate(cx, cy); g.scale(s, s);
  g.beginPath(); g.arc(0, 0, 92, 0, Math.PI * 2); g.fillStyle = "rgba(0,0,0,0.8)"; g.fill(); g.lineWidth = 3; g.strokeStyle = "rgba(110,110,110,0.7)"; g.stroke();
  M.text(g, "Emote", 0, 2, { size: 30, stroke: 6, strokeColor: "#0a0712" });
  for (let i = 0; i < 6; i++) {
    const ang = -Math.PI / 2 + i * Math.PI / 3;
    emoteOption(g, Math.cos(ang) * 205, Math.sin(ang) * 175, i, { picked: i === picked ? pickedA : 0, focus: i === focus ? 1 : 0 });
  }
  g.restore();
}
// mouse cursor (white arrow)
export function cursor(g, x, y, press = 0, a = 1) {
  if (a <= 0) return;
  g.save(); g.globalAlpha *= a; g.translate(x, y); const s = 1.5 * (1 - 0.12 * press); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 26); g.lineTo(7, 20); g.lineTo(12, 31); g.lineTo(17, 29); g.lineTo(12, 18); g.lineTo(21, 18); g.closePath();
  g.fillStyle = "#fff"; g.fill(); g.lineWidth = 2; g.strokeStyle = C.ink; g.stroke(); g.restore();
}

// ---------- the live NewCrossHair: faint ring + dot, and the lime ink arc on the right (fill 0..1) ----------
export function inkCrosshair(g, x, y, { fill = 1, dim = 0, tilt = 0, k = 1 } = {}) {
  g.save(); g.translate(x, y); g.scale(k, k);
  const ra = 0.5 * (1 - 0.75 * dim);
  M.ring(g, 0, 0, 58, { lw: 3.5, color: "#ffffff", alpha: ra });
  M.dot(g, 0, 0, 8, "#ffffff", 0.95 * (1 - 0.7 * dim));
  g.rotate(tilt);
  const R = 113, a0 = -Math.PI / 4, a1 = Math.PI / 4, af = a1 - (a1 - a0) * M.clamp(fill, 0, 1);
  g.lineCap = "round";
  g.beginPath(); g.arc(0, 0, R, a0, a1); g.lineWidth = 19; g.strokeStyle = "#07060d"; g.stroke();
  g.beginPath(); g.arc(0, 0, R, a0, a1); g.lineWidth = 12; g.strokeStyle = "#2a2540"; g.stroke();
  if (fill > 0.005) {
    g.beginPath(); g.arc(0, 0, R, af, a1); g.lineWidth = 12; g.strokeStyle = "#b6f23a"; g.stroke();
    g.beginPath(); g.arc(0, 0, R - 1.5, af + 0.03, a1 - 0.03); g.lineWidth = 3; g.strokeStyle = "rgba(240,255,190,0.85)"; g.stroke();
  }
  g.restore();
}

// ---------- the live HP bar (Final HUD, bottom-left) ----------
export function hpBar(g, hp, max = 200, { x = 15, y = 973, w = 397, h = 47, pulse = 0 } = {}) {
  g.save();
  const k = 1 + 0.04 * pulse; g.translate(x, y + h / 2); g.scale(k, k); g.translate(-x, -(y + h / 2));
  M.rrect(g, x, y, w, h, h / 2); g.fillStyle = "rgba(18,20,36,0.85)"; g.fill();
  const fw = Math.max(h, w * M.clamp(hp / max, 0, 1));
  M.rrect(g, x, y, fw, h, h / 2); g.fillStyle = pulse > 0 ? mixHex("#b6f23a", "#ffffff", 0.35 * pulse) : "#b6f23a"; g.fill();
  M.rrect(g, x + 8, y + 6, fw - 16, 9, 4.5); g.fillStyle = "rgba(255,255,255,0.35)"; g.fill();
  M.rrect(g, x, y, w, h, h / 2); g.lineWidth = 3.5; g.strokeStyle = "#07060d"; g.stroke();
  M.text(g, `${Math.round(hp)} / ${max}`, x + 14, y + h / 2 + 1, { size: 26, align: "left", stroke: 6, strokeColor: "#07060d" });
  g.restore();
}

// ---------- small chip (fx.js) ----------
export function chip(g, x, y, label, { color = "#8d93a8", ink = C.ink, size = 26, alpha = 1, align = "left" } = {}) {
  g.save(); g.globalAlpha *= alpha; g.font = `${size}px ${M.FONT}`; const w = g.measureText(label).width + size * 1.1, h = size * 1.6;
  const x0 = align === "left" ? x : x - w / 2;
  M.rrect(g, x0, y - h / 2, w, h, h * 0.3); g.fillStyle = color; g.fill();
  M.text(g, label, x0 + w / 2, y + 1, { size, color: ink }); g.restore(); return w;
}
// a short dark dip between scenes
export function dips(g, t, cuts, half = 0.22) {
  let dip = 0; for (const c of cuts) dip = Math.max(dip, 1 - Math.abs(t - c) / half);
  if (dip > 0) { g.fillStyle = `rgba(6,8,20,${0.92 * dip})`; g.fillRect(0, 0, W, H); }
}
