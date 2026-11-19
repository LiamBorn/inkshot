// INKSHOT DeathScreenFinal: the user's Figma frame (Splatoon UI > InkShot > "DeathScreenFinal", group 1025:583, redrawn
// 2026-10-21) played on the live death screen's motion. Plan: reference/deathscreen_final/PLAN.md.
// The live curves are 1:1 ports of the game's code (reference/deathscreen_final/code_map/MAP.md):
//   MatchHud.Screens.SplattedScreenV1/V2  splatHit, splatFrame, dripCycle, dropFall, cardMotion, the number's stamp,
//                                         the RESPAWN NOW states, the glass / card / ready sprays, the gun's swing,
//                                         kick and glint, the weapon line's rise, the jelly SPAWN (live since 10-18)
//   Client.UI.InkSplat (kit.js)           land, punch, press, dry, drops / drop (TimeScale 4)
//   Client.UI.SplatWipe                   the respawn wipe (5 covers, backdrop, splat-shaped hole, rim flash)
// TODAY = the live InkShot screen (bottom-right card, avatar + HP bar, the lobby's jelly SPAWN).
// FINAL = DeathScreenFinal: the card in the bottom centre, no avatar / HP bar, flat SPAWN [SPACE] + LOBBY buttons.
// The art is the live template's: white tint pictures painted with the killer's ink + untinted Shine pictures.
import * as K from "./kit.js";

const W = 1920, H = 1080, TS = 4; // InkSplat.TimeScale (the ink motion plays at 1/4 speed)
const sc = (plan) => plan * TS;
const clamp = K.clamp, lerp = K.lerp;
const rad = (d) => (d * Math.PI) / 180;
const asset = (p) => (window.DS_ASSETS && window.DS_ASSETS[p]) || "art/" + p;
const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
const mix = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u)];
const FONT = "FredokaLocal";
const UI_FONT = `"Helvetica Neue", Helvetica, Arial, sans-serif`;

// ------------------------------------------------------------------------------------------------ the plan's picks
// The videos show the ★ picks of PLAN §10. Each is one switch here.
const PICK = {
  lobbyKey: "L", // D8 ★ the HUD's Lobby key (M stays the Super Jump map); "M" = as drawn
  waitStyle: "fill", // D3 ★ dark lime that fills as the countdown runs; "grey" = the 10-17 grey
  leaveStyle: "wipe", // D10 ★ the respawn splat wipe in your ink, opening on the lobby; "fade" = a quick fade
  lobbyLock: 5, // D9 ★ your "out of combat only" rule stays: in rotation rounds a leave waits 5 s after the last hit
};

// ------------------------------------------------------------------------------------------------ data
const INK = {
  Magenta: [250, 5, 218], // the Figma art (the template's PinkImage)
  Cobalt: [47, 91, 255],
  Tangerine: [255, 138, 20],
  Lime: [178, 240, 44],
  Purple: [150, 64, 255],
};
const WEAPONS = {
  InkAK: { name: "Ink AK", pic: "guns/InkAK.png" },
  InkBurstRifle: { name: "Ink Burst Rifle", pic: "guns/InkBurstRifle.png" },
  InkShotgun: { name: "Ink Shotgun", pic: "guns/InkShotgun.png" },
  InkSniper: { name: "Ink Sniper", pic: "guns/InkSniper.png" },
  InkPistol: { name: "Ink Pistol", pic: "guns/InkPistol.png" },
  InkGrenade: { name: "Ink Grenade", pic: "guns/InkGrenade.png", tall: true },
  InkRPG: { name: "Ink RPG", pic: "guns/InkRPG.png" },
  TidalSlam: { name: "Tidal Slam", pic: "guns/TidalSlam.png", icon: true },
  InkTempest: { name: "Ink Tempest", pic: "guns/InkTempest.png", icon: true },
  FigmaBlaster: { name: "Ink Blaster", pic: "guns/FigmaBlaster.png", figma: true },
};

// The border's 9 drips, cut out of the top tiles (Screen.Border.Drips; reference/deathscreen_goo/drips.json):
// design rect (top-left x, y, w, h), PixelSize, StretchFrom / StretchTo (the stem rows), Start (s after the splat).
const DRIP_DATA = [
  ["Drip01", 176.7, 65.3, 64.0, 75.3, 96, 113, 74, 79, 0.8],
  ["Drip02", 298.7, 67.3, 40.7, 65.3, 61, 98, 40, 45, 0.71],
  ["Drip03", 426.7, 96.7, 89.3, 140.0, 134, 210, 76, 81, 0.56],
  ["Drip04", 516.0, 89.3, 50.7, 115.3, 76, 173, 71, 76, 0.58],
  ["Drip05", 661.3, 51.3, 53.3, 82.0, 80, 123, 38, 43, 0.63],
  ["Drip06", 1170.7, 55.3, 72.0, 78.7, 108, 118, 47, 52, 0.84],
  ["Drip07", 1432.0, 56.7, 40.7, 68.0, 61, 102, 40, 45, 0.68],
  ["Drip08", 1530.7, 71.3, 104.0, 158.0, 156, 237, 107, 112, 0.55],
  ["Drip09", 1738.7, 84.7, 48.7, 95.3, 73, 143, 74, 79, 0.7],
];
// a drip's rhythm comes from its name (dripCycle's key): (code * 31 + byte) % 1000003
const nameKey = (s) => { let c = 0; for (const ch of s) c = (c * 31 + ch.charCodeAt(0)) % 1000003; return c / 1000003; };
const DRIPS = DRIP_DATA.map(([n, x, y, w, h, pw, ph, f, to, start]) => ({ n, x, y, w, h, pw, ph, f, to, start, key: nameKey(n) }));
const TILES = [[0, 0], [0, 1], [0, 2], [1, 0], [1, 2], [2, 0], [2, 1], [2, 2]];

// ------------------------------------------------------------------------------------------------ layouts (design px)
// Centres of each part on the 1920 x 1080 frame; Figma rotations are counter-clockwise, so canvas = minus.
// TODAY: the live InkShot card (Figma 1025:583 as it was on 2026-10-17; SPAWN = the lobby jelly since 2026-10-18,
// 300 px wide, centred 10 px above the old face, the number at its top right, the key cap on its left end).
const TODAY = {
  scale: 1,
  splat: { x: 1432.5, y: 723.4 },
  glosses: [
    { img: "card/gloss_left.png", x: 1497.4, y: 795.7, w: 17, h: 88, r: -80.81 },
    { img: "card/gloss_bottom.png", x: 1535.8, y: 660.7, w: 44, h: 36, r: 62.01 },
    { img: "card/gloss_top.png", x: 1271.3, y: 787.4, w: 38, h: 22, r: 143.49 },
  ],
  droplet: { x: 1225.5, y: 783.6, s: 1 },
  tag: { x: 1431.6, y: 621.9, r: -5, w: 300, h: 50, rr: 26, tx: 0.5 },
  name: { x: 1433.5, y: 705.2, r: -6, maxW: 300 },
  line: { x: 1439.9, y: 752.0, r: -6, maxW: 300 },
  well: { x: 1110, y: 723 },
  hp: { x: 1110, y: 816, w: 150, h: 12 },
  gun: { x: 1712.5, y: 723, w: 287, h: 290 },
  jelly: { x: 1433.5, y: 929, w: 300, h: 136.1 },
  digit: { x: 1571, y: 883.5 },
  key: { x: 1292.5, y: 939.9, r: -8, w: 81.5, h: 42.9 },
};
// FINAL: DeathScreenFinal (1025:583, 2026-10-21). The splat group (splat, glosses, droplet) and the SPLATTED BY pill
// are 0.884 of today's size; the texts keep their sizes (name 50, line 25, tag 35); the card is centred (x 669-1251).
const S = 414.63 / 469;
const FINAL = {
  scale: S,
  splat: { x: 876.3, y: 784.6 },
  glosses: [
    { img: "card/gloss_left.png", x: 933.7, y: 848.5, w: 17 * S, h: 88 * S, r: -80.81 },
    { img: "card/gloss_bottom.png", x: 967.6, y: 729.1, w: 44 * S, h: 36 * S, r: 62.01 },
    { img: "card/gloss_top.png", x: 733.8, y: 841.2, w: 38 * S, h: 22 * S, r: 143.49 },
  ],
  droplet: { x: 693.4, y: 837.7, s: 22.2 / 25 },
  tag: { x: 875.5, y: 694.8, r: -5, w: 265.2, h: 44.2, rr: 22.1, tx: -4 },
  name: { x: 871.3, y: 772, r: -6, maxW: 254 },
  line: { x: 876.3, y: 816.6, r: -6, maxW: 265 },
  gun: { x: 1124.2, y: 784.2, w: 254.3, h: 256.4 },
  spawn: { x: 806.5, y: 962.2, w: 275, h: 100, r: 19 },
  lobby: { x: 1112.5, y: 962.2, w: 275, h: 100, r: 19 },
  wordDy: -7.7, // the big word's glyph centre above the button's centre (Figma, alignV bottom)
  keyDy: 28, // the [KEY] line's glyph centre below it
  digit: { x: 944, y: 912.7 },
};

// ------------------------------------------------------------------------------------------------ live motion (ported)
const PRESETS = K.Presets;
const SPLAT_WELL = { From: 0.6, Peak: 1.04, Hit: 0.1, Settle: 0.14, Turn: 8 };
const GUN = { From: 0.72, Peak: 1.06, Hit: 0.09, Settle: 0.13, Turn: 14 }; // V2: lands like a panel, turning in from the right
// plan seconds after the splat (x4 real): V1's roles, V2's gun / line / health / SPAWN, and FINAL's LOBBY
const ENTER = {
  Splat: 0.18, Name: 0.28, Tag: 0.36, Droplet: 0.4, Avatar: 0.44, Card: 0.18,
  Gun: 0.225, Line: 0.32, Health: 0.44, Spawn: 0.5, Lobby: 0.53,
};
const READY_GREEN = [88, 232, 110];
const LIME_DIGIT = "#C9FF3B";
const YELLOW = "#FFE240"; // the lobby's hovered title

function splatHit(u) {
  const tp = u / TS;
  if (tp < 0) return [0.25, 0];
  if (tp < 0.07) { const k = 1 - Math.pow(1 - tp / 0.07, 4); return [0.25 + 0.75 * k, 0.96 * clamp(tp / 0.02, 0, 1)]; }
  const k = clamp((tp - 0.07) / 0.25, 0, 1);
  return [1 + 0.35 * (1 - Math.pow(1 - k, 3)), 0.96 * (1 - k * k)];
}
function splatFrame(u) {
  const tp = u / TS - 0.02;
  if (tp <= 0) return 1.3;
  if (tp >= 0.14) return 1;
  return 1.3 + (1 - 1.3) * (1 - Math.pow(1 - tp / 0.14, 4));
}
function rangeOf(r, key, salt) { const x = Math.sin(key * 1000 * 12.9898 + salt * 78.233) * 43758.5453; return r[0] + (r[1] - r[0]) * (x - Math.floor(x)); }
function dripCycle(t, start, key) {
  const stretchTime = rangeOf([1.3, 2.1], key, 11), reach = 1 + rangeOf([0.45, 0.9], key, 12), rest = rangeOf([0.3, 1.1], key, 13);
  const cycle = stretchTime + 0.14 + 0.6 + rest;
  const since = t - start;
  if (since <= 0) return [1, 1, null, reach];
  const turns = Math.floor(since / cycle);
  let p = since - turns * cycle;
  const fallAge = p >= stretchTime ? p - stretchTime : turns > 0 ? p + cycle - stretchTime : null;
  if (p < stretchTime) return [1 + (reach - 1) * Math.pow(p / stretchTime, 1.7), 1, fallAge, reach];
  p -= stretchTime;
  if (p < 0.14) { const k = p / 0.14; return [reach + (0.82 - reach) * (1 - (1 - k) * (1 - k)), 0, fallAge, reach]; }
  p -= 0.14;
  if (p < 0.6) { const k = 1 - Math.pow(1 - p / 0.6, 3); return [0.82 + 0.18 * k, 0.2 + 0.8 * k, fallAge, reach]; }
  return [1, 1, fallAge, reach];
}
const dropFall = (age) => [0.05 * age + 0.65 * age * age, 0.05 + 1.3 * age];

