// "tools" — Tester tools mock-up (UI): report a bug, build line, post-match rating, known issues card, BOT tags,
// leave/scoreboard on pad + touch, connection notices, nothing paid / nothing fake, admin playtest page.
// Every frame is a pure function of t. HUD pieces drawn over bg_hud use the HUD's lime (yours) / pink (theirs).
import * as M from "../mk.js";
const K = M.K, C = M.C, W = M.W, H = M.H;
M.boot({ art: { hud: "../art/bg_hud.jpg", lobby: "../art/bg_lobby.jpg", arena: "../art/bg_arena1.jpg" } });

const LIME = C.lime, PINK = C.pink, GOLD = C.gold, RED = C.red, GREY = "#9aa0b3";
const NAVY = "rgba(16,18,36,0.94)", ROW = "rgba(255,255,255,0.06)", DIM = "rgba(255,255,255,0.62)";

// ---------- timeline ----------
const SEG = {
  G7: [2.55, 8.9], U13: [8.9, 12.9], U16: [12.9, 17.3], U17: [17.3, 21.9], U8: [21.9, 27.3],
  G11: [27.3, 32.1], U15: [32.1, 36.5], G4: [36.5, 42.5], U19: [42.5, 48.3], END: [48.3, 50.6],
};
const DUR = 50.6;
const ITEMS = [
  { id: "G7", title: "Report a bug", line: "F8, Settings or a lobby button; the logs attach themselves" },
  { id: "U13", title: "Build line", line: "Build, server, match, FPS and ping on one line; no country" },
  { id: "U16", title: "Post-match rating", line: "One tap on the results screen: how was that match?" },
  { id: "U17", title: "Known issues & what's new", line: "A lobby card: what is broken, what got fixed" },
  { id: "U8", title: "BOT tags", line: "A BOT chip everywhere; realistic looks stay, friends' faces off" },
  { id: "G11", short: "Pad & touch: leave, score", title: "Leave & scoreboard on pad and touch", line: "Start opens Settings: SCOREBOARD and LEAVE MATCH rows" },
  { id: "U15", title: "Connection notices", line: "Lag and input limits are told, not silent (G12 test mode)" },
  { id: "G4", title: "Nothing paid, nothing fake", line: "No Robux card, Z SOON slot hidden; lobby plates as designed" },
  { id: "U19", title: "Admin playtest page", line: "Feedback inbox, FPS / ping, server health, kill switches" },
];
const CAPS = ITEMS.map((it) => ({ ...it, cat: "UI", a: SEG[it.id][0] + 0.25, b: SEG[it.id][1] - 0.3 }));

// ---------- small helpers ----------
const at = (id, u) => SEG[id][0] + u;
function hud(g) { const im = M.img("hud"); if (im) g.drawImage(im, 0, 0, W, H); }
function hudPatch(g, sx, sy, w, h, dx, dy) { const im = M.img("hud"); if (im) g.drawImage(im, sx, sy, w, h, dx, dy, w, h); }
function dim(g, a) { if (a <= 0) return; g.fillStyle = `rgba(6,8,20,${a})`; g.fillRect(0, 0, W, H); }
function tw(g, s, size, font = M.FONT, weight = "") { g.save(); g.font = `${weight} ${size}px ${font}`; const w = g.measureText(s).width; g.restore(); return w; }
function chip(g, s, x, y, { size = 22, fill = "#fff", color = C.ink, padX = 10, h, align = "left", alpha = 1, font = M.FONT, line } = {}) {
  const w = tw(g, s, size, font) + padX * 2, hh = h || size + 12;
  const x0 = align === "center" ? x - w / 2 : align === "right" ? x - w : x;
  if (alpha <= 0) return w;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - hh / 2, w, hh, hh * 0.3); g.fillStyle = fill; g.fill();
  if (line) { g.lineWidth = 2; g.strokeStyle = line; g.stroke(); }
  M.text(g, s, x0 + w / 2, y + 1, { size, color, font }); g.restore(); return w;
}
const botChip = (g, x, y, o = {}) => chip(g, "BOT", x, y, { size: 22, fill: "#dfe5f5", color: "#2a3150", padX: 8, h: 30, ...o });
function stateTag(g, kind, x, y, alpha = 1) {
  const today = kind === "TODAY";
  chip(g, kind, x, y, { size: 30, fill: today ? GREY : LIME, color: C.ink, padX: 18, h: 50, alpha });
}
// appear with the Panel splat-on (full speed), optional close after uOut
function show(g, u, uOut, cx, cy, fn, preset = K.Presets.Panel) {
  if (u < 0) return;
  const l = K.land(u, preset, 1); let s = l.s, a = l.a;
  if (uOut !== undefined && uOut >= 0) { const k = M.clamp(uOut / 0.22, 0, 1); if (k >= 1) return; s *= 1 - 0.12 * k; a *= 1 - k; }
  g.save(); g.globalAlpha *= a; g.translate(cx, cy); g.scale(s, s); g.translate(-cx, -cy); fn(); g.restore();
}
function slideIn(g, u, dx, dy, fn, dur = 0.35) {
  if (u < 0) return; const k = M.ease.outCubic(M.clamp(u / dur, 0, 1));
  g.save(); g.globalAlpha *= M.clamp(u / (dur * 0.5), 0, 1); g.translate((1 - k) * dx, (1 - k) * dy); fn(); g.restore();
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
  g.save(); g.globalAlpha *= alpha; g.translate(x, y); const s = 1.25 * (1 - 0.12 * press); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 34); g.lineTo(9, 26); g.lineTo(15, 40); g.lineTo(21, 37); g.lineTo(15, 24); g.lineTo(27, 24); g.closePath();
  g.shadowColor = "rgba(0,0,0,0.5)"; g.shadowBlur = 6; g.fillStyle = "#fff"; g.fill(); g.shadowBlur = 0; g.lineWidth = 2.5; g.strokeStyle = C.ink; g.stroke();
  g.restore();
  if (press > 0) M.ring(g, x, y, 14 + 18 * (1 - press), { lw: 3, color: "#fff", alpha: press * 0.8 });
}
const clicks = (u, list) => Math.max(0, ...list.map((c) => M.pulse(u, c, 0.16)));
function check(g, x, y, k, size = 30) {
  M.rrect(g, x - size / 2, y - size / 2, size, size, 7); g.fillStyle = k > 0 ? LIME : "rgba(255,255,255,0.08)"; g.fill();
  g.lineWidth = 2; g.strokeStyle = k > 0 ? LIME : "rgba(255,255,255,0.4)"; g.stroke();
  if (k > 0) { g.save(); g.strokeStyle = C.ink; g.lineWidth = 4; g.lineCap = "round"; g.lineJoin = "round"; g.beginPath();
    const p = [[x - size * 0.27, y + size * 0.02], [x - size * 0.07, y + size * 0.22], [x + size * 0.28, y - size * 0.2]];
    g.moveTo(p[0][0], p[0][1]); const kk = M.clamp(k * 2, 0, 1); g.lineTo(M.lerp(p[0][0], p[1][0], kk), M.lerp(p[0][1], p[1][1], kk));
    if (k > 0.5) { const k2 = (k - 0.5) * 2; g.lineTo(M.lerp(p[1][0], p[2][0], k2), M.lerp(p[1][1], p[2][1], k2)); }
    g.stroke(); g.restore(); }
}
function tick(g, x, y, r, color = LIME, ink = C.ink) {
  M.dot(g, x, y, r, color); g.save(); g.strokeStyle = ink; g.lineWidth = r * 0.28; g.lineCap = "round"; g.lineJoin = "round";
  g.beginPath(); g.moveTo(x - r * 0.45, y + r * 0.02); g.lineTo(x - r * 0.1, y + r * 0.38); g.lineTo(x + r * 0.48, y - r * 0.35); g.stroke(); g.restore();
}
function toggle(g, x, y, k) { // k 0 = off, 1 = on; (x, y) = left-middle
  M.rrect(g, x, y - 18, 70, 36, 18); g.fillStyle = k > 0.5 ? LIME : "rgba(255,255,255,0.18)"; g.fill();
  M.dot(g, x + 18 + 34 * k, y, 14, "#fff");
}
function padBtn(g, letter, x, y, r = 22, { fill = "#fff", ink = C.ink, alpha = 1 } = {}) {
  g.save(); g.globalAlpha *= alpha; M.dot(g, x, y + 4, r, "rgba(0,0,0,0.45)"); M.dot(g, x, y, r, fill);
  M.text(g, letter, x, y + 1, { size: r * 1.15, color: ink }); g.restore();
}
function gunGlyph(g, x, y, s = 1, color = "#fff") {
  g.save(); g.translate(x, y); g.scale(s, s); g.fillStyle = color;
  M.rrect(g, -22, -8, 34, 12, 3); g.fill(); g.fillRect(10, -6, 14, 6); M.rrect(g, -14, 2, 9, 14, 2); g.fill(); M.rrect(g, -26, -10, 8, 16, 2); g.fill();
  g.restore();
}
// bots wear realistic, random avatars like real players (owner's 10-03 request); only the BOT chip marks them
function userFace(g, x, y, r, seed) {
  const R = M.rand(seed); const bgs = ["#8fd3ff", "#ffd58f", "#c7b6ff", "#9ff0c4", "#ffb3c8"], skins = ["#f2c9a0", "#d79a6a", "#9a6440", "#ffe0bd"], hairs = ["#2b1d14", "#8a3b1a", "#e8c25a", "#1d1f2e", "#c0392b"];
  const bgc = bgs[Math.floor(R() * bgs.length)], skin = skins[Math.floor(R() * skins.length)], hair = hairs[Math.floor(R() * hairs.length)];
  g.save(); g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.clip(); g.fillStyle = bgc; g.fillRect(x - r, y - r, r * 2, r * 2);
  M.rrect(g, x - r * 0.5, y - r * 0.5, r, r * 1.05, r * 0.3); g.fillStyle = skin; g.fill();
  M.rrect(g, x - r * 0.56, y - r * 0.62, r * 1.12, r * 0.42, r * 0.2); g.fillStyle = hair; g.fill();
  M.dot(g, x - r * 0.2, y + r * 0.05, r * 0.08, "#222"); M.dot(g, x + r * 0.2, y + r * 0.05, r * 0.08, "#222");
  M.rrect(g, x - r * 0.9, y + r * 0.62, r * 1.8, r, r * 0.3); g.fillStyle = "#3a3d52"; g.fill();
  g.restore();
}
function avatar(g, x, y, r, seed) { M.dot(g, x, y, r + 3, "#fff"); userFace(g, x, y, r, seed); }
// a real roster headshot cropped from the live HUD still (r0 = its radius there), drawn at radius r
function hudHeadshot(g, sx, sy, x, y, r, r0 = 25) {
  const im = M.img("hud"); M.dot(g, x, y, r + 3, "#fff");
  g.save(); g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.clip(); g.fillStyle = "#3a3d52"; g.fillRect(x - r, y - r, r * 2, r * 2);
  if (im) g.drawImage(im, sx - r0, sy - r0, r0 * 2, r0 * 2, x - r, y - r, r * 2, r * 2); g.restore();
}
function signal(g, x, y, lit, color) { // 4 bars, (x, y) bottom-left
  for (let i = 0; i < 4; i++) { const h = 12 + i * 10; M.rrect(g, x + i * 13, y - h, 9, h, 3); g.fillStyle = i < lit ? color : "rgba(255,255,255,0.22)"; g.fill(); }
}
// a line of tokens: [{s, color, chip, strike}] — returns positions
function tokens(g, toks, x, y, size, { align = "center", alpha = 1, stroke = 0 } = {}) {
  g.save(); g.font = `${size}px ${M.FONT}`; const pad = size * 0.32;
  const ws = toks.map((k) => g.measureText(k.s).width + (k.chip ? pad * 2 : 0)); g.restore();
  const total = ws.reduce((a, b) => a + b, 0); let cx = align === "center" ? x - total / 2 : x; const pos = [];
  g.save(); g.globalAlpha *= alpha;
  toks.forEach((k, i) => {
    if (k.chip) { M.rrect(g, cx + 2, y - size * 0.64, ws[i] - 4, size * 1.28, size * 0.32); g.fillStyle = k.chip; g.fill(); M.text(g, k.s, cx + ws[i] / 2, y + 1, { size, color: k.color || C.ink }); }
    else M.text(g, k.s, cx, y, { size, align: "left", color: k.color || "#fff", stroke });
    pos.push([cx, ws[i]]); cx += ws[i];
  });
  g.restore(); return { x0: x - (align === "center" ? total / 2 : 0), w: total, pos };
}
function spotlight(g, a, x, y, w, h, r = 14) {
  if (a <= 0) return; g.save(); g.beginPath(); g.rect(0, 0, W, H); g.roundRect(x, y, w, h, r);
  g.fillStyle = `rgba(6,8,20,${a})`; g.fill("evenodd"); g.restore();
}
function dashed(g, x, y, w, h, r, color, alpha = 1, lw = 3) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha; g.setLineDash([12, 9]); M.rrect(g, x, y, w, h, r); g.lineWidth = lw; g.strokeStyle = color; g.stroke(); g.restore();
}
function sectionTitle(g, s, x, y, color = DIM, size = 24) { M.text(g, s, x, y, { size, align: "left", color }); }

