// fx.js — helpers for the "abilities" mock-up video only (camera over a still, ground ellipses, danger zones,
// armored slammer, ink jet, cloud, grenade, rocket, swing arc, keycap cooldown). Pure functions of t.
import * as M from "../mk.js";
const { W, H, C } = M;
export const DANGER = "#ff5a2a";
export const GREY = "#8d93a8";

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
    draw(g) {
      if (!im) return; g.save();
      if (flip) { g.translate(c.ox + W * z, c.oy); g.scale(-z, z); } else { g.translate(c.ox, c.oy); g.scale(z, z); }
      g.drawImage(im, 0, 0, W, H); g.restore();
    },
  };
  return c;
}

// ---------- ground plane (rough perspective fitted to the arena stills) ----------
const HZ = 375, FOC = 1100, KPS = 0.085;
export const ppsAt = (cam, gy) => KPS * (gy - HZ) * cam.z;           // screen px per stud at source row gy
export function ground(cam, gx, gy, studs) {
  const [cx, cy] = cam.p(gx, gy); const pps = ppsAt(cam, gy); const sq = (gy - HZ) / FOC;
  return { cx, cy, rx: studs * pps, ry: studs * pps * sq, pps, sq };
}
export function ellipsePath(g, e, k = 1) { g.beginPath(); g.ellipse(e.cx, e.cy, Math.max(0.1, e.rx * k), Math.max(0.1, e.ry * k), 0, 0, Math.PI * 2); }

// danger zone on the ground: tinted area, a timer fill that grows to the edge, a solid or dashed edge
export function dangerZone(g, t, e, { reveal = 1, fill = 0, alpha = 1, color = DANGER, dashed = false, flash = 0 } = {}) {
  if (alpha <= 0 || reveal <= 0) return;
  const k = 0.55 + 0.45 * M.ease.outBack(M.clamp(reveal, 0, 1), 1.6);
  g.save(); g.globalAlpha *= alpha * M.clamp(reveal * 3, 0, 1);
  ellipsePath(g, e, k); g.fillStyle = M.hexA(color, 0.17 + 0.25 * flash); g.fill();
  if (fill > 0) { ellipsePath(g, e, k * M.clamp(fill, 0, 1)); g.fillStyle = M.hexA(color, 0.24); g.fill(); }
  const lw = Math.max(5, e.rx * 0.018);
  ellipsePath(g, e, k);
  if (dashed) { g.setLineDash([e.rx * 0.09, e.rx * 0.055]); g.lineDashOffset = -t * 60; }
  g.lineWidth = lw + 5; g.strokeStyle = "rgba(255,255,255,0.85)"; g.stroke();
  g.lineWidth = lw; g.strokeStyle = flash > 0 ? mixHex(color, "#ffffff", flash) : color; g.stroke();
  g.restore();
}
export function mixHex(a, b, u) {
  const pa = parseInt(a.slice(1), 16), pb = parseInt(b.slice(1), 16);
  const ch = (s) => Math.round((((pa >> s) & 255) * (1 - u)) + (((pb >> s) & 255) * u));
  return `rgb(${ch(16)},${ch(8)},${ch(0)})`;
}