function presetFor(role) {
  if (role === "Name" || role === "Tag") return PRESETS.Stamp;
  if (role === "Droplet") return PRESETS.Dot;
  if (role === "Avatar" || role === "Spawn" || role === "Lobby") return SPLAT_WELL;
  if (role === "Health") return PRESETS.Panel;
  if (role === "Gun") return GUN;
  return PRESETS.Splat;
}
// cardMotion: { s, r (deg, clockwise), a, y (px) }
function cardMotion(role, u) {
  const v = u - sc(ENTER[role] ?? ENTER.Card);
  if (role === "Line") {
    const k = clamp(v / sc(0.25), 0, 1), rise = 1 - Math.pow(1 - k, 3);
    return { s: 1, r: 0, a: v <= 0 ? 0 : rise, y: 21.8 * (1 - rise) };
  }
  const sign = role === "Tag" || role === "Spawn" || role === "Gun" ? -1 : 1; // LOBBY turns in the other way
  const l = K.land(v, presetFor(role), TS, sign, role === "Name" ? 1.9 : undefined);
  if (role === "Card") return { s: 1, r: 0, a: l.a, y: 0 };
  return { s: l.s, r: l.r, a: l.a, y: 0 };
}

// ------------------------------------------------------------------------------------------------ the lobby jelly (TODAY's SPAWN)
// SplattedScreenV2 "Jelly" mode (2026-10-18): the lobby's SpawnBtn parts, button-relative (Scale), with the lobby
// motion (LobbyScreen.Hud.Motion): grey copies fade out at the ready time, then it breathes, its bubbles float, a shine
// passes every 2 s; hovered it grows x1.06 and wobbles; a press squishes it.
const JELLY = [
  { k: "Bubble1", lime: "jelly/lime_R1.png", grey: "jelly/grey_Bubble1.png", x: 0.0414, y: 0.1134, w: 0.1057, h: 0.2771, bubble: 1 },
  { k: "Bubble2", lime: "jelly/lime_R2.png", grey: "jelly/grey_Bubble2.png", x: 0.0246, y: 0.3218, w: 0.04, h: 0.1071, bubble: 2 },
  { k: "Bubble3", lime: "jelly/lime_R3.png", grey: "jelly/grey_Bubble3.png", x: 0.934, y: 0.7135, w: 0.0429, h: 0.1134, bubble: 3 },
  { k: "Bubble4", lime: "jelly/lime_R4.png", grey: "jelly/grey_Bubble4.png", x: 0.9677, y: 0.3634, w: 0.0886, h: 0.2393, bubble: 4 },
  { k: "Bubble5", lime: "jelly/lime_R4.png", grey: "jelly/grey_Bubble4.png", x: 0.7169, y: 0.9106, w: 0.0886, h: 0.2393, bubble: 5 },
  { k: "Bubble6", lime: "jelly/lime_R4.png", grey: "jelly/grey_Bubble4.png", x: 0.2023, y: 0.9106, w: 0.0886, h: 0.2393, bubble: 6 },
  { k: "Body", lime: "jelly/lime_R7.png", grey: "jelly/grey_Body.png", x: 0.4791, y: 0.4698, w: 0.8914, h: 0.9005, body: true },
  { k: "Rim", lime: "jelly/lime_R8.png", grey: "jelly/grey_Rim.png", x: 0.4791, y: 0.4698, w: 0.8629, h: 0.8375, body: true },
  { k: "Swirls", lime: "jelly/lime_R9.png", grey: "jelly/grey_Swirls.png", x: 0.4803, y: 0.4729, w: 0.8343, h: 0.7431, body: true, swirl: true },
  { k: "Shine", lime: "jelly/lime_R10.png", grey: "jelly/grey_Shine.png", x: 0.4734, y: 0.454, w: 0.8229, h: 0.6675, body: true },
];
const breathe = (t) => 0.016 * Math.sin((2 * Math.PI * t) / 2.2);
function bob(index, t) {
  const period = 1.7 + 0.27 * index, phase = index * 1.3;
  return [1.2 * Math.cos((2 * Math.PI * t) / (period * 1.3) + phase), 3.2 * Math.sin((2 * Math.PI * t) / period + phase)];
}
const wobble = (age, amount, freq, damp) => (age <= 0 ? 0 : amount * Math.exp(-damp * age) * Math.sin(2 * Math.PI * freq * age));

// ------------------------------------------------------------------------------------------------ the splat's wiggle (FINAL)
// (2026-10-21, user: "Make the splat have like a wiggle animation effect") Once the splat has landed it wiggles like
// jelly: a squash and stretch (x and y in opposite phase, a second, faster wave on top so it never looks mechanical)
// with a slow sway; and a bigger damped wobble whenever something hits the card (SPAWN lighting up, a press, a refused
// LOBBY press). Its droplet bobs with it. The texts stay still, so they stay readable.
const WIGGLE = {
  Squash: 0.034, Hz: 1.25, // ±3.4 % squash and stretch, 1.25 a second
  Sway: 2.0, SwayHz: 0.6, // ±2°, 0.6 a second
  In: 0.4, // s to ease in once the splat has landed
  Burst: 0.09, BurstHz: 3.2, BurstDamp: 5.5, BurstTurn: 3.2, // an impact: ±9 % at 3.2 a second, gone in ~0.8 s
  Drop: 4, DropHz: 0.9, // the droplet bobs ±4 px
};
const SPLAT_LANDED = sc(ENTER.Splat) + K.landEnd(PRESETS.Splat, TS); // 0.72 + 0.92 = 1.64 s after the splat
function splatWiggle(d, u, T) {
  const k = clamp((u - SPLAT_LANDED) / WIGGLE.In, 0, 1);
  if (k <= 0) return { sx: 1, sy: 1, r: 0, dx: 0, dy: 0 };
  const e = k * k * (3 - 2 * k);
  const wave = (Math.sin(2 * Math.PI * WIGGLE.Hz * T) + 0.35 * Math.sin(2 * Math.PI * WIGGLE.Hz * 2.1 * T + 1.3)) / 1.35;
  let sq = WIGGLE.Squash * e * wave;
  let r = WIGGLE.Sway * e * Math.sin(2 * Math.PI * WIGGLE.SwayHz * T + 0.7);
  for (const at of [d.ready, d.press, d.lobbyPress, ...d.lobbyTries]) {
    const age = at == null ? -1 : T - at;
    if (age <= 0 || age > 1.2 || at < d.t0 + SPLAT_LANDED) continue;
    const decay = Math.exp(-WIGGLE.BurstDamp * age);
    sq += WIGGLE.Burst * decay * Math.sin(2 * Math.PI * WIGGLE.BurstHz * age);
    r += WIGGLE.BurstTurn * decay * Math.sin(2 * Math.PI * WIGGLE.BurstHz * 0.5 * age);
  }
  return {
    sx: 1 + sq, sy: 1 - sq, r,
    dx: 1.2 * e * Math.cos(2 * Math.PI * WIGGLE.DropHz * 0.8 * T + 0.4), dy: WIGGLE.Drop * e * Math.sin(2 * Math.PI * WIGGLE.DropHz * T + 2),
  };
}
const STILL = { sx: 1, sy: 1, r: 0, dx: 0, dy: 0 };

// ------------------------------------------------------------------------------------------------ the border's wave (FINAL)
// (2026-10-21, user: "Have the border have like a constant motion wave effect as well as keeping the dripping") The
// slime border ripples all the time once it has slammed in: waves travel around the frame (clockwise, a smaller
// counter-moving ripple on top) and die into the corners, so the thick corner pools stay put and no seam shows. Built
// the way Roblox can, with the same pictures: the border is cut into 20 px strips along each edge (each strip shows a
// slice of the tile pictures), and each strip stretches in or out from its screen edge so the slime's inner edge moves
// by the wave. The drips ride the wave and keep dripping.
const WAVE = {
  Amp: 10, // px the inner edge moves in and out
  L1: 760, T1: 2.6, // the main wave: 760 px long, one wavelength every 2.6 s (about 290 px/s, clockwise)
  L2: 430, T2: 3.7, // a smaller ripple the other way
  Slice: 20, Top: 240, Bottom: 240, Side: 240, // strip width; how deep the top / bottom / side strips reach
  From: 0.62, In: 0.5, // starts once the slam has settled, eased in over 0.5 s
};
// per strip, how deep the slime runs from its screen edge (design px; measured from the tile pictures)
const WAVE_DEPTH = {"top":[240,240,205,205,132,117,106,97,90,88,88,88,67,65,68,84,84,84,91,97,102,103,103,103,103,103,102,102,94,89,82,72,61,58,58,58,75,88,92,90,84,74,63,57,79,84,63,67,74,78,81,85,93,101,100,85,62,53,59,70,70,70,69,72,83,93,98,96,90,80,73,72,72,65,60,62,75,90,90,90,90,90,92,103,103,93,88,103,128,128,141,160,182,214,240,240],"bottom":[240,240,240,240,194,181,169,177,101,102,87,61,58,59,63,70,78,85,88,87,81,71,62,56,53,55,59,67,77,86,92,96,99,99,97,94,91,86,81,75,70,66,63,61,62,64,69,76,82,86,90,92,91,90,87,83,78,72,67,62,58,55,55,57,60,64,67,71,74,76,76,74,72,70,71,75,81,87,90,88,84,77,71,65,62,62,66,74,138,154,156,186,215,240,240,240],"left":[35,35,39,46,56,69,81,92,100,103,103,98,89,72,57,56,58,49,35,30,30,30,30,36,45,59,74,85,88,86],"right":[46,53,64,76,88,94,96,94,90,90,89,61,56,54,56,59,64,71,77,84,89,93,96,96,93,89,83,75,69,66]};
// the wave at a point on one edge (0 top, 1 right, 2 bottom, 3 left; pos along that edge in px): -Amp..Amp, 0 at the corners
function waveAt(edge, pos, t) {
  const len = edge % 2 === 0 ? W : H;
  const s = edge === 0 ? pos : edge === 1 ? W + pos : edge === 2 ? W + H + (W - pos) : 2 * W + H + (H - pos);
  const env = Math.pow(Math.sin(Math.PI * clamp(pos / len, 0, 1)), 0.8);
  return WAVE.Amp * env * (0.65 * Math.sin(2 * Math.PI * (s / WAVE.L1 - t / WAVE.T1)) + 0.35 * Math.sin(2 * Math.PI * (s / WAVE.L2 + t / WAVE.T2) + 1.7));
}
const borderCache = new Map();
function borderArt(ink) { // the 8 tiles composed once per ink: the tint painted in the ink, the Shine on top
  const key = ink.map((v) => Math.round(v)).join(",");
  let cv = borderCache.get(key);
  if (cv) return cv;
  cv = document.createElement("canvas"); cv.width = W; cv.height = H;
  const g = cv.getContext("2d");
  for (const [r, c] of TILES) {
    g.drawImage(tinted(`border/tint_r${r}c${c}.png`, ink), c * 640, r * 360, 641, 361);
    g.drawImage(IMG[`border/shine_r${r}c${c}.png`], c * 640, r * 360, 641, 361);
  }
  borderCache.set(key, cv);
  return cv;
}
// the strips: top and bottom stretch vertically from their edge, the sides horizontally; each by wave / slime depth
function drawWaveStrips(ctx, art, amp, t) {
  const S = WAVE.Slice;
  WAVE_DEPTH.top.forEach((e, i) => {
    const x = i * S, h = WAVE.Top * (1 + (amp * waveAt(0, x + S / 2, t)) / e);
    ctx.drawImage(art, x, 0, S, WAVE.Top, x, 0, S + 0.6, h);
  });
  WAVE_DEPTH.bottom.forEach((e, i) => {
    const x = i * S, h = WAVE.Bottom * (1 + (amp * waveAt(2, x + S / 2, t)) / e);
    ctx.drawImage(art, x, H - WAVE.Bottom, S, WAVE.Bottom, x, H - h, S + 0.6, h);
  });
  WAVE_DEPTH.left.forEach((e, i) => {
    const y = WAVE.Top + i * S, w = WAVE.Side * (1 + (amp * waveAt(3, y + S / 2, t)) / e);
    ctx.drawImage(art, 0, y, WAVE.Side, S, 0, y, w, S + 0.6);
  });
  WAVE_DEPTH.right.forEach((e, i) => {
    const y = WAVE.Top + i * S, w = WAVE.Side * (1 + (amp * waveAt(1, y + S / 2, t)) / e);
    ctx.drawImage(art, W - WAVE.Side, y, WAVE.Side, S, W - w, y, w, S + 0.6);
  });
}

