// mk.js — canvas kit copied from reference/tester_build (2026-10-30) for the gameplay SFX plan videos.
// One 1920x1080 canvas, a hand-stepped clock (tools/record.mjs calls window.__mk.run(t)), seeded randomness, and
// helpers for the INKWAVE look: Fredoka One text, ink blobs + droplets, particles, rings, keycaps, panels, captions.
//
// A video page does:
//   import * as M from "../mk.js";
//   M.boot({ art: { arena: "../art/bg_arena1.jpg" } });
//   M.scene("vfx_hits", 24, (t, g) => { M.bg(g, "arena", t); ...; M.caption(g, t, CAPS); }, { cues: [...] });
// Every scene is a pure function of t, so a frame can be re-drawn at any time in any order.
// SFX: a scene's `cues` ([{t, name, gain, pan}], names from tools/sfx.py) are read by
//   node tools/record.mjs <page> cues <demo>   ->  {duration, cues}  ->  python3 tools/sfx.py mix
import * as K from "./kit.js";
export { K };

export const W = 1920, H = 1080;
export const C = {
  ally: "#ff9f1c", allyDeep: "#d9730b", enemy: "#2f63ff", enemyDeep: "#1c3fb8",
  lime: "#b6f23a", pink: "#ff3d9a", gold: "#ffcf3a", red: "#ff4b4b", white: "#ffffff", ink: "#16182a",
  panel: "rgba(18,20,38,0.86)", panelLine: "rgba(255,255,255,0.14)", dim: "rgba(255,255,255,0.62)",
  // caption category chips
  cat: { VFX: "#35d6ff", SFX: "#ff9f1c", MODEL: "#b48bff", UI: "#b6f23a", FIX: "#ff4b4b", FLOW: "#ffcf3a", ANIM: "#ff6fd1", MAP: "#4be3a0" },
};
export const FONT = '"FredokaLocal", "Fredoka One", system-ui, sans-serif';
export const BODY = '"Nunito", "Avenir Next", system-ui, sans-serif';

// ---------- boot ----------
const scenes = {};
const images = {};
let canvas, g, current = null, captionsOn = true;
export function boot({ art = {}, onReady } = {}) {
  const style = document.createElement("style");
  style.textContent = `@font-face { font-family: "FredokaLocal"; src: url("${new URL("./fonts/FredokaOne-Regular.ttf", import.meta.url)}") format("truetype"); font-display: block; }
    html,body{margin:0;background:#000;overflow:hidden} canvas{display:block}`;
  document.head.appendChild(style);
  canvas = document.createElement("canvas"); canvas.width = W; canvas.height = H;
  document.body.appendChild(canvas); g = canvas.getContext("2d");
  const loads = Object.entries(art).map(([k, src]) => new Promise((res) => {
    const im = new Image(); im.onload = () => { images[k] = im; res(); }; im.onerror = () => { console.error("missing art " + src); res(); }; im.src = src;
  }));
  loads.push(document.fonts.load(`40px "FredokaLocal"`).catch(() => {}));
  Promise.all(loads).then(() => { onReady && onReady(); window.isReady = true; const first = Object.keys(scenes)[0]; if (first) { demo(first, true); run(0); } });
}
export const img = (k) => images[k];

export function scene(name, duration, draw, opts = {}) { scenes[name] = { name, duration, draw, cues: opts.cues || [], prepare: opts.prepare }; }
function demo(name, captions = true) { current = scenes[name]; captionsOn = captions !== false; if (!current) throw new Error("no scene " + name); }
async function run(t) {
  if (current.prepare) await current.prepare(t);   // e.g. load the image-sequence frame for t before drawing
  g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = "source-over"; g.filter = "none";
  g.clearRect(0, 0, W, H); g.fillStyle = "#000"; g.fillRect(0, 0, W, H);
  current.draw(t, g, { captions: captionsOn });
}
window.__mk = {
  demo, run,
  still: (name, t) => { demo(name, true); return run(t); },
  get durations() { const o = {}; for (const k in scenes) o[k] = scenes[k].duration; return o; },
  cues: (name) => ({ duration: scenes[name].duration, cues: scenes[name].cues }),
};

