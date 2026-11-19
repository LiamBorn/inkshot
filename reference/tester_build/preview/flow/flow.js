// flow.js — "A tester's first match": one continuous mock-up of a tester's first session with the planned pieces in
// place (loading gate + watermark, lobby round card, known issues, Report, deploy splash with mode, goal and your ink,
// controls card, refill tip by the gauge, combat feedback, today's death screen, personal result line, one-tap rating).
// Pure function of t.
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, clamp, lerp, ease } = M;

M.boot({ art: { lobby: "../art/bg_lobby.jpg", hud: "../art/bg_hud.jpg" } });

// Review 2026-10-18: the separate 'YOUR INK' banner beat (old 21.5-25.1 s) now lives inside the deploy splash and the
// mode line under the clock is gone (the owner removed the HUD mode line on purpose). Beat code below keeps the original
// timeline ("old" seconds): the scene maps real time t to old time tt (everything from the controls card on plays SHIFT s
// earlier), and captions, sound tags and audio cues go through at(). The recap card holds RECAP_HOLD s longer.
const CUT = 21.3, SHIFT = 3.8, RECAP_HOLD = 1.8;
const at = (old) => (old >= CUT + SHIFT ? old - SHIFT : old);
const DUR = 55.8 - SHIFT + RECAP_HOLD;   // 53.8
const HUD_TAG = { x: 1420, y: 600 };      // sound tags over the match (clear of the roster, Points cards and splash)
const CAP_HUD_X = 456;                    // captions over the HUD start right of the MAP card + 200/200 HP bar (x 20-424)
const DARK = "rgba(12,14,30,0.9)";

// ---------- small helpers ----------
const sm = (t, a, b) => ease.inOutSine(u01(t, a, b));
function path(t, keys) { // [[t, x, y], ...] → smooth piecewise position
  if (t <= keys[0][0]) return { x: keys[0][1], y: keys[0][2] };
  for (let i = 0; i < keys.length - 1; i++) {
    const [ta, xa, ya] = keys[i], [tb, xb, yb] = keys[i + 1];
    if (t <= tb) { const u = sm(t, ta, tb); return { x: lerp(xa, xb, u), y: lerp(ya, yb, u) }; }
  }
  const k = keys[keys.length - 1]; return { x: k[1], y: k[2] };
}
function value(t, keys) { // [[t, v], ...] → smooth piecewise value
  if (t <= keys[0][0]) return keys[0][1];
  for (let i = 0; i < keys.length - 1; i++) { const [ta, va] = keys[i], [tb, vb] = keys[i + 1]; if (t <= tb) return lerp(va, vb, sm(t, ta, tb)); }
  return keys[keys.length - 1][1];
}
function measure(g, s, size, font = M.FONT, weight = "") { g.save(); g.font = `${weight} ${size}px ${font}`; const w = g.measureText(s).width; g.restore(); return w; }
const prog = (t, s, d) => (t - s) / d;   // raw shot progress (M.shot hides it past 1.05)
const fade = (t, a, b, fin = 0.25, fout = 0.3) => clamp((t - a) / fin, 0, 1) * (1 - u01(t, b, b + fout));

// lower-third label (M.label look, but the chip grows to fit ids like "G1 · U18")
function lab(g, t, c) {
  const { a, b, id, cat = "FLOW", title, line, hud } = c;
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = ease.outBack(clamp((t - a) / 0.35, 0, 1), 1.2), al = (1 - u01(t, b, b + 0.3)) * clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff", w = 900, h = 118, x = (hud ? CAP_HUD_X : 60) - (1 - inU) * 80, y = H - 60 - h;
  const chip = id ? `${cat} ${id}` : cat, cw = Math.ceil(measure(g, chip, 24)) + 32;
  g.save(); g.globalAlpha *= al;
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(12,14,30,0.9)", line: M.hexA(col, 0.65), lw: 3 });
  M.rrect(g, x + 18, y + 18, cw, 42, 12); g.fillStyle = col; g.fill();
  M.text(g, chip, x + 18 + cw / 2, y + 40, { size: 24, color: C.ink });
  M.text(g, title, x + 36 + cw, y + 40, { size: 34, align: "left", maxW: w - cw - 60 });
  M.text(g, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.88)", font: M.BODY, weight: 700, maxW: w - 44 });
  g.restore();
}
// wide keycap in the game's plain style (white cap + dark label); x = centre. Returns its width.
function keyW(g, label, size = 26) { return Math.max(56, Math.ceil(measure(g, label, size)) + 30); }
function key(g, label, x, y, { h = 56, size = 26, pressed = 0, alpha = 1 } = {}) {
  const w = keyW(g, label, size), d = 6 * (1 - pressed);
  g.save(); g.globalAlpha *= alpha;
  M.rrect(g, x - w / 2, y - h / 2 + 6, w, h, h * 0.22); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
  M.rrect(g, x - w / 2, y - h / 2 + (6 - d), w, h, h * 0.22); g.fillStyle = "#fff"; g.fill();
  M.text(g, label, x, y + (6 - d) + 2, { size, color: C.ink });
  g.restore(); return w;
}
function cursor(g, x, y, { alpha = 1, press = 0 } = {}) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); const s = 1.35 * (1 - 0.12 * press); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 30); g.lineTo(7, 23.5); g.lineTo(12, 34); g.lineTo(17.5, 31.5); g.lineTo(12.5, 21.5); g.lineTo(21.5, 21.5); g.closePath();
  g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 6; g.fillStyle = "#fff"; g.fill(); g.shadowBlur = 0;
  g.strokeStyle = "#111"; g.lineWidth = 2; g.lineJoin = "round"; g.stroke(); g.restore();
}
function clickRing(g, t, t0, x, y) { const u = u01(t, t0, t0 + 0.35); if (t < t0 || u >= 1) return; M.ring(g, x, y, 12 + 34 * ease.outCubic(u), { lw: 5, color: "#fff", alpha: 0.9 * (1 - u) }); }
function tick(g, x, y, r, color = C.lime, alpha = 1) {
  M.dot(g, x, y, r, color, alpha);
  g.save(); g.globalAlpha *= alpha; g.strokeStyle = C.ink; g.lineWidth = r * 0.3; g.lineCap = "round"; g.lineJoin = "round";
  g.beginPath(); g.moveTo(x - r * 0.45, y + r * 0.02); g.lineTo(x - r * 0.1, y + r * 0.38); g.lineTo(x + r * 0.5, y - r * 0.35); g.stroke(); g.restore();
}
function focus(g, t, a, b, x, y, w, h, color = C.lime) { // soft pulsing outline around the item being named
  if (t < a || t > b + 0.3) return; const al = fade(t, a, b) * (0.6 + 0.4 * Math.sin((t - a) * 6));
  g.save(); g.globalAlpha *= al; g.shadowColor = color; g.shadowBlur = 20; M.rrect(g, x - 10, y - 10, w + 20, h + 20, 24); g.strokeStyle = color; g.lineWidth = 4; g.stroke(); g.restore();
}
function gear(g, x, y, r) {
  M.dot(g, x, y, r * 1.55, "rgba(12,14,30,0.82)"); M.ring(g, x, y, r * 1.55, { lw: 2, color: "rgba(255,255,255,0.35)" });
  g.save(); g.translate(x, y); g.fillStyle = "#fff";
  for (let i = 0; i < 8; i++) { g.save(); g.rotate(i * Math.PI / 4); M.rrect(g, -r * 0.2, -r * 0.98, r * 0.4, r * 0.5, 3); g.fill(); g.restore(); }
  g.beginPath(); g.arc(0, 0, r * 0.7, 0, Math.PI * 2); g.fill(); g.restore();
  M.dot(g, x, y, r * 0.3, "rgb(22,24,42)");
}
function clockIcon(g, x, y, r, color = "#fff") {
  M.ring(g, x, y, r, { lw: 3.5, color }); g.save(); g.strokeStyle = color; g.lineWidth = 3.5; g.lineCap = "round";
  g.beginPath(); g.moveTo(x, y); g.lineTo(x, y - r * 0.6); g.moveTo(x, y); g.lineTo(x + r * 0.45, y); g.stroke(); g.restore();
}
function person(g, x, y, color) { g.save(); g.fillStyle = color; g.beginPath(); g.arc(x, y - 8, 7, 0, Math.PI * 2); g.fill(); g.beginPath(); g.arc(x, y + 12, 12, Math.PI, 0); g.closePath(); g.fill(); g.restore(); }
function bot(g, x, y, color) {
  g.save(); g.strokeStyle = color; g.lineWidth = 2.5; M.rrect(g, x - 8, y - 16, 16, 14, 4); g.stroke(); g.beginPath(); g.moveTo(x, y - 16); g.lineTo(x, y - 21); g.stroke();
  g.beginPath(); g.arc(x, y + 12, 12, Math.PI, 0); g.closePath(); g.stroke(); g.restore();
}
function coinIcon(g, x, y, r) { M.dot(g, x, y, r, C.gold); M.ring(g, x, y, r * 0.66, { lw: 3, color: "#c98a10" }); M.dot(g, x - r * 0.3, y - r * 0.35, r * 0.2, "#fff", 0.6); }
function gunIcon(g, x, y, s = 1, color = "#fff") {
  g.save(); g.translate(x, y); g.scale(s, s); g.fillStyle = color;
  M.rrect(g, -30, -9, 52, 15, 4); g.fill(); M.rrect(g, 20, -6, 18, 8, 3); g.fill(); M.rrect(g, -40, -7, 12, 15, 3); g.fill();
  g.beginPath(); g.moveTo(-12, 4); g.lineTo(-2, 4); g.lineTo(-6, 21); g.lineTo(-16, 21); g.closePath(); g.fill(); g.restore();
}
function inkFace(g, x, y, r, mood, color, seed, { alpha = 1, scale = 1 } = {}) { // mood -2 (bad) .. 2 (great)
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.scale(scale, scale);
  M.blobPath(g, 0, 0, r, { seed, lumps: 7, spike: 0.13 }); g.fillStyle = color; g.fill();
  M.dot(g, -r * 0.38, -r * 0.45, r * 0.15, "#fff", 0.5);
  M.dot(g, -r * 0.3, -r * 0.12, r * 0.12, C.ink); M.dot(g, r * 0.3, -r * 0.12, r * 0.12, C.ink);
  g.strokeStyle = C.ink; g.lineWidth = r * 0.12; g.lineCap = "round";
  const my = r * 0.33, mw = r * 0.36, c = mood * r * 0.13;
  g.beginPath(); g.moveTo(-mw, my - c * 0.6); g.quadraticCurveTo(0, my + c * 1.6, mw, my - c * 0.6); g.stroke();
  g.restore();
}
function tagPill(g, s, x, y, color, { size = 22, alpha = 1, dark = C.ink } = {}) { // centred tag (TODAY / chips)
  const w = measure(g, s, size) + 28, h = size + 18; g.save(); g.globalAlpha *= alpha;
  M.rrect(g, x - w / 2, y - h / 2, w, h, h / 2); g.fillStyle = color; g.fill(); M.text(g, s, x, y + 1, { size, color: dark }); g.restore(); return w;
}
function watermark(g, alpha = 1) {
  const s = "PLAYTEST · v938", w = measure(g, s, 22) + 36; g.save(); g.globalAlpha *= alpha;
  M.panel(g, W - 24 - w, 22, w, 40, { r: 20, fill: "rgba(12,14,30,0.62)", line: "rgba(255,255,255,0.4)", lw: 2 });
  M.text(g, s, W - 24 - w / 2, 43, { size: 22, color: "rgba(255,255,255,0.95)" }); g.restore(); return w;
}
// a front-facing stand-in enemy (simple shapes; blue ink band)
function enemyKid(g, x, y, s, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.scale(s, s);
  M.rrect(g, -36, 18, 30, 40, 10); g.fillStyle = "#3a3d52"; g.fill(); M.rrect(g, 6, 18, 30, 40, 10); g.fill();
  M.rrect(g, -40, -70, 80, 92, 22); g.fillStyle = "#e8e8ee"; g.fill();
  M.rrect(g, -40, -40, 80, 22, 6); g.fillStyle = C.enemy; g.fill();
  M.rrect(g, -34, -150, 68, 90, 30); g.fillStyle = "#f2d6b3"; g.fill();
  M.dot(g, -13, -108, 6, C.ink); M.dot(g, 13, -108, 6, C.ink);
  M.rrect(g, -38, -160, 76, 26, 12); g.fillStyle = C.enemyDeep; g.fill();
  g.restore();
}

