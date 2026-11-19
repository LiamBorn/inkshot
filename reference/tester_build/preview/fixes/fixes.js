// "fixes" — Fixes testers would hit (FIX): ten short before/after vignettes, each a grey TODAY state then a lime AFTER
// state, over the real stills (bg_lobby, bg_hud, bg_arena1). Every frame is a pure function of t.
// HUD pieces drawn over bg_hud use the HUD's lime (yours) / pink (theirs); world ink is orange (yours) / blue (theirs).
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
M.boot({ art: { hud: "../art/bg_hud.jpg", lobby: "../art/bg_lobby.jpg", arena: "../art/bg_arena1.jpg" } });

const LIME = C.lime, RED = C.red, GOLD = C.gold, GREY = "#9aa0b3";
const NAVY = "rgba(16,18,36,0.94)", DIM = "rgba(255,255,255,0.68)", FLOOR = "rgb(30,35,72)";

// ---------- timeline ----------
const SEG = {
  G1: [2.5, 8.0], F2: [8.0, 12.6], F1: [12.6, 18.2], G4: [18.2, 23.0], G15: [23.0, 28.2], U9: [28.2, 33.8],
  G11: [33.8, 38.8], F4: [38.8, 43.6], F3: [43.6, 48.8], F13: [48.8, 53.4], END: [53.4, 55.6],
};
const DUR = 55.6;
// P = when the AFTER state takes over (seconds into the item)
const P = { G1: 2.75, F2: 1.9, F1: 2.9, G4: 2.4, G15: 2.7, U9: 0, G11: 2.3, F4: 2.2, F3: 2.5, F13: 2.2 };
const ITEMS = [
  { id: "G1", title: "Server full", line: "The server holds 20, the same as a round: nobody is left out" },
  { id: "F2", title: "Goal from the splash", line: "The deploy splash names mode and goal; no new HUD line (your D16 choice)" },
  { id: "F1", title: "Ghost grenade", line: "G on cooldown: the slot shakes, shows 4 s, and nothing is thrown" },
  { id: "G4", title: "Test Bundle popup + SOON slot", short: "Bundle popup + SOON slot", line: "No Robux card on join and no dead Z slot for testers" },
  { id: "G15", title: "Reset Character", line: "Roblox's Reset Character is greyed out, so nobody gets stuck" },
  { id: "U9", title: "Respawn screen overload", line: "The death card lands first; the picker slides in at ~2 s" },
  { id: "G11", title: "Phone and pad can leave", line: "SCOREBOARD and LEAVE MATCH rows in Settings: Start on pad, SETTINGS on touch" },
  { id: "F4", title: "Smaller join download", line: "Drafts stay on the server: 73 % fewer UI pieces to download" },
  { id: "F3", title: "Friends split for PvP", line: "On tester servers humans split evenly and bots fill the gaps" },
  { id: "F13", title: "True tips", line: "Loading tips say what the game does today" },
];
const CAPS = ITEMS.map((it) => ({ ...it, cat: "FIX", a: SEG[it.id][0] + 0.25, b: SEG[it.id][1] - 0.3 }));
const at = (id, u) => SEG[id][0] + u;

// ---------- small helpers ----------
function tw(g, s, size, font = M.FONT, weight = "") { g.save(); g.font = `${weight} ${size}px ${font}`; const w = g.measureText(s).width; g.restore(); return w; }
function chip(g, s, x, y, { size = 24, fill = "#fff", color = C.ink, padX = 14, h, align = "left", alpha = 1, font = M.FONT, weight = "", line, lw = 2 } = {}) {
  const w = tw(g, s, size, font, weight) + padX * 2, hh = h || size + 16;
  const x0 = align === "center" ? x - w / 2 : align === "right" ? x - w : x;
  if (alpha <= 0) return w;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - hh / 2, w, hh, hh * 0.3); g.fillStyle = fill; g.fill();
  if (line) { g.lineWidth = lw; g.strokeStyle = line; g.stroke(); }
  M.text(g, s, x0 + w / 2, y + 1, { size, color, font, weight }); g.restore(); return w;
}
// TODAY (grey) / AFTER (lime) state tag
function tag(g, kind, x, y, { alpha = 1, align = "left" } = {}) {
  const today = kind === "TODAY";
  return chip(g, kind, x, y, { size: 30, fill: today ? GREY : LIME, color: C.ink, padX: 20, h: 52, alpha, align });
}
const badChip = (g, s, x, y, o = {}) => chip(g, s, x, y, { size: 26, fill: RED, color: "#fff", align: "center", padX: 16, h: 46, ...o });
const goodChip = (g, s, x, y, o = {}) => chip(g, s, x, y, { size: 26, fill: LIME, color: C.ink, align: "center", padX: 16, h: 46, ...o });
const fade = (u, d = 0.25) => M.clamp(u / d, 0, 1);
// splat-on (full speed), optional close after uOut
function show(g, u, uOut, cx, cy, fn, preset = K.Presets.Panel) {
  if (u < 0) return;
  const l = K.land(u, preset, 1); let s = l.s, a = l.a;
  if (uOut !== undefined && uOut >= 0) { const k = M.clamp(uOut / 0.22, 0, 1); if (k >= 1) return; s *= 1 - 0.12 * k; a *= 1 - k; }
  g.save(); g.globalAlpha *= a; g.translate(cx, cy); g.scale(s, s); g.translate(-cx, -cy); fn(); g.restore();
}
function slideIn(g, u, dx, dy, fn, dur = 0.4) {
  if (u < 0) return; const k = M.ease.outCubic(M.clamp(u / dur, 0, 1));
  g.save(); g.globalAlpha *= M.clamp(u / (dur * 0.5), 0, 1); g.translate((1 - k) * dx, (1 - k) * dy); fn(); g.restore();
}
// TODAY -> AFTER wipe: the AFTER frame is revealed left to right with a lime edge
function wiped(g, u, p, before, after) {
  const w = u - p;
  if (w < 0) { before(); return; }
  const k = M.ease.inOutSine(M.clamp(w / 0.45, 0, 1));
  if (k < 1) before();
  const x = k * (W + 20);
  g.save(); g.beginPath(); g.rect(0, 0, x, H); g.clip(); after(); g.restore();
  if (k < 1) { g.save(); g.fillStyle = LIME; g.shadowColor = M.hexA(LIME, 0.8); g.shadowBlur = 18; g.fillRect(x - 4, 0, 8, H); g.restore(); }
}
function track(u, keys) {
  if (u <= keys[0][0]) return [keys[0][1], keys[0][2]];
  for (let i = 1; i < keys.length; i++) {
    const [u1, x1, y1] = keys[i], [u0, x0, y0] = keys[i - 1];
    if (u <= u1) { const k = M.ease.inOutSine((u - u0) / Math.max(1e-6, u1 - u0)); return [M.lerp(x0, x1, k), M.lerp(y0, y1, k)]; }
  }
  const l = keys[keys.length - 1]; return [l[1], l[2]];
}
function cursor(g, x, y, press = 0, alpha = 1) {
  if (alpha <= 0) return;
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); const s = 1.3 * (1 - 0.12 * press); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 34); g.lineTo(9, 26); g.lineTo(15, 40); g.lineTo(21, 37); g.lineTo(15, 24); g.lineTo(27, 24); g.closePath();
  g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 6; g.fillStyle = "#fff"; g.fill(); g.shadowBlur = 0; g.lineWidth = 2.5; g.strokeStyle = C.ink; g.stroke();
  g.restore();
  if (press > 0) M.ring(g, x, y, 14 + 20 * (1 - press), { lw: 3, color: "#fff", alpha: press * 0.8 });
}
function tick(g, x, y, r, color = LIME, ink = C.ink, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; M.dot(g, x, y, r, color); g.strokeStyle = ink; g.lineWidth = r * 0.26; g.lineCap = "round"; g.lineJoin = "round";
  g.beginPath(); g.moveTo(x - r * 0.45, y + r * 0.02); g.lineTo(x - r * 0.1, y + r * 0.38); g.lineTo(x + r * 0.48, y - r * 0.35); g.stroke(); g.restore();
}
function cross(g, x, y, r, color = RED, ink = "#fff", alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; M.dot(g, x, y, r, color); g.strokeStyle = ink; g.lineWidth = r * 0.26; g.lineCap = "round";
  const d = r * 0.38; g.beginPath(); g.moveTo(x - d, y - d); g.lineTo(x + d, y + d); g.moveTo(x + d, y - d); g.lineTo(x - d, y + d); g.stroke(); g.restore();
}
function dashed(g, x, y, w, h, r, color, alpha = 1, lw = 4) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.setLineDash([14, 10]); M.rrect(g, x, y, w, h, r); g.lineWidth = lw; g.strokeStyle = color; g.stroke(); g.restore();
}
function dim(g, a) { if (a <= 0) return; g.fillStyle = `rgba(6,8,20,${a})`; g.fillRect(0, 0, W, H); }
function hud(g) { const im = M.img("hud"); if (im) g.drawImage(im, 0, 0, W, H); }
function hudPatch(g, sx, sy, w, h, dx, dy) { const im = M.img("hud"); if (im) g.drawImage(im, sx, sy, w, h, dx, dy, w, h); }
function zoomAt(g, ax, ay, z) { g.translate(ax, ay); g.scale(z, z); g.translate(-ax, -ay); }
const zmap = (ax, ay, z, x, y) => [ax + (x - ax) * z, ay + (y - ay) * z];

