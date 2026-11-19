// teach.js — mock-up video "Teaching the game" (tester build plan, UI items F2, U1, U3, U4, U5, U6).
// Every frame is a pure function of t. HUD pieces are drawn in bg_hud.jpg pixel coordinates inside a camera
// (zoom about a pivot) so they stay glued to the still; annotations (tags, "when" chips, callouts) are drawn on screen.
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
const { u01, clamp, lerp } = M;
const io = M.ease.inOutSine;
const GREY = "#9096ab";
const CYAN = "#4fd2ff";

M.boot({ art: { hud: "../art/bg_hud.jpg", tp: "../art/bg_tp1.jpg" } });

// ---------------------------------------------------------------- timeline + captions
// Revised 2026-10-18 after the plan review: nothing here adds to the owner's HUD as drawn (no line under the clock, no
// swatch by the score, no new key-bar keys, no tank meter / pips / G text); tips sit beside the crosshair gauge.
const CAPS = [
  { a: 2.4, b: 9.3, id: "F2", cat: "UI", title: "Goal from the splash; CTF cards say Captures", rc: "Goal from the splash", line: "The deploy splash names mode + goal; in CTF the score cards count Captures" },
  { a: 9.7, b: 17.9, id: "U1", cat: "UI", title: "Controls card", line: "First deploy: one card that opens on the tab for your device" },
  { a: 18.1, b: 22.9, id: "U3", cat: "UI", title: "Your ink", line: "Named inside the deploy splash; no swatch stays on the HUD" },
  { a: 23.1, b: 34.9, id: "U4", cat: "UI", title: "Contextual tips", line: "A small card beside the crosshair, each tip once; top-centre stays free", side: "right" },
  // U5 shows only while the zoom has the score cards above it (in from 35.4, out by 41.5)
  { a: 35.4, b: 41.2, id: "U5", cat: "UI", title: "G slot greys out when ink is short", rc: "G slot ink state", line: "No text: the slot greys and drains; a soft sound on a refused throw", pos: "tl" },
  // U6 sits mid-right: over plain world both while the camera is on the key bar and once it is back on the whole HUD
  { a: 42.1, b: 47.6, id: "U6", cat: "UI", title: "Squid and Slide taught on the card and tips", rc: "Squid + Slide taught", line: "The key bar stays as you drew it", pos: "mr" },
];
const TIPS = [23.5, 25.8, 28.1, 30.4, 32.7];
const SHOTS = [36.4, 36.9, 37.4, 37.9];
const PRESS_G = 40.0;
const U6TIPS = [45.1, 46.4];
const RECAP = 48.0, END = 49.9;
// sound tags the viewer should see: top right only over the controls card's blurred backdrop (no HUD there); over the
// HUD they sit at y 190, under the enemy roster and clear of the score cards
const TAGY = 190;
const TAGS = [
  { t: 12.6, n: "ui_click", y: 70 }, { t: 15.0, n: "ui_click", y: 70 }, { t: 17.3, n: "ui_confirm", y: 70, dur: 0.25 },
  ...TIPS.map((t) => ({ t, n: "ui_notify" })), { t: PRESS_G, n: "ability_denied" },
  ...U6TIPS.map((t) => ({ t, n: "ui_notify" })),
];
const CUES = [
  { t: 5.0, name: "ui_panel_open", gain: 0.5 },
  { t: 8.0, name: "ui_hover", gain: 0.5, pan: -0.25 },
  { t: 8.15, name: "ui_hover", gain: 0.5, pan: 0.25 },
  { t: 9.9, name: "ui_panel_open", gain: 0.45 },
  { t: 12.6, name: "ui_click", gain: 0.9, pan: -0.1 },
  { t: 15.0, name: "ui_click", gain: 0.9, pan: 0.1 },
  { t: 17.3, name: "ui_confirm", gain: 0.9, pan: 0.2 },
  { t: 18.4, name: "ui_panel_open", gain: 0.45 },
  ...TIPS.map((t) => ({ t, name: "ui_notify", gain: 0.85 })),
  { t: 25.15, name: "squid_dive", gain: 0.35 },
  { t: 27.8, name: "ability_ready", gain: 0.4, pan: -0.15 },
  ...SHOTS.map((t, i) => ({ t, name: "shot_shotgun", gain: 0.3, pan: 0.05 * i })),
  { t: PRESS_G, name: "ability_denied", gain: 0.6 },
  { t: 44.95, name: "ui_panel_open", gain: 0.35 },
  ...U6TIPS.map((t) => ({ t, name: "ui_notify", gain: 0.7, pan: 0.2 })),
];

// ---------------------------------------------------------------- camera (zoom about a pivot, in bg_hud pixels)
function camAt(t) {
  if (t < 9.8) return { z: lerp(1, 1.8, io(u01(t, 2.4, 3.1))), px: 960, py: 0 };
  if (t >= 35.0 && t < 42.0) return { z: t < 41.2 ? lerp(1, 1.6, io(u01(t, 35.1, 35.7))) : lerp(1.6, 1, io(u01(t, 41.2, 41.8))), px: 960, py: 1080 };
  if (t >= 42.0 && t < 45.0) return { z: t < 44.3 ? lerp(1, 2, io(u01(t, 42.1, 42.7))) : lerp(2, 1, io(u01(t, 44.3, 44.9))), px: 1920, py: 1080 };
  return { z: 1, px: 960, py: 540 };
}
const toS = (cam, x, y) => [cam.px + (x - cam.px) * cam.z, cam.py + (y - cam.py) * cam.z];
function inCam(g, cam, fn) { g.save(); g.translate(cam.px, cam.py); g.scale(cam.z, cam.z); g.translate(-cam.px, -cam.py); fn(); g.restore(); }