// ---------- timeline ----------
const S = { lobby: 7.2, click: 16.5, wipe: 16.55, hud: 17.1, ctl: 25.1, tip: 30.5, cmb: 34.3, die: 39.5, res: 43.4, rate: 48.8, recap: 53.8 };
const VO = 17.8, VO_ON = [0.08, 0.66, 1.16, 1.76];          // "Three. Two. One. Go!" word onsets (s into vo_321go)
const CAPS = [
  { a: 2.7, b: 6.9, id: "G1 · U18", title: "Tester access + PLAYTEST watermark", line: "The gate lets testers in; the build tag shows on loading and lobby screens." },
  { a: 7.5, b: 10.6, id: "K2", title: "Lobby 'Now playing' card", line: "Mode, map, time left, score, humans + bots before you join." },
  { a: 10.8, b: 13.8, id: "U17", title: "Known issues & what's new", line: "One card per build: what changed and what we know is broken." },
  { a: 14.0, b: 16.8, id: "G7", title: "Report button by the gear", line: "F8 or one click opens the Report form, in lobby or match." },
  { a: 17.2, b: 21.0, hud: true, id: "K3 · U2 · U3", title: "Deploy + mode splash", line: "SPAWN drops you in; the splash says the mode, the goal and your ink." },
  { a: 25.2, b: 30.3, hud: true, id: "G6 · U1", title: "Controls card (first deploy)", line: "Six basics with keycaps, then LET'S GO. PC, gamepad and touch tabs." },
  { a: 30.6, b: 34.1, hud: true, id: "U4", title: "Low-ink tip", line: "When the gauge runs low: hold SHIFT in your ink to refill." },
  { a: 34.4, b: 39.3, hud: true, title: "Combat feedback", line: "White tick per hit, gold on a headshot, red on the splat." },
  { a: 39.7, b: 43.1, hud: true, title: "Splatted (today's screen, kept short)", line: "Goo, the SPLATTED card and a quick respawn countdown." },
  { a: 43.6, b: 48.6, id: "K5", title: "A personal result for everyone", line: "Every player sees their own line: result, rank, K/D/A, coins." },
  { a: 49.0, b: 53.6, id: "U16 · G7", title: "One-tap match rating", line: "Five ink faces; 'tell us more' opens the Report form." },
];

