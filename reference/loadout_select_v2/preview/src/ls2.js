// LoadoutSelect v2 preview (2026-10-27; reference/loadout_select_v2/PLAN.md): the look and the motion of the user's
// RIVALS clip (reference/loadout_select/design_reference.mov) on the game's items, drawn from the Figma frames in the
// InkShot section "LoadoutSelectNew" (1319:2). The scene clock only moves through tick(dt), so tools/record.mjs gets
// exact frames: window.__ls.demo(name) + window.__ls.run(t).
//
// Clip motion it copies (PLAN §3): the world blurs (0-0.45 s), the whole screen appears at once (0.50), the white
// stroke pops onto the slot (x1.15 -> 1, 0.12 s), pictures pop in as they load, a hovered card grows x1.1, a pressed
// one shrinks to x0.9, a pick swaps at once (the slot holds the item, the stroke pops onto the next slot, the list is
// the next slot's), and after the last pick the screen is gone 0.3 s later.
// (2026-10-27, user: "Where the players can select what weapons & abilities that want to use change it to show these
// weapons for players to select from") the list is the user's weapon cards: card colour = rarity, the card you are on
// (hover, or after a death the item you have) wears the white Selected frame. Card pictures: art/cards/<key>[_sel].png,
// rendered from the Figma section (white + black renders -> exact alpha).

const W = 1920, H = 1080;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
const asset = (p) => "art/" + p;

// ItemRarity.Gradient (ls-rarity, 2026-10-17): the five rarity looks
const TIERS = {
  Common: ["#FFFFFF", "#9C9C9C", "#E0E0E0"], Uncommon: ["#70FF91", "#00BC2C", "#70FF91"], Rare: ["#6EFFF3", "#0095FF", "#6EFFF3"],
  Epic: ["#FF00EE", "#9900FF", "#FF00EE"], Legendary: ["#FFEA00", "#FF8000", "#FFEA00"],
};
// slot pictures: "gun" = the game's render turned 25 deg (barrel up-right), "art" = the user's card art (already angled),
// "icon" = an ability icon upright
const ITEMS = {
  GoldenC: { name: "Golden", tier: "Common", card: "GoldenC", pic: "userart/golden.png", kind: "art" },
  GoldenU: { name: "Golden", tier: "Uncommon", card: "GoldenU", pic: "userart/golden.png", kind: "art" },
  PumpShotgun: { name: "Pump Shotgun", tier: "Rare", card: "PumpShotgun", pic: "userart/pump_shotgun.png", kind: "art" },
  Firework: { name: "Firework", tier: "Epic", card: "Firework", pic: "userart/firework.png", kind: "art" },
  FunnyGuy: { name: "Funny Guy", tier: "Legendary", card: "FunnyGuy", pic: "userart/funny_guy.png", kind: "art" },
  InkPistol: { name: "Pistol", tier: "Common", card: "Pistol", pic: "guns/InkPistol.png", kind: "gun" },
  InkGrenade: { name: "Grenade", tier: "Common", card: "Grenade", pic: "guns/InkGrenade.png", kind: "gun" },
  InkRPG: { name: "RPG", tier: "Legendary", card: "RPG", pic: "guns/InkRPG.png", kind: "gun" },
  TidalSlam: { name: "Tidal Slam", tier: "Rare", card: "TidalSlam", pic: "ability_tidalslam.png", kind: "icon" },
  InkTempest: { name: "Ink Tempest", tier: "Epic", card: "InkTempest", pic: "ability_inktempest.png", kind: "icon" },
};
const cardSrc = (id, sel) => asset(`cards/${ITEMS[id].card}${sel ? "_sel" : ""}.png`);
const SLOTS = [
  { key: "Primary", word: "primary", items: ["GoldenC", "GoldenU", "PumpShotgun", "Firework", "FunnyGuy"] },
  { key: "Secondary", word: "secondary", items: ["InkPistol"] },
  { key: "Utility", word: "utility", items: ["InkGrenade", "InkRPG"] },
  { key: "Special", word: "ability", items: ["TidalSlam", "InkTempest"] },
];
const OWNED = new Set(["GoldenC", "GoldenU", "PumpShotgun", "Firework", "InkPistol", "InkGrenade", "InkRPG", "TidalSlam", "InkTempest"]);
const PRICES = { FunnyGuy: 3500 };
const SAVED = { Primary: "PumpShotgun", Secondary: "InkPistol", Utility: "InkRPG", Special: "InkTempest" };
const ownedIn = (i) => SLOTS[i].items.filter((x) => OWNED.has(x));
const hasChoice = (i) => ownedIn(i).length >= 2;
// cards: 125 x 125 (the art pokes 9 px above the card body), 10 px apart, row centred, top at y 413
const L = { slotX0: 727, slotY: 265, slot: 106, slotStep: 120, stroke: 118, tile: 125, tileStep: 135, tileY: 413, cardTop: 9 };
const slotCX = (i) => L.slotX0 + i * L.slotStep + L.slot / 2;
const slotCY = L.slotY + L.slot / 2;
const T = { blur: 0.45, show: 0.5, strokeLead: 0.05, pop: 0.12, picPop: 0.1, picStagger: 0.02, close: 0.3, toastHold: 1.6, lock: 8.6 };

