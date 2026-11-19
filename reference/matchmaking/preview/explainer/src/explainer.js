// Matchmaking explainer ("how it works"): an animated diagram of the cross-server matchmaker that already exists in the
// code (switched off today; reference/matchmaking/CONTRACT.md "What exists in the code"), in the InkShot look, on one
// 1920 x 1080 canvas. Every frame is a pure function of t (window.__gp.run(t)); springs are closed-form, randomness seeded.
// Captions and the tag are the LobbyHUDNew video set's (DOM, stage.css). Motion curves: kit.js (InkSplat ports).
import * as K from "./kit.js";
const { clamp, lerp, outCubic, outQuart, inCubic, inOutSine } = K;

const W = 1920, H = 1080, PI2 = Math.PI * 2;
const cv = document.getElementById("cv"), ctx = cv.getContext("2d");
const capE = document.getElementById("cap"), tagE = document.getElementById("tag");
const F = '"FredokaLocal", "Fredoka", system-ui, sans-serif';
const MONO = 'Menlo, "SF Mono", Monaco, monospace';

// ------------------------------------------------------------------ palette (InkShot)
const INK = "#0a0712", NAVY = "#030919", NAVY2 = "#0b0816", BAND = "#0a1029";
const LIME = "#a2f00c", PINK = "#fd3ae4", BLUE = "#258cf7", GOLD = "#ffc928", YEL = "#ffe240", RED = "#ed362c";
const LAV = "#b9b4ff", GREY = "#8c8f9c", DIM = "#5d6180";
const FOUND_LIME = "#b2f02c"; // MATCH FOUND! in the lobby ink (mm-lobby notes B7)
const TEAMC = { blue: BLUE, pink: PINK };

