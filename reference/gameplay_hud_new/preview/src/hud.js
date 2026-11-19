// GameplayHUDNew preview: the user's Figma group (Splatoon UI > InkShot > GameplayHUDNew, node 965:1066) built 1:1 at
// 1920x1080 and animated the way the plan proposes (reference/gameplay_hud_new/PLAN.md). Entrances use the game's
// 1/4-speed InkSplat look (TimeScale 4); feedback (switches, ability presses, hits) runs at full speed, as in the live HUD.
// Asks it shows: (1a) the held gun's slot is simply bigger than the others (110 vs 100, as in the Figma; no goo, rim or
// pop, the user's call on 2026-10-16) and its name wears the gun's rarity colour (the hidden Rarities frames: Common /
// Uncommon / Rare / Epic / Legendary); (1b) every ability use starts a 10 s cooldown; (2) every button works. Slime where
// it helps: the liquid cooldown (no splash on use or ready), splatting roster cards, and the Points splats' ink splat on
// load-in and on every score. One scene clock (S.t) drives everything, so
// tools/record.mjs steps it frame by frame: window.__gp.demo(name) then window.__gp.run(t).
import * as K from "./kit.js";

const W = 1920, H = 1080;
const ASSETS = window.GP_ASSETS || null;
const asset = (p) => (ASSETS && ASSETS[p]) || "art/" + p;
const stage = document.getElementById("stage");
const wrap = document.getElementById("stageWrap");
// picture offsets from each Figma node's box (tools/matte_cut.py -> art/offsets.json): [dx, dy, w, h]
const OFF = {
  splat_green: [2.0, 12.33, 101.0, 83.33], splat_pink: [6.0, 12.33, 98.0, 83.33], points_green: [10.67, 3.0, 167.0, 120.33],
  points_pink: [4.67, 4.67, 179.33, 117.0], ring: [-19.0, -19.0, 213.33, 213.33], dmg_arc: [42.0, 3.0, 216.33, 69.67],
  mapcard: [27.0, -2.0, 196.0, 322.67], clock: [-0.67, -2.0, 44.0, 47.0], crosshair: [-1.67, -1.67, 53.33, 53.33],
  icon_kill: [0, 0, 34.33, 33.0], icon_head: [0.67, 0.67, 31.33, 33.33], key_tab: [0, 0, 26.0, 21.33], key_f: [0, 0, 26.0, 27.0],
  key_b: [0, 0, 26.0, 26.0], key_m: [0, 0, 25.0, 27.0],
};

function el(tag, cls, parent, html) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html !== undefined) e.innerHTML = html;
  if (parent) parent.appendChild(e);
  return e;
}
function img(cls, parent, pic, x, y, w, h) {
  const e = el("img", cls, parent); e.src = asset(pic); e.alt = ""; e.draggable = false;
  if (x !== undefined) Object.assign(e.style, { position: "absolute", left: x + "px", top: y + "px", width: w + "px", height: h + "px" });
  return e;
}
const f2 = (v) => v.toFixed(2);
function setT(e, txt) { if (e.textContent !== txt) { e.textContent = txt; e.dataset.t = txt; } }

// ------------------------------------------------------------------------------------------------ data
// The five rarity looks, straight from the hidden Rarities frames (three-stop text gradient + the blurred bar).
const TIERS = {
  Common: { c: ["#ffffff", "#9c9c9c", "#e0e0e0"], ink: "#e6e6e6", glow: "rgba(255,255,255,0.55)" },
  Uncommon: { c: ["#70ff91", "#00bc2c", "#70ff91"], ink: "#3ee866", glow: "rgba(40,230,90,0.6)" },
  Rare: { c: ["#6efff3", "#0095ff", "#6efff3"], ink: "#2cc4ff", glow: "rgba(30,170,255,0.65)" },
  Epic: { c: ["#ff00ee", "#9900ff", "#ff00ee"], ink: "#d21cff", glow: "rgba(200,30,255,0.65)" },
  Legendary: { c: ["#ffea00", "#ff8000", "#ffea00"], ink: "#ffb300", glow: "rgba(255,170,0,0.7)" },
};
const tierGrad = (t, dir = "90deg") => `linear-gradient(${dir}, ${TIERS[t].c[0]}, ${TIERS[t].c[1]}, ${TIERS[t].c[2]})`;
// Left = your team, right = the other team. The preview uses the Figma pair (Green vs Pink).
const TEAMS = [
  { name: "Green", ink: "#a8f21c", g: "linear-gradient(#e1ff98, #afff00, #72cc00)", glow: "rgba(170,255,40,0.75)", cls: "g-green" },
  { name: "Pink", ink: "#ff3fe3", g: "linear-gradient(#ff8af0, #ff47e7, #f603d6)", glow: "rgba(255,60,230,0.75)", cls: "g-pink" },
];
const ROSTER = [
  { name: "LiamBorn", av: "av_Liam.png", team: 0, kills: 7, me: true },
  { name: "cosmicfox", av: "av_cosmicfox.png", team: 0, kills: 9 },
  { name: "levi", av: "av_levi.png", team: 0, kills: 5 },
  { name: "redmoon", av: "av_redmoon.png", team: 0, kills: 4 },
  { name: "wild_spark", av: "av_wild_spark.png", team: 0, kills: 3 },
  { name: "Kelp", av: null, team: 0, kills: 1 },
  { name: "Salty_Alt", av: "av_Salty_Alt.png", team: 1, kills: 8 },
  { name: "Yeti_og", av: "av_Yeti_og.png", team: 1, kills: 6 },
  { name: "matt766", av: "av_matt766.png", team: 1, kills: 6 },
  { name: "rainBanana16", av: "av_rainBanana16.png", team: 1, kills: 4 },
  { name: "theRealSanti", av: "av_theRealSanti.png", team: 1, kills: 2 },
  { name: "Coral", av: null, team: 1, kills: 0 },
];
// Gun slots 1-3 and their rarity (guns have no rarity in the game yet: the Loadout's price tiers, see PLAN D3).
// Slot 1 Primary (AK / Burst Rifle / Shotgun / Sniper), 2 Secondary (Pistol), 3 Utility (Grenade or RPG), as live.
const LOADOUTS = {
  A: [
    { name: "Ink Shotgun", tier: "Rare", pic: "guns/InkShotgun.png" },
    { name: "Ink Pistol", tier: "Common", pic: "guns/InkPistol.png" },
    { name: "Ink RPG", tier: "Legendary", pic: "guns/InkRPG.png" },
  ],
  B: [
    { name: "Ink Sniper", tier: "Epic", pic: "guns/InkSniper.png" },
    { name: "Ink Pistol", tier: "Common", pic: "guns/InkPistol.png" },
    { name: "Ink Grenade", tier: "Common", pic: "guns/InkGrenade.png" },
  ],
  C: [
    { name: "Ink Burst Rifle", tier: "Uncommon", pic: "guns/InkBurstRifle.png" },
    { name: "Ink Pistol", tier: "Common", pic: "guns/InkPistol.png" },
    { name: "Ink Grenade", tier: "Common", pic: "guns/InkGrenade.png" },
  ],
};
// The three ability slots (PLAN D8 ★): X = your Special (Ability 1: Tidal Slam or Ink Tempest, moved off gun slot 4),
// G = the Ink Grenade quick throw (live key), Z = Ability 2 ("Rain Cloud", still SOON in the game). Every use starts a
// 10 s cooldown (ask 1b).
let ABILITIES = [
  { key: "X", name: "Tidal Slam", tier: "Rare", icon: "ability_tidalslam.png" },
  { key: "G", name: "Ink Grenade", tier: "Common", icon: "guns/InkGrenade.png" },
  { key: "Z", name: "Rain Cloud", tier: "Uncommon", icon: "rain_cloud.png", soon: true },
];
const COOLDOWN = 10;
const COINS = { Kill: 5, Headshot: 3, Assist: 3 };
const HEALTH_STOPS = [[0, [226, 40, 66]], [0.2, [244, 78, 52]], [0.4, [255, 150, 44]], [0.6, [250, 214, 64]], [0.8, [154, 251, 74]], [1, [154, 251, 74]]];
const CARD_X = [[208, 316, 424, 532, 640, 748], [1064, 1172, 1280, 1388, 1496, 1604]];
const AB_X = [778, 905, 1032], AB_Y = 911;
const ROW_RIGHT = 1894, ROW_GAP = 18, ROW_BOTTOM = 1021, SIZE_HELD = 110, SIZE_IDLE = 100;

const S = { t: 0, playing: true, speed: 1, recording: false, captions: false, demo: null, demoName: null, bg: "match", interactive: false, endAt: null };
let G; // the match model, rebuilt by resetScene
let timers = [];
const at = (when, fn) => timers.push({ at: when, fn });
function runTimers(t) { timers.sort((a, b) => a.at - b.at); while (timers.length && timers[0].at <= t) timers.shift().fn(t); }

// ------------------------------------------------------------------------------------------------ parts
function ent(t, landAt, preset, ts, sign, slide, from) {
  if (landAt === null || landAt === undefined || t < landAt) return { s: 1, r: 0, a: 0, dx: 0, dy: 0 };
  const l = K.land(t - landAt, preset, ts, sign, from);
  let dx = 0, dy = 0, a = l.a;
  if (slide) {
    const u = K.outCubic(K.clamp((t - landAt) / (slide.dur || 0.4), 0, 1));
    dx = (slide.dx || 0) * (1 - u); dy = (slide.dy || 0) * (1 - u);
    if (slide.fade) a = Math.min(a, K.clamp((t - landAt) / 0.14, 0, 1));
  }
  return { s: l.s, r: l.r, a, dx, dy };
}
class Part {
  constructor(e, x, y, origin) {
    this.e = e; this.x = x; this.y = y;
    e.classList.add("abs");
    e.style.left = x + "px"; e.style.top = y + "px";
    if (origin) e.style.transformOrigin = origin;
    this.landAt = null; this.dryAt = null; this.punchAt = -99; this.extra = null; this.slide = null;
    e.style.opacity = 0;
  }
  land(when, preset = K.Presets.Panel, ts = 4, sign = 1, slide = null, from) { Object.assign(this, { landAt: when, preset, ts, sign, slide, from, dryAt: null }); return this; }
  show() { return this.land(-100, K.Presets.Panel, 1); }
  hide() { this.landAt = null; return this; }
  dry(when, ts = 2) { this.dryAt = when; this.dryTs = ts; return this; }
  punch(when, peak = 1.15, ts = 1) { this.punchAt = when; this.punchPeak = peak; this.punchTs = ts; return this; }
  render(t) {
    if (this.landAt === null || t < this.landAt) { this.e.style.opacity = 0; this.e.style.visibility = "hidden"; return; }
    this.e.style.visibility = "";
    const l = ent(t, this.landAt, this.preset, this.ts, this.sign, this.slide, this.from);
    let { s, r, a, dx, dy } = l;
    if (this.dryAt !== null && t >= this.dryAt) { const d = K.dry(t - this.dryAt, this.dryTs); s *= d.s; a *= d.a; }
    s *= K.punch(t - this.punchAt, this.punchPeak, this.punchTs);
    let sx = 1, sy = 1;
    if (this.extra) { const x = this.extra(t) || {}; dx += x.dx || 0; dy += x.dy || 0; s *= x.s || 1; r += x.r || 0; if (x.a !== undefined) a *= x.a; sx = x.sx || 1; sy = x.sy || 1; }
    this.e.style.opacity = a.toFixed(3);
    this.e.style.transform = `translate(${f2(dx)}px, ${f2(dy)}px) rotate(${f2(r)}deg) scale(${(s * sx).toFixed(4)}, ${(s * sy).toFixed(4)})`;
  }
}

// ------------------------------------------------------------------------------------------------ stage layers
const cam = el("div", "cam", stage);
const bg = el("div", "layer bg", cam);
const vign = el("div", "layer vignette", cam);
const hud = el("div", "layer hud", cam);
const fxBack = el("div", "layer", cam); // splashes that sit behind the slots
hud.before(fxBack);
const fxL = el("div", "layer", cam);
// ---- incoming-damage border: the live Screen.EnemyInkBorder art (the death screen's gooey drip border, white art painted
// in the enemy's ink; your Figma "Ink Border", 162:4600). While you stand or swim in enemy ink it lands from the screen
// edges and stays, breathing, its drips oozing (live since 10-07). New (user, 2026-10-16): every enemy shot that hits you
// splashes the same goo in from the edge it came from, with ink droplets.
const borderL = el("div", "layer", cam);
fxBack.before(borderL);
function borderSet() {
  const e = el("div", "layer", borderL);
  img("", e, "border_body_pink.png", 0, 0, 1920, 1080);
  const drips = img("", e, "border_drips_pink.png", 0, 0, 1920, 1080);
  drips.style.transformOrigin = "50% 11.1%"; // about y 120, where the drips leave the border
  e.style.opacity = 0;
  return { e, drips };
}
const inkB = borderSet(), hitB = borderSet();
const BORDER_HOME = [1.04, 1.07], ENEMY_INK = "#ff47e7";
// the border art's 11 drips (measured from border_drips.png): centre x, tip y, width
const BORDER_DRIPS = [[282, 183, 41], [513, 293, 71], [609, 311, 47], [748, 256, 64], [836, 154, 32], [962, 193, 44], [1210, 203, 56],
  [1304, 199, 35], [1419, 240, 31], [1580, 288, 68], [1768, 200, 35]];
