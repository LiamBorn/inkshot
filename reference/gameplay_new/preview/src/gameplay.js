// GameplayNew HUD preview: the user's Figma group (Splatoon UI > Gameplay HUD > GameplayNew, node 753:492) built 1:1 at
// 1920x1080 and animated the way the plan proposes (reference/gameplay_new/PLAN.md). Entrances use the game's
// 1/4-speed InkSplat look (TimeScale 4); feedback (hits, presses, switches) runs at full speed, as in the live HUD.
// Game rules follow the live place (code_map/MAP.md): max HP 200, low health at 30 %, TDM first to 100, the 6 live
// health colours, slots 1-3 = Primary / Secondary / Utility, the Special moves to slot 4 (4 / Q, pad Y), F becomes
// Quick Melee. Everything is driven by one scene clock (S.t), so tools/record.mjs can step it frame by frame:
// window.__gp.demo(name) then window.__gp.run(t).
import * as K from "./kit.js";

const W = 1920, H = 1080;
const ASSETS = window.GP_ASSETS || null;
const asset = (p) => (ASSETS && ASSETS[p]) || "art/" + p;
const stage = document.getElementById("stage");
const wrap = document.getElementById("stageWrap");

function el(tag, cls, parent, html) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html !== undefined) e.innerHTML = html;
  if (parent) parent.appendChild(e);
  return e;
}
const f2 = (v) => v.toFixed(2);
// text setter that keeps the gradient copy (data-t, drawn by .grad::after) in step
function setT(e, txt) { if (e.textContent !== txt) { e.textContent = txt; e.dataset.t = txt; } }
function gradEl(cls, parent, txt) { const e = el("div", cls, parent); setT(e, txt); return e; }

// ------------------------------------------------------------------------------------------------ data
// Left = your team, right = the other team, each in its team ink (the live TeamColors rule). The preview uses the
// Figma pair (Lime vs Magenta); the game paints white splat art in whatever inks the match uses.
const INK = [
  { name: "Lime", mid: "#aeee22", hi: "#c8fb4a", lo: "#6fbf0a", splat: "splat_green.png", drop: "drop_green.png" },
  { name: "Magenta", mid: "#ff47e7", hi: "#ff8af0", lo: "#f603d6", splat: "splat_pink.png", drop: "drop_pink.png" },
];
// droplets inside each Figma splat (Droplet 7/4/8/5 on the green cards, 4/11/10/9 on the pink ones)
const DROPS = [[[3, 59], [19, 82], [71, 81], [92, 41]], [[19, 82], [93, 44], [71, 83], [7, 55]]];
// kills per player (the card number); team score = the team's kills (TDM, first to 100)
const ROSTER = [
  { team: 0, name: "LiamBorn", av: "av_Liam.png", kills: 31, me: true },
  { team: 0, name: "cosmicfox", av: "av_cosmicfox.png", kills: 24 },
  { team: 0, name: "levi", av: "av_levi.png", kills: 18 },
  { team: 0, name: "matt766", av: "av_matt766.png", kills: 12 },
  { team: 0, name: "redmoon", av: "av_redmoon.png", kills: 7 },
  { team: 1, name: "Salty_Alt", av: "av_Salty_Alt.png", kills: 27 },
  { team: 1, name: "Yeti_og", av: "av_Yeti_og.png", kills: 22 },
  { team: 1, name: "rainBanana16", av: "av_rainBanana16.png", kills: 15 },
  { team: 1, name: "theRealSanti", av: "av_theRealSanti.png", kills: 9 },
  { team: 1, name: "wild_spark", av: "av_wild_spark.png", kills: 4 },
];
// slots 1-3 = the live weapon slots (WeaponSlots: Primary / Secondary / Utility); slot 4 = the loadout's Special
const LOADOUT = [
  { kind: "Primary", name: "Ink AK", pic: "guns/InkAK.png" },
  { kind: "Secondary", name: "Ink Pistol", pic: "guns/InkPistol.png" },
  { kind: "Utility", name: "Ink Grenade", pic: "guns/InkGrenade.png" },
  { kind: "Special", name: "Ink Tempest", pic: "ability_inktempest.png", special: true },
];
const RULES = {
  maxHp: 200, critAt: 0.3, // live HP_LOW = 0.3: CRITICAL HEALTH!, the HP pulse and the red edges all start here
  trailHold: 0.35, trailRate: 260, // live Ghost: holds the lost part 0.35 s, then catches up
  regenDelay: 1.3, regenRate: 44, // PlayerConfig.Health regen
  slideCool: 1.6, meleeCool: 0.9, reload: 0.9, respawn: 5, specialLock: 5,
};
// the live 6 health colours (GameplayScreen HEALTH_STOPS), drawn as the Figma top-light / bottom-dark gradient
// (D10) above 80 % the bar keeps the Figma lime; below it the live warning colours take over
const HEALTH_STOPS = [[0, [226, 40, 66]], [0.2, [244, 78, 52]], [0.4, [255, 150, 44]], [0.6, [250, 214, 64]], [0.8, [174, 238, 34]], [1, [174, 238, 34]]];
// Figma positions (frame space). The pink cards drift down 0 / 0 / 3 / 6 / 9 px in the file and green card 1 sits
// 3 px high: the plan lines all ten up at y 13 (C2). Card slots fill from the score pill outward (#1 innermost).
const CARD_X = [[316, 424, 532, 640, 748], [1053, 1161, 1269, 1377, 1485]];
const slotX = (team, rank) => (team === 0 ? CARD_X[0][5 - rank] : CARD_X[1][rank - 1]);
const CARD_Y = 13;
const SLOT_X = [1375, 1504, 1633, 1762];
const SLOT_TOP = 858;
// key text per device. Pad: Emote = hold d-pad Down, Slide = LB, Melee = R3 (D6); Score-Board has no pad key (live).
const KEYS = {
  pc: { lobby: "L", emote: "B", settings: "K", slide: "C", inspect: "V", board: "TAB", reload: "R", melee: "F", slots: ["1", "2", "3", "4"] },
  pad: { lobby: "", emote: "↓", settings: "≡", slide: "LB", inspect: "↓", board: "", reload: "X", melee: "R3", slots: ["←", "↑", "→", "Y"] },
  touch: { lobby: "", emote: "", settings: "", slide: "", inspect: "", board: "", reload: "", melee: "", slots: ["", "", "", ""] },
};
const ROWS = [
  { id: "emote", label: "Emote", y: 427 },
  { id: "settings", label: "Settings", y: 487 },
  { id: "slide", label: "Slide", y: 547 },
  { id: "inspect", label: "Inspect", y: 607 },
  { id: "lobby", label: "Lobby", y: 667, kept: true }, // the live Lobby [L] row, kept (not in the frame)
];
const SLOT_SHAPE = "M20.0031 1H102.751C114.17 1 123.009 10.9999 121.608 22.332L112.332 97.332C111.155 106.851 103.067 114 93.4757 114H29.2785C19.6869 114 11.5993 106.851 10.422 97.332L1.14663 22.332C-0.254838 10.9999 8.58458 1 20.0031 1Z";
// touch controls (TouchConfig, 1 unit = 0.72 px at 1080p): live buttons + the 4 the plan adds (D8)
const TOUCH = [
  { n: "FIRE", x: 1728, y: 994, d: 130 }, { n: "SQUID", x: 1602, y: 1012, d: 94 }, { n: "JUMP", x: 1854, y: 1012, d: 94 },
  { n: "BOMB", x: 1602, y: 904, d: 84 }, { n: "SPECIAL", x: 1854, y: 904, d: 84 }, { n: "RELOAD", x: 1776, y: 884, d: 60 },
  { n: "ZOOM", x: 1682, y: 884, d: 60 },
  { n: "MELEE", x: 1776, y: 808, d: 60, add: true }, { n: "SLIDE", x: 1854, y: 808, d: 72, add: true },
  { n: "SETTINGS", x: 113, y: 402, d: 72 }, { n: "INSPECT", x: 113, y: 484, d: 72 },
  { n: "EMOTE", x: 113, y: 566, d: 72, add: true }, { n: "BOARD", x: 113, y: 648, d: 72, add: true },
];
// live HUD parts the frame does not touch, at the places the plan gives them (toggle "Show the parts that stay")
const GHOSTS = [
  { label: "Kill feed (live)<br>moved down 82 px, under the roster", x: 1508, y: 178, w: 380, h: 216 },
  { label: "Minimap card (live)<br>moved up 74 px, above your plate", x: 22, y: 591, w: 256, h: 339 },
  { label: "Crosshair + ink gauge (live)", x: 860, y: 440, w: 200, h: 200 },
  { label: "+points feed (live)", x: 1290, y: 472, w: 344, h: 136 },
  { label: "Kill banner · countdown · call-outs (live, same place)", x: 709, y: 285, w: 502, h: 167 },
  { label: "Special prompt (live)", x: 745, y: 828, w: 431, h: 56 },
];

// ------------------------------------------------------------------------------------------------ state
const S = {
  t: 0, playing: true, speed: 1, recording: false, captions: false, demo: null, demoName: null,
  device: "pc", bg: "match", ghosts: false, interactive: false, endAt: null, endText: null, freezeClock: false,
};
let G; // game model, rebuilt by resetScene
let timers = [];
const setTimeoutT = (at, fn) => timers.push({ at, fn });
function runTimers(t) {
  timers.sort((a, b) => a.at - b.at);
  while (timers.length && timers[0].at <= t) timers.shift().fn(t);
}

