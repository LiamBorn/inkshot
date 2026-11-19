// ctf.js: "Capture the Flag, made clear" mock-up (tester build plan items Q2, Q3, Q4, Q5; Q1 flag drawn simply).
// Pure function of t. Helpers below are local to this video (flag, markers, status pills, beacon, confetti).
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
M.boot({ art: { hud: "../art/bg_hud.jpg", a1: "../art/bg_arena1.jpg", a2: "../art/bg_arena2.jpg", tp1: "../art/bg_tp1.jpg" } });

const US = C.ally, THEM = C.enemy;            // world ink (orange = yours, blue = theirs)
const HUD_US = C.lime, HUD_THEM = C.pink;     // HUD team colours on bg_hud
const GREY = "#a3a9bd";
const DUR = 52;

// scene windows [start, end)
const S = { today: 0, strip: 8.5, marks: 16.7, carry: 24.9, vfx: 31.1, sound: 42.3, recap: 49.5 };
const CUTS = [S.strip, S.marks, S.carry, S.vfx, S.vfx + 8.1, S.sound, S.recap];

const CAPS = [
  { a: 2.9, b: 8.2, cat: "UI", title: "Today in Capture the Flag", line: "No markers, a grey-box flag, one Alert for good and bad news" },
  { a: 8.9, b: 16.4, id: "Q2", cat: "UI", title: "Flag status strip", line: "HOME, TAKEN (and by whom) or DROPPED with a 15 s return ring" },
  { a: 17.0, b: 24.6, id: "Q2", cat: "UI", title: "World markers + off-screen arrows", line: "TAKE, HOME, ESCORT and DEFEND pins; edge arrows with distance" },
  { a: 25.2, b: 30.8, id: "Q4", cat: "UI", title: "Carrier banner", line: "Tells the carrier to walk home: swimming drops the flag" },
  { a: 31.4, b: 42.0, id: "Q3", cat: "UI", title: "Flag event VFX", line: "Pickup burst, carrier trail, dropped-flag beacon, capture blast" },
  { a: 42.6, b: 49.2, id: "Q5", cat: "UI", title: "Good news vs bad news", line: "Our pickup rings a bright chime; theirs sounds an alarm" },
];

// ---------- background view + image->screen mapping (matches M.bg's drift/zoom, no shake) ----------
const VIEW = { hud: { zoom: 1.0, drift: 0 }, a1: { zoom: 1.04, drift: 16 }, a2: { zoom: 1.05, drift: 12 }, tp1: { zoom: 1.03, drift: 10 } };
function P(t, key, x, y) {
  const v = VIEW[key]; const z = v.zoom + 0.012 * Math.sin(t * 0.15);
  const ox = (W - W * z) / 2 + Math.sin(t * 0.11) * v.drift, oy = (H - H * z) / 2 + Math.cos(t * 0.09) * v.drift * 0.5;
  return [ox + x * z, oy + y * z, z];
}
const bgv = (g, key, t, extra = {}) => M.bg(g, key, t, { ...VIEW[key], ...extra });

// ---------- small helpers ----------
const lerp = M.lerp, clamp = M.clamp, u01 = M.u01;
function tag(g, kind, x = 24, y = 72, alpha = 1) {
  const planned = kind === "PLANNED"; const w = planned ? 170 : 134;
  g.save(); g.globalAlpha *= alpha;
  M.panel(g, x, y, w, 42, { r: 21, fill: planned ? C.lime : GREY, line: "rgba(10,12,30,0.5)", lw: 2 });
  M.text(g, kind, x + w / 2, y + 22, { size: 24, color: C.ink }); g.restore();
}
function rrSub(g, x, y, w, h, r) { g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath(); }
function spotlight(g, x, y, w, h, a) { if (a <= 0) return; g.save(); g.beginPath(); g.rect(0, 0, W, H); rrSub(g, x, y, w, h, 30); g.fillStyle = `rgba(6,8,20,${a})`; g.fill("evenodd"); g.restore(); }
function xmark(g, x, y, r, color = GREY, alpha = 1) {
  g.save(); g.globalAlpha *= alpha; M.dot(g, x, y, r, color); g.strokeStyle = C.ink; g.lineWidth = r * 0.28; g.lineCap = "round";
  const k = r * 0.42; g.beginPath(); g.moveTo(x - k, y - k); g.lineTo(x + k, y + k); g.moveTo(x + k, y - k); g.lineTo(x - k, y + k); g.stroke(); g.restore();
}
function popIn(L, a, dur = 1) { return L < a ? 0 : K.land(L - a, K.Presets.Panel, dur).s; }
function fadeWin(L, a, b, fi = 0.2, fo = 0.3) { return clamp((L - a) / fi, 0, 1) * (1 - u01(L, b, b + fo)); }

