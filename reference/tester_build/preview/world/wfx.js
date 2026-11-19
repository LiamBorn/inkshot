// wfx.js — helpers for the "world" mock-up video only (ink and the world: enemy ink at the feet, fresh-ink glint,
// jump pads, water splash, base force fields, spawn pads). Every helper is a pure function of its inputs (no clocks,
// no Math.random): randomness comes from M.rand(seed).
import * as M from "../mk.js";
const { W, H, C } = M;
export const GREY = "#8d93a8";
export const SEA = { top: "#45bfd0", deep: "#0b5574", foam: "#f4fbff" };

// ---------- camera over a still: source pixel (fx,fy) lands on screen (sx,sy) at zoom z; clamped to the image ----------
export function camera(key, t, { z = 1.06, fx = 960, fy = 540, sx = 960, sy = 540, drift = 4, flip = false, shake = [] } = {}) {
  const im = M.img(key);
  let ox = sx - (flip ? W - fx : fx) * z + Math.sin(t * 0.21) * drift;
  let oy = sy - fy * z + Math.cos(t * 0.17) * drift * 0.5;
  const fit = (o, span) => { const lo = span - span * z; return lo > 0 ? lo / 2 : M.clamp(o, lo, 0); };
  ox = fit(ox, W); oy = fit(oy, H);
  const sh = M.shakeOffset(t, shake);
  const c = {
    z, ox: ox + sh.x, oy: oy + sh.y, flip,
    p(x, y) { return [c.ox + (flip ? W - x : x) * z, c.oy + y * z]; },
    draw(g, { clip } = {}) {
      if (!im) return; g.save();
      if (clip) { g.beginPath(); clip.forEach(([x, y], i) => { const [px, py] = c.p(x, y); i ? g.lineTo(px, py) : g.moveTo(px, py); }); g.closePath(); g.clip(); }
      if (flip) { g.translate(c.ox + W * z, c.oy); g.scale(-z, z); } else { g.translate(c.ox, c.oy); g.scale(z, z); }
      g.drawImage(im, 0, 0, W, H); g.restore();
    },
  };
  return c;
}

// ---------- characters (same rectangles as M.squidkid; feet sit at feetY) ----------
function rot(px, py, a, x, y) { const c = Math.cos(a), s = Math.sin(a); return [x + px * c - py * s, y + px * s + py * c]; }
export function kidPath(g, x, y, s, lean = 0) {
  g.beginPath();
  const R = (rx, ry, w, h, r) => {
    const pts = [[rx, ry], [rx + w, ry], [rx + w, ry + h], [rx, ry + h]].map(([px, py]) => rot(px * s, py * s, lean, x, y));
    const [a, b, c2, d] = pts; r *= s;
    g.moveTo((a[0] + b[0]) / 2, (a[1] + b[1]) / 2); g.arcTo(b[0], b[1], c2[0], c2[1], r); g.arcTo(c2[0], c2[1], d[0], d[1], r); g.arcTo(d[0], d[1], a[0], a[1], r); g.arcTo(a[0], a[1], b[0], b[1], r); g.closePath();
  };
  R(-34, -150, 68, 90, 30); R(-40, -70, 80, 90, 22); R(-36, 18, 30, 40, 10); R(6, 18, 30, 40, 10);
}
export function kid(g, x, feetY, s, color, { alpha = 1, lean = 0, flash = 0, flashColor = "#fff", squash = 0 } = {}) {
  if (alpha <= 0 || s <= 0) return;
  g.save();
  if (squash) { g.translate(x, feetY); g.scale(1 + squash * 0.6, 1 - squash); g.translate(-x, -feetY); }
  const y = feetY - 58 * s * Math.cos(lean);
  // soft contact shadow
  g.save(); g.globalAlpha *= 0.35 * alpha; g.beginPath(); g.ellipse(x, feetY + 2 * s, 46 * s, 12 * s, 0, 0, Math.PI * 2); g.fillStyle = "#0a0c1e"; g.fill(); g.restore();
  M.squidkid(g, x, y, s, color, { alpha, lean });
  if (flash > 0) { g.globalAlpha *= flash * alpha; kidPath(g, x, y, s, lean); g.fillStyle = flashColor; g.fill(); }
  g.restore();
}