// ------------------------------------------------------------------------------------------------ the respawn wipe (SplatWipe)
const COVERS = [
  { img: "wipe/splat1.webp", x: 0.1719, y: 0.2778, s: 0.7812, r: 0 },
  { img: "wipe/splat2.webp", x: 0.8438, y: 0.7593, s: 0.7812, r: 35 },
  { img: "wipe/splat3.webp", x: 0.8333, y: 0.2315, s: 0.7292, r: -20 },
  { img: "wipe/splat4.webp", x: 0.1562, y: 0.7963, s: 0.7292, r: 60 },
  { img: "wipe/splat5.webp", x: 0.5, y: 0.5, s: 1.0938, r: -10 },
];
const WIPE_COVER = sc(0.3), WIPE_SEAL = sc(0.28), WIPE_HOLD = 0.12, WIPE_REVEAL = sc(0.45), WIPE_RIM = sc(0.14);
const CLEAR = Math.sqrt(W * W + H * H) / 2 / (0.2158 - 0.006) / W; // screen widths
const WIPE_SPRAY = { Count: 6, Distance: [0.25, 0.8], Size: [24, 52], Start: 0.35, Hold: 0.6, Fade: 0.3 };

// ------------------------------------------------------------------------------------------------ assets
const ART = [
  ...TILES.flatMap(([r, c]) => [`border/tint_r${r}c${c}.png`, `border/shine_r${r}c${c}.png`]),
  ...DRIPS.flatMap((d) => [`drips/${d.n}_tint.png`, `drips/${d.n}_shine.png`]),
  "card/splat_tint.png", "card/splat_shine.png", "card/splat_outline.png", "card/gloss_left.png", "card/gloss_bottom.png",
  "card/gloss_top.png", "card/droplet_tint.png", "card/droplet_shine.png", "card/glyph.png", "card/dead_x.png",
  ...COVERS.map((c) => c.img), "wipe/wipe_hole.webp", "wipe/wipe_rim.webp",
  ...Object.values(WEAPONS).map((w) => w.pic),
  ...[...new Set(JELLY.flatMap((j) => [j.lime, j.grey]))],
  "avatars/Liam.png", "avatars/cosmicfox.png", "avatars/redmoon.png", "avatars/wild_spark.png", "avatars/theRealSanti.png",
  "bg_figma.jpg", "bg_alive.jpg", "bg_death.jpg", "bg_spawn.jpg", "bg_lobby.jpg",
];
const IMG = {};
function loadAll() {
  return Promise.all(ART.map((p) => new Promise((res) => {
    const im = new Image();
    im.onload = () => { IMG[p] = im; res(); };
    im.onerror = () => { console.error("missing art " + p); res(); };
    im.src = asset(p);
  })));
}
const tintCache = new Map();
function tinted(key, c) {
  const k = key + "|" + c.map((v) => Math.round(v)).join(",");
  let cv = tintCache.get(k);
  if (cv) return cv;
  const img = IMG[key];
  cv = document.createElement("canvas");
  cv.width = img.naturalWidth; cv.height = img.naturalHeight;
  const g = cv.getContext("2d");
  g.drawImage(img, 0, 0);
  g.globalCompositeOperation = "multiply"; g.fillStyle = rgb(c); g.fillRect(0, 0, cv.width, cv.height);
  g.globalCompositeOperation = "destination-in"; g.drawImage(img, 0, 0);
  tintCache.set(k, cv);
  return cv;
}
const greyCache = new Map();
function greyed(key) {
  let cv = greyCache.get(key);
  if (cv) return cv;
  const img = IMG[key];
  cv = document.createElement("canvas"); cv.width = img.naturalWidth; cv.height = img.naturalHeight;
  const g = cv.getContext("2d"); g.filter = "grayscale(1) brightness(0.62)"; g.drawImage(img, 0, 0);
  greyCache.set(key, cv);
  return cv;
}