function where(g, s, alpha = 1) { chip(g, s, 252, 42, { size: 22, fill: "rgba(12,14,30,0.72)", color: "#fff", padX: 14, h: 36, alpha, line: "rgba(255,255,255,0.2)" }); }
function measureToks(g, toks, size) { g.save(); g.font = `${size}px ${M.FONT}`; const pad = size * 0.32; const ws = toks.map((k) => g.measureText(k.s).width + (k.chip ? pad * 2 : 0)); g.restore(); return ws.reduce((a, b) => a + b, 0); }
// the planned HUD build line (U13), also used in U15
function buildToks(ping = 42, pingCol = LIME, fps = 58) {
  return [{ s: "v938" }, { s: "  ·  " , color: DIM }, { s: "PLAYTEST", chip: LIME }, { s: "  ·  srv a1b2c3  ·  match 0417  ·  ", color: "#fff" },
    { s: `${fps} FPS`, color: LIME }, { s: "  ·  ", color: DIM }, { s: `${ping} ms`, color: pingCol }];
}
function newBuildLine(g, ping, pingCol, alpha = 1) {
  const toks = buildToks(ping, pingCol), w = measureToks(g, toks, 22);
  g.save(); g.globalAlpha *= alpha; M.rrect(g, 960 - w / 2 - 18, 1034, w + 36, 40, 12); g.fillStyle = "rgba(8,10,28,0.88)"; g.fill(); g.restore();
  return tokens(g, toks, 960, 1055, 22, { alpha });
}

// ---------- scoreboard (U8, G11) ----------
const TEAM_Y = [["TideRunner", 9], ["SplatQueen", 7], ["MossyMoss", 5], ["n00dle", 4], ["Kelp", 3, 1], ["Squidge", 1, 1]];
const TEAM_T = [["RedRover", 8], ["pixelpaw", 6], ["Wavebreaker", 6], ["Coral", 4, 1], ["Marlin", 2, 1], ["Wahoo", 0, 1]];
function board(g, cx, cy, s, u, alpha = 1) {
  if (u < 0) return;
  show(g, u, undefined, cx, cy, () => {
    g.save(); g.globalAlpha *= alpha; g.translate(cx, cy); g.scale(s, s);
    M.panel(g, -560, -255, 1120, 510, { r: 26, fill: NAVY, line: "rgba(255,255,255,0.16)", lw: 2 });
    M.text(g, "SCOREBOARD", 0, -212, { size: 36 });
    [[TEAM_Y, -540, "YOUR TEAM", LIME, 11], [TEAM_T, 20, "THEIR TEAM", PINK, 31]].forEach(([team, x0, title, col, seed]) => {
      M.rrect(g, x0, -180, 520, 44, 12); g.fillStyle = M.hexA(col, 0.22); g.fill();
      M.text(g, title, x0 + 20, -157, { size: 26, align: "left", color: col });
      M.text(g, "SPLATS", x0 + 500, -157, { size: 22, align: "right", color: DIM });
      team.forEach(([name, sc, bot], i) => {
        const y = -100 + i * 58, ri = M.clamp((u - 0.15 - i * 0.05) / 0.2, 0, 1); if (ri <= 0) return;
        g.save(); g.globalAlpha *= ri;
        M.rrect(g, x0, y - 25, 520, 50, 12); g.fillStyle = i % 2 ? "rgba(255,255,255,0.03)" : ROW; g.fill();
        avatar(g, x0 + 34, y, 19, seed + i * 7);
        M.text(g, name, x0 + 66, y + 1, { size: 26, align: "left" });
        if (bot) botChip(g, x0 + 74 + tw(g, name, 26), y);
        M.text(g, String(sc), x0 + 496, y + 1, { size: 28, align: "right", color: col });
        g.restore();
      });
    });
    g.restore();
  });
}