// ---------- small shapes ----------
// four-point sparkle star
export function sparkle(g, x, y, r, a = 1, color = "#fff", rot0 = 0) {
  if (a <= 0 || r <= 0) return; g.save(); g.globalAlpha *= a; g.translate(x, y); g.rotate(rot0); g.fillStyle = color;
  g.beginPath(); g.moveTo(0, -r); g.quadraticCurveTo(r * 0.12, -r * 0.12, r, 0); g.quadraticCurveTo(r * 0.12, r * 0.12, 0, r);
  g.quadraticCurveTo(-r * 0.12, r * 0.12, -r, 0); g.quadraticCurveTo(-r * 0.12, -r * 0.12, 0, -r); g.fill(); g.restore();
}
// soft round steam puff
export function puff(g, x, y, r, a, color = "235,242,255") {
  if (a <= 0 || r <= 0) return;
  const rg = g.createRadialGradient(x - r * 0.25, y - r * 0.3, r * 0.1, x, y, r);
  rg.addColorStop(0, `rgba(${color},${a})`); rg.addColorStop(0.6, `rgba(${color},${a * 0.55})`); rg.addColorStop(1, `rgba(${color},0)`);
  g.fillStyle = rg; g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill();
}
// screen-edge border (four soft gradient bands): the existing "standing in enemy ink" look
export function edgeBorder(g, color, a, band = 120) {
  if (a <= 0) return; g.save();
  const side = (x0, y0, x1, y1, rx, ry, rw, rh) => { const lg = g.createLinearGradient(x0, y0, x1, y1); lg.addColorStop(0, M.hexA(color, a)); lg.addColorStop(0.35, M.hexA(color, a * 0.45)); lg.addColorStop(1, M.hexA(color, 0)); g.fillStyle = lg; g.fillRect(rx, ry, rw, rh); };
  side(0, 0, 0, band, 0, 0, W, band); side(0, H, 0, H - band, 0, H - band, W, band);
  side(0, 0, band, 0, 0, 0, band, H); side(W, 0, W - band, 0, W - band, 0, band, H);
  g.restore();
}
// goo strand between two points: thick ends, thin sagging middle; snap 0..1 breaks it in the middle
export function strand(g, x0, y0, x1, y1, w, color, { sag = 0, snap = 0, alpha = 1, wob = 0 } = {}) {
  if (alpha <= 0) return;
  const mx = (x0 + x1) / 2 + wob, my = (y0 + y1) / 2 + sag;
  g.save(); g.globalAlpha *= alpha; g.fillStyle = color; g.strokeStyle = color; g.lineCap = "round";
  if (snap <= 0) {
    // two tapered halves meeting in the thin middle
    const N = 14;
    for (let i = 0; i < N; i++) {
      const u0 = i / N, u1 = (i + 1) / N;
      const q = (u) => [(1 - u) * (1 - u) * x0 + 2 * (1 - u) * u * mx + u * u * x1, (1 - u) * (1 - u) * y0 + 2 * (1 - u) * u * my + u * u * y1];
      const [ax, ay] = q(u0), [bx, by] = q(u1); const um = (u0 + u1) / 2;
      g.lineWidth = Math.max(1.5, w * (0.25 + 0.75 * Math.pow(Math.abs(um - 0.5) * 2, 1.6)));
      g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.stroke();
    }
  } else {
    // snapped: two blobs pulling back to the ends
    const k = 1 - M.ease.outCubic(M.clamp(snap, 0, 1)) * 0.75;
    for (const [ax, ay, bx, by] of [[x0, y0, x0 + (mx - x0) * k, y0 + (my - y0) * k], [x1, y1, x1 + (mx - x1) * k, y1 + (my - y1) * k]]) {
      g.lineWidth = w * 0.7; g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.stroke(); M.dot(g, bx, by, w * 0.45, color);
    }
  }
  g.restore();
}
// jagged electric arc from a to b
export function bolt(g, ax, ay, bx, by, seed, { w = 4, color = "#fff", glowColor = "#ffffff", alpha = 1, jag = 22, n = 9 } = {}) {
  if (alpha <= 0) return; const R = M.rand(seed); const dx = bx - ax, dy = by - ay, L = Math.hypot(dx, dy) || 1, nx = -dy / L, ny = dx / L;
  const pts = [[ax, ay]]; for (let i = 1; i < n; i++) { const u = i / n, o = (R() - 0.5) * 2 * jag * Math.sin(u * Math.PI); pts.push([ax + dx * u + nx * o, ay + dy * u + ny * o]); } pts.push([bx, by]);
  g.save(); g.globalAlpha *= alpha; g.lineJoin = "round"; g.lineCap = "round";
  g.shadowColor = glowColor; g.shadowBlur = 18;
  g.beginPath(); pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.lineWidth = w * 2.4; g.strokeStyle = M.hexA(glowColor.startsWith("#") ? glowColor : "#ffffff", 0.5); g.stroke();
  g.shadowBlur = 0; g.lineWidth = w; g.strokeStyle = color; g.stroke(); g.restore();
}

// deterministic particle spray emitted over [t0, t1] at `rate`/s; emit(tb, j) -> [x, y] spawn point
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