// ---------- characters ----------
// same rectangles as M.squidkid, as one path (for outlines). Feet sit at y + 58*s.
export function kidPath(g, x, y, s, lean = 0) {
  g.beginPath();
  const R = (rx, ry, w, h, r) => {
    const pts = [[rx, ry], [rx + w, ry], [rx + w, ry + h], [rx, ry + h]].map(([px, py]) => rot(px * s, py * s, lean, x, y));
    const [a, b, c2, d] = pts; r *= s;
    g.moveTo((a[0] + b[0]) / 2, (a[1] + b[1]) / 2); g.arcTo(b[0], b[1], c2[0], c2[1], r); g.arcTo(c2[0], c2[1], d[0], d[1], r); g.arcTo(d[0], d[1], a[0], a[1], r); g.arcTo(a[0], a[1], b[0], b[1], r); g.closePath();
  };
  R(-34, -150, 68, 90, 30); R(-40, -70, 80, 90, 22); R(-36, 18, 30, 40, 10); R(6, 18, 30, 40, 10);
}
function rot(px, py, a, x, y) { const c = Math.cos(a), s = Math.sin(a); return [x + px * c - py * s, y + px * s + py * c]; }
// a stand-in player whose feet stand on (x, feetY); armor 0..1 draws the glowing armor outline
export function kid(g, t, x, feetY, s, color, { armor = 0, alpha = 1, lean = 0, flash = 0 } = {}) {
  const y = feetY - 58 * s * Math.cos(lean);
  if (armor > 0) {
    g.save(); g.globalAlpha *= armor * alpha; kidPath(g, x, y, s, lean); g.lineJoin = "round";
    g.shadowColor = "rgba(120,200,255,1)"; g.shadowBlur = 44 * s + 8;
    g.lineWidth = 34 * s; g.strokeStyle = "rgba(140,210,255,0.5)"; g.stroke();
    g.lineWidth = (15 + 3 * Math.sin(t * 16)) * s; g.strokeStyle = "#f4fbff"; g.stroke();
    g.shadowBlur = 0; g.restore();
  }
  M.squidkid(g, x, y, s, color, { alpha, lean });
  if (flash > 0) { g.save(); g.globalAlpha *= flash * alpha; kidPath(g, x, y, s, lean); g.fillStyle = "#fff"; g.fill(); g.restore(); }
}

// ---------- ink jet column (Tidal Slam rise) ----------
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
  // gloss streak
  g.strokeStyle = "rgba(255,255,255,0.45)"; g.lineWidth = Math.max(2, w * 0.1); g.lineCap = "round";
  g.beginPath(); for (let i = 1; i < n - 1; i++) { const p = L[i], q = R[i]; const xx = M.lerp(p[0], q[0], 0.35); i === 1 ? g.moveTo(xx, p[1]) : g.lineTo(xx, p[1]); } g.stroke();
  // base splash
  g.beginPath(); g.ellipse(x, baseY, w * 1.5, w * 0.4, 0, 0, Math.PI * 2); g.fillStyle = color; g.fill();
  g.restore();
}

// deterministic particle spray emitted over [t0, t1]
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

// expanding ink ring on the ground
export function shockwave(g, t, t0, e, color, { dur = 0.6, lw = 26 } = {}) {
  const u = (t - t0) / dur; if (u < 0 || u > 1) return; const k = 0.08 + 0.92 * M.ease.outCubic(u);
  g.save(); g.globalAlpha = (1 - u) * (1 - u * 0.3);
  ellipsePath(g, e, k); g.lineWidth = lw * (1 - u) + 4; g.strokeStyle = color; g.stroke();
  ellipsePath(g, e, k * 0.97); g.lineWidth = 3; g.strokeStyle = "rgba(255,255,255,0.7)"; g.stroke();
  g.restore();
}

// ---------- Ink Tempest cloud ----------
const PUFFS = [[-150, 10, 62], [-85, -28, 78], [0, -48, 92], [92, -26, 80], [160, 12, 60], [-40, 18, 70], [60, 20, 72], [-110, 34, 52], [120, 36, 52]];
export function cloud(g, t, x, y, s, color, form) {
  g.save();
  PUFFS.forEach(([dx, dy, r], i) => {
    const u = M.clamp((form - i * 0.07) / 0.35, 0, 1); if (u <= 0) return;
    const k = M.ease.outBack(u, 2.2); const bob = Math.sin(t * 1.7 + i) * 3 * s;
    const px = x + dx * s, py = y + dy * s + bob, pr = r * s * k;
    const rg = g.createRadialGradient(px - pr * 0.35, py - pr * 0.45, pr * 0.1, px, py, pr);
    rg.addColorStop(0, M.shade(color, 0.55)); rg.addColorStop(0.45, color); rg.addColorStop(1, M.shade(color, -0.3));
    g.beginPath(); g.arc(px, py, pr, 0, Math.PI * 2); g.fillStyle = rg; g.fill();
  });
  g.restore();
}