// ---------- G7 report a bug ----------
const CHIPS = ["Bug", "Feel", "Balance", "UI", "Other"];
const TYPED = "grenade vanished when I pressed G";
const ATTACH = ["Last 30 s of events", "FPS", "Ping", "Device", "Server code"];
function segReport(g, t, u) {
  hud(g);
  if (u < 0) return;
  const closeU = u - 4.75;
  dim(g, 0.55 * M.clamp((u - 0.25) / 0.25, 0, 1) * (closeU > 0 ? 1 - M.clamp(closeU / 0.3, 0, 1) : 1));
  // how it opens
  const stripA = M.clamp(u / 0.2, 0, 1) * (closeU > 0 ? 1 - M.clamp(closeU / 0.25, 0, 1) : 1);
  if (stripA > 0) {
    g.save(); g.globalAlpha *= stripA;
    M.panel(g, 470, 108, 980, 64, { r: 20, fill: NAVY, line: "rgba(255,255,255,0.16)" });
    M.keycap(g, "F8", 506, 140, { size: 52, pressed: M.pulse(u, 0.15, 0.25) });
    M.text(g, "Report a bug", 546, 142, { size: 28, align: "left", stroke: 6 });
    M.text(g, "also in Settings  ·  and a REPORT button in the lobby", 748, 142, { size: 24, align: "left", color: "rgba(255,255,255,0.85)", font: M.BODY, weight: 800, stroke: 5 });
    g.restore();
  }
  // the form
  const X0 = 470, Y0 = 190, FW = 980, FH = 660;
  show(g, u - 0.3, closeU, 960, 520, () => {
    M.panel(g, X0, Y0, FW, FH, { r: 28, fill: NAVY, line: "rgba(255,255,255,0.18)", lw: 2 });
    M.text(g, "REPORT A BUG", X0 + 50, Y0 + 48, { size: 44, align: "left" });
    M.keycap(g, "Esc", X0 + FW - 150, Y0 + 46, { size: 44 });
    M.text(g, "Close", X0 + FW - 116, Y0 + 50, { size: 24, align: "left", color: DIM });
    g.fillStyle = "rgba(255,255,255,0.1)"; g.fillRect(X0 + 40, Y0 + 92, FW - 80, 2);
    // category chips
    sectionTitle(g, "What kind of problem?", X0 + 50, Y0 + 128);
    let cx = X0 + 50; const picked = u > 0.95;
    CHIPS.forEach((c, i) => {
      const on = picked && i === 0; const sc = on ? K.punch(u - 0.95, 1.1, 1) : 1; const w = tw(g, c, 28) + 44;
      g.save(); g.translate(cx + w / 2, Y0 + 178); g.scale(sc, sc);
      chip(g, c, 0, 0, { size: 28, fill: on ? LIME : "rgba(255,255,255,0.08)", color: on ? C.ink : "#fff", padX: 22, h: 52, align: "center", line: on ? null : "rgba(255,255,255,0.25)" });
      g.restore(); cx += w + 16;
    });
    // rating 1-5
    sectionTitle(g, "How bad was it?  1 = tiny, 5 = can't play", X0 + 50, Y0 + 240);
    const rated = u > 1.4;
    for (let i = 0; i < 5; i++) {
      const x = X0 + 80 + i * 78, y = Y0 + 292, on = rated && i === 3; const sc = on ? K.punch(u - 1.4, 1.15, 1) : 1;
      M.dot(g, x, y, 28 * sc, on ? PINK : "rgba(255,255,255,0.08)");
      if (!on) M.ring(g, x, y, 28, { lw: 2, color: "rgba(255,255,255,0.3)" });
      M.text(g, String(i + 1), x, y + 1, { size: 28, color: on ? "#fff" : "#fff" });
    }
    // text box
    sectionTitle(g, "What happened?", X0 + 50, Y0 + 362);
    M.panel(g, X0 + 50, Y0 + 388, FW - 100, 78, { r: 14, fill: "rgba(255,255,255,0.07)", line: u > 1.7 ? M.hexA(LIME, 0.8) : "rgba(255,255,255,0.25)", lw: 2 });
    const n = Math.floor(M.clamp((u - 1.8) / 1.6, 0, 1) * TYPED.length), typed = TYPED.slice(0, n);
    if (n === 0 && u < 1.8) M.text(g, "Tell us what you saw…", X0 + 74, Y0 + 428, { size: 28, align: "left", color: "rgba(255,255,255,0.35)", font: M.BODY, weight: 700 });
    M.text(g, typed, X0 + 74, Y0 + 428, { size: 30, align: "left", font: M.BODY, weight: 800 });
    if (u > 1.65 && u < 4.4 && Math.floor(u * 3) % 2 === 0) { const cw = tw(g, typed, 30, M.BODY, 800); g.fillStyle = LIME; g.fillRect(X0 + 76 + cw * 1.0, Y0 + 408, 3, 40); }
    // auto attach
    sectionTitle(g, "Attached for you", X0 + 50, Y0 + 506);
    let ax = X0 + 50 + 15;
    ATTACH.forEach((s, i) => {
      const k = M.clamp((u - 3.5 - i * 0.12) / 0.15, 0, 1);
      check(g, ax, Y0 + 552, k);
      M.text(g, s, ax + 26, Y0 + 553, { size: 24, align: "left", color: k > 0 ? "#fff" : DIM });
      ax += 26 + tw(g, s, 24) + 36;
    });
    // send
    M.text(g, "You get a report code back", X0 + 50, Y0 + 616, { size: 22, align: "left", color: DIM, font: M.BODY, weight: 700 });
    const ps = K.press(u - 4.55, 1);
    g.save(); g.translate(X0 + FW - 160, Y0 + 612); g.scale(ps, ps);
    M.rrect(g, -110, -32, 220, 64, 18); g.fillStyle = LIME; g.fill(); M.text(g, "SEND", 0, 2, { size: 34, color: C.ink });
    g.restore();
  });
  // cursor
  const [mx, my] = track(u, [[0.35, 1560, 760], [0.85, 572, Y0 + 182], [1.3, X0 + 314, Y0 + 296], [1.55, X0 + 600, Y0 + 432], [3.6, X0 + 600, Y0 + 432], [4.45, X0 + FW - 150, Y0 + 616]]);
  cursor(g, mx, my, clicks(u, [0.92, 1.38, 1.62, 4.55]), M.clamp((u - 0.35) / 0.2, 0, 1) * (closeU > 0 ? 1 - M.clamp(closeU / 0.2, 0, 1) : 1));
  // toast
  const tu = u - 4.85;
  show(g, tu, undefined, 960, 400, () => {
    M.panel(g, 600, 345, 720, 110, { r: 26, fill: NAVY, line: M.hexA(LIME, 0.7), lw: 3 });
    tick(g, 660, 400, 30);
    M.text(g, "Sent!  Code R-7F3K", 712, 384, { size: 38, align: "left" });
    M.text(g, "Thanks, quote this code if we ask about it", 712, 426, { size: 22, align: "left", color: DIM, font: M.BODY, weight: 700 });
  });
  M.soundTag(g, t, at("G7", 0.3), "ui_panel_open", { x: 1440, y: 96 });
  M.soundTag(g, t, at("G7", 1.8), "ui_type", { x: 1440, y: 96, dur: 1.5 });
  M.soundTag(g, t, at("G7", 4.6), "ui_confirm", { x: 1440, y: 96 });
}

// ---------- U13 build line ----------
function segBuild(g, t, u) {
  hud(g);
  const morph = u > 1.55;
  if (morph) newBuildLine(g, 42, LIME, M.clamp((u - 1.55) / 0.2, 0, 1));
  const nw = measureToks(g, buildToks(), 22) + 44, bx = morph ? 960 - nw / 2 : 700, bw = morph ? nw : 520;
  spotlight(g, 0.5 * M.clamp(u / 0.3, 0, 1), bx, 1028, bw, 52, 14);
  M.rrect(g, bx, 1028, bw, 52, 14); g.save(); g.globalAlpha = M.clamp(u / 0.3, 0, 1); g.lineWidth = 3; g.strokeStyle = morph ? LIME : GREY; g.stroke(); g.restore();
  // connector
  g.save(); g.globalAlpha = M.clamp((u - 0.15) / 0.3, 0, 1); g.strokeStyle = morph ? LIME : GREY; g.lineWidth = 3; g.setLineDash([8, 7]);
  g.beginPath(); g.moveTo(bx + bw - 16, 1030); g.lineTo(bx + bw - 16, 862); g.stroke(); g.restore();
  // callout
  show(g, u - 0.15, undefined, 960, 740, () => {
    M.panel(g, 280, 600, 1360, 262, { r: 26, fill: NAVY, line: "rgba(255,255,255,0.18)", lw: 2 });
    M.text(g, "HUD build line, zoomed in", 316, 636, { size: 24, align: "left", color: DIM });
    stateTag(g, "TODAY", 316, 690);
    const r1 = tokens(g, [{ s: "v12544 (BETA)  ·  ", color: "#c9cdd8" }, { s: "United States", color: "#c9cdd8" }, { s: "  ·  31ms", color: "#c9cdd8" }], 500, 690, 34, { align: "left", alpha: morph ? 0.55 : 1 });
    const sk = M.clamp((u - 1.05) / 0.3, 0, 1);
    if (sk > 0) {
      const [sx, sw] = r1.pos[1]; g.save(); g.strokeStyle = RED; g.lineWidth = 5; g.lineCap = "round";
      g.beginPath(); g.moveTo(sx - 4, 692); g.lineTo(sx - 4 + (sw + 8) * sk, 688); g.stroke(); g.restore();
      M.text(g, "country removed", r1.x0 + r1.w + 30, 692, { size: 24, align: "left", color: RED, alpha: sk });
    }
    if (u > 1.55) {
      const k = M.clamp((u - 1.55) / 0.25, 0, 1);
      g.save(); g.globalAlpha *= k; stateTag(g, "PLANNED", 316, 790);
      tokens(g, buildToks(), 528, 790, 34, { align: "left" });
      g.restore();
    }
  });
  M.soundTag(g, t, at("U13", 1.55), "ui_confirm", { x: 1440, y: 175 });
}