// ------------------------------------------------------------------------------------------------ drawing helpers
const drawC = (ctx, img, x, y, w, h) => img && ctx.drawImage(img, x - w / 2, y - h / 2, w, h);
function rrect(ctx, x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
}
const measure = document.createElement("canvas").getContext("2d");
function textW(s, size) { measure.font = `${size}px ${FONT}`; return measure.measureText(s).width; }
// Figma Fredoka Bold -> FredokaOne: each label's size makes its Figma string as wide as in Figma.
const fitSize = (figmaText, figmaW, base) => (base * figmaW) / Math.max(1, textW(figmaText, base));
let SIZES = null;
function calibrate() {
  SIZES = {
    tag: fitSize("SPLATTED BY", 219, 35),
    name: fitSize("LIAMBORN", 246, 50),
    line: fitSize("Splatted by Ink Blaster", 257, 25),
    spawn: fitSize("SPAWN", 136, 40), // the glyphs (its Figma box is wider than the word)
    key: fitSize("SPAWN", 136, 40) / 2, // "[SPACE]" / "[L]": Fredoka Bold 20
    digit: fitSize("5", 28, 55),
    jelly: fitSize("SPAWN", 196, 50),
  };
}
// One line of text centred on (x, y) (the glyphs' box, not the em box), with an outside stroke and a hard shadow.
function label(ctx, s, x, y, size, o = {}) {
  let sz = size;
  if (o.maxW) sz = Math.min(size, (size * o.maxW) / Math.max(1, textW(s, size)));
  ctx.font = `${sz}px ${FONT}`;
  ctx.textAlign = "center"; ctx.textBaseline = "alphabetic";
  const m = ctx.measureText(s);
  const base = y + (m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 2;
  ctx.lineJoin = "round"; ctx.miterLimit = 2;
  const sw = o.stroke ? o.stroke * (sz / size) : 0;
  if (o.shadow) {
    ctx.save(); ctx.translate(0, o.shadow * (sz / size));
    ctx.fillStyle = ctx.strokeStyle = o.shadowColor || "#0A0712";
    if (sw) { ctx.lineWidth = sw * 2; ctx.strokeText(s, x, base); }
    ctx.fillText(s, x, base); ctx.restore();
  }
  if (sw) { ctx.lineWidth = sw * 2; ctx.strokeStyle = o.strokeColor || "#0A0712"; ctx.strokeText(s, x, base); }
  ctx.fillStyle = o.fill || "#fff"; ctx.fillText(s, x, base);
  return sz;
}
function withPose(ctx, x, y, m, rot, fn) {
  if (m.a <= 0.002 || m.s <= 0.002) return;
  ctx.save();
  ctx.globalAlpha *= clamp(m.a, 0, 1);
  ctx.translate(x, y + (m.y || 0));
  ctx.rotate(rad((rot || 0) + (m.r || 0)));
  ctx.scale(m.s, m.s);
  fn();
  ctx.restore();
}
// InkSplat.Spray droplets: Frames with UICorner 0.5 (a capsule) in one colour.
function drawSpray(ctx, sp, now) {
  for (const d of sp.drops) {
    const p = K.drop(now - sp.at, d, sp.radius, sp.o, TS);
    if (!p) continue;
    ctx.save();
    ctx.globalAlpha *= p.a;
    ctx.translate(sp.x + p.x, sp.y + p.y);
    ctx.rotate(rad(p.rot));
    ctx.fillStyle = rgb(sp.color);
    rrect(ctx, -p.w / 2, -p.h / 2, p.w, p.h, Math.min(p.w, p.h) / 2);
    ctx.fill();
    ctx.restore();
  }
}
function spray(at, x, y, radius, color, o, seed) { return { at, x, y, radius, color, o, drops: K.drops(o.Count || 8, o, seed) }; }

// ------------------------------------------------------------------------------------------------ one death (a scenario)
// The server's clock: TDM / CTF ready 5 s after the splat, the automatic respawn 5 s later (AutoGrace); the wipe starts
// 1.4 s before it (SplatWipe.CoverLead) or at a SPAWN press; RESPAWN NOW hides in the last MinRemaining s.
// A LOBBY press (FINAL): the server answers in the same frame (RequestLeaveMatch); the way out is PICK.leaveStyle.
function makeDeath(o) {
  const d = {
    layout: o.layout || "final",
    t0: o.t0, ready: o.t0 + (o.readyIn ?? 5), auto: o.t0 + (o.autoIn ?? 10), minRemaining: o.minRemaining ?? 0.3,
    killer: o.killer === undefined ? null : o.killer, // { name, avatar, weapon, hp, track: [[t, hp]], downAt }
    ink: o.ink || INK.Magenta, playerInk: o.playerInk || INK.Lime,
    press: o.press ?? null, lobbyPress: o.lobbyPress ?? null, hover: o.hover || [], hoverLobby: o.hoverLobby || [],
    lobbyTries: o.lobbyTries || [], // LOBBY presses during the lock: refused ("In combat"), nothing sent
    cursor: o.cursor || null, clicks: o.clicks || null,
    bg: o.bg || { before: "bg_figma.jpg", death: "bg_figma.jpg", after: "bg_figma.jpg" },
    noWipe: !!o.noWipe, end: o.end ?? Infinity, bgBlur: o.bgBlur || 0,
  };
  d.lobbyFreeAt = d.t0 + (o.lobbyLock ?? PICK.lobbyLock); // the splat's hit is the last hit (no hit: the sea)
  if (d.lobbyPress != null) {
    d.leaveAt = d.lobbyPress + 0.12; // the server's answer: Deployed false -> LobbyFlow, same frame
    d.bg = { ...d.bg, after: "bg_lobby.jpg" };
  }
  const leaving = d.lobbyPress != null && PICK.leaveStyle === "wipe";
  d.wipeAt = leaving ? d.leaveAt : d.press != null ? d.press + 0.05 : d.auto - sc(0.35);
  d.coveredAt = d.wipeAt + WIPE_COVER;
  d.releaseAt = leaving ? d.coveredAt + WIPE_HOLD : Math.max(d.coveredAt + WIPE_HOLD, d.press != null ? d.coveredAt : d.auto);
  if (d.lobbyPress != null && PICK.leaveStyle === "fade") { d.noWipe = true; d.end = d.leaveAt + 0.3; }
  const L = d.layout === "final" ? FINAL : TODAY;
  // the sprays: glass at 0.1 plan s, the card splat's at 0.2, RESPAWN NOW's green ones when it turns ready
  const glassO = { Count: 16, Start: 1, Distance: [-0.06, -0.17], Size: [12, 30], Squash: (H * 0.37) / (W * 0.415), Hold: 99, Drag: 16 };
  const splatScale = K.land(sc(0.2) - sc(0.18), PRESETS.Splat, TS, 1).s;
  const readyO = { Count: 4, Arc: Math.PI, Direction: -Math.PI / 2, Distance: [0.1, 0.4], Size: [10, 18], Hold: 0.3 };
  const readyAt = d.layout === "final" ? L.spawn : L.jelly;
  const readyR = (d.layout === "final" ? 275 : 300) * 0.4;
  d.sprays = [
    spray(d.t0 + sc(0.1), W / 2, H / 2, W * 0.415, d.ink, glassO, 11 + Math.round(d.t0 * 7)),
    spray(d.t0 + sc(0.2), L.splat.x, L.splat.y, 469 * L.scale * splatScale * 0.42, d.ink, { Count: 8, Distance: [0.12, 0.5], Size: [12, 26], Hold: 0.45 }, 23 + Math.round(d.t0 * 5)),
  ];
  if (d.ready < d.wipeAt && (d.lobbyPress == null || d.ready < d.lobbyPress)) d.sprays.push(spray(d.ready, readyAt.x, readyAt.y, readyR, READY_GREEN, readyO, 37));
  if (d.press != null && d.layout !== "final") { // TODAY's jelly: the lobby's lime press splash
    d.sprays.push(spray(d.press, L.jelly.x, L.jelly.y, 300 * 0.45, [128, 218, 19], { Count: 10, Distance: [0.2, 0.6], Size: [14, 26], Squash: 0.55, Hold: 0.3 }, 53));
  }
  d.wipeSprays = [
    spray(d.wipeAt + sc(0.02), W * COVERS[0].x, H * COVERS[0].y, (W * COVERS[0].s) / 2 * K.land(sc(0.02), PRESETS.Wipe, TS, 1).s, d.playerInk, WIPE_SPRAY, 41),
    spray(d.wipeAt + sc(0.11), W * COVERS[2].x, H * COVERS[2].y, (W * COVERS[2].s) / 2 * K.land(sc(0.11) - sc(0.09), PRESETS.Wipe, TS, 1).s, d.playerInk, WIPE_SPRAY, 43),
  ];
  return d;
}

// The killer's health at time T (TODAY's HP bar): it follows their record live; a drop drains in 0.35 s behind a white
// "ghost" that fades in 0.5 s; once they're splatted it empties in 0.3 s.
function health(k, T) {
  let hp = k.hp, from = k.hp, at = -99;
  for (const [t, v] of k.track || []) if (T >= t) { from = hp; hp = v; at = t; }
  if (k.downAt != null && T >= k.downAt) { from = hp; hp = 0; at = k.downAt; }
  const u = clamp((T - at) / 0.35, 0, 1), e = 1 - Math.pow(1 - u, 3);
  const shown = lerp(from, hp, e);
  const ghost = from > hp ? { to: from, a: 1 - clamp((T - at) / 0.5, 0, 1) } : null;
  return { hp: shown, target: hp, ghost };
}

// ------------------------------------------------------------------------------------------------ frame
function drawBorder(ctx, d, u, T) {
  const ink = d.ink;
  const s = splatFrame(u);
  const waving = d.layout === "final"; // FINAL: the border's constant wave
  const kIn = clamp((u - WAVE.From) / WAVE.In, 0, 1);
  const amp = waving ? kIn * kIn * (3 - 2 * kIn) : 0;
  ctx.save();
  ctx.translate(W / 2, H / 2); ctx.scale(s, s); ctx.translate(-W / 2, -H / 2);
  // the drips hang behind the tiles (ZIndex -1) and drip for real; their let-go drops fall behind the bottom band.
  // FINAL: each drip rides the top edge's wave at its column, so it stays attached while it drips.
  for (const dr of DRIPS) {
    const [g, tip, fallAge, reach] = dripCycle(u, dr.start, dr.key);
    const ride = amp ? amp * waveAt(0, dr.x + dr.w / 2, T) : 0;
    const stretch = Math.max(g, 1);
    const top = dr.y - Math.max(0, 1 - g) * dr.h + ride;
    const hh = dr.h * stretch, topH = (dr.h * dr.f) / dr.ph, botH = (dr.h * (dr.ph - dr.to)) / dr.ph, stemH = hh - topH - botH;
    for (const [key, tint] of [[`drips/${dr.n}_tint.png`, true], [`drips/${dr.n}_shine.png`, false]]) {
      const src = tint ? tinted(key, ink) : IMG[key];
      if (!src) continue;
      if (dr.f > 0) ctx.drawImage(src, 0, 0, dr.pw, dr.f, dr.x, top, dr.w, topH + 0.5);
      ctx.drawImage(src, 0, dr.f, dr.pw, dr.to - dr.f, dr.x, top + topH, dr.w, stemH + 0.5);
      if (tip > 0.01) ctx.drawImage(src, 0, dr.to, dr.pw, dr.ph - dr.to, dr.x + (dr.w * (1 - tip)) / 2, top + hh - botH, dr.w * tip, botH * tip);
    }
    if (fallAge != null) {
      const [fallen, speed] = dropFall(fallAge);
      // a let-go drop keeps the height it fell from (the wave at its release), then falls straight
      const uRel = u - fallAge, kRel = clamp((uRel - WAVE.From) / WAVE.In, 0, 1);
      const rideRel = waving ? kRel * kRel * (3 - 2 * kRel) * waveAt(0, dr.x + dr.w / 2, T - fallAge) : 0;
      const y = dr.y + dr.h * reach - botH + fallen * H + rideRel;
      if (y <= 1.05 * H) {
        const k = Math.min(1, speed / 1.2);
        const w = dr.w * 0.9 * (1 - 0.12 * k), hgt = w / ((29 / 30) / (1 + 0.5 * k));
        const cx = dr.x + dr.w / 2;
        ctx.drawImage(tinted("card/droplet_tint.png", ink), cx - w / 2, y, w, hgt);
        ctx.drawImage(IMG["card/droplet_shine.png"], cx - w / 2, y, w, hgt);
      }
    }
  }
  if (waving) drawWaveStrips(ctx, borderArt(ink), amp, T);
  else {
    for (const [r, c] of TILES) {
      ctx.drawImage(tinted(`border/tint_r${r}c${c}.png`, ink), c * 640, r * 360, 641, 361);
      ctx.drawImage(IMG[`border/shine_r${r}c${c}.png`], c * 640, r * 360, 641, 361);
    }
  }
  ctx.restore();
}

function drawSplatGroup(ctx, L, ink, m, wig = STILL) {
  const k = L.scale;
  withPose(ctx, L.splat.x, L.splat.y, m, wig.r, () => {
    ctx.scale(wig.sx, wig.sy); // the wiggle squashes the whole group (splat, outline, glosses) about the splat's centre
    drawC(ctx, tinted("card/splat_tint.png", ink), 0, 0, 477 * k, 275 * k);
    drawC(ctx, IMG["card/splat_shine.png"], 0, 0, 477 * k, 275 * k);
    drawC(ctx, IMG["card/splat_outline.png"], 0, 0, 471 * k, 270 * k);
    for (const g of L.glosses) {
      ctx.save(); ctx.translate(g.x - L.splat.x, g.y - L.splat.y); ctx.rotate(rad(g.r)); drawC(ctx, IMG[g.img], 0, 0, g.w, g.h); ctx.restore();
    }
  });
}
function drawDroplet(ctx, L, ink, m, wig = STILL) {
  const k = L.droplet.s;
  withPose(ctx, L.droplet.x + wig.dx, L.droplet.y + wig.dy, m, 0, () => {
    drawC(ctx, tinted("card/droplet_tint.png", ink), 0, 0, 29 * k, 30 * k);
    drawC(ctx, IMG["card/droplet_shine.png"], 0, 0, 29 * k, 30 * k);
  });
}
function drawTag(ctx, L, m) {
  const { w, h, rr, tx } = L.tag;
  withPose(ctx, L.tag.x, L.tag.y, m, L.tag.r, () => {
    rrect(ctx, -w / 2 - 2.6, -h / 2 - 2.6, w + 5.2, h + 5.2, rr + 2.6); ctx.fillStyle = "#0A0712"; ctx.fill();
    const g = ctx.createLinearGradient(0, -h / 2, 0, h / 2); g.addColorStop(0, "#0B0816"); g.addColorStop(1, "#191430");
    rrect(ctx, -w / 2, -h / 2, w, h, rr); ctx.fillStyle = g; ctx.fill();
    rrect(ctx, -w / 2 + 1.3, -h / 2 + 1.3, w - 2.6, h - 2.6, rr - 2); ctx.strokeStyle = "rgba(255,255,255,0.10)"; ctx.lineWidth = 1.3; ctx.stroke();
    label(ctx, "SPLATTED BY", tx, 0, SIZES.tag, { stroke: 4, strokeColor: "#000" });
  });
}
function drawWell(ctx, cx, cy, m, photo, down, downAt, T) {
  withPose(ctx, cx, cy, m, 0, () => {
    ctx.beginPath(); ctx.arc(0, 0, 78, 0, Math.PI * 2); ctx.fillStyle = "#0A0712"; ctx.fill();
    const g = ctx.createLinearGradient(0, -75, 0, 75); g.addColorStop(0, "#0B0816"); g.addColorStop(1, "#191430");
    ctx.beginPath(); ctx.arc(0, 0, 75, 0, Math.PI * 2); ctx.fillStyle = g; ctx.fill();
    ctx.save(); ctx.beginPath(); ctx.arc(0, 0, 74, 0, Math.PI * 2); ctx.clip();
    if (photo && IMG[photo]) {
      const grey = down ? clamp((T - downAt) / 0.25, 0, 1) : 0;
      ctx.drawImage(IMG[photo], -75, -75, 150, 150);
      if (grey > 0) { ctx.globalAlpha = grey; ctx.drawImage(greyed(photo), -75, -75, 150, 150); ctx.globalAlpha = 1; }
    } else drawC(ctx, IMG["card/glyph.png"], 0, 50, 102, 102);
    ctx.restore();
  });
}
function drawHealthBar(ctx, L, m, hs, T, grow = 1) {
  const { x, y, w, h } = L.hp;
  withPose(ctx, x, y, m, 0, () => {
    rrect(ctx, -w / 2 - 1.5, -h / 2 - 1.5, w + 3, h + 3, 7.5); ctx.fillStyle = "#000"; ctx.fill();
    const frac = clamp(hs.hp / 100, 0, 1) * grow, target = clamp(hs.target / 100, 0, 1);
    if (hs.ghost && hs.ghost.a > 0) {
      const gw = (w * clamp(hs.ghost.to / 100, 0, 1));
      rrect(ctx, -w / 2, -h / 2, gw, h, 6); ctx.fillStyle = `rgba(255,255,255,${0.85 * hs.ghost.a})`; ctx.fill();
    }
    if (frac > 0.005) {
      const low = target <= 0.25 && target > 0;
      const g = ctx.createLinearGradient(0, -h / 2, 0, h / 2);
      if (low) { g.addColorStop(0, "#FF8B7A"); g.addColorStop(1, "#FF2B2B"); } else { g.addColorStop(0, "#DAFA19"); g.addColorStop(1, "#6AF105"); }
      rrect(ctx, -w / 2, -h / 2, Math.max(h, w * frac), h, 6); ctx.fillStyle = g; ctx.fill();
      ctx.strokeStyle = "rgba(255,255,255,0.4)"; ctx.lineWidth = 1.5;
      rrect(ctx, -w / 2 + 0.75, -h / 2 + 0.75, Math.max(h, w * frac) - 1.5, h - 1.5, 5.3); ctx.stroke();
      if (low) {
        const p = 0.5 - 0.5 * Math.cos(T * Math.PI * 2 * 1.6);
        rrect(ctx, -w / 2, -h / 2, Math.max(h, w * frac), h, 6); ctx.fillStyle = `rgba(255,255,255,${0.42 * p})`; ctx.fill();
      }
    }
  });
}
function drawGun(ctx, L, d, u) {
  const k = d.killer;
  if (!k || !k.weapon) return;
  const wpn = WEAPONS[k.weapon];
  const img = IMG[wpn.pic];
  if (!img) return;
  const m = cardMotion("Gun", u);
  const box = L.gun.w / 287; // the Render box: 287 x 290 today, 254 x 256 in DeathScreenFinal
  // it slides in from the right while it lands, then kicks once when it hits (recoil) and settles
  const v = u - sc(ENTER.Gun);
  const slide = 150 * box * (1 - K.outCubic(clamp(v / sc(0.12), 0, 1)));
  const kickT = v - sc(GUN.Hit);
  let kick = 0, kickRot = 0;
  if (kickT >= 0 && kickT < 0.34) { const e = Math.pow(1 - kickT / 0.34, 2); kick = 18 * box * e; kickRot = -7 * e; }
  const fit = Math.min(((wpn.icon ? 220 : 280) * box) / img.naturalWidth, ((wpn.tall ? 240 : 270) * box) / img.naturalHeight);
  const w = img.naturalWidth * fit, h = img.naturalHeight * fit;
  const tilt = wpn.icon || wpn.figma ? 0 : wpn.tall ? 8 : -10;
  withPose(ctx, L.gun.x + slide - kick, L.gun.y, m, tilt + kickRot, () => {
    ctx.save(); ctx.shadowColor = "rgba(10,7,18,0.55)"; ctx.shadowOffsetY = 6; ctx.shadowBlur = 10;
    ctx.drawImage(img, -w / 2, -h / 2, w, h); ctx.restore();
    const gt = v - sc(GUN.Hit + GUN.Settle) - 0.05; // one glint once it has landed
    if (gt >= 0 && gt < 0.55) ctx.drawImage(glint(img, w, h, gt / 0.55), -w / 2, -h / 2, w, h);
  });
}
const glintCanvas = document.createElement("canvas");
function glint(img, w, h, p) {
  glintCanvas.width = Math.ceil(w); glintCanvas.height = Math.ceil(h);
  const g = glintCanvas.getContext("2d");
  g.clearRect(0, 0, w, h);
  g.drawImage(img, 0, 0, w, h);
  g.globalCompositeOperation = "source-in";
  const x = lerp(-0.5 * w, 1.5 * w, p);
  const gr = g.createLinearGradient(x - 70, 0, x + 70, h * 0.35);
  gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,0.75)"); gr.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = gr; g.fillRect(0, 0, w, h);
  g.globalCompositeOperation = "source-over";
  return glintCanvas;
}

