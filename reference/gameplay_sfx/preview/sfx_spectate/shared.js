// shared.js — helpers for the sfx_spectate and sfx_superjump plan videos (agent C, 2026-10-30).
// Footage players with crossfades, the world-still camera, stand-in kids, the Super Jump landing marker, the
// spectate label, the `\` admin command bar (look from reference/admin_panel/PLAN.md §2), a cursor and keycaps.
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { clamp, lerp, ease, u01 } = M;

// ---------- keyframes ----------
export const sm = (t, a, b) => ease.inOutSine(u01(t, a, b));
export function keys(t, ks) { // [[t, {a: n, b: n, ...}], ...] -> smoothly eased object
  if (t <= ks[0][0]) return { ...ks[0][1] };
  for (let i = 0; i < ks.length - 1; i++) {
    const [ta, va] = ks[i], [tb, vb] = ks[i + 1];
    if (t <= tb) { const u = sm(t, ta, tb), o = {}; for (const k in va) o[k] = lerp(va[k], vb[k] ?? va[k], u); return o; }
  }
  return { ...ks[ks.length - 1][1] };
}

// ---------- footage ----------
// A clip = { dir, n } of frames f00000.jpg... A plan(t) returns layers [{ clip, i, a }] (a second layer = crossfade).
const imgCache = new Map();
function loadImg(src) {
  if (imgCache.has(src)) return imgCache.get(src);
  const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + src); res(null); }; im.src = src; });
  imgCache.set(src, p); if (imgCache.size > 80) imgCache.delete(imgCache.keys().next().value);
  return p;
}
export function footage(plan) {
  let cur = [];
  const src = (l) => `${l.clip.dir}/f${String(Math.max(0, Math.min(l.clip.n - 1, Math.floor(l.i)))).padStart(5, "0")}.jpg`;
  return {
    async prepare(t) { const ls = plan(t) || []; for (const l of ls) l.img = await loadImg(src(l)); cur = ls; },
    draw(g, { x = 0, y = 0, w = W, h = H } = {}) {
      for (const l of cur) { if (!l.img || l.a <= 0) continue; g.save(); g.globalAlpha *= l.a; g.drawImage(l.img, x, y, w, h); g.restore(); }
      return cur.length > 0;
    },
    get layers() { return cur; },
  };
}