// ---------- maths ----------
export const clamp = K.clamp, lerp = K.lerp;
export const ease = { outQuart: K.outQuart, outCubic: K.outCubic, inCubic: K.inCubic, inOutSine: K.inOutSine, outBack: K.outBack };
export const u01 = (t, a, b) => clamp((t - a) / (b - a), 0, 1);           // progress of t through [a, b]
export const pulse = (t, a, d) => (t >= a && t <= a + d ? Math.sin(Math.PI * (t - a) / d) : 0);
export function rand(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }; }
export function hexA(hex, a) { const n = parseInt(hex.slice(1), 16); return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`; }
export function shade(hex, k) { // k<0 darker, k>0 lighter
  const n = parseInt(hex.slice(1), 16); let r = (n >> 16) & 255, gg = (n >> 8) & 255, b = n & 255;
  const f = (c) => Math.round(k < 0 ? c * (1 + k) : c + (255 - c) * k);
  return `rgb(${f(r)},${f(gg)},${f(b)})`;
}

// ---------- backgrounds ----------
// bg: a game still, slow drift/zoom so it doesn't look frozen; shake = {t0, amp, dur} camera shake events
export function bg(gg, key, t, { zoom = 1.04, drift = 18, shake = [], dark = 0, blur = 0 } = {}) {
  const im = images[key]; if (!im) return;
  let sx = 0, sy = 0;
  for (const s of shake) { const u = (t - s.t0) / s.dur; if (u >= 0 && u < 1) { const a = s.amp * (1 - u) * (1 - u); sx += Math.sin(t * 91) * a; sy += Math.cos(t * 77) * a; } }
  const z = zoom + 0.012 * Math.sin(t * 0.15);
  const w = W * z, h = H * z;
  gg.save(); if (blur) gg.filter = `blur(${blur}px)`;
  gg.drawImage(im, (W - w) / 2 + Math.sin(t * 0.11) * drift + sx, (H - h) / 2 + Math.cos(t * 0.09) * drift * 0.5 + sy, w, h);
  gg.restore();
  if (dark) { gg.fillStyle = `rgba(6,8,20,${dark})`; gg.fillRect(0, 0, W, H); }
}
export function shakeOffset(t, events) { let x = 0, y = 0; for (const s of events) { const u = (t - s.t0) / s.dur; if (u >= 0 && u < 1) { const a = s.amp * (1 - u) * (1 - u); x += Math.sin(t * 91) * a; y += Math.cos(t * 77) * a; } } return { x, y }; }
export function vignette(gg, a = 0.45, color = "0,0,0") {
  const r = gg.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 0.95);
  r.addColorStop(0, `rgba(${color},0)`); r.addColorStop(1, `rgba(${color},${a})`);
  gg.fillStyle = r; gg.fillRect(0, 0, W, H);
}
export function edgeGlow(gg, color, a) { // coloured screen-edge wash (low HP, enemy ink, damage direction)
  if (a <= 0) return; const r = gg.createRadialGradient(W / 2, H / 2, H * 0.3, W / 2, H / 2, H * 0.9);
  r.addColorStop(0, hexA(color, 0)); r.addColorStop(1, hexA(color, a)); gg.fillStyle = r; gg.fillRect(0, 0, W, H);
}

// ---------- text ----------
export function text(gg, s, x, y, { size = 40, color = "#fff", align = "center", base = "middle", font = FONT, stroke = 0, strokeColor = "rgba(10,12,30,0.85)", alpha = 1, weight = "", shadow = 0, maxW } = {}) {
  gg.save(); gg.globalAlpha *= alpha; gg.font = `${weight} ${size}px ${font}`; gg.textAlign = align; gg.textBaseline = base;
  if (shadow) { gg.shadowColor = "rgba(0,0,0,0.45)"; gg.shadowBlur = shadow; gg.shadowOffsetY = shadow * 0.3; }
  if (stroke) { gg.lineJoin = "round"; gg.lineWidth = stroke; gg.strokeStyle = strokeColor; gg.strokeText(s, x, y, maxW); }
  gg.fillStyle = color; gg.fillText(s, x, y, maxW); gg.restore();
}
export function wrap(gg, s, maxW, size, font = BODY) { gg.save(); gg.font = `${size}px ${font}`; const words = s.split(" "); const lines = []; let cur = "";
  for (const w of words) { const t = cur ? cur + " " + w : w; if (gg.measureText(t).width > maxW && cur) { lines.push(cur); cur = w; } else cur = t; }
  if (cur) lines.push(cur); gg.restore(); return lines; }

// ---------- shapes ----------
export function rrect(gg, x, y, w, h, r) { r = Math.min(r, w / 2, h / 2); gg.beginPath(); gg.moveTo(x + r, y); gg.arcTo(x + w, y, x + w, y + h, r); gg.arcTo(x + w, y + h, x, y + h, r); gg.arcTo(x, y + h, x, y, r); gg.arcTo(x, y, x + w, y, r); gg.closePath(); }
export function panel(gg, x, y, w, h, { r = 22, fill = C.panel, line = C.panelLine, lw = 2, alpha = 1, glow } = {}) {
  gg.save(); gg.globalAlpha *= alpha; if (glow) { gg.shadowColor = glow; gg.shadowBlur = 30; }
  rrect(gg, x, y, w, h, r); gg.fillStyle = fill; gg.fill(); gg.shadowBlur = 0; if (line) { gg.lineWidth = lw; gg.strokeStyle = line; gg.stroke(); } gg.restore();
}
export function keycap(gg, label, x, y, { size = 56, pressed = 0, alpha = 1, color = "#fff", ink = C.ink } = {}) {
  gg.save(); gg.globalAlpha *= alpha; const d = 6 * (1 - pressed);
  rrect(gg, x - size / 2, y - size / 2 + 6, size, size, size * 0.22); gg.fillStyle = "rgba(0,0,0,0.45)"; gg.fill();
  rrect(gg, x - size / 2, y - size / 2 + (6 - d), size, size, size * 0.22); gg.fillStyle = color; gg.fill();
  text(gg, label, x, y + (6 - d) + 1, { size: size * (label.length > 2 ? 0.32 : 0.5), color: ink });
  gg.restore();
}
export function ring(gg, x, y, r, { lw = 6, color = "#fff", alpha = 1, from = 0, to = Math.PI * 2 } = {}) {
  if (alpha <= 0 || r <= 0) return; gg.save(); gg.globalAlpha *= alpha; gg.beginPath(); gg.arc(x, y, r, from - Math.PI / 2, to - Math.PI / 2); gg.lineWidth = lw; gg.strokeStyle = color; gg.lineCap = "round"; gg.stroke(); gg.restore();
}
export function dot(gg, x, y, r, color, alpha = 1) { if (r <= 0 || alpha <= 0) return; gg.save(); gg.globalAlpha *= alpha; gg.beginPath(); gg.arc(x, y, r, 0, Math.PI * 2); gg.fillStyle = color; gg.fill(); gg.restore(); }
export function glow(gg, x, y, r, color, a = 0.6) { if (r <= 0 || a <= 0) return; const rg = gg.createRadialGradient(x, y, 0, x, y, r); rg.addColorStop(0, hexA(color, a)); rg.addColorStop(1, hexA(color, 0)); gg.fillStyle = rg; gg.fillRect(x - r, y - r, r * 2, r * 2); }

// blob: a wobbly ink splat outline (closed path). seed fixes its shape; lumps = arm count; spike 0..1 = how spiky
export function blobPath(gg, x, y, r, { seed = 1, lumps = 9, spike = 0.35, rot = 0, squash = 1 } = {}) {
  const R = rand(seed); const pts = []; const n = lumps * 2;
  for (let i = 0; i < n; i++) { const a = rot + (i / n) * Math.PI * 2; const k = i % 2 ? 1 - spike * (0.5 + R() * 0.5) : 1 + spike * R() * 0.6; pts.push([x + Math.cos(a) * r * k, y + Math.sin(a) * r * k * squash]); }
  gg.beginPath();
  for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; const mx = (p[0] + q[0]) / 2, my = (p[1] + q[1]) / 2; if (i === 0) gg.moveTo(mx, my); else gg.quadraticCurveTo(p[0], p[1], mx, my); }
  const p = pts[0], q = pts[1]; gg.quadraticCurveTo(p[0], p[1], (p[0] + q[0]) / 2, (p[1] + q[1]) / 2); gg.closePath();
}
// inkSplat: a glossy ink splat with droplets around it; grow 0..1 (use K.land for the punch), alpha
export function inkSplat(gg, x, y, r, color, { seed = 1, grow = 1, alpha = 1, drops = 7, gloss = true, squash = 1, rot = 0 } = {}) {
  if (grow <= 0 || alpha <= 0) return; const R = rand(seed + 99);
  gg.save(); gg.globalAlpha *= alpha;
  blobPath(gg, x, y, r * grow, { seed, squash, rot }); gg.fillStyle = color; gg.fill();
  if (gloss) { gg.save(); blobPath(gg, x, y, r * grow, { seed, squash, rot }); gg.clip(); const lg = gg.createLinearGradient(x, y - r, x, y + r); lg.addColorStop(0, "rgba(255,255,255,0.35)"); lg.addColorStop(0.45, "rgba(255,255,255,0)"); lg.addColorStop(1, "rgba(0,0,0,0.18)"); gg.fillStyle = lg; gg.fillRect(x - r * 1.6, y - r * 1.6, r * 3.2, r * 3.2); gg.restore(); }
  for (let i = 0; i < drops; i++) { const a = R() * Math.PI * 2; const d = r * (1.15 + R() * 0.7) * grow; dot(gg, x + Math.cos(a) * d, y + Math.sin(a) * d * squash, r * (0.06 + R() * 0.1) * grow, color); }
  gg.restore();
}
// burst: deterministic particles flying out from (x,y) since t0. kind "drop" (gravity ink drops) | "spark" | "bubble"
export function burst(gg, t, t0, x, y, { n = 18, speed = 600, life = 0.7, size = 10, color = "#fff", seed = 3, gravity = 1400, kind = "drop", spread = Math.PI * 2, dir = -Math.PI / 2 } = {}) {
  const dt = t - t0; if (dt < 0 || dt > life * 1.6) return; const R = rand(seed);
  gg.save();
  for (let i = 0; i < n; i++) {
    const a = dir + (R() - 0.5) * spread, v = speed * (0.45 + R() * 0.7), L = life * (0.6 + R() * 0.6); if (dt > L) { R(); continue; }
    const u = dt / L; const px = x + Math.cos(a) * v * dt, py = y + Math.sin(a) * v * dt + 0.5 * gravity * dt * dt; const s = size * (0.5 + R() * 0.8);
    if (kind === "spark") { gg.globalAlpha = 1 - u; gg.strokeStyle = color; gg.lineWidth = s * 0.35; gg.lineCap = "round"; gg.beginPath(); gg.moveTo(px, py); gg.lineTo(px - Math.cos(a) * s * 3 * (1 - u), py - Math.sin(a) * s * 3 * (1 - u)); gg.stroke(); }
    else if (kind === "bubble") { gg.globalAlpha = (1 - u) * 0.9; gg.beginPath(); gg.arc(px, py, s * (0.6 + u * 0.6), 0, Math.PI * 2); gg.strokeStyle = color; gg.lineWidth = 2.5; gg.stroke(); }
    else { gg.globalAlpha = 1 - u * u; gg.beginPath(); gg.ellipse(px, py, s * (1 - u * 0.5), s * (1 - u * 0.5) * 1.15, 0, 0, Math.PI * 2); gg.fillStyle = color; gg.fill(); }
  }
  gg.restore();
}
// trail: an ink shot streak from a to b with progress u (0..1) and a head blob
export function shot(gg, ax, ay, bx, by, u, color, { width = 10, len = 0.22, alpha = 1 } = {}) {
  if (u <= 0 || u > 1.05) return; const h = clamp(u, 0, 1), tl = clamp(u - len, 0, 1);
  const hx = lerp(ax, bx, h), hy = lerp(ay, by, h), tx = lerp(ax, bx, tl), ty = lerp(ay, by, tl);
  gg.save(); gg.globalAlpha *= alpha; const lg = gg.createLinearGradient(tx, ty, hx, hy); lg.addColorStop(0, hexA(color, 0)); lg.addColorStop(1, hexA(color, 1));
  gg.strokeStyle = lg; gg.lineWidth = width; gg.lineCap = "round"; gg.beginPath(); gg.moveTo(tx, ty); gg.lineTo(hx, hy); gg.stroke(); dot(gg, hx, hy, width * 0.9, color); dot(gg, hx - width * 0.25, hy - width * 0.25, width * 0.3, "#fff", 0.6); gg.restore();
}
// crosshair: a simple 4-tick reticle with optional hit tint and spread
export function crosshair(gg, x, y, { spread = 18, color = "#fff", alpha = 1, size = 14, hit = 0, hitColor = "#fff" } = {}) {
  gg.save(); gg.globalAlpha *= alpha; gg.strokeStyle = color; gg.lineWidth = 4; gg.lineCap = "round"; gg.shadowColor = "rgba(0,0,0,0.5)"; gg.shadowBlur = 4;
  for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2; gg.beginPath(); gg.moveTo(x + Math.cos(a) * spread, y + Math.sin(a) * spread); gg.lineTo(x + Math.cos(a) * (spread + size), y + Math.sin(a) * (spread + size)); gg.stroke(); }
  dot(gg, x, y, 3, color);
  if (hit > 0) { gg.strokeStyle = hitColor; gg.globalAlpha = alpha * hit; gg.lineWidth = 5; const s = 12 + 10 * (1 - hit), e = s + 16;
    for (let i = 0; i < 4; i++) { const a = Math.PI / 4 + i * Math.PI / 2; gg.beginPath(); gg.moveTo(x + Math.cos(a) * s, y + Math.sin(a) * s); gg.lineTo(x + Math.cos(a) * e, y + Math.sin(a) * e); gg.stroke(); } }
  gg.restore();
}
// a simple stand-in player silhouette (back view) for mock-ups that need a character over a still
export function squidkid(gg, x, y, s, color, { alpha = 1, squid = 0, lean = 0 } = {}) {
  gg.save(); gg.globalAlpha *= alpha; gg.translate(x, y); gg.rotate(lean); gg.scale(s, s);
  if (squid > 0) { // squid form: a flattened teardrop
    const k = squid; gg.scale(1 + 0.4 * k, 1 - 0.55 * k); }
  rrect(gg, -34, -150, 68, 90, 30); gg.fillStyle = "#f2d6b3"; gg.fill();               // head
  rrect(gg, -40, -70, 80, 90, 22); gg.fillStyle = "#e8e8ee"; gg.fill();                // body
  rrect(gg, -26, -62, 52, 64, 14); gg.fillStyle = color; gg.fill();                    // ink tank
  rrect(gg, -20, -56, 14, 50, 7); gg.fillStyle = "rgba(255,255,255,0.45)"; gg.fill();  // tank gloss
  rrect(gg, -36, 18, 30, 40, 10); gg.fillStyle = "#3a3d52"; gg.fill(); rrect(gg, 6, 18, 30, 40, 10); gg.fill(); // legs
  gg.restore();
}

// ---------- captions / labels ----------
// title card: big centred card at the start of a video. t in seconds; shows 0..dur then wipes away
export function titleCard(gg, t, { cat = "VFX", title, sub, dur = 2.2 } = {}) {
  if (t > dur + 0.5) return; const inU = ease.outCubic(u01(t, 0, 0.45)), outU = u01(t, dur, dur + 0.45);
  const a = 1 - outU; if (a <= 0) return;
  gg.save(); gg.fillStyle = `rgba(8,10,24,${0.72 * a})`; gg.fillRect(0, 0, W, H);
  const y = H / 2 - 40 + (1 - inU) * 40;
  const col = C.cat[cat] || "#fff";
  gg.font = `38px ${FONT}`; const cw = gg.measureText(cat).width; const sr = Math.max(70, cw * 0.62 + 14); // splat grows to fit long words (MODEL)
  inkSplat(gg, W / 2 - 520, y - 8, sr, col, { seed: 41, grow: K.land(t, K.Presets.Splat, 1).s, alpha: a, drops: 6 });
  text(gg, cat, W / 2 - 520, y - 6, { size: 38, color: C.ink, alpha: a, maxW: sr * 1.7 });
  text(gg, title, W / 2 - 420, y - 22, { size: 74, align: "left", stroke: 10, alpha: a });
  if (sub) text(gg, sub, W / 2 - 418, y + 48, { size: 30, align: "left", color: "rgba(255,255,255,0.85)", font: BODY, weight: 700, alpha: a });
  text(gg, "InkShot gameplay SFX plan · real ElevenLabs sounds over in-game stills", W / 2, H - 70, { size: 22, color: "rgba(255,255,255,0.6)", font: BODY, weight: 700, alpha: a });
  gg.restore();
}
// label: lower-third that names the item being shown. Show it in [a, b].
export function label(gg, t, a, b, { id, cat = "VFX", title, line, side = "left" } = {}) {
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = ease.outBack(clamp((t - a) / 0.35, 0, 1), 1.2), outU = u01(t, b, b + 0.3), al = (1 - outU) * clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff"; const w = 820, h = line ? 118 : 78; const x = side === "left" ? 60 - (1 - inU) * 80 : W - 60 - w + (1 - inU) * 80, y = H - 60 - h;
  gg.save(); gg.globalAlpha = al;
  panel(gg, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.88)", line: hexA(col, 0.65), lw: 3 });
  rrect(gg, x + 18, y + 18, 120, 42, 12); gg.fillStyle = col; gg.fill();
  text(gg, id ? `${cat} ${id}` : cat, x + 78, y + 40, { size: 24, color: C.ink });
  text(gg, title, x + 156, y + 40, { size: 34, align: "left", maxW: w - 176 });
  if (line) text(gg, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: BODY, weight: 700, maxW: w - 44 });
  gg.restore();
}
// caption track helper: CAPS = [{a, b, id, cat, title, line}] → draws whichever is live
export function captions(gg, t, caps, on = true) { if (!on) return; for (const c of caps) label(gg, t, c.a, c.b, c); }
// sound tag: speaker pill + live waveform bars, so a silent viewer still sees which sound plays (SFX videos)
export function soundTag(gg, t, t0, name, { x = W - 520, y = 70, dur = 1.1, color = C.cat.SFX } = {}) {
  const dt = t - t0; if (dt < 0 || dt > dur + 0.3) return; const a = clamp(dt / 0.08, 0, 1) * (1 - u01(dt, dur, dur + 0.3));
  gg.save(); gg.globalAlpha = a; panel(gg, x, y, 460, 64, { r: 32, fill: "rgba(12,14,30,0.85)", line: hexA(color, 0.7), lw: 3 });
  // speaker
  gg.fillStyle = color; gg.beginPath(); gg.moveTo(x + 26, y + 24); gg.lineTo(x + 38, y + 24); gg.lineTo(x + 52, y + 12); gg.lineTo(x + 52, y + 52); gg.lineTo(x + 38, y + 40); gg.lineTo(x + 26, y + 40); gg.closePath(); gg.fill();
  for (let i = 0; i < 14; i++) { const e = Math.exp(-dt * 3.5) * (0.35 + 0.65 * Math.abs(Math.sin(dt * 22 + i * 1.7))); const hh = 8 + 40 * e; rrect(gg, x + 70 + i * 9, y + 32 - hh / 2, 5, hh, 2.5); gg.fill(); }
  text(gg, name, x + 205, y + 33, { size: 26, align: "left", maxW: 240 });
  gg.restore();
}
// mock badge in a corner (always on, small)
export function mockBadge(gg, cat = "VFX") { // pill sized to its text
  const col = C.cat[cat] || "#fff", label = `MOCK-UP · ${cat}`;
  gg.save(); gg.font = `20px ${FONT}`; const w = Math.max(214, 64 + gg.measureText(label).width + 22);
  panel(gg, 24, 22, w, 40, { r: 20, fill: "rgba(12,14,30,0.7)", line: hexA(col, 0.6), lw: 2 }); dot(gg, 48, 42, 8, col); text(gg, label, 64, 43, { size: 20, align: "left" }); gg.restore(); }

// ---------- image sequences (Blender renders etc.) ----------
// seq: frames "<dir>/f00000.jpg"... rendered at `fps`; seg(t) maps scene time -> frame index (default t*fps, clamped).
// Pass seq.prepare as the scene's `prepare` (or call it from your own) so the frame is loaded before drawing.
//   const S = M.seq("../../models/frames", 15, 600); M.scene("models", 40, (t, g) => { S.draw(g, t); ... }, { prepare: S.prepare });
export function seq(dir, fps, count, { seg } = {}) {
  const cache = new Map(); const idx = (t) => Math.max(0, Math.min(count - 1, seg ? seg(t) : Math.floor(t * fps)));
  const name = (i) => `${dir}/f${String(i).padStart(5, "0")}.jpg`;
  const load = (i) => { if (cache.has(i)) return cache.get(i); const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + name(i)); res(null); }; im.src = name(i); }); cache.set(i, p); if (cache.size > 40) cache.delete(cache.keys().next().value); return p; };
  let cur = null;
  return {
    async prepare(t) { cur = await load(idx(t)); },
    draw(gg, t, { x = 0, y = 0, w = W, h = H } = {}) { if (cur) gg.drawImage(cur, x, y, w, h); },
    index: idx,
  };
}
