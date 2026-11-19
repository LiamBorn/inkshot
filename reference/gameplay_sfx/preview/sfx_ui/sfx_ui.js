// sfx_ui.js — gameplay SFX plan video "Menus, lobby and crates" (agent E, port 9306).
// Footage of the LIVE screens (lobby tour, Settings, Gamemodes, matchmaking banner, death-screen SPAWN wipe,
// Inventory, Weapons, map vote, crate show) plays in a framed window; every interface sound fires on the frame where
// the footage shows the press / open / reveal, with a pill naming the cue (S.feed). Frames were pulled with
// tools/vframes into ./frames/<clip>/ (30 fps, 1600x900). A few short holds (a frozen frame) separate two sounds that
// the game fires a frame apart, so each one is heard and its pill read.
import * as M from "../mk.js";
import * as S from "../sfx.js";

M.boot({});

const FPS = 30, XF = 0.12, T0 = 2.2, OUTRO = 1.7;
// the footage window (16:9), right-aligned under the header so the pills (bottom-left) cover as little as possible
const X0 = 420, Y0 = 222, BW = 1476, BH = 830;
const SX = BW / 1920, SY = BH / 1080;
const P = (x, y) => [X0 + x * SX, Y0 + y * SY]; // source pixel (1920x1080) -> screen

// clip -> [source start time of frame 0, frame count]
const CLIP = {
  lobby: [0.1, 189], set_a: [0.2, 48], set_b: [3.1, 42], set_c: [6.1, 63], set_d: [20.3, 42],
  gm_a: [22.45, 32], gm_b: [23.9, 36], gm_c: [26.5, 48], mm: [11.3, 81], ds: [6.2, 102],
  inv: [53.9, 111], skin: [95.3, 54], buy: [105.9, 114], mv_a: [1.8, 108], mv_b: [7.75, 188],
  cs: [0.4, 156], cr_a: [3.8, 39], cr_b: [6.4, 132],
};

// caption covers (source px). dx/dy = take the patch from that offset (then blur); none = blur in place + darken.
const LT_CAP = { x: 22, y: 918, w: 600, h: 150, blur: 16, dark: 0.2 };               // lobby-tour caption + "Mouse" tag
const SET_CAP = { x: 500, y: 96, w: 920, h: 68, dy: -86, blur: 8 };                    // Settings top caption
const CS_CAP = { x: 28, y: 26, w: 640, h: 116, dy: 128, blur: 10 };                    // crate clip captions

const CH = [
  { name: "LOBBY", title: "Lobby buttons", sub: "Hover, ink drip, press and Back on the live lobby", segs: [
    { id: "lob1", clip: "lobby", a: 0.2, b: 2.0, holds: [[0.95, 0.8]], covers: [{ ...LT_CAP, from: 1.1, to: 5.56 }] },
    { id: "lob2", clip: "lobby", a: 4.75, b: 6.3, covers: [{ ...LT_CAP, from: 1.1, to: 5.56 }] },
  ] },
  { name: "SETTINGS", title: "Settings", sub: "List drops in, a slider, a toggle off and on, the red X", segs: [
    { id: "set_a", clip: "set_a", a: 0.35, b: 1.6, covers: [SET_CAP] },
    { id: "set_b", clip: "set_b", a: 3.25, b: 4.4, covers: [SET_CAP] },
    { id: "set_c", clip: "set_c", a: 6.2, b: 8.1, covers: [SET_CAP] },
    { id: "set_d", clip: "set_d", a: 20.4, b: 21.5, covers: [SET_CAP] },
  ] },
  { name: "MATCHMAKING", title: "Gamemodes and match found", sub: "Pick a mode, a locked one says no, Play, then found", segs: [
    { id: "gm_a", clip: "gm_a", a: 22.55, b: 23.45, covers: [LT_CAP] },
    { id: "gm_b", clip: "gm_b", a: 24.0, b: 25.0, covers: [LT_CAP] },
    { id: "gm_c", clip: "gm_c", a: 26.6, b: 28.0, covers: [LT_CAP] },
    { id: "mm", clip: "mm", a: 11.45, b: 13.9, crop: [187, 70, 1547, 870] },
  ] },
  { name: "SPAWN", title: "SPAWN ink wipe", sub: "SPAWN pressed: ink covers the screen, then blasts open", segs: [
    { id: "ds", clip: "ds", a: 6.45, b: 9.45, holds: [[7.0, 0.3]], crop: [80, 90, 1760, 990] },
  ] },
  { name: "INVENTORY", title: "Inventory", sub: "Switch tab, use a boost, the notification pill", segs: [
    { id: "inv", clip: "inv", a: 54.05, b: 57.4, holds: [[56.41, 0.32]], covers: [LT_CAP] },
  ] },
  { name: "WEAPONS", title: "Weapons: skins and buying", sub: "Wear a skin, buy a gun, its lock comes off", segs: [
    { id: "skin", clip: "skin", a: 95.45, b: 96.9, covers: [LT_CAP] },
    { id: "buy", clip: "buy", a: 106.05, b: 109.5, holds: [[108.534, 0.42]], covers: [LT_CAP] },
  ] },
  { name: "MAP VOTE", title: "Map vote", sub: "Your vote locks in, the last seconds tick, the winner pops", segs: [
    { id: "mv_a", clip: "mv_a", a: 1.95, b: 5.3, crop: [250, 230, 1420, 799] },
    { id: "mv_b", clip: "mv_b", a: 7.85, b: 13.9, crop: [250, 230, 1420, 799] },
  ] },
  { name: "CRATES", title: "Crate show", sub: "Drop, land, rattle, open, then a reveal per rarity", segs: [
    { id: "cs", clip: "cs", a: 0.5, b: 5.4, covers: [{ ...CS_CAP, to: 2.75 }] },
    { id: "cr_a", clip: "cr_a", a: 3.95, b: 5.0, crop: [0, 150, 1653, 930] },
    { id: "cr_b", clip: "cr_b", a: 6.5, b: 10.7, crop: [20, 160, 1560, 878] },
  ] },
];