// ------------------------------------------------------------------ time helpers
const prog = (t, a, d) => clamp((t - a) / d, 0, 1);
const ease = (t, a, d) => inOutSine(prog(t, a, d));
const win = (t, a, b, fi = 0.25, fo = 0.25) => (t <= a || t >= b ? 0 : Math.min(1, (t - a) / fi, (b - t) / fo));
// closed-form damped spring: 0 -> 1 (natural frequency f Hz, damping ratio z)
function spring(t, f = 1.6, z = 0.55) {
  if (t <= 0) return 0;
  const w = PI2 * f;
  if (z >= 1) return 1 - Math.exp(-w * t) * (1 + w * t);
  const wd = w * Math.sqrt(1 - z * z);
  return 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + ((z * w) / wd) * Math.sin(wd * t));
}
const landAt = (t, t0, preset = "Panel", ts = 4, sign = 1) => K.land(t - t0, K.Presets[preset], ts, sign);
const dryAt = (t, t0, ts = 2) => K.dry(t - t0, ts);
const shake = (t, dur, amp, hz = 14) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(PI2 * hz * t));
const mmss = (s) => { s = Math.max(0, Math.floor(s)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; };
const dots = (t) => ".".repeat(Math.floor(Math.max(0, t) * 3) % 4);
const hexRgb = (c) => { const n = parseInt(c.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
const rgba = (c, a) => { const [r, g, b] = hexRgb(c); return `rgba(${r},${g},${b},${a})`; };
const shadeC = (c, k) => { const [r, g, b] = hexRgb(c); const f = (v) => Math.round(k >= 0 ? v + (255 - v) * k : v * (1 + k)); return `rgb(${f(r)},${f(g)},${f(b)})`; };

// ------------------------------------------------------------------ timeline (seconds). Scenes start at S.*
const S = { s1: 2.6, s2: 11.4, s3: 21.0, s4: 29.6, s5: 40.8, s6: 49.8, end: 57.0, dur: 59.2 };
const T = {
  // 1 queue
  cardIn: { A: S.s1 + 0.1, B: S.s1 + 0.22, C: S.s1 + 0.34, D: S.s1 + 0.46 },
  storeIn: S.s1 + 0.7, slotsIn: S.s1 + 0.9,
  pick: { A: S.s1 + 1.7, B: S.s1 + 3.2, C: S.s1 + 4.5 },
  seeAll: S.s1 + 6.4,
  // 2 matchmaker
  crownIn: S.s2 + 0.2, leaseIn: S.s2 + 0.5, renew: [S.s2 + 1.3, S.s2 + 4.3, S.s2 + 7.3],
  tick0: S.s2 + 2.4, teams: S.s2 + 3.55, reserve: S.s2 + 5.4, rowIn: S.s2 + 5.1, msIn: S.s2 + 5.95,
  record: S.s2 + 6.6, recordIn: S.s2 + 7.1, mtickets: S.s2 + 7.7,
  // 3 found + teleport
  ping: { A: S.s3 + 0.4, B: S.s3 + 0.9, C: S.s3 + 1.4 },
  tp: { A: S.s3 + 2.6, B: S.s3 + 3.0, C: S.s3 + 3.05 }, mikaLeft: S.s3 + 3.4,
  close: { A: S.s3 + 4.3, B: S.s3 + 4.6 }, crownFall: S.s3 + 4.7, drain: S.s3 + 5.3, crownC: S.s3 + 7.0,
  // 4 match server
  readRec: S.s4 + 0.2, wait0: S.s4 + 0.9, wait1: S.s4 + 2.7, bot: S.s4 + 2.8, duel: S.s4 + 3.5,
  rounds: [[S.s4 + 4.1, "blue"], [S.s4 + 4.8, "pink"], [S.s4 + 8.4, "blue"], [S.s4 + 9.0, "blue"]], wins: S.s4 + 9.15,
  kaiDrop: S.s4 + 5.4, kaiFly: S.s4 + 5.75, kaiRec: S.s4 + 6.75, kaiBack: S.s4 + 7.2, back: S.s4 + 9.9, msOut: S.s4 + 10.9,
  // 5 alone + solo
  pickJ: S.s5 + 0.2, ff0: S.s5 + 1.2, addBots: S.s5 + 2.85, tickJ: S.s5 + 2.95, botsJ: S.s5 + 3.05, teamsJ: S.s5 + 3.4,
  keyJ: S.s5 + 3.45, recJ: S.s5 + 3.55, mbIn: S.s5 + 3.85, recJIn: S.s5 + 4.0, mticketJ: S.s5 + 4.15, pingJ: S.s5 + 4.25,
  tpJ: S.s5 + 5.85, pickZ: S.s5 + 6.85, soloKey: S.s5 + 7.4, ms2In: S.s5 + 7.55, tpZ: S.s5 + 7.95,
  // 6 testing
  clear: S.s6, studioIn: S.s6 + 0.4, pubIn: S.s6 + 3.6,
};
// derived per-searcher times (pick -> click -> banner -> ticket)
const PICK = {};
for (const k of ["A", "B", "C"]) { const p = T.pick[k]; PICK[k] = { pop: p, click: p + 0.3, banner: p + 0.45, ticket: p + 0.75, land: p + 1.3 }; }
PICK.D = { pop: T.pickJ, click: T.pickJ + 0.25, banner: T.pickJ + 0.4, ticket: T.pickJ + 0.6, land: T.pickJ + 1.15 };
PICK.Z = { pop: T.pickZ, click: T.pickZ + 0.3, banner: T.pickZ + 0.45 };
for (const k of ["A", "B", "C"]) T.ping[k] = Math.max(T.ping[k], T.mtickets + 0.8);
// a lobby server pings (line reaches TICKETS at +0.32), the ticket flies up (0.45 s): MATCH FOUND! when it arrives
const FOUND = { A: T.ping.A + 0.75, B: T.ping.B + 0.75, C: T.ping.C + 0.75, D: T.pingJ + 0.75 };

// ------------------------------------------------------------------ geometry (design px)
const CW = 420, CH = 232, CY = 176;
const CARD = { A: { x: 60 }, B: { x: 520 }, C: { x: 980 }, D: { x: 1440 } };
const slotX = (c, i) => CARD[c].x + CW / 2 + (i - 1.5) * 95;
const SLOT_Y = CY + 166;
const BANNER_S = 0.62, BANNER_W = 604.6, BANNER_H = 110.3;
const bannerXY = (c) => [CARD[c].x + (CW - BANNER_W * BANNER_S) / 2, CY + 48];
const STORE = { x: 60, y: 452, w: 1800, h: 216 };
const SY = 498, SH = 158;
const LANE = { x: 84, y: SY, w: 948, h: SH }, LEASE = { x: 1048, y: SY, w: 192, h: SH };
const MATCHES = { x: 1256, y: SY, w: 290, h: SH }, TICKETS = { x: 1562, y: SY, w: 274, h: SH };
const ROW3 = { x: 60, y: 712, w: 1800, h: 338 };
const MS = { x: 560, y: 742, w: 800, h: 298 }, MB = { x: 84, y: 742, w: 620, h: 298 }, MS2 = { x: 1216, y: 742, w: 620, h: 298 };
const SOCK_Y = 884;
const SOCKS = {
  MS: { b1: MS.x + 120, b2: MS.x + 230, p1: MS.x + 570, p2: MS.x + 680 },
  MB: { b1: MB.x + 92, b2: MB.x + 194, p1: MB.x + 426, p2: MB.x + 528 },
  MS2: { s1: MS2.x + 310 },
};
const TICKET_Y = 598;
const LANE_X = { party: 215, kai: 426, mika: 610, jett: 200 };
const BOTS_J = [[352, "blue"], [500, "pink"], [590, "pink"]]; // the bots that join Jett (scene 5), lane x
const MT = { liam: [1633, 574], nova: [1766, 574], kai: [1633, 627], mika: [1766, 627], jett: [1633, 574] };

// ------------------------------------------------------------------ assets
const IMG = {};
const loadImg = (k, src) => new Promise((r) => { const im = new Image(); im.onload = () => { IMG[k] = im; r(); }; im.onerror = () => { console.error("missing image", src); r(); }; im.src = src; });
let BG = null, DOTS = null, DOTS_BIG = null;
const FS = {}; // banner text sizes, measured against the Figma export

function makeBg() {
  const c = document.createElement("canvas"); c.width = W; c.height = H; const g = c.getContext("2d");
  const lg = g.createLinearGradient(0, 0, 0, H); lg.addColorStop(0, NAVY2); lg.addColorStop(1, NAVY); g.fillStyle = lg; g.fillRect(0, 0, W, H);
  for (const [x, y, r, col, a] of [[150, 1010, 620, BLUE, 0.11], [1800, 90, 560, PINK, 0.08], [1700, 1050, 420, LIME, 0.045]]) {
    const rg = g.createRadialGradient(x, y, 0, x, y, r); rg.addColorStop(0, rgba(col, a)); rg.addColorStop(1, rgba(col, 0)); g.fillStyle = rg; g.fillRect(0, 0, W, H);
  }
  for (let y = 7, row = 0; y < H; y += 14, row++) for (let x = 7 + (row % 2) * 7; x < W; x += 14) {
    const k = Math.pow(y / H, 1.8); g.fillStyle = `rgba(118,126,190,${(0.035 + 0.075 * k).toFixed(3)})`; g.beginPath(); g.arc(x, y, 0.6 + 1.2 * k, 0, PI2); g.fill();
  }
  return c;
}
function makeDots(step, r, col) {
  const c = document.createElement("canvas"); c.width = c.height = step; const g = c.getContext("2d");
  g.fillStyle = col; g.beginPath(); g.arc(step / 2, step / 2, r, 0, PI2); g.fill();
  return ctx.createPattern(c, "repeat");
}

// ------------------------------------------------------------------ drawing primitives
function txt(s, x, y, o = {}) {
  const size = o.size || 24;
  ctx.save();
  ctx.font = `${size}px ${o.font || F}`;
  ctx.textAlign = o.align || "center"; ctx.textBaseline = o.base || "middle";
  if (o.alpha !== undefined) ctx.globalAlpha *= o.alpha;
  const sw = o.sw === undefined ? Math.max(3, size * 0.2) : o.sw;
  if (sw > 0) {
    ctx.lineJoin = "round"; ctx.lineWidth = sw; ctx.strokeStyle = o.stroke || INK;
    if (o.drop !== false) ctx.strokeText(s, x, y + Math.max(1, size * 0.05));
    ctx.strokeText(s, x, y);
  }
  ctx.fillStyle = o.color || "#fff"; ctx.fillText(s, x, y);
  ctx.restore();
}
function measure(s, size, font = F) { ctx.save(); ctx.font = `${size}px ${font}`; const w = ctx.measureText(s).width; ctx.restore(); return w; }
function rr(x, y, w, h, r) { ctx.beginPath(); ctx.roundRect(x, y, w, h, r); }
// a with-transform block: scale/rotate about (cx, cy), multiply alpha
function withT(cx, cy, s, rotDeg, a, fn) {
  if (a <= 0.002 || s <= 0.001) return;
  ctx.save(); ctx.globalAlpha *= a; ctx.translate(cx, cy); if (rotDeg) ctx.rotate((rotDeg * Math.PI) / 180); ctx.scale(s, s); ctx.translate(-cx, -cy); fn(); ctx.restore();
}
// the banner's panel look (Figma "Panel" 1160:244: navy, halftone, grain, top edge) + its lavender offset shadow
function panel(x, y, w, h, o = {}) {
  const r = o.r ?? 12;
  ctx.save();
  if (o.shadow !== false) { rr(x + (o.off ?? 8), y + (o.off ?? 8) + 1, w, h, r); ctx.fillStyle = o.shadowColor || "rgba(190,184,255,0.26)"; ctx.fill(); }
  rr(x, y, w, h, r); ctx.fillStyle = o.fill || NAVY; ctx.fill();
  ctx.save(); rr(x, y, w, h, r); ctx.clip();
  const ga = ctx.globalAlpha; ctx.fillStyle = DOTS; ctx.globalAlpha = ga * (o.halftone ?? 0.8); ctx.fillRect(x, y + h * 0.35, w, h * 0.65);
  ctx.globalAlpha = ga;
  const fade = ctx.createLinearGradient(0, y + h * 0.35, 0, y + h); fade.addColorStop(0, o.fill || NAVY); fade.addColorStop(1, rgba(o.fill || NAVY, 0));
  ctx.fillStyle = fade; ctx.fillRect(x, y + h * 0.35, w, h * 0.65);
  ctx.fillStyle = o.edge || "#1b2342"; ctx.fillRect(x, y, w, 2);
  ctx.restore();
  if (o.border) { rr(x, y, w, h, r); ctx.lineWidth = o.borderW || 3; ctx.strokeStyle = o.border; ctx.setLineDash(o.dash || []); ctx.stroke(); ctx.setLineDash([]); }
  ctx.restore();
}
function dashedBox(x, y, w, h, r, col, a = 1, dash = [10, 9], lw = 2.5) {
  ctx.save(); ctx.globalAlpha *= a; rr(x, y, w, h, r); ctx.setLineDash(dash); ctx.lineWidth = lw; ctx.strokeStyle = col; ctx.stroke(); ctx.restore();
}
function pill(x, y, w, h, fill, stroke, lw = 2) { rr(x, y, w, h, h / 2); ctx.fillStyle = fill; ctx.fill(); if (stroke) { ctx.lineWidth = lw; ctx.strokeStyle = stroke; ctx.stroke(); } }

// the Figma Matchmaking Banner (1160:242), drawn from its own exports at its own layer boxes
function banner(x, y, s, o = {}) {
  ctx.save(); ctx.translate(x, y); ctx.scale(s, s);
  rr(8.02, 9.02, 595.55, 100.26, 3); ctx.fillStyle = "rgba(196,190,255,0.40)"; ctx.fill();
  if (IMG.panel) ctx.drawImage(IMG.panel, 0, 0, 596.55, 102.27);
  if (o.glow) { ctx.save(); rr(0, 0, 596.55, 102.27, 3); ctx.lineWidth = 5; ctx.strokeStyle = rgba(o.glowColor || LIME, o.glow); ctx.stroke(); ctx.restore(); }
  if (IMG.icon) ctx.drawImage(IMG.icon, 17.04, 15.04, 96.25, 75.2);
  ctx.textBaseline = "alphabetic"; ctx.textAlign = "left";
  ctx.font = `${FS.mode}px ${F}`; ctx.fillStyle = "#fff"; ctx.fillText(o.mode || "2V2", 130.4, 50.6);
  ctx.font = `${FS.status}px ${F}`; ctx.fillStyle = o.statusColor || GREY; ctx.fillText(o.status || "", 134.6, 81.6);
  ctx.textAlign = "left"; ctx.font = `${FS.timer}px ${F}`; ctx.fillStyle = "#fff"; ctx.fillText(o.timer ?? "0:00", 396.7, 66.0);
  const ba = o.back ?? 1;
  if (ba > 0.01 && IMG.back) { ctx.save(); ctx.globalAlpha *= ba; ctx.translate(561, 51); const bs = o.backS ?? 1; ctx.scale(bs, bs); ctx.drawImage(IMG.back, -25, -25, 50, 50); ctx.restore(); }
  ctx.restore();
}

// player tokens: a round headshot with a ring (Liam = the real headshot; the rest are drawn, Roblox-style)
const LOOKS = {
  liam: { img: "liam" },
  nova: { skin: "#f2c9a0", hair: "#7c4dff", shirt: "#4a35a8", bg: "#6a55e0" },
  kai: { skin: "#b97a4a", hair: "#1d1d26", hat: "#e8423a", shirt: "#2a6f9e", bg: "#2f86c9" },
  mika: { skin: "#ffd9b8", hair: "#ff5fae", shirt: "#3d3d4f", bg: "#e35da8" },
  rex: { skin: "#e0ac69", hair: "#3a2a1a", shirt: "#2f9e5a", bg: "#3aa86a" },
  jett: { skin: "#8d5524", hair: "#111111", hat: "#2fd36b", shirt: "#f0b429", bg: "#e09b20" },
  zoe: { skin: "#f1c27d", hair: "#ff8a2a", shirt: "#7a3fd1", bg: "#ff9a3a" },
  you: { skin: "#f7d7a8", hair: "#3a3a48", hat: "#a2f00c", shirt: "#2b2f45", bg: "#5866c9" },
  alt: { skin: "#c68642", hair: "#ffd23a", shirt: "#d33f6b", bg: "#cf4f86" },
  bot: { bot: true },
};
function head(r, L) {
  const g = ctx.createLinearGradient(0, -r, 0, r); g.addColorStop(0, shadeC(L.bg, 0.25)); g.addColorStop(1, shadeC(L.bg, -0.35));
  ctx.fillStyle = g; ctx.fillRect(-r, -r, 2 * r, 2 * r);
  ctx.fillStyle = L.shirt; rr(-0.85 * r, 0.62 * r, 1.7 * r, 0.9 * r, 0.3 * r); ctx.fill();
  ctx.fillStyle = L.skin; rr(-0.6 * r, -0.56 * r, 1.2 * r, 1.12 * r, 0.3 * r); ctx.fill();
  if (L.hat) {
    ctx.fillStyle = L.hat; rr(-0.64 * r, -0.78 * r, 1.28 * r, 0.5 * r, [0.32 * r, 0.32 * r, 0.05 * r, 0.05 * r]); ctx.fill();
    rr(-0.1 * r, -0.36 * r, 0.9 * r, 0.14 * r, 0.06 * r); ctx.fill();
  } else {
    ctx.fillStyle = L.hair; rr(-0.66 * r, -0.72 * r, 1.32 * r, 0.42 * r, [0.36 * r, 0.36 * r, 0.08 * r, 0.08 * r]); ctx.fill();
    rr(-0.66 * r, -0.46 * r, 0.22 * r, 0.44 * r, 0.08 * r); ctx.fill();
  }
  ctx.fillStyle = "#1a1420";
  for (const sx of [-1, 1]) { ctx.beginPath(); ctx.ellipse(sx * 0.22 * r, -0.04 * r, 0.075 * r, 0.11 * r, 0, 0, PI2); ctx.fill(); }
  ctx.strokeStyle = "#1a1420"; ctx.lineWidth = 0.075 * r; ctx.lineCap = "round"; ctx.beginPath(); ctx.arc(0, 0.12 * r, 0.22 * r, 0.2 * Math.PI, 0.8 * Math.PI); ctx.stroke();
}
function botHead(r) {
  const g = ctx.createLinearGradient(0, -r, 0, r); g.addColorStop(0, "#5a6584"); g.addColorStop(1, "#22273a"); ctx.fillStyle = g; ctx.fillRect(-r, -r, 2 * r, 2 * r);
  ctx.fillStyle = "#30364c"; rr(-0.85 * r, 0.64 * r, 1.7 * r, 0.9 * r, 0.3 * r); ctx.fill();
  ctx.strokeStyle = "#c9d1e0"; ctx.lineWidth = 0.09 * r; ctx.beginPath(); ctx.moveTo(0, -0.5 * r); ctx.lineTo(0, -0.8 * r); ctx.stroke();
  ctx.fillStyle = LIME; ctx.beginPath(); ctx.arc(0, -0.84 * r, 0.12 * r, 0, PI2); ctx.fill();
  ctx.fillStyle = "#b8c1d3"; rr(-0.62 * r, -0.56 * r, 1.24 * r, 1.1 * r, 0.28 * r); ctx.fill();
  ctx.fillStyle = "#141826"; rr(-0.48 * r, -0.3 * r, 0.96 * r, 0.44 * r, 0.2 * r); ctx.fill();
  ctx.fillStyle = "#5ff2ff"; for (const sx of [-1, 1]) { ctx.beginPath(); ctx.arc(sx * 0.21 * r, -0.08 * r, 0.1 * r, 0, PI2); ctx.fill(); }
  ctx.fillStyle = "#8f98ab"; rr(-0.26 * r, 0.28 * r, 0.52 * r, 0.1 * r, 0.05 * r); ctx.fill();
}
function avatar(x, y, d, look, o = {}) {
  const L = LOOKS[look] || LOOKS.you, r = d / 2;
  ctx.save(); ctx.translate(x, y);
  if (o.rot) ctx.rotate((o.rot * Math.PI) / 180);
  ctx.scale(o.sx ?? o.s ?? 1, o.sy ?? o.s ?? 1);
  ctx.globalAlpha *= o.a ?? 1;
  if (o.grey) ctx.filter = `grayscale(${o.grey}) brightness(${1 - 0.3 * o.grey})`;
  ctx.beginPath(); ctx.arc(0, 0, r + 3, 0, PI2); ctx.fillStyle = INK; ctx.fill();
  ctx.beginPath(); ctx.arc(0, 0, r, 0, PI2); ctx.fillStyle = o.ring || "#ffffff"; ctx.fill();
  const ri = r - Math.max(3, d * 0.07);
  ctx.save(); ctx.beginPath(); ctx.arc(0, 0, ri, 0, PI2); ctx.clip();
  if (L.img && IMG[L.img]) ctx.drawImage(IMG[L.img], -ri, -ri, ri * 2, ri * 2); else if (L.bot) botHead(ri); else head(ri, L);
  ctx.restore();
  ctx.restore();
}
function crown(x, y, s = 1, rot = 0, a = 1) {
  withT(x, y, s, rot, a, () => {
    ctx.save(); ctx.translate(x, y);
    const p = new Path2D("M-24,12 L-27,-12 L-13,0 L0,-19 L13,0 L27,-12 L24,12 Z");
    ctx.lineJoin = "round"; ctx.lineWidth = 7; ctx.strokeStyle = INK; ctx.stroke(p);
    const g = ctx.createLinearGradient(0, -19, 0, 12); g.addColorStop(0, "#fff08a"); g.addColorStop(1, "#f2a21a"); ctx.fillStyle = g; ctx.fill(p);
    ctx.fillStyle = "#d9861a"; ctx.fillRect(-23, 6, 46, 6);
    for (const [bx, by] of [[-27, -14], [0, -21], [27, -14]]) { ctx.beginPath(); ctx.arc(bx, by, 4.2, 0, PI2); ctx.fillStyle = INK; ctx.fill(); ctx.beginPath(); ctx.arc(bx, by, 2.6, 0, PI2); ctx.fillStyle = "#fff6b0"; ctx.fill(); }
    ctx.beginPath(); ctx.arc(0, 2, 4.2, 0, PI2); ctx.fillStyle = PINK; ctx.fill();
    ctx.restore();
  });
}
function keyIcon(x, y, s = 1, rot = 0, a = 1) {
  withT(x, y, s, rot, a, () => {
    ctx.save(); ctx.translate(x, y);
    const p = new Path2D("M-16,-9 a9,9 0 1,0 0.01,0 Z M-8,-3 L16,-3 L16,3 L12,3 L12,9 L7,9 L7,3 L-8,3 Z");
    ctx.lineJoin = "round"; ctx.lineWidth = 6; ctx.strokeStyle = INK; ctx.stroke(p);
    ctx.fillStyle = GOLD; ctx.fill(p, "nonzero");
    ctx.beginPath(); ctx.arc(-16, 0, 3.4, 0, PI2); ctx.fillStyle = INK; ctx.fill();
    ctx.restore();
  });
}
function serverIcon(x, y, s = 1, col = LAV) {
  ctx.save(); ctx.translate(x, y); ctx.scale(s, s);
  for (let i = 0; i < 3; i++) { rr(-11, -12 + i * 8.5, 22, 6.5, 2); ctx.fillStyle = INK; ctx.fill(); rr(-10, -11 + i * 8.5, 20, 5, 2); ctx.fillStyle = col; ctx.fill(); ctx.fillStyle = INK; ctx.fillRect(4, -9.6 + i * 8.5, 3, 2.2); }
  ctx.restore();
}
function storeIcon(x, y, s = 1) {
  ctx.save(); ctx.translate(x, y); ctx.scale(s, s); ctx.lineWidth = 3;
  for (let i = 2; i >= 0; i--) {
    ctx.beginPath(); ctx.ellipse(0, -8 + i * 9, 13, 5, 0, 0, PI2); ctx.fillStyle = i === 0 ? LAV : "#6f69b8"; ctx.strokeStyle = INK; ctx.fill(); ctx.stroke();
    if (i > 0) { ctx.fillStyle = "#6f69b8"; ctx.fillRect(-13, -8 + (i - 1) * 9, 26, 9); ctx.beginPath(); ctx.moveTo(-13, -8 + (i - 1) * 9); ctx.lineTo(-13, -8 + i * 9); ctx.moveTo(13, -8 + (i - 1) * 9); ctx.lineTo(13, -8 + i * 9); ctx.stroke(); }
  }
  ctx.beginPath(); ctx.ellipse(0, -8, 13, 5, 0, 0, PI2); ctx.fillStyle = LAV; ctx.fill(); ctx.stroke();
  ctx.restore();
}
function ring(x, y, r, frac, col, lw = 5, a = 1, bg = "rgba(255,255,255,0.12)") {
  ctx.save(); ctx.globalAlpha *= a; ctx.lineCap = "round";
  ctx.beginPath(); ctx.arc(x, y, r, 0, PI2); ctx.lineWidth = lw; ctx.strokeStyle = bg; ctx.stroke();
  if (frac > 0.002) { ctx.beginPath(); ctx.arc(x, y, r, -Math.PI / 2, -Math.PI / 2 + PI2 * clamp(frac, 0, 1)); ctx.strokeStyle = col; ctx.stroke(); }
  ctx.restore();
}
function threeDots(x, y, t, sp = 30, r0 = 7, a = 1) {
  for (let i = 0; i < 3; i++) {
    const ph = ((t * 2 - i / 3) % 1 + 1) % 1; const k = ph < 0.5 ? Math.sin(ph * 2 * Math.PI) : 0;
    ctx.save(); ctx.globalAlpha *= a; ctx.beginPath(); ctx.arc(x + (i - 1) * sp, y, r0 * (1 + 0.55 * Math.max(0, k)), 0, PI2); ctx.fillStyle = "#fff"; ctx.fill(); ctx.restore();
  }
}
function curve(p0, p3, lift = 120, lift2 = null) {
  const dx = p3[0] - p0[0];
  return [p0, [p0[0] + dx * 0.18, p0[1] - lift], [p3[0] - dx * 0.18, p3[1] - (lift2 ?? lift)], p3];
}
function bez(c, u) {
  const m = 1 - u;
  return [m * m * m * c[0][0] + 3 * m * m * u * c[1][0] + 3 * m * u * u * c[2][0] + u * u * u * c[3][0], m * m * m * c[0][1] + 3 * m * m * u * c[1][1] + 3 * m * u * u * c[2][1] + u * u * u * c[3][1]];
}
function strokeCurve(c, u0, u1, col, lw, dash, off = 0, a = 1) {
  if (u1 <= u0) return;
  ctx.save(); ctx.globalAlpha *= a; ctx.beginPath(); const n = 40;
  for (let i = 0; i <= n; i++) { const p = bez(c, lerp(u0, u1, i / n)); i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1]); }
  ctx.lineWidth = lw; ctx.strokeStyle = col; ctx.lineCap = "round"; ctx.setLineDash(dash || []); ctx.lineDashOffset = off; ctx.stroke(); ctx.restore();
}
function splatDrops(x, y, t, t0, col, n = 8, rad = 40, seed = 1, ts = 1.6) {
  const lt = t - t0; if (lt <= 0 || lt > K.dropEnd(ts)) return;
  const list = K.drops(n, { Distance: [0.3, 1.0], Size: [6, 13], Hold: 0.2 }, seed);
  ctx.save(); ctx.fillStyle = col;
  for (const d of list) { const q = K.drop(lt, d, rad, { Squash: 0.6 }, ts); if (!q) continue; ctx.save(); ctx.globalAlpha *= q.a; ctx.translate(x + q.x, y + q.y); ctx.rotate((q.rot * Math.PI) / 180); ctx.beginPath(); ctx.ellipse(0, 0, q.w / 2, q.h / 2, 0, 0, PI2); ctx.fill(); ctx.restore(); }
  ctx.restore();
}
function burstRing(x, y, t, t0, col, r = 50, ts = 1.4) {
  const b = K.burst(t - t0, ts); if (b.a <= 0.01) return;
  ctx.save(); ctx.globalAlpha *= b.a; ctx.beginPath(); ctx.arc(x, y, r * b.s, 0, PI2); ctx.lineWidth = 5; ctx.strokeStyle = col; ctx.stroke(); ctx.restore();
}
function chip(x, y, text, o = {}) {
  const size = o.size || 17; const w = measure(text, size, o.font || F) + (o.pad ?? 26) + (o.icon ? 26 : 0); const h = o.h || size + 14;
  withT(x, y, o.s ?? 1, o.rot || 0, o.a ?? 1, () => {
    pill(x - w / 2, y - h / 2, w, h, o.fill || "#151a38", o.stroke || INK, 3);
    if (o.icon === "key") keyIcon(x - w / 2 + 22, y, 0.6);
    txt(text, x + (o.icon ? 12 : 0), y + 1, { size, color: o.color || "#fff", sw: o.sw ?? 0, font: o.font });
  });
}

// ------------------------------------------------------------------ scene state
// focus: per-group brightness that eases between scenes (1 = in focus)
const FOCUS = [
  [0, { A: 1, B: 1, C: 1, D: 1, lane: 1, lease: 1, matches: 1, tickets: 1, row3: 1 }],
  [S.s2, { A: 0.45, C: 0.45, D: 0.45 }],
  [S.s3, { A: 1, B: 1, C: 1, D: 0.45, lane: 0.5, matches: 0.55 }],
  [S.s4, { C: 0.45, D: 0.45, lane: 0.4, lease: 0.45, tickets: 0.45, matches: 1 }],
  [T.kaiFly + 0.2, { D: 1 }], [T.kaiBack + 0.9, { D: 0.45 }], [T.back, { C: 1 }],
  [S.s5, { C: 0.5, D: 1, lane: 1, lease: 1, tickets: 1, matches: 1 }],
];
function focus(g, t) { // keyframes that name a group are >= 0.45 s apart, so the value before each one has settled
  let cur = 1, before = 1, at = -10;
  for (const [ft, map] of FOCUS) { if (ft > t) break; if (map[g] !== undefined) { before = cur; cur = map[g]; at = ft; } }
  return lerp(before, cur, inOutSine(prog(t, at, 0.45)));
}

// players: where each one is (a card slot or a match-server socket) and when they fly
const PL = {
  liam: { name: "Liam", look: "liam", team: "blue", path: [[0, "A", 1], [T.tp.A, "MS", "b1"], [T.back, "C", 0]] },
  nova: { name: "Nova", look: "nova", team: "blue", path: [[0, "A", 2], [T.tp.A + 0.1, "MS", "b2"], [T.back + 0.1, "C", 3]] },
  kai: { name: "Kai", look: "kai", team: "pink", path: [[0, "B", 1.5], [T.tp.B, "MS", "p1"], [T.kaiFly, "D", 3], [T.kaiBack, "MS", "p1"], [T.back + 0.2, "C", 1]] },
  mika: { name: "Mika", look: "mika", team: "pink", path: [[0, "C", 1]], leave: T.mikaLeft },
  rex: { name: "Rex", look: "rex", path: [[0, "C", 2]] },
  jett: { name: "Jett", look: "jett", team: "blue", path: [[0, "D", 1], [T.tpJ, "MB", "b1"]] },
  zoe: { name: "Zoe", look: "zoe", path: [[0, "D", 2], [T.tpZ, "MS2", "s1"]] },
};
const FLY = 0.85;
const APPEAR = { liam: 0.62, nova: 0.68, kai: 0.74, mika: 0.8, rex: 0.86, jett: 0.92, zoe: 0.98 };
function placeXY(p) { if (CARD[p[1]]) return [slotX(p[1], p[2]), SLOT_Y]; return [SOCKS[p[1]][p[2]], SOCK_Y]; }
function playerState(id, t) {
  const P = PL[id]; const path = P.path;
  let i = 0; while (i + 1 < path.length && t >= path[i + 1][0]) i++;
  const cur = path[i], nxt = path[i + 1];
  const st = { where: cur[1], x: 0, y: 0, s: 1, flying: false, landT: cur[0] + FLY };
  const here = placeXY(cur);
  if (i > 0 && t < cur[0] + FLY) {
    const from = placeXY(path[i - 1]); const up = here[1] < from[1];
    const c = up ? curve(from, here, 150, 120) : curve(from, here, 110, 150);
    const u = inOutSine(prog(t, cur[0], FLY));
    const q = bez(c, u); st.x = q[0]; st.y = q[1]; st.flying = true; st.curve = c; st.u = u; st.s = 1 - 0.18 * Math.sin(Math.PI * u); st.where = "air"; st.from = path[i - 1][1];
  } else { st.x = here[0]; st.y = here[1]; }
  st.next = nxt;
  return st;
}

// ------------------------------------------------------------------ the scene
let G = { t: 0, captions: true };

function drawBackground() { ctx.drawImage(BG, 0, 0); }

function cardLand(k, t) { return landAt(t, T.cardIn[k], "Panel", 4, k === "B" || k === "D" ? -1 : 1); }
function cardClosed(k, t) { return T.close[k] !== undefined && t >= T.close[k]; }

function drawLobbyCard(k, t) {
  const c = CARD[k]; const x = c.x, y = CY;
  if (t < T.cardIn[k]) return;
  const L = cardLand(k, t);
  let s = L.s, a = L.a, rot = L.r;
  if (cardClosed(k, t)) {
    const D = dryAt(t, T.close[k], 2.6); s *= D.s; a *= D.a;
    const pa = prog(t, T.close[k] + 0.25, 0.35) * focus(k, t);
    dashedBox(x, y, CW, CH, 14, DIM, pa);
    txt(`SERVER ${k} · closed (empty)`, x + CW / 2, y + CH / 2, { size: 22, color: DIM, sw: 0, alpha: pa });
    if (a <= 0.01) return;
  }
  const f = focus(k, t);
  withT(x + CW / 2, y + CH / 2, s, rot, a * f, () => {
    panel(x, y, CW, CH, { r: 14 });
    serverIcon(x + 30, y + 27, 0.95);
    txt(`LOBBY SERVER ${k}`, x + 50, y + 27, { size: 23, align: "left", sw: 5 });
    const n = countIn(k, t);
    txt(`· ${n} player${n === 1 ? "" : "s"}`, x + 58 + measure(`LOBBY SERVER ${k}`, 23), y + 28, { size: 17, align: "left", color: GREY, sw: 0 });
    drawCardBanner(k, t);
  });
}
function countIn(k, t) {
  let n = 0;
  for (const id in PL) { if (!playerVisible(id, t)) continue; const st = playerState(id, t); if (st.where === k && !st.flying) n++; }
  return n;
}
function playerVisible(id, t) {
  const P = PL[id]; const first = P.path[0][1];
  if (t < T.cardIn[first] + APPEAR[id]) return false;
  if (P.leave && t > P.leave + 0.6) return false;
  return true;
}

// what the searching player in each card sees (the Figma banner, 0.62 scale)
function cardBannerState(k, t) {
  // phases: search (MATCHMAKING... / ADDING BOTS... / STARTING...) -> found (MATCH FOUND!) -> tp (the banner becomes the
  // teleport screen until the player has arrived) -> gone
  let st = null;
  if (k === "D") {
    if (t >= PICK.Z.banner && t < T.tpZ + FLY + 0.45) st = { start: PICK.Z.banner, mode: "SOLO", status: "STARTING" + dots(t - PICK.Z.banner), timer: "0:00", tp: T.tpZ - 0.3, gone: T.tpZ + FLY + 0.1, sub: "SOLO · TIDEWATER", solo: true };
    else if (t >= PICK.D.banner && t < T.tpJ + FLY + 0.45) {
      st = { start: PICK.D.banner, mode: "2V2", tp: T.tpJ - 0.3, gone: T.tpJ + FLY + 0.1, sub: "2V2 DUEL · TIDEWATER" };
      st.timer = mmss(jettAge(Math.min(t, FOUND.D)));
      if (t >= FOUND.D) { st.status = "MATCH FOUND!"; st.statusColor = FOUND_LIME; st.found = FOUND.D; }
      else if (t >= T.addBots) st.status = "ADDING BOTS" + dots(t - T.addBots);
      else st.status = "MATCHMAKING" + dots(t - st.start);
      st.ff = t >= T.ff0 && t < T.addBots;
    }
  } else {
    const P = PICK[k]; if (t < P.banner) return null;
    const tp = T.tp[k];
    st = { start: P.banner, mode: "2V2", tp: tp - 0.3, gone: k === "C" ? T.mikaLeft + 0.1 : tp + FLY + 0.1, sub: "2V2 DUEL · TIDEWATER" };
    st.timer = mmss(Math.min(t, FOUND[k]) - P.ticket);
    if (t >= FOUND[k]) { st.status = "MATCH FOUND!"; st.statusColor = FOUND_LIME; st.found = FOUND[k]; } else st.status = "MATCHMAKING" + dots(t - P.banner);
  }
  if (!st || t >= st.gone + 0.35) return null;
  st.phase = t >= st.tp ? "tp" : st.found ? "found" : "search";
  return st;
}
// the teleport screen (loading screen V2 look, D9) drawn in the banner's own box: three dots + TELEPORTING
function jettAge(t) { // 1x until the fast-forward, then x12 to 0:20
  const t0 = PICK.D.ticket; if (t < T.ff0) return Math.max(0, t - t0);
  return Math.min(20, T.ff0 - t0 + (t - T.ff0) * 12);
}
function drawCardBanner(k, t) {
  const st = cardBannerState(k, t); if (!st) return;
  const [bx, by] = bannerXY(k);
  const cx = bx + (BANNER_W * BANNER_S) / 2, cy = by + (BANNER_H * BANNER_S) / 2;
  const L = landAt(t, st.start, "Splat", 4, k === "B" ? -1 : 1);
  let s = L.s, a = L.a;
  if (t > st.gone) { const D = dryAt(t, st.gone, 1.6); s *= D.s; a *= D.a; }
  if (st.phase !== "tp" || t < st.tp + 0.2) {
    const glow = st.found ? 0.9 * win(t, st.found, st.found + 1.4, 0.08, 0.6) : 0;
    const pulse = st.found ? K.punch(t - st.found, 1.08, 1.2) : 1;
    const fa = st.phase === "tp" ? 1 - prog(t, st.tp, 0.2) : 1;
    withT(cx, cy, s * pulse, L.r * 0.5, a * fa, () => banner(bx, by, BANNER_S, { mode: st.mode, status: st.status, statusColor: st.statusColor, timer: st.timer, glow, back: st.found ? 1 - prog(t, st.found, 0.25) : 1 }));
  }
  if (st.phase === "tp") withT(cx, cy, s * K.punch(t - st.tp, 1.06, 1.2), 0, a * prog(t, st.tp, 0.2), () => teleportPanel(bx, by, BANNER_S, t, st.sub));
  if (st.ff) chip(bx + BANNER_W * BANNER_S - 30, by - 8, "⏩ ×12", { size: 15, fill: "#2a2350", color: YEL, a: win(t, T.ff0, T.addBots, 0.15, 0.2), h: 24, pad: 18 });
}
// the teleport screen (loading screen V2 look, D9) over the card while its players move
function drawStore(t) {
  if (t < T.storeIn) return;
  const L = landAt(t, T.storeIn, "Panel", 4);
  withT(STORE.x + STORE.w / 2, STORE.y + STORE.h / 2, lerp(0.95, 1, (L.s - 0.6) / 0.4), 0, L.a, () => {
    panel(STORE.x, STORE.y, STORE.w, STORE.h, { r: 18, fill: BAND, halftone: 0.5, shadowColor: "rgba(162,240,12,0.13)", border: "#262d5c", borderW: 2 });
    storeIcon(STORE.x + 34, STORE.y + 26, 0.85);
    txt("MEMORYSTORE", STORE.x + 58, STORE.y + 25, { size: 23, align: "left", color: LAV, sw: 5 });
    txt("shared by every server", STORE.x + 58 + measure("MEMORYSTORE", 23) + 14, STORE.y + 26, { size: 18, align: "left", color: GREY, sw: 0 });
    const slots = [[LANE, "2V2 QUEUE", "Inkwave_Queue_Duels2v2", "lane"], [LEASE, "LEASE", "Inkwave_Leases", "lease"], [MATCHES, "MATCHES", "Inkwave_Matches", "matches"], [TICKETS, "TICKETS", "Inkwave_Tickets", "tickets"]];
    slots.forEach(([R, title, mono, g], i) => {
      const sl = landAt(t, T.slotsIn + i * 0.08, "Dot", 3);
      const f = focus(g, t);
      withT(R.x + R.w / 2, R.y + R.h / 2, lerp(0.85, 1, clamp(sl.s, 0, 1.2)), 0, sl.a * f, () => {
        rr(R.x, R.y, R.w, R.h, 12); ctx.fillStyle = "rgba(2,5,16,0.72)"; ctx.fill(); ctx.lineWidth = 2; ctx.strokeStyle = "#232a55"; ctx.stroke();
        txt(title, R.x + 16, R.y + 19, { size: 20, align: "left", sw: 4 });
        txt(mono, R.x + 16, R.y + 39, { size: 13.5, align: "left", color: GREY, sw: 0, font: MONO });
      });
    });
    // oldest -> newest axis under the lane (scene 1 only)
    const axA = win(t, T.slotsIn + 0.6, T.tick0, 0.4, 0.4) * focus("lane", t);
    if (axA > 0) {
      ctx.save(); ctx.globalAlpha *= axA; ctx.strokeStyle = DIM; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(150, 647); ctx.lineTo(960, 647); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(960, 647); ctx.lineTo(950, 642); ctx.lineTo(950, 652); ctx.closePath(); ctx.fillStyle = DIM; ctx.fill(); ctx.restore();
      txt("oldest", 104, 647, { size: 15, color: DIM, sw: 0, alpha: axA, align: "left" });
      txt("newest", 970, 647, { size: 15, color: DIM, sw: 0, alpha: axA, align: "left" });
    }
  });
}

// queue tickets (in the 2V2 queue) ------------------------------------------------
const QT = [
  { id: "party", who: ["liam", "nova"], from: "A", team: "blue", x: LANE_X.party, w: 222 },
  { id: "kai", who: ["kai"], from: "B", team: "pink", x: LANE_X.kai, w: 168 },
  { id: "mika", who: ["mika"], from: "C", team: "pink", x: LANE_X.mika, w: 168 },
];
function qTicket(cx, cy, q, o = {}) {
  const w = q.w, h = 78, x = cx - w / 2, y = cy - h / 2;
  ctx.save();
  rr(x + 5, y + 6, w, h, 12); ctx.fillStyle = "rgba(190,184,255,0.22)"; ctx.fill();
  rr(x, y, w, h, 12); ctx.fillStyle = "#0d1433"; ctx.fill(); ctx.lineWidth = 3; ctx.strokeStyle = o.border || "#4a4680"; ctx.stroke();
  if (o.hi) { rr(x - 4, y - 4, w + 8, h + 8, 15); ctx.lineWidth = 4; ctx.strokeStyle = rgba(o.hiColor || LIME, o.hi); ctx.stroke(); }
  q.who.forEach((id, i) => avatar(x + 36 + i * 50, cy, 46, PL[id] ? PL[id].look : id, { ring: o.ring || "#fff" }));
  const tx = x + w - 52;
  txt(o.mode || "2V2", tx, cy - 13, { size: 23, sw: 5 });
  txt(o.age || "0:00", tx, cy + 15, { size: 17, color: GREY, sw: 0 });
  if (q.who.length > 1) { pill(x + 12, y - 11, 66, 22, LAV, INK, 2.5); txt("PARTY", x + 45, y, { size: 13, color: INK, sw: 0 }); }
  ctx.restore();
}
function ticketDropPath(q) { const P = PICK[q.from]; const ids = q.who; const ax = ids.reduce((s, id) => s + slotX(q.from, PL[id].path[0][2]), 0) / ids.length; return [[ax, SLOT_Y], [q.x, TICKET_Y]]; }
function drawQueueTickets(t) {
  const f = focus("lane", t);
  QT.forEach((q, order) => {
    const P = PICK[q.from]; if (t < P.ticket || t > T.record + 0.62) return;
    const [p0, p1] = ticketDropPath(q);
    let x = p1[0], y = p1[1], s = 1, a = 1, rot = 0;
    if (t < P.land) {
      const u = prog(t, P.ticket, P.land - P.ticket); const c = [p0, [p0[0], p0[1] - 60], [p1[0], p1[1] - 140], p1];
      [x, y] = bez(c, inOutSine(u)); s = lerp(0.45, 1, u); a = clamp((t - P.ticket) / 0.1, 0, 1); rot = 8 * Math.sin(u * Math.PI);
    } else s = landAt(t, P.land, "Dot", 3).s;
    const hiAt = T.tick0 + 0.42 + order * 0.15, hi = t > hiAt ? Math.min(1, (t - hiAt) / 0.12) * (1 - prog(t, T.teams + 0.2, 0.4)) : 0;
    const teamed = t > T.teams + 0.15;
    if (t > T.teams) x += (q.team === "blue" ? -22 : 24) * spring(t - T.teams, 1.4, 0.7);
    const g = groupFly(t, T.record, x, y);
    withT(g.x, g.y, s * g.s, rot, a * g.a * (t < T.record ? f : 1), () => qTicket(g.x, g.y, q, { hi, border: teamed ? TEAMC[q.team] : undefined, ring: teamed ? TEAMC[q.team] : undefined, age: mmss(Math.min(t, T.teams) - P.ticket) }));
    if (t >= P.land) splatDrops(p1[0], p1[1], t, P.land, LAV, 8, 70, 7 + order, 1.2);
  });
  const ba = win(t, T.teams + 0.15, T.record + 0.2, 0.3, 0.2) * f;
  if (ba > 0) {
    const sp = spring(t - T.teams, 1.4, 0.7);
    teamBracket(LANE_X.party - 22 * sp - 111, LANE_X.party - 22 * sp + 111, 643, BLUE, "TEAM BLUE", ba);
    teamBracket(LANE_X.kai + 24 * sp - 84, LANE_X.mika + 24 * sp + 84, 643, PINK, "TEAM PINK", ba);
  }
  drawJettTicket(t, f);
}
function teamBracket(x0, x1, y, col, label, a) {
  ctx.save(); ctx.globalAlpha *= a; ctx.strokeStyle = col; ctx.lineWidth = 4; ctx.lineCap = "round";
  ctx.beginPath(); ctx.moveTo(x0, y - 8); ctx.lineTo(x0, y); ctx.lineTo(x1, y); ctx.lineTo(x1, y - 8); ctx.stroke(); ctx.restore();
  const w = measure(label, 15) + 18; pill((x0 + x1) / 2 - w / 2, y - 1, w, 22, col, INK, 2.5); txt(label, (x0 + x1) / 2, y + 10, { size: 15, color: INK, sw: 0, alpha: a });
}
function drawJettTicket(t, f) {
  const P = PICK.D; if (t < P.ticket || t > T.recJ + 0.65) return;
  const q = { who: ["jett"], w: 168 };
  const p0 = [slotX("D", 1), SLOT_Y], p1 = [LANE_X.jett, TICKET_Y];
  let x = p1[0], y = p1[1], s = 1, a = 1, rot = 0;
  if (t < P.land) {
    const u = prog(t, P.ticket, P.land - P.ticket); const c = [p0, [1500, 560], [600, 400], p1];
    [x, y] = bez(c, inOutSine(u)); s = lerp(0.45, 1, u); a = clamp((t - P.ticket) / 0.1, 0, 1); rot = 8 * Math.sin(u * Math.PI);
  } else s = landAt(t, P.land, "Dot", 3).s;
  const teamed = t > T.teamsJ;
  BOTS_J.forEach(([bx, team], i) => {
    const bt = T.botsJ + i * 0.1; if (t < bt) return;
    const L = landAt(t, bt, "Dot", 3), g = groupFly(t, T.recJ, bx, TICKET_Y);
    withT(g.x, g.y, L.s * g.s, 0, L.a * g.a * f, () => {
      rr(g.x - 40, g.y - 39, 80, 78, 12); ctx.fillStyle = "#0d1433"; ctx.fill(); ctx.lineWidth = 3; ctx.strokeStyle = teamed ? TEAMC[team] : "#4a4680"; ctx.stroke();
      avatar(g.x, g.y - 8, 44, "bot", { ring: teamed ? TEAMC[team] : "#fff" });
      txt("BOT", g.x, g.y + 26, { size: 14, color: GREY, sw: 0 });
    });
    if (t < T.recJ) burstRing(bx, TICKET_Y, t, bt, LIME, 46);
  });
  const g = groupFly(t, T.recJ, x, y);
  withT(g.x, g.y, s * g.s, rot, a * g.a * f, () => qTicket(g.x, g.y, q, { ring: teamed ? BLUE : undefined, border: teamed ? BLUE : undefined, age: mmss(jettAge(Math.min(t, T.addBots))) }));
  if (t >= P.land) splatDrops(p1[0], p1[1], t, P.land, LAV, 8, 70, 11, 1.2);
  const ba = win(t, T.teamsJ, T.recJ + 0.2, 0.25, 0.2) * f;
  if (ba > 0) { teamBracket(LANE_X.jett - 84, 392, 643, BLUE, "TEAM BLUE", ba); teamBracket(460, 630, 643, PINK, "TEAM PINK", ba); }
}
// the lease (crown) ------------------------------------------------------------------
function crownHolder(t) {
  if (t < T.crownFall) return "B";
  if (t < T.crownC + 0.55) return null;
  return "C";
}
function crownSpot(k) { return [CARD[k].x + CW - 16, CY + 4]; }
const LEASE_C = [LEASE.x + LEASE.w / 2, LEASE.y + 92];
function drawLease(t) {
  if (t < T.crownIn) return;
  const f = focus("lease", t);
  const la = landAt(t, T.leaseIn, "Dot", 3);
  const fallEnd = T.crownFall + 0.6, flyEnd = T.crownC + 0.55;
  const holder = t < fallEnd ? "B" : t < flyEnd ? null : "C";
  // the holder renews its 10 s lease every 5 s (PLAN / BACKEND); it still reads the queue every 1 s (the lime beams)
  const r0 = T.crownIn + 0.6, tl = Math.min(t, T.crownFall);
  const lastR = tl < r0 ? T.leaseIn : r0 + 5 * Math.floor((tl - r0) / 5);
  const left = 1 - (tl - lastR) / 10;
  let frac;
  if (t < T.drain) frac = left;
  else if (t < T.crownC) frac = lerp(left, 0, prog(t, T.drain, T.crownC - 0.25 - T.drain));
  else frac = prog(t, flyEnd - 0.1, 0.35);
  const expiring = !holder && t >= T.drain;
  withT(LEASE_C[0], LEASE_C[1], la.s, 0, la.a * f, () => {
    ring(LEASE_C[0], LEASE_C[1] - 6, 36, frac, expiring ? "#ff6b5e" : GOLD, 6);
    if (holder) serverIcon(LEASE_C[0], LEASE_C[1] - 6, 1.1, GOLD);
    const label = holder ? `2V2 → SERVER ${holder}` : expiring ? "running out…" : "2V2 → SERVER B";
    txt(label, LEASE_C[0], LEASE_C[1] + 46, { size: 16, sw: 0, color: expiring ? "#ff8a80" : "#fff" });
    txt("10 s", LEASE_C[0] + 56, LEASE_C[1] - 38, { size: 15, sw: 0, color: GREY });
  });
  // renew pulses while the lease is being explained (then the ring just stays topped up)
  for (let k = 0; k < 3; k++) {
    const r = r0 + 5 * k; if (t < r || t > r + 0.6 || r > T.crownFall) continue;
    const c = curve([crownSpot("B")[0], crownSpot("B")[1] + 24], [LEASE_C[0], LEASE_C[1] - 44], 0, -40);
    const u = prog(t, r, 0.45);
    strokeCurve(c, Math.max(0, u - 0.35), u, GOLD, 4, [2, 10], 0, (1 - prog(t, r + 0.4, 0.2)) * f);
  }
  const ra = win(t, r0, T.tick0, 0.25, 0.3) * f;
  if (ra > 0) chip(LEASE_C[0], LEASE.y - 26, "renewed every 5 s", { size: 15, a: ra, fill: "#2a2008", color: GOLD });
  // the one crown: on the holder's card -> falls into the slot when that server closes -> another server takes it
  let cx, cy, s = 1, rot = -14, a = 1;
  if (t < T.crownFall) { [cx, cy] = crownSpot("B"); const L = landAt(t, T.crownIn, "Splat", 4); s = L.s; a = L.a; rot += L.r; cy += Math.sin(t * 2.2) * 2.5; }
  else if (t < fallEnd) { const u = inCubic(prog(t, T.crownFall, 0.6)); [cx, cy] = bez(curve(crownSpot("B"), [LEASE_C[0], LEASE_C[1] - 6], -30, 40), u); rot = lerp(-14, 200, u); s = lerp(1, 0.75, u); }
  else if (t < T.crownC) { cx = LEASE_C[0]; cy = LEASE_C[1] - 6; rot = 0; s = 0.75 * landAt(t, fallEnd, "Dot", 2).s; }
  else if (t < flyEnd) { const u = inOutSine(prog(t, T.crownC, 0.55)); [cx, cy] = bez(curve([LEASE_C[0], LEASE_C[1] - 6], crownSpot("C"), 60, 90), u); s = lerp(0.75, 1, u); rot = lerp(0, -14, u) - 360 * u; }
  else { [cx, cy] = crownSpot("C"); cy += Math.sin(t * 2.2) * 2.5; s = K.punch(t - flyEnd, 1.15, 1.4); }
  crown(cx, cy, s, rot, a);
  if (t >= flyEnd - 0.05) burstRing(crownSpot("C")[0], crownSpot("C")[1], t, flyEnd, GOLD, 40);
  // "formation every 1 s": the holder reads the queue
  const ticks = [];
  for (let k = 0; k < 9; k++) { const tk = T.tick0 + k; if (tk < S.s3 - 0.3) ticks.push(tk); }
  ticks.push(T.tickJ);
  for (const tk of ticks) {
    if (t < tk || t > tk + 0.8) continue;
    const hk = tk >= S.s5 ? "C" : "B";
    const strong = tk === T.tick0 || tk === T.tickJ;
    const from = [CARD[hk].x + CW / 2, CY + CH + 2], to = [tk === T.tickJ ? 330 : strong ? 420 : 560, LANE.y + 2];
    const c = [from, [from[0], from[1] + 30], [to[0], to[1] - 40], to];
    strokeCurve(c, 0, prog(t, tk, 0.35), LIME, strong ? 5 : 3, [3, 11], -t * 60, (strong ? 0.95 : 0.4) * (1 - prog(t, tk + 0.5, 0.3)));
  }
  const la2 = win(t, T.tick0, S.s3 - 0.4, 0.3, 0.3) * focus("lane", t);
  if (la2 > 0) chip(CARD.B.x + CW / 2 + 96, CY + CH + 24, "every 1 s", { size: 15, fill: "#16210a", color: LIME, a: la2 });
}
// match records + match tickets -----------------------------------------------------------
function recordCard(cx, cy, o) {
  const w = 262, h = 92, x = cx - w / 2, y = cy - h / 2;
  rr(x, y, w, h, 12); ctx.fillStyle = "#0e1636"; ctx.fill(); ctx.lineWidth = 3; ctx.strokeStyle = LIME; ctx.stroke();
  txt("MATCH RECORD", x + 14, y + 18, { size: 17, align: "left", color: LIME, sw: 0 });
  txt(o.sub, x + 14, y + 39, { size: 14, align: "left", color: "#fff", sw: 0 });
  chip(x + w - 46, y + 19, o.code, { size: 13, font: MONO, fill: "#1b1530", color: GOLD, pad: 14, h: 22, icon: "key" });
  const ys = y + 68;
  o.blue.forEach((id, i) => avatar(x + 28 + i * 30, ys, 26, PL[id] ? PL[id].look : id, { ring: BLUE }));
  txt("vs", x + w / 2, ys, { size: 15, color: GREY, sw: 0 });
  o.pink.forEach((id, i) => avatar(x + w - 28 - (o.pink.length - 1 - i) * 30, ys, 26, PL[id] ? PL[id].look : id, { ring: PINK }));
}
const REC_C = [MATCHES.x + MATCHES.w / 2, MATCHES.y + 102];
function drawRecords(t) {
  const f = focus("matches", t);
  if (t >= T.recordIn && t < T.msOut + 0.5) {
    const L = landAt(t, T.recordIn, "Splat", 4);
    let s = L.s, a = L.a; if (t > T.msOut) { const D = dryAt(t, T.msOut, 2); s *= D.s; a *= D.a; }
    withT(REC_C[0], REC_C[1], s, L.r * 0.4, a * f, () => recordCard(REC_C[0], REC_C[1], { sub: "2V2 DUEL · TIDEWATER", code: "7F3A", blue: ["liam", "nova"], pink: ["kai", "mika"] }));
    // the match server reads it (scene 4): a copy flies down
    if (t >= T.readRec && t < T.readRec + 0.75) {
      const c = curve(REC_C, [MS.x + MS.w / 2, MS.y + 58], 40, 60); const u = inOutSine(prog(t, T.readRec, 0.6)); const p = bez(c, u);
      withT(p[0], p[1], lerp(0.9, 0.45, u), 0, 1 - prog(t, T.readRec + 0.55, 0.2), () => recordCard(p[0], p[1], { sub: "2V2 DUEL · TIDEWATER", code: "7F3A", blue: ["liam", "nova"], pink: ["kai", "mika"] }));
    }
  }
  if (t >= T.recJIn && t < S.s6 + 0.5) {
    const L = landAt(t, T.recJIn, "Splat", 4);
    withT(REC_C[0], REC_C[1], L.s, L.r * 0.4, L.a * f, () => recordCard(REC_C[0], REC_C[1], { sub: "2V2 DUEL · TIDEWATER", code: "9C1E", blue: ["jett", "bot"], pink: ["bot", "bot"] }));
  }
}
function mTicket(cx, cy, id, code, o = {}) {
  const w = 124, h = 46, x = cx - w / 2, y = cy - h / 2;
  rr(x, y, w, h, 10); ctx.fillStyle = "#0e1636"; ctx.fill(); ctx.lineWidth = 3; ctx.strokeStyle = LIME; ctx.stroke();
  avatar(x + 24, cy, 32, PL[id].look, { ring: o.ring || "#fff" });
  txt("MATCH", x + 80, cy - 9, { size: 14, color: LIME, sw: 0 });
  txt("→ " + code, x + 80, cy + 10, { size: 13, color: "#fff", sw: 0, font: MONO });
}
const MTK = [["liam", "A"], ["nova", "A"], ["kai", "B"], ["mika", "C"]];
function drawMatchTickets(t) {
  const f = focus("tickets", t);
  const one = (id, k, t0, code, ring, dur) => {
    const take = FOUND[k] - 0.45; if (t < t0 || t > FOUND[k] + 0.05) return;
    let [x, y] = MT[id]; let s = 1, a = 1;
    if (t < t0 + dur) { const u = inOutSine(prog(t, t0, dur)); [x, y] = bez(curve(REC_C, MT[id], 50, 30), u); s = lerp(0.4, 1, u); }
    else if (t > take) { const [bx, by] = bannerXY(k); const u = inOutSine(prog(t, take, 0.45)); [x, y] = bez(curve(MT[id], [bx + 190, by + 36], 80, 30), u); s = lerp(1, 0.5, u); a = 1 - prog(t, FOUND[k] - 0.1, 0.12); }
    else s = landAt(t, t0 + dur, "Dot", 3).s;
    withT(x, y, s, 0, a * (t > take ? 1 : f), () => mTicket(x, y, id, code, { ring }));
  };
  MTK.forEach(([id, k], i) => one(id, k, T.mtickets + i * 0.14, "7F3A", TEAMC[PL[id].team], 0.45));
  one("jett", "D", T.mticketJ, "9C1E", BLUE, 0.35);
}
// lobby polling (every 2 s, own players only) ------------------------------------------------
function drawPings(t) {
  const list = [["A", T.ping.A], ["B", T.ping.B], ["C", T.ping.C], ["D", T.pingJ]];
  for (const [k, p] of list) {
    if (t < p || t > p + 1.0) continue;
    const from = [CARD[k].x + CW / 2, CY + CH + 2], to = [TICKETS.x + TICKETS.w / 2, TICKETS.y + 2];
    const c = [from, [from[0], from[1] + 40], [to[0], to[1] - 80], to];
    const u = prog(t, p, 0.32);
    strokeCurve(c, 0, u, "#ffffff", 3.5, [2, 9], -t * 50, 0.8 * (1 - prog(t, p + 0.6, 0.35)));
    if (t > p + 0.3) burstRing(to[0], to[1] + 8, t, p + 0.3, "#ffffff", 30, 1.2);
  }
  // ambient radar: every searching card pings softly every 2 s
  for (const k of ["A", "B", "C", "D"]) {
    const st = cardBannerState(k, t); if (!st || st.phase !== "search" || st.solo) continue;
    const ph = ((t - st.start) % 2 + 2) % 2; if (ph > 0.7 || t - st.start < 0.6) continue;
    const u = ph / 0.7; const [bx, by] = bannerXY(k);
    ctx.save(); ctx.globalAlpha *= 0.45 * (1 - u) * focus(k, t); rr(bx - 8 * u, by - 8 * u, BANNER_W * BANNER_S + 16 * u, BANNER_H * BANNER_S + 16 * u, 6 + 8 * u); ctx.lineWidth = 3; ctx.strokeStyle = "#fff"; ctx.stroke(); ctx.restore();
  }
  const la = win(t, T.ping.A, T.ping.C + 1.4, 0.25, 0.3);
  if (la > 0) chip(TICKETS.x + TICKETS.w / 2 - 6, TICKETS.y - 26, "every 2 s", { size: 15, a: la, fill: "#1b1f3d", color: "#fff" });
}

// the "every server sees the same queue" fan (scene 1)
function drawSeeAll(t) {
  const a = win(t, T.seeAll, S.s2 - 0.1, 0.3, 0.5); if (a <= 0) return;
  ["A", "B", "C", "D"].forEach((k, i) => {
    const from = [CARD[k].x + CW / 2, CY + CH + 2], to = [LANE.x + LANE.w / 2 + (i - 1.5) * 120, LANE.y + 2];
    const c = [from, [from[0], from[1] + 30], [to[0], to[1] - 30], to];
    const u = prog(t, T.seeAll + i * 0.12, 0.4);
    strokeCurve(c, 0, u, LAV, 3, [2, 10], -t * 40, a * 0.85);
  });
  if (t > T.seeAll + 0.3) {
    const pa = win(t, T.seeAll + 0.3, S.s2 - 0.1, 0.3, 0.4);
    ctx.save(); ctx.globalAlpha *= pa * (0.5 + 0.5 * Math.sin((t - T.seeAll) * 6)); rr(LANE.x - 2, LANE.y - 2, LANE.w + 4, LANE.h + 4, 13); ctx.lineWidth = 3; ctx.strokeStyle = LAV; ctx.stroke(); ctx.restore();
  }
}

// the 2v2 pick: the live Gamemodes card pops over the card, is clicked, and turns into the banner
function drawPicks(t) {
  const list = [["A", PICK.A, "2v2"], ["B", PICK.B, "2v2"], ["C", PICK.C, "2v2"], ["D", PICK.D, "2v2"], ["D", PICK.Z, "solo"]];
  for (const [k, P, kind] of list) {
    if (t < P.pop || t > P.banner + 0.3) continue;
    const cx = CARD[k].x + CW / 2, cy = CY + 100;
    const L = landAt(t, P.pop, "Dot", 3);
    let s = L.s * 0.38, a = L.a;
    s *= K.press(t - P.click, 1);
    if (t > P.banner - 0.05) { const u = prog(t, P.banner - 0.05, 0.25); s *= 1 - 0.6 * u; a *= 1 - u; }
    withT(cx, cy, s, 0, a, () => {
      ctx.save(); rr(cx - 260, cy - 107, 521, 214, 18); ctx.lineWidth = 14; ctx.strokeStyle = INK; ctx.stroke(); ctx.clip();
      if (kind === "solo") drawSoloCard(cx, cy); else if (IMG.card2v2) ctx.drawImage(IMG.card2v2, cx - 260, cy - 107, 521, 214);
      ctx.restore();
      rr(cx - 260, cy - 107, 521, 214, 18); ctx.lineWidth = 10; ctx.strokeStyle = t > P.click ? LIME : "#fff"; if (kind === "solo" && t <= P.click) { ctx.setLineDash([26, 18]); } ctx.stroke(); ctx.setLineDash([]);
    });
    const cu = prog(t, P.pop, 0.28), cxp = cx + 70 - 40 * inOutSine(cu), cyp = cy + 50 - 30 * inOutSine(cu);
    const ca = win(t, P.pop, P.banner + 0.25, 0.12, 0.2);
    if (ca > 0) {
      let cs = 1; const lt = t - P.click; if (lt >= 0 && lt < 0.18) cs = 1 - 0.18 * Math.sin((Math.PI * lt) / 0.18);
      ctx.save(); ctx.globalAlpha *= ca; ctx.translate(cxp, cyp); ctx.scale(cs * 0.8, cs * 0.8);
      const p = new Path2D("M3 3 L3 40 L12.5 31 L19 46 L25.5 43 L19 28.5 L32 28.5 Z"); ctx.lineJoin = "round"; ctx.lineWidth = 3; ctx.fillStyle = "#fff"; ctx.strokeStyle = "#111"; ctx.fill(p); ctx.stroke(p); ctx.restore();
      if (lt >= 0 && lt < 0.45) { const u = lt / 0.45; ctx.save(); ctx.globalAlpha *= 0.9 * (1 - u); ctx.beginPath(); ctx.arc(cxp + 4, cyp + 4, 10 + 34 * outCubic(u), 0, PI2); ctx.lineWidth = 4; ctx.strokeStyle = "#fff"; ctx.stroke(); ctx.restore(); }
    }
  }
}
// row 3: reserved match servers --------------------------------------------------------------
function msLook(t, box, o) {
  // o: { t0 (lands), run (first arrival), out (dries), title, code, socks: [[key, team]], status, statusColor }
  if (t < o.t0) return;
  const L = landAt(t, o.t0, "Panel", 4);
  let s = L.s, a = L.a;
  if (o.out !== undefined && t > o.out) { const D = dryAt(t, o.out, 2.4); s *= D.s; a *= D.a; if (a < 0.01) return; }
  const f = focus("row3", t);
  const running = t >= o.run;
  withT(box.x + box.w / 2, box.y + box.h / 2, s, L.r, a * f, () => {
    panel(box.x, box.y, box.w, box.h, { r: 16, border: running ? rgba(LIME, 0.9) : "#5d6180", borderW: running ? 3 : 2.5, dash: running ? [] : [12, 9], shadowColor: running ? "rgba(162,240,12,0.18)" : "rgba(190,184,255,0.16)" });
    if (running && t < o.run + 0.6) { ctx.save(); ctx.globalAlpha *= 1 - prog(t, o.run, 0.6); rr(box.x - 4, box.y - 4, box.w + 8, box.h + 8, 19); ctx.lineWidth = 8; ctx.strokeStyle = LIME; ctx.stroke(); ctx.restore(); }
    serverIcon(box.x + 32, box.y + 28, 0.95, running ? LIME : LAV);
    txt(o.title, box.x + 52, box.y + 28, { size: 23, align: "left", sw: 5 });
    const stateTxt = running ? "RUNNING" : "RESERVED";
    const tw = measure(o.title, 23);
    chip(box.x + 52 + tw + 16 + measure(stateTxt, 14) / 2 + 13, box.y + 29, stateTxt, { size: 14, fill: running ? "#16210a" : "#1b1f3d", color: running ? LIME : GREY, h: 24, pad: 22 });
    chip(box.x + box.w - 70, box.y + 29, o.code, { size: 15, font: MONO, fill: "#1b1530", color: GOLD, icon: "key", h: 28, pad: 18 });
    if (o.sub) txt(o.sub, box.x + box.w / 2, box.y + 64, { size: 17, color: LAV, sw: 0, alpha: o.subA ?? 1 });
    if (o.draw) o.draw();
  });
}
function socket(x, y, team, o = {}) {
  const col = TEAMC[team] || (team === "lime" ? LIME : LAV);
  ctx.save(); ctx.globalAlpha *= o.a ?? 1;
  ctx.beginPath(); ctx.arc(x, y, 37, 0, PI2); ctx.setLineDash([7, 7]); ctx.lineWidth = 3; ctx.strokeStyle = rgba(col, 0.7); ctx.stroke(); ctx.setLineDash([]);
  ctx.beginPath(); ctx.arc(x, y, 33, 0, PI2); ctx.fillStyle = rgba(col, 0.08); ctx.fill();
  ctx.restore();
}
function pips(cx, y, n, won, team, t, roundTimes) {
  for (let i = 0; i < n; i++) {
    const x = cx + (i - 1) * 40;
    ctx.beginPath(); ctx.arc(x, y, 14, 0, PI2); ctx.fillStyle = INK; ctx.fill();
    ctx.beginPath(); ctx.arc(x, y, 11.5, 0, PI2); ctx.fillStyle = "#151a38"; ctx.fill(); ctx.lineWidth = 2.5; ctx.strokeStyle = TEAMC[team]; ctx.stroke();
    if (i < won.length) {
      const L = landAt(t, won[i], "Dot", 3);
      withT(x, y, L.s, 0, L.a, () => { ctx.beginPath(); ctx.arc(x, y, 11.5, 0, PI2); ctx.fillStyle = TEAMC[team]; ctx.fill(); ctx.beginPath(); ctx.arc(x - 3.5, y - 3.5, 3.5, 0, PI2); ctx.fillStyle = "rgba(255,255,255,0.7)"; ctx.fill(); });
      splatDrops(x, y, t, won[i], TEAMC[team], 6, 26, 30 + i, 1.2);
    }
  }
}
function drawRow3(t) {
  const ra = t < S.s6 ? prog(t, T.rowIn, 0.5) : 1 - prog(t, T.clear, 0.45);
  if (ra > 0) {
    dashedBox(ROW3.x, ROW3.y, ROW3.w, ROW3.h, 20, "#3a4070", ra * 0.8 * focus("row3", t));
    txt("RESERVED MATCH SERVERS", ROW3.x + 24, ROW3.y + 4, { size: 17, align: "left", color: "#6f75a8", sw: 6, stroke: NAVY, drop: false, alpha: ra * focus("row3", t) });
  }
  // the 2V2 match (scene 2 reserve -> scene 4 end)
  const runAt = T.tp.A + FLY;
  const inMatch = (id) => { const st = playerState(id, t); return st.where === "MS" && !st.flying; };
  msLook(t, MS, {
    t0: T.msIn, run: runAt, out: T.msOut, title: "MATCH SERVER", code: "7F3A",
    sub: t >= T.readRec + 0.5 ? "2V2 DUEL · TIDEWATER" : null, subA: prog(t, T.readRec + 0.5, 0.25),
    draw: () => {
      const S2 = SOCKS.MS;
      txt("TEAM BLUE", (S2.b1 + S2.b2) / 2, MS.y + 96, { size: 17, color: BLUE, sw: 4 });
      txt("TEAM PINK", (S2.p1 + S2.p2) / 2, MS.y + 96, { size: 17, color: PINK, sw: 4 });
      for (const [k, team] of [["b1", "blue"], ["b2", "blue"], ["p1", "pink"], ["p2", "pink"]]) socket(S2[k], SOCK_Y, team);
      txt("VS", MS.x + MS.w / 2, SOCK_Y, { size: 30, color: "#fff", sw: 6 });
      // status line
      let status = "", col = "#fff";
      if (t < runAt) status = "waiting for its players…";
      else if (t < T.readRec + 0.5) status = "";
      else if (t < T.bot) status = `WAITING FOR PLAYERS 3/4`;
      else if (t < T.duel) status = "4/4 · STARTING";
      else status = "FIRST TO 3 ROUNDS";
      if (status) txt(status, MS.x + MS.w / 2, MS.y + 232, { size: status === "waiting for its players…" ? 18 : 23, color: status === "waiting for its players…" ? GREY : col, sw: status === "waiting for its players…" ? 0 : 5 });
      if (t >= T.wait0 && t < T.bot + 0.3) {
        const wa = win(t, T.wait0, T.bot + 0.3, 0.2, 0.25); const fr = 1 - prog(t, T.wait0 + 0.1, T.wait1 - T.wait0 - 0.1);
        ring(MS.x + MS.w / 2 + 200, MS.y + 232, 17, fr, YEL, 5, wa);
        txt(`${Math.ceil(20 * fr)} s`, MS.x + MS.w / 2 + 226, MS.y + 232, { size: 18, color: YEL, sw: 0, alpha: wa, align: "left" });
        chip(MS.x + MS.w / 2 - 232, MS.y + 232, "⏩ sped up", { size: 14, a: wa, fill: "#2a2350", color: YEL, h: 24, pad: 18 });
      }
      if (t >= T.duel) {
        const pa = prog(t, T.duel, 0.3);
        ctx.save(); ctx.globalAlpha *= pa;
        const won = (team) => T.rounds.filter(([rt, w]) => w === team && rt <= t).map(([rt]) => rt);
        pips(MS.x + 175, MS.y + 274, 3, won("blue"), "blue", t);
        pips(MS.x + MS.w - 175, MS.y + 274, 3, won("pink"), "pink", t);
        const rn = T.rounds.filter(([rt]) => rt <= t).length;
        txt(rn ? `ROUND ${Math.min(rn + (t > T.wins ? 0 : 1), 4)}` : "ROUND 1", MS.x + MS.w / 2, MS.y + 274, { size: 19, color: GREY, sw: 0 });
        ctx.restore();
      }
    },
  });
  // the bot that fills Mika's spot
  if (t >= T.bot && t < T.back + 0.4) {
    const L = landAt(t, T.bot, "Dot", 3); let s = L.s, a = L.a; if (t > T.back) { const D = dryAt(t, T.back, 1.6); s *= D.s; a *= D.a; }
    avatar(SOCKS.MS.p2, SOCK_Y, 64, "bot", { ring: PINK, s, a: a * focus("row3", t) });
    txt("BOT", SOCKS.MS.p2, SOCK_Y + 50, { size: 16, sw: 4, alpha: a * focus("row3", t) });
    burstRing(SOCKS.MS.p2, SOCK_Y, t, T.bot, PINK, 52);
  }
  // scene 5: Jett's match with bots, Zoe's solo server
  msLook(t, MB, {
    t0: T.mbIn, run: T.tpJ + FLY, out: S.s6, title: "MATCH SERVER", code: "9C1E",
    draw: () => {
      const S2 = SOCKS.MB;
      for (const [k, team] of [["b1", "blue"], ["b2", "blue"], ["p1", "pink"], ["p2", "pink"]]) socket(S2[k], SOCK_Y, team);
      txt("VS", MB.x + 310, SOCK_Y, { size: 26, sw: 6 });
      ["b2", "p1", "p2"].forEach((k, i) => {
        const bt = T.tpJ + FLY - 0.05 + i * 0.1; if (t < bt) return;
        const L = landAt(t, bt, "Dot", 3); avatar(S2[k], SOCK_Y, 60, "bot", { ring: k === "b2" ? BLUE : PINK, s: L.s, a: L.a }); txt("BOT", S2[k], SOCK_Y + 48, { size: 15, sw: 4, alpha: L.a });
      });
      const st = t >= T.tpJ + FLY ? "1 PLAYER + 3 BOTS" : "waiting for its player…";
      txt(st, MB.x + MB.w / 2, MB.y + 240, { size: t >= T.tpJ + FLY ? 22 : 18, color: t >= T.tpJ + FLY ? LIME : GREY, sw: t >= T.tpJ + FLY ? 5 : 0 });
    },
  });
  msLook(t, MS2, {
    t0: T.ms2In, run: T.tpZ + FLY, out: S.s6, title: "SOLO SERVER", code: "D4B8",
    draw: () => {
      socket(SOCKS.MS2.s1, SOCK_Y, "lime");
      const st = t >= T.tpZ + FLY ? "JUST YOU · STARTING" : "reserved for one…";
      txt(st, MS2.x + MS2.w / 2, MS2.y + 240, { size: t >= T.tpZ + FLY ? 22 : 18, color: t >= T.tpZ + FLY ? LIME : GREY, sw: t >= T.tpZ + FLY ? 5 : 0 });
    },
  });
}

// the access-code key: ReserveServer from the lease holder down to the new server
function drawKeys(t) {
  const flights = [[T.reserve, crownSpot("B"), [MS.x + MS.w - 88, MS.y + 29]], [T.keyJ, crownSpot("C"), [MB.x + MB.w - 88, MB.y + 29]], [T.soloKey, [CARD.D.x + CW / 2, CY + CH], [MS2.x + MS2.w - 88, MS2.y + 29]]];
  for (const [t0, p0, p1] of flights) {
    if (t < t0 || t > t0 + 0.75) continue;
    const pop = landAt(t, t0, "Dot", 2); const u = inOutSine(prog(t, t0 + 0.12, 0.55));
    const [x, y] = bez(curve([p0[0], p0[1] + 10], p1, 60, 120), u);
    keyIcon(x, y, lerp(1.5, 0.75, u) * pop.s, -30 + 390 * u, 1 - prog(t, t0 + 0.62, 0.12));
    txt("ReserveServer", x, y - 34, { size: 16, color: GOLD, sw: 4, alpha: win(t, t0, t0 + 0.7, 0.1, 0.25) });
  }
}
// players ----------------------------------------------------------------------------
function drawPlayers(t) {
  for (const id in PL) {
    if (!playerVisible(id, t)) continue;
    const P = PL[id]; const st = playerState(id, t);
    const first = P.path[0][1];
    let s = st.s, a = 1, rot = 0, grey = 0;
    const ap = landAt(t, T.cardIn[first] + APPEAR[id], "Dot", 3); if (st.where === first && !st.flying && t < T.cardIn[first] + APPEAR[id] + 1) { s *= ap.s; a *= ap.a; }
    // landing squash after a flight
    if (!st.flying && st.landT > 0.5 && t - st.landT < 0.5 && P.path.length > 1 && t > P.path[1][0]) { const L = landAt(t, st.landT, "Dot", 2.4); s *= L.s; }
    // ring colour: team while matched
    let ring = "#fff";
    const teamed = P.team && ((id !== "jett" && t > T.teams && t < T.back + FLY + 0.6) || (id === "jett" && t > T.teamsJ));
    if (teamed) ring = TEAMC[P.team];
    // Mika leaves the game during her teleport
    if (P.leave && t > P.leave) { const D = dryAt(t, P.leave, 1.8); s *= D.s; a *= D.a; grey = prog(t, P.leave, 0.2); }
    // Kai drops out mid-match
    if (id === "kai" && t > T.kaiDrop && t < T.kaiFly) { rot = shake(t - T.kaiDrop, 0.35, 10); grey = prog(t, T.kaiDrop, 0.15); }
    if (id === "kai" && st.flying && st.from === "MS" && t < T.kaiBack) grey = 1;
    if (id === "kai" && st.where === "D" && t < T.kaiRec) grey = 1 - prog(t, T.kaiFly + FLY, 0.4);
    const f = st.flying ? 1 : focus(st.where === "MS" || st.where === "MB" || st.where === "MS2" ? "row3" : st.where, t);
    // trail while flying
    if (st.flying) {
      const col = teamed ? TEAMC[P.team] : id === "zoe" ? LIME : LAV;
      strokeCurve(st.curve, Math.max(0, st.u - 0.28), st.u, rgba(col, 0.55), 16, [], 0, 1);
      strokeCurve(st.curve, Math.max(0, st.u - 0.12), st.u, col, 7, [], 0, 1);
    }
    avatar(st.x, st.y, 60, P.look, { ring, s, a: a * f, rot, grey });
    if (!st.flying) txt(P.name, st.x, st.y + 48, { size: 17, sw: 4, alpha: a * f * clamp(s, 0, 1) });
  }
  // chips around Mika / Kai
  const mA = win(t, T.mikaLeft, T.mikaLeft + 1.6, 0.15, 0.4);
  if (mA > 0) chip(slotX("C", 1), SLOT_Y - 52, "left the game", { size: 15, a: mA, fill: "#2a1420", color: "#ff8a80" });
  const dA = win(t, T.kaiDrop + 0.1, T.kaiFly + 0.4, 0.12, 0.25);
  if (dA > 0) chip(SOCKS.MS.p1, SOCK_Y - 56, "disconnected", { size: 15, a: dA, fill: "#2a1420", color: "#ff8a80" });
  const rA = win(t, T.kaiFly + FLY, T.kaiRec + 0.1, 0.15, 0.15);
  if (rA > 0) chip(slotX("D", 3), SLOT_Y - 52, "rejoins the game", { size: 15, a: rA, fill: "#1b1f3d", color: "#fff" });
  const zA = win(t, T.tpZ + 0.1, T.tpZ + FLY + 0.6, 0.15, 0.3);
  if (zA > 0) chip(1290, 431, "SOLO: no ticket, no queue", { size: 15, a: zA, fill: "#16210a", color: LIME });
  const kA = win(t, T.kaiRec, T.kaiBack + 0.9, 0.15, 0.3);
  if (kA > 0) {
    chip(slotX("D", 3) - 70, SLOT_Y - 52, "MatchReconnect: back to your match", { size: 15, a: kA, fill: "#16210a", color: LIME });
  }
}

// title + end cards -------------------------------------------------------------------
function drawTitle(t) {
  if (t > S.s1 + 0.2) return;
  const out = t > 2.2 ? dryAt(t, 2.2, 2) : { s: 1, a: 1 };
  const bl = landAt(t, 0.25, "Splat", 4);
  const bs = 1.0;
  const bx = 960 - (BANNER_W * bs) / 2, by = 238;
  withT(960, by + 55, bl.s * out.s, bl.r * 0.5, bl.a * out.a, () => banner(bx, by, bs, { mode: "2V2", status: "MATCHMAKING" + dots(t - 0.25), timer: mmss(t - 0.25) }));
  const tl = landAt(t, 0.55, "Stamp", 3);
  withT(960, 520, tl.s * out.s, tl.r, tl.a * out.a, () => txt("HOW MATCHMAKING WORKS", 960, 520, { size: 92, sw: 16 }));
  const sa = prog(t, 0.95, 0.4) * out.a;
  txt("one queue per mode, shared by every server", 960, 612, { size: 34, color: LAV, sw: 0, alpha: sa });
  const la = prog(t, 1.2, 0.4) * out.a;
  chip(960, 690, "already in the code · switched off today", { size: 20, a: la, fill: "#1b1f3d", color: GREY });
}
function drawEnd(t) {
  if (t < S.end) return;
  const bl = landAt(t, S.end + 0.1, "Splat", 4);
  const bx = 960 - BANNER_W / 2, by = 236;
  withT(960, by + 55, bl.s, bl.r * 0.5, bl.a, () => banner(bx, by, 1, { mode: "2V2", status: "MATCH FOUND!", statusColor: FOUND_LIME, timer: "0:12", back: 0, glow: 0.6 }));
  const tl = landAt(t, S.end + 0.35, "Stamp", 3);
  withT(960, 500, tl.s, tl.r, tl.a, () => txt("Already in the code, switched off today", 960, 500, { size: 60, sw: 12 }));
  const ca = prog(t, S.end + 0.7, 0.35);
  txt("QueueConfig.Deployment.Mode", 960, 600, { size: 30, font: MONO, color: "#fff", sw: 0, alpha: ca });
  const c2 = prog(t, S.end + 0.9, 0.35);
  chip(780, 666, '"SinglePlace"', { size: 26, font: MONO, fill: "#1b1f3d", color: GREY, a: c2, h: 46 });
  txt("today", 780, 716, { size: 22, color: GREY, sw: 0, alpha: c2 });
  txt("→", 960, 666, { size: 40, color: "#fff", sw: 0, alpha: c2 });
  chip(1150, 666, '"LobbyAndMatch"', { size: 26, font: MONO, fill: "#16210a", color: LIME, a: c2, h: 46 });
  txt("phase 2: what this video shows", 1150, 716, { size: 22, color: LIME, sw: 0, alpha: c2 });
}

// scene 6: Studio vs the published game ------------------------------------------------
const STU = { x: 80, y: 190, w: 840, h: 830 }, PUB = { x: 1000, y: 190, w: 840, h: 830 };
function windowChrome(x, y, w, h, title, o = {}) {
  ctx.save();
  rr(x + 8, y + 9, w, h, 16); ctx.fillStyle = "rgba(190,184,255,0.22)"; ctx.fill();
  rr(x, y, w, h, 16); ctx.fillStyle = o.body || "#17181d"; ctx.fill();
  ctx.save(); rr(x, y, w, h, 16); ctx.clip(); ctx.fillStyle = o.bar || "#2a2b31"; ctx.fillRect(x, y, w, 44); ctx.restore();
  for (const [i, c] of [[0, "#ff5f57"], [1, "#febc2e"], [2, "#28c840"]]) { ctx.beginPath(); ctx.arc(x + 24 + i * 22, y + 22, 7, 0, PI2); ctx.fillStyle = c; ctx.fill(); }
  txt(title, x + w / 2, y + 23, { size: 17, color: "#d6d6dc", sw: 0 });
  ctx.restore();
}
function drawStudio(t) {
  if (t < T.studioIn) return;
  const L = landAt(t, T.studioIn, "Panel", 4); const out = t > S.end - 0.4 ? dryAt(t, S.end - 0.4, 2) : { s: 1, a: 1 };
  const dimR = 1 - 0.3 * prog(t, T.pubIn, 0.4);
  // alone it sits in the middle; it springs left when the published game lands beside it
  const shift = 460 * (1 - spring(t - (T.pubIn - 0.35), 1.1, 0.8));
  ctx.save(); ctx.translate(shift, 0);
  withT(STU.x + STU.w / 2, STU.y + STU.h / 2, L.s * out.s, L.r, L.a * out.a * dimR, () => {
    windowChrome(STU.x, STU.y, STU.w, STU.h, "Roblox Studio  ·  WIP  ·  Play");
    txt("IN STUDIO", STU.x + 40, STU.y + 92, { size: 40, align: "left", sw: 8 });
    txt("one test server · TeleportService can't run in a playtest", STU.x + 40, STU.y + 136, { size: 20, align: "left", color: GREY, sw: 0 });
    const bx = STU.x + 40, by = STU.y + 176, bw = STU.w - 80, bh = 600;
    panel(bx, by, bw, bh, { r: 16, border: "#3a4070", borderW: 2 });
    serverIcon(bx + 30, by + 28, 0.95); txt("STUDIO SERVER", bx + 50, by + 28, { size: 22, align: "left", sw: 5 });
    ctx.save(); ctx.setLineDash([8, 8]); ctx.strokeStyle = "#3a4070"; ctx.lineWidth = 2.5; ctx.beginPath(); ctx.moveTo(bx + bw / 2, by + 64); ctx.lineTo(bx + bw / 2, by + bh - 96); ctx.stroke(); ctx.restore();
    txt("LOBBY", bx + bw / 4, by + 82, { size: 24, color: LAV, sw: 5 });
    txt("MATCH", bx + (3 * bw) / 4, by + 82, { size: 24, color: LAV, sw: 5 });
    const b0 = T.studioIn + 0.5, found = T.studioIn + 1.75, tpS = T.studioIn + 2.05, tpE = T.studioIn + 2.85;
    if (t >= b0 && t < tpE) {
      const bl = landAt(t, b0, "Splat", 4); let a = bl.a; if (t > tpS) a *= 1 - prog(t, tpS, 0.2);
      const st = t < T.studioIn + 1.3 ? "MATCHMAKING" + dots(t - b0) : t < found ? "ADDING BOTS" + dots(t) : "MATCH FOUND!";
      withT(bx + bw / 4, by + 160, bl.s * 0.6, 0, a, () => banner(bx + bw / 4 - BANNER_W / 2, by + 160 - BANNER_H / 2, 1, { mode: "1V1", status: st, statusColor: t >= found ? FOUND_LIME : GREY, timer: mmss(Math.min(t, found) - b0), back: t >= found ? 0 : 1 }));
    }
    // the player: lobby half -> match half (mock teleport, the same server)
    const mv = inOutSine(prog(t, tpS + 0.35, 0.45));
    const px0 = bx + bw / 4, px1 = bx + (3 * bw) / 4 - 70, py = by + 336;
    if (mv > 0 && mv < 1) { const c = curve([px0, py], [px1, py], 80, 80); strokeCurve(c, Math.max(0, mv - 0.3), mv, BLUE, 9, [], 0, 1); }
    const yl = landAt(t, T.studioIn + 0.3, "Dot", 3);
    avatar(lerp(px0, px1, mv), py, 96, "you", { ring: mv > 0.5 ? BLUE : "#fff", s: yl.s, a: yl.a });
    txt("You", lerp(px0, px1, mv), py + 70, { size: 22, sw: 5, alpha: yl.a });
    if (t > tpE - 0.1) { const bl = landAt(t, tpE - 0.1, "Dot", 3); avatar(bx + (3 * bw) / 4 + 70, py, 96, "bot", { ring: PINK, s: bl.s, a: bl.a }); txt("BOT", bx + (3 * bw) / 4 + 70, py + 70, { size: 20, sw: 5, alpha: bl.a }); }
    const ma = prog(t, tpE, 0.3);
    if (ma > 0) chip(bx + bw / 2, py + 132, "mock teleport · the same server", { size: 20, a: ma, fill: "#1b1f3d", color: YEL, h: 38 });
    const mm = landAt(t, T.studioIn + 0.7, "Dot", 3);
    withT(bx + bw / 2, by + bh - 46, mm.s, 0, mm.a, () => { pill(bx + bw / 2 - 170, by + bh - 72, 340, 52, "#0a1029", "#262d5c", 2); storeIcon(bx + bw / 2 - 132, by + bh - 46, 0.7); txt("MockMemoryStore", bx + bw / 2 + 16, by + bh - 46, { size: 23, color: LAV, sw: 0 }); });
    // the teleport screen plays anyway
    if (t >= tpS && t < tpE + 0.2) {
      const a = win(t, tpS, tpE + 0.2, 0.15, 0.3);
      ctx.save(); ctx.globalAlpha *= a; rr(bx + 4, by + 52, bw - 8, bh - 140, 12); ctx.fillStyle = "rgba(4,7,20,0.93)"; ctx.fill();
      threeDots(bx + bw / 2, by + 160, t, 34, 9); txt("TELEPORTING", bx + bw / 2, by + 216, { size: 46, sw: 9 }); txt("1V1 DUEL · TIDEWATER", bx + bw / 2, by + 258, { size: 22, color: LAV, sw: 0 });
      ctx.restore();
    }
  });
  ctx.restore();
}
function drawPublished(t) {
  if (t < T.pubIn) return;
  const L = landAt(t, T.pubIn, "Panel", 4); const out = t > S.end - 0.4 ? dryAt(t, S.end - 0.4, 2) : { s: 1, a: 1 };
  withT(PUB.x + PUB.w / 2, PUB.y + PUB.h / 2, L.s * out.s, L.r, L.a * out.a, () => {
    panel(PUB.x, PUB.y, PUB.w, PUB.h, { r: 16, border: rgba(LIME, 0.7), borderW: 3, shadowColor: "rgba(162,240,12,0.16)" });
    txt("PUBLISHED GAME", PUB.x + 40, PUB.y + 52, { size: 40, align: "left", sw: 8 });
    txt("real servers, two accounts", PUB.x + 40, PUB.y + 96, { size: 20, align: "left", color: GREY, sw: 0 });
    const b0 = T.pubIn + 0.4, found = T.pubIn + 1.3, fly = T.pubIn + 1.6, arrive = fly + FLY, done = arrive + 0.15;
    const acc = [["Account 1", "LOBBY SERVER A", "liam", PUB.x + 40], ["Account 2", "LOBBY SERVER B", "alt", PUB.x + 440]];
    acc.forEach(([an, sn, look, x], i) => {
      const y = PUB.y + 130, w = 360, h = 300;
      const wl = landAt(t, T.pubIn + 0.15 + i * 0.1, "Dot", 3);
      withT(x + w / 2, y + h / 2, wl.s, 0, wl.a, () => {
        windowChrome(x, y, w, h, `Roblox  ·  ${an}`, { body: "#0b0f24", bar: "#202232" });
        serverIcon(x + 26, y + 70, 0.8); txt(sn, x + 44, y + 70, { size: 18, align: "left", sw: 4 });
        if (t >= b0 && t < fly + 0.3) {
          const bl = landAt(t, b0 + i * 0.12, "Splat", 4); let a = bl.a; if (t > fly) a *= 1 - prog(t, fly, 0.25);
          withT(x + w / 2, y + 128, bl.s * 0.52, 0, a, () => banner(x + w / 2 - BANNER_W / 2, y + 128 - BANNER_H / 2, 1, { mode: "1V1", status: t < found ? "MATCHMAKING" + dots(t - b0) : "MATCH FOUND!", statusColor: t < found ? GREY : FOUND_LIME, timer: mmss(Math.min(t, found) - b0 + i * 0), back: t < found ? 1 : 0 }));
        }
        if (t < fly) { avatar(x + w / 2, y + 222, 66, look, { ring: "#fff" }); txt(i ? "Alt" : "Liam", x + w / 2, y + 272, { size: 17, sw: 4 }); }
      });
    });
    // the one match server they both land in
    const mx = PUB.x + 140, my = PUB.y + 520, mw = 560, mh = 250;
    const ml = landAt(t, T.pubIn + 0.9, "Panel", 4);
    withT(mx + mw / 2, my + mh / 2, ml.s, 0, ml.a, () => {
      panel(mx, my, mw, mh, { r: 16, border: t >= arrive ? LIME : "#5d6180", borderW: 3, dash: t >= arrive ? [] : [12, 9] });
      serverIcon(mx + 30, my + 28, 0.9, t >= arrive ? LIME : LAV); txt("MATCH SERVER", mx + 50, my + 28, { size: 21, align: "left", sw: 5 });
      chip(mx + mw - 66, my + 29, "1V1", { size: 15, fill: "#1b1f3d", color: "#fff", h: 26 });
      socket(mx + mw / 2 - 90, my + 130, "blue"); socket(mx + mw / 2 + 90, my + 130, "pink"); txt("VS", mx + mw / 2, my + 130, { size: 26, sw: 6 });
    });
    acc.forEach(([an, sn, look, x], i) => {
      if (t < fly) return;
      const p0 = [x + 180, PUB.y + 130 + 222], p1 = [mx + mw / 2 + (i ? 90 : -90), my + 130];
      const c = curve(p0, p1, 60, 110); const u = inOutSine(prog(t, fly, FLY)); const [X, Y] = bez(c, u);
      if (u < 1) { strokeCurve(c, Math.max(0, u - 0.3), u, i ? PINK : BLUE, 7, [], 0, 1); }
      const L2 = t > arrive ? landAt(t, arrive, "Dot", 2.4) : { s: 1 - 0.15 * Math.sin(Math.PI * u) };
      avatar(X, Y, 64, look, { ring: i ? PINK : BLUE, s: L2.s });
      if (t > arrive) txt(i ? "Alt" : "Liam", X, Y + 50, { size: 16, sw: 4 });
    });
    if (t > done) { const sl = landAt(t, done, "Stamp", 3); withT(mx + mw / 2, my + 206, sl.s, -3 + sl.r, sl.a, () => chip(mx + mw / 2, my + 206, "✔  SAME MATCH, TWO SERVERS", { size: 20, fill: "#16210a", color: LIME, h: 38 })); }
  });
}

// ------------------------------------------------------------------ captions + tag (LobbyHUDNew set look)
const CAPS = [
  [S.s1 + 0.2, S.s1 + 2.8, "Lots of <b>lobby servers</b>, each with its own players"],
  [S.s1 + 2.8, S.s1 + 6.3, "Pick 2V2 → a <b>ticket</b> per player (or party) drops into one shared 2V2 queue"],
  [S.s1 + 6.3, S.s2, "The queue lives in <b>MemoryStore</b>, so every server sees the same tickets"],
  [S.s2 + 0.2, T.tick0, "One server holds the 2V2 <b>lease</b> (the crown) and runs the matchmaker"],
  [T.tick0, T.rowIn, "Every 1 s it takes the <b>oldest</b> tickets and makes two teams (parties stay together)"],
  [T.rowIn, T.mtickets - 0.1, "It <b>reserves</b> a fresh match server (an access code) and writes the match record"],
  [T.mtickets - 0.1, S.s3, "…and posts a <b>match ticket</b> for each player"],
  [S.s3 + 0.2, T.tp.A - 0.4, "Each lobby server checks <b>its own players'</b> tickets every 2 s"],
  [T.tp.A - 0.4, T.close.A, "<b>MATCH FOUND!</b> The teleport screen stays up while they move"],
  [T.close.A, S.s4, "Empty servers close; when the lease runs out, <b>another server</b> takes the crown"],
  [S.s4 + 0.2, T.wait1, "The match server reads the record and waits <b>up to 20 s</b> for everyone"],
  [T.wait1, T.duel + 0.4, "Someone missing? <b>A bot</b> takes the spot"],
  [T.duel + 0.4, T.kaiDrop, "Then the <b>Duel</b>: first team to win 3 rounds"],
  [T.kaiDrop, T.wins - 0.1, "Dropped out? Rejoin and you're <b>sent back</b> into your match"],
  [T.wins - 0.1, S.s5, "Match over: after the results, everyone goes <b>back to a lobby</b>"],
  [S.s5 + 0.1, T.pickZ - 0.2, "Alone in the queue? After <b>20 s</b> bots join: a single-player match"],
  [T.pickZ - 0.2, S.s6, "<b>SOLO</b> modes skip the queue: straight to your own server"],
  [S.s6 + 0.2, T.pubIn - 0.1, "In <b>Studio</b>: no real teleports. Same screens, the match runs in the same server"],
  [T.pubIn - 0.1, S.end, "The real cross-server test: <b>publish</b>, then queue 1V1 on two accounts"],
];
const TAGS = [[0, "Matchmaking · How it works"], [S.s1, "Matchmaking · 1  Join the queue"], [S.s2, "Matchmaking · 2  The matchmaker"], [S.s3, "Matchmaking · 3  Match found → teleport"],
  [S.s4, "Matchmaking · 4  The match server"], [S.s5, "Matchmaking · 5  Alone · SOLO modes"], [S.s6, "Matchmaking · 6  Testing it"], [S.end, "Matchmaking · How it works"]];
function drawCaptions(t) {
  if (!G.captions) { capE.style.display = "none"; tagE.style.display = "none"; return; }
  const c = CAPS.find(([a, b]) => t >= a && t < b);
  if (c) { capE.style.display = "block"; capE.innerHTML = c[2]; capE.style.opacity = clamp(Math.min(t - c[0], c[1] - t) / 0.2, 0, 1).toFixed(3); } else capE.style.display = "none";
  let tag = TAGS[0][1]; for (const [a, s] of TAGS) if (t >= a) tag = s;
  tagE.style.display = "block"; tagE.textContent = tag;
}

// ------------------------------------------------------------------ frame
// rows 1-2 sit 120 px lower (centred) until the reserved-server row is needed, then spring up to make room
const camY = (t) => 120 * (1 - spring(t - (T.rowIn - 0.7), 0.9, 0.85));
function render(t) {
  G.t = t;
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.filter = "none";
  drawBackground();
  drawTitle(t);
  if (t < S.s6 + 0.6) {
    const ga = t < S.s6 ? 1 : 1 - prog(t, T.clear, 0.45);
    ctx.save(); ctx.globalAlpha = ga;
    if (t > S.s6) { ctx.translate(960, 540); const s = lerp(1, 0.94, prog(t, T.clear, 0.45)); ctx.scale(s, s); ctx.translate(-960, -540); }
    ctx.translate(0, camY(t));
    drawRow3(t);
    drawStore(t);
    for (const k of ["A", "B", "C", "D"]) drawLobbyCard(k, t);
    drawSeeAll(t);
    drawQueueTickets(t);
    drawRecords(t);
    drawMatchTickets(t);
    drawPings(t);
    drawLease(t);
    drawKeys(t);
    drawPlayers(t);
    drawWinStamp(t);
    drawPicks(t);
    ctx.restore();
  }
  drawStudio(t);
  drawPublished(t);
  drawEnd(t);
  drawCaptions(t);
}

// ------------------------------------------------------------------ stills
function calib() { // the banner at 1x over its own Figma export (50 % each), to check text sizes and positions
  ctx.drawImage(BG, 0, 0);
  ctx.drawImage(IMG.full, 200, 200, 605, 111);
  banner(200, 400, 1, { mode: "1V1", status: "MATCHMAKING...", timer: "0:46" });
  ctx.globalAlpha = 0.5; ctx.drawImage(IMG.full, 200, 600, 605, 111); banner(200, 600, 1, { mode: "1V1", status: "MATCHMAKING...", timer: "0:46" }); ctx.globalAlpha = 1;
  ctx.save(); ctx.translate(1000, 200); ctx.scale(3, 3); ctx.drawImage(IMG.full, 0, 0, 605, 111); ctx.restore();
  ctx.save(); ctx.translate(1000, 560); ctx.scale(3, 3); banner(0, 0, 1, { mode: "1V1", status: "MATCHMAKING...", timer: "0:46" }); ctx.restore();
}

window.__gp = {
  durations: { how: S.dur },
  demo(name, captions) { G.captions = !!captions; render(0); },
  run(t) { render(t); },
  still(name, t) {
    G.captions = false;
    if (name === "calib") { calib(); drawCaptions(0); return; }
    if (name === "arch") { drawArchitecture(); drawCaptions(0); return; }
    render(t);
  },
};

// the one-picture architecture diagram for the plan page (mm_architecture.png)
function drawArchitecture() {
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.filter = "none";
  drawBackground();
  txt("INKSHOT MATCHMAKING", 36, 56, { size: 46, align: "left", sw: 9 });
  txt("how a 2V2 match is made across servers", 36 + measure("INKSHOT MATCHMAKING", 46) + 24, 60, { size: 28, align: "left", color: LAV, sw: 0 });
  txt('QueueConfig.Deployment.Mode = "LobbyAndMatch" (phase 2): already in the code, switched off today ("SinglePlace")', 38, 108, { size: 19, align: "left", color: GREY, sw: 0, font: MONO });
  const T9 = 100; // a settled time for the shared helpers
  ctx.save(); ctx.translate(-18, 9); ctx.scale(0.8, 0.8); // world (60, 176) -> (30, 150)
  dashedBox(ROW3.x, ROW3.y, ROW3.w, ROW3.h, 20, "#3a4070", 0.8);
  txt("RESERVED MATCH SERVERS", ROW3.x + 24, ROW3.y + ROW3.h - 50, { size: 20, align: "left", color: "#7a80b4", sw: 0 });
  txt("same place, one per match", ROW3.x + 24, ROW3.y + ROW3.h - 24, { size: 16, align: "left", color: "#5d6390", sw: 0 });
  // the reserved match server, running
  msLook(T9, MS, { t0: 0, run: 0, title: "MATCH SERVER", code: "7F3A", sub: "2V2 DUEL · TIDEWATER",
    draw: () => {
      const S2 = SOCKS.MS;
      txt("TEAM BLUE", (S2.b1 + S2.b2) / 2, MS.y + 96, { size: 17, color: BLUE, sw: 4 }); txt("TEAM PINK", (S2.p1 + S2.p2) / 2, MS.y + 96, { size: 17, color: PINK, sw: 4 });
      for (const [k, team, id, n] of [["b1", "blue", "liam", "Liam"], ["b2", "blue", "nova", "Nova"], ["p1", "pink", "kai", "Kai"], ["p2", "pink", "bot", "BOT"]]) { socket(S2[k], SOCK_Y, team); avatar(S2[k], SOCK_Y, 60, id, { ring: TEAMC[team] }); txt(n, S2[k], SOCK_Y + 48, { size: 17, sw: 4 }); }
      txt("VS", MS.x + MS.w / 2, SOCK_Y, { size: 30, sw: 6 });
      txt("waits ≤ 20 s for everyone · a bot takes any empty spot", MS.x + MS.w / 2 + 16, MS.y + 232, { size: 20, sw: 4 });
      pips(MS.x + 175, MS.y + 274, 3, [], "blue", T9); pips(MS.x + MS.w - 175, MS.y + 274, 3, [], "pink", T9);
      txt("DUEL · FIRST TO 3 ROUNDS", MS.x + MS.w / 2, MS.y + 274, { size: 18, color: GREY, sw: 0 });
    } });
  // the lobby servers (players who left are ghosts)
  const BAN = { A: "0:16", B: "0:15", C: "0:14" };
  for (const k of ["A", "B", "C", "D"]) {
    const x = CARD[k].x, y = CY;
    panel(x, y, CW, CH, { r: 14 });
    serverIcon(x + 30, y + 27, 0.95);
    txt(`LOBBY SERVER ${k}`, x + 50, y + 27, { size: 23, align: "left", sw: 5 });
    if (BAN[k]) { const [bx, by] = bannerXY(k); banner(bx, by, BANNER_S, { mode: "2V2", status: "MATCH FOUND!", statusColor: FOUND_LIME, timer: BAN[k], back: 0, glow: 0.7 }); }
  }
  const ghost = { a: 0.38 };
  avatar(slotX("A", 1), SLOT_Y, 60, "liam", { ring: BLUE, ...ghost }); avatar(slotX("A", 2), SLOT_Y, 60, "nova", { ring: BLUE, ...ghost });
  avatar(slotX("B", 1.5), SLOT_Y, 60, "kai", { ring: PINK, ...ghost });
  avatar(slotX("C", 1), SLOT_Y, 60, "mika", { ring: PINK, ...ghost }); avatar(slotX("C", 2), SLOT_Y, 60, "rex"); txt("Rex", slotX("C", 2), SLOT_Y + 48, { size: 17, sw: 4 });
  avatar(slotX("D", 1), SLOT_Y, 60, "jett"); avatar(slotX("D", 2), SLOT_Y, 60, "zoe"); txt("Jett", slotX("D", 1), SLOT_Y + 48, { size: 17, sw: 4 }); txt("Zoe", slotX("D", 2), SLOT_Y + 48, { size: 17, sw: 4 });
  for (const [k, i, n] of [["A", 1, "Liam"], ["A", 2, "Nova"], ["B", 1.5, "Kai"], ["C", 1, "Mika"]]) txt(n, slotX(k, i), SLOT_Y + 48, { size: 17, sw: 4, alpha: 0.5 });
  // server-to-server calls pass BEHIND the store band (they never go through MemoryStore)
  const behind = [
    [[[905, 410], [960, 520], [1290, 600], [1272, 748]], GOLD, 5, [3, 9]],   // 3 ReserveServerAsync
    [[[196, 362], [110, 540], [520, 720], [664, 838]], BLUE, 7, []],         // 7 teleport
    [[[1280, 866], [1480, 820], [1530, 520], [1566, 362]], PINK, 6, []],     // 9 back to a lobby
  ];
  for (const [c, col, lw, dash] of behind) flowArrow(c, col, lw, dash);
  drawStore(T9);
  for (const [c, col, lw, dash] of behind) strokeCurve(c, 0.02, 0.97, col, lw - 1, dash, 0, 0.2);
  // the queue at the moment of formation: oldest first, two teams, the party together
  QT.forEach((q) => { const x = q.x + (q.team === "blue" ? -22 : 24); qTicket(x, TICKET_Y, q, { border: TEAMC[q.team], ring: TEAMC[q.team], age: { party: "0:09", kai: "0:08", mika: "0:07" }[q.id] }); });
  teamBracket(LANE_X.party - 22 - 111, LANE_X.party - 22 + 111, 643, BLUE, "TEAM BLUE", 1);
  teamBracket(LANE_X.kai + 24 - 84, LANE_X.mika + 24 + 84, 643, PINK, "TEAM PINK", 1);
  ring(LEASE_C[0], LEASE_C[1] - 6, 36, 0.95, GOLD, 6); serverIcon(LEASE_C[0], LEASE_C[1] - 6, 1.1, GOLD);
  txt("2V2 → SERVER B", LEASE_C[0], LEASE_C[1] + 46, { size: 16, sw: 0 }); txt("10 s", LEASE_C[0] + 56, LEASE_C[1] - 38, { size: 15, sw: 0, color: GREY });
  txt("10 s lease, renewed every 5 s", LEASE_C[0] - 12, STORE.y + STORE.h + 21, { size: 13.5, sw: 0, color: "#a9a6d6", font: MONO });
  recordCard(REC_C[0], REC_C[1], { sub: "2V2 DUEL · TIDEWATER", code: "7F3A", blue: ["liam", "nova"], pink: ["kai", "mika"] });
  MTK.forEach(([id]) => mTicket(MT[id][0], MT[id][1], id, "7F3A", { ring: TEAMC[PL[id].team] }));
  crown(crownSpot("B")[0], crownSpot("B")[1], 1, -14);
  txt("matchmaker", CARD.B.x + CW - 50, CY + 28, { size: 17, align: "right", color: GOLD, sw: 4 });
  // reads / writes of the shared store
  flowArrow([[282, 402], [300, 470], [300, 480], [300, 553]], LAV, 5, [3, 9]);                 // 1 ticket in
  flowArrow([[700, 412], [700, 470], [560, 450], [530, 552]], LIME, 5, [3, 9]);                // 2 formation reads the queue
  flowArrow([[1700, 500], [1700, 450], [1250, 470], [1196, 414]], "#ffffff", 4.5, [3, 9]);     // 6 lobby polls its tickets
  for (const [n, x, y] of [[1, 336, 436], [2, 628, 470], [3, 952, 434], [4, 1268, 552], [5, 1568, 549], [6, 1460, 446], [7, 250, 690], [8, MS.x + 40, MS.y + 232], [9, 1528, 690]]) badge(x, y, n);
  ctx.restore();
  // legend
  const LX = 1500;
  panel(LX - 18, 146, 1906 - LX, 914, { r: 16, halftone: 0.4, shadowColor: "rgba(190,184,255,0.18)", border: "#262d5c", borderW: 2 });
  txt("THE FLOW", LX + 8, 182, { size: 26, align: "left", color: LAV, sw: 5 });
  const items = [
    [["Pick 2V2: one ticket per player", "(or party) into the shared queue"], "Inkwave_Queue_Duels2v2"],
    [["The lease holder (crown) runs the", "matchmaker: every 1 s it takes the", "oldest tickets, makes two teams,", "parties stay together"], "Inkwave_Leases · 10 s, renewed every 5 s"],
    [["It reserves a fresh match server"], "ReserveServerAsync → access code"],
    [["…writes the match record"], ["Inkwave_Matches · 5 min", "(deleted once read)"]],
    [["…and posts a match ticket per player"], "Inkwave_Tickets · 120 s"],
    [["Every lobby checks its own searching", "players' tickets every 2 s"], null],
    [["MATCH FOUND! The teleport screen", "stays up while they move"], "TeleportAsync + access code"],
    [["The match server reads the record,", "waits ≤ 20 s, bots fill gaps, then", "the Duel: first to 3 rounds"], null],
    [["Match over: back to a lobby. Dropped?", "Rejoin and you're sent back (15 min)"], "MatchReconnect"],
  ];
  let y = 228;
  items.forEach(([lines, mono], i) => {
    badge(LX + 14, y + 9, i + 1, 0.82);
    lines.forEach((ln, j) => txt(ln, LX + 44, y + 9 + j * 23, { size: 17.5, align: "left", sw: 0, color: "#fff" }));
    y += lines.length * 23;
    for (const m of mono ? [].concat(mono) : []) { txt(m, LX + 44, y + 7, { size: 13.5, align: "left", sw: 0, color: GREY, font: MONO }); y += 22; }
    y += 15;
  });
  // line key
  const KY = 972;
  ctx.save(); ctx.strokeStyle = "#262d5c"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(LX, KY - 22); ctx.lineTo(1888, KY - 22); ctx.stroke(); ctx.restore();
  for (const [i, col, dash, label] of [[0, LAV, [3, 9], "reads / writes MemoryStore"], [1, GOLD, [3, 9], "ReserveServerAsync (TeleportService)"], [2, BLUE, [], "teleport, server to server"]]) {
    const yy = KY + i * 30; ctx.save(); ctx.lineCap = "round"; ctx.lineWidth = 5; ctx.strokeStyle = col; ctx.setLineDash(dash); ctx.beginPath(); ctx.moveTo(LX + 2, yy); ctx.lineTo(LX + 40, yy); ctx.stroke(); ctx.restore();
    txt(label, LX + 54, yy, { size: 16, align: "left", sw: 0, color: GREY });
  }
  // notes along the bottom
  const NOTES = [
    ["ALONE IN THE QUEUE", LIME, ["After 20 s of searching, bots join:", "you still get a match (single-player)."]],
    ["SOLO MODES (planned, D5)", YEL, ["No queue, no matchmaker: the lobby", "reserves your own server at once."]],
    ["TESTING IT", "#7fd6ff", ["Studio: one server, MockMemoryStore, mock", "teleport. Real test: publish, then queue", "1V1 on two accounts."]],
  ];
  NOTES.forEach(([title, col, lines], i) => {
    const x = 30 + i * 486, w = 466, yb = 872, h = 186;
    panel(x, yb, w, h, { r: 14, halftone: 0.5, border: rgba(col, 0.55), borderW: 2.5, shadowColor: rgba(col, 0.14) });
    txt(title, x + 22, yb + 32, { size: 22, align: "left", color: col, sw: 5 });
    lines.forEach((ln, j) => txt(ln, x + 22, yb + 72 + j * 28, { size: 19, align: "left", sw: 0 }));
  });
}
// ------------------------------------------------------------------ boot
await Promise.all([
  loadImg("panel", "art/banner_panel.png"), loadImg("icon", "art/banner_icon.png"), loadImg("back", "art/banner_back.png"), loadImg("full", "art/banner_full.png"),
  loadImg("liam", "art/av_Liam.png"), loadImg("card2v2", "art/card_2v2.jpg"),
]);
await document.fonts.load('40px "FredokaLocal"');
try { await Promise.race([document.fonts.load('700 31px "Nunito"'), new Promise((r) => setTimeout(r, 4000))]); } catch {}
await document.fonts.ready;
BG = makeBg(); DOTS = makeDots(9, 1.35, "rgba(118,124,168,0.55)");
FS.mode = (100 * 57) / measure("1V1", 100); FS.status = (100 * 218) / measure("MATCHMAKING...", 100); FS.timer = (100 * 77) / measure("0:46", 100);
window.__gp.demo("how", false);
window.isReady = true;


function groupFly(t, t0, x, y) { // a queue ticket flies into the MATCHES record
  if (t <= t0) return { x, y, s: 1, a: 1 };
  const u = inOutSine(prog(t, t0, 0.6)); const p = bez(curve([x, y], REC_C, 90, 60), u);
  return { x: p[0], y: p[1], s: lerp(1, 0.35, u), a: 1 - prog(t, t0 + 0.45, 0.15) };
}

function drawSoloCard(cx, cy) { // the example SOLO card: no live card is solo yet (D5)
  rr(cx - 260, cy - 107, 520, 214, 18); const g = ctx.createLinearGradient(cx, cy - 107, cx, cy + 107); g.addColorStop(0, "#43309a"); g.addColorStop(1, "#160f3d"); ctx.fillStyle = g; ctx.fill();
  txt("SOLO", cx, cy - 4, { size: 120, sw: 22 });
  txt("just you", cx, cy + 68, { size: 34, color: LAV, sw: 8 });
  pill(cx + 96, cy - 94, 150, 42, YEL, INK, 4); txt("EXAMPLE", cx + 171, cy - 72, { size: 25, color: INK, sw: 0 });
}

function teleportPanel(x, y, s, t, sub, a = 1) {
  ctx.save(); ctx.globalAlpha *= a; ctx.translate(x, y); ctx.scale(s, s);
  rr(8.02, 9.02, 595.55, 100.26, 3); ctx.fillStyle = "rgba(162,240,12,0.34)"; ctx.fill();
  rr(0, 0, 596.55, 102.27, 3); ctx.fillStyle = "#050816"; ctx.fill();
  ctx.save(); rr(0, 0, 596.55, 102.27, 3); ctx.clip();
  const g = ctx.createRadialGradient(300, 51, 10, 300, 51, 320); g.addColorStop(0, rgba(LIME, 0.2)); g.addColorStop(1, rgba(LIME, 0)); ctx.fillStyle = g; ctx.fillRect(0, 0, 600, 104);
  ctx.fillStyle = "#1b2342"; ctx.fillRect(0, 0, 597, 2); ctx.restore();
  threeDots(72, 51, t, 28, 9);
  ctx.textBaseline = "alphabetic"; ctx.textAlign = "left";
  ctx.font = `${FS.mode * 1.05}px ${F}`; ctx.fillStyle = "#fff"; ctx.fillText("TELEPORTING", 140, 52);
  ctx.font = `${FS.status * 0.92}px ${F}`; ctx.fillStyle = LAV; ctx.fillText(sub, 142, 84);
  ctx.restore();
}
// BLUE WINS! (drawn over the players)
function drawWinStamp(t) {
  if (t < T.wins || t > T.back + 0.5) return;
  const L = landAt(t, T.wins, "Stamp", 3); let a = L.a; if (t > T.back - 0.1) a *= 1 - prog(t, T.back - 0.1, 0.4);
  const x = MS.x + MS.w / 2, y = MS.y + 150;
  splatDrops(x, y, t, T.wins, BLUE, 12, 170, 77, 1.8);
  withT(x, y, L.s, -6 + L.r, a, () => { txt("BLUE WINS!", x, y, { size: 70, color: BLUE, stroke: INK, sw: 28 }); txt("BLUE WINS!", x, y, { size: 70, color: "#fff", stroke: BLUE, sw: 12, drop: false }); });
}


function arrowHead(x, y, ang, col, size = 15) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(ang);
  ctx.beginPath(); ctx.moveTo(2, 0); ctx.lineTo(-size, -size * 0.62); ctx.lineTo(-size * 0.7, 0); ctx.lineTo(-size, size * 0.62); ctx.closePath();
  ctx.lineJoin = "round"; ctx.lineWidth = 4; ctx.strokeStyle = INK; ctx.stroke(); ctx.fillStyle = col; ctx.fill(); ctx.restore();
}

function flowArrow(c, col, lw = 5, dash = [], a = 1) {
  strokeCurve(c, 0, 0.97, INK, lw + 5, dash, 0, a * 0.7);
  strokeCurve(c, 0, 0.97, col, lw, dash, 0, a);
  const p1 = bez(c, 0.94), p2 = bez(c, 1); arrowHead(p2[0], p2[1], Math.atan2(p2[1] - p1[1], p2[0] - p1[0]), col);
}

function badge(x, y, n, s = 1) {
  ctx.save(); ctx.translate(x, y); ctx.scale(s, s);
  ctx.beginPath(); ctx.arc(0, 0, 20, 0, PI2); ctx.fillStyle = INK; ctx.fill();
  ctx.beginPath(); ctx.arc(0, 0, 16.5, 0, PI2); ctx.fillStyle = LIME; ctx.fill();
  ctx.restore(); txt(String(n), x, y + 1.5, { size: 22 * s, color: INK, sw: 0 });
}
// mm_architecture.png: the whole flow on one picture (a posed copy of the video's diagram at 0.8 + numbered steps)