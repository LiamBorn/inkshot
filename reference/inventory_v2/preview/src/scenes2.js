/* InkShot Inventory v2 preview — state + scenes (same model as v1: a scene is a list of timed events; the state at T is
   rebuilt from every event up to T, so any frame can be drawn on its own). */
"use strict";

const WIPE = { cover: 1.2, hold: 0.35, reveal: 1.6 }; // SplatWipe: covered at ~1.2 s, 0.35 s beat, splat-hole reveal

function invBase() {
  return {
    shown: false, enterAt: null, exitAt: null,
    items: makeItems(), counts: {}, seen: {}, boosts: {},
    hovers: [], selects: [], presses: [], bursts: [], sprays: [],
    modal: null, wipes: [], show: null, lobbyHidden: null, lobbyBack: null, pending: null,
  };
}
// where an item's slot is at time T (crates opened down to 0 leave, later slots slide left to close the gap)
function slotPos(st, id) {
  const inv = st.inv, T = st.T;
  const at = (t) => inv.items.filter((it) => { const ch = inv.counts[it.id]; return !(ch && ch.to <= 0 && t >= ch.t + 0.7); }).findIndex((x) => x.id === id);
  let idx = at(T);
  let from = idx, k = 1;
  for (const it of inv.items) {
    const ch = inv.counts[it.id];
    if (ch && ch.to <= 0) {
      const tr = ch.t + 0.7;
      if (T >= tr && T < tr + 0.35) { from = at(tr - 1e-4); k = outCubic((T - tr) / 0.35); }
    }
  }
  if (idx < 0) idx = at(Math.min(T, ...Object.values(inv.counts).map((c) => c.t + 0.69)));
  const a = slotBox(from < 0 ? idx : from), b = slotBox(idx);
  return { x: lerp(a.x, b.x, k), y: lerp(a.y, b.y, k), w: GRID.w, h: GRID.h, col: b.col, row: b.row };
}
function slotCentre(st, id) { const p = slotPos(st, id); return { x: p.x + 50, y: p.y + 62 }; }
function invSpray(inv, t, cx, cy, color, count, radius, kit = {}) {
  inv.sprays.push({ t0: t, cx, cy, color, count, radius, seed: Math.round(t * 1000) + count, o: kit });
}
function buttonOf(st, key) {
  const m = st.inv.modal, it = st.inv.items.find((x) => x.id === m.id);
  return cardButtons(it, m.btnHave !== undefined ? m.btnHave : ownedNow(st, it.id)).find((b) => b.key === key);
}
const IEV = {
  L(st, e) { EV[e.e.ev](st.lobby, Object.assign({ t: e.t }, e.e)); },
  openInv(st, e) {
    // Inventory on the hotbar: press + burst (lobby), then UiScreens.OpenWipe (the SPAWN splat wipe) — live today
    EV.press(st.lobby, { t: e.t, path: BTN("InventoryBtn") });
    const inv = st.inv, w = { at: e.t + 0.12 };
    inv.wipes.push(w);
    const cover = w.at + WIPE.cover;
    inv.lobbyHidden = cover; inv.lobbyBack = null; inv.enterAt = cover + WIPE.hold; inv.exitAt = null; inv.modal = null;
  },
  hover(st, e) { st.inv.hovers.push({ path: e.key, from: e.t, to: e.to === undefined ? 1e9 : e.to }); },
  pick(st, e) {
    // a slot: press + an ink burst in the item's colour, then its card grows out of it to the middle of the screen
    const inv = st.inv, it = inv.items.find((x) => x.id === e.id), L = lookOf(it), c = slotCentre(st, e.id);
    inv.presses.push({ path: "slot:" + e.id, t: e.t });
    inv.bursts.push({ at: "slot:" + e.id, t0: e.t, cx: c.x, cy: c.y, size: 230, color: L.top, art: "splat2" });
    invSpray(inv, e.t + 0.06, c.x, c.y, L.top, 6, 80, { Size: [8, 16] });
    if (it.isNew) inv.seen[e.id] = e.t + 0.1;
    for (const h of inv.hovers) if (h.to > e.t + 0.1) h.to = e.t + 0.1;
    inv.modal = { id: e.id, at: e.t + 0.08, from: c, view: "card", viewAt: e.t + 0.08, prevView: null, prevAt: null, back: false,
      closeAt: null, throwAt: null, scroll: null, usedAt: null };
  },
  view(st, e) {
    // Contents / VIEW (crates: Your Odds) or Details / VIEW (consumables: What it does)
    const inv = st.inv, m = inv.modal, it = inv.items.find((x) => x.id === m.id);
    inv.presses.push({ path: "btn:contents", t: e.t });
    m.prevView = m.view; m.prevAt = m.viewAt; m.view = it.kind === "Crate" ? "odds" : "details"; m.viewAt = e.t + 0.08; m.back = false; m.scroll = null;
  },
  scroll(st, e) {
    const m = st.inv.modal; let cur = 0;
    if (m.scroll) { const u = clamp((e.t - m.scroll.at) / m.scroll.dur, 0, 1); cur = lerp(m.scroll.from, m.scroll.to, inOutSine(u)); }
    m.scroll = { at: e.t, from: cur, to: e.to, dur: e.dur || 0.9 };
  },
  close(st, e) {
    // the card's ✖: on Your Odds / Details it goes back to the item card (RIVALS); on the card it closes the pop-up
    const inv = st.inv, m = inv.modal; inv.presses.push({ path: "close", t: e.t });
    if (!m) return;
    if (m.view !== "card") { m.prevView = m.view; m.prevAt = m.viewAt; m.view = "card"; m.viewAt = e.t + 0.08; m.back = true; return; }
    if (m.closeAt === null) m.closeAt = e.t + 0.06;
  },
  use(st, e) {
    const inv = st.inv, m = inv.modal, it = inv.items.find((x) => x.id === m.id);
    const key = "use" + e.n, B = buttonOf(st, key);
    inv.presses.push({ path: "btn:" + key, t: e.t });
    inv.bursts.push({ at: "btn:" + key, t0: e.t, cx: B.x + B.w / 2, cy: B.y + B.h / 2, size: 240, color: LIME, art: "splat1" });
    invSpray(inv, e.t + 0.05, B.x + B.w / 2, B.y + B.h / 2, LIME, 7, 80, { Size: [8, 16] });
    const have = ownedNow(st, it.id);
    m.btnHave = have;
    if (it.kind === "Crate") {
      // the crate leaps out, the card dries, the splat wipe covers, and the live crate show plays on the lobby plate
      m.throwAt = e.t + 0.1;
      m.closeAt = e.t + 0.42;
      const w = { at: e.t + 0.3 };
      inv.wipes.push(w);
      inv.show = { from: w.at + WIPE.cover, to: 1e9, id: m.id, n: e.n, clip: e.clip };
      inv.pending = { id: m.id, from: have, to: have - e.n };
    } else {
      m.usedAt = e.t + 0.06;
      inv.counts[it.id] = { from: have, to: have - 1, t: e.t + 0.06 };
      if (it.mins) {
        const prev = inv.boosts[it.id], left = prev ? Math.max(0, prev.secs - (e.t - prev.at)) : 0;
        inv.boosts[it.id] = { at: e.t + 0.15, secs: left + it.mins * 60 };
      }
      m.closeAt = e.t + 1.6;
    }
  },
  showEnd(st, e) {
    // the results strip has had its moment: the wipe covers the plate and the Inventory comes back by itself (live)
    const inv = st.inv, w = { at: e.t };
    inv.wipes.push(w);
    const cover = w.at + WIPE.cover;
    if (inv.show) inv.show.to = cover;
    inv.modal = null;
    inv.enterAt = cover + WIPE.hold;
    if (inv.pending) { inv.counts[inv.pending.id] = { from: inv.pending.from, to: inv.pending.to, t: cover + WIPE.hold + 0.75 }; inv.pending = null; }
  },
  closeInv(st, e) {
    // the big ✖: no wipe (UiScreens: Back never wipes) — the menu dries, the lobby HUD pops straight back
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
  if (scene.items) scene.items(st.inv.items);
  for (const e of scene.events) if (e.t <= T) IEV[e.ev](st, e);
  const inv = st.inv;
  if (inv.lobbyHidden !== null && T >= inv.lobbyHidden) inv.shown = true;
  if (inv.show && T >= inv.show.from && T < inv.show.to) inv.shown = false;
  if (inv.exitAt !== null && T > inv.exitAt + 0.3) inv.shown = false;
  if (inv.modal && inv.modal.closeAt !== null && T > inv.modal.closeAt + 0.4) inv.modal = null;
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
// cursor keyframes [t, x, y]; clicks = times. Positions use the rest layout (all 7 items).
const sc = (id) => { const i = makeItems().findIndex((x) => x.id === id); const b = slotBox(i); return [b.x + 62, b.y + 70]; };
function btnAt(id, have, key) {
  const it = makeItems().find((x) => x.id === id);
  const B = cardButtons(it, have).find((b) => b.key === key);
  return [B.x + B.w / 2 + 12, B.y + B.h / 2 + 14];
}
const CLOSE_AT = [CARD_CLOSE.x + 70, CARD_CLOSE.y + 40];
const BIG_CLOSE = [CLOSE_MAIN.x + 70, CLOSE_MAIN.y + 40];
const INV_BTN = [782 + 10, 1000];

// phone mode: grid parts are scaled ×1.3 about (958, 322), the card ×1.8 about its centre
const pg = ([x, y]) => [PHONE_GRID.cx + (x - PHONE_GRID.cx) * PHONE_GRID.s, PHONE_GRID.cy + (y - PHONE_GRID.cy) * PHONE_GRID.s];
const pcd = ([x, y]) => [CARD_C.x + (x - CARD_C.x) * PHONE_CARD.s, CARD_C.y + (y - CARD_C.y) * PHONE_CARD.s];
const SCENES = {
  open: {
    title: "Opening the Inventory", dur: 11.0, start: "lobby",
    events: [
      { t: 0.5, ev: "L", e: { ev: "hover", path: BTN("InventoryBtn"), to: 1.3 } },
      { t: 1.3, ev: "openInv" },
      { t: 5.3, ev: "hover", key: "slot:KoiCrate", to: 6.3 },
      { t: 6.4, ev: "hover", key: "slot:StreetPaint", to: 7.3 },
      { t: 7.5, ev: "hover", key: "slot:XpBoost", to: 8.3 },
      { t: 8.7, ev: "hover", key: "back", to: 9.4 },
      { t: 9.4, ev: "closeInv" },
    ],
    cursor: [[0, 1300, 1060], [0.5, ...INV_BTN], [1.4, ...INV_BTN], [4.9, 1000, 620], [5.3, ...sc("KoiCrate")], [6.2, ...sc("KoiCrate")], [6.4, ...sc("StreetPaint")], [7.3, ...sc("StreetPaint")], [7.5, ...sc("XpBoost")], [8.3, ...sc("XpBoost")], [8.7, ...BIG_CLOSE], [11.0, ...BIG_CLOSE]],
    clicks: [1.3, 9.4],
    captions: [
      { at: 0.1, until: 1.25, text: "Inventory on the hotbar" },
      { at: 1.5, until: 2.9, text: "Opens with the SPAWN splat wipe (as today)" },
      { at: 3.0, until: 5.1, text: "Your Figma design: heading, then the 6 × 2 slots land in a wave" },
      { at: 5.3, until: 8.4, text: "Hover: the slot lifts, gets the yellow ring, the item bobs" },
      { at: 9.5, until: 10.9, text: "The big ✖ goes back to the lobby — no wipe" },
    ],
  },
  card: {
    title: "A crate: card, Your Odds, back", dur: 14.5, start: "inventory", enter: -10,
    events: [
      { t: 0.4, ev: "hover", key: "slot:KoiCrate", to: 1.0 },
      { t: 1.0, ev: "pick", id: "KoiCrate" },
      { t: 3.0, ev: "hover", key: "btn:contents", to: 3.6 },
      { t: 3.6, ev: "view" },
      { t: 5.6, ev: "scroll", to: 300, dur: 1.2 },
      { t: 7.3, ev: "scroll", to: 501, dur: 1.0 },
      { t: 8.5, ev: "hover", key: "row:Lotus", to: 9.2 },
      { t: 9.9, ev: "hover", key: "close", to: 10.5 },
      { t: 10.5, ev: "close" },
      { t: 12.4, ev: "hover", key: "close", to: 13.0 },
      { t: 13.0, ev: "close" },
    ],
    cursor: [[0, 900, 900], [0.4, ...sc("KoiCrate")], [1.1, ...sc("KoiCrate")], [3.0, ...btnAt("KoiCrate", 7, "contents")], [3.8, ...btnAt("KoiCrate", 7, "contents")], [5.4, 1000, 600], [8.5, 1060, 640], [9.9, ...CLOSE_AT], [10.6, ...CLOSE_AT], [12.4, ...CLOSE_AT], [14.5, ...CLOSE_AT]],
    clicks: [1.0, 3.6, 10.5, 13.0],
    captions: [
      { at: 1.2, until: 2.9, text: "Click a slot: its card pops in the middle (RIVALS flow), the Inventory dims" },
      { at: 3.7, until: 5.5, text: "Contents / VIEW: Your Odds — every skin and its own chance, best first" },
      { at: 5.6, until: 8.4, text: "The list scrolls; the white pill is the scrollbar. Fine print at the end" },
      { at: 8.5, until: 9.8, text: "Skins you already own say OWNED" },
      { at: 10.6, until: 12.3, text: "✖ on Your Odds goes back to the card" },
      { at: 13.1, until: 14.4, text: "✖ on the card closes it" },
    ],
  },
  max: {
    title: "Use ×1 / ×5 / ×10 — or your max", dur: 16.5, start: "inventory", enter: -10,
    events: [
      { t: 0.4, ev: "hover", key: "slot:StreetPaint", to: 0.9 },
      { t: 0.9, ev: "pick", id: "StreetPaint" },
      { t: 2.6, ev: "hover", key: "btn:use10", to: 3.4 },
      { t: 3.6, ev: "close" },
      { t: 4.4, ev: "hover", key: "slot:KoiCrate", to: 4.9 },
      { t: 4.9, ev: "pick", id: "KoiCrate" },
      { t: 6.6, ev: "hover", key: "btn:use7", to: 7.4 },
      { t: 7.6, ev: "close" },
      { t: 8.4, ev: "hover", key: "slot:NeonArcade", to: 8.9 },
      { t: 8.9, ev: "pick", id: "NeonArcade" },
      { t: 10.6, ev: "hover", key: "btn:use3", to: 11.4 },
      { t: 11.6, ev: "close" },
      { t: 12.4, ev: "hover", key: "slot:CosmicVault", to: 12.9 },
      { t: 12.9, ev: "pick", id: "CosmicVault" },
      { t: 14.6, ev: "hover", key: "btn:use1", to: 15.4 },
      { t: 15.6, ev: "close" },
    ],
    cursor: [[0, 900, 900], [0.4, ...sc("StreetPaint")], [1.0, ...sc("StreetPaint")], [2.6, ...btnAt("StreetPaint", 12, "use10")], [3.3, ...btnAt("StreetPaint", 12, "use10")], [3.55, ...CLOSE_AT], [3.8, ...CLOSE_AT],
      [4.4, ...sc("KoiCrate")], [5.0, ...sc("KoiCrate")], [6.6, ...btnAt("KoiCrate", 7, "use7")], [7.3, ...btnAt("KoiCrate", 7, "use7")], [7.55, ...CLOSE_AT], [7.8, ...CLOSE_AT],
      [8.4, ...sc("NeonArcade")], [9.0, ...sc("NeonArcade")], [10.6, ...btnAt("NeonArcade", 3, "use3")], [11.3, ...btnAt("NeonArcade", 3, "use3")], [11.55, ...CLOSE_AT], [11.8, ...CLOSE_AT],
      [12.4, ...sc("CosmicVault")], [13.0, ...sc("CosmicVault")], [14.6, ...btnAt("CosmicVault", 1, "use1")], [15.3, ...btnAt("CosmicVault", 1, "use1")], [15.55, ...CLOSE_AT], [16.5, ...CLOSE_AT]],
    clicks: [0.9, 3.6, 4.9, 7.6, 8.9, 11.6, 12.9, 15.6],
    captions: [
      { at: 1.1, until: 3.5, text: "Street Paint ×12: Use ×1 · ×5 · ×10" },
      { at: 5.1, until: 7.5, text: "Koi Crate ×7: the ×10 becomes ×7 — your max" },
      { at: 9.1, until: 11.5, text: "Neon Arcade ×3: Use ×1 · ×3 (no ×5 — you can't open five)" },
      { at: 13.1, until: 15.5, text: "Cosmic Vault ×1: just Use ×1" },
    ],
  },
  use7: {
    title: "Use ×7: the crate show, then back", dur: 22.0, start: "inventory", enter: -10,
    events: [
      { t: 0.4, ev: "hover", key: "slot:KoiCrate", to: 0.9 },
      { t: 0.9, ev: "pick", id: "KoiCrate" },
      { t: 2.4, ev: "hover", key: "btn:use7", to: 3.0 },
      { t: 3.0, ev: "use", n: 7, clip: "koi7" },
      { t: 16.7, ev: "showEnd" },
    ],
    cursor: [[0, 900, 900], [0.4, ...sc("KoiCrate")], [1.0, ...sc("KoiCrate")], [2.4, ...btnAt("KoiCrate", 7, "use7")], [3.2, ...btnAt("KoiCrate", 7, "use7")], [3.8, 1500, 980], [19.6, 1500, 980], [20.4, ...sc("CosmicVault")], [22.0, ...sc("CosmicVault")]],
    clicks: [0.9, 3.0],
    cursorHide: [[4.4, 19.4]],
    captions: [
      { at: 1.1, until: 2.9, text: "Koi Crate ×7 → Use ×7 (your max)" },
      { at: 3.1, until: 4.3, text: "The crate leaps out, the splat wipe covers..." },
      { at: 4.6, until: 6.6, text: "...and all 7 drop on the lobby plate (the live crate show)" },
      { at: 6.8, until: 8.8, text: "You can walk around while they open (live today)" },
      { at: 13.0, until: 16.6, text: "UNBOXED ×7 — duplicates pay coins" },
      { at: 19.5, until: 21.9, text: "Back to the Inventory: Koi Crate ×7 → 0, its slot dries out and the rest close up" },
    ],
  },
  consumable: {
    title: "A consumable: 2× XP Boost", dur: 12.0, start: "inventory", enter: -10,
    events: [
      { t: 0.4, ev: "hover", key: "slot:XpBoost", to: 0.9 },
      { t: 0.9, ev: "pick", id: "XpBoost" },
      { t: 2.4, ev: "hover", key: "btn:contents", to: 3.0 },
      { t: 3.0, ev: "view" },
      { t: 4.9, ev: "hover", key: "close", to: 5.5 },
      { t: 5.5, ev: "close" },
      { t: 6.6, ev: "hover", key: "btn:use1", to: 7.2 },
      { t: 7.2, ev: "use", n: 1 },
      { t: 9.6, ev: "hover", key: "slot:XpBoost", to: 12.0 },
    ],
    cursor: [[0, 900, 900], [0.4, ...sc("XpBoost")], [1.0, ...sc("XpBoost")], [2.4, ...btnAt("XpBoost", 3, "contents")], [3.2, ...btnAt("XpBoost", 3, "contents")], [4.9, ...CLOSE_AT], [5.6, ...CLOSE_AT], [6.6, ...btnAt("XpBoost", 3, "use1")], [7.4, ...btnAt("XpBoost", 3, "use1")], [9.0, 1000, 650], [9.6, ...sc("XpBoost")], [12.0, ...sc("XpBoost")]],
    clicks: [0.9, 3.0, 5.5, 7.2],
    captions: [
      { at: 1.1, until: 2.9, text: "Consumables use the same card: Details / VIEW + Use ×1" },
      { at: 3.1, until: 4.8, text: "Details: what it does, and how long it lasts" },
      { at: 7.3, until: 9.2, text: "Use: ACTIVE! stamps, ×3 → ×2, the card closes itself" },
      { at: 9.6, until: 11.9, text: "The slot shows the boost's live timer" },
    ],
  },
  phone: {
    title: "On a phone (852×393)", dur: 12.0, start: "inventory", enter: -10, phone: true,
    events: [
      { t: 1.2, ev: "pick", id: "KoiCrate" },
      { t: 3.6, ev: "view" },
      { t: 5.4, ev: "scroll", to: 300, dur: 1.2 },
      { t: 7.4, ev: "close" },
      { t: 9.4, ev: "close" },
    ],
    cursor: [[0, ...pg(sc("KoiCrate"))], [1.3, ...pg(sc("KoiCrate"))], [3.4, ...pcd(btnAt("KoiCrate", 7, "contents"))], [3.7, ...pcd(btnAt("KoiCrate", 7, "contents"))], [5.4, ...pcd([960, 620])], [7.2, ...pcd(CLOSE_AT)], [9.5, ...pcd(CLOSE_AT)], [12, ...pcd(CLOSE_AT)]],
    clicks: [1.2, 3.6, 5.4, 7.4, 9.4],
    captions: [
      { at: 0.1, until: 1.1, text: "Phone: the Board fits the height; slots ×1.3 (52 px taps)" },
      { at: 1.4, until: 3.5, text: "The card opens ×1.8 so its buttons are ~79 × 39 px" },
      { at: 3.7, until: 7.3, text: "Your Odds scrolls with a swipe" },
      { at: 7.5, until: 11.9, text: "✖ back to the card, ✖ again to close" },
    ],
  },
};