// faces / glyphs
function userFace(g, x, y, r, seed) {
  const R = M.rand(seed); const bgs = ["#8fd3ff", "#ffd58f", "#c7b6ff", "#9ff0c4", "#ffb3c8"], skins = ["#f2c9a0", "#d79a6a", "#9a6440", "#ffe0bd"], hairs = ["#2b1d14", "#8a3b1a", "#e8c25a", "#1d1f2e", "#c0392b"];
  const bgc = bgs[Math.floor(R() * bgs.length)], skin = skins[Math.floor(R() * skins.length)], hair = hairs[Math.floor(R() * hairs.length)];
  M.dot(g, x, y, r + 3, "#fff");
  g.save(); g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.clip(); g.fillStyle = bgc; g.fillRect(x - r, y - r, r * 2, r * 2);
  M.rrect(g, x - r * 0.5, y - r * 0.5, r, r * 1.05, r * 0.3); g.fillStyle = skin; g.fill();
  M.rrect(g, x - r * 0.56, y - r * 0.62, r * 1.12, r * 0.42, r * 0.2); g.fillStyle = hair; g.fill();
  M.dot(g, x - r * 0.2, y + r * 0.05, r * 0.08, "#222"); M.dot(g, x + r * 0.2, y + r * 0.05, r * 0.08, "#222");
  M.rrect(g, x - r * 0.9, y + r * 0.62, r * 1.8, r, r * 0.3); g.fillStyle = "#3a3d52"; g.fill();
  g.restore();
}
function botFace(g, x, y, r) {
  M.dot(g, x, y, r + 3, "#fff");
  g.save(); g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.clip(); g.fillStyle = "#cfd5e2"; g.fillRect(x - r, y - r, r * 2, r * 2);
  const hw = r * 1.15, hh = r * 0.88, top = y - hh / 2 + r * 0.16;
  g.strokeStyle = "#5a6178"; g.lineWidth = r * 0.1; g.beginPath(); g.moveTo(x, top); g.lineTo(x, y - r * 0.68); g.stroke();
  M.dot(g, x, y - r * 0.7, r * 0.13, "#5a6178");
  M.rrect(g, x - hw / 2, top, hw, hh, r * 0.24); g.fillStyle = "#5a6178"; g.fill();
  M.dot(g, x - hw * 0.22, top + hh * 0.42, r * 0.13, "#9ff3ff"); M.dot(g, x + hw * 0.22, top + hh * 0.42, r * 0.13, "#9ff3ff");
  g.fillStyle = "#9ff3ff"; g.fillRect(x - hw * 0.2, top + hh * 0.7, hw * 0.4, r * 0.08);
  g.restore();
}
function gunGlyph(g, x, y, s = 1, color = "#fff") {
  g.save(); g.translate(x, y); g.scale(s, s); g.fillStyle = color;
  M.rrect(g, -22, -8, 34, 12, 3); g.fill(); g.fillRect(10, -6, 14, 6); M.rrect(g, -14, 2, 9, 14, 2); g.fill(); M.rrect(g, -26, -10, 8, 16, 2); g.fill();
  g.restore();
}
function grenade(g, x, y, r, rot = 0, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.translate(x, y); g.rotate(rot);
  M.rrect(g, -r * 0.8, -r, r * 1.6, r * 2, r * 0.55); g.fillStyle = "#3b3f63"; g.fill(); g.lineWidth = 3; g.strokeStyle = "#fff"; g.stroke();
  g.fillStyle = "#fff"; g.fillRect(-r * 0.8, -r * 0.25, r * 1.6, r * 0.3); M.rrect(g, -r * 0.35, -r * 1.35, r * 0.7, r * 0.45, 4); g.fill();
  g.restore();
}
function gear(g, x, y, r, color = C.ink) {
  g.save(); g.fillStyle = color; g.beginPath();
  for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2, rr = i % 2 ? r * 0.78 : r; g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); }
  g.closePath(); g.fill(); M.dot(g, x, y, r * 0.36, "#fff"); g.restore();
}
function startBtn(g, x, y, r = 26, pressed = 0) { // gamepad Start / Menu button: white round button with three lines
  const d = 4 * (1 - pressed);
  M.dot(g, x, y + 4, r, "rgba(0,0,0,0.45)"); M.dot(g, x, y + 4 - d, r, "#fff");
  g.save(); g.strokeStyle = C.ink; g.lineWidth = 4; g.lineCap = "round";
  for (let i = -1; i <= 1; i++) { g.beginPath(); g.moveTo(x - r * 0.45, y + 4 - d + i * r * 0.32); g.lineTo(x + r * 0.45, y + 4 - d + i * r * 0.32); g.stroke(); }
  g.restore();
}
function kbGlyph(g, x, y, s = 1) {
  g.save(); g.translate(x, y); g.scale(s, s); M.rrect(g, -42, -24, 84, 48, 9); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke();
  g.fillStyle = "#fff"; for (let r = 0; r < 2; r++) for (let c = 0; c < 5; c++) g.fillRect(-32 + c * 14, -14 + r * 12, 9, 7); g.fillRect(-22, 12, 44, 6); g.restore();
}
function padGlyph(g, x, y, s = 1) {
  g.save(); g.translate(x, y); g.scale(s, s); g.beginPath();
  g.moveTo(-30, -16); g.lineTo(30, -16); g.quadraticCurveTo(46, -16, 48, 6); g.quadraticCurveTo(50, 26, 36, 26); g.quadraticCurveTo(26, 26, 20, 12);
  g.lineTo(-20, 12); g.quadraticCurveTo(-26, 26, -36, 26); g.quadraticCurveTo(-50, 26, -48, 6); g.quadraticCurveTo(-46, -16, -30, -16); g.closePath();
  g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke();
  g.fillStyle = "#fff"; g.fillRect(-32, -4, 14, 4); g.fillRect(-27, -9, 4, 14); M.dot(g, 26, -6, 3.5, "#fff"); M.dot(g, 34, 0, 3.5, "#fff");
  g.restore();
}
function phoneGlyph(g, x, y, s = 1) {
  g.save(); g.translate(x, y); g.scale(s, s); M.rrect(g, -18, -32, 36, 64, 8); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke(); M.dot(g, 0, 24, 3, "#fff"); g.restore();
}

