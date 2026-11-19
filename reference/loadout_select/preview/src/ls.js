// INKSHOT LoadoutSelect: the user's Figma frame (Splatoon UI > InkShot > "LoadoutSelect", group 1014:147), animated.
// Plan: reference/loadout_select/PLAN.md. Reference clip: reference/loadout_select/design_reference.mov (RIVALS).
//   "join":    the lobby SPAWN opened it. Weapons first (slots 1-3), then Abilities (X / G / Z), then it deploys.
//   "respawn": the same screen lands 0.55 s after a splat, above the live death card, filled with your loadout;
//              change a gun or an ability before the respawn wipe (or RESPAWN NOW).
//   "rarity":  a showcase list with one item of every rarity, hovered in turn.
// Motion: the game's InkSplat curves (kit.js). Feedback runs at full speed; slime only where it means something:
// a pick lands (a splat in the item's rarity colour + drips), the category changes (the heading melts, the next one
// splats in), the white stroke travels (a gooey stretch). Everything else is clean, like the Figma.
import * as K from "./kit.js";

const W = 1920, H = 1080;
const asset = (p) => (window.LS_ASSETS && window.LS_ASSETS[p]) || "art/" + p;
const INK_MINE = [255, 138, 20]; // Tangerine, the player's team (spawn wipe, heading splat)
const INK_ENEMY = [47, 91, 255]; // Cobalt, the killer's team (death border)
const rgba = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;

// ------------------------------------------------------------------------------------------------ data
// The five rarity looks, straight from the frame's Rarities stack (1015:297): a three-stop text gradient
// (bright, deep, bright, left to right), a 1.1 px black 28 % outline, a 0/2 black 42 % shadow and a blurred bar.
const TIERS = {
  Common: { c: ["#ffffff", "#9c9c9c", "#e0e0e0"], ink: [222, 226, 234], rank: 1 },
  Uncommon: { c: ["#70ff91", "#00bc2c", "#70ff91"], ink: [62, 232, 102], rank: 2 },
  Rare: { c: ["#6efff3", "#0095ff", "#6efff3"], ink: [44, 170, 255], rank: 3 },
  Epic: { c: ["#ff00ee", "#9900ff", "#ff00ee"], ink: [196, 40, 255], rank: 4 },
  Legendary: { c: ["#ffea00", "#ff8000", "#ffea00"], ink: [255, 176, 0], rank: 5 },
};
const tierGrad = (t) => `linear-gradient(90deg, ${TIERS[t].c[0]}, ${TIERS[t].c[1]}, ${TIERS[t].c[2]})`;