// ---------- grenade + rocket ----------
export function grenade(g, x, y, s, rot, color, light = 0) {
  g.save(); g.translate(x, y); g.rotate(rot);
  g.shadowColor = "rgba(0,0,0,0.35)"; g.shadowBlur = 6;
  M.rrect(g, -0.42 * s, -0.5 * s, 0.84 * s, 1.0 * s, 0.3 * s); g.fillStyle = "#2b2e44"; g.fill(); g.shadowBlur = 0;
  g.lineWidth = Math.max(2, s * 0.07); g.strokeStyle = "#fff"; g.stroke();
  M.rrect(g, -0.42 * s, -0.12 * s, 0.84 * s, 0.3 * s, 0.06 * s); g.fillStyle = color; g.fill();
  M.rrect(g, -0.18 * s, -0.72 * s, 0.36 * s, 0.26 * s, 0.08 * s); g.fillStyle = "#e9ebf3"; g.fill();
  M.dot(g, 0, -0.78 * s, 0.11 * s, light > 0 ? mixHex("#ff3030", "#ffffff", light * 0.5) : "#5a2020");
  if (light > 0) M.glow(g, 0, -0.78 * s, s * 0.9, "#ff4040", 0.7 * light);
  g.restore();
}
export function rocket(g, t, x, y, ang, s, color) {
  g.save(); g.translate(x, y); g.rotate(ang);
  // flame
  const fl = 1 + 0.25 * Math.sin(t * 70) + 0.15 * Math.sin(t * 43);
  M.glow(g, -1.25 * s, 0, s * 1.1, "#ffd27a", 0.9);
  g.beginPath(); g.moveTo(-1.05 * s, -0.22 * s); g.quadraticCurveTo(-1.9 * s * fl, 0, -1.05 * s, 0.22 * s); g.closePath(); g.fillStyle = "#fff3c4"; g.fill();
  // fins
  g.fillStyle = color;
  g.beginPath(); g.moveTo(-0.7 * s, -0.25 * s); g.lineTo(-1.1 * s, -0.55 * s); g.lineTo(-1.05 * s, -0.2 * s); g.closePath(); g.fill();
  g.beginPath(); g.moveTo(-0.7 * s, 0.25 * s); g.lineTo(-1.1 * s, 0.55 * s); g.lineTo(-1.05 * s, 0.2 * s); g.closePath(); g.fill();
  // body
  M.rrect(g, -1.05 * s, -0.27 * s, 1.7 * s, 0.54 * s, 0.27 * s); g.fillStyle = "#eef1f7"; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(20,24,40,0.6)"; g.stroke();
  // nose
  g.beginPath(); g.moveTo(0.55 * s, -0.27 * s); g.quadraticCurveTo(1.25 * s, -0.2 * s, 1.3 * s, 0); g.quadraticCurveTo(1.25 * s, 0.2 * s, 0.55 * s, 0.27 * s); g.closePath(); g.fillStyle = color; g.fill();
  M.rrect(g, -0.6 * s, -0.27 * s, 0.18 * s, 0.54 * s, 0.04 * s); g.fillStyle = color; g.fill();
  g.restore();
}

// ---------- melee swing arc: a crescent on an ellipse around (cx,cy), sweeping a0 -> a1 ----------
export function swingArc(g, cx, cy, rx, ry, a0, a1, prog, color, { alpha = 1, tail = 1.6, inner = 0.6 } = {}) {
  if (prog <= 0 || alpha <= 0) return;
  const head = M.lerp(a0, a1, M.clamp(prog, 0, 1)); const dir = Math.sign(a1 - a0) || 1;
  const from = dir > 0 ? Math.max(a0, head - tail) : Math.min(a0, head + tail);
  const N = 28; g.save();
  for (let i = 0; i < N; i++) {
    const u0 = i / N, u1 = (i + 1) / N; const b0 = M.lerp(from, head, u0), b1 = M.lerp(from, head, u1);
    const w0 = M.lerp(inner + 0.3, inner, u0), w1 = M.lerp(inner + 0.3, inner, u1);   // thicker toward the head
    g.beginPath();
    g.moveTo(cx + Math.cos(b0) * rx, cy + Math.sin(b0) * ry); g.lineTo(cx + Math.cos(b1) * rx, cy + Math.sin(b1) * ry);
    g.lineTo(cx + Math.cos(b1) * rx * w1, cy + Math.sin(b1) * ry * w1); g.lineTo(cx + Math.cos(b0) * rx * w0, cy + Math.sin(b0) * ry * w0); g.closePath();
    g.globalAlpha = alpha * (0.2 + 0.8 * Math.pow(u1, 1.2)); g.fillStyle = color; g.fill();
  }
  // glossy outer edge near the head
  g.globalAlpha = alpha * 0.9; g.strokeStyle = "#fff"; g.lineWidth = 4; g.lineCap = "round";
  g.beginPath(); const s0 = M.lerp(from, head, 0.55);
  for (let i = 0; i <= 12; i++) { const b = M.lerp(s0, head, i / 12); const px = cx + Math.cos(b) * rx * 0.97, py = cy + Math.sin(b) * ry * 0.97; i ? g.lineTo(px, py) : g.moveTo(px, py); }
  g.stroke(); g.restore();
}

