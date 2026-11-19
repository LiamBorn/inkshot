// INKSHOT DeathScreen: the user's Figma frame (Splatoon UI > InkShot > "DeathScreen", group 1025:583) played on the
// live death screen's motion. Plan: reference/deathscreen_inkshot/PLAN.md.
// Every live curve here is a 1:1 port of the game's code, read 2026-10-17 (code_map/live/SplattedScreen.lua):
//   MatchHud.Screens.SplattedScreen  splatHit, splatFrame, dripCycle, dropFall, cardMotionSplat, the countdown stamp,
//                                    the RESPAWN NOW states, the glass / card / ready sprays
//   Client.UI.InkSplat (kit.js)      land, punch, drops / drop (TimeScale 4)
//   Client.UI.SplatWipe              the respawn wipe (5 covers, backdrop, splat-shaped hole, rim flash)
// New parts (the gun, the weapon line, the killer's HP bar, the SPAWN button) take the live roles' slots (PLAN §5).
// The art is the live template's: white tint pictures painted with the killer's ink + untinted Shine pictures.
import * as K from "./kit.js";

const W = 1920, H = 1080, TS = 4; // InkSplat.TimeScale (everything at 1/4 speed)
const sc = (plan) => plan * TS;
const clamp = K.clamp, lerp = K.lerp;
const rad = (d) => (d * Math.PI) / 180;
const asset = (p) => (window.DS_ASSETS && window.DS_ASSETS[p]) || "art/" + p;
const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
const mix = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u)];
const FONT = "FredokaLocal";
const UI_FONT = `"Helvetica Neue", Helvetica, Arial, sans-serif`;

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
// NEW = the Figma frame 1025:583 (centres of each part; Figma rotations are counter-clockwise, so canvas = minus).
// OLD = the live card (Figma 486:474 / InkShot 1006:189), for the side-by-side.
const NEW = {
  splat: { x: 1432.5, y: 723.4 },
  glosses: [
    { img: "card/gloss_left.png", x: 1497.4, y: 795.7, w: 17, h: 88, r: -80.81 },
    { img: "card/gloss_bottom.png", x: 1535.8, y: 660.7, w: 44, h: 36, r: 62.01 },
    { img: "card/gloss_top.png", x: 1271.3, y: 787.4, w: 38, h: 22, r: 143.49 },
  ],
  droplet: { x: 1225.5, y: 783.6 },
  tag: { x: 1431.6, y: 621.9, r: -5 },
  name: { x: 1433.5, y: 705.2, r: -6, figma: 246, maxW: 300 },
  line: { x: 1439.9, y: 752.0, r: -6, figma: 257, maxW: 300 },
  well: { x: 1110, y: 723 },
  hp: { x: 1110, y: 816, w: 150, h: 12 },
  gun: { x: 1712.5, y: 723, w: 287, h: 290 },
  spawn: { x: 1433.5, y: 939, w: 275, h: 100, r: 19 },
  digit: { x: 1571, y: 889.5 },
  key: { x: 1291, y: 939, r: -8 },
};
const OLD = {
  splat: { x: 1019.5, y: 840.4 },
  glosses: [
    { img: "card/gloss_left.png", x: 1084.4, y: 912.7, w: 17, h: 88, r: -80.81 },
    { img: "card/gloss_bottom.png", x: 1122.8, y: 777.7, w: 44, h: 36, r: 62.01 },
    { img: "card/gloss_top.png", x: 858.3, y: 904.4, w: 38, h: 22, r: 143.49 },
  ],
  droplet: { x: 812.5, y: 900.6 },
  tag: { x: 1018.6, y: 738.9, r: -5 },
  name: { x: 1020.5, y: 840.4, r: 0, figma: 417, maxW: 417 },
  well: { x: 697, y: 840 },
  count: { x: 1348, y: 840 },
  label: { x: 1348.5, y: 937.5 },
  auto: { x: 1348.5, y: 987.7 },
  key: { x: 1405, y: 783, r: 8 },
  hint: { x: 975, y: 1015 },
};