// ---------- the flag (Q1 stand-in: pole + waving notched banner in team ink) ----------
function flag(g, x, y, h, color, t, o = {}) {
  const { dir = 1, bw = h * 0.6, bh = h * 0.38, alpha = 1, speed = 6, phase = 0, lean = 0, emblem = true } = o;
  const amp = o.amp !== undefined ? o.amp : bh * 0.16;
  if (alpha <= 0 || h <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(lean);
  const pw = Math.max(3, h * 0.045), top = -h;
  M.rrect(g, -pw / 2, top - pw, pw, h + pw, pw / 2); g.fillStyle = "#eef0f7"; g.fill();
  g.lineWidth = Math.max(1.5, pw * 0.3); g.strokeStyle = "rgba(20,22,40,0.55)"; g.stroke();
  M.dot(g, 0, top - pw * 1.2, pw * 0.95, C.gold);
  const N = 14, x0 = dir * pw * 0.5, y0 = top + pw * 0.3;
  const wv = (u) => amp * u * Math.sin(u * 5 - t * speed + phase);
  const TX = [], TY = [], BY = [];
  for (let i = 0; i <= N; i++) { const u = i / N, w = wv(u); TX.push(x0 + dir * u * bw); TY.push(y0 + w); BY.push(y0 + bh + w * 1.1 - u * bh * 0.06); }
  const path = () => { g.beginPath(); g.moveTo(TX[0], TY[0]); for (let i = 1; i <= N; i++) g.lineTo(TX[i], TY[i]);
    g.lineTo(x0 + dir * bw * 0.84, (TY[N] + BY[N]) / 2); g.lineTo(TX[N], BY[N]); for (let i = N - 1; i >= 0; i--) g.lineTo(TX[i], BY[i]); g.closePath(); };
  path(); g.fillStyle = color; g.fill();
  g.save(); g.clip();
  for (let i = 0; i < N; i++) { const u = (i + 0.5) / N, s = Math.cos(u * 5 - t * speed + phase), k = Math.min(1, u * 2.2);
    g.beginPath(); g.moveTo(TX[i], TY[i] - 2); g.lineTo(TX[i + 1], TY[i + 1] - 2); g.lineTo(TX[i + 1], BY[i + 1] + 2); g.lineTo(TX[i], BY[i] + 2); g.closePath();
    g.fillStyle = s < 0 ? `rgba(0,0,0,${0.2 * -s * k})` : `rgba(255,255,255,${0.16 * s * k})`; g.fill(); }
  const lg = g.createLinearGradient(0, y0, 0, y0 + bh); lg.addColorStop(0, "rgba(255,255,255,0.28)"); lg.addColorStop(0.35, "rgba(255,255,255,0)"); lg.addColorStop(1, "rgba(0,0,0,0.12)");
  g.fillStyle = lg; g.fillRect(Math.min(x0, x0 + dir * bw) - 4, y0 - bh, bw + 8, bh * 3);
  g.restore();
  path(); g.lineJoin = "round"; g.lineWidth = Math.max(2, h * 0.012); g.strokeStyle = M.shade(color, -0.45); g.stroke();
  if (emblem && h > 70) { // white ink drop emblem
    const u = 0.4, ex = x0 + dir * u * bw, ey = y0 + bh * 0.52 + wv(u) * 1.05, r = bh * 0.19;
    g.beginPath(); g.moveTo(ex, ey - r * 1.5); g.quadraticCurveTo(ex + r * 0.95, ey - r * 0.35, ex + r, ey + r * 0.2);
    g.arc(ex, ey + r * 0.2, r, 0, Math.PI, false); g.quadraticCurveTo(ex - r * 0.95, ey - r * 0.35, ex, ey - r * 1.5);
    g.closePath(); g.fillStyle = "rgba(255,255,255,0.92)"; g.fill();
  }
  g.restore();
}
// small static flag glyph for HUD pieces and marker badges
function flagGlyph(g, cx, cy, s, color, { alpha = 1, line = "rgba(10,12,30,0.6)" } = {}) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha;
  const px = cx - s * 0.28, top = cy - s * 0.48, bot = cy + s * 0.48;
  g.lineCap = "round"; g.strokeStyle = line; g.lineWidth = s * 0.14; g.beginPath(); g.moveTo(px, bot); g.lineTo(px, top); g.stroke();
  g.strokeStyle = "#fff"; g.lineWidth = s * 0.08; g.beginPath(); g.moveTo(px, bot); g.lineTo(px, top); g.stroke();
  g.beginPath(); g.moveTo(px + s * 0.03, top); g.quadraticCurveTo(px + s * 0.38, top - s * 0.08, px + s * 0.72, top + s * 0.04);
  g.lineTo(px + s * 0.56, top + s * 0.24); g.lineTo(px + s * 0.72, top + s * 0.44); g.quadraticCurveTo(px + s * 0.38, top + s * 0.52, px + s * 0.03, top + s * 0.42); g.closePath();
  g.fillStyle = color; g.fill(); g.lineJoin = "round"; g.lineWidth = s * 0.06; g.strokeStyle = line; g.stroke();
  g.restore();
}
// ground ellipse ring (stand / return timer / capture ring); from..to in 0..1 of a turn
function gring(g, x, y, rx, ry, { color = "#fff", lw = 6, alpha = 1, from = 0, to = 1, fill } = {}) {
  if (alpha <= 0 || rx <= 0) return; g.save(); g.globalAlpha *= alpha;
  if (fill) { g.beginPath(); g.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); g.fillStyle = fill; g.fill(); }
  if (to - from > 0.001) { g.beginPath(); g.ellipse(x, y, rx, ry, 0, -Math.PI / 2 + from * Math.PI * 2, -Math.PI / 2 + to * Math.PI * 2); g.lineWidth = lw; g.strokeStyle = color; g.lineCap = "round"; g.stroke(); }
  g.restore();
}
function stand(g, x, y, rx, color, t, alpha = 1) {
  const ry = rx * 0.3; gring(g, x, y, rx, ry, { color, lw: rx * 0.07, alpha, fill: M.hexA(color, 0.32) });
  gring(g, x, y, rx * 0.72, ry * 0.72, { color: "rgba(255,255,255,0.55)", lw: rx * 0.025, alpha });
}

// ---------- markers ----------
function cardSize(g, word, dist) {
  g.save(); g.font = `30px ${M.FONT}`; const ww = g.measureText(word).width; g.font = `24px ${M.FONT}`; const dw = dist ? g.measureText(dist).width : 0; g.restore();
  return { w: 74 + Math.max(ww, dw) + 22, h: dist ? 72 : 56 };
}
function card(g, cx, cy, { word, dist, color, flagColor = color, alpha = 1, scale = 1 }) {
  if (alpha <= 0 || scale <= 0) return; const { w, h } = cardSize(g, word, dist);
  g.save(); g.globalAlpha *= alpha; g.translate(cx, cy); g.scale(scale, scale);
  const x = -w / 2, y = -h / 2;
  M.panel(g, x, y, w, h, { r: 18, fill: "rgba(14,16,34,0.9)", line: color, lw: 4 });
  M.dot(g, x + 38, 0, 25, flagColor); flagGlyph(g, x + 39, 1, 30, "#fff", { line: "rgba(10,12,30,0.35)" });
  M.text(g, word, x + 74, dist ? y + 25 : 1, { size: 30, align: "left" });
  if (dist) M.text(g, dist, x + 74, y + 53, { size: 24, align: "left", color: "rgba(255,255,255,0.75)" });
  g.restore();
}
function worldPin(g, tx, ty, o) {
  const { w, h } = cardSize(g, o.word, o.dist); const s = o.scale === undefined ? 1 : o.scale; const cy = ty - 20 - h / 2 * s;
  if ((o.alpha || 1) <= 0 || s <= 0) return;
  g.save(); g.globalAlpha *= o.alpha === undefined ? 1 : o.alpha;
  g.beginPath(); g.moveTo(tx - 12 * s, cy + h / 2 * s - 2); g.lineTo(tx + 12 * s, cy + h / 2 * s - 2); g.lineTo(tx, ty); g.closePath(); g.fillStyle = o.color; g.fill();
  g.restore();
  card(g, tx, cy, o);
}
const EDGE = { l: 40, r: 40, t: 150, b: 40 };
const onScreen = (x, y) => x > 90 && x < W - 90 && y > 170 && y < H - 60;
function edgePin(g, tx, ty, o) {
  const sc = o.scale === undefined ? 1 : o.scale; if (sc <= 0.01) return;
  const { w, h } = cardSize(g, o.word, o.dist);
  const cx = clamp(tx, EDGE.l + w / 2 + 34, W - EDGE.r - w / 2 - 34), cy = clamp(ty, EDGE.t + h / 2 + 34, H - EDGE.b - h / 2 - 34);
  let dx = tx - cx, dy = ty - cy; const d = Math.hypot(dx, dy) || 1; dx /= d; dy /= d;
  const k = Math.min(Math.abs(dx) > 1e-4 ? (w / 2) / Math.abs(dx) : 1e9, Math.abs(dy) > 1e-4 ? (h / 2) / Math.abs(dy) : 1e9);
  const bx = cx + dx * (k + 6), by = cy + dy * (k + 6), tl = 26 + 4 * Math.sin((o.t || 0) * 8);
  g.save(); g.globalAlpha *= (o.alpha === undefined ? 1 : o.alpha) * clamp(sc, 0, 1);
  g.beginPath(); g.moveTo(bx + dx * tl, by + dy * tl); g.lineTo(bx - dy * 17, by + dx * 17); g.lineTo(bx + dy * 17, by - dx * 17); g.closePath();
  g.fillStyle = o.color; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(10,12,30,0.6)"; g.stroke();
  g.restore();
  card(g, cx, cy, o);
}
function pin(g, tx, ty, o) { if (onScreen(tx, ty)) worldPin(g, tx, ty, o); else edgePin(g, tx, ty, o); }