// Short names drop the "Ink " every gun shares (as the live Equip tiles do). Tiers: the preview's assumption until
// every item gets its own Rarity (PLAN D5); the same tiers the live HUD preview used.
const ITEMS = {
  InkAK: { name: "AK", tier: "Common", kind: "gun", pic: "guns/InkAK.png" },
  InkBurstRifle: { name: "Burst Rifle", tier: "Uncommon", kind: "gun", pic: "guns/InkBurstRifle.png" },
  InkShotgun: { name: "Shotgun", tier: "Rare", kind: "gun", pic: "guns/InkShotgun.png" },
  InkSniper: { name: "Sniper", tier: "Epic", kind: "gun", pic: "guns/InkSniper.png", price: 3000 },  // ItemCatalog coins
  InkPistol: { name: "Pistol", tier: "Common", kind: "gun", pic: "guns/InkPistol.png" },
  InkGrenade: { name: "Grenade", tier: "Common", kind: "tall", pic: "guns/InkGrenade.png" },
  InkRPG: { name: "RPG", tier: "Legendary", kind: "gun", pic: "guns/InkRPG.png", price: 3500 },
  TidalSlam: { name: "Tidal Slam", tier: "Rare", kind: "icon", pic: "ability_tidalslam.png" },
  InkTempest: { name: "Ink Tempest", tier: "Epic", kind: "icon", pic: "ability_inktempest.png" },
  Soon1: { name: "Rain Cloud", tier: "Common", kind: "icon", pic: "rain_cloud.png", soon: true },
  Soon2: { name: "Splash", tier: "Common", kind: "icon", pic: "ability_tidalslam.png", soon: true },
  Talon: { name: "Assassin's Talon", tier: "Legendary", kind: "user", pic: "render_user.png" },
};
// Weapons first, then Abilities (ask 2). As live (code_map/MAP.md B): 3 gun slots, 1 Primary, 2 Secondary, 3 Utility
// (Grenade / RPG, thrown with G); abilities = the lobby's Ability 1-3: X Special (Tidal Slam / Ink Tempest), then
// Rain Cloud and Splash, both SOON. Slots with fewer than 2 owned items and SOON slots are passed with a pulse.
const CATS = [
  { key: "Weapons", slots: [
    { key: "Primary", badge: "1", items: ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"] }, // no Random tile (user, 2026-10-17)
    { key: "Secondary", badge: "2", items: ["InkPistol"] },
    { key: "Utility", badge: "3", items: ["InkGrenade", "InkRPG"] },
  ] },
  { key: "Abilities", slots: [
    { key: "Special", badge: "X", items: ["TidalSlam", "InkTempest"] },
    { key: "Ability2", badge: "Z", items: ["Soon1"], soon: true },
    { key: "Ability3", badge: "", items: ["Soon2"], soon: true },
  ] },
];
const SHOWCASE = { key: "Showcase", badge: "1", items: ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG"] };
// The sample player bought the Burst Rifle, Shotgun and RPG; the Sniper (3,000) is still locked (as in the v2 videos).
const OWNED = new Set(["InkAK", "InkBurstRifle", "InkShotgun", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest"]);
const START = { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam", Ability2: "Soon1", Ability3: "Soon2" };
const slotDef = (c, i) => CATS[c].slots[i];
const choices = (def) => def.items;
const picksIn = (def) => def.items.filter((x) => OWNED.has(x)).length;
const hasChoice = (def) => !def.soon && picksIn(def) > 1;

// ------------------------------------------------------------------------------------------------ layout (design px)
// Figma positions relative to the 1920x1080 frame. Changes are marked (C#, PLAN §4).
const L = {
  title: { x: 960, y: 138.5, w: 690, h: 75 },                 // Group 481: pill 690x75 r40, "Map: …" Fredoka Bold 65
  head: { x: 960, y: 221.5, w: 460, h: 91 },                  // Categories: "Weapons" / "Abilities" Fredoka Bold 75
  chevDX: 236,                                                // (C6) category arrows + Q / E caps beside the heading
  slotY: 368.5, slot: 135, slotStep: 146,                     // Weapons&Abilities: 3 x 135, gap 11 (C1: centred on 960)
  stroke: 147,                                                // Rectangle 9756: 6 px white OUTSIDE, radius 5
  tileY: 539.5, tile: 125, tileStepX: 142, tileStepY: 146, perRow: 5, // Inventory: 125, gaps 17 / 21, 5 a row
  spawn: { x: 959.5, y: 842, w: 275, h: 100 },               // (C7) join only: your SPAWN button, Figma "Spawn" 1015:579 at (822, 792)
  hint: { x: 960, y: 922 },
};
const slotX = (i) => 960 + (i - 1) * L.slotStep;
function tileXY(k, n) {
  const row = Math.floor(k / L.perRow), col = k % L.perRow;
  const inRow = Math.min(L.perRow, n - row * L.perRow);
  return [960 + (col - (inRow - 1) / 2) * L.tileStepX, L.tileY + row * L.tileStepY];
}

// Respawn rules (TDM / CTF, as live, MAP.md E): RespawnReadyAt = death + 5, RespawnAt = ready + AutoGrace 5; MatchHud's
// SplatWipe covers from RespawnAt - 1.4 (or the RESPAWN NOW press) in 1.2 s and reveals in 1.8 s. The screen lands
// 0.55 s after the splat (EquipMotion OpenDelay) and locks when the cover starts (8.6 s).
const RULES = { open: 0.55, ready: 5, auto: 10, coverLead: 1.4, cover: 1.2, hold: 0.12, reveal: 1.8 };

// ------------------------------------------------------------------------------------------------ DOM helpers
const stage = document.getElementById("stage");
const wrap = document.getElementById("stageWrap");
function el(tag, cls, parent, html) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html !== undefined) e.innerHTML = html;
  (parent || stage).appendChild(e);
  return e;
}
const measureCtx = document.createElement("canvas").getContext("2d");
function fitFont(text, maxW, base, min = 9) {
  measureCtx.font = `${base}px "Fredoka One", "FredokaLocal", sans-serif`;
  const w = measureCtx.measureText(text).width;
  return Math.max(min, Math.min(base, (base * maxW) / Math.max(w, 1)));
}

// A positioned, animated part (AnchorPoint 0.5 like the game's templates); every effect folds into one scale.
class Part {
  constructor(e, x, y, w, h) {
    this.e = e; this.x = x; this.y = y; this.w = w; this.h = h;
    e.classList.add("abs");
    e.style.width = w + "px"; e.style.height = h + "px";
    this.appear = null; this.leave = null; this.hover = new K.Ease(0, 0.1, 0.12);
    this.pressAt = -99; this.punchAt = -99; this.punchPeak = 1.15; this.shakeAt = -99;
    this.rot = 0; this.lift = 4; this.hoverScale = 0.06; this.visible = true; this.alpha = 1; this.dx = 0; this.dy = 0;
    this.move = null; this.base = 1; this.breathe = 0; this.sx = 1; this.sy = 1;
  }
  land(at, preset, ts = 4, sign = 1, from) { this.appear = { at, preset, ts, sign, from }; this.leave = null; return this; }
  dryAt(at, ts = 4) { this.leave = { at, ts }; return this; }
  slide(at, x0, y0, dur = 0.3, ease = K.outCubic) { this.move = { at, x0, y0, dur, ease }; return this; }
  gone(t) { return this.leave && t - this.leave.at >= K.dryEnd(this.leave.ts); }
  render(t, dt) {
    let x = this.x + this.dx, y = this.y + this.dy, s = this.base, r = this.rot, a = this.alpha;
    if (this.move) {
      const u = K.clamp((t - this.move.at) / this.move.dur, 0, 1), k = this.move.ease(u);
      x = K.lerp(this.move.x0, x, k); y = K.lerp(this.move.y0, y, k);
    }
    if (this.appear) {
      const p = this.appear;
      const l = K.land(t - p.at, p.preset, p.ts, p.sign, p.from);
      s *= l.s; r += l.r; a *= l.a;
    }
    if (this.leave) { const d = K.dry(t - this.leave.at, this.leave.ts); s *= d.s; a *= d.a; }
    const h = this.hover.step(dt);
    if (this._h !== h) { this.e.style.setProperty("--h", h.toFixed(3)); this._h = h; }
    s *= 1 + this.hoverScale * h; y -= this.lift * h;
    s *= K.press(t - this.pressAt, 1);
    s *= K.punch(t - this.punchAt, this.punchPeak, 1);
    if (this.breathe) s *= 1 + 0.035 * this.breathe * (0.5 - 0.5 * Math.cos(t * Math.PI * 2 / 1.1));
    const ka = t - this.shakeAt;
    if (ka >= 0 && ka < 0.32) x += Math.sin(ka * 52) * 7 * (1 - ka / 0.32);
    const show = this.visible && a > 0.004 && s > 0.004;
    this.e.style.visibility = show ? "visible" : "hidden";
    if (!show) return;
    this.e.style.opacity = a.toFixed(3);
    this.e.style.transform = `translate(${(x - this.w / 2).toFixed(1)}px, ${(y - this.h / 2).toFixed(1)}px) rotate(${r.toFixed(2)}deg) scale(${(s * this.sx).toFixed(4)}, ${(s * this.sy).toFixed(4)})`;
  }
}

// ------------------------------------------------------------------------------------------------ backdrop
const bg = el("div", "bg");
const scrim = el("div", "scrim");
const borderCv = el("canvas", "border");
borderCv.width = W; borderCv.height = H;
const IMG = {};
function loadImg(p) {
  return new Promise((res) => { const i = new Image(); i.onload = () => { IMG[p] = i; res(i); }; i.onerror = () => res(null); i.src = asset(p); });
}
function tinted(img, color) {
  const c = document.createElement("canvas"); c.width = img.width; c.height = img.height;
  const g = c.getContext("2d");
  g.drawImage(img, 0, 0);
  g.globalCompositeOperation = "multiply"; g.fillStyle = rgba(color); g.fillRect(0, 0, c.width, c.height);
  g.globalCompositeOperation = "destination-in"; g.drawImage(img, 0, 0);
  return c;
}

// ------------------------------------------------------------------------------------------------ state
const S = {
  scene: "join", t: 0, speed: 1, playing: true, demo: null, demoName: null,
  cat: 0, slot: 0, phase: "open", picks: {}, interactive: false, hoverTile: -1,
  coverAt: null, coverWhy: null, lockedAt: null, endAt: null, endText: null, hudAt: null, bgSwapped: false,
  readyShown: false, captions: false, recording: false, catFlipAt: -99, showcase: false, changed: [],
};
const parts = { slots: [], dyingSlots: [], tiles: [], dyingTiles: [], death: [] };
let fx = [];

// ------------------------------------------------------------------------------------------------ frame build
const fxBack = el("div", "fx back");
const frame = el("div", "frame");
const title = new Part(el("div", "title", frame, `<span class="ttext">Map: Tidewater Plaza</span>`), L.title.x, L.title.y, L.title.w, L.title.h);
title.hoverScale = 0;
const headE = el("div", "head", frame, `<div class="hw cur">Weapons</div>`);
const head = new Part(headE, L.head.x, L.head.y, L.head.w, L.head.h);
head.hoverScale = 0;
const chevL = new Part(el("div", "chev l", frame, `<span class="kc">Q</span><span class="ar">&#8249;</span>`), L.head.x - L.chevDX, L.head.y + 4, 96, 70);
const chevR = new Part(el("div", "chev r", frame, `<span class="ar">&#8250;</span><span class="kc">E</span>`), L.head.x + L.chevDX, L.head.y + 4, 96, 70);
chevL.e.addEventListener("click", () => act({ kind: "cat", dir: -1 }));
chevR.e.addEventListener("click", () => act({ kind: "cat", dir: 1 }));
for (const c of [chevL, chevR]) {
  c.hoverScale = 0.08; c.lift = 0;
  c.e.addEventListener("pointerenter", () => { if (S.interactive) c.hover.target = 1; });
  c.e.addEventListener("pointerleave", () => { c.hover.target = 0; });
}
const strokeP = new Part(el("div", "stroke", frame), slotX(0), L.slotY, L.stroke, L.stroke);
strokeP.hoverScale = 0;
const strokeX = new K.Spring(slotX(0), 420, 30);
// your SPAWN button (user, 2026-10-17): a lime rounded rect + "SPAWN", drawn natively (no picture)
const spawnE = el("div", "btn spawn", frame, `<div class="face"></div><div class="stripes"></div><div class="label">SPAWN</div>`);
const spawnBtn = new Part(spawnE, L.spawn.x, L.spawn.y, L.spawn.w, L.spawn.h);
spawnBtn.hoverScale = 0.05; spawnBtn.lift = 2;
spawnE.addEventListener("pointerenter", () => { if (S.interactive) spawnBtn.hover.target = 1; });
spawnE.addEventListener("pointerleave", () => { spawnBtn.hover.target = 0; });
spawnE.addEventListener("click", () => act({ kind: "spawn" }));
const hintP = new Part(el("div", "hint", frame, ""), L.hint.x, L.hint.y, 900, 40);
hintP.hoverScale = 0;
const backE = el("div", "backbtn", frame, `<span class="kc small">Backspace</span> Back`);
const backBtn = new Part(backE, 170, 1012, 230, 60);
backBtn.hoverScale = 0.05;
backE.addEventListener("pointerenter", () => { if (S.interactive) backBtn.hover.target = 1; });
backE.addEventListener("pointerleave", () => { backBtn.hover.target = 0; });
backE.addEventListener("click", () => act({ kind: "back" }));

// Death screen (respawn only): the live SplattedScreen's border + SPLATTED BY card, unchanged.
const death = el("div", "death");
const dSplatCv = el("canvas", "dsplat", death); dSplatCv.width = 954; dSplatCv.height = 550;
const dSplat = new Part(dSplatCv, 1017, 850, 470, 271);
const dPill = new Part(el("div", "dpill", death, "SPLATTED BY"), 1017, 737, 300, 62); dPill.rot = -4;
const dName = new Part(el("div", "dname", death, "Matt0860"), 1017, 846, 420, 90);
const dAvatar = new Part(el("div", "well avatar", death, `<img src="${asset("killer_avatar.png")}" alt="">`), 695, 840, 156, 156);
const dCount = new Part(el("div", "well count", death, `<span>5</span>`), 1347, 840, 156, 156);
const dLabel = new Part(el("div", "dlabel", death, "Respawn"), 1347, 942, 300, 56);
const dHint = new Part(el("div", "dhint", death, `Hold <span class="kc">M</span> To Plan A SuperJump`), 973, 1015, 470, 56);
dCount.e.addEventListener("click", () => act({ kind: "respawnNow" }));
dLabel.e.addEventListener("click", () => act({ kind: "respawnNow" }));
parts.death.push(dPill, dSplat, dName, dAvatar, dCount, dLabel, dHint);
for (const p of parts.death) p.hoverScale = 0;

const fxFront = el("div", "fx front");
const hud = el("div", "hud");
const wipeCv = el("canvas", "wipe"); wipeCv.width = W / 2; wipeCv.height = H / 2;
const cursor = el("div", "cursor", stage, `<svg viewBox="0 0 24 24" width="40" height="40"><path d="M4 2 L4 20 L9 15 L12.5 22 L15.5 20.6 L12 13.8 L19 13.8 Z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>`);
const captionE = el("div", "caption", stage);
const toastE = el("div", "toast", stage);
const endCard = el("div", "endcard", stage, `<div class="ec-title"></div><div class="ec-sub"></div><button type="button" class="ec-btn" id="ecReplay">Replay</button>`);

// ------------------------------------------------------------------------------------------------ cells (slots + tiles)
// One look for both, as in the Figma: a 75 % dark base with a fading grey edge, the picture (guns oversized and
// tilted like the clip), the number / key top right, the name in its rarity colour over a blurred bar.
function cellHTML() {
  return `<div class="base"><div class="sweep"></div></div><img class="pic" alt=""><div class="num"></div>
    <div class="nm"><div class="bar"></div><div class="tx"></div><div class="spark s1"></div><div class="spark s2"></div><div class="spark s3"></div></div>
    <div class="check">&#10003;</div><div class="soon">SOON</div>`;
}
function setPic(img, item) {
  const it = ITEMS[item];
  img.src = asset(it.pic);
  img.className = "pic " + it.kind;
}
function setName(nm, item, size) {
  const it = ITEMS[item];
  const tx = nm.querySelector(".tx");
  const maxW = size * 0.87;
  tx.textContent = it.name; tx.dataset.t = it.name;
  tx.style.fontSize = fitFont(it.name, maxW, size * 0.111).toFixed(1) + "px";
  nm.classList.toggle("plain", !it.tier);
  nm.dataset.tier = it.tier || "";
  if (it.tier) nm.style.setProperty("--g", tierGrad(it.tier)); else nm.style.removeProperty("--g");
}
function fillCell(e, item, size, badge) {
  setPic(e.querySelector(".pic"), item);
  setName(e.querySelector(".nm"), item, size);
  e.querySelector(".num").textContent = badge || "";
  e.classList.toggle("soonc", !!ITEMS[item].soon);
}

// slots: built per category (3 each); the old row slides out when the category changes
function buildSlots(cat, at, from = 0) {
  for (const s of parts.slots) { s.dryAt(at, 1); s.slide(at, s.x, s.y, 0.01); s.e.style.pointerEvents = "none"; parts.dyingSlots.push(s); s.dx = 0; s.outAt = at; s.outDir = -from; }
  parts.slots = [];
  CATS[cat].slots.forEach((def, i) => {
    const e = el("div", "cell slot", frame, cellHTML());
    const p = new Part(e, slotX(i), L.slotY, L.slot, L.slot);
    p.hoverScale = 0.04; p.lift = 3; p.def = def; p.i = i;
    fillCell(e, shown(def.key), L.slot, def.badge);
    e.classList.toggle("soonc", !!def.soon);
    e.addEventListener("pointerenter", () => { if (S.interactive && !def.soon) p.hover.target = 1; });
    e.addEventListener("pointerleave", () => { p.hover.target = 0; });
    e.addEventListener("click", () => act({ kind: "slot", i }));
    if (from) p.slide(at + i * 0.05, slotX(i) + from * 70, L.slotY, 0.3);
    p.land(at + i * 0.05, K.Presets.Splat, from ? 1.6 : 2.2, i % 2 ? -1 : 1);
    parts.slots.push(p);
  });
}
const shown = (key) => S.picks[key];

// tiles: the list under the slots for the slot being edited (ask 3)
function buildTiles(def, at, ts = 1.5) {
  for (const tl of parts.tiles) { tl.dryAt(at, 1); tl.e.style.pointerEvents = "none"; parts.dyingTiles.push(tl); }
  parts.tiles = [];
  if (!def) return;
  const list = choices(def), n = list.length;
  const current = shown(def.key);
  list.forEach((item, k) => {
    const it = ITEMS[item];
    const locked = !it.soon && !OWNED.has(item);
    const e = el("div", "cell tile" + (locked ? " locked" : ""), frame, cellHTML()
      + (locked ? `<img class="lock" src="${asset("padlock.webp")}" alt=""><div class="price"><img src="${asset("coin.webp")}" alt="">${it.price.toLocaleString("en-US")}</div>` : ""));
    const [x, y] = tileXY(k, n);
    const p = new Part(e, x, y, L.tile, L.tile);
    p.item = item; p.k = k; p.locked = locked; p.lift = 4; p.hoverScale = 0.08;
    fillCell(e, item, L.tile, k < 9 ? String(k + 1) : k === 9 ? "0" : "");
    e.classList.toggle("current", item === current && S.scene !== "rarity");
    const landAt = at + 0.04 + k * 0.03;
    p.land(landAt, K.Presets.Panel, ts, 1, 0.82);
    p.slide(landAt, x, y + 26, 0.28);
    sweepAt(e, landAt + 0.12);
    e.addEventListener("pointerenter", () => { if (S.interactive) hoverTile(k); });
    e.addEventListener("pointerleave", () => { if (S.hoverTile === k) hoverTile(-1); });
    e.addEventListener("click", () => act({ kind: "pick", k }));
    parts.tiles.push(p);
  });
  S.hoverTile = -1;
}

// the diagonal shine that crosses a cell once (list in, hover); scene-clock driven
const sweeps = [];
function sweepAt(e, at, dur = 0.42) { const s = e.querySelector(".sweep"); if (s) sweeps.push({ e: s, at, dur }); }
function stepSweeps(t) {
  for (let i = sweeps.length - 1; i >= 0; i--) {
    const s = sweeps[i], u = (t - s.at) / s.dur;
    if (!s.e.isConnected || u > 1) { if (s.e.isConnected) s.e.style.opacity = 0; sweeps.splice(i, 1); continue; }
    if (u < 0) continue;
    s.e.style.opacity = (Math.sin(Math.PI * u) * 0.8).toFixed(3);
    s.e.style.transform = `translateX(${K.lerp(-160, 160, K.inOutSine(u)).toFixed(1)}%) rotate(18deg)`;
  }
}
function hoverTile(k) {
  if (S.hoverTile === k) return;
  S.hoverTile = k;
  parts.tiles.forEach((tl, i) => { tl.hover.target = i === k ? (tl.locked ? 0.35 : 1) : 0; tl.e.classList.toggle("hot", i === k); });
  const tl = parts.tiles[k];
  if (tl && !tl.locked) sweepAt(tl.e, S.t, 0.34);
}

// ------------------------------------------------------------------------------------------------ rarity name looks
// Common / Uncommon: still. Rare: the bar breathes. Epic: + a shine crosses the name every 3 s.
// Legendary: + every 2 s, and three sparkles twinkle. (Scene-clock driven, so recordings are exact.)
function stepNames(t) {
  for (const nm of frame.querySelectorAll(".nm")) {
    const tier = nm.dataset.tier;
    const r = tier ? TIERS[tier].rank : 0;
    const bar = nm.firstElementChild;
    bar.style.opacity = r >= 3 ? (0.72 + 0.28 * (0.5 + 0.5 * Math.sin(t * 2.6))).toFixed(3) : "1";
    let sx = 160;
    if (r >= 4) {
      const period = r === 5 ? 2 : 3, u = ((t + nm.offsetLeft * 0.001) % period) / 0.7;
      if (u < 1) sx = K.lerp(160, -60, K.inOutSine(u));
    }
    nm.style.setProperty("--sx", sx.toFixed(1) + "%");
    if (r === 5) {
      nm.querySelectorAll(".spark").forEach((s, i) => {
        const u = ((t * 0.9 + i * 0.37) % 1.2) / 0.6;
        const v = u < 1 ? Math.sin(Math.PI * u) : 0;
        s.style.opacity = v.toFixed(3); s.style.transform = `scale(${(0.3 + 0.7 * v).toFixed(3)}) rotate(${(t * 90).toFixed(0)}deg)`;
      });
    }
  }
}

// ------------------------------------------------------------------------------------------------ effects
function spray(layer, x, y, radius, color, count, ts, at, seed, opts = {}) {
  const list = K.drops(count, { Distance: [0.35, 0.95], Size: [10, 20], Hold: 0.25, ...opts }, seed);
  for (const d of list) {
    const e = el("div", "drop", layer);
    e.style.background = rgba(color);
    fx.push({ kind: "drop", e, x, y, d, radius, ts, at, opts });
  }
}
function inkRing(x, y, size, color, at, ts = 1) {
  const e = el("div", "inkring", fxFront);
  e.style.borderColor = rgba(color, 0.55);
  e.style.width = size + "px"; e.style.height = size + "px";
  fx.push({ kind: "ring", e, x, y, size, at, ts });
}
// a slime splat behind a cell: a blob in the item's rarity colour that lands, holds, then dries
function splat(x, y, size, color, at, seed, hold = 0.55, sy = 1) {
  const e = el("div", "splat", fxBack, `<svg viewBox="-110 -110 220 220" width="${size}" height="${size}"><path d="${K.blobPath(78, seed, 7, 0.2)}" fill="${rgba(color)}"/>
    <path d="${K.blobPath(78, seed, 7, 0.2)}" fill="none" stroke="${rgba(color.map((v) => v * 0.6))}" stroke-width="5" opacity="0.7"/>
    <ellipse cx="-30" cy="-34" rx="20" ry="8" fill="rgba(255,255,255,0.4)" transform="rotate(-30 -30 -34)"/></svg>`);
  fx.push({ kind: "splat", e, x, y, size, at, hold, sy });
}
// a drip: grows down from a cell's bottom edge, pinches, drops and falls (slime)
function drip(x, y, color, at, len = 30, wid = 12) {
  const e = el("div", "drip", fxBack);
  e.style.background = `linear-gradient(90deg, ${rgba(color.map((v) => v * 0.8))}, ${rgba(color)} 45%, ${rgba(color.map((v) => Math.min(255, v + 40)))} 60%, ${rgba(color.map((v) => v * 0.85))})`;
  fx.push({ kind: "drip", e, x, y, at, len, wid });
}
function flyer(item, x0, y0, w0, x1, y1, w1, at, dur = 0.28, arc = -130, onLand) {
  const e = el("img", "flyer pic " + ITEMS[item].kind, fxFront);
  e.src = asset(ITEMS[item].pic);
  e.style.visibility = "hidden";
  fx.push({ kind: "fly", e, x0, y0, w0, x1, y1, w1, at, dur, arc, onLand });
}
function stepFx(t) {
  const current = fx;
  fx = [];
  const kept = current.filter((f) => {
    const age = t - f.at;
    if (f.kind === "drop") {
      const p = K.drop(age, f.d, f.radius, f.opts, f.ts);
      if (age > 0 && !p) { f.e.remove(); return false; }
      if (!p) { f.e.style.visibility = "hidden"; return true; }
      f.e.style.visibility = "visible";
      f.e.style.opacity = p.a.toFixed(3);
      f.e.style.width = p.w.toFixed(1) + "px"; f.e.style.height = p.h.toFixed(1) + "px";
      f.e.style.transform = `translate(${(f.x + p.x - p.w / 2).toFixed(1)}px, ${(f.y + p.y - p.h / 2).toFixed(1)}px) rotate(${p.rot.toFixed(1)}deg)`;
      return true;
    }
    if (f.kind === "ring") {
      const b = K.burst(age, f.ts);
      if (age > 0.4 * f.ts) { f.e.remove(); return false; }
      f.e.style.visibility = age > 0 ? "visible" : "hidden";
      f.e.style.opacity = b.a.toFixed(3);
      f.e.style.transform = `translate(${f.x - f.size / 2}px, ${f.y - f.size / 2}px) scale(${b.s.toFixed(3)})`;
      return true;
    }
    if (f.kind === "splat") {
      if (age < 0) { f.e.style.visibility = "hidden"; return true; }
      const l = K.land(age, K.Presets.Splat, 1, 1, 0.3);
      const fade = K.clamp((age - f.hold) / 0.35, 0, 1);
      if (fade >= 1) { f.e.remove(); return false; }
      const s = l.s * (1 - 0.12 * fade);
      f.e.style.visibility = "visible";
      f.e.style.opacity = (l.a * (1 - fade)).toFixed(3);
      f.e.style.transform = `translate(${f.x - f.size / 2}px, ${f.y - f.size / 2}px) rotate(${l.r.toFixed(1)}deg) scale(${s.toFixed(3)}, ${(s * f.sy).toFixed(3)})`;
      return true;
    }
    if (f.kind === "drip") {
      // 0-0.42 s grow, 0.42-0.55 pinch, then the drop falls 160 px and fades; the stub on the edge shrinks away
      if (age < 0) { f.e.style.visibility = "hidden"; return true; }
      if (age > 1.15) { f.e.remove(); return false; }
      let h, w = f.wid, y = f.y, a = 1, br = "50% 50% 50% 50% / 40% 40% 60% 60%";
      if (age < 0.42) { h = f.len * K.outCubic(age / 0.42); }
      else if (age < 0.55) { const u = (age - 0.42) / 0.13; h = f.len * (1 + 0.15 * u); w = f.wid * (1 - 0.18 * u); }
      else { const u = age - 0.55; h = f.len * 0.7; w = f.wid * 0.92; y = f.y + f.len * 0.45 + 900 * u * u; a = 1 - K.clamp(u / 0.6, 0, 1); br = "50%  50% 50% 50% / 45% 45% 55% 55%"; }
      f.e.style.visibility = "visible";
      f.e.style.opacity = a.toFixed(3);
      f.e.style.borderRadius = br;
      f.e.style.width = w.toFixed(1) + "px"; f.e.style.height = Math.max(1, h).toFixed(1) + "px";
      f.e.style.transform = `translate(${(f.x - w / 2).toFixed(1)}px, ${(y - 4).toFixed(1)}px)`;
      return true;
    }
    if (f.kind === "fly") {
      const u = K.clamp(age / f.dur, 0, 1);
      if (age < 0) { f.e.style.visibility = "hidden"; return true; }
      if (u >= 1) { f.e.remove(); if (f.onLand) f.onLand(); return false; }
      const k = K.outCubic(u);
      const cx = (f.x0 + f.x1) / 2, cy = Math.min(f.y0, f.y1) + f.arc;
      const x = (1 - k) * (1 - k) * f.x0 + 2 * (1 - k) * k * cx + k * k * f.x1;
      const y = (1 - k) * (1 - k) * f.y0 + 2 * (1 - k) * k * cy + k * k * f.y1;
      const w = K.lerp(f.w0, f.w1, k);
      f.e.style.visibility = "visible";
      f.e.style.width = w + "px"; f.e.style.height = w + "px";
      f.e.style.transform = `translate(${x - w / 2}px, ${y - w / 2}px) rotate(${K.lerp(-12, 0, k)}deg)`;
      return true;
    }
    if (f.kind === "tag") {
      if (age > 0.8) { f.e.remove(); return false; }
      const a = age < 0.12 ? age / 0.12 : age > 0.64 ? 1 - (age - 0.64) / 0.16 : 1;
      f.e.style.opacity = K.clamp(a, 0, 1).toFixed(3);
      f.e.style.transform = `translateY(${(8 * (1 - K.outCubic(K.clamp(age / 0.12, 0, 1)))).toFixed(1)}px)`;
      return true;
    }
    if (f.kind === "melt") {
      // the old heading melts: stretches down, slides, fades (0.42 s); three white drips fall from it
      const u = K.clamp(age / 0.32, 0, 1);
      if (age < 0) return true;
      if (u >= 1) { f.e.remove(); return false; }
      const k = K.outCubic(u);
      f.e.style.opacity = (1 - k).toFixed(3);
      f.e.style.transform = `translate(${f.x - f.w / 2}px, ${(f.y - f.h / 2 + 14 * k).toFixed(1)}px) scale(${(1 - 0.06 * k).toFixed(3)}, ${(1 + 0.3 * k).toFixed(3)})`;
      return true;
    }
    return true;
  });
  fx = kept.concat(fx);
}

// ------------------------------------------------------------------------------------------------ flow
function resetScene(scene, opts = {}) {
  S.scene = scene; S.t = 0; S.phase = "open"; S.cat = 0; S.slot = 0;
  S.coverAt = null; S.coverWhy = null; S.lockedAt = null; S.endAt = null; S.endText = null; S.hudAt = null; S.bgSwapped = false;
  S.readyShown = false; S.changed = []; S.catFlipAt = -99;
  S.picks = { ...START };
  if (scene === "respawn") Object.assign(S.picks, { Primary: "InkBurstRifle", Utility: "InkRPG", Special: "InkTempest" });
  S.showcase = scene === "rarity";
  S.demoName = opts.demo || null;
  S.demo = opts.demo ? DEMOS[opts.demo]() : null;
  timers = [];
  for (const f of fx) f.e.remove();
  fx = []; sweeps.length = 0;
  for (const p of [...parts.tiles, ...parts.dyingTiles, ...parts.slots, ...parts.dyingSlots]) p.e.remove();
  parts.tiles = []; parts.dyingTiles = []; parts.slots = []; parts.dyingSlots = [];
  hud.innerHTML = ""; hud.classList.remove("on"); hudPops = [];
  endCard.classList.remove("on"); captionE.classList.remove("on");
  const respawn = scene === "respawn";
  bg.style.backgroundImage = `url(${asset(respawn ? "bg_arena2.jpg" : scene === "rarity" ? "bg_figma.jpg" : "bg_lobby.jpg")})`;
  death.style.display = respawn ? "" : "none";
  borderCv.style.display = respawn ? "" : "none";
  title.e.querySelector(".ttext").textContent = scene === "rarity" ? "Map: Test Map" : "Map: Tidewater Plaza"; // Catalog.mapName
  const open = respawn ? RULES.open : 0.05;
  title.land(open, K.Presets.Panel, 2); title.slide(open, L.title.x, L.title.y - 34, 0.32);
  setHeading(0, null);
  head.land(open + 0.08, K.Presets.Stamp, 2);
  chevL.land(open + 0.2, K.Presets.Dot, 2); chevR.land(open + 0.24, K.Presets.Dot, 2);
  if (S.showcase) {
    buildShowcase(open + 0.14);
  } else {
    buildSlots(0, open + 0.14);
    const first = firstChoiceSlot(0, 0);
    S.slot = first;
    strokeX.set(slotX(first)); strokeP.x = slotX(first); strokeP.visible = true;
    strokeP.land(open + 0.42, K.Presets.Dot, 2);
    buildTiles(slotDef(0, first), open + 0.3, 2);
  }
  spawnBtn.move = null; hintP.move = null; // the first list places the footer without a slide
  spawnE.style.display = backE.style.display = scene === "join" ? "" : "none";
  backBtn.land(open + 0.4, K.Presets.Panel, 2); backBtn.leave = null;
  spawnBtn.land(open + 0.36, K.Presets.Splat, 2); spawnBtn.breathe = 0;
  hintP.e.innerHTML = hintText();
  hintP.land(open + 0.5, K.Presets.Panel, 2);
  hintP.visible = scene !== "respawn";
  for (const p of [title, head, chevL, chevR, strokeP, spawnBtn, hintP]) p.leave = null;
  // death screen entrance (as live: the border slams from x1.3, the card parts land 0.1-0.85 s)
  dPill.land(0.18, K.Presets.Stamp, 4); dSplat.land(0.1, K.Presets.Splat, 4); dName.land(0.3, K.Presets.Stamp, 4);
  dAvatar.land(0.45, K.Presets.Splat, 4, -1); dCount.land(0.55, K.Presets.Splat, 4); dLabel.land(0.7, K.Presets.Stamp, 4);
  dHint.land(0.85, K.Presets.Panel, 4);
  if (opts.at !== undefined) fastForward(opts.at);
}
function buildShowcase(at) {
  // one row of real guns, one per rarity (Common -> Legendary), with the Figma placeholder in slot 1
  S.picks.Showcase = "Talon";
  const e = el("div", "cell slot", frame, cellHTML());
  const p = new Part(e, slotX(1), L.slotY, L.slot, L.slot); p.def = SHOWCASE; p.i = 1; p.hoverScale = 0;
  fillCell(e, "Talon", L.slot, "1");
  p.land(at, K.Presets.Splat, 2.2);
  parts.slots.push(p);
  S.slot = 0;
  strokeX.set(slotX(1)); strokeP.x = slotX(1); strokeP.visible = true; strokeP.land(at + 0.3, K.Presets.Dot, 2);
  buildTiles(SHOWCASE, at + 0.16, 2);
}
function hintText() {
  if (S.scene === "join") return `Pick your <b>weapons</b>, then your <b>abilities</b> &nbsp;·&nbsp; <span class="kc">1</span>–<span class="kc">5</span> pick &nbsp;·&nbsp; <span class="kc">F</span> spawn now`;
  if (S.scene === "rarity") return `Every name wears its rarity: <b class="t1">Common</b> · <b class="t2">Uncommon</b> · <b class="t3">Rare</b> · <b class="t4">Epic</b> · <b class="t5">Legendary</b>`;
  return "";
}
function setHeading(cat, at) {
  const label = CATS[cat].key;
  const cur = headE.querySelector(".hw.cur");
  if (at === null || !cur) { headE.innerHTML = `<div class="hw cur">${label}</div>`; return; }
  // the old word melts (slime), the new one stamps in with a team-ink splat behind it
  const old = el("div", "hw melt", fxFront, cur.textContent);
  const r = 1;
  old.style.width = L.head.w + "px"; old.style.height = L.head.h + "px";
  fx.push({ kind: "melt", e: old, x: L.head.x, y: L.head.y, w: L.head.w, h: L.head.h, at });
  [-90, 6, 104].forEach((dx, i) => drip(L.head.x + dx, L.head.y + 30, [246, 246, 250], at + 0.04 + i * 0.05, 26 + i * 6, 10 * r));
  cur.textContent = label;
  head.land(at + 0.16, K.Presets.Stamp, 1.6);
  splat(L.head.x, L.head.y + 6, 420, INK_MINE, at + 0.14, 77 + cat * 13, 0.6, 0.42);
  spray(fxBack, L.head.x, L.head.y + 6, 190, INK_MINE, 8, 1, at + 0.16, 410 + cat * 29, { Squash: 0.4, Size: [10, 18] });
}
function fastForward(t) { S.t = t; for (const p of allParts()) p.hover.v = p.hover.target = 0; }
function allParts() { return [title, head, chevL, chevR, ...parts.slots, ...parts.dyingSlots, strokeP, ...parts.tiles, ...parts.dyingTiles, spawnBtn, hintP, backBtn, ...parts.death]; }
function firstChoiceSlot(cat, from) {
  for (let i = from; i < 3; i++) if (hasChoice(slotDef(cat, i))) return i;
  return -1;
}

function act(a) {
  if (S.demo && !a.fromDemo) { S.demo = null; S.demoName = null; captionE.classList.remove("on"); }
  const t = S.t;
  if (a.kind === "respawnNow") {
    const td = t;
    if (S.scene === "respawn" && td >= RULES.ready && S.coverAt === null && td < RULES.auto - 0.3) { dCount.pressAt = t; beginCover(t, "Respawn Now"); }
    return;
  }
  if (!S.interactive) return;
  if (a.kind === "pick") {
    const tile = parts.tiles[a.k]; if (!tile) return;
    if (tile.locked) { tile.pressAt = t; tile.shakeAt = t; toast(`${ITEMS[tile.item].name} is locked: buy it in the Weapons screen for ${ITEMS[tile.item].price.toLocaleString("en-US")} coins`, t); return; }
    if (S.showcase) { tile.pressAt = t; pickShowcase(tile, t + 0.06); return; }
    tile.pressAt = t;
    pick(tile, t + 0.06);
  } else if (a.kind === "slot") {
    const s = parts.slots[a.i]; if (!s || S.showcase) return;
    if (s.def.soon) { s.shakeAt = t; toast("Ability 2 is coming soon", t); return; }
    s.pressAt = t;
    if (!hasChoice(s.def)) { s.shakeAt = t; toast(`${ITEMS[shown(s.def.key)].name} is your only ${s.def.key.toLowerCase()} for now`, t); return; }
    goSlot(a.i, t + 0.04);
  } else if (a.kind === "cat") {
    if (S.showcase) return;
    const c = S.cat + a.dir;
    (a.dir < 0 ? chevL : chevR).pressAt = t;
    if (c < 0 || c >= CATS.length) { (a.dir < 0 ? chevL : chevR).shakeAt = t; return; }
    switchCat(c, t + 0.04, a.dir);
  } else if (a.kind === "move") {
    if (S.showcase) return;
    let i = (S.phase === "ready" ? (a.dir > 0 ? -1 : 3) : S.slot) + a.dir;
    while (i >= 0 && i < 3 && !hasChoice(slotDef(S.cat, i))) i += a.dir;
    if (i >= 0 && i < 3) goSlot(i, t);
  } else if (a.kind === "spawn") {
    if (S.scene !== "join") return;
    spawnBtn.pressAt = t;
    beginCover(t + 0.12, "Spawn");
  } else if (a.kind === "back") {
    if (S.scene !== "join") return;
    backBtn.pressAt = t;
    closeFrame(t + 0.08); S.lockedAt = t + 0.08;
    S.endAt = t + 0.9; S.endText = ["Back to the lobby", "Back closes the screen without deploying; your picks so far are kept for the next SPAWN."];
  }
}

// a pick: the picture flies tile -> slot, lands with a splat + drips in the item's rarity colour, then the stroke
// moves on to the next slot that has a choice; after the last weapon, the category turns to Abilities
function pick(tile, at) {
  const def = slotDef(S.cat, S.slot), slot = parts.slots[S.slot], item = tile.item;
  const before = shown(def.key);
  S.picks[def.key] = item;
  if (before !== item) S.changed.push(ITEMS[item].name);
  parts.tiles.forEach((tl) => tl.e.classList.toggle("current", tl === tile));
  const fly = 0.28;
  flyer(item, tile.x, tile.y - 4, L.tile, slot.x, slot.y, L.slot, at, fly, -120, () => landInSlot(slot, def, item));
  const t1 = at + fly + 0.14;
  setTimeoutT(t1, () => advance(S.cat, S.slot + 1));
}
function landInSlot(slot, def, item) {
  const t = S.t;
  fillCell(slot.e, item, L.slot, def.badge);
  slot.punchAt = t; slot.punchPeak = 1.14;
  const tier = ITEMS[item].tier, color = tier ? TIERS[tier].ink : [240, 240, 244];
  splat(slot.x, slot.y + 6, 236, color, t, 31 + slot.i * 7 + (item.length * 3), 0.5);
  spray(fxBack, slot.x, slot.y, 92, color, 7, 1, t, 300 + slot.i * 7 + item.length);
  drip(slot.x - 34, slot.y + L.slot / 2 - 2, color, t + 0.06, 30, 13);
  drip(slot.x + 22, slot.y + L.slot / 2 - 2, color, t + 0.14, 22, 10);
  inkRing(slot.x, slot.y, L.slot + 36, color, t, 1);
  sweepAt(slot.e, t + 0.05, 0.4);
}
function advance(cat, from) {
  if (S.coverAt !== null) return;
  // single-choice and SOON slots on the way are passed with a pulse
  let i = from;
  const passed = [];
  while (i < 3 && !hasChoice(slotDef(cat, i))) { passed.push(i); i++; }
  passed.forEach((k, n) => setTimeoutT(S.t + n * 0.16, () => { const s = parts.slots[k]; if (s) { s.punchAt = S.t; s.punchPeak = 1.07; passTag(s); } }));
  const when = S.t + passed.length * 0.16;
  if (i < 3) { setTimeoutT(when, () => goSlot(i, S.t)); return; }
  // end of this category
  if (cat + 1 < CATS.length && (S.scene === "join" || S.phase !== "ready")) {
    setTimeoutT(when + 0.05, () => {
      parts.slots.forEach((s, k) => setTimeoutT(S.t + k * 0.06, () => { s.punchAt = S.t; s.punchPeak = 1.07; }));
      setTimeoutT(S.t + 0.24, () => switchCat(cat + 1, S.t, 1, true));
    });
  } else setTimeoutT(when + 0.05, () => becomeReady(S.t));
}
function passTag(s) {
  const def = s.def;
  const e = el("div", "passtag", fxFront, def.soon ? "SOON" : "ONLY ONE");
  e.style.left = (s.x - 60) + "px"; e.style.top = (s.y - L.slot / 2 - 30) + "px";
  fx.push({ kind: "tag", e, at: S.t });
}
function goSlot(i, at) {
  const from = S.phase === "ready" ? null : S.slot;
  S.slot = i; S.phase = "pick";
  strokeP.visible = true; strokeP.leave = null;
  if (from === null || !strokeP.appear) { strokeX.set(slotX(i)); strokeP.land(at, K.Presets.Dot, 1); }
  else strokeX.target = slotX(i);
  parts.slots.forEach((s, k) => s.e.classList.toggle("editing", k === i));
  buildTiles(slotDef(S.cat, i), at, 1.5);
}
function switchCat(c, at, dir, guided = false) {
  if (c === S.cat) return;
  S.catFlipAt = at;
  setHeading(c, at);
  S.cat = c;
  buildSlots(c, at + 0.1, dir);
  const first = firstChoiceSlot(c, 0);
  if (first < 0) { buildTiles(null, at); strokeP.dryAt(at, 1); S.phase = "ready"; return; }
  // the stroke drops onto the new row's first choice slot after the slots arrive
  S.slot = first; S.phase = "pick";
  strokeP.dryAt(at, 1);
  setTimeoutT(at + 0.32, () => { strokeX.set(slotX(first)); strokeP.leave = null; strokeP.visible = true; strokeP.land(S.t, K.Presets.Dot, 1); });
  buildTiles(slotDef(c, first), at + 0.18, 1.5);
  if (guided) {
    const passed = [];
    for (let k = 0; k < first; k++) passed.push(k);
    passed.forEach((k) => setTimeoutT(at + 0.45, () => passTag(parts.slots[k])));
  }
}
function becomeReady(at) {
  S.phase = "ready";
  strokeP.dryAt(at, 1);
  for (const tl of parts.tiles) tl.e.classList.add("dim");
  parts.slots.forEach((s, i) => setTimeoutT(at + 0.04 + i * 0.07, () => { s.punchAt = S.t; s.punchPeak = 1.07; }));
  if (S.scene === "join") {
    setTimeoutT(at + 0.2, () => { spawnBtn.punchAt = S.t; spawnBtn.punchPeak = 1.1; sweepBtn(spawnE, S.t); });
    setTimeoutT(at + 0.6, () => { if (S.phase === "ready") beginCover(S.t, "Ready"); }); // D4 A: like the clip
  }
}
function pickShowcase(tile, at) {
  const slot = parts.slots[0];
  parts.tiles.forEach((tl) => tl.e.classList.toggle("current", tl === tile));
  flyer(tile.item, tile.x, tile.y - 4, L.tile, slot.x, slot.y, L.slot, at, 0.28, -120, () => landInSlot(slot, SHOWCASE, tile.item));
}
const btnSweeps = [];
function sweepBtn(e, at) { btnSweeps.push({ e: e.querySelector(".stripes"), at }); }
function stepBtnSweeps(t) {
  for (let i = btnSweeps.length - 1; i >= 0; i--) {
    const s = btnSweeps[i], u = (t - s.at) / 0.4;
    if (u > 1) { s.e.style.opacity = 0; btnSweeps.splice(i, 1); continue; }
    if (u < 0) continue;
    s.e.style.opacity = (Math.sin(Math.PI * u) * 0.85).toFixed(3);
    s.e.style.backgroundPosition = `${K.lerp(130, -30, K.outCubic(u)).toFixed(1)}% 0`;
  }
}
function beginCover(t, why) {
  if (S.coverAt !== null) return;
  S.coverAt = t; S.coverWhy = why; S.lockedAt = t;
  closeFrame(t);
}
function closeFrame(t) {
  S.interactive = false;
  const all = [title, head, chevL, chevR, spawnBtn, hintP, backBtn, ...parts.tiles];
  all.forEach((p, i) => p.dryAt(t + Math.min(i, 10) * 0.012, 1.4));
  parts.slots.forEach((s, i) => s.dryAt(t + 0.05 + i * 0.03, 1.4));
  strokeP.dryAt(t, 1);
}
let toastAt = -99;
function toast(text, at) { toastE.textContent = text; toastAt = at; }

// timers on the scene clock (so slow motion, pause and recording work)
let timers = [];
function setTimeoutT(at, fn) { timers.push({ at, fn }); }
function runTimers(t) {
  for (let guard = 0; guard < 8; guard++) {
    const due = timers.filter((x) => x.at <= t);
    if (!due.length) return;
    timers = timers.filter((x) => x.at > t);
    due.sort((a, b) => a.at - b.at).forEach((x) => x.fn());
  }
}

// ------------------------------------------------------------------------------------------------ deploy / respawn wipe
function drawWipe(t) {
  const g = wipeCv.getContext("2d");
  g.clearRect(0, 0, wipeCv.width, wipeCv.height);
  if (S.coverAt === null) return;
  const age = t - S.coverAt;
  const cover = RULES.cover, hold = RULES.hold, reveal = RULES.reveal;
  if (age < 0 || age > cover + hold + reveal + 0.05) return;
  g.save();
  g.scale(wipeCv.width / W, wipeCv.height / H);
  const blobs = [[960, 540, 1150, 0], [380, 260, 560, 0.08], [1560, 300, 600, 0.16], [520, 860, 600, 0.24], [1460, 840, 640, 0.3]];
  const bits = [[240, 120, 90, 0.05], [1720, 140, 110, 0.12], [140, 640, 100, 0.2], [1800, 620, 120, 0.22], [980, 70, 80, 0.1], [960, 1010, 110, 0.28], [700, 330, 70, 0.18], [1240, 760, 80, 0.26]];
  for (const [x, y, r, d] of [...blobs, ...bits]) {
    const u = K.clamp((age - d) / Math.max(0.2, cover - d), 0, 1);
    if (u <= 0) continue;
    const p = K.land(u * 0.2 * 4, K.Presets.Wipe, 4);
    blob(g, x, y, r * p.s, INK_MINE, (x * 7 + y) | 0);
  }
  if (age > cover + hold) {
    const u = K.clamp((age - cover - hold) / reveal, 0, 1);
    const rr = 1250 * (0.55 * u * u + 0.45 * Math.pow(u, 4)) + 4;
    g.globalCompositeOperation = "destination-out";
    blob(g, 960, 540, rr, [0, 0, 0], 4242);
    g.globalCompositeOperation = "source-over";
    if (u < 1) { g.lineWidth = 26; g.strokeStyle = rgba([180, 90, 10], 0.9 * (1 - u)); blobPath2(g, 960, 540, rr + 8, 4242); g.stroke(); }
  }
  g.restore();
}
function blobPath2(g, x, y, r, seed) {
  const n = 28, rnd = K.rng(seed);
  const amp = Array.from({ length: 5 }, () => 0.04 + rnd() * 0.06), ph = Array.from({ length: 5 }, () => rnd() * 6.28);
  g.beginPath();
  for (let i = 0; i <= n; i++) {
    const a = (i / n) * Math.PI * 2;
    let k = 1; for (let j = 0; j < 5; j++) k += amp[j] * Math.sin(a * (j + 2) + ph[j]);
    const px = x + Math.cos(a) * r * k, py = y + Math.sin(a) * r * k;
    if (i === 0) g.moveTo(px, py); else g.lineTo(px, py);
  }
  g.closePath();
}
function blob(g, x, y, r, color, seed) {
  blobPath2(g, x, y, r, seed);
  if (color[0] === 0 && color[1] === 0 && color[2] === 0) { g.fillStyle = "#000"; g.fill(); return; }
  const gr = g.createRadialGradient(x - r * 0.25, y - r * 0.3, r * 0.05, x, y, r * 1.05);
  gr.addColorStop(0, rgba([Math.min(255, color[0] + 40), Math.min(255, color[1] + 50), Math.min(255, color[2] + 40)]));
  gr.addColorStop(0.7, rgba(color));
  gr.addColorStop(1, rgba([color[0] * 0.72, color[1] * 0.62, color[2] * 0.6]));
  g.fillStyle = gr; g.fill();
  g.lineWidth = Math.max(4, r * 0.025); g.strokeStyle = rgba([color[0] * 0.55, color[1] * 0.45, color[2] * 0.4], 0.8); g.stroke();
  g.beginPath(); g.ellipse(x - r * 0.38, y - r * 0.42, r * 0.16, r * 0.07, -0.6, 0, Math.PI * 2);
  g.fillStyle = "rgba(255,255,255,0.32)"; g.fill();
}

// ------------------------------------------------------------------------------------------------ HUD after the spawn
// A simplified live GameplayHUDNew: gun slots 1-3 bottom right (the held one 110), abilities X / G / Z, the held
// gun's name in its rarity colour.
let hudPops = [];
function showHud(t) {
  hud.innerHTML = "";
  hud.classList.add("on");
  hudPops = [];
  const p = S.picks;
  const guns = [p.Primary, p.Secondary, p.Utility];
  const row = el("div", "hrow guns", hud);
  guns.forEach((g, i) => {
    const c = el("div", "hcell" + (i === 0 ? " held" : ""), row, `<div class="base"></div><img class="pic ${ITEMS[g].kind}" src="${asset(ITEMS[g].pic)}" alt=""><div class="num">${i + 1}</div>`);
    hudPops.push({ e: c, at: t + 0.06 * i });
  });
  const held = el("div", "nm hname", hud, `<div class="bar"></div><div class="tx"></div>`);
  setName(held, guns[0], 300); held.querySelector(".tx").style.fontSize = "26px";
  const ab = el("div", "hrow abil", hud);
  [["X", p.Special], ["G", p.Utility], ["Z", "Soon1"]].forEach(([key, item], i) => {
    const c = el("div", "hcell" + (ITEMS[item].soon ? " soonc" : ""), ab, `<div class="base"></div><img class="pic ${ITEMS[item].kind}" src="${asset(ITEMS[item].pic)}" alt=""><div class="num">${key}</div>${ITEMS[item].soon ? '<div class="soon">SOON</div>' : ""}`);
    hudPops.push({ e: c, at: t + 0.06 * i + 0.1 });
  });
  const what = [p.Primary, p.Secondary, p.Utility, p.Special].map((x) => `<b style="--g:${ITEMS[x].tier ? tierGrad(ITEMS[x].tier) : "linear-gradient(#fff,#fff)"}">${ITEMS[x].name}</b>`).join(" · ");
  hudPops.push({ e: el("div", "hudnote", hud, `Spawned with ${what}`), at: t + 0.2, note: true });
  hudPops.push({ e: held, at: t + 0.12, note: true });
  S.hudAt = t;
}

// ------------------------------------------------------------------------------------------------ demo scripts
// Paced like the reference clip (about 1 s per pick); each step moves the cursor, hovers, then clicks.
const tileAt = (k) => () => { const tl = parts.tiles[k]; return tl ? [tl.x + 8, tl.y + 14] : [960, L.tileY]; };
const slotAt = (i) => () => [slotX(i) + 6, L.slotY + 12];
const DEMOS = {
  join: () => [
    { at: 1.05, move: tileAt(1) }, { at: 1.4, hover: 1 }, { at: 1.75, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 2.85, move: tileAt(1) }, { at: 3.2, hover: 1 }, { at: 3.55, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 5.35, move: tileAt(0) }, { at: 5.65, hover: 0 },
    { at: 6.05, move: tileAt(1) }, { at: 6.35, hover: 1 }, { at: 6.7, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 7.4, move: () => [1180, 860] },
  ],
  respawn: () => [
    { at: 1.6, move: slotAt(2) }, { at: 1.95, click: () => act({ kind: "slot", i: 2, fromDemo: true }) },
    { at: 2.55, move: tileAt(0) }, { at: 2.9, hover: 0 }, { at: 3.3, click: () => act({ kind: "pick", k: 0, fromDemo: true }) },
    { at: 4.85, move: tileAt(0) }, { at: 5.2, hover: 0 }, { at: 5.6, click: () => act({ kind: "pick", k: 0, fromDemo: true }) },
    { at: 6.6, move: () => [1347, 860] }, { at: 7.1, click: () => act({ kind: "respawnNow", fromDemo: true }), key: "SPACE" },
  ],
  rarity: () => [
    { at: 0.95, move: tileAt(0) }, { at: 1.25, hover: 0 },
    { at: 1.75, move: tileAt(1) }, { at: 2.0, hover: 1 },
    { at: 2.5, move: tileAt(2) }, { at: 2.75, hover: 2 },
    { at: 3.25, move: tileAt(3) }, { at: 3.5, hover: 3 },
    { at: 4.0, move: tileAt(4) }, { at: 4.25, hover: 4 },
    { at: 5.1, click: () => act({ kind: "pick", k: 4, fromDemo: true }) },
    { at: 6.4, move: tileAt(3) }, { at: 6.7, hover: 3 }, { at: 7.05, click: () => act({ kind: "pick", k: 3, fromDemo: true }) },
  ],
};
DEMOS.motion = DEMOS.join;
const DEMO_SCENE = { join: "join", motion: "join", respawn: "respawn", rarity: "rarity" };
const CAPTIONS = {
  join: [
    [0.0, 1.0, "Open: the lobby blurs, the Map pill drops in, \"Weapons\" stamps, the slots splat in, the white stroke lands on slot 1"],
    [1.0, 1.75, "Hover: the tile grows ×1.08 (the clip: about ×1.1), its name grows, a shine crosses it"],
    [1.75, 2.4, "Pick: the gun flies to slot 1 and lands with a splat + drips in its rarity colour (Burst Rifle = Uncommon green)"],
    [2.4, 2.85, "Slot 2 has one choice (Pistol): passed with a pulse; the stroke glides on to slot 3"],
    [2.85, 4.4, "Pick the RPG (Legendary gold) → the weapons are done"],
    [4.4, 5.3, "The category turns: \"Weapons\" melts, \"Abilities\" splats in, the ability slots slide in"],
    [5.3, 7.2, "Ability 1 (X): Tidal Slam (Rare) or Ink Tempest (Epic) → pick; Abilities 2 and 3 are SOON and pass by"],
    [7.2, 8.1, "All set: the slots pulse, your SPAWN button shines; like the clip it deploys on its own 0.6 s later (SPAWN or F any time before)"],
    [8.1, 12, "The screen dries away, the spawn wipe covers, you deploy with these picks"],
  ],
  respawn: [
    [0.0, 0.6, "Splatted: the death screen lands as today"],
    [0.6, 1.6, "0.55 s later the same screen lands above the killer card, filled with your loadout; slot 1 is ready to edit"],
    [1.6, 2.5, "Click slot 3: the stroke glides over, its list (Grenade, RPG) rises in"],
    [2.5, 3.9, "Pick Grenade: it lands with a Common splat; the stroke goes on to the next slot"],
    [3.9, 4.85, "Weapons done → the category turns to Abilities"],
    [4.85, 6.6, "Pick Tidal Slam (Rare): one gun and one ability changed, the rest kept"],
    [6.6, 11, "RESPAWN NOW (or the auto respawn at 8.6 s): the screen dries away, the respawn wipe covers, back in with the new picks"],
  ],
  rarity: [
    [0.0, 0.95, "Names under every icon, in the Figma's five rarity looks"],
    [0.95, 1.75, "Common: white to grey"], [1.75, 2.5, "Uncommon: green"], [2.5, 3.25, "Rare: cyan to blue, the glow breathes"],
    [3.25, 4.0, "Epic: pink to purple, a shine crosses it every 3 s"], [4.0, 5.1, "Legendary: gold to orange, shine every 2 s + sparkles"],
    [5.1, 6.4, "Picking a Legendary lands a gold splat"], [6.4, 9, "Locked items keep their rarity name, show the padlock + price, and shake"],
  ],
};
CAPTIONS.motion = CAPTIONS.join;
let cur = { x: 1300, y: 760, from: null, to: null, at: 0, dur: 0.32, clickAt: -9 };
function runDemo(t) {
  if (!S.demo) { cursor.style.display = "none"; return; }
  cursor.style.display = "";
  while (S.demo.length && S.demo[0].at <= t) {
    const s = S.demo.shift();
    if (s.move) { const [x, y] = s.move(); cur.from = [cur.x, cur.y]; cur.to = [x, y]; cur.at = s.at; cur.dur = 0.3; }
    if (s.hover !== undefined && S.interactive) hoverTile(s.hover);
    if (s.hoverPart === "spawn") spawnBtn.hover.target = 1;
    if (s.click) {
      cur.clickAt = s.at; s.click();
      spawnBtn.hover.target = 0;
      if (S.hoverTile >= 0 && !(parts.tiles[S.hoverTile] && parts.tiles[S.hoverTile].locked)) hoverTile(-1);
    }
    if (s.key) toast(`${s.key} pressed`, s.at);
  }
  if (cur.to) {
    const u = K.clamp((t - cur.at) / cur.dur, 0, 1), k = K.inOutSine(u);
    cur.x = K.lerp(cur.from[0], cur.to[0], k); cur.y = K.lerp(cur.from[1], cur.to[1], k);
  }
  const c = K.press(t - cur.clickAt, 1);
  cursor.style.transform = `translate(${cur.x - 6}px, ${cur.y - 4}px) scale(${c})`;
}

// ------------------------------------------------------------------------------------------------ main loop
let last = performance.now();
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000) * (S.playing ? S.speed : 0);
  last = now;
  tick(dt);
  requestAnimationFrame(loop);
}
const END_TEXT = {
  join: ["Deployed with your picks", "Weapons first (Burst Rifle, Pistol, RPG), then the ability (Ink Tempest; Abilities 2 and 3 are coming soon). They are saved as your loadout (D11), so the next splat opens with them."],
  respawn: ["Respawned with one gun and one ability changed", "Utility → Grenade and Ability 1 → Tidal Slam; everything else was kept. Picks made before the respawn wipe count for this life."],
  rarity: ["Five rarities, one look each", "Common, Uncommon, Rare, Epic, Legendary: the Figma's Rarities stack under every slot and tile."],
};
function tick(dt) {
  S.t += dt;
  const t = S.t;
  runTimers(t);
  runDemo(t);
  const open = S.scene === "respawn" ? RULES.open : 0.05;
  S.interactive = S.coverAt === null && S.endAt === null && t >= open + 0.2;
  if (S.phase === "open" && t >= open + 0.2) S.phase = "pick";
  frame.classList.toggle("live", S.interactive);

  if (S.scene === "respawn") {
    const left = Math.max(1, Math.ceil(RULES.ready - t - 1e-6));
    const ready = t >= RULES.ready;
    dCount.e.querySelector("span").textContent = ready ? "GO" : String(left);
    dCount.e.classList.toggle("go", ready);
    dLabel.e.textContent = S.coverAt !== null ? "Respawning..." : ready ? "Respawn Now" : "Respawn";
    dLabel.e.classList.toggle("now", ready && S.coverAt === null);
    if (ready && !S.readyShown) { S.readyShown = true; dCount.punchAt = t; }
    if (S.coverAt === null && t >= RULES.auto - RULES.coverLead) beginCover(t, "Auto");
  }
  if (S.coverAt !== null) {
    const age = t - S.coverAt;
    if (age >= RULES.cover && !S.bgSwapped) {
      S.bgSwapped = true;
      death.style.display = "none"; borderCv.style.display = "none";
      bg.style.backgroundImage = `url(${asset(S.scene === "respawn" ? "bg_arena1.jpg" : "bg_arena2.jpg")})`;
    }
    if (age >= RULES.cover + RULES.hold && S.hudAt === null) showHud(t);
    if (age >= RULES.cover + RULES.hold + RULES.reveal + 1.6 && S.endAt === null) {
      S.endAt = t;
      S.endText = END_TEXT[S.demoName === "motion" ? "join" : S.demoName] || ["Done", "You spawn with what is in the slots."];
    }
  }
  if (S.scene === "rarity" && S.demoName === "rarity" && t > 8.2 && S.endAt === null) { S.endAt = t; S.endText = END_TEXT.rarity; }
  if (S.endAt !== null && t >= S.endAt && !S.recording) {
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = S.endText[0];
    endCard.querySelector(".ec-sub").textContent = S.endText[1];
  }
  // the world blurs behind the screen (Lighting BlurEffect in the game; the GUI stays sharp)
  const open2 = S.scene === "respawn" ? RULES.open - 0.1 : 0;
  const blurMax = S.scene === "respawn" ? 7 : S.scene === "rarity" ? 10 : 14;
  let b = K.outCubic(K.clamp((t - open2) / 0.3, 0, 1));
  if (S.lockedAt !== null) b *= 1 - K.outCubic(K.clamp((t - S.lockedAt) / 0.3, 0, 1));
  bg.style.filter = `blur(${(blurMax * b).toFixed(2)}px) brightness(${(1 - 0.14 * b).toFixed(3)})`;
  scrim.style.opacity = (0.34 * b).toFixed(3);
  if (S.scene === "respawn" && borderCv.style.display !== "none") {
    const l = K.land(t, K.Presets.Panel, 2, 1, 1.3);
    borderCv.style.opacity = l.a.toFixed(3);
    borderCv.style.transform = `scale(${l.s.toFixed(4)})`;
  }
  // the white stroke: a spring between slots; it stretches while it travels (gooey) and settles with a pop
  strokeP.x = strokeX.step(dt);
  const v = Math.abs(strokeX.vel);
  strokeP.sx = 1 + Math.min(0.28, v / 2600); strokeP.sy = 1 - Math.min(0.1, v / 7000);
  for (const p of allParts()) p.render(t, dt);
  parts.dyingTiles = parts.dyingTiles.filter((tl) => { if (tl.gone(t)) { tl.e.remove(); return false; } return true; });
  parts.dyingSlots = parts.dyingSlots.filter((s) => {
    const u = K.clamp((t - s.outAt) / 0.3, 0, 1);
    s.dx = s.outDir * 80 * K.inCubic(u);
    if (s.gone(t)) { s.e.remove(); return false; } return true;
  });
  stepFx(t); stepSweeps(t); stepBtnSweeps(t); stepNames(t);
  for (const hp of hudPops) {
    const l = K.land(t - hp.at, K.Presets.Panel, 1.5, 1, 0.6);
    hp.e.style.opacity = l.a.toFixed(3);
    if (!hp.note) hp.e.style.transform = `scale(${l.s.toFixed(3)})`;
  }
  drawWipe(t);
  const ta = t - toastAt;
  toastE.style.opacity = ta < 0 ? 0 : ta < 0.15 ? ta / 0.15 : ta < 1.6 ? 1 : Math.max(0, 1 - (ta - 1.6) / 0.3);
  if (S.captions && S.demoName && CAPTIONS[S.demoName]) {
    const c = CAPTIONS[S.demoName].find(([a, z]) => t >= a && t < z);
    captionE.classList.toggle("on", !!c);
    if (c && captionE.textContent !== c[2]) captionE.textContent = c[2];
  } else captionE.classList.remove("on");
  const clock = document.getElementById("clock");
  if (clock) clock.textContent = S.scene === "respawn" ? `${t.toFixed(1)} s after the splat` : S.scene === "join" ? `${t.toFixed(1)} s after SPAWN was pressed in the lobby` : `${t.toFixed(1)} s`;
}
// capture hook: pause, then step the scene clock by hand (deterministic stills and video frames)
window.__ls = {
  S, tick,
  demo(name, captions = false) { S.captions = captions; S.recording = true; resetScene(DEMO_SCENE[name], { demo: name }); S.playing = false; return DEMO_SCENE[name]; },
  run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  still(scene, t) { S.captions = false; S.recording = true; resetScene(scene, {}); S.playing = false; return this.run(t); },
  durations: { join: 11.6, respawn: 11.0, rarity: 9.2, motion: 11.6 },
};

// ------------------------------------------------------------------------------------------------ controls
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; wrap.style.height = H * k + "px"; }
window.addEventListener("resize", fit);
document.addEventListener("keydown", (e) => {
  if (e.target && (e.target.tagName === "INPUT" || e.target.tagName === "SELECT" || e.target.tagName === "TEXTAREA")) return;
  if (!wrap.matches(":hover") && document.activeElement !== wrap && !wrap.contains(document.activeElement)) return;
  const k = e.key.toLowerCase();
  if (/^[0-9]$/.test(k)) { const i = k === "0" ? 9 : +k - 1; if (parts.tiles[i]) act({ kind: "pick", k: i }); }
  else if (k === "q") act({ kind: "cat", dir: -1 });
  else if (k === "e") act({ kind: "cat", dir: 1 });
  else if (k === "arrowright") act({ kind: "move", dir: 1 });
  else if (k === "arrowleft") act({ kind: "move", dir: -1 });
  else if (k === "f") act({ kind: "spawn" });
  else if (k === " ") act({ kind: "respawnNow" });
  else if (k === "backspace") act({ kind: "back" });
  else return;
  e.preventDefault();
});
function setScene(scene, mode, demo) {
  document.querySelectorAll("[data-scene]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.scene === scene)));
  S.recording = false; S.captions = mode === "demo";
  resetScene(scene, { demo: mode === "demo" ? demo : undefined, at: mode === "rest" ? (scene === "respawn" ? 1.6 : 1.0) : undefined });
  if (mode === "rest" && scene === "respawn") S.hold = true;
  wrap.focus({ preventScroll: true });
}
document.querySelectorAll("[data-scene]").forEach((b) => b.addEventListener("click", () => setScene(b.dataset.scene, "try")));
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => setScene(DEMO_SCENE[b.dataset.demo], "demo", b.dataset.demo)));
const restartB = document.getElementById("restart");
if (restartB) restartB.addEventListener("click", () => setScene(S.scene, "try"));
document.getElementById("ecReplay").addEventListener("click", () => { const d = S.demoName || S.scene; setScene(DEMO_SCENE[d] || "join", "demo", DEMO_SCENE[d] ? d : "join"); });
wrap.addEventListener("pointerdown", () => wrap.focus({ preventScroll: true }));
const speedSel = document.getElementById("speed");
if (speedSel) speedSel.addEventListener("change", (e) => { S.speed = +e.target.value; });
const pauseB = document.getElementById("pause");
if (pauseB) pauseB.addEventListener("click", (e) => {
  S.playing = !S.playing; e.currentTarget.textContent = S.playing ? "Pause" : "Play"; e.currentTarget.setAttribute("aria-pressed", String(!S.playing));
});