const stage = document.getElementById("stage");
function el(tag, cls, parent = stage, html = "") {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html) e.innerHTML = html;
  parent.appendChild(e);
  return e;
}
const world = el("div", "world");
world.style.backgroundImage = `url(${asset("world_baseplate.png")})`;
const deathE = el("img", "death"); deathE.src = asset("death_overlay.png"); deathE.alt = "";
const ui = el("div", "ui");
el("div", "header", ui, `<div class="bar"></div><div class="label">Map: Tidewater Plaza</div>`);
const slotEls = SLOTS.map((s, i) => {
  const e = el("div", "slot", ui, `<div class="base"></div><img class="pic" alt="">`);
  e.style.left = L.slotX0 + i * L.slotStep + "px"; e.style.top = L.slotY + "px";
  return e;
});
const strokeE = el("div", "stroke", ui);
const listE = el("div", "list", ui);
const toastE = el("div", "toast", ui, `<div class="bar"></div><div class="label"></div>`);
const cursor = el("div", "cursor", stage, `<svg viewBox="0 0 24 24" width="40" height="40"><path d="M4 2 L4 20 L9 15 L12.5 22 L15.5 20.6 L12 13.8 L19 13.8 Z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>`);
const keyE = el("div", "keycap", stage);
const captionE = el("div", "caption", stage);
const endCard = el("div", "endcard", stage, `<div class="ec"><div class="ec-title"></div><div class="ec-sub"></div></div>`);
const PADLOCK = `<svg width="30" height="36" viewBox="0 0 30 36"><path d="M8 15V10a7 7 0 0 1 14 0v5" fill="none" stroke="#fff" stroke-width="4.5" stroke-linecap="round"/><rect x="2" y="15" width="26" height="19" rx="5" fill="#fff"/></svg>`;

const S = {};
function reset(scene, demo) {
  Object.assign(S, {
    t: 0, scene, demo, captions: false, cap: null, pressSlot: null, picks: {}, blank: new Set(), step: 0, tiles: [],
    showAt: scene === "respawn" ? 0.55 : T.show, strokeAt: 0, closeAt: null, allSetAt: null,
    slotPop: [-99, -99, -99, -99], slotShake: [-99, -99, -99, -99], toast: null, key: null, endAt: null, endText: null,
    cur: { x: 1560, y: 980, fx: 1560, fy: 980, tx: 1560, ty: 980, at: 0, dur: 0, shown: false, downAt: -99 },
    pressK: null, events: demo ? DEMOS[demo]() : [], next: 0,
  });
  if (scene === "respawn") Object.assign(S.picks, SAVED);
  else for (const s of SLOTS) S.blank.add(s.key);
  S.strokeAt = S.showAt + T.strokeLead;
  deathE.style.display = scene === "respawn" ? "block" : "none";
  endCard.classList.remove("on");
  buildList(S.showAt + 0.1);
}

