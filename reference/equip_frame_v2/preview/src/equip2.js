// INKSHOT Equip frame v2: the user's Figma design (Splatoon UI > Gameplay HUD > Group 469, node 814:1069), animated.
// Plan: reference/equip_frame_v2/PLAN.md. Art: the design's own parts (tiles, button, vector slots / cards / rings),
// the v1 gun renders (Studio meshes) and the live death screen pieces. Motion: the InkSplat kit (kit.js).
//   "respawn": death screen + the frame above its card; 5 s countdown, RESPAWN NOW, auto respawn at 10 s.
//   "join":    lobby SPAWN opened the frame; Spawn / F deploys with what is in the slots.
// The v2 rules shown here (PLAN.md §5-§7): picks change THIS life's loadout (a draft); Save Loadout writes the draft
// into the highlighted card; a card click loads that card; the spawn always uses what is in the 4 slots.
import * as K from "./kit.js";

const W = 1920, H = 1080;
const asset = (p) => (window.EQUIP_ASSETS && window.EQUIP_ASSETS[p]) || "art/" + p;
const INK_MINE = [255, 138, 20]; // Tangerine, the player's team
const INK_ENEMY = [47, 91, 255]; // Cobalt, the killer's team
const SAVE_GREEN = [60, 241, 5];
const rgba = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;