// ---------- U16 post-match rating ----------
const FACES = ["#ff4b4b", "#ff8a3a", "#ffcf3a", "#c9ef45", "#7ee04a"];
function inkFace(g, x, y, r, color, mood, seed, alpha = 1) {
  if (alpha <= 0) return; g.save(); g.globalAlpha *= alpha;
  M.blobPath(g, x, y, r, { seed, lumps: 8, spike: 0.14 }); g.fillStyle = color; g.fill();
  g.save(); M.blobPath(g, x, y, r, { seed, lumps: 8, spike: 0.14 }); g.clip(); const lg = g.createLinearGradient(x, y - r, x, y + r);
  lg.addColorStop(0, "rgba(255,255,255,0.35)"); lg.addColorStop(0.45, "rgba(255,255,255,0)"); lg.addColorStop(1, "rgba(0,0,0,0.18)"); g.fillStyle = lg; g.fillRect(x - r * 1.5, y - r * 1.5, r * 3, r * 3); g.restore();
  const ink = "#1b1d30"; M.dot(g, x - r * 0.3, y - r * 0.12, r * 0.12, ink); M.dot(g, x + r * 0.3, y - r * 0.12, r * 0.12, ink);
  g.strokeStyle = ink; g.lineWidth = r * 0.1; g.lineCap = "round";
  if (mood === -2) { g.beginPath(); g.moveTo(x - r * 0.45, y - r * 0.42); g.lineTo(x - r * 0.16, y - r * 0.3); g.moveTo(x + r * 0.45, y - r * 0.42); g.lineTo(x + r * 0.16, y - r * 0.3); g.stroke(); }
  if (mood === 2) { g.beginPath(); g.moveTo(x - r * 0.36, y + r * 0.18); g.quadraticCurveTo(x, y + r * 0.75, x + r * 0.36, y + r * 0.18); g.closePath(); g.fillStyle = ink; g.fill(); }
  else { g.beginPath(); g.moveTo(x - r * 0.32, y + r * 0.32); g.quadraticCurveTo(x, y + r * 0.32 + mood * r * 0.22, x + r * 0.32, y + r * 0.32); g.stroke(); }
  g.restore();
}
function segRating(g, t, u) {
  M.bg(g, "arena", t, { blur: 7, dark: 0.5 });
  where(g, "Results screen");
  // results board (context)
  slideIn(g, u, 0, -30, () => {
    M.text(g, "VICTORY!", 960, 130, { size: 92, color: LIME, stroke: 12 });
    M.text(g, "75", 860, 236, { size: 60, color: LIME, stroke: 8 }); M.text(g, "–", 960, 236, { size: 50, color: "#fff", stroke: 8 }); M.text(g, "70", 1060, 236, { size: 60, color: PINK, stroke: 8 });
    M.panel(g, 520, 290, 880, 250, { r: 22, fill: "rgba(16,18,36,0.8)" });
    [[TEAM_Y, 550, LIME, 11], [TEAM_T, 980, PINK, 31]].forEach(([team, x0, col, seed]) => team.slice(0, 3).forEach(([n, sc], i) => {
      const y = 340 + i * 72; avatar(g, x0 + 26, y, 22, seed + i * 7);
      M.text(g, n, x0 + 62, y + 1, { size: 26, align: "left" }); M.text(g, String(sc * 10 + 5), x0 + 380, y + 1, { size: 26, align: "right", color: col });
    }));
  }, 0.4);
  // rating strip
  const pickU = u - 1.95, picked = pickU > 0;
  slideIn(g, u - 0.35, 0, 70, () => {
    M.panel(g, 460, 590, 1000, 290, { r: 26, fill: NAVY, line: M.hexA(LIME, 0.5), lw: 3 });
    M.text(g, "How was that match?", 960, 638, { size: 40 });
    M.text(g, "Skip", 1420, 638, { size: 24, align: "right", color: DIM });
    const [mx, my] = track(u, [[0.9, 1350, 990], [1.75, 1132, 752]]);
    for (let i = 0; i < 5; i++) {
      const x = 960 + (i - 2) * 170, y = 748; const hov = !picked && Math.hypot(mx - x, my - y) < 80 ? 1.08 : 1;
      const sc = picked && i === 3 ? K.punch(pickU, 1.22, 1) * 1.08 : hov;
      inkFace(g, x, y, 54 * sc, FACES[i], i - 2, 61 + i * 3, picked && i !== 3 ? 0.35 : 1);
    }
    if (picked) {
      const bu = K.burst(pickU, 1); M.ring(g, 960 + 170, 748, 70 * bu.s, { lw: 5, color: "#fff", alpha: bu.a });
      M.text(g, "Thanks! You rated it 4 / 5", 960, 840, { size: 26, color: LIME, alpha: M.clamp(pickU / 0.2, 0, 1) });
    } else M.text(g, "Pick a face, one tap", 960, 840, { size: 24, color: DIM, font: M.BODY, weight: 800 });
  }, 0.4);
  const [mx, my] = track(u, [[0.9, 1350, 990], [1.75, 1132, 752]]);
  cursor(g, mx, my, clicks(u, [1.92]), M.clamp((u - 0.9) / 0.2, 0, 1) * (1 - M.clamp((u - 3.2) / 0.3, 0, 1)));
  M.soundTag(g, t, at("U16", 1.95), "ui_confirm", { x: 1400, y: 70 });
}

// ---------- U17 known issues & what's new ----------
const KNOWN = ["Grenade can vanish right after a respawn", "Phone layout of the Loadout screen is unfinished", "Bots sometimes stall at map corners"];
const FIXED = ["Leaving with L now takes one press", "Map vote now runs its full time"];
function segIssues(g, t, u) {
  M.bg(g, "lobby", t, { zoom: 1.06, drift: 14 });
  M.squidkid(g, 560, 800, 1.15, C.ally);
  where(g, "Lobby");
  const X0 = 1060, Y0 = 120, CW = 790;
  slideIn(g, u - 0.25, 140, 0, () => {
    M.panel(g, X0, Y0, CW, 712, { r: 28, fill: NAVY, line: "rgba(255,255,255,0.18)", lw: 2 });
    M.text(g, "KNOWN ISSUES & WHAT'S NEW", X0 + 40, Y0 + 54, { size: 36, align: "left" });
    M.text(g, "This build:", X0 + 40, Y0 + 106, { size: 24, align: "left", color: DIM });
    tokens(g, [{ s: "v938" }, { s: "  " }, { s: "PLAYTEST", chip: LIME }], X0 + 172, Y0 + 106, 24, { align: "left" });
    // known
    M.dot(g, X0 + 56, Y0 + 170, 17, GOLD); M.text(g, "!", X0 + 56, Y0 + 171, { size: 26, color: C.ink });
    M.text(g, "KNOWN ISSUES", X0 + 86, Y0 + 171, { size: 28, align: "left", color: GOLD });
    KNOWN.forEach((s, i) => {
      const k = M.clamp((u - 0.55 - i * 0.16) / 0.25, 0, 1); if (k <= 0) return; const y = Y0 + 232 + i * 62;
      g.save(); g.globalAlpha *= k; g.translate((1 - k) * 30, 0);
      M.rrect(g, X0 + 36, y - 26, CW - 72, 52, 12); g.fillStyle = ROW; g.fill(); M.dot(g, X0 + 62, y, 7, GOLD);
      M.text(g, s, X0 + 84, y + 1, { size: 26, align: "left", font: M.BODY, weight: 800, maxW: CW - 140 }); g.restore();
    });
    // fixed
    tick(g, X0 + 56, Y0 + 444, 17); M.text(g, "FIXED IN THIS BUILD", X0 + 86, Y0 + 445, { size: 28, align: "left", color: LIME });
    FIXED.forEach((s, i) => {
      const k = M.clamp((u - 1.15 - i * 0.16) / 0.25, 0, 1); if (k <= 0) return; const y = Y0 + 506 + i * 62;
      g.save(); g.globalAlpha *= k; g.translate((1 - k) * 30, 0);
      M.rrect(g, X0 + 36, y - 26, CW - 72, 52, 12); g.fillStyle = ROW; g.fill(); tick(g, X0 + 62, y, 11);
      M.text(g, s, X0 + 84, y + 1, { size: 26, align: "left", font: M.BODY, weight: 800, maxW: CW - 140 }); g.restore();
    });
    g.fillStyle = "rgba(255,255,255,0.1)"; g.fillRect(X0 + 40, Y0 + 614, CW - 80, 2);
    M.text(g, "Found something else?", X0 + 40, Y0 + 664, { size: 26, align: "left", color: DIM });
    M.keycap(g, "F8", X0 + 360, Y0 + 660, { size: 48 }); M.text(g, "Report a bug", X0 + 398, Y0 + 664, { size: 26, align: "left" });
  });
  M.soundTag(g, t, at("U17", 0.3), "ui_notify", { x: 1400, y: 30 });
}