// ---------- small UI bits ----------
export function chip(g, x, y, label, { color = GREY, ink = C.ink, size = 26, alpha = 1, align = "left" } = {}) {
  g.save(); g.globalAlpha *= alpha; g.font = `${size}px ${M.FONT}`; const w = g.measureText(label).width + size * 1.1, h = size * 1.6;
  const x0 = align === "left" ? x : x - w / 2;
  M.rrect(g, x0, y - h / 2, w, h, h * 0.3); g.fillStyle = color; g.fill();
  M.text(g, label, x0 + w / 2, y + 1, { size, color: ink }); g.restore(); return w;
}
// four-point sparkle
export function sparkle(g, x, y, r, a = 1, color = "#fff") {
  if (a <= 0 || r <= 0) return; g.save(); g.globalAlpha *= a; g.fillStyle = color;
  g.beginPath(); g.moveTo(x, y - r); g.quadraticCurveTo(x + r * 0.12, y - r * 0.12, x + r, y); g.quadraticCurveTo(x + r * 0.12, y + r * 0.12, x, y + r);
  g.quadraticCurveTo(x - r * 0.12, y + r * 0.12, x - r, y); g.quadraticCurveTo(x - r * 0.12, y - r * 0.12, x, y - r); g.fill(); g.restore();
}
// keycap with a cooldown sweep (cd = remaining 0..1)
export function keycapCooldown(g, label, x, y, { size = 64, pressed = 0, cd = 0, flash = 0 } = {}) {
  M.keycap(g, label, x, y, { size, pressed });
  const off = 6 - 6 * (1 - pressed);
  if (cd > 0) {
    g.save(); M.rrect(g, x - size / 2, y - size / 2 + off, size, size, size * 0.22); g.clip();
    g.beginPath(); g.moveTo(x, y + off); g.arc(x, y + off, size, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * cd); g.closePath();
    g.fillStyle = "rgba(14,16,34,0.72)"; g.fill(); g.restore();
  }
  if (flash > 0) { g.save(); g.globalAlpha = flash; M.rrect(g, x - size / 2 - 6, y - size / 2 + off - 6, size + 12, size + 12, size * 0.3); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke(); g.restore(); }
}

// rounded-rect sub-path (no beginPath), for even-odd cut-outs
export function rrPath(g, x, y, w, h, r) { r = Math.min(r, w / 2, h / 2); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath(); }

// lower-third caption: same look and timing as M.label, but the id chip grows to fit long ids ("VFX C4/V16")
export function label2(gg, t, a, b, { id, cat = "VFX", title, line, side = "left" } = {}) {
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = M.ease.outBack(M.clamp((t - a) / 0.35, 0, 1), 1.2), outU = M.u01(t, b, b + 0.3), al = (1 - outU) * M.clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff"; const w = 820, h = line ? 118 : 78;
  const x = side === "left" ? 60 - (1 - inU) * 80 : W - 60 - w + (1 - inU) * 80, y = H - 60 - h;
  gg.save(); gg.globalAlpha = al;
  M.panel(gg, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(col, 0.65), lw: 3 });
  const chipTxt = id ? `${cat} ${id}` : cat; gg.font = `24px ${M.FONT}`; const cw = Math.max(120, gg.measureText(chipTxt).width + 30);
  M.rrect(gg, x + 18, y + 18, cw, 42, 12); gg.fillStyle = col; gg.fill();
  M.text(gg, chipTxt, x + 18 + cw / 2, y + 40, { size: 24, color: C.ink });
  M.text(gg, title, x + 38 + cw, y + 40, { size: 34, align: "left", maxW: w - 58 - cw });
  if (line) M.text(gg, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700, maxW: w - 44 });
  gg.restore();
}
export function captions2(gg, t, caps, on = true) { if (!on) return; for (const c of caps) label2(gg, t, c.a, c.b, c); }