// ---------- G1 server full (lobby) ----------
function g1Draw(g, t, v, after) {
  M.bg(g, "lobby", t, { zoom: 1.04, drift: 10 });
  // you, alone on the plate
  M.squidkid(g, 960, 905, 1.15, C.ally);
  chip(g, "YOU", 960, 690, { size: 24, fill: "#fff", align: "center", h: 38 });
  // server panel
  M.panel(g, 1430, 96, 450, 180, { r: 22, fill: NAVY });
  M.text(g, "Server", 1462, 150, { size: 32, align: "left", color: DIM });
  M.text(g, "Round", 1462, 225, { size: 32, align: "left", color: DIM });
  if (!after) {
    const w = tw(g, "60", 44); M.text(g, "60", 1850, 150, { size: 44, align: "right", color: RED });
    M.text(g, "21 / ", 1850 - w, 150, { size: 44, align: "right" });
    M.text(g, "20 / 20", 1850, 225, { size: 44, align: "right" });
    badChip(g, "a round holds 20, the server 60", 1655, 318, { alpha: fade(v - 0.2) });
  } else {
    M.text(g, "20 / 20", 1850, 150, { size: 44, align: "right", color: LIME });
    M.text(g, "20 seats", 1850, 225, { size: 44, align: "right" });
    goodChip(g, "server size = round size", 1655, 318, { alpha: fade(v - 0.2) });
  }
  // SPAWN button
  const press = M.pulse(v, after ? 0.15 : 0.9, 0.18);
  g.save(); const bs = 1 - 0.06 * press; g.translate(1560, 860); g.scale(bs, bs);
  M.rrect(g, -150, -50 + 6, 300, 100, 26); g.fillStyle = "rgba(0,0,0,0.4)"; g.fill();
  M.rrect(g, -150, -50, 300, 100, 26); g.fillStyle = LIME; g.fill(); M.text(g, "SPAWN", 0, 2, { size: 48, color: C.ink }); g.restore();
  // card
  if (!after) {
    show(g, v - 1.0, undefined, 960, 400, () => {
      M.panel(g, 560, 290, 800, 220, { r: 26, fill: NAVY, line: RED, lw: 4 });
      cross(g, 650, 400, 46);
      M.text(g, "The round is full", 724, 372, { size: 56, align: "left" });
      M.text(g, "20 / 20 are playing. You stay in the lobby.", 726, 440, { size: 28, align: "left", color: DIM, font: M.BODY, weight: 800 });
    });
    if (v > 1.6) { const k = fade(v - 1.6, 0.3);
      M.dot(g, 1052, 662, 30 * K.land(v - 1.6, K.Presets.Dot, 1).s, "#fff", k); M.text(g, "?", 1052, 664, { size: 40, color: C.ink, alpha: k });
      badChip(g, "stuck in the lobby", 960, 560, { alpha: k }); }
    const [cx, cy] = track(v, [[0, 1250, 620], [0.8, 1590, 875]]);
    cursor(g, cx, cy, press, 1 - fade(v - 2.2, 0.4));
  } else {
    show(g, v - 0.3, undefined, 960, 400, () => {
      M.panel(g, 560, 290, 800, 220, { r: 26, fill: NAVY, line: LIME, lw: 4 });
      tick(g, 650, 400, 46);
      const sec = 42 - Math.max(0, Math.floor(v - 0.3));
      M.text(g, `Next round in 0:${String(sec).padStart(2, "0")}`, 724, 372, { size: 56, align: "left" });
      chip(g, "YOU'RE IN", 724, 446, { size: 30, fill: LIME, color: C.ink, h: 50, padX: 18 });
    });
    cursor(g, 1590, 875, press, 1 - fade(v - 0.9, 0.4));
  }
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}
function segG1(g, t, u) { wiped(g, u, P.G1, () => g1Draw(g, t, u, false), () => g1Draw(g, t, u - P.G1, true)); }

// ---------- F2 mode + goal (HUD) ----------
// TODAY: nothing on the HUD says the mode or the goal. AFTER (D40 ★, your D16 choice): the HUD clock area stays as drawn;
// the deploy splash (U2 + U3) names the mode, the goal and your ink, and in CTF the two score cards read 'Captures'.
function rich(g, parts, x, y, size, { font = M.FONT, weight = "" } = {}) {
  let cx = x;
  for (const [s, col] of parts) { M.text(g, s, cx, y, { size, color: col, align: "left", font, weight }); cx += tw(g, s, size, font, weight); }
}
function tdmGlyph(g, x, y, r) { // crosshair mark on the splash's lime splat
  g.save(); g.strokeStyle = C.ink; g.lineWidth = r * 0.17; g.lineCap = "round";
  g.beginPath(); g.arc(x, y, r * 0.55, 0, Math.PI * 2); g.stroke();
  for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { g.beginPath(); g.moveTo(x + dx * r * 0.28, y + dy * r * 0.28); g.lineTo(x + dx * r * 0.88, y + dy * r * 0.88); g.stroke(); }
  g.restore();
}
function deploySplash(g, v, cx, cy, sc) { // same layout as the teach video's splash: mode + goal on top, your ink underneath
  if (v < 0) return; const L = K.land(v, K.Presets.Stamp, 1); if (L.a <= 0) return;
  g.save(); g.globalAlpha *= L.a; g.translate(cx, cy); g.scale(sc * L.s, sc * L.s);
  M.panel(g, -520, -150, 1040, 300, { r: 28, fill: "rgba(12,14,30,0.94)", line: M.hexA(LIME, 0.75), lw: 3 });
  M.inkSplat(g, -405, -62, 62, LIME, { seed: 12, drops: 0, grow: K.land(v - 0.06, K.Presets.Splat, 1).s });
  if (v > 0.12) tdmGlyph(g, -405, -62, 40);
  M.text(g, "TEAM DEATHMATCH", -300, -86, { size: 62, align: "left" });
  rich(g, [["First team to ", "#fff"], ["50 splats", LIME]], -298, -26, 34);
  g.fillStyle = "rgba(255,255,255,0.12)"; g.fillRect(-480, 22, 960, 2);
  M.inkSplat(g, -405, 82, 38, LIME, { seed: 23, drops: 0, grow: K.land(v - 0.2, K.Presets.Splat, 1).s });
  rich(g, [["YOUR INK: ", "#fff"], ["LIME", LIME]], -300, 66, 42);
  M.text(g, "Your team paints in this colour", -298, 106, { size: 22, align: "left", font: M.BODY, weight: 800, color: DIM });
  const rem = 1 - M.clamp(v / 2.5, 0, 1); // the splash's 2.5 s timer
  M.rrect(g, -480, 134, Math.max(8, 960 * rem), 6, 3); g.fillStyle = M.hexA(LIME, 0.85); g.fill();
  g.restore();
}
function scoreCard(g, x, y, col, n, seed) { // a HUD score splat with the CTF label
  M.inkSplat(g, x, y, 74, col, { seed, drops: 0 });
  g.save(); g.translate(x, y); g.rotate(-0.07);
  M.text(g, "Captures", 0, -16, { size: 32, stroke: 8 });
  M.text(g, String(n), 0, 30, { size: 46, stroke: 9 });
  g.restore();
}
function ctfCards(g, v) { // inset: the same two score cards in a CTF round
  const x = 1250, y = 760, w = 610, h = 260;
  slideIn(g, v, 0, 70, () => {
    M.panel(g, x, y, w, h, { r: 24, fill: NAVY, line: M.hexA(LIME, 0.55), lw: 3 });
    M.text(g, "IN CAPTURE THE FLAG", x + 28, y + 40, { size: 28, align: "left" });
    M.text(g, "was 'Points'", x + w - 28, y + 41, { size: 22, align: "right", color: DIM, font: M.BODY, weight: 800 });
    scoreCard(g, x + 170, y + 160, LIME, 2, 41); scoreCard(g, x + 440, y + 160, C.pink, 1, 44);
  }, 0.35);
}
function f2Draw(g, t, u, v, after) {
  const AX = 960, AY = 60, z = 1 + 0.35 * M.ease.outCubic(M.clamp(u / 0.8, 0, 1));
  g.save(); zoomAt(g, AX, AY, z);
  hud(g); // the HUD clock area stays as drawn: no mode / goal line under the clock in either state
  if (!after) {
    const k = fade(v - 0.4, 0.3) * (0.75 + 0.25 * Math.sin(v * 6));
    dashed(g, 846, 110, 228, 40, 12, RED, k, 3);
    M.text(g, "?", 960, 131, { size: 30, color: RED, alpha: k, stroke: 6 });
  }
  g.restore();
  // callouts (screen space)
  if (!after) {
    const [lx, ly] = zmap(AX, AY, z, 960, 150), k = fade(v - 0.5, 0.3);
    if (k > 0) { g.save(); g.globalAlpha *= k * 0.7; g.strokeStyle = "#fff"; g.lineWidth = 3; g.setLineDash([8, 8]); g.beginPath(); g.moveTo(lx, ly + 8); g.lineTo(960, 440); g.stroke(); g.restore(); }
    show(g, v - 0.5, undefined, 960, 475, () => {
      M.panel(g, 680, 440, 560, 70, { r: 35, fill: "#fff", line: null });
      M.text(g, "What mode? First to what?", 960, 476, { size: 32, color: C.ink });
    });
    badChip(g, "No mode or goal on the HUD", 960, 556, { alpha: fade(v - 0.8) });
  } else {
    dim(g, 0.24 * fade(v - 0.1, 0.2));
    deploySplash(g, v - 0.1, 960, 560, 0.9);
    goodChip(g, "on every deploy and round intro", 960, 738, { alpha: fade(v - 0.55) });
    ctfCards(g, v - 0.95);
  }
  tag(g, after ? "AFTER" : "TODAY", 40, 290);
}
function segF2(g, t, u) { wiped(g, u, P.F2, () => f2Draw(g, t, u, u, false), () => f2Draw(g, t, u, u - P.F2, true)); }