function buildList(at) {
  listE.innerHTML = "";
  if (S.step < 0) { S.tiles = []; return; }
  const def = SLOTS[S.step];
  const n = def.items.length, width = L.tile * n + (L.tileStep - L.tile) * (n - 1);
  S.tiles = def.items.map((id, k) => {
    const locked = !OWNED.has(id);
    const current = !S.blank.has(def.key) && S.picks[def.key] === id;
    const e = el("div", "tile card" + (locked ? " locked" : ""), listE,
      `<img class="face" src="${cardSrc(id, false)}" alt="">` +
      (locked ? `<div class="lock">${PADLOCK}<div class="price"><img src="${asset("coin.webp")}" alt=""><span>${PRICES[id].toLocaleString("en-US")}</span></div></div>` : ""));
    const x = 960 - width / 2 + k * L.tileStep;
    e.style.left = x + "px"; e.style.top = L.tileY + "px";
    return { id, e, k, x, locked, current, sel: false, s: 1, popAt: at + k * T.picStagger, shakeAt: -99 };
  });
}

function toast(text, at) { S.toast = { text, at }; toastE.querySelector(".label").textContent = text; }
function goSlot(i, at) {
  if (S.step === i) return;
  S.step = i; S.strokeAt = at;
  buildList(at + 0.02);
}
function pick(k, at) {
  const tile = S.tiles[k];
  if (!tile || S.step < 0) return;
  if (tile.locked) {
    tile.shakeAt = at;
    toast(`${ITEMS[tile.id].name} is locked: buy it in the Weapons screen for ${PRICES[tile.id].toLocaleString("en-US")} coins`, at);
    return;
  }
  const from = S.step;
  S.picks[SLOTS[from].key] = tile.id; S.blank.delete(SLOTS[from].key); S.slotPop[from] = at;
  // on to the next slot with a choice; a slot you own one item for fills itself on the way (and when nothing else is empty)
  let next = null;
  for (let i = from + 1; i < SLOTS.length; i++) {
    if (hasChoice(i)) { if (S.scene === "respawn" || S.blank.has(SLOTS[i].key)) { next = i; break; } }
    else if (S.blank.has(SLOTS[i].key)) { S.picks[SLOTS[i].key] = ownedIn(i)[0]; S.blank.delete(SLOTS[i].key); S.slotPop[i] = at + 0.04; }
  }
  if (next === null && S.scene !== "respawn") for (let i = 0; i < from; i++) if (S.blank.has(SLOTS[i].key) && hasChoice(i)) { next = i; break; }
  if (next === null) {
    S.allSetAt = at; S.step = -1; buildList(at);
    if (S.scene !== "respawn") S.closeAt = at + T.close;
    return;
  }
  S.step = next; S.strokeAt = at;
  buildList(at + 0.02);
}
function spawnPress(at) {
  const empty = SLOTS.findIndex((s, i) => S.blank.has(s.key) && hasChoice(i));
  if (empty >= 0) {
    goSlot(empty, at);
    S.slotShake[empty] = at;
    toast(`Pick your ${SLOTS[empty].word} first`, at);
    return;
  }
  S.closeAt = at;
}