// ---------- characters ----------
function kid(g, x, y, s, color, t, { flagColor, run = 0, dir = 1, alpha = 1, flagAlpha = 1 } = {}) {
  if (alpha <= 0) return;
  const bob = run ? -Math.abs(Math.sin(t * 11)) * 7 * s : 0;
  M.squidkid(g, x, y + bob, s, color, { alpha, lean: run * dir * 0.08 });
  if (flagColor) flag(g, x + 20 * s, y + bob - 6 * s, 250 * s, flagColor, t, { dir: run ? -dir : 1, bw: 125 * s, bh: 80 * s, alpha: alpha * flagAlpha, speed: run ? 11 : 6, lean: run ? -dir * 0.1 : 0 });
}

// ---------- VFX ----------
function beacon(g, x, y, color, t, { alpha = 1, w = 62, top = -40 } = {}) {
  if (alpha <= 0) return; const hgt = y - top, n = 28;
  g.save();
  const lg = g.createLinearGradient(x - w, 0, x + w, 0);
  lg.addColorStop(0, M.hexA(color, 0)); lg.addColorStop(0.22, M.hexA(color, 0.55)); lg.addColorStop(0.42, "rgba(255,255,255,0.8)"); lg.addColorStop(0.5, "rgba(255,255,255,0.95)"); lg.addColorStop(0.58, "rgba(255,255,255,0.8)"); lg.addColorStop(0.78, M.hexA(color, 0.55)); lg.addColorStop(1, M.hexA(color, 0));
  g.fillStyle = lg;
  for (let i = 0; i < n; i++) { const a = alpha * Math.pow(1 - i / n, 1.25) * (0.86 + 0.14 * Math.sin(t * 7 + i * 0.7)); g.globalAlpha = a; const y1 = y - hgt * (i + 1) / n; g.fillRect(x - w, y1, w * 2, hgt / n + 1); }
  g.restore();
  M.glow(g, x, y, w * 2.4, color, 0.55 * alpha);
}
function confetti(g, t, t0, x, y, { n = 80, seed = 9, colors = [US, C.allyDeep, "#ffffff", C.gold], alpha = 1 } = {}) {
  const dt = t - t0; if (dt < 0 || dt > 3.4) return; const R = M.rand(seed);
  g.save();
  for (let i = 0; i < n; i++) {
    const a = -Math.PI / 2 + (R() - 0.5) * 2.4, v = 650 + R() * 950, k = 1.7, e = (1 - Math.exp(-k * dt)) / k;
    const px = x + Math.cos(a) * v * e + Math.sin(dt * 3 + i) * 14, py = y + Math.sin(a) * v * e + 260 * dt * dt;
    const rot = R() * 6 + dt * (R() - 0.5) * 16, flip = Math.cos(dt * (6 + R() * 8) + i), cw = 9 + R() * 7, ch = 15 + R() * 10, col = colors[Math.floor(R() * colors.length)];
    g.globalAlpha = alpha * (1 - u01(dt, 2.4, 3.4)); g.save(); g.translate(px, py); g.rotate(rot); g.scale(1, flip); g.fillStyle = col; M.rrect(g, -cw / 2, -ch / 2, cw, ch, 3); g.fill(); g.restore();
  }
  g.restore();
}
function dome(g, t, t0, x, y, r, color) {
  const dt = t - t0; if (dt < 0 || dt > 1.3) return; const u = M.ease.outCubic(clamp(dt / 0.45, 0, 1)), a = 1 - u01(dt, 0.2, 1.3);
  g.save(); g.globalAlpha = a; const rx = r * u, ry = r * 0.85 * u;
  const rg = g.createRadialGradient(x, y, rx * 0.2, x, y, rx); rg.addColorStop(0, M.hexA(color, 0.15)); rg.addColorStop(0.75, M.hexA(color, 0.45)); rg.addColorStop(1, M.hexA(color, 0.8));
  g.beginPath(); g.ellipse(x, y, rx, ry, 0, Math.PI, Math.PI * 2); g.ellipse(x, y, rx, ry * 0.3, 0, 0, Math.PI); g.closePath(); g.fillStyle = rg; g.fill();
  g.lineWidth = 5; g.strokeStyle = "rgba(255,255,255,0.7)"; g.beginPath(); g.ellipse(x, y, rx, ry, 0, Math.PI * 1.05, Math.PI * 1.95); g.stroke();
  g.restore();
}
// screen-space pickup ring (team ink) + ground ring
function pickupFx(g, t, t0, x, y, gy, color, s = 1, layer = "air") {
  const dt = t - t0; if (dt < 0 || dt > 2.2) return;
  if (layer === "ground") {
    M.inkSplat(g, x, gy, 92 * s, color, { seed: 23, squash: 0.32, grow: K.land(dt, K.Presets.Splat, 1).s, alpha: 0.95 - 0.95 * u01(dt, 1.2, 2.2), drops: 7 });
    const e = M.ease.outCubic(clamp(dt / 0.6, 0, 1)); gring(g, x, gy, 190 * s * e, 58 * s * e, { color, lw: 9 * s, alpha: 1 - u01(dt, 0.3, 1.1) });
    return;
  }
  if (dt > 1.4) return; const b = K.burst(dt, 1);
  M.ring(g, x, y, 80 * s * b.s * (0.5 + dt * 1.4), { lw: 9 * s, color, alpha: b.a });
  M.ring(g, x, y, 80 * s * b.s * (0.5 + dt * 1.4) + 16 * s, { lw: 4 * s, color: "#fff", alpha: b.a * 0.7 });
  M.burst(g, t, t0, x, y, { n: 22, speed: 700 * s, size: 11 * s, color, seed: 31, gravity: 1500 });
}