// ---------- timeline ----------
const SEGS = [], SEG = {};
let tt = T0;
CH.forEach((ch, ci) => {
  ch.t0 = tt;
  for (const s of ch.segs) {
    s.holds = s.holds || []; s.covers = s.covers || []; s.ci = ci;
    s.s0 = tt; s.dur = (s.b - s.a) + s.holds.reduce((n, h) => n + h[1], 0); tt += s.dur; s.s1 = tt;
    SEGS.push(s); SEG[s.id] = s;
  }
  ch.t1 = tt;
});
const END = tt, DUR = +(END + OUTRO).toFixed(2);

function srcOf(s, t) { // scene time -> source time inside segment s (holds freeze the frame)
  let local = Math.max(0, t - s.s0), cur = s.a;
  for (const [at, d] of s.holds) {
    if (local < at - cur) return cur + local;
    local -= at - cur; cur = at;
    if (local < d) return at;
    local -= d;
  }
  return Math.min(s.b, cur + local);
}
// source time -> scene time (after = the moment right after a hold placed at that same source time)
function at(id, src, after = false) {
  const s = SEG[id]; let add = 0;
  for (const [h, d] of s.holds) if (h < src || (after && h <= src)) add += d;
  return +(s.s0 + (src - s.a) + add).toFixed(3);
}