// ------------------------------------------------------------------------------------------------ SPAWN and LOBBY
// RESPAWN NOW's states (V1 / V2): Waiting (before the ready time), Ready, Pending (pressed, or the timer's cover has
// started and CanRespawn is false, or the server would refuse in the last MinRemaining s).
function spawnState(d, T) {
  if (d.press != null && T >= d.press) return "Pending";
  if (d.lobbyPress != null && T >= d.lobbyPress) return "Gone"; // LOBBY pressed: SPAWN stands down
  if (T < d.ready) return "Waiting";
  if (d.press == null && (T >= d.wipeAt || d.auto - T <= d.minRemaining)) return "Pending";
  return "Ready";
}
function digitInfo(d, T) {
  // counts to the ready time (white), then to the automatic spawn (lime)
  const toReady = d.ready - T;
  if (toReady > 0) return { text: String(Math.ceil(toReady)), lime: false, bump: d.ready - Math.ceil(toReady) };
  const toAuto = d.auto - T;
  return { text: String(Math.max(1, Math.ceil(toAuto))), lime: true, bump: d.auto - Math.ceil(toAuto) };
}
function hoverAmount(list, T) {
  let h = 0;
  for (const [a, b] of list) {
    if (T < a) continue;
    const up = clamp((T - a) / 0.1, 0, 1);
    const down = T > b ? clamp((T - b) / 0.12, 0, 1) : 0;
    h = Math.max(h, up * (1 - down));
  }
  return h;
}
function drawDigit(ctx, L, d, T, m, punch, y) {
  const st = spawnState(d, T);
  if (st === "Gone" && T >= d.lobbyPress + 0.3) return;
  if (st === "Pending" && d.press != null && T >= d.press + 0.3) return;
  const di = digitInfo(d, T);
  const stampAt = Math.max(di.bump > d.t0 + 0.01 ? di.bump : -99, d.t0 + sc(ENTER.Spawn));
  const v = T - stampAt;
  const ds = v < K.landEnd(PRESETS.Stamp, TS) ? Math.max(0.001, K.land(v, PRESETS.Stamp, TS, 1, 1.45).s) : 1;
  const goneAt = st === "Gone" ? d.lobbyPress : st === "Pending" && d.press != null ? d.press : null;
  const dm = { s: m.s * ds * punch, r: m.r, a: m.a * (goneAt != null ? 1 - clamp((T - goneAt) / 0.3, 0, 1) : 1), y };
  withPose(ctx, L.digit.x, L.digit.y, dm, 0, () => {
    label(ctx, di.text, 0, 0, SIZES.digit, { stroke: 5, strokeColor: "#000", fill: di.lime ? LIME_DIGIT : "#fff" });
  });
}
// A flat Figma button: dark 5 px drop under it, the gradient face, the big word and the [KEY] line.
function flatButton(ctx, w, h, r, stops, word, key, o = {}) {
  ctx.save(); ctx.shadowColor = "rgba(10,7,18,0.45)"; ctx.shadowOffsetY = 5; ctx.shadowBlur = 0;
  rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.fillStyle = "#0A0712"; ctx.fill(); ctx.restore();
  const g = ctx.createLinearGradient(0, -h / 2, 0, h / 2);
  g.addColorStop(0, rgb(stops[0])); g.addColorStop(0.5, rgb(stops[1])); g.addColorStop(1, rgb(stops[2]));
  rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.fillStyle = g; ctx.fill();
  if (o.fill != null && o.fill > 0) { // D3 ★: a lime fill (the face's corners) grows from the left as the countdown runs
    const fw = Math.max(h * 0.62, w * clamp(o.fill, 0, 1));
    const lg = ctx.createLinearGradient(0, -h / 2, 0, h / 2);
    lg.addColorStop(0, "rgb(225,255,152)"); lg.addColorStop(0.5, "rgb(175,255,0)"); lg.addColorStop(1, "rgb(114,204,0)");
    ctx.save(); ctx.globalAlpha *= clamp(o.fill / 0.04, 0, 1);
    rrect(ctx, -w / 2, -h / 2, fw, h, r); ctx.fillStyle = lg; ctx.fill();
    rrect(ctx, -w / 2 + 0.75, -h / 2 + 0.75, fw - 1.5, h - 1.5, r - 0.75); ctx.strokeStyle = "rgba(255,255,255,0.35)"; ctx.lineWidth = 1.5; ctx.stroke();
    ctx.restore();
  }
  if (o.shine != null) { // the lobby SPAWN's sweep: a 0.8 s white band, every 2 s
    ctx.save(); rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.clip();
    const x = lerp(-w * 0.8, w * 0.8, o.shine);
    const gr = ctx.createLinearGradient(x - 60, -h / 2, x + 60, h / 2);
    gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,0.55)"); gr.addColorStop(1, "rgba(255,255,255,0)");
    ctx.fillStyle = gr; ctx.fillRect(-w / 2, -h / 2, w, h); ctx.restore();
  }
  if (o.flash) { rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.fillStyle = `rgba(255,255,255,${o.flash})`; ctx.fill(); }
  ctx.save(); ctx.globalAlpha *= o.wordAlpha ?? 1;
  label(ctx, word, o.wordDx || 0, FINAL.wordDy, SIZES.spawn, { stroke: 3.6, shadow: 2, maxW: 236, fill: o.wordFill || "#fff" });
  ctx.restore();
  if (key) {
    ctx.save(); ctx.globalAlpha *= o.keyAlpha ?? 1;
    label(ctx, key, 0, FINAL.keyDy, SIZES.key, { fill: o.keyFill || "#fff", stroke: o.keyStroke || 0, strokeColor: "rgba(10,7,18,0.85)" });
    ctx.restore();
  }
}
const LIME = [[225, 255, 152], [175, 255, 0], [114, 204, 0]];
const GREY = [[232, 232, 236], [190, 190, 196], [140, 140, 148]];
const DARK_LIME = LIME.map((c) => c.map((v) => v * 0.42));
const LOBBY_FACE = [[255, 255, 255], [150, 150, 150], [85, 85, 85]];

