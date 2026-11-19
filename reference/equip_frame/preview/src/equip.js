// INKSHOT Equip frame — interactive preview of the plan in reference/equip_frame/PLAN.md.
// A 1920x1080 stage drawn with the game's own art (live loadout / shop / death screen exports), the real
// WeaponModels guns (rendered from the Studio meshes) and the InkSplat motion kit. Two scenes:
//   "respawn": the live death screen + the frame above its card, 5 s countdown, RESPAWN NOW, auto respawn at 10 s;
//   "join":    SPAWN pressed in the lobby opens the frame; SPAWN / F deploys with the picks.
import * as K from "./kit.js";

const W = 1920, H = 1080;
const asset = (p) => (window.EQUIP_ASSETS && window.EQUIP_ASSETS[p]) || "art/" + p;
const INK_MINE = [255, 138, 20]; // Tangerine (TeamConfig palette 1), the player's team
const INK_ENEMY = [47, 91, 255]; // Cobalt, the killer's team
const LIME = [174, 238, 34];
const rgba = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;

// ------------------------------------------------------------------------------------------------ game data
// Names, classes and lines come from WeaponConfig / SubWeaponConfig / ItemCatalog DisplayNames and
// UIController.Catalog descriptions (copied by the weapons-screen session, 2026-10-13).
const ITEMS = {
  Random: { name: "Random", cls: "Random pick", kind: "dice", pic: "dice.webp", desc: "Rolls one of your owned picks for this category every life." },
  InkAK: { name: "Ink AK", cls: "Assault Rifle", pic: "guns/InkAK.png", desc: "Full-auto, no recoil: six body hits splat." },
  InkBurstRifle: { name: "Ink Burst Rifle", cls: "Burst Rifle", pic: "guns/InkBurstRifle.png", desc: "Long-reaching 3-round bursts: five hits splat." },
  InkShotgun: { name: "Ink Shotgun", cls: "Shotgun", pic: "guns/InkShotgun.png", desc: "Eight pellets a pump: two close pumps splat." },
  InkSniper: { name: "Ink Sniper", cls: "Sniper", pic: "guns/InkSniper.png", desc: "Charge and release: a charged head shot splats." },
  InkPistol: { name: "Ink Pistol", cls: "Pistol", pic: "guns/InkPistol.png", desc: "Semi-auto: seven body or four head hits splat." },
  InkGrenade: { name: "Ink Grenade", cls: "Grenade", pic: "guns/InkGrenade.png", desc: "Bounces, then bursts a second after landing. Costs half your ink." },
  InkRPG: { name: "Ink RPG", cls: "Launcher", pic: "guns/InkRPG.png", desc: "Slow rocket, big blast: a direct hit splats." },
  TidalSlam: { name: "Tidal Slam", cls: "Ability", kind: "icon", pic: "ability_tidalslam.png", desc: "Leap up and slam down: 360 damage close in." },
  InkTempest: { name: "Ink Tempest", cls: "Ability", kind: "icon", pic: "ability_inktempest.png", desc: "Throw a storm cloud that rains ink for 6.5 s." },
};
// Owned items per category, in shop order (LoadoutRules.candidates). The sample player owns every gun.
const STEPS = [
  { key: "Primary", label: "PRIMARY", items: ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"] },
  { key: "Secondary", label: "SECONDARY", items: ["InkPistol"] },
  { key: "Utility", label: "UTILITY", items: ["InkGrenade", "InkRPG"] },
  { key: "Special", label: "ABILITY", items: ["TidalSlam", "InkTempest"] },
];
const START_LOADOUTS = [
  { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam" },
  { Primary: "InkBurstRifle", Secondary: "InkPistol", Utility: "InkGrenade", Special: "InkTempest" },
  { Primary: "InkSniper", Secondary: "InkPistol", Utility: "InkRPG", Special: "InkTempest" },
  { Primary: "InkShotgun", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam" },
];
const SLOT_KEYS = ["Primary", "Secondary", "Utility", "Special"];
const choicesFor = (i) => (STEPS[i].items.length > 1 ? ["Random", ...STEPS[i].items] : STEPS[i].items.slice());

// ------------------------------------------------------------------------------------------------ layout (design px)
const L = {
  header: { x: 960, y: 138, w: 660, h: 54 },
  slotY: 282, slot: 128, slotStep: 156, capY: 190, nameY: 380,
  catY: 446, descY: 490,
  tileY: 604, tile: 164, tileStep: 190,
  qx: 222, qTitleY: 262, qy0: 334, qStep: 96, qw: 276, qh: 84,
  spawn: { x: 960, y: 852, w: 440, h: 202 },
  back: { x: 214, y: 996, w: 300, h: 94 },
};
const slotX = (i) => 960 + (i - 1.5) * L.slotStep;
const tileX = (i, n) => 960 + (i - (n - 1) / 2) * L.tileStep;
const qY = (i) => L.qy0 + i * L.qStep;

// Respawn rules (TDM / CTF): RespawnReadyAt = death + 5, RespawnAt = ready + AutoGrace 5; the SplatWipe cover starts
// CoverLead 1.4 s before RespawnAt, or at the RESPAWN NOW press. Covered after 1.2 s, held 0.12 s, then the reveal.
const RULES = { open: 0.55, ready: 5, auto: 10, coverLead: 1.4, cover: 1.2, hold: 0.12, reveal: 0.9 };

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
function fitFont(text, maxW, base, min = 12) {
  measureCtx.font = `${base}px "Fredoka One", "FredokaLocal", sans-serif`;
  const w = measureCtx.measureText(text).width;
  return Math.max(min, Math.min(base, (base * maxW) / Math.max(w, 1)));
}
function setLabel(e, text, maxW, base) { e.textContent = text; e.style.fontSize = fitFont(text, maxW, base) + "px"; }

// A positioned, animated part (AnchorPoint 0.5 like the game's templates). pose() multiplies every effect into one
// scale, the way the game folds motion into a part's single UIScale.
class Part {
  constructor(e, x, y, w, h) {
    this.e = e; this.x = x; this.y = y; this.w = w; this.h = h;
    e.classList.add("abs");
    e.style.width = w + "px"; e.style.height = h + "px";
    this.appear = null; this.leave = null; this.hover = new K.Ease(0, 0.1, 0.12);
    this.pressAt = -99; this.punchAt = -99; this.punchPeak = 1.15; this.flipAt = -99; this.onFlip = null;
    this.rot = 0; this.lift = 6; this.hoverScale = 0.1; this.visible = true; this.alpha = 1; this.dx = 0; this.dy = 0;
    this.move = null;
  }
  land(at, preset, ts = 4, sign = 1, from) { this.appear = { at, preset, ts, sign, from }; this.leave = null; return this; }
  dryAt(at, ts = 4) { this.leave = { at, ts }; return this; }
  slide(at, x0, y0, dur = 0.3, ease = K.outCubic) { this.move = { at, x0, y0, dur, ease }; return this; }
  gone(t) { return this.leave && t - this.leave.at >= K.dryEnd(this.leave.ts); }
  render(t, dt) {
    let x = this.x + this.dx, y = this.y + this.dy, s = 1, sx = 1, r = this.rot, a = this.alpha;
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
  scene: "respawn", t: 0, speed: 1, playing: true, demo: null,
  phase: "open", step: 0, picks: {}, random: {}, sel: 0, loadouts: [], saveDue: -1, coverAt: null,
  hoverTile: -1, interactive: false, readyShown: false, revealAt: null, hudAt: null, lockedAt: null, endAt: null,
  bgSwapped: false, deathOffset: 0, holdDeath: false, rolled: null, coverWhy: null, endText: null,
};
const parts = { slots: [], caps: [], names: [], tiles: [], dyingTiles: [], cards: [], death: [], hud: [] };
let fx = [];

// ------------------------------------------------------------------------------------------------ frame build
const frame = el("div", "frame");
const header = new Part(el("div", "pill header", frame, `<span class="map">TIDEWATER</span><span class="dot">&#9679;</span><span class="mode">TEAM DEATHMATCH</span>`), L.header.x, L.header.y, L.header.w, L.header.h);

for (let i = 0; i < 4; i++) {
  const cap = new Part(el("div", "cap", frame, STEPS[i].label), slotX(i), L.capY, 170, 30);
  const se = el("div", "slot tileface", frame, `<img class="pic" alt=""><div class="soonbar"></div>`);
  const slot = new Part(se, slotX(i), L.slotY, L.slot, L.slot);
  slot.hoverScale = 0.06; slot.lift = 3; slot.index = i;
  se.addEventListener("pointerenter", () => { if (S.interactive) slot.hover.target = 1; });
  se.addEventListener("pointerleave", () => { slot.hover.target = 0; });
  se.addEventListener("click", () => act({ kind: "slot", i }));
  const nm = new Part(el("div", "sname", frame), slotX(i), L.nameY, 176, 34);
  parts.caps.push(cap); parts.slots.push(slot); parts.names.push(nm);
}
const outline = new Part(el("div", "outline", frame), slotX(0), L.slotY, L.slot + 24, L.slot + 24);
const catE = el("div", "cat", frame, `<span class="kc">Q</span><span class="arrow">&#9664;</span><span class="title">PRIMARY</span><span class="arrow">&#9654;</span><span class="kc">E</span>`);
const cat = new Part(catE, 960, L.catY, 760, 52);
const desc = new Part(el("div", "desc", frame), 960, L.descY, 980, 30);
const qTitle = new Part(el("div", "qtitle", frame, `QUICK LOADOUTS <span class="kc small">1-4</span>`), L.qx, L.qTitleY, L.qw, 34);
for (let i = 0; i < 4; i++) {
  const ce = el("div", "qcard tileface", frame, `
    <div class="num">${i + 1}</div>
    <img class="qp" alt=""><img class="qs" alt="">
    <img class="qu" alt=""><img class="qa" alt="">
    <div class="qname"></div><img class="check" src="${asset("check.webp")}" alt=""><div class="saved">SAVED</div>`);
  const card = new Part(ce, L.qx, qY(i), L.qw, L.qh);
  card.hoverScale = 0.05; card.lift = 2; card.index = i;
  ce.addEventListener("pointerenter", () => { if (S.interactive) card.hover.target = 1; });
  ce.addEventListener("pointerleave", () => { card.hover.target = 0; });
  ce.addEventListener("click", () => act({ kind: "quick", i }));
  parts.cards.push(card);
}
const qHint = new Part(el("div", "qhint", frame, "Tap a loadout to spawn with it"), L.qx, qY(3) + 72, L.qw, 26);

// Join-only: SPAWN jelly + BACK
const spawnE = el("div", "spawnbtn", frame, `<img class="jelly" src="${asset("spawn_jelly.webp")}" alt=""><div class="shine"></div><div class="label">SPAWN</div><div class="kc big">F</div>`);
const spawnBtn = new Part(spawnE, L.spawn.x, L.spawn.y, L.spawn.w, L.spawn.h);
spawnBtn.hoverScale = 0.06;
spawnE.addEventListener("pointerenter", () => { if (S.interactive) spawnBtn.hover.target = 1; });
spawnE.addEventListener("pointerleave", () => { spawnBtn.hover.target = 0; });
spawnE.addEventListener("click", () => act({ kind: "spawn" }));
const backE = el("div", "backbtn", frame, `<img class="jelly" src="${asset("back_jelly.webp")}" alt=""><div class="label">BACK</div>`);
const backBtn = new Part(backE, L.back.x, L.back.y, L.back.w, L.back.h);
backBtn.hoverScale = 0.05;
backE.addEventListener("pointerenter", () => { if (S.interactive) backBtn.hover.target = 1; });
backE.addEventListener("pointerleave", () => { backBtn.hover.target = 0; });
backE.addEventListener("click", () => act({ kind: "back" }));

// Death screen (respawn only): border + SPLATTED BY card, as live (StarterGui.UI.SplattedScreen, Deathscreen layout)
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

// FX + wipe + HUD + cursor
const fxLayer = el("div", "fx");
const hud = el("div", "hud");
const wipeCv = el("canvas", "wipe"); wipeCv.width = W / 2; wipeCv.height = H / 2;
const cursor = el("div", "cursor", stage, `<svg viewBox="0 0 24 24" width="40" height="40"><path d="M4 2 L4 20 L9 15 L12.5 22 L15.5 20.6 L12 13.8 L19 13.8 Z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>`);
const endCard = el("div", "endcard", stage, `<div class="ec-title"></div><div class="ec-sub"></div><button type="button" class="ec-btn" id="ecReplay">Replay</button>`);

// ------------------------------------------------------------------------------------------------ pictures
function setPic(img, item, big) {
  const it = ITEMS[item];
  img.src = asset(it.pic);
  img.className = img.className.replace(/ ?(gun|icon|dice)/g, "") + " " + (it.kind === "icon" ? "icon" : it.kind === "dice" ? "dice" : "gun");
  if (big) img.dataset.item = item;
}
function updateSlot(i) {
  const key = SLOT_KEYS[i];
  const item = S.random[key] ? "Random" : S.picks[key];
  setPic(parts.slots[i].e.querySelector(".pic"), item);
  setLabel(parts.names[i].e, ITEMS[item].name, 172, 26);
}
function updateCard(i) {
  const lo = S.loadouts[i], c = parts.cards[i].e;
  setPic(c.querySelector(".qp"), lo.Primary); setPic(c.querySelector(".qs"), lo.Secondary);
  setPic(c.querySelector(".qu"), lo.Utility); setPic(c.querySelector(".qa"), lo.Special);
  setLabel(c.querySelector(".qname"), ITEMS[lo.Primary].name, 150, 21);
  c.classList.toggle("selected", i === S.sel);
}

// ------------------------------------------------------------------------------------------------ choice tiles
function buildTiles(stepIndex, at, ts = 1.5) {
  for (const tl of parts.tiles) { tl.dryAt(at, 1); tl.e.style.pointerEvents = "none"; parts.dyingTiles.push(tl); }
  parts.tiles = [];
  const list = choicesFor(stepIndex), n = list.length;
  const current = S.random[SLOT_KEYS[stepIndex]] ? "Random" : S.picks[SLOT_KEYS[stepIndex]];
  list.forEach((item, k) => {
    const te = el("div", "tile tileface", frame, `<img class="pic" alt=""><div class="tname"></div><img class="check" src="${asset("check.webp")}" alt="">`);
    const tile = new Part(te, tileX(k, n), L.tileY, L.tile, L.tile);
    tile.item = item; tile.k = k;
    setPic(te.querySelector(".pic"), item, true);
    setLabel(te.querySelector(".tname"), ITEMS[item].name, L.tile - 16, 27);
    te.classList.toggle("current", item === current);
    tile.land(at + 0.06 + k * 0.035, K.Presets.Splat, ts, k % 2 ? -1 : 1);
    tile.dy = 0;
    te.addEventListener("pointerenter", () => { if (S.interactive) { hoverTile(k); } });
    te.addEventListener("pointerleave", () => { if (S.hoverTile === k) hoverTile(-1); });
    te.addEventListener("click", () => act({ kind: "pick", k }));
    parts.tiles.push(tile);
    spray(tile.x, tile.y + 30, 64, INK_MINE, 3, Math.min(ts, 2), at + 0.08 + k * 0.035, 900 + k * 17 + stepIndex * 131, { Hold: 0.12 });
  });
  const st = STEPS[stepIndex];
  catE.querySelector(".title").textContent = st.label;
  catE.classList.remove("ready");
  cat.land(at, K.Presets.Stamp, 2);
  showDesc(current, at);
  S.hoverTile = -1;
}
function hoverTile(k) {
  S.hoverTile = k;
  parts.tiles.forEach((tl, i) => { tl.hover.target = i === k ? 1 : 0; tl.e.classList.toggle("hot", i === k); });
  if (k >= 0) showDesc(parts.tiles[k].item, S.t);
  else if (S.phase === "pick") showDesc(S.random[SLOT_KEYS[S.step]] ? "Random" : S.picks[SLOT_KEYS[S.step]], S.t);
}
function showDesc(item, at) {
  const it = ITEMS[item];
  desc.e.innerHTML = `<b>${it.name}</b><span class="sep">&#9679;</span>${it.cls}<span class="sep">&#9679;</span>${it.desc}`;
  desc.land(at, K.Presets.Panel, 1);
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
function ring(x, y, size, color, at, ts = 1) {
  const e = el("div", "ring", fxLayer);
  e.style.borderColor = rgba(color);
  e.style.width = size + "px"; e.style.height = size + "px";
  fx.push({ kind: "ring", e, x, y, size, at, ts });
}
function flyer(item, x0, y0, w0, x1, y1, w1, at, dur = 0.3) {
  const e = el("img", "flyer", fxLayer);
  setPic(e, item);
  fx.push({ kind: "fly", e, x0, y0, w0, x1, y1, w1, at, dur, trail: 0 });
}
function stepFx(t) {
  fx = fx.filter((f) => {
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
      if (u >= 1) { f.e.remove(); return false; }
      const k = K.outCubic(u);
      const cx = (f.x0 + f.x1) / 2, cy = Math.min(f.y0, f.y1) - 150;
      const x = (1 - k) * (1 - k) * f.x0 + 2 * (1 - k) * k * cx + k * k * f.x1;
      const y = (1 - k) * (1 - k) * f.y0 + 2 * (1 - k) * k * cy + k * k * f.y1;
      const w = K.lerp(f.w0, f.w1, k);
      f.e.style.visibility = "visible";
      f.e.style.width = w + "px";
      f.e.style.transform = `translate(${x - w / 2}px, ${y - w / 2}px) rotate(${K.lerp(-10, 0, k)}deg)`;
      if (u > f.trail * 0.25 + 0.15 && f.trail < 3) { f.trail++; spray(x, y, 18, INK_MINE, 1, 1, t, 77 + f.trail * 31, { Distance: [0.1, 0.4], Size: [9, 14] }); }
      return true;
    }
    if (f.kind === "tag") { if (t - f.at > 0.9) { f.e.remove(); return false; } return true; }
    return true;
  });
}

// ------------------------------------------------------------------------------------------------ flow
function resetScene(scene, opts = {}) {
  S.scene = scene; S.t = 0; S.phase = "open"; S.step = 0; S.sel = 0; S.coverAt = null; S.revealAt = null; S.hudAt = null;
  S.lockedAt = null; S.endAt = null; S.saveDue = -1; S.random = {}; S.readyShown = false; S.bgSwapped = false;
  S.deathOffset = 0; S.holdDeath = !!opts.hold; S.rolled = null; S.coverWhy = null; S.endText = null;
  S.loadouts = START_LOADOUTS.map((l) => ({ ...l }));
  S.picks = { ...S.loadouts[S.sel] };
  S.demo = opts.demo ? (scene === "respawn" ? demoRespawn() : demoJoin()) : null;
  for (const f of fx) f.e.remove();
  fx = [];
  for (const tl of [...parts.tiles, ...parts.dyingTiles]) tl.e.remove();
  parts.tiles = []; parts.dyingTiles = [];
  hud.innerHTML = ""; hud.classList.remove("on");
  endCard.classList.remove("on");
  bg.style.backgroundImage = `url(${asset(scene === "respawn" ? "bg_arena2.jpg" : "bg_lobby.jpg")})`;
  death.style.display = scene === "respawn" ? "" : "none";
  borderCv.style.display = scene === "respawn" ? "" : "none";
  spawnE.style.display = backE.style.display = scene === "join" ? "" : "none";
  qHint.e.textContent = scene === "join" ? "Tap a loadout, then SPAWN" : "Tap a loadout to respawn with it";
  const open = scene === "respawn" ? RULES.open : 0.05;
  header.land(open, K.Presets.Panel);
  parts.caps.forEach((c, i) => c.land(open + 0.1 + i * 0.05, K.Presets.Stamp, 2));
  parts.slots.forEach((s, i) => { s.land(open + 0.08 + i * 0.05, K.Presets.Splat, 4, i % 2 ? -1 : 1); s.e.classList.remove("locked", "ready"); updateSlot(i); });
  parts.names.forEach((n, i) => n.land(open + 0.22 + i * 0.05, K.Presets.Stamp, 2));
  outline.x = slotX(0); outline.move = null; outline.land(open + 0.42, K.Presets.Dot, 2); outline.visible = true;
  parts.cards.forEach((c, i) => { c.land(open + 0.12 + i * 0.06, K.Presets.Panel, 4); c.slide(open + 0.12 + i * 0.06, L.qx - 60, qY(i), 0.45); updateCard(i); });
  qTitle.land(open + 0.1, K.Presets.Panel, 4); qTitle.slide(open + 0.1, L.qx - 60, L.qTitleY, 0.45);
  qHint.land(open + 0.4, K.Presets.Panel, 4);
  spawnBtn.land(open + 0.25, K.Presets.Splat, 4); backBtn.land(open + 0.3, K.Presets.Panel, 4);
  buildTiles(0, open + 0.18, 4);
  cat.land(open + 0.2, K.Presets.Stamp, 2);
  // death screen entrance (as live: border slams from x1.3, card parts land 0.18-1.5 s)
  dPill.land(0.18, K.Presets.Stamp, 4); dSplat.land(0.1, K.Presets.Splat, 4); dName.land(0.3, K.Presets.Stamp, 4);
  dAvatar.land(0.45, K.Presets.Splat, 4, -1); dCount.land(0.55, K.Presets.Splat, 4); dLabel.land(0.7, K.Presets.Stamp, 4);
  dHint.land(0.85, K.Presets.Panel, 4); dKey.visible = false; dAuto.visible = false;
  for (const p of [header, ...parts.caps, ...parts.slots, ...parts.names, outline, cat, desc, qTitle, ...parts.cards, qHint, spawnBtn, backBtn]) p.leave = null;
  if (opts.at !== undefined) fastForward(opts.at);
}
function fastForward(t) { // jump to a settled moment (used for the still first frame)
  S.t = t;
  for (const p of allParts()) p.hover.v = p.hover.target = 0;
}
function allParts() { return [header, ...parts.caps, ...parts.slots, ...parts.names, outline, cat, desc, qTitle, ...parts.cards, qHint, spawnBtn, backBtn, ...parts.tiles, ...parts.dyingTiles, ...parts.death]; }

function act(a) {
  if (S.demo && !a.fromDemo) { S.demo = null; } // a real click takes over from the demo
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
    tile.pressAt = t;
    pick(S.step, tile.item, tile, t + 0.06);
  } else if (a.kind === "slot") {
    parts.slots[a.i].pressAt = t;
    goStep(a.i, t + 0.05);
  } else if (a.kind === "quick") {
    quick(a.i, t);
  } else if (a.kind === "spawn") {
    if (S.scene !== "join") return;
    spawnBtn.pressAt = t;
    beginCover(t + 0.12, "Deploy");
  } else if (a.kind === "back") {
    if (S.scene !== "join") return;
    backBtn.pressAt = t;
    closeFrame(t + 0.08);
    S.endAt = t + 0.9; S.endText = ["Back to the lobby", "BACK closes the frame without deploying. Nothing was sent, so the lobby still has your last saved picks."];
  } else if (a.kind === "prev" || a.kind === "next") {
    const base = S.phase === "ready" ? (a.kind === "next" ? -1 : 4) : S.step;
    let i = base + (a.kind === "next" ? 1 : -1);
    while (i >= 0 && i < 4 && choicesFor(i).length < 2) i += a.kind === "next" ? 1 : -1;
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
  if (!isRandom) S.picks[key] = item;
  // the pick saves into the selected loadout (debounced like LobbyController.flushSaves)
  if (!isRandom) { S.loadouts[S.sel][key] = item; S.saveDue = at + 0.35; }
  parts.tiles.forEach((tl) => tl.e.classList.toggle("current", tl === tile));
  const fly = 0.3;
  flyer(item, tile.x, tile.y - 6, L.tile * 0.86, slot.x, slot.y, L.slot * 0.9, at, fly);
  setTimeoutT(at + fly, () => {
    updateSlot(stepIndex);
    slot.punchAt = S.t; slot.punchPeak = 1.18;
    ring(slot.x, slot.y, L.slot + 40, INK_MINE, S.t, 1);
    spray(slot.x, slot.y, 80, INK_MINE, 6, 1, S.t, 300 + stepIndex * 7 + (S.t * 10) | 0);
    parts.names[stepIndex].land(S.t, K.Presets.Stamp, 1);
    updateCard(S.sel); parts.cards[S.sel].punchAt = S.t; parts.cards[S.sel].punchPeak = 1.06;
  });
  // advance to the next category that has a choice; single-choice categories are skipped with a pulse
  let next = stepIndex + 1;
  const skipped = [];
  while (next < 4 && choicesFor(next).length < 2) { skipped.push(next); next++; }
  skipped.forEach((i, n) => setTimeoutT(at + fly + 0.12 + n * 0.18, () => { parts.slots[i].punchAt = S.t; parts.slots[i].punchPeak = 1.08; skipTag(i); }));
  const when = at + fly + 0.1 + skipped.length * 0.18;
  if (next < 4) setTimeoutT(when, () => goStep(next, S.t));
  else setTimeoutT(when, () => becomeReady(S.t));
}
function skipTag(i) {
  const e = el("div", "skiptag", fxLayer, "ONLY ONE OWNED");
  fx.push({ kind: "tag", e, at: S.t });
  e.style.transform = `translate(${slotX(i) - 90}px, ${L.slotY - 104}px)`;
}
function goStep(i, at) {
  if (choicesFor(i).length < 2 && S.phase !== "ready") { /* single choice: still allow a look */ }
  const from = S.phase === "ready" ? null : S.step;
  S.step = i; S.phase = "pick";
  parts.slots.forEach((s) => s.e.classList.remove("ready"));
  outline.visible = true;
  if (from === null) { outline.x = slotX(i); outline.move = null; outline.land(at, K.Presets.Dot, 1); }
  else { outline.slide(at, slotX(from), L.slotY, 0.16); outline.x = slotX(i); outline.land(at + 0.14, K.Presets.Dot, 1, 1, 0.82); }
  buildTiles(i, at, 1.5);
}
function becomeReady(at) {
  S.phase = "ready";
  outline.dryAt(at, 1);
  for (const tl of parts.tiles) { tl.dryAt(at, 1); tl.e.style.pointerEvents = "none"; parts.dyingTiles.push(tl); }
  parts.tiles = [];
  catE.querySelector(".title").textContent = "READY!";
  catE.classList.add("ready");
  cat.land(at, K.Presets.Stamp, 1.5);
  desc.e.innerHTML = S.scene === "respawn"
    ? `You respawn with this loadout. Click a slot to change it.`
    : `Press <span class="kc">F</span> or SPAWN to join with this loadout. Click a slot to change it.`;
  desc.land(at + 0.05, K.Presets.Panel, 1);
  parts.slots.forEach((s, i) => setTimeoutT(at + 0.05 + i * 0.07, () => { s.e.classList.add("ready"); s.punchAt = S.t; s.punchPeak = 1.07; }));
  if (S.scene === "join") setTimeoutT(at + 0.3, () => { spawnBtn.punchAt = S.t; spawnBtn.punchPeak = 1.1; spawnE.classList.add("go"); });
}
function quick(i, t) {
  const card = parts.cards[i];
  card.pressAt = t;
  S.sel = i;
  S.picks = { ...S.loadouts[i] }; S.random = {};
  parts.cards.forEach((c, k) => updateCard(k));
  card.punchAt = t + 0.05; card.punchPeak = 1.08;
  ring(card.x, card.y, 160, LIME, t + 0.05, 1);
  parts.slots.forEach((s, k) => { s.flipAt = t + 0.08 + k * 0.06; s.onFlip = () => updateSlot(k); });
  setTimeoutT(t + 0.08 + 4 * 0.06 + 0.1, () => becomeReady(S.t));
  toast(`Loadout ${i + 1} selected`, t + 0.1);
}
function beginCover(t, why) {
  if (S.coverAt !== null) return;
  S.coverAt = t; S.coverWhy = why;
  S.lockedAt = t;
  // lock: roll Random categories, flush the pending save, then close
  for (const key of SLOT_KEYS) if (S.random[key]) {
    const owned = STEPS[SLOT_KEYS.indexOf(key)].items;
    S.picks[key] = owned[Math.floor(Math.random() * owned.length)];
    S.loadouts[S.sel][key] = S.picks[key];
    S.rolled = (S.rolled || []).concat([`${ITEMS[S.picks[key]].name}`]);
  }
  if (S.saveDue > 0) { S.saveDue = -1; flashSaved(t); }
  closeFrame(t);
}
function closeFrame(t) {
  S.interactive = false;
  const all = [header, ...parts.caps, ...parts.names, cat, desc, qTitle, ...parts.cards, qHint, spawnBtn, backBtn, ...parts.tiles];
  all.forEach((p, i) => p.dryAt(t + Math.min(i, 12) * 0.012, 1.5));
  parts.slots.forEach((s, i) => s.dryAt(t + 0.05 + i * 0.03, 1.5));
  outline.dryAt(t, 1);
}
function flashSaved(t) {
  const c = parts.cards[S.sel];
  c.e.classList.add("flash");
  c.punchAt = t; c.punchPeak = 1.06;
  setTimeoutT(t + 1.1, () => c.e.classList.remove("flash"));
}
const toastE = el("div", "toast", stage);
let toastAt = -99;
function toast(text, at) { toastE.textContent = text; toastAt = at; }

// timers on the scene clock (so slow-motion and pause work)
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
  // ink look: lighter body, darker edge, one gloss (the white SplatWipe art painted in the team ink)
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
  const p = S.picks;
  const rows = [["1", p.Primary, true], ["2", p.Secondary, false], ["3", p.Utility, false]];
  const list = el("div", "wlist", hud);
  rows.forEach(([key, item, inHand], i) => {
    const r = el("div", "wrow" + (inHand ? " hand" : ""), list, `<img class="sk" src="${asset(ITEMS[item].pic)}" alt=""><div class="wname">${inHand ? ITEMS[item].name : ""}</div><div class="wkey">${key}</div>`);
    r.style.animationDelay = (0.08 * i).toFixed(2) + "s";
  });
  const bar = el("div", "abar", hud);
  [p.Special, "soon", "soon"].forEach((it, i) => {
    const plate = el("div", "aplate" + (i ? " soon" : ""), bar, `<img src="${asset(i ? "ability_tidalslam.png" : ITEMS[it].pic)}" alt="">${i ? "" : `<div class="kc">F</div><div class="lock">5</div>`}`);
    plate.style.animationDelay = (0.1 + 0.06 * i).toFixed(2) + "s";
  });
  el("div", "hp", hud, `<div class="fill"></div><span>200</span>`);
  el("div", "hudnote", hud, `Spawned with <b>${ITEMS[p.Primary].name}</b>, ${ITEMS[p.Secondary].name}, ${ITEMS[p.Utility].name} and <b>${ITEMS[p.Special].name}</b>${S.rolled ? ` (Random rolled ${S.rolled.join(", ")})` : ""}.`);
  S.hudAt = t;
}

// ------------------------------------------------------------------------------------------------ demo scripts
// Paced like the reference clip: ~0.3-0.5 s per pick.
function demoRespawn() {
  return [
    { at: 1.55, move: () => tileCenter(2) }, { at: 1.95, hover: 2 }, { at: 2.15, move: () => tileCenter(3) }, { at: 2.45, hover: 3 },
    { at: 2.65, click: () => act({ kind: "pick", k: 3, fromDemo: true }) },
    { at: 3.45, move: () => tileCenter(2) }, { at: 3.8, hover: 2 }, { at: 4.0, click: () => act({ kind: "pick", k: 2, fromDemo: true }) },
    { at: 4.75, move: () => tileCenter(2) }, { at: 5.1, hover: 2 }, { at: 5.3, click: () => act({ kind: "pick", k: 2, fromDemo: true }) },
    { at: 6.3, move: () => [1347, 860] }, { at: 6.8, click: () => act({ kind: "respawnNow", fromDemo: true }), key: "SPACE" },
  ];
}
function demoJoin() {
  return [
    { at: 1.1, move: () => [L.qx, qY(2)] }, { at: 1.45, hoverCard: 2 }, { at: 1.7, click: () => act({ kind: "quick", i: 2, fromDemo: true }) },
    { at: 2.6, move: () => [slotX(0), L.slotY] }, { at: 2.9, click: () => act({ kind: "slot", i: 0, fromDemo: true }) },
    { at: 3.25, move: () => tileCenter(3) }, { at: 3.55, hover: 3 }, { at: 3.75, click: () => act({ kind: "pick", k: 3, fromDemo: true }) },
    { at: 4.55, move: () => tileCenter(1) }, { at: 4.85, hover: 1 }, { at: 5.05, click: () => act({ kind: "pick", k: 1, fromDemo: true }) },
    { at: 5.8, move: () => tileCenter(0) }, { at: 6.1, hover: 0 }, { at: 6.3, click: () => act({ kind: "pick", k: 0, fromDemo: true }) },
    { at: 7.1, move: () => [L.spawn.x, L.spawn.y] }, { at: 7.45, hoverSpawn: true }, { at: 7.7, click: () => act({ kind: "spawn", fromDemo: true }), key: "F" },
  ];
}
function tileCenter(k) { const tl = parts.tiles[k]; return tl ? [tl.x, tl.y + 10] : [960, L.tileY]; }
let cur = { x: 1200, y: 700, from: null, to: null, at: 0, dur: 0.35, shown: false, clickAt: -9 };
function runDemo(t) {
  if (!S.demo) { cursor.style.display = "none"; return; }
  cursor.style.display = "";
  while (S.demo.length && S.demo[0].at <= t) {
    const s = S.demo.shift();
    if (s.move) { const [x, y] = s.move(); cur.from = [cur.x, cur.y]; cur.to = [x, y]; cur.at = s.at; cur.dur = 0.32; }
    if (s.hover !== undefined && S.interactive) hoverTile(s.hover);
    if (s.hoverCard !== undefined) parts.cards[s.hoverCard].hover.target = 1;
    if (s.hoverSpawn) spawnBtn.hover.target = 1;
    if (s.click) { cur.clickAt = s.at; s.click(); parts.cards.forEach((c) => (c.hover.target = 0)); }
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
function tick(dt) {
  S.t += dt;
  const t = S.t;
  if (S.holdDeath) S.deathOffset += dt;
  const td = t - S.deathOffset;
  runTimers(t);
  runDemo(t);
  // interactive once the frame has landed enough to read
  const open = S.scene === "respawn" ? RULES.open : 0.05;
  S.interactive = S.coverAt === null && S.endAt === null && t >= open + 0.15 && (S.phase === "pick" || S.phase === "ready" || S.phase === "open");
  if (S.phase === "open" && t >= open + 0.15) S.phase = "pick";
  frame.classList.toggle("live", S.interactive);
  if (S.saveDue > 0 && t >= S.saveDue) { S.saveDue = -1; flashSaved(t); }

  // respawn clock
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
  // wipe -> HUD
  if (S.coverAt !== null) {
    const age = t - S.coverAt;
    if (age >= RULES.cover && !S.bgSwapped) {
      S.bgSwapped = true;
      death.style.display = "none"; borderCv.style.display = "none";
      bg.style.backgroundImage = `url(${asset(S.scene === "respawn" ? "bg_arena1.jpg" : "bg_arena2.jpg")})`;
    }
    if (age >= RULES.cover + RULES.hold && S.hudAt === null) showHud(t);
    if (age >= RULES.cover + RULES.hold + RULES.reveal + 2.6 && S.endAt === null) {
      S.endAt = t;
      S.endText = S.scene === "respawn"
        ? [S.coverWhy === "Auto" ? "Auto respawn at 10 s" : "Respawned early with RESPAWN NOW", "The picks were saved to the selected loadout before the wipe covered the screen, so the server equipped them at this spawn."]
        : ["Deployed", "SPAWN saved the picks, then sent RequestDeploy with the selected loadout. The deploy wipe played as it does today."];
    }
  }
  if (S.endAt !== null && t >= S.endAt) {
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = S.endText[0];
    endCard.querySelector(".ec-sub").textContent = S.endText[1];
  }
  // blur + scrim (the world behind the frame, like the reference; GUI stays sharp)
  const open2 = S.scene === "respawn" ? RULES.open - 0.1 : 0;
  let b = K.outCubic(K.clamp((t - open2) / 0.3, 0, 1));
  if (S.lockedAt !== null) b *= 1 - K.outCubic(K.clamp((t - S.lockedAt) / 0.3, 0, 1));
  if (S.endAt !== null && S.coverAt === null) b *= 1 - K.clamp((t - S.endAt + 0.9) / 0.3, 0, 1);
  bg.style.filter = `blur(${(12 * b).toFixed(2)}px) brightness(${(1 - 0.18 * b).toFixed(3)}) saturate(${(1 - 0.25 * b).toFixed(3)})`;
  scrim.style.opacity = (0.42 * b).toFixed(3);
  // border slam (respawn)
  if (S.scene === "respawn" && borderCv.style.display !== "none") {
    const l = K.land(t, K.Presets.Panel, 2, 1, 1.3);
    borderCv.style.opacity = l.a.toFixed(3);
    borderCv.style.transform = `scale(${l.s.toFixed(4)})`;
  }
  for (const p of allParts()) p.render(t, dt);
  parts.dyingTiles = parts.dyingTiles.filter((tl) => { if (tl.gone(t)) { tl.e.remove(); return false; } return true; });
  stepFx(t);
  drawWipe(t);
  // toast
  const ta = t - toastAt;
  toastE.style.opacity = ta < 0 ? 0 : ta < 0.15 ? ta / 0.15 : ta < 1.4 ? 1 : Math.max(0, 1 - (ta - 1.4) / 0.3);
  document.getElementById("clock").textContent = S.scene === "respawn" ? `${td.toFixed(1)} s after the splat${S.holdDeath ? " (countdown waits for your first click)" : ""}` : `${t.toFixed(1)} s after SPAWN was pressed in the lobby`;
}
// capture hook: pause, then step the scene clock by hand (deterministic stills for the plan)
window.__equip = { S, tick, setScene: (scene, mode) => setScene(scene, mode), run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; } };

// ------------------------------------------------------------------------------------------------ controls
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; wrap.style.height = H * k + "px"; }
window.addEventListener("resize", fit);
document.addEventListener("keydown", (e) => {
  if (e.target && (e.target.tagName === "INPUT" || e.target.tagName === "SELECT" || e.target.tagName === "TEXTAREA")) return;
  if (!wrap.matches(":hover") && document.activeElement !== wrap && !wrap.contains(document.activeElement)) return;
  const k = e.key.toLowerCase();
  if (["1", "2", "3", "4"].includes(k)) act({ kind: "quick", i: +k - 1 });
  else if (k === "q") act({ kind: "prev" });
  else if (k === "e") act({ kind: "next" });
  else if (k === "arrowright") act({ kind: "hoverMove", dir: 1 });
  else if (k === "arrowleft") act({ kind: "hoverMove", dir: -1 });
  else if (k === "enter") act({ kind: "pickHovered" });
  else if (k === "f") act({ kind: "spawn" });
  else if (k === " ") act({ kind: "respawnNow" });
  else if (k === "backspace") act({ kind: "back" });
  else return;
  e.preventDefault();
});
function setScene(scene, mode) { // mode: "demo" | "try" (real timing from the splat) | "rest" (settled, countdown held)
  document.querySelectorAll("[data-scene]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.scene === scene)));
  timers = [];
  resetScene(scene, { demo: mode === "demo", hold: mode === "rest", at: mode === "rest" ? (scene === "respawn" ? 1.9 : 1.2) : undefined });
  wrap.focus({ preventScroll: true });
}
document.querySelectorAll("[data-scene]").forEach((b) => b.addEventListener("click", () => setScene(b.dataset.scene, "rest")));
document.getElementById("playDemo").addEventListener("click", () => setScene(S.scene, "demo"));
document.getElementById("restart").addEventListener("click", () => setScene(S.scene, "try"));
document.getElementById("ecReplay").addEventListener("click", () => setScene(S.scene, "demo"));
wrap.addEventListener("pointerdown", () => wrap.focus({ preventScroll: true }));
document.getElementById("speed").addEventListener("change", (e) => { S.speed = +e.target.value; });
document.getElementById("pause").addEventListener("click", (e) => {
  S.playing = !S.playing; e.currentTarget.textContent = S.playing ? "Pause" : "Play"; e.currentTarget.setAttribute("aria-pressed", String(!S.playing));
});

// ------------------------------------------------------------------------------------------------ boot
async function boot() {
  const pics = ["border_white.png", "border_shine.png", "splat_white.png", "splat_shine.png", ...Object.values(ITEMS).map((i) => i.pic)];
  await Promise.all(pics.map(loadImg));
  try { await document.fonts.load('40px "Fredoka One"'); } catch (_) { /* fallback face */ }
  // killer-ink border and splat: white tint art x Cobalt + the untinted shine (SplattedScreen's NoTint pairs)
  const g = borderCv.getContext("2d");
  if (IMG["border_white.png"]) g.drawImage(tinted(IMG["border_white.png"], INK_ENEMY), 0, 0, W, H);
  if (IMG["border_shine.png"]) g.drawImage(IMG["border_shine.png"], 0, 0, W, H);
  const sg = dSplatCv.getContext("2d");
  if (IMG["splat_white.png"]) sg.drawImage(tinted(IMG["splat_white.png"], INK_ENEMY), 0, 0);
  if (IMG["splat_shine.png"]) sg.drawImage(IMG["splat_shine.png"], 0, 0);
  fit();
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  stage.style.setProperty("--shine", `url(${asset("card_shine.webp")})`);
  setScene("respawn", "rest");
  if (reduced) { S.playing = false; document.getElementById("pause").textContent = "Play"; }
  requestAnimationFrame((n) => { last = n; loop(n); });
  document.body.classList.add("ready");
}
boot();
