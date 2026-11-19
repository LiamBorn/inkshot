// InkShot Loadout preview: the Figma groups InkShotLoadout (home), InkShotLoadoutSelect and InkShotLoadoutLocked
// rebuilt at 1920x1080, animated and fully clickable. One deterministic clock (fixed dt), so the recordings made by
// tools/record.mjs are exact:  window.__lo.demo(name, captions) then window.__lo.run(t).
// The demo cursor drives the same pointerDown / pointerMove / keyDown calls a person does (PLAN.md §5 = the wiring).
import { RARITY, SLOTS, ROWS, UNITS, BETTER, ITEMS, SKINS, DEFAULT_EQUIP } from "./data.js";

const W = 1920, H = 1080, DT = 1 / 120;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const inCubic = (u) => u * u * u;
const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
const seg = (t, s, d) => clamp((t - s) / d, 0, 1);
const f2 = (x) => (Math.round(x * 100) / 100).toString();
const punch = (age, squash = 0.92, peak = 1.06) => {
  if (age < 0 || age > 0.26) return 1;
  if (age < 0.06) return lerp(1, squash, outCubic(age / 0.06));
  if (age < 0.14) return lerp(squash, peak, outCubic((age - 0.06) / 0.08));
  return lerp(peak, 1, outCubic((age - 0.14) / 0.12));
};
const ASSET = (name) => (window.LO_ASSETS && window.LO_ASSETS[name]) || "art/" + name;
const fmtN = (n) => Math.round(n).toLocaleString("en-US");
const byId = Object.fromEntries(ITEMS.map((i) => [i.id, i]));
const catOf = (slotKey) => (slotKey.startsWith("Ability") ? "Ability" : slotKey);
const kindOf = (item) => item.kind;
const ORDER = ["Primary", "Secondary", "Utility", "Ability"];

// ---------------------------------------------------------------- layout (design px from figma/tree_*.xml)
const L = {
  renderHome: { x: 776, y: 366, w: 368, h: 347 }, renderSelect: { x: 734, y: 327, w: 451, h: 426 },
  rowY: [296.6, 350.4, 404.2, 458.9, 512.6, 566.4],
  abil: [768, 900, 1032], abilY: 756,
  slot: [346, 764, 1182], slotY: 889,
  btnY: 772, btn3: [666, 872, 1078], btn2: [765, 975],
  tile0: 11, pitch: 127, clipX: 427, clipW: 1066,
};
const SLOT_KEYS = ["Primary", "Secondary", "Utility"];
const ABIL_KEYS = ["Ability1", "Ability2", "Ability3"];

// ---------------------------------------------------------------- DOM
const stage = document.getElementById("stage");
const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
const img = (parent, src, cls, style) => { const i = el("img", cls || "", parent); i.alt = ""; i.src = ASSET(src); if (style) Object.assign(i.style, style); return i; };
const box = (parent, cls, x, y, w, h, html) => { const e = el("div", cls, parent, html); Object.assign(e.style, { left: x + "px", top: y + "px" }); if (w) e.style.width = w + "px"; if (h) e.style.height = h + "px"; return e; };

const lobbyE = el("div", "lobby", stage); lobbyE.style.backgroundImage = `url(${ASSET("bg_lobby.jpg")})`;
const lobbyBtn = el("div", "lobbybtn", stage, `<span class="tx">WEAPONS</span><small>LOADOUT</small>`);
const scr = el("div", "L", stage); scr.style.cssText = "position:absolute;inset:0";
const bgE = el("div", "screenbg", scr); bgE.style.backgroundImage = `url(${ASSET("bg_gameview.png")})`;
// title + kills
const titleE = el("div", "title tx big", scr, "Ink AK");
const killsE = box(scr, "kills", 795, 153, 330, 76);
img(killsE, "kills_pill.png", "", { left: "0", top: "0" });
const killsLbl = box(killsE, "tx", 36, 19, 0, 0, "Total Kills:"); killsLbl.style.fontSize = "29px";
const killsNum = box(killsE, "tx", 194, 19, 0, 0, "1243"); killsNum.style.fontSize = "29px";
// currency
const mkCur = (y, icon, add) => {
  const c = box(scr, "cur", 1606, y, 262, 66);
  img(c, icon, "", { left: "0", top: "0" });
  const n = el("div", "n tx", c, "0");
  const a = el("div", "add", c); img(a, add, "");
  const tag = el("div", "tag tx sm", c, "");
  return { c, n, a, tag };
};
const coinE = mkCur(57, "coin.png", "add_gold.png");
const gemE = mkCur(146, "gem.png", "add_blue.png");
gemE.a.style.top = "0px";
// weapon card
const cardE = box(scr, "card", 33.6, 229.2, 299, 626);
const cardPanel = el("div", "panel", cardE);
const picE = el("div", "pic", cardE);
const picFill = img(picE, "c_pic_rare.png", "fill");
const picGun = img(picE, "InkAK.png", "gun");
const picName = el("div", "nm tx mid", picE, "Ink AK");
const rowEls = L.rowY.map((y) => {
  const r = box(cardE, "srow", 14.4, y, 271, 40, `<div class="flash"></div><div class="k tx sm"></div><div class="v tx sm"></div><div class="ar tx sm"></div>`);
  return { r, k: r.querySelector(".k"), v: r.querySelector(".v"), ar: r.querySelector(".ar"), fl: r.querySelector(".flash") };
});
// big render (two layers so a swap can cross over)
const renderE = el("div", "render", scr);
const renA = img(renderE, "InkAK.png", ""), renB = img(renderE, "InkAK.png", "");
const lockBig = img(renderE, "lock.png", "lockbig");
const shards = Array.from({ length: 8 }, () => el("div", "shard", renderE));
// home row: abilities + slot cards
const homeRow = el("div", "L", scr);
const abilEls = ABIL_KEYS.map((k, i) => {
  const a = box(homeRow, "abil", L.abil[i], L.abilY, 120, 120);
  img(a, "c_ability.png", "bd", { left: "0", top: "0" });
  const ico = img(a, "splash.png", "ico");
  const nm = el("div", "nm tx sm", a, "");
  const fl = el("div", "flash", a);
  return { a, ico, nm, fl, key: k };
});
const slotEls = SLOT_KEYS.map((k, i) => {
  const c = box(homeRow, "slotc", L.slot[i], L.slotY, 392, 150);
  img(c, SLOTS[k].art, "bd");
  const gun = img(c, "InkAK.png", "gun");
  el("div", "lb tx", c, SLOTS[k].label);
  const nm = el("div", "nm tx mid", c, "");
  const fl = el("div", "flash", c);
  const ol = el("div", "ol", c);
  return { c, gun, nm, fl, ol, key: k };
});
const backE = box(scr, "back", 37, 960, 215, 80); img(backE, "back.png", "");
const versionE = el("div", "version tx sm", scr, "v12544 (BETA) • United States • 34ms");
// select panel: buttons, search, list
const selRow = el("div", "L", scr);
const BTN_ART = { equip: "c_btn_green.png", equipped: "c_btn_grey.png", preview: "c_btn_purple.png", skins: "c_btn_blue.png", weapons: "c_btn_blue.png", buy: "c_btn_gold.png", crate: "c_btn_grey.png" };
const btnEls = {};
for (const role of ["equip", "preview", "skins", "buy"]) {
  const b = box(selRow, "abtn", 0, L.btnY, 175, 50);
  const art = img(b, "c_btn_green.png", "");
  const sw = el("div", "sweep", b, "<i></i>");
  const coin = img(b, "coin.png", "coin"); coin.style.display = "none";
  const tx = el("div", "tx", b, role.toUpperCase());
  const ring = el("div", "ring", b);
  btnEls[role] = { b, art, sw: sw.firstChild, coin, tx, ring, role };
}
const searchE = box(selRow, "search", 409, 832, 1108, 41, `<div class="ring"></div>`);
img(searchE, "search_icon.png", "");
const searchPh = el("div", "ph tx sm", searchE, "Search...");
const searchQ = el("div", "q tx sm", searchE, "");
const caretE = el("div", "caret", searchE);
const searchCnt = el("div", "cnt tx sm", searchE, "");
const listE = box(selRow, "list", 405, 882, 1110, 160);
img(listE, "list_panel.png", "panel", { left: "0", top: "0" });
const clipE = el("div", "clip", listE);
const emptyE = el("div", "empty tx sm", listE, "");
// toasts, try-out, demo layer
const toastLayer = el("div", "L", stage);
const tryE = el("div", "tryout", stage);
const arenaE = el("div", "arena", tryE); arenaE.style.backgroundImage = `url(${ASSET("bg_arena1.jpg")})`;
el("div", "vig", tryE);
const tryGun = img(tryE, "InkSniper.png", "gun");
const tryFlash = el("div", "flash", tryE);
const tryXh = el("div", "xh", tryE, `<i></i><i></i><i></i><i></i><i></i>`);
const xhParts = [...tryXh.querySelectorAll("i")];
const tryHit = el("div", "hit", tryE, `<i style="transform:rotate(45deg)"></i><i style="transform:rotate(135deg)"></i><i style="transform:rotate(225deg)"></i><i style="transform:rotate(315deg)"></i>`);
const tryAmmo = el("div", "ammo", tryE, "<i></i>");
const tryBanner = el("div", "banner", tryE, `<div class="a tx sm">PREVIEW · TRY IT BEFORE YOU BUY</div><div class="b tx mid">Ink Sniper</div>`);
const tryViews = el("div", "views tx sm", tryE, `<span>FRONT</span><span>SHOULDER</span><span>ITEM</span>  <span style="background:none">[V]</span>`);
const tryKeys = el("div", "keys tx sm", tryE, `<b>LMB</b>Test fire<b>RMB</b>Aim<b>V</b>View<b>Backspace</b>Back`);
const tryBuy = box(tryE, "abtn tbuy", 873, 905, 175, 50);
const tryBuyArt = img(tryBuy, "c_btn_gold.png", ""); const tryBuyCoin = img(tryBuy, "coin.png", "coin"); const tryBuyTx = el("div", "tx", tryBuy, ""); const tryBuyRing = el("div", "ring", tryBuy);
const tryBack = box(tryE, "back tback", 37, 960, 215, 80); img(tryBack, "back.png", "");
const topbar = el("div", "topbar", stage, `<div class="rb"><i></i></div><div class="tpill">
  <svg style="left:17px;top:17px" width="24" height="17" viewBox="0 0 24 17"><path d="M2 2.5H22M2 8.5H22M2 14.5H22" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/></svg>
  <svg style="left:66px;top:15px" width="26" height="23" viewBox="0 0 26 23"><path d="M3 3h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H11l-5 4v-4H3a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z" fill="none" stroke="#fff" stroke-width="2.2"/></svg>
  <svg style="left:116px;top:11px" width="23" height="28" viewBox="0 0 23 28"><rect x="7" y="2" width="9" height="15" rx="4.5" fill="none" stroke="#fff" stroke-width="2.2"/><path d="M3.5 13a8 8 0 0 0 16 0M11.5 21v4" stroke="#fff" stroke-width="2.2" fill="none"/><path d="M3 25L20 3" stroke="#e3202a" stroke-width="2.4"/></svg></div>`);