// ---------- F1 ghost grenade (HUD) ----------
const SLOT = { x: 906, y: 912, w: 108, h: 108 };
const HAND = [938, 688], LAND = [1250, 640], VANISH = 1.45;
function arcPt(s) { return [M.lerp(HAND[0], LAND[0], s), M.lerp(HAND[1], LAND[1], s) - 220 * 4 * s * (1 - s)]; }
function slotCooldown(g, f, dx = 0) { // dark sweep over the G slot; f = fraction of cooldown left
  g.save(); M.rrect(g, SLOT.x + dx, SLOT.y, SLOT.w, SLOT.h, 10); g.clip();
  g.fillStyle = "rgba(6,8,22,0.55)"; g.beginPath(); const cx = SLOT.x + dx + SLOT.w / 2, cy = SLOT.y + SLOT.h / 2;
  g.moveTo(cx, cy); g.arc(cx, cy, 120, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * f); g.closePath(); g.fill();
  g.restore();
}
function f1Draw(g, t, u, v, after) {
  const AX = 960, AY = 1000, z = 1 + 0.28 * M.ease.outCubic(M.clamp(u / 0.6, 0, 1));
  g.save(); zoomAt(g, AX, AY, z);
  hud(g);
  const pressAt = 0.5, press = M.pulse(v, pressAt, 0.16);
  if (!after) {
    slotCooldown(g, M.clamp((6.2 - v) / 10, 0, 1));
    chip(g, "cooldown", 960, 884, { size: 22, fill: "rgba(12,14,30,0.85)", color: "#fff", align: "center", h: 36, alpha: fade(v - 0.15), line: "rgba(255,255,255,0.3)" });
    // the arc preview, then a throw that vanishes mid-air
    const ak = fade(v - 0.55, 0.15) * (1 - fade(v - 1.0, 0.3));
    for (let i = 1; i <= 16; i++) { const [x, y] = arcPt(i / 17); M.dot(g, x, y, 6, "#fff", ak * 0.9); }
    const s = M.clamp((v - 1.0) / 0.9, 0, 1);
    if (v >= 1.0 && v < VANISH) { const [x, y] = arcPt(s); grenade(g, x, y, 18, v * 9); }
    if (v >= VANISH) {
      const [x, y] = arcPt((VANISH - 1.0) / 0.9), k = M.clamp((v - VANISH) / 0.4, 0, 1);
      M.ring(g, x, y, 20 + 40 * M.ease.outCubic(k), { lw: 4, color: "#fff", alpha: 0.8 * (1 - k) });
      const qa = fade(v - VANISH - 0.05, 0.2); M.text(g, "?", x, y, { size: 56, color: "#fff", stroke: 8, alpha: qa });
    }
  } else {
    const rem = 4.49 - v, f = M.clamp(rem / 10, 0, 1);
    const sk = M.clamp((v - pressAt) / 0.45, 0, 1), dx = v > pressAt && sk < 1 ? Math.sin((v - pressAt) * 70) * 12 * (1 - sk) : 0;
    if (dx) { g.fillStyle = FLOOR; g.fillRect(SLOT.x - 14, SLOT.y - 4, SLOT.w + 28, SLOT.h + 8); hudPatch(g, SLOT.x - 2, SLOT.y - 2, SLOT.w + 4, SLOT.h + 4, SLOT.x - 2 + dx, SLOT.y - 2); }
    slotCooldown(g, f, dx);
    if (v > pressAt) { const fl = 1 - M.clamp((v - pressAt) / 0.5, 0, 1); M.rrect(g, SLOT.x + dx, SLOT.y, SLOT.w, SLOT.h, 10); g.lineWidth = 5; g.strokeStyle = M.hexA(RED, 0.3 + 0.7 * fl); g.stroke(); }
    show(g, v - pressAt, undefined, 960 + dx, 880, () => {
      M.rrect(g, 960 + dx - 56, 880 - 30, 112, 60, 18); g.fillStyle = RED; g.fill();
      M.text(g, `${Math.max(1, Math.ceil(rem))} s`, 960 + dx, 882, { size: 40, color: "#fff" });
    }, K.Presets.Stamp);
  }
  M.keycap(g, "G", 1060, 800, { size: 64, pressed: press });
  g.restore();
  if (!after) {
    badChip(g, "Grenade vanishes: the server refused it", 1340, 410, { alpha: fade(v - VANISH - 0.1) });
  } else {
    goodChip(g, "No arc, no throw: it shows the seconds left", 1340, 410, { alpha: fade(v - 0.75) });
  }
  M.soundTag(g, t, at("F1", 1.0), "grenade_throw", { x: 1400, y: 175, dur: 0.6 });
  M.soundTag(g, t, at("F1", P.F1 + 0.5), "ability_denied", { x: 1400, y: 175 });
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}
function segF1(g, t, u) { wiped(g, u, P.F1, () => f1Draw(g, t, u, u, false), () => f1Draw(g, t, u, u - P.F1, true)); }

// ---------- G4 bundle popup + SOON slot (HUD) ----------
function bundleCard(g) {
  M.panel(g, 700, 230, 520, 540, { r: 28, fill: NAVY, line: "rgba(255,255,255,0.25)", lw: 3 });
  M.text(g, "TEST BUNDLE", 960, 284, { size: 44, color: GOLD });
  M.dot(g, 1176, 276, 22, "rgba(255,255,255,0.14)"); M.text(g, "✕", 1176, 277, { size: 24 });
  M.rrect(g, 740, 326, 440, 220, 18); const lg = g.createLinearGradient(740, 326, 1180, 546); lg.addColorStop(0, C.ally); lg.addColorStop(1, C.allyDeep); g.fillStyle = lg; g.fill();
  gunGlyph(g, 960, 436, 4.2, "#fff");
  M.text(g, "3 gun skins + 500 coins", 960, 590, { size: 28, font: M.BODY, weight: 800 });
  M.rrect(g, 780, 636, 360, 80, 20); g.fillStyle = "#3ccf6a"; g.fill();
  M.text(g, "BUY  R$ 399", 960, 677, { size: 38 });
}
function g4Draw(g, t, v, after) {
  hud(g);
  if (!after) {
    show(g, v - 0.3, undefined, 960, 500, () => bundleCard(g));
    badChip(g, "pops on every join · product id 0", 960, 818, { alpha: fade(v - 0.8) });
    const zk = fade(v - 1.2, 0.3);
    if (zk > 0) { g.save(); g.globalAlpha *= zk; M.rrect(g, SLOT.x + 126, SLOT.y, SLOT.w, SLOT.h, 12); g.lineWidth = 5; g.strokeStyle = RED; g.stroke(); g.restore(); }
    badChip(g, "SOON: a slot that does nothing", 1300, 868, { alpha: zk });
  } else {
    hudPatch(g, 1166, 868, 126, 162, 1026, 868);
    dashed(g, 700, 230, 520, 540, 28, LIME, 0.55 * fade(v - 0.15));
    show(g, v - 0.25, undefined, 960, 500, () => {
      M.panel(g, 740, 430, 440, 150, { r: 22, fill: NAVY, line: M.hexA(LIME, 0.6), lw: 3 });
      tick(g, 960, 470, 26); M.text(g, "No bundle card", 960, 532, { size: 38 });
    });
    dashed(g, SLOT.x + 128, SLOT.y + 2, SLOT.w - 4, SLOT.h - 4, 12, LIME, 0.85 * fade(v - 0.35));
    goodChip(g, "Z slot hidden for testers", 1300, 868, { alpha: fade(v - 0.45) });
  }
  tag(g, after ? "AFTER" : "TODAY", 40, 240); // under the MOCK-UP pill, which sits below the roster here
}
function segG4(g, t, u) { wiped(g, u, P.G4, () => g4Draw(g, t, u, false), () => g4Draw(g, t, u - P.G4, true)); }