// upward ink column (jump-pad geyser): base at baseY, top at topY
export function inkJet(g, t, x, topY, baseY, w, color, a = 1) {
  if (a <= 0 || baseY - topY < 6) return;
  g.save(); g.globalAlpha *= a;
  const n = 18, L = [], R = [];
  for (let i = 0; i <= n; i++) {
    const u = i / n, y = M.lerp(baseY, topY, u);
    const ww = w * (1.25 - 0.75 * u) * (1 + 0.14 * Math.sin(t * 31 + u * 11));
    const off = Math.sin(t * 13 + u * 6) * w * 0.1 * u;
    L.push([x - ww / 2 + off, y]); R.push([x + ww / 2 + off, y]);
  }
  g.beginPath(); g.moveTo(L[0][0], L[0][1]); for (const p of L) g.lineTo(p[0], p[1]); for (let i = R.length - 1; i >= 0; i--) g.lineTo(R[i][0], R[i][1]); g.closePath();
  const lg = g.createLinearGradient(x - w, 0, x + w, 0);
  lg.addColorStop(0, M.shade(color, -0.3)); lg.addColorStop(0.42, M.shade(color, 0.3)); lg.addColorStop(0.58, M.shade(color, 0.12)); lg.addColorStop(1, M.shade(color, -0.3));
  g.fillStyle = lg; g.fill();
  g.strokeStyle = "rgba(255,255,255,0.5)"; g.lineWidth = Math.max(2, w * 0.09); g.lineCap = "round";
  g.beginPath(); for (let i = 1; i < n - 1; i++) { const p = L[i], q = R[i]; const xx = M.lerp(p[0], q[0], 0.33); i === 1 ? g.moveTo(xx, p[1]) : g.lineTo(xx, p[1]); } g.stroke();
  // rounded top blob
  M.dot(g, (L[n][0] + R[n][0]) / 2, topY, w * 0.42, M.shade(color, 0.15));
  g.restore();
}

// ---------- labels and chips ----------
// TODAY / PLANNED tag: grey (today) or lime (planned) chip + a short note after it
export function stateTag(g, x, y, kind, note, { alpha = 1, size = 26 } = {}) {
  if (alpha <= 0) return;
  const planned = kind === "PLANNED"; const col = planned ? C.lime : GREY;
  g.save(); g.globalAlpha *= alpha; g.font = `${size}px ${M.FONT}`;
  const cw = g.measureText(kind).width + size * 1.1, h = size * 1.7;
  let nw = 0; if (note) { g.font = `700 ${size - 2}px ${M.BODY}`; nw = g.measureText(note).width + size * 1.0; }
  M.panel(g, x, y - h / 2, cw + nw + 8, h, { r: h * 0.32, fill: "rgba(12,14,30,0.86)", line: M.hexA(col, 0.6), lw: 2 });
  M.rrect(g, x + 4, y - h / 2 + 4, cw, h - 8, (h - 8) * 0.3); g.fillStyle = col; g.fill();
  M.text(g, kind, x + 4 + cw / 2, y + 1, { size, color: C.ink });
  if (note) M.text(g, note, x + cw + size * 0.55, y + 1, { size: size - 2, align: "left", font: M.BODY, weight: 700, color: "rgba(255,255,255,0.92)" });
  g.restore();
}
// small centred chip (e.g. "CLOSE-UP") sitting on top of a framed inset
export function stateChipSmall(g, x, y, label, alpha = 1, { size = 22, color = "#ffffff", ink = C.ink } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.font = `${size}px ${M.FONT}`; const w = g.measureText(label).width + size * 1.4, h = size * 1.7;
  M.rrect(g, x - w / 2, y - h / 2, w, h, h / 2); g.fillStyle = color; g.fill();
  M.text(g, label, x, y + 1, { size, color: ink }); g.restore();
}
// upward ink jet (jump-pad geyser): a tapered core for a moment + a stream of stretched blobs, no solid tube
export function geyser(g, t, t0, x, y, color, s = 1) {
  const dt = t - t0; if (dt < 0 || dt > 1.5) return;
  // core: a cone, wide at the pad, thin at the top
  const hc = 420 * s * M.ease.outCubic(M.clamp(dt / 0.12, 0, 1)), ca = 1 - M.u01(dt, 0.28, 0.5);
  if (ca > 0) {
    g.save(); g.globalAlpha *= ca * 0.95;
    const N = 14, L = [], R = [];
    for (let i = 0; i <= N; i++) { const u = i / N, yy = y - hc * u, w = (86 * (1 - u) + 10 * u) * s * (1 + 0.1 * Math.sin(t * 40 + u * 12)); L.push([x - w / 2, yy]); R.push([x + w / 2, yy]); }
    g.beginPath(); g.moveTo(L[0][0], L[0][1]); for (const p of L) g.lineTo(p[0], p[1]); for (let i = N; i >= 0; i--) g.lineTo(R[i][0], R[i][1]); g.closePath();
    const lg = g.createLinearGradient(x - 50 * s, 0, x + 50 * s, 0); lg.addColorStop(0, M.shade(color, -0.25)); lg.addColorStop(0.45, M.shade(color, 0.35)); lg.addColorStop(1, M.shade(color, -0.25));
    g.fillStyle = lg; g.fill(); g.restore();
  }
  // the stream: stretched ink blobs shooting up, slowing, breaking into drops
  const R = M.rand(23);
  for (let i = 0; i < 70; i++) {
    const tb = i / 120, vx = (R() - 0.5) * 220 * s, vy = -(1150 + R() * 750) * s, r = (8 + R() * 13) * s, life = 0.5 + R() * 0.45, shade = R();
    const d = dt - tb; if (d < 0 || d > life) continue;
    const u = d / life, gr = 1700 * s; const px = x + vx * d, py = y + vy * d + 0.5 * gr * d * d; const v = Math.abs(vy + gr * d);
    const st = M.clamp(v / (700 * s), 1, 2.8), rr = r * (1 - u * 0.45);
    g.save(); g.globalAlpha *= 1 - u * u; g.translate(px, py); g.rotate(Math.atan2(vy + gr * d, vx) + Math.PI / 2);
    g.beginPath(); g.ellipse(0, 0, rr / Math.sqrt(st), rr * st, 0, 0, Math.PI * 2); g.fillStyle = shade < 0.3 ? M.shade(color, 0.35) : color; g.fill(); g.restore();
  }
  // crown splash at the base
  M.burst(g, t, t0, x, y - 6 * s, { n: 18, speed: 420 * s, life: 0.55, size: 9 * s, color, seed: 31, gravity: 1500 * s, spread: 2.9 });
}
// callout: short label with a thin leader line to (tx, ty)
export function callout(g, label, x, y, tx, ty, { alpha = 1, size = 26, align = "left", color = "#fff" } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha;
  g.strokeStyle = "rgba(255,255,255,0.9)"; g.lineWidth = 3; g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 4;
  g.beginPath(); g.moveTo(x + (align === "left" ? -10 : align === "right" ? 10 : 0), y + (align === "center" ? size * 0.7 : 0)); g.lineTo(tx, ty); g.stroke(); g.shadowBlur = 0;
  M.dot(g, tx, ty, 6, "#fff");
  M.text(g, label, x, y, { size, align, stroke: 7, color });
  g.restore();
}
// lower-third caption: M.label's look, but the id chip grows to fit long ids ("VFX V6/S19")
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