// ------------------------------------------------------------------------------------------------ parts
class Part {
  constructor(e, x, y, origin) {
    this.e = e; this.x = x; this.y = y;
    e.classList.add("abs");
    e.style.left = x + "px"; e.style.top = y + "px";
    if (origin) e.style.transformOrigin = origin;
    this.landAt = null; this.dryAt = null; this.punchAt = -99; this.extra = null; this.slide = null;
    e.style.opacity = 0;
  }
  land(at, preset = K.Presets.Panel, ts = 4, sign = 1, slide = null, from) {
    Object.assign(this, { landAt: at, preset, ts, sign, slide, from, dryAt: null });
    return this;
  }
  show() { return this.land(-100, K.Presets.Panel, 1); }
  hide() { this.landAt = null; return this; }
  dry(at, ts = 2) { this.dryAt = at; this.dryTs = ts; return this; }
  punch(at, peak = 1.15, ts = 1) { this.punchAt = at; this.punchPeak = peak; this.punchTs = ts; return this; }
  render(t) {
    if (this.landAt === null || t < this.landAt) { this.e.style.opacity = 0; this.e.style.visibility = "hidden"; return; }
    this.e.style.visibility = "";
    const l = K.land(t - this.landAt, this.preset, this.ts, this.sign, this.from);
    let s = l.s, r = l.r, a = l.a, dx = 0, dy = 0;
    if (this.slide) {
      const u = K.outCubic(K.clamp((t - this.landAt) / (this.slide.dur || 0.4), 0, 1));
      dx = this.slide.dx * (1 - u); dy = this.slide.dy * (1 - u);
      if (this.slide.fade) a = Math.min(a, K.clamp((t - this.landAt) / 0.12, 0, 1));
    }
    if (this.dryAt !== null && t >= this.dryAt) { const d = K.dry(t - this.dryAt, this.dryTs); s *= d.s; a *= d.a; }
    s *= K.punch(t - this.punchAt, this.punchPeak, this.punchTs);
    if (this.extra) { const x = this.extra(t) || {}; dx += x.dx || 0; dy += x.dy || 0; s *= x.s || 1; r += x.r || 0; if (x.a !== undefined) a *= x.a; }
    this.e.style.opacity = a.toFixed(3);
    this.e.style.transform = `translate(${f2(dx)}px, ${f2(dy)}px) rotate(${f2(r)}deg) scale(${s.toFixed(4)})`;
  }
}