function drawSpawnFinal(ctx, L, d, u, T) {
  const m = cardMotion("Spawn", u);
  const st = spawnState(d, T);
  const ready = st === "Ready" || st === "Pending";
  const readyK = clamp((T - d.ready) / 0.15, 0, 1);
  const punch = K.punch(T - d.ready, 1.12, TS);
  const hov = st === "Ready" ? hoverAmount(d.hover, T) : 0;
  const press = d.press != null ? K.press(T - d.press, 1) : 1;
  const gone = st === "Gone" ? K.dry(T - d.lobbyPress, 1) : null; // LOBBY pressed: SPAWN dries away
  const s = { ...m, s: m.s * punch * press * (1 + 0.05 * hov) * (gone ? gone.s : 1), y: -3 * hov, a: m.a * (gone ? gone.a : 1) };
  const { w, h, r } = L.spawn;
  let stops, fill = null;
  if (PICK.waitStyle === "fill") {
    stops = ready ? LIME.map((c, i) => mix(DARK_LIME[i], c, readyK)) : DARK_LIME;
    if (!ready) fill = clamp((T - d.t0) / (d.ready - d.t0), 0, 1);
  } else stops = LIME.map((c, i) => mix(GREY[i], c, ready ? readyK : 0));
  let flash = 0;
  if (d.press != null && T >= d.press) flash = 0.6 * (1 - clamp((T - d.press) / 0.3, 0, 1));
  let shine = null;
  if (st === "Ready") { const since = T - d.ready - 0.45; if (since >= 0) { const p = (since % 2) / 0.8; if (p < 1) shine = p; } }
  const word = st === "Pending" ? "SPAWNING..." : "SPAWN";
  withPose(ctx, L.spawn.x, L.spawn.y, s, 0, () => flatButton(ctx, w, h, r, stops, word, st === "Pending" ? null : "[SPACE]", {
    fill, shine, flash, wordAlpha: ready ? 1 : 0.75, keyAlpha: ready ? 1 : 0.6,
    wordFill: hov > 0 ? `rgb(${mix([255, 255, 255], [255, 226, 64], hov).map(Math.round).join(",")})` : "#fff",
  }));
  drawDigit(ctx, L, d, T, m, punch, s.y);
}
// LOBBY (FINAL): grey as drawn; hover lifts it and lights its word; a press squishes it and reads "LEAVING..."; the
// server's answer (RequestLeaveMatch) takes the player to the lobby.
function drawLobbyFinal(ctx, L, d, u, T) {
  const m = cardMotion("Lobby", u);
  const usable = T >= d.lobbyFreeAt;
  const freeK = clamp((T - d.lobbyFreeAt) / 0.15, 0, 1);
  const hov = usable ? hoverAmount(d.hoverLobby, T) : 0;
  const pressed = d.lobbyPress != null && T >= d.lobbyPress;
  const press = pressed ? K.press(T - d.lobbyPress, 1) : 1;
  const pop = d.lobbyFreeAt > d.t0 + 0.05 ? K.punch(T - d.lobbyFreeAt, 1.08, 1) : 1; // the lock ends: a small pop
  const gone = d.press != null && T >= d.press ? K.dry(T - d.press, 1) : null; // SPAWN pressed: LOBBY dries away
  // a press during the lock: a shake, the error cue, "IN COMBAT" in red for 2 s (the HUD's Lobby row says the same)
  let refusedAt = null;
  for (const t of d.lobbyTries) if (T >= t && T < t + 2) refusedAt = t;
  const shake = refusedAt != null && T - refusedAt < 0.3 ? 6 * Math.sin(2 * Math.PI * 12 * (T - refusedAt)) * (1 - (T - refusedAt) / 0.3) : 0;
  const tryPress = refusedAt != null ? K.press(T - refusedAt, 1) : 1;
  const s = { ...m, s: m.s * press * tryPress * pop * (1 + 0.05 * hov) * (gone ? gone.s : 1), y: -3 * hov, a: m.a * (gone ? gone.a : 1) };
  const { w, h, r } = L.lobby;
  const locked = LOBBY_FACE.map((c) => c.map((v) => v * 0.62));
  const stops = LOBBY_FACE.map((c, i) => mix(mix(locked[i], c, freeK), [255, 255, 255], 0.18 * hov));
  const flash = pressed ? 0.6 * (1 - clamp((T - d.lobbyPress) / 0.3, 0, 1)) : 0;
  const key = pressed ? null : refusedAt != null ? "IN COMBAT" : `[${PICK.lobbyKey}]`;
  withPose(ctx, L.lobby.x + shake, L.lobby.y, s, 0, () => flatButton(ctx, w, h, r, stops, pressed ? "LEAVING..." : "LOBBY", key, {
    flash, wordAlpha: usable ? 1 : 0.6, keyAlpha: refusedAt != null ? 1 : usable ? 1 : 0.45, wordDx: 3.9,
    keyFill: refusedAt != null ? "#FF5A5A" : "#fff", keyStroke: refusedAt != null ? 2.5 : 0,
    wordFill: hov > 0 && !pressed ? `rgb(${mix([255, 255, 255], [255, 226, 64], hov).map(Math.round).join(",")})` : "#fff",
  }));
}

// TODAY's SPAWN: the lobby jelly (SplattedScreenV2 Jelly mode).
const shineCanvas = document.createElement("canvas");
function drawJellyToday(ctx, L, d, u, T) {
  const m = cardMotion("Spawn", u);
  const st = spawnState(d, T);
  const ready = st === "Ready" || st === "Pending";
  const live = st === "Ready";
  const greyA = ready ? 1 - clamp((T - d.ready) / 0.15, 0, 1) : 1;
  const punch = K.punch(T - d.ready, 1.12, TS);
  const hov = live ? hoverAmount(d.hover, T) : 0;
  const press = d.press != null ? K.press(T - d.press, 1) : 1;
  const s = { ...m, s: m.s * punch * press * (1 + 0.06 * hov) };
  const { w, h } = L.jelly;
  const k = w / 350; // the lobby button's design px
  const idle = live ? 1 : 0;
  const br = idle * breathe(T);
  withPose(ctx, L.jelly.x, L.jelly.y, s, 0, () => {
    for (const j of JELLY) {
      let x = (j.x - 0.5) * w, y = (j.y - 0.5) * h, pw = j.w * w, ph = j.h * h;
      if (j.body) { pw *= 1 + br; ph *= 1 - br; x *= 1 + br; y *= 1 - br; }
      if (j.swirl) { x += 2.2 * idle * Math.sin((2 * Math.PI * T) / 5.3) * k; y += 1.2 * idle * Math.cos((2 * Math.PI * T) / 4.1) * k; }
      if (j.bubble) { const [bx, by] = bob(j.bubble, T); x += bx * idle * k; y += by * idle * k; }
      drawC(ctx, IMG[j.lime], x, y, pw, ph);
      if (greyA > 0.001) { ctx.save(); ctx.globalAlpha *= greyA; drawC(ctx, IMG[j.grey], x, y, pw, ph); ctx.restore(); }
      if (j.k === "Body" && live) { // the lobby shine: a band over the body's shape, 0.8 s every 2 s
        const since = T - d.ready - 0.45;
        const p = since >= 0 ? (since % 2) / 0.8 : 2;
        if (p < 1) {
          shineCanvas.width = Math.ceil(pw); shineCanvas.height = Math.ceil(ph);
          const g = shineCanvas.getContext("2d"); g.clearRect(0, 0, pw, ph); g.drawImage(IMG[j.lime], 0, 0, pw, ph);
          g.globalCompositeOperation = "source-in";
          const bx = lerp(-0.3 * pw, 1.3 * pw, p);
          const gr = g.createLinearGradient(bx - 50, 0, bx + 50, ph * 0.36);
          gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,0.6)"); gr.addColorStop(1, "rgba(255,255,255,0)");
          g.fillStyle = gr; g.fillRect(0, 0, pw, ph); g.globalCompositeOperation = "source-over";
          ctx.drawImage(shineCanvas, x - pw / 2, y - ph / 2, pw, ph);
        }
      }
    }
    const word = st === "Pending" ? "SPAWNING..." : "SPAWN";
    ctx.save(); ctx.globalAlpha *= ready ? 1 : 0.75;
    const fill = hov > 0 ? `rgb(${mix([255, 255, 255], [255, 226, 64], hov).map(Math.round).join(",")})` : "#fff";
    label(ctx, word, (0.4786 - 0.5) * w, (0.4691 - 0.5) * h, SIZES.jelly, { stroke: 4, shadow: 3, maxW: 210, fill });
    ctx.restore();
  });
  // the key cap: the lobby's look, widened for SPACE, on the left end once it can be pressed
  if (live) {
    const kp = K.land(T - d.ready, PRESETS.Dot, 1);
    const kw = L.key.w, kh = L.key.h;
    withPose(ctx, L.key.x, L.key.y, { s: kp.s * m.s * punch, r: 0, a: kp.a * m.a }, L.key.r, () => {
      ctx.save(); ctx.shadowColor = "rgba(10,7,18,0.9)"; ctx.shadowOffsetY = 3;
      rrect(ctx, -kw / 2 - 3, -kh / 2 - 3, kw + 6, kh + 6, kh * 0.36); ctx.fillStyle = "#0A0712"; ctx.fill(); ctx.restore();
      const g = ctx.createLinearGradient(0, -kh / 2, 0, kh / 2); g.addColorStop(0, "#FFFFFF"); g.addColorStop(1, "#DEDAF0");
      rrect(ctx, -kw / 2, -kh / 2, kw, kh, kh * 0.33); ctx.fillStyle = g; ctx.fill();
      label(ctx, "SPACE", 0, 0, 22, { fill: "#1C1733", maxW: kw * 0.72 });
    });
  }
  drawDigit(ctx, L, d, T, m, punch, 0);
}

// ------------------------------------------------------------------------------------------------ the cards
function drawCardFinal(ctx, d, u, T) {
  const L = FINAL, ink = d.ink, k = d.killer;
  const wig = splatWiggle(d, u, T);
  drawSplatGroup(ctx, L, ink, cardMotion("Splat", u), wig);
  drawDroplet(ctx, L, ink, cardMotion("Droplet", u), wig);
  drawTag(ctx, L, cardMotion("Tag", u));
  drawGun(ctx, L, d, u);
  const nm = cardMotion("Name", u);
  withPose(ctx, L.name.x, L.name.y, nm, L.name.r, () => label(ctx, k ? k.name : d.noKillerName || "The sea", 0, 0, SIZES.name, { stroke: 5, shadow: 4, maxW: L.name.maxW }));
  if (k && k.weapon) {
    const lm = cardMotion("Line", u);
    withPose(ctx, L.line.x, L.line.y, lm, L.line.r, () => label(ctx, "Splatted by " + WEAPONS[k.weapon].name, 0, 0, SIZES.line, { fill: "#DADADA", stroke: 2, strokeColor: "rgba(10,7,18,0.55)", maxW: L.line.maxW }));
  }
  drawSpawnFinal(ctx, L, d, u, T);
  drawLobbyFinal(ctx, L, d, u, T);
}
// Today's live InkShot card (bottom right, the avatar with the killer's HP bar, the jelly SPAWN), for the side-by-side.
function drawCardToday(ctx, d, u, T) {
  const L = TODAY, ink = d.ink, k = d.killer;
  drawSplatGroup(ctx, L, ink, cardMotion("Splat", u));
  drawDroplet(ctx, L, ink, cardMotion("Droplet", u));
  drawTag(ctx, L, cardMotion("Tag", u));
  const down = k && k.downAt != null && T >= k.downAt;
  drawWell(ctx, L.well.x, L.well.y, cardMotion("Avatar", u), k && k.avatar, down, k && k.downAt, T);
  if (down) {
    const xm = K.land(T - k.downAt - 0.1, PRESETS.Stamp, 2);
    withPose(ctx, L.well.x, L.well.y, { s: xm.s, r: xm.r, a: xm.a }, 0, () => drawC(ctx, tinted("card/dead_x.png", [255, 70, 70]), 0, 0, 96, 96));
  }
  drawGun(ctx, L, d, u);
  const nm = cardMotion("Name", u);
  withPose(ctx, L.name.x, L.name.y, nm, L.name.r, () => label(ctx, k ? k.name : "The sea", 0, 0, SIZES.name, { stroke: 5, shadow: 4, maxW: L.name.maxW }));
  if (k && k.weapon) {
    const lm = cardMotion("Line", u);
    withPose(ctx, L.line.x, L.line.y, lm, L.line.r, () => label(ctx, "Splatted by " + WEAPONS[k.weapon].name, 0, 0, SIZES.line, { fill: "#DADADA", stroke: 2, strokeColor: "rgba(10,7,18,0.55)", maxW: L.line.maxW }));
  }
  if (k) drawHealthBar(ctx, L, cardMotion("Health", u), health(k, T), T, K.outCubic(clamp((u - sc(ENTER.Health) - 0.35) / 0.5, 0, 1)));
  drawJellyToday(ctx, L, d, u, T);
}