// ------------------------------------------------------------------------------------------------ demos
// events: { at, move: [x, y, dur] } | { at, down } | { at, up } | { at, key, label, act } | { at, cap: [text, until] } | { at, end: [title, sub] }
const tileC = (k, n) => [960 - (L.tile * n + (L.tileStep - L.tile) * (n - 1)) / 2 + k * L.tileStep + 62, L.tileY + 70];
const DEMOS = {
  join: () => [
    { at: 0.0, cap: ["Join: the world blurs, then the whole screen appears at once, every slot empty", 2.0] },
    { at: 0.9, move: [...tileC(0, 5), 0.45] },
    { at: 1.55, move: [...tileC(1, 5), 0.3] },
    { at: 2.05, cap: ["SPAWN before every slot is picked: no deploy, the empty slot shakes", 3.4] },
    { at: 2.25, key: "F", label: "lobby SPAWN", act: () => spawnPress(S.t) },
    { at: 3.45, cap: ["A locked card shakes and says what it costs", 4.6] },
    { at: 3.45, move: [...tileC(4, 5), 0.4] },
    { at: 4.0, down: true }, { at: 4.1, up: true },
    { at: 4.75, cap: ["The card you are on wears the Selected frame; press x0.9 and the pick swaps at once: the Pistol fills itself (the only Secondary you own)", 6.7] },
    { at: 4.75, move: [...tileC(2, 5), 0.4] },
    { at: 5.45, down: true }, { at: 5.6, up: true },
    { at: 6.05, move: [...tileC(0, 2), 0.35] },
    { at: 6.55, move: [...tileC(1, 2), 0.3] },
    { at: 7.05, down: true }, { at: 7.2, up: true },
    { at: 7.4, cap: ["Number keys pick too; after the last pick the screen is gone 0.3 s later and you deploy", 9.2] },
    { at: 7.9, key: "2", label: "picks Ink Tempest", act: () => pick(1, S.t) },
    { at: 9.0, end: ["Deployed with your picks", "Pump Shotgun, Pistol, RPG and Ink Tempest, picked one card at a time like the clip, and saved as your loadout."] },
  ],
  respawn: () => [
    { at: 0.0, cap: ["After a death the same screen appears over the death card, holding your loadout; the card you have is selected", 2.0] },
    { at: 1.2, move: [slotCX(2), slotCY, 0.5] },
    { at: 2.05, cap: ["Click a slot: the stroke pops onto it and the list swaps at once", 3.4] },
    { at: 2.05, down: true }, { at: 2.15, up: true },
    { at: 2.9, move: [...tileC(0, 2), 0.4] },
    { at: 3.45, cap: ["Pick the Grenade; the stroke moves on to the ability", 4.9] },
    { at: 3.6, down: true }, { at: 3.75, up: true },
    { at: 4.6, move: [1500, 960, 0.6] },
    { at: 5.0, cap: ["Change anything until the respawn wipe (8.6 s in TDM / CTF); it never deploys by itself", 8.5] },
    { at: T.lock, act: () => { S.closeAt = S.t; } },
    { at: 9.0, end: ["Respawned with the Grenade", "Utility changed for this life (and saved); everything else kept."] },
  ],
  // timed to the clip's beats for the side-by-side video (no captions, no end card)
  compare: () => [
    { at: 1.6, move: [...tileC(0, 5), 0.5] },
    { at: 2.45, move: [...tileC(2, 5), 0.2] },
    { at: 2.85, down: true }, { at: 2.95, up: true },
    { at: 3.6, move: [...tileC(0, 2), 0.3] },
    { at: 4.15, move: [...tileC(1, 2), 0.2] },
    { at: 4.5, down: true }, { at: 4.6, up: true },
    { at: 5.2, move: [...tileC(1, 2), 0.3] },
    { at: 5.85, down: true }, { at: 5.95, up: true },
  ],
};
DEMOS.motion = DEMOS.join;
const DEMO_SCENE = { join: "join", respawn: "respawn", compare: "join", motion: "join" };

function hitTile(x, y) {
  for (const tile of S.tiles) if (x >= tile.x && x <= tile.x + L.tile && y >= L.tileY + L.cardTop && y <= L.tileY + L.tile) return tile.k;
  return null;
}
function hitSlot(x, y) {
  for (let i = 0; i < SLOTS.length; i++) {
    const x0 = L.slotX0 + i * L.slotStep;
    if (x >= x0 && x <= x0 + L.slot && y >= L.slotY && y <= L.slotY + L.slot) return i;
  }
  return null;
}
function runEvents(t) {
  while (S.next < S.events.length && S.events[S.next].at <= t + 1e-9) {
    const ev = S.events[S.next++];
    const c = S.cur;
    if (ev.move) { c.shown = true; c.fx = c.x; c.fy = c.y; c.tx = ev.move[0]; c.ty = ev.move[1]; c.at = ev.at; c.dur = ev.move[2]; }
    if (ev.down) { c.downAt = ev.at; S.pressK = live(t) ? hitTile(c.x, c.y) : null; S.pressSlot = live(t) ? hitSlot(c.x, c.y) : null; }
    if (ev.up) {
      if (S.pressK !== null && hitTile(c.x, c.y) === S.pressK) pick(S.pressK, ev.at);
      else if (S.pressSlot !== null && S.pressSlot !== undefined && hitSlot(c.x, c.y) === S.pressSlot) goSlot(S.pressSlot, ev.at);
      S.pressK = null; S.pressSlot = null;
    }
    if (ev.key) S.key = { key: ev.key, label: ev.label, at: ev.at };
    if (ev.act) ev.act();
    if (ev.cap && S.captions) S.cap = { text: ev.cap[0], until: ev.cap[1] };
    if (ev.end) { S.endAt = ev.at; S.endText = ev.end; }
  }
}
const live = (t) => t >= S.showAt + 0.15 && S.closeAt === null;