// ---------------------------------------------------------------- small helpers
const fnt = (size, font = M.FONT, weight = "") => `${weight} ${size}px ${font}`;
function measure(g, s, size, font = M.FONT, weight = "") { g.save(); g.font = fnt(size, font, weight); const w = g.measureText(s).width; g.restore(); return w; }
// rich: one line of text in several colours, centred (or left) at (x, y)
function rich(g, parts, x, y, size, { align = "center", stroke = 0, alpha = 1 } = {}) {
  g.save(); g.globalAlpha *= alpha; g.font = fnt(size); g.textBaseline = "middle"; g.textAlign = "left";
  const ws = parts.map(([s]) => g.measureText(s).width); const tw = ws.reduce((a, b) => a + b, 0);
  let cx = align === "center" ? x - tw / 2 : x;
  parts.forEach(([s, col], i) => {
    if (stroke) { g.lineJoin = "round"; g.lineWidth = stroke; g.strokeStyle = "rgba(10,12,30,0.85)"; g.strokeText(s, cx, y); }
    g.fillStyle = col; g.fillText(s, cx, y); cx += ws[i];
  });
  g.restore(); return tw;
}
// kcap: the game's plain key hint (white cap, ink glyph), like M.keycap but with a width and a fixed glyph size
function capSize(g, label, h) { const fs = label.length > 1 ? Math.max(22, Math.round(h * 0.42)) : Math.round(h * 0.52); return { fs, w: Math.max(h, measure(g, label, fs) + 24) }; }
function kcap(g, label, x, y, { h = 52, pressed = 0, alpha = 1 } = {}) {
  const { fs, w } = capSize(g, label, h); const d = 6 * (1 - pressed);
  g.save(); g.globalAlpha *= alpha;
  M.rrect(g, x - w / 2, y - h / 2 + 6, w, h, h * 0.22); g.fillStyle = "rgba(0,0,0,0.45)"; g.fill();
  M.rrect(g, x - w / 2, y - h / 2 + (6 - d), w, h, h * 0.22); g.fillStyle = "#fff"; g.fill();
  M.text(g, label, x, y + (6 - d) + 1, { size: fs, color: C.ink });
  g.restore(); return w;
}
// TODAY (grey) / PLANNED (lime) status tag
function tag(g, kind, x, y, alpha = 1, align = "center") {
  if (alpha <= 0) return 0; const w = measure(g, kind, 24) + 32, h = 40;
  const x0 = align === "center" ? x - w / 2 : align === "right" ? x - w : x;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - h / 2, w, h, 10); g.fillStyle = kind === "TODAY" ? GREY : C.lime; g.fill();
  M.text(g, kind, x0 + w / 2, y + 1, { size: 24, color: C.ink }); g.restore(); return w;
}
// "when: ..." annotation chip (mock-up note, dashed so it never reads as game UI)
function whenChip(g, s, x, y, alpha = 1, align = "center") {
  if (alpha <= 0) return; const w = measure(g, s, 24, M.BODY, 800) + 36, h = 44; const x0 = align === "left" ? x : x - w / 2;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - h / 2, w, h, 12); g.fillStyle = "rgba(10,12,28,0.74)"; g.fill();
  g.setLineDash([7, 6]); g.lineWidth = 2; g.strokeStyle = "rgba(255,255,255,0.55)"; g.stroke(); g.setLineDash([]);
  M.text(g, s, x0 + w / 2, y + 1, { size: 24, font: M.BODY, weight: 800, color: "rgba(255,255,255,0.9)" }); g.restore();
}
function note(g, s, x, y, alpha = 1, { size = 28, align = "center", color = "#fff" } = {}) { if (alpha > 0) M.text(g, s, x, y, { size, align, color, alpha, stroke: 7 }); }
function leader(g, x1, y1, x2, y2, alpha = 1, color = "rgba(255,255,255,0.8)") {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.strokeStyle = color; g.lineWidth = 3; g.lineCap = "round";
  g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke(); M.dot(g, x2, y2, 5, color); g.restore();
}
function star(g, x, y, r, color) { g.beginPath(); for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, rr = i % 2 ? r * 0.45 : r; g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); } g.closePath(); g.fillStyle = color; g.fill(); }