// ------------------------------------------------------------------------------------------------ live motion (ported)
const PRESETS = K.Presets;
const SPLAT_WELL = { From: 0.6, Peak: 1.04, Hit: 0.1, Settle: 0.14, Turn: 8 };
// NEW (PLAN M2): the killer's gun lands like a panel, turning in from the right, then kicks once.
const GUN = { From: 0.72, Peak: 1.06, Hit: 0.09, Settle: 0.13, Turn: 14 };
// plan seconds after the splat (x4 real): the live roles, plus the new parts in the free slots (PLAN §5)
const ENTER = {
  Splat: 0.18, Name: 0.28, Tag: 0.36, Droplet: 0.4, Avatar: 0.44, Countdown: 0.5, Label: 0.66, Hint: 0.85, Card: 0.18,
  Gun: 0.225, Line: 0.32, Health: 0.44, Spawn: 0.5,
};
const READY_GREEN = [88, 232, 110];
const LIME_DIGIT = "#C9FF3B";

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
  if (role === "Avatar" || role === "Countdown" || role === "Spawn") return SPLAT_WELL;
  if (role === "Hint" || role === "Health") return PRESETS.Panel;
  if (role === "Gun") return GUN;
  return PRESETS.Splat;
}
// cardMotionSplat: { s, r (deg, clockwise), a, y (px) }
function cardMotion(role, u) {
  const v = u - sc(ENTER[role] ?? ENTER.Card);
  if (role === "Label" || role === "Line") {
    const k = clamp(v / sc(0.25), 0, 1), rise = 1 - Math.pow(1 - k, 3);
    return { s: 1, r: 0, a: v <= 0 ? 0 : rise, y: 21.8 * (1 - rise) }; // 0.08 of the live card's 273 px
  }
  const sign = role === "Tag" || role === "Countdown" || role === "Spawn" || role === "Gun" ? -1 : 1;
  const l = K.land(v, presetFor(role), TS, sign, role === "Name" ? 1.9 : undefined);
  if (role === "Card") return { s: 1, r: 0, a: l.a, y: 0 };
  return { s: l.s, r: l.r, a: l.a, y: 0 };
}
const landed = (role) => sc(ENTER[role]) + (role === "Label" || role === "Line" ? sc(0.25) : (presetFor(role).Hit + presetFor(role).Settle) * TS);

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
  "avatars/Liam.png", "avatars/cosmicfox.png", "avatars/redmoon.png", "avatars/wild_spark.png", "avatars/theRealSanti.png", "avatars/matt766.png",
  "bg_figma.jpg", "bg_alive.jpg", "bg_death.jpg", "bg_spawn.jpg",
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
    oldName: fitSize("LIAMBORN", 417, 85),
    line: fitSize("Splatted by Ink Blaster", 257, 25),
    spawn: fitSize("SPAWN", 136, 40), // the glyphs (its Figma box is wider than the word)
    digit: fitSize("5", 28, 55),
    oldDigit: fitSize("5", 42, 85),
    label: fitSize("Respawn", 219, 55),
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
// 1.4 s before it (SplatWipe.CoverLead) or at the SPAWN press; RESPAWN NOW hides in the last MinRemaining s.
function makeDeath(o) {
  const d = {
    layout: o.layout || "new",
    t0: o.t0, ready: o.t0 + (o.readyIn ?? 5), auto: o.t0 + (o.autoIn ?? 10), minRemaining: o.minRemaining ?? 0.3,
    killer: o.killer === undefined ? null : o.killer, // { name, avatar, weapon, hp, track: [[t, hp]], downAt }
    ink: o.ink || INK.Magenta, playerInk: o.playerInk || INK.Lime,
    press: o.press ?? null, hover: o.hover || [], cursor: o.cursor || null,
    bg: o.bg || { before: "bg_figma.jpg", death: "bg_figma.jpg", after: "bg_figma.jpg" },
    noWipe: !!o.noWipe, end: o.end ?? Infinity, bgBlur: o.bgBlur || 0,
  };
  d.wipeAt = d.press != null ? d.press + 0.05 : d.auto - sc(0.35);
  d.coveredAt = d.wipeAt + WIPE_COVER;
  d.releaseAt = Math.max(d.coveredAt + WIPE_HOLD, d.press != null ? d.coveredAt : d.auto);
  const center = d.layout === "new" ? NEW.splat : OLD.splat;
  // the sprays (stepSplat): glass at 0.1 plan s, the card splat's at 0.2, RESPAWN NOW's green ones when it turns ready
  const glassO = { Count: 16, Start: 1, Distance: [-0.06, -0.17], Size: [12, 30], Squash: (H * 0.37) / (W * 0.415), Hold: 99, Drag: 16 };
  const splatScale = K.land(sc(0.2) - sc(0.18), PRESETS.Splat, TS, 1).s;
  const readyO = { Count: 4, Arc: Math.PI, Direction: -Math.PI / 2, Distance: [0.1, 0.4], Size: [10, 18], Hold: 0.3 };
  const readyAt = d.layout === "new" ? NEW.spawn : OLD.label;
  const readyR = d.layout === "new" ? 275 * 0.4 : 236 * 0.4;
  d.sprays = [
    spray(d.t0 + sc(0.1), W / 2, H / 2, W * 0.415, d.ink, glassO, 11 + Math.round(d.t0 * 7)),
    spray(d.t0 + sc(0.2), center.x, center.y, 469 * splatScale * 0.42, d.ink, { Count: 8, Distance: [0.12, 0.5], Size: [12, 26], Hold: 0.45 }, 23 + Math.round(d.t0 * 5)),
  ];
  if (d.ready < d.wipeAt) d.sprays.push(spray(d.ready, readyAt.x, readyAt.y, readyR, READY_GREEN, readyO, 37));
  d.wipeSprays = [
    spray(d.wipeAt + sc(0.02), W * COVERS[0].x, H * COVERS[0].y, (W * COVERS[0].s) / 2 * K.land(sc(0.02), PRESETS.Wipe, TS, 1).s, d.playerInk, WIPE_SPRAY, 41),
    spray(d.wipeAt + sc(0.11), W * COVERS[2].x, H * COVERS[2].y, (W * COVERS[2].s) / 2 * K.land(sc(0.11) - sc(0.09), PRESETS.Wipe, TS, 1).s, d.playerInk, WIPE_SPRAY, 43),
  ];
  return d;
}