// ---------- beat 1: loading (G1 / U18) ----------
function drawLoading(g, t) {
  M.bg(g, "lobby", t, { dark: 0.62, blur: 8, zoom: 1.06 });
  const ti = K.land(t - 2.62, K.Presets.Panel, 1.5);
  if (ti.a > 0) {
    g.save(); g.globalAlpha *= ti.a; g.translate(960, 380); g.scale(ti.s, ti.s);
    const w1 = measure(g, "INK", 170), w2 = measure(g, "WAVE", 170), x0 = -(w1 + w2) / 2;
    M.text(g, "INK", x0, 0, { size: 170, align: "left", color: C.ally, stroke: 18, shadow: 24 });
    M.text(g, "WAVE", x0 + w1, 0, { size: 170, align: "left", color: "#fff", stroke: 18, shadow: 24 });
    g.beginPath(); for (let i = 0; i <= 80; i++) { const xx = x0 + 10 + (w1 + w2 - 20) * i / 80, yy = 112 + Math.sin(i / 80 * Math.PI * 5 - t * 4) * 9; i ? g.lineTo(xx, yy) : g.moveTo(xx, yy); }
    g.strokeStyle = C.ally; g.lineWidth = 10; g.lineCap = "round"; g.stroke(); g.restore();
  }
  const show = clamp((t - 2.65) / 0.3, 0, 1); if (show <= 0) return;
  g.save(); g.globalAlpha *= show;
  const p = value(t, [[2.65, 0], [3.1, 0.16], [3.7, 0.21], [4.5, 0.5], [5.4, 0.72], [6.2, 0.9], [6.8, 1]]);
  const bx = 560, bw = 800, by = 600, bh = 32;
  M.panel(g, bx, by, bw, bh, { r: 16, fill: "rgba(255,255,255,0.10)", line: "rgba(255,255,255,0.35)", lw: 2 });
  if (p > 0.005) { M.rrect(g, bx + 5, by + 5, Math.max(22, (bw - 10) * p), bh - 10, 11); const lg = g.createLinearGradient(bx, 0, bx + bw, 0); lg.addColorStop(0, C.allyDeep); lg.addColorStop(1, C.ally); g.fillStyle = lg; g.fill(); }
  M.text(g, `${Math.round(p * 100)}%`, bx + bw + 24, by + bh / 2, { size: 30, align: "left" });
  if (t < 3.7) { // checking access
    const sw = measure(g, "Checking tester access…", 30);
    M.ring(g, 960 - sw / 2 - 30, 680, 15, { lw: 5, color: C.lime, from: t * 7, to: t * 7 + 4.2 });
    M.text(g, "Checking tester access…", 960 + 4, 680, { size: 30, color: "rgba(255,255,255,0.9)" });
  } else {
    const k = K.land(t - 3.7, K.Presets.Stamp, 1.2), s = "Tester access OK", sw = measure(g, s, 32), pw = sw + 100;
    g.save(); g.globalAlpha *= k.a; g.translate(960, 680); g.scale(k.s, k.s);
    M.panel(g, -pw / 2, -32, pw, 64, { r: 32, fill: "rgba(12,14,30,0.85)", line: C.lime, lw: 3 });
    tick(g, -pw / 2 + 38, 0, 19); M.text(g, s, -pw / 2 + 70, 1, { size: 32, align: "left" }); g.restore();
    M.text(g, "Not on the list? A friendly 'not a tester yet' screen instead.", 960, 752, { size: 24, color: "rgba(255,255,255,0.72)", font: M.BODY, weight: 700, alpha: clamp((t - 4.3) / 0.4, 0, 1) });
  }
  g.restore();
}

// ---------- beat 2: lobby (K2, U17, G7) ----------
const CUR_LOBBY = [[13.9, 1520, 660], [14.6, 1690, 118], [15.5, 1690, 118], [16.3, 1650, 942], [17, 1650, 942]];
function nowPlaying(g, t) {
  const u = ease.outCubic(u01(t, 7.6, 8.05)); if (u <= 0) return;
  const x = 1420 + (1 - u) * 520, y = 160, w = 460, h = 350;
  M.panel(g, x, y, w, h, { r: 24, fill: DARK, line: "rgba(255,255,255,0.18)", lw: 2 });
  M.dot(g, x + 34, y + 38, 8, C.red, 0.6 + 0.4 * Math.sin(t * 6));
  M.text(g, "NOW PLAYING", x + 52, y + 38, { size: 24, align: "left", color: C.lime });
  M.text(g, "TEAM DEATHMATCH", x + 30, y + 90, { size: 40, align: "left", maxW: w - 60 });
  M.text(g, "Tidewater Plaza", x + 30, y + 134, { size: 28, align: "left", color: "rgba(255,255,255,0.75)", font: M.BODY, weight: 700 });
  g.fillStyle = "rgba(255,255,255,0.14)"; g.fillRect(x + 30, y + 164, w - 60, 2);
  const secs = 192 - Math.max(0, Math.floor(t - 7.6)), mm = Math.floor(secs / 60), ss = String(secs % 60).padStart(2, "0");
  clockIcon(g, x + 44, y + 208, 14); M.text(g, `${mm}:${ss} left`, x + 70, y + 208, { size: 30, align: "left" });
  M.text(g, "22", x + w - 30, y + 208, { size: 42, align: "right", color: C.enemy, stroke: 6 });
  M.text(g, "–", x + w - 100, y + 206, { size: 36, align: "center" });
  M.text(g, "18", x + w - 122, y + 208, { size: 42, align: "right", color: C.ally, stroke: 6 });
  M.text(g, "3 humans + 7 bots", x + 30, y + 262, { size: 26, align: "left", color: "rgba(255,255,255,0.9)" });
  for (let i = 0; i < 10; i++) { const px = x + 44 + i * 38, py = y + 312; i < 3 ? person(g, px, py, "#fff") : bot(g, px, py, "rgba(255,255,255,0.6)"); }
}
function knownCard(g, t) {
  const u = ease.outCubic(u01(t, 10.9, 11.35)); if (u <= 0) return;
  const x = 60 - (1 - u) * 640, y = 236, w = 570, h = 410;
  M.panel(g, x, y, w, h, { r: 24, fill: DARK, line: "rgba(255,255,255,0.18)", lw: 2 });
  M.text(g, "Known issues & what's new", x + 28, y + 46, { size: 30, align: "left" });
  M.text(g, "v938", x + w - 28, y + 46, { size: 22, align: "right", color: "rgba(255,255,255,0.6)" });
  g.fillStyle = "rgba(255,255,255,0.14)"; g.fillRect(x + 28, y + 78, w - 56, 2);
  const chip = (s, cy, col) => { const cw = measure(g, s, 22) + 26; M.rrect(g, x + 28, cy - 17, cw, 34, 10); g.fillStyle = col; g.fill(); M.text(g, s, x + 28 + cw / 2, cy + 1, { size: 22, color: C.ink }); };
  const line = (s, cy) => M.text(g, s, x + 34, cy, { size: 24, align: "left", font: M.BODY, weight: 700, color: "rgba(255,255,255,0.92)" });
  chip("NEW", y + 114, C.lime); line("• A round card shows what you'd join", y + 156); line("• Rate each match in one tap", y + 192);
  chip("KNOWN ISSUES", y + 240, "#ff8a7a"); line("• Bots can stall on steep ramps", y + 282); line("• Kill feed may lag on phones", y + 318);
  M.text(g, "Full list: Settings › About", x + 28, y + 370, { size: 22, align: "left", color: "rgba(255,255,255,0.6)", font: M.BODY, weight: 700 });
}
function reportRow(g, t) {
  const hov = fade(t, 14.6, 15.5, 0.12, 0.2);
  gear(g, 1846, 110, 24);
  key(g, "F8", 1772, 106, { h: 52, size: 26, pressed: hov * 0.5 });
  M.text(g, "Report", 1734, 108, { size: 32, align: "right", stroke: 8, color: hov > 0.5 ? C.lime : "#fff" });
  if (hov > 0) { // tooltip
    g.save(); g.globalAlpha *= hov; const s = "Report a bug or an idea", w = measure(g, s, 24) + 36;
    M.panel(g, 1600 - w, 86, w, 46, { r: 14, fill: "rgba(12,14,30,0.92)", line: "rgba(255,255,255,0.25)", lw: 2 });
    M.text(g, s, 1600 - w / 2, 110, { size: 24 }); g.restore();
  }
}
function spawnButton(g, t) {
  const x = 1640, y = 930, w = 380, h = 108;
  const pul = 1 + 0.035 * Math.sin(t * 4.6), pr = K.press(t - S.click, 1);
  for (let k = 0; k < 2; k++) { const u = ((t - 7.2) / 1.4 + k * 0.5) % 1; if (t < 7.2) break; g.save(); g.globalAlpha *= 0.5 * (1 - u); M.rrect(g, x - w / 2 - u * 30, y - h / 2 - u * 22, w + u * 60, h + u * 44, 30 + u * 10); g.strokeStyle = C.lime; g.lineWidth = 5; g.stroke(); g.restore(); }
  g.save(); g.translate(x, y); g.scale(pul * pr, pul * pr);
  M.panel(g, -w / 2, -h / 2, w, h, { r: 30, fill: C.lime, line: "rgba(255,255,255,0.7)", lw: 3, glow: M.hexA(C.lime, 0.8) });
  M.text(g, "SPAWN", 0, 2, { size: 62, color: C.ink }); g.restore();
  M.text(g, "Joins the round in progress", x, y + 82, { size: 24, color: "#fff", stroke: 6, font: M.BODY, weight: 800 });
}
function drawLobby(g, t) {
  M.bg(g, "lobby", t, { zoom: 1.05, drift: 14 });
  M.squidkid(g, 790 + 26 * Math.sin(t * 0.7), 700, 0.6, "#7fd0ff");
  M.squidkid(g, 1300 - 22 * Math.sin(t * 0.55), 690, 0.56, C.pink);
  M.squidkid(g, 1110, 905 + 3 * Math.sin(t * 4), 1.45, C.ally);
  nowPlaying(g, t); knownCard(g, t); reportRow(g, t); spawnButton(g, t);
  focus(g, t, 7.7, 10.6, 1420, 160, 460, 350);
  focus(g, t, 11.0, 13.8, 60, 236, 570, 410);
  focus(g, t, 14.1, 15.6, 1630, 76, 250, 68);
  const cp = path(t, CUR_LOBBY); cursor(g, cp.x, cp.y, { alpha: fade(t, 13.9, 16.9, 0.2, 0.2), press: t > S.click && t < S.click + 0.15 ? 1 : 0 });
  clickRing(g, t, S.click, cp.x, cp.y);
}