// ======================= SCENES =======================
// TODAY: grey-box flag, no markers, one Alert for both teams
function sToday(g, t) {
  const L = t - 2.4; bgv(g, "a2", t);
  tag(g, "TODAY", 24, 72, clamp((t - 2.5) / 0.2, 0, 1));
  // pointer to the grey-box flag (the neon block on the pole)
  const [bx, by] = P(t, "a2", 1163, 498); const ap = fadeWin(L, 0.9, 99);
  if (ap > 0) {
    g.save(); g.globalAlpha = ap; g.setLineDash([14, 10]); g.lineWidth = 5; g.strokeStyle = "#fff"; g.beginPath(); g.ellipse(bx, by + 4, 92, 64, 0, 0, Math.PI * 2); g.stroke(); g.setLineDash([]);
    g.lineWidth = 4; g.beginPath(); g.moveTo(bx + 80, by - 40); g.lineTo(1450, 300); g.stroke(); g.restore();
    M.panel(g, 1440, 236, 420, 98, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(GREY, 0.9), lw: 3, alpha: ap });
    M.text(g, "Grey-box flag", 1462, 268, { size: 34, align: "left", alpha: ap });
    M.text(g, "a neon block on a pole", 1462, 308, { size: 24, align: "left", color: C.dim, alpha: ap });
  }
  // TODAY checklist
  const pa = clamp((L - 0.2) / 0.25, 0, 1);
  if (pa > 0) {
    M.panel(g, 24, 128, 640, 218, { r: 22, fill: "rgba(12,14,30,0.86)", line: M.hexA(GREY, 0.7), lw: 3, alpha: pa });
    const rows = [[0.3, "No flag markers or arrows"], [0.9, "Grey-box flag"], [4.5, "One Alert for good and bad news"]];
    rows.forEach(([a, s], i) => { const al = clamp((L - a) / 0.25, 0, 1); const y = 178 + i * 60; xmark(g, 66, y, 20, GREY, al * pa); M.text(g, s, 102, y + 1, { size: 30, align: "left", alpha: al * pa }); });
  }
  // today's call-outs: both teams get the same Alert
  const calls = [[1.9, "Orange took the flag!", US], [3.9, "Blue took your flag!", THEM]];
  for (const [a, s, col] of calls) {
    const al = fadeWin(L, a, a + 1.6, 0.12, 0.3); if (al <= 0) continue; const sc = K.land(L - a, K.Presets.Stamp, 1).s;
    g.save(); g.translate(700, 420); g.scale(sc, sc); M.text(g, s, 0, 0, { size: 54, color: "#fff", stroke: 12, strokeColor: M.shade(col, -0.35), alpha: al }); g.restore();
    M.soundTag(g, t, S.today + 2.4 + a, "Alert (same)", { x: 470, y: 470, color: GREY });
  }
}

// Q2: flag status strip next to the Points cards (HUD colours)
function pill(g, cx, cy, o) {
  const { who, color, state, line3, line3Color = C.dim, stateColor = "#fff", ring = -1, s = 1, alpha = 1, warn = 0, glyphColor = color, glyphAlpha = 1, tilt = 0 } = o;
  if (alpha <= 0) return; const w = 344, h = 118, x = cx - w / 2, y = cy - h / 2;
  g.save(); g.globalAlpha *= alpha; g.translate(cx, cy); g.scale(s, s); g.translate(-cx, -cy);
  M.panel(g, x, y, w, h, { r: 28, fill: "rgba(14,16,34,0.92)", line: color, lw: 4 });
  if (warn > 0) M.panel(g, x - 3, y - 3, w + 6, h + 6, { r: 30, fill: "rgba(0,0,0,0)", line: M.hexA(HUD_THEM, warn), lw: 6 });
  const ix = x + 64, iy = cy;
  M.dot(g, ix, iy, 42, "rgba(255,255,255,0.08)");
  g.save(); g.translate(ix, iy); g.rotate(tilt); flagGlyph(g, 0, 0, 50, glyphColor, { alpha: glyphAlpha }); g.restore();
  if (ring >= 0) { M.ring(g, ix, iy, 46, { lw: 8, color: "rgba(255,255,255,0.16)" }); M.ring(g, ix, iy, 46, { lw: 8, color: C.gold, to: ring * Math.PI * 2 }); }
  M.text(g, who, x + 124, y + 26, { size: 22, align: "left", color: C.dim });
  M.text(g, state, x + 124, y + 62, { size: 38, align: "left", color: stateColor });
  if (line3) M.text(g, line3, x + 124, y + 96, { size: 24, align: "left", color: line3Color, maxW: w - 136 });
  g.restore();
}
function sStrip(g, t) {
  const L = t - (S.strip + 0.1); bgv(g, "hud", t);
  spotlight(g, 236, 150, 1448, 206, 0.5 * clamp(L / 0.4, 0, 1));
  tag(g, "PLANNED", 24, 72);
  const [lx, ly] = P(t, "hud", 428, 232), [rx, ry] = P(t, "hud", 1490, 232);
  // THEIR flag: home -> taken by our lucia_og (good news)
  const tTake = 1.4; const theirs = L < tTake ? { state: "HOME", line3: "safe at their stand" } : { state: "TAKEN", stateColor: HUD_US, line3: "by lucia_og", line3Color: HUD_US, glyphAlpha: 0.35 };
  pill(g, rx, ry, { who: "THEIR FLAG", color: HUD_THEM, s: popIn(L, 0.05) * K.punch(L - tTake, 1.12, 1), ...theirs });
  // YOUR flag: home -> taken by Kairo_22 -> dropped (15 s ring) -> returned home
  const tT = 3.0, tD = 4.6, tR = 7.2; let ours;
  if (L < tT) ours = { state: "HOME", line3: "safe at your stand" };
  else if (L < tD) ours = { state: "TAKEN", stateColor: HUD_THEM, line3: "by Kairo_22", line3Color: HUD_THEM, glyphAlpha: 0.35, warn: 0.5 + 0.5 * Math.sin((L - tT) * 10) };
  else if (L < tR) { const r = 1 - (L - tD) / (tR - tD); ours = { state: "DROPPED", stateColor: C.gold, line3: `returns in ${Math.max(1, Math.ceil(15 * r))} s`, ring: r, tilt: 1.1 }; }
  else ours = { state: "HOME", line3: "returned!", line3Color: HUD_US };
  const punchT = L >= tR ? L - tR : L >= tD ? L - tD : L - tT;
  pill(g, lx, ly, { who: "YOUR FLAG", color: HUD_US, s: popIn(L, 0.05) * K.punch(punchT, 1.12, 1), ...ours });
  const sp = fadeWin(L, tD + 0.1, tR - 0.1);
  if (sp > 0) M.text(g, "timer sped up for the video", lx, ly + 88, { size: 22, color: "rgba(255,255,255,0.8)", stroke: 6, alpha: sp });
}