// The killer's health at time T (PLAN M5): it follows their record live; a drop drains in 0.35 s behind a white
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
function drawBorder(ctx, d, u) {
  const ink = d.ink;
  const s = splatFrame(u);
  ctx.save();
  ctx.translate(W / 2, H / 2); ctx.scale(s, s); ctx.translate(-W / 2, -H / 2);
  // the drips hang behind the tiles (ZIndex -1) and drip for real; their let-go drops fall behind the bottom band
  for (const dr of DRIPS) {
    const [g, tip, fallAge, reach] = dripCycle(u, dr.start, dr.key);
    const stretch = Math.max(g, 1);
    const top = dr.y - Math.max(0, 1 - g) * dr.h;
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
      const y = dr.y + dr.h * reach - botH + fallen * H;
      if (y <= 1.05 * H) {
        const k = Math.min(1, speed / 1.2);
        const w = dr.w * 0.9 * (1 - 0.12 * k), hgt = w / ((29 / 30) / (1 + 0.5 * k));
        const cx = dr.x + dr.w / 2;
        ctx.drawImage(tinted("card/droplet_tint.png", ink), cx - w / 2, y, w, hgt);
        ctx.drawImage(IMG["card/droplet_shine.png"], cx - w / 2, y, w, hgt);
      }
    }
  }
  for (const [r, c] of TILES) {
    ctx.drawImage(tinted(`border/tint_r${r}c${c}.png`, ink), c * 640, r * 360, 641, 361);
    ctx.drawImage(IMG[`border/shine_r${r}c${c}.png`], c * 640, r * 360, 641, 361);
  }
  ctx.restore();
}