// ---------- world stills ----------
// view: draw a still with an image->screen transform (z = zoom, ox/oy = where image (0,0) lands), a slow sway,
// optional darken / blur / saturation (the spectate "muffled" look).
export function view(g, img, { z = 1, ox = 0, oy = 0, dark = 0, blur = 0, sat = 1, alpha = 1, t = 0, sway = 0 } = {}) {
  if (!img || alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha;
  const f = []; if (blur) f.push(`blur(${blur}px)`); if (sat !== 1) f.push(`saturate(${sat})`); if (f.length) g.filter = f.join(" ");
  const sx = sway * Math.sin(t * 0.37), sy = sway * 0.5 * Math.cos(t * 0.29);
  g.drawImage(img, ox + sx, oy + sy, img.naturalWidth * z, img.naturalHeight * z);
  g.restore();
  if (dark) { g.save(); g.globalAlpha *= alpha; g.fillStyle = `rgba(6,8,22,${dark})`; g.fillRect(0, 0, W, H); g.restore(); }
}
export const at = (cam, x, y) => ({ x: cam.ox + x * cam.z, y: cam.oy + y * cam.z });   // image point -> screen

// ---------- characters (stand-ins, M.squidkid shapes) ----------
// a front-facing kid (face + ink hair band), from tester_build/preview/flow/flow.js enemyKid
export function kidFront(g, x, y, s, color, deep, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.scale(s, s);
  M.rrect(g, -36, 18, 30, 40, 10); g.fillStyle = "#3a3d52"; g.fill(); M.rrect(g, 6, 18, 30, 40, 10); g.fill();
  M.rrect(g, -40, -70, 80, 92, 22); g.fillStyle = "#e8e8ee"; g.fill();
  M.rrect(g, -40, -40, 80, 22, 6); g.fillStyle = color; g.fill();
  M.rrect(g, -34, -150, 68, 90, 30); g.fillStyle = "#f2d6b3"; g.fill();
  M.dot(g, -13, -108, 6, C.ink); M.dot(g, 13, -108, 6, C.ink);
  M.rrect(g, -38, -160, 76, 26, 12); g.fillStyle = deep; g.fill();
  M.rrect(g, 30, -40, 44, 16, 6); g.fillStyle = "#2b2e44"; g.fill();                 // gun
  g.restore();
}
export function kidBack(g, x, y, s, color, { alpha = 1, squid = 0, lean = 0 } = {}) { M.squidkid(g, x, y, s, color, { alpha, squid, lean }); }
// a squid (Super Jump flight / dive form): a glossy teardrop with two eyes, pointing along `ang`
export function squid(g, x, y, s, color, ang = -Math.PI / 2, alpha = 1) {
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(ang + Math.PI / 2); g.scale(s, s);
  g.beginPath(); g.moveTo(0, -46); g.bezierCurveTo(30, -30, 34, 10, 22, 30); g.lineTo(-22, 30); g.bezierCurveTo(-34, 10, -30, -30, 0, -46); g.closePath();
  g.fillStyle = color; g.fill(); g.lineWidth = 4; g.strokeStyle = "rgba(10,12,30,0.55)"; g.stroke();
  for (const dx of [-14, 0, 14]) { M.rrect(g, dx - 5, 26, 10, 22, 5); g.fillStyle = color; g.fill(); }
  M.dot(g, -10, -6, 7, "#fff"); M.dot(g, 10, -6, 7, "#fff"); M.dot(g, -9, -5, 3.5, C.ink); M.dot(g, 11, -5, 3.5, C.ink);
  g.beginPath(); g.ellipse(-8, -26, 6, 10, -0.5, 0, Math.PI * 2); g.fillStyle = "rgba(255,255,255,0.45)"; g.fill();
  g.restore();
}
// a splat burst on a body (goo + drops + floor splat), t0 = the hit
export function gooBurst(g, t, t0, x, y, s, color, seed = 5) {
  const dt = t - t0; if (dt < 0 || dt > 2.2) return;
  const k = K.land(dt, K.Presets.Splat, 1);
  M.inkSplat(g, x, y + 70 * s, 120 * s, color, { seed, grow: k.s, alpha: 1 - u01(dt, 1.4, 2.2), squash: 0.32, drops: 8 });
  if (dt < 0.6) M.inkSplat(g, x, y - 40 * s, 110 * s * (0.6 + dt), color, { seed: seed + 3, grow: 1, alpha: 1 - dt / 0.6, drops: 10 });
  M.burst(g, t, t0, x, y - 40 * s, { color, n: 22, speed: 700 * s, size: 16 * s, seed: seed + 9, life: 0.8, gravity: 1600 * s });
}

// ---------- the Super Jump landing marker (live look: ring + 3-beam ink column + rising teardrops + swirl ripples) ----------
export function marker(g, t, x, y, s, t0, t1, color = C.ally, { rate = 0.3 } = {}) {
  if (t < t0 || t > t1 + 0.5) return;
  const inU = ease.outBack(u01(t, t0, t0 + 0.3), 1.6), out = 1 - u01(t, t1, t1 + 0.5), a = clamp((t - t0) / 0.12, 0, 1) * out;
  if (a <= 0) return;
  g.save(); g.globalAlpha *= a;
  const rx = 78 * s * inU, ry = 24 * s * inU;
  // swirl ripples
  for (let k = 0; k < 4; k++) { const ph = ((t - t0) / (rate * 4) + k / 4) % 1; g.beginPath(); g.ellipse(x, y, rx * (0.3 + 0.8 * ph), ry * (0.3 + 0.8 * ph), 0, 0, Math.PI * 2); g.strokeStyle = M.hexA(color, 0.5 * (1 - ph)); g.lineWidth = 3 * s; g.stroke(); }
  // the ring
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.strokeStyle = "rgba(20,10,0,0.35)"; g.lineWidth = 15 * s; g.stroke();
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.strokeStyle = color; g.lineWidth = 9 * s; g.stroke();
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.strokeStyle = "rgba(255,255,255,0.45)"; g.lineWidth = 2.5 * s; g.stroke();
  // the column: three soft beams
  const hgt = 620 * s * ease.outCubic(u01(t, t0, t0 + 0.35));
  for (const [dx, wd, al] of [[0, 50, 0.8], [-22, 24, 0.55], [22, 24, 0.55]]) {
    const lg = g.createLinearGradient(0, y, 0, y - hgt);
    lg.addColorStop(0, M.hexA("#ffd27a", al)); lg.addColorStop(0.5, M.hexA(color, al * 0.6)); lg.addColorStop(1, M.hexA(color, 0));
    g.fillStyle = lg; g.fillRect(x + dx * s - wd * s / 2, y - hgt, wd * s, hgt);
  }
  // rising teardrops
  const R = M.rand(31);
  for (let i = 0; i < 9; i++) {
    const per = 0.9 + R() * 0.5, ph = ((t - t0) / per + R()) % 1, dx = (R() - 0.5) * 70 * s;
    const yy = y - 10 * s - ph * 300 * s, sz = (6 + R() * 6) * s * (1 - ph * 0.6);
    g.save(); g.globalAlpha *= (1 - ph) * u01(t, t0, t0 + 0.3); g.translate(x + dx, yy);
    g.beginPath(); g.moveTo(0, -sz * 2.2); g.quadraticCurveTo(sz, -sz * 0.2, 0, sz); g.quadraticCurveTo(-sz, -sz * 0.2, 0, -sz * 2.2); g.fillStyle = color; g.fill(); g.restore();
  }
  g.restore();
}
// dotted teardrop trail along a list of past positions
export function trail(g, pts, color, { size = 8, alpha = 1 } = {}) {
  pts.forEach((p, i) => { const k = (i + 1) / pts.length; M.dot(g, p.x, p.y, size * (0.35 + 0.65 * k), color, alpha * k * 0.9); });
}

// ---------- labels ----------
// the spectate label (plan illustration: whom the camera is watching)
export function specLabel(g, x, y, word, name, { alpha = 1, color = C.lime } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha;
  g.font = `22px ${M.FONT}`; const w1 = g.measureText(word).width; g.font = `34px ${M.FONT}`; const w2 = name ? g.measureText(name).width : 0;
  const w = 74 + w1 + (name ? 18 + w2 : 0) + 28, h = 58;
  M.panel(g, x - w / 2, y - h / 2, w, h, { r: 29, fill: "rgba(10,12,28,0.82)", line: M.hexA(color, 0.6), lw: 2.5 });
  // camera glyph
  const cx = x - w / 2 + 38; g.fillStyle = color; M.rrect(g, cx - 16, y - 10, 24, 20, 5); g.fill();
  g.beginPath(); g.moveTo(cx + 8, y - 4); g.lineTo(cx + 18, y - 10); g.lineTo(cx + 18, y + 10); g.lineTo(cx + 8, y + 4); g.closePath(); g.fill();
  M.text(g, word, x - w / 2 + 64, y + 1, { size: 22, align: "left", color });
  if (name) M.text(g, name, x - w / 2 + 64 + w1 + 18, y + 1, { size: 34, align: "left" });
  g.restore();
}
// a small floating name over a character in the world
export function nameTag(g, s, x, y, color, alpha = 1) {
  M.text(g, s, x, y, { size: 26, color, stroke: 7, alpha });
}

// ---------- input ----------
export function cursor(g, x, y, down = false) { // the death screen mock-up's pointer
  g.save(); g.translate(x, y); g.scale(down ? 1.35 : 1.5, down ? 1.35 : 1.5);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 34); g.lineTo(8.5, 26); g.lineTo(14.5, 39.5); g.lineTo(20.5, 37); g.lineTo(14.5, 23.5); g.lineTo(26, 23.5); g.closePath();
  g.fillStyle = "#fff"; g.fill(); g.lineWidth = 2.6; g.strokeStyle = "#0A0712"; g.lineJoin = "round"; g.stroke();
  g.restore();
}
export function clickRing(g, t, t0, x, y) { const u = u01(t, t0, t0 + 0.35); if (t < t0 || u >= 1) return; M.ring(g, x, y, 12 + 34 * ease.outCubic(u), { lw: 5, color: "#fff", alpha: 0.9 * (1 - u) }); }
function measure(g, s, size, font = M.FONT) { g.save(); g.font = `${size}px ${font}`; const w = g.measureText(s).width; g.restore(); return w; }
// wide keycap (white cap, dark label), x = centre; press 0..1
export function key(g, label, x, y, { h = 56, size = 26, press = 0, alpha = 1 } = {}) {
  const w = Math.max(56, Math.ceil(measure(g, label, size)) + 30), d = 6 * (1 - press);
  g.save(); g.globalAlpha *= alpha;
  M.rrect(g, x - w / 2, y - h / 2 + 6, w, h, 12); g.fillStyle = "rgba(0,0,0,0.5)"; g.fill();
  M.rrect(g, x - w / 2, y - h / 2 + (6 - d), w, h, 12); g.fillStyle = "#fff"; g.fill();
  M.text(g, label, x, y + (6 - d) + 1, { size, color: C.ink });
  g.restore(); return w;
}
export const pressAt = (t, t0) => (t >= t0 && t < t0 + 0.22 ? Math.sin(Math.PI * (t - t0) / 0.22) : 0);