// ------------------------------------------------------------------------------------------------ stage layers
const bg = el("div", "layer bg", stage);
const speedE = el("div", "layer speedlines", stage);
const vign = el("div", "layer vignette", stage);
const ghostL = el("div", "layer ghostl", stage);
const hud = el("div", "layer hud", stage);
const topL = el("div", "layer", hud);
const touchL = el("div", "layer touchl", stage);
const fxL = el("div", "layer", stage);
const overL = el("div", "layer", stage);
const altChip = el("div", "altchip", stage, `<span class="cap">ALT</span> held · cursor free · click any button`);
const toastE = el("div", "toast", stage);
const captionE = el("div", "caption", stage);
const cursor = el("div", "cursor", stage, `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L11 24 L16 37 L22 34 L17 22 L28 22 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);
const endCard = el("div", "endcard", stage, `<div><div class="ec-title"></div><div class="ec-sub"></div><button type="button" class="ec-btn" id="ecReplay">Replay</button></div>`);

for (const g of GHOSTS) {
  const d = el("div", "ghost keep", ghostL, g.label);
  Object.assign(d.style, { left: g.x + "px", top: g.y + "px", width: g.w + "px", height: g.h + "px" });
}
for (const b of TOUCH) {
  const d = el("div", "tbtn" + (b.add ? " add" : ""), touchL, b.n);
  Object.assign(d.style, { left: b.x - b.d / 2 + "px", top: b.y - b.d / 2 + "px", width: b.d + "px", height: b.d + "px", fontSize: Math.max(11, Math.round(b.d / 6)) + "px" });
}
const stickHint = el("div", "tbtn stick", touchL, "MOVE");
Object.assign(stickHint.style, { left: 245 - 90 + "px", top: 936 - 90 - 60 + "px", width: "180px", height: "180px" });

// ---- roster cards
const cards = [];
function buildCard(p, team) {
  const box = el("div", "abs rcard" + (p.me ? " me" : ""), topL);
  const c = { p, team, box };
  const splatE = el("img", "splat", box); splatE.src = asset(INK[team].splat); splatE.alt = "";
  c.splat = new Part(splatE, -11, -11, "65px 65px");
  c.drops = DROPS[team].map(([dx, dy]) => {
    const d = el("img", "drop", box); d.src = asset(INK[team].drop); d.alt = "";
    d.style.width = "16.25px"; d.style.height = "16.25px";
    const part = new Part(d, dx - 3.125, dy - 3.125);
    part.home = [dx, dy];
    return part;
  });
  const well = el("div", "well", box);
  const av = el("img", "", well); av.src = asset("av/" + p.av); av.alt = "";
  c.x = el("div", "xmark ot", well, "X");
  c.well = new Part(well, 35, 35);
  const hpb = el("div", "hpb", box);
  c.hpTrail = el("i", "trail", hpb); c.hpFill = el("i", "", hpb);
  c.hpb = new Part(hpb, 13, 101);
  c.rankE = el("div", "rank ot", box, "#1"); c.rank = new Part(c.rankE, 20, 4);
  c.scoreE = el("div", "score ot", box, "0"); c.score = new Part(c.scoreE, 22, 108);
  c.parts = [c.splat, ...c.drops, c.well, c.hpb, c.rank, c.score];
  cards.push(c);
  return c;
}

// ---- top centre: score pill, clock, mode (+ the live goal line, moved under the mode: C5)
const scorePill = new Part(el("div", "scorepill", topL), 872, 44);
const dG = new Part(gradEl("digit g grad ot", topL, "0"), 893, 16, "50% 60%");
const dash = new Part(el("div", "dash ot", topL, "-"), 949, 16);
const dP = new Part(gradEl("digit p grad ot", topL, "0"), 988, 16, "50% 60%");
const scoreLbl = new Part(el("div", "scorelbl", topL, "Score"), 930, 63);
const clockIc = el("img", "clockic", topL); clockIc.src = asset("clock.png"); clockIc.alt = "";
const clock = new Part(clockIc, 895, 94);
const timeE = el("div", "time ot", topL, "1:27");
const time = new Part(timeE, 933, 95);
const tlE = el("div", "tlbtn", topL, "Time Left");
const tl = new Part(tlE, 903, 141);
const modeT = new Part(gradEl("mode tdm grad ot", topL, "TDM"), 903, 171);
const modeN = new Part(el("div", "mode ot", topL, "5v5"), 968, 171);
const goal = new Part(el("div", "goal ot", topL, "First to 100!"), 880, 203);
const centre = [scorePill, dG, dash, dP, scoreLbl, clock, time, tl, modeT, modeN, goal];

// ---- bottom left: player plate
const pfpE = el("div", "darkplate v pfp", hud);
const pfpImg = el("img", "", pfpE); pfpImg.src = asset("av/av_Liam.png"); pfpImg.alt = "";
const pfpFlash = el("div", "flash", pfpE);
const pfp = new Part(pfpE, 35, 943);
pfpE.style.width = pfpE.style.height = "100px";
const plateE = el("div", "darkplate", hud); plateE.style.width = "460px"; plateE.style.height = "55px";
const plate = new Part(plateE, 143, 988);
const pname = new Part(el("div", "pname", hud, "LiamBorn"), 153, 978);
const critE = gradEl("crit grad ot", hud, "CRITICAL HEALTH!");
const crit = new Part(critE, 296, 996, "100% 50%"); // right edge at 466 as in Figma (FredokaOne runs wider than Fredoka Bold)
const hbarE = el("div", "hbar", hud);
const hTrail = el("div", "fill trail", hbarE, `<div class="gloss"></div>`);
const hMain = el("div", "fill main", hbarE, `<div class="gloss"></div>`);
const hbar = new Part(hbarE, 153, 1017, "0% 50%");
const hpnumE = el("div", "hpnum", hud);
const hpCur = gradEl("cur grad ot", hpnumE, "200");
el("div", "sl", hpnumE, "/"); el("div", "max", hpnumE, "200");
const hpnum = new Part(hpnumE, 475, 998);
const plateParts = [pfp, plate, pname, crit, hbar, hpnum];

// ---- bottom right: gun slots, weapon name, key bar
const slots = SLOT_X.map((x, i) => {
  const e = el("div", "slot clk", hud);
  e.innerHTML = `<svg width="123" height="115" viewBox="0 0 123 115" preserveAspectRatio="none"><defs>
    <linearGradient id="sf${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.98"/></linearGradient>
    <linearGradient id="ss${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6e6e6e" stop-opacity="0"/><stop offset="1" stop-color="#6e6e6e"/></linearGradient>
    <linearGradient id="sg${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${INK[0].hi}"/><stop offset="1" stop-color="${INK[0].lo}"/></linearGradient>
    <clipPath id="sc${i}"><path d="${SLOT_SHAPE}"/></clipPath></defs>
    <path d="${SLOT_SHAPE}" fill="url(#sf${i})"/>
    <rect class="fillr" x="0" y="115" width="123" height="0" fill="url(#sg${i})" clip-path="url(#sc${i})" opacity="0"/>
    <path d="${SLOT_SHAPE}" fill="none" stroke="url(#ss${i})" stroke-width="2" vector-effect="non-scaling-stroke"/></svg>
    <img class="render" alt=""><div class="shine"></div><div class="lock ot"></div><div class="ready ot">READY</div><div class="badge">${i + 1}</div>`;
  const s = { e, i, svg: e.querySelector("svg"), img: e.querySelector(".render"), badge: e.querySelector(".badge"), fillr: e.querySelector(".fillr"),
    shine: e.querySelector(".shine"), lock: e.querySelector(".lock"), ready: e.querySelector(".ready"),
    sel: new K.Ease(0, 0.12, 0.12), hover: new K.Ease(0, 0.08, 0.1), x, shineAt: -99 };
  s.img.src = asset(LOADOUT[i].pic);
  if (LOADOUT[i].special) s.img.classList.add("icon");
  s.part = new Part(e, x, SLOT_TOP, "50% 100%");
  e.addEventListener("click", () => act({ kind: "slot", i }));
  e.addEventListener("pointerenter", () => { s.hover.target = 1; });
  e.addEventListener("pointerleave", () => { s.hover.target = 0; });
  return s;
});
const wnameE = el("div", "wname ot", hud, "Ink AK");
const wname = new Part(wnameE, 1490, 824, "100% 50%");
wnameE.style.width = "400px";
const keybarE = el("div", "darkplate keybar", hud);
const keybar = new Part(keybarE, 1375, 993);
const KB = [
  { id: "board", label: "Score-Board", x: 1403, cap: 1518, capW: 61 },
  { id: "reload", label: "Reload", x: 1599, cap: 1666, capW: 25 },
  { id: "melee", label: "Quick Melee", x: 1721, cap: 1830, capW: 25 },
].map((k, n) => {
  const lbl = el("div", "kb clk", hud, k.label);
  const cap = el("div", "cap k clk", hud, `<span></span><div class="sweep"></div>`);
  cap.style.width = k.capW + "px";
  const o = { ...k, n, lblE: lbl, capE: cap, capTxt: cap.querySelector("span"), sweep: cap.querySelector(".sweep"),
    lbl: new Part(lbl, k.x, 1008), capP: new Part(cap, k.cap, 1006), downAt: -99, held: false };
  const go = () => act({ kind: k.id });
  lbl.addEventListener("click", go); cap.addEventListener("click", go);
  return o;
});
const rows = ROWS.map((r, n) => {
  const e = el("div", "krow clk" + (r.kept ? " kept" : ""), hud, `<div class="lbl ot">${r.label}</div><div class="bigcap"><span></span><div class="sweep"></div></div>`);
  e.style.width = "300px";
  const o = { ...r, n, e, lblE: e.querySelector(".lbl"), capTxt: e.querySelector(".bigcap span"), cap: e.querySelector(".bigcap"), sweep: e.querySelector(".sweep"),
    part: new Part(e, 1590, r.y, "100% 50%"), downAt: -99, hover: new K.Ease(0, 0.08, 0.12) };
  e.addEventListener("click", () => act({ kind: r.id }));
  e.addEventListener("pointerenter", () => { o.hover.target = 1; });
  e.addEventListener("pointerleave", () => { o.hover.target = 0; });
  return o;
});
const bottomParts = () => [...plateParts, ...slots.map((s) => s.part), wname, keybar, ...KB.flatMap((k) => [k.lbl, k.capP]), ...rows.map((r) => r.part)];

// ---- overlays for live screens (Leaderboard on TAB, Settings on K) and the new emote wheel
const board = el("div", "ghost solid", overL, "Leaderboard + Quests<br><span style='font-size:20px'>the live LeaderboardQuestsScreen, unchanged (shows while TAB is held; a click on Score-Board toggles it)</span>");
Object.assign(board.style, { left: "430px", top: "250px", width: "1060px", height: "560px", fontSize: "40px", opacity: 0 });
const settingsBox = el("div", "ghost solid", overL, "Settings<br><span style='font-size:20px'>the live SettingsScreen, unchanged (opens with its splat wipe; K again or its close button shuts it)</span>");
Object.assign(settingsBox.style, { left: "560px", top: "200px", width: "800px", height: "640px", fontSize: "44px", opacity: 0 });
const lobbyNote = el("div", "toastnote ot", overL, "Leaving…");
const wheel = el("div", "wheel", overL);
const EMOTES = ["Wave", "Cheer", "Dance", "Point", "Laugh", "Salute"];
el("div", "hub", wheel, "Emote");
const wheelOpts = EMOTES.map((n, i) => {
  const a = -Math.PI / 2 + (i * 2 * Math.PI) / EMOTES.length;
  const o = el("div", "opt clk", wheel, `<span class="cap">${i + 1}</span>${n}`);
  o.style.left = f2(Math.cos(a) * 205) + "px"; o.style.top = f2(Math.sin(a) * 175) + "px";
  o.addEventListener("click", (ev) => { ev.stopPropagation(); act({ kind: "emotePick", i }); });
  return o;
});
wheel.style.opacity = 0;

// ------------------------------------------------------------------------------------------------ effects
let fx = [];
function spray(x, y, radius, color, count, ts, at, seed, opts = {}) {
  const list = K.drops(count, opts, seed);
  for (const d of list) {
    const e = el("div", "fxdrop", fxL); e.style.background = color; e.style.opacity = 0;
    fx.push({ e, render: (t) => {
      if (t < at) { e.style.opacity = 0; return true; }
      const v = K.drop(t - at, d, radius, opts, ts);
      if (!v) { e.remove(); return false; }
      e.style.opacity = v.a.toFixed(3);
      e.style.width = f2(v.w) + "px"; e.style.height = f2(v.h) + "px";
      e.style.transform = `translate(${f2(x + v.x - v.w / 2)}px, ${f2(y + v.y - v.h / 2)}px) rotate(${f2(v.rot)}deg)`;
      return true;
    } });
  }
}
function inkRing(x, y, size, color, at, ts = 1) {
  const e = el("div", "inkring", fxL); e.style.borderColor = color; e.style.width = e.style.height = size + "px"; e.style.opacity = 0;
  fx.push({ e, render: (t) => {
    if (t < at) return true;
    if (t - at > 0.4 * ts) { e.remove(); return false; }
    const b = K.burst(t - at, ts);
    e.style.opacity = b.a.toFixed(3);
    e.style.transform = `translate(${f2(x - size / 2)}px, ${f2(y - size / 2)}px) scale(${b.s.toFixed(4)})`;
    return true;
  } });
}
function smack(x, y, color, at) {
  const e = el("div", "smack", fxL);
  e.style.background = `radial-gradient(circle, ${color} 0 30%, rgba(255,255,255,0) 31%), conic-gradient(from 10deg, ${color} 0 8deg, transparent 8deg 40deg, ${color} 40deg 50deg, transparent 50deg 95deg, ${color} 95deg 104deg, transparent 104deg 150deg, ${color} 150deg 158deg, transparent 158deg 215deg, ${color} 215deg 224deg, transparent 224deg 275deg, ${color} 275deg 285deg, transparent 285deg 330deg, ${color} 330deg 338deg, transparent 338deg)`;
  e.style.opacity = 0;
  fx.push({ e, render: (t) => {
    if (t < at) return true;
    const u = (t - at) / 0.3;
    if (u >= 1) { e.remove(); return false; }
    e.style.opacity = (1 - u * u).toFixed(3);
    e.style.transform = `translate(${x - 110}px, ${y - 110}px) scale(${(0.4 + 0.8 * K.outCubic(u)).toFixed(3)}) rotate(${(u * 30).toFixed(1)}deg)`;
    return true;
  } });
  spray(x, y, 70, color, 9, 1, at, Math.round(at * 997), { Distance: [0.3, 1.1], Size: [12, 22], Drag: 9 });
}
function stepFx(t) { const list = fx; fx = []; const keep = list.filter((f) => f.render(t)); fx = keep.concat(fx); }

let toastAt = -99;
function toast(html, at) { toastE.innerHTML = html; toastAt = at; }

// ------------------------------------------------------------------------------------------------ game model
function newGame() {
  return {
    hp: RULES.maxHp, hpMain: 0, trail: 0, trailHoldUntil: 0, lastHitAt: -99, hitAt: -99, plateIn: null,
    slot: 0, slotAt: -99, kickAt: -99, reloadAt: -99, meleeAt: -99, slideAt: -99, inkLowUntil: -99, inkBackAt: -99,
    special: 0.62, specialReadyAt: null, specialLockUntil: -99, specialUsedAt: -99, specialNagAt: -99,
    score: [0, 0], timeLeft: 87, timeRunning: false,
    tabHeld: false, settings: false, settingsAt: -99, emote: false, emoteAt: -99, emotePick: -1, inspectAt: -99, lobbyAt: -99,
    dead: false, introAt: null, alt: false, lastSec: undefined, warmAt: undefined,
  };
}
function rankAll() {
  if (S.noRank) return;
  for (const team of [0, 1]) {
    const list = cards.filter((c) => c.team === team).sort((a, b) => b.kills - a.kills || (a.p.name < b.p.name ? -1 : 1));
    list.forEach((c, n) => { c.rankVal = n + 1; });
  }
  G.score = [0, 1].map((team) => cards.filter((c) => c.team === team).reduce((s, c) => s + c.kills, 0));
}

// ------------------------------------------------------------------------------------------------ scene
function allParts() { return [...cards.flatMap((c) => c.parts), ...centre, ...bottomParts()]; }
function resetScene(opts = {}) {
  for (const f of fx) f.e.remove();
  fx = []; timers = [];
  G = newGame();
  S.t = 0; S.endAt = null; S.endText = null; S.demoName = opts.demo || null; S.freezeClock = false; S.noRank = false; S.noRegen = false;
  S.demo = opts.demo ? DEMOS[opts.demo]() : null;
  for (const p of allParts()) { p.hide(); p.dryAt = null; p.punchAt = -99; p.extra = null; }
  for (const c of cards) {
    Object.assign(c, { kills: c.p.kills, killsShown: c.p.kills, alive: true, deadAt: null, respawnAt: null, hp: 1, hpShown: 0, trail: 0, fillFrom: null });
    c.box.style.filter = ""; c.x.style.opacity = 0;
  }
  rankAll();
  for (const c of cards) { c.rankShown = c.rankVal; c.xNow = slotX(c.team, c.rankVal); c.box.style.left = c.xNow + "px"; c.box.style.top = CARD_Y + "px"; }
  G.scoreShown = [...G.score];
  G.timeLeft = opts.time !== undefined ? opts.time : 87;
  bg.style.backgroundImage = `url(${asset(S.bg === "figma" ? "bg_figma.jpg" : "bg_arena1.jpg")})`;
  board.style.opacity = 0; settingsBox.style.opacity = 0; wheel.style.opacity = 0;
  endCard.classList.remove("on");
  setT(wnameE, LOADOUT[0].name); wnameE.textContent = LOADOUT[0].name;
  if (opts.rest !== undefined) restAll(opts.rest);
  else intro(opts.introAt !== undefined ? opts.introAt : 0.35);
}
function restAll(t0 = -10) {
  for (const p of allParts()) p.show();
  for (const c of cards) { c.hpShown = c.trail = c.hp; }
  G.hpMain = G.trail = G.hp; G.introAt = t0; G.timeRunning = true; G.slotAt = t0;
}

// Match start: after the deploy wipe opens, the HUD splats on (1/4 speed, like the live HudMotion "Intro").
function intro(at) {
  G.introAt = at;
  const P = K.Presets;
  // centre first: the score pill stamps, the digits and the clock follow
  scorePill.land(at, P.Stamp, 2.5);
  dG.land(at + 0.12, P.Dot, 3); dash.land(at + 0.16, P.Dot, 3); dP.land(at + 0.2, P.Dot, 3); scoreLbl.land(at + 0.2, P.Dot, 3);
  clock.land(at + 0.22, P.Splat, 3, 1); time.land(at + 0.26, P.Panel, 3, 1, { dx: 0, dy: -18 });
  tl.land(at + 0.3, P.Panel, 3, 1, { dx: 0, dy: -14 }); modeT.land(at + 0.36, P.Stamp, 2); modeN.land(at + 0.4, P.Stamp, 2);
  goal.land(at + 0.46, P.Dot, 3);
  // roster: from the score pill outward (#1 first), both teams at once, 0.06 s apart
  for (const c of cards) landCard(c, at + 0.18 + 0.06 * (c.rankVal - 1), 4);
  // bottom left
  pfp.land(at + 0.5, P.Splat, 3, -1);
  plate.land(at + 0.56, P.Wipe, 3, 1, { dx: -60, dy: 0, dur: 0.45, fade: true });
  pname.land(at + 0.7, P.Dot, 3); hbar.land(at + 0.72, P.Panel, 3, 1, { dx: -30, dy: 0 });
  hpnum.land(at + 0.8, P.Stamp, 2.5);
  G.plateIn = at + 0.75; // the bar pours 0 -> HP and the number counts up
  // bottom right: the slots deal in from the right (4 -> 1), the held one rises, then the name stamps
  slots.forEach((s, i) => s.part.land(at + 0.52 + 0.07 * (3 - i), P.Panel, 3, 1, { dx: 70, dy: 0, dur: 0.4, fade: true }));
  G.slotAt = at + 0.95;
  wname.land(at + 1.0, P.Stamp, 2.5);
  keybar.land(at + 0.62, P.Wipe, 3, 1, { dx: 60, dy: 0, dur: 0.45, fade: true });
  KB.forEach((k, n) => { k.lbl.land(at + 0.78 + 0.05 * n, P.Dot, 3); k.capP.land(at + 0.82 + 0.05 * n, P.Stamp, 2); });
  // key column: slides in from the right edge, top to bottom
  rows.forEach((r, n) => r.part.land(at + 0.6 + 0.07 * n, P.Panel, 3, 1, { dx: 260, dy: 0, dur: 0.42, fade: true }));
  G.timeRunning = false;
  setTimeoutT(at + 1.6, () => { G.timeRunning = true; });
}
function landCard(c, a, ts) {
  const P = K.Presets;
  c.splat.land(a, P.Splat, ts, c.team === 0 ? 1 : -1);
  c.well.land(a + 0.06 * ts / 4, P.Dot, ts);
  c.drops.forEach((d, n) => {
    d.land(a + (0.1 + 0.02 * n) * ts / 4, P.Dot, ts);
    d.slide = { dx: 54 - d.home[0], dy: 54 - d.home[1], dur: 0.3 * ts / 4 };
  });
  c.rank.land(a + 0.14 * ts / 4, P.Dot, ts);
  c.hpb.land(a + 0.16 * ts / 4, P.Panel, ts);
  c.fillFrom = a + 0.2 * ts / 4; c.hpShown = 0;
  c.score.land(a + 0.2 * ts / 4, P.Dot, ts);
  spray(c.xNow + 54, CARD_Y + 54, 46, INK[c.team].mid, 7, ts / 2, a + 0.02, c.team * 10 + c.rankVal + 3, { Size: [8, 16], Distance: [0.3, 0.9] });
}

// ------------------------------------------------------------------------------------------------ actions
const me = () => cards.find((c) => c.p.me);
function act(a) {
  const t = S.t;
  if (G.dead && !["settings", "board", "lobby", "damage", "die"].includes(a.kind)) return;
  switch (a.kind) {
    case "slot": {
      if (LOADOUT[a.i].special) return useSpecial(t, a.quiet);
      if (a.i === G.slot) { slots[a.i].part.punch(t, 1.06, 1); return; }
      G.slot = a.i; G.slotAt = t;
      setT(wnameE, LOADOUT[a.i].name);
      wname.punch(t, 1.3, 1);
      slots[a.i].shineAt = t;
      if (!a.quiet) toast(`<b>${a.i + 1}</b> · ${LOADOUT[a.i].kind}: ${LOADOUT[a.i].name}`, t);
      return;
    }
    case "board": {
      const k = KB[0];
      if (a.hold === false) { G.tabHeld = false; k.held = false; return; }
      if (a.hold === true) { G.tabHeld = true; k.held = true; k.downAt = t; return; }
      G.tabHeld = !G.tabHeld; k.held = G.tabHeld; k.downAt = t;
      return;
    }
    case "reload": {
      const k = KB[1]; k.downAt = t;
      if (t - G.reloadAt < RULES.reload) return;
      G.reloadAt = t; if (!a.quiet) toast(`<b>R</b> · Reload: the magazine refills from your ink tank`, t);
      return;
    }
    case "melee": {
      const k = KB[2]; k.downAt = t;
      if (t - G.meleeAt < RULES.meleeCool) return;
      G.meleeAt = t;
      smack(960, 540, INK[0].mid, t + 0.08);
      if (!a.quiet) toast(`<b>F</b> · Quick Melee: a short ink smack in front of you`, t);
      return;
    }
    case "grenade": { // G (live quick grenade): slot 3 greys while the tank can't pay 50 ink, then punches back
      slots[2].part.punch(t, 1.12, 1);
      G.inkLowUntil = t + 1.6;
      if (!a.quiet) toast(`<b>G</b> · Grenade thrown: slot 3 greys until the tank has 50 ink again`, t);
      return;
    }
    case "emote": {
      rows[0].downAt = t;
      G.emote = !G.emote; G.emoteAt = t; G.emotePick = -1;
      if (G.emote) toast(`<b>B</b> · Emote wheel: pick 1-6 or click`, t);
      return;
    }
    case "emotePick": {
      G.emotePick = a.i;
      toast(`Emote: <b>${EMOTES[a.i]}</b> (plays in third person; moving, shooting or a hit cancels it)`, t);
      setTimeoutT(t + 0.35, () => { G.emote = false; G.emoteAt = S.t; });
      return;
    }
    case "settings": {
      rows[1].downAt = t;
      G.settings = !G.settings; G.settingsAt = t;
      if (G.settings) toast(`<b>K</b> · Settings (the cursor is free while it is open)`, t);
      return;
    }
    case "slide": {
      rows[2].downAt = t;
      if (t - G.slideAt < RULES.slideCool) { rows[2].part.punch(t, 0.95, 1); return; }
      G.slideAt = t; toast(`<b>C</b> · Slide: a quick low dash, ${RULES.slideCool} s cooldown`, t);
      return;
    }
    case "inspect": {
      rows[3].downAt = t;
      G.inspectAt = t; toast(`<b>V</b> · Inspect: the live gun inspect plays`, t);
      slots[G.slot].shineAt = t; slots[G.slot].part.punch(t, 1.08, 1);
      return;
    }
    case "lobby": {
      rows[4].downAt = t; G.lobbyAt = t;
      toast(`<b>L</b> · Lobby: leaves the match (refused for 5 s after a hit), as today`, t);
      return;
    }
    case "damage": hurt(a.n || 40, t); return;
    case "kill": splat(a.victim, a.by, t); return;
    case "charge": G.special = Math.min(1, G.special + (a.n || 0.2)); return;
    case "fire": G.kickAt = t; return;
    case "die": die(t); return;
    default: break;
  }
}
function useSpecial(t, quiet) {
  const s = slots[3];
  if (t < G.specialLockUntil) { s.part.punch(t, 0.94, 1); if (!quiet) toast(`Special locked for ${Math.ceil(G.specialLockUntil - t)} s more`, t); return; }
  if (G.special < 1) { s.part.punch(t, 0.94, 1); G.specialNagAt = t; if (!quiet) toast(`Special charging: ${Math.round(G.special * 100)} %`, t); return; }
  G.special = 0; G.specialReadyAt = null; G.specialUsedAt = t; G.specialLockUntil = t + RULES.specialLock;
  s.part.punch(t, 1.18, 1);
  inkRing(SLOT_X[3] + 62, SLOT_TOP + 60, 150, INK[0].mid, t, 1);
  spray(SLOT_X[3] + 62, SLOT_TOP + 60, 70, INK[0].mid, 8, 1, t, 77, { Size: [9, 18] });
  if (!quiet) toast(`<b>4</b> · Special: ${LOADOUT[3].name}! (Q and pad Y work too)`, t);
}
function hurt(n, t) {
  G.hp = Math.max(0, G.hp - n);
  G.hpMain = G.hp; // the green fill drops at once
  G.trailHoldUntil = t + RULES.trailHold; // the pale trail waits, then catches up
  G.hitAt = t; G.lastHitAt = t;
  hpnum.punch(t, 1.12, 1);
  if (G.hp <= 0) die(t);
}
function splat(victim, by, t) {
  const v = cards.find((c) => c.p.name === victim), k = cards.find((c) => c.p.name === by);
  if (!v || !v.alive) return;
  k.kills += 1; k.score.punch(t, 1.18, 1);
  spray(k.xNow + 54, CARD_Y + 54, 44, INK[k.team].mid, 6, 1, t, Math.round(t * 53), { Size: [7, 14] });
  (k.team === 0 ? dG : dP).punch(t, 1.12, 1);
  spray(k.team === 0 ? 909 : 1004, 50, 34, INK[k.team].mid, 8, 1, t, Math.round(t * 131), { Size: [8, 15] });
  inkRing(k.team === 0 ? 909 : 1004, 50, 90, INK[k.team].mid, t, 1);
  if (k.p.me) { G.special = Math.min(1, G.special + 0.2); }
  v.alive = false; v.deadAt = t; v.respawnAt = t + RULES.respawn; v.hp = 0;
  v.x.style.opacity = 0;
  spray(v.xNow + 54, CARD_Y + 54, 50, INK[k.team].mid, 4, 1, t, Math.round(t * 71) + 3, { Size: [9, 16], Distance: [0.3, 1.0] });
  rankAll();
  setTimeoutT(t + RULES.respawn, () => respawnCard(v, S.t));
}
function respawnCard(c, t) {
  c.alive = true; c.deadAt = null; c.hp = 1; c.backAt = t;
  c.splat.punch(t, 1.14, 1); c.well.punch(t, 1.14, 1);
  c.fillFrom = t; c.hpShown = 0;
}
function die(t) {
  if (G.dead) return;
  G.dead = true; G.hp = 0; G.hpMain = 0;
  const m = me(); m.alive = false; m.deadAt = t; m.respawnAt = t + RULES.respawn; m.hp = 0;
  // your plate, slots and keys dry away while the live death screen is up; the roster stays
  bottomParts().forEach((p, n) => p.dry(t + 0.02 * (n % 6), 2));
  G.emote = false; G.settings = false; G.tabHeld = false; KB[0].held = false;
  setTimeoutT(t + RULES.respawn, () => respawnMe(S.t));
}
function respawnMe(t) {
  G.dead = false; G.hp = RULES.maxHp; G.hpMain = 0; G.trail = 0; G.plateIn = t + 0.25;
  respawnCard(me(), t);
  G.specialLockUntil = t + RULES.specialLock; // live: the Special locks 5 s after each spawn
  const P = K.Presets;
  pfp.land(t, P.Splat, 2, -1); plate.land(t + 0.04, P.Wipe, 2, 1, { dx: -60, dy: 0, dur: 0.3, fade: true });
  pname.land(t + 0.1, P.Dot, 2); hbar.land(t + 0.1, P.Panel, 2); hpnum.land(t + 0.14, P.Stamp, 2); crit.hide();
  slots.forEach((s, i) => s.part.land(t + 0.05 * (3 - i), P.Panel, 2, 1, { dx: 50, dy: 0, dur: 0.3, fade: true }));
  wname.land(t + 0.24, P.Stamp, 2); keybar.land(t + 0.08, P.Wipe, 2, 1, { dx: 50, dy: 0, dur: 0.3, fade: true });
  KB.forEach((k, n) => { k.lbl.land(t + 0.16 + 0.03 * n, P.Dot, 2); k.capP.land(t + 0.18 + 0.03 * n, P.Stamp, 2); });
  rows.forEach((r, n) => r.part.land(t + 0.1 + 0.05 * n, P.Panel, 2, 1, { dx: 200, dy: 0, dur: 0.3, fade: true }));
  G.slotAt = t + 0.2;
}

// ------------------------------------------------------------------------------------------------ per-frame render
const fmtTime = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; };
function healthRGB(f) {
  f = K.clamp(f, 0, 1);
  for (let i = 1; i < HEALTH_STOPS.length; i++) {
    const [a, ca] = HEALTH_STOPS[i - 1], [b, cb] = HEALTH_STOPS[i];
    if (f <= b) { const u = (f - a) / (b - a); return ca.map((v, k) => Math.round(K.lerp(v, cb[k], u))); }
  }
  return HEALTH_STOPS[HEALTH_STOPS.length - 1][1];
}
const shade = (c, k) => `rgb(${c.map((v) => Math.round(K.clamp(k > 0 ? v + (255 - v) * k : v * (1 + k), 0, 255))).join(",")})`;
function renderPlayer(t, dt) {
  // regen after a quiet spell (live PlayerConfig: 1.3 s, 44 HP/s)
  if (!G.dead && G.hp < RULES.maxHp && t - G.lastHitAt > RULES.regenDelay && !S.noRegen) G.hp = Math.min(RULES.maxHp, G.hp + RULES.regenRate * dt);
  let target = G.hp;
  const pouring = G.plateIn !== null && t < G.plateIn + 0.6;
  if (pouring) target = G.hp * K.outCubic(K.clamp((t - G.plateIn) / 0.6, 0, 1));
  if (target > G.hpMain) G.hpMain = Math.min(target, G.hpMain + Math.max(120, (target - G.hpMain) * 8) * dt);
  else G.hpMain = target;
  if (G.trail < G.hpMain) G.trail = G.hpMain;
  else if (t >= G.trailHoldUntil) G.trail = Math.max(G.hpMain, G.trail - RULES.trailRate * dt);
  const f = G.hpMain / RULES.maxHp;
  hMain.style.width = f2(322 * f) + "px";
  hTrail.style.width = f2(322 * (G.trail / RULES.maxHp)) + "px";
  const low = !G.dead && G.hp / RULES.maxHp <= RULES.critAt;
  const rgb = healthRGB(G.hp / RULES.maxHp);
  const glow = low ? 0.2 * (0.5 + 0.5 * Math.sin(t * 8)) : 0;
  hMain.style.background = `linear-gradient(${shade(rgb, 0.3 + glow)}, ${shade(rgb, glow)} 45%, ${shade(rgb, -0.22)})`;
  setT(hpCur, String(Math.round(pouring ? G.hpMain : G.hp)));
  hpCur.style.setProperty("--g", `linear-gradient(${shade(rgb, 0.25)}, ${shade(rgb, -0.1)})`);
  // hit: the plate shakes and the portrait flashes red
  const ha = t - G.hitAt;
  const shake = ha >= 0 && ha < 0.22 ? (1 - ha / 0.22) * 5 : 0;
  const sx = shake * Math.sin(ha * 90), sy = shake * 0.5 * Math.cos(ha * 70);
  const shakeFn = () => ({ dx: sx, dy: sy });
  plate.extra = hbar.extra = pname.extra = shakeFn;
  hpnum.extra = () => ({ dx: sx, dy: sy, s: low ? 1 + 0.06 * Math.max(0, Math.sin(t * 7.5)) : 1 });
  pfpFlash.style.opacity = ha >= 0 && ha < 0.3 ? (0.85 * (1 - ha / 0.3)).toFixed(3) : 0;
  // CRITICAL HEALTH!: stamps in at 30 %, pulses with the live red edges, dries away when healed above it
  if (low && (crit.landAt === null || crit.dryAt !== null)) crit.land(t, K.Presets.Stamp, 1.2);
  if (!low && crit.landAt !== null && crit.dryAt === null) crit.dry(t, 1);
  if (!low && crit.dryAt !== null && t - crit.dryAt > 0.3) crit.hide();
  crit.extra = low ? () => ({ s: 1 + 0.06 * Math.max(0, Math.sin(t * 7.5)) }) : null;
  const depth = low ? 1 - G.hp / (RULES.maxHp * RULES.critAt) : 0;
  vign.style.opacity = low ? ((0.32 + 0.22 * depth) * (0.75 + 0.25 * Math.sin(t * 7.5)) * 1.6).toFixed(3) : "0";
}
function renderSlots(t, dt) {
  const keys = KEYS[S.device].slots;
  const touch = S.device === "touch";
  slots.forEach((s, i) => {
    const sp = LOADOUT[i].special;
    // touch: slots 1-3 become the tappable bottom-centre row (the live Loadout row); the Special keeps its SPECIAL button
    const tx = touch ? 960 - 194 + 130 * i - s.x : 0;
    s.part.extra = touch ? () => ({ dx: tx, a: sp ? 0 : 1 }) : null;
    s.sel.target = (G.slot === i && t >= G.slotAt) ? 1 : 0;
    const v = s.sel.step(dt), hv = s.hover.step(dt);
    s.svg.style.top = f2(13 * (1 - v)) + "px"; s.svg.setAttribute("height", f2(115 + 13 * v));
    const rw = K.lerp(109.2, 115, v), rh = K.lerp(103.1, 109, v);
    let kick = 0, rot = 0;
    if (G.slot === i) { const ka = t - G.kickAt; if (ka >= 0 && ka < 0.12) { kick = (1 - ka / 0.12) * 6; rot = -(1 - ka / 0.12) * 5; } }
    const sa = t - G.slotAt;
    if (G.slot === i && sa >= 0 && sa < 0.45) rot += -12 * Math.exp(-sa * 9) * Math.cos(sa * 22);
    s.img.style.left = f2(K.lerp(9, 6, v) - kick) + "px"; s.img.style.top = f2(K.lerp(24.7, 16, v)) + "px";
    s.img.style.width = f2(rw) + "px"; s.img.style.height = f2(rh) + "px";
    s.img.style.transform = `rotate(${f2(rot)}deg) scale(${(1 + 0.05 * hv).toFixed(3)})`;
    s.badge.style.left = f2(K.lerp(9, 4, v)) + "px"; s.badge.style.top = f2(K.lerp(21, 5, v)) + "px";
    s.badge.style.width = f2(K.lerp(20, 24, v)) + "px"; s.badge.style.height = f2(K.lerp(18, 24, v)) + "px";
    s.badge.textContent = keys[i] || String(i + 1);
    s.badge.style.display = touch ? "none" : "";
    s.e.classList.toggle("sel", v > 0.5);
    let dim = 0;
    if (!sp) s.img.style.opacity = (0.62 + 0.38 * v).toFixed(3); // live: idle guns at 62 %
    // shine sweep on select / inspect / special ready
    if (sp && G.special >= 1 && t >= G.specialLockUntil && G.specialReadyAt !== null && (t - G.specialReadyAt) % 2 < 0.45) s.shineAt = t - ((t - G.specialReadyAt) % 2);
    const sh = t - s.shineAt;
    if (sh >= 0 && sh < 0.45) { s.shine.style.opacity = (Math.sin((sh / 0.45) * Math.PI) * 0.9).toFixed(3); s.shine.style.backgroundPosition = `${f2(120 - (sh / 0.45) * 140)}% 0`; }
    else s.shine.style.opacity = 0;
    // reload: team ink rises in the held slot (clipped to the slot's tapered shape)
    const setFill = (frac, op) => { const h = 115 * K.clamp(frac, 0, 1); s.fillr.setAttribute("y", f2(115 - h)); s.fillr.setAttribute("height", f2(h)); s.fillr.setAttribute("opacity", op.toFixed(3)); };
    setFill(0, 0);
    const ra = t - G.reloadAt;
    if (!sp && G.slot === i && ra >= 0 && ra < RULES.reload + 0.25) {
      const u = K.clamp(ra / RULES.reload, 0, 1);
      setFill(K.inOutSine(u), 0.55 * (ra > RULES.reload ? 1 - (ra - RULES.reload) / 0.25 : 1));
    }
    // utility: greys while the tank can't pay the grenade's 50 ink, punches when it can again
    if (i === 2) {
      const lowInk = t < G.inkLowUntil;
      if (!lowInk && G.inkLowUntil > 0 && G.inkBackAt < G.inkLowUntil) { G.inkBackAt = G.inkLowUntil; s.part.punch(t, 1.14, 1); }
      if (lowInk) dim = 1;
    }
    // special: the charge rises in team ink; READY = white icon, a shine every 2 s, droplets; then a 5 s lock after use / spawn
    if (sp) {
      const locked = t < G.specialLockUntil;
      const ready = G.special >= 1 && !locked;
      if (G.special >= 1 && G.specialReadyAt === null) { G.specialReadyAt = t; s.part.punch(t, 1.12, 1); spray(s.x + 62, SLOT_TOP + 60, 60, "#ffffff", 5, 1, t, 9, { Size: [8, 14] }); }
      setFill(G.special, locked ? 0 : 0.5);
      s.img.style.opacity = ready ? 1 : 0.55;
      s.img.style.filter = ready ? "brightness(0) invert(1) drop-shadow(0 0 6px rgba(255,255,255,0.8))" : "brightness(0) invert(0.8)";
      s.ready.style.opacity = ready ? 1 : 0;
      s.lock.style.opacity = locked ? 1 : 0;
      s.lock.textContent = locked ? String(Math.ceil(G.specialLockUntil - t)) : "";
      if (locked) dim = 0.5;
    } else s.img.style.filter = dim ? "grayscale(1) brightness(0.55)" : "";
  });
}
function renderKeys(t, dt) {
  const keys = KEYS[S.device];
  rows.forEach((r) => {
    const k = keys[r.id];
    r.capTxt.textContent = k;
    const hv = r.hover.step(dt);
    const pa = t - r.downAt;
    const sink = pa >= 0 && pa < 0.26 ? K.press(pa, 1) : 1;
    r.cap.style.transform = `translateY(${f2((1 - sink) * 30)}px) scale(${sink.toFixed(3)})`;
    r.e.classList.toggle("hover", hv > 0.5);
    let cool = 0;
    if (r.id === "slide") { const ca = t - G.slideAt; if (ca >= 0 && ca < RULES.slideCool) cool = 1 - ca / RULES.slideCool; }
    r.sweep.style.height = f2(46 * cool) + "px";
    r.e.classList.toggle("dim", cool > 0);
    // pad: the Lobby row has no pad key (live); touch: the column hides (touch buttons instead)
    const hidden = S.device === "touch" || (S.device === "pad" && !k);
    r.part.extra = () => ({ s: 1 + 0.05 * hv, a: hidden ? 0 : 1 });
    if (r.id === "lobby") { const la = t - G.lobbyAt; r.lblE.textContent = la >= 0 && la < 1.6 ? "Leaving…" : "Lobby"; }
    if (r.id === "emote") r.lblE.textContent = S.device === "pad" ? "Emote (hold)" : "Emote";
  });
  const kb = [keys.board, keys.reload, keys.melee];
  KB.forEach((k, n) => {
    k.capTxt.textContent = kb[n];
    const pa = t - k.downAt;
    let sink = pa >= 0 && pa < 0.26 ? K.press(pa, 1) : 1;
    if (k.held) sink = 0.92;
    k.capE.style.transform = `translateY(${f2((1 - sink) * 18)}px) scale(${sink.toFixed(3)})`;
    let cool = 0;
    if (k.id === "melee") { const ca = t - G.meleeAt; if (ca >= 0 && ca < RULES.meleeCool) cool = 1 - ca / RULES.meleeCool; }
    if (k.id === "reload") { const ca = t - G.reloadAt; if (ca >= 0 && ca < RULES.reload) cool = 1 - ca / RULES.reload; }
    k.sweep.style.height = f2(25 * cool) + "px";
    const hidden = S.device === "touch" || (S.device === "pad" && !kb[n]);
    k.lbl.extra = () => ({ a: hidden ? 0 : cool > 0 ? 0.55 : 1 });
    k.capP.extra = () => ({ a: hidden ? 0 : 1 });
  });
  keybar.extra = () => ({ a: S.device === "touch" ? 0 : 1 });
  wname.extra = () => ({ a: S.device === "touch" ? 0 : 1 });
}
function renderCards(t, dt) {
  // cards slide to their rank's slot (#1 next to the score pill)
  for (const c of cards) {
    const want = S.noRank ? c.xNow : slotX(c.team, c.rankVal);
    c.xNow += (want - c.xNow) * (1 - Math.exp(-dt / 0.06));
    if (Math.abs(want - c.xNow) < 0.05) c.xNow = want;
    c.box.style.left = f2(c.xNow) + "px";
    if (c.fillFrom !== null && t >= c.fillFrom) c.hpShown = c.hp * K.outCubic(K.clamp((t - c.fillFrom) / 0.5, 0, 1));
    if (c.p.me) { c.hp = G.hp / RULES.maxHp; c.hpShown = G.hpMain / RULES.maxHp; }
    if (c.trail < c.hpShown) c.trail = c.hpShown; else c.trail = Math.max(c.hpShown, c.trail - 1.4 * dt);
    c.hpFill.style.width = f2(100 * c.hpShown) + "%"; c.hpTrail.style.width = f2(100 * c.trail) + "%";
    const rgb = healthRGB(c.hpShown);
    c.hpFill.style.background = `linear-gradient(90deg, ${shade(rgb, 0.3)}, ${shade(rgb, -0.12)})`;
    if (c.killsShown < c.kills) c.killsShown = c.kills;
    c.scoreE.textContent = String(c.killsShown);
    if (c.rankShown !== c.rankVal) { c.rankShown = c.rankVal; c.rank.punch(t, 1.35, 1); }
    c.rankE.textContent = "#" + c.rankShown;
    // splatted (live R3a): the card greys in 0.25 s and an X stamps in from x1.8; colour returns in 0.3 s with a punch
    if (!c.alive && c.deadAt !== null) {
      const u = K.clamp((t - c.deadAt) / 0.25, 0, 1);
      c.box.style.filter = `grayscale(${(0.9 * u).toFixed(2)}) brightness(${(1 - 0.4 * u).toFixed(2)})`;
      const xa = t - c.deadAt;
      const xs = xa < 0.12 ? K.lerp(1.8, 0.95, K.outQuart(xa / 0.12)) : K.lerp(0.95, 1, K.clamp((xa - 0.12) / 0.1, 0, 1));
      c.x.style.opacity = K.clamp(xa / 0.06, 0, 1).toFixed(2);
      c.x.style.transform = `scale(${xs.toFixed(3)})`;
    } else {
      const ba = t - (c.backAt ?? -99);
      const u = ba >= 0 && ba < 0.3 ? 1 - ba / 0.3 : 0;
      c.box.style.filter = u > 0 ? `grayscale(${(0.9 * u).toFixed(2)}) brightness(${(1 - 0.4 * u).toFixed(2)})` : "";
      c.x.style.opacity = u > 0 ? u.toFixed(2) : 0;
    }
    for (const p of c.parts) p.render(t);
  }
}
function renderTop(t, dt) {
  if (G.timeRunning && !S.freezeClock) G.timeLeft = Math.max(0, G.timeLeft - dt);
  const sec = Math.ceil(G.timeLeft - 1e-6);
  timeE.textContent = fmtTime(G.timeLeft);
  // live clock: yellow in the last minute, red in the last 10 s; 1:00 / 0:30 punch, each second stamps in the last 10
  timeE.classList.toggle("hot", sec <= 10); timeE.classList.toggle("warm", sec > 10 && sec <= 60);
  if (sec !== G.lastSec) {
    if (G.lastSec !== undefined && sec <= 10 && sec > 0) { time.punch(t, 1.25, 1); clock.punch(t, 1.15, 1); }
    if (G.lastSec !== undefined && (sec === 60 || sec === 30)) { time.punch(t, 1.22, 1); tl.punch(t, 1.12, 1); clock.punch(t, 1.2, 1); }
    G.lastSec = sec;
  }
  tlE.textContent = G.timeLeft <= 0 ? "Time's up!" : "Time Left";
  G.scoreShown = [...G.score];
  // the design holds one digit a side (0 - 0); TDM runs to 100, so the digits step 55 -> 44 -> 36 px to keep the
  // 176 px pill (C3)
  for (const [d, v, side] of [[dG, G.scoreShown[0], 0], [dP, G.scoreShown[1], 1]]) {
    const txt = String(v), n = txt.length;
    setT(d.e, txt);
    d.e.style.fontSize = (n === 1 ? 55 : n === 2 ? 44 : 36) + "px";
    const w = n === 1 ? 32 : n === 2 ? 52 : 63;
    d.e.style.width = w + "px";
    d.e.style.left = (side === 0 ? 925 - w : 988) + "px";
  }
  for (const p of centre) p.render(t);
}

// ------------------------------------------------------------------------------------------------ demos (for the videos)
const rowAt = (n) => () => [1866, ROWS[n].y + 23];
const kbAt = (n) => () => [KB[n].cap + KB[n].capW / 2, 1018];
const slotAt = (i) => () => [SLOT_X[i] + 62, 925];
const wheelAt = (i) => () => [960 + Math.cos(-Math.PI / 2 + (i * 2 * Math.PI) / 6) * 205, 540 + Math.sin(-Math.PI / 2 + (i * 2 * Math.PI) / 6) * 175];
const fire = (at) => ({ at, fn: () => act({ kind: "fire" }) });
const DEMOS = {
  rest: () => [],
  intro: () => [],
  fight: () => [
    fire(1.0), fire(1.1), fire(1.2), fire(1.3),
    { at: 1.5, fn: () => act({ kind: "damage", n: 45 }) },
    fire(2.0), fire(2.1), fire(2.2),
    { at: 2.4, fn: () => act({ kind: "kill", victim: "Yeti_og", by: "LiamBorn" }) },
    { at: 3.3, fn: () => act({ kind: "damage", n: 60 }) },
    { at: 3.9, fn: () => act({ kind: "damage", n: 70 }) },
    { at: 5.4, fn: () => act({ kind: "slot", i: 1 }) },
    fire(5.8), fire(6.05), fire(6.3),
    { at: 6.5, fn: () => act({ kind: "kill", victim: "theRealSanti", by: "LiamBorn" }) },
    { at: 7.2, fn: () => act({ kind: "kill", victim: "levi", by: "Salty_Alt" }) },
    { at: 8.1, fn: () => act({ kind: "reload" }) },
    { at: 9.4, fn: () => act({ kind: "grenade" }) },
    { at: 11.2, fn: () => act({ kind: "slot", i: 0 }) },
    { at: 11.8, fn: () => act({ kind: "melee" }) },
    { at: 12.2, fn: () => act({ kind: "kill", victim: "Salty_Alt", by: "LiamBorn" }) },
    { at: 13.4, fn: () => act({ kind: "slot", i: 3 }) },
  ],
  buttons: () => [
    { at: 1.6, fn: () => { G.alt = true; } },
    { at: 2.1, move: rowAt(0) }, { at: 2.5, click: () => act({ kind: "emote" }) },
    { at: 3.2, move: wheelAt(2) }, { at: 3.6, click: () => act({ kind: "emotePick", i: 2 }) },
    { at: 4.5, move: rowAt(1) }, { at: 4.85, click: () => act({ kind: "settings" }) },
    { at: 6.0, click: () => act({ kind: "settings" }) },
    { at: 6.6, move: rowAt(2) }, { at: 6.95, click: () => act({ kind: "slide" }) },
    { at: 8.1, move: rowAt(3) }, { at: 8.45, click: () => act({ kind: "inspect" }) },
    { at: 9.5, move: kbAt(0) }, { at: 9.85, click: () => act({ kind: "board", hold: true }) }, { at: 11.0, fn: () => act({ kind: "board", hold: false }) },
    { at: 11.4, move: kbAt(1) }, { at: 11.75, click: () => act({ kind: "reload" }) },
    { at: 12.9, move: kbAt(2) }, { at: 13.25, click: () => act({ kind: "melee" }) },
    { at: 14.2, move: slotAt(1) }, { at: 14.55, click: () => act({ kind: "slot", i: 1 }) },
    { at: 15.2, move: slotAt(2) }, { at: 15.55, click: () => act({ kind: "slot", i: 2 }) },
    { at: 16.2, move: slotAt(3) }, { at: 16.55, click: () => act({ kind: "slot", i: 3 }) },
    { at: 17.3, move: slotAt(0) }, { at: 17.65, click: () => act({ kind: "slot", i: 0 }) },
    { at: 18.4, move: rowAt(4) }, { at: 18.75, click: () => act({ kind: "lobby" }) },
    { at: 19.6, fn: () => { G.alt = false; } },
  ],
  clock: () => [
    { at: 1.0, fn: () => act({ kind: "kill", victim: "matt766", by: "rainBanana16" }) },
    { at: 2.6, fn: () => act({ kind: "kill", victim: "rainBanana16", by: "cosmicfox" }) },
    { at: 4.3, fn: () => act({ kind: "damage", n: 90 }) },
    { at: 5.0, fn: () => act({ kind: "damage", n: 80 }) },
    { at: 5.7, fn: () => act({ kind: "die" }) },
    { at: 5.75, fn: () => act({ kind: "kill", victim: "LiamBorn", by: "Salty_Alt" }) },
    { at: 11.6, fn: () => { G.timeLeft = 10.95; } },
    { at: 14.2, fn: () => act({ kind: "kill", victim: "wild_spark", by: "LiamBorn" }) },
  ],
};
const DEMO_START = { rest: { rest: -10 }, intro: { introAt: 0.6 }, fight: { rest: -10 }, buttons: { rest: -10 }, clock: { rest: -10, time: 34.4 } };
const DURATIONS = { rest: 3, intro: 6.5, fight: 15.5, buttons: 20.5, clock: 25.0 };
const CAPTIONS = {
  intro: [
    [0.6, 1.4, "Match start: the score pill stamps, then the roster splats on from the pill outward (the game's ¼-speed ink look)"],
    [1.4, 2.4, "Each card: splat, droplets fly home, rank, HP bar fills, kills pop"],
    [2.4, 3.6, "Your plate wipes in from the left; the health bar pours to 200 and the number counts up"],
    [3.6, 5.2, "The 4 slots deal in from the right, the gun in hand rises, its name stamps; the keys slide in"],
  ],
  fight: [
    [0.3, 1.5, "In a fight: the parts you drew, now reacting"],
    [1.5, 2.4, "Hit: the fill drops at once, the pale trail waits 0.35 s then catches up; your plate shakes"],
    [2.4, 3.3, "Your splat: your team's score punches, your card +1 and the enemy card greys with an X"],
    [3.3, 5.4, "Under 30 %: the live red colours, edges and pulse, plus your CRITICAL HEALTH! line"],
    [5.4, 7.2, "Switch (2): the held slot grows 115 → 128 px, the gun swings in, its name stamps"],
    [7.2, 8.1, "A teammate is splatted: their card greys out on your side"],
    [8.1, 9.4, "Reload (R): team ink rises in the held slot"],
    [9.4, 11.2, "Grenade (G, live): slot 3 greys until the tank has 50 ink again, then punches back"],
    [11.2, 13.4, "Quick Melee (F): an ink smack in front of you, 0.9 s cooldown on the F key"],
    [13.4, 15.5, "Special (4): its charge filled slot 4; READY shines; using it starts the live 5 s lock"],
  ],
  buttons: [
    [0.3, 2.1, "Every button in the frame works: by key, by tap, and by click while ALT frees the cursor"],
    [2.1, 4.4, "Emote (B): a 6-emote wheel (new)"],
    [4.4, 6.5, "Settings (K): opens the live Settings screen"],
    [6.5, 8.0, "Slide (C): a quick low dash (new); the key shows its 1.6 s cooldown"],
    [8.0, 9.4, "Inspect (V): the live gun inspect"],
    [9.4, 11.3, "Score-Board (TAB): the live Leaderboard while held; a click toggles it"],
    [11.3, 12.8, "Reload (R): the live reload, now shown"],
    [12.8, 14.1, "Quick Melee (F): short-range smack (new; the Special moves to 4 / Q)"],
    [14.1, 18.3, "Slots: 1-3 switch guns (live); 4 uses the Special"],
    [18.3, 20.5, "Lobby (L): the live row, kept under the column"],
  ],
  clock: [
    [0.3, 2.4, "Late in the match: cards swap places when ranks change"],
    [2.4, 4.2, "Under 1:00 the clock is yellow (live); the time punches at 0:30"],
    [4.2, 5.7, "You take two big hits..."],
    [5.7, 11.0, "...and get splatted: your plate, slots and keys dry away while the live death screen shows; the roster stays"],
    [11.0, 12.4, "Respawn: the bottom HUD splats back on (the live Reland cue); the Special locks 5 s"],
    [12.4, 25.0, "Last 10 s: the clock turns red and punches every second (the live countdown ring under the roster stays as it is)"],
  ],
};
const END_TEXT = {
  intro: ["The HUD is in", "Every part of GameplayNew landed with the game's ink motion: roster, score, clock, mode, your plate, the 4 slots, the key bar and the key column."],
  fight: ["One fight, every reaction", "Hits, splats, a switch, reload, grenade, quick melee and the Special all play on the GameplayNew parts. The kill feed, crosshair and the rest stay as they are."],
  buttons: ["Every button works", "Emote B, Settings K, Slide C, Inspect V, Score-Board TAB, Reload R, Quick Melee F, slots 1-4 and the kept Lobby L: by key, tap or click."],
  clock: ["Time's up", "The live match end show takes over from here, unchanged."],
};
let cur = { x: 1250, y: 760, from: null, to: null, at: 0, dur: 0.32, clickAt: -9 };
function runDemo(t) {
  if (!S.demo) { cursor.style.display = S.interactive && G.alt ? "" : "none"; return; }
  cursor.style.display = S.demoName === "buttons" && G.alt ? "" : "none";
  while (S.demo.length && S.demo[0].at <= t) {
    const s = S.demo.shift();
    if (s.move) { const [x, y] = s.move(); cur.from = [cur.x, cur.y]; cur.to = [x, y]; cur.at = s.at; cur.dur = 0.32; }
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
  const dt = Math.min(0.1, (now - last) / 1000) * (S.playing ? S.speed : 0); // keeps real time on slow / throttled frames
  last = now;
  if (dt > 0) tick(dt);
  requestAnimationFrame(loop);
}
function tick(dt) {
  S.t += dt;
  const t = S.t;
  runTimers(t);
  // the Special charges slowly while you paint (preview: a steady trickle)
  if (!G.dead && G.special < 1 && t >= G.specialLockUntil) G.special = Math.min(1, G.special + 0.035 * dt);
  runDemo(t);
  S.interactive = !S.recording && G.introAt !== null && t > G.introAt + 1.6;
  hud.classList.toggle("live", S.interactive);
  stage.classList.toggle("touch", S.device === "touch");
  stage.classList.toggle("pad", S.device === "pad");
  stage.classList.toggle("ghosts", S.ghosts);
  touchL.style.opacity = S.device === "touch" ? 1 : 0;
  renderTop(t, dt);
  renderCards(t, dt);
  renderPlayer(t, dt);
  renderSlots(t, dt);
  renderKeys(t, dt);
  for (const p of bottomParts()) p.render(t);
  // overlays
  board.style.opacity = G.tabHeld ? 1 : 0;
  const so = K.clamp((t - G.settingsAt) / 0.18, 0, 1);
  settingsBox.style.opacity = (G.settings ? so : 1 - so).toFixed(3);
  settingsBox.style.transform = `scale(${(G.settings ? K.lerp(0.9, 1, K.outBack(so)) : 1).toFixed(3)})`;
  const wa = K.clamp((t - G.emoteAt) / 0.16, 0, 1);
  const wv = G.emote ? K.outBack(wa) : 1 - wa;
  wheel.style.opacity = K.clamp(G.emote ? wa : 1 - wa, 0, 1).toFixed(3);
  wheel.style.transform = `scale(${(0.7 + 0.3 * wv).toFixed(3)})`;
  wheelOpts.forEach((o, i) => o.classList.toggle("on", G.emotePick === i));
  wheel.style.pointerEvents = G.emote ? "auto" : "none";
  const sl = t - G.slideAt;
  speedE.style.opacity = sl >= 0 && sl < 0.6 ? (0.8 * (1 - sl / 0.6)).toFixed(3) : 0;
  altChip.style.opacity = G.alt && S.device === "pc" ? 1 : 0;
  stepFx(t);
  const ta = t - toastAt;
  toastE.style.opacity = ta < 0 ? 0 : ta < 0.12 ? (ta / 0.12).toFixed(3) : ta < 1.9 ? 1 : Math.max(0, 1 - (ta - 1.9) / 0.3).toFixed(3);
  if (S.captions && S.demoName) {
    const c = (CAPTIONS[S.demoName] || []).find(([a, z]) => t >= a && t < z);
    captionE.classList.toggle("on", !!c);
    if (c && captionE.textContent !== c[2]) captionE.textContent = c[2];
  } else captionE.classList.remove("on");
  if (S.demoName && S.demoName !== "rest" && S.endAt === null && t >= DURATIONS[S.demoName] - 0.2 && !S.recording) {
    S.endAt = t; S.endText = END_TEXT[S.demoName];
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = S.endText[0];
    endCard.querySelector(".ec-sub").textContent = S.endText[1];
  }
  const clockP = document.getElementById("clock");
  if (clockP) clockP.textContent = S.demoName && S.demoName !== "rest" ? `${S.demoName}: ${t.toFixed(1)} s` : `${t.toFixed(1)} s · try the keys, or hold Alt in a real match to click (here the pointer is always free)`;
}

// capture hook: pause, then step the scene clock by hand (deterministic stills and video frames)
window.__gp = {
  S, tick,
  demo(name, captions = true) { S.recording = true; S.captions = captions; S.device = "pc"; S.ghosts = false; resetScene({ ...DEMO_START[name], demo: name }); S.playing = false; return name; },
  run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  // name: "rest", "rest:figma" (the Figma frame's own values on its background), "rest:ghosts", "rest:touch", "rest:pad"
  still(name, t) {
    const [n, look] = name.split(":");
    S.bg = look === "figma" ? "figma" : "match"; S.device = look === "touch" ? "touch" : look === "pad" ? "pad" : "pc"; S.ghosts = look === "ghosts";
    S.recording = true; S.captions = false; resetScene({ ...DEMO_START[n], demo: n }); S.playing = false;
    if (look === "figma") { // 0 - 0, 1:27, every card #1 / 31 with a 65 % bar, 25 / 200
      S.freezeClock = true; S.noRegen = true; G.timeLeft = 87; G.hp = 25; G.lastHitAt = 1e9;
      S.noRank = true;
      for (const c of cards) { c.kills = c.killsShown = 31; c.rankVal = c.rankShown = 1; if (!c.p.me) c.hp = c.hpShown = c.trail = 0.654; }
      G.score = [0, 0];
      cards.filter((c) => c.team === 0).forEach((c, i) => { c.xNow = CARD_X[0][i]; });
      cards.filter((c) => c.team === 1).forEach((c, i) => { c.xNow = CARD_X[1][i]; });
    }
    return this.run(t);
  },
  durations: DURATIONS,
  set(k, v) { S[k] = v; },
};

// ------------------------------------------------------------------------------------------------ controls
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; wrap.style.height = H * k + "px"; }
window.addEventListener("resize", fit);
const inStage = () => wrap.matches(":hover") || document.activeElement === wrap || wrap.contains(document.activeElement);
document.addEventListener("keydown", (e) => {
  if (e.target && ["INPUT", "SELECT", "TEXTAREA"].includes(e.target.tagName)) return;
  if (!inStage()) return;
  const k = e.key.toLowerCase();
  if (G.emote && ["1", "2", "3", "4", "5", "6"].includes(k)) act({ kind: "emotePick", i: +k - 1 });
  else if (["1", "2", "3", "4"].includes(k)) act({ kind: "slot", i: +k - 1 });
  else if (k === "q") act({ kind: "slot", i: 3 });
  else if (k === "b") act({ kind: "emote" });
  else if (k === "k") act({ kind: "settings" });
  else if (k === "c") act({ kind: "slide" });
  else if (k === "v") act({ kind: "inspect" });
  else if (k === "tab") { if (!e.repeat) act({ kind: "board", hold: true }); }
  else if (k === "r") act({ kind: "reload" });
  else if (k === "f") act({ kind: "melee" });
  else if (k === "g") act({ kind: "grenade" });
  else if (k === "l") act({ kind: "lobby" });
  else if (k === "h") act({ kind: "damage", n: 40 });
  else if (k === "j") splatRandomEnemy();
  else if (k === "escape") { G.emote = false; G.settings = false; G.emoteAt = G.settingsAt = S.t; }
  else return;
  e.preventDefault();
});
document.addEventListener("keyup", (e) => { if (e.key === "Tab") act({ kind: "board", hold: false }); });
wrap.addEventListener("pointerdown", () => { wrap.focus({ preventScroll: true }); });
wrap.addEventListener("wheel", (e) => {
  if (!S.interactive) return;
  e.preventDefault();
  act({ kind: "slot", i: (G.slot + (e.deltaY > 0 ? 1 : 2)) % 3, quiet: true }); // the wheel cycles guns 1-3 (live)
}, { passive: false });
stage.addEventListener("pointerdown", (e) => {
  if (!S.interactive || e.target.closest(".clk") || e.target.closest(".endcard")) return;
  act({ kind: "fire" }); // a click on empty space fires (preview only): the held gun kicks
});
function splatRandomEnemy() {
  const alive = cards.filter((c) => c.team === 1 && c.alive);
  if (alive.length) act({ kind: "kill", victim: alive[Math.floor(Math.random() * alive.length)].p.name, by: "LiamBorn" });
}

function setMode(mode, demo) { // mode: "rest" | "intro" | "demo"
  S.recording = false; S.captions = !!demo; S.playing = true;
  const p = document.getElementById("pause"); if (p) { p.textContent = "Pause"; p.setAttribute("aria-pressed", "false"); }
  document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.demo === demo)));
  if (mode === "demo") resetScene({ ...DEMO_START[demo], demo });
  else if (mode === "intro") resetScene({ introAt: 0.4 });
  else resetScene({ rest: -10 });
  wrap.focus({ preventScroll: true });
}
const on = (id, ev, fn) => { const e = document.getElementById(id); if (e) e.addEventListener(ev, fn); };
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => setMode("demo", b.dataset.demo)));
on("restart", "click", () => setMode("intro"));
on("ecReplay", "click", () => { const d = S.demoName; if (d && d !== "rest") setMode("demo", d); else setMode("intro"); });
on("speed", "change", (e) => { S.speed = +e.target.value; });
on("pause", "click", (e) => { S.playing = !S.playing; e.currentTarget.textContent = S.playing ? "Pause" : "Play"; e.currentTarget.setAttribute("aria-pressed", String(!S.playing)); });
document.querySelectorAll("[data-device]").forEach((b) => b.addEventListener("click", () => {
  S.device = b.dataset.device;
  document.querySelectorAll("[data-device]").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
}));
document.querySelectorAll("[data-bg]").forEach((b) => b.addEventListener("click", () => {
  S.bg = b.dataset.bg;
  document.querySelectorAll("[data-bg]").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
  bg.style.backgroundImage = `url(${asset(S.bg === "figma" ? "bg_figma.jpg" : "bg_arena1.jpg")})`;
}));
on("ghosts", "click", (e) => { S.ghosts = !S.ghosts; e.currentTarget.setAttribute("aria-pressed", String(S.ghosts)); });
on("dmg", "click", () => act({ kind: "damage", n: 40 }));
on("kill", "click", () => splatRandomEnemy());
on("ally", "click", () => {
  const alive = cards.filter((c) => c.team === 0 && c.alive && !c.p.me), foe = cards.filter((c) => c.team === 1 && c.alive);
  if (alive.length && foe.length) act({ kind: "kill", victim: alive[Math.floor(Math.random() * alive.length)].p.name, by: foe[Math.floor(Math.random() * foe.length)].p.name });
});
on("late", "click", () => { G.timeLeft = 31.5; });

// ------------------------------------------------------------------------------------------------ build + boot
ROSTER.forEach((p) => buildCard(p, p.team));
async function boot() {
  const pics = ["bg_arena1.jpg", "bg_figma.jpg", "clock.png", "splat_green.png", "splat_pink.png", "drop_green.png", "drop_pink.png",
    ...LOADOUT.map((l) => l.pic), ...ROSTER.map((p) => "av/" + p.av)];
  await Promise.all(pics.map((p) => new Promise((r) => { const i = new Image(); i.onload = i.onerror = r; i.src = asset(p); })));
  try { await document.fonts.load('40px "FredokaLocal"'); await document.fonts.load('40px "Fredoka One"'); } catch (_) { /* fallback face */ }
  fit();
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  setMode(reduced ? "rest" : "intro");
  if (reduced) { S.playing = false; const p = document.getElementById("pause"); if (p) { p.textContent = "Play"; p.setAttribute("aria-pressed", "true"); } }
  requestAnimationFrame((n) => { last = n; loop(n); });
  document.body.classList.add("ready");
  window.isReady = true;
}
boot();