function drawSplatGroup(ctx, L, ink, m) {
  withPose(ctx, L.splat.x, L.splat.y, m, 0, () => {
    drawC(ctx, tinted("card/splat_tint.png", ink), 0, 0, 477, 275);
    drawC(ctx, IMG["card/splat_shine.png"], 0, 0, 477, 275);
    drawC(ctx, IMG["card/splat_outline.png"], 0, 0, 471, 270);
    for (const g of L.glosses) {
      ctx.save(); ctx.translate(g.x - L.splat.x, g.y - L.splat.y); ctx.rotate(rad(g.r)); drawC(ctx, IMG[g.img], 0, 0, g.w, g.h); ctx.restore();
    }
  });
}
function drawDroplet(ctx, L, ink, m) {
  withPose(ctx, L.droplet.x, L.droplet.y, m, 0, () => {
    drawC(ctx, tinted("card/droplet_tint.png", ink), 0, 0, 29, 30);
    drawC(ctx, IMG["card/droplet_shine.png"], 0, 0, 29, 30);
  });
}
function drawTag(ctx, L, m, visible) {
  if (!visible) return;
  withPose(ctx, L.tag.x, L.tag.y, m, L.tag.r, () => {
    rrect(ctx, -150 - 2.6, -25 - 2.6, 305.2, 55.2, 28.6); ctx.fillStyle = "#0A0712"; ctx.fill();
    const g = ctx.createLinearGradient(0, -25, 0, 25); g.addColorStop(0, "#0B0816"); g.addColorStop(1, "#191430");
    rrect(ctx, -150, -25, 300, 50, 26); ctx.fillStyle = g; ctx.fill();
    rrect(ctx, -148.7, -23.7, 297.4, 47.4, 24); ctx.strokeStyle = "rgba(255,255,255,0.10)"; ctx.lineWidth = 1.3; ctx.stroke();
    label(ctx, "SPLATTED BY", 0.5, 0, SIZES.tag, { stroke: 4, strokeColor: "#000" });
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
      if (low) { // low HP: a white pulse (1.6 Hz), like the HUD's own low-health pulse
        const p = 0.5 - 0.5 * Math.cos(T * Math.PI * 2 * 1.6);
        rrect(ctx, -w / 2, -h / 2, Math.max(h, w * frac), h, 6); ctx.fillStyle = `rgba(255,255,255,${0.42 * p})`; ctx.fill();
      }
    }
  });
}
function drawGun(ctx, L, d, u, T) {
  const k = d.killer;
  if (!k || !k.weapon) return;
  const wpn = WEAPONS[k.weapon];
  const img = IMG[wpn.pic];
  if (!img) return;
  const m = cardMotion("Gun", u);
  // it slides in from the right while it lands (0.48 s), then kicks once when it hits (recoil) and settles
  const v = u - sc(ENTER.Gun);
  const slide = 150 * (1 - K.outCubic(clamp(v / sc(0.12), 0, 1)));
  const kickT = v - sc(GUN.Hit);
  let kick = 0, kickRot = 0;
  if (kickT >= 0 && kickT < 0.34) { const e = Math.pow(1 - kickT / 0.34, 2); kick = 18 * e; kickRot = -7 * e; }
  // fit the picture into the Figma Render box, tilted like the drawing (the user's blaster aims up-right)
  const box = wpn.icon ? 220 : 280;
  const fit = Math.min(box / img.naturalWidth, (wpn.tall ? 240 : 270) / img.naturalHeight);
  const w = img.naturalWidth * fit, h = img.naturalHeight * fit;
  const tilt = wpn.icon || wpn.figma ? 0 : wpn.tall ? 8 : -10;
  withPose(ctx, L.gun.x + slide - kick, L.gun.y, m, tilt + kickRot, () => {
    ctx.save(); ctx.shadowColor = "rgba(10,7,18,0.55)"; ctx.shadowOffsetY = 6; ctx.shadowBlur = 10;
    ctx.drawImage(img, -w / 2, -h / 2, w, h); ctx.restore();
    // one glint across it once it has landed (PLAN M2): a white band clipped to the picture
    const gt = v - sc(GUN.Hit + GUN.Settle) - 0.05;
    if (gt >= 0 && gt < 0.55) {
      const cv = glint(img, w, h, gt / 0.55);
      ctx.drawImage(cv, -w / 2, -h / 2, w, h);
    }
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

// The SPAWN button (PLAN M6-M9): grey while it waits, lime once RESPAWN NOW is ready (punch, green droplets, the ready
// cue, a shine every 2 s, the key cap); "SPAWNING..." once pressed. The corner digit counts to the ready time, then
// the automatic spawn (lime), stamping each second (the live countdown's stamp).
function spawnState(d, T) {
  if (d.press != null && T >= d.press) return "Pending";
  if (T < d.ready) return "Waiting";
  // the timer's cover has started (CanRespawn is false) or the server would refuse (MinRemaining): SPAWNING...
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
function hoverAmount(d, T) {
  let h = 0;
  for (const [a, b] of d.hover) {
    if (T < a) continue;
    const up = clamp((T - a) / 0.1, 0, 1);
    const down = T > b ? clamp((T - b) / 0.12, 0, 1) : 0;
    h = Math.max(h, up * (1 - down));
  }
  return h;
}
function drawSpawn(ctx, L, d, u, T) {
  const m = cardMotion("Spawn", u);
  const st = spawnState(d, T);
  const ready = st !== "Waiting";
  const readyK = clamp((T - d.ready) / 0.15, 0, 1);
  const punch = K.punch(T - d.ready, 1.12, TS);
  const hov = st === "Ready" ? hoverAmount(d, T) : 0;
  const press = d.press != null ? K.press(T - d.press, 1) : 1;
  const s = { ...m, s: m.s * punch * press * (1 + 0.05 * hov), y: -3 * hov };
  const { w, h, r } = L.spawn;
  withPose(ctx, L.spawn.x, L.spawn.y, s, 0, () => {
    ctx.save(); ctx.shadowColor = "rgba(10,7,18,0.45)"; ctx.shadowOffsetY = 5; ctx.shadowBlur = 0;
    rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.fillStyle = "#0A0712"; ctx.fill(); ctx.restore();
    const g = ctx.createLinearGradient(0, -h / 2, 0, h / 2);
    const lime = [[225, 255, 152], [175, 255, 0], [114, 204, 0]], grey = [[232, 232, 236], [190, 190, 196], [140, 140, 148]];
    const k = ready ? readyK : 0;
    let stops = lime.map((c, i) => mix(grey[i], c, k));
    if (d.press != null && T >= d.press) { const f = 0.6 * (1 - clamp((T - d.press) / 0.3, 0, 1)); stops = stops.map((c) => mix(c, [255, 255, 255], f)); }
    g.addColorStop(0, rgb(stops[0])); g.addColorStop(0.5, rgb(stops[1])); g.addColorStop(1, rgb(stops[2]));
    rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.fillStyle = g; ctx.fill();
    // the shine (UiFx.Shine Sweep, as the lobby SPAWN): a 0.8 s pass every 2 s while it can be pressed
    if (st === "Ready") {
      const since = T - d.ready - 0.45;
      if (since >= 0) {
        const p = (since % 2) / 0.8;
        if (p < 1) {
          ctx.save(); rrect(ctx, -w / 2, -h / 2, w, h, r); ctx.clip();
          const x = lerp(-w * 0.8, w * 0.8, p);
          const gr = ctx.createLinearGradient(x - 60, -h / 2, x + 60, h / 2);
          gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,0.55)"); gr.addColorStop(1, "rgba(255,255,255,0)");
          ctx.fillStyle = gr; ctx.fillRect(-w / 2, -h / 2, w, h); ctx.restore();
        }
      }
    }
    const word = st === "Pending" ? "SPAWNING..." : "SPAWN";
    ctx.save(); ctx.globalAlpha *= ready ? 1 : 0.75;
    label(ctx, word, 0, -0.8, SIZES.spawn, { stroke: 3.6, shadow: 2, maxW: 236 });
    ctx.restore();
  });
  // the key cap (Jump: Space / pad A) pops onto the button's left end once it can be pressed
  if (st === "Ready" && d.keyCap !== false) {
    const kp = K.land(T - d.ready, PRESETS.Dot, 1);
    withPose(ctx, L.key.x, L.key.y + s.y, { s: kp.s * m.s * punch, r: 0, a: kp.a * m.a }, L.key.r, () => {
      rrect(ctx, -38, -21, 76, 42, 10); ctx.fillStyle = "#0A0712"; ctx.fill();
      rrect(ctx, -35, -18, 70, 34, 8); ctx.fillStyle = "#F2F0FA"; ctx.fill();
      ctx.font = `20px ${FONT}`; label(ctx, "SPACE", 0, -1, 19, { fill: "#0A0712" });
    });
  }
  // the corner digit
  if (st !== "Pending" || T < d.press + 0.3) {
    const di = digitInfo(d, T);
    const stampAt = Math.max(di.bump > d.t0 + 0.01 ? di.bump : -99, d.t0 + sc(ENTER.Spawn));
    const v = T - stampAt;
    const ds = v < K.landEnd(PRESETS.Stamp, TS) ? Math.max(0.001, K.land(v, PRESETS.Stamp, TS, 1, 1.45).s) : 1;
    const dm = { s: m.s * ds * punch, r: m.r, a: m.a * (st === "Pending" ? 1 - clamp((T - d.press) / 0.3, 0, 1) : 1), y: s.y };
    withPose(ctx, L.digit.x, L.digit.y, dm, 0, () => {
      label(ctx, di.text, 0, 0, SIZES.digit, { stroke: 5, strokeColor: "#000", fill: di.lime ? LIME_DIGIT : "#fff" });
    });
  }
}

function drawCardNew(ctx, d, u, T) {
  const L = NEW, ink = d.ink, k = d.killer;
  drawSplatGroup(ctx, L, ink, cardMotion("Splat", u));
  drawDroplet(ctx, L, ink, cardMotion("Droplet", u));
  drawTag(ctx, L, cardMotion("Tag", u), true);
  const down = k && k.downAt != null && T >= k.downAt;
  drawWell(ctx, L.well.x, L.well.y, cardMotion("Avatar", u), k && k.avatar, down, k && k.downAt, T);
  if (down) { // PLAN M5: the killer is splatted while you watch: the HUD roster's X stamps on their picture
    const xm = K.land(T - k.downAt - 0.1, PRESETS.Stamp, 2);
    withPose(ctx, L.well.x, L.well.y, { s: xm.s, r: xm.r, a: xm.a }, 0, () => drawC(ctx, tinted("card/dead_x.png", [255, 70, 70]), 0, 0, 96, 96));
  }
  drawGun(ctx, L, d, u, T);
  // the killer's name (stamps from x1.9) and the new weapon line (rises, like the live "Respawn" label)
  const nm = cardMotion("Name", u);
  withPose(ctx, L.name.x, L.name.y, nm, L.name.r, () => label(ctx, k ? k.name : d.noKillerName || "The sea", 0, 0, SIZES.name, { stroke: 5, shadow: 4, maxW: L.name.maxW }));
  if (k && k.weapon) {
    const lm = cardMotion("Line", u);
    withPose(ctx, L.line.x, L.line.y, lm, L.line.r, () => label(ctx, "Splatted by " + WEAPONS[k.weapon].name, 0, 0, SIZES.line, { fill: "#DADADA", stroke: 2, strokeColor: "rgba(10,7,18,0.55)", maxW: L.line.maxW })); // C3: a thin outline (reads on light inks)
  }
  // the HP bar lands with the avatar; its fill grows in from empty once it has landed
  if (k) drawHealthBar(ctx, L, cardMotion("Health", u), health(k, T), T, K.outCubic(clamp((u - sc(ENTER.Health) - 0.35) / 0.5, 0, 1)));
  drawSpawn(ctx, L, d, u, T);
}

// Today's card (the live Deathscreen layout), for the side-by-side.
function drawCardOld(ctx, d, u, T) {
  const L = OLD, ink = d.ink, k = d.killer;
  drawSplatGroup(ctx, L, ink, cardMotion("Splat", u));
  const nm = cardMotion("Name", u);
  withPose(ctx, L.name.x, L.name.y, nm, 0, () => label(ctx, k ? k.name : "The sea", 0, 0, SIZES.oldName, { stroke: 6, shadow: 5, maxW: L.name.maxW }));
  drawDroplet(ctx, L, ink, cardMotion("Droplet", u));
  drawTag(ctx, L, cardMotion("Tag", u), true);
  drawWell(ctx, L.well.x, L.well.y, cardMotion("Avatar", u), k && k.avatar, false, 0, T);
  // the countdown well: counts to the ready time ("GO" at 0), stamping each second
  const cm = cardMotion("Countdown", u);
  const st = spawnState(d, T);
  withPose(ctx, L.count.x, L.count.y, cm, 0, () => {
    ctx.beginPath(); ctx.arc(0, 0, 78, 0, Math.PI * 2); ctx.fillStyle = "#0A0712"; ctx.fill();
    const g = ctx.createLinearGradient(0, -75, 0, 75); g.addColorStop(0, "#0B0816"); g.addColorStop(1, "#191430");
    ctx.beginPath(); ctx.arc(0, 0, 75, 0, Math.PI * 2); ctx.fillStyle = g; ctx.fill();
  });
  const left = d.ready - T, text = left > 0 ? String(Math.ceil(left)) : "GO";
  const bump = left > 0 ? d.ready - Math.ceil(left) : d.ready;
  const stampAt = Math.max(bump > d.t0 + 0.01 ? bump : -99, d.t0 + sc(ENTER.Countdown));
  const v = T - stampAt;
  const ds = v < K.landEnd(PRESETS.Stamp, TS) ? Math.max(0.001, K.land(v, PRESETS.Stamp, TS, 1, 1.45).s) : 1;
  withPose(ctx, L.count.x, L.count.y, { ...cm, s: cm.s * ds }, 0, () => label(ctx, text, 0, 2, text === "GO" ? SIZES.oldDigit * 0.8 : SIZES.oldDigit, {}));
  // "Respawn" -> green "Respawn Now" (punch, the key cap) -> "Respawning..."; "Auto respawn in n" under it
  const lm = cardMotion("Label", u);
  const word = st === "Pending" ? "Respawning..." : st === "Ready" ? "Respawn Now" : "Respawn";
  const punch = K.punch(T - d.ready, 1.12, TS);
  const fill = st === "Waiting" ? "#fff" : "#40DC60";
  withPose(ctx, L.label.x, L.label.y, { ...lm, s: punch, a: lm.a * (st === "Waiting" ? 0.75 : 1) }, 0, () => label(ctx, word, 0, 0, SIZES.label, { fill, stroke: 4, shadow: 3, maxW: 330 }));
  if (st === "Ready") {
    withPose(ctx, L.key.x, L.key.y, { s: 1, r: 0, a: 1 }, L.key.r, () => {
      rrect(ctx, -31.5, -18, 63, 36, 8); ctx.fillStyle = "#F2F0FA"; ctx.fill(); ctx.strokeStyle = "#0A0712"; ctx.lineWidth = 3; ctx.stroke();
      label(ctx, "SPACE", 0, -1, 16, { fill: "#0A0712" });
    });
    const left2 = d.auto - T;
    if (left2 > 0) withPose(ctx, L.auto.x, L.auto.y, { s: 1, r: 0, a: clamp((T - d.ready) / 0.3, 0, 1) }, 0, () =>
      label(ctx, `Auto respawn in ${Math.max(1, Math.ceil(left2))}`, 0, 0, 24, { stroke: 2.5, strokeColor: "#000" }));
  }
  // the Super Jump hint (lands last)
  const hm = cardMotion("Hint", u);
  withPose(ctx, L.hint.x, L.hint.y, hm, 0, () => {
    rrect(ctx, -240, -28, 480, 56, 28); ctx.fillStyle = "#0A0712"; ctx.fill();
    const g = ctx.createLinearGradient(0, -26, 0, 26); g.addColorStop(0, "#0B0816"); g.addColorStop(1, "#191430");
    rrect(ctx, -237.5, -25.5, 475, 51, 25.5); ctx.fillStyle = g; ctx.fill();
    label(ctx, "Hold", -184, 0, 27, {});
    rrect(ctx, -136, -16, 48, 32, 8); ctx.fillStyle = "#E9E5F7"; ctx.fill();
    label(ctx, "M", -112, 0, 20, { fill: "#0A0712" });
    label(ctx, "To Plan A SuperJump", 63, 0, 27, {});
  });
}

// The whole frame of one death at scene time T (into ctx, 1920 x 1080).
function drawDeath(ctx, d, T) {
  const u = T - d.t0;
  const covered = !d.noWipe && T >= d.coveredAt;
  const bg = u < 0 ? d.bg.before : covered ? d.bg.after : d.bg.death;
  if (IMG[bg]) {
    // the LoadoutSelect respawn frame blurs the 3D view behind (EquipBlur 6); the UI stays sharp
    if (d.bgBlur && u >= 0.55 && !covered) { ctx.save(); ctx.filter = `blur(${d.bgBlur}px)`; ctx.drawImage(IMG[bg], -20, -20, W + 40, H + 40); ctx.restore(); }
    else ctx.drawImage(IMG[bg], 0, 0, W, H);
  }
  if (u >= 0 && !covered && T < d.end) {
    drawBorder(ctx, d, u);
    for (const sp of d.sprays) if (T >= sp.at) drawSpray(ctx, sp, T);
    if (d.layout === "new") drawCardNew(ctx, d, u, T); else drawCardOld(ctx, d, u, T);
    const [hs, ha] = splatHit(u);
    if (ha > 0.002) {
      const side = (Math.sqrt(W * W + H * H) / 2 / 0.217) * 1.04 * hs;
      ctx.save(); ctx.globalAlpha = ha; drawC(ctx, tinted("wipe/splat1.webp", d.ink), W / 2, H / 2, side, side); ctx.restore();
    }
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
  if (dia >= CLEAR) return; // done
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
  const w = Math.min(1700, ctx.measureText(text).width + 64);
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
const SPAWN_BOX = (L) => [L.spawn.x - L.spawn.w / 2, L.spawn.y - L.spawn.h / 2, L.spawn.w, L.spawn.h];

const DEMOS = {};
// 1. The main video: a splat in a real match, the new card, the killer hit by a teammate, SPAWN ready, pressed, the wipe.
DEMOS.death = (() => {
  const t0 = 0.6, press = t0 + 6.35;
  const d = makeDeath({
    t0, press, ink: INK.Cobalt, playerInk: INK.Tangerine,
    killer: { ...KILLER.cosmic, track: [[t0 + 3.6, 38]] },
    bg: { before: "bg_alive.jpg", death: "bg_death.jpg", after: "bg_spawn.jpg" },
    hover: [[t0 + 5.85, press + 0.4]],
    cursor: [{ t: t0 + 5.2, x: 1180, y: 1120 }, { t: t0 + 5.85, x: 1452, y: 948 }, { t: press + 0.6, x: 1452, y: 948 }, { t: press + 1.4, x: 1500, y: 1120 }],
  });
  return {
    dur: d.releaseAt + 1.6, deaths: [d],
    captions: [
      [t0 - 0.05, t0 + 1.35, "Splatted: the killer's ink hits the screen and the border slams in (as today)"],
      [t0 + 1.35, t0 + 3.4, "The card lands part by part, now bottom right: splat, gun, name, weapon, tag, avatar, SPAWN"],
      [t0 + 3.4, t0 + 4.95, "Drips drip for real; the killer's HP bar follows them (a teammate just hit them)"],
      [t0 + 4.95, press - 0.05, "Ready: SPAWN lights up (punch, green droplets, shine, key). The number counts the auto spawn"],
      [press, d.coveredAt + 0.1, "SPAWN pressed: the respawn splat wipe covers the screen (as today)"],
      [d.coveredAt + 0.1, d.releaseAt + 1.6, "...and blasts open: back in the match"],
    ],
    frame(ctx, T) { drawDeath(ctx, d, T); },
  };
})();

// 2. Today's card and the new one, same death, side by side.
DEMOS.compare = (() => {
  const t0 = 0.4, press = t0 + 6.2;
  const base = { t0, press, ink: INK.Magenta, playerInk: INK.Lime, killer: { ...KILLER.liam }, hover: [[press - 0.5, press + 0.3]] };
  const old = makeDeath({ ...base, layout: "old" });
  const neu = makeDeath({ ...base, layout: "new" });
  const off = [document.createElement("canvas"), document.createElement("canvas")];
  for (const c of off) { c.width = W; c.height = H; }
  const S = 0.48, PW = W * S, PH = H * S, X1 = 30, X2 = W - 30 - PW, Y = 236;
  const notes = [
    [t0 - 0.1, t0 + 1.3, "Kept: the ink hit, the border slam, the droplets on the glass"],
    [t0 + 1.3, t0 + 2.8, "Kept: the splat lands, the name and SPLATTED BY stamp, the droplet pops, the avatar well lands"],
    [t0 + 2.8, t0 + 4.95, "The countdown well + \"Respawn\" become your SPAWN button: same landing, same per-second stamp"],
    [t0 + 4.95, press, "Ready: the same punch, green droplets and key cap; the auto count moves into the corner number"],
    [press, old.releaseAt + 1.4, "Pressed: the same respawn wipe. New: the gun, the weapon line, the HP bar. Gone: the Super Jump hint"],
  ];
  return {
    dur: old.releaseAt + 1.4, deaths: [old, neu],
    frame(ctx, T) {
      ctx.fillStyle = "#0E0B17"; ctx.fillRect(0, 0, W, H);
      off.forEach((c, i) => { const g = c.getContext("2d"); g.setTransform(1, 0, 0, 1, 0, 0); drawDeath(g, i ? neu : old, T); });
      ctx.drawImage(off[0], X1, Y, PW, PH); ctx.drawImage(off[1], X2, Y, PW, PH);
      ctx.font = `700 34px ${UI_FONT}`; ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
      ctx.fillStyle = "#9C97B8"; ctx.fillText("TODAY (live)", X1 + 4, Y - 22);
      ctx.fillStyle = "#F7C6F0"; ctx.fillText("NEW (your Figma DeathScreen)", X2 + 4, Y - 22);
      const c = captionAt(notes, T);
      if (c) {
        ctx.save(); ctx.globalAlpha = c.a; ctx.font = `600 31px ${UI_FONT}`; ctx.fillStyle = "#fff"; ctx.textAlign = "center";
        ctx.fillText(c.s, W / 2, Y + PH + 88); ctx.restore();
      }
      // the press, drawn on both panels
      const cur = cursorAt([{ t: press - 0.9, x: 1500, y: 1140 }, { t: press - 0.4, x: 1452, y: 950 }, { t: press + 0.5, x: 1452, y: 950 }], T);
      if (cur && T < press + 0.9) {
        drawCursor(ctx, X2 + cur.x * S, Y + cur.y * S, Math.abs(T - press) < 0.12);
        const oc = { x: 1350 + (cur.x - 1452), y: 905 + (cur.y - 950) };
        drawCursor(ctx, X1 + oc.x * S, Y + oc.y * S, Math.abs(T - press) < 0.12);
      }
    },
  };
})();

// 3. The new parts up close at half speed: entrance, the killer's HP live (hit, low, splatted), SPAWN states.
DEMOS.parts = (() => {
  const t0 = 0.3, press = t0 + 7.0;
  const d = makeDeath({
    t0, press, ink: INK.Magenta, playerInk: INK.Lime,
    killer: { ...KILLER.liam, track: [[t0 + 3.3, 41], [t0 + 3.9, 18]], downAt: t0 + 4.55 },
    hover: [[t0 + 6.05, press + 0.4]],
    cursor: [{ t: t0 + 5.6, x: 1600, y: 1110 }, { t: t0 + 6.05, x: 1470, y: 952 }, { t: press + 0.5, x: 1470, y: 952 }],
    noWipe: true,
  });
  const off = document.createElement("canvas"); off.width = W; off.height = H;
  const CX = 940, CY = 500, Z = 2;
  return {
    dur: press + 0.9, deaths: [d], slow: 2,
    captions: [
      [t0 + 0.6, t0 + 1.25, "The gun swings in from the right, kicks once and a glint crosses it"],
      [t0 + 1.25, t0 + 1.75, "The name stamps; the weapon line rises under it"],
      [t0 + 1.75, t0 + 3.2, "The avatar lands, its HP bar fills; SPAWN lands grey with the countdown"],
      [t0 + 3.2, t0 + 4.5, "The killer's HP follows them live: a hit drains it, low HP turns red and pulses"],
      [t0 + 4.5, t0 + 4.95, "The killer is splatted: the bar empties, the picture greys, the X stamps"],
      [t0 + 4.95, t0 + 6.0, "Ready: punch, green droplets, the key cap, a shine every 2 s, the lime auto count"],
      [t0 + 6.0, press + 0.9, "Hover grows it a little; press: it flashes and says SPAWNING..."],
    ],
    frame(ctx, T) {
      const g = off.getContext("2d"); drawDeath(g, d, T);
      ctx.drawImage(off, CX, CY, W / Z, H / Z, 0, 0, W, H);
      const cur = cursorAt(d.cursor, T);
      if (cur) drawCursor(ctx, (cur.x - CX) * Z, (cur.y - CY) * Z, Math.abs(T - press) < 0.12);
    },
  };
})();

// 4. Other killers: inks, a special, a long name with low HP, a splat with no killer.
DEMOS.cases = (() => {
  const seg = 4.1;
  const list = [
    { ink: INK.Tangerine, killer: { name: "redmoon", avatar: "avatars/redmoon.png", weapon: "InkSniper", hp: 100 }, cap: "Tangerine killer, Ink Sniper, full health" },
    { ink: INK.Lime, killer: { name: "wild_spark", avatar: "avatars/wild_spark.png", weapon: "InkTempest", hp: 54 }, cap: "A special: \"Splatted by Ink Tempest\" with its icon" },
    { ink: INK.Purple, killer: { name: "xX_theRealSanti_Xx", avatar: "avatars/theRealSanti.png", weapon: "InkRPG", hp: 14 }, cap: "A long name shrinks to fit; low HP is red and pulses" },
    { ink: INK.Cobalt, killer: null, cap: "No killer (the sea): no gun, no weapon line, no HP bar" },
  ];
  const deaths = list.map((c, i) => makeDeath({ t0: i * seg + 0.25, ink: c.ink, killer: c.killer, end: (i + 1) * seg, noWipe: true, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }));
  return {
    dur: list.length * seg, deaths,
    captions: list.map((c, i) => [i * seg + 0.2, (i + 1) * seg - 0.05, c.cap]),
    frame(ctx, T) {
      const i = clamp(Math.floor(T / seg), 0, list.length - 1);
      drawDeath(ctx, deaths[i], T);
    },
  };
})();

// Stills for the page (scene, time): the new card at rest / waiting / ready, today's card at rest.
const STILLS = {
  rest_new: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, noWipe: true }), T: 4.2 }),
  ready_new: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, noWipe: true }), T: 6.0 }),
  rest_old: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, layout: "old", noWipe: true }), T: 4.2 }),
  ready_old: () => ({ d: makeDeath({ t0: 0, ink: INK.Magenta, killer: { ...KILLER.liam }, layout: "old", noWipe: true }), T: 6.0 }),
  with_loadout: () => ({ d: makeDeath({ t0: 0, ink: INK.Cobalt, killer: { ...KILLER.cosmic }, noWipe: true, bgBlur: 6, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }), T: 3.2 }),
  ingame_new: () => ({ d: makeDeath({ t0: 0, ink: INK.Cobalt, killer: { ...KILLER.cosmic }, noWipe: true, bg: { before: "bg_death.jpg", death: "bg_death.jpg", after: "bg_death.jpg" } }), T: 6.0 }),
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
  if (name !== "parts" && name !== "compare") {
    const d = demo.deaths[0];
    const cur = cursorAt(d.cursor, T);
    if (cur && name === "death") drawCursor(ctx, cur.x, cur.y, d.press != null && Math.abs(T - d.press) < 0.12);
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