// The whole frame of one death at scene time T (into ctx, 1920 x 1080).
function drawDeath(ctx, d, T) {
  const u = T - d.t0;
  const covered = !d.noWipe && T >= d.coveredAt;
  const left = d.lobbyPress != null && PICK.leaveStyle === "fade" && T >= d.leaveAt;
  const bg = u < 0 ? d.bg.before : covered || left ? d.bg.after : d.bg.death;
  if (IMG[bg]) {
    if (d.bgBlur && u >= 0.55 && !covered) { ctx.save(); ctx.filter = `blur(${d.bgBlur}px)`; ctx.drawImage(IMG[bg], -20, -20, W + 40, H + 40); ctx.restore(); }
    else ctx.drawImage(IMG[bg], 0, 0, W, H);
  }
  if (u >= 0 && !covered && T < d.end) {
    let fadeA = 1;
    if (left) fadeA = 1 - clamp((T - d.leaveAt) / 0.14, 0, 1); // today's quick fade (ScreenPolicy, 0.14 s)
    ctx.save(); ctx.globalAlpha = fadeA;
    drawBorder(ctx, d, u, T);
    for (const sp of d.sprays) if (T >= sp.at) drawSpray(ctx, sp, T);
    if (d.layout === "final") drawCardFinal(ctx, d, u, T); else drawCardToday(ctx, d, u, T);
    const [hs, ha] = splatHit(u);
    if (ha > 0.002) {
      const side = (Math.sqrt(W * W + H * H) / 2 / 0.217) * 1.04 * hs;
      ctx.save(); ctx.globalAlpha *= ha; drawC(ctx, tinted("wipe/splat1.webp", d.ink), W / 2, H / 2, side, side); ctx.restore();
    }
    ctx.restore();
  }
  if (!d.noWipe && T >= d.wipeAt) drawWipe(ctx, d, T);
}

function drawWipe(ctx, d, T) {
  const t = T - d.wipeAt;
  const ink = d.playerInk;
  const releaseT = d.releaseAt - d.wipeAt;
  if (t < releaseT) {
    if (t >= WIPE_SEAL) { ctx.fillStyle = rgb(ink); ctx.fillRect(0, 0, W, H); }
    COVERS.forEach((c, i) => {
      const pose = K.land(t - sc(0.045 * i), PRESETS.Wipe, TS, i % 2 === 0 ? 1 : -1);
      const side = W * c.s;
      withPose(ctx, W * c.x, H * c.y, { s: pose.s, r: pose.r, a: pose.a }, c.r, () => drawC(ctx, tinted(c.img, ink), 0, 0, side, side));
    });
    for (const sp of d.wipeSprays) if (T >= sp.at) drawSpray(ctx, sp, T);
    return;
  }
  const u = (t - releaseT) / WIPE_REVEAL;
  const dia = 0.06 + (CLEAR * 1.15 - 0.06) * (1 - Math.pow(1 - clamp(u, 0, 1), 3));
  if (dia >= CLEAR) return;
  const pic = dia * W;
  ctx.drawImage(tinted("wipe/wipe_hole.webp", ink), W / 2 - pic / 2, H / 2 - pic / 2, pic, pic);
  const inset = pic * 0.04, side = Math.max(0, (W - pic) / 2 + inset), band = Math.max(0, (H - pic) / 2 + inset);
  ctx.fillStyle = rgb(ink);
  if (band > 1) { ctx.fillRect(0, 0, W, band); ctx.fillRect(0, H - band, W, band); }
  if (side > 1) { ctx.fillRect(0, 0, side, H); ctx.fillRect(W - side, 0, side, H); }
  const rim = 0.95 * (1 - clamp((t - releaseT) / WIPE_RIM, 0, 1));
  if (rim > 0) { ctx.save(); ctx.globalAlpha = rim; ctx.drawImage(IMG["wipe/wipe_rim.webp"], W / 2 - pic / 2, H / 2 - pic / 2, pic, pic); ctx.restore(); }
}

// ------------------------------------------------------------------------------------------------ preview chrome
function drawCursor(ctx, x, y, down) {
  ctx.save(); ctx.translate(x, y); ctx.scale(down ? 1.35 : 1.5, down ? 1.35 : 1.5);
  ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, 34); ctx.lineTo(8.5, 26); ctx.lineTo(14.5, 39.5); ctx.lineTo(20.5, 37); ctx.lineTo(14.5, 23.5); ctx.lineTo(26, 23.5); ctx.closePath();
  ctx.fillStyle = "#fff"; ctx.fill(); ctx.lineWidth = 2.6; ctx.strokeStyle = "#0A0712"; ctx.lineJoin = "round"; ctx.stroke();
  ctx.restore();
}
function cursorAt(keys, T) {
  if (!keys || !keys.length || T < keys[0].t) return null;
  for (let i = 0; i < keys.length - 1; i++) {
    const a = keys[i], b = keys[i + 1];
    if (T <= b.t) { const e = K.inOutSine(clamp((T - a.t) / Math.max(1e-6, b.t - a.t), 0, 1)); return { x: lerp(a.x, b.x, e), y: lerp(a.y, b.y, e) }; }
  }
  return keys[keys.length - 1];
}
function caption(ctx, text, a = 1, y = 52) {
  if (!text || a <= 0) return;
  ctx.save(); ctx.globalAlpha = a;
  ctx.font = `600 30px ${UI_FONT}`;
  const w = Math.min(1760, ctx.measureText(text).width + 64);
  rrect(ctx, W / 2 - w / 2, y - 30, w, 60, 30); ctx.fillStyle = "rgba(8,6,14,0.78)"; ctx.fill();
  ctx.fillStyle = "#fff"; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText(text, W / 2, y + 1);
  ctx.restore();
}
function captionAt(list, T) {
  for (const [a, b, s] of list) if (T >= a && T < b) return { s, a: Math.min(clamp((T - a) / 0.2, 0, 1), clamp((b - T) / 0.2, 0, 1)) };
  return null;
}

// ------------------------------------------------------------------------------------------------ demos
const KILLER = {
  liam: { name: "LIAMBORN", avatar: "avatars/Liam.png", weapon: "InkPistol", hp: 65 },
  cosmic: { name: "cosmicfox", avatar: "avatars/cosmicfox.png", weapon: "InkShotgun", hp: 65 },
};
const SPAWN_AT = { x: FINAL.spawn.x + 92, y: FINAL.spawn.y - 4 }; // the cursor rests right of the key line
const LOBBY_AT = { x: FINAL.lobby.x + 92, y: FINAL.lobby.y - 4 };

const DEMOS = {};
// 1. A splat in a match, the new card, SPAWN filling, ready, pressed, the wipe, back in.
DEMOS.death = (() => {
  const t0 = 0.6, press = t0 + 6.35;
  const d = makeDeath({
    t0, press, ink: INK.Cobalt, playerInk: INK.Tangerine,
    killer: { ...KILLER.cosmic },
    bg: { before: "bg_alive.jpg", death: "bg_death.jpg", after: "bg_spawn.jpg" },
    hover: [[t0 + 5.85, press + 0.4]],
    cursor: [{ t: t0 + 5.2, x: 760, y: 1140 }, { t: t0 + 5.85, x: SPAWN_AT.x, y: SPAWN_AT.y }, { t: press + 0.6, x: SPAWN_AT.x, y: SPAWN_AT.y }, { t: press + 1.4, x: 900, y: 1140 }],
  });
  return {
    dur: d.releaseAt + 1.6, deaths: [d],
    captions: [
      [t0 - 0.05, t0 + 1.35, "Splatted: the killer's ink hits the screen and the border slams in, then keeps rippling"],
      [t0 + 1.35, t0 + 3.2, "The card lands part by part in the bottom centre; then the splat keeps wiggling like jelly"],
      [t0 + 3.2, t0 + 4.95, "SPAWN fills with lime as the countdown runs; LOBBY waits out your 5 s combat lock"],
      [t0 + 4.95, press - 0.05, "5 s: SPAWN lights up (punch, green droplets, shine) and LOBBY with it. The number counts the auto spawn"],
      [press, d.coveredAt + 0.1, "SPAWN pressed (or Space): the respawn splat wipe covers the screen (as today)"],
      [d.coveredAt + 0.1, d.releaseAt + 1.6, "...and blasts open: back in the match"],
    ],
    frame(ctx, T) { drawDeath(ctx, d, T); },
  };
})();

// 2. LOBBY: back to the lobby from the death screen.
DEMOS.lobby = (() => {
  const t0 = 0.5, early = t0 + 3.0, lobbyPress = t0 + 5.9;
  const d = makeDeath({
    t0, lobbyPress, lobbyTries: [early], ink: INK.Tangerine, playerInk: INK.Lime,
    killer: { name: "redmoon", avatar: "avatars/redmoon.png", weapon: "InkSniper", hp: 80 },
    bg: { before: "bg_alive.jpg", death: "bg_death.jpg", after: "bg_lobby.jpg" },
    hoverLobby: [[t0 + 5.3, lobbyPress + 0.3]],
    cursor: [{ t: t0 + 2.3, x: 1300, y: 1140 }, { t: early - 0.35, x: LOBBY_AT.x, y: LOBBY_AT.y }, { t: lobbyPress + 0.5, x: LOBBY_AT.x, y: LOBBY_AT.y }, { t: lobbyPress + 1.3, x: 1350, y: 1140 }],
    clicks: [early, lobbyPress],
  });
  const out = PICK.leaveStyle === "wipe" ? d.coveredAt : d.leaveAt + 0.3;
  const dur = PICK.leaveStyle === "wipe" ? d.releaseAt + 2.0 : d.leaveAt + 2.4;
  return {
    dur, deaths: [d],
    captions: [
      [t0 - 0.05, t0 + 1.6, "Splatted by a sniper: the same ink hit, border and card"],
      [t0 + 1.6, early, "LOBBY lands next to SPAWN, dimmed: your \"out of combat only\" rule runs 5 s from the hit"],
      [early, t0 + 4.95, "Pressed now: a shake and \"In combat\", as the HUD's Lobby key answers today (nothing is sent)"],
      [t0 + 4.95, lobbyPress, `5 s: LOBBY lights up with SPAWN. Hover lifts it (key: ${PICK.lobbyKey}, the HUD's Lobby key)`],
      [lobbyPress, out + 0.05, "Pressed: \"LEAVING...\", SPAWN dries away, the server takes you out of the round"],
      [out + 0.05, dur, "The splat wipe opens on the lobby, and the lobby plays its own entrance"],
    ],
    frame(ctx, T) { drawDeath(ctx, d, T); },
  };
})();