// ---------- G15 Reset Character (arena) ----------
const MENU = { x: 570, y: 250, w: 780, h: 440 };
const ROWS = [["Reset Character", "R"], ["Leave", "L"], ["Resume", "Esc"]];
function robloxMenu(g, { hover = -1, press = 0, greyReset = false } = {}) {
  M.panel(g, MENU.x, MENU.y, MENU.w, MENU.h, { r: 20, fill: "rgba(30,32,40,0.95)", line: "rgba(255,255,255,0.18)" });
  M.text(g, "Roblox menu", MENU.x + 40, MENU.y + 52, { size: 30, align: "left", color: DIM });
  ROWS.forEach(([s, k], i) => {
    const y = MENU.y + 140 + i * 100, grey = greyReset && i === 0;
    g.save(); if (grey) g.globalAlpha *= 0.38;
    M.rrect(g, MENU.x + 30, y - 40, MENU.w - 60, 80, 14); g.fillStyle = hover === i && !grey ? "rgba(255,255,255,0.22)" : "rgba(255,255,255,0.08)"; g.fill();
    if (hover === i && press > 0 && !grey) { g.lineWidth = 3; g.strokeStyle = "#fff"; g.stroke(); }
    M.keycap(g, k, MENU.x + 92, y - 3, { size: k.length > 1 ? 56 : 52 });
    M.text(g, s, MENU.x + 150, y + 1, { size: 34, align: "left" });
    g.restore();
    if (grey) { // lock + note
      g.save(); const lx = MENU.x + MENU.w - 72; M.rrect(g, lx - 14, y - 4, 28, 22, 4); g.fillStyle = "#fff"; g.fill();
      g.beginPath(); g.arc(lx, y - 4, 9, Math.PI, 0); g.lineWidth = 4; g.strokeStyle = "#fff"; g.stroke(); g.restore();
      M.text(g, "off in INKWAVE", MENU.x + MENU.w - 104, y + 2, { size: 24, align: "right", color: DIM });
    }
  });
}
function g15Draw(g, t, v, after) {
  if (!after) {
    const reset = 1.05, gone = v > reset + 0.1;
    if (gone) g.filter = "grayscale(1) brightness(0.75)";
    M.bg(g, "arena", t, { zoom: 1.03, drift: 8 });
    g.filter = "none";
    if (v > reset) { // the character falls apart into an ink puddle and nothing respawns
      const k = K.land(v - reset, K.Presets.Splat, 1).s;
      M.inkSplat(g, 835, 790, 175, C.ally, { seed: 12, grow: k, drops: 3, squash: 0.74 });
      M.burst(g, v, reset, 830, 740, { color: C.ally, n: 16, seed: 8, speed: 700 });
    }
    const mk = v < reset ? fade(v - 0.15, 0.2) : 1 - fade(v - reset, 0.15);
    if (mk > 0) { dim(g, 0.5 * mk); g.save(); g.globalAlpha *= mk; robloxMenu(g, { hover: v > 0.6 ? 0 : -1, press: M.pulse(v, 0.9, 0.18) }); g.restore();
      const [cx, cy] = track(v, [[0.2, 1150, 600], [0.75, 900, 400]]); cursor(g, cx, cy, M.pulse(v, 0.9, 0.18), mk); }
    if (v > reset + 0.4) { // stuck: a clock that only counts up
      const k = fade(v - reset - 0.4, 0.3), secs = Math.min(59, Math.floor((v - reset - 0.4) * 22));
      show(g, v - reset - 0.4, undefined, 960, 400, () => {
        M.panel(g, 640, 320, 640, 160, { r: 26, fill: NAVY, line: "rgba(255,255,255,0.2)" });
        M.text(g, "Waiting to respawn…", 960, 372, { size: 40 });
        M.text(g, `0:${String(secs).padStart(2, "0")}`, 960, 432, { size: 40, color: DIM });
      });
      badChip(g, "No respawn: stuck", 960, 540, { alpha: k });
    }
  } else {
    M.bg(g, "arena", t, { zoom: 1.03, drift: 8 }); dim(g, 0.5);
    const hover = v > 0.7 ? 0 : -1;
    robloxMenu(g, { hover, greyReset: true });
    const [cx, cy] = track(v, [[0, 1150, 600], [0.65, 900, 400]]);
    const nope = M.pulse(v, 1.0, 0.18); cursor(g, cx + Math.sin(v * 60) * 6 * nope, cy, 0, 1);
    goodChip(g, "Greyed out: no way to get stuck", 960, 760, { alpha: fade(v - 0.3) });
    chip(g, "or: a normal splat + respawn (D31)", 960, 822, { size: 24, fill: "rgba(12,14,30,0.85)", color: "#fff", align: "center", h: 42, alpha: fade(v - 0.8), line: M.hexA(LIME, 0.5) });
  }
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}
function segG15(g, t, u) { wiped(g, u, P.G15, () => g15Draw(g, t, u, false), () => g15Draw(g, t, u - P.G15, true)); }

// ---------- U9 respawn screen (split) ----------
const SPLAT_AT = 0.4;
const TILES = ["Ink AK", "Shotgun", "Sniper", "Pistol"];
function deathCard(g, cx, cy, s) {
  M.panel(g, cx - 320, cy - 150, 640, 300, { r: 26, fill: NAVY, line: C.enemy, lw: 8 });
  userFace(g, cx - 190, cy - 6, 80, 31);
  M.text(g, "SPLATTED BY", cx - 70, cy - 70, { size: 24, align: "left", color: DIM });
  M.text(g, "RedRover", cx - 70, cy - 14, { size: 52, align: "left" });
  M.text(g, `Respawn in ${s}`, cx - 70, cy + 54, { size: 30, align: "left", color: LIME });
}
function picker(g, cx, cy) {
  M.panel(g, cx - 430, cy - 165, 860, 330, { r: 26, fill: "rgba(20,24,48,0.97)", line: "rgba(255,255,255,0.25)", lw: 3 });
  M.text(g, "PICK YOUR LOADOUT", cx, cy - 122, { size: 32 });
  TILES.forEach((n, i) => {
    const x = cx + (i - 1.5) * 205, y = cy + 30;
    M.rrect(g, x - 92, y - 92, 184, 184, 18); g.fillStyle = i === 0 ? M.hexA(C.ally, 0.35) : "rgba(255,255,255,0.08)"; g.fill();
    if (i === 0) { g.lineWidth = 3; g.strokeStyle = C.ally; g.stroke(); }
    gunGlyph(g, x, y - 18, 2.2, "#fff");
    M.text(g, n, x, y + 58, { size: 24 });
  });
}
function u9Half(g, t, u, h0, today) {
  g.save(); g.beginPath(); g.rect(h0, 0, 960, H); g.clip();
  const im = M.img("arena"); if (im) { g.filter = "saturate(0.55) brightness(0.62)"; g.drawImage(im, h0 - 480 + Math.sin(t * 0.11) * 8, -20, 1920 * 1.04, 1080 * 1.04); g.filter = "none"; }
  g.fillStyle = "rgba(10,14,40,0.35)"; g.fillRect(h0, 0, 960, H);
  const ts = u - SPLAT_AT, pickAt = today ? 0.76 : 2.0, cx = h0 + 480;
  // timeline 0..3 s
  const x0 = h0 + 70, x1 = h0 + 890, ty = 196, px = (s) => M.lerp(x0, x1, M.clamp(s / 3, 0, 1));
  g.fillStyle = "rgba(255,255,255,0.25)"; g.fillRect(x0, ty - 2, x1 - x0, 4);
  for (let s = 0; s <= 3; s++) { g.fillRect(px(s) - 1, ty - 10, 3, 20); M.text(g, `${s} s`, px(s), ty + 32, { size: 22, color: DIM }); }
  M.dot(g, px(0), ty, 9, "#fff"); M.text(g, "card", px(0) + 4, ty - 30, { size: 22, align: "left" });
  M.dot(g, px(pickAt), ty, 11, today ? RED : LIME);
  M.text(g, `picker ${today ? "0.76 s" : "~2 s"}`, px(pickAt), ty - 30, { size: 22, color: today ? "#ffb0b0" : LIME });
  if (ts > 0) { g.fillStyle = "#fff"; g.fillRect(px(ts) - 2, ty - 18, 4, 36); }
  // death card, then the picker
  const lift = today ? 0 : M.ease.inOutSine(M.clamp((ts - 1.75) / 0.4, 0, 1));
  const cy = 450 - 50 * lift;
  if (ts >= 0) {
    const l = K.land(ts, K.Presets.Stamp, 1);
    g.save(); g.globalAlpha *= l.a; g.translate(cx, cy); g.scale(l.s, l.s); g.rotate(l.r * Math.PI / 180 * 0.3); g.translate(-cx, -cy);
    deathCard(g, cx, cy, Math.max(1, 3 - Math.floor(Math.max(0, ts)))); g.restore();
  }
  const pu = ts - pickAt;
  slideIn(g, pu, 0, 420, () => picker(g, cx, today ? 600 : 745), 0.38);
  if (today) badChip(g, "covers the card while it lands", cx, 850, { alpha: fade(pu - 0.3) * (pu > 0 ? 1 : 0) });
  else goodChip(g, "card first, then the picker", cx, 958, { alpha: fade(pu - 0.3) * (pu > 0 ? 1 : 0) });
  if (today) tag(g, "TODAY", 40, 112); else tag(g, "AFTER", 1880, 112, { align: "right" });
  g.restore();
}
function segU9(g, t, u) {
  u9Half(g, t, u, 0, true); u9Half(g, t, u, 960, false);
  g.fillStyle = "rgba(255,255,255,0.5)"; g.fillRect(958, 0, 4, H);
  const ts = Math.max(0, u - SPLAT_AT);
  chip(g, `${ts.toFixed(2)} s after the splat`, 960, 112, { size: 26, fill: "rgba(12,14,30,0.92)", color: "#fff", align: "center", h: 48, line: "rgba(255,255,255,0.3)" });
}