const rippleE = el("div", "ripple", stage);
const keychip = el("div", "keychip tx", stage, `<span class="keycap"></span><span class="what"></span>`);
const captionE = el("div", "caption", stage);
const cursorE = el("div", "cursor", stage, `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L11 24 L16 37 L22 34 L17 22 L28 22 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);

// ---------------------------------------------------------------- state
let S;
function freshState(opt = {}) {
  return {
    t: 0, open: !!opt.open, openAt: opt.open ? -10 : -10, closeAt: -10, closing: false,
    page: opt.page || "home", pageAt: -10, slotKey: opt.slotKey || "Primary", lastSlot: "Primary",
    equip: { ...DEFAULT_EQUIP, ...(opt.equip || {}) }, owned: new Set(opt.owned || ITEMS.filter((i) => i.owned).map((i) => i.id)),
    skinOwned: new Set(Object.values(SKINS).flat().filter((k) => k.owned).map((k) => k.id)), skinEq: { InkAK: "InkAK" },
    view: null, viewSkin: null, prev: null, prevSkin: null, viewAt: -10, statFrom: null,
    listMode: "items", listAt: -10, listKey: "", search: "", searchFocus: false, searchAt: -10, scrollX: 0,
    coins: opt.coins ?? 12480, gems: 0, tweens: {}, press: {}, hover: null,
    armedAt: -10, buyAt: -10, failAt: -10, unlockAt: -10, equipAt: -10, lockOnAt: -10, btnSig: "", btnAt: -10, flips: {},
    toasts: [], tryAt: -10, tryOutAt: -10, tryOn: false, tryView: 0, tryViewAt: -10, fires: [],
    mx: -100, my: -100, down: false,
    cur: { x: opt.cx ?? 1500, y: opt.cy ?? 760, fx: 0, fy: 0, tx: 0, ty: 0, at: -10, dur: 0 },
    ripple: { x: 0, y: 0, at: -10 }, chip: { key: "", what: "", at: -10 },
    events: [], ei: 0, demo: opt.demo || null, captions: false,
  };
}
function tv(key, fb) { const w = S.tweens[key]; if (!w) return fb; const u = clamp((S.t - w.at) / w.dur, 0, 1); return lerp(w.from, w.to, (w.ease || outCubic)(u)); }
function tw(key, to, dur, ease, fb, delay = 0) { const from = tv(key, fb ?? to); S.tweens[key] = { from, to, at: S.t + delay, dur: Math.max(dur, 1e-4), ease }; }

// ---------------------------------------------------------------- what is shown
const equippedFor = (slotKey) => byId[S.equip[slotKey]];
const viewItem = () => byId[S.view] || equippedFor(S.lastSlot);
const curSkin = () => (S.listMode === "skins" ? (SKINS[S.view] || []).find((k) => k.id === S.viewSkin) : null);
const ownedView = () => { const sk = curSkin(); return sk ? S.skinOwned.has(sk.id) : S.owned.has(viewItem().id) || !!viewItem().soon; };
const skinLook = (itemId) => { const list = SKINS[itemId]; if (!list) return ""; const id = S.listMode === "skins" && S.view === itemId ? S.viewSkin : S.skinEq[itemId]; const k = list.find((x) => x.id === id); return k ? k.look : ""; };
function statText(item, i) {
  const v = item.st[i];
  return typeof v === "number" ? (Number.isInteger(v) ? v : v.toFixed(1)) + UNITS[kindOf(item)][i] : String(v);
}
function setView(id, skinId = null) {
  if (id === S.view && skinId === S.viewSkin) return;
  const before = viewItem();
  S.prev = S.view || before.id; S.prevSkin = S.viewSkin; S.view = id; S.viewSkin = skinId; S.viewAt = S.t;
  S.statFrom = before;
  S.armedAt = -10;
  refreshLock();
  tw("kills", viewItem().kills, 0.4, outCubic, before.kills);
}
function refreshLock(drop = true) {
  const locked = !ownedView(), soon = !!viewItem().soon;
  if (locked && (drop || tv("lock", 0) < 0.5)) S.lockOnAt = S.t; // the padlock drops again for each locked item
  tw("lock", locked ? 1 : soon ? 0.6 : 0, 0.22);
  tw("killsVis", locked || soon ? 0 : 1, 0.22);
}
function listItems() {
  if (S.listMode === "skins") return (SKINS[S.view] || []).map((k) => ({ key: k.id, name: k.name, rar: k.rar, img: byId[S.view].img, look: k.look, owned: S.skinOwned.has(k.id), get: k.get, skin: k }));
  // every item is in the list: this slot's items first, the rest only show while a search matches them (search any
  // weapon or ability, D7); picking one from another slot moves the screen to that slot
  const cat = catOf(S.slotKey);
  const rank = (i) => (i.slot === cat ? 0 : 1 + ORDER.indexOf(i.slot));
  return ITEMS.map((i, n) => ({ i, n })).sort((a, b) => rank(a.i) - rank(b.i) || a.n - b.n)
    .map(({ i }) => ({ key: i.id, name: i.name, rar: i.rar, img: i.img, look: skinLook(i.id), owned: S.owned.has(i.id), price: i.price, item: i, inCat: i.slot === cat, soon: !!i.soon }));
}
const matches = (it) => (S.search ? it.name.toLowerCase().includes(S.search.toLowerCase()) : S.listMode === "skins" || it.inCat);

// ---------------------------------------------------------------- list tiles
let tileEls = new Map(), builtKey = "";
function buildList() {
  const key = S.listMode === "skins" ? "skins:" + S.view : "items";
  if (key === builtKey) return;
  builtKey = key; clipE.innerHTML = ""; tileEls = new Map();
  listItems().forEach((it, i) => {
    const t = el("div", "tile", clipE);
    img(t, `c_tile_${it.rar}.png`, "bd");
    const hl = el("div", "hl", t);
    const g = img(t, it.img, "gun"); if (it.img.startsWith("ability") || it.img === "splash.png" || it.img === "rain_cloud.png") Object.assign(g.style, { left: "22px", top: "8px", width: "71px", height: "71px" });
    const dark = el("div", "dark", t);
    const lk = img(t, "lock.png", "lk");
    const pr = el("div", "pr tx sm", t, "");
    const short = it.name.replace(/^Ink /, "");
    const nm = el("div", "nm tx sm", t, short); nm.style.fontSize = Math.min(17, 104 / Math.max(1, short.length * 0.56)) + "px";
    const eq = el("div", "eq", t);
    const chip = el("div", "chip tx sm", t, it.item ? SLOTS[it.item.slot].label : "");
    if (it.soon) { g.style.opacity = "0.45"; }
    const sel = el("div", "sel", t);
    tileEls.set(it.key, { t, g, dark, lk, pr, nm, eq, sel, hl, i, chip });
    S.tweens["tx:" + it.key] = null; S.tweens["tv:" + it.key] = null;
  });
  layoutTiles(true);
}
function layoutTiles(instant) {
  let n = 0;
  for (const it of listItems()) {
    const vis = matches(it);
    const x = L.tile0 + n * L.pitch;
    if (instant) { S.tweens["tx:" + it.key] = { from: x, to: x, at: S.t, dur: 1e-4 }; S.tweens["tv:" + it.key] = { from: vis ? 1 : 0, to: vis ? 1 : 0, at: S.t, dur: 1e-4 }; }
    else { tw("tx:" + it.key, vis ? x : tv("tx:" + it.key, x), 0.22); tw("tv:" + it.key, vis ? 1 : 0, vis ? 0.22 : 0.14, vis ? (u) => outBack(u, 1.4) : outCubic); }
    if (vis) n++;
  }
  S.visibleCount = n;
}

// ---------------------------------------------------------------- actions (each = a button in PLAN.md §5)
function openLoadout() {
  if (S.open && !S.closing) return;
  S.open = true; S.closing = false; S.openAt = S.t; S.page = "home"; S.pageAt = -10; S.search = ""; S.searchFocus = false;
  S.listMode = "items"; S.view = null; S.lastSlot = "Primary";
  tw("coins", S.coins, 0.01); tw("kills", equippedFor("Primary").kills, 0.01);
  S.tweens.lock = null;
}
function closeLoadout() { if (!S.open || S.closing) return; S.closing = true; S.closeAt = S.t; S.press.back = S.t; }
function goSelect(slotKey) {
  S.press["slot:" + slotKey] = S.t;
  if (S.page === "select") return;
  S.slotKey = slotKey; S.lastSlot = slotKey; S.page = "select"; S.pageAt = S.t; S.listMode = "items"; S.listAt = S.t + 0.2;
  S.search = ""; S.searchFocus = false; S.scrollX = 0;
  setView(S.equip[slotKey]);
  buildList(); layoutTiles(true);
}
function goHome() {
  S.press.back = S.t;
  if (S.page !== "select") return;
  S.page = "home"; S.pageAt = S.t; S.searchFocus = false; S.armedAt = -10; S.lastSlot = S.slotKey;
  if (S.search) { S.search = ""; layoutTiles(true); }
  const id = S.equip[S.slotKey];
  if (S.view !== id || S.listMode === "skins") { S.listMode = "items"; setView(id); }
}
function pickTile(key) {
  const it = listItems().find((x) => x.key === key); if (!it) return;
  S.press["tile:" + key] = S.t;
  if (S.listMode === "skins") { setView(S.view, key); return; }
  if (!it.inCat) { S.slotKey = it.item.slot === "Ability" ? "Ability1" : it.item.slot; layoutTiles(false); } // a search hit from another slot
  setView(key);
}
function equipNow() {
  S.press.equip = S.t;
  const it = viewItem();
  if (S.listMode === "skins") {
    const sk = curSkin(); if (!sk || !S.skinOwned.has(sk.id) || S.skinEq[it.id] === sk.id) return;
    S.skinEq[it.id] = sk.id; S.equipAt = S.t; toast(`${sk.name} skin on ${it.name}`, "good"); return;
  }
  if (!S.owned.has(it.id) || S.equip[S.slotKey] === it.id) return;
  S.equip[S.slotKey] = it.id; S.equipAt = S.t; S.flips[S.slotKey] = S.t + 0.5;
  toast(`Equipped to ${S.slotKey.startsWith("Ability") ? "ABILITY 1 (your Special)" : SLOTS[S.slotKey].label}`, "good");
}
function buyNow(fromTry) {
  S.press[fromTry ? "trybuy" : "buy"] = S.t;
  const it = viewItem(); if (S.owned.has(it.id)) return;
  if (S.t - S.armedAt > 2.5) { S.armedAt = S.t; return; } // first press arms ("SURE?")
  S.armedAt = -10;
  if (S.coins < it.price) {
    S.failAt = S.t; toast(`Not enough coins · you need ${fmtN(it.price - S.coins)} more`, "bad"); return;
  }
  tw("coins", S.coins - it.price, 0.7, outCubic, S.coins);
  S.coins -= it.price; S.owned.add(it.id); S.buyAt = S.t; S.unlockAt = S.t;
  tw("lock", 0, 0.3);
  toast(`${it.name} unlocked!`, "gold");
}
function crateNote() { S.press.buy = S.t; const sk = curSkin(); if (sk) toast(sk.get === "BUNDLE" ? "Comes with the Koi bundle (Shop)" : `Drops from the ${sk.get.toLowerCase().replace(/(^|\s)\w/g, (m) => m.toUpperCase())}`, "gold"); }
function toggleSkins() {
  S.press.skins = S.t;
  const it = viewItem(); if (kindOf(it) !== "gun" || !S.owned.has(it.id)) return;
  if (S.listMode === "items") { S.listMode = "skins"; S.viewSkin = S.skinEq[it.id] || it.id; }
  else { S.listMode = "items"; S.viewSkin = null; }
  S.search = ""; S.listAt = S.t; S.flipListAt = S.t; S.viewAt = S.t; S.statFrom = it; S.prev = it.id;
  buildList(); layoutTiles(true); refreshLock(false);
}
function openTry() { S.press.preview = S.t; if (S.tryOn) return; S.tryOn = true; S.tryAt = S.t; S.tryView = 0; S.tryViewAt = -10; S.fires = []; S.armedAt = -10; }
function closeTry() { if (!S.tryOn) return; S.press.tryback = S.t; S.tryOn = false; S.tryOutAt = S.t; S.armedAt = -10; }
function fire() { S.fires.push(S.t); if (S.fires.length > 12) S.fires.shift(); }
function cycleView() { S.tryView = (S.tryView + 1) % 3; S.tryViewAt = S.t; }
function toast(text, kind = "") { S.toasts.unshift({ text, kind, at: S.t }); if (S.toasts.length > 6) S.toasts.pop(); }
function addCurrency(which) { S.press["add:" + which] = S.t; toast("Coin & gem store: coming soon", ""); }
function setSearch(q) { S.search = q; S.searchAt = S.t; layoutTiles(false); }

// ---------------------------------------------------------------- hit testing
const inR = (x, y, rx, ry, rw, rh) => x >= rx && x <= rx + rw && y >= ry && y <= ry + rh;
function buttonsNow() {
  if (S.page !== "select") return [];
  const it = viewItem(), sk = curSkin();
  if (S.listMode === "skins") {
    if (sk && !S.skinOwned.has(sk.id)) return [{ role: "buy", x: L.btn2[0], mode: "crate" }, { role: "skins", x: L.btn2[1], mode: "weapons" }];
    return [{ role: "equip", x: L.btn2[0] }, { role: "skins", x: L.btn2[1], mode: "weapons" }];
  }
  if (it.soon) return [{ role: "buy", x: 872, mode: "soon" }];
  if (!S.owned.has(it.id)) return [{ role: "buy", x: L.btn2[0] }, { role: "preview", x: L.btn2[1] }];
  if (kindOf(it) === "gun") return [{ role: "equip", x: L.btn3[0] }, { role: "preview", x: L.btn3[1] }, { role: "skins", x: L.btn3[2] }];
  return [{ role: "equip", x: L.btn2[0] }, { role: "preview", x: L.btn2[1] }];
}
function hit(x, y) {
  if (!S.open) return inR(x, y, 1585, 868, 270, 96) ? { k: "lobbybtn" } : null;
  if (S.closing) return null;
  if (S.tryOn) {
    if (inR(x, y, 37, 960, 215, 80)) return { k: "tryback" };
    if (!S.owned.has(viewItem().id) && inR(x, y, 873, 905, 175, 50)) return { k: "trybuy" };
    if (y > 140 && y < 990) return { k: "fire" };
    return null;
  }
  if (inR(x, y, 37, 960, 215, 80)) return { k: "back" };
  if (inR(x, y, 1813, 60, 52, 52)) return { k: "add", w: "coin" };
  if (inR(x, y, 1813, 146, 52, 52)) return { k: "add", w: "gem" };
  if (S.page === "home") {
    for (let i = 0; i < 3; i++) if (inR(x, y, L.slot[i], L.slotY, 392, 150)) return { k: "slot", key: SLOT_KEYS[i] };
    for (let i = 0; i < 3; i++) if (inR(x, y, L.abil[i], L.abilY, 120, 120)) return { k: "slot", key: ABIL_KEYS[i] };
    return null;
  }
  for (const b of buttonsNow()) if (inR(x, y, b.x, L.btnY, 175, 50)) return { k: "btn", role: b.role, mode: b.mode };
  if (inR(x, y, 409, 832, 1108, 41)) return { k: "search" };
  if (inR(x, y, L.clipX, 905, L.clipW, 115)) {
    for (const it of listItems()) {
      if (!matches(it)) continue;
      const tx = L.clipX + tv("tx:" + it.key, 0) - S.scrollX;
      if (inR(x, y, tx, 905, 115, 115)) return { k: "tile", key: it.key };
    }
  }
  return null;
}

// ---------------------------------------------------------------- input (the demo cursor uses the same calls)
function pointerMove(x, y) { S.mx = x; S.my = y; const h = hit(x, y); S.hover = h ? h.k + ":" + (h.key || h.role || h.w || "") : null; if (h && h.k === "slot" && S.page === "home" && !S.closing) hoverSlot(h.key); }
function hoverSlot(key) { if (S.lastSlot === key && S.view === S.equip[key]) return; S.lastSlot = key; setView(S.equip[key]); }
function pointerDown(x, y) {
  pointerMove(x, y); S.down = true;
  const h = hit(x, y);
  if (S.searchFocus && !(h && h.k === "search")) S.searchFocus = false;
  if (!h) return;
  if (h.k === "lobbybtn") { S.press.lobby = S.t; openLoadout(); }
  else if (h.k === "back") { if (S.page === "select") goHome(); else closeLoadout(); }
  else if (h.k === "add") addCurrency(h.w);
  else if (h.k === "slot") { if (byId[S.equip[h.key]].soon) { S.press["slot:" + h.key] = S.t; toast("Ability slots 2 and 3 open when new abilities arrive", ""); } else goSelect(h.key); }
  else if (h.k === "tile") pickTile(h.key);
  else if (h.k === "search") { S.searchFocus = true; S.searchAt = S.t; }
  else if (h.k === "btn") {
    if (h.role === "equip") equipNow();
    else if (h.role === "preview") openTry();
    else if (h.role === "skins") toggleSkins();
    else if (h.role === "buy") { if (h.mode === "crate") crateNote(); else if (h.mode === "soon") { S.press.buy = S.t; toast("More abilities are on the way", ""); } else buyNow(false); }
  } else if (h.k === "tryback") closeTry();
  else if (h.k === "trybuy") buyNow(true);
  else if (h.k === "fire") fire();
}
function pointerUp() { S.down = false; }
function keyDown(key) {
  if (S.searchFocus) {
    if (key === "Escape") { setSearch(""); S.searchFocus = false; return; }
    if (key === "Enter") { S.searchFocus = false; return; }
    if (key === "Backspace") { setSearch(S.search.slice(0, -1)); return; }
    if (key.length === 1) { setSearch(S.search + key); return; }
  }
  if (S.tryOn) { if (key === "Backspace" || key === "Escape") closeTry(); else if (key === "v" || key === "V") cycleView(); return; }
  if (!S.open) return;
  if (key === "Escape" || key === "Backspace") { if (S.page === "select") goHome(); else closeLoadout(); return; }
  if (S.page === "select") {
    if (key === "/") { S.searchFocus = true; S.searchAt = S.t; return; }
    const vis = listItems().filter(matches);
    const cur = S.listMode === "skins" ? S.viewSkin : S.view;
    let i = vis.findIndex((x) => x.key === cur);
    if (key === "ArrowRight" || key === "ArrowLeft") { i = clamp(i + (key === "ArrowRight" ? 1 : -1), 0, vis.length - 1); if (vis[i]) pickTile(vis[i].key); }
    if (key === "Enter") { const bs = buttonsNow(); const b = bs[0]; if (b.role === "equip") equipNow(); else if (b.role === "buy") b.mode === "crate" ? crateNote() : buyNow(false); }
  }
}
function wheel(dy) { if (S.page !== "select") return; const max = Math.max(0, S.visibleCount * L.pitch + 22 - L.clipW); S.scrollX = clamp(S.scrollX + dy * 0.6, 0, max); }

// ---------------------------------------------------------------- step + render
function step(dt) {
  S.t += dt;
  while (S.ei < S.events.length && S.events[S.ei].t <= S.t + 1e-9) runEvent(S.events[S.ei++]);
  const c = S.cur;
  if (S.t - c.at < c.dur) { const u = inOutSine(seg(S.t, c.at, c.dur)); c.x = lerp(c.fx, c.tx, u); c.y = lerp(c.fy, c.ty, u); pointerMove(c.x, c.y); }
  else if (c.at > -5 && (c.x !== c.tx || c.y !== c.ty)) { c.x = c.tx; c.y = c.ty; pointerMove(c.x, c.y); }
  if (S.closing && S.t - S.closeAt > 0.55) { S.open = false; S.closing = false; }
  const sig = S.page === "select" ? buttonsNow().map((b) => b.role + (b.mode || "")).join() : "";
  if (sig !== S.btnSig) { S.btnSig = sig; S.btnAt = S.t; }
  S.toasts = S.toasts.filter((q) => S.t - q.at < 3.2);
}
const setT = (e, s) => { if (e.style.transform !== s) e.style.transform = s; };
const setO = (e, o) => { const v = f2(clamp(o, 0, 1)); if (e.style.opacity !== v) e.style.opacity = v; };
const setD = (e, on) => { const v = on ? "" : "none"; if (e.style.display !== v) e.style.display = v; };
const setTx = (e, s) => { if (e.textContent !== s) e.textContent = s; };
const setSrc = (e, n) => { const s = ASSET(n); if (e.getAttribute("src") !== s) e.setAttribute("src", s); };

function openP(d, dur = 0.3, ease = outCubic) {
  if (!S.open) return 0;
  let p = ease(seg(S.t, S.openAt + d, dur));
  if (S.closing) p *= 1 - inCubic(seg(S.t, S.closeAt + Math.max(0, 0.55 - d) * 0.45, 0.2));
  return p;
}
function render() {
  const t = S.t;
  // lobby + its button
  const anyOpen = S.open ? 1 : 0;
  setD(lobbyE, true); setD(lobbyBtn, !S.open || S.closing);
  setT(lobbyBtn, `scale(${f2(punch(t - (S.press.lobby ?? -10), 0.9, 1.06) * (S.hover === "lobbybtn:" ? 1.05 : 1))})`);
  setD(scr, anyOpen);
  if (!anyOpen) { setD(tryE, false); renderToasts(); renderDemoLayer(t); return; }
  const bgP = openP(0, 0.22);
  setO(bgE, bgP);
  // try-out takes over the whole screen
  const tryP = S.tryOn ? outCubic(seg(t, S.tryAt, 0.32)) : 1 - outCubic(seg(t, S.tryOutAt, 0.28));
  setO(scr, 1); setT(scr, tryP > 0 ? `translateY(${f2(tryP * 60)}px)` : "");
  scr.style.opacity = f2(bgP > 0 ? 1 - tryP : 0);
  renderTry(t, tryP);
  const item = viewItem(); const kind = kindOf(item);
  // title (drops in, pops on every change)
  const tP = openP(0.05, 0.36, (u) => outBack(u, 1.6));
  setTx(titleE, item.name + (S.listMode === "skins" && curSkin() && curSkin().name !== "Default" ? " · " + curSkin().name : ""));
  setT(titleE, `translateY(${f2((1 - tP) * -70)}px) scale(${f2(punch(t - S.viewAt, 0.94, 1.07))})`); setO(titleE, openP(0.05, 0.14));
  // kills pill unrolls; hides for items you don't own (0 kills)
  const kP = openP(0.16, 0.26) * tv("killsVis", 1);
  killsE.style.clipPath = `inset(0 ${f2((1 - kP) * 50)}% 0 ${f2((1 - kP) * 50)}%)`;
  setTx(killsNum, fmtN(tv("kills", item.kills)));
  // currency
  [coinE, gemE].forEach((c, i) => {
    const p = openP(0.1 + i * 0.07, 0.3, (u) => outBack(u, 1.2));
    setT(c.c, `translateX(${f2((1 - p) * 140)}px)`); setO(c.c, openP(0.1 + i * 0.07, 0.15));
    const ah = S.hover === "add:" + (i ? "gem" : "coin");
    setT(c.a, `scale(${f2(punch(t - (S.press["add:" + (i ? "gem" : "coin")] ?? -10)) * (ah ? 1.1 : 1))}) rotate(${ah ? 90 : 0}deg)`);
  });
  const coinsShown = tv("coins", S.coins);
  setTx(coinE.n, fmtN(coinsShown)); setTx(gemE.n, fmtN(S.gems));
  const fa = t - S.failAt;
  coinE.n.style.color = fa >= 0 && fa < 0.9 && Math.floor(fa * 8) % 2 === 0 ? "#ff5a5a" : "";
  setT(coinE.a.firstChild, `scale(${f2(fa >= 0 && fa < 1.2 ? 1 + 0.18 * Math.max(0, Math.sin(fa * Math.PI * 3.3)) : 1)})`);
  const ba = t - S.buyAt;
  setTx(coinE.tag, ba >= 0 && ba < 1.4 ? "−" + fmtN(item.price) : ""); setO(coinE.tag, ba >= 0 && ba < 1.4 ? 1 - seg(ba, 0.9, 0.5) : 0);
  setT(coinE.tag, `translateY(${f2(-seg(ba, 0, 1.4) * 30)}px)`); coinE.tag.style.color = "#ff9a9a";
  // weapon card: panel unrolls downward, picture pops, rows drop in one by one (the "list dropdown")
  const cP = openP(0.06, 0.32);
  cardE.style.clipPath = `inset(0 0 ${f2((1 - cP) * 100)}% 0 round 9px)`;
  const pP = openP(0.18, 0.34, (u) => outBack(u, 1.5));
  const flipU = seg(t, S.viewAt, 0.24);
  const showOld = flipU < 0.5 && S.viewAt > -5;
  const picItem = showOld ? byId[S.prev] || item : item;
  const sx = S.viewAt > -5 && flipU < 1 ? Math.abs(Math.cos(flipU * Math.PI)) : 1;
  setT(picE, `scale(${f2(lerp(0.82, 1, pP) * sx)}, ${f2(lerp(0.82, 1, pP))})`); setO(picE, openP(0.18, 0.12));
  setSrc(picFill, `c_pic_${picItem.rar}.png`);
  setSrc(picGun, picItem.img);
  picGun.style.filter = `drop-shadow(0 5px 0 rgba(0,0,0,.35)) ${skinLook(picItem.id)}`;
  const isIcon = kindOf(picItem) === "ability";
  Object.assign(picGun.style, isIcon ? { left: "75px", top: "48px", width: "120px", height: "120px" } : { left: "30px", top: "58px", width: "210px", height: "145px" });
  setTx(picName, picItem.name);
  const rows = ROWS[kind], better = BETTER[kind];
  const eqItem = equippedFor(S.page === "select" ? S.slotKey : S.lastSlot);
  rowEls.forEach((o, i) => {
    const rp = openP(0.3 + i * 0.05, 0.22);
    o.r.style.clipPath = `inset(0 0 ${f2((1 - rp) * 100)}% 0)`;
    setT(o.r, `translateY(${f2((1 - rp) * -14)}px)`); setO(o.r, rp > 0 ? 1 : 0);
    setTx(o.k, rows[i]);
    const from = S.statFrom || item;
    const u = outCubic(seg(t, S.viewAt + i * 0.03, 0.32));
    const a = from.st[i], b = item.st[i];
    let txt = statText(item, i);
    if (typeof a === "number" && typeof b === "number" && kindOf(from) === kind && u < 1) txt = statText({ ...item, st: item.st.map((v, j) => (j === i ? Math.round(lerp(a, b, u)) : v)) }, i);
    setTx(o.v, txt);
    setO(o.fl, S.viewAt > -5 && (a !== b) ? 0.35 * (1 - seg(t, S.viewAt + i * 0.03, 0.3)) : 0);
    // green / red arrows: the item you are looking at vs the one equipped in that slot
    const bv = better[i];
    let ar = "";
    if (bv && S.page === "select" && S.listMode === "items" && item.id !== eqItem.id && kindOf(eqItem) === kind && typeof b === "number") {
      const d = (b - eqItem.st[i]) * bv;
      ar = d > 0 ? "▲" : d < 0 ? "▼" : "";
    }
    setTx(o.ar, ar); o.ar.style.color = ar === "▲" ? "#7dff5a" : "#ff5a5a";
    o.v.style.right = ar ? "34px" : "12px";
    setO(o.ar, ar ? seg(t, S.viewAt + 0.15, 0.2) : 0);
  });
  // big render: home rect <-> select rect, swaps with a slide + spin, locked = dim + padlock, idle bob
  const selU = S.page === "select" ? outCubic(seg(t, S.pageAt, 0.3)) : 1 - outCubic(seg(t, S.pageAt, 0.3));
  const R = { x: lerp(L.renderHome.x, L.renderSelect.x, selU), y: lerp(L.renderHome.y, L.renderSelect.y, selU), w: lerp(L.renderHome.w, L.renderSelect.w, selU), h: lerp(L.renderHome.h, L.renderSelect.h, selU) };
  Object.assign(renderE.style, { left: f2(R.x) + "px", top: f2(R.y) + "px", width: f2(R.w) + "px", height: f2(R.h) + "px" });
  const rP = openP(0.2, 0.4, (u) => outBack(u, 1.3));
  const bob = Math.sin(t * 2 * Math.PI / 3.2) * 6, sway = Math.sin(t * 2 * Math.PI / 4.4) * 1.6;
  setT(renderE, `translateY(${f2((1 - rP) * 40 + bob)}px) scale(${f2(lerp(0.8, 1, rP))}) rotate(${f2(sway)}deg)`); setO(renderE, openP(0.2, 0.2));
  const sw = seg(t, S.viewAt, 0.34);
  const swapping = S.viewAt > -5 && sw < 1 && S.prev && (S.prev !== S.view || S.prevSkin !== S.viewSkin);
  const big = (e, it, look) => { setSrc(e, it.img); const ic = kindOf(it) === "ability"; Object.assign(e.style, ic ? { left: "18%", top: "12%", width: "64%", height: "64%" } : { left: "-13%", top: "-8%", width: "126%", height: "116%" }); return look; };
  const lockA = tv("lock", 0);
  const dim = `grayscale(${f2(lockA * 0.75)}) brightness(${f2(1 - lockA * 0.45)})`;
  const flashA = S.unlockAt > -5 ? 1 - seg(t, S.unlockAt + 0.05, 0.35) : 0;
  const lookNow = skinLook(item.id);
  const shadow = "drop-shadow(0 12px 10px rgba(0,0,0,.35))";
  if (swapping) {
    const oldIt = byId[S.prev] || item;
    big(renB, oldIt); setD(renB, true);
    const ou = seg(sw, 0, 0.35);
    setT(renB, `translateX(${f2(-60 * outCubic(ou))}px)`); setO(renB, 1 - ou);
    renB.style.filter = `${shadow} ${S.listMode === "skins" ? (SKINS[S.view] || []).find((k) => k.id === S.prevSkin)?.look || "" : skinLook(oldIt.id)}`;
    const nu = seg(sw, 0.15, 0.85);
    big(renA, item);
    setT(renA, `translateX(${f2(70 * (1 - outCubic(nu)))}px) rotate(${f2(8 * (1 - outCubic(nu)))}deg) scale(${f2(lerp(0.9, 1, outBack(nu, 1.8)))})`); setO(renA, seg(nu, 0, 0.3));
  } else { setD(renB, false); big(renA, item); setT(renA, ""); setO(renA, 1); }
  renA.style.filter = `${shadow} ${lookNow} ${dim} brightness(${f2(1 + flashA * 1.6)})`;
  // padlock drops in on a locked item, bursts off when bought
  const la = t - S.lockOnAt, ua = t - S.unlockAt;
  if ((lockA > 0.01 && !item.soon) || (ua >= 0 && ua < 0.4)) {
    setD(lockBig, true);
    const drop = outBack(seg(la, 0, 0.36), 2.2);
    const burst = ua >= 0 && ua < 0.4 ? seg(ua, 0, 0.3) : 0;
    setT(lockBig, `translateY(${f2((1 - drop) * -90)}px) scale(${f2(1 + burst * 0.5)}) rotate(${f2(burst * 18)}deg)`);
    setO(lockBig, Math.min(seg(la, 0, 0.1), 1) * (1 - burst) * (S.owned.has(item.id) && !(ua >= 0 && ua < 0.4) ? 0 : 1));
  } else setD(lockBig, false);
  shards.forEach((s, i) => {
    const a = (i / shards.length) * Math.PI * 2 + 0.3, u = ua >= 0 && ua < 0.6 ? seg(ua, 0.02, 0.5) : 1;
    setO(s, u < 1 ? 1 - u : 0);
    setT(s, `translate(${f2(R.w / 2 - 9 + Math.cos(a) * 190 * outCubic(u))}px, ${f2(R.h / 2 - 9 + Math.sin(a) * 160 * outCubic(u))}px) rotate(${f2(u * 220 + i * 40)}deg) scale(${f2(1 - u * 0.6)})`);
  });
  // home row (abilities + slot cards) <-> select panel (buttons, search, list): the reference's sideways hand-off
  const homeX = S.page === "select" ? 1300 * inCubic(seg(t, S.pageAt, 0.22)) : 1300 * (1 - outBack(seg(t, S.pageAt + 0.05, 0.32), 0.9));
  const selX = S.page === "select" ? -1300 * (1 - outBack(seg(t, S.pageAt + 0.06, 0.32), 0.9)) : -1300 * inCubic(seg(t, S.pageAt, 0.22));
  setT(homeRow, homeX ? `translateX(${f2(homeX)}px)` : ""); setD(homeRow, homeX < 1299);
  setT(selRow, selX ? `translateX(${f2(selX)}px)` : ""); setD(selRow, selX > -1299);
  abilEls.forEach((o, i) => {
    const it = byId[S.equip[o.key]];
    const fa2 = t - (S.flips[o.key] ?? -10);
    const flip = fa2 >= 0 && fa2 < 0.3 ? Math.abs(Math.cos(seg(fa2, 0, 0.3) * Math.PI)) : 1;
    const p = openP(0.36 + i * 0.06, 0.32, (u) => outBack(u, 1.8));
    const hv = S.hover === "slot:" + o.key;
    setT(o.a, `translateY(${f2(hv ? -6 : 0)}px) scale(${f2(p * punch(t - (S.press["slot:" + o.key] ?? -10)) * (hv ? 1.06 : 1))}, ${f2(p * punch(t - (S.press["slot:" + o.key] ?? -10)) * (hv ? 1.06 : 1) * flip)})`);
    setSrc(o.ico, it.img); setTx(o.nm, it.soon ? "SOON" : it.name); setO(o.ico, it.soon ? 0.45 : 1);
    setO(o.fl, fa2 >= 0 && fa2 < 0.5 ? 0.8 * (1 - seg(fa2, 0.15, 0.35)) : 0);
  });
  slotEls.forEach((o, i) => {
    const it = byId[S.equip[o.key]];
    const p = openP(0.4 + i * 0.07, 0.36, (u) => outBack(u, 1.5));
    const hv = S.hover === "slot:" + o.key;
    const fa2 = t - (S.flips[o.key] ?? -10);
    const flip = fa2 >= 0 && fa2 < 0.3 ? Math.abs(Math.cos(seg(fa2, 0, 0.3) * Math.PI)) : 1;
    setT(o.c, `translateY(${f2((1 - p) * 120 + (hv ? -10 : 0))}px) scale(${f2(punch(t - (S.press["slot:" + o.key] ?? -10)) * (hv ? 1.035 : 1))}, ${f2(punch(t - (S.press["slot:" + o.key] ?? -10)) * (hv ? 1.035 : 1) * flip)})`);
    setO(o.c, openP(0.4 + i * 0.07, 0.12));
    setSrc(o.gun, it.img); o.gun.style.filter = `drop-shadow(0 4px 0 rgba(0,0,0,.35)) ${skinLook(it.id)}`;
    setTx(o.nm, it.name);
    setO(o.ol, hv ? 1 : 0);
    setO(o.fl, fa2 >= 0 && fa2 < 0.5 ? 0.8 * (1 - seg(fa2, 0.15, 0.35)) : 0);
  });
  const bP = openP(0.45, 0.3);
  setT(backE, `translateX(${f2((1 - bP) * -280)}px) scale(${f2(punch(t - (S.press.back ?? -10)) * (S.hover === "back:" ? 1.05 : 1))})`);
  setO(versionE, openP(0.6, 0.3) * 1);
  // select panel parts
  renderButtons(t);
  const sf = S.searchFocus;
  setO(searchE.querySelector(".ring"), sf ? 1 : S.hover === "search:" ? 0.4 : 0);
  setTx(searchQ, S.search); setD(searchPh, !S.search);
  setTx(searchPh, S.listMode === "skins" ? "Search skins..." : "Search...");
  caretE.style.left = f2(47 + searchQ.getBoundingClientRect().width / (+stage.dataset.k || 1) + 2) + "px";
  setO(caretE, sf && Math.floor((t - S.searchAt) * 2.2) % 2 === 0 ? 1 : 0);
  setTx(searchCnt, S.search ? `${S.visibleCount ?? 0} found` : "");
  buildList();
  renderTiles(t);
  renderToasts();
  renderDemoLayer(t);
}
function renderButtons(t) {
  const bs = buttonsNow();
  const it = viewItem(), sk = curSkin();
  for (const role in btnEls) {
    const o = btnEls[role]; const b = bs.find((x) => x.role === role);
    setD(o.b, !!b); if (!b) continue;
    o.b.style.left = b.x + "px";
    const appear = outBack(seg(t, S.btnAt, 0.24), 2);
    const hv = S.hover === "btn:" + role;
    let label = role.toUpperCase(), art = BTN_ART[role], coin = false;
    if (role === "equip") {
      const done = S.listMode === "skins" ? S.skinEq[it.id] === (sk && sk.id) : S.equip[S.slotKey] === it.id;
      label = done ? "EQUIPPED" : "EQUIP"; art = done ? BTN_ART.equipped : BTN_ART.equip;
    }
    if (role === "skins" && b.mode === "weapons") { label = "WEAPONS"; art = BTN_ART.weapons; }
    if (role === "buy" && b.mode === "crate") { label = sk && sk.get === "BUNDLE" ? "IN BUNDLE" : "IN CRATES"; art = BTN_ART.crate; }
    else if (role === "buy" && b.mode === "soon") { label = "SOON"; art = BTN_ART.crate; }
    else if (role === "buy") { const armed = t - S.armedAt < 2.5; label = armed ? "SURE?" : fmtN(it.price); coin = !armed; art = BTN_ART.buy; }
    setSrc(o.art, art); setTx(o.tx, label);
    setD(o.coin, coin);
    if (coin) { const w = 27 + 6 + label.length * 13.2; o.coin.style.left = f2(87.5 - w / 2) + "px"; o.tx.style.paddingLeft = "33px"; } else o.tx.style.paddingLeft = "0";
    const fa = t - S.failAt;
    const shake = role === "buy" && fa >= 0 && fa < 0.36 ? Math.sin(fa * 52) * 9 * (1 - fa / 0.36) : 0;
    const armedPulse = role === "buy" && t - S.armedAt < 2.5 ? 1 + 0.04 * Math.sin((t - S.armedAt) * 12) : 1;
    setT(o.b, `translateX(${f2(shake)}px) scale(${f2(appear * punch(t - (S.press[role] ?? -10), 0.9, 1.08) * (hv ? 1.05 : 1) * armedPulse)})`);
    setO(o.ring, role === "buy" && !b.mode ? 1 : 0);
    // a white shine sweeps the price / equip button every 2.2 s
    const sweepOn = (role === "buy" && !b.mode) || (role === "equip" && label === "EQUIP");
    const ph = ((t + (role === "buy" ? 0 : 1.1)) % 2.2) / 0.7;
    setD(o.sw.parentNode, sweepOn); o.sw.style.left = f2(lerp(-60, 210, clamp(ph, 0, 1))) + "px";
  }
}
function renderTiles(t) {
  const items = listItems();
  const cur = S.listMode === "skins" ? S.viewSkin : S.view;
  const eqKey = S.listMode === "skins" ? S.skinEq[S.view] : S.equip[S.slotKey];
  let anyVis = false;
  items.forEach((it, idx) => {
    const o = tileEls.get(it.key); if (!o) return;
    const vis = tv("tv:" + it.key, matches(it) ? 1 : 0);
    if (vis > 0.02) anyVis = true;
    const appear = outBack(seg(t, S.listAt + idx * 0.03, 0.28), 1.8);
    const flipA = S.flipListAt != null ? seg(t, S.flipListAt + idx * 0.03, 0.26) : 1;
    const hv = S.hover === "tile:" + it.key;
    const sc = vis * appear * punch(t - (S.press["tile:" + it.key] ?? -10), 0.9, 1.08) * (hv ? 1.06 : 1);
    const x = tv("tx:" + it.key, L.tile0 + idx * L.pitch) - S.scrollX;
    setD(o.t, vis > 0.01);
    setT(o.t, `translate(${f2(x)}px, ${f2(hv ? -5 : 0)}px) scale(${f2(sc)}) rotateY(${f2((1 - flipA) * 90)}deg)`);
    o.g.style.filter = `drop-shadow(0 3px 0 rgba(0,0,0,.4)) ${it.look || ""}`;
    const locked = !it.owned && !(S.listMode === "items" && S.owned.has(it.key));
    const ownedNow = S.listMode === "skins" ? S.skinOwned.has(it.key) : S.owned.has(it.key) || it.soon;
    setO(o.chip, S.search && it.item && !it.inCat ? 1 : 0);
    const ua = t - S.unlockAt;
    const popOff = ownedNow && it.key === S.view && ua >= 0 && ua < 0.4;
    setO(o.dark, !ownedNow ? 1 : popOff ? 1 - seg(ua, 0, 0.3) : 0);
    setD(o.lk, !ownedNow || popOff); setT(o.lk, popOff ? `scale(${f2(1 + seg(ua, 0, 0.3) * 0.6)})` : ""); setO(o.lk, popOff ? 1 - seg(ua, 0, 0.3) : 1);
    const prTxt = it.soon ? "SOON" : !ownedNow ? (S.listMode === "skins" ? it.get || "" : fmtN(it.price)) : "";
    if (o.pr.dataset.v !== prTxt) { o.pr.dataset.v = prTxt; o.pr.innerHTML = prTxt && S.listMode !== "skins" && !it.soon ? `<img src="${ASSET("coin.png")}" style="position:relative;display:inline-block;width:17px;height:17px;vertical-align:-3px;margin-right:3px">${prTxt}` : prTxt; o.pr.style.fontSize = prTxt.length > 9 ? "12px" : "16px"; }
    o.nm.style.opacity = !ownedNow || it.soon ? "0.6" : "1";
    const isSel = it.key === cur;
    setO(o.sel, isSel ? 0.85 + 0.15 * Math.sin(t * 4) : 0);
    setO(o.hl, hv ? 1 : 0);
    const isEq = it.key === eqKey && ownedNow;
    const ea = t - S.equipAt;
    setD(o.eq, isEq); setT(o.eq, isEq && ea >= 0 && ea < 0.4 ? `scale(${f2(outBack(seg(ea, 0, 0.3), 3))})` : "");
  });
  setTx(emptyE, !anyVis && S.search ? `Nothing matches "${S.search}"` : "");
}
function renderToasts() {
  const want = S.open ? S.toasts : [];
  while (toastLayer.children.length < want.length) el("div", "toast tx mid", toastLayer);
  [...toastLayer.children].forEach((e, i) => {
    const q = want[i]; setD(e, !!q); if (!q) return;
    const a = S.t - q.at;
    // newer toasts push older ones down (their appear progress), oldest shrink away
    let y = 250;
    for (let j = 0; j < i; j++) y += 46 * outCubic(seg(S.t - want[j].at, 0, 0.14));
    const inP = outBack(seg(a, 0, 0.16), 2), outP = seg(a, 2.6, 0.3);
    setTx(e, q.text); e.className = "toast tx mid " + q.kind;
    e.style.top = f2(y) + "px";
    setT(e, `scale(${f2(lerp(0.3, 1, inP) * (1 - outP * 0.6))})`); setO(e, seg(a, 0, 0.06) * (1 - outP) * (i > 3 ? 0 : 1));
  });
}
function renderTry(t, p) {
  setD(tryE, p > 0.001);
  if (p <= 0.001) return;
  setO(tryE, p);
  const it = viewItem();
  setSrc(tryGun, it.img);
  tryBanner.querySelector(".b").textContent = it.name;
  const owned = S.owned.has(it.id);
  tryBanner.querySelector(".a").textContent = owned ? "PREVIEW · YOU OWN THIS" : "PREVIEW · TRY IT BEFORE YOU BUY";
  setT(tryBanner, `translateY(${f2((1 - outBack(seg(t, S.tryAt + 0.12, 0.34), 1.6)) * -140)}px)`);
  setT(arenaE, `scale(${f2(lerp(1.08, 1, outCubic(seg(t, S.tryAt, 0.6))))})`);
  [...tryViews.children].forEach((s, i) => { s.className = i === S.tryView ? "on" : ""; if (i === 3) s.className = ""; });
  // views: FRONT = gun big at the right, SHOULDER = smaller and lower, ITEM = centred and turning
  const vU = outCubic(seg(t, S.tryViewAt, 0.35));
  const POS = [{ x: 0, y: 0, s: 1, r: -6 }, { x: 140, y: 120, s: 0.78, r: -2 }, { x: -520, y: -260, s: 1.05, r: 0 }];
  const prevV = POS[(S.tryView + 2) % 3], curV = POS[S.tryView];
  const pv = S.tryViewAt > -5 ? { x: lerp(prevV.x, curV.x, vU), y: lerp(prevV.y, curV.y, vU), s: lerp(prevV.s, curV.s, vU), r: lerp(prevV.r, curV.r, vU) } : POS[0];
  const lf = S.fires.length ? t - S.fires[S.fires.length - 1] : 9;
  const kick = lf < 0.18 ? Math.sin(seg(lf, 0, 0.18) * Math.PI) : 0;
  const spin = S.tryView === 2 ? Math.sin(t * 1.4) * 14 : 0;
  setT(tryGun, `translate(${f2(pv.x + kick * 26)}px, ${f2(pv.y - kick * 10 + (1 - outCubic(seg(t, S.tryAt + 0.1, 0.4))) * 260)}px) rotate(${f2(pv.r - kick * 7 + spin)}deg) scale(${f2(pv.s)})`);
  tryGun.style.filter = `drop-shadow(0 16px 12px rgba(0,0,0,.45)) ${skinLook(it.id)}`;
  setO(tryFlash, lf < 0.08 ? 1 - lf / 0.08 : 0);
  Object.assign(tryFlash.style, { left: f2(1100 + pv.x - 90) + "px", top: f2(690 + pv.y - 90) + "px" });
  const bloom = lf < 0.3 ? 1 - seg(lf, 0, 0.3) : 0;
  const g = 8 + bloom * 14;
  const set = (e, x, y, w, h) => Object.assign(e.style, { left: f2(x) + "px", top: f2(y) + "px", width: f2(w) + "px", height: f2(h) + "px" });
  set(xhParts[0], -2, -2, 4, 4); set(xhParts[1], -g - 12, -1.5, 12, 3); set(xhParts[2], g, -1.5, 12, 3); set(xhParts[3], -1.5, -g - 12, 3, 12); set(xhParts[4], -1.5, g, 3, 12);
  const hitA = lf - 0.06;
  setO(tryHit, hitA >= 0 && hitA < 0.25 ? 1 - hitA / 0.25 : 0);
  setT(tryHit, `scale(${f2(hitA >= 0 ? 1 + hitA * 1.2 : 1)})`);
  const shots = S.fires.filter((f) => t - f < 3).length;
  tryAmmo.firstChild.style.height = f2(Math.max(0, 100 - shots * 14)) + "%";
  setD(tryBuy, !owned || t - S.buyAt < 1.2);
  const armed = t - S.armedAt < 2.5;
  setTx(tryBuyTx, owned ? "OWNED!" : armed ? "SURE?" : fmtN(it.price)); setD(tryBuyCoin, !owned && !armed);
  setSrc(tryBuyArt, owned ? "c_btn_green.png" : "c_btn_gold.png");
  if (!owned && !armed) { const w = 27 + 6 + fmtN(it.price).length * 13.2; tryBuyCoin.style.left = f2(87.5 - w / 2) + "px"; tryBuyTx.style.paddingLeft = "33px"; } else tryBuyTx.style.paddingLeft = "0";
  const fa = t - S.failAt;
  const shake = fa >= 0 && fa < 0.36 ? Math.sin(fa * 52) * 9 * (1 - fa / 0.36) : 0;
  setT(tryBuy, `translateX(${f2(shake)}px) scale(${f2(punch(t - (S.press.trybuy ?? -10), 0.9, 1.08) * (S.hover === "trybuy:" ? 1.05 : 1))})`);
  setO(tryBuyRing, owned ? 0 : 1);
  setT(tryBack, `scale(${f2(punch(t - (S.press.tryback ?? -10)) * (S.hover === "tryback:" ? 1.05 : 1))})`);
}
function renderDemoLayer(t) {
  const demo = !!S.demo;
  cursorE.style.display = demo ? "" : "none";
  if (demo) cursorE.style.transform = `translate(${f2(S.cur.x - 6)}px, ${f2(S.cur.y - 4)}px) scale(${S.down ? 0.86 : 1})`;
  const ra = t - S.ripple.at;
  rippleE.style.opacity = ra >= 0 && ra < 0.4 ? f2(0.9 * (1 - ra / 0.4)) : "0";
  rippleE.style.transform = `translate(${f2(S.ripple.x)}px, ${f2(S.ripple.y)}px) scale(${f2(0.4 + 1.2 * outCubic(clamp(ra / 0.4, 0, 1)))})`;
  const ca = t - S.chip.at;
  keychip.style.opacity = f2(ca >= 0 ? seg(ca, 0, 0.08) * (1 - seg(ca, 1.1, 0.25)) : 0);
  keychip.style.transform = `scale(${f2(punch(ca, 0.9, 1.08))})`;
  setTx(keychip.firstChild, S.chip.key); setTx(keychip.lastChild, S.chip.what);
  if (S.captions && S.demo) {
    const c = (CAPTIONS[S.demo] || []).find((x) => t >= x[0] && t < x[1]);
    captionE.style.opacity = c ? f2(Math.min(seg(t, c[0], 0.2), 1 - seg(t, c[1] - 0.2, 0.2))) : "0";
    if (c) setTx(captionE, c[2]);
  } else captionE.style.opacity = "0";
}

// ---------------------------------------------------------------- demos (scripted cursor + keys)
function targetPos(tg) {
  if (typeof tg === "object") return tg;
  const [kind, id] = tg.split(":");
  if (kind === "lobbybtn") return { x: 1720, y: 916 };
  if (kind === "back") return { x: 144, y: 1000 };
  if (kind === "add") return id === "gem" ? { x: 1839, y: 172 } : { x: 1839, y: 86 };
  if (kind === "slot") { const i = SLOT_KEYS.indexOf(id); if (i >= 0) return { x: L.slot[i] + 200, y: L.slotY + 70 }; const j = ABIL_KEYS.indexOf(id); return { x: L.abil[j] + 60, y: L.abilY + 56 }; }
  if (kind === "btn") { const b = buttonsNow().find((x) => x.role === id); return b ? { x: b.x + 88, y: L.btnY + 26 } : { x: S.cur.x, y: S.cur.y }; }
  if (kind === "search") return { x: 760, y: 852 };
  if (kind === "tile") { const it = listItems().find((x) => x.key === id); const x = it ? tv("tx:" + id, 0) : 0; return { x: L.clipX + x - S.scrollX + 58, y: 962 }; }
  if (kind === "trybuy") return { x: 960, y: 930 };
  if (kind === "tryback") return { x: 144, y: 1000 };
  return { x: S.cur.x, y: S.cur.y };
}
function runEvent(e) {
  if (e.move !== undefined) { const p = targetPos(e.move); Object.assign(S.cur, { fx: S.cur.x, fy: S.cur.y, tx: p.x + (e.dx || 0), ty: p.y + (e.dy || 0), at: S.t, dur: e.dur ?? 0.45 }); }
  if (e.click) { pointerDown(S.cur.x, S.cur.y); S.ripple = { x: S.cur.x, y: S.cur.y, at: S.t }; S.events.splice(S.ei, 0, { t: S.t + 0.09, up: true }); S.events.sort((a, b) => a.t - b.t); }
  if (e.up) pointerUp();
  if (e.key) { if (!e.silent) S.chip = { key: e.chip || e.key, what: e.what || "", at: S.t }; keyDown(e.key); }
  if (e.wheel) wheel(e.wheel);
}
const D = (t, o) => ({ t, ...o });
const TYPE = (t, text, gap = 0.13) => [...text].map((ch, i) => D(t + i * gap, { key: ch, silent: true }));
const DEMOS = {
  open: { start: { open: false, cx: 1500, cy: 700 }, dur: 17.5, ev: [
    D(0.5, { move: "lobbybtn", dur: 0.6 }), D(1.3, { click: true }),
    D(3.1, { move: "slot:Primary", dur: 0.6 }), D(4.2, { move: "slot:Secondary", dur: 0.5 }), D(5.2, { move: "slot:Utility", dur: 0.5 }),
    D(6.2, { move: "slot:Ability1", dur: 0.6 }), D(7.2, { move: "slot:Ability2", dur: 0.35 }), D(7.8, { click: true }),
    D(9.2, { move: "add:coin", dur: 0.7 }), D(10.1, { click: true }),
    D(11.4, { move: "slot:Primary", dur: 0.7 }), D(12.6, { move: "back", dur: 0.7 }), D(13.5, { click: true }),
  ] },
  select: { start: { open: true, cx: 1250, cy: 640 }, dur: 27.0, ev: [
    D(0.5, { move: "slot:Primary", dur: 0.6 }), D(1.3, { click: true }),
    D(2.6, { move: "tile:InkBurstRifle", dur: 0.55 }), D(3.3, { click: true }),
    D(4.5, { move: "tile:InkShotgun", dur: 0.4 }), D(5.1, { click: true }),
    D(6.3, { key: "ArrowRight", chip: "→", what: "next" }), D(7.4, { key: "ArrowLeft", chip: "←", what: "back one" }),
    D(8.6, { move: "search", dur: 0.55 }), D(9.3, { click: true }), ...TYPE(9.8, "pis"),
    D(11.6, { key: "Backspace", silent: true }), D(11.75, { key: "Backspace", silent: true }), D(11.9, { key: "Backspace", silent: true }), D(12.2, { key: "Escape", chip: "Esc", what: "clear the search" }),
    D(12.9, { move: "tile:InkAK", dur: 0.6 }), D(13.6, { click: true }),
    D(14.4, { move: "btn:skins", dur: 0.6 }), D(15.2, { click: true }),
    D(16.5, { move: "tile:InkAK_RicePaper", dur: 0.6 }), D(17.2, { click: true }),
    D(18.1, { move: "btn:equip", dur: 0.5 }), D(18.7, { click: true }),
    D(19.7, { move: "tile:InkAK_KoiPond", dur: 0.6 }), D(20.4, { click: true }), D(21.3, { move: "btn:buy", dur: 0.4 }), D(21.9, { click: true }),
    D(23.0, { move: "btn:skins", dur: 0.6 }), D(23.7, { click: true }),
    D(24.7, { move: "back", dur: 0.7 }), D(25.5, { click: true }),
  ] },
  locked: { start: { open: true, page: "select", slotKey: "Primary", coins: 2600, owned: ["InkAK", "InkPistol", "InkGrenade", "TidalSlam", "InkTempest"], cx: 1250, cy: 640 }, dur: 21.5, ev: [
    D(0.6, { move: "tile:InkSniper", dur: 0.6 }), D(1.4, { click: true }),
    D(2.8, { move: "btn:buy", dur: 0.6 }), D(3.6, { click: true }), D(4.6, { click: true }),
    D(6.6, { move: "tile:InkShotgun", dur: 0.6 }), D(7.4, { click: true }),
    D(8.8, { move: "btn:buy", dur: 0.6 }), D(9.6, { click: true }), D(10.7, { click: true }),
    D(12.8, { move: "btn:equip", dur: 0.4 }), D(13.5, { click: true }),
    D(15.0, { move: "back", dur: 0.7 }), D(15.9, { click: true }),
    D(17.4, { move: "slot:Primary", dur: 0.6 }),
  ] },
  preview: { start: { open: true, page: "select", slotKey: "Primary", view: "InkSniper", coins: 4200, cx: 1250, cy: 640 }, dur: 20.0, ev: [
    D(0.6, { move: "btn:preview", dur: 0.6 }), D(1.4, { click: true }),
    D(2.8, { move: { x: 960, y: 520 }, dur: 0.6 }), D(3.6, { click: true }), D(4.1, { click: true }), D(4.6, { click: true }),
    D(5.6, { key: "v", chip: "V", what: "shoulder view" }), D(6.6, { click: true }), D(7.1, { click: true }),
    D(8.2, { key: "v", chip: "V", what: "item view" }), D(10.0, { key: "v", chip: "V", what: "front view" }),
    D(11.2, { move: "trybuy", dur: 0.6 }), D(12.0, { click: true }), D(13.0, { click: true }),
    D(14.8, { key: "Backspace", chip: "Backspace", what: "back" }),
    D(16.6, { move: "btn:equip", dur: 0.6 }), D(17.4, { click: true }),
  ] },
  abilities: { start: { open: true, cx: 1250, cy: 640 }, dur: 16.0, ev: [
    D(0.5, { move: "slot:Ability1", dur: 0.6 }), D(1.3, { click: true }),
    D(2.6, { move: "tile:InkTempest", dur: 0.6 }), D(3.3, { click: true }),
    D(4.6, { move: "btn:equip", dur: 0.5 }), D(5.3, { click: true }),
    D(6.6, { move: "tile:RainCloud", dur: 0.6 }), D(7.3, { click: true }),
    D(8.3, { move: "btn:buy", dur: 0.5 }), D(8.9, { click: true }),
    D(10.0, { move: "back", dur: 0.7 }), D(10.8, { click: true }),
    D(12.3, { move: "slot:Ability3", dur: 0.6 }), D(13.2, { click: true }),
  ] },
};
const CAPTIONS = {
  open: [
    [0.2, 3.0, "WEAPONS in the lobby opens the Loadout: everything drops in like a list"],
    [3.1, 6.1, "Hover a slot card: the stats card, the title and the big render show what's in it"],
    [6.2, 9.1, "ABILITY 1 is your Special · slots 2 and 3 wait for new abilities"],
    [9.2, 11.3, "The + buttons stay as they are for now (coin store later)"],
    [11.4, 17.5, "BACK folds it all away, back to the lobby"],
  ],
  select: [
    [0.2, 2.5, "Click PRIMARY: the cards slide out right, the list slides in from the left"],
    [2.6, 6.2, "Click a weapon: it swaps in, stats count to the new numbers, ▲ / ▼ against what you have"],
    [6.3, 8.5, "Arrow keys (or the d-pad) step through the list"],
    [8.6, 12.8, "Search looks through every weapon and ability, not just this slot · Esc clears it"],
    [12.9, 16.4, "SKINS turns the list into this gun's skins"],
    [16.5, 19.6, "Pick a skin and EQUIP it"],
    [19.7, 22.9, "Locked skins say where they come from (a crate or the bundle)"],
    [23.0, 27.0, "WEAPONS goes back to the guns · BACK returns to the cards"],
  ],
  locked: [
    [0.2, 2.7, "A weapon you don't own: dimmed, padlock, price on the gold button"],
    [2.8, 6.5, "Click once: SURE? · click again: not enough coins, so the button shakes"],
    [6.6, 8.7, "A cheaper one"],
    [8.8, 12.7, "SURE? → bought: coins count down, the padlock bursts, the gun lights up"],
    [12.8, 14.9, "It's yours: EQUIP puts it in the slot"],
    [15.0, 21.5, "Back on the cards, PRIMARY flips to the new gun"],
  ],
  preview: [
    [0.2, 2.7, "PREVIEW opens the try-out room (the showroom the game already has)"],
    [2.8, 5.5, "Test fire it before buying"],
    [5.6, 11.1, "V switches the view: shoulder, item, front"],
    [11.2, 14.7, "Buy it from here too (two clicks)"],
    [14.8, 16.5, "Backspace returns to the Loadout"],
    [16.6, 20.0, "Now owned: EQUIP"],
  ],
  abilities: [
    [0.2, 2.5, "ABILITY 1 opens the abilities list"],
    [2.6, 6.5, "Each ability shows its own rows: effect, damage, area, how long it lasts"],
    [6.6, 9.9, "Your Rain Cloud and Splash icons hold the spot for abilities that are coming"],
    [10.0, 16.0, "Back on the cards, ABILITY 1 flips to Ink Tempest · slots 2 and 3 say SOON"],
  ],
};
const DURATIONS = Object.fromEntries(Object.entries(DEMOS).map(([k, d]) => [k, d.dur]));

// ---------------------------------------------------------------- scene control
function resetScene(opt) {
  S = freshState(opt);
  builtKey = "";
  if (opt.open) { S.openAt = -10; tw("coins", S.coins, 0.01); }
  if (opt.page === "select") { S.page = "select"; S.pageAt = -10; S.slotKey = opt.slotKey || "Primary"; S.lastSlot = S.slotKey; S.view = opt.view || S.equip[S.slotKey]; S.listAt = -10; if (!S.owned.has(S.view)) { S.tweens.lock = { from: 1, to: 1, at: 0, dur: 1e-4 }; S.lockOnAt = -10; } }
  tw("kills", viewItem().kills, 0.01); S.tweens.killsVis = { from: ownedView() && !viewItem().soon ? 1 : 0, to: ownedView() && !viewItem().soon ? 1 : 0, at: 0, dur: 1e-4 };
  buildList();
  if (opt.demo) { S.events = DEMOS[opt.demo].ev.map((e) => ({ ...e })).sort((a, b) => a.t - b.t); S.cur.x = S.cur.tx = S.cur.fx = opt.cx ?? 1500; S.cur.y = S.cur.ty = S.cur.fy = opt.cy ?? 760; }
}
function advanceTo(T) {
  if (T < S.t - 1e-9) { const d = S.demo, c = S.captions; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = c; }
  while (S.t < T - 1e-9) step(Math.min(DT, T - S.t));
  render();
}
let live = { playing: true, speed: 1, last: performance.now() };
function frame(now) {
  let dt = Math.min(0.1, (now - live.last) / 1000) * live.speed; live.last = now;
  if (!window.__recording && live.playing) {
    if (S.demo) { advanceTo(Math.min(S.t + dt, DEMOS[S.demo].dur)); if (S.t >= DEMOS[S.demo].dur - 1e-6) endDemo(); }
    else { let left = dt; while (left > 1e-6) { const d = Math.min(DT, left); step(d); left -= d; } render(); }
  }
  requestAnimationFrame(frame);
}
function endDemo() { resetScene({ open: true }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); }
function toDesign(ev) { const r = stage.getBoundingClientRect(); const k = r.width / W; return { x: (ev.clientX - r.left) / k, y: (ev.clientY - r.top) / k }; }
function fit() { const wrap = document.getElementById("stageWrap"); const k = wrap.clientWidth / W; stage.dataset.k = k; stage.style.setProperty("--k", k); }
window.addEventListener("resize", fit);
function wireLive() {
  const wrap = document.getElementById("stageWrap");
  const userTakes = () => { if (S.demo) { resetScene({ open: S.open }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); } };
  wrap.addEventListener("pointermove", (e) => { if (S.demo) return; const p = toDesign(e); pointerMove(p.x, p.y); wrap.style.cursor = hit(p.x, p.y) ? "pointer" : "default"; });
  wrap.addEventListener("pointerdown", (e) => { userTakes(); wrap.focus(); const p = toDesign(e); pointerDown(p.x, p.y); });
  wrap.addEventListener("pointerup", () => { if (!S.demo) pointerUp(); });
  wrap.addEventListener("wheel", (e) => { if (S.demo || S.page !== "select") return; e.preventDefault(); wheel(e.deltaY); }, { passive: false });
  wrap.addEventListener("keydown", (e) => {
    if (e.metaKey || e.ctrlKey) return;
    userTakes();
    const k = e.key;
    if (S.searchFocus || ["Escape", "Backspace", "ArrowLeft", "ArrowRight", "Enter", "/", "v", "V"].includes(k)) { e.preventDefault(); keyDown(k); }
  });
  document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => {
    const d = b.dataset.demo; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = true; live.playing = true;
    document.querySelectorAll("[data-demo]").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
    const pz = document.getElementById("pause"); if (pz) { pz.setAttribute("aria-pressed", "false"); pz.textContent = "Pause"; }
  }));
  const q = (id) => document.getElementById(id);
  q("restart") && q("restart").addEventListener("click", () => { resetScene({ open: true }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); wrap.focus(); });
  q("pause") && q("pause").addEventListener("click", (e) => { live.playing = !live.playing; e.currentTarget.setAttribute("aria-pressed", String(!live.playing)); e.currentTarget.textContent = live.playing ? "Pause" : "Play"; });
  q("speed") && q("speed").addEventListener("change", (e) => { live.speed = +e.target.value; });
  q("tolobby") && q("tolobby").addEventListener("click", () => { resetScene({ open: false }); wrap.focus(); });
}
window.__lo = {
  demo(name, captions = true) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = captions; return name; },
  run(t) { advanceTo(t); return S.t; },
  still(name, t) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = false; advanceTo(t); cursorE.style.display = "none"; return S.t; },
  durations: DURATIONS,
  state: () => ({ t: S.t, open: S.open, page: S.page, view: S.view, equip: S.equip, coins: S.coins, search: S.search, listMode: S.listMode }),
};
resetScene({ open: true });
fit(); wireLive(); render();
requestAnimationFrame(frame);
document.fonts.ready.then(() => { window.isReady = true; });