// where drip i's tip is on screen for a given ooze stretch and border scale
function dripTip(i, ooze, sx, sy) {
  const [x, tip] = BORDER_DRIPS[i];
  const y = 120 + (tip - 120) * ooze;
  return [960 + (x - 960) * sx, 540 + (y - 540) * sy];
}
// dropping ink (user, 2026-10-16): a drop stretches off a drip tip (or the goo's inner edge), lets go and falls, stretching
// with speed, then fades. "slide" drops run slowly down the side goo first.
function inkDrop(x, y, size, when, slide) {
  const e = el("div", "idrop", borderL);
  Object.assign(e.style, { left: x.toFixed(1) + "px", top: y.toFixed(1) + "px", width: size.toFixed(1) + "px", height: (size * 1.2).toFixed(1) + "px",
    marginLeft: (-size / 2).toFixed(1) + "px", marginTop: (-size * 0.35).toFixed(1) + "px", opacity: 0 });
  addFx((t) => {
    if (t < when) return true;
    const u = t - when;
    let dy, sxk, syk;
    if (u < 0.16) { const k = u / 0.16; dy = 6 * k; syk = 1 + 0.7 * k; sxk = 1 - 0.15 * k; }
    else {
      const w = u - 0.16, v0 = slide ? 45 : 110, g = slide ? 700 + 2200 * Math.max(0, w - 0.45) : 2400;
      dy = 6 + v0 * w + 0.5 * g * w * w;
      const speed = v0 + g * w;
      syk = 1.1 + Math.min(0.8, speed / 1800); sxk = 0.88;
    }
    const life = slide ? 1.6 : 1.1;
    if (u > life || y + dy > 1140) { e.remove(); return false; }
    const a = Math.min(1, u / 0.05) * (1 - K.clamp((u - life + 0.25) / 0.25, 0, 1));
    e.style.opacity = a.toFixed(3);
    e.style.transform = `translateY(${dy.toFixed(1)}px) scale(${sxk.toFixed(3)}, ${syk.toFixed(3)})`;
    return true;
  });
}
const overL = el("div", "layer", cam);
const cursor = el("div", "cursor", cam, `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L11 24 L16 37 L22 34 L17 22 L28 22 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);
const altChip = el("div", "altchip", stage, `<span class="cap">ALT</span> held · cursor free · click any button`);
const keychip = el("div", "keychip", stage);
const captionE = el("div", "caption", stage);
const endCard = el("div", "endcard", stage, `<div><div class="ec-title"></div><div class="ec-sub"></div><button type="button" class="ec-btn" id="ecReplay">Replay</button></div>`);

// ---- top: bar, pill, clock
const topbar = new Part(el("div", "topbar", hud), 274, 53);
const pill = new Part(el("div", "toppill", hud), 872, 37);
const clockP = new Part(img("clockic", hud, "clock.png"), 906 + OFF.clock[0], 46 + OFF.clock[1]);
const timeE = el("div", "time ot ctr", hud, "1:27");
const timeP = new Part(timeE, 984 - 45, 38);

// ---- roster cards (6 + 6): #1 sits next to the clock on both sides
const cards = [];
function buildCard(p) {
  const c = { p, team: p.team, kills: p.kills, killsShown: p.kills, hp: 1, hpShown: 1, trail: 1, alive: true, killsAt: -99, hitAt: -99, deadAt: -99 };
  const e = el("div", "rcard" + (p.me ? " me" : ""), hud);
  const o = p.team === 0 ? OFF.splat_green : OFF.splat_pink;
  img("splat", e, p.team === 0 ? "splat_green.png" : "splat_pink.png", o[0], o[1], o[2], o[3]);
  const well = el("div", "well", e);
  if (p.av) img("", well, "av/" + p.av); else well.style.background = "transparent", well.style.boxShadow = "none";
  c.rankE = el("div", "rank ot", e, "#1");
  const hb = el("div", "hpb", e);
  c.trailE = el("i", "trail", hb); c.fillE = el("i", "", hb);
  c.killsE = el("div", "kills ot", e, String(p.kills));
  c.xE = el("div", "xmark", e, `<svg viewBox="0 0 48 48" width="48" height="48"><path d="M10 10 L38 38 M38 10 L10 38" stroke="#0a0712" stroke-width="12" stroke-linecap="round"/><path d="M10 10 L38 38 M38 10 L10 38" stroke="#ff4b4b" stroke-width="6" stroke-linecap="round"/></svg>`);
  c.el = e;
  c.part = new Part(e, 0, 10, "50% 36%");
  c.part.extra = (t) => {
    let dy = 0, r = 0;
    if (!c.alive) { const u = K.outCubic(K.clamp((t - c.deadAt) / 0.35, 0, 1)); dy = 5 * u; r = (c.team === 0 ? -7 : 7) * u; }
    return { dy, r, s: K.punch(t - c.killsAt, 1.12, 1) };
  };
  cards.push(c);
  return c;
}
ROSTER.forEach(buildCard);
function rankCards() {
  for (const team of [0, 1]) {
    const list = cards.filter((c) => c.team === team).sort((a, b) => b.kills - a.kills || (a.p.me ? -1 : 1));
    list.forEach((c, i) => { c.rank = i + 1; c.x = CARD_X[team][team === 0 ? 5 - i : i]; });
  }
}

// ---- Points cards, Leading! badge, countdown
// Points splats (Group 492 lime / Group 493 pink, the user's 16 Oct redesign): a jelly splat body, four droplets,
// "Points" (30) and the score (35), both tilted 7 deg toward the clock. The droplets are separate so the ink splat
// (load-in and every score) can throw them out from the middle and let them land on their drawn spots.
const POINT_DROPS = [[64, 133, 15], [0, 87, 15], [129, 125, 23], [189, 55, 15]]; // x, y, size inside the 215x148 group
function buildPoints(team) {
  const left = team === 0;
  const box = left ? [624, 160] : [1052, 160];
  const e = el("div", "pcard", hud);
  img("", e, left ? "points_green_body.png" : "points_pink_body.png", 10.92, -2, 206, 152);
  const drops = POINT_DROPS.map(([x, y, sz]) => {
    const k = sz / 23, d = img("", e, left ? "drop_green.png" : "drop_pink.png", x - k, y - k, 25.33 * k, 25 * k);
    return { e: d, x: x + sz / 2, y: y + sz / 2 };
  });
  const rot = left ? 7 : -7;
  const lc = left ? [111, 48.5] : [111, 47.5], nc = left ? [111.5, 94.5] : [111.5, 95];
  const lbl = el("div", "plbl ot", e, "Points");
  Object.assign(lbl.style, { left: lc[0] - 70 + "px", top: lc[1] - 21 + "px", transform: `rotate(${rot}deg)` });
  const num = el("div", "pnum ot", e, "0");
  Object.assign(num.style, { left: nc[0] - 60 + "px", top: nc[1] - 24 + "px" });
  const part = new Part(e, box[0], box[1]);
  return { e, part, num, rot, team, shown: -1, drops, splatAt: -99, cx: box[0] + 113, cy: box[1] + 72 };
}
// the ink splat on a Points card: it squashes, its droplets fly out and land, and extra ink droplets spray out
function splatPoints(p, t, lands) {
  p.splatAt = t;
  if (!lands) p.part.punch(t, 1.14, 1);
  spray(p.cx, p.cy, 95, TEAMS[p.team].ink, 8, 1.2, t + 0.02, 60 + p.team * 7 + Math.round(t * 10), { Distance: [0.55, 1.05], Size: [10, 18] });
}
const pcards = [buildPoints(0), buildPoints(1)];
function buildLead(side) {
  const e = el("div", "lead", hud);
  const body = el("div", "lbody", e), txt = el("div", "ltxt ot", e, "Leading!");
  const rot = side === 0 ? -13 : 13;
  body.style.transform = txt.style.transform = `rotate(${rot}deg)`;
  const part = new Part(e, side === 0 ? 24 : 1920 - 24 - 184, 29);
  return { e, body, part, side };
}
const leads = [buildLead(0), buildLead(1)];
const cdnE = el("div", "cdn", hud);
const cdnRing = img("", cdnE, "ring.png"); // green in the Figma still; red (the clock's colour) while the countdown runs
const cdnNum = el("div", "big ot", cdnE, "10");
const cdn = new Part(cdnE, 872, 136);

// ---- call-out, incoming-shot arc, crosshair
const callE = el("div", "callout", hud, `<span class="team"></span><span class="rest"></span>`);
const callTeam = callE.children[0], callRest = callE.children[1];
callE.classList.add("abs"); callE.style.top = "306px"; callE.style.opacity = 0;
const arcE = img("abs", hud, "dmg_arc.png", 810 + OFF.dmg_arc[0], 435 + OFF.dmg_arc[1], OFF.dmg_arc[2], OFF.dmg_arc[3]);
arcE.style.transformOrigin = `${960 - (810 + OFF.dmg_arc[0])}px ${540 - (435 + OFF.dmg_arc[1])}px`; arcE.style.opacity = 0;
// crosshair: the game's LIVE per-gun CrosshairRig + its ink gauge (window.Xhair, src/xhair.js), replacing the Figma ring
// (the user's call, 2026-10-16). It is drawn on a small canvas at 3x so the zoomed demos stay sharp. On your hits the
// whole rig takes the hit's colour: white = a regular hit, yellow = a headshot / critical, red = the splat.
const XH = window.Xhair;
const XH_STYLE = { "Ink AK": "Rifle", "Ink Burst Rifle": "Rifle", "Ink Pistol": "Pistol", "Ink Sniper": "Sniper", "Ink RPG": "Explosive", "Ink Shotgun": "Shotgun" };
const xhStyle = (gun) => XH_STYLE[gun.name] || "Rifle"; // not listed (the grenade): CrosshairConfig.Default
const XH_BOX = 400, XH_RES = 3;
const crossE = el("canvas", "", hud);
crossE.width = crossE.height = XH_BOX * XH_RES;
Object.assign(crossE.style, { width: XH_BOX + "px", height: XH_BOX + "px" });
const crossCtx = crossE.getContext("2d");
const crossP = new Part(crossE, 960 - XH_BOX / 2, 540 - XH_BOX / 2);
let xh = null; // the rig's simulation, rebuilt with each scene
const HIT_LOOK = { hit: { c: [255, 255, 255], hold: 0.1, fade: 0.15, prio: 1, tick: "hit" }, crit: { c: [255, 210, 63], hold: 0.25, fade: 0.2, prio: 2, tick: "head" },
  kill: { c: [255, 59, 59], hold: 0.45, fade: 0.25, prio: 3, tick: "kill" } };

// ---- coins feed
const xpBox = el("div", "abs", hud); Object.assign(xpBox.style, { left: 0, top: 0, width: "1920px", height: "1080px" });

// ---- kill feed: the game's live feed (dark 380 x 48 pills: killer · white gun sketch · victim, names in team inks,
// newest on top, up to 5, sliding in from the right), moved under the pink roster (D15). Colours (user, 2026-10-16):
// every row that isn't about you, teammates included, keeps the normal dark pill; YOUR splat is a gold pill and YOUR
// elimination a red one (D25).
const FEED_X = 1508, FEED_Y = 176, FEED_STEP = 56, FEED_MAX = 5, FEED_LIFE = 8;
const feedBox = el("div", "abs", hud); Object.assign(feedBox.style, { left: 0, top: 0, width: "1920px", height: "1080px" });
const GUN_PIC = { "Ink AK": "guns/InkAK.png", "Ink Burst Rifle": "guns/InkBurstRifle.png", "Ink Shotgun": "guns/InkShotgun.png", "Ink Sniper": "guns/InkSniper.png",
  "Ink RPG": "guns/InkRPG.png", "Ink Pistol": "guns/InkPistol.png", "Ink Grenade": "guns/InkGrenade.png" };
function addFeed(by, victim, gun, t) {
  const kb = cards.find((c) => c.p.name === by), kv = cards.find((c) => c.p.name === victim);
  const kind = kb && kb.p.me ? "mine" : kv && kv.p.me ? "died" : "normal";
  const e = el("div", "feedrow abs " + kind, feedBox);
  // a long name scales its text down to fit, as the live feed's _fitFeed does
  const nm = (c, name) => { const n = el("span", "fn ot", e, name); n.style.fontSize = Math.min(23, 245 / Math.max(1, name.length)).toFixed(1) + "px"; if (kind === "normal" && c) n.style.color = TEAMS[c.team].ink; return n; };
  nm(kb, by);
  img("fg", e, GUN_PIC[gun] || "guns/InkAK.png");
  nm(kv, victim);
  e.style.left = FEED_X + "px";
  G.feed.unshift({ e, at: t, y: new K.Spring(FEED_Y, 320, 34), kind });
}

// ---- MAP card + HP bar
const mapE = el("div", "mapcard", hud);
img("", mapE, "mapcard.png");
mapE.insertAdjacentHTML("beforeend", `<svg viewBox="0 0 177 284"><defs><clipPath id="mclip"><rect x="2" y="2" width="173" height="280" rx="12"/></clipPath></defs>
<g clip-path="url(#mclip)" opacity="0.92">
<g fill="none" stroke="rgba(255,255,255,0.55)" stroke-width="3" stroke-linejoin="round"><path d="M28 30 H150 V112 H118 V170 H150 V254 H28 V170 H60 V112 H28 Z"/><path d="M60 112 H118 M60 170 H118"/></g>
<circle cx="58" cy="226" r="20" fill="#afff00" opacity="0.55"/><circle cx="92" cy="240" r="14" fill="#afff00" opacity="0.5"/><circle cx="72" cy="196" r="11" fill="#afff00" opacity="0.45"/>
<circle cx="118" cy="56" r="20" fill="#ff47e7" opacity="0.55"/><circle cx="86" cy="44" r="13" fill="#ff47e7" opacity="0.5"/><circle cx="106" cy="86" r="10" fill="#ff47e7" opacity="0.45"/>
<rect x="80" y="134" width="18" height="18" rx="3" fill="rgba(255,255,255,0.35)"/>
<g id="mflag" transform="translate(132 40)"><path d="M0 18 V0 L14 5 L0 10" fill="#ff47e7" stroke="#0a0712" stroke-width="2" stroke-linejoin="round"/></g>
<g id="mme" transform="translate(88 214)"><path d="M0 -11 L8 8 L0 4 L-8 8 Z" fill="#fff" stroke="#0a0712" stroke-width="2.5" stroke-linejoin="round"/></g></g></svg>`);
const mapP = new Part(mapE, 28 + OFF.mapcard[0], 639 + OFF.mapcard[1], "50% 100%");
const hpE = el("div", "hp", hud);
const hpTrail = el("i", "trail", hpE), hpFill = el("i", "fill", hpE);
const hpTxt = el("div", "hptxt", hpE, "200/200");
const hpP = new Part(hpE, 28, 971, "0% 50%");

// ---- ability slots
const aslots = AB_X.map((x, i) => {
  const e = el("div", "aslot", hud);
  el("div", "base", e);
  const icon = img("icon", e, ABILITIES[i].icon);
  const cd = el("div", "cd", el("div", "clip", e), `<svg viewBox="0 0 110 10" preserveAspectRatio="none"><path fill="#121214"/></svg><i></i><i></i><i></i>`);
  const num = el("div", "num ot", e, "");
  const key = el("div", "key ot", e, ABILITIES[i].key);
  const name = el("div", "aname", e, ABILITIES[i].name);
  const shine = el("div", "shine", e);
  const part = new Part(e, x, AB_Y);
  return { e, icon, cd, wave: cd.querySelector("path"), bubs: [...cd.querySelectorAll("i")], num, key, name, shine, part, x };
});

// ---- gun slots, gun name
const wslots = [0, 1, 2].map((i) => {
  const e = el("div", "wslot abs", hud);
  el("div", "base", e);
  const gun = img("gun", e, LOADOUTS.A[i].pic);
  const num = el("div", "wnum ot", null, String(i + 1)); // added to the numbers layer above all slots (below)
  // the held slot just grows to 110 and back (critically damped: no overshoot, no squash)
  return { e, gun, num, size: new K.Spring(SIZE_IDLE, 420, 41), pic: null };
});
// the slot numbers sit on their own layer above every slot, so they are always in front of the oversized guns (user, 2026-10-16)
const wnumBox = el("div", "abs", hud); Object.assign(wnumBox.style, { left: 0, top: 0, width: "1920px", height: "1080px", pointerEvents: "none" });
wslots.forEach((w) => wnumBox.appendChild(w.num));
const wnameBox = el("div", "abs", hud); Object.assign(wnameBox.style, { left: 0, top: 0, width: "1920px", height: "1080px" });
function buildName() {
  const e = el("div", "wname abs", wnameBox, `<span class="nm"><span class="bar"></span><span class="tx"></span><span class="gl"></span></span>`);
  e.style.left = 1537 - 520 + "px"; e.style.top = "989.5px"; e.style.transformOrigin = "100% 50%";
  return { e, nm: e.querySelector(".nm"), bar: e.querySelector(".bar"), tx: e.querySelector(".tx") };
}
const nameNow = buildName(), nameOld = buildName();


// ---- key hints (labels right-aligned to their caps) + version line
const KEYHINTS = [
  { id: "board", label: "Score", cap: "key_tab", x: 1578, y: 1035 },
  { id: "melee", label: "Melee", cap: "key_f", x: 1678, y: 1031 },
  { id: "emote", label: "Emote", alt: "Drop", cap: "key_b", x: 1769, y: 1032 },
  { id: "menu", label: "Menu", cap: "css:K", x: 1868, y: 1032 },
];
const keys = KEYHINTS.map((k) => {
  const lbl = el("div", "khl", hud, k.label);
  const lp = new Part(lbl, k.x - 8 - 60, 1036, "100% 50%");
  const w = el("div", "kcapw", hud);
  if (k.cap.startsWith("css:")) {
    Object.assign(w.style, { width: "25px", height: "26px", borderRadius: "6px", boxSizing: "border-box", border: "2px solid rgba(255,255,255,0.78)",
      background: "linear-gradient(rgba(255,255,255,0.2), rgba(255,255,255,0.04))", boxShadow: "0 2px 3px rgba(0,0,0,0.35)" });
    el("div", "cl", w, k.cap.slice(4));
  } else img("kcap", w, k.cap + ".png", 0, 0, OFF[k.cap][2], OFF[k.cap][3]).style.position = "relative";
  const cp = new Part(w, k.x, k.y, "50% 80%");
  return { ...k, lbl, lp, w, cp, pressAt: -99, hoverAt: -99 };
});
const versionP = new Part(el("div", "version", hud, "v12544 (BETA) • United States • 31ms"), 959 - 260, 1043);

// ---- overlays for the live screens the buttons open
const board = el("div", "ghost", overL, "Leaderboard + Quests<small>the live LeaderboardQuestsScreen (while TAB is held; a click toggles it)</small>");
Object.assign(board.style, { left: "460px", top: "190px", width: "1000px", height: "560px" });
const settingsBox = el("div", "ghost", overL, "Settings<small>the live InkShot Settings panel (K, or the Menu hint)</small>");
Object.assign(settingsBox.style, { left: "560px", top: "220px", width: "800px", height: "520px" });
const mapBox = el("div", "ghost", overL, "Stage map<small>the live StageMapScreen (while M is held)</small>");
Object.assign(mapBox.style, { left: "420px", top: "160px", width: "1080px", height: "640px" });
const wheel = el("div", "wheel", overL);
const EMOTES = ["Wave", "Cheer", "Dance", "Point", "Laugh", "Salute"];
const wheelOpts = EMOTES.map((n, i) => {
  const a = -Math.PI / 2 + (i / EMOTES.length) * Math.PI * 2;
  const o = el("div", "opt", wheel, n);
  o.style.left = 200 + Math.cos(a) * 140 + "px"; o.style.top = 200 + Math.sin(a) * 140 + "px";
  return o;
});
el("div", "mid", wheel, "Emote");

// ------------------------------------------------------------------------------------------------ fx
let fx = [];
function addFx(render) { fx.push({ render }); }
function stepFx(t) { const list = fx; fx = []; const keep = list.filter((f) => f.render(t)); fx = keep.concat(fx); }
// droplets thrown from (x, y) (InkSplat.drops / drop)
function spray(x, y, radius, color, count, ts, when, seed, opts = {}) {
  const list = K.drops(count, opts, seed);
  const els = list.map(() => { const d = el("div", "drop", opts.back ? fxBack : fxL); d.style.setProperty("--c", color); d.style.opacity = 0; return d; });
  addFx((t) => {
    if (t < when) return true;
    let alive = false;
    list.forEach((d, i) => {
      const r = K.drop(t - when, d, radius, opts, ts);
      const e = els[i];
      if (!r) { e.style.opacity = 0; return; }
      alive = true;
      e.style.opacity = r.a.toFixed(3);
      e.style.width = f2(r.w) + "px"; e.style.height = f2(r.h) + "px";
      e.style.transform = `translate(${f2(x + r.x - r.w / 2)}px, ${f2(y + r.y - r.h / 2)}px) rotate(${f2(r.rot)}deg)`;
    });
    const done = t - when > K.dropEnd(ts) + 0.2;
    if (done) els.forEach((e) => e.remove());
    return !done || alive;
  });
}
// a slime blob that splats out and fades (behind the slots)
function blob(x, y, r, color, when, opts = {}) {
  const s = opts.seed || 1;
  const svg = el("div", "fxsvg", opts.front ? fxL : fxBack, `<svg width="${r * 3}" height="${r * 3}" viewBox="${-r * 1.5} ${-r * 1.5} ${r * 3} ${r * 3}" style="overflow:visible">
    <path d="${K.blobPath(r, s, opts.bumps || 7, opts.wob || 0.18)}" fill="${color}" stroke="#0a0712" stroke-width="${opts.stroke ?? 3}"/>
    <ellipse cx="${-r * 0.3}" cy="${-r * 0.38}" rx="${r * 0.28}" ry="${r * 0.13}" fill="rgba(255,255,255,0.55)" transform="rotate(-24)"/></svg>`);
  svg.style.opacity = 0;
  const peak = opts.alpha ?? 0.85, dur = opts.dur ?? 0.55, sy = opts.sy || 1;
  addFx((t) => {
    if (t < when) return true;
    const u = t - when;
    if (u > dur) { svg.remove(); return false; }
    const g = u < 0.1 ? K.lerp(0.25, 1.08, K.outQuart(u / 0.1)) : K.lerp(1.08, 1.0, K.outCubic(K.clamp((u - 0.1) / 0.15, 0, 1)));
    const a = u < 0.04 ? u / 0.04 : 1 - K.clamp((u - dur * 0.45) / (dur * 0.55), 0, 1);
    svg.style.opacity = (peak * a).toFixed(3);
    svg.style.transform = `translate(${f2(x - r * 1.5)}px, ${f2(y - r * 1.5)}px) scale(${(g).toFixed(3)}, ${(g * sy).toFixed(3)})`;
    return true;
  });
}
// an ink ring that pops out and fades (InkSplat.burst)
function inkRing(x, y, size, color, when, ts = 1, width = 6) {
  const e = el("div", "ringfx", fxL);
  Object.assign(e.style, { width: size + "px", height: size + "px", left: x - size / 2 + "px", top: y - size / 2 + "px", border: `${width}px solid ${color}`, opacity: 0 });
  addFx((t) => {
    if (t < when) return true;
    const b = K.burst(t - when, ts);
    if (t - when > 0.4 * ts + 0.05) { e.remove(); return false; }
    e.style.opacity = b.a.toFixed(3); e.style.transform = `scale(${b.s.toFixed(3)})`;
    return true;
  });
}
// quick melee: an ink smack in front of the crosshair
function smack(when, color) {
  const e = el("div", "smack", fxL, `<svg width="300" height="200" viewBox="-150 -100 300 200"><path d="M-110 30 Q0 -90 110 30 Q0 -40 -110 30 Z" fill="${color}" stroke="#0a0712" stroke-width="4"/></svg>`);
  e.style.left = "810px"; e.style.top = "400px"; e.style.opacity = 0;
  addFx((t) => {
    if (t < when) return true;
    const u = t - when;
    if (u > 0.4) { e.remove(); return false; }
    e.style.opacity = (1 - u / 0.4).toFixed(3);
    e.style.transform = `rotate(${f2(-30 + 80 * K.outCubic(u / 0.25))}deg) scale(${(0.7 + 0.5 * K.outCubic(u / 0.4)).toFixed(3)})`;
    return true;
  });
  spray(960, 470, 70, color, 6, 1, when + 0.05, 77, { Direction: -Math.PI / 2, Arc: 2.4 });
}

// ------------------------------------------------------------------------------------------------ the model
function newGame(opts = {}) {
  G = {
    introAt: null, hp: 200, hpShown: 200, trail: 200, lastHitAt: -99, healFrom: null,
    slot: opts.slot ?? 0, equipAt: -99, loadout: LOADOUTS[opts.loadout || "A"], prevName: null,
    ab: ABILITIES.map((a) => ({ ...a, cdEnd: -99, usedAt: -99, deniedAt: -99, readyAt: -99, pressAt: -99, numShown: 0, numAt: -99, fired: true })),
    points: opts.points ? opts.points.slice() : [75, 70], pointsAt: [-99, -99], lead: 0, leadAt: -99, leadPrev: 0,
    timeLeft: opts.time ?? 87, lastSec: null, secAt: -99, cdnStart: -99, cdnEnd: -99,
    call: null, arc: null, xp: [],
    board: false, settings: false, settingsAt: -99, emote: false, emoteAt: -99, emotePick: -1, mapHeld: false, mapAt: -99,
    carrying: false, carryAt: -99, alt: false, keyAt: -99, keyText: "", hitKind: null, hitAt: -99, feed: [],
    inInk: false, inkAt: -99, inkOutFrom: 0, inkAlpha: 0, splash: null, dripAt: -99, dropRng: K.rng(11),
    // the crosshair rig's inputs (the live ReticleState / movement), the ink refill and the refill bubbles
    xin: { spread: 0, squid: false, swim: 0, lateral: 0, charge: 0, zoom: 0, inkMode: !!opts.inkMode, ink: 1 },
    chargeRate: 0, lastFireAt: -99, bubbles: [], bubbleAt: -99, bubRng: K.rng(7),
  };
  cards.forEach((c) => { c.kills = c.killsShown = c.p.kills; c.hp = c.hpShown = c.trail = 1; c.alive = true; c.el.classList.remove("dead"); c.xE.style.opacity = 0; c.killsAt = -99; });
  rankCards();
}
function resetScene(opts = {}) {
  timers = []; fx.forEach((f) => f.render(1e9)); fx = []; fxL.innerHTML = ""; fxBack.innerHTML = ""; xpBox.innerHTML = ""; feedBox.innerHTML = "";
  S.t = 0; S.endAt = null; S.demoName = opts.demo || null;
  S.demo = opts.demo ? DEMOS[opts.demo]() : null;
  endCard.classList.remove("on");
  newGame(opts);
  if (opts.figma) { // the Figma frame's own values: slot 3 held, cooldowns 7 / 10 / 4, 75 vs 70, 1:27
    G.slot = 2; G.loadout = [LOADOUTS.A[0], LOADOUTS.A[1], { name: "Assassin's Talon", tier: "Legendary", pic: "guns/InkRPG.png" }];
    G.ab[0].cdEnd = 7; G.ab[1].cdEnd = 10; G.ab[2].cdEnd = 4; G.ab.forEach((a) => { a.usedAt = a.cdEnd - COOLDOWN; a.fired = false; });
    G.freezeT = true; G.showCdn = true;
  }
  wslots.forEach((w, i) => { w.size.set(i === G.slot ? SIZE_HELD : SIZE_IDLE); w.pic = null; });
  xh = XH ? XH.create({ style: opts.xstyle || xhStyle(G.loadout[G.slot]), mag: 12, ink: [168, 242, 28] }) : null;
  bg.className = "layer bg" + (S.bg === "figma" ? " figma" : "");
  bg.style.backgroundImage = `url(${asset(S.bg === "figma" ? "bg_figma.jpg" : S.bg === "arena2" ? "bg_arena2.jpg" : "bg_arena1.jpg")})`;
  if (opts.introAt !== undefined) intro(opts.introAt); else restAll();
  cur = { x: 1180, y: 760, from: null, to: null, at: 0, dur: 0.32, clickAt: -9 };
}
const statics = () => [topbar, pill, clockP, timeP, ...pcards.map((p) => p.part), cdn, crossP, mapP, hpP, ...aslots.map((a) => a.part), ...keys.flatMap((k) => [k.lp, k.cp]), versionP];
function restAll() {
  for (const p of statics()) p.show();
  cards.forEach((c) => c.part.show());
  leads[G.lead].part.show(); leads[1 - G.lead].part.hide();
  G.wIntro = -100;
  G.nameAt = -100;
}
function intro(t0) {
  G.introAt = t0;
  for (const p of statics()) p.hide();
  cards.forEach((c) => c.part.hide());
  leads.forEach((l) => l.part.hide());
  const P = K.Presets;
  topbar.land(t0, P.Wipe, 4, 1, null, 0.4); pill.land(t0 + 0.05, P.Stamp, 4); clockP.land(t0 + 0.2, P.Splat, 3); timeP.land(t0 + 0.24, P.Stamp, 3);
  const order = [0, 1, 2, 3, 4, 5];
  for (const team of [0, 1]) for (const i of order) {
    const c = cards.find((k) => k.team === team && k.rank === i + 1);
    const when = t0 + 0.18 + i * 0.07;
    c.part.land(when, P.Splat, 4, team === 0 ? 1 : -1);
    at(when + 0.12, () => spray(c.x + 54, 64, 40, TEAMS[team].ink, 4, 2, when + 0.12, 11 + i * 7 + team * 3, { Distance: [0.3, 0.7], Size: [8, 14] }));
  }
  pcards[0].part.land(t0 + 0.75, P.Splat, 3, 1, { dx: -90, dy: 0, dur: 0.35 });
  pcards[1].part.land(t0 + 0.8, P.Splat, 3, -1, { dx: 90, dy: 0, dur: 0.35 });
  at(t0 + 0.95, () => splatPoints(pcards[0], t0 + 0.95, true));
  at(t0 + 1.0, () => splatPoints(pcards[1], t0 + 1.0, true));
  leads[G.lead].part.land(t0 + 1.05, P.Splat, 3, -1);
  crossP.land(t0 + 0.3, P.Dot, 2);
  mapP.land(t0 + 1.1, P.Panel, 3, 1, { dx: 0, dy: 60, dur: 0.45 });
  hpP.land(t0 + 1.2, P.Panel, 2, 1, { dx: -40, dy: 0, dur: 0.3, fade: true });
  G.healFrom = { at: t0 + 1.3, from: 0 }; G.hpShown = 0; G.trail = 0;
  aslots.forEach((a, i) => a.part.land(t0 + 1.45 + i * 0.09, P.Stamp, 2.5));
  G.wIntro = t0 + 1.75; G.nameAt = t0 + 2.2; G.prevName = null;
  keys.forEach((k, i) => { k.lp.land(t0 + 2.35 + i * 0.05, P.Panel, 1.5, 1, { dx: 30, dy: 0, dur: 0.3, fade: true }); k.cp.land(t0 + 2.38 + i * 0.05, P.Dot, 2); });
  versionP.land(t0 + 2.6, P.Panel, 1.5, 1, { dx: 0, dy: 14, dur: 0.3, fade: true });
}

// ------------------------------------------------------------------------------------------------ actions
function act(a) {
  const t = S.t;
  switch (a.kind) {
    case "slot": {
      const i = a.i;
      G.keyAt = t; G.keyText = a.key || String(i + 1);
      if (i === G.slot) return;
      G.prevName = { ...G.loadout[G.slot] }; G.slot = i; G.equipAt = t; G.nameAt = t;
      if (xh && xhStyle(G.loadout[i]) !== xh.S.style) xh.event({ type: "switch", style: xhStyle(G.loadout[i]) });
      break;
    }
    case "loadout": { // a new loadout on respawn: the pictures change, slot 1 is held
      G.prevName = { ...G.loadout[G.slot] };
      G.loadout = LOADOUTS[a.name]; G.slot = 0; G.nameAt = t; G.equipAt = t;
      if (xh && xhStyle(G.loadout[0]) !== xh.S.style) xh.event({ type: "switch", style: xhStyle(G.loadout[0]) });
      break;
    }
    case "ability": {
      const ab = G.ab[a.i];
      G.keyAt = t; G.keyText = ab.key;
      ab.pressAt = t;
      if (ab.soon || t < ab.cdEnd) { ab.deniedAt = t; return; }
      ab.usedAt = t; ab.cdEnd = t + COOLDOWN; ab.fired = false; // no splash (the user's call): the liquid fill is the feedback
      break;
    }
    case "damage": {
      G.hp = Math.max(1, G.hp - a.n); G.lastHitAt = t; G.arc = { angle: a.angle ?? 0, at: t };
      { // the goo splashes in from the edge the shot came from, with droplets thrown inward
        const th = ((a.angle ?? 0) * Math.PI) / 180, dx = Math.sin(th), dy = -Math.cos(th);
        const k = Math.min(1100 / Math.max(Math.abs(dx), 1e-3), 640 / Math.max(Math.abs(dy), 1e-3));
        const px = K.clamp(960 + dx * k, 0, 1920), py = K.clamp(540 + dy * k, 0, 1080);
        G.splash = { at: t, n: a.n, px, py };
        const R = G.dropRng, n = 3 + Math.round(Math.min(3, a.n / 25));
        for (let j = 0; j < n; j++) {
          const when = t + 0.08 + j * 0.07 + R() * 0.05, size = 14 + R() * 14;
          if (px >= 1900) inkDrop(1846 - R() * 60, K.clamp(py + (R() - 0.5) * 320, 170, 880), size, when, true); // runs down the right goo
          else if (px <= 20) inkDrop(74 + R() * 60, K.clamp(py + (R() - 0.5) * 320, 170, 880), size, when, true); // the left goo
          else if (py <= 20) { // from the top drips nearest the hit
            const near = BORDER_DRIPS.map((d, i) => [Math.abs(d[0] - px) + R() * 120, i]).sort((p, q) => p[0] - q[0])[j % 4][1];
            const [tx, ty] = dripTip(near, 1.25, BORDER_HOME[0], BORDER_HOME[1]);
            inkDrop(tx, ty, BORDER_DRIPS[near][2] * 0.5, when, false);
          } else inkDrop(K.clamp(px + (R() - 0.5) * 600, 120, 1800), 960 + R() * 30, size, when, false); // off the bottom goo
        }
        spray(px, py, 160, ENEMY_INK, 8, 1, t, 300 + Math.round(t * 7), { Direction: Math.atan2(-dy, -dx), Arc: 1.5, Distance: [0.35, 1.0], Size: [16, 30], back: true });
      }
      break;
    }
    case "heal": G.healFrom = { at: t, from: G.hp }; G.hp = 200; break;
    case "xstyle": if (xh && xh.S.style !== a.style) xh.event({ type: "switch", style: a.style }); break;
    case "xfire": // you fire: the rig kicks, the bloom opens, the ink bar drains; the sniper's charge resets
      if (xh) xh.event({ type: "shot" });
      G.xin.spread += a.spread || 0; G.lastFireAt = t;
      if (G.xin.inkMode) G.xin.ink = Math.max(0, G.xin.ink - (a.cost || 0.05));
      if (xh && xh.S.style === "Sniper") { G.xin.charge = 0; G.chargeRate = 0; }
      break;
    case "xset": Object.assign(G.xin, a.set || {}); if (a.chargeRate !== undefined) G.chargeRate = a.chargeRate; break;
    case "xreload": if (xh) xh.event({ type: "reload", dur: a.dur || 1 }); break;
    case "shot": { // one of your shots lands: the crosshair takes the hit's colour (a stronger look is never cut short by a weaker one)
      const cur = G.hitKind && HIT_LOOK[G.hitKind], nw = HIT_LOOK[a.hit];
      if (!cur || t - G.hitAt > cur.hold || nw.prio >= cur.prio) { G.hitKind = a.hit; G.hitAt = t; }
      if (xh) { if (a.hit !== "kill") xh.event({ type: "shot" }); xh.event({ type: "hit", kind: nw.tick }); } // kick + the live tick marks
      break;
    }
    case "kill": { // you splat someone: the crosshair flashes red, coins lines, your card +1, their card greys, your team scores
      act({ kind: "shot", hit: "kill" });
      const victim = cards.find((c) => c.p.name === a.victim);
      const me = cards.find((c) => c.p.me);
      if (victim) { victim.alive = false; victim.deadAt = t; victim.el.classList.add("dead"); victim.hp = 0; }
      me.kills += 1; me.killsAt = t;
      addFeed(me.p.name, a.victim, a.gun || G.loadout[G.slot].name, t);
      addXp("Kill", t);
      if (a.headshot) addXp("Headshot", t + 0.18);
      if (a.points) at(t + 0.3, () => act({ kind: "score", team: 0, n: a.points }));
      break;
    }
    case "splat": { // someone else's splat (or yours being splatted): a feed row, the victim's card greys, the killer's kills +1
      const kb = cards.find((c) => c.p.name === a.by), kv = cards.find((c) => c.p.name === a.victim);
      if (kv) { kv.alive = false; kv.deadAt = t; kv.el.classList.add("dead"); kv.hp = 0; }
      if (kb) { kb.kills += 1; kb.killsAt = t; }
      addFeed(a.by, a.victim, a.gun, t);
      break;
    }
    case "respawnCard": { const c = cards.find((k) => k.p.name === a.name); if (c) { c.alive = true; c.hp = 1; c.el.classList.remove("dead"); c.part.land(t, K.Presets.Splat, 3); } break; }
    case "hitCard": { const c = cards.find((k) => k.p.name === a.name); if (c) { c.hp = Math.max(0.05, c.hp - a.f); c.hitAt = t; } break; }
    case "score": {
      G.points[a.team] += a.n; G.pointsAt[a.team] = t;
      const p = pcards[a.team];
      splatPoints(p, t, false); // the ink splat on every score (the user's call, 16 Oct)
      const lead = G.points[0] === G.points[1] ? G.lead : G.points[0] > G.points[1] ? 0 : 1;
      if (lead !== G.lead) setLead(lead, t + 0.15);
      break;
    }
    case "call": G.call = { team: a.team, rest: a.rest, at: t, hold: a.hold ?? 2.6 }; {
      const tx = 960 - 175;
      blob(tx + 40, 356, 70, TEAMS[a.team].ink, t, { seed: 9, alpha: 0.42, dur: 0.9, front: false, sy: 0.55, stroke: 0, bumps: 9 });
      spray(tx + 40, 356, 80, TEAMS[a.team].ink, 7, 1, t + 0.03, 91, { Distance: [0.6, 1.2], Size: [10, 18] });
    } break;
    case "time": G.timeLeft = a.v; break;
    case "enemyInk": if (a.on !== G.inInk) { G.inkOutFrom = G.inkAlpha; G.inInk = a.on; G.inkAt = t; } break;
    case "unlock": { const ab = G.ab[a.i]; ab.soon = false; ab.readyAt = t; break; }
    case "board": G.keyAt = t; G.keyText = "TAB"; keyPress("board", t); G.board = a.hold === undefined ? !G.board : a.hold; break;
    case "melee": G.keyAt = t; G.keyText = "F"; keyPress("melee", t); smack(t, TEAMS[0].ink); break;
    case "emote": G.keyAt = t; G.keyText = "B"; keyPress("emote", t);
      if (G.carrying) { G.carrying = false; G.carryAt = t; act({ kind: "call", team: 0, rest: "You dropped the flag", hold: 1.6, word: "" }); return; }
      G.emote = !G.emote; G.emoteAt = t; G.emotePick = -1; break;
    case "emotePick": G.emotePick = a.i; at(t + 0.45, () => { G.emote = false; G.emoteAt = S.t; }); break;
    case "menu": G.keyAt = t; G.keyText = "K"; keyPress("menu", t); G.settings = !G.settings; G.settingsAt = t; break;
    case "map": G.keyAt = t; G.keyText = "M"; G.mapHeld = a.hold; G.mapAt = t; mapP.punch(t, 1.06, 1); break;
    case "carry": G.carrying = a.on; G.carryAt = t; break;
  }
}
function keyPress(id, t) { const k = keys.find((x) => x.id === id); if (k) k.pressAt = t; }
function setLead(team, t) {
  G.leadPrev = G.lead; G.lead = team; G.leadAt = t;
  leads[1 - team].part.dry(t, 1.2);
  leads[team].part.land(t + 0.12, K.Presets.Splat, 3, team === 0 ? -1 : 1);
  const lx = team === 0 ? 116 : 1804;
  at(t + 0.2, () => spray(lx, 78, 80, TEAMS[team].ink, 7, 1.2, t + 0.2, 70 + team, { Distance: [0.5, 1.0] }));
}
let xpSeq = 0;
function addXp(reason, when) {
  at(when, () => {
    const e = el("div", "abs", xpBox);
    Object.assign(e.style, { left: "560px", top: "0px", width: "800px", height: "34px", display: "flex", justifyContent: "center" });
    const line = el("div", "xpl", e);
    img("", line, reason === "Headshot" ? "icon_head.png" : "icon_kill.png");
    el("span", "t", line, `[+${COINS[reason]} Coins] ${reason}`);
    G.xp.push({ e, at: when, y: new K.Spring(900, 260, 26), seq: xpSeq++ });
  });
}

// ------------------------------------------------------------------------------------------------ render
const fmtTime = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; };
function healthRGB(f) {
  for (let i = 1; i < HEALTH_STOPS.length; i++) {
    const [a, ca] = HEALTH_STOPS[i - 1], [b, cb] = HEALTH_STOPS[i];
    if (f <= b) { const u = (f - a) / (b - a); return ca.map((v, k) => Math.round(K.lerp(v, cb[k], u))); }
  }
  return HEALTH_STOPS[HEALTH_STOPS.length - 1][1];
}
function slotX(i) { // the row keeps its right edge at 1894 and 18 px gaps; sizes come from the springs
  let x = ROW_RIGHT;
  for (let k = 2; k >= i; k--) { x -= wslots[k].size.x; if (k > i) x -= ROW_GAP; }
  return x;
}

function renderTop(t, dt) {
  if (!G.freezeT && G.timeLeft > 0) G.timeLeft = Math.max(0, G.timeLeft - dt);
  const tl = G.timeLeft;
  setT(timeE, fmtTime(tl));
  timeE.classList.toggle("warm", tl <= 60 && tl > 10);
  timeE.classList.toggle("hot", tl <= 10);
  const sec = Math.ceil(tl - 1e-6);
  if (G.lastSec !== null && sec !== G.lastSec && tl <= 10) G.secAt = t;
  G.lastSec = sec;
  timeP.extra = () => ({ s: K.punch(t - G.secAt, 1.18, 1) });
  for (const p of statics()) p.render(t);
  // roster
  for (const c of cards) {
    c.part.e.style.left = c.x + "px";
    setT(c.rankE, "#" + c.rank);
    if (c.killsShown !== c.kills) { c.killsShown = c.kills; setT(c.killsE, String(c.kills)); }
    c.hpShown += (c.hp - c.hpShown) * (1 - Math.exp(-dt * 18));
    if (t - c.hitAt > 0.35) c.trail += (c.hpShown - c.trail) * (1 - Math.exp(-dt * 6)); else c.trail = Math.max(c.trail, c.hpShown);
    c.fillE.style.width = (c.hpShown * 100).toFixed(2) + "%"; c.trailE.style.width = (c.trail * 100).toFixed(2) + "%";
    c.xE.style.opacity = c.alive ? 0 : K.clamp((t - c.deadAt) / 0.2, 0, 1).toFixed(3);
    c.xE.style.transform = `scale(${c.alive ? 1 : K.lerp(1.6, 1, K.outBack(K.clamp((t - c.deadAt) / 0.25, 0, 1))).toFixed(3)})`;
    c.part.render(t);
  }
  // points
  pcards.forEach((p, i) => {
    if (p.shown !== G.points[i]) { p.shown = G.points[i]; setT(p.num, String(G.points[i])); }
    const k = K.punch(t - G.pointsAt[i], 1.38, 1);
    const wob = Math.exp(-(t - G.pointsAt[i]) * 5) * Math.sin((t - G.pointsAt[i]) * 26) * 4;
    p.num.style.transform = `rotate(${p.rot + wob}deg) scale(${k.toFixed(3)})`;
    // droplets: thrown from the middle on a splat, landing on their drawn spots with a little overshoot
    p.drops.forEach((d, j) => {
      const u = t - p.splatAt - j * 0.035;
      if (p.splatAt < -50 || u > 0.6) { d.e.style.transform = ""; d.e.style.opacity = 1; return; }
      const kk = u <= 0 ? 0 : K.outBack(K.clamp(u / 0.34, 0, 1), 2.2);
      const dx = (113 - d.x) * (1 - kk), dy = (72 - d.y) * (1 - kk);
      d.e.style.opacity = u <= 0 ? 0 : 1;
      d.e.style.transform = `translate(${f2(dx)}px, ${f2(dy)}px) scale(${K.lerp(0.3, 1, Math.min(1, kk)).toFixed(3)})`;
    });
  });
  leads.forEach((l) => { l.body.className = "lbody " + TEAMS[l.side].cls; l.part.render(t); });
  // countdown in the ring: the last 10 s (the Figma "10")
  const showCd = G.showCdn || (tl <= 10 && tl > 0) || (tl <= 0 && t - G.cdnEnd < 0.6);
  if (tl <= 0 && G.cdnEnd < 0) { G.cdnEnd = t; inkRing(959.5, 223.5, 220, "#fff", t, 1.2, 8); spray(959.5, 223.5, 120, "#ffffff", 10, 1.4, t, 222); }
  if (showCd) {
    if (cdn.landAt === null || cdn.landAt < -50 && !G.showCdn) { /* keep */ }
    if (!G.showCdn && G.cdnStart < 0 && tl <= 10) { G.cdnStart = t; cdn.land(t, K.Presets.Stamp, 2); }
    const n = G.showCdn ? 10 : Math.max(0, sec);
    setT(cdnNum, String(n));
    const ringPic = G.showCdn ? "ring.png" : "ring_red.png";
    if (cdnRing.dataset.pic !== ringPic) { cdnRing.src = asset(ringPic); cdnRing.dataset.pic = ringPic; }
    cdnNum.classList.toggle("hot", n <= 3 && !G.showCdn);
    const sa = G.showCdn ? -99 : G.secAt;
    const st = K.land(t - sa, K.Presets.Stamp, 1);
    cdnNum.style.transform = `scale(${(t - sa < 0.5 ? st.s : 1).toFixed(3)})`;
    cdn.extra = () => {
      if (tl <= 0) { const u = K.clamp((t - G.cdnEnd) / 0.5, 0, 1); return { s: 1 + 0.5 * u, a: 1 - u }; }
      return { s: 1 + 0.08 * Math.exp(-(t - sa) * 7) };
    };
    if (G.showCdn) cdn.show();
  } else if (!G.showCdn) cdn.hide();
}
function renderMid(t, dt) {
  // call-out: the team word stamps, the rest slides in, then it drips away
  const c = G.call;
  if (c && t >= c.at && t < c.at + c.hold + 0.45) {
    setT(callTeam, c.word === "" ? "" : TEAMS[c.team].name); setT(callRest, (c.word === "" ? "" : " ") + c.rest);
    callTeam.style.setProperty("--g", TEAMS[c.team].g); callTeam.style.setProperty("--glow", TEAMS[c.team].glow);
    const u = t - c.at;
    const lt = K.land(u, K.Presets.Stamp, 1);
    const ru = K.outCubic(K.clamp((u - 0.06) / 0.3, 0, 1));
    callTeam.style.transform = `scale(${lt.s.toFixed(3)}) rotate(${f2(lt.r)}deg)`;
    callRest.style.transform = `translateX(${f2(70 * (1 - ru))}px)`; callRest.style.opacity = ru.toFixed(3);
    let a = Math.min(1, u / 0.05), dy = 0, sy = 1;
    const d = u - c.hold;
    if (d > 0) { const k = K.clamp(d / 0.45, 0, 1); a *= 1 - k; dy = 26 * k * k; sy = 1 + 0.3 * k; }
    callE.style.opacity = a.toFixed(3);
    callE.style.transform = `translateY(${f2(dy)}px) scale(1, ${sy.toFixed(3)})`;
  } else callE.style.opacity = 0;
  // incoming-shot arc: points at the attacker, wobbles like jelly, fades
  const ar = G.arc;
  if (ar && t >= ar.at && t - ar.at < 2.2) {
    const u = t - ar.at;
    const s = u < 0.18 ? K.lerp(0.55, 1.08, K.outQuart(u / 0.18)) : K.lerp(1.08, 1, K.clamp((u - 0.18) / 0.2, 0, 1));
    const wob = 1 + 0.07 * Math.sin(u * 20) * Math.exp(-u * 3);
    arcE.style.opacity = (u < 0.05 ? u / 0.05 : 1 - K.clamp((u - 1.6) / 0.6, 0, 1)).toFixed(3);
    arcE.style.transform = `rotate(${f2(ar.angle)}deg) scale(${(s * wob).toFixed(3)}, ${(s / wob).toFixed(3)})`;
  } else arcE.style.opacity = 0;
  // kill feed: newest on top; rows slide in from the right, older ones spring down; the 6th and anything 8 s old fades out
  G.feed = G.feed.filter((r, i) => { const gone = i >= FEED_MAX + 1 || t - r.at > FEED_LIFE + 0.4; if (gone) r.e.remove(); return !gone; });
  G.feed.forEach((r, i) => {
    r.y.target = FEED_Y + FEED_STEP * i; const y = r.y.step(dt);
    const u = t - r.at;
    const slide = 420 * Math.pow(1 - K.clamp(u / 0.32, 0, 1), 3);
    let a = Math.min(1, u / 0.12);
    if (i >= FEED_MAX) a *= 1 - K.clamp((t - (r.outAt ??= t)) / 0.25, 0, 1);
    if (u > FEED_LIFE) a *= 1 - K.clamp((u - FEED_LIFE) / 0.4, 0, 1);
    const pop = r.kind !== "normal" ? K.punch(u - 0.2, 1.08, 1) : 1;
    r.e.style.opacity = a.toFixed(3);
    r.e.style.transform = `translate(${f2(slide)}px, ${f2(y)}px) scale(${pop.toFixed(3)})`;
  });
  // coins feed: newest at the bottom, older lines rise, each drips away after 3 s
  const live = G.xp.filter((x) => t - x.at < 3.6);
  G.xp.filter((x) => t - x.at >= 3.6).forEach((x) => x.e.remove());
  G.xp = live;
  live.forEach((x, j) => {
    const fromBottom = live.length - 1 - j;
    x.y.target = 861 - 36 * fromBottom;
    if (x.y.x > 880) x.y.set(861 - 36 * fromBottom + 18);
    const y = x.y.step(dt);
    const u = t - x.at;
    const l = K.land(u, K.Presets.Stamp, 1);
    let a = Math.min(1, u / 0.08), dy = 0;
    if (u > 3.0) { const k = K.clamp((u - 3.0) / 0.4, 0, 1); a *= 1 - k; dy = 16 * k * k; }
    x.e.style.opacity = a.toFixed(3);
    x.e.style.transform = `translateY(${f2(y + dy)}px) scale(${l.s.toFixed(3)})`;
  });
}
// the gun recharges 0.5 s after its last shot (the live Arsenal top-up); swimming in your ink refills the tank
const TOPUP_DELAY = 0.5, TOPUP_RATE = 0.4, SWIM_RATE = 0.2;
function renderCross(t, dt) {
  if (!xh) return;
  const X = G.xin;
  X.spread *= Math.exp(-dt * 5);
  if (G.chargeRate) X.charge = Math.min(1, X.charge + G.chargeRate * dt);
  if (X.inkMode) {
    const rate = X.squid ? SWIM_RATE : t - G.lastFireAt > TOPUP_DELAY ? TOPUP_RATE : 0;
    X.ink = Math.min(1, X.ink + rate * dt);
  }
  xh.step(dt, { spread: X.spread, squid: X.squid, swim: X.swim, lateral: X.lateral, yawRate: 0, sideBy: "move", hostile: false,
    zoom: X.zoom, charge: xh.S.style === "Sniper" ? X.charge : undefined, inkMode: X.inkMode, ink: X.ink });
  let c = [255, 255, 255];
  const L = G.hitKind && HIT_LOOK[G.hitKind];
  if (L) { const u = t - G.hitAt; const k = u < L.hold ? 1 : 1 - K.clamp((u - L.hold) / L.fade, 0, 1); c = L.c.map((v) => K.lerp(255, v, k)); }
  crossCtx.setTransform(1, 0, 0, 1, 0, 0);
  crossCtx.clearRect(0, 0, crossE.width, crossE.height);
  crossCtx.setTransform(XH_RES, 0, 0, XH_RES, 0, 0);
  XH.draw(crossCtx, xh.S, { x: XH_BOX / 2, y: XH_BOX / 2, gauge: true, look: { fill: "ink" }, color: c });
  drawBubbles(t);
}
// recharge bubbles (user, 2026-10-16): while the ink bar refills, ink bubbles rise off its filled part and out of the
// drop, wobble, and pop in a tiny ring. They live in the rig's frame, so they tilt with it in squid mode.
function drawBubbles(t) {
  const S = xh.S, GA = XH.GAUGE, R = G.bubRng;
  const frac = K.clamp(S.shown, 0, 1);
  if (S.refilling && S.gaugeAlpha > 0.3 && t - G.bubbleAt > 0.06) {
    G.bubbleAt = t;
    const inDrop = R() < 0.25;
    const x0 = GA.barX - GA.barW / 2;
    G.bubbles.push({ born: t, inDrop, x: inDrop ? GA.iconX + (R() - 0.5) * GA.icon * 0.4 : x0 + 3 + R() * Math.max(2, GA.barW * frac - 6),
      y: inDrop ? GA.iconY + GA.icon * 0.25 : GA.barY - GA.barH / 2 + 1, vx: (R() - 0.5) * 7, rise: inDrop ? 9 + R() * 5 : 10 + R() * 12,
      r: 1.6 + R() * 1.8, life: 0.5 + R() * 0.3, ph: R() * 6 });
  }
  G.bubbles = G.bubbles.filter((b) => t - b.born < b.life + 0.12);
  if (!G.bubbles.length) return;
  const ctx = crossCtx, ink = S.ink3;
  ctx.save();
  ctx.translate(XH_BOX / 2, XH_BOX / 2);
  ctx.rotate(S.tilt * Math.PI / 180);
  for (const b of G.bubbles) {
    const u = (t - b.born) / b.life;
    const k = 1 - Math.pow(1 - Math.min(u, 1), 3);
    const x = b.x + b.vx * Math.min(u, 1) + Math.sin(u * 9 + b.ph) * 1.1, y = b.y - b.rise * k;
    const r = b.r * (0.6 + 0.6 * Math.min(u, 1));
    const a = Math.min(1, S.gaugeAlpha * 1.4) * (u < 0.15 ? u / 0.15 : 1);
    if (u < 1) {
      ctx.globalAlpha = a * 0.9; ctx.fillStyle = `rgb(${ink.join(",")})`;
      ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
      ctx.globalAlpha = a * 0.85; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 0.7; ctx.stroke();
      ctx.globalAlpha = a; ctx.fillStyle = "#ffffff";
      ctx.beginPath(); ctx.arc(x - r * 0.35, y - r * 0.35, r * 0.3, 0, Math.PI * 2); ctx.fill();
    } else { // pop
      const p = (u - 1) / (0.12 / b.life);
      ctx.globalAlpha = a * (1 - p); ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 0.8;
      ctx.beginPath(); ctx.arc(x, y, r * (1.2 + 0.8 * p), 0, Math.PI * 2); ctx.stroke();
    }
  }
  ctx.restore(); ctx.globalAlpha = 1;
}
function renderBorder(t) {
  // standing / swimming in enemy ink: lands from outside the screen (x1.3 -> x1, quartic, 0.64 s; fades in 0.12 s),
  // breathes and its drips ooze; leaving: fades out over 0.6 s while growing to x1.05 (the live rule)
  let a = 0, sc = 1;
  const u = t - G.inkAt;
  if (G.inInk) {
    a = 0.92 * K.clamp(u / 0.12, 0, 1);
    sc = K.lerp(1.3, 1, K.outQuart(K.clamp(u / 0.64, 0, 1))) * (1 + 0.006 * Math.sin(t * 4));
    sc *= K.punch(t - G.lastHitAt, 0.97, 1);
  } else if (G.inkOutFrom > 0) {
    const k = K.clamp(u / 0.6, 0, 1);
    a = G.inkOutFrom * (1 - k); sc = 1 + 0.05 * k;
  }
  G.inkAlpha = a;
  inkB.e.style.opacity = a.toFixed(3);
  inkB.e.style.transform = `scale(${(BORDER_HOME[0] * sc).toFixed(4)}, ${(BORDER_HOME[1] * sc).toFixed(4)})`;
  const p = (((t - G.inkAt) % 2.6) + 2.6) % 2.6 / 2.6;
  const ooze = p < 0.45 ? K.lerp(1, 1.45, K.inOutSine(p / 0.45)) : p < 0.6 ? 1.45 : K.lerp(1.45, 1, K.outCubic((p - 0.6) / 0.4));
  inkB.drips.style.transform = `scaleY(${ooze.toFixed(3)})`;
  if (G.inInk && a > 0.6 && t - G.dripAt > 0.3) {
    G.dripAt = t;
    const i = Math.floor(G.dropRng() * BORDER_DRIPS.length);
    const [tx, ty] = dripTip(i, ooze, BORDER_HOME[0] * sc, BORDER_HOME[1] * sc);
    inkDrop(tx, ty - 4, K.clamp(BORDER_DRIPS[i][2] * 0.5, 14, 34), t, false);
  }
  // a shot that hits you: the goo flashes in on that side (masked to the edge it came from) and slides back out
  const h = G.splash;
  if (h && t - h.at < 0.9) {
    const v = t - h.at;
    const env = v < 0.06 ? v / 0.06 : v < 0.16 ? 1 : 1 - K.clamp((v - 0.16) / 0.6, 0, 1);
    const hs = K.lerp(1.12, 1, K.outCubic(K.clamp(v / 0.25, 0, 1)));
    const mask = `radial-gradient(1150px 900px at ${h.px.toFixed(0)}px ${h.py.toFixed(0)}px, #000 0%, #000 34%, transparent 76%)`;
    hitB.e.style.webkitMaskImage = mask; hitB.e.style.maskImage = mask;
    hitB.e.style.opacity = (env * Math.min(1, 0.55 + h.n / 90)).toFixed(3);
    hitB.e.style.transform = `scale(${(BORDER_HOME[0] * hs).toFixed(4)}, ${(BORDER_HOME[1] * hs).toFixed(4)})`;
    hitB.drips.style.transform = `scaleY(${K.lerp(1, 1.45, Math.sin(Math.min(1, v / 0.9) * Math.PI)).toFixed(3)})`;
  } else hitB.e.style.opacity = 0;
}
function renderPlayer(t, dt) {
  // HP: the fill drops at once, the pale trail waits 0.35 s and follows; heals pour in
  if (G.healFrom && t >= G.healFrom.at) {
    const u = K.clamp((t - G.healFrom.at) / 0.7, 0, 1);
    G.hpShown = K.lerp(G.healFrom.from, G.hp, K.outBack(u, 1.2)); G.trail = Math.max(G.trail, G.hpShown);
    if (u >= 1) G.healFrom = null;
  } else if (!G.healFrom) G.hpShown += (G.hp - G.hpShown) * (1 - Math.exp(-dt * 22));
  if (t - G.lastHitAt > 0.35) G.trail += (G.hpShown - G.trail) * (1 - Math.exp(-dt * 5)); else G.trail = Math.max(G.trail, G.hpShown);
  const f = K.clamp(G.hpShown / 200, 0, 1.05);
  hpFill.style.width = (f * 400).toFixed(1) + "px";
  hpTrail.style.width = (K.clamp(G.trail / 200, 0, 1) * 400).toFixed(1) + "px";
  const low = G.hp / 200 < 0.3;
  const rgb = healthRGB(K.clamp(G.hpShown / 200, 0, 1));
  const pulse = low ? 0.5 + 0.5 * Math.sin(t * 9) : 0;
  hpFill.style.background = `rgb(${rgb.map((v) => Math.round(v + (255 - v) * 0.35 * pulse)).join(",")})`;
  hpTxt.textContent = `${Math.max(0, Math.round(G.hpShown))}/200`;
  vign.style.opacity = low ? (0.55 + 0.35 * pulse).toFixed(3) : 0;
  const sh = Math.exp(-(t - G.lastHitAt) * 9);
  hpP.extra = () => ({ dx: Math.sin((t - G.lastHitAt) * 70) * 6 * sh });
  // map card: squash on M, the you-arrow turns slowly
  mapP.extra = () => { const u = t - G.mapAt; const w = Math.exp(-u * 5) * Math.sin(u * 22) * 0.05; return { sx: 1 + w, sy: 1 - w }; };
  const me = mapE.querySelector("#mme");
  if (me) me.setAttribute("transform", `translate(88 214) rotate(${f2(Math.sin(t * 0.7) * 25)})`);
}
function renderAbilities(t) {
  G.ab.forEach((ab, i) => {
    const s = aslots[i];
    const cooling = t < ab.cdEnd;
    const rem = Math.max(0, ab.cdEnd - t);
    if (!cooling && !ab.fired) { ab.fired = true; ab.readyAt = ab.cdEnd; } // ready again: the icon comes back with a shine
    // goo overlay: pours in on use, drains with the time left, sloshes on every tick
    const u = t - ab.usedAt;
    let h = cooling ? (rem / COOLDOWN) * 110 : 0;
    if (cooling && u < 0.18) h = 110 * K.outBack(K.clamp(u / 0.18, 0, 1), 2.2);
    s.cd.style.height = K.clamp(h, 0, 116).toFixed(1) + "px";
    s.cd.style.display = h > 0.5 ? "" : "none";
    const n = Math.ceil(rem - 1e-6);
    if (cooling && n !== ab.numShown) { ab.numShown = n; ab.numAt = t; }
    if (!cooling) ab.numShown = 0;
    const amp = 1.3 + 4.5 * Math.exp(-Math.max(0, u) * 4) + 2.2 * Math.exp(-(t - ab.numAt) * 6);
    let d = "M0 10 L0 5";
    for (let x = 0; x <= 110; x += 10) d += ` L${x} ${(5 + amp * Math.sin(x * 0.09 + t * 5 + i) + amp * 0.45 * Math.sin(x * 0.21 - t * 6.5)).toFixed(2)}`;
    s.wave.setAttribute("d", d + " L110 10 Z");
    s.bubs.forEach((b, k) => {
      const ph = ((t * (0.55 + 0.12 * k) + k * 0.37 + i * 0.21) % 1);
      const by = h - 8 - ph * Math.max(0, h - 16);
      b.style.left = (22 + k * 30 + 6 * Math.sin(t * 2 + k)).toFixed(1) + "px";
      b.style.top = by.toFixed(1) + "px";
      b.style.opacity = h > 22 ? (0.9 * Math.sin(ph * Math.PI)).toFixed(2) : 0;
    });
    setT(s.num, ab.soon ? "SOON" : cooling ? String(n) : "");
    s.num.classList.toggle("soon", !!ab.soon);
    const nl = K.land(t - ab.numAt, K.Presets.Stamp, 0.8);
    s.num.style.transform = `scale(${(t - ab.numAt < 0.4 ? nl.s : 1).toFixed(3)})`;
    s.num.classList.toggle("no", t - ab.deniedAt < 0.3);
    s.key.style.opacity = cooling || ab.soon ? 0.45 : 1;
    s.name.style.setProperty("--g", tierGrad(ab.tier));
    s.name.style.opacity = cooling || ab.soon ? 0.35 : 1;
    setT(s.name, ab.name);
    // icon: gone while cooling, stamps back when ready
    const ia = cooling ? K.clamp(1 - u / 0.1, 0, 1) : t - ab.readyAt < 0.5 ? K.land(t - ab.readyAt, K.Presets.Stamp, 1).a : 1;
    const is = cooling ? 1 - 0.3 * K.clamp(u / 0.1, 0, 1) : t - ab.readyAt < 0.5 ? K.land(t - ab.readyAt, K.Presets.Stamp, 1).s : 1;
    s.icon.style.opacity = (ab.soon ? 0.22 : ia).toFixed(3); s.icon.style.transform = `scale(${is.toFixed(3)})`;
    s.icon.style.filter = ab.soon ? "grayscale(1)" : "";
    const sw = K.clamp((t - ab.readyAt) / 0.5, 0, 1);
    s.shine.style.opacity = sw > 0 && sw < 1 ? 1 : 0; s.shine.style.setProperty("--sx", (-40 + 160 * K.outCubic(sw)).toFixed(1) + "%");
    s.part.extra = () => {
      const dn = t - ab.deniedAt;
      const shake = dn < 0.32 ? Math.sin(dn * 62) * 7 * (1 - dn / 0.32) : 0;
      return { dx: shake, s: K.press(t - ab.pressAt, 1) * K.punch(t - ab.readyAt, 1.14, 1) };
    };
  });
}
function renderWeapons(t, dt) {
  const wi = G.wIntro;
  wslots.forEach((w, i) => { w.size.target = i === G.slot ? SIZE_HELD : SIZE_IDLE; w.size.step(dt); });
  wslots.forEach((w, i) => {
    const gun = G.loadout[i];
    const sz = w.size.x, x = slotX(i), y = ROW_BOTTOM - sz;
    if (w.pic !== gun.pic) { w.gun.src = asset(gun.pic); w.pic = gun.pic; }
    const e = ent(t, wi === -100 ? -100 : wi + (2 - i) * 0.07, K.Presets.Panel, 2, 1, wi === -100 ? null : { dx: 160, dy: 0, dur: 0.4, fade: true });
    w.e.style.left = x.toFixed(2) + "px"; w.e.style.top = y.toFixed(2) + "px";
    w.e.style.width = w.e.style.height = sz.toFixed(2) + "px";
    w.e.style.transformOrigin = "50% 100%";
    w.e.style.opacity = e.a.toFixed(3);
    w.e.style.transform = `translate(${f2(e.dx)}px, ${f2(e.dy)}px) scale(${e.s.toFixed(4)})`;
    // its number: the slot's top-right corner, moving with the slot's entrance
    w.num.style.left = (x + sz - 22 + e.dx).toFixed(2) + "px"; w.num.style.top = (y + 2 + e.dy).toFixed(2) + "px";
    w.num.style.opacity = e.a.toFixed(3);
  });
  // the name, in the held gun's rarity gradient with its blurred bar; a quick cross-fade when it changes
  const gun = G.loadout[G.slot];
  paintName(nameNow, gun, t, G.nameAt, false);
  if (G.prevName && t - G.nameAt < 0.2) paintName(nameOld, G.prevName, t, G.nameAt, true); else nameOld.e.style.opacity = 0;
}
function paintName(n, gun, t, t0, old) {
  setT(n.tx, gun.name);
  n.nm.style.setProperty("--g", tierGrad(gun.tier));
  const k = K.clamp((t - t0) / 0.15, 0, 1);
  if (old) { n.e.style.opacity = (1 - k).toFixed(3); return; }
  n.e.style.opacity = t0 > -50 && t < t0 ? 0 : k.toFixed(3);
}
function layoutKeys() { // right to left from the row's edge: cap, 7 px, label, 16 px, next cap (widths come from the text)
  let x = ROW_RIGHT;
  for (let i = keys.length - 1; i >= 0; i--) {
    const k = keys[i], cw = k.cap.startsWith("css:") ? 25 : OFF[k.cap][2];
    x -= cw; k.cp.e.style.left = x.toFixed(1) + "px"; k.x = x;
    const lw = k.lbl.offsetWidth || 50;
    x -= 7 + lw; k.lbl.style.left = x.toFixed(1) + "px";
    x -= 16;
  }
}
function renderKeys(t) {
  if (!G.keysLaid || G.keysLaid !== keys.map((k) => k.lbl.textContent).join("|")) { layoutKeys(); G.keysLaid = keys.map((k) => k.lbl.textContent).join("|"); }
  keys.forEach((k) => {
    const lbl = k.id === "emote" ? (G.carrying ? k.alt : k.label) : k.label;
    if (k.lbl.textContent !== lbl) { k.lbl.textContent = lbl; k.lp.punch(t, 1.25, 1); if (t > 0.5) spray(k.x - 30, 1048, 30, TEAMS[0].ink, 5, 1, t, 171, { Size: [6, 10] }); }
    const hov = G.hover === k.id;
    k.cp.extra = () => ({ s: K.press(t - k.pressAt, 1) * (hov ? 1.12 : 1), dy: t - k.pressAt < 0.12 ? 2 : 0 });
    k.lp.extra = () => ({ s: hov ? 1.06 : 1 });
    k.lbl.style.color = hov || t - k.pressAt < 0.25 ? "#fffbd6" : "";
  });
}
function renderOverlays(t) {
  const fade = (e, on, since, d = 0.16) => { const u = K.clamp((t - since) / d, 0, 1); e.style.opacity = (on ? u : 1 - u).toFixed(3); e.style.transform = `scale(${(on ? K.lerp(0.92, 1, K.outBack(u)) : 1).toFixed(3)})`; };
  board.style.opacity = G.board ? 1 : 0;
  fade(settingsBox, G.settings, G.settingsAt);
  fade(mapBox, G.mapHeld, G.mapAt, 0.12);
  const wa = K.clamp((t - G.emoteAt) / 0.16, 0, 1);
  wheel.style.opacity = (G.emote ? wa : 1 - wa).toFixed(3);
  wheel.style.transform = `scale(${(0.7 + 0.3 * (G.emote ? K.outBack(wa) : 1 - wa)).toFixed(3)})`;
  wheelOpts.forEach((o, i) => o.classList.toggle("on", G.emotePick === i));
  const ka = t - G.keyAt;
  if (S.demoName && S.demoName !== "rest" && G.keyText && ka < 0.9) {
    keychip.innerHTML = `<span class="cap">${G.keyText}</span>pressed`;
    keychip.style.opacity = (ka < 0.08 ? ka / 0.08 : 1 - K.clamp((ka - 0.6) / 0.3, 0, 1)).toFixed(3);
  } else keychip.style.opacity = 0;
  altChip.style.opacity = G.alt ? 1 : 0;
}