// ---------- G11 leave on pad + phone (HUD, blurred) ----------
function g11Draw(g, t, v, after) {
  M.bg(g, "hud", t, { blur: 7, dark: 0.55, zoom: 1.04, drift: 6 });
  const rows = [["Keyboard", kbGlyph], ["Gamepad", padGlyph], ["Phone", phoneGlyph]];
  rows.forEach(([name, glyph], i) => {
    const y = 330 + i * 165, k = fade(v - 0.1 - i * 0.12, 0.25); if (k <= 0) return;
    g.save(); g.globalAlpha *= k;
    M.panel(g, 100, y - 66, 760, 132, { r: 22, fill: NAVY });
    glyph(g, 180, y, 1); M.text(g, name, 250, y + 1, { size: 34, align: "left" });
    if (i === 0) { M.keycap(g, "L", 530, y - 3, { size: 56 }); M.text(g, "Lobby", 572, y + 1, { size: 30, align: "left" }); tick(g, 800, y, 26); }
    else if (!after) { M.text(g, "no way to leave", 480, y + 1, { size: 30, align: "left", color: "#ffb0b0" }); cross(g, 800, y, 26); }
    else if (i === 1) { // Start already opens Settings on a pad: no new button
      startBtn(g, 520, y - 2, 26, M.pulse(v, 0.2, 0.16)); M.text(g, "Start", 562, y - 14, { size: 30, align: "left" });
      M.text(g, "opens Settings", 563, y + 22, { size: 22, align: "left", color: DIM, font: M.BODY, weight: 800 }); tick(g, 800, y, 26); }
    else { // the touch HUD's SETTINGS button
      M.rrect(g, 494, y - 28, 56, 56, 14); g.fillStyle = "#fff"; g.fill(); gear(g, 522, y, 18); M.text(g, "SETTINGS", 566, y - 14, { size: 30, align: "left" });
      M.text(g, "touch button", 567, y + 22, { size: 22, align: "left", color: DIM, font: M.BODY, weight: 800 }); tick(g, 800, y, 26); }
    g.restore();
  });
  if (!after) {
    show(g, v - 0.7, undefined, 1390, 440, () => {
      M.panel(g, 1010, 330, 760, 220, { r: 24, fill: NAVY, line: M.hexA(RED, 0.7), lw: 3 });
      cross(g, 1066, 395, 22); M.text(g, "Leave the match: keyboard L only", 1104, 396, { size: 30, align: "left" });
      cross(g, 1066, 485, 22); M.text(g, "Scoreboard: keyboard TAB only", 1104, 486, { size: 30, align: "left" });
    });
  } else {
    const RW = [["Sensitivity", 0], ["Camera", 0], ["Volume", 0], ["SCOREBOARD", 1], ["LEAVE MATCH", 1]];
    show(g, v - 0.3, undefined, 1390, 520, () => {
      M.panel(g, 1010, 200, 760, 640, { r: 26, fill: NAVY, line: "rgba(255,255,255,0.2)" });
      M.text(g, "SETTINGS", 1390, 254, { size: 40 });
      const sel = v > 1.3 ? 4 : v > 1.0 ? 3 : -1;
      RW.forEach(([s, nw], i) => {
        const y = 340 + i * 96;
        M.rrect(g, 1050, y - 38, 680, 76, 16); g.fillStyle = sel === i ? M.hexA(LIME, 0.28) : nw ? "rgba(255,255,255,0.1)" : "rgba(255,255,255,0.05)"; g.fill();
        if (sel === i) { g.lineWidth = 3; g.strokeStyle = LIME; g.stroke(); }
        M.text(g, s, 1080, y + 1, { size: 32, align: "left", color: nw ? "#fff" : DIM });
        if (nw) chip(g, "NEW", 1700, y, { size: 22, fill: LIME, align: "right", h: 36, padX: 10 });
        else { g.fillStyle = "rgba(255,255,255,0.18)"; g.fillRect(1460, y - 3, 240, 6); M.dot(g, 1460 + 120 + i * 30, y, 12, "rgba(255,255,255,0.6)"); }
      });
      if (v > 1.65) { const p = M.pulse(v, 1.65, 0.2); M.ring(g, 1390, 724, 30 + 60 * p, { lw: 3, color: LIME, alpha: p }); }
    });
  }
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}
function segG11(g, t, u) { wiped(g, u, P.G11, () => g11Draw(g, t, u, false), () => g11Draw(g, t, u - P.G11, true)); }

// ---------- F4 smaller join download (chart) ----------
const TOTAL = 23449, DRAFTS = 17041, LIVE = TOTAL - DRAFTS;
function hatch(g, x, y, w, h, color) {
  g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip(); g.strokeStyle = color; g.lineWidth = 6;
  for (let i = -h; i < w + h; i += 18) { g.beginPath(); g.moveTo(x + i, y + h); g.lineTo(x + i + h, y); g.stroke(); }
  g.restore();
}
function barEnd(g, x, y, w, h, fill) { // square at the baseline, 4 px rounded data end
  if (w <= 0) return; const r = Math.min(4, w); g.beginPath(); g.moveTo(x, y); g.lineTo(x + w - r, y); g.arcTo(x + w, y, x + w, y + r, r); g.lineTo(x + w, y + h - r); g.arcTo(x + w, y + h, x + w - r, y + h, r); g.lineTo(x, y + h); g.closePath(); g.fillStyle = fill; g.fill();
}
function segF4(g, t, u) {
  M.bg(g, "lobby", t, { blur: 8, dark: 0.66, zoom: 1.05, drift: 6 });
  const k0 = fade(u, 0.3);
  M.text(g, "UI pieces every player downloads on join", 960, 200, { size: 44, alpha: k0, stroke: 8 });
  M.text(g, "the whole UI folder, parked Draft screens included, is copied to ReplicatedStorage", 960, 256, { size: 26, color: DIM, font: M.BODY, weight: 800, alpha: k0 });
  const X0 = 400, SCALE = 1100 / TOTAL, BH = 66;
  // TODAY row
  const y1 = 400, g1 = M.ease.outCubic(M.clamp((u - 0.3) / 0.8, 0, 1));
  tag(g, "TODAY", X0 - 30, y1 + BH / 2, { align: "right", alpha: k0 });
  const wl = LIVE * SCALE, wd = DRAFTS * SCALE, shown = (wl + 2 + wd) * g1;
  g.save(); g.beginPath(); g.rect(X0, y1 - 4, shown, BH + 8); g.clip();
  g.fillStyle = "#c9cfdf"; g.fillRect(X0, y1, wl, BH);
  barEnd(g, X0 + wl + 2, y1, wd, BH, M.hexA(RED, 0.85)); hatch(g, X0 + wl + 2, y1, wd - 4, BH, "rgba(255,255,255,0.14)");
  M.text(g, "6,408 live", X0 + wl / 2, y1 + BH / 2 + 1, { size: 26, color: C.ink });
  M.text(g, "17,041 parked drafts · 73 %", X0 + wl + 2 + wd / 2, y1 + BH / 2 + 1, { size: 30, color: "#fff", stroke: 6, strokeColor: "rgba(80,10,10,0.6)" });
  g.restore();
  M.text(g, "23,449", X0 + (wl + 2 + wd) * g1 + 20, y1 + BH / 2 + 1, { size: 36, align: "left", alpha: fade(u - 0.9) });
  // AFTER row
  const y2 = 580, pu = u - P.F4, g2 = M.ease.outCubic(M.clamp(pu / 0.5, 0, 1));
  if (pu > 0) {
    tag(g, "AFTER", X0 - 30, y2 + BH / 2, { align: "right", alpha: fade(pu, 0.2) });
    dashed(g, X0 + wl + 2, y2, wd, BH, 4, "rgba(255,255,255,0.45)", fade(pu - 0.3), 3);
    M.text(g, "drafts stay on the server (ServerStorage)", X0 + wl + 2 + wd / 2, y2 + BH / 2 + 1, { size: 26, color: DIM, alpha: fade(pu - 0.4) });
    barEnd(g, X0, y2, wl * g2, BH, LIME);
    M.text(g, "6,408", X0 + 14, y2 + BH / 2 + 1, { size: 30, align: "left", color: C.ink, alpha: fade(pu - 0.3) });
    goodChip(g, "73 % fewer UI pieces per join", 960, 740, { alpha: fade(pu - 0.6), size: 30, h: 54 });
    M.text(g, "Saves download and phone memory (not measured yet). It is not why the Studio join took ~26 s.", 960, 812, { size: 25, color: DIM, font: M.BODY, weight: 800, alpha: fade(pu - 0.9) });
  }
}