// Q2: world markers + off-screen arrows (world ink colours)
function sMarks(g, t) {
  const L = t - (S.marks + 0.1); bgv(g, "a1", t);
  tag(g, "PLANNED", 24, 72);
  const tPick = 2.2;
  // enemy flag at its stand (covers the grey-box one far back)
  const [fx, fy, z] = P(t, "a1", 1197, 457);
  // teammate walks to it, takes it, runs off-screen left
  let kx, ky, ks, run = 0, dir = -1;
  if (L < tPick) { const u = M.ease.inOutSine(u01(L, 0.4, 2.0)); [kx, ky] = P(t, "a1", lerp(1300, 1222, u), lerp(474, 463, u)); ks = 0.22 * z; run = L > 0.4 && L < 2.0 ? 1 : 0; dir = -1; }
  else { const u = u01(L, 2.5, 6.4); const e = u * u * (1.6 - 0.6 * u); [kx, ky] = P(t, "a1", lerp(1222, -260, e), lerp(463, 700, e)); ks = lerp(0.22, 0.7, e) * z; run = L > 2.5 ? 1 : 0; dir = -1; }
  if (L < tPick) flag(g, fx, fy, 82 * z, THEM, t, { dir: -1, bw: 50 * z, bh: 32 * z, emblem: false });
  if (L >= tPick) pickupFx(g, t, S.marks + 0.1 + tPick, kx, ky - 120 * ks, ky + 50 * ks, US, 0.45, "ground");
  kid(g, kx, ky, ks, US, t, { flagColor: L >= tPick ? THEM : null, run, dir, alpha: clamp((L - 0.3) / 0.3, 0, 1) });
  if (L >= tPick) pickupFx(g, t, S.marks + 0.1 + tPick, kx, ky - 120 * ks, ky + 50 * ks, US, 0.45);
  // enemy carrier with OUR flag surfaces right and runs off-screen right
  const tE = 3.0; let ex, ey, es;
  { const u = u01(L, tE + 0.3, 7.0); [ex, ey] = P(t, "a1", lerp(1430, 2250, u * u), lerp(560, 640, u)); es = lerp(0.42, 0.62, u) * z; }
  if (L > tE) { const a = clamp((L - tE) / 0.25, 0, 1); M.inkSplat(g, ex, ey + 40 * es, 40, THEM, { seed: 7, squash: 0.35, grow: K.land(L - tE, K.Presets.Splat, 1).s, alpha: 1 - u01(L, tE + 0.4, tE + 1.2), drops: 5 }); kid(g, ex, ey, es, THEM, t, { flagColor: US, run: L > tE + 0.3 ? 1 : 0, dir: 1, alpha: a }); }
  // pins (drawn after everyone so they sit on top)
  const pa = popIn(L, 0.1);
  if (L < tPick + 0.3) worldPin(g, fx, fy - 92 * z, { word: "TAKE", dist: "48 m", color: THEM, scale: pa, alpha: 1 - u01(L, tPick, tPick + 0.3) });
  if (L >= tPick) { const d = Math.round(lerp(47, 18, u01(L, 2.5, 6.4))); pin(g, kx, ky - 270 * ks, { word: "ESCORT", dist: `${d} m`, color: US, flagColor: THEM, scale: popIn(L, tPick), t }); }
  if (L > tE + 0.2) { const d = Math.round(lerp(24, 31, u01(L, tE + 0.3, 7.0))); pin(g, ex, ey - 270 * es, { word: "DEFEND", dist: `${d} m`, color: THEM, flagColor: US, scale: popIn(L, tE + 0.2), t }); }
  { const [hx, hy] = P(t, "a1", 1330, 1700); edgePin(g, hx, hy, { word: "HOME", dist: "62 m", color: US, scale: popIn(L, 0.4), t }); }
  // explainer chips
  const n1 = fadeWin(L, 0.6, 7.6);
  if (n1 > 0) { M.panel(g, 1340, 200, 540, 118, { r: 20, fill: "rgba(12,14,30,0.82)", line: M.hexA(C.lime, 0.6), lw: 3, alpha: n1 });
    M.text(g, "On screen: a pin over the goal", 1362, 238, { size: 26, align: "left", alpha: n1 });
    M.text(g, "Off screen: an arrow at the edge", 1362, 280, { size: 26, align: "left", alpha: n1 }); }
}

// Q4: carrier banner + rule (world colours, the carried flag is blue)
function wideCap(g, label, x, y, { w = 128, h = 62, pressed = 0 } = {}) {
  const d = 6 * (1 - pressed);
  M.rrect(g, x - w / 2, y - h / 2 + 6, w, h, 14); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
  M.rrect(g, x - w / 2, y - h / 2 + (6 - d), w, h, 14); g.fillStyle = "#fff"; g.fill();
  M.text(g, label, x, y + (6 - d) + 1, { size: 26, color: C.ink });
}
function sCarry(g, t) {
  const L = t - (S.carry + 0.1); bgv(g, "tp1", t);
  tag(g, "PLANNED", 24, 72);
  const tP = 3.2, tFall = 3.3;
  // flag on the player's back, falls off when SHIFT is pressed
  const [px, py, z] = P(t, "tp1", 860, 752);
  if (L < tFall) flag(g, px, py, 290 * z, THEM, t, { dir: -1, bw: 160 * z, bh: 100 * z, speed: 7 });
  else { const u = M.ease.outCubic(clamp((L - tFall) / 0.5, 0, 1)); const [gx, gy] = P(t, "tp1", 1110, 905); const land = L - tFall - 0.5;
    if (land > 0) { M.inkSplat(g, gx, gy + 6, 70, THEM, { seed: 12, squash: 0.3, grow: K.land(land, K.Presets.Splat, 1).s, drops: 5, alpha: 0.9 });
      beacon(g, gx, gy, THEM, t, { alpha: clamp(land / 0.35, 0, 1) * 0.85, w: 60 }); }
    flag(g, lerp(px, gx, u), lerp(py, gy, u) - Math.sin(u * Math.PI) * 90, 290 * z * lerp(1, 0.86, u), THEM, t, { dir: -1, bw: 160 * z, bh: 100 * z, lean: lerp(0, 0.18, u) + Math.sin(u * Math.PI) * 0.7, speed: 5 });
    M.burst(g, L, tFall + 0.5, gx, gy, { n: 14, speed: 420, size: 9, color: THEM, seed: 4 });
  }
  // HOME pin ahead
  const [hx, hy] = P(t, "tp1", 560, 470);
  worldPin(g, hx, hy, { word: "HOME", dist: "62 m", color: US, scale: popIn(L, 0.5), alpha: 1 - u01(L, tP + 0.2, tP + 0.5) });
  // banner: carrying -> dropped reason
  const sc1 = popIn(L, 0.05), a1 = 1 - u01(L, tP + 0.15, tP + 0.35);
  if (a1 > 0) {
    g.save(); g.translate(960, 196); g.scale(sc1, sc1); g.globalAlpha = a1;
    M.panel(g, -560, -88, 1120, 176, { r: 26, fill: "rgba(14,16,34,0.9)", line: US, lw: 4 });
    M.dot(g, -488, -34, 38, THEM); flagGlyph(g, -486, -32, 46, "#fff", { line: "rgba(10,12,30,0.35)" });
    g.font = `50px ${M.FONT}`; const tw = g.measureText("YOU HAVE THE FLAG").width;
    M.text(g, "YOU HAVE THE FLAG", -430, -34, { size: 50, align: "left", color: US, stroke: 8 });
    M.text(g, "— bring it home", -430 + tw + 22, -32, { size: 40, align: "left" });
    const press = L > tP - 0.05 ? K.press(L - tP + 0.05, 1) : 1; const kp = L > tP - 0.05 && L < tP + 0.2 ? 1 : 0;
    g.save(); g.translate(-440, 44); g.scale(press, press); wideCap(g, "SHIFT", 0, 0, { pressed: kp });
    g.lineCap = "round"; g.strokeStyle = "rgba(10,12,30,0.75)"; g.lineWidth = 10; g.beginPath(); g.moveTo(-62, -28); g.lineTo(62, 38); g.stroke();
    g.strokeStyle = C.red; g.lineWidth = 6; g.beginPath(); g.moveTo(-62, -28); g.lineTo(62, 38); g.stroke(); g.restore();
    M.text(g, "Swimming or Super Jump drops the flag", -350, 48, { size: 32, align: "left", color: "rgba(255,255,255,0.92)" });
    g.restore();
  }
  if (L > tP + 0.3) {
    const sc2 = K.land(L - tP - 0.3, K.Presets.Stamp, 1).s, a2 = clamp((L - tP - 0.3) / 0.12, 0, 1);
    g.save(); g.translate(960, 196); g.scale(sc2, sc2); g.globalAlpha = a2;
    M.panel(g, -560, -88, 1120, 176, { r: 26, fill: "rgba(14,16,34,0.92)", line: C.red, lw: 4 });
    M.text(g, "FLAG DROPPED: you swam", 0, -34, { size: 50, color: C.red, stroke: 8 });
    M.text(g, "Squid form drops it, and you can't retake it for 1.5 s", 0, 40, { size: 30, color: "rgba(255,255,255,0.92)" });
    g.restore();
  }
  // existing drop hint, plain key style
  const ha = 1 - u01(L, tP + 0.2, tP + 0.5);
  if (ha > 0) { g.save(); g.globalAlpha = ha; M.keycap(g, "B", 1560, 990, { size: 56 }); M.text(g, "Drop flag", 1604, 992, { size: 30, align: "left", stroke: 6 }); g.restore(); }
}