// 3. Today's live screen and DeathScreenFinal, same death, side by side.
DEMOS.compare = (() => {
  const t0 = 0.4, press = t0 + 6.2;
  const base = { t0, press, ink: INK.Magenta, playerInk: INK.Lime, killer: { ...KILLER.liam }, hover: [[press - 0.5, press + 0.3]] };
  const today = makeDeath({ ...base, layout: "today" });
  const fin = makeDeath({ ...base, layout: "final" });
  const off = [document.createElement("canvas"), document.createElement("canvas")];
  for (const c of off) { c.width = W; c.height = H; }
  const SCL = 0.48, PW = W * SCL, PH = H * SCL, X1 = 30, X2 = W - 30 - PW, Y = 236;
  const notes = [
    [t0 - 0.1, t0 + 1.3, "Kept: the ink hit, the border slam, the droplets on the glass. New: the border keeps rippling"],
    [t0 + 1.3, t0 + 2.8, "Kept: the splat, name, SPLATTED BY and droplet landings. New: the card in the bottom centre, its splat wiggling"],
    [t0 + 2.8, t0 + 4.95, "Gone as drawn: the killer's picture and HP bar. New: LOBBY next to SPAWN (combat lock first)"],
    [t0 + 4.95, press, "Ready: the same punch and green droplets; SPAWN is your flat lime button with [SPACE]"],
    [press, today.releaseAt + 1.4, "Pressed: the same respawn wipe"],
  ];
  return {
    dur: today.releaseAt + 1.4, deaths: [today, fin],
    frame(ctx, T) {
      ctx.fillStyle = "#0E0B17"; ctx.fillRect(0, 0, W, H);
      off.forEach((c, i) => { const g = c.getContext("2d"); g.setTransform(1, 0, 0, 1, 0, 0); drawDeath(g, i ? fin : today, T); });
      ctx.drawImage(off[0], X1, Y, PW, PH); ctx.drawImage(off[1], X2, Y, PW, PH);
      ctx.font = `700 34px ${UI_FONT}`; ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
      ctx.fillStyle = "#9C97B8"; ctx.fillText("TODAY (live)", X1 + 4, Y - 22);
      ctx.fillStyle = "#F7C6F0"; ctx.fillText("NEW (DeathScreenFinal)", X2 + 4, Y - 22);
      const c = captionAt(notes, T);
      if (c) {
        ctx.save(); ctx.globalAlpha = c.a; ctx.font = `600 31px ${UI_FONT}`; ctx.fillStyle = "#fff"; ctx.textAlign = "center";
        ctx.fillText(c.s, W / 2, Y + PH + 88); ctx.restore();
      }
      const curN = cursorAt([{ t: press - 0.9, x: 760, y: 1140 }, { t: press - 0.4, x: SPAWN_AT.x, y: SPAWN_AT.y }, { t: press + 0.5, x: SPAWN_AT.x, y: SPAWN_AT.y }], T);
      const curT = cursorAt([{ t: press - 0.9, x: 1500, y: 1140 }, { t: press - 0.4, x: 1452, y: 938 }, { t: press + 0.5, x: 1452, y: 938 }], T);
      if (curN && T < press + 0.9) {
        drawCursor(ctx, X2 + curN.x * SCL, Y + curN.y * SCL, Math.abs(T - press) < 0.12);
        drawCursor(ctx, X1 + curT.x * SCL, Y + curT.y * SCL, Math.abs(T - press) < 0.12);
      }
    },
  };
})();

// 4. The new parts up close at half speed.
DEMOS.parts = (() => {
  const t0 = 0.3, press = t0 + 7.0;
  const d = makeDeath({
    t0, press, ink: INK.Magenta, playerInk: INK.Lime,
    killer: { ...KILLER.liam },
    hoverLobby: [[t0 + 5.3, t0 + 5.95]],
    hover: [[t0 + 6.15, press + 0.4]],
    cursor: [{ t: t0 + 4.8, x: 1250, y: 1080 }, { t: t0 + 5.3, x: LOBBY_AT.x, y: LOBBY_AT.y }, { t: t0 + 5.95, x: LOBBY_AT.x, y: LOBBY_AT.y }, { t: t0 + 6.15, x: SPAWN_AT.x, y: SPAWN_AT.y }, { t: press + 0.5, x: SPAWN_AT.x, y: SPAWN_AT.y }],
    noWipe: true,
  });
  const off = document.createElement("canvas"); off.width = W; off.height = H;
  const CX = 480, CY = 500, Z = 2;
  return {
    dur: press + 0.9, deaths: [d], slow: 2,
    captions: [
      [t0 + 0.6, t0 + 1.25, "The gun swings in from the right, kicks once and a glint crosses it"],
      [t0 + 1.25, t0 + 1.95, "The name stamps, the weapon line rises; the landed splat starts to wiggle like jelly"],
      [t0 + 1.95, t0 + 3.2, "SPAWN lands with the countdown, LOBBY lands next to it, dimmed (combat lock)"],
      [t0 + 3.2, t0 + 4.95, "Waiting: SPAWN fills with lime as the number counts down to the ready time"],
      [t0 + 4.95, t0 + 5.3, "Ready: full lime, punch, green droplets; the splat wobbles from the hit; LOBBY pops up"],
      [t0 + 5.3, t0 + 6.1, "Hover LOBBY: it lifts and its word lights up"],
      [t0 + 6.1, press + 0.9, "Hover SPAWN, then press: it flashes and says SPAWNING..., LOBBY dries away"],
    ],
    frame(ctx, T) {
      const g = off.getContext("2d"); drawDeath(g, d, T);
      ctx.drawImage(off, CX, CY, W / Z, H / Z, 0, 0, W, H);
      const cur = cursorAt(d.cursor, T);
      if (cur) drawCursor(ctx, (cur.x - CX) * Z, (cur.y - CY) * Z, Math.abs(T - press) < 0.12);
    },
  };
})();

// 5. Other killers: inks, a special, a long name, a splat with no killer.
DEMOS.cases = (() => {
  const seg = 4.1;
  const list = [
    { ink: INK.Tangerine, killer: { name: "redmoon", weapon: "InkSniper" }, cap: "Tangerine killer, Ink Sniper" },
    { ink: INK.Lime, killer: { name: "wild_spark", weapon: "InkTempest" }, cap: "A special: \"Splatted by Ink Tempest\" with its icon (the weapon line keeps its outline on lime)" },
    { ink: INK.Purple, killer: { name: "xX_theRealSanti_Xx", weapon: "InkRPG" }, cap: "A long name shrinks to fit; the RPG" },
    { ink: INK.Cobalt, killer: null, lock: 0, cap: "The sea: no gun, no weapon line; no hit, so LOBBY works at once" },
  ];
  const deaths = list.map((c, i) => makeDeath({ t0: i * seg + 0.25, ink: c.ink, killer: c.killer, lobbyLock: c.lock, end: (i + 1) * seg, noWipe: true, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }));
  return {
    dur: list.length * seg, deaths,
    captions: list.map((c, i) => [i * seg + 0.2, (i + 1) * seg - 0.05, c.cap]),
    frame(ctx, T) {
      const i = clamp(Math.floor(T / seg), 0, list.length - 1);
      drawDeath(ctx, deaths[i], T);
    },
  };
})();

// Stills for the page.
const STILLS = {
  ready_final: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, noWipe: true }), T: 6.0 }),
  waiting_final: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, noWipe: true }), T: 3.4 }),
  ready_today: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, layout: "today", noWipe: true }), T: 6.0 }),
  ingame_final: () => ({ d: makeDeath({ t0: 0, ink: INK.Cobalt, killer: { ...KILLER.cosmic }, noWipe: true, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }), T: 6.0 }),
  with_loadout: () => ({ d: makeDeath({ t0: 0, ink: INK.Cobalt, killer: { ...KILLER.cosmic }, noWipe: true, bgBlur: 6, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }), T: 3.2 }),
};

// ------------------------------------------------------------------------------------------------ runtime
const canvas = document.getElementById("stage");
const ctx = canvas.getContext("2d");
const clockEl = document.getElementById("clock");
let current = "death", showCaptions = true, playing = true, sceneT = 0, last = null;
function render(name, T, captions) {
  const demo = DEMOS[name];
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, W, H);
  demo.frame(ctx, T);
  if (name === "death" || name === "lobby") {
    const d = demo.deaths[0];
    const cur = cursorAt(d.cursor, T);
    const clicks = d.clicks || [d.press != null ? d.press : d.lobbyPress];
    if (cur) drawCursor(ctx, cur.x, cur.y, clicks.some((at) => at != null && Math.abs(T - at) < 0.12));
  }
  if (captions && demo.captions) { const c = captionAt(demo.captions, T); if (c) caption(ctx, c.s, c.a); }
  if (clockEl) clockEl.textContent = `${name} · ${T.toFixed(2)} s`;
}
function tick(now) {
  if (last == null) last = now;
  const dt = Math.min(0.1, (now - last) / 1000); last = now;
  if (playing) {
    const demo = DEMOS[current];
    sceneT += dt / (demo.slow || 1);
    if (sceneT > demo.dur + 0.8) sceneT = 0;
    render(current, sceneT, showCaptions);
  }
  requestAnimationFrame(tick);
}
window.__ds = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  slow: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.slow || 1])),
  demo(name, captions) { current = name; showCaptions = !!captions; playing = false; sceneT = 0; render(name, 0, showCaptions); },
  run(T) { render(current, T, showCaptions); },
  still(name, T) {
    const s = STILLS[name]();
    ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, W, H);
    drawDeath(ctx, s.d, T ?? s.T);
  },
  stillNames: Object.keys(STILLS),
  play(name) { current = name; sceneT = 0; playing = true; },
  pause() { playing = !playing; return playing; },
  pick: PICK,
};
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => {
  document.querySelectorAll("[data-demo]").forEach((x) => x.classList.toggle("on", x === b));
  window.__ds.play(b.dataset.demo);
}));
const pauseBtn = document.getElementById("pauseBtn");
if (pauseBtn) pauseBtn.addEventListener("click", () => { pauseBtn.textContent = window.__ds.pause() ? "Pause" : "Play"; });

(async () => {
  try { await document.fonts.load(`40px ${FONT}`); } catch {}
  await loadAll();
  calibrate();
  render(current, 0, showCaptions);
  window.isReady = true;
  if (!window.__RECORDING) requestAnimationFrame(tick);
})();