// ---------- F3 friends split for PvP ----------
const PEOPLE = [
  { n: "you", bot: 0, a: [0, 0], b: [0, 0] }, { n: "TideRunner", bot: 0, a: [0, 1], b: [0, 1] }, { n: "SplatQueen", bot: 0, a: [0, 2], b: [0, 2] },
  { n: "MossyMoss", bot: 0, a: [0, 3], b: [1, 0] }, { n: "n00dle", bot: 0, a: [0, 4], b: [1, 1] },
  { n: "Kelp", bot: 1, a: [1, 0], b: [0, 3] }, { n: "Coral", bot: 1, a: [1, 1], b: [0, 4] },
  { n: "Marlin", bot: 1, a: [1, 2], b: [1, 2] }, { n: "Wahoo", bot: 1, a: [1, 3], b: [1, 3] }, { n: "Squidge", bot: 1, a: [1, 4], b: [1, 4] },
];
const TEAMX = [250, 1030], TEAMCOL = [C.ally, C.enemy];
const rowPos = ([team, i]) => [TEAMX[team], 380 + i * 84];
function segF3(g, t, u) {
  M.bg(g, "arena", t, { blur: 8, dark: 0.6, zoom: 1.05, drift: 6 });
  const pu = u - P.F3, after = pu >= 0;
  M.text(g, "5 friends join a server together", 960, 128, { size: 42, stroke: 8, alpha: fade(u, 0.3) });
  [0, 1].forEach((team) => {
    const x = TEAMX[team];
    M.panel(g, x, 240, 640, 540, { r: 26, fill: NAVY, line: M.hexA(TEAMCOL[team], 0.7), lw: 3 });
    chip(g, team ? "BLUE TEAM" : "ORANGE TEAM", x + 30, 292, { size: 28, fill: TEAMCOL[team], color: team ? "#fff" : C.ink, h: 48, padX: 18 });
    const sum = after && pu > 1.0 ? (team ? "2 humans + 3 bots" : "3 humans + 2 bots") : (team ? "5 bots" : "5 humans");
    M.text(g, sum, x + 610, 293, { size: 28, align: "right", color: DIM });
  });
  // rows (movers drawn last so they pass over the panels)
  const order = PEOPLE.map((p, i) => i).sort((a, b) => (PEOPLE[a].a[0] !== PEOPLE[a].b[0]) - (PEOPLE[b].a[0] !== PEOPLE[b].b[0]));
  order.forEach((idx, j) => {
    const p = PEOPLE[idx], mover = p.a[0] !== p.b[0] || p.a[1] !== p.b[1];
    const st = 0.15 + (mover ? (idx % 5) * 0.08 : 0), k = M.ease.inOutSine(M.clamp((pu - st) / 0.75, 0, 1));
    const [ax, ay] = rowPos(p.a), [bx, by] = rowPos(p.b);
    const x = M.lerp(ax, bx, k), y = M.lerp(ay, by, k) - (mover ? Math.sin(Math.PI * k) * 70 : 0);
    const team = k < 0.5 ? p.a[0] : p.b[0];
    g.save(); g.globalAlpha *= fade(u - 0.1 - j * 0.03, 0.2);
    if (mover && k > 0 && k < 1) { g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 20; }
    M.rrect(g, x + 20, y - 34, 600, 68, 16); g.fillStyle = M.hexA(TEAMCOL[team], p.bot ? 0.14 : 0.3); g.fill(); g.shadowBlur = 0;
    if (p.bot) botFace(g, x + 62, y, 25); else userFace(g, x + 62, y, 25, 7 + idx * 5);
    M.text(g, p.n, x + 104, y + 1, { size: 30, align: "left" });
    if (p.bot) chip(g, "BOT", x + 116 + tw(g, p.n, 30), y, { size: 22, fill: "#dfe5f5", color: "#2a3150", padX: 9, h: 32 });
    else chip(g, "friend", x + 600, y, { size: 22, fill: "rgba(255,255,255,0.15)", color: "#fff", padX: 10, h: 32, align: "right" });
    g.restore();
  });
  if (!after) badChip(g, "all 5 humans on one side, against 5 bots", 960, 850, { alpha: fade(u - 0.8) });
  else {
    goodChip(g, "humans split evenly, bots fill", 960, 850, { alpha: fade(pu - 1.0) });
  }
  chip(g, "tester servers only · friends-first stays everywhere else (D7)", 960, 194, { size: 22, fill: "rgba(12,14,30,0.85)", color: "#fff", align: "center", h: 36, alpha: after ? fade(pu - 1.3) : 0, line: M.hexA(LIME, 0.5) });
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}

// ---------- F13 true tips (loading screen) ----------
function loadingBg(g, t) {
  const lg = g.createLinearGradient(0, 0, 0, H); lg.addColorStop(0, "#1b2150"); lg.addColorStop(1, "#0a0d24"); g.fillStyle = lg; g.fillRect(0, 0, W, H);
  M.inkSplat(g, 120, 140, 230, C.ally, { seed: 21, alpha: 0.16, drops: 4, gloss: false, rot: t * 0.02 });
  M.inkSplat(g, 1830, 960, 260, C.enemy, { seed: 22, alpha: 0.22, drops: 4, gloss: false, rot: -t * 0.02 });
  M.text(g, "INKWAVE", 960, 230, { size: 96, stroke: 12, strokeColor: "rgba(0,0,0,0.35)" });
}
function f13Draw(g, t, u, v, after) {
  loadingBg(g, t);
  M.panel(g, 360, 400, 1200, 200, { r: 30, fill: "rgba(12,14,30,0.9)", line: "rgba(255,255,255,0.2)", lw: 3 });
  chip(g, "TIP", 400, 400, { size: 26, fill: after ? LIME : GREY, h: 44, padX: 18 });
  if (!after) {
    const s = "Your special charges as you ink.", w = tw(g, s, 46);
    M.text(g, s, 960, 502, { size: 46 });
    const k = M.ease.outCubic(fade(v - 0.85, 0.35));
    if (k > 0) { g.fillStyle = RED; g.fillRect(960 - w / 2 - 10, 498, (w + 20) * k, 7); }
    badChip(g, "not true now: specials unlock on a timer", 960, 664, { alpha: fade(v - 1.1) });
  } else {
    const s = "Your special is ready every 30 s", w = tw(g, s, 46) + 90, x0 = 960 - w / 2;
    M.keycap(g, "X", x0 + 30, 497, { size: 60 });
    M.text(g, s, x0 + 90, 502, { size: 46, align: "left" });
    goodChip(g, "true for the test build (D10: 30 s)", 960, 664, { alpha: fade(v - 0.35) });
    M.text(g, "Also fixed: the '4v4' mode labels and the Pistol / Burst Rifle blurbs", 960, 736, { size: 26, color: DIM, font: M.BODY, weight: 800, alpha: fade(v - 0.8) });
  }
  // loading bar
  const p = M.clamp(0.35 + u * 0.1, 0, 1);
  M.rrect(g, 560, 846, 800, 26, 13); g.fillStyle = "rgba(255,255,255,0.12)"; g.fill();
  M.rrect(g, 560, 846, 800 * p, 26, 13); g.fillStyle = C.ally; g.fill();
  M.text(g, `Loading… ${Math.round(p * 100)} %`, 960, 806, { size: 26, color: DIM });
  tag(g, after ? "AFTER" : "TODAY", 40, 165);
}
function segF13(g, t, u) { wiped(g, u, P.F13, () => f13Draw(g, t, u, u, false), () => f13Draw(g, t, u, u - P.F13, true)); }

// ---------- END recap ----------
function segEnd(g, t, u) {
  M.bg(g, "hud", t, { blur: 8, dark: 0.66, zoom: 1.05, drift: 6 });
  const k0 = fade(u, 0.3);
  M.text(g, "FIXES TESTERS WOULD HIT", 960, 170, { size: 62, alpha: k0, stroke: 10 });
  M.text(g, "10 fixes in this mock-up · today → after the fix", 960, 232, { size: 28, color: DIM, font: M.BODY, weight: 800, alpha: k0 });
  ITEMS.forEach((it, i) => {
    const col = i % 2, row = Math.floor(i / 2), x = 200 + col * 780, y = 290 + row * 104;
    const k = fade(u - 0.1 - i * 0.05, 0.25); if (k <= 0) return;
    g.save(); g.globalAlpha *= k; g.translate(0, (1 - M.ease.outCubic(k)) * 18);
    M.panel(g, x, y, 740, 86, { r: 20, fill: NAVY, line: M.hexA(C.cat.FIX, 0.5), lw: 2 });
    M.rrect(g, x + 18, y + 21, 100, 44, 12); g.fillStyle = C.cat.FIX; g.fill(); M.text(g, it.id, x + 68, y + 44, { size: 26, color: C.ink });
    M.text(g, it.short || it.title, x + 140, y + 44, { size: 30, align: "left", maxW: 580 });
    tick(g, x + 700, y + 43, 18, LIME);
    g.restore();
  });
  M.text(g, "Mock-up only: placeholder art and sound, nothing is built yet", 960, 840, { size: 26, color: "rgba(255,255,255,0.8)", font: M.BODY, weight: 800, alpha: fade(u - 0.7, 0.3) });
}