// Q3: flag event VFX (pickup, trail, dropped beacon, capture)
const VFX_STEPS = [["PICKUP", 0, 2.8], ["TRAIL", 2.8, 5.3], ["DROPPED", 5.3, 8.1], ["CAPTURE", 8.1, 11.2]];
function chips(g, L) {
  const w = 210, gap = 16, x0 = 960 - (VFX_STEPS.length * w + (VFX_STEPS.length - 1) * gap) / 2;
  VFX_STEPS.forEach(([s, a, b], i) => { const on = L >= a && L < b; const x = x0 + i * (w + gap);
    M.panel(g, x, 82, w, 50, { r: 25, fill: on ? C.lime : "rgba(12,14,30,0.8)", line: on ? null : "rgba(255,255,255,0.25)", lw: 2 });
    M.text(g, `${i + 1}  ${s}`, x + w / 2, 108, { size: 26, color: on ? C.ink : "rgba(255,255,255,0.7)" }); });
}
function kidPathVfx(L, t) { // teammate path in image space (bg a1)
  if (L < 1.0) { const u = M.ease.outCubic(u01(L, 0, 0.95)); return { x: lerp(1080, 1012, u), y: lerp(585, 668, u), s: lerp(0.4, 0.56, u), run: L < 0.95 ? 1 : 0, dir: -1 }; }
  if (L < 2.8) return { x: 1012, y: 668, s: 0.56, run: 0, dir: 1 };
  const u = u01(L, 2.8, 5.3); return { x: lerp(1012, 1450, u), y: lerp(668, 712, u), s: lerp(0.56, 0.62, u), run: 1, dir: 1 };
}
function sVfx(g, t) {
  const L = t - (S.vfx + 0.1); const base = S.vfx + 0.1;
  if (L < 8.0) {
    bgv(g, "a1", t, { dark: 0.08 });
    const [sx, sy, z] = P(t, "a1", 995, 660);
    stand(g, sx, sy, 128 * z, THEM, t);
    if (L < 1.0) flag(g, sx, sy - 4, 200 * z, THEM, t, { dir: -1, bw: 120 * z, bh: 78 * z });
    const k = kidPathVfx(L, t); const [kx, ky] = P(t, "a1", k.x, k.y);
    const dead = L >= 5.3;
    // carrier trail (carrier's ink, readable on any floor): glowing streak at back height + fading ink footprints
    for (let i = 0; i < 16; i++) {
      const te = 2.9 + i * 0.16; if (te > 5.3 || L < te) continue; const kk = kidPathVfx(te, t); const side = i % 2 ? 1 : -1;
      const [fx2, fy2] = P(t, "a1", kk.x + side * 12 * kk.s, kk.y + 56 * kk.s); const age = L - te; const a = 1 - u01(age, 1.4, 2.6);
      if (a > 0) M.inkSplat(g, fx2, fy2, 17, US, { seed: 200 + i, squash: 0.4, grow: K.land(age, K.Presets.Dot, 1).s, alpha: a, drops: 0, gloss: false });
    }
    pickupFx(g, t, base + 1.0, kx, ky - 110 * k.s, ky + 50 * k.s, US, 0.9, "ground");
    if (L > 2.8 && L < 6.4) {
      g.save(); g.lineCap = "round"; const N = 24, span = 1.2, fade = 1 - u01(L, 5.3, 6.4);
      for (const pass of [0, 1]) for (let j = 0; j < N; j++) { const s0 = L - span + j * span / N, s1 = s0 + span / N; if (s0 < 2.8 || s1 > Math.min(L, 5.3)) continue;
        const a0 = kidPathVfx(s0, t), a1 = kidPathVfx(s1, t); const [x0, y0] = P(t, "a1", a0.x - 10 * a0.s, a0.y - 120 * a0.s), [x1, y1] = P(t, "a1", a1.x - 10 * a1.s, a1.y - 120 * a1.s);
        const k2 = (j + 1) / N; g.globalAlpha = (pass ? 0.85 : 0.75) * Math.sqrt(k2) * fade; g.strokeStyle = pass ? "#fff" : US; g.lineWidth = pass ? 4 + 8 * k2 : 12 + 30 * k2;
        g.beginPath(); g.moveTo(x0, y0); g.lineTo(x1, y1); g.stroke(); }
      g.restore();
    }
    if (!dead) kid(g, kx, ky, k.s * z, US, t, { flagColor: L >= 1.0 ? THEM : null, run: k.run, dir: k.dir });
    pickupFx(g, t, base + 1.0, kx, ky - 110 * k.s, ky + 50 * k.s, US, 0.9);
    // splatted at 5.3: flag drops, beacon + shrinking return ring
    if (dead) {
      const [gx, gy] = P(t, "a1", 1462, 716);
      M.burst(g, t, base + 5.3, kx, ky - 60, { n: 26, speed: 650, size: 12, color: THEM, seed: 17 });
      M.inkSplat(g, kx, ky + 30, 64, THEM, { seed: 19, squash: 0.4, grow: K.land(L - 5.3, K.Presets.Splat, 1).s, alpha: 1 - u01(L, 5.9, 6.6), drops: 7 });
      const fu = M.ease.outCubic(clamp((L - 5.3) / 0.4, 0, 1));
      const ba = clamp((L - 5.55) / 0.35, 0, 1), r = 1 - clamp((L - 5.6) / 3.3, 0, 1);
      beacon(g, gx, gy, THEM, t, { alpha: ba, w: 74 });
      gring(g, gx, gy, 108, 34, { color: "rgba(10,12,30,0.45)", lw: 14, alpha: ba });
      gring(g, gx, gy, 108, 34, { color: M.C.enemyDeep, lw: 16, alpha: ba, to: r });
      gring(g, gx, gy, 108, 34, { color: "#fff", lw: 8, alpha: ba, to: r });
      flag(g, lerp(kx + 10, gx, fu), lerp(ky - 10, gy, fu) - Math.sin(fu * Math.PI) * 50, 190 * z, THEM, t, { dir: -1, bw: 110 * z, bh: 70 * z, lean: lerp(0, 0.16, fu) + Math.sin(fu * Math.PI) * 0.6, speed: 4 });
      if (ba > 0) { const bx = gx - 470, by = gy - 330; M.panel(g, bx, by, 340, 96, { r: 20, fill: "rgba(12,14,30,0.88)", line: M.hexA(THEM, 0.9), lw: 3, alpha: ba });
        M.text(g, `returns in ${Math.max(1, Math.ceil(15 * r))} s`, bx + 170, by + 32, { size: 32, alpha: ba });
        M.text(g, "ring = return timer (sped up)", bx + 170, by + 70, { size: 22, color: C.dim, alpha: ba }); }
    }
  } else {
    // capture at YOUR stand (bg a2: the stand under today's grey-box flag)
    bgv(g, "a2", t, { dark: 0.12 });
    const [sx, sy, z] = P(t, "a2", 1210, 722);
    stand(g, sx, sy, 150 * z, US, t);
    flag(g, sx - 3, sy - 6, 258 * z, US, t, { dir: -1, bw: 158 * z, bh: 104 * z });
    const tc = 9.0; const u = M.ease.inOutSine(u01(L, 8.2, tc));
    const [cx, cy] = P(t, "a2", lerp(1640, 1300, u), lerp(800, 742, u));
    if (L < tc + 0.05) kid(g, cx, cy, 0.7 * z, US, t, { flagColor: THEM, run: L < tc ? 1 : 0, dir: -1 });
    const T0 = base + tc;
    gring(g, sx, sy, 150 * z * (1 + 1.6 * M.ease.outCubic(clamp((L - tc) / 0.7, 0, 1))), 45 * z * (1 + 1.6 * M.ease.outCubic(clamp((L - tc) / 0.7, 0, 1))), { color: US, lw: 12, alpha: L > tc ? 1 - u01(L, tc + 0.3, tc + 1.1) : 0 });
    dome(g, t, T0, sx, sy, 300, US);
    M.inkSplat(g, sx, sy + 6, 170, US, { seed: 33, squash: 0.33, grow: K.land(L - tc, K.Presets.Splat, 1).s, alpha: L > tc ? 0.95 - 0.5 * u01(L, tc + 1.2, tc + 2.2) : 0, drops: 10 });
    M.burst(g, t, T0, sx, sy - 80, { n: 26, speed: 1100, size: 12, color: US, seed: 41, gravity: 1700, spread: Math.PI * 1.1 });
    confetti(g, t, T0 + 0.05, sx, sy - 120, { n: 90, seed: 5 });
    if (L > tc + 0.15) { const sc = K.land(L - tc - 0.15, K.Presets.Stamp, 1).s; g.save(); g.translate(sx - 40, 330); g.scale(sc, sc);
      M.text(g, "CAPTURED!", 0, 0, { size: 72, color: US, stroke: 12, strokeColor: "rgba(10,12,30,0.9)", alpha: clamp((L - tc - 0.15) / 0.1, 0, 1) }); g.restore(); }
    M.soundTag(g, t, T0, "capture fanfare", { x: 1400, y: 160, color: US });
  }
  chips(g, L);
  M.soundTag(g, t, base + 1.0, "pickup pop", { x: 1400, y: 160, color: US });
  tag(g, "PLANNED", 24, 72);
}