// ------------------------------------------------------------------------------------------------ boot
async function boot() {
  const pics = ["border_white.png", "border_shine.png", "splat_white.png", "splat_shine.png", ...new Set(Object.values(ITEMS).map((i) => i.pic)), "padlock.webp", "coin.webp"];
  await Promise.all(pics.map(loadImg));
  try { await document.fonts.load('40px "FredokaLocal"'); } catch (_) { /* fallback face */ }
  const g = borderCv.getContext("2d");
  if (IMG["border_white.png"]) g.drawImage(tinted(IMG["border_white.png"], INK_ENEMY), 0, 0, W, H);
  if (IMG["border_shine.png"]) g.drawImage(IMG["border_shine.png"], 0, 0, W, H);
  const sg = dSplatCv.getContext("2d");
  if (IMG["splat_white.png"]) sg.drawImage(tinted(IMG["splat_white.png"], INK_ENEMY), 0, 0);
  if (IMG["splat_shine.png"]) sg.drawImage(IMG["splat_shine.png"], 0, 0);
  fit();
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  setScene("join", "try");
  if (reduced) { S.playing = false; if (pauseB) { pauseB.textContent = "Play"; pauseB.setAttribute("aria-pressed", "true"); } }
  requestAnimationFrame((n) => { last = n; loop(n); });
  document.body.classList.add("ready");
  window.isReady = true;
}
boot();