// ---------- the match HUD (bg_hud) and its planned pieces ----------
function hudBase(g, t, now) { // now = real video time (the clock never jumps at the CUT)
  const sh = M.shakeOffset(t, [{ t0: 35.3, amp: 3, dur: 0.15 }, { t0: 36.58, amp: 5, dur: 0.2 }, { t0: 37.9, amp: 8, dur: 0.3 }, { t0: 39.6, amp: 6, dur: 0.2 }, { t0: 39.95, amp: 16, dur: 0.45 }]);
  const dieU = u01(t, 39.95, 40.4);
  if (dieU > 0) g.filter = `grayscale(${0.75 * dieU}) brightness(${1 - 0.4 * dieU})`;
  g.drawImage(M.img("hud"), sh.x - 8, sh.y - 6, W + 16, H + 12);
  g.filter = "none";
  // the clock counts the round we joined (bg says 1:23). No mode line under it: the splash says the mode.
  const secs = 183 - Math.max(0, Math.floor(now - S.hud)), mm = Math.floor(secs / 60), ss = String(secs % 60).padStart(2, "0");
  g.save(); g.translate(sh.x, sh.y); M.rrect(g, 950, 42, 92, 50, 10); g.fillStyle = "#000"; g.fill();
  M.text(g, `${mm}:${ss}`, 997, 67, { size: 42 }); g.restore();
}
function inkGauge(t) { // 0..1, the ink tank shown beside the crosshair
  if (t < 30.6) return 0.34;
  if (t < 33.6) return value(t, [[30.6, 0.34], [31.0, 0.06], [32.4, 0.06], [33.6, 1]]);
  return 1 - 0.22 * u01(t, 35.0, 37.9);
}
function drawGauge(g, t, alpha = 1) {
  const v = inkGauge(t), x = 1026, y0 = 466, h = 148, w = 22, low = v < 0.12;
  g.save(); g.globalAlpha *= alpha;
  if (low) M.glow(g, x, y0 + h - 14, 46, C.red, 0.35 + 0.25 * Math.sin(t * 14));
  M.panel(g, x - w / 2, y0, w, h, { r: 11, fill: "rgba(10,12,30,0.62)", line: low ? M.hexA(C.red, 0.6 + 0.4 * Math.sin(t * 14)) : "rgba(255,255,255,0.85)", lw: low ? 3.5 : 2.5 });
  const fh = (h - 8) * v; if (fh > 1) { M.rrect(g, x - w / 2 + 4, y0 + h - 4 - fh, w - 8, fh, 7); g.fillStyle = low ? C.red : C.lime; g.fill(); }
  g.restore();
}
// K3 · U2 · U3: one ~2.5 s splash says the mode, the goal and your ink (the 'YOUR INK' swatch sits inside it), then dries
// off. No separate ink banner after it and no persistent mode line under the clock.
// The splash sits below the Points cards (their splats end near y 305): centre y SPLASH_Y at SPLASH_S scale spans
// y 320-590, so it still crosses the crosshair (as any centred splash must) but no more than before.
const SPLASH_Y = 455, SPLASH_S = 0.9, COUNT_Y = 670;
function modeSplash(g, t) {
  if (t < 17.5 || t > 20.6) return;
  const k = K.land(t - 17.5, K.Presets.Stamp, 1.6), d = t > 20.25 ? K.dry(t - 20.25, 2) : { s: 1, a: 1 };
  g.save(); g.globalAlpha *= k.a * d.a; g.translate(960, SPLASH_Y); g.scale(k.s * d.s * SPLASH_S, k.s * d.s * SPLASH_S);
  M.panel(g, -560, -150, 1120, 300, { r: 34, fill: "rgba(12,14,30,0.9)", line: M.hexA(C.lime, 0.9), lw: 4 });
  M.text(g, "TEAM DEATHMATCH", 0, -70, { size: 100, stroke: 12 });
  M.text(g, "First team to 50 splats", 0, 16, { size: 46, color: C.lime });
  // U3: your ink swatch, a beat after the mode lands
  const r = K.land(t - 17.95, K.Presets.Panel, 1.3);
  if (r.a > 0) {
    const lb = "YOUR INK:", nm = "TANGERINE", note = "changes every match";
    const wl = measure(g, lb, 30), wn = measure(g, nm, 52), wt = measure(g, note, 24, M.BODY, 700);
    const sw = 60, gw = sw + 16 + wl + 14 + wn + 26 + wt, cy = 96, bw = gw + 60;
    g.save(); g.globalAlpha *= r.a; g.translate(0, cy); g.scale(r.s, r.s); g.translate(0, -cy);
    M.panel(g, -bw / 2, cy - 38, bw, 76, { r: 38, fill: M.hexA(C.ally, 0.16), line: M.hexA(C.ally, 0.85), lw: 3 });
    let x = -gw / 2;
    M.inkSplat(g, x + sw / 2, cy, 26, C.ally, { seed: 7, drops: 0, grow: K.land(t - 18.0, K.Presets.Splat, 1.2).s }); x += sw + 16;
    M.text(g, lb, x, cy + 1, { size: 30, align: "left", color: "rgba(255,255,255,0.8)" }); x += wl + 14;
    M.text(g, nm, x, cy + 1, { size: 52, align: "left", color: C.ally, stroke: 8 }); x += wn + 26;
    M.text(g, note, x, cy + 3, { size: 24, align: "left", color: "rgba(255,255,255,0.65)", font: M.BODY, weight: 700 });
    g.restore();
  }
  g.restore();
  // the same ink on your tank
  for (let i = 0; i < 2; i++) { const u = ((t - 18.3) / 1.1 + i * 0.5) % 1; if (t < 18.3 || t > 20.2) break; M.ring(g, 832, 832, 50 + u * 60, { lw: 5, color: C.ally, alpha: 0.85 * (1 - u) * (1 - u01(t, 19.9, 20.2)) }); }
  // 3-2-1-GO under the splash, synced to vo_321go
  if (t < 20.0) {
    const marks = ["3", "2", "1", "GO!"];
    for (let i = 3; i >= 0; i--) { const t0 = VO + VO_ON[i]; if (t >= t0) {
      const d = K.land(t - t0, K.Presets.Dot, 1), a = d.a * (1 - u01(t, 19.8, 20.0));
      if (i < 3) { M.dot(g, 960, COUNT_Y, 58 * d.s, "rgba(12,14,30,0.85)", a); M.ring(g, 960, COUNT_Y, 58 * d.s, { lw: 4, color: "#fff", alpha: a }); M.text(g, marks[i], 960, COUNT_Y + 2, { size: 64 * d.s, alpha: a }); }
      else M.text(g, "GO!", 960, COUNT_Y, { size: 96 * d.s, color: C.lime, stroke: 12, alpha: a });
      break; } }
  }
}
const CTL_ROWS = [["WASD", "Move"], ["LMB", "Shoot"], ["SHIFT", "Swim in your ink"], ["SPACE", "Jump"], ["G", "Grenade"], ["X", "Special"]];
function controlsCard(g, t) {
  if (t < 25.1 || t > 30.5) return;
  M.panel(g, 0, 0, W, H, { r: 0, fill: "rgba(6,8,20,0.5)", line: null, alpha: fade(t, 25.1, 30.0, 0.3, 0.4) });
  const k = K.land(t - 25.2, K.Presets.Panel, 1.3), d = t > 30.0 ? K.dry(t - 30.0, 2) : { s: 1, a: 1 };
  const x = 440, y = 190, w = 1040, h = 620;
  g.save(); g.globalAlpha *= k.a * d.a; g.translate(960, 500); g.scale(k.s * d.s, k.s * d.s); g.translate(-960, -500);
  M.panel(g, x, y, w, h, { r: 32, fill: "rgba(12,14,30,0.94)", line: "rgba(255,255,255,0.2)", lw: 2 });
  M.text(g, "CONTROLS", x + 50, y + 64, { size: 56, align: "left" });
  const fs = "FIRST DEPLOY ONLY", fw = measure(g, fs, 22) + 30; M.rrect(g, x + w - 50 - fw, y + 46, fw, 38, 19); g.strokeStyle = C.lime; g.lineWidth = 2.5; g.stroke();
  M.text(g, fs, x + w - 50 - fw / 2, y + 66, { size: 22, color: C.lime });
  let tx = x + 50; for (const [i, s] of ["PC", "GAMEPAD", "TOUCH"].entries()) { const tw = measure(g, s, 24) + 40;
    M.rrect(g, tx, y + 108, tw, 44, 22); if (i === 0) { g.fillStyle = "#fff"; g.fill(); } else { g.strokeStyle = "rgba(255,255,255,0.3)"; g.lineWidth = 2; g.stroke(); }
    M.text(g, s, tx + tw / 2, y + 131, { size: 24, color: i === 0 ? C.ink : "rgba(255,255,255,0.6)" }); tx += tw + 14; }
  g.fillStyle = "rgba(255,255,255,0.12)"; g.fillRect(x + 50, y + 172, w - 100, 2);
  CTL_ROWS.forEach(([kk, lbl], i) => {
    const t0 = 25.6 + i * 0.22, r = K.land(t - t0, K.Presets.Panel, 1); if (r.a <= 0) return;
    const col = i % 2, row = Math.floor(i / 2), rx = x + 50 + col * 500, ry = y + 236 + row * 96;
    g.save(); g.globalAlpha *= r.a; const kw = keyW(g, kk); g.translate(rx + kw / 2, ry); g.scale(r.s, r.s);
    key(g, kk, 0, 0); M.text(g, lbl, kw / 2 + 22, 2, { size: 34, align: "left" }); g.restore();
  });
  const bk = K.land(t - 27.0, K.Presets.Panel, 1.2), pr = K.press(t - 29.9, 1);
  if (bk.a > 0) { g.save(); g.globalAlpha *= bk.a; g.translate(960, y + 530); g.scale(bk.s * pr, bk.s * pr);
    M.panel(g, -170, -42, 340, 84, { r: 26, fill: C.lime, line: "rgba(255,255,255,0.7)", lw: 3 }); M.text(g, "LET'S GO", 0, 1, { size: 42, color: C.ink }); g.restore(); }
  M.text(g, "Settings › Controls shows it again", 960, y + 594, { size: 22, color: "rgba(255,255,255,0.55)", font: M.BODY, weight: 700 });
  g.restore();
  const cp = path(t, [[28.7, 1330, 860], [29.6, 1000, 735], [30.4, 1000, 735]]);
  cursor(g, cp.x, cp.y, { alpha: fade(t, 28.7, 30.0, 0.2, 0.25), press: t > 29.9 && t < 30.05 ? 1 : 0 }); clickRing(g, t, 29.9, cp.x, cp.y);
}
// U4: a small first-time card right beside the ink gauge (right of the crosshair), pointing at it
function refillTip(g, t) {
  if (t < 31.35 || t > 34.2) return;
  const k = K.land(t - 31.35, K.Presets.Panel, 1.2), d = t > 33.8 ? K.dry(t - 33.8, 2) : { s: 1, a: 1 };
  const x = 1074, cy = 548, l1 = "Hold", l2 = "in your ink to refill", w1 = measure(g, l1, 30), w2 = measure(g, l2, 30);
  const kw = keyW(g, "SHIFT", 22), w = Math.max(w2, w1 + kw + 60) + 52, h = 124, y = cy - h / 2, fill = "rgba(12,14,30,0.92)";
  g.save(); g.globalAlpha *= k.a * d.a; g.translate(x - 14, cy); g.scale(k.s * d.s, k.s * d.s); g.translate(-(x - 14), -cy);
  M.panel(g, x, y, w, h, { r: 22, fill, line: M.hexA(C.lime, 0.7), lw: 3 });
  g.beginPath(); g.moveTo(x + 4, cy - 14); g.lineTo(x - 14, cy); g.lineTo(x + 4, cy + 14); g.closePath(); g.fillStyle = fill; g.fill(); // pointer at the gauge
  g.beginPath(); g.moveTo(x + 1, cy - 13); g.lineTo(x - 14, cy); g.lineTo(x + 1, cy + 13); g.strokeStyle = M.hexA(C.lime, 0.7); g.lineWidth = 3; g.lineJoin = "round"; g.stroke();
  const ts = "FIRST TIME ONLY", tw = measure(g, ts, 17) + 24; // small tag on the top edge
  M.rrect(g, x + 20, y - 15, tw, 30, 15); g.fillStyle = "rgb(12,14,30)"; g.fill(); g.strokeStyle = C.lime; g.lineWidth = 2.5; g.stroke();
  M.text(g, ts, x + 20 + tw / 2, y + 1, { size: 17, color: C.lime });
  M.text(g, l1, x + 26, y + 52, { size: 30, align: "left" });
  key(g, "SHIFT", x + 26 + w1 + 14 + kw / 2, y + 48, { h: 46, size: 22, pressed: t > 32.3 && t < 33.6 ? 1 : 0 });
  M.text(g, l2, x + 26, y + 96, { size: 30, align: "left" });
  if (t > 33.6) tick(g, x + w - 34, y + 50, 17, C.lime, clamp((t - 33.6) / 0.15, 0, 1));
  g.restore();
}
function swimRipples(g, t) { // squid swim + refill at the player's feet while SHIFT is held
  if (t < 32.3 || t > 33.9) return;
  for (let i = 0; i < 3; i++) { const u = ((t - 32.3) / 0.75 + i / 3) % 1;
    g.save(); g.globalAlpha *= 0.8 * (1 - u) * fade(t, 32.3, 33.6, 0.1, 0.3); g.beginPath(); g.ellipse(840, 872, 60 + u * 150, (60 + u * 150) * 0.24, 0, 0, Math.PI * 2); g.strokeStyle = C.ally; g.lineWidth = 6; g.stroke(); g.restore(); }
}
// combat: shots from the gun hand to the crosshair, hit / headshot / splat markers, kill feed
const GUN = [948, 700];
const VOLLEYS = [{ shots: [35.0, 35.12, 35.24], hit: 35.3, kind: "hit" }, { shots: [36.4, 36.52], hit: 36.58, kind: "head" }, { shots: [37.6, 37.72, 37.84], hit: 37.9, kind: "splat" }];
const MARK = { hit: { col: "#ffffff", word: "HIT" }, head: { col: C.gold, word: "HEADSHOT" }, splat: { col: C.red, word: "SPLAT!" } };
function enemyPos(t) {
  const x = 960 + 230 * (1 - ease.outCubic(u01(t, 34.3, 34.95))) + 6 * Math.sin(t * 3.1);
  const y = value(t, [[35.6, 556], [36.1, 605], [36.95, 605], [37.35, 556]]);
  return { x, y };
}
function hitMark(g, t, t0, color, big) {
  const dt = t - t0; if (dt < 0 || dt > 0.6) return; const k = 1 - dt / 0.6;
  g.save(); g.globalAlpha *= Math.min(1, k * 1.6); g.strokeStyle = color; g.lineWidth = 6 * big; g.lineCap = "round"; g.shadowColor = "rgba(0,0,0,0.6)"; g.shadowBlur = 6;
  const s = (18 + 12 * (1 - k)) * big, e = s + 20 * big;
  for (let i = 0; i < 4; i++) { const a = Math.PI / 4 + i * Math.PI / 2; g.beginPath(); g.moveTo(960 + Math.cos(a) * s, 540 + Math.sin(a) * s); g.lineTo(960 + Math.cos(a) * e, 540 + Math.sin(a) * e); g.stroke(); }
  g.restore();
}
function combat(g, t) {
  if (t < 34.3 || t > 39.5) return;
  const ep = enemyPos(t), dead = t >= 37.9;
  enemyKid(g, ep.x, ep.y, 0.62, dead ? 0 : clamp((t - 34.3) / 0.2, 0, 1));
  for (const v of VOLLEYS) {
    for (const s of v.shots) M.shot(g, GUN[0], GUN[1], 960, 540, prog(t, s, 0.07), C.ally, { width: 9 });
    const dt = t - v.hit;
    if (dt >= 0 && dt < 0.5 && v.kind !== "splat") M.inkSplat(g, 962, 546, 18, C.ally, { seed: 11 + v.hit * 10, grow: K.land(dt, K.Presets.Splat, 1).s, alpha: 1 - dt / 0.5, drops: 4 });
  }
  if (t >= 37.9) { M.inkSplat(g, 962, 618, 44, C.enemy, { seed: 23, grow: K.land(t - 37.9, K.Presets.Splat, 1).s, alpha: 1 - u01(t, 38.6, 39.2), drops: 5 }); M.burst(g, t, 37.9, 960, 570, { color: C.enemy, n: 22, speed: 650, size: 12, seed: 9 }); }
  M.ring(g, 960, 540, 30, { lw: 3, color: "#fff", alpha: 0.9 }); M.dot(g, 960, 540, 2.5, "#fff");
  for (const v of VOLLEYS) {
    const m = MARK[v.kind], dt = t - v.hit;
    hitMark(g, t, v.hit, m.col, v.kind === "splat" ? 1.35 : v.kind === "head" ? 1.15 : 1);
    if (dt >= 0 && dt < 1.0) M.text(g, m.word, 1058, 470 - dt * 26, { size: v.kind === "hit" ? 34 : 40, align: "left", color: m.col, stroke: 8, alpha: 1 - u01(dt, 0.7, 1.0) });
    if (v.kind === "head" && dt >= 0 && dt < 0.4) M.ring(g, 960, 540, 34 + dt * 120, { lw: 5, color: C.gold, alpha: 1 - dt / 0.4 });
  }
  // kill feed pill
  const kf = ease.outBack(clamp((t - 38.05) / 0.35, 0, 1), 1.2); if (t >= 38.05) {
    const x = 1880 - 420 + (1 - kf) * 460, y = 178;
    M.panel(g, x, y, 420, 60, { r: 30, fill: "rgba(12,14,30,0.88)", line: "rgba(255,255,255,0.25)", lw: 2 });
    M.text(g, "You", x + 34, y + 31, { size: 30, align: "left", color: C.lime });
    gunIcon(g, x + 170, y + 28, 1);
    M.text(g, "Bot_Kiwi", x + 390, y + 31, { size: 30, align: "right", color: C.pink });
  }
}
// splatted (today's death screen, kept short)
function goo(g, t, t0, color) {
  const u = ease.outCubic(u01(t, t0, t0 + 0.45)), u2 = ease.outCubic(u01(t, t0 + 0.15, t0 + 3)); if (u <= 0) return;
  g.save(); g.fillStyle = color;
  for (let i = 0; i < 10; i++) { const x = i * 213 - 10, r = (130 + (i % 3) * 34) * u; M.blobPath(g, x, -40, r, { seed: 300 + i, lumps: 7, spike: 0.18 }); g.fill(); }
  for (const [x, y, r, sd] of [[-30, 420, 170, 401], [-40, 820, 150, 402], [1950, 380, 160, 403], [1960, 800, 170, 404]]) { M.blobPath(g, x, y, r * u, { seed: sd, lumps: 7, spike: 0.18 }); g.fill(); }
  const R = M.rand(77);
  for (let i = 0; i < 6; i++) { const x = 160 + i * 320 + R() * 90, w = 24 + R() * 14, L = (40 + R() * 110) * u2 + 50 * u; M.rrect(g, x - w / 2, 40, w, L, w / 2); g.fill(); M.dot(g, x, 40 + L, w * 0.6, color); }
  g.restore();
}
function splatted(g, t) {
  if (t < 39.5 || t > 43.5) return;
  for (const s of [39.55, 39.7]) M.shot(g, 140, 360, 900, 700, prog(t, s, 0.12), C.enemy, { width: 13 });
  M.edgeGlow(g, C.enemy, 0.55 * (M.pulse(t, 39.6, 0.35) + M.pulse(t, 39.75, 0.35)));
  if (t < 39.95) return;
  M.panel(g, 0, 0, W, H, { r: 0, fill: "rgba(6,8,24,0.35)", line: null, alpha: u01(t, 39.95, 40.3) });
  goo(g, t, 39.95, C.enemyDeep);
  const k = K.land(t - 40.15, K.Presets.Stamp, 1.3); if (k.a <= 0) return;
  g.save(); g.globalAlpha *= k.a; g.translate(960, 470); g.scale(k.s, k.s);
  M.panel(g, -380, -125, 760, 250, { r: 30, fill: "rgba(12,14,30,0.92)", line: M.hexA(C.enemy, 0.9), lw: 4 });
  M.text(g, "SPLATTED", 0, -30, { size: 104, stroke: 14, strokeColor: C.enemyDeep });
  M.dot(g, -170, 64, 24, C.enemy); M.dot(g, -170, 58, 10, "#f2d6b3");
  M.text(g, "by Bot_Mango · Ink AK", -132, 64, { size: 30, align: "left", color: "rgba(255,255,255,0.88)" });
  g.restore();
  tagPill(g, "TODAY · already in the game", 960, 318, "rgba(200,204,220,0.92)", { alpha: k.a });
  // respawn countdown
  const c = t < 40.6 ? 3 : t < 41.6 ? 3 : t < 42.6 ? 2 : 1, frac = u01(t, 40.6, 43.4);
  const a = clamp((t - 40.6) / 0.2, 0, 1) * (1 - u01(t, 43.1, 43.4));
  if (a > 0) {
    M.dot(g, 960, 700, 58, "rgba(12,14,30,0.85)", a); M.ring(g, 960, 700, 58, { lw: 6, color: "rgba(255,255,255,0.2)", alpha: a });
    M.ring(g, 960, 700, 58, { lw: 6, color: C.lime, alpha: a, to: Math.PI * 2 * (1 - frac) });
    const pk = K.punch(t - [40.6, 41.6, 42.6][3 - c], 1.25, 1);
    M.text(g, String(c), 960, 702, { size: 64 * pk, alpha: a });
    M.text(g, "Respawn", 960, 790, { size: 28, alpha: a, stroke: 6 });
  }
}
function drawHud(g, t, now) {
  hudBase(g, t, now);
  if (t >= 20.5 && t < 40.2) drawGauge(g, t, clamp((t - 20.5) / 0.3, 0, 1) * (1 - u01(t, 39.95, 40.2)));
  focus(g, t, 31.1, 33.9, 1009, 460, 34, 160);
  modeSplash(g, t); swimRipples(g, t); combat(g, t); refillTip(g, t); splatted(g, t); controlsCard(g, t);
  if (t >= 30.6 && t < 31.0) for (const s of [30.6, 30.72, 30.84, 30.96]) M.shot(g, GUN[0], GUN[1], 1130, 470, prog(t, s, 0.1), C.ally, { width: 9 });
  if (t >= 31.15 && t < 31.6) M.burst(g, t, 31.15, GUN[0] + 4, GUN[1] - 8, { color: "rgba(255,255,255,0.8)", n: 6, speed: 120, size: 6, kind: "bubble", seed: 5, gravity: -200, life: 0.4 });
}