// Q5: good news vs bad news (HUD colours)
function sSound(g, t) {
  const L = t - (S.sound + 0.1); bgv(g, "hud", t, { dark: 0.55, blur: 5 });
  tag(g, "PLANNED", 24, 72);
  M.text(g, "Same event, heard by each team", 960, 130, { size: 50, stroke: 10, alpha: clamp(L / 0.25, 0, 1) });
  { const a = clamp((L - 0.2) / 0.25, 0, 1); const tw = 530; tag(g, "TODAY", 960 - tw / 2, 176, a); M.text(g, "one Alert for both teams", 960 - tw / 2 + 150, 198, { size: 30, align: "left", color: C.dim, alpha: a }); }
  const cards = [
    { x: 200, col: HUD_US, head: "Good news", flagCol: HUD_THEM, ev: "WE TOOK THEIR FLAG", snd: "bright rising chime", t0: 0.9, kind: "chime", note: "our pickup of their flag" },
    { x: 1000, col: HUD_THEM, head: "Bad news", flagCol: HUD_US, ev: "THEY TOOK OUR FLAG", snd: "alarm two-tone", t0: 3.6, kind: "alarm", note: "their pickup of our flag" },
  ];
  for (const c of cards) {
    const sc = popIn(L, c.t0 - 0.7), live = L >= c.t0 && L < c.t0 + 1.4;
    const cx = c.x + 360, cy = 580;
    g.save(); g.translate(cx, cy); g.scale(sc, sc); g.translate(-cx, -cy);
    M.panel(g, c.x, 360, 720, 450, { r: 30, fill: "rgba(14,16,34,0.92)", line: c.col, lw: live ? 7 : 4, glow: live ? c.col : undefined });
    M.text(g, c.head, c.x + 40, 410, { size: 40, align: "left", color: c.col });
    M.text(g, c.note, c.x + 40, 456, { size: 26, align: "left", color: C.dim });
    // flag being lifted
    const lift = L >= c.t0 ? M.ease.outBack(clamp((L - c.t0) / 0.4, 0, 1)) : 0;
    M.dot(g, c.x + 150, 600, 86, "rgba(255,255,255,0.07)");
    flagGlyph(g, c.x + 150, 600 - lift * 26, 120, c.flagCol);
    if (c.kind === "alarm" && L >= c.t0) { const p = (L - c.t0) % 0.4 / 0.4; M.ring(g, c.x + 150, 600, 90 + p * 24, { lw: 6, color: C.red, alpha: (1 - p) * (L < c.t0 + 1.6 ? 1 : 0) }); }
    if (c.kind === "chime" && L >= c.t0) for (let i = 0; i < 3; i++) M.ring(g, c.x + 150, 600, 90 + i * 11, { lw: 4, color: c.col, alpha: M.pulse(L, c.t0 + i * 0.1, 0.9) });
    // sound shape: rising bars (chime) vs alternating blocks (alarm)
    const bx = c.x + 280, by = 640;
    for (let i = 0; i < 12; i++) {
      const hh = c.kind === "chime" ? 18 + i * 9 : (Math.floor(i / 3) % 2 ? 40 : 96);
      const on = live ? 1 : 0.35; const wob = live ? 0.85 + 0.15 * Math.sin(L * 20 + i) : 1;
      M.rrect(g, bx + i * 30, by - hh * wob, 20, hh * wob, 6); g.fillStyle = M.hexA(c.col, on); g.fill();
    }
    M.text(g, c.snd, c.x + 280, 700, { size: 32, align: "left" });
    M.text(g, c.kind === "chime" ? "rises: good for us" : "two-tone: act now", c.x + 280, 744, { size: 26, align: "left", color: C.dim });
    g.restore();
    M.soundTag(g, t, S.sound + 0.1 + c.t0, c.ev, { x: c.x + 130, y: 262, color: c.col, dur: 2.0 });
  }
}