// game-style toast (navy card, warning stripe, shield icon)
export function toast(g, t, t0, dur, title, sub, { y = 150, accent = C.red, kicker } = {}) {
  const dt = t - t0; if (dt < 0 || dt > dur + 0.3) return;
  const inU = M.K.land(dt, M.K.Presets.Panel, 1); const out = M.u01(dt, dur, dur + 0.3); const a = inU.a * (1 - out);
  const w = 640, h = 128, x = W / 2 - w / 2;
  g.save(); g.globalAlpha = a; g.translate(W / 2, y + h / 2); g.scale(inU.s, inU.s); g.translate(-W / 2, -(y + h / 2));
  if (kicker) M.text(g, kicker, W / 2, y - 26, { size: 24, color: "rgba(255,255,255,0.85)", font: M.BODY, weight: 800, stroke: 6 });
  M.panel(g, x, y, w, h, { r: 26, fill: "rgba(14,16,34,0.94)", line: M.hexA(accent, 0.8), lw: 3 });
  M.rrect(g, x + 14, y + 14, 12, h - 28, 6); g.fillStyle = accent; g.fill();
  // shield
  const sx = x + 92, sy = y + h / 2;
  g.beginPath(); g.moveTo(sx, sy - 40); g.lineTo(sx + 34, sy - 28); g.quadraticCurveTo(sx + 32, sy + 22, sx, sy + 42); g.quadraticCurveTo(sx - 32, sy + 22, sx - 34, sy - 28); g.closePath();
  g.fillStyle = accent; g.fill(); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke();
  g.strokeStyle = "#fff"; g.lineWidth = 7; g.lineCap = "round"; g.beginPath(); g.moveTo(sx - 13, sy - 10); g.lineTo(sx + 13, sy + 14); g.moveTo(sx + 13, sy - 10); g.lineTo(sx - 13, sy + 14); g.stroke();
  M.text(g, title, x + 152, y + 48, { size: 44, align: "left" });
  M.text(g, sub, x + 154, y + 94, { size: 25, align: "left", font: M.BODY, weight: 700, color: "rgba(255,255,255,0.82)" });
  g.restore();
}