// ---------- the sounds ----------
const UI = 0.6, STING = 0.78;
const CUES = [
  // 1 LOBBY
  { t: at("lob1", 0.8), name: "UiHover", gain: 0.55, sub: "Pointer lands on the Shop button" },
  { t: +(at("lob1", 0.95) + 0.32).toFixed(3), name: "UiDrip", gain: 0.6, sub: "Ink drips off the hovered Shop button" },
  { t: at("lob1", 1.04, true), name: "UiClick", gain: UI, sub: "Shop button pressed" },
  { t: +(at("lob1", 1.04, true) + 0.05).toFixed(3), name: "UiOpen", gain: 0.5, pill: false },
  { t: at("lob2", 5.38), name: "UiBack", gain: UI, sub: "Back pressed: the Shop closes" },
  { t: +(at("lob2", 5.38) + 0.06).toFixed(3), name: "UiClose", gain: 0.5, pill: false },
  // 2 SETTINGS
  { t: at("set_a", 0.78), name: "UiOpen", gain: UI, sub: "Settings: the list drops down" },
  { t: at("set_b", 3.56), name: "UiSlider", gain: 0.55, count: 5, every: 0.11, sub: "Camera Sensitivity dragged 1 → 1.45" },
  { t: at("set_c", 6.49), name: "UiToggleOff", gain: 0.65, sub: "Third Person Camera switched OFF" },
  { t: at("set_c", 7.755), name: "UiToggle", gain: 0.65, sub: "Third Person Camera switched ON" },
  { t: at("set_d", 20.795), name: "UiClose", gain: UI, sub: "Red X: the Settings list folds up" },
  // 3 MATCHMAKING
  { t: at("gm_a", 22.95), name: "UiClick", gain: UI, sub: "Ranked row clicked" },
  { t: at("gm_b", 24.38), name: "UiError", gain: UI, sub: "Locked · level 100 pressed: refused" },
  { t: at("gm_c", 27.05), name: "UiConfirm", gain: 0.65, sub: "Play pressed: the search starts" },
  { t: at("mm", 12.09), name: "MatchFound", gain: STING, sub: "Lobby banner: MATCH FOUND!" },
  // 4 SPAWN
  { t: at("ds", 6.99), name: "UiConfirm", gain: 0.6, sub: "SPAWN pressed on the death screen" },
  { t: at("ds", 7.1), name: "UiSplatIn", gain: 0.65, sub: "The respawn ink wipe covers the screen" },
  { t: at("ds", 8.38), name: "UiSplatClear", gain: 0.65, sub: "The wipe blasts open: back in the match" },
  // 5 INVENTORY
  { t: at("inv", 54.42), name: "UiTab", gain: UI, sub: "Crates → Consumables tab" },
  { t: at("inv", 56.385), name: "UiConsume", gain: 0.65, sub: "Use: the 2× XP Boost starts (30:00)" },
  { t: at("inv", 56.43, true), name: "UiNotify", gain: UI, sub: "Pill: 2× XP Boost on · 30:00 left" },
  // 6 WEAPONS
  { t: at("skin", 95.845), name: "UiEquip", gain: 0.65, sub: "Rice Paper skin worn on the Ink AK" },
  { t: at("buy", 106.39), name: "UiClick", gain: 0.55, sub: "Buy pressed: it turns into Confirm" },
  { t: at("buy", 107.79), name: "UiConfirm", gain: 0.6, sub: "Confirm pressed: Buying..." },
  { t: at("buy", 108.52), name: "UiPurchase", gain: 0.7, sub: "Bought: Owned, 1,500 coins count down" },
  { t: at("buy", 108.56, true), name: "UiUnlock", gain: 0.7, sub: "The lock comes off: Ink Burst Rifle unlocked" },
  // 7 MAP VOTE
  { t: at("mv_a", 4.58), name: "UiVoteLock", gain: 0.65, sub: "Your vote lands on CTF" },
  { t: at("mv_b", 8.14), name: "UiVoteLock", gain: 0.65, sub: "Vote moved to TDM" },
  { t: at("mv_b", 9.55), name: "UiVoteTick", gain: 0.6, count: 3, every: 1.0, sub: "The vote bar pulses its last 3 seconds" },
  { t: at("mv_b", 12.62), name: "VoteReveal", gain: STING, sub: "TDM wins: the card pops, NEXT!" },
  // 8 CRATES
  { t: at("cs", 1.0), name: "CrateDrop", gain: 0.65, sub: "Crate falls from the sky (landing ring)" },
  { t: at("cs", 1.69), name: "CrateLand", gain: 0.68, sub: "Crate lands with an ink splash" },
  { t: at("cs", 2.48), name: "CrateShake", gain: 0.6, count: 3, every: 0.6, sub: "Crate glows and rattles before it opens" },
  { t: at("cs", 4.04), name: "CrateOpen", gain: 0.68, sub: "Lid bursts off, the beam shoots up" },
  { t: at("cs", 4.4), name: "RevealEpic", gain: STING, sub: "The skin rises: EPIC · Ink Burst Rifle | Throw-Up" },
  { t: at("cr_a", 4.25), name: "RevealCommon", gain: 0.72, sub: "COMMON: Ink Shotgun | Traffic Cone" },
  { t: at("cr_b", 6.86), name: "RevealRare", gain: 0.75, sub: "RARE: Ink Shotgun | Neon Tube" },
  { t: at("cr_b", 8.07), name: "RevealEpic", gain: STING, sub: "EPIC: Ink Pistol | Supernova" },
  { t: at("cr_b", 9.47), name: "RevealLegendary", gain: 0.8, sub: "LEGENDARY: Ink AK | Wildstyle" },
].sort((p, q) => p.t - q.t);
const DRIP_T = CUES.find((c) => c.name === "UiDrip").t;