// closing recap
function sRecap(g, t) {
  const L = t - S.recap; bgv(g, "hud", t, { dark: 0.62, blur: 6 });
  const sc = popIn(L, 0.0); g.save(); g.translate(960, 540); g.scale(sc, sc); g.translate(-960, -540);
  M.panel(g, 420, 205, 1080, 620, { r: 34, fill: "rgba(14,16,34,0.94)", line: M.hexA(C.lime, 0.8), lw: 4 });
  M.text(g, "Capture the Flag: what this video showed", 960, 274, { size: 44 });
  const rows = [["Q2", "Flag status strip by the Points cards"], ["Q2", "World markers + off-screen arrows"], ["Q4", "Carrier banner: swimming drops the flag"], ["Q3", "Pickup, trail, beacon, capture VFX"], ["Q5", "Good-news chime vs bad-news alarm"]];
  rows.forEach(([id, s], i) => { const y = 362 + i * 80; const a = clamp((L - 0.15 - i * 0.12) / 0.2, 0, 1);
    g.save(); g.globalAlpha = a; M.rrect(g, 500, y - 24, 120, 48, 14); g.fillStyle = C.lime; g.fill(); M.text(g, `UI ${id}`, 560, y + 1, { size: 26, color: C.ink });
    M.text(g, s, 650, y + 1, { size: 34, align: "left" }); g.restore(); });
  M.text(g, "Q1, the flag model itself, is in the models video", 960, 776, { size: 26, color: C.dim, alpha: clamp((L - 0.8) / 0.3, 0, 1) });
  g.restore();
}

// ======================= master =======================
function draw(t, g, o) {
  if (t < S.strip) sToday(g, t);
  else if (t < S.marks) sStrip(g, t);
  else if (t < S.carry) sMarks(g, t);
  else if (t < S.vfx) sCarry(g, t);
  else if (t < S.sound) sVfx(g, t);
  else if (t < S.recap) sSound(g, t);
  else sRecap(g, t);
  // dip between beats
  let dip = 0; for (const c of CUTS) dip = Math.max(dip, 1 - Math.abs(t - c) / 0.2);
  if (dip > 0) { g.fillStyle = `rgba(4,6,16,${0.9 * dip})`; g.fillRect(0, 0, W, H); }
  M.mockBadge(g, "UI");
  M.captions(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "UI", title: "Capture the Flag, made clear", sub: "Where the flags are, who has them, what you must do" });
}

const cues = [];
for (const [tt, gain] of [[0, 0.2], [8, 0.2], [16, 0.2], [24, 0.2], [32, 0.2], [40, 0.1]]) cues.push({ t: tt, name: "music_loop", gain });
cues.push(
  // TODAY: the same Alert for both teams
  { t: 4.3, name: "ui_notify", gain: 0.85 }, { t: 6.3, name: "ui_notify", gain: 0.85 },
  // strip
  { t: S.strip + 0.1 + 1.4, name: "ability_ready", gain: 0.5, pan: 0.4 },
  { t: S.strip + 0.1 + 3.0, name: "flag_taken", gain: 0.4, pan: -0.4 },
  { t: S.strip + 0.1 + 4.6, name: "ui_notify", gain: 0.45, pan: -0.4 },
  { t: S.strip + 0.1 + 7.2, name: "score_pop", gain: 0.7, pan: -0.4 },
  // markers
  { t: S.marks + 0.2, name: "ui_notify", gain: 0.4 },
  { t: S.marks + 0.1 + 2.2, name: "score_pop", gain: 0.55, pan: 0.2 },
  // carrier banner
  { t: S.carry + 0.15, name: "ability_ready", gain: 0.5 },
  { t: S.carry + 0.1 + 3.2, name: "ability_denied", gain: 0.7 },
  { t: S.carry + 0.1 + 3.75, name: "land", gain: 0.5, pan: 0.2 },
  // vfx
  { t: S.vfx + 0.1 + 1.0, name: "score_pop", gain: 0.85 },
  { t: S.vfx + 0.1 + 5.3, name: "death_splat", gain: 0.45, pan: 0.4 },
  { t: S.vfx + 0.1 + 5.6, name: "ui_notify", gain: 0.45, pan: 0.4 },
  { t: S.vfx + 0.1 + 9.0, name: "flag_captured", gain: 0.75 },
  // good vs bad news
  { t: S.sound + 0.1 + 0.9, name: "ability_ready", gain: 0.95, pan: -0.35 },
  { t: S.sound + 0.1 + 3.6, name: "flag_taken", gain: 0.5, pan: 0.35 },
  // recap
  { t: S.recap + 0.1, name: "score_pop", gain: 0.6 },
);
for (let i = 0; i < 7; i++) cues.push({ t: S.vfx + 0.1 + 2.9 + i * 0.34, name: "footstep_ink", gain: 0.28, pan: 0.1 + i * 0.05 });
M.scene("ctf", DUR, draw, { cues });