// ---------- U8 BOT tags ----------
const ROSTER_BOTS = [[262, 64, LIME], [370, 64, LIME], [1441, 64, PINK], [1549, 64, PINK], [1657, 64, PINK]];
function rosterBots(g, u) { // the headshots stay as they are (realistic looks); only a BOT chip is stamped on
  ROSTER_BOTS.forEach(([x, y, col], i) => {
    const u0 = 0.3 + i * 0.14; if (u < u0) return;
    const rk = M.clamp((u - u0) / 0.45, 0, 1);
    M.ring(g, x, y, 28 + 14 * rk, { lw: 4, color: "#fff", alpha: (1 - rk) * 0.9 });
    const cu = u - u0 - 0.15; if (cu < 0) return; const l = K.land(cu, K.Presets.Stamp, 1);
    g.save(); g.globalAlpha *= l.a; g.translate(x + 40, y + 34); g.scale(l.s, l.s); g.rotate(-0.08); botChip(g, 0, 0, { align: "center" }); g.restore();
  });
}
function killFeed(g, u) {
  const rows = [
    { u: 1.5, a: ["Coral", PINK, 1], b: ["TideRunner", LIME, 0] },
    { u: 1.9, a: ["SplatQueen", LIME, 0], b: ["Marlin", PINK, 1] },
  ];
  rows.forEach((r, i) => {
    const k = M.clamp((u - r.u) / 0.3, 0, 1); if (k <= 0) return; const y = 222 + i * 62;
    const BW = tw(g, "BOT", 22) + 16 + 10, wa = tw(g, r.a[0], 24) + (r.a[2] ? BW : 0), wb = tw(g, r.b[0], 24) + (r.b[2] ? BW : 0), w = wa + wb + 140;
    const x1 = 1890, x0 = x1 - w + (1 - M.ease.outCubic(k)) * 60;
    g.save(); g.globalAlpha *= k;
    M.rrect(g, x0, y - 25, w, 50, 25); g.fillStyle = "rgba(14,16,32,0.85)"; g.fill();
    let x = x0 + 22;
    if (r.a[2]) { botChip(g, x, y); x += BW; } M.text(g, r.a[0], x, y + 1, { size: 24, align: "left", color: r.a[1] }); x += tw(g, r.a[0], 24) + 22;
    gunGlyph(g, x + 22, y, 0.9); x += 66;
    if (r.b[2]) { botChip(g, x, y); x += BW; } M.text(g, r.b[0], x, y + 1, { size: 24, align: "left", color: r.b[1] });
    g.restore();
  });
}
function segBots(g, t, u) {
  hud(g);
  if (u < 0) return;
  const bu = u - 3.1;
  dim(g, 0.45 * M.clamp(bu / 0.25, 0, 1));
  rosterBots(g, u);
  killFeed(g, u);
  // ring the zoomed roster note
  const nk = M.clamp((u - 0.9) / 0.3, 0, 1) * (1 - M.clamp((u - 3.0) / 0.3, 0, 1));
  if (nk > 0) {
    g.save(); g.globalAlpha *= nk;
    M.panel(g, 1250, 340, 640, 104, { r: 22, fill: NAVY, line: "rgba(255,255,255,0.16)" });
    hudHeadshot(g, 1441, 64, 1300, 386, 30);
    botChip(g, 1300, 422, { align: "center", size: 18, h: 24, padX: 6 });
    M.text(g, "Realistic looks stay; the BOT chip tells you", 1350, 374, { size: 24, align: "left", maxW: 520 });
    M.text(g, "friends' avatars off on tester servers", 1350, 412, { size: 19, align: "left", color: DIM, font: M.BODY, weight: 800, maxW: 520 });
    g.restore();
  }
  // TAB hint (bottom-right "Score TAB" already on the HUD)
  const tk = M.clamp((u - 2.7) / 0.2, 0, 1);
  if (tk > 0) { g.save(); g.globalAlpha *= tk; M.rrect(g, 1478, 1028, 112, 40, 12); g.lineWidth = 3; g.strokeStyle = LIME; g.stroke(); g.restore();
    M.keycap(g, "TAB", 1440, 940, { size: 62, pressed: M.pulse(u, 2.95, 0.3), alpha: tk * (1 - M.clamp((u - 4.6) / 0.3, 0, 1)) }); }
  board(g, 960, 560, 1, bu);
  M.soundTag(g, t, at("U8", 3.1), "ui_panel_open", { x: 1420, y: 828 });
}

// ---------- G11 leave + scoreboard on pad / touch ----------
// Start (pad) or the SETTINGS button (touch) opens Settings, which gains SCOREBOARD and LEAVE MATCH rows.
// No D-pad Up anywhere: it is gun slot 2 / Super Jump pin 2, and every pad button is taken.
const SROWS = ["Camera sensitivity", "Field of view", "Aim assist", "SCOREBOARD", "LEAVE MATCH"];
function startBtn(g, x, y, r = 22, press = 0) { // the pad's Start / Menu button (three lines)
  const d = 4 * (1 - press);
  M.dot(g, x, y + 4, r, "rgba(0,0,0,0.45)"); M.dot(g, x, y + 4 - d, r, "#fff");
  g.fillStyle = C.ink;
  for (let i = -1; i <= 1; i++) { M.rrect(g, x - r * 0.46, y + 4 - d + i * r * 0.36 - r * 0.08, r * 0.92, r * 0.16, r * 0.08); g.fill(); }
}
function segPad(g, t, u) {
  hud(g);
  if (u < 0) return;
  const openU = u - 2.5; // A on SCOREBOARD at 2.45 -> the board opens over Settings
  dim(g, 0.5 * M.clamp(u / 0.25, 0, 1));
  // how it opens: Start on pad, the SETTINGS button on touch
  g.save(); g.globalAlpha *= M.clamp(u / 0.2, 0, 1);
  M.panel(g, 470, 108, 980, 64, { r: 20, fill: NAVY, line: "rgba(255,255,255,0.16)" });
  startBtn(g, 512, 136, 22, M.pulse(u, 0.08, 0.25));
  let sx = 548;
  M.text(g, "Start", sx, 142, { size: 28, align: "left", stroke: 6 }); sx += tw(g, "Start", 28) + 12;
  M.text(g, "on pad", sx, 142, { size: 24, align: "left", color: DIM, font: M.BODY, weight: 800 }); sx += tw(g, "on pad", 24, M.BODY, 800) + 22;
  M.text(g, "·", sx, 142, { size: 28, align: "left", color: DIM }); sx += 26;
  const cw = chip(g, "SETTINGS", sx, 140, { size: 22, fill: "rgba(255,255,255,0.1)", color: "#fff", padX: 12, h: 38, line: "rgba(255,255,255,0.6)" });
  const tapK = M.clamp((u - 0.2) / 0.4, 0, 1);
  if (u > 0.2) M.ring(g, sx + cw / 2, 140, 20 + 30 * tapK, { lw: 3, color: "#fff", alpha: 1 - tapK });
  sx += cw + 12;
  M.text(g, "on touch", sx, 142, { size: 24, align: "left", color: DIM, font: M.BODY, weight: 800 });
  M.text(g, "open Settings", 1418, 142, { size: 28, align: "right", color: LIME, stroke: 6 });
  g.restore();
  // the Settings panel with its two new rows
  const X0 = 500, Y0 = 200, PW = 920;
  const fu = u - 0.6; let focus = fu < 0 ? -1 : Math.min(4, Math.floor(fu / 0.22));
  if (u >= 2.1) focus = 3; // back up to SCOREBOARD
  const aPress = M.pulse(u, 2.45, 0.18);
  g.save(); g.globalAlpha *= 1 - M.clamp(openU / 0.2, 0, 1); // Settings fades out as the board opens over it
  show(g, u - 0.3, undefined, 960, 500, () => {
    M.panel(g, X0, Y0, PW, 600, { r: 28, fill: NAVY, line: "rgba(255,255,255,0.18)", lw: 2 });
    M.text(g, "SETTINGS", X0 + 44, Y0 + 50, { size: 40, align: "left" });
    padBtn(g, "B", X0 + PW - 130, Y0 + 50, 20); M.text(g, "Back", X0 + PW - 100, Y0 + 52, { size: 24, align: "left", color: DIM });
    SROWS.forEach((s, i) => {
      const y = Y0 + 132 + i * 84, score = i === 3, leave = i === 4, isNew = score || leave, foc = i === focus;
      const sc = score ? 1 - 0.04 * aPress : 1;
      g.save(); g.translate(960, y); g.scale(sc, sc); g.translate(-960, -y);
      M.rrect(g, X0 + 36, y - 34, PW - 72, 68, 16); g.fillStyle = leave ? "rgba(255,75,75,0.2)" : score ? M.hexA(LIME, 0.14) : ROW; g.fill();
      if (foc) { g.lineWidth = 4; g.strokeStyle = LIME; g.stroke(); }
      M.text(g, s, X0 + 66, y + 1, { size: isNew ? 32 : 28, align: "left", color: leave ? "#ffd2d2" : score ? "#efffcf" : "#fff" });
      if (isNew) chip(g, "NEW", X0 + 66 + tw(g, s, 32) + 16, y, { size: 20, fill: LIME, color: C.ink, padX: 8, h: 28 });
      const rx = X0 + PW - 70;
      if (i === 0) { g.fillStyle = "rgba(255,255,255,0.2)"; M.rrect(g, rx - 260, y - 5, 260, 10, 5); g.fill(); g.fillStyle = LIME; M.rrect(g, rx - 260, y - 5, 170, 10, 5); g.fill(); M.dot(g, rx - 90, y, 14, "#fff"); }
      if (i === 1) M.text(g, "80", rx, y + 1, { size: 28, align: "right" });
      if (i === 2) toggle(g, rx - 70, y, 1);
      if (isNew) {
        const word = score ? "Open" : "Leave";
        M.text(g, word, rx + 14, y + 2, { size: 26, align: "right", color: foc ? "#fff" : DIM });
        if (foc) { const bx = rx + 14 - tw(g, word, 26) - 34; padBtn(g, "A", bx, y - (score ? 3 * aPress : 0), 22); }
      }
      g.restore();
    });
    M.text(g, "Pad: move with the D-pad, A to pick  ·  Touch: tap the row", X0 + PW / 2, Y0 + 566, { size: 22, color: DIM, font: M.BODY, weight: 800 });
  });
  g.restore();
  // A on SCOREBOARD: the TAB board opens over Settings
  if (openU > 0) { dim(g, 0.7 * M.clamp(openU / 0.2, 0, 1)); board(g, 960, 540, 1, openU); }
  M.soundTag(g, t, at("G11", 0.3), "ui_panel_open", { x: 1440, y: 196 });
  M.soundTag(g, t, at("G11", 2.5), "ui_panel_open", { x: 1440, y: 196 });
}