// ---------- beats 9-10: results (K5) + rating (U16 / G7) ----------
const SEGS = [{ big: "YOU WIN", col: C.lime, small: "result" }, { big: "#4 of 10", col: "#fff", small: "your rank" }, { big: "7 / 3 / 2", col: "#fff", small: "splats / deaths / assists" }, { big: "+210 coins", col: C.gold, small: "earned", coin: true }];
const FACES = [{ m: -2, c: "#ff5a5a" }, { m: -1, c: "#ff9f1c" }, { m: 0, c: "#ffcf3a" }, { m: 1, c: "#b6f23a" }, { m: 2, c: "#4be3a0" }];
const CUR_RATE = [[49.6, 1500, 1010], [50.2, 1186, 790], [50.6, 1186, 790], [50.9, 1278, 790], [52, 1278, 790]];
function drawResults(g, t) {
  M.bg(g, "hud", t, { zoom: 1.03, drift: 6, blur: 12, dark: 0.66 });
  const hk = K.land(t - 43.5, K.Presets.Panel, 1.2);
  M.text(g, "ROUND OVER", 960, 140, { size: 72, stroke: 10, alpha: hk.a });
  M.text(g, "Team Deathmatch · Tidewater Plaza · first to 50", 960, 200, { size: 28, color: "rgba(255,255,255,0.75)", font: M.BODY, weight: 700, alpha: hk.a });
  const rows = [{ n: "YOUR TEAM", col: C.ally, v: 50 }, { n: "THEIR TEAM", col: C.enemy, v: 41 }];
  rows.forEach((r, i) => {
    const y = 290 + i * 84, a = clamp((t - 43.7 - i * 0.12) / 0.25, 0, 1); if (a <= 0) return;
    const grow = ease.outCubic(u01(t, 43.85 + i * 0.1, 44.8)), val = Math.round(r.v * grow);
    g.save(); g.globalAlpha *= a;
    M.rrect(g, 380, y - 26, 220, 52, 14); g.fillStyle = r.col; g.fill(); M.text(g, r.n, 490, y + 1, { size: 26, color: i ? "#fff" : C.ink });
    M.panel(g, 620, y - 22, 800, 44, { r: 22, fill: "rgba(255,255,255,0.1)", line: null });
    const fw = 800 * (r.v / 50) * grow; if (fw > 2) { M.rrect(g, 620, y - 22, Math.max(44, fw), 44, 22); g.fillStyle = r.col; g.fill(); }
    M.text(g, String(val), 620 + Math.max(44, fw) + 22, y + 1, { size: 42, align: "left", stroke: 8 });
    g.restore();
  });
  // personal line (K5)
  const pk = K.land(t - 45.2, K.Presets.Stamp, 1.3);
  if (pk.a > 0) {
    const sizes = SEGS.map((s) => measure(g, s.big, 50) + (s.coin ? 52 : 0)), sep = 70, inner = sizes.reduce((a, b) => a + b, 0) + sep * (SEGS.length - 1);
    const av = 96, pw = inner + av + 90, x0 = 960 - pw / 2;
    g.save(); g.globalAlpha *= pk.a; g.translate(960, 560); g.scale(pk.s, pk.s); g.translate(-960, -560);
    M.panel(g, x0, 560 - 74, pw, 148, { r: 40, fill: "rgba(12,14,30,0.94)", line: M.hexA(C.lime, 0.85), lw: 4, glow: M.hexA(C.lime, 0.35) });
    M.inkSplat(g, x0 + 70, 560, 40, C.ally, { seed: 31, drops: 0 }); M.text(g, "YOU", x0 + 70, 562, { size: 24, color: C.ink });
    let x = x0 + 70 + av / 2 + 36;
    SEGS.forEach((s, i) => {
      const sa = clamp((t - 45.2 - i * 0.3) / 0.2, 0, 1), sp = K.punch(t - 45.2 - i * 0.3, 1.15, 1);
      if (sa > 0) {
        let tx = x; if (s.coin) { coinIcon(g, x + 20, 546, 20); tx = x + 52; }
        M.text(g, s.big, tx + (sizes[i] - (s.coin ? 52 : 0)) / 2, 546, { size: 50 * sp, color: s.col, alpha: sa, stroke: 6 });
        M.text(g, s.small, x + sizes[i] / 2, 600, { size: 22, color: "rgba(255,255,255,0.62)", font: M.BODY, weight: 700, alpha: sa });
      }
      if (i < SEGS.length - 1) M.dot(g, x + sizes[i] + sep / 2, 548, 6, "rgba(255,255,255,0.4)", sa);
      x += sizes[i] + sep;
    });
    g.restore();
  }
  M.text(g, "Today only the top 5 see their rank. Now every player gets a line.", 960, 668, { size: 26, color: "rgba(255,255,255,0.8)", font: M.BODY, weight: 700, alpha: clamp((t - 46.6) / 0.4, 0, 1) });
  // rating strip (U16)
  const ru = ease.outCubic(u01(t, 49.0, 49.4)); if (ru <= 0) return;
  const sy = 790 + (1 - ru) * 60, picked = t >= 51.1;
  g.save(); g.globalAlpha *= ru;
  M.panel(g, 510, sy - 66, 920, 132, { r: 30, fill: "rgba(12,14,30,0.92)", line: "rgba(255,255,255,0.22)", lw: 2 });
  M.text(g, picked ? "Rating sent: 4 of 5" : "How was that match?", 550, sy - 12, { size: 34, align: "left", color: picked ? C.lime : "#fff" });
  M.text(g, picked ? "Sent with mode, map and result" : "One tap, then back to the lobby", 550, sy + 30, { size: 22, align: "left", color: "rgba(255,255,255,0.6)", font: M.BODY, weight: 700 });
  const cp = path(t, CUR_RATE);
  FACES.forEach((f, i) => {
    const fx = 1002 + i * 92, hov = Math.abs(cp.x - fx) < 40 && t > 50.1 && !picked ? 1 : 0;
    const pp = i === 3 ? K.punch(t - 51.1, 1.3, 1) : 1, sel = picked && i === 3;
    inkFace(g, fx, sy, 36, f.m, f.c, 50 + i, { alpha: picked && !sel ? 0.35 : 1, scale: (hov ? 1.15 : 1) * pp * (sel ? 1.12 : 1) });
    if (sel) M.ring(g, fx, sy, 50, { lw: 4, color: "#fff", alpha: clamp((t - 51.1) / 0.2, 0, 1) });
  });
  g.restore();
  cursor(g, cp.x, cp.y, { alpha: fade(t, 49.6, 51.5, 0.2, 0.3), press: t > 51.1 && t < 51.25 ? 1 : 0 }); clickRing(g, t, 51.1, cp.x, cp.y);
  // toast: Thanks! Tell us more -> Report
  const tk = ease.outBack(clamp((t - 51.6) / 0.35, 0, 1), 1.2); if (t < 51.6) return;
  const tw = 600, tx = W - 40 - tw + (1 - tk) * 660, ty = 900;
  M.panel(g, tx, ty, tw, 112, { r: 28, fill: "rgba(12,14,30,0.94)", line: M.hexA(C.lime, 0.8), lw: 3 });
  tick(g, tx + 50, ty + 56, 22);
  M.text(g, "Thanks!", tx + 88, ty + 36, { size: 32, align: "left", color: C.lime });
  M.text(g, "Tell us more →", tx + 88, ty + 78, { size: 28, align: "left" });
  key(g, "F8", tx + 352, ty + 74, { h: 48, size: 24 });
  M.text(g, "Report", tx + 390, ty + 78, { size: 30, align: "left", color: "#fff" });
  focus(g, t, 51.9, 53.6, tx + 320, ty + 46, 190, 58);
}

