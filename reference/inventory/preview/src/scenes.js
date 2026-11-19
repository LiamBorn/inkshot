/* InkShot Inventory preview — state + scenes.
   A scene is a list of timed events. The state at time T is rebuilt by applying every event up to T, so any frame can be
   drawn on its own (recording, scrubbing, stills) — and the live prototype just appends events as you click. */
"use strict";

const WIPE = { cover: 1.2, hold: 0.35, reveal: 1.6 }; // SplatWipe: covered at ~1.2 s, 0.35 s beat, splat-hole reveal

function invBase() {
  return {
    shown: false, enterAt: null, exitAt: null, tab: "All", grids: [{ tab: "All", at: null, goneAt: null }],
    items: makeItems(), counts: {}, seen: {}, boosts: {}, coins: 48250,
    hovers: [], selects: [], presses: [], nopes: [], bursts: [], sprays: [],
    modal: null, wipes: [], show: null, lobbyHidden: null, lobbyBack: null,
  };
}
function tileCentre(inv, id) {
  const L = layout(inv.items, inv.tab);
  const t = L.tiles.find((x) => x.item.id === id);
  return t ? { x: t.x + t.w / 2, y: t.y + t.h / 2, w: t.w, h: t.h } : { x: 960, y: 540, w: 200, h: 200 };
}
function invSpray(inv, t, cx, cy, color, count, radius, kit = {}) {
  inv.sprays.push({ t0: t, cx, cy, color, count, radius, seed: Math.round(t * 1000) + count, o: kit });
}
const CARD_KEYS = { open1: 1, open5: 5, open10: 10 };
const IEV = {
  // the lobby's own events (hover / press on the hotbar) go to the lobby reducer
  L(st, e) { EV[e.e.ev](st.lobby, Object.assign({ t: e.t }, e.e)); },
  Lunhover(st, e) { for (const h of st.lobby.hovers) if (h.path === e.path && h.to > e.t) h.to = e.t; },
  openInv(st, e) {
    // Inventory on the hotbar: press + burst (lobby), then UiScreens.OpenWipe (the SPAWN splat wipe)
    EV.press(st.lobby, { t: e.t, path: BTN("InventoryBtn") });
    const inv = st.inv, w = { at: e.t + 0.12 };
    inv.wipes.push(w);
    const cover = w.at + WIPE.cover;
    inv.lobbyHidden = cover; inv.lobbyBack = null; inv.shown = st.T >= cover; inv.enterAt = cover + WIPE.hold; inv.exitAt = null; inv.modal = null;
    inv.grids = [{ tab: inv.tab, at: null, goneAt: null }];
  },
  hover(st, e) { st.inv.hovers.push({ path: e.key, from: e.t, to: e.to === undefined ? 1e9 : e.to }); },
  unhover(st, e) { for (const h of st.inv.hovers) if (h.path === e.key && h.to > e.t) h.to = e.t; },
  select(st, e) { st.inv.selects.push({ path: e.key, from: e.t, to: e.to === undefined ? 1e9 : e.to }); },
  tab(st, e) {
    const inv = st.inv;
    inv.presses.push({ path: "tab:" + e.tab, t: e.t });
    if (inv.tab === e.tab) return;
    for (const g of inv.grids) if (g.goneAt === null) g.goneAt = e.t;
    inv.grids.push({ tab: e.tab, at: e.t + 0.12, goneAt: null });
    inv.tab = e.tab;
    const b = tabBox(TABS.findIndex((x) => x.id === e.tab));
    invSpray(inv, e.t + 0.05, b.x + b.w / 2, b.y + b.h / 2, LIME, 4, 40, { Size: [7, 13] });
  },
  pick(st, e) {
    // a tile: press + ink burst in its colour, then the pop-up grows out of it
    const inv = st.inv, it = inv.items.find((x) => x.id === e.id), L = lookOf(it), c = tileCentre(inv, e.id);
    inv.presses.push({ path: "tile:" + e.id, t: e.t });
    inv.bursts.push({ at: "tile:" + e.id, t0: e.t, cx: c.x, cy: c.y, size: 330, color: L.top, art: "splat2" });
    invSpray(inv, e.t + 0.06, c.x, c.y, L.top, 6, 110, { Size: [10, 20] });
    if (it.isNew) inv.seen[e.id] = e.t + 0.1;
    for (const h of inv.hovers) if (h.to > e.t + 0.1) h.to = e.t + 0.1;
    inv.modal = { id: e.id, at: e.t + 0.08, from: c, view: it.kind === "Crate" ? "card" : "consumable", viewAt: e.t + 0.08, prevView: null, closeAt: null, throwAt: null, scroll: null, usedAt: null };
  },
  contents(st, e) {
    const m = st.inv.modal; st.inv.presses.push({ path: "btn:contents", t: e.t });
    m.prevView = m.view; m.view = "contents"; m.viewAt = e.t + 0.08; m.scroll = null;
  },
  back(st, e) {
    const m = st.inv.modal; st.inv.presses.push({ path: "btn:back", t: e.t });
    m.prevView = m.view; m.view = "card"; m.viewAt = e.t + 0.08;
  },
  scroll(st, e) {
    const m = st.inv.modal; let cur = 0;
    if (m.scroll) { const u = clamp((e.t - m.scroll.at) / m.scroll.dur, 0, 1); cur = lerp(m.scroll.from, m.scroll.to, inOutSine(u)); }
    m.scroll = { at: e.t, from: cur, to: e.to, dur: e.dur || 0.9 };
  },
  closeModal(st, e) {
    const inv = st.inv; inv.presses.push({ path: "close", t: e.t });
    if (inv.modal && inv.modal.closeAt === null) inv.modal.closeAt = e.t + 0.06;
  },
  nope(st, e) { st.inv.nopes.push({ path: e.key, t: e.t }); },
  open(st, e) {
    // OPEN ×N: press + burst, the crate leaps out of the card, the card dries, the splat wipe covers the screen,
    // and under the cover the inventory gives way to the crate show on the lobby plate (CrateShow, already live)
    const inv = st.inv, m = inv.modal, key = "btn:open" + e.n, B = CARD_BTNS["open" + e.n];
    inv.presses.push({ path: key, t: e.t });
    inv.bursts.push({ at: key, t0: e.t, cx: B.x + B.w / 2, cy: B.y + B.h / 2, size: 260, color: LIME, art: "splat1" });
    invSpray(inv, e.t + 0.05, B.x + B.w / 2, B.y + B.h / 2, LIME, 7, 90, { Size: [9, 18] });
    m.throwAt = e.t + 0.1;
    m.closeAt = e.t + 0.42;
    const w = { at: e.t + 0.3 };
    inv.wipes.push(w);
    const cover = w.at + WIPE.cover;
    inv.show = { from: cover, to: 1e9, id: m.id, n: e.n, clip: e.clip };
    const have = ownedNow(st, m.id);
    inv.pending = { id: m.id, from: have, to: have - e.n };
  },
  showEnd(st, e) {
    // the results strip has had its moment: the wipe covers the plate and the inventory comes back (Reveal)
    const inv = st.inv;
    const w = { at: e.t };
    inv.wipes.push(w);
    const cover = w.at + WIPE.cover;
    if (inv.show) inv.show.to = cover;
    inv.modal = null;
    inv.enterAt = cover + WIPE.hold;
    inv.grids = [{ tab: inv.tab, at: null, goneAt: null }];
    if (inv.pending) { inv.counts[inv.pending.id] = { from: inv.pending.from, to: inv.pending.to, t: cover + WIPE.hold + 0.75 }; inv.pending = null; }
    if (e.coins) inv.coinsLater = { add: e.coins, t: cover + WIPE.hold + 0.9 };
  },
  use(st, e) {
    const inv = st.inv, m = inv.modal, it = inv.items.find((x) => x.id === m.id), B = CARD_BTNS.use;
    inv.presses.push({ path: "btn:use", t: e.t });
    inv.bursts.push({ at: "btn:use", t0: e.t, cx: B.x + B.w / 2, cy: B.y + B.h / 2, size: 300, color: LIME, art: "splat1" });
    invSpray(inv, e.t + 0.05, B.x + B.w / 2, B.y + B.h / 2, LIME, 7, 100, { Size: [9, 18] });
    m.usedAt = e.t + 0.06;
    const have = ownedNow(st, it.id);
    inv.counts[it.id] = { from: have, to: have - 1, t: e.t + 0.06 };
    if (it.mins) {
      const prev = inv.boosts[it.id], left = prev ? Math.max(0, prev.secs - (e.t - prev.at)) : 0;
      inv.boosts[it.id] = { at: e.t + 0.15, secs: left + it.mins * 60 };
    }
    m.closeAt = e.t + 1.6;
  },
  closeInv(st, e) {
    // BACK: no wipe (UiScreens: Back never wipes) — the menu dries, the lobby HUD pops straight back
    const inv = st.inv; inv.presses.push({ path: "back", t: e.t });
    inv.exitAt = e.t + 0.06;
    EV.quick(st.lobby, { t: e.t + 0.18 });
    inv.lobbyBack = e.t + 0.18;
  },
};