// ---------- U15 connection notices ----------
function toast(g, u, y, icon, accent, title) {
  slideIn(g, u, 0, -30, () => {
    M.panel(g, 500, y - 42, 920, 84, { r: 22, fill: NAVY, line: M.hexA(accent, 0.75), lw: 3 });
    M.rrect(g, 500, y - 42, 12, 84, 6); g.fillStyle = accent; g.fill();
    icon(560, y);
    M.text(g, title, 620, y + 1, { size: 30, align: "left", maxW: 770 });
  });
}
function segNet(g, t, u) {
  hud(g);
  if (u < 0) return;
  const bad = u > 0.25 && u < 2.0, mid = u >= 2.0;
  const bl = newBuildLine(g, bad ? 380 + Math.floor(Math.abs(Math.sin(u * 7)) * 40) : mid ? 260 : 42, bad ? RED : mid ? GOLD : LIME);
  M.edgeGlow(g, C.red, 0.12 * M.clamp((u - 0.25) / 0.3, 0, 1) * (1 - M.clamp((u - 3.6) / 0.6, 0, 1)));
  toast(g, u - 0.3, 352, (x, y) => { signal(g, x - 24, y + 20, 1, GOLD); M.dot(g, x + 22, y - 16, 12, GOLD); M.text(g, "!", x + 22, y - 15, { size: 22, color: C.ink }); }, GOLD,
    "Connection unstable — your shots may be refused");
  toast(g, u - 2.0, 450, (x, y) => { M.ring(g, x, y, 22, { lw: 5, color: "#35d6ff", from: -2.3, to: 2.3 }); g.save(); g.translate(x, y); g.rotate(-0.6 + 0.3 * Math.sin(u * 4)); g.fillStyle = "#35d6ff"; g.fillRect(-2, -18, 4, 20); g.restore(); M.dot(g, x, y, 5, "#35d6ff"); }, "#35d6ff",
    "Server is limiting your inputs (lag) — keep playing");
  // point at the build line ping
  const pk = M.clamp((u - 0.6) / 0.3, 0, 1);
  if (pk > 0) { g.save(); g.globalAlpha *= pk; const [px, pw] = bl.pos[bl.pos.length - 1]; M.rrect(g, px - 8, 1031, pw + 16, 46, 12); g.lineWidth = 3; g.strokeStyle = bad ? RED : GOLD; g.stroke(); g.restore(); }
  M.soundTag(g, t, at("U15", 0.3), "ui_notify", { x: 1440, y: 175 });
  M.soundTag(g, t, at("U15", 2.0), "ui_notify", { x: 1440, y: 175 });
}

// ---------- G4 nothing paid, nothing fake ----------
const PLATES = [["SHOP", 0], ["CRATES", 0], ["SMGS", 1], ["NORMAL CHEST", 1]];
function lobbyPlates(g, planned, k) { // inset of the lobby's plates: the owner's design, the same today and planned (k = 0..1 note)
  const X0 = 1330, Y0 = 300;
  M.panel(g, X0, Y0, 540, 510, { r: 24, fill: "rgba(14,16,32,0.88)", line: "rgba(255,255,255,0.16)" });
  M.text(g, "Lobby plates", X0 + 30, Y0 + 38, { size: 26, align: "left", color: DIM });
  PLATES.forEach(([s, soon], i) => {
    const y = Y0 + 110 + i * 92;
    M.rrect(g, X0 + 30, y - 38, 480, 76, 18); g.fillStyle = "#2b3270"; g.fill(); g.lineWidth = 2; g.strokeStyle = "rgba(255,255,255,0.25)"; g.stroke();
    M.rrect(g, X0 + 44, y - 26, 52, 52, 12); g.fillStyle = ["#ff9f1c", "#b48bff", "#35d6ff", "#ffcf3a"][i]; g.fill();
    if (soon) {
      M.text(g, s, X0 + 116, y - 9, { size: 30, align: "left" });
      M.text(g, "coming soon", X0 + 117, y + 21, { size: 19, align: "left", color: DIM, font: M.BODY, weight: 800 });
    } else M.text(g, s, X0 + 116, y + 1, { size: 30, align: "left" });
  });
  if (planned && k > 0) {
    g.save(); g.globalAlpha *= k; tick(g, X0 + 50, Y0 + 466, 15);
    M.text(g, "Unchanged: as you designed them", X0 + 76, Y0 + 467, { size: 24, align: "left", color: LIME, maxW: 440 }); g.restore();
  }
}
function segFake(g, t, u) {
  hud(g);
  if (u < 0) return;
  const P = 2.9, planned = u >= P, pu = u - P;
  // Z slot
  if (!planned) {
    const zk = M.clamp((u - 1.2) / 0.3, 0, 1);
    if (zk > 0) { g.save(); g.globalAlpha *= zk; M.rrect(g, 1028, 906, 122, 120, 14); g.lineWidth = 5; g.strokeStyle = RED; g.stroke(); g.restore();
      chip(g, "Z slot that does nothing", 1090, 870, { size: 24, fill: RED, color: "#fff", align: "center", padX: 14, h: 40, alpha: zk }); }
  } else {
    hudPatch(g, 1166, 900, 126, 130, 1026, 900);
    const hk = M.clamp(pu / 0.3, 0, 1) * (1 - M.clamp((pu - 2.4) / 0.5, 0, 1));
    dashed(g, 1032, 912, 112, 108, 14, LIME, hk * 0.8);
    chip(g, "Z slot hidden", 1090, 870, { size: 24, fill: LIME, color: C.ink, align: "center", padX: 14, h: 40, alpha: hk });
  }
  // bundle card
  const CX = 820, CY = 500;
  show(g, u - 0.3, u - P, CX, CY, () => {
    M.panel(g, 560, 220, 520, 560, { r: 28, fill: NAVY, line: RED, lw: 4 });
    M.text(g, "TEST BUNDLE", 820, 270, { size: 42, color: GOLD });
    M.dot(g, 1040, 262, 22, "rgba(255,255,255,0.12)"); M.text(g, "✕", 1040, 263, { size: 24, color: "#fff" });
    M.rrect(g, 600, 310, 440, 230, 18); const lg = g.createLinearGradient(600, 310, 1040, 540); lg.addColorStop(0, C.ally); lg.addColorStop(1, C.allyDeep); g.fillStyle = lg; g.fill();
    gunGlyph(g, 820, 425, 4.2, "#fff");
    chip(g, "3 skins", 616, 512, { size: 22, fill: "rgba(14,16,32,0.75)", color: "#fff" });
    M.text(g, "Ink AK skins ×3 + 500 coins", 820, 582, { size: 26, font: M.BODY, weight: 800 });
    M.rrect(g, 640, 630, 360, 76, 20); g.fillStyle = "#3ccf6a"; g.fill();
    M.text(g, "BUY  R$ 399", 820, 669, { size: 36, color: "#fff" });
    M.text(g, "pops up on every join", 820, 745, { size: 24, color: "#ffb3b3", font: M.BODY, weight: 800 });
  });
  if (planned) {
    const gk = M.clamp((pu - 0.2) / 0.3, 0, 1);
    dashed(g, 560, 220, 520, 560, 28, LIME, gk * 0.6);
    if (gk > 0) { g.save(); g.globalAlpha *= gk; M.panel(g, 600, 400, 440, 190, { r: 22, fill: NAVY, line: M.hexA(LIME, 0.6), lw: 3 });
      tick(g, 820, 446, 28); M.text(g, "No bundle card", 820, 506, { size: 36 });
      M.text(g, "nothing to buy in the test build", 820, 552, { size: 24, color: DIM, font: M.BODY, weight: 800 }); g.restore(); }
  }
  lobbyPlates(g, planned, M.clamp((pu - 0.1) / 0.35, 0, 1));
  stateTag(g, planned ? "PLANNED" : "TODAY", 40, 162, 1);
  M.soundTag(g, t, at("G4", 0.35), "ui_error", { x: 1400, y: 175 });
  M.soundTag(g, t, at("G4", P + 0.15), "ui_confirm", { x: 1400, y: 175 });
}