// ---------- frames ----------
const cache = new Map();
function frameKey(clip, src) { const [st, n] = CLIP[clip]; const i = Math.max(0, Math.min(n - 1, Math.floor((src - st) * FPS + 1e-3))); return `${clip}/f${String(i).padStart(5, "0")}.jpg`; }
function load(key) {
  if (cache.has(key)) return cache.get(key);
  const p = new Promise((res) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => { console.error("missing frame " + key); res(null); }; im.src = "frames/" + key; });
  cache.set(key, p); if (cache.size > 60) cache.delete(cache.keys().next().value);
  return p;
}
function segAt(t) { if (t < SEGS[0].s0) return 0; for (let i = 0; i < SEGS.length; i++) if (t < SEGS[i].s1) return i; return SEGS.length - 1; }
function layersAt(t) { // [{seg, src, alpha}] bottom first
  const i = segAt(t), s = SEGS[i], out = [{ s, src: srcOf(s, Math.min(t, s.s1 - 1e-4)), alpha: 1 }];
  if (i > 0 && t >= s.s0 && t < s.s0 + XF) { const p = SEGS[i - 1]; out.push({ s: p, src: p.b, alpha: 1 - (t - s.s0) / XF }); }
  return out;
}
let cur = [];
async function prepare(t) {
  const L = layersAt(t);
  const ims = await Promise.all(L.map((l) => load(frameKey(l.s.clip, l.src))));
  cur = L.map((l, k) => ({ ...l, im: ims[k] }));
}

// ---------- drawing ----------
const FULL = [0, 0, 1920, 1080];
let off = null;
// a caption cover: a blurred patch of the same frame (taken dx/dy away, or in place), feathered into the footage
function cover(g, l, r) {
  if ((r.from !== undefined && l.src < r.from) || (r.to !== undefined && l.src > r.to)) return;
  const im = l.im, [cx, cy, cw] = l.s.crop || FULL, sc = BW / cw;
  const dx = X0 + (r.x - cx) * sc, dy = Y0 + (r.y - cy) * sc, dw = r.w * sc, dh = r.h * sc;
  const f = r.feather || 16, m = Math.ceil(f * 1.5);
  off = off || document.createElement("canvas");
  off.width = Math.ceil(dw + 2 * m); off.height = Math.ceil(dh + 2 * m);
  const o = off.getContext("2d");
  o.clearRect(0, 0, off.width, off.height);
  o.filter = `blur(${r.blur || 10}px)`;
  o.drawImage(im, 0, 0, im.width, im.height, m - (r.x + (r.dx || 0)) * sc, m - (r.y + (r.dy || 0)) * sc, 1920 * sc, 1080 * sc);
  o.filter = "none";
  if (r.dark) { o.fillStyle = `rgba(10,12,26,${r.dark})`; o.fillRect(0, 0, off.width, off.height); }
  o.globalCompositeOperation = "destination-in"; o.filter = `blur(${f * 0.3}px)`;
  o.fillStyle = "#000"; o.fillRect(m - f * 0.6, m - f * 0.6, dw + f * 1.2, dh + f * 1.2);
  o.globalCompositeOperation = "source-over"; o.filter = "none";
  g.drawImage(off, dx - m, dy - m);
}
function drawFootage(g, t) {
  const base = cur[0]; if (!base || !base.im) return;
  // backdrop: the same frame, blurred and dimmed, filling the screen
  g.save(); g.filter = "blur(34px) brightness(0.5) saturate(1.15)"; g.drawImage(base.im, -120, -70, M.W + 240, M.H + 140); g.restore();
  g.fillStyle = "rgba(8,10,24,0.32)"; g.fillRect(0, 0, M.W, M.H);
  M.vignette(g, 0.5);
  // window
  g.save(); g.shadowColor = "rgba(0,0,0,0.55)"; g.shadowBlur = 40; g.shadowOffsetY = 10;
  M.rrect(g, X0, Y0, BW, BH, 18); g.fillStyle = "#000"; g.fill(); g.restore();
  g.save(); M.rrect(g, X0, Y0, BW, BH, 18); g.clip();
  for (const l of cur) {
    if (!l.im) continue;
    const [cx, cy, cw, ch] = l.s.crop || FULL, k = l.im.width / 1920;
    g.globalAlpha = l.alpha; g.drawImage(l.im, cx * k, cy * k, cw * k, ch * k, X0, Y0, BW, BH);
    for (const r of l.s.covers) cover(g, l, r);
  }
  g.globalAlpha = 1;
  g.restore();
  M.rrect(g, X0, Y0, BW, BH, 18); g.lineWidth = 3; g.strokeStyle = "rgba(255,255,255,0.2)"; g.stroke();
}