// ---------- the `\` admin command bar (reference/admin_panel/PLAN.md §2: black 40 % see-through bubble + list,
// selected row = white bar with bold black text, result line with a status dot) ----------
const BAR_FONT = '"Nunito", "Avenir Next", system-ui, sans-serif';
export function commandBar(g, { x = W / 2, top = 196, s = 1.35, typed = "", hint = "", list = [], sel = 0, caret = true, alpha = 1, result = null, resultA = 0 } = {}) {
  g.save(); g.globalAlpha *= alpha;
  const fs = 26 * s, bh = 30 * s + 8, pad = 14 * s;
  g.font = `600 ${fs}px ${BAR_FONT}`;
  const tw = g.measureText(typed).width, hw = hint ? g.measureText(" " + hint).width : 0;
  const bw = Math.max(bh, tw + hw + pad * 2 + (caret ? 6 : 0));
  if (alpha > 0) {
    M.rrect(g, x - bw / 2, top, bw, bh, bh / 2); g.fillStyle = "rgba(0,0,0,0.6)"; g.fill();
    g.textBaseline = "middle"; g.textAlign = "left";
    g.fillStyle = "rgba(255,255,255,0.88)"; g.fillText(typed, x - bw / 2 + pad, top + bh / 2 + 1);
    if (hint) { g.fillStyle = "rgba(255,255,255,0.4)"; g.fillText(" " + hint, x - bw / 2 + pad + tw, top + bh / 2 + 1); }
    if (caret) { g.fillStyle = "#fff"; g.fillRect(x - bw / 2 + pad + tw + 2, top + bh * 0.22, 2.5, bh * 0.56); }
    if (list.length) {
      const rh = 36 * s, ly = top + bh + 10 * s;
      let lw = 132 * s; for (const r of list) lw = Math.max(lw, g.measureText(r).width + 48 * s); lw = Math.min(lw, 420 * s);
      g.save(); M.rrect(g, x - lw / 2, ly, lw, rh * list.length, 12 * s); g.fillStyle = "rgba(0,0,0,0.6)"; g.fill(); g.clip();
      list.forEach((r, i) => {
        const yy = ly + i * rh;
        if (i === sel) { g.fillStyle = "#fff"; g.fillRect(x - lw / 2, yy, lw, rh); }
        g.font = `${i === sel ? 800 : 600} ${fs}px ${BAR_FONT}`; g.textAlign = "center"; g.fillStyle = i === sel ? "#111111" : "#fff";
        g.fillText(r, x, yy + rh / 2 + 1);
      });
      g.restore();
    }
  }
  g.restore();
  if (result && resultA > 0) { // the result line under the bubble
    g.save(); g.globalAlpha *= resultA; const rs = 21 * s; g.font = `600 ${rs}px ${BAR_FONT}`;
    const w = g.measureText(result.text).width + 56 * s, h = 30 * s + 6, y = top + bh + 10 * s;
    M.rrect(g, x - w / 2, y, w, h, h / 2); g.fillStyle = "rgba(0,0,0,0.6)"; g.fill();
    M.dot(g, x - w / 2 + 20 * s, y + h / 2, 5 * s, result.ok ? "#3EE07A" : "#FF5A5A");
    g.fillStyle = "#fff"; g.textAlign = "left"; g.textBaseline = "middle"; g.fillText(result.text, x - w / 2 + 34 * s, y + h / 2 + 1);
    g.restore();
  }
}
// what the bar shows while a command is typed at time t: steps = [{ t, text }] (text typed so far grows at `cps`)
export function typing(t, t0, text, cps = 16) { const n = clamp(Math.floor((t - t0) * cps), 0, text.length); return text.slice(0, n); }