// ---------- scene ----------
const DRAW = { G1: segG1, F2: segF2, F1: segF1, G4: segG4, G15: segG15, U9: segU9, G11: segG11, F4: segF4, F3: segF3, F13: segF13, END: segEnd };
const ORDER = Object.keys(SEG);
const segAt = (t) => { let id = ORDER[0]; for (const k of ORDER) if (t >= SEG[k][0]) id = k; return id; };
// MOCK-UP pill: drawn below bg_hud's roster while the roster is on screen (F2 zooms the roster down, so lower there);
// it fades out and back in across a cut where it moves
const BADGE_Y = { F2: 215, G4: 178 };
const badgeY = (id) => BADGE_Y[id] || 42;
function badge(g, t, id) {
  let a = 1;
  ORDER.slice(1).forEach((k, i) => { const d = Math.abs(t - SEG[k][0]); if (d < 0.2 && badgeY(k) !== badgeY(ORDER[i])) a = Math.min(a, d / 0.2); });
  if (a <= 0) return;
  g.save(); g.globalAlpha *= a; g.translate(0, badgeY(id) - 42); M.mockBadge(g, "FIX"); g.restore();
}
// caption card with its own x / width / fill (same look as M.label); G4 uses it to cover the HP bar fully and stop short of the X slot
function capCard(g, t, { a, b, id, cat, title, line }, { x: X = 60, w = 820, fill = "rgba(12,14,30,0.88)" } = {}) {
  if (t < a - 0.01 || t > b + 0.35) return;
  const inU = M.ease.outBack(M.clamp((t - a) / 0.35, 0, 1), 1.2), outU = M.u01(t, b, b + 0.3), al = (1 - outU) * M.clamp((t - a) / 0.15, 0, 1);
  const col = C.cat[cat] || "#fff", h = line ? 118 : 78, x = X - (1 - inU) * 80, y = H - 60 - h;
  g.save(); g.globalAlpha = al;
  M.panel(g, x, y, w, h, { r: 20, fill, line: M.hexA(col, 0.65), lw: 3 });
  M.rrect(g, x + 18, y + 18, 120, 42, 12); g.fillStyle = col; g.fill();
  M.text(g, `${cat} ${id}`, x + 78, y + 40, { size: 24, color: C.ink });
  M.text(g, title, x + 156, y + 40, { size: 34, align: "left", maxW: w - 176 });
  if (line) M.text(g, line, x + 22, y + 88, { size: 24, align: "left", color: "rgba(255,255,255,0.86)", font: M.BODY, weight: 700, maxW: w - 44 });
  g.restore();
}
// F2 / G11 have long lines and free room to the right, so their cards are wider instead of squeezing the text
const CAP_BOX = { F2: { w: 900 }, G4: { x: 10, w: 752, fill: "rgba(12,14,30,0.97)" }, G11: { w: 1000 } };
M.scene("fixes", DUR, (t, g, o) => {
  const id = segAt(t);
  DRAW[id](g, t, Math.max(0, t - SEG[id][0]));
  for (const k of ORDER.slice(1)) { const b = SEG[k][0], d = Math.abs(t - b); if (d < 0.2) dim(g, 0.85 * (1 - d / 0.2)); }
  badge(g, t, id);
  M.captions(g, t, CAPS.filter((c) => !CAP_BOX[c.id]), o.captions);
  if (o.captions) for (const c of CAPS) if (CAP_BOX[c.id]) capCard(g, t, c, CAP_BOX[c.id]);
  M.titleCard(g, t, { cat: "FIX", title: "Fixes testers would hit", sub: "Today → after the fix" });
}, {
  cues: [
    // light music bed (8 s loop; the last pass ends on a held chord)
    ...[0.3, 8.3, 16.3, 24.3, 32.3, 40.3].map((tt) => ({ t: tt, name: "fixes_bed", gain: 0.2 })),
    { t: 48.3, name: "fixes_bed_end", gain: 0.2 },
    { t: 0.4, name: "ui_notify", gain: 0.45 },
    // G1
    { t: at("G1", 0.9), name: "ui_click", gain: 0.45, pan: 0.5 }, { t: at("G1", 1.0), name: "ui_error", gain: 0.6 },
    { t: at("G1", P.G1), name: "fixes_wipe", gain: 0.3 }, { t: at("G1", P.G1 + 0.3), name: "ui_confirm", gain: 0.65 },
    // F2
    { t: at("F2", 0.5), name: "ui_error", gain: 0.55 },
    { t: at("F2", P.F2), name: "fixes_wipe", gain: 0.3 }, { t: at("F2", P.F2 + 0.1), name: "ui_panel_open", gain: 0.5 },
    { t: at("F2", P.F2 + 0.3), name: "footstep_ink", gain: 0.5 }, { t: at("F2", P.F2 + 0.95), name: "score_pop", gain: 0.5, pan: 0.5 },
    // F1
    { t: at("F1", 0.5), name: "ui_click", gain: 0.35, pan: 0.2 }, { t: at("F1", 1.0), name: "grenade_throw", gain: 0.7, pan: 0.3 },
    { t: at("F1", 1.48), name: "ui_error", gain: 0.6, pan: 0.3 },
    { t: at("F1", P.F1), name: "fixes_wipe", gain: 0.3 }, { t: at("F1", P.F1 + 0.5), name: "ability_denied", gain: 0.8 },
    // G4
    { t: at("G4", 0.35), name: "ui_error", gain: 0.6 }, { t: at("G4", 1.25), name: "ui_error", gain: 0.35, pan: 0.3 },
    { t: at("G4", P.G4), name: "fixes_wipe", gain: 0.3 }, { t: at("G4", P.G4 + 0.3), name: "ui_confirm", gain: 0.65 },
    // G15
    { t: at("G15", 0.15), name: "ui_panel_open", gain: 0.45 }, { t: at("G15", 0.9), name: "ui_click", gain: 0.45 },
    { t: at("G15", 1.05), name: "death_splat", gain: 0.45 }, { t: at("G15", 1.5), name: "ui_error", gain: 0.6 },
    { t: at("G15", P.G15), name: "fixes_wipe", gain: 0.3 }, { t: at("G15", P.G15 + 0.3), name: "ui_confirm", gain: 0.65 },
    // U9 (left half TODAY, right half AFTER)
    { t: at("U9", SPLAT_AT), name: "death_splat", gain: 0.45 },
    { t: at("U9", SPLAT_AT + 0.76), name: "ui_error", gain: 0.6, pan: -0.6 },
    { t: at("U9", SPLAT_AT + 2.0), name: "ui_confirm", gain: 0.65, pan: 0.6 },
    // G11
    { t: at("G11", 0.7), name: "ui_error", gain: 0.55 },
    { t: at("G11", P.G11), name: "fixes_wipe", gain: 0.3 }, { t: at("G11", P.G11 + 0.3), name: "ui_confirm", gain: 0.65 },
    { t: at("G11", P.G11 + 1.65), name: "ui_click", gain: 0.45 },
    // F4
    { t: at("F4", 0.95), name: "ui_error", gain: 0.55 }, { t: at("F4", P.F4 + 0.55), name: "ui_confirm", gain: 0.65 },
    // F3
    { t: at("F3", 0.8), name: "ui_error", gain: 0.55 }, { t: at("F3", P.F3 + 0.2), name: "fixes_wipe", gain: 0.25 },
    { t: at("F3", P.F3 + 1.0), name: "ui_confirm", gain: 0.65 },
    // F13
    { t: at("F13", 0.85), name: "ui_error", gain: 0.55 },
    { t: at("F13", P.F13), name: "fixes_wipe", gain: 0.3 }, { t: at("F13", P.F13 + 0.3), name: "ui_confirm", gain: 0.65 },
    // end
    { t: at("END", 0.1), name: "ui_notify", gain: 0.5 },
  ],
});