// ------------------------------------------------------------------------------------------------ camera
function camAt(t) {
  const ks = (S.demoName && CAM[S.demoName]) || [[0, 1, 960, 540]];
  let a = ks[0], b = ks[0];
  for (let i = 0; i < ks.length; i++) { if (ks[i][0] <= t) { a = ks[i]; b = ks[i + 1] || ks[i]; } }
  const u = b === a ? 0 : K.inOutSine(K.clamp((t - a[0]) / (b[0] - a[0]), 0, 1));
  const ease = (k) => K.lerp(a[k], b[k], b[4] === "cut" ? 1 : u);
  let s = ease(1), cx = ease(2), cy = ease(3);
  cx = K.clamp(cx, W / 2 / s, W - W / 2 / s); cy = K.clamp(cy, H / 2 / s, H - H / 2 / s);
  return { s, cx, cy };
}
function renderCam(t) {
  const c = camAt(t);
  cam.style.transform = `translate(${f2(W / 2 - c.cx * c.s)}px, ${f2(H / 2 - c.cy * c.s)}px) scale(${c.s.toFixed(4)})`;
}

// ------------------------------------------------------------------------------------------------ demos
const CAM = {
  weapons: [[0, 1, 960, 540], [0.7, 1, 960, 540], [1.5, 2.1, 1560, 930], [13.6, 2.1, 1560, 930], [14.4, 1, 960, 540]],
  abilities: [[0, 1, 960, 540], [0.5, 1, 960, 540], [1.2, 2.3, 960, 930], [17.6, 2.3, 960, 930], [18.3, 1, 960, 540]],
  feed: [[0, 1, 960, 540], [0.2, 1, 960, 540], [0.6, 2.0, 1440, 300], [10.6, 2.0, 1440, 300], [11.2, 1, 960, 540]],
  crosshair: [[0, 1, 960, 540], [0.3, 1, 960, 540], [0.9, 2.4, 985, 575], [23.9, 2.4, 985, 575], [24.5, 1, 960, 540]],
};
const key = (when, k, fn) => ({ at: when, fn: () => fn() });
const DEMOS = {
  rest: () => [],
  intro: () => [],
  weapons: () => [
    { at: 2.0, fn: () => act({ kind: "slot", i: 1 }) },
    { at: 3.6, fn: () => act({ kind: "slot", i: 2 }) },
    { at: 5.2, fn: () => act({ kind: "slot", i: 0, key: "wheel" }) },
    { at: 6.8, fn: () => act({ kind: "loadout", name: "B" }) },
    { at: 8.4, fn: () => act({ kind: "slot", i: 2 }) },
    { at: 9.8, fn: () => act({ kind: "slot", i: 0 }) },
    { at: 11.2, fn: () => act({ kind: "loadout", name: "C" }) },
    { at: 12.6, fn: () => act({ kind: "slot", i: 1 }) },
  ],
  abilities: () => [
    { at: 1.8, fn: () => act({ kind: "ability", i: 0 }) },
    { at: 3.2, fn: () => act({ kind: "ability", i: 1 }) },
    { at: 4.6, fn: () => act({ kind: "ability", i: 2 }) },
    { at: 6.6, fn: () => act({ kind: "ability", i: 0 }) },
    { at: 14.4, fn: () => act({ kind: "unlock", i: 2 }) },
    { at: 15.2, fn: () => act({ kind: "ability", i: 2 }) },
    { at: 16.2, fn: () => act({ kind: "ability", i: 0 }) },
  ],
  buttons: () => [
    { at: 1.0, fn: () => { G.alt = true; } },
    { at: 1.4, move: keyAt("board") }, { at: 1.75, click: () => act({ kind: "board", hold: true }) }, { at: 3.0, click: () => act({ kind: "board", hold: false }) },
    { at: 3.4, move: keyAt("melee") }, { at: 3.75, click: () => act({ kind: "melee" }) },
    { at: 4.8, move: keyAt("emote") }, { at: 5.15, click: () => act({ kind: "emote" }) },
    { at: 5.9, move: wheelAt(2) }, { at: 6.25, click: () => act({ kind: "emotePick", i: 2 }) },
    { at: 7.1, move: keyAt("menu") }, { at: 7.45, click: () => act({ kind: "menu" }) }, { at: 8.6, click: () => act({ kind: "menu" }) },
    { at: 9.1, move: [150, 800] }, { at: 9.45, click: () => act({ kind: "map", hold: true }) }, { at: 10.6, click: () => act({ kind: "map", hold: false }) },
    { at: 11.0, move: slotCentre(1) }, { at: 11.35, click: () => act({ kind: "slot", i: 1 }) },
    { at: 12.0, move: slotCentre(2) }, { at: 12.35, click: () => act({ kind: "slot", i: 2 }) },
    { at: 13.0, move: abCentre(0) }, { at: 13.35, click: () => act({ kind: "ability", i: 0 }) },
    { at: 14.0, click: () => act({ kind: "ability", i: 0 }) },
    { at: 14.6, move: abCentre(2) }, { at: 14.95, click: () => act({ kind: "ability", i: 2 }) },
    { at: 15.6, fn: () => { G.alt = false; } },
    { at: 16.2, fn: () => act({ kind: "carry", on: true }) },
    { at: 17.6, fn: () => act({ kind: "emote" }) },
  ],
  crosshair: () => [
    { at: 1.00, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 1.10, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 1.20, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 1.30, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 1.40, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 1.50, fn: () => act({ kind: "xfire", cost: 0.04, spread: 1.6 }) },
    { at: 2.4, fn: () => act({ kind: "xstyle", style: "Pistol" }) },
    { at: 2.80, fn: () => act({ kind: "xfire", cost: 0.1, spread: 0.5 }) },
    { at: 3.20, fn: () => act({ kind: "xfire", cost: 0.1, spread: 0.5 }) },
    { at: 3.60, fn: () => act({ kind: "xfire", cost: 0.1, spread: 0.5 }) },
    { at: 4.0, fn: () => act({ kind: "xstyle", style: "Shotgun" }) },
    { at: 4.40, fn: () => act({ kind: "xfire", cost: 0.18, spread: 2.5 }) },
    { at: 5.00, fn: () => act({ kind: "xfire", cost: 0.18, spread: 2.5 }) },
    { at: 5.8, fn: () => act({ kind: "xstyle", style: "Sniper" }) },
    { at: 5.95, fn: () => act({ kind: "xset", set: { charge: 0 }, chargeRate: 1 / 1.1 }) },
    { at: 7.15, fn: () => act({ kind: "xfire", cost: 0.25, spread: 0 }) },
    { at: 7.9, fn: () => act({ kind: "xstyle", style: "Explosive" }) },
    { at: 8.3, fn: () => act({ kind: "xfire", cost: 0.3, spread: 0 }) },
    { at: 8.6, fn: () => act({ kind: "xreload", dur: 1.0 }) },
    { at: 10.0, fn: () => { act({ kind: "xstyle", style: "Rifle" }); act({ kind: "xset", set: { ink: 0.3 } }); } },
    { at: 10.6, fn: () => act({ kind: "xset", set: { squid: true, swim: 1, lateral: 1 } }) },
    { at: 12.6, fn: () => act({ kind: "xset", set: { lateral: -1 } }) },
    { at: 14.4, fn: () => act({ kind: "xset", set: { lateral: 1 } }) },
    { at: 15.6, fn: () => act({ kind: "xset", set: { squid: false, swim: 0, lateral: 0 } }) },
    { at: 16.60, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 16.70, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 16.80, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 16.90, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 17.00, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 17.10, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 17.20, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 17.30, fn: () => act({ kind: "xfire", cost: 0.05, spread: 1.4 }) },
    { at: 19.4, fn: () => act({ kind: "shot", hit: "hit" }) },
    { at: 19.75, fn: () => act({ kind: "shot", hit: "hit" }) },
    { at: 20.6, fn: () => act({ kind: "shot", hit: "crit" }) },
    { at: 21.5, fn: () => act({ kind: "shot", hit: "crit" }) },
    { at: 22.4, fn: () => act({ kind: "shot", hit: "hit" }) },
    { at: 22.75, fn: () => act({ kind: "kill", victim: "Yeti_og", headshot: false, points: 1 }) },
    { at: 23.6, fn: () => act({ kind: "shot", hit: "hit" }) },
  ],
  damage: () => [
    { at: 0.8, fn: () => act({ kind: "damage", n: 30, angle: 70 }) },
    { at: 1.9, fn: () => act({ kind: "damage", n: 30, angle: -75 }) },
    { at: 3.0, fn: () => act({ kind: "damage", n: 30, angle: 180 }) },
    { at: 4.4, fn: () => act({ kind: "enemyInk", on: true }) },
    { at: 6.4, fn: () => act({ kind: "damage", n: 30, angle: 65 }) },
    { at: 8.8, fn: () => act({ kind: "enemyInk", on: false }) },
    { at: 10.2, fn: () => act({ kind: "damage", n: 55, angle: 0 }) },
    { at: 12.0, fn: () => act({ kind: "heal" }) },
  ],
  feed: () => [
    { at: 0.7, fn: () => act({ kind: "splat", by: "cosmicfox", victim: "matt766", gun: "Ink AK" }) },
    { at: 1.9, fn: () => act({ kind: "splat", by: "Salty_Alt", victim: "levi", gun: "Ink Sniper" }) },
    { at: 3.2, fn: () => act({ kind: "kill", victim: "Yeti_og", gun: "Ink Shotgun", points: 1 }) },
    { at: 4.7, fn: () => act({ kind: "splat", by: "redmoon", victim: "rainBanana16", gun: "Ink Burst Rifle" }) },
    { at: 6.2, fn: () => act({ kind: "splat", by: "Salty_Alt", victim: "LiamBorn", gun: "Ink Sniper" }) },
    { at: 7.8, fn: () => act({ kind: "splat", by: "wild_spark", victim: "Salty_Alt", gun: "Ink Pistol" }) },
    { at: 9.2, fn: () => act({ kind: "kill", victim: "theRealSanti", gun: "Ink RPG", points: 1 }) },
  ],
  match: () => [
    { at: 0.45, fn: () => act({ kind: "shot", hit: "hit" }) },
    { at: 0.65, fn: () => act({ kind: "shot", hit: "hit" }) },
    { at: 0.85, fn: () => act({ kind: "shot", hit: "crit" }) },
    { at: 1.0, fn: () => act({ kind: "kill", victim: "Yeti_og", headshot: true, points: 1 }) },
    { at: 2.7, fn: () => act({ kind: "damage", n: 70, angle: 0 }) },
    { at: 3.9, fn: () => act({ kind: "damage", n: 75, angle: 74 }) },
    { at: 4.8, fn: () => act({ kind: "call", team: 1, rest: "Took Your Flag!" }) },
    { at: 6.4, fn: () => act({ kind: "splat", by: "cosmicfox", victim: "matt766", gun: "Ink AK" }) },
    { at: 7.6, fn: () => act({ kind: "score", team: 1, n: 8 }) },
    { at: 11.6, fn: () => act({ kind: "splat", by: "Salty_Alt", victim: "levi", gun: "Ink Sniper" }) },
    { at: 9.0, fn: () => act({ kind: "heal" }) },
    { at: 9.4, fn: () => act({ kind: "respawnCard", name: "Yeti_og" }) },
    { at: 10.0, fn: () => act({ kind: "time", v: 12.4 }) },
    { at: 15.0, fn: () => { act({ kind: "call", team: 0, rest: "Captured The Flag!" }); } },
    { at: 15.4, fn: () => act({ kind: "score", team: 0, n: 10 }) },
  ],
};
function keyAt(id) { return () => { const k = keys.find((x) => x.id === id); G.hover = id; return [k.x + 13, k.y + 13]; }; }
function wheelAt(i) { return () => { G.hover = null; const a = -Math.PI / 2 + (i / EMOTES.length) * Math.PI * 2; return [960 + Math.cos(a) * 140, 540 + Math.sin(a) * 140]; }; }
function slotCentre(i) { return () => { G.hover = null; return [slotX(i) + 50, ROW_BOTTOM - 50]; }; }
function abCentre(i) { return () => { G.hover = null; return [AB_X[i] + 55, AB_Y + 55]; }; }
const DEMO_START = {
  rest: {}, intro: { introAt: 0.6 }, weapons: {}, abilities: {}, buttons: {}, match: { time: 64 }, feed: { time: 70 }, damage: { time: 68, slot: 0 }, crosshair: { time: 72, xstyle: "Rifle", inkMode: true },
};
const DURATIONS = { rest: 3, intro: 6.2, weapons: 15.0, abilities: 19.0, buttons: 19.0, match: 23.5, crosshair: 24.5, feed: 11.5, damage: 13.5 };
const CAPTIONS = {
  damage: [
    [0.3, 0.8, "Incoming damage: enemy ink goo around the screen's edges, in the enemy's ink"],
    [0.8, 1.9, "Shot from the right: the goo splashes in on the right edge, ink droplets fly in, drops run down the goo, and the damage arc points at the shooter"],
    [1.9, 3.0, "Shot from the left: the left edge"],
    [3.0, 4.4, "Shot from behind: the bottom edge, drops falling off it"],
    [4.4, 6.4, "Standing in enemy ink: the gooey border lands from all the edges and stays, breathing; its drips stretch and drops of ink fall off them"],
    [6.4, 8.8, "Shot while in enemy ink: the border squeezes in and the hit side splashes on top"],
    [8.8, 10.2, "Out of the enemy ink: the border fades away as it slides back out"],
    [10.2, 12.0, "A big hit from the front: the top edge splashes; under 30 % the red low-health edges pulse too"],
    [12.0, 13.5, "Healed: everything clears"],
  ],
  feed: [
    [0.3, 1.8, "The game's kill feed, under the pink roster: killer, gun, victim. Rows that aren't about you keep the normal dark pill, names in team inks"],
    [1.8, 3.1, "Teammates and enemies alike: the same normal pill"],
    [3.1, 4.6, "Your splat: a gold pill, so your kills stand out"],
    [4.6, 6.1, "Newest on top; older rows slide down"],
    [6.1, 7.7, "You get splatted: a red pill"],
    [7.7, 9.1, "Up to 5 rows; the oldest fades out, and each row leaves after 8 s"],
    [9.1, 11.5, "Another splat of yours: gold again"],
  ],
  crosshair: [
    [0.3, 2.3, "Your reference video's look: thin pure-white parts, a tiny dot, no dark outline. Ink AK: a 4-dash cross that blooms open as you fire"],
    [2.3, 3.9, "Ink Pistol: a compact cross; each click kicks hard and snaps back"],
    [3.9, 5.7, "Ink Shotgun: a ring with 4 ticks that punches out on each blast"],
    [5.7, 7.8, "Ink Sniper: the video's ( ) brackets close in as the charge ring fills, then kick out on the shot"],
    [7.8, 10.3, "Ink RPG: a blast ring, dimmed while unloaded; its splash ring spins back on when it re-arms"],
    [10.3, 12.5, "Squid mode, moving right: the crosshair and the ink bar turn 20° toward the way you go"],
    [12.5, 14.3, "Moving left: they snap across to the other side. Swimming refills the ink, bubbling as it fills"],
    [14.3, 16.3, "The ink bar is full, so the bubbles stop; popping out, it all eases back upright"],
    [16.3, 19.0, "Stop firing and the gun recharges: the bar refills from the left with ink bubbles rising off it"],
    [19.0, 24.5, "Hitting enemies: white for a regular hit, yellow for a headshot or critical, red for the splat"],
  ],
  intro: [
    [0.6, 1.5, "Match start: the bar and clock pill stamp on, then the roster splats on from the clock outward, droplets flying"],
    [1.5, 2.3, "Both Points cards slap in from the sides; the Leading! badge splats next to the team ahead"],
    [2.3, 3.1, "MAP card rises, the HP bar pours to 200/200"],
    [3.1, 4.4, "Ability slots stamp in, the gun slots deal in from the right; the held one is bigger and its name shows in its rarity colour"],
    [4.4, 6.2, "Key hints and the version line slide in last"],
  ],
  weapons: [
    [0.3, 1.9, "Ask 1a: the held gun's slot is just bigger than the others (110 vs 100 px, as in your Figma), and its name shows in the gun's rarity colour"],
    [1.9, 3.5, "2: Ink Pistol (Common). Slot 2 grows to 110, slot 1 shrinks back to 100; the name changes to white-grey"],
    [3.5, 5.1, "3: Ink RPG (Legendary): gold name"],
    [5.1, 6.7, "Mouse wheel back to 1: Ink Shotgun (Rare), cyan"],
    [6.7, 8.3, "A new loadout on respawn: Ink Sniper (Epic), purple"],
    [8.3, 11.1, "3: Ink Grenade (Common), then back to the Sniper"],
    [11.1, 12.5, "Another loadout: Ink Burst Rifle (Uncommon), green"],
    [12.5, 15, "The row keeps its right edge and 18 px gaps, so nothing jumps"],
  ],
  abilities: [
    [0.3, 1.7, "Ask 1b: X = your Special, G = the Ink Grenade, Z = Ability 2. Every use starts a 10 s cooldown"],
    [1.7, 3.1, "X (Tidal Slam): the slot floods with dark liquid and counts 10, 9, 8…"],
    [3.1, 4.5, "G (grenade throw): same 10 s; the liquid drains with the time left and sloshes on every tick"],
    [4.5, 6.5, "Z: Ability 2 is still SOON in the game, so its slot is locked and a press just shakes"],
    [6.5, 8.4, "Pressing X while it cools: the slot shakes, the number flashes red, nothing fires (the server refuses it too)"],
    [8.4, 11.7, "The key letter and the name stay dimmed until it is ready"],
    [11.7, 14.3, "Ready: the last of the liquid drains away and the icon comes back"],
    [14.3, 16.1, "When Ability 2 ships (Rain Cloud), Z unlocks and works the same way"],
    [16.1, 19.0, "Used again: the cooldown starts at 10 s again, every time"],
  ],
  buttons: [
    [0.3, 1.4, "Ask 2: every button works by key, and by click while ALT frees the cursor"],
    [1.4, 3.3, "Score (TAB): the live Leaderboard while held; a click toggles it"],
    [3.3, 4.7, "Melee (F): the live Quick Melee"],
    [4.7, 7.0, "B: the live Emote wheel (★ D6: the hint reads Emote, and becomes Drop while you carry the flag)"],
    [7.0, 9.0, "Menu: opens the live Settings panel (★ D7: its key cap reads K, because M is the map)"],
    [9.0, 10.9, "MAP card (M): the live Stage map while held"],
    [10.9, 12.9, "Gun slots: click or 1 / 2 / 3 / wheel"],
    [12.9, 15.5, "Ability slots: click or X / G / Z; a click while cooling is refused"],
    [15.5, 19.0, "Carrying the flag (CTF): the B hint becomes Drop and B drops it"],
  ],
  match: [
    [0.3, 2.6, "Your shots: the crosshair flashes white, yellow on the headshot, red on the splat. The coins feed adds two lines, your kills +1, their card greys with an X, Green +1"],
    [2.6, 3.9, "A hit from the front: your incoming-damage indicator (the pink jelly arc) shows above the crosshair, exactly as drawn in Figma. It replaces the game's white arrow"],
    [3.9, 4.7, "A hit from the right: the arc turns to point at the shooter; under 30 % HP the bar pulses red"],
    [4.7, 7.5, "Call-out: the team word stamps in its ink with a slime splash, the rest slides in, then it drips away"],
    [7.5, 9.0, "Pink scores: their card sloshes, and Leading! slimes over to their side"],
    [9.0, 10.5, "Healed back to 200; Yeti_og respawns on the roster"],
    [10.5, 15.0, "Last 10 s: the clock and the ring both turn red, and the countdown stamps every second"],
    [15.0, 23.5, "Green captures: Leading! slimes back, and at 0 the ring bursts. The live match-end show takes over from here"],
  ],
};
const CAPTION_TOP = { match: 452, buttons: 330, feed: 620, damage: 360 };
const END_TEXT = {
  damage: ["Incoming damage", "Goo on the edge facing whoever shot you, and the gooey enemy-ink border while you stand in their ink."],
  feed: ["Kill feed", "The game's feed, under the pink roster: normal dark pills for everyone else, gold for your splats, red when you're splatted."],
  crosshair: ["Crosshair, from your reference video", "A crosshair per weapon, the ink bar turning with you in squid mode, bubbles while it recharges, and white / yellow / red on your hits."],
  intro: ["The HUD is in", "Every part of GameplayHUDNew lands with the game's ink motion."],
  weapons: ["Held gun: bigger, and in its rarity colour", "The held slot is 110, the others 100, as in your Figma. The name uses Common, Uncommon, Rare, Epic and Legendary from your hidden Rarities frames."],
  abilities: ["10 s cooldown, every use", "Liquid that fills on use and drains with the time left; refused presses shake; the icon comes back when ready."],
  buttons: ["Every button works", "Score TAB, Melee F, Emote / Drop B, Menu, the MAP card, the gun slots and the ability slots: by key or by click."],
  match: ["Time's up", "The live match-end show takes over from here, unchanged."],
};
let cur = { x: 1180, y: 760, from: null, to: null, at: 0, dur: 0.32, clickAt: -9 };
function runDemo(t) {
  if (!S.demo) { cursor.style.display = "none"; return; }
  cursor.style.display = S.demoName === "buttons" && G.alt ? "" : "none";
  while (S.demo.length && S.demo[0].at <= t) {
    const s = S.demo.shift();
    if (s.move) { const p = typeof s.move === "function" ? s.move() : s.move; if (!Array.isArray(s.move) || typeof s.move[0] === "number") { cur.from = [cur.x, cur.y]; cur.to = p; cur.at = s.at; cur.dur = 0.32; } }
    if (s.click) { cur.clickAt = s.at; s.click(); }
    if (s.fn) s.fn();
  }
  if (cur.to) { const u = K.clamp((t - cur.at) / cur.dur, 0, 1), k = K.inOutSine(u); cur.x = K.lerp(cur.from[0], cur.to[0], k); cur.y = K.lerp(cur.from[1], cur.to[1], k); }
  const c = K.press(t - cur.clickAt, 1);
  cursor.style.transform = `translate(${f2(cur.x - 6)}px, ${f2(cur.y - 4)}px) scale(${c.toFixed(3)})`;
}