// ---------- U19 admin playtest page ----------
const TABS = ["Powers", "Players", "Match", "Commands", "Playtest"];
const INBOX = [["R-7F3K", "Bug", "grenade vanished when I pressed G", "now"], ["R-7E9Q", "Feel", "slide feels sticky on ramps", "4 m"], ["R-7E2A", "UI", "couldn't find leave on pad", "9 m"], ["R-7D5C", "Balance", "shotgun too strong up close", "15 m"]];
const PLAYERS = [["TideRunner", 60, 38, "PC"], ["SplatQueen", 58, 42, "PC"], ["MossyMoss", 24, 95, "Phone"], ["n00dle", 55, 310, "Pad"]];
function card(g, x, y, w, h, title, k, extra) {
  if (k <= 0) return false; g.save(); g.globalAlpha *= k; g.translate(0, (1 - M.ease.outCubic(k)) * 24);
  M.panel(g, x, y, w, h, { r: 20, fill: "rgba(255,255,255,0.05)", line: "rgba(255,255,255,0.14)" });
  M.text(g, title, x + 24, y + 34, { size: 26, align: "left" }); if (extra) extra();
  return true;
}
function segAdmin(g, t, u) {
  M.bg(g, "lobby", t, { blur: 5, dark: 0.55 });
  where(g, "Lobby · admins only");
  if (u < 0) return;
  const tabU = u - 0.6, onPlay = tabU > 0;
  show(g, u - 0.1, undefined, 960, 490, () => {
    M.panel(g, 100, 100, 1720, 770, { r: 28, fill: NAVY, line: "rgba(255,255,255,0.18)", lw: 2 });
    M.text(g, "ADMIN", 136, 140, { size: 36, align: "left", color: GOLD });
    M.text(g, "srv a1b2c3  ·  match 0417  ·  12 players", 290, 141, { size: 24, align: "left", color: DIM });
    M.keycap(g, "]", 1700, 138, { size: 44 }); M.text(g, "Close", 1734, 141, { size: 24, align: "left", color: DIM });
    g.fillStyle = "rgba(255,255,255,0.1)"; g.fillRect(120, 178, 1680, 2);
    // tabs
    TABS.forEach((s, i) => {
      const y = 230 + i * 70, sel = onPlay ? i === 4 : i === 0;
      M.rrect(g, 120, y - 28, 250, 56, 14); g.fillStyle = sel ? (i === 4 ? LIME : "rgba(255,255,255,0.14)") : "rgba(255,255,255,0.04)"; g.fill();
      M.text(g, s, 144, y + 1, { size: 26, align: "left", color: sel && i === 4 ? C.ink : "#fff" });
      if (i === 4) chip(g, "NEW", 356, y, { size: 22, fill: sel ? C.ink : LIME, color: sel ? LIME : C.ink, padX: 8, h: 30, align: "right" });
    });
    if (!onPlay) { // Powers page placeholder
      for (let i = 0; i < 6; i++) { const x = 400 + (i % 3) * 460, y = 200 + Math.floor(i / 3) * 200; M.rrect(g, x, y, 440, 180, 18); g.fillStyle = "rgba(255,255,255,0.05)"; g.fill(); }
      return;
    }
    const ck = (d) => M.clamp((tabU - d) / 0.25, 0, 1);
    // A: feedback inbox
    if (card(g, 400, 196, 690, 320, "FEEDBACK INBOX", ck(0), () => chip(g, tabU > 0.7 ? "4 new" : "3 new", 1066, 230, { size: 22, fill: LIME, align: "right" }))) {
      INBOX.forEach(([code, cat, s, when], i) => {
        const nu = tabU - 0.7, isNew = i === 0, shift = M.clamp(nu / 0.3, 0, 1), rk = isNew ? shift : 1;
        const y = 290 + (isNew ? 0 : i - 1 + shift) * 58;
        if (rk <= 0) return; g.save(); g.globalAlpha *= rk; g.translate((1 - rk) * -30, 0);
        M.rrect(g, 420, y - 25, 650, 50, 12); g.fillStyle = isNew ? M.hexA(LIME, 0.14 * (1 - M.clamp((nu - 1.5) / 1, 0, 1)) + 0.04) : ROW; g.fill();
        chip(g, code, 432, y, { size: 22, fill: "rgba(255,255,255,0.14)", color: "#fff", padX: 8, h: 32 });
        const cw = chip(g, cat, 548, y, { size: 22, fill: { Bug: RED, Feel: "#35d6ff", UI: LIME, Balance: GOLD }[cat], color: C.ink, padX: 8, h: 32 });
        M.text(g, s, 560 + cw, y + 1, { size: 22, align: "left", font: M.BODY, weight: 800, maxW: 990 - 560 - cw });
        M.text(g, when, 1056, y + 1, { size: 22, align: "right", color: DIM });
        g.restore();
      });
      g.restore();
    }
    // B: players fps/ping
    if (card(g, 1110, 196, 690, 320, "PLAYERS  ·  FPS / PING", ck(0.1))) {
      const cols = [1134, 1420, 1560, 1700];
      ["Player", "FPS", "Ping", "Device"].forEach((s, i) => M.text(g, s, cols[i], 270, { size: 22, align: "left", color: DIM }));
      PLAYERS.forEach(([n, fps, ping, dev], i) => {
        const y = 318 + i * 50; M.rrect(g, 1124, y - 22, 662, 44, 10); g.fillStyle = i % 2 ? "rgba(255,255,255,0.02)" : ROW; g.fill();
        M.text(g, n, cols[0], y + 1, { size: 24, align: "left" });
        M.text(g, String(fps + (i === 2 ? Math.floor(Math.abs(Math.sin(tabU * 3)) * 3) : 0)), cols[1], y + 1, { size: 24, align: "left", color: fps < 30 ? RED : LIME });
        M.text(g, `${ping} ms`, cols[2], y + 1, { size: 24, align: "left", color: ping > 200 ? RED : LIME });
        M.text(g, dev, cols[3], y + 1, { size: 24, align: "left", color: DIM });
      });
      g.restore();
    }
    // C: server health
    if (card(g, 400, 536, 430, 314, "SERVER HEALTH", ck(0.2), () => { M.text(g, "Healthy", 806, 571, { size: 22, align: "right", color: LIME }); M.dot(g, 806 - tw(g, "Healthy", 22) - 16, 570, 9, LIME); })) {
      [["Tick", "60 Hz"], ["Memory", "1.4 / 6 GB"], ["Players", "12 / 20"], ["Uptime", "38 min"]].forEach(([a, b], i) => {
        const y = 626 + i * 56; M.text(g, a, 424, y, { size: 24, align: "left", color: DIM }); M.text(g, b, 806, y, { size: 24, align: "right" });
        if (i === 1) { M.rrect(g, 424, y + 18, 382, 8, 4); g.fillStyle = "rgba(255,255,255,0.15)"; g.fill(); M.rrect(g, 424, y + 18, 382 * 0.23, 8, 4); g.fillStyle = LIME; g.fill(); }
      });
      g.restore();
    }
    // D: kill switches
    if (card(g, 850, 536, 520, 314, "KILL SWITCHES", ck(0.3))) {
      const flip = M.clamp((tabU - 2.45) / 0.15, 0, 1);
      [["Slide", 1 - flip], ["Melee", 1], ["Special", "30 s"], ["Grenade", 1]].forEach(([a, v], i) => {
        const y = 616 + i * 58; M.rrect(g, 870, y - 24, 480, 48, 12); g.fillStyle = ROW; g.fill();
        M.text(g, a, 892, y + 1, { size: 26, align: "left" });
        if (typeof v === "number") { toggle(g, 1240, y, v); M.text(g, v > 0.5 ? "ON" : "OFF", 1228, y + 1, { size: 22, align: "right", color: v > 0.5 ? LIME : RED }); }
        else { chip(g, "−", 1190, y, { size: 22, fill: "rgba(255,255,255,0.14)", color: "#fff", padX: 10, h: 32 }); M.text(g, v, 1268, y + 1, { size: 24 }); chip(g, "+", 1306, y, { size: 22, fill: "rgba(255,255,255,0.14)", color: "#fff", padX: 9, h: 32 }); }
      });
      g.restore();
    }
    // E: grant all guns
    if (card(g, 1390, 536, 410, 314, "TEST GEAR", ck(0.4))) {
      const ps = K.press(tabU - 3.55, 1);
      g.save(); g.translate(1595, 660); g.scale(ps, ps); M.rrect(g, -170, -40, 340, 80, 20); g.fillStyle = LIME; g.fill(); M.text(g, "GRANT ALL GUNS", 0, 2, { size: 30, color: C.ink }); g.restore();
      M.text(g, "to everyone in this server", 1595, 730, { size: 22, color: DIM, font: M.BODY, weight: 800 });
      const dk = M.clamp((tabU - 3.7) / 0.25, 0, 1);
      if (dk > 0) { tick(g, 1478, 790, 15); M.text(g, "Sent to 12 players", 1504, 791, { size: 24, align: "left", color: LIME, alpha: dk }); }
      g.restore();
    }
  });
  const [mx, my] = track(u, [[0.15, 900, 820], [0.5, 245, 510], [1.9, 245, 510], [2.9, 1274, 616], [3.6, 1274, 616], [4.1, 1600, 668]]);
  cursor(g, mx, my, clicks(u, [0.55, 3.03, 4.12]), M.clamp((u - 0.2) / 0.2, 0, 1));
  M.soundTag(g, t, at("U19", 0.1), "ui_panel_open", { x: 1400, y: 22 });
  M.soundTag(g, t, at("U19", 1.3), "ui_notify", { x: 1400, y: 22 });
  M.soundTag(g, t, at("U19", 4.15), "ui_confirm", { x: 1400, y: 22 });
}