// ------------------------------------------------------------------------------------------------ tick
function tick(dt) {
  S.t += dt;
  const t = S.t;
  runEvents(t);
  const c = S.cur;
  if (c.dur > 0) { const u = inOutSine(clamp((t - c.at) / c.dur, 0, 1)); c.x = lerp(c.fx, c.tx, u); c.y = lerp(c.fy, c.ty, u); }

  // the world: blurs as the screen opens (Lighting BlurEffect), clears after it closes
  const respawn = S.scene === "respawn";
  const bOpen = respawn ? clamp((t - 0.45) / 0.3, 0, 1) : clamp(t / T.blur, 0, 1);
  let b = outCubic(bOpen);
  if (S.closeAt !== null) b *= 1 - outCubic(clamp((t - S.closeAt) / 0.25, 0, 1));
  const blurMax = respawn ? 7 : 14;
  world.style.filter = `blur(${(blurMax * b).toFixed(2)}px) brightness(${(1 - 0.12 * b).toFixed(3)})`;

  // the screen: all at once, gone at once
  let a = clamp((t - S.showAt) / 0.06, 0, 1);
  if (S.closeAt !== null) a *= 1 - clamp((t - S.closeAt) / 0.08, 0, 1);
  ui.style.opacity = a.toFixed(3);

  // slots
  SLOTS.forEach((s, i) => {
    const e = slotEls[i];
    const item = S.blank.has(s.key) ? null : S.picks[s.key];
    e.classList.toggle("filled", !!item);
    e.classList.toggle("icon", !!(item && ITEMS[item].kind === "icon"));
    e.classList.toggle("art", !!(item && ITEMS[item].kind === "art"));
    const pic = e.querySelector(".pic");
    if (item && pic.dataset.item !== item) { pic.src = asset(ITEMS[item].pic); pic.dataset.item = item; }
    const pu = clamp((t - S.slotPop[i]) / T.pop, 0, 1);
    const pop = t >= S.slotPop[i] && pu < 1 ? 1 + 0.15 * (1 - outCubic(pu)) : 1;
    pic.style.setProperty("--p", pop.toFixed(4));
    const su = clamp((t - S.slotShake[i]) / 0.32, 0, 1);
    const dx = t >= S.slotShake[i] && su < 1 ? 7 * Math.sin(su * Math.PI * 6) * (1 - su) : 0;
    e.style.transform = `translateX(${dx.toFixed(2)}px)`;
  });

  // stroke: pops onto its slot (x1.15 -> 1)
  if (S.step >= 0 && t >= S.strokeAt) {
    const u = clamp((t - S.strokeAt) / T.pop, 0, 1);
    const s = 1 + 0.15 * (1 - outCubic(u));
    const shake = S.slotShake[S.step];
    const su = clamp((t - shake) / 0.32, 0, 1);
    const dx = t >= shake && su < 1 ? 7 * Math.sin(su * Math.PI * 6) * (1 - su) : 0;
    strokeE.style.opacity = "1";
    strokeE.style.left = slotCX(S.step) - L.stroke / 2 + dx + "px";
    strokeE.style.top = slotCY - L.stroke / 2 + "px";
    strokeE.style.transform = `scale(${s.toFixed(4)})`;
  } else strokeE.style.opacity = "0";

  // tiles: pictures pop in as they load, hover x1.1, press x0.9, a locked press shakes
  const hover = live(t) && c.shown ? hitTile(c.x, c.y) : null;
  const pressed = c.downAt <= t && t - c.downAt < 0.4 && S.pressK !== null;
  const k = 1 - Math.exp(-dt / 0.035);
  // the white Selected frame: the card you are on, else (after a death) the item you have
  const onK = hover !== null ? hover : (S.tiles.find((x) => x.current) || {}).k;
  for (const tile of S.tiles) {
    const sel = tile.k === onK;
    if (sel !== tile.sel) { tile.sel = sel; tile.e.querySelector(".face").src = cardSrc(tile.id, sel); }
    const target = pressed && S.pressK === tile.k ? 0.9 : hover === tile.k ? 1.1 : 1;
    tile.s += (target - tile.s) * k;
    const su = clamp((t - tile.shakeAt) / 0.32, 0, 1);
    const dx = t >= tile.shakeAt && su < 1 ? 7 * Math.sin(su * Math.PI * 6) * (1 - su) : 0;
    tile.e.style.transform = `translateX(${dx.toFixed(2)}px) scale(${tile.s.toFixed(4)})`;
    tile.e.style.zIndex = hover === tile.k ? "2" : "1";
    const face = tile.e.querySelector(".face");
    const pu = clamp((t - tile.popAt) / T.picPop, 0, 1);
    face.style.opacity = t >= tile.popAt ? "1" : "0";
    face.style.setProperty("--p", (0.85 + 0.15 * outCubic(pu)).toFixed(4));
    const lock = tile.e.querySelector(".lock");
    if (lock) lock.style.opacity = face.style.opacity;
  }

  // toast
  if (S.toast) {
    const ta = t - S.toast.at;
    toastE.style.opacity = (ta < 0 ? 0 : ta < 0.12 ? ta / 0.12 : ta < T.toastHold ? 1 : Math.max(0, 1 - (ta - T.toastHold) / 0.3)).toFixed(3);
  } else toastE.style.opacity = "0";

  // plan-video helpers
  cursor.style.display = c.shown && S.demo !== null ? "block" : "none";
  const press = t - c.downAt >= 0 && t - c.downAt < 0.2 ? 0.85 + 0.15 * (t - c.downAt) / 0.2 : 1;
  cursor.style.transform = `translate(${(c.x - 6).toFixed(1)}px, ${(c.y - 4).toFixed(1)}px) scale(${press.toFixed(3)})`;
  if (S.key) {
    const ka = t - S.key.at;
    keyE.innerHTML = `<b>${S.key.key}</b>${S.key.label}`;
    keyE.style.opacity = (ka < 0 ? 0 : ka < 0.1 ? ka / 0.1 : ka < 1.2 ? 1 : Math.max(0, 1 - (ka - 1.2) / 0.3)).toFixed(3);
  } else keyE.style.opacity = "0";
  const capOn = S.captions && S.cap && t < S.cap.until;
  captionE.classList.toggle("on", !!capOn);
  if (capOn && captionE.textContent !== S.cap.text) captionE.textContent = S.cap.text;
  if (S.endAt !== null && t >= S.endAt) {
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = S.endText[0];
    endCard.querySelector(".ec-sub").textContent = S.endText[1];
  }
}