// ------------------------------------------------------------------------------------------------ game data
// Short names drop the "Ink " every gun shares (D5 A); the full catalog name is kept for the HUD after the spawn.
// Tier = the tile colour (D4 A: shop-price tiers; the Figma's five rarity tiles).
const ITEMS = {
  Random: { name: "Random", full: "Random", tier: "common", kind: "dice", pic: "dice.webp" },
  InkAK: { name: "AK", full: "Ink AK", tier: "common", pic: "guns/InkAK.png" },
  InkBurstRifle: { name: "Burst Rifle", full: "Ink Burst Rifle", tier: "uncommon", pic: "guns/InkBurstRifle.png" },
  InkShotgun: { name: "Shotgun", full: "Ink Shotgun", tier: "rare", pic: "guns/InkShotgun.png" },
  InkSniper: { name: "Sniper", full: "Ink Sniper", tier: "epic", pic: "guns/InkSniper.png", price: 3000 },
  InkPistol: { name: "Pistol", full: "Ink Pistol", tier: "common", pic: "guns/InkPistol.png" },
  InkGrenade: { name: "Grenade", full: "Ink Grenade", tier: "common", pic: "guns/InkGrenade.png" },
  InkRPG: { name: "RPG", full: "Ink RPG", tier: "legendary", pic: "guns/InkRPG.png" },
  TidalSlam: { name: "Tidal Slam", full: "Tidal Slam", tier: "rare", kind: "icon", pic: "ability_tidalslam.png" },
  InkTempest: { name: "Tempest", full: "Ink Tempest", tier: "epic", kind: "icon", pic: "ability_inktempest.png" },
};
// Every item of each category in shop order; the sample player owns all but the Sniper (shown locked, D6 A).
const STEPS = [
  { key: "Primary", label: "PRIMARY", items: ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"] },
  { key: "Secondary", label: "SECONDARY", items: ["InkPistol"] },
  { key: "Utility", label: "UTILITY", items: ["InkGrenade", "InkRPG"] },
  { key: "Special", label: "ABILITY", items: ["TidalSlam", "InkTempest"] },
];
const OWNED = new Set(["InkAK", "InkBurstRifle", "InkShotgun", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest"]);
const START_LOADOUTS = [
  { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam" },
  { Primary: "InkBurstRifle", Secondary: "InkPistol", Utility: "InkGrenade", Special: "InkTempest" },
  { Primary: "InkShotgun", Secondary: "InkPistol", Utility: "InkRPG", Special: "InkTempest" },
  { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkRPG", Special: "TidalSlam" },
];
const START_SELECTED = 1; // card 2, as in the Figma
const SLOT_KEYS = ["Primary", "Secondary", "Utility", "Special"];
const owned = (i) => STEPS[i].items.filter((x) => OWNED.has(x));
const hasChoice = (i) => owned(i).length > 1;
const choicesFor = (i) => (hasChoice(i) ? ["Random", ...STEPS[i].items] : STEPS[i].items.slice());

// ------------------------------------------------------------------------------------------------ layout (design px)
// Figma Group 469 positions (relative to the 1920x1080 frame). Changes from the Figma are marked (v2).
const L = {
  pill: { x: 958, y: 215.5, w: 696, h: 75 },
  slotY: 344, slot: 128, slotStep: 142,                    // slots 280-408
  tabY: 421,                                               // (v2) the category tab hanging off the ring
  tileY: 499, tile: 128, tileStep: 142,                    // tiles 435-563 (v2: centred on 960, the Figma is 7 px left)
  cardX: 368, cardY0: 287, cardStep: 148, cardW: 374, cardH: 128, // loadout cards 181-555, 223-795
  save: { x: 960, y: 629, w: 367, h: 86 },                 // (v2) moved up from y 756, clear of the death card (top ~696)
  joinSave: { x: 781, y: 629 }, joinSpawn: { x: 1139, y: 629 }, joinScale: 0.92, // (v2) join: Save + Spawn side by side
  back: { x: 290, y: 1000, w: 220, h: 64 },                // (v2) join only
};
const slotX = (i) => 960 + (i - 1.5) * L.slotStep;
const tileX = (k, n) => 960 + (k - (n - 1) / 2) * L.tileStep;
const cardY = (i) => L.cardY0 + i * L.cardStep;
const cardIcon = (c, i) => [L.cardX - 187 + 83 + i * 80, cardY(c) - 64 + 66]; // Render 80x76 at (43 + 80 i, 28)
const slotPic = (i) => [slotX(i) - 0.5, L.slotY + 6.5];                     // Render 115x109 at (6, 16)

// Respawn rules (TDM / CTF): RespawnReadyAt = death + 5, RespawnAt = ready + AutoGrace 5; the SplatWipe cover starts
// CoverLead 1.4 s before RespawnAt, or at the RESPAWN NOW press. Covered after 1.2 s, held 0.12 s, then the reveal.
const RULES = { open: 0.55, ready: 5, auto: 10, coverLead: 1.4, cover: 1.2, hold: 0.12, reveal: 0.9 };

// Vector parts, straight from the Figma SVG exports (figma/svg): slot base (Rectangle 9754, 123x128), slot ring
// (Rectangle 9755, 10 px white outside), card base (374x128; its black 0.8 fill removed on request) and card ring.
const SVG = {
  slot: `<svg viewBox="0 0 123.314 128" width="123.314" height="128"><defs><linearGradient id="sg" x1="61.66" y1="0" x2="61.66" y2="128" gradientUnits="userSpaceOnUse"><stop stop-opacity="0"/><stop offset="1"/></linearGradient><linearGradient id="ss" x1="61.66" y1="0" x2="61.66" y2="128" gradientUnits="userSpaceOnUse"><stop stop-color="#6E6E6E" stop-opacity="0"/><stop offset="1" stop-color="#6E6E6E"/></linearGradient></defs><path d="M20.0028 1H103.311C114.636 1 123.446 10.8437 122.195 22.0986L112.418 110.099C111.348 119.721 103.215 127 93.534 127H29.7801C20.0988 127 11.9657 119.721 10.8963 110.099L1.11898 22.0986C-0.131567 10.8437 8.67856 1 20.0028 1Z" fill="url(#sg)" fill-opacity="0.98" stroke="url(#ss)" stroke-width="2"/></svg>`,
  slotRing: `<svg viewBox="0 0 143.316 148" width="143.316" height="148"><path d="M113.313 5C128.213 5 139.806 17.9516 138.16 32.7607L128.382 120.761C126.975 133.422 116.274 143 103.535 143H39.7813C27.0426 143 16.3414 133.422 14.9346 120.761L5.1563 32.7607C3.51089 17.9516 15.1037 5 30.004 5H113.313Z" stroke="white" stroke-width="10" fill="none"/></svg>`,
  card: `<svg viewBox="0 0 374 128" width="374" height="128"><defs><linearGradient id="cs" x1="187" y1="0" x2="187" y2="128" gradientUnits="userSpaceOnUse"><stop stop-color="#6E6E6E" stop-opacity="0"/><stop offset="1" stop-color="#6E6E6E"/></linearGradient></defs><path d="M20 2H354C363.941 2 372 10.0589 372 20V108C372 117.941 363.941 126 354 126H20C10.0589 126 2 117.941 2 108V20C2 10.0589 10.0589 2 20 2Z" fill="black" fill-opacity="0.8" stroke="url(#cs)" stroke-width="4"/></svg>`, // (user, 2026-10-14) card background back (C11 reverted)
  cardRing: `<svg viewBox="0 0 394 148" width="394" height="148"><path d="M364 5C377.807 5 389 16.1929 389 30V118C389 131.807 377.807 143 364 143H30C16.1929 143 5 131.807 5 118V30C5 16.1929 16.1929 5 30 5H364Z" stroke="currentColor" stroke-width="10" fill="none"/></svg>`,
};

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
function fitFont(text, maxW, base, min = 10) {
  measureCtx.font = `${base}px "Fredoka One", "FredokaLocal", sans-serif`;
  const w = measureCtx.measureText(text).width;
  return Math.max(min, Math.min(base, (base * maxW) / Math.max(w, 1)));
}
function setLabel(e, text, maxW, base) { e.textContent = text; e.style.fontSize = fitFont(text, maxW, base).toFixed(1) + "px"; }

// A positioned, animated part (AnchorPoint 0.5 like the game's templates). pose() folds every effect into one scale,
// the way the game folds motion into a part's single UIScale.
class Part {
  constructor(e, x, y, w, h) {
    this.e = e; this.x = x; this.y = y; this.w = w; this.h = h;
    e.classList.add("abs");
    e.style.width = w + "px"; e.style.height = h + "px";
    this.appear = null; this.leave = null; this.hover = new K.Ease(0, 0.1, 0.12);
    this.pressAt = -99; this.punchAt = -99; this.punchPeak = 1.15; this.flipAt = -99; this.onFlip = null;
    this.rot = 0; this.lift = 6; this.hoverScale = 0.1; this.visible = true; this.alpha = 1; this.dx = 0; this.dy = 0;
    this.move = null; this.base = 1; this.breathe = 0;
  }
  land(at, preset, ts = 4, sign = 1, from) { this.appear = { at, preset, ts, sign, from }; this.leave = null; return this; }
  dryAt(at, ts = 4) { this.leave = { at, ts }; return this; }
  slide(at, x0, y0, dur = 0.3, ease = K.outCubic) { this.move = { at, x0, y0, dur, ease }; return this; }
  gone(t) { return this.leave && t - this.leave.at >= K.dryEnd(this.leave.ts); }
  render(t, dt) {
    let x = this.x + this.dx, y = this.y + this.dy, s = this.base, sx = 1, r = this.rot, a = this.alpha;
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
    s *= 1 + this.hoverScale * h; y -= this.lift * h;
    s *= K.press(t - this.pressAt, 1);
    s *= K.punch(t - this.punchAt, this.punchPeak, 1);
    if (this.breathe) s *= 1 + 0.035 * this.breathe * (0.5 - 0.5 * Math.cos(t * Math.PI * 2 / 1.1));
    if (t - this.flipAt >= 0 && t - this.flipAt < 0.24) {
      const u = (t - this.flipAt) / 0.24;
      sx = Math.abs(Math.cos(Math.PI * u));
      if (u >= 0.5 && this.onFlip) { const f = this.onFlip; this.onFlip = null; f(); }
    } else if (this.onFlip && t - this.flipAt >= 0.24) { const f = this.onFlip; this.onFlip = null; f(); }
    const show = this.visible && a > 0.004 && s > 0.004;
    this.e.style.visibility = show ? "visible" : "hidden";
    if (!show) return;
    this.e.style.opacity = a.toFixed(3);
    this.e.style.transform = `translate(${(x - this.w / 2).toFixed(1)}px, ${(y - this.h / 2).toFixed(1)}px) rotate(${r.toFixed(2)}deg) scale(${(s * sx).toFixed(4)}, ${s.toFixed(4)})`;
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
  scene: "respawn", t: 0, speed: 1, playing: true, demo: null, demoName: null,
  phase: "open", step: 0, draft: {}, random: {}, sel: START_SELECTED, loadouts: [], coverAt: null,
  hoverTile: -1, interactive: false, readyShown: false, hudAt: null, lockedAt: null, endAt: null,
  bgSwapped: false, deathOffset: 0, holdDeath: false, rolled: null, coverWhy: null, endText: null,
  edited: false, savedOnce: false, captions: false,
};
const parts = { slots: [], tiles: [], dyingTiles: [], cards: [], death: [] };
let fx = [];

// ------------------------------------------------------------------------------------------------ frame build
const frame = el("div", "frame");
const pill = new Part(el("div", "pill", frame, `<span class="ptext">Map: Tidewater</span>`), L.pill.x, L.pill.y, L.pill.w, L.pill.h);

for (let i = 0; i < 4; i++) {
  const se = el("div", "slot", frame, `${SVG.slot}<img class="pic" alt=""><div class="badge">${i + 1}</div><div class="sname"></div>`);
  const slot = new Part(se, slotX(i), L.slotY, L.slot, L.slot);
  slot.hoverScale = 0.05; slot.lift = 3; slot.index = i;
  se.addEventListener("pointerenter", () => { if (S.interactive) slot.hover.target = 1; });
  se.addEventListener("pointerleave", () => { slot.hover.target = 0; });
  se.addEventListener("click", () => act({ kind: "slot", i }));
  parts.slots.push(slot);
}
const ring = new Part(el("div", "slotring", frame, SVG.slotRing), slotX(0), L.slotY, 143.316, 148);
const tab = new Part(el("div", "tab", frame, "PRIMARY"), slotX(0), L.tabY, 128, 24);
tab.hoverScale = 0;

for (let i = 0; i < 4; i++) {
  const icons = [0, 1, 2, 3].map((k) => `<img class="ci c${k}" alt=""><div class="cn n${k}"></div>`).join("");
  const ce = el("div", "card", frame, `${SVG.card}<div class="badge big">${i + 1}</div>${icons}<div class="edited">EDITED</div><div class="saved">SAVED!</div>`);
  const card = new Part(ce, L.cardX, cardY(i), L.cardW, L.cardH);
  card.hoverScale = 0.03; card.lift = 2; card.index = i;
  ce.addEventListener("pointerenter", () => { if (S.interactive) card.hover.target = 1; });
  ce.addEventListener("pointerleave", () => { card.hover.target = 0; });
  ce.addEventListener("click", () => act({ kind: "card", i }));
  parts.cards.push(card);
}
const cardRing = new Part(el("div", "cardring", frame, SVG.cardRing), L.cardX, cardY(START_SELECTED), 394, 148);
cardRing.hoverScale = 0;

const saveE = el("div", "btn save", frame, `<img class="face" src="${asset("button_green.png")}" alt=""><div class="stripes"></div><div class="badge big target">2</div><div class="label">Save Loadout</div>`);
const saveBtn = new Part(saveE, L.save.x, L.save.y, L.save.w, L.save.h);
saveBtn.hoverScale = 0.05; saveBtn.lift = 2;
saveE.addEventListener("pointerenter", () => { if (S.interactive) saveBtn.hover.target = 1; });
saveE.addEventListener("pointerleave", () => { saveBtn.hover.target = 0; });
saveE.addEventListener("click", () => act({ kind: "save" }));

const spawnE = el("div", "btn spawn", frame, `<img class="face" src="${asset("button_gold.png")}" alt=""><div class="stripes"></div><div class="label">Spawn</div><div class="kc">F</div>`);
const spawnBtn = new Part(spawnE, L.joinSpawn.x, L.joinSpawn.y, L.save.w, L.save.h);
spawnBtn.hoverScale = 0.05; spawnBtn.lift = 2;
spawnE.addEventListener("pointerenter", () => { if (S.interactive) spawnBtn.hover.target = 1; });
spawnE.addEventListener("pointerleave", () => { spawnBtn.hover.target = 0; });
spawnE.addEventListener("click", () => act({ kind: "spawn" }));

const backE = el("div", "back", frame, `<span class="kc small">Backspace</span> Back`);
const backBtn = new Part(backE, L.back.x, L.back.y, L.back.w, L.back.h);
backBtn.hoverScale = 0.05;
backE.addEventListener("pointerenter", () => { if (S.interactive) backBtn.hover.target = 1; });
backE.addEventListener("pointerleave", () => { backBtn.hover.target = 0; });
backE.addEventListener("click", () => act({ kind: "back" }));

// Death screen (respawn only): border + SPLATTED BY card, as live (StarterGui.UI.SplattedScreen)
const death = el("div", "death");
const dSplatCv = el("canvas", "dsplat", death); dSplatCv.width = 954; dSplatCv.height = 550;
const dSplat = new Part(dSplatCv, 1017, 850, 470, 271);
const dPill = new Part(el("div", "dpill", death, "SPLATTED BY"), 1017, 737, 300, 62); dPill.rot = -4;
const dName = new Part(el("div", "dname", death, "Matt0860"), 1017, 846, 420, 90);
const dAvatar = new Part(el("div", "well avatar", death, `<img src="${asset("killer_avatar.png")}" alt="">`), 695, 840, 156, 156);
const dCount = new Part(el("div", "well count", death, `<span>5</span>`), 1347, 840, 156, 156);
const dLabel = new Part(el("div", "dlabel", death, "Respawn"), 1347, 942, 300, 56);
const dKey = new Part(el("div", "kc big space", death, "SPACE"), 1347, 1000, 120, 46);
const dAuto = new Part(el("div", "dauto", death, ""), 1347, 1046, 300, 26);
const dHint = new Part(el("div", "dhint", death, `Hold <span class="kc">M</span> To Plan A SuperJump`), 973, 1015, 470, 56);
dCount.e.addEventListener("click", () => act({ kind: "respawnNow" }));
dLabel.e.addEventListener("click", () => act({ kind: "respawnNow" }));
parts.death.push(dPill, dSplat, dName, dAvatar, dCount, dLabel, dKey, dAuto, dHint);

// FX + wipe + HUD + cursor + captions
const fxLayer = el("div", "fx");
const hud = el("div", "hud");
const wipeCv = el("canvas", "wipe"); wipeCv.width = W / 2; wipeCv.height = H / 2;
const cursor = el("div", "cursor", stage, `<svg viewBox="0 0 24 24" width="40" height="40"><path d="M4 2 L4 20 L9 15 L12.5 22 L15.5 20.6 L12 13.8 L19 13.8 Z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>`);
const captionE = el("div", "caption", stage);
const endCard = el("div", "endcard", stage, `<div class="ec-title"></div><div class="ec-sub"></div><button type="button" class="ec-btn" id="ecReplay">Replay</button>`);

// ------------------------------------------------------------------------------------------------ pictures + labels
function setPic(img, item) {
  const it = ITEMS[item];
  img.src = asset(it.pic);
  img.classList.remove("gun", "icon", "dice");
  img.classList.add(it.kind === "icon" ? "icon" : it.kind === "dice" ? "dice" : "gun");
}
const shown = (key) => (S.random[key] ? "Random" : S.draft[key]);
function updateSlot(i) {
  const item = shown(SLOT_KEYS[i]);
  const e = parts.slots[i].e;
  setPic(e.querySelector(".pic"), item);
  setLabel(e.querySelector(".sname"), ITEMS[item].name, 112, 18);
}
function updateCard(i) {
  const lo = S.loadouts[i], c = parts.cards[i].e;
  SLOT_KEYS.forEach((key, k) => {
    setPic(c.querySelector(".c" + k), lo[key]);
    setLabel(c.querySelector(".n" + k), ITEMS[lo[key]].name, 76, 14);
  });
  c.classList.toggle("selected", i === S.sel);
}
function refreshEdited(at) {
  const lo = S.loadouts[S.sel];
  const was = S.edited;
  S.edited = SLOT_KEYS.some((key) => shown(key) !== lo[key]);
  parts.cards.forEach((c, i) => c.e.classList.toggle("isedited", S.edited && i === S.sel));
  saveE.classList.toggle("due", S.edited);
  saveBtn.breathe = S.edited ? 1 : 0;
  saveE.querySelector(".target").textContent = String(S.sel + 1);
  if (S.edited && !was) { const tag = parts.cards[S.sel].e.querySelector(".edited"); tag.style.animation = "none"; void tag.offsetWidth; tag.style.animation = ""; }
  return S.edited !== was;
}

// ------------------------------------------------------------------------------------------------ choice tiles
function buildTiles(stepIndex, at, ts = 1.5) {
  for (const tl of parts.tiles) { tl.dryAt(at, 1); tl.e.style.pointerEvents = "none"; parts.dyingTiles.push(tl); }
  parts.tiles = [];
  const list = choicesFor(stepIndex), n = list.length;
  const current = shown(SLOT_KEYS[stepIndex]);
  list.forEach((item, k) => {
    const it = ITEMS[item];
    const locked = item !== "Random" && !OWNED.has(item);
    const te = el("div", "tile" + (locked ? " locked" : ""), frame, `
      <div class="clip"><img class="bgimg" src="${asset("tile_" + it.tier + ".png")}" alt=""><div class="sweep"></div><div class="shade"></div></div>
      <img class="pic" alt=""><div class="tname"></div>
      ${locked ? `<img class="lock" src="${asset("padlock.webp")}" alt=""><div class="price"><img src="${asset("coin.webp")}" alt="">${it.price.toLocaleString("en-US")}</div>` : ""}
      <div class="ring"></div><div class="check">&#10003;</div>`);
    const tile = new Part(te, tileX(k, n), L.tileY, L.tile, L.tile);
    tile.item = item; tile.k = k; tile.locked = locked;
    setPic(te.querySelector(".pic"), item);
    setLabel(te.querySelector(".tname"), locked ? "" : it.name, 112, 19);
    te.classList.toggle("current", item === current);
    const landAt = at + 0.06 + k * 0.035;
    tile.land(landAt, K.Presets.Splat, ts, k % 2 ? -1 : 1);
    sweepAt(te, landAt + K.landEnd(K.Presets.Splat, ts) * 0.55);
    te.addEventListener("pointerenter", () => { if (S.interactive) hoverTile(k); });
    te.addEventListener("pointerleave", () => { if (S.hoverTile === k) hoverTile(-1); });
    te.addEventListener("click", () => act({ kind: "pick", k }));
    parts.tiles.push(tile);
    spray(tile.x, tile.y + 30, 64, INK_MINE, 3, Math.min(ts, 2), at + 0.08 + k * 0.035, 900 + k * 17 + stepIndex * 131, { Hold: 0.12 });
  });
  tab.e.textContent = STEPS[stepIndex].label;
  tab.land(at, K.Presets.Stamp, 1.5);
  S.hoverTile = -1;
}
// the diagonal shine band that crosses a tile once (opening, new row, hover); scene-clock driven
const sweeps = [];
function sweepAt(e, at, dur = 0.45) { sweeps.push({ e: e.querySelector(".sweep"), at, dur }); }
function stepSweeps(t) {
  for (let i = sweeps.length - 1; i >= 0; i--) {
    const s = sweeps[i];
    const u = (t - s.at) / s.dur;
    if (!s.e.isConnected || u > 1) { if (s.e.isConnected) s.e.style.opacity = 0; sweeps.splice(i, 1); continue; }
    if (u < 0) continue;
    s.e.style.opacity = (Math.sin(Math.PI * u) * 0.9).toFixed(3);
    s.e.style.transform = `translateX(${K.lerp(-150, 150, K.inOutSine(u)).toFixed(1)}%) rotate(18deg)`;
  }
}
function hoverTile(k) {
  if (S.hoverTile === k) return;
  S.hoverTile = k;
  parts.tiles.forEach((tl, i) => { tl.hover.target = i === k && !tl.locked ? 1 : 0; tl.e.classList.toggle("hot", i === k); });
  if (k >= 0 && parts.tiles[k] && !parts.tiles[k].locked) sweepAt(parts.tiles[k].e, S.t, 0.35);
  if (k >= 0 && parts.tiles[k] && parts.tiles[k].locked) toast(`${ITEMS[parts.tiles[k].item].full}: buy it in the Shop for ${ITEMS[parts.tiles[k].item].price.toLocaleString("en-US")} coins`, S.t);
}

// ------------------------------------------------------------------------------------------------ effects
function spray(x, y, radius, color, count, ts, at, seed, opts = {}) {
  const list = K.drops(count, { Distance: [0.35, 0.95], Size: [10, 20], Hold: 0.25, ...opts }, seed);
  for (const d of list) {
    const e = el("div", "drop", fxLayer);
    e.style.background = rgba(color);
    fx.push({ kind: "drop", e, x, y, d, radius, ts, at, opts });
  }
}
function inkRing(x, y, size, color, at, ts = 1) {
  const e = el("div", "inkring", fxLayer);
  e.style.borderColor = rgba(color);
  e.style.width = size + "px"; e.style.height = size + "px";
  fx.push({ kind: "ring", e, x, y, size, at, ts });
}
function flyer(item, x0, y0, w0, x1, y1, w1, at, dur = 0.3, arc = -150, onLand) {
  const e = el("img", "flyer", fxLayer);
  setPic(e, item);
  e.style.visibility = "hidden";
  fx.push({ kind: "fly", e, x0, y0, w0, x1, y1, w1, at, dur, arc, trail: 0, onLand });
}
function stepFx(t) {
  // effects made while stepping (a landing's splash, a flight's trail) go into the fresh list and are kept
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
    if (f.kind === "fly") {
      const u = K.clamp(age / f.dur, 0, 1);
      if (age < 0) { f.e.style.visibility = "hidden"; return true; }
      if (u >= 1) { f.e.remove(); if (f.onLand) f.onLand(); return false; }
      const k = K.outCubic(u);
      const cx = (f.x0 + f.x1) / 2, cy = (f.arc < 0 ? Math.min(f.y0, f.y1) : Math.max(f.y0, f.y1)) + f.arc;
      const x = (1 - k) * (1 - k) * f.x0 + 2 * (1 - k) * k * cx + k * k * f.x1;
      const y = (1 - k) * (1 - k) * f.y0 + 2 * (1 - k) * k * cy + k * k * f.y1;
      const w = K.lerp(f.w0, f.w1, k);
      f.e.style.visibility = "visible";
      f.e.style.width = w + "px";
      f.e.style.transform = `translate(${x - w / 2}px, ${y - w / 2}px) rotate(${K.lerp(-10, 0, k)}deg)`;
      if (u > f.trail * 0.25 + 0.15 && f.trail < 3) { f.trail++; spray(x, y, 18, INK_MINE, 1, 1, t, 77 + f.trail * 31, { Distance: [0.1, 0.4], Size: [9, 14] }); }
      return true;
    }
    return true;
  });
  fx = kept.concat(fx);
}

// ------------------------------------------------------------------------------------------------ flow
function resetScene(scene, opts = {}) {
  S.scene = scene; S.t = 0; S.phase = "open"; S.step = 0; S.sel = START_SELECTED; S.coverAt = null; S.hudAt = null;
  S.lockedAt = null; S.endAt = null; S.random = {}; S.readyShown = false; S.bgSwapped = false; S.edited = false; S.savedOnce = false;
  S.deathOffset = 0; S.holdDeath = !!opts.hold; S.rolled = null; S.coverWhy = null; S.endText = null;
  S.loadouts = START_LOADOUTS.map((l) => ({ ...l }));
  S.draft = { ...S.loadouts[S.sel] };
  S.demoName = opts.demo || null;
  S.demo = opts.demo ? DEMOS[opts.demo]() : null;
  for (const f of fx) f.e.remove();
  fx = [];
  for (const tl of [...parts.tiles, ...parts.dyingTiles]) tl.e.remove();
  parts.tiles = []; parts.dyingTiles = []; sweeps.length = 0;
  hud.innerHTML = ""; hud.classList.remove("on");
  endCard.classList.remove("on");
  captionE.classList.remove("on");
  bg.style.backgroundImage = `url(${asset(scene === "respawn" ? "bg_arena2.jpg" : "bg_lobby.jpg")})`;
  death.style.display = scene === "respawn" ? "" : "none";
  borderCv.style.display = scene === "respawn" ? "" : "none";
  const join = scene === "join";
  spawnE.style.display = backE.style.display = join ? "" : "none";
  saveBtn.x = join ? L.joinSave.x : L.save.x; saveBtn.y = L.save.y;
  saveBtn.base = spawnBtn.base = join ? L.joinScale : 1;
  const open = scene === "respawn" ? RULES.open : 0.05;
  pill.land(open, K.Presets.Panel);
  parts.slots.forEach((s, i) => { s.land(open + 0.08 + i * 0.05, K.Presets.Splat, 4, i % 2 ? -1 : 1); updateSlot(i); s.leave = null; });
  ring.x = slotX(0); ring.move = null; ring.visible = true; ring.land(open + 0.42, K.Presets.Dot, 2);
  tab.x = slotX(0); tab.move = null; tab.visible = true;
  parts.cards.forEach((c, i) => { c.land(open + 0.12 + i * 0.06, K.Presets.Panel, 4); c.slide(open + 0.12 + i * 0.06, L.cardX - 60, cardY(i), 0.45); updateCard(i); c.leave = null; c.e.classList.remove("isedited", "flash"); });
  cardRing.y = cardY(S.sel); cardRing.move = null; cardRing.visible = true; cardRing.e.classList.remove("green");
  cardRing.land(open + 0.5, K.Presets.Dot, 2); cardRing.slide(open + 0.5, L.cardX - 60, cardY(S.sel), 0.45);
  saveBtn.land(open + 0.25, K.Presets.Splat, 4); spawnBtn.land(open + 0.3, K.Presets.Splat, 4); backBtn.land(open + 0.35, K.Presets.Panel, 4);
  saveE.classList.remove("due"); saveBtn.breathe = 0; saveE.querySelector(".target").textContent = String(S.sel + 1);
  buildTiles(0, open + 0.18, 4);
  tab.land(open + 0.5, K.Presets.Stamp, 2);
  // death screen entrance (as live: border slams from x1.3, card parts land 0.18-1.5 s)
  dPill.land(0.18, K.Presets.Stamp, 4); dSplat.land(0.1, K.Presets.Splat, 4); dName.land(0.3, K.Presets.Stamp, 4);
  dAvatar.land(0.45, K.Presets.Splat, 4, -1); dCount.land(0.55, K.Presets.Splat, 4); dLabel.land(0.7, K.Presets.Stamp, 4);
  dHint.land(0.85, K.Presets.Panel, 4); dKey.visible = false; dAuto.visible = false;
  for (const p of [pill, ring, tab, cardRing, saveBtn, spawnBtn, backBtn]) p.leave = null;
  refreshEdited(0);
  if (opts.at !== undefined) fastForward(opts.at);
}
function fastForward(t) { S.t = t; for (const p of allParts()) p.hover.v = p.hover.target = 0; }
function allParts() { return [pill, ...parts.slots, ring, tab, ...parts.cards, cardRing, saveBtn, spawnBtn, backBtn, ...parts.tiles, ...parts.dyingTiles, ...parts.death]; }

function act(a) {
  if (S.demo && !a.fromDemo) { S.demo = null; S.demoName = null; captionE.classList.remove("on"); }
  S.holdDeath = false;
  const t = S.t;
  const td = t - S.deathOffset;
  if (a.kind === "respawnNow") {
    if (S.scene === "respawn" && td >= RULES.ready && S.coverAt === null && td < RULES.auto - 0.3) beginCover(t, "Respawn Now");
    return;
  }
  if (!S.interactive) return;
  if (a.kind === "pick") {
    const tile = parts.tiles[a.k]; if (!tile) return;
    if (tile.locked) { tile.pressAt = t; tile.punchAt = t + 0.02; tile.punchPeak = 0.94; return; }
    tile.pressAt = t;
    pick(S.step, tile.item, tile, t + 0.06);
  } else if (a.kind === "slot") {
    parts.slots[a.i].pressAt = t;
    goStep(a.i, t + 0.05);
  } else if (a.kind === "card") {
    loadCard(a.i, t);
  } else if (a.kind === "save") {
    save(t);
  } else if (a.kind === "spawn") {
    if (S.scene !== "join") return;
    spawnBtn.pressAt = t;
    beginCover(t + 0.12, "Deploy");
  } else if (a.kind === "back") {
    if (S.scene !== "join") return;
    backBtn.pressAt = t;
    closeFrame(t + 0.08);
    S.endAt = t + 0.9; S.endText = ["Back to the lobby", "Back closes the frame without deploying. Saved cards stay saved; an unsaved edit is kept for the next time you press SPAWN in this server."];
  } else if (a.kind === "prev" || a.kind === "next") {
    const d = a.kind === "next" ? 1 : -1;
    let i = (S.phase === "ready" ? (d > 0 ? -1 : 4) : S.step) + d;
    while (i >= 0 && i < 4 && !hasChoice(i)) i += d;
    if (i >= 0 && i < 4) goStep(i, t);
  } else if (a.kind === "hoverMove") {
    if (S.phase !== "pick") return;
    const n = parts.tiles.length;
    hoverTile(S.hoverTile < 0 ? (a.dir > 0 ? 0 : n - 1) : (S.hoverTile + a.dir + n) % n);
  } else if (a.kind === "pickHovered") {
    if (S.phase === "pick" && S.hoverTile >= 0) act({ kind: "pick", k: S.hoverTile, fromDemo: a.fromDemo });
  }
}

function pick(stepIndex, item, tile, at) {
  const key = SLOT_KEYS[stepIndex], slot = parts.slots[stepIndex];
  const isRandom = item === "Random";
  S.random[key] = isRandom;
  if (!isRandom) S.draft[key] = item;
  parts.tiles.forEach((tl) => tl.e.classList.toggle("current", tl === tile));
  const fly = 0.3;
  const [sx, sy] = slotPic(stepIndex);
  flyer(item, tile.x, tile.y - 6, L.tile * 0.9, sx, sy, L.slot * 0.9, at, fly, -150, () => {
    updateSlot(stepIndex);
    slot.punchAt = S.t; slot.punchPeak = 1.18;
    inkRing(slot.x, slot.y, L.slot + 40, INK_MINE, S.t, 1);
    spray(slot.x, slot.y, 80, INK_MINE, 6, 1, S.t, 300 + stepIndex * 7 + ((S.t * 10) | 0));
    if (refreshEdited(S.t) && S.edited) { const c = parts.cards[S.sel]; c.punchAt = S.t; c.punchPeak = 1.04; }
  });
  // advance to the next category that has a choice; single-choice categories are passed with a pulse
  let next = stepIndex + 1;
  const skipped = [];
  while (next < 4 && !hasChoice(next)) { skipped.push(next); next++; }
  skipped.forEach((i, n) => setTimeoutT(at + fly + 0.12 + n * 0.18, () => { parts.slots[i].punchAt = S.t; parts.slots[i].punchPeak = 1.08; skipTag(i); }));
  const when = at + fly + 0.1 + skipped.length * 0.18;
  if (next < 4) setTimeoutT(when, () => goStep(next, S.t));
  else setTimeoutT(when, () => becomeReady(S.t));
}
function skipTag(i) {
  const e = el("div", "skiptag", fxLayer, "ONLY ONE OWNED");
  e.style.transform = `translate(${slotX(i) - 80}px, ${L.tabY - 14}px)`;
  setTimeoutT(S.t + 0.9, () => e.remove());
}
function goStep(i, at) {
  const from = S.phase === "ready" ? null : S.step;
  S.step = i; S.phase = "pick";
  ring.visible = true; tab.visible = true;
  if (from === null) { ring.x = slotX(i); ring.move = null; ring.land(at, K.Presets.Dot, 1); tab.x = slotX(i); tab.move = null; }
  else {
    ring.slide(at, slotX(from), L.slotY, 0.16); ring.x = slotX(i); ring.land(at + 0.14, K.Presets.Dot, 1, 1, 0.82);
    tab.slide(at, slotX(from), L.tabY, 0.16); tab.x = slotX(i);
  }
  buildTiles(i, at, 1.5);
}
function becomeReady(at) {
  S.phase = "ready";
  ring.dryAt(at, 1); tab.dryAt(at, 1);
  setTimeoutT(at + 0.65, () => { if (S.phase === "ready") { ring.visible = false; tab.visible = false; } });
  for (const tl of parts.tiles) tl.e.classList.add("dim");
  parts.slots.forEach((s, i) => setTimeoutT(at + 0.05 + i * 0.07, () => { s.punchAt = S.t; s.punchPeak = 1.07; }));
  if (S.scene === "join") setTimeoutT(at + 0.3, () => { spawnBtn.punchAt = S.t; spawnBtn.punchPeak = 1.1; spawnBtn.breathe = 1; });
  if (S.edited) setTimeoutT(at + 0.36, () => { saveBtn.punchAt = S.t; saveBtn.punchPeak = 1.08; });
}
// a card click: highlight it, deal its 4 pictures into the slots (flip on arrival), go READY
function loadCard(i, t) {
  const card = parts.cards[i], from = S.sel;
  card.pressAt = t;
  S.sel = i;
  S.draft = { ...S.loadouts[i] }; S.random = {};
  parts.cards.forEach((c, k) => updateCard(k));
  if (from !== i) { cardRing.slide(t + 0.04, L.cardX, cardY(from), 0.18); cardRing.y = cardY(i); cardRing.land(t + 0.18, K.Presets.Dot, 1, 1, 0.9); }
  else cardRing.punchAt = t + 0.04;
  card.punchAt = t + 0.06; card.punchPeak = 1.06;
  SLOT_KEYS.forEach((key, k) => {
    const [x0, y0] = cardIcon(i, k), [x1, y1] = slotPic(k);
    flyer(S.draft[key], x0, y0, 80, x1, y1, L.slot * 0.9, t + 0.08 + k * 0.05, 0.3, -90, () => {
      const s = parts.slots[k]; s.flipAt = S.t - 0.12; s.onFlip = () => updateSlot(k); s.punchAt = S.t; s.punchPeak = 1.12;
      spray(s.x, s.y, 70, INK_MINE, 3, 1, S.t, 41 + k * 13);
    });
  });
  refreshEdited(t);
  setTimeoutT(t + 0.08 + 3 * 0.05 + 0.32, () => { buildTiles(S.step, S.t, 1.5); becomeReady(S.t); });
}
// Save Loadout: the 4 slot pictures fly into the highlighted card, then SAVED!
function save(t) {
  saveBtn.pressAt = t;
  sweepBtn(saveE, t);
  const c = S.sel, card = parts.cards[c];
  const changed = S.edited;
  S.loadouts[c] = {}; SLOT_KEYS.forEach((key) => { S.loadouts[c][key] = shown(key); });
  SLOT_KEYS.forEach((key, k) => {
    const [x0, y0] = slotPic(k), [x1, y1] = cardIcon(c, k);
    flyer(shown(key), x0, y0, L.slot * 0.8, x1, y1, 80, t + 0.08 + k * 0.05, 0.32, 70, () => {
      setPic(card.e.querySelector(".c" + k), shown(key));
      setLabel(card.e.querySelector(".n" + k), ITEMS[shown(key)].name, 76, 14);
      spray(x1, y1, 40, SAVE_GREEN, 2, 1, S.t, 500 + k * 11, { Size: [8, 14] });
    });
  });
  const done = t + 0.08 + 3 * 0.05 + 0.34;
  setTimeoutT(done, () => {
    card.punchAt = S.t; card.punchPeak = 1.07;
    card.e.classList.add("flash");
    cardRing.e.classList.add("green");
    spray(card.x, card.y, 190, SAVE_GREEN, 8, 1, S.t, 610 + c * 7, { Size: [10, 18], Squash: 0.36, Start: 0.95, Distance: [0.08, 0.3] });
    refreshEdited(S.t);
    S.savedOnce = true;
    setTimeoutT(S.t + 0.35, () => cardRing.e.classList.remove("green"));
    setTimeoutT(S.t + 1.3, () => card.e.classList.remove("flash"));
  });
  if (!changed) toast(`Loadout ${c + 1} is already saved`, t);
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
  S.coverAt = t; S.coverWhy = why;
  S.lockedAt = t;
  // lock: roll Random slots among owned items (the server rolls in the game, D7 A), close, spawn with the slots
  S.rolled = [];
  for (const key of SLOT_KEYS) if (S.random[key]) {
    const list = owned(SLOT_KEYS.indexOf(key));
    S.draft[key] = list[(Math.floor(t * 1000) + key.length) % list.length];
    S.rolled.push(ITEMS[S.draft[key]].full);
  }
  closeFrame(t);
}
function closeFrame(t) {
  S.interactive = false;
  const all = [pill, ...parts.cards, cardRing, saveBtn, spawnBtn, backBtn, ...parts.tiles];
  all.forEach((p, i) => p.dryAt(t + Math.min(i, 12) * 0.012, 1.5));
  parts.slots.forEach((s, i) => s.dryAt(t + 0.05 + i * 0.03, 1.5));
  ring.dryAt(t, 1); tab.dryAt(t, 1);
}
const toastE = el("div", "toast", stage);
let toastAt = -99;
function toast(text, at) { toastE.textContent = text; toastAt = at; }

// timers on the scene clock (so slow motion, pause and recording work)
let timers = [];
function setTimeoutT(at, fn) { timers.push({ at, fn }); }
function runTimers(t) {
  const due = timers.filter((x) => x.at <= t);
  timers = timers.filter((x) => x.at > t);
  due.sort((a, b) => a.at - b.at).forEach((x) => x.fn());
}

// ------------------------------------------------------------------------------------------------ respawn / deploy wipe
function drawWipe(t) {
  const g = wipeCv.getContext("2d");
  g.clearRect(0, 0, wipeCv.width, wipeCv.height);
  if (S.coverAt === null) return;
  const age = t - S.coverAt;
  const cover = RULES.cover, hold = RULES.hold, reveal = RULES.reveal;
  if (age < 0 || age > cover + hold + reveal + 0.05) return;
  const w = wipeCv.width, h = wipeCv.height;
  g.save();
  g.scale(w / W, h / H);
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
    if (u < 1) { g.lineWidth = 26; g.strokeStyle = rgba([180, 90, 10], 0.9 * (1 - u)); blobPath(g, 960, 540, rr + 8, 4242); g.stroke(); }
  }
  g.restore();
}
function blobPath(g, x, y, r, seed) {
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
  blobPath(g, x, y, r, seed);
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
function showHud(t) {
  hud.innerHTML = "";
  hud.classList.add("on");
  const p = S.draft;
  const rows = [["1", p.Primary, true], ["2", p.Secondary, false], ["3", p.Utility, false]];
  const list = el("div", "wlist", hud);
  rows.forEach(([key, item, inHand], i) => {
    const r = el("div", "wrow" + (inHand ? " hand" : ""), list, `<img class="sk" src="${asset(ITEMS[item].pic)}" alt=""><div class="wname">${inHand ? ITEMS[item].full : ""}</div><div class="wkey">${key}</div>`);
    r.style.animationDelay = (0.08 * i).toFixed(2) + "s";
  });
  const plate = el("div", "aplate", hud, `<img src="${asset(ITEMS[p.Special].pic)}" alt=""><div class="kc">F</div>`);
  plate.style.animationDelay = "0.12s";
  const sum = `<b>${ITEMS[p.Primary].full}</b>, ${ITEMS[p.Secondary].full}, ${ITEMS[p.Utility].full} and <b>${ITEMS[p.Special].full}</b>`;
  el("div", "hudnote", hud, `Spawned with ${sum}${S.rolled && S.rolled.length ? ` (Random rolled ${S.rolled.join(", ")})` : ""}`);
  S.hudAt = t;
}

// ------------------------------------------------------------------------------------------------ demo scripts
// Paced like the reference clip (about 0.3-0.5 s per pick); each step moves the cursor, hovers, then clicks.
const tileAt = (k) => () => { const tl = parts.tiles[k]; return tl ? [tl.x, tl.y + 10] : [960, L.tileY]; };
const cardAt = (i) => () => [L.cardX + 40, cardY(i)];
const slotAt = (i) => () => [slotX(i), L.slotY];
const saveAt = () => [saveBtn.x, saveBtn.y];
const DEMOS = {
  join: () => [
    { at: 1.0, move: tileAt(3) }, { at: 1.35, hover: 3 }, { at: 1.6, click: () => act({ kind: "pick", k: 3, fromDemo: true }) },
    { at: 2.7, move: tileAt(2) }, { at: 3.0, hover: 2 }, { at: 3.2, click: () => act({ kind: "pick", k: 2, fromDemo: true }) },
    { at: 4.1, move: tileAt(1) }, { at: 4.4, hover: 1 }, { at: 4.6, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 5.5, move: saveAt }, { at: 5.85, hoverPart: "save" }, { at: 6.1, click: () => act({ kind: "save", fromDemo: true }) },
    { at: 7.5, move: () => [spawnBtn.x, spawnBtn.y] }, { at: 7.85, hoverPart: "spawn" }, { at: 8.1, click: () => act({ kind: "spawn", fromDemo: true }), key: "F" },
  ],
  respawn: () => [
    { at: 1.55, move: cardAt(2) }, { at: 1.9, hoverCard: 2 }, { at: 2.15, click: () => act({ kind: "card", i: 2, fromDemo: true }), key: "3" },
    { at: 3.2, move: slotAt(3) }, { at: 3.5, click: () => act({ kind: "slot", i: 3, fromDemo: true }) },
    { at: 3.95, move: tileAt(1) }, { at: 4.25, hover: 1 }, { at: 4.45, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 5.6, move: () => [1347, 860] }, { at: 6.1, click: () => act({ kind: "respawnNow", fromDemo: true }), key: "SPACE" },
  ],
  save: () => [
    { at: 1.5, move: cardAt(3) }, { at: 1.85, hoverCard: 3 }, { at: 2.1, click: () => act({ kind: "card", i: 3, fromDemo: true }), key: "4" },
    { at: 3.0, move: slotAt(0) }, { at: 3.3, click: () => act({ kind: "slot", i: 0, fromDemo: true }) },
    { at: 3.75, move: tileAt(4) }, { at: 4.05, hover: 4 },
    { at: 4.7, move: tileAt(0) }, { at: 5.0, hover: 0 }, { at: 5.2, click: () => act({ kind: "pick", k: 0, fromDemo: true }) },
    { at: 6.3, move: saveAt }, { at: 6.65, hoverPart: "save" }, { at: 6.9, click: () => act({ kind: "save", fromDemo: true }) },
  ],
};
DEMOS.motion = DEMOS.join;
const DEMO_SCENE = { join: "join", motion: "join", respawn: "respawn", save: "respawn" };
// captions for the "motion" video (join demo times)
const CAPTIONS = [
  [0.0, 1.0, "Open: the lobby blurs, then the pill, slots, cards and tiles splat in (the game's ¼-speed ink look)"],
  [1.0, 1.6, "Hover: the tile grows ×1.1 in 0.1 s and the shine sweeps across"],
  [1.6, 2.05, "Pick: the gun flies tile → slot (0.3 s arc), team-ink ring + droplets"],
  [2.05, 2.7, "Secondary has one owned gun: passed with a pulse; the ring slides on, new tiles splat in"],
  [2.7, 4.6, "Every tile and slot shows its name · card 2 is now EDITED (not saved yet)"],
  [4.6, 5.5, "Last pick → READY: the ring leaves, Spawn and Save Loadout pulse"],
  [5.5, 7.4, "Save Loadout: the 4 picks fly into card 2 → SAVED!"],
  [7.4, 9.7, "Spawn: the frame dries away and the spawn wipe covers"],
];
let cur = { x: 1300, y: 760, from: null, to: null, at: 0, dur: 0.35, clickAt: -9 };
function runDemo(t) {
  if (!S.demo) { cursor.style.display = "none"; return; }
  cursor.style.display = "";
  while (S.demo.length && S.demo[0].at <= t) {
    const s = S.demo.shift();
    if (s.move) { const [x, y] = s.move(); cur.from = [cur.x, cur.y]; cur.to = [x, y]; cur.at = s.at; cur.dur = 0.32; }
    if (s.hover !== undefined && S.interactive) hoverTile(s.hover);
    if (s.hoverCard !== undefined) parts.cards[s.hoverCard].hover.target = 1;
    if (s.hoverPart === "save") saveBtn.hover.target = 1;
    if (s.hoverPart === "spawn") spawnBtn.hover.target = 1;
    if (s.click) {
      cur.clickAt = s.at; s.click();
      parts.cards.forEach((c) => (c.hover.target = 0)); saveBtn.hover.target = 0; spawnBtn.hover.target = 0;
      if (S.hoverTile >= 0) hoverTile(-1);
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
  join: ["Deployed with the new picks", "Save Loadout wrote them into card 2 first. Spawn sends the 4 slots (RequestEquipLoadout), then the old RequestDeploy; the deploy wipe plays as today."],
  respawn: ["Respawned with an unsaved edit", "Card 3 was loaded, then Ability changed to Tidal Slam without saving. You spawn with what is in the slots; card 3 itself is unchanged and shows EDITED until you save or pick another card."],
  save: ["Saved into card 4, then auto respawn", "Card 4 now holds Random as its Primary: it rolls one of your owned primaries at every spawn. The frame locked when the respawn wipe started (8.6 s)."],
};
function tick(dt) {
  S.t += dt;
  const t = S.t;
  if (S.holdDeath) S.deathOffset += dt;
  const td = t - S.deathOffset;
  runTimers(t);
  runDemo(t);
  const open = S.scene === "respawn" ? RULES.open : 0.05;
  S.interactive = S.coverAt === null && S.endAt === null && t >= open + 0.15;
  if (S.phase === "open" && t >= open + 0.15) S.phase = "pick";
  frame.classList.toggle("live", S.interactive);

  if (S.scene === "respawn") {
    const left = Math.max(0, Math.ceil(RULES.ready - td - 1e-6));
    const ready = td >= RULES.ready;
    dCount.e.querySelector("span").textContent = ready ? "GO" : String(left);
    dCount.e.classList.toggle("go", ready);
    dLabel.e.textContent = S.coverAt !== null ? "Respawning..." : ready ? "Respawn Now" : "Respawn";
    dLabel.e.classList.toggle("now", ready && S.coverAt === null);
    if (ready && !S.readyShown) { S.readyShown = true; dKey.visible = true; dKey.land(t, K.Presets.Stamp, 1); dAuto.visible = true; dAuto.land(t, K.Presets.Panel, 1); dCount.punchAt = t; }
    dAuto.e.textContent = ready && S.coverAt === null ? `Auto respawn in ${Math.max(1, Math.ceil(RULES.auto - td))}` : "";
    if (S.coverAt === null && td >= RULES.auto - RULES.coverLead) beginCover(t, "Auto");
  }
  if (S.coverAt !== null) {
    const age = t - S.coverAt;
    if (age >= RULES.cover && !S.bgSwapped) {
      S.bgSwapped = true;
      death.style.display = "none"; borderCv.style.display = "none";
      bg.style.backgroundImage = `url(${asset(S.scene === "respawn" ? "bg_arena1.jpg" : "bg_arena2.jpg")})`;
    }
    if (age >= RULES.cover + RULES.hold && S.hudAt === null) showHud(t);
    if (age >= RULES.cover + RULES.hold + RULES.reveal + 2.2 && S.endAt === null) {
      S.endAt = t;
      S.endText = END_TEXT[S.demoName === "motion" ? "join" : S.demoName] || (S.scene === "respawn"
        ? [S.coverWhy === "Auto" ? "Auto respawn at 10 s" : "Respawned with RESPAWN NOW", "You spawn with whatever is in the 4 slots. Saved cards only change when you press Save Loadout."]
        : ["Deployed", "Spawn sent the 4 slots, then the old RequestDeploy. Saved cards only change when you press Save Loadout."]);
    }
  }
  if (S.endAt !== null && t >= S.endAt && !S.recording) {
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = S.endText[0];
    endCard.querySelector(".ec-sub").textContent = S.endText[1];
  }
  // blur + scrim behind the frame (the world blurs; the GUI stays sharp)
  const open2 = S.scene === "respawn" ? RULES.open - 0.1 : 0;
  const blurMax = S.scene === "respawn" ? 6 : 14;
  let b = K.outCubic(K.clamp((t - open2) / 0.3, 0, 1));
  if (S.lockedAt !== null) b *= 1 - K.outCubic(K.clamp((t - S.lockedAt) / 0.3, 0, 1));
  if (S.endAt !== null && S.coverAt === null) b *= 1 - K.clamp((t - S.endAt + 0.9) / 0.3, 0, 1);
  bg.style.filter = `blur(${(blurMax * b).toFixed(2)}px) brightness(${(1 - 0.12 * b).toFixed(3)})`;
  scrim.style.opacity = (0.32 * b).toFixed(3);
  if (S.scene === "respawn" && borderCv.style.display !== "none") {
    const l = K.land(t, K.Presets.Panel, 2, 1, 1.3);
    borderCv.style.opacity = l.a.toFixed(3);
    borderCv.style.transform = `scale(${l.s.toFixed(4)})`;
  }
  for (const p of allParts()) p.render(t, dt);
  parts.dyingTiles = parts.dyingTiles.filter((tl) => { if (tl.gone(t)) { tl.e.remove(); return false; } return true; });
  stepFx(t); stepSweeps(t); stepBtnSweeps(t);
  drawWipe(t);
  const ta = t - toastAt;
  toastE.style.opacity = ta < 0 ? 0 : ta < 0.15 ? ta / 0.15 : ta < 1.6 ? 1 : Math.max(0, 1 - (ta - 1.6) / 0.3);
  if (S.captions && S.demoName === "motion") {
    const c = CAPTIONS.find(([a, z]) => t >= a && t < z);
    captionE.classList.toggle("on", !!c);
    if (c && captionE.textContent !== c[2]) captionE.textContent = c[2];
  }
  const clock = document.getElementById("clock");
  if (clock) clock.textContent = S.scene === "respawn" ? `${td.toFixed(1)} s after the splat${S.holdDeath ? " (the countdown waits for your first click)" : ""}` : `${t.toFixed(1)} s after SPAWN was pressed in the lobby`;
}
// capture hook: pause, then step the scene clock by hand (deterministic stills and video frames)
window.__equip = {
  S, tick,
  setScene: (scene, mode) => setScene(scene, mode),
  demo(name, captions = false) { timers = []; S.captions = captions; S.recording = true; resetScene(DEMO_SCENE[name], { demo: name }); S.playing = false; return DEMO_SCENE[name]; },
  run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  still(scene, t) { timers = []; S.captions = false; S.recording = true; resetScene(scene, {}); S.playing = false; return this.run(t); },
  durations: { join: 12.6, respawn: 10.6, save: 13.2, motion: 10.2 },
};

// ------------------------------------------------------------------------------------------------ controls
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; wrap.style.height = H * k + "px"; }
window.addEventListener("resize", fit);
document.addEventListener("keydown", (e) => {
  if (e.target && (e.target.tagName === "INPUT" || e.target.tagName === "SELECT" || e.target.tagName === "TEXTAREA")) return;
  if (!wrap.matches(":hover") && document.activeElement !== wrap && !wrap.contains(document.activeElement)) return;
  const k = e.key.toLowerCase();
  if (["1", "2", "3", "4"].includes(k)) act({ kind: "card", i: +k - 1 });
  else if (k === "q") act({ kind: "prev" });
  else if (k === "e") act({ kind: "next" });
  else if (k === "arrowright") act({ kind: "hoverMove", dir: 1 });
  else if (k === "arrowleft") act({ kind: "hoverMove", dir: -1 });
  else if (k === "enter") act({ kind: "pickHovered" });
  else if (k === "s") act({ kind: "save" });
  else if (k === "f") act({ kind: "spawn" });
  else if (k === " ") act({ kind: "respawnNow" });
  else if (k === "backspace") act({ kind: "back" });
  else return;
  e.preventDefault();
});
function setScene(scene, mode, demo) { // mode: "demo" | "try" (real timing) | "rest" (settled, countdown held)
  document.querySelectorAll("[data-scene]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.scene === scene)));
  timers = []; S.recording = false; S.captions = false;
  resetScene(scene, { demo: mode === "demo" ? demo : undefined, hold: mode === "rest", at: mode === "rest" ? (scene === "respawn" ? 1.9 : 1.2) : undefined });
  wrap.focus({ preventScroll: true });
}
document.querySelectorAll("[data-scene]").forEach((b) => b.addEventListener("click", () => setScene(b.dataset.scene, "rest")));
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => setScene(DEMO_SCENE[b.dataset.demo], "demo", b.dataset.demo)));
document.getElementById("restart").addEventListener("click", () => setScene(S.scene, "try"));
document.getElementById("ecReplay").addEventListener("click", () => { const d = S.demoName || (S.scene === "join" ? "join" : "respawn"); setScene(DEMO_SCENE[d], "demo", d); });
wrap.addEventListener("pointerdown", () => wrap.focus({ preventScroll: true }));
document.getElementById("speed").addEventListener("change", (e) => { S.speed = +e.target.value; });
document.getElementById("pause").addEventListener("click", (e) => {
  S.playing = !S.playing; e.currentTarget.textContent = S.playing ? "Pause" : "Play"; e.currentTarget.setAttribute("aria-pressed", String(!S.playing));
});

// ------------------------------------------------------------------------------------------------ boot
async function boot() {
  const pics = ["border_white.png", "border_shine.png", "splat_white.png", "splat_shine.png", ...Object.values(ITEMS).map((i) => i.pic),
    "tile_common.png", "tile_uncommon.png", "tile_rare.png", "tile_epic.png", "tile_legendary.png", "button_green.png", "button_gold.png"];
  await Promise.all(pics.map(loadImg));
  try { await document.fonts.load('40px "Fredoka One"'); await document.fonts.load('40px "FredokaLocal"'); } catch (_) { /* fallback face */ }
  const g = borderCv.getContext("2d");
  if (IMG["border_white.png"]) g.drawImage(tinted(IMG["border_white.png"], INK_ENEMY), 0, 0, W, H);
  if (IMG["border_shine.png"]) g.drawImage(IMG["border_shine.png"], 0, 0, W, H);
  const sg = dSplatCv.getContext("2d");
  if (IMG["splat_white.png"]) sg.drawImage(tinted(IMG["splat_white.png"], INK_ENEMY), 0, 0);
  if (IMG["splat_shine.png"]) sg.drawImage(IMG["splat_shine.png"], 0, 0);
  fit();
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  setScene("respawn", "rest");
  if (reduced) { S.playing = false; const p = document.getElementById("pause"); p.textContent = "Play"; p.setAttribute("aria-pressed", "true"); }
  requestAnimationFrame((n) => { last = n; loop(n); });
  document.body.classList.add("ready");
  window.isReady = true;
}
boot();