function stateAt(scene, T) {
  const st = { T, lobby: baseState(REDESIGN, T), inv: invBase() };
  st.lobby.T = T;
  if (scene.start === "inventory") { st.inv.shown = true; st.inv.lobbyHidden = -1e9; }
  for (const e of scene.events) if (e.t <= T) IEV[e.ev](st, e);
  const inv = st.inv;
  // derived visibility
  if (inv.lobbyHidden !== null && T >= inv.lobbyHidden) inv.shown = true;
  if (inv.show && T >= inv.show.from && T < inv.show.to) inv.shown = false;
  if (inv.exitAt !== null && T > inv.exitAt + 0.3) inv.shown = false;
  if (inv.modal && inv.modal.closeAt !== null && T > inv.modal.closeAt + 0.4) inv.modal = null;
  if (inv.coinsLater && T >= inv.coinsLater.t) inv.coins += inv.coinsLater.add;
  if (scene.start === "inventory" && inv.enterAt === null && scene.enter !== undefined) inv.enterAt = scene.enter;
  return st;
}
const lobbyVisible = (st) => {
  const inv = st.inv;
  if (inv.lobbyHidden === null) return true;
  if (inv.lobbyBack !== null && st.T >= inv.lobbyBack) return true;
  return st.T < inv.lobbyHidden;
};