// ------------------------------------------------------------------------------------------------ main loop
let last = performance.now();
function loop(now) {
  const dt = Math.min(0.1, (now - last) / 1000) * (S.playing ? S.speed : 0);
  last = now;
  if (dt > 0) tick(dt);
  requestAnimationFrame(loop);
}
function tick(dt) {
  S.t += dt;
  const t = S.t;
  runTimers(t);
  runDemo(t);
  S.interactive = !S.recording;
  renderCam(t);
  renderTop(t, dt);
  renderMid(t, dt);
  renderCross(t, dt);
  renderBorder(t);
  renderPlayer(t, dt);
  renderAbilities(t);
  renderWeapons(t, dt);
  renderKeys(t);
  renderOverlays(t);
  stepFx(t);
  if (S.captions && S.demoName) {
    const c = (CAPTIONS[S.demoName] || []).find(([a, z]) => t >= a && t < z);
    captionE.classList.toggle("on", !!c);
    captionE.style.top = (CAPTION_TOP[S.demoName] || 330) + "px";
    if (c && captionE.textContent !== c[2]) captionE.textContent = c[2];
  } else captionE.classList.remove("on");
  if (S.demoName && S.demoName !== "rest" && S.endAt === null && t >= DURATIONS[S.demoName] - 0.2 && !S.recording) {
    S.endAt = t;
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = END_TEXT[S.demoName][0];
    endCard.querySelector(".ec-sub").textContent = END_TEXT[S.demoName][1];
  }
  const clockP2 = document.getElementById("clock");
  if (clockP2) clockP2.textContent = S.demoName && S.demoName !== "rest" ? `${S.demoName}: ${t.toFixed(1)} s` : `${t.toFixed(1)} s · try 1 2 3, X G Z, TAB, F, B, K, M, Y (your hit), U (headshot), J (splat), H (you get hit)`;
}