// ---------- closing recap ----------
const RECAP = [["Join", ["G1", "U18"]], ["Lobby", ["K2", "U17", "G7"]], ["Deploy", ["K3", "U2", "U3"]], ["Controls", ["G6", "U1"]], ["Tip", ["U4"]], ["Results", ["K5"]], ["Rate", ["U16", "G7"]]];
const RECAP_ROWS = [3, 4];
function recap(g, t) {
  if (t < S.recap) return; const a = clamp((t - S.recap) / 0.3, 0, 1);
  M.panel(g, 0, 0, W, H, { r: 0, fill: "rgba(8,10,24,0.93)", line: null, alpha: a });
  const k = K.land(t - S.recap - 0.05, K.Presets.Panel, 1.2);
  g.save(); g.globalAlpha *= k.a; g.translate(960, 480); g.scale(k.s, k.s); g.translate(-960, -480);
  M.panel(g, 360, 200, 1200, 560, { r: 36, fill: "rgba(18,20,38,0.96)", line: M.hexA(C.cat.FLOW, 0.6), lw: 3 }); g.restore();
  M.text(g, "A tester's first match", 960, 300, { size: 72, stroke: 10, alpha: k.a });
  M.text(g, "Every planned piece in this flow, in the order a tester meets it", 960, 372, { size: 28, color: "rgba(255,255,255,0.75)", font: M.BODY, weight: 700, alpha: k.a });
  const rowsY = [500, 640];
  for (let r = 0, start = 0; r < RECAP_ROWS.length; start += RECAP_ROWS[r], r++) {
    const groups = RECAP.slice(start, start + RECAP_ROWS[r]), last = groups.length - 1;
    const gw = groups.map(([, ids]) => ids.reduce((s, id) => s + measure(g, id, 28) + 34, 0) + 10 * (ids.length - 1));
    const arrow = 64, total = gw.reduce((a, b) => a + b, 0) + arrow * last; let x = 960 - total / 2;
    groups.forEach(([name, ids], gi) => {
      const idx = start + gi, ga = clamp((t - S.recap - 0.15 - idx * 0.07) / 0.2, 0, 1);
      let cx = x; for (const id of ids) { const cw = measure(g, id, 28) + 34; g.save(); g.globalAlpha *= ga; M.rrect(g, cx, rowsY[r] - 26, cw, 52, 14); g.fillStyle = C.cat.FLOW; g.fill(); M.text(g, id, cx + cw / 2, rowsY[r] + 1, { size: 28, color: C.ink }); g.restore(); cx += cw + 10; }
      M.text(g, name, x + gw[gi] / 2, rowsY[r] + 52, { size: 24, color: "rgba(255,255,255,0.7)", font: M.BODY, weight: 700, alpha: ga });
      if (gi < last) M.text(g, "→", x + gw[gi] + arrow / 2, rowsY[r], { size: 34, color: "rgba(255,255,255,0.5)", alpha: ga });
      x += gw[gi] + arrow;
    });
  }
}