// ---------------------------------------------------------------------------------------------- scenes
// cursor keyframes [t, x, y]; clicks = times
const tc = (id) => { const L = layout(makeItems(), "All"); const t = L.tiles.find((x) => x.item.id === id); return [t.x + t.w / 2 + 20, t.y + t.h / 2 + 30]; };
const bc = (k) => { const B = CARD_BTNS[k]; return [B.x + B.w / 2 + 14, B.y + B.h / 2 + 18]; };
const tabc = (i) => { const b = tabBox(i); return [b.x + b.w / 2 + 10, b.y + b.h / 2 + 16]; };
const INV_BTN = [782 + 10, 1000];

const SCENES = {
  open: {
    title: "Opening the Inventory", dur: 11.5, start: "lobby",
    events: [
      { t: 0.5, ev: "L", e: { ev: "hover", path: BTN("InventoryBtn"), to: 1.3 } },
      { t: 1.3, ev: "openInv" },
      { t: 5.0, ev: "hover", key: "tile:KoiCrate", to: 6.3 },
      { t: 6.3, ev: "hover", key: "tile:NeonArcade", to: 7.2 },
      { t: 7.6, ev: "hover", key: "tab:Consumable", to: 8.1 },
      { t: 8.1, ev: "tab", tab: "Consumable" },
      { t: 9.4, ev: "hover", key: "tile:XpBoost", to: 11.5 },
    ],
    cursor: [[0, 1300, 1060], [0.5, ...INV_BTN], [1.4, ...INV_BTN], [4.7, 1100, 700], [5.0, ...tc("KoiCrate")], [6.1, ...tc("KoiCrate")], [6.4, ...tc("NeonArcade")], [7.2, ...tc("NeonArcade")], [7.6, ...tabc(2)], [8.6, ...tabc(2)], [9.4, 520, 560], [11.5, 520, 560]],
    clicks: [1.3, 8.1],
    captions: [
      { at: 0.1, until: 1.25, text: "Inventory on the hotbar (it says 'coming soon' today)" },
      { at: 2.0, until: 2.9, text: "Opens with the SPAWN splat wipe, like every menu" },
      { at: 3.0, until: 4.6, text: "Title splats in, tabs pop, tiles land in a wave, counts stamp" },
      { at: 5.0, until: 7.3, text: "Hover: the tile lifts, glows yellow, shines once, and drips" },
      { at: 8.15, until: 9.3, text: "Tabs: the old grid dries, the new one lands" },
    ],
  },
  crate: {
    title: "A crate: odds, contents, OPEN ×5", dur: 31.5, start: "inventory", enter: -10,
    events: [
      { t: 0.4, ev: "hover", key: "tile:KoiCrate", to: 1.1 },
      { t: 1.1, ev: "pick", id: "KoiCrate" },
      { t: 2.6, ev: "hover", key: "btn:open10", to: 3.2 },
      { t: 3.2, ev: "nope", key: "btn:open10" },
      { t: 4.0, ev: "hover", key: "btn:contents", to: 4.6 },
      { t: 4.6, ev: "contents" },
      { t: 6.0, ev: "scroll", to: 380, dur: 1.4 },
      { t: 7.6, ev: "scroll", to: 760, dur: 1.2 },
      { t: 8.6, ev: "hover", key: "row:Rice Paper", to: 9.4 },
      { t: 9.6, ev: "hover", key: "btn:back", to: 10.1 },
      { t: 10.1, ev: "back" },
      { t: 11.0, ev: "hover", key: "btn:open5", to: 11.7 },
      { t: 11.7, ev: "open", n: 5, clip: "koi5" },
      // the crate show runs (Koi ×5, ~10.4 s with a Legendary); the results strip; then back
      { t: 24.9, ev: "showEnd" },
      { t: 29.4, ev: "hover", key: "tile:KoiCrate", to: 31.5 },
    ],
    splice: { clip: "koi5", clipFrom: 0.0 },
    cursor: [[0, 900, 900], [0.4, ...tc("KoiCrate")], [1.2, ...tc("KoiCrate")], [2.6, ...bc("open10")], [3.6, ...bc("open10")], [4.0, ...bc("contents")], [4.8, ...bc("contents")], [5.8, 1250, 600], [8.6, 900, 520], [9.6, 580, 260], [10.3, 580, 260], [11.0, ...bc("open5")], [11.9, ...bc("open5")], [12.4, 1500, 980], [28.6, 1500, 980], [29.4, ...tc("KoiCrate")], [31.5, ...tc("KoiCrate")]],
    clicks: [1.1, 3.2, 4.6, 10.1, 11.7],
    cursorHide: [[13.2, 26.6]],
    captions: [
      { at: 1.3, until: 2.5, text: "The pop-up grows out of the tile" },
      { at: 2.6, until: 3.9, text: "Only 7 Koi Crates: OPEN ×10 is locked and shakes" },
      { at: 4.7, until: 5.9, text: "CONTENTS: every skin with its own chance, best first" },
      { at: 8.6, until: 9.5, text: "Skins you own show OWNED and what a duplicate pays" },
      { at: 11.75, until: 12.9, text: "OPEN ×5: the crate leaps out, the wipe covers..." },
      { at: 13.4, until: 15.0, text: "...and the live crate show plays on the lobby plate" },
      { at: 26.9, until: 28.7, text: "Back to the Inventory: Koi Crate ×7 → ×2" },
    ],
  },
  ten: {
    title: "OPEN ×10", dur: 26.5, start: "inventory", enter: -10,
    events: [
      { t: 0.3, ev: "hover", key: "tile:StreetPaint", to: 0.9 },
      { t: 0.9, ev: "pick", id: "StreetPaint" },
      { t: 2.4, ev: "hover", key: "btn:open10", to: 3.0 },
      { t: 3.0, ev: "open", n: 10, clip: "sp10" },
      { t: 15.9, ev: "showEnd", coins: 750 },
      { t: 20.4, ev: "hover", key: "tile:StreetPaint", to: 26.5 },
    ],
    splice: { clip: "sp10", clipFrom: 0.0 },
    cursor: [[0, 900, 900], [0.3, ...tc("StreetPaint")], [1.0, ...tc("StreetPaint")], [2.4, ...bc("open10")], [3.2, ...bc("open10")], [3.8, 1500, 980], [19.6, 1500, 980], [20.4, ...tc("StreetPaint")], [26.5, ...tc("StreetPaint")]],
    clicks: [0.9, 3.0],
    cursorHide: [[4.4, 18.0]],
    captions: [
      { at: 1.1, until: 2.3, text: "Street Paint ×12: every OPEN button is live" },
      { at: 3.1, until: 4.3, text: "OPEN ×10 — all ten drop together" },
      { at: 18.0, until: 20.2, text: "×12 → ×2, and the duplicate's 750 coins land" },
    ],
  },
  consumable: {
    title: "A consumable: 2× XP Boost", dur: 9.5, start: "inventory", enter: -10,
    events: [
      { t: 0.3, ev: "hover", key: "tile:XpBoost", to: 1.0 },
      { t: 1.0, ev: "pick", id: "XpBoost" },
      { t: 2.6, ev: "hover", key: "btn:use", to: 3.3 },
      { t: 3.3, ev: "use" },
      { t: 6.0, ev: "hover", key: "tile:XpBoost", to: 9.5 },
    ],
    cursor: [[0, 900, 380], [0.3, ...tc("XpBoost")], [1.1, ...tc("XpBoost")], [2.6, ...bc("use")], [3.5, ...bc("use")], [5.4, 900, 900], [6.0, ...tc("XpBoost")], [9.5, ...tc("XpBoost")]],
    clicks: [1.0, 3.3],
    captions: [
      { at: 1.2, until: 2.5, text: "Consumables get the same card, with USE" },
      { at: 3.4, until: 4.9, text: "USE: ACTIVE! stamps, the timer starts, ×3 → ×2" },
      { at: 5.4, until: 7.4, text: "The tile keeps a live timer while the boost runs" },
    ],
  },
  back: {
    title: "Back to the lobby", dur: 4.5, start: "inventory", enter: -10,
    events: [
      { t: 0.5, ev: "hover", key: "back", to: 1.2 },
      { t: 1.2, ev: "closeInv" },
    ],
    cursor: [[0, 700, 700], [0.5, BACK.x + 160, BACK.y + 60], [4.5, BACK.x + 160, BACK.y + 60]],
    clicks: [1.2],
    captions: [{ at: 1.4, until: 3.6, text: "BACK: no wipe — the menu dries and the lobby HUD pops back" }],
  },
};