// capture hook: pause, then step the scene clock by hand (deterministic stills and video frames)
window.__gp = {
  S, tick, act,
  demo(name, captions = true) { S.recording = true; S.captions = captions; S.bg = DEMO_BG[name] || "match"; resetScene({ ...DEMO_START[name], demo: name }); S.playing = false; return name; },
  run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  // name: "rest" (the plan's look at rest), "figma" (the Figma frame's own values on its background)
  still(name, t) {
    S.recording = true; S.captions = false;
    S.bg = name === "figma" ? "figma" : "match";
    resetScene(name === "figma" ? { figma: true, time: 87 } : { slot: 0 });
    S.playing = false;
    if (name === "figma") { G.call = { team: 1, rest: "Took Your Flag!", at: -10, hold: 1e9 }; }
    return this.run(t);
  },
  durations: DURATIONS,
  setAbilities(list) { ABILITIES = list; },
};
const DEMO_BG = { intro: "match", weapons: "figma", abilities: "figma", buttons: "arena2", match: "match", crosshair: "figma", feed: "match", damage: "match" };

// ------------------------------------------------------------------------------------------------ controls (page)
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; wrap.style.height = H * k + "px"; }
window.addEventListener("resize", fit);
const inStage = () => wrap.matches(":hover") || document.activeElement === wrap || wrap.contains(document.activeElement);
// squid mode on the page: hold Shift, steer with A / D (the crosshair and ink bar turn toward the way you go)
const held = { a: false, d: false, shift: false };
function squidInput() {
  if (!G) return;
  const lat = (held.d ? 1 : 0) - (held.a ? 1 : 0);
  act({ kind: "xset", set: { squid: held.shift, swim: held.shift ? 1 : 0, lateral: held.shift ? lat : 0, inkMode: true } });
}
document.addEventListener("keydown", (e) => {
  if (e.target && ["INPUT", "SELECT", "TEXTAREA"].includes(e.target.tagName)) return;
  if (!inStage()) return;
  const k = e.key.toLowerCase();
  if (k === "shift" || k === "a" || k === "d") { held[k] = true; squidInput(); e.preventDefault(); return; }
  if (G.emote && ["1", "2", "3", "4", "5", "6"].includes(k)) act({ kind: "emotePick", i: +k - 1 });
  else if (["1", "2", "3"].includes(k)) act({ kind: "slot", i: +k - 1 });
  else if (k === "x") act({ kind: "ability", i: 0 });
  else if (k === "g") act({ kind: "ability", i: 1 });
  else if (k === "z") act({ kind: "ability", i: 2 });
  else if (k === "tab") { if (!e.repeat) act({ kind: "board", hold: true }); }
  else if (k === "f") act({ kind: "melee" });
  else if (k === "b") act({ kind: "emote" });
  else if (k === "k") act({ kind: "menu" });
  else if (k === "m") { if (!e.repeat) act({ kind: "map", hold: true }); }
  else if (k === "h") act({ kind: "damage", n: 40, angle: Math.round(Math.random() * 300 - 150) });
  else if (k === "y") act({ kind: "shot", hit: "hit" });
  else if (k === "u") act({ kind: "shot", hit: "crit" });
  else if (k === "j") { const alive = cards.filter((c) => c.team === 1 && c.alive); if (alive.length) act({ kind: "kill", victim: alive[Math.floor(Math.random() * alive.length)].p.name, headshot: Math.random() < 0.5, points: 1 }); }
  else if (k === "escape") { G.emote = false; G.settings = false; G.emoteAt = G.settingsAt = S.t; }
  else return;
  e.preventDefault();
});
document.addEventListener("keyup", (e) => {
  const k = e.key.toLowerCase();
  if (e.key === "Tab") act({ kind: "board", hold: false });
  if (k === "m") act({ kind: "map", hold: false });
  if (k === "shift" || k === "a" || k === "d") { held[k] = false; squidInput(); }
});
wrap.addEventListener("pointerdown", () => { wrap.focus({ preventScroll: true }); });
wrap.addEventListener("wheel", (e) => {
  if (!S.interactive) return;
  e.preventDefault();
  act({ kind: "slot", i: (G.slot + (e.deltaY > 0 ? 1 : 2)) % 3, key: "wheel" });
}, { passive: false });
// clicks on the HUD (the page always has a free pointer; in the game this needs ALT held)
function stagePoint(e) { const r = stage.getBoundingClientRect(); const k = r.width / W; return [(e.clientX - r.left) / k, (e.clientY - r.top) / k]; }
stage.addEventListener("pointerdown", (e) => {
  if (!S.interactive || e.target.closest(".endcard")) return;
  const [x, y] = stagePoint(e);
  for (let i = 0; i < 3; i++) { const sx = slotX(i), sz = wslots[i].size.x; if (x >= sx && x <= sx + sz && y >= ROW_BOTTOM - sz && y <= ROW_BOTTOM) return act({ kind: "slot", i }); }
  for (let i = 0; i < 3; i++) if (x >= AB_X[i] && x <= AB_X[i] + 110 && y >= AB_Y && y <= AB_Y + 110) return act({ kind: "ability", i });
  for (const k of keys) if (x >= k.x - 100 && x <= k.x + 28 && y >= 1028 && y <= 1062) return act({ kind: k.id === "board" ? "board" : k.id });
  if (x >= 55 && x <= 251 && y >= 637 && y <= 960) { act({ kind: "map", hold: !G.mapHeld }); return; }
  // empty space: fire the held gun (the crosshair kicks and the ink bar drains, then recharges with bubbles)
  G.xin.inkMode = true;
  const st = xh ? xh.S.style : "Rifle";
  act({ kind: "xfire", cost: { Rifle: 0.05, Pistol: 0.1, Shotgun: 0.18, Sniper: 0.25, Explosive: 0.3 }[st] || 0.05, spread: st === "Rifle" ? 1.6 : st === "Shotgun" ? 2.5 : 0.5 });
});