// ---------- END recap ----------
function segEnd(g, t, u) {
  M.bg(g, "hud", t, { blur: 8, dark: 0.62, zoom: 1.05, drift: 6 });
  const k0 = M.clamp(u / 0.3, 0, 1);
  M.text(g, "TESTER TOOLS", 960, 200, { size: 64, alpha: k0, stroke: 10 });
  M.text(g, "9 planned items in this mock-up", 960, 262, { size: 28, color: DIM, font: M.BODY, weight: 800, alpha: k0 });
  ITEMS.forEach((it, i) => {
    const col = i % 3, row = Math.floor(i / 3); const x = 156 + col * 544, y = 330 + row * 120;
    const k = M.clamp((u - 0.15 - i * 0.06) / 0.25, 0, 1); if (k <= 0) return;
    g.save(); g.globalAlpha *= k; g.translate(0, (1 - M.ease.outCubic(k)) * 20);
    M.panel(g, x, y, 520, 96, { r: 20, fill: NAVY, line: M.hexA(LIME, 0.45), lw: 2 });
    M.rrect(g, x + 18, y + 26, 92, 44, 12); g.fillStyle = LIME; g.fill(); M.text(g, it.id, x + 64, y + 49, { size: 26, color: C.ink });
    M.text(g, it.short || it.title, x + 128, y + 49, { size: 27, align: "left", maxW: 372 });
    g.restore();
  });
  M.text(g, "Mock-up only: placeholder art and sound, nothing is built yet", 960, 740, { size: 24, color: "rgba(255,255,255,0.8)", font: M.BODY, weight: 800, alpha: M.clamp((u - 0.8) / 0.3, 0, 1) });
}

// ---------- scene ----------
const DRAW = { G7: segReport, U13: segBuild, U16: segRating, U17: segIssues, U8: segBots, G11: segPad, U15: segNet, G4: segFake, U19: segAdmin, END: segEnd };
const ORDER = Object.keys(SEG);
M.scene("tools", DUR, (t, g, o) => {
  let id = ORDER[0];
  for (const k of ORDER) if (t >= SEG[k][0]) id = k;
  DRAW[id](g, t, t - SEG[id][0]);
  // dip between items
  for (const k of ORDER.slice(1)) { const b = SEG[k][0], d = Math.abs(t - b); if (d < 0.2) dim(g, 0.85 * (1 - d / 0.2)); }
  M.mockBadge(g, "UI");
  M.captions(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "UI", title: "Tester tools", sub: "Report bugs, rate matches, read the build, know who is a bot" });
}, {
  cues: [
    // light music bed (8 s loop)
    ...[2.3, 10.3, 18.3, 26.3, 34.3, 42.3].map((tt) => ({ t: tt, name: "tools_bed", gain: 0.22 })),
    { t: 0.4, name: "ui_notify", gain: 0.45 },
    // G7
    { t: at("G7", 0.15), name: "ui_click", gain: 0.5 }, { t: at("G7", 0.3), name: "ui_panel_open", gain: 0.7 },
    { t: at("G7", 0.92), name: "ui_click", gain: 0.5, pan: -0.4 }, { t: at("G7", 1.38), name: "ui_click", gain: 0.5, pan: -0.2 },
    { t: at("G7", 1.8), name: "ui_type", gain: 0.6 }, { t: at("G7", 2.35), name: "ui_type", gain: 0.6 }, { t: at("G7", 2.9), name: "ui_type", gain: 0.6 },
    { t: at("G7", 3.5), name: "ui_hover", gain: 0.35 }, { t: at("G7", 3.74), name: "ui_hover", gain: 0.35 }, { t: at("G7", 3.98), name: "ui_hover", gain: 0.35 },
    { t: at("G7", 4.6), name: "ui_confirm", gain: 0.7, pan: 0.3 }, { t: at("G7", 4.9), name: "ui_notify", gain: 0.4 },
    // U13
    { t: at("U13", 1.1), name: "ui_back", gain: 0.4 }, { t: at("U13", 1.55), name: "ui_confirm", gain: 0.6 },
    // U16
    { t: at("U16", 0.35), name: "ui_panel_open", gain: 0.5 }, { t: at("U16", 1.95), name: "ui_confirm", gain: 0.7, pan: 0.2 },
    // U17
    { t: at("U17", 0.3), name: "ui_notify", gain: 0.6, pan: 0.4 },
    // U8
    ...[0, 1, 2, 3, 4].map((i) => ({ t: at("U8", 0.45 + i * 0.14), name: "ui_hover", gain: 0.4, pan: i < 2 ? -0.6 : 0.6 })),
    { t: at("U8", 1.5), name: "ui_click", gain: 0.35, pan: 0.6 }, { t: at("U8", 1.9), name: "ui_click", gain: 0.35, pan: 0.6 },
    { t: at("U8", 2.95), name: "ui_click", gain: 0.5, pan: 0.5 }, { t: at("U8", 3.1), name: "ui_panel_open", gain: 0.6 },
    // G11
    { t: at("G11", 0.08), name: "ui_click", gain: 0.5 }, { t: at("G11", 0.3), name: "ui_panel_open", gain: 0.5 },
    ...[0, 1, 2, 3, 4].map((i) => ({ t: at("G11", 0.6 + i * 0.22), name: "ui_hover", gain: 0.4 })),
    { t: at("G11", 2.1), name: "ui_hover", gain: 0.4 },
    { t: at("G11", 2.45), name: "ui_click", gain: 0.5 }, { t: at("G11", 2.5), name: "ui_panel_open", gain: 0.55 },
    // U15
    { t: at("U15", 0.3), name: "ui_notify", gain: 0.7 }, { t: at("U15", 2.0), name: "ui_notify", gain: 0.6 },
    // G4
    { t: at("G4", 0.35), name: "ui_error", gain: 0.6 }, { t: at("G4", 1.2), name: "ui_error", gain: 0.35, pan: 0.2 },
    { t: at("G4", 2.9), name: "ui_back", gain: 0.45 }, { t: at("G4", 3.05), name: "ui_confirm", gain: 0.6 },
    // U19
    { t: at("U19", 0.1), name: "ui_panel_open", gain: 0.6 }, { t: at("U19", 0.55), name: "ui_click", gain: 0.5, pan: -0.5 },
    { t: at("U19", 1.3), name: "ui_notify", gain: 0.55 }, { t: at("U19", 3.03), name: "ui_click", gain: 0.5 },
    { t: at("U19", 4.12), name: "ui_confirm", gain: 0.7, pan: 0.4 },
    // end
    { t: at("END", 0.1), name: "ui_notify", gain: 0.5 },
  ],
});