// ---------------------------------------------------------------- F2 goal from the deploy splash; CTF cards say Captures
// The owner removed the always-on goal line under the clock (GameplayHUDNew D16), so nothing new stays up there:
// the deploy splash names mode + goal, and in CTF the two score cards' "Points" label reads "Captures".
const F2SPLASH = 5.0, FLIP = [8.0, 8.15];
// score cards in bg_hud pixels: label centre, its tilt, number centre, card body colours (top -> bottom), new number
const CARDS = [
  { lx: 734, ly: 209, rot: 0.12, nx: 737, ny: 257, n: "2", cols: ["#d2f86a", "#bcfa2c", "#b0fb10", "#93e206", "#80cf12"] },
  { lx: 1163, ly: 209, rot: -0.085, nx: 1163, ny: 257, n: "1", cols: ["#fb8eec", "#fc6ce8", "#fb4ee5", "#f736dd", "#f52ddc"] },
];
function f2Hud(g, t) {
  if (t < 3.0 || t > 9.8) return;
  const aToday = u01(t, 3.05, 3.35) * (1 - u01(t, 4.75, 4.95));
  if (aToday > 0) { // TODAY: nothing under the clock
    g.save(); g.globalAlpha = aToday; M.rrect(g, 856, 102, 208, 32, 10); g.setLineDash([5, 4]); g.lineWidth = 1.7; g.strokeStyle = "rgba(255,255,255,0.9)"; g.stroke(); g.restore();
  }
  CARDS.forEach((c, i) => cardLabel(g, t, c, FLIP[i]));
}
// re-letter one score card: paint the card body over "Points" + the number, then stamp "Captures" + the capture count
function cardLabel(g, t, c, t0) {
  const a = u01(t, t0, t0 + 0.08); if (a <= 0) return;
  g.save(); g.globalAlpha = a;
  const lg = g.createLinearGradient(0, c.ly - 26, 0, c.ny + 26); c.cols.forEach((col, k) => lg.addColorStop(k / (c.cols.length - 1), col));
  g.filter = "blur(2.5px)"; g.fillStyle = lg;
  g.save(); g.translate(c.lx, c.ly); g.rotate(c.rot); M.rrect(g, -58, -23, 116, 46, 18); g.restore(); g.fill();
  g.save(); g.translate(c.nx, c.ny); g.rotate(c.rot * 0.5); M.rrect(g, -36, -24, 72, 48, 18); g.restore(); g.fill();
  g.filter = "none"; g.restore();
  const L = K.land(t - t0, K.Presets.Dot, 1.4); if (L.a <= 0) return;
  const kP = measure(g, "Points", 100) / 100, kC = measure(g, "Captures", 100) / 100, kN = measure(g, "75", 100) / 100;
  const sizeP = 92 / kP, sizeC = Math.min(sizeP, 116 / kC), sizeN = 44 / kN;
  const draw = (s, x, y, size, rot) => { g.save(); g.globalAlpha = L.a; g.translate(x, y); g.rotate(rot); g.scale(L.s, L.s);
    g.font = fnt(size); g.textAlign = "center"; g.textBaseline = "middle"; g.lineJoin = "round";
    g.lineWidth = 7; g.strokeStyle = "#0c0912"; g.strokeText(s, 0, 1.5); g.fillStyle = "#fff"; g.fillText(s, 0, 0); g.restore(); };
  draw("Captures", c.lx, c.ly + 1, sizeC, c.rot); draw(c.n, c.nx, c.ny, sizeN, c.rot * 0.5);
  const pu = (t - t0) / 0.5; if (pu > 0 && pu < 1) M.ring(g, (c.lx + c.nx) / 2, (c.ly + c.ny) / 2, 52 + 34 * M.ease.outCubic(pu), { lw: 3, color: "#fff", alpha: 1 - pu });
}
function f2Screen(g, t) {
  if (t < 3.0 || t > 9.4) return;
  const out = 1 - u01(t, 9.05, 9.3);
  const aT = u01(t, 3.15, 3.4) * (1 - u01(t, 4.7, 4.9));
  leader(g, 960, 300, 960, 250, aT);
  tag(g, "TODAY", 960, 326, aT);
  note(g, "No mode name, no goal", 960, 382, aT, { size: 30 });
  // deploy: a quick dark dip, then the 2.5 s splash (mode + goal, and your ink)
  const dip = M.pulse(t, 4.78, 0.36); if (dip > 0) { g.fillStyle = `rgba(6,8,20,${0.7 * dip})`; g.fillRect(0, 0, W, H); }
  splash(g, t, F2SPLASH, 600);
  const aP = u01(t, 5.0, 5.25) * out;
  tag(g, "PLANNED", 960, 326, aP);
  note(g, "On deploy: mode + goal", 960, 382, aP * (1 - u01(t, 7.5, 7.7)), { size: 30 });
  // after the splash: the clock area stays as drawn; in CTF the score cards count captures
  const aC = u01(t, 7.85, 8.1) * out;
  note(g, "Clock area stays as drawn", 960, 382, aC, { size: 30 });
  note(g, "CTF: the score cards count Captures", 960, 640, u01(t, 8.05, 8.3) * out, { size: 32 });
  leader(g, 760, 612, 600, 548, u01(t, 8.1, 8.35) * out); leader(g, 1160, 612, 1300, 548, u01(t, 8.2, 8.45) * out);
}
// the deploy splash: mode + goal on top, your ink in a band underneath; holds 2.5 s, then dries away in place
function splash(g, t, t0, cy, { inkHi = 0 } = {}) {
  const t1 = t0 + 2.5, t2 = t1 + 0.42; if (t < t0 || t > t2) return;
  const L = K.land(t - t0, K.Presets.Stamp, 2), D = t > t1 ? K.dry(t - t1, 2.5) : { s: 1, a: 1 };
  const s = L.s * D.s, a = L.a * D.a; if (a <= 0) return;
  g.fillStyle = `rgba(6,8,20,${0.38 * a})`; g.fillRect(0, 0, W, H);
  g.save(); g.globalAlpha = a; g.translate(960, cy); g.scale(s, s);
  M.panel(g, -520, -150, 1040, 300, { r: 28, fill: "rgba(12,14,30,0.93)", line: M.hexA(C.lime, 0.75), lw: 3 });
  M.inkSplat(g, -405, -62, 62, C.lime, { seed: 12, drops: 0, grow: K.land(t - t0 - 0.06, K.Presets.Splat, 2).s });
  // flag glyph
  g.save(); g.translate(0, -58); g.fillStyle = C.ink; M.rrect(g, -428, -38, 7, 76, 3); g.fill();
  g.beginPath(); g.moveTo(-421, -38); g.quadraticCurveTo(-395, -44, -372, -28); g.quadraticCurveTo(-395, -16, -421, -10); g.closePath(); g.fill(); g.restore();
  M.text(g, "CAPTURE THE FLAG", -300, -86, { size: 62, align: "left" });
  rich(g, [["Steal their flag, bring it home", "#fff"], [" · First to 3", C.lime]], -298, -26, 32, { align: "left" });
  g.fillStyle = "rgba(255,255,255,0.12)"; g.fillRect(-480, 22, 960, 2);
  // your ink (U3): a swatch + the colour's name, inside the splash
  if (inkHi > 0) { M.rrect(g, -500, 32, 1000, 100, 18); g.fillStyle = M.hexA(C.lime, 0.12 * inkHi); g.fill(); g.lineWidth = 3; g.strokeStyle = M.hexA(C.lime, 0.9 * inkHi); g.stroke(); }
  M.inkSplat(g, -405, 82, 38, C.lime, { seed: 23, drops: 0, grow: K.land(t - t0 - 0.12, K.Presets.Splat, 2).s });
  rich(g, [["YOUR INK: ", "#fff"], ["LIME", C.lime]], -300, 66, 42, { align: "left" });
  M.text(g, "Your team paints in this colour", -298, 106, { size: 22, align: "left", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.75)" });
  const rem = 1 - u01(t, t0, t1); // the 2.5 s timer
  M.rrect(g, -480, 136, Math.max(8, 960 * rem), 6, 3); g.fillStyle = M.hexA(C.lime, 0.85); g.fill();
  g.restore();
}

// ---------------------------------------------------------------- U1 controls card
const CARD = { x: 360, y: 150, w: 1200, h: 710 };
const TABX = [530, 790, 1050], TABY = 296, CLICK = [12.6, 15.0];
const GO = { x: 1360, y: 798, w: 300, h: 76 };
// six rows per tab, same cells on every tab: Squid bottom-left, then Slide · Grenade · Special on the right (U6 points
// here). PC folds Shoot + Zoom onto the mouse; Jump (Space / A / the Roblox jump button) is left off every tab.
const ROWS = [
  { sub: "Keyboard and mouse", rows: [
    { ic: "wasd", l: "Move" }, { ic: "mouseLR", l: "Shoot · Zoom", s: "Left · right mouse button" }, { ic: ["key", "SHIFT"], l: "Squid: swim & refill", s: "Hold it in your ink" },
    { ic: ["key", "C"], l: "Slide" }, { ic: ["key", "G"], l: "Grenade" }, { ic: ["key", "X"], l: "Special" }] },
  { sub: "Controller", rows: [
    { ic: ["trig", "RT"], l: "Shoot" }, { ic: ["stick", "L3"], l: "Zoom", s: "Click the left stick" }, { ic: ["trig", "LT"], l: "Squid: swim & refill", s: "Hold it in your ink" },
    { ic: ["bump", "LB"], l: "Slide" }, { ic: ["bump", "RB"], l: "Grenade" }, { ic: ["face", "Y"], l: "Special" }] },
  { sub: "Left thumb moves · right thumb acts", rows: [
    { ic: "tstick", l: "Move", s: "Left thumb, drag" }, { ic: "tfire", l: "Shoot", s: "FIRE button" }, { ic: "tsquid", l: "Squid: swim & refill", s: "SQUID button" },
    { ic: "tslide", l: "Slide", s: "SLIDE button" }, { ic: "tbomb", l: "Grenade", s: "BOMB button" }, { ic: "tspecial", l: "Special", s: "SPECIAL button" }] },
];
const activeTab = (t) => (t < CLICK[0] ? 0 : t < CLICK[1] ? 1 : 2);
function tabAlpha(i, t) { const on = [9.9, CLICK[0], CLICK[1]][i], off = [CLICK[0], CLICK[1], 99][i]; return (i === 0 ? 1 : u01(t, on, on + 0.22)) * (1 - u01(t, off, off + 0.1)); }

function icon(g, ic, x, y) {
  const white = "#fff";
  if (ic === "wasd") { kcap(g, "W", x, y - 27, { h: 44 }); kcap(g, "A", x - 48, y + 23, { h: 44 }); kcap(g, "S", x, y + 23, { h: 44 }); kcap(g, "D", x + 48, y + 23, { h: 44 }); return; }
  if (ic === "mouseL" || ic === "mouseR" || ic === "mouseLR") {
    g.save(); M.rrect(g, x - 30, y - 44, 60, 88, 28); g.fillStyle = white; g.fill(); g.clip();
    g.fillStyle = C.lime; if (ic !== "mouseR") g.fillRect(x - 30, y - 44, 30, 40); if (ic !== "mouseL") g.fillRect(x, y - 44, 30, 40);
    g.strokeStyle = C.ink; g.lineWidth = 3; g.beginPath(); g.moveTo(x, y - 44); g.lineTo(x, y - 4); g.moveTo(x - 30, y - 4); g.lineTo(x + 30, y - 4); g.stroke();
    M.rrect(g, x - 4, y - 32, 8, 16, 4); g.fillStyle = C.ink; g.fill(); g.restore(); return;
  }
  if (Array.isArray(ic)) {
    const [kind, s] = ic;
    if (kind === "key") { kcap(g, s, x, y, { h: 54 }); return; }
    g.save(); g.fillStyle = white;
    if (kind === "trig") { g.beginPath(); g.moveTo(x - 34, y + 26); g.lineTo(x - 34, y - 6); g.quadraticCurveTo(x - 34, y - 30, x, y - 30); g.quadraticCurveTo(x + 34, y - 30, x + 34, y - 6); g.lineTo(x + 34, y + 26); g.closePath(); g.fill(); M.text(g, s, x, y + 2, { size: 28, color: C.ink }); }
    if (kind === "bump") { M.rrect(g, x - 46, y - 22, 92, 44, 16); g.fill(); M.text(g, s, x, y + 1, { size: 26, color: C.ink }); }
    if (kind === "face") { M.dot(g, x, y, 32, white); M.text(g, s, x, y + 2, { size: 32, color: C.ink }); }
    if (kind === "stick") { M.ring(g, x, y, 38, { lw: 4, color: "rgba(255,255,255,0.8)" }); M.dot(g, x, y, 28, white); M.text(g, s, x, y + 1, { size: 24, color: C.ink }); }
    g.restore(); return;
  }
  // touch buttons: round, translucent, white ring + glyph (thumb buttons)
  g.save(); M.dot(g, x, y, 42, "rgba(255,255,255,0.16)"); M.ring(g, x, y, 42, { lw: 3.5, color: white });
  g.strokeStyle = white; g.fillStyle = white; g.lineWidth = 4; g.lineCap = "round"; g.lineJoin = "round";
  if (ic === "tstick") { M.ring(g, x, y, 26, { lw: 2.5, color: "rgba(255,255,255,0.5)" }); M.dot(g, x + 9, y - 7, 17, white); }
  if (ic === "tfire") { M.ring(g, x, y, 14, { lw: 4, color: white }); for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2; g.beginPath(); g.moveTo(x + Math.cos(a) * 19, y + Math.sin(a) * 19); g.lineTo(x + Math.cos(a) * 27, y + Math.sin(a) * 27); g.stroke(); } }
  if (ic === "tsquid") { g.beginPath(); g.moveTo(x, y - 26); g.quadraticCurveTo(x + 20, y - 4, x + 15, y + 12); g.lineTo(x + 8, y + 24); g.lineTo(x, y + 14); g.lineTo(x - 8, y + 24); g.lineTo(x - 15, y + 12); g.quadraticCurveTo(x - 20, y - 4, x, y - 26); g.fill(); M.dot(g, x - 6, y + 2, 3.5, C.ink); M.dot(g, x + 6, y + 2, 3.5, C.ink); }
  if (ic === "tslide") { // a low dash along the ground, speed lines behind it
    g.lineWidth = 3.5; g.beginPath(); g.moveTo(x - 24, y + 17); g.lineTo(x + 24, y + 17); g.stroke();
    g.lineWidth = 6; g.beginPath(); g.moveTo(x - 16, y + 5); g.lineTo(x + 16, y + 5); g.moveTo(x + 5, y - 6); g.lineTo(x + 17, y + 5); g.lineTo(x + 5, y + 16); g.stroke();
    g.lineWidth = 3.5; g.globalAlpha *= 0.6; g.beginPath(); g.moveTo(x - 22, y - 8); g.lineTo(x - 4, y - 8); g.moveTo(x - 15, y - 19); g.lineTo(x + 2, y - 19); g.stroke();
  }
  if (ic === "tjump") { g.lineWidth = 6; g.beginPath(); g.moveTo(x - 15, y + 8); g.lineTo(x, y - 8); g.lineTo(x + 15, y + 8); g.stroke(); g.beginPath(); g.moveTo(x - 15, y + 20); g.lineTo(x, y + 4); g.lineTo(x + 15, y + 20); g.globalAlpha = 0.5; g.stroke(); }
  if (ic === "tbomb") { M.dot(g, x, y + 5, 15, white); M.rrect(g, x - 6, y - 17, 12, 9, 2); g.fill(); g.beginPath(); g.arc(x + 9, y - 15, 6, Math.PI, Math.PI * 1.9); g.lineWidth = 3; g.stroke(); }
  if (ic === "tspecial") star(g, x, y + 1, 21, white);
  g.restore();
}
function tabRows(g, t, i) {
  const a = tabAlpha(i, t); if (a <= 0) return;
  const set = ROWS[i], slide = (1 - M.ease.outCubic(u01(t, [9.9, CLICK[0], CLICK[1]][i], [9.9, CLICK[0], CLICK[1]][i] + 0.3))) * 26;
  g.save(); g.globalAlpha *= a; g.translate(slide, 0);
  M.text(g, set.sub, 410, 372, { size: 24, align: "left", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.7)" });
  set.rows.forEach((r, k) => {
    const col = k < 3 ? 0 : 1, row = k % 3; const x0 = col ? 985 : 410, y = 452 + row * 112;
    icon(g, r.ic, x0 + 78, y);
    const room = col ? 1530 - (x0 + 176) : 400, size = Math.min(36, Math.floor(36 * room / measure(g, r.l, 36))); // long rows shrink to fit
    if (r.s) { M.text(g, r.l, x0 + 176, y - 15, { size, align: "left" }); M.text(g, r.s, x0 + 177, y + 22, { size: 23, align: "left", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.66)" }); }
    else M.text(g, r.l, x0 + 176, y + 2, { size, align: "left" });
  });
  g.restore();
}
function cursorAt(t) {
  const keys = [[10.3, 1420, 640], [11.85, 1420, 640], [12.45, 800, 306], [14.25, 800, 306], [14.85, 1060, 306], [16.6, 1060, 306], [17.2, 1372, 808]];
  if (t <= keys[0][0]) return keys[0].slice(1);
  for (let i = 0; i < keys.length - 1; i++) { const [ta, xa, ya] = keys[i], [tb, xb, yb] = keys[i + 1]; if (t <= tb) { const u = io(u01(t, ta, tb)); return [lerp(xa, xb, u), lerp(ya, yb, u)]; } }
  return keys[keys.length - 1].slice(1);
}
function cursor(g, x, y, alpha) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.scale(1.25, 1.25);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 34); g.lineTo(9, 26); g.lineTo(15, 40); g.lineTo(21, 37); g.lineTo(15, 24); g.lineTo(27, 24); g.closePath();
  g.fillStyle = "#fff"; g.fill(); g.lineWidth = 2.5; g.strokeStyle = C.ink; g.lineJoin = "round"; g.stroke(); g.restore();
}
function u1Card(g, t) {
  if (t < 9.85 || t > 17.9) return;
  const L = K.land(t - 9.9, K.Presets.Panel, 2), out = u01(t, 17.45, 17.8), s = L.s * lerp(1, 0.92, out), a = L.a * (1 - out);
  if (a <= 0) return;
  const cx = CARD.x + CARD.w / 2, cy = CARD.y + CARD.h / 2;
  g.save(); g.globalAlpha = a; g.translate(cx, cy); g.scale(s, s); g.translate(-cx, -cy);
  M.panel(g, CARD.x, CARD.y, CARD.w, CARD.h, { r: 30, fill: "rgba(14,16,34,0.95)", line: "rgba(255,255,255,0.18)", lw: 3 });
  M.text(g, "CONTROLS", 410, 208, { size: 58, align: "left" });
  // device-aware: the card opens on the tab for the device it detects
  M.text(g, "Opened for your device: PC", 1510, 210, { size: 24, align: "right", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.72)" });
  const act = activeTab(t), [mx, my] = cursorAt(t);
  TABX.forEach((x, i) => {
    const on = i === act; const hov = !on && Math.abs(mx - x) < 120 && Math.abs(my - TABY) < 31 && t < 17.3;
    M.rrect(g, x - 120, TABY - 31, 240, 62, 16); g.fillStyle = on ? C.lime : hov ? "rgba(255,255,255,0.16)" : "rgba(255,255,255,0.07)"; g.fill();
    if (!on) { g.lineWidth = 2; g.strokeStyle = "rgba(255,255,255,0.22)"; g.stroke(); }
    M.text(g, ["PC", "GAMEPAD", "TOUCH"][i], x, TABY + 2, { size: 28, color: on ? C.ink : "#fff" });
  });
  g.fillStyle = "rgba(255,255,255,0.1)"; g.fillRect(410, 340, 1100, 2); g.fillRect(410, 728, 1100, 2);
  for (let i = 0; i < 3; i++) tabRows(g, t, i);
  M.text(g, "Shown on your first deploy", 410, 798, { size: 24, align: "left", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.62)" });
  const ps = K.press(t - 17.3, 1);
  g.save(); g.translate(GO.x, GO.y); g.scale(ps, ps);
  M.rrect(g, -GO.w / 2, -GO.h / 2 + 6, GO.w, GO.h, 20); g.fillStyle = M.shade(C.lime, -0.45); g.fill();
  M.rrect(g, -GO.w / 2, -GO.h / 2, GO.w, GO.h, 20); g.fillStyle = C.lime; g.fill();
  M.text(g, "LET'S GO", 0, 2, { size: 40, color: C.ink }); g.restore();
  g.restore();
  // cursor + click rings
  for (const [tc, x, y] of [[CLICK[0], TABX[1], TABY], [CLICK[1], TABX[2], TABY], [17.3, GO.x, GO.y]]) { const u = (t - tc) / 0.35; if (u > 0 && u < 1) M.ring(g, x, y, 12 + 50 * M.ease.outCubic(u), { lw: 4, color: "#fff", alpha: (1 - u) * a }); }
  cursor(g, mx, my, u01(t, 10.3, 10.5) * (1 - u01(t, 17.4, 17.6)));
}

// ---------------------------------------------------------------- U3 your ink (inside the deploy splash)
const U3SPLASH = 18.4, U3CY = 590;
function u3(g, t) {
  if (t < 18.1 || t > 23.15) return;
  const out = 1 - u01(t, 22.85, 23.1);
  const dip = M.pulse(t, 18.16, 0.34); if (dip > 0) { g.fillStyle = `rgba(6,8,20,${0.6 * dip})`; g.fillRect(0, 0, W, H); }
  const hi = u01(t, 18.95, 19.2) * (1 - u01(t, 20.7, 20.9));
  splash(g, t, U3SPLASH, U3CY, { inkHi: hi });
  const pu = (t - 19.0) / 0.55; if (pu > 0 && pu < 1) M.ring(g, 960 - 405, U3CY + 82, 40 + 34 * M.ease.outCubic(pu), { lw: 4, color: C.lime, alpha: 1 - pu });
  const aS = u01(t, 18.7, 18.95) * (1 - u01(t, 20.75, 20.95));
  tag(g, "PLANNED", 960, 358, aS);
  note(g, "Your ink is named inside the deploy splash", 960, 408, aS, { size: 30 });
  // once the splash dries, the HUD is exactly as drawn: no swatch by the score
  const aH = u01(t, 21.0, 21.25) * out;
  note(g, "Then it goes: no swatch stays by the score", 960, 400, aH, { size: 30 });
  whenChip(g, "the HUD stays as drawn", 960, 456, u01(t, 21.15, 21.4) * out);
}

// ---------------------------------------------------------------- U4 contextual tips (a small card beside the crosshair gauge)
// Top-centre is the owner's countdown / call-out slot, so every tip lands to the right of the crosshair ink gauge.
const TIPX = 1012, TIPY = 540, TIPCHIP = 634;
function tipItems(g, parts, size, capH) {
  return parts.map((p) => {
    if (typeof p === "string") return { s: p, c: "#fff", w: measure(g, p, size) };
    if (p.s) return { s: p.s, c: p.c, w: measure(g, p.s, size) };
    if (p.icon) return { icon: p.icon, w: 40 };
    return { k: p.k, w: capSize(g, p.k, capH).w + 12 };
  });
}
function tip(g, t, t0, lines, { hold = 1.9, press = null, first = false } = {}) {
  const dt = t - t0; if (dt < 0 || dt > hold + 0.7) return;
  const L = K.land(dt, K.Presets.Panel, 1.6), D = dt > hold ? K.dry(dt - hold, 1.6) : { s: 1, a: 1 };
  if (D.a <= 0) return;
  const S1 = 24, S2 = 20, CAP = 36;
  const l1 = tipItems(g, lines[0], S1, CAP), l2 = lines[1] ? measure(g, lines[1], S2) : 0;
  const w1 = l1.reduce((a, b) => a + b.w, 0), pw = Math.max(w1, l2) + 36, ph = lines[1] ? 84 : 58;
  g.save(); g.globalAlpha = L.a * D.a; g.translate(TIPX, TIPY); g.scale(L.s * D.s, L.s * D.s);
  M.panel(g, 0, -ph / 2, pw, ph, { r: 16, fill: "rgba(12,14,30,0.9)", line: "rgba(255,255,255,0.2)", lw: 2 });
  const y1 = lines[1] ? -14 : 0; let x = 18;
  for (const it of l1) {
    if (it.k) kcap(g, it.k, x + it.w / 2, y1 - 3, { h: CAP, pressed: press !== null ? clamp((t - press) / 0.06, 0, 1) * (1 - u01(t, press + 0.35, press + 0.45)) : 0 });
    else if (it.icon === "warn") { M.dot(g, x + 15, y1, 15, C.ally); M.text(g, "!", x + 15, y1 + 1, { size: 23, color: C.ink }); }
    else M.text(g, it.s, x, y1 + 1, { size: S1, align: "left", color: it.c });
    x += it.w;
  }
  if (lines[1]) M.text(g, lines[1], 18, 23, { size: S2, align: "left", color: "rgba(255,255,255,0.78)" });
  if (first) tag(g, "FIRST TIME ONLY", 0, -ph / 2 - 26, 1, "left");
  g.restore();
}
const TIPDEF = [
  { lines: [["Hold ", { k: "SHIFT" }, " in your ink"], "to refill your tank"], when: "when: your ink tank runs low", press: 25.15, first: true },
  { lines: [[{ icon: "warn" }, " Enemy ink slows you"], "and hurts: jump out or swim back"], when: "when: you step in enemy ink" },
  { lines: [[{ k: "X" }, " ", { s: "Tidal Slam", c: CYAN }, " is ready"], "Jump and slam the ground"], when: "when: your special is ready the first time" },
  { lines: [[{ k: "C" }, " to slide"]], when: "when: you have been running for 30 s" },
  { lines: [[{ k: "M" }, " Super Jump"], "to a teammate"], when: "when: you respawn" },
];
function gaugeLevel(t) { // tip 1 trigger: the crosshair ink gauge runs low, then SHIFT refills it
  return t < 25.15 ? lerp(0.62, 0.17, io(u01(t, 23.0, 23.45))) : lerp(0.17, 1, io(u01(t, 25.2, 25.75)));
}
function inkArc(g, level, alpha, lowAt = 0.3) {
  if (alpha <= 0) return; const low = level < lowAt;
  M.ring(g, 960, 540, 40, { lw: 7, color: "rgba(10,12,30,0.45)", alpha });
  M.ring(g, 960, 540, 40, { lw: 7, color: low ? "#ff7a3a" : C.lime, alpha, from: 0, to: Math.PI * 2 * clamp(level, 0.001, 1) });
}
function u4Hud(g, t) {
  if (t < 22.9 || t > 35.2) return;
  inkArc(g, gaugeLevel(t), u01(t, 22.95, 23.15) * (1 - u01(t, 25.9, 26.2)));
  // tip 3 trigger: the X slot lights up
  const ax = u01(t, 27.8, 28.0) * (1 - u01(t, 30.2, 30.5));
  if (ax > 0) {
    const p = 0.5 + 0.5 * Math.sin((t - 27.8) * 7);
    g.save(); g.globalAlpha = ax; g.shadowColor = C.lime; g.shadowBlur = 18 + 10 * p; M.rrect(g, 778, 910, 112, 112, 10); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke(); g.restore();
    const R = M.rand(77); for (let i = 0; i < 5; i++) { const ph = R() * 6.28, sx = 790 + R() * 90, sy = 905 + R() * 40; const tw = Math.max(0, Math.sin((t - 27.8) * 5 + ph)); g.save(); g.globalAlpha = ax * tw; star(g, sx, sy, 7, "#fff"); g.restore(); }
  }
  // tip 5 trigger: the map's M key lights up
  const am = u01(t, 32.3, 32.5) * (1 - u01(t, 34.7, 34.95));
  if (am > 0) {
    const p = 0.5 + 0.5 * Math.sin((t - 32.3) * 7), e = ((t - 32.3) % 0.9) / 0.9;
    g.save(); g.globalAlpha = am; g.shadowColor = C.lime; g.shadowBlur = 16 + 12 * p; M.rrect(g, 55, 637, 56, 56, 12); g.lineWidth = 5; g.strokeStyle = "#fff"; g.stroke(); g.restore();
    g.save(); g.globalAlpha = am * (1 - e); M.rrect(g, 55 - 14 * e, 637 - 14 * e, 56 + 28 * e, 56 + 28 * e, 12 + 6 * e); g.lineWidth = 3; g.strokeStyle = "#fff"; g.stroke(); g.restore();
  }
}
function edgeBorder(g, color, a, w = 130) { // a plain warning border on the screen edges (no full-screen wash)
  if (a <= 0) return; g.save();
  const lg = (x0, y0, x1, y1) => { const q = g.createLinearGradient(x0, y0, x1, y1); q.addColorStop(0, M.hexA(color, a)); q.addColorStop(1, M.hexA(color, 0)); return q; };
  g.fillStyle = lg(0, 0, 0, w); g.fillRect(0, 0, W, w); g.fillStyle = lg(0, H, 0, H - w); g.fillRect(0, H - w, W, w);
  g.fillStyle = lg(0, 0, w, 0); g.fillRect(0, 0, w, H); g.fillStyle = lg(W, 0, W - w, 0); g.fillRect(W - w, 0, w, H);
  g.restore();
}
function speedLines(g, t, a) {
  if (a <= 0) return; const R = M.rand(31); g.save(); g.lineCap = "round";
  for (let i = 0; i < 18; i++) {
    const ang = R() * Math.PI * 2, ph = R(), sp = 0.7 + R() * 0.6; const u = ((t * sp + ph) % 1);
    const r0 = 520 + u * 520, r1 = r0 + 90 + 60 * R();
    g.globalAlpha = a * 0.32 * Math.sin(Math.PI * u); g.strokeStyle = "#fff"; g.lineWidth = 3 + 2 * R();
    g.beginPath(); g.moveTo(960 + Math.cos(ang) * r0, 540 + Math.sin(ang) * r0 * 0.62); g.lineTo(960 + Math.cos(ang) * r1, 540 + Math.sin(ang) * r1 * 0.62); g.stroke();
  }
  g.restore();
}
function u4Screen(g, t) {
  if (t < 22.9 || t > 35.2) return;
  // tip 2 trigger: orange warning border while standing in enemy ink
  const ae = u01(t, 25.45, 25.75) * (1 - u01(t, 27.9, 28.3)); edgeBorder(g, C.ally, ae * (0.72 + 0.16 * Math.sin((t - 25.45) * 9)));
  speedLines(g, t, u01(t, 30.0, 30.3) * (1 - u01(t, 32.4, 32.7)));
  TIPDEF.forEach((d, i) => {
    const t0 = TIPS[i]; tip(g, t, t0, d.lines, { press: d.press ?? null, first: d.first });
    whenChip(g, d.when, TIPX, TIPCHIP, u01(t, t0 - 0.35, t0 - 0.15) * (1 - u01(t, t0 + 1.95, t0 + 2.2)), "left");
  });
  // once per session: five dots fill as each tip is used up
  const a = u01(t, 23.2, 23.5) * (1 - u01(t, 34.7, 35.0));
  if (a > 0) {
    M.text(g, "once per session", 1530, 300, { size: 24, align: "right", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.85)", alpha: a, stroke: 6 });
    for (let i = 0; i < 5; i++) { const on = t >= TIPS[i]; const x = 1560 + i * 26; M.dot(g, x, 301, 9, on ? "#fff" : "rgba(255,255,255,0)", a); M.ring(g, x, 301, 9, { lw: 2.5, color: "#fff", alpha: a }); }
  }
}

// ---------------------------------------------------------------- U5 the G slot greys out when ink is short
// No tank meter, no round pips, no text: under 50 ink the G slot greys and its liquid drains with the tank; a G press
// then plays the soft ability_denied sound and shakes the slot.
const TANK0 = 72, PER = 12, NEED = 50, GSLOT = { x: 906, y: 912, w: 108, h: 108 };
function tankAt(t) { let v = TANK0; for (const s of SHOTS) v -= PER * clamp((t - s) / 0.12, 0, 1); return v; }
const T_SHORT = (() => { let v = TANK0; for (const s of SHOTS) { if (v - PER < NEED) return s + 0.12 * (v - NEED) / PER; v -= PER; } return 99; })();
function u5Hud(g, t) {
  if (t < 35.1 || t > 42.1) return;
  const out = 1 - u01(t, 41.75, 42.0), tank = tankAt(t);
  inkArc(g, tank / 100, u01(t, 35.2, 35.5) * out, 0);
  // shotgun pellets (world ink, orange) from the gun to the crosshair
  for (const s of SHOTS) for (let k = 0; k < 3; k++) {
    const u = (t - s) / 0.13; if (u <= 0 || u > 1.05) continue;
    const dx = (k - 1) * 26, dy = (k === 1 ? -8 : 6);
    M.shot(g, 944, 688, 960 + dx * 1.6, 470 + dy, u, C.ally, { width: 4, len: 0.3 });
  }
  // G slot: grey + a draining liquid while the tank is under 50 (no text)
  const gA = u01(t, T_SHORT, T_SHORT + 0.18) * out;
  if (gA > 0) {
    const { x, y, w, h } = GSLOT;
    const pu = (t - PRESS_G) / 0.5, sh = pu > 0 && pu < 1 ? Math.sin(pu * 42) * 5 * (1 - pu) : 0;
    g.save(); g.globalAlpha = gA;
    M.rrect(g, x - 6, y - 2, w + 12, h + 4, 10); g.fillStyle = "#18213f"; g.fill(); // the bar behind the slot, so the shake shows no seam
    g.translate(sh, 0);
    g.save(); M.rrect(g, x, y, w, h, 9); g.clip(); g.filter = "grayscale(1) brightness(0.6)";
    g.drawImage(M.img("hud"), x, y, w, h, x, y, w, h); g.filter = "none";
    g.fillStyle = "rgba(20,22,32,0.45)"; g.fillRect(x, y, w, h);
    // the liquid: how much of the 50 ink you have, with a gently moving surface
    const lv = clamp(tank / NEED, 0, 1), top = y + h - (h - 6) * lv;
    g.beginPath(); g.moveTo(x, y + h);
    for (let k = 0; k <= 24; k++) { const px = x + (w * k) / 24; g.lineTo(px, top + Math.sin(k * 0.8 + t * 7) * 2.2); }
    g.lineTo(x + w, y + h); g.closePath();
    const lg = g.createLinearGradient(0, top, 0, y + h); lg.addColorStop(0, M.hexA(C.lime, 0.62)); lg.addColorStop(1, M.hexA(M.shade(C.lime, -0.45), 0.7));
    g.globalCompositeOperation = "screen"; g.fillStyle = lg; g.fill(); g.globalCompositeOperation = "source-over";
    g.beginPath(); for (let k = 0; k <= 24; k++) { const px = x + (w * k) / 24, py = top + Math.sin(k * 0.8 + t * 7) * 2.2; k ? g.lineTo(px, py) : g.moveTo(px, py); }
    g.lineWidth = 2.2; g.strokeStyle = M.hexA(C.lime, 0.95); g.stroke();
    g.restore();
    g.restore();
  }
}
function u5Screen(g, t, cam) {
  if (t < 35.1 || t > 42.1) return;
  const out = 1 - u01(t, 41.0, 41.3);
  // the ink the gauge holds (annotation only)
  const tank = tankAt(t), [cx, cy] = toS(cam, 960, 540);
  note(g, `Ink ${Math.round(tank)}`, cx + 82, cy + 2, u01(t, 35.7, 35.95) * out, { size: 32, align: "left", color: tank < NEED ? "#ffb08a" : "#fff" });
  // the rule, once the slot has greyed
  const [sx, sy] = toS(cam, 960, 880);
  const gA = u01(t, T_SHORT + 0.3, T_SHORT + 0.55) * out;
  whenChip(g, "when: ink is under 50", sx, sy - 52, gA); leader(g, sx, sy - 28, sx, sy + 4, gA);
  // then a G press that is refused: soft sound, the slot shakes
  const kA = u01(t, 39.55, 39.75) * out;
  if (kA > 0) {
    const [kx, ky] = toS(cam, 1180, 966);
    kcap(g, "G", kx, ky, { h: 64, alpha: kA, pressed: clamp((t - PRESS_G + 0.04) / 0.06, 0, 1) * (1 - u01(t, PRESS_G + 0.3, PRESS_G + 0.4)) });
    const pu = (t - PRESS_G) / 0.6; if (pu > 0 && pu < 1) note(g, "✕", kx + 50, ky - 40, (1 - pu) * kA, { size: 34, color: C.red });
  }
}

// ---------------------------------------------------------------- U6 Squid + Slide: taught on the controls card and in tips
// The key bar stays exactly as the owner drew it (Score · Melee · Emote · Menu); nothing is added to it.
const XCARD = { x: 150, y: 330, w: 720, h: 280 };
function u6Hud(g, t) {
  if (t < 42.1 || t > 48.0) return;
  // the key bar, untouched: a lime outline only to point at it
  const aB = u01(t, 42.75, 43.0) * (1 - u01(t, 44.05, 44.3));
  if (aB > 0) { g.save(); g.globalAlpha = aB; g.shadowColor = C.lime; g.shadowBlur = 10; M.rrect(g, 1479, 1030, 422, 34, 8); g.lineWidth = 2; g.strokeStyle = C.lime; g.stroke(); g.restore(); }
  // the crosshair ink gauge the tips sit beside
  inkArc(g, 0.86, u01(t, 44.85, 45.05) * (1 - u01(t, 47.45, 47.7)));
}
function u6Screen(g, t, cam) {
  if (t < 42.1 || t > 48.0) return;
  const [tx, ty] = toS(cam, 1470, 1047);
  const aB = u01(t, 42.85, 43.1) * (1 - u01(t, 44.05, 44.3));
  const tw = tag(g, "STAYS AS DRAWN", tx, ty, aB, "right");
  note(g, "No new keys on the bar", tx - tw - 22, ty + 1, aB, { size: 32, align: "right" });
  // the controls card: Squid and Slide rows (keyboard / controller)
  const L = K.land(t - 44.95, K.Presets.Panel, 2), out = u01(t, 47.4, 47.7), a = L.a * (1 - out);
  if (a > 0) {
    const { x, y, w, h } = XCARD, cx = x + w / 2, cy = y + h / 2, s = L.s * lerp(1, 0.92, out);
    g.save(); g.globalAlpha = a; g.translate(cx, cy); g.scale(s, s); g.translate(-cx, -cy);
    M.panel(g, x, y, w, h, { r: 26, fill: "rgba(14,16,34,0.95)", line: "rgba(255,255,255,0.18)", lw: 3 });
    M.text(g, "CONTROLS", x + 36, y + 50, { size: 40, align: "left" });
    M.text(g, "Rows on the card", x + w - 34, y + 52, { size: 22, align: "right", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.7)" });
    g.fillStyle = "rgba(255,255,255,0.1)"; g.fillRect(x + 34, y + 88, w - 68, 2);
    // the same wording as the U1 card's rows
    const rows = [[["key", "SHIFT"], ["trig", "LT"], "Squid: swim & refill", "Hold it in your ink"], [["key", "C"], ["bump", "LB"], "Slide", null]];
    rows.forEach(([kb, pad, l, sub], i) => {
      const ry = y + 142 + i * 90, size = Math.min(36, Math.floor(36 * (w - 346) / measure(g, l, 36)));
      icon(g, kb, x + 96, ry); M.text(g, "/", x + 168, ry + 2, { size: 30, color: "rgba(255,255,255,0.5)" }); icon(g, pad, x + 236, ry + (pad[0] === "trig" ? 2 : 0));
      if (sub) { M.text(g, l, x + 312, ry - 14, { size, align: "left" }); M.text(g, sub, x + 313, ry + 22, { size: 22, align: "left", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.66)" }); }
      else M.text(g, l, x + 312, ry + 2, { size, align: "left" });
    });
    g.restore();
  }
  // one-time tips beside the gauge
  tip(g, t, U6TIPS[0], TIPDEF[0].lines, { hold: 0.95 });
  tip(g, t, U6TIPS[1], TIPDEF[3].lines, { hold: 0.95 });
  whenChip(g, "one-time tips, beside the gauge", TIPX, TIPCHIP, u01(t, 45.0, 45.25) * (1 - u01(t, 47.4, 47.65)), "left");
}

// ---------------------------------------------------------------- recap + captions
function recap(g, t) {
  if (t < RECAP) return; const L = K.land(t - RECAP, K.Presets.Panel, 2), a = L.a;
  g.fillStyle = `rgba(6,8,20,${0.62 * u01(t, RECAP, RECAP + 0.3)})`; g.fillRect(0, 0, W, H);
  g.save(); g.globalAlpha = a; g.translate(960, 540); g.scale(L.s, L.s); g.translate(-960, -540);
  M.panel(g, 420, 250, 1080, 560, { r: 30, fill: "rgba(14,16,34,0.95)", line: M.hexA(C.lime, 0.6), lw: 3 });
  M.text(g, "Teaching the game", 960, 320, { size: 54 });
  M.text(g, "Shown in this mock-up", 960, 372, { size: 26, font: M.BODY, weight: 800, color: "rgba(255,255,255,0.7)" });
  CAPS.forEach((c, i) => {
    const col = i < 3 ? 0 : 1, row = i % 3, x = col ? 980 : 480, y = 460 + row * 100;
    const rA = u01(t, RECAP + 0.15 + i * 0.07, RECAP + 0.35 + i * 0.07);
    g.save(); g.globalAlpha *= rA; M.rrect(g, x, y - 24, 104, 48, 12); g.fillStyle = C.lime; g.fill();
    M.text(g, `UI ${c.id}`, x + 52, y + 1, { size: 24, color: C.ink }); M.text(g, c.rc || c.title, x + 124, y + 1, { size: 32, align: "left", maxW: 370 }); g.restore();
  });
  M.text(g, "Placeholder art and sound · nothing built yet", 960, 760, { size: 24, font: M.BODY, weight: 800, color: "rgba(255,255,255,0.6)" });
  g.restore();
}
// captions: M.label's look, with a solid fill (no HUD art shows through) and boxes placed for this HUD. The bottom
// boxes reach 14 px from the screen edges and down to y 1024, so the HP bar (29-426, 971-1020) and the gun slots are
// fully covered instead of poking out at the ends.
const CAPBOX = { bl: { x: 14, y: 900, w: 878, from: -1 }, br: { x: 1028, y: 900, w: 878, from: 1 }, tl: { x: 60, y: 92, w: 820, from: -1 }, mr: { x: 1040, y: 330, w: 820, from: 1 } };
function caption(g, t, c) {
  const { a, b } = c; if (t < a - 0.01 || t > b + 0.35) return;
  const inU = M.ease.outBack(clamp((t - a) / 0.35, 0, 1), 1.2), al = (1 - u01(t, b, b + 0.3)) * clamp((t - a) / 0.15, 0, 1);
  const P = CAPBOX[c.pos || (c.side === "right" ? "br" : "bl")], col = C.cat[c.cat] || "#fff", h = 124;
  const x = P.x + P.from * (1 - inU) * 80, y = P.y, w = P.w;
  g.save(); g.globalAlpha = al;
  M.panel(g, x, y, w, h, { r: 20, fill: "#0c0e1e", line: M.hexA(col, 0.65), lw: 3 });
  M.rrect(g, x + 18, y + 21, 120, 42, 12); g.fillStyle = col; g.fill();
  M.text(g, `${c.cat} ${c.id}`, x + 78, y + 43, { size: 24, color: C.ink });
  M.text(g, c.title, x + 156, y + 43, { size: 34, align: "left", maxW: w - 176 });
  M.text(g, c.line, x + 22, y + 91, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700, maxW: w - 44 });
  g.restore();
}
function drawCaptions(g, t, on) { if (on) for (const c of CAPS) caption(g, t, c); }
// the MOCK-UP pill rides just under the roster (it would cover the roster labels at the top), and goes back to the
// top corner once a zoom has pushed the roster off screen (U6's key-bar zoom puts the crosshair in that corner, so
// there it stays a little lower, under the ring)
function badge(g, cam) {
  const ring = cam.px === 1920 ? 74 * clamp(cam.z - 1, 0, 1) : 0;
  const top = Math.max(22 + ring, cam.py + (160 - cam.py) * cam.z + 6);
  g.save(); g.translate(0, top - 22); M.mockBadge(g, "UI"); g.restore();
}

// ---------------------------------------------------------------- scene
M.scene("teach", END, (t, g, o) => {
  g.imageSmoothingEnabled = true; g.imageSmoothingQuality = "high";
  const cam = camAt(t);
  inCam(g, cam, () => {
    g.drawImage(M.img("hud"), 0, 0, W, H);
    f2Hud(g, t); u4Hud(g, t); u5Hud(g, t); u6Hud(g, t);
  });
  f2Screen(g, t); u3(g, t); u4Screen(g, t); u5Screen(g, t, cam); u6Screen(g, t, cam);
  // U1 sits over the HUD-free third-person still (first deploy, before the HUD comes in)
  const tpA = t < 9.3 ? 0 : t < 9.7 ? M.ease.inOutSine(u01(t, 9.3, 9.7)) : t < 17.7 ? 1 : 1 - M.ease.inOutSine(u01(t, 17.7, 18.1));
  if (tpA > 0) { g.save(); g.globalAlpha = tpA; M.bg(g, "tp", t, { dark: 0.45, blur: 4 }); g.restore(); }
  u1Card(g, t);
  for (const s of TAGS) M.soundTag(g, t, s.t, s.n, { y: s.y ?? TAGY, dur: s.dur ?? 1.1 });
  recap(g, t);
  badge(g, cam);
  drawCaptions(g, t, o.captions);
  M.titleCard(g, t, { cat: "UI", title: "Teaching the game", sub: "Every new tester learns the basics in their first match" });
}, { cues: CUES });