// ---------- sound tags ----------
const TAGS = [
  [17.8, "vo_321go", HUD_TAG, 2.0], [VO + VO_ON[3], "music_loop (bed)", { x: HUD_TAG.x, y: HUD_TAG.y + 76 }, 1.25],
  [35.3, "hitmarker", HUD_TAG, 0.9], [36.58, "headshot", HUD_TAG, 0.9], [37.9, "kill_confirm", HUD_TAG, 0.9],
  [39.95, "death_splat", HUD_TAG, 1.0], [45.2, "win_jingle", { x: 1420, y: 30 }, 1.3],
];

M.scene("flow", DUR, (rt, g, o) => {
  const t = rt < CUT ? rt : rt + SHIFT;   // old-timeline time for the beat code (see CUT / SHIFT); rt = real video time
  if (t < 7.45) { g.save(); g.globalAlpha *= 1 - u01(t, 7.05, 7.45); drawLoading(g, t); g.restore(); }
  if (t >= 7.05 && t < S.hud) { g.save(); g.globalAlpha *= u01(t, 7.05, 7.45); drawLobby(g, t); g.restore(); }
  if (t < 7.45) watermark(g, t < 7.05 ? clamp((t - 2.65) / 0.3, 0, 1) : 1);
  else if (t < S.hud) watermark(g);
  if (t < 7.2) focus(g, t, 4.8, 6.8, W - 24 - measure(g, "PLAYTEST · v938", 22) - 36, 22, measure(g, "PLAYTEST · v938", 22) + 36, 40);
  if (t >= S.hud && t < S.res) drawHud(g, t, rt);
  if (t >= 43.1) { g.save(); g.globalAlpha *= u01(t, 43.1, 43.4); drawResults(g, t); g.restore(); }
  // deploy wipe: an ink splat from the SPAWN button covers the lobby, then dries off the match
  if (t >= S.wipe && t < 17.7) {
    const u = ease.outCubic(u01(t, S.wipe, 17.05)), d = t > 17.15 ? K.dry(t - 17.15, 2.5) : { s: 1, a: 1 };
    M.inkSplat(g, lerp(1640, 960, u), lerp(930, 540, u), 1900 * u * d.s, C.ally, { seed: 17, drops: 0, alpha: d.a });
  }
  recap(g, t);
  for (const [t0, name, p, dur] of TAGS) M.soundTag(g, rt, at(t0), name, { x: p.x, y: p.y, dur });
  for (const c of CAPS) if (o.captions) lab(g, rt, { ...c, a: at(c.a), b: at(c.b) });
  if (t >= S.hud && t < 43.25) { g.save(); g.translate(0, 150); M.mockBadge(g, "FLOW"); g.restore(); } else M.mockBadge(g, "FLOW");
  M.titleCard(g, rt, { cat: "FLOW", title: "A tester's first match", sub: "Join → teach → play → splat → results → feedback" });
}, {
  cues: [
    { t: 3.7, name: "ui_confirm", gain: 0.6 },
    { t: 7.6, name: "ui_panel_open", gain: 0.55, pan: 0.5 },
    { t: 10.9, name: "ui_notify", gain: 0.5, pan: -0.5 },
    { t: 14.6, name: "ui_hover", gain: 0.6, pan: 0.6 },
    { t: 16.5, name: "ui_click", gain: 0.8, pan: 0.5 },
    { t: 16.6, name: "squid_dive", gain: 0.7 },
    { t: 17.15, name: "respawn", gain: 0.55 },
    { t: VO, name: "vo_321go", gain: 0.95 },
    { t: VO + VO_ON[3], name: "go_horn", gain: 0.45 },
    { t: VO + VO_ON[3], name: "flow_music_bed", gain: 0.25 },
    { t: 18.0, name: "footstep_ink", gain: 0.5 },          // the YOUR INK swatch splats into the splash
    { t: 25.2, name: "ui_panel_open", gain: 0.55 },
    ...CTL_ROWS.map((_, i) => ({ t: 25.6 + i * 0.22, name: "ui_hover", gain: 0.35, pan: i % 2 ? 0.3 : -0.3 })),
    { t: 29.9, name: "ui_confirm", gain: 0.6 },
    ...[30.6, 30.72, 30.84, 30.96].map((s) => ({ t: s, name: "shot_ak", gain: 0.5 })),
    { t: 31.15, name: "dry_fire", gain: 0.7 },
    { t: 31.35, name: "ui_notify", gain: 0.5 },
    { t: 32.3, name: "squid_dive", gain: 0.6 },
    { t: 32.4, name: "recharge_loop", gain: 0.5 },
    { t: 33.6, name: "tank_full", gain: 0.6 },
    ...VOLLEYS.flatMap((v) => v.shots.map((s) => ({ t: s, name: "shot_ak", gain: 0.55 }))),
    { t: 35.3, name: "hitmarker", gain: 0.9 },
    { t: 36.58, name: "headshot", gain: 0.8 },
    { t: 37.9, name: "kill_confirm", gain: 0.9 },
    { t: 39.55, name: "shot_ak", gain: 0.4, pan: -0.7 }, { t: 39.7, name: "shot_ak", gain: 0.4, pan: -0.7 },
    { t: 39.62, name: "hurt", gain: 0.75, pan: -0.5 },
    { t: 39.95, name: "death_splat", gain: 0.9 },
    { t: 40.6, name: "countdown_beep", gain: 0.5 }, { t: 41.6, name: "countdown_beep", gain: 0.5 }, { t: 42.6, name: "countdown_beep", gain: 0.5 },
    { t: 43.5, name: "ui_panel_open", gain: 0.45 },
    { t: 44.8, name: "score_pop", gain: 0.6 },
    { t: 45.2, name: "win_jingle", gain: 0.8 },
    { t: 46.1, name: "coin", gain: 0.6 },
    { t: 49.0, name: "ui_panel_open", gain: 0.5 },
    { t: 50.2, name: "ui_hover", gain: 0.5 }, { t: 50.9, name: "ui_hover", gain: 0.5 },
    { t: 51.1, name: "ui_click", gain: 0.8 },
    { t: 51.6, name: "ui_notify", gain: 0.5, pan: 0.5 },
    { t: 53.9, name: "ui_confirm", gain: 0.4 },
  ].map((c) => ({ ...c, t: at(c.t) })),
});