function setMode(mode, demo) {
  S.recording = false; S.captions = !!demo; S.playing = true;
  const p = document.getElementById("pause"); if (p) { p.textContent = "Pause"; p.setAttribute("aria-pressed", "false"); }
  document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.demo === demo)));
  if (mode === "demo") { S.bg = DEMO_BG[demo] || "match"; resetScene({ ...DEMO_START[demo], demo }); }
  else if (mode === "intro") { S.bg = "match"; resetScene({ introAt: 0.4 }); }
  else resetScene({});
  wrap.focus({ preventScroll: true });
}
const on = (id, ev, fn) => { const e = document.getElementById(id); if (e) e.addEventListener(ev, fn); };
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => setMode("demo", b.dataset.demo)));
on("restart", "click", () => setMode("intro"));
on("ecReplay", "click", () => { const d = S.demoName; if (d && d !== "rest") setMode("demo", d); else setMode("intro"); });
on("speed", "change", (e) => { S.speed = +e.target.value; });
on("pause", "click", (e) => { S.playing = !S.playing; e.currentTarget.textContent = S.playing ? "Pause" : "Play"; e.currentTarget.setAttribute("aria-pressed", String(!S.playing)); });

// ------------------------------------------------------------------------------------------------ boot
async function boot() {
  const pics = ["bg_arena1.jpg", "bg_arena2.jpg", "bg_figma.jpg", "clock.png", "splat_green.png", "splat_pink.png", "points_green_body.png", "points_pink_body.png", "drop_green.png", "drop_pink.png", "ring.png", "ring_red.png", "border_body_pink.png", "border_drips_pink.png",
    "dmg_arc.png", "mapcard.png", "icon_kill.png", "icon_head.png", "key_tab.png", "key_f.png", "key_b.png",
    ...Object.values(LOADOUTS).flat().map((g) => g.pic), ...ABILITIES.map((a) => a.icon), ...ROSTER.filter((p) => p.av).map((p) => "av/" + p.av)];
  await Promise.all(pics.map((p) => new Promise((r) => { const i = new Image(); i.onload = i.onerror = r; i.src = asset(p); })));
  try { await document.fonts.load('40px "FredokaLocal"'); await document.fonts.load('700 20px "Nunito"'); } catch (_) { /* fallback face */ }
  fit();
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  setMode(reduced ? "rest" : "intro");
  if (reduced) { S.playing = false; const p = document.getElementById("pause"); if (p) { p.textContent = "Play"; p.setAttribute("aria-pressed", "true"); } }
  requestAnimationFrame((n) => { last = n; loop(n); });
  document.body.classList.add("ready");
  window.isReady = true;
}
boot();