// the UiFx drip: an ink drop swells under the hovered Shop button, lets go and lands with a tiny splat
function drip(g, t) {
  const dt = t - DRIP_T + 0.1; if (dt < 0 || dt > 0.75) return;
  const col = "#f2bd3a", line = "rgba(40,24,6,0.85)";
  const [bx, by] = P(992, 996); const fall = 62 * SY;
  g.save();
  if (dt < 0.14) { // swelling bulge on the button's lower edge
    const r = 9 * M.ease.outCubic(dt / 0.14);
    g.beginPath(); g.ellipse(bx, by + r * 0.5, r * 0.85, r, 0, 0, Math.PI * 2); g.fillStyle = col; g.fill(); g.lineWidth = 2; g.strokeStyle = line; g.stroke();
  } else if (dt < 0.42) { // falling teardrop
    const u = (dt - 0.14) / 0.28, y = by + 5 + fall * u * u, r = 8;
    g.beginPath(); g.moveTo(bx, y - r * 2.1); g.quadraticCurveTo(bx + r * 1.05, y - r * 0.3, bx + r * 0.95, y + r * 0.2);
    g.arc(bx, y + r * 0.2, r * 0.95, 0, Math.PI); g.quadraticCurveTo(bx - r * 1.05, y - r * 0.3, bx, y - r * 2.1); g.closePath();
    g.fillStyle = col; g.fill(); g.lineWidth = 2; g.strokeStyle = line; g.stroke();
    M.dot(g, bx - r * 0.35, y - r * 0.2, r * 0.28, "#fff", 0.7);
  } else { // splat on the floor
    const u = (dt - 0.42) / 0.33, a = 1 - u * u;
    M.inkSplat(g, bx, by + fall + 12, 11, col, { seed: 7, grow: Math.min(1, u * 3), alpha: a, drops: 5, squash: 0.45 });
  }
  g.restore();
}

function outro(g, t) {
  const u = M.u01(t, END, END + 0.6); if (u <= 0) return;
  g.fillStyle = `rgba(8,10,24,${0.72 * u})`; g.fillRect(0, 0, M.W, M.H);
  M.text(g, "Menus, lobby and crates", M.W / 2, M.H / 2 - 30, { size: 64, alpha: u, stroke: 8 });
  M.text(g, "31 interface sounds on the live screens", M.W / 2, M.H / 2 + 34, { size: 30, alpha: u, font: M.BODY, weight: 800, color: "rgba(220,228,240,0.9)" });
}

const NAMES = CH.map((c) => c.name);
M.scene("sfx_ui", DUR, (t, g) => {
  drawFootage(g, t);
  if (t >= SEG.lob1.s0 - 0.1 && t < SEG.lob1.s1 + 0.1) drip(g, t);
  const ci = Math.max(0, CH.findIndex((c) => t < c.t1)); const idx = t >= END ? CH.length - 1 : ci;
  if (t >= T0 - 0.1 && t < END + 0.3) {
    const ch = CH[idx];
    S.header(g, t, { badge: `${idx + 1} · ${ch.name}`, title: ch.title, sub: ch.sub, chapters: NAMES, at: idx, t0: ch.t0 });
  }
  outro(g, t);
  S.feed(g, t, CUES);
  M.titleCard(g, t, { cat: "SFX", title: "Menus, lobby and crates", sub: "Interface sounds on the live lobby, menus, map vote and crates" });
}, { cues: CUES, prepare });

window.__sfx_ui = { CH, SEGS, CUES, END, DUR };