// capture hook: the scene clock is stepped by hand (deterministic stills and video frames)
window.__ls = {
  S, tick,
  demo(name, captions = false) { reset(DEMO_SCENE[name], name); S.captions = captions; return DEMO_SCENE[name]; },
  run(to, step = 1 / 60) { while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  still(scene, t) { reset(scene, null); return this.run(t); },
  durations: { join: 10.6, respawn: 10.4, motion: 10.6, compare: 6.47 },
};

function fit() {
  const wrap = document.getElementById("stageWrap");
  const k = wrap.clientWidth / W;
  stage.style.transform = `scale(${k})`;
  wrap.style.height = H * k + "px";
}
async function boot() {
  const pics = [...new Set(Object.values(ITEMS).map((i) => i.pic)), ...Object.values(ITEMS).flatMap((i) => [`cards/${i.card}.png`, `cards/${i.card}_sel.png`]), "world_baseplate.png", "death_overlay.png", "coin.webp"];
  await Promise.all(pics.map((p) => new Promise((r) => { const im = new Image(); im.onload = im.onerror = r; im.src = asset(p); })));
  try { await document.fonts.load('800 32px "BuilderSansLocal"'); await document.fonts.load('700 25px "BuilderSansLocal"'); } catch (_) { /* fallback face */ }
  fit();
  window.addEventListener("resize", fit);
  reset("join", null);
  window.__ls.run(1.0);
  window.isReady = true;
}
boot();
