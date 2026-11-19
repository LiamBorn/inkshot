// Weapons (Figma 1404:444, Splatoon UI → InkShot) rebuilt at 1920 x 1080 with the game's items, animated with ink /
// goo effects and fully clickable. Plan v3 (2026-10-29): the rounded panel, every button's motion, 7 device screens. One deterministic clock (fixed dt): tools/record.mjs calls
//   window.__lo.demo(name, captions) then window.__lo.run(t)   (frame-exact recordings)
// The demo cursor sends the same pointerDown / pointerMove / keyDown calls a player does (PLAN.md §5 = the wiring).
import { RARITY, RANK, TABS, ITEMS, SKINS, LEVELS, KILLS, START, PASSIVES, PASSIVE_SLOTS, PASSIVE_FX } from "./data.js";

const W = 1920, H = 1080, DT = 1 / 120;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const inCubic = (u) => u * u * u;
const inBack = (u, s = 1.70158) => (s + 1) * u * u * u - s * u * u;
const mixHex = (a, b, u) => { const p = (h, i) => parseInt(h.slice(1 + 2 * i, 3 + 2 * i), 16); return "#" + [0, 1, 2].map((i) => Math.round(lerp(p(a, i), p(b, i), clamp(u, 0, 1))).toString(16).padStart(2, "0")).join(""); };
const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
const outElastic = (u) => (u <= 0 ? 0 : u >= 1 ? 1 : Math.pow(2, -9 * u) * Math.sin((u * 10 - 0.75) * (2 * Math.PI) / 3) + 1);
const seg = (t, s, d) => clamp((t - s) / d, 0, 1);
const f3 = (x) => (Math.round(x * 1000) / 1000).toString();
const punch = (age, squash = 0.9, peak = 1.06) => {
  if (age < 0 || age > 0.3) return 1;
  if (age < 0.06) return lerp(1, squash, outCubic(age / 0.06));
  if (age < 0.15) return lerp(squash, peak, outCubic((age - 0.06) / 0.09));
  return lerp(peak, 1, outCubic((age - 0.15) / 0.15));
};
const wobble = (age, amp, dur = 0.6, freq = 3.2) => (age < 0 || age > dur ? 0 : amp * Math.sin(age * freq * 2 * Math.PI) * (1 - age / dur));
const ASSET = (name) => (window.LO_ASSETS && window.LO_ASSETS[name]) || "art/" + name;
const fmtN = (n) => Math.round(n).toLocaleString("en-US");
const byId = Object.fromEntries(ITEMS.map((i) => [i.id, i]));
const skinOf = (itemId, id) => (SKINS[itemId] || []).find((k) => k.id === (id || "Default")) || null;   // ("Default" is every gun's)
const hasSkins = (it) => (SKINS[it.id] || []).length > 1;
const crateName = (k) => k.btn.replace(/^IN /, "").toLowerCase().replace(/(^|\s)\w/g, (m) => m.toUpperCase());   // "IN KOI CRATE" → "Koi Crate"
// skins belong to the loadout SLOT (Loadout.Skins[slot]): a gun wears its slot's skin only while it is the one in that slot
// no Equip button here (your call, 2026-10-29): the loadout is picked when you join a match, so a skin is worn per gun
const slotSkinOf = (it) => (S && S.wear && S.wear[it.id]) || "Default";
const eqImg = (it) => { const k = S && S.wear ? skinOf(it.id, slotSkinOf(it)) : null; return k ? k.img : it.img; };   // the picture it wears

// ---------------------------------------------------------------- layout (design px, figma tree of 1404:444)
const COLS = [31, 210, 389, 568], ROW0 = 313, PITCH = 185, CARD = 175;
const STAT_Y = [429, 494, 560, 624];
const BTN_X = [817, 1095, 1373], BTN_Y = 823;
const TAB_X = [38, 218, 398, 578], TAB_Y = 166, TAB_W = 172, TAB_H = 44;
const LOBBY_BTN = { x: 532, y: 940, w: 160, h: 120 };   // the lobby's WEAPONS button: the panel grows out of it and back in
const COIN_AT = { x: 1200, y: 108 };
// press splashes: [light, dark] ink per button colour (PLAN §6)
const INK = { red: ["#ff6a84", "#c40a33"], gold: ["#ffe066", "#d98a00"], blue: ["#7ad3ff", "#1667d6"], green: ["#6ef27a", "#11962a"],
  purple: ["#d07bff", "#5d00b8"], white: ["#ffffff", "#aab8ca"], grey: ["#d0d4d9", "#6b7077"], pink: ["#ff8af2", "#b8009f"] };
let PHONE = false;
// the options the ★ picks gallery shows beside a pick (PLAN §11): ★ = gems "soon", labels "big", preview "magenta"
const OPT = { gems: "soon", labels: "big", preview: "magenta" };   // phone mode (screens under 500 pt tall): bigger small texts, touch instead of hover (PLAN §8)
const SLOT_OF = { Primary: "Primary", Secondary: "Secondary", Utility: "Utility", Ability: "Ability" };
const RAR_OPTS = ["LOWEST", "HIGHEST"], OWN_OPTS = ["ALL", "UNOWNED", "OWNED"];
const GRID_TOP = 300, GRID_BOT = 1015, PAS_X = 1745, PAS_Y = 366;
const REFUSED = "Purchase failed";   // the server's refusal (the reason map's default)

// ---------------------------------------------------------------- DOM
const stage = document.getElementById("stage");
const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
const img = (parent, src, cls, style) => { const i = el("img", cls || "", parent); i.alt = ""; i.src = ASSET(src); if (style) Object.assign(i.style, style); return i; };
const box = (parent, cls, x, y, w, h, html) => { const e = el("div", cls, parent, html); Object.assign(e.style, { left: x + "px", top: y + "px" }); if (w) e.style.width = w + "px"; if (h) e.style.height = h + "px"; return e; };
const layerImg = (parent, src) => img(parent, src, "layer");
// the shine: a white band that sweeps across a button once on hover (and on some buttons now and then)
const mkShine = (parent) => { const w = el("div", "shw", parent); return el("div", "sh", w); };
const maskDiv = (parent, cls, src, color) => { const d = el("div", cls, parent); d.style.webkitMaskImage = d.style.maskImage = `url(${ASSET(src)})`; d.style.webkitMaskSize = d.style.maskSize = "100% 100%"; d.style.background = color; return d; };

const lobbyE = el("div", "lobby", stage); lobbyE.style.backgroundImage = `url(${ASSET("bg_lobby.jpg")})`; el("div", "dim", lobbyE);
const lobbyBtn = el("div", "lobbybtn", stage, `<div class="plate"></div><div class="tx">Weapons</div>`);
img(lobbyBtn, "guns/InkAK.png", "", { left: "18px", top: "8px", width: "124px", height: "70px", objectFit: "contain", transform: "rotate(-18deg)" });
const lobbySh = mkShine(lobbyBtn.querySelector(".plate"));
const dimE = el("div", "scrdim", stage);   // the lobby dims while the screen is open

const scr = el("div", "W", stage);
// the panel (Figma "Background" 1404:445): the game view inside a 10 px #BFBFBF edge with 50 px corners. On open it grows
// out of the lobby's WEAPONS button as a goo blob (the button's blue jelly fades into the sky) and lands with a wobble;
// on close it shrinks back into the button.
const panelE = el("div", "panel", scr);
const bgE = el("div", "bg", panelE); bgE.style.backgroundImage = `url(${ASSET("bg.jpg")})`;
el("div", "bgshade", panelE);
const jellyE = el("div", "jelly", panelE);
const edgeE = el("div", "edge", panelE);

// header
const titleE = img(scr, "title.svg", "", { left: "31px", top: "74px", width: "251px", height: "88px" });
const titleShine = maskDiv(scr, "tshine", "title.svg", ""); Object.assign(titleShine.style, { left: "31px", top: "74px", width: "251px", height: "88px" });
// ✕ (Figma "Close Button" 1404:660: #ff3d5e → #e8163f, r 3.9, a white X with a 7 px stroke); the X turns a quarter on hover
const closeE = box(scr, "xbtn", 1731, 83, 161, 51);
const closeX = el("div", "x", closeE, `<svg width="31" height="30" viewBox="0 0 31 30"><path d="M5.5 5l20 20M25.5 5l-20 20" stroke="#fff" stroke-width="7" stroke-linecap="round"/></svg>`);
const closeSh = mkShine(closeE);
const mkCur = (x, y, hold, icon, iconBox, numBox, moreBox, more) => {
  const c = box(scr, "cur", x, y, 0, 0);
  box(c, "hold", hold[0], hold[1], hold[2], hold[3]);
  const n = box(c, "n tx", numBox[0], numBox[1], numBox[2], 0, "0");
  const ic = img(c, icon, "", { left: iconBox[0] + "px", top: iconBox[1] + "px", width: iconBox[2] + "px", height: iconBox[2] + "px" });
  const m = box(c, "more", moreBox[0], moreBox[1], moreBox[2], moreBox[2]);
  img(m, more, "");
  const plus = el("div", "plus", m, `<svg width="19" height="18" viewBox="0 0 19 18"><path d="M9.5 2v14M2.5 9h14" stroke="#1a1a1a" stroke-width="4.5" stroke-linecap="round"/></svg>`);
  const sh = mkShine(m);
  const flash = box(c, "hold", hold[0], hold[1], hold[2], hold[3]); flash.style.background = "#ff2b4a"; flash.style.opacity = 0;
  return { c, n, m, flash, ic, plus, sh, rot: iconBox[3] || 0 };
};
const coinE = mkCur(0, 0, [1200.6, 82.9, 233.4, 51.6], "coin.png", [1171, 79.5, 57.8], [1229.8, 86.9, 147.6], [1387.2, 87.8, 42], "more_gold.png");
const gemE = mkCur(0, 0, [1474.7, 83.8, 230.3, 51], "gem.png", [1443.47, 77.47, 63.93, 15], [1506, 87, 130], [1658.8, 88.6, 41.4], "more_blue.png");   // Figma 1423:44: 54.6 px, -15°, 85 % crop
gemE.m.classList.add("blue");

// tabs (C1), filters, search (C2)
const tabEls = TABS.map((tb, i) => {
  const b = box(scr, "bx tab", TAB_X[i], TAB_Y, TAB_W, TAB_H);
  return { b, sh: mkShine(b) };
});
const pillE = box(scr, "tabpill", 0, TAB_Y + 6, 0, TAB_H - 12);
TABS.forEach((tb, i) => {
  const top = box(scr, "tab", TAB_X[i], TAB_Y, TAB_W, TAB_H);
  tabEls[i].top = top;
  tabEls[i].ic = img(top, "guns/InkAK.png", "ic", { left: "9px" });
  tabEls[i].lb = el("div", "lb tx", top, tb.label);
  tabEls[i].lb.style.cssText += ";top:13px;font-size:18px;-webkit-text-stroke:0;text-shadow:none";
  tabEls[i].dot = el("div", "dot", top);
});
const mkFilter = (x, w, label, lbW, vbX, vbW) => {
  const b = box(scr, "bx", x, 225, w, 44);
  const lb = el("div", "lb tx", b, label); lb.style.left = "12px";
  const vb = box(b, "vb", vbX, 10, vbW, 24); const v = el("div", "v tx", vb, ""), v2 = el("div", "v tx", vb, "");
  const ch = img(b, "chev.svg", "chev", { left: (w - 22) + "px" });
  return { b, v, v2, ch, vb, sh: mkShine(b) };
};
const rarF = mkFilter(38, 227, "RARITY:", 67, 98, 92);
const ownF = mkFilter(282, 225, "OWNED:", 68, 98, 91);
const searchE = box(scr, "bx search", 524, 225, 266, 44);
const searchMag = img(searchE, "mag.svg", "mag");
const searchSh = mkShine(searchE);
const searchVb = box(searchE, "vb", 46, 10, 210, 24);
const searchV = el("div", "v tx", searchVb, "Search...");
const caretE = el("div", "caret", searchVb);
const searchCnt = el("div", "cnt tx", searchVb, "");
const ringE2 = el("div", "", searchE); ringE2.style.cssText = "position:absolute;inset:-3px;border:3px solid #fff;border-radius:6px;opacity:0";
const dividerE = el("div", "divider", scr);
// grid
const gridE = el("div", "grid", scr);
const selFrame = img(gridE, "card_frame.svg", "", { width: CARD + "px", height: CARD + "px" });
const emptyE = box(gridE, "tx", 0, 120, 760, 0, ""); emptyE.style.cssText += ";text-align:center;font-size:26px;white-space:normal";
const sbarE = box(gridE, "sbar", 795, 13, 7, 690); const sthumbE = box(sbarE, "sthumb", 0, 0, 7, 100);
// details
const nameE = el("div", "dname tx", scr, "");
const tagE = el("div", "tag", scr);
const tagType = el("div", "type", tagE); const tagTypeTx = el("div", "tx", tagType, "");
const tagRar = el("div", "rar", tagE); const tagRarTx = el("div", "tx", tagRar, "");
const statEls = STAT_Y.map((y) => {
  const r = box(scr, "stat", 830, y, 380, 40);
  const ic = img(r, "st_damage.svg", "ic");
  const lb = el("div", "lb tx", r, "");
  const segs = Array.from({ length: 5 }, (_, i) => { const s = el("div", "seg", r); s.style.left = 58 + i * 26 + "px"; return s; });
  const val = el("div", "val tx", r, "");
  return { r, ic, lb, segs, val };
});
const lvlE = el("div", "lvlp", scr);
const lvlTx = el("div", "lv tx", lvlE, ""), xpTx = el("div", "xp tx", lvlE, "");
const lvlBar = el("div", "bar", lvlE); const lvlFill = el("div", "fill", lvlBar); const lvlShine = el("div", "shine", lvlFill);
const pasEls = [0, 1, 2].map((i) => {
  const p = box(scr, "pas", PAS_X + i * 50, PAS_Y, 40, 40);
  const fill = el("div", "fill", p), ic = img(p, "pas/lockmini.svg", "ic"), num = el("div", "num tx", p, ["I", "II", "III"][i]);
  const tk = el("div", "tk", p, `<svg width="12" height="10" viewBox="0 0 22 18"><path d="M2 9l6 6L20 2" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
  const nw = el("div", "nw tx", p, "NEW");
  return { p, fill, ic, num, tk, nw, sh: mkShine(p) };
});
// the passive tooltip (hover or pad focus): name, tier, what it does, the real numbers, its state
const tipE = el("div", "ptip", scr);
const tipName = el("div", "nm tx", tipE, ""), tipTier = el("div", "tier tx", tipE, ""), tipText = el("div", "t tx soft", tipE, ""), tipDet = el("div", "d tx soft", tipE, ""), tipSt = el("div", "s tx soft", tipE, "");
const pasNote = box(scr, "pasnote tx", 1526, 367, 212, 0, "");
const renderE = el("div", "render", scr);
const renSplat = maskDiv(renderE, "", "splat.svg", "#2caaff"); renSplat.style.cssText += ";position:absolute;left:20px;top:40px;width:360px;height:360px";
const renA = img(renderE, "guns/InkAK.png", ""), renB = img(renderE, "guns/InkAK.png", "");
const padlock = img(renderE, "lock.svg", "padlock");
const descE = el("div", "desc", scr); const descTx = el("div", "tx", descE, ""); const descMore = el("div", "more tx", descE, "");
const descSweep = el("div", "", descE); descSweep.style.cssText = "position:absolute;top:0;bottom:0;width:240px;background:linear-gradient(90deg,rgba(241,62,227,0),rgba(241,62,227,.55),rgba(241,62,227,0))";
const infoE = img(scr, "info.png", "infoic");
const btnEls = BTN_X.map((x) => {
  const b = box(scr, "ab", x, BTN_Y, 266, 49);
  const tex = el("div", "tex", b); tex.style.backgroundImage = `url(${ASSET("btn_texture.png")})`;
  const lw = el("div", "lw", b); const tx = el("div", "tx", lw, ""), tx2 = el("div", "tx", lw, "");
  const sh = mkShine(b); const ring = el("div", "ring", b); const dot = el("div", "dot", b);
  return { b, tx, tx2, sh, ring, dot };
});
// dropdown lists (Figma "State: Owned Dropdown (Open)" 1404:803)
const mkDD = (x, opts) => {
  const d = box(scr, "dd", x, 271, 135, 8 + opts.length * 31);
  const hi = box(d, "hi", 4, 4, 127, 24);
  const optEls = opts.map((o, i) => { const e = box(d, "opt", 4, 4 + i * 31, 127, 24); el("div", "v tx", e, o); return e; });
  const drip = box(scr, "dd drip", x + 98, 0, 22, 26); drip.style.overflow = "visible";
  return { d, optEls, drip, hi, hiI: -1, hiY: null, hiFrom: 4, hiAt: -10, h: 8 + opts.length * 31 };
};
const ddRar = mkDD(117, RAR_OPTS), ddOwn = mkDD(369, OWN_OPTS);
[ddRar, ddOwn].forEach((d) => { d.d.style.zIndex = 9; d.drip.style.zIndex = 9; });
const fxE = el("div", "L", stage); fxE.style.zIndex = 8;
const fringE = el("div", "fring", scr); el("div", "fdrip", fringE);
const padBar = el("div", "padbar", scr, [["A", "Select"], ["B", "Back"], ["LB RB", "Tabs"], ["X", "Skins"], ["Y", "Preview"]]
  .map(([k, w]) => `<span class="pk ${k.length > 1 ? "wide" : "k" + k}">${k}</span><span class="pw">${w}</span>`).join(""));
const toastLayer = el("div", "L", stage);
// try-out room (PREVIEW, the existing showroom in try-out mode: D12)
const tryE = el("div", "tryout", stage);
el("div", "room", tryE); el("div", "grid3d", tryE);
const tryGun = img(tryE, "guns/InkSniper.png", "gun");
const tryFlash = el("div", "goo", tryE); tryFlash.style.background = "radial-gradient(circle, #fff 0 20%, rgba(255,230,120,.8) 35%, rgba(255,200,60,0) 70%)";
const tryBanner = el("div", "banner", tryE, `<div class="a tx">PREVIEW · TRY IT BEFORE YOU BUY</div><div class="b tx">Ink Sniper</div>`);
const tryKeys = el("div", "keys tx", tryE, "LMB Test fire · R Reload · F Inspect · V View · Backspace Back");
const tryBack = el("div", "back", tryE, `<div class="tx">BACK</div>`);
const tryBackSh = mkShine(tryBack);
const wipeE = maskDiv(stage, "wipe", "splat.svg", "#e512cf");
// demo layer
const rippleE = el("div", "ripple", stage);
const wrapE = document.getElementById("stageWrap") || stage.parentElement;
const demoUI = el("div", "demoui", wrapE);
const keychip = el("div", "keychip", demoUI, `<span class="keycap"></span><span class="what"></span>`);
const captionE = el("div", "caption", demoUI);
const sfxE = el("div", "sfxchips", demoUI); const sfxChips = [0, 1, 2].map(() => el("div", "c", sfxE, ""));
const stepE = el("div", "stepchip", demoUI, `<span class="n"></span><span class="w"></span>`);
// the walkthrough's parts, numbered (design px of the board; label left edge, middle)
const PINS = [[285, 118, "Title"], [1300, 168, "Coins +"], [1580, 168, "Gems +"], [1762, 168, "Close"], [768, 188, "Tabs"],
  [96, 298, "Sort + filter"], [560, 298, "Search"], [250, 712, "Cards"], [1100, 384, "Name + tags"], [1100, 520, "Stats"],
  [1530, 268, "Level (kills)"], [1588, 446, "Passives"], [1330, 700, "The gun"], [838, 800, "Buttons"], [1700, 1000, "Description"],
  [1660, 846, "ⓘ extra numbers"]];
const pinLayer = el("div", "pins", demoUI);
const pinEls = PINS.map(([x, y, w], i) => { const p = el("div", "pin", pinLayer, `<b>${i + 1}</b><span>${w}</span>`); p.style.left = x + "px"; p.style.top = y + "px"; return p; });
const cursorE = el("div", "cursor", stage, `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L11 24 L16 37 L22 34 L17 22 L28 22 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);

// ---------------------------------------------------------------- state
let S;
function freshState(opt = {}) {
  return {
    t: 0, open: !!opt.open, openAt: opt.open ? -10 : -10, closing: false, closeAt: -10,
    tab: opt.tab || "Primary", tabAt: -10, prevTab: opt.tab || "Primary",
    mode: "items", modeAt: -10,
    sel: opt.sel || null, selAt: -10, prev: null,
    skin: null,
    rar: "LOWEST", own: "ALL", dd: null, ddAt: -10, ddWas: null, ddCloseAt: -10,
    search: "", focus: false, searchAt: -10,
    coins: opt.coins ?? START.coins, coinFrom: opt.coins ?? START.coins, coinAt: -10, failAt: -10,
    owned: new Set(opt.owned || START.owned), equip: { ...START.equip, ...(opt.equip || {}) }, kills: { ...KILLS },
    skinOwned: new Set(["Default", ...Object.values(SKINS).flat().filter((k) => k.owned).map((k) => k.id)]), wear: Object.fromEntries(Object.entries(START.slotSkin).map(([slot, k]) => [START.equip[slot], k])), prevSkin: null,
    pasEq: Object.fromEntries(Object.entries(START.pasEq).map(([k, v]) => [k, [...v]])), pasAt: {}, pasFail: null, padTip: null, lvlShown: false,
    seen: new Set(), seenAt: {}, info: false, infoAt: -10,
    scrollTo: 0, scrollFrom: 0, scrollAt: -10, bounceAt: -10, bounceDir: 0,
    sfx: [], failNext: false,
    pad: false, padAt: -10, pf: "card", pfAt: -10, pfFrom: null, pfRect: null, ddFocus: null,
    armedAt: -10, armedId: null, buyingAt: -10, buyingId: null,
    unlockAt: {}, equipAt: {}, press: {}, hover: null, toasts: [], fx: [],
    panelAt: opt.open ? -10 : -10, catchAt: -10, hov: {}, hot: null, pops: [], hopAt: {}, chev: {}, vroll: {}, nope: null, focusAt: -10,
    px: 0, py: 0, tipTap: null, pins: null, hideCursor: false, step: null,
    cards: new Map(), order: [], listKey: "",
    tryOn: false, tryAt: -10, tryOutAt: -10, fires: [],
    events: [], demo: null, captions: false,
    cur: { x: 1500, y: 760, fx: 1500, fy: 760, tx: 1500, ty: 760, at: 0, dur: 0.01 }, clickAt: -10, chip: null, chipAt: -10,
  };
}

// ---------------------------------------------------------------- model
const levelOf = (id) => {
  const k = S.kills[id] || 0;
  if (k >= LEVELS[2]) return { lv: 4, txt: "Level MAX", xp: k + " KILLS", frac: 1 };
  const i = k >= LEVELS[1] ? 2 : k >= LEVELS[0] ? 1 : 0;
  const lo = i === 0 ? 0 : LEVELS[i - 1];
  return { lv: i + 1, txt: "Level " + (i + 1), xp: `${k} / ${LEVELS[i]} KILLS`, frac: (k - lo) / (LEVELS[i] - lo) };
};
const isOwned = (it) => it.soon || S.owned.has(it.id);
const slotOf = (it) => SLOT_OF[it.slot];
const curItem = () => byId[S.sel];
const curSkin = () => (S.mode === "skins" && S.skin ? skinOf(S.sel, S.skin) : null);
// NEW badges (the profile's Seen keys "Skin:<SkinId>" / "Passive:<Item>.<Id>"): gone once looked at
const isNewSkin = (k) => !!k.isNew && !S.seen.has("Skin:" + k.id);
const newSkinsOf = (id) => (SKINS[id] || []).filter(isNewSkin).length;
const isNewPas = (id, p) => START.newPassives.includes(id + "." + p.id) && !S.seen.has("Passive:" + id + "." + p.id);
const newPasOf = (id) => (PASSIVES[id] || []).filter((p) => isNewPas(id, p)).length;
const pasShown = () => { const it = curItem(); return !!it && isOwned(it) && !it.soon && !it.ability && (PASSIVES[it.id] || []).length === 3; };
const hasNew = (it) => isOwned(it) && !it.soon && newSkinsOf(it.id) + newPasOf(it.id) > 0;
function markSeen(key) { if (S.seen.has(key)) return; S.seen.add(key); S.seenAt[key] = S.t; }
// grid scrolling (more cards than fit): eased, with a goo bounce at either end
const scrollNow = () => (S.scrollAt < -5 ? S.scrollTo : lerp(S.scrollFrom, S.scrollTo, outBack(seg(S.t, S.scrollAt, 0.42), 1.25))) + S.bounceDir * 26 * Math.sin(Math.PI * seg(S.t, S.bounceAt, 0.38));
function maxScroll() { const n = S.order.length; return n ? Math.max(0, ROW0 + (Math.ceil(n / 4) - 1) * PITCH + CARD + 14 - GRID_BOT) : 0; }
function setScroll(v, instant = false) { const to = clamp(v, 0, maxScroll()); if (instant) { S.scrollTo = S.scrollFrom = to; S.scrollAt = -10; return; } if (Math.abs(to - S.scrollTo) < 0.5) return; S.scrollFrom = scrollNow(); S.scrollTo = to; S.scrollAt = S.t; }
function wheel(d) { const m = maxScroll(), to = S.scrollTo + d; if ((to < 0 && S.scrollTo <= 0) || (to > m && S.scrollTo >= m)) { S.bounceAt = S.t; S.bounceDir = d > 0 ? 1 : -1; return; } setScroll(to); }
function ensureVisible(key) { const i = S.order.indexOf(key); if (i < 0) return; const y = ROW0 + Math.floor(i / 4) * PITCH; if (y + CARD + 14 > GRID_BOT + S.scrollTo) setScroll(y + CARD + 14 - GRID_BOT); else if (y < ROW0 + S.scrollTo) setScroll(y - ROW0); }
// sound cues: the game's own AudioConfig cues (no new sounds); the demo shows which one plays
function sfx(name) { if (!S) return; S.sfx.unshift({ name, at: S.t }); if (S.sfx.length > 3) S.sfx.pop(); }
function visibleList() {
  if (S.mode === "skins") {
    const list = (SKINS[S.sel] || []).map((k, i) => ({ k, i, own: S.skinOwned.has(k.id) }));
    list.sort((a, b) => (a.k.id !== "Default") - (b.k.id !== "Default") || b.own - a.own || RANK[b.k.rar] - RANK[a.k.rar] || a.i - b.i);
    return list.map(({ k }) => ({ key: k.id, skin: k, rar: k.rar, name: k.name, item: byId[S.sel] }));
  }
  const q = S.search.trim().toLowerCase();
  let list = ITEMS.filter((it) => (q ? (it.name + " " + it.cls).toLowerCase().includes(q) : it.slot === S.tab));
  if (S.own === "OWNED") list = list.filter((it) => isOwned(it) && !it.soon);
  if (S.own === "UNOWNED") list = list.filter((it) => !isOwned(it) || it.soon);
  const base = ITEMS.map((i) => i.id);
  list.sort((a, b) => (!!a.soon - !!b.soon) || (S.rar === "LOWEST" ? RANK[a.rar] - RANK[b.rar] : RANK[b.rar] - RANK[a.rar]) || base.indexOf(a.id) - base.indexOf(b.id));
  return list.map((it) => ({ key: it.id, item: it, rar: it.rar, name: it.name, other: q && it.slot !== S.tab }));
}
function rebuild(how = "drop") {
  const list = visibleList();
  const keys = new Set(list.map((e) => e.key));
  for (const [k, c] of S.cards) if (!keys.has(k) && c.dieAt < 0) c.dieAt = S.t + (how === "flip" ? 0 : (c.idx || 0) * 0.025);
  list.forEach((e, i) => {
    const tx = COLS[i % 4], ty = ROW0 + Math.floor(i / 4) * PITCH;
    let c = S.cards.get(e.key);
    if (c && c.dieAt >= 0 && how !== "move") { c.e.remove(); S.cards.delete(e.key); c = null; }
    if (!c) {
      c = makeCard(e); c.x = tx; c.y = ty; c.fromX = tx; c.fromY = ty; c.moveAt = -10;
      c.bornAt = (how === "open" ? S.openAt : S.t) + (how === "flip" ? 0.16 + i * 0.045 : how === "open" ? 0.85 + i * 0.07 : 0.18 + i * 0.055);   // the opening's cards wait for the panel
      c.how = how; S.cards.set(e.key, c);
    } else if (c.x !== tx || c.y !== ty) { c.fromX = c.cx ?? c.x; c.fromY = c.cy ?? c.y; c.x = tx; c.y = ty; c.moveAt = S.t; }
    c.data = e; c.idx = i; c.dieAt = -1;
  });
  S.order = list.map((e) => e.key);
  if (how !== "move") setScroll(0, how === "open"); else setScroll(S.scrollTo);
  if (S.mode === "items" && !S.search && !list.some((e) => e.key === S.sel) && list.length) setSel(list[0].key, true);
}
function makeCard(e) {
  const c = { e: box(gridE, "card", 0, 0, CARD, CARD) };
  const r = e.rar;
  c.art = img(c.e, r === "rare" ? "card_rare.svg" : `card_${r}.svg`, "art");
  c.gun = img(c.e, e.skin ? e.skin.img : eqImg(e.item), "gun");
  if (e.item.ability) { c.gun.style.left = "37px"; c.gun.style.width = "100px"; c.gun.style.top = "14px"; c.gun.style.height = "100px"; }
  else c.gun.style.transform = "rotate(-24deg)";
  c.nm = el("div", "nm tx", c.e, e.name.replace(/^Ink /, "").toUpperCase()); c.nm.style.setProperty("--tc", RARITY[r].stroke); c.nm.style.setProperty("--sc", RARITY[r].stroke);
  c.lvl = el("div", "lvl tx", c.e, "");
  c.dim = el("div", "dim", c.e);
  c.lock = img(c.e, "lock.svg", "lock");
  c.price = el("div", "price tx", c.e, "");
  c.soon = el("div", "soon tx", c.e, "SOON");
  c.tick = el("div", "tick", c.e, `<svg width="22" height="18" viewBox="0 0 22 18"><path d="M2 9l6 6L20 2" stroke="#fff" stroke-width="4.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
  c.chip = el("div", "chip tx", c.e, "");
  c.nw = el("div", "nw tx", c.e, "NEW"); c.dot = el("div", "dot", c.e);
  c.splat = maskDiv(c.e, "splat", "splat.svg", RARITY[r].ink);
  c.sh = mkShine(c.e);
  return c;
}
// a skin you own goes on its gun when you press it, kept for whenever you pick that gun when you join a match
function wearSkin(key) {
  const it = curItem(), k = it && skinOf(it.id, key);
  if (!k || !S.skinOwned.has(k.id) || slotSkinOf(it) === k.id) return false;
  S.wear[it.id] = k.id === "Default" ? null : k.id; S.equipAt["skin:" + k.id] = S.t; S.press["card:" + key] = S.t; sfx("UiConfirm");
  toast(k.id === "Default" ? `${it.name}: the default look` : `${k.name} skin on ${it.name}`, "green");
  return true;
}
function setSel(key, quiet = false, silent = false) {
  if (S.mode === "skins") { markSeen("Skin:" + key); if (S.skin === key) return; S.prevSkin = S.skin; S.skin = key; S.selAt = S.t; S.press["card:" + key] = S.t; if (!quiet) { if (!silent) sfx("UiClick"); ensureVisible(key); } return; }
  if (S.sel === key && !quiet) { S.press["card:" + key] = S.t; return; }
  S.prev = S.sel; S.sel = key; S.selAt = quiet && S.prev == null ? -10 : S.t; S.armedAt = -10; S.press["card:" + key] = S.t; S.info = false;
  if (!quiet) { sfx("UiClick"); ensureVisible(key); }
}
function setTab(key) {
  if (S.tab === key && !S.search && S.mode === "items") return;
  S.prevTab = S.tab; S.tab = key; S.tabAt = S.t; S.press["tab:" + key] = S.t;
  S.search = ""; S.focus = false; S.mode = "items"; sfx("UiToggle");
  const list = ITEMS.filter((i) => i.slot === key);
  const eq = S.equip[key];
  rebuild("drop");
  setSel(list.some((i) => i.id === eq) ? eq : (S.order[0] || list[0].id), true);
}
function openDD(which) { S.press["dd:" + which] = S.t; if (S.dd === which) { closeDD(); return; } if (S.dd) closeDD(); S.dd = which; S.ddAt = S.t; S.chev[which] = { open: true, at: S.t }; sfx("UiDrip"); }
function closeDD() { if (!S.dd) return; S.chev[S.dd] = { open: false, at: S.t }; S.ddWas = S.dd; S.ddCloseAt = S.t; S.dd = null; }
function pickOpt(which, v) {
  S.press["opt:" + which + ":" + v] = S.t;
  const old = which === "rarity" ? S.rar : S.own; if (old !== v) S.vroll[which] = { old, at: S.t };   // the value rolls over
  if (which === "rarity") S.rar = v; else S.own = v; sfx("UiClick");
  closeDD(); rebuild("move");
}
function buttonsNow() {
  const it = curItem(); if (!it) return [];
  if (S.mode === "skins") {
    const k = curSkin() || skinOf(it.id, slotSkinOf(it));   // a skin you own is worn by clicking its card
    return [...(S.skinOwned.has(k.id) ? [] : [{ role: "source", face: "grey", text: k.card === "BUNDLE" ? "IN BUNDLE" : "IN CRATES" }]), { role: "weapons", face: "blue", text: "WEAPONS" }];
  }
  if (it.soon) return [{ role: "soon", face: "grey", text: "COMING SOON", off: true }];
  const out = [];
  if (isOwned(it)) {   // no EQUIP: you pick your loadout when you join a match
    if (hasSkins(it)) out.push({ role: "skins", face: "blue", text: "SKINS", dot: newSkinsOf(it.id) > 0 });
  } else {
    const armed = S.armedId === it.id && S.t - S.armedAt < 3;
    const buying = S.buyingId === it.id && S.t - S.buyingAt < 0.5;
    out.push({ role: "buy", face: "gold", text: buying ? "BUYING..." : armed ? "SURE?" : fmtN(it.price), icon: !armed && !buying ? "coin" : null, armed });
    if (OPT.gems !== "hide") out.push(OPT.gems === "price" ? { role: "gems", face: "purple", text: fmtN(Math.round(it.price / 10)), icon: "gem", dim: true }
      : { role: "gems", face: "purple", text: "SOON", icon: "gem" });   // Buy With Gems: shown as designed, "coming soon" until gems exist (D5)
  }
  out.push({ role: "preview", face: OPT.preview, text: "PREVIEW" });
  return out;
}
function press(role) {
  S.press["btn:" + role] = S.t;
  const it = curItem();
  const bt = buttonsNow().find((q) => q.role === role);
  if (bt && bt.off) { S.nope = { role, at: S.t }; if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); } return; }   // COMING SOON: a wiggle
  if (role === "buy") {
    if (S.buyingId) return;
    if (S.coins < it.price) { S.failAt = S.t; sfx("UiError"); toast(`Not enough coins · you need ${fmtN(it.price - S.coins)} more`, "red"); return; }
    if (S.armedId === it.id && S.t - S.armedAt < 3) { S.buyingId = it.id; S.buyingAt = S.t; S.armedAt = -10; S.armedId = null; sfx("UiConfirm"); return; }
    S.armedId = it.id; S.armedAt = S.t; sfx("UiClick");
  } else if (role === "skins") { S.mode = "skins"; S.modeAt = S.t; S.skin = slotSkinOf(it); S.prevSkin = null; S.search = ""; S.info = false; sfx("UiToggle"); rebuild("flip"); }
  else if (role === "weapons") { S.mode = "items"; S.modeAt = S.t; S.skin = null; sfx("UiToggle"); rebuild("flip"); }
  else if (role === "preview") openTry();
  else if (role === "source") { const k = curSkin(); sfx("UiClick"); toast(k.card === "BUNDLE" ? "Opens the bundle card: TEST BUNDLE" : `Drops from the ${crateName(k)}`, "gold"); }
  else if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); }
  else if (role === "gems") { sfx("UiClick"); toast("Gems - coming soon", ""); }
}
function landPurchase() {
  const it = byId[S.buyingId];
  if (S.failNext) { S.failNext = false; S.buyingId = null; S.shakeAt = S.t; sfx("UiError"); toast(REFUSED, "red"); return; }   // the server said no: nothing changes
  sfx("CoinPickup");
  S.owned.add(it.id); S.coinFrom = S.coins; S.coins -= it.price; S.coinAt = S.t; S.unlockAt[it.id] = S.t;
  S.buyingId = null;
  for (let i = 0; i < 8; i++) S.fx.push({ k: "coin", at: S.t + i * 0.05, id: it.id });
  toast("Pick it in your loadout when you join a match", "");
  toast(`${it.name} unlocked! Get 10 kills with it for its first passive`, "gold");
}
// the equipped passives' effect on the numbers (LoadoutModel applies PassiveConfig mods): { stat: { KEY: [value, segments] }, more: [[from, to]] }
function pasFx(it) {
  const out = { stat: {}, more: [] };
  if (!it || S.mode === "skins") return out;
  for (const pid of S.pasEq[it.id] || []) { const fx = PASSIVE_FX[it.id + "." + pid]; if (!fx) continue; Object.assign(out.stat, fx.stat || {}); out.more.push(...(fx.more || [])); }
  return out;
}
const pasMore = (it) => pasFx(it).more.reduce((txt, [a, b]) => txt.replace(a, `<span class="pv">${b}</span>`), it.more || "");
function togglePassive(i) {
  const it = curItem(), p = (PASSIVES[it.id] || [])[i]; if (!p) return;
  S.press["pas:" + i] = S.t; markSeen("Passive:" + it.id + "." + p.id);
  const kills = S.kills[it.id] || 0;
  if (kills < LEVELS[i]) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast(`${p.name} unlocks at ${LEVELS[i]} kills with this gun`, ""); return; }
  const eq = S.pasEq[it.id] || (S.pasEq[it.id] = []), at = eq.indexOf(p.id);
  if (at >= 0) { eq.splice(at, 1); S.pasAt[it.id + "." + p.id] = { on: false, at: S.t }; sfx("UiBack"); toast(`${p.name} off: ${p.detail}`, "green"); return; }
  if (eq.length >= PASSIVE_SLOTS) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast("Two passives at a time: turn one off first", "red"); return; }
  eq.push(p.id); S.pasAt[it.id + "." + p.id] = { on: true, at: S.t }; sfx("UiConfirm"); toast(`${p.name} on: ${p.detail}`, "green");
}
function openTry() { if (S.tryOn) return; S.tryOn = true; S.tryAt = S.t; S.fires = []; sfx("UiSplatIn"); }
function closeTry() { if (!S.tryOn) return; S.press.tryback = S.t; S.tryOn = false; S.tryOutAt = S.t; sfx("UiSplatClear"); }
function toast(text, kind) { S.toasts.unshift({ text, kind, at: S.t }); if (S.toasts.length > 4) S.toasts.pop(); }
function openScreen() { if (S.open) return; S.open = true; S.panelAt = S.t; S.openAt = S.t + 0.6; S.closing = false; S.press.lobbybtn = S.t; sfx("UiOpen"); S.cards.forEach((c) => c.e.remove()); S.cards.clear(); S.tab = "Primary"; S.mode = "items"; S.search = ""; rebuild("open"); setSel(S.equip.Primary, true); S.selAt = -10; }
function closeScreen() { if (!S.open || S.closing) return; S.closing = true; S.closeAt = S.t; S.press.close = S.t; closeDD(); sfx("UiClose"); }
function handleBack() {
  if (S.tryOn) { closeTry(); return; }
  if (S.dd) { closeDD(); sfx("UiBack"); return; }
  if (S.info) { S.info = false; S.infoAt = S.t; sfx("UiBack"); return; }
  if (S.focus || S.search) { S.search = ""; S.focus = false; S.searchAt = S.t; sfx("UiBack"); rebuild("move"); return; }
  if (S.mode === "skins") { press("weapons"); return; }
  closeScreen();
}

// ---------------------------------------------------------------- input
const inR = (x, y, rx, ry, rw, rh) => x >= rx && x <= rx + rw && y >= ry && y <= ry + rh;
function hit(x, y) {
  if (S.tryOn) return inR(x, y, 80, 965, 300, 85) ? { k: "tryback" } : { k: "tryfire" };
  if (!S.open) return inR(x, y, 532, 940, 160, 120) ? { k: "lobbybtn" } : null;
  if (S.closing) return null;
  const dd = S.dd === "rarity" ? ddRar : S.dd === "owned" ? ddOwn : null;
  if (dd) { const opts = S.dd === "rarity" ? RAR_OPTS : OWN_OPTS; const x0 = S.dd === "rarity" ? 117 : 369; for (let i = 0; i < opts.length; i++) if (inR(x, y, x0 + 4, 275 + i * 31, 127, 24)) return { k: "opt", which: S.dd, v: opts[i] }; }
  const pd = PHONE ? 1 : 0;   // touch pads: ✕, + and ⓘ grow to about 44 pt where nothing else is
  if (inR(x, y, 1731 - 10 * pd, 83 - 30 * pd, 161 + 20 * pd, 51 + 60 * pd)) return { k: "close" };
  if (inR(x, y, 1387 - 14 * pd, 88 - 34 * pd, 42 + 28 * pd, 42 + 70 * pd)) return { k: "add", which: "coin" };
  if (inR(x, y, 1659 - 14 * pd, 89 - 34 * pd, 41 + 28 * pd, 41 + 70 * pd)) return { k: "add", which: "gem" };
  for (let i = 0; i < 4; i++) if (inR(x, y, TAB_X[i], TAB_Y, TAB_W, TAB_H)) return { k: "tab", key: TABS[i].key };
  if (inR(x, y, 38, 225, 227, 44)) return { k: "dd", which: "rarity" };
  if (inR(x, y, 282, 225, 225, 44)) return { k: "dd", which: "owned" };
  if (inR(x, y, 524, 225, 266, 44)) return { k: "search" };
  if (pasShown()) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X + i * 50 - 5 * pd, PAS_Y - 26 * pd, 40 + 10 * pd, 40 + 52 * pd)) return { k: "pas", i };
  if (inR(x, y, 1840 - 20 * pd, 870 - 30 * pd, 45 + 40 * pd, 49 + 40 * pd)) return { k: "info" };
  const bs = buttonsNow();
  for (let i = 0; i < bs.length; i++) if (inR(x, y, BTN_X[i], BTN_Y, 266, 49)) return { k: "btn", role: bs[i].role };
  const sv = scrollNow();
  if (y >= GRID_TOP && y <= GRID_BOT) for (const key of S.order) { const c = S.cards.get(key); if (c && inR(x, y, c.x, c.y - sv, CARD, CARD)) return { k: "card", key }; }
  return null;
}
function pointerMove(x, y) {
  if (S.pad && !S.demo) { S.pad = false; }
  S.px = x; S.py = y;
  const h = PHONE ? null : hit(x, y), was = S.hover;   // a phone has no hover: taps only (PLAN §8)
  S.hover = h ? h.k + ":" + (h.k === "opt" ? h.which + ":" + h.v : h.key || h.role || h.which || (h.i ?? "")) : null;
  if (S.hover !== was && h && (h.k === "btn" || h.k === "tab" || h.k === "pas")) sfx("UiHover");
  if (h && h.k === "pas") { const it = curItem(), p = it && (PASSIVES[it.id] || [])[h.i]; if (p) markSeen("Passive:" + it.id + "." + p.id); }
}
function pointerDown(x, y) {
  const h = hit(x, y);
  if (S.dd && (!h || (h.k !== "opt" && h.k !== "dd"))) closeDD();
  if (!h) { S.focus = false; S.tipTap = null; return; }
  if (h.k !== "search") S.focus = false;
  if (h.k !== "pas") S.tipTap = null;
  popFor(h, x, y);
  if (h.k === "lobbybtn") openScreen();
  else if (h.k === "close") closeScreen();
  else if (h.k === "add") { S.press["add:" + h.which] = S.t; sfx("UiClick"); toast(h.which === "coin" ? "Buying coins - coming soon" : "Gems - coming soon", ""); }
  else if (h.k === "tab") setTab(h.key);
  else if (h.k === "dd") openDD(h.which);
  else if (h.k === "opt") pickOpt(h.which, h.v);
  else if (h.k === "search") { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }
  else if (h.k === "btn") press(h.role);
  else if (h.k === "card") { if (S.mode === "skins") { setSel(h.key, false, true); if (!wearSkin(h.key)) sfx("UiClick"); } else setSel(h.key); }
  else if (h.k === "pas") { if (PHONE && S.tipTap !== h.i) { S.tipTap = h.i; S.tipAt = S.t; sfx("UiHover"); return; } togglePassive(h.i); }   // touch: the first tap shows the tooltip
  else if (h.k === "info") { S.info = !S.info; S.infoAt = S.t; S.press.info = S.t; sfx("UiToggle"); }
  else if (h.k === "tryback") closeTry();
  else if (h.k === "tryfire") S.fires.push(S.t);
}
function keyDown(key) {
  if (key.startsWith("Pad")) { padKey(key); return; }
  if (S.focus && key.length === 1) { S.search += key; S.searchAt = S.t; rebuild("move"); return; }
  if (S.focus && key === "Backspace") { S.search = S.search.slice(0, -1); S.searchAt = S.t; rebuild("move"); if (!S.search) setTab(S.tab); return; }
  if (key === "Escape" || key === "Back" || key === "Backspace") { handleBack(); return; }
  if (key === "/") { if (S.open && !S.tryOn) { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); } return; }
  if (key === "q" || key === "Q" || key === "e" || key === "E") { const i = TABS.findIndex((t) => t.key === S.tab); setTab(TABS[(i + (key.toLowerCase() === "e" ? 1 : 3)) % 4].key); return; }
  if (key === "Tab") { const i = TABS.findIndex((t) => t.key === S.tab); setTab(TABS[(i + 1) % 4].key); return; }
  if (key === "ArrowDown" || key === "ArrowUp") { const i = S.order.indexOf(S.mode === "skins" ? S.skin : S.sel); const j = clamp(i + (key === "ArrowDown" ? 4 : -4), 0, S.order.length - 1); if (S.order[j]) setSel(S.order[j]); return; }
  if (key === "ArrowRight" || key === "ArrowLeft") { const i = S.order.indexOf(S.mode === "skins" ? S.skin : S.sel); const j = clamp(i + (key === "ArrowRight" ? 1 : -1), 0, S.order.length - 1); if (S.order[j]) setSel(S.order[j]); return; }
  if (key === "Enter") { if (S.mode === "skins" && S.skin && wearSkin(S.skin)) return; const b = buttonsNow()[0]; if (b && !b.off) press(b.role); }
}

// console / gamepad: D-pad moves a focus ring; A presses, B goes back, LB / RB switch tabs, X equips, Y previews
const ROW_F = ["dd:rarity", "dd:owned", "search"];
function setPf(id) {
  if (S.pf === id && S.pfAt > -5) return;
  S.pfFrom = S.pfRect; S.pf = id; S.pfAt = S.t;
  S.padTip = id.startsWith("pas:") ? +id.slice(4) : null;
  if (S.padTip != null) { const it = curItem(), p = it && (PASSIVES[it.id] || [])[S.padTip]; if (p) markSeen("Passive:" + it.id + "." + p.id); }
}
function padKey(k) {
  if (!S.pad) { S.pad = true; S.padAt = S.t; }
  if (k === "PadA" && S.open && !S.tryOn && !S.closing) { const R = pfRectOf(S.pf), h = pfHit(); if (R && h) popFor(h, R.x + R.w / 2, R.y + R.h / 2); }
  if (!S.open) { if (k === "PadA") openScreen(); return; }
  if (S.closing) return;
  if (S.tryOn) { if (k === "PadB") closeTry(); else if (k === "PadA" || k === "PadRT") S.fires.push(S.t); return; }
  const go = (id) => { setPf(id); sfx("UiHover"); };
  if (k === "PadB") {
    if (S.dd) { const w = S.dd; closeDD(); sfx("UiBack"); setPf("dd:" + w); return; }
    if (S.pf.startsWith("btn:") || S.pf.startsWith("pas:")) { setPf("card"); sfx("UiBack"); return; }
    handleBack(); if (S.pf !== "card" && !S.pf.startsWith("tab:") && !ROW_F.includes(S.pf)) setPf("card"); return;
  }
  if (k === "PadLB" || k === "PadRB") { const i = TABS.findIndex((x) => x.key === S.tab); setTab(TABS[(i + (k === "PadRB" ? 1 : 3)) % 4].key); setPf("card"); return; }
  if (k === "PadX") { const b = buttonsNow().find((x) => x.role === "skins" || x.role === "weapons"); if (b) { press(b.role); setPf("card"); } else sfx("UiError"); return; }
  if (k === "PadY") { if (buttonsNow().some((x) => x.role === "preview")) press("preview"); return; }
  if (S.dd) {   // an open dropdown: up / down along the options, A picks
    const opts = S.dd === "rarity" ? RAR_OPTS : OWN_OPTS, cur = opts.indexOf(S.dd === "rarity" ? S.rar : S.own);
    const i = clamp(S.ddFocus ?? cur, 0, opts.length - 1);
    if (k === "PadDown" || k === "PadUp") { S.ddFocus = clamp(i + (k === "PadDown" ? 1 : -1), 0, opts.length - 1); go("opt:" + S.ddFocus); }
    else if (k === "PadA") { const w = S.dd; pickOpt(w, opts[i]); S.ddFocus = null; setPf("dd:" + w); }
    return;
  }
  const f = S.pf, nb = buttonsNow().length;
  if (f === "card") {
    const i = Math.max(0, S.order.indexOf(S.mode === "skins" ? S.skin : S.sel)), col = i % 4;
    if (k === "PadLeft") { if (col > 0) setSel(S.order[i - 1]); }
    else if (k === "PadRight") { if (col < 3 && i + 1 < S.order.length) setSel(S.order[i + 1]); else go("btn:0"); }
    else if (k === "PadUp") { if (i >= 4) setSel(S.order[i - 4]); else go(col < 2 ? "dd:rarity" : col < 3 ? "dd:owned" : "search"); }
    else if (k === "PadDown") { if (i + 4 < S.order.length) setSel(S.order[i + 4]); else if (Math.floor((S.order.length - 1) / 4) > Math.floor(i / 4)) setSel(S.order[S.order.length - 1]); }
    else if (k === "PadA") { if (!(S.mode === "skins" && wearSkin(S.skin))) go("btn:0"); }
  } else if (f.startsWith("btn:")) {
    const i = Math.min(+f.slice(4), nb - 1);
    if (k === "PadLeft") go(i > 0 ? "btn:" + (i - 1) : "card");
    else if (k === "PadRight") { if (i + 1 < nb) go("btn:" + (i + 1)); }
    else if (k === "PadUp") go(pasShown() ? "pas:0" : "card");
    else if (k === "PadA") { const b = buttonsNow()[i]; if (b) { press(b.role); if (b.role === "skins" || b.role === "weapons") setPf("card"); } }
  } else if (f.startsWith("pas:")) {
    const i = +f.slice(4);
    if (k === "PadLeft") go(i > 0 ? "pas:" + (i - 1) : "card");
    else if (k === "PadRight") { if (i < 2) go("pas:" + (i + 1)); }
    else if (k === "PadDown") go("btn:0");
    else if (k === "PadA") togglePassive(i);
  } else if (f.startsWith("tab:")) {
    const i = +f.slice(4);
    if (k === "PadLeft") { if (i > 0) go("tab:" + (i - 1)); }
    else if (k === "PadRight") { if (i < 3) go("tab:" + (i + 1)); }
    else if (k === "PadDown") go(i < 2 ? "dd:rarity" : i < 3 ? "dd:owned" : "search");
    else if (k === "PadA") { setTab(TABS[i].key); }
  } else if (ROW_F.includes(f)) {
    const i = ROW_F.indexOf(f);
    if (k === "PadLeft") { if (i > 0) go(ROW_F[i - 1]); }
    else if (k === "PadRight") { if (i < 2) go(ROW_F[i + 1]); }
    else if (k === "PadUp") go("tab:" + [0, 2, 3][i]);
    else if (k === "PadDown") go("card");
    else if (k === "PadA") {
      if (f === "search") { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }   // the console's own keyboard opens here
      else { const w = f.slice(3); openDD(w); S.ddFocus = null; setPf("opt:" + (w === "rarity" ? RAR_OPTS.indexOf(S.rar) : OWN_OPTS.indexOf(S.own))); }
    }
  }
}
function pfRectOf(id) {
  if (id === "card") { const c = S.cards.get(S.mode === "skins" ? S.skin : S.sel); return c ? { x: c.cx, y: c.cy - scrollNow(), w: CARD, h: CARD, r: 6 } : null; }
  if (id.startsWith("btn:")) { const i = Math.min(+id.slice(4), buttonsNow().length - 1); return { x: BTN_X[i], y: BTN_Y, w: 266, h: 49, r: 5 }; }
  if (id.startsWith("pas:")) { const i = +id.slice(4); return { x: PAS_X + i * 50, y: PAS_Y, w: 40, h: 40, r: 26 }; }
  if (id.startsWith("tab:")) { const i = +id.slice(4); return { x: TAB_X[i], y: TAB_Y, w: TAB_W, h: TAB_H, r: 6 }; }
  if (id.startsWith("opt:")) { const i = +id.slice(4), x0 = S.dd === "owned" || (!S.dd && S.ddWas === "owned") ? 369 : 117; return { x: x0 + 4, y: 275 + i * 31, w: 127, h: 24, r: 4 }; }
  return { "dd:rarity": { x: 38, y: 225, w: 227, h: 44, r: 6 }, "dd:owned": { x: 282, y: 225, w: 225, h: 44, r: 6 }, search: { x: 524, y: 225, w: 266, h: 44, r: 6 } }[id] || null;
}
function renderPad(t, a, CL) {
  const on = S.pad && S.open && !S.tryOn, R = on ? pfRectOf(S.pf) : null;
  setD(fringE, !!R);
  if (R) {
    const F = S.pfFrom || R, u = outBack(seg(t, S.pfAt, 0.22), 1.6);
    const x = lerp(F.x, R.x, u), y = lerp(F.y, R.y, u), w = lerp(F.w, R.w, u), h = lerp(F.h, R.h, u);
    const pulse = 3 * Math.sin(t * 6);
    Object.assign(fringE.style, { left: f3(x - 7 - pulse / 2) + "px", top: f3(y - 7 - pulse / 2) + "px", width: f3(w + 14 + pulse) + "px", height: f3(h + 14 + pulse) + "px", borderRadius: (R.r + 6) + "px" });
    setO(fringE, seg(t, S.padAt, 0.2) * (1 - CL(0.15)));
    S.pfRect = R;
  }
  const pu = S.pad && S.open ? outBack(seg(t, S.padAt, 0.35), 1.8) : 0;
  setD(padBar, pu > 0.001); if (pu > 0.001) { setT(padBar, `translate(-50%, ${f3(-70 * (1 - pu) - 90 * CL(0.2))}px)`); setO(padBar, seg(t, S.padAt, 0.12)); }
}

// ---------------------------------------------------------------- button motion (PLAN §6): one language for every button
// hover (or pad focus) eases in over 0.16 s (outBack 2.2) and out over 0.14 s; a shine sweeps across once on hover-in
const hovU = (key) => { const h = S.hov[key]; if (!h) return 0; const age = S.t - h.at; return h.on ? outBack(seg(age, 0, 0.16), 2.2) : 1 - outCubic(seg(age, 0, 0.14)); };
const setShine = (sh, key, idle = null) => {
  const h = S.hov[key], ha = h && h.on ? S.t - h.at : 9;
  const u = ha < 0.5 ? seg(ha, 0.02, 0.45) : idle != null ? idle : 1;
  setT(sh, `translateX(${f3(lerp(-130, 260, inOutSine(u)))}%) skewX(-18deg)`);
};
const idleGlint = (period, phase, len = 0.6) => { const p = (((S.t + phase) % period) + period) % period; return p < len ? p / len : null; };
// what the pad's focus ring is on, as a hover key
function padHot() {
  const f = S.pf;
  if (f === "card") return "card:" + (S.mode === "skins" ? S.skin : S.sel);
  if (f.startsWith("btn:")) { const bs = buttonsNow(), b = bs[Math.min(+f.slice(4), bs.length - 1)]; return b ? "btn:" + b.role : null; }
  if (f.startsWith("tab:")) return "tab:" + TABS[+f.slice(4)].key;
  if (f.startsWith("pas:")) return "pas:" + f.slice(4);
  if (f.startsWith("opt:")) { const opts = S.dd === "rarity" ? RAR_OPTS : OWN_OPTS; return S.dd ? `opt:${S.dd}:${opts[+f.slice(4)]}` : null; }
  if (f === "search") return "search:";
  return f.startsWith("dd:") ? f : null;
}
function pfHit() {
  const f = S.pf;
  if (f === "card") return { k: "card", key: S.mode === "skins" ? S.skin : S.sel };
  if (f.startsWith("btn:")) { const bs = buttonsNow(), b = bs[Math.min(+f.slice(4), bs.length - 1)]; return b ? { k: "btn", role: b.role } : null; }
  if (f.startsWith("tab:")) return { k: "tab" };
  if (f.startsWith("pas:")) return { k: "pas", i: +f.slice(4) };
  if (f.startsWith("opt:") || f.startsWith("dd:") || f === "search") return { k: "dd" };
  return null;
}
// a price is your [Icon] + [Number] (Figma 1429:53-59); other labels are words in the same white outlined text
const btnHtml = (b) => b.icon ? `<img class="bic ${b.icon}" src="${ASSET(b.icon + ".png")}"><span class="bnum tx">${b.text}</span>`
  : b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text;
function stepMotion() {
  const t = S.t;
  // hover / pad focus clocks: whatever is under the pointer (or the pad's focus ring) eases in and out
  const hot = S.pad && S.open && !S.tryOn && !S.closing ? padHot() : S.hover;
  if (hot !== S.hot) { if (S.hot) S.hov[S.hot] = { on: false, at: t }; if (hot) S.hov[hot] = { on: true, at: t }; S.hot = hot; }
  if (!S.open) return;
  // the button row: a new set of buttons pops in; the same button with a new label rolls it
  const bs = buttonsNow(), sig = bs.map((b) => b.role + b.face).join(",");
  if (sig !== S.btnSig) { S.btnSig = sig; S.btnAt = t; }
  btnEls.forEach((B, i) => { const b = bs[i]; if (!b) return; const html = btnHtml(b); if (B.lr === b.role && B.html != null && B.html !== html) { B.old = B.html; B.rollAt = t; } B.lr = b.role; B.html = html; });
  // the passive tooltip opens on hover, pad focus or (phone) the first tap
  { const it = curItem(), pl = it ? PASSIVES[it.id] || [] : [];
    const ti = PHONE ? S.tipTap ?? -1 : S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1, tp = pasShown() && ti >= 0 ? pl[ti] : null;
    if (tp && S.tipFor !== it.id + ti) { S.tipFor = it.id + ti; S.tipAt = t; }
    if (!tp) S.tipFor = null; }
  // the dropdown highlight follows the hovered option
  for (const [w, dd] of [["rarity", ddRar], ["owned", ddOwn]]) {
    const opts = w === "rarity" ? RAR_OPTS : OWN_OPTS, hiI = S.dd === w && S.hot && S.hot.startsWith(`opt:${w}:`) ? opts.indexOf(S.hot.split(":")[2]) : -1;
    if (hiI !== dd.hiI) { dd.hiFrom = dd.hiY ?? 4 + Math.max(0, hiI) * 31; dd.hiI = hiI; dd.hiAt = t; }
  }
}
// a press splashes ink in the button's colour from where it was pressed: 7 drops fly out and fall, a ring spreads
function inkPop(x, y, color, n = 7) { S.pops.push({ x, y, c: Array.isArray(color) ? color : INK[color] || INK.white, at: S.t, n, seed: (x * 0.0131 + y * 0.0173 + S.pops.length * 1.7) % 6.28 }); }
function popFor(h, x, y) {
  let c = null, n = 7;
  if (h.k === "close" || h.k === "tryback") c = "red";
  else if (h.k === "add") { c = h.which === "coin" ? "gold" : "blue"; S.hopAt[h.which] = S.t; }
  else if (h.k === "tab" || h.k === "dd" || h.k === "opt" || h.k === "search") { c = "white"; n = 6; }
  else if (h.k === "info") c = "gold";
  else if (h.k === "lobbybtn") { c = "blue"; n = 9; }
  else if (h.k === "card") { const e = S.cards.get(h.key); c = e ? [RARITY[e.data.rar].ink, RARITY[e.data.rar].stroke] : "white"; }
  else if (h.k === "btn") {
    const b = buttonsNow().find((q) => q.role === h.role); if (!b || b.off) return;
    if (b.role === "buy" && (S.buyingId || S.coins < curItem().price)) return;   // short of coins: the shake says it
    c = b.face;
  } else if (h.k === "pas") { const it = curItem(); if (!it || (S.kills[it.id] || 0) < LEVELS[h.i] || (PHONE && S.tipTap !== h.i)) return;
    const eq = S.pasEq[it.id] || [], p = (PASSIVES[it.id] || [])[h.i]; if (p && !eq.includes(p.id) && eq.length >= PASSIVE_SLOTS) return; c = "gold"; }
  if (c) inkPop(x, y, c, n);
}

// ---------------------------------------------------------------- render helpers
const setT = (e, s) => { if (e.style.transform !== s) e.style.transform = s; };
const setO = (e, o) => { const v = f3(clamp(o, 0, 1)); if (e.style.opacity !== v) e.style.opacity = v; };
const setD = (e, on) => { const v = on ? "" : "none"; if (e.style.display !== v) e.style.display = v; };
const setTx = (e, s) => { if (e.textContent !== s) e.textContent = s; };
const setH = (e, s) => { if (e.innerHTML !== s) e.innerHTML = s; };
const setSrc = (e, n) => { const s = ASSET(n); if (e.getAttribute("src") !== s) e.setAttribute("src", s); };
const gate = (age) => (age >= 0 ? 1 : 0);

function render() {
  const t = S.t;
  stepMotion();
  const ca = S.closing ? t - S.closeAt : -1;       // closing age
  if (S.closing && ca > 0.62) { S.open = false; S.closing = false; S.catchAt = S.closeAt + 0.6; setD(scr, false); }
  const open = S.open;
  setD(lobbyE, DEV.name === "off"); setD(lobbyBtn, true);
  const lh = hovU("lobbybtn:");
  const lb = punch(t - (S.press.lobbybtn ?? -10)) * punch(t - S.catchAt, 0.82, 1.1);   // the WEAPONS button catches the panel on close
  setT(lobbyBtn, `translateY(${f3(-4 * lh)}px) scale(${f3(lb * (1 + 0.06 * lh))})`);
  setShine(lobbySh, "lobbybtn:");
  const dimO = !open ? 0 : S.closing ? 1 - seg(ca, 0.3, 0.32) : S.panelAt < -5 ? 1 : seg(t - S.panelAt, 0, 0.3);
  setO(dimE, 0.5 * dimO); if (DEV.dim) setO(DEV.dim, 0.5 * dimO);
  renderDevice(t);
  if (!open) { setD(scr, false); renderFx(t); renderTry(t); renderToasts(t); renderDemo(t); return; }
  setD(scr, true);
  const a = t - S.openAt;                          // content age (-10 = already open); content starts 0.6 s after the click
  const CL = (d, delay = 0) => (ca < 0 ? 0 : outCubic(seg(ca, delay, d)));  // 0 → 1 while closing

  // ---- the panel: grows out of the WEAPONS button as a goo blob (x and y on different clocks = the stretch), lands with
  // a jelly wobble and a white flash on its edge; on close it swells, then shrinks back into the button
  {
    const pa = S.panelAt < -5 ? 9 : t - S.panelAt;
    let ux, uy, jelly, flash, wob = 0;
    if (ca >= 0) { ux = 1 - inBack(seg(ca, 0.24, 0.34), 1.6); uy = 1 - inBack(seg(ca, 0.26, 0.34), 2.2); jelly = seg(ca, 0.34, 0.2); flash = seg(ca, 0.18, 0.1); }
    else { ux = outBack(seg(pa, 0.04, 0.52), 1.25); uy = outBack(seg(pa, 0.02, 0.58), 1.6); jelly = 1 - seg(pa, 0.16, 0.34); flash = 1 - seg(pa, 0.58, 0.45); wob = wobble(pa - 0.58, 0.016, 0.7, 2.4); }
    const B = LOBBY_BTN, sx = lerp(B.w / 1920, 1, ux), sy = lerp(B.h / 1080, 1, uy), x = lerp(B.x, 0, ux), y = lerp(B.y, 0, uy);
    setT(panelE, `translate(960px, 540px) scale(${f3(1 + wob)}, ${f3(1 - wob)}) translate(-960px, -540px) translate(${f3(x)}px, ${f3(y)}px) scale(${f3(sx)}, ${f3(sy)})`);
    const rv = lerp(22, 50, clamp(Math.min(ux, uy), 0, 1)), rr = `${f3(rv / Math.max(0.02, sx))}px / ${f3(rv / Math.max(0.02, sy))}px`;
    panelE.style.borderRadius = rr; edgeE.style.borderRadius = rr;
    setO(jellyE, jelly); edgeE.style.borderColor = mixHex("#bfbfbf", "#ffffff", flash);
  }

  // ---- header
  const hdr = (d) => (a < -5 ? 1 : outBack(seg(a, d, 0.42), 2));
  const titleT = `translateY(${f3(-120 * (1 - hdr(0.3)) - 160 * CL(0.3))}px) rotate(${f3(-6 * (1 - hdr(0.3)))}deg)`;
  setT(titleE, titleT); setO(titleE, (a < -5 ? 1 : seg(a, 0.3, 0.1)) * (1 - CL(0.25)));
  { const ts = ((t - (a < -5 ? -3 : S.openAt + 0.75)) % 7 + 7) % 7; setT(titleShine, titleT); setO(titleShine, ts < 0.9 && a > 0.7 - (a < -5 ? 99 : 0) ? 1 - CL(0.2) : 0); titleShine.style.backgroundPositionX = f3(lerp(110, -10, inOutSine(clamp(ts / 0.9, 0, 1)))) + "%"; }
  const xh = hovU("close:");
  setT(closeE, `translateY(${f3(-2 * xh)}px) scale(${f3(Math.max(0, hdr(0.5)) * punch(t - (S.press.close ?? -10)) * (1 + 0.05 * xh) * (1 - CL(0.2)))})`);
  setT(closeX, `rotate(${f3(90 * xh)}deg)`); setShine(closeSh, "close:");
  const curIn = (d) => (a < -5 ? 1 : outCubic(seg(a, d, 0.36)));
  setT(coinE.c, `translateX(${f3(300 * (1 - curIn(0.38)) + 900 * CL(0.3))}px)`); setO(coinE.c, (a < -5 ? 1 : seg(a, 0.38, 0.12)) * (1 - CL(0.25)));
  setT(gemE.c, `translateX(${f3(300 * (1 - curIn(0.44)) + 900 * CL(0.3, 0.04))}px)`); setO(gemE.c, (a < -5 ? 1 : seg(a, 0.44, 0.12)) * (1 - CL(0.25, 0.04)));
  const coinShown = S.coinAt > -5 ? lerp(S.coinFrom, S.coins, outCubic(seg(t, S.coinAt + 0.45, 0.8))) : a < -5 ? S.coins : S.coins * outCubic(seg(a, 0.5, 0.8));
  setTx(coinE.n, fmtN(coinShown)); setTx(gemE.n, "0");
  const fa = t - S.failAt; setO(coinE.flash, fa < 0.9 ? (Math.floor(fa * 8) % 2 ? 0.9 : 0.25) : 0);
  setT(coinE.n, `translateX(${f3(fa < 0.45 ? Math.sin(fa * 60) * 7 * (1 - fa / 0.45) : 0)}px)`);
  for (const [k, cur, ph] of [["coin", coinE, 0], ["gem", gemE, 3]]) {
    const hk = "add:" + k, h = hovU(hk);
    setT(cur.m, `scale(${f3(punch(t - (S.press[hk] ?? -10), 0.8, 1.15) * (1 + 0.12 * h))})`);
    setT(cur.plus, `rotate(${f3(90 * h)}deg)`);
    setShine(cur.sh, hk, idleGlint(6, ph));   // a glint every 6 s, coins and gems 3 s apart
    const hp = t - (S.hopAt[k] ?? -10);   // a press: the coin / gem hops and lands with a squash
    const hy = hp < 0.36 ? -30 * Math.sin(Math.PI * hp / 0.36) : 0, sq = hp >= 0.36 && hp < 0.54 ? 1 + 0.2 * Math.sin(Math.PI * (hp - 0.36) / 0.18) : 1;
    setT(cur.ic, `translateY(${f3(hy)}px) rotate(${cur.rot}deg) scale(${f3(sq)}, ${f3(2 - sq)})`);
  }

  // ---- tabs: drop in like a list; the white pill gloops between tabs
  let pillL = 0, pillR = 0;
  {
    const i0 = TABS.findIndex((x) => x.key === S.prevTab), i1 = TABS.findIndex((x) => x.key === S.tab);
    const age = t - S.tabAt;
    const L0 = TAB_X[i0] + 6, R0 = TAB_X[i0] + TAB_W - 6, L1 = TAB_X[i1] + 6, R1 = TAB_X[i1] + TAB_W - 6;
    const lead = outBack(seg(age, 0, 0.24), 1.6), trail = outCubic(seg(age, 0.07, 0.3));
    const right = i1 >= i0;
    const Lx = lerp(L0, L1, right ? trail : lead), Rx = lerp(R0, R1, right ? lead : trail);
    const squish = 1 - 0.18 * Math.sin(Math.PI * seg(age, 0, 0.34));
    pillL = Lx; pillR = Rx;
    pillE.style.left = f3(Lx) + "px"; pillE.style.width = f3(Rx - Lx) + "px";
    setT(pillE, `scaleY(${f3(squish)}) translateY(${f3(-300 * CL(0.25))}px)`);
    setO(pillE, (S.search || S.mode === "skins" ? 0.25 : 1) * seg(a, 0.85, 0.15));
  }

  TABS.forEach((tb, i) => {
    const e = tabEls[i];
    const u = a < -5 ? 1 : outBack(seg(a, 0.55 + 0.05 * i, 0.34), 2.2);
    const p = punch(t - (S.press["tab:" + tb.key] ?? -10));
    const th = hovU("tab:" + tb.key);
    const tf = `translateY(${f3(-40 * (1 - u) - 300 * CL(0.25, 0.03 * i) - 3 * th)}px) scale(${f3(p * (1 + 0.03 * th))})`;
    setShine(e.sh, "tab:" + tb.key);
    setT(e.b, tf); setT(e.top, tf); setO(e.b, seg(a, 0.55 + 0.05 * i, 0.1)); setO(e.top, seg(a, 0.55 + 0.05 * i, 0.1));
    const eq = byId[S.equip[tb.key]];
    setSrc(e.ic, eqImg(eq)); e.ic.style.transform = `rotate(${f3((eq.ability ? 0 : -20) + 9 * th * Math.sin(t * 9))}deg)`;
    const pop = punch(t - (S.equipAt["tab:" + tb.key] ?? -10), 0.7, 1.35);
    e.ic.style.scale = f3(pop);
    // the label is dark where the white pill sits under it (it follows the pill as it slides)
    const cov = !S.search && S.mode === "items" ? clamp((Math.min(pillR, TAB_X[i] + TAB_W - 6) - Math.max(pillL, TAB_X[i] + 6)) / (TAB_W - 12), 0, 1) : 0;
    const g = Math.round(lerp(255, 17, ((q) => q * q * (3 - 2 * q))(clamp((cov - 0.35) / 0.3, 0, 1))));
    e.lb.style.color = `rgb(${g},${g},${g})`;
    const nd = ITEMS.some((it) => it.slot === tb.key && hasNew(it));
    setD(e.dot, nd); if (nd) setT(e.dot, `scale(${f3(1 + 0.12 * Math.sin(t * 5))})`);
  });
  // ---- filters + search: unfold
  [[rarF.b, 0.7, "dd:rarity"], [ownF.b, 0.76, "dd:owned"], [searchE, 0.82, "search:"]].forEach(([e, d, hk], i) => {
    const u = a < -5 ? 1 : outBack(seg(a, d, 0.32), 2);
    setT(e, `translateY(${f3(-30 * (1 - u) - 300 * CL(0.25, 0.03 * i) - 2 * hovU(hk))}px) scaleY(${f3(clamp(u, 0, 1.2))})`); setO(e, seg(a, d, 0.1));
  });
  for (const [w, f, v] of [["rarity", rarF, S.rar], ["owned", ownF, S.own]]) {
    const hk = "dd:" + w, h = hovU(hk), c = S.chev[w];
    const ang = !c ? 0 : lerp(c.open ? 0 : 180, c.open ? 180 : 0, outBack(seg(t, c.at, 0.32), 2.2));
    setT(f.ch, `translateY(${f3(2.5 * h * Math.abs(Math.sin(t * 7)))}px) rotate(${f3(ang)}deg)`);
    f.b.style.scale = f3(punch(t - (S.press[hk] ?? -10)) * (1 + 0.025 * h));
    setShine(f.sh, hk);
    // a pick rolls the value: the old one slides up and out, the new one comes up from below
    setTx(f.v, v); const r = S.vroll[w], ra = r ? t - r.at : 9;
    if (ra < 0.32) { setD(f.v2, true); setTx(f.v2, r.old); const ou = outCubic(seg(ra, 0, 0.16)); setT(f.v2, `translateY(${f3(-20 * ou)}px)`); setO(f.v2, 1 - ou); setT(f.v, `translateY(${f3(20 * (1 - outBack(seg(ra, 0.05, 0.25), 2)))}px)`); }
    else { setD(f.v2, false); setT(f.v, ""); }
  }
  setT(dividerE, `scaleX(${f3(a < -5 ? 1 : outCubic(seg(a, 0.85, 0.4)))})`); dividerE.style.transformOrigin = "0 50%"; setO(dividerE, 1 - CL(0.2));
  const q = S.search;
  setTx(searchV, q || "Search..."); searchV.classList.toggle("q", !!q);
  const qw = q ? q.length * 8.6 : 0; caretE.style.left = 10 + qw + "px";
  setO(caretE, S.focus && Math.floor((t - S.searchAt) * 2) % 2 === 0 ? 1 : 0);
  setTx(searchCnt, q ? `${S.order.length} found` : "");
  const sh2 = hovU("search:"), ffa = t - S.focusAt, ka = t - S.searchAt;
  setO(ringE2, S.focus ? seg(ffa, 0, 0.12) : 0); setT(ringE2, `scale(${f3(S.focus ? lerp(1.08, 1, outBack(seg(ffa, 0, 0.24), 2)) : 1)})`);   // the ring draws in
  setT(searchMag, `rotate(${f3(-14 * sh2 + (S.focus && ffa < 0.5 ? 10 * Math.sin(ffa * 26) * (1 - ffa / 0.5) : 0))}deg)`);   // the magnifier tilts, then looks around
  searchV.style.scale = f3(S.focus && q ? punch(ka, 0.95, 1.06) : 1);   // each letter pops
  searchE.style.scale = f3(punch(t - (S.press.search ?? -10)) * (1 + 0.02 * sh2));
  setShine(searchSh, "search:");

  renderCards(t, a, CL);
  renderDetails(t, a, CL);
  renderDropdowns(t);
  renderFx(t);
  renderPad(t, a, CL);
  renderTry(t);
  renderToasts(t);
  renderDemo(t);
}

function renderCards(t, a, CL) {
  // selection frame: gloops from the old card to the new one
  const selKey = S.mode === "skins" ? S.skin : S.sel;
  const sc = S.cards.get(selKey);
  const sv = scrollNow(), mx = maxScroll();
  setO(sbarE, mx > 0 ? seg(a < -5 ? 9 : a, 1.4, 0.3) * (1 - CL(0.2)) : 0);
  if (mx > 0) { const vis = GRID_BOT - ROW0, th = Math.max(60, 690 * vis / (vis + mx)); sthumbE.style.height = f3(th) + "px"; sthumbE.style.top = f3((690 - th) * clamp(sv / mx, 0, 1)) + "px"; }
  for (const [key, c] of S.cards) {
    const e = c.data;
    // position: slides (FLIP) when the filters re-sort
    const mu = c.moveAt > -5 ? outCubic(seg(t, c.moveAt, 0.32)) : 1;
    c.cx = lerp(c.fromX, c.x, mu); c.cy = lerp(c.fromY, c.y, mu);
    let sx = 1, sy = 1, dy = 0, op = 1, rot = 0;
    const born = t - c.bornAt;
    if (born < 0) op = 0;
    else if (c.how === "flip") { const u = seg(born, 0, 0.16); sx = outBack(u, 2); }
    else {
      const u = seg(born, 0, 0.3); dy = -70 * (1 - outCubic(u)); op = seg(born, 0, 0.1);
      const l = seg(born, 0.24, 0.28); sx = 1 + 0.12 * Math.sin(Math.PI * l) * (1 - l); sy = 1 - 0.14 * Math.sin(Math.PI * l) * (1 - l);
    }
    if (c.dieAt >= 0) {
      const d = t - c.dieAt;
      if (d >= 0) {
        if (S.mode === "skins" || c.how === "flip" || (t - S.modeAt) < 0.3) { const u = seg(d, 0, 0.14); sx *= 1 - u; }
        else { const u = outCubic(seg(d, 0, 0.26)); sy *= 1 - u; sx *= 1 + 0.3 * u; op *= 1 - seg(d, 0.12, 0.14); }
        if (d > 0.4) { c.e.remove(); S.cards.delete(key); continue; }
      }
    }
    const closeA = CL(0.25, 0.02 * Math.min(c.idx || 0, 6)); dy += 400 * closeA; op *= 1 - closeA;
    const hov = hovU("card:" + key);
    rot += S.pad ? 0 : hov * clamp((S.px - (c.cx + 87.5)) / 87.5, -1, 1) * 3;   // leans toward the pointer (±3°)
    setShine(c.sh, "card:" + key);
    const p = punch(t - (S.press["card:" + key] ?? -10), 0.9, 1.07);
    const isSel = key === selKey;
    const selU = isSel ? outBack(seg(t, S.selAt, 0.3)) : 0;
    const inner = isSel ? lerp(1, 0.93, clamp(selU, 0, 1.1)) : 1;
    c.e.style.left = f3(c.cx) + "px"; c.e.style.top = f3(c.cy - 300 - sv) + "px";
    setT(c.e, `translateY(${f3(dy - hov * 5)}px) scale(${f3(sx * p * (1 + hov * 0.04))}, ${f3(sy * p * (1 + hov * 0.04))}) rotate(${f3(rot)}deg)`);
    c.e.style.transformOrigin = c.dieAt >= 0 && c.how !== "flip" ? "50% 100%" : "50% 50%";
    setO(c.e, op);
    setT(c.art, `scale(${f3(inner)})`);
    // states
    const it = e.item;
    const own = e.skin ? S.skinOwned.has(e.skin.id) : isOwned(it);
    const ua = e.skin ? -10 : (S.unlockAt[it.id] ?? -10);
    const drain = ua > -5 ? outCubic(seg(t, ua, 0.5)) : own ? 1 : 0;   // the dark ink drains down when bought
    const lockedLook = !own || drain < 1;
    setD(c.dim, lockedLook && !(it.soon && !e.skin)); c.dim.style.clipPath = `inset(${f3(drain * 100)}% 0 0 0)`;
    setD(c.lock, lockedLook && !it.soon);
    if (ua > -5 && t - ua < 1.2) { const u = seg(t, ua, 0.8); setT(c.lock, `translate(${f3(40 * u)}px, ${f3(-60 * Math.sin(Math.PI * Math.min(u, 0.5)) + 400 * u * u)}px) rotate(${f3(220 * u)}deg)`); setO(c.lock, 1 - seg(t, ua + 0.5, 0.3)); }
    else { setT(c.lock, ""); setO(c.lock, 1); }
    setD(c.price, !own && !it.soon);
    if (!own && !it.soon) setH(c.price, e.skin ? e.skin.card : `<img src="${ASSET("coin_small.png")}">${fmtN(it.price)}`);
    c.price.style.fontSize = e.skin ? "17px" : "20px";
    setD(c.soon, !!it.soon && !e.skin);
    c.gun.style.opacity = it.soon && !e.skin ? 0.45 : 1;
    const lv = !e.skin && own && !it.ability && !it.soon ? levelOf(it.id) : null;
    setD(c.lvl, !!lv); if (lv) setH(c.lvl, `${lv.lv === 4 ? "MAX" : lv.lv}<small>Lvl</small>`);
    const eqd = e.skin ? slotSkinOf(it) === e.skin.id : S.equip[slotOf(it)] === it.id;   // a skin: worn · a weapon: in your loadout
    setD(c.tick, eqd);
    const ea = t - (S.equipAt[e.skin ? "skin:" + e.skin.id : it.id] ?? -10);
    setT(c.tick, `scale(${f3(ea < 0.5 ? lerp(2.2, 1, outBack(seg(ea, 0, 0.3), 2.6)) : 1)})`);
    setD(c.chip, !!e.other); if (e.other) setTx(c.chip, it.slot === "Ability" ? "ABILITY" : it.slot.toUpperCase());
    if (!e.skin) setSrc(c.gun, eqImg(it));
    // NEW: a skin you just got (pink tag; it pops off once looked at) · a dot on a weapon with something new inside
    const nk = e.skin ? "Skin:" + e.skin.id : null, nwOn = e.skin ? isNewSkin(e.skin) : false, nwAge = nk && S.seenAt[nk] != null ? t - S.seenAt[nk] : -1;
    setD(c.nw, nwOn || (nwAge >= 0 && nwAge < 0.35));
    setT(c.nw, nwOn ? `rotate(8deg) scale(${f3(1 + 0.08 * Math.sin(t * 6))})` : `rotate(${f3(8 + 40 * seg(nwAge, 0, 0.35))}deg) scale(${f3(1 + 0.6 * seg(nwAge, 0, 0.35))})`); setO(c.nw, nwOn ? 1 : 1 - seg(nwAge, 0.05, 0.3));
    setD(c.dot, !e.skin && hasNew(it));
    // ink splat ring on select / unlock / equip
    const sa = Math.max(isSel ? t - S.selAt : -1, ua > -5 ? (t - ua) * 0.7 : -1, ea < 0.6 ? ea : -1);
    if (sa >= 0 && sa < 0.55) { setD(c.splat, true); setT(c.splat, `scale(${f3(0.5 + 0.75 * outCubic(sa / 0.55))}) rotate(${f3(sa * 40)}deg)`); setO(c.splat, 0.75 * (1 - sa / 0.55)); }
    else setD(c.splat, false);
    c.e.style.zIndex = isSel ? 3 : hov > 0.01 ? 2 : 1;
  }
  // the white frame
  if (sc && sc.dieAt < 0) {
    const pc = S.prevFramePos || { x: sc.cx, y: sc.cy };
    const age = t - S.selAt;
    const u = age < -5 ? 1 : outBack(seg(age, 0, 0.3), 1.4);
    const x = lerp(pc.x, sc.cx, u), y = lerp(pc.y, sc.cy, u);
    const v = Math.hypot(sc.cx - pc.x, sc.cy - pc.y) * Math.sin(Math.PI * seg(age, 0, 0.3));
    const stretch = clamp(v / 900, 0, 0.35);
    const horiz = Math.abs(sc.cx - pc.x) >= Math.abs(sc.cy - pc.y);
    selFrame.style.left = f3(x) + "px"; selFrame.style.top = f3(y - 300 - sv) + "px";
    const bornU = t - sc.bornAt < 0 ? 0 : 1;
    const sScale = sc.e.style.transform; // ride the card's own drop / press
    setT(selFrame, `${sScale.replace(/rotate\([^)]*\)/, "")} scale(${f3(horiz ? 1 + stretch : 1 - stretch * 0.5)}, ${f3(horiz ? 1 - stretch * 0.5 : 1 + stretch)})`);
    setO(selFrame, bornU * +(sc.e.style.opacity || 1)); selFrame.style.zIndex = 2;
    if (age >= 0.3 || age < -5) S.prevFramePos = { x: sc.cx, y: sc.cy };
  } else setO(selFrame, 0);
  setD(emptyE, S.order.length === 0); if (!S.order.length) setTx(emptyE, `Nothing matches "${S.search}"`);
}

function renderDetails(t, a, CL) {
  const it = curItem(); if (!it) return;
  const k = curSkin();
  const age = t - S.selAt;                         // selection swap age
  const D = (d) => (a < -5 ? 1 : outBack(seg(a, d, 0.36), 1.8));
  const swap = (delay) => (age < -5 || age > 0.6 ? null : age - delay);
  // name: old slides up, new drops in
  const nm = k && k.id !== "Default" ? `${it.name.toUpperCase()} · ${k.name.toUpperCase()}` : it.name.toUpperCase();
  {
    const s = swap(0); let y = 0, o = 1;
    if (s !== null) { if (s < 0.1) { y = -18 * s / 0.1; o = 1 - s / 0.1; } else { y = 26 * (1 - outBack(seg(s, 0.1, 0.32), 2)); o = seg(s, 0.1, 0.1); } }
    if (s === null || s >= 0.1) setTx(nameE, nm);
    const din = D(0.95);
    setT(nameE, `translateY(${f3(y - 50 * (1 - din) + 200 * CL(0.25))}px)`); setO(nameE, o * seg(a, 0.95, 0.1) * (1 - CL(0.2)));
    nameE.style.fontSize = nm.length > 16 ? "44px" : "53.8px"; nameE.style.top = nm.length > 16 ? "292px" : "286px";
  }
  // tags
  {
    const r = it.soon && !k ? { label: "SOON", tag: ["#a3a9b1", "#62686f"], stroke: "#33363b" } : RARITY[k && k.id !== "Default" ? k.rar : it.rar];
    const s = swap(0.05);
    setTx(tagTypeTx, k && k.id !== "Default" ? it.cls + " skin" : it.cls);
    if (tagTypeTx._w == null || tagTypeTx._for !== tagTypeTx.textContent) { tagTypeTx._for = tagTypeTx.textContent; tagTypeTx._w = tagTypeTx.offsetWidth; }
    const tw = Math.max(150, Math.ceil(tagTypeTx._w) + 30);
    tagType.style.width = tw + "px";
    const rw = Math.max(110, r.label.length * 16 + 34);
    tagRar.style.left = tw - 12 + "px"; tagRar.style.width = rw + "px";
    tagRar.style.background = `linear-gradient(90deg, ${r.tag[0]}, ${r.tag[1]})`;
    setTx(tagRarTx, r.label); tagRarTx.style.setProperty("--tc", r.stroke); tagRarTx.style.setProperty("--sc", r.stroke);
    const u = s === null ? 1 : outCubic(seg(s, 0, 0.26));
    setT(tagE, `translateX(${f3(-40 * (1 - u) - 80 * (1 - D(1.02)))}px)`); setO(tagE, (s === null ? 1 : seg(s, 0, 0.12)) * seg(a, 1.02, 0.1) * (1 - CL(0.2)));
  }
  // stats: rows drop like a list; the yellow segments fill one by one and re-count on a swap
  const prevIt = byId[S.prev];
  statEls.forEach((row, i) => {
    const st = it.stats[i];
    setD(row.r, !!st);
    if (!st) return;
    const ra = a < -5 ? 1 : outBack(seg(a, 1.08 + 0.07 * i, 0.3), 2);
    setT(row.r, `translateY(${f3(-30 * (1 - ra) + 200 * CL(0.25, 0.02 * i))}px)`); setO(row.r, seg(a, 1.08 + 0.07 * i, 0.1) * (1 - CL(0.2)));
    setSrc(row.ic, st.ic); setTx(row.lb, st.k);
    const before = prevIt && prevIt.stats[i] ? prevIt.stats[i].seg : 0;
    const s = swap(0.08 + i * 0.04);
    const fillAt = a < -5 ? -10 : S.openAt + 1.25 + i * 0.1;
    row.segs.forEach((sg, j) => {
      let on, pop = 0;
      if (s !== null && s < 0.5) { const n = lerp(before, st.seg, outCubic(seg(s, 0, 0.3))); on = j < Math.round(n); pop = Math.abs(j + 0.5 - n) < 0.6 ? 1 : 0; }
      else if (a >= 0 && t - fillAt < 0.4 + j * 0.06) { const sa = t - fillAt - j * 0.06; on = sa >= 0 && j < st.seg; pop = sa >= 0 && sa < 0.16 && j < st.seg ? 1 - sa / 0.16 : 0; }
      else on = j < (pasFx(it).stat[st.k] ? pasFx(it).stat[st.k][1] : st.seg);
      sg.classList.toggle("on", on);
      setT(sg, `scaleY(${f3(1 + pop * 0.8)})`);
    });
    const better = prevIt && prevIt.stats[i] && S.mode === "items" && prevIt.slot === it.slot && !it.soon && st.seg !== prevIt.stats[i].seg && s !== null;
    const fxv = pasFx(it).stat[st.k];
    setH(row.val, (fxv ? `<span class="pv">${fxv[0]}</span>` : st.v) + (better ? `<span class="d ${st.seg > prevIt.stats[i].seg ? "up" : "dn"}">${st.seg > prevIt.stats[i].seg ? "▲" : "▼"}</span>` : ""));
    setO(row.val, s === null ? 1 : seg(s, 0.1, 0.12));
  });
  // level (kills) + passives
  {
    const own = isOwned(it) && !it.soon && !it.ability;
    const lv = own ? levelOf(it.id) : null;
    if (!lv) S.lvlShown = false;
    setD(lvlE, !!lv || (!isOwned(it) && !it.ability));
    const u = a < -5 ? 1 : outBack(seg(a, 1.05, 0.34), 1.8);
    setT(lvlE, `translateY(${f3(-40 * (1 - u) - 200 * CL(0.25))}px)`); setO(lvlE, seg(a, 1.05, 0.1) * (1 - CL(0.2)));
    if (lv) { setTx(lvlTx, lv.txt); setTx(xpTx, lv.xp); }
    else { setTx(lvlTx, "Level 1"); setTx(xpTx, "BUY TO START"); }
    const frac = lv ? lv.frac : 0;
    const fu = S.selAt > -5 && age < 0.8 ? outCubic(seg(age, 0.15, 0.55)) : a < -5 ? 1 : outCubic(seg(a, 1.3, 0.6));
    const ua = S.unlockAt[it.id] ?? -10;
    lvlFill.style.width = f3(336 * frac * fu) + "px";
    lvlShine.style.left = f3(((t * 160) % 520) - 80) + "px";
    const pl = PASSIVES[it.id] || [], kills = S.kills[it.id] || 0, eqList = S.pasEq[it.id] || [];
    S.lvlShown = !!lv && pl.length === 3;
    pasEls.forEach((P, i) => {
      const p = pl[i]; setD(P.p, S.lvlShown); if (!S.lvlShown) return;
      const unlocked = kills >= LEVELS[i], on = eqList.includes(p.id), ch = S.pasAt[it.id + "." + p.id];
      const ca2 = ch ? t - ch.at : 9, fillU = ch && ca2 < 0.45 ? (ch.on ? outBack(seg(ca2, 0, 0.4), 1.6) : 1 - outCubic(seg(ca2, 0, 0.3))) : on ? 1 : 0;
      P.p.classList.toggle("locked", !unlocked); P.p.classList.toggle("on", on);
      P.fill.style.clipPath = `inset(${f3((1 - clamp(fillU, 0, 1)) * 100)}% 0 0 0 round 50%)`;   // gold pours in from the bottom
      setSrc(P.ic, unlocked ? "pas/" + p.icon + ".svg" : "pas/lockmini.svg");
      P.ic.style.filter = on && fillU > 0.5 ? "brightness(0.12)" : "";
      setD(P.tk, on); setT(P.tk, `scale(${f3(ch && ch.on && ca2 < 0.5 ? lerp(2, 1, outBack(seg(ca2, 0.1, 0.3), 2.4)) : 1)})`);
      const nw = isNewPas(it.id, p), na = S.seenAt["Passive:" + it.id + "." + p.id] != null ? t - S.seenAt["Passive:" + it.id + "." + p.id] : -1;
      setD(P.nw, nw || (na >= 0 && na < 0.35)); setO(P.nw, nw ? 1 : 1 - seg(na, 0.05, 0.3)); setT(P.nw, `translateX(-50%) scale(${f3(nw ? 1 + 0.08 * Math.sin(t * 6) : 1 + 0.6 * seg(na, 0, 0.35))})`);
      const pu = a < -5 ? 1 : outBack(seg(a, 1.4 + 0.06 * i, 0.3), 2.4);
      const pf = S.pasFail && S.pasFail.i === i ? t - S.pasFail.at : 9, shake = pf < 0.4 ? Math.sin(pf * 60) * 5 * (1 - pf / 0.4) : 0;
      const ph = Math.max(hovU("pas:" + i), PHONE && S.tipTap === i ? 1 : 0), hov = 1 + 0.1 * ph;
      setT(P.p, `translateX(${f3(shake)}px) rotate(${f3(6 * ph * Math.sin(t * 8))}deg) scale(${f3(Math.max(0, pu) * (1 - CL(0.2)) * hov * punch(t - (S.press["pas:" + i] ?? -10), 0.85, 1.12))})`);
      setShine(P.sh, "pas:" + i);
    });
    const next = lv ? LEVELS.find((L) => kills < L) : null;
    setH(pasNote, S.lvlShown ? `PASSIVES ${eqList.length}/${PASSIVE_SLOTS} ON<br>` + (next ? `NEXT: ${["I", "II", "III"][LEVELS.indexOf(next)]} AT ${next} KILLS` : "ALL 3 UNLOCKED") : "");
    setO(pasNote, seg(a, 1.5, 0.2) * (1 - CL(0.2)));
    // the tooltip of the hovered (or pad-focused) passive
    const ti = PHONE ? S.tipTap ?? -1 : S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1;
    const tp = S.lvlShown && ti >= 0 ? pl[ti] : null;
    setD(tipE, !!tp);   // (its open clock: stepMotion)
    if (tp) {
      const unlocked = kills >= LEVELS[ti], on = eqList.includes(tp.id);
      setTx(tipName, tp.name.toUpperCase()); setTx(tipTier, "PASSIVE " + ["I", "II", "III"][ti]); setTx(tipText, tp.text); setTx(tipDet, tp.detail);
      const verb = PHONE ? "tap again" : "click";
      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? `ON · ${verb} to turn it off` : eqList.length >= PASSIVE_SLOTS ? "Two are on · turn one off first" : `${PHONE ? "Tap again" : "Click"} to turn it on (2 at a time)`);
      tipSt.style.color = !unlocked ? "#ff8a9a" : on ? "#7cff5a" : "#ffd75a";
      tipE.style.setProperty("--ax", (PAS_X + ti * 50 + 20 - 1526) + "px");
      const tu = outBack(seg(t - S.tipAt, 0, 0.22), 1.8);
      setT(tipE, `scaleY(${f3(Math.max(0.01, tu))})`); setO(tipE, seg(t - S.tipAt, 0, 0.08) * (1 - CL(0.15)));
    }
    void ua;
  }
  // the big render: old flips out, new swings in over a rarity ink splat; idle bob
  {
    const r = RARITY[it.rar];
    const src = k ? k.img : eqImg(it);
    const look = "";
    const s = swap(0);
    const rot0 = it.ability ? 0 : -38;
    const bob = Math.sin(t * 1.7) * 7, sway = Math.sin(t * 0.9) * 2.2;
    const din = a < -5 ? 1 : outBack(seg(a, 1.0, 0.5), 1.6);
    const big = (e) => { e.style.left = it.ability ? "70px" : "-40px"; e.style.top = it.ability ? "80px" : "60px"; e.style.width = it.ability ? "260px" : "480px"; e.style.height = it.ability ? "260px" : "300px"; };
    big(renA); big(renB);
    const oldSrc = k ? (skinOf(S.sel, S.prevSkin) || {}).img : prevIt ? eqImg(prevIt) : null;
    if (s !== null && s < 0.5 && oldSrc) {
      const pb = k ? it : prevIt; setSrc(renB, oldSrc); renB.style.filter = "";
      const u = seg(s, 0, 0.2);
      setT(renB, `translate(${f3(90 * u)}px, ${f3(40 * u * u)}px) rotate(${f3((pb.ability ? 0 : -38) + 30 * u)}deg) scale(${f3(1 - 0.2 * u)})`); setO(renB, 1 - u);
    } else setO(renB, 0);
    setSrc(renA, src); renA.style.filter = look || "";
    const nu = s === null ? 1 : outBack(seg(s, 0.1, 0.42), 1.7);
    setT(renA, `translate(${f3(-90 * (1 - nu) + 200 * (1 - din))}px, ${f3(bob)}px) rotate(${f3(rot0 + sway - 22 * (1 - nu) - 30 * (1 - din))}deg) scale(${f3((0.7 + 0.3 * nu) * (0.6 + 0.4 * din) * (1 - 0.4 * CL(0.25)))})`);
    setO(renA, (s === null ? 1 : seg(s, 0.1, 0.1)) * seg(a, 1.0, 0.15) * (1 - CL(0.2)));
    renSplat.style.background = r.ink;
    const sp = s === null ? (a < -5 ? 99 : a - 1.0) : s - 0.08;
    const spU = sp < 0 ? 0 : sp < 0.5 ? outBack(seg(sp, 0, 0.3), 2.2) : 1;
    setT(renSplat, `scale(${f3(spU * (1 + 0.02 * Math.sin(t * 2)))}) rotate(${f3(t * 6)}deg)`); setO(renSplat, (sp < 0.5 && sp >= 0 ? 0.85 : 0.32) * (1 - CL(0.2)));
    // the padlock of a locked item drops onto the render
    const locked = k ? !S.skinOwned.has(k.id) : !isOwned(it) && !it.soon;
    const ua = k ? -10 : S.unlockAt[it.id] ?? -10;
    if (locked || (ua > -5 && t - ua < 1.2)) {
      setD(padlock, true);
      if (ua > -5) { const u = seg(t, ua, 0.7); setT(padlock, `translate(${f3(60 * u)}px, ${f3(-90 * Math.sin(Math.PI * Math.min(u, 0.5)) + 500 * u * u)}px) rotate(${f3(200 * u)}deg)`); setO(padlock, 1 - seg(t, ua + 0.4, 0.3)); }
      else { const pa = s === null ? 1 : seg(s, 0.2, 0.36); setT(padlock, `translateY(${f3(-90 * (1 - outElastic(pa)) + 300 * CL(0.25))}px)`); setO(padlock, seg(s ?? 1, 0.2, 0.05) * seg(a, 1.2, 0.1) * (1 - CL(0.2))); }
      renA.style.filter = (look ? look + " " : "") + (ua > -5 ? `brightness(${f3(lerp(0.45, 1, seg(t, ua, 0.5)))})` : "grayscale(.6) brightness(.55)");
    } else setD(padlock, false);
  }
  // description: unrolls on open, ink sweep on a swap
  {
    const u = a < -5 ? 1 : outCubic(seg(a, 1.35, 0.4));
    descE.style.clipPath = `inset(0 ${f3((1 - u) * 100)}% 0 0)`; setO(descE, 1 - CL(0.2));
    const s = swap(0.05);
    const matTx = k && k.mat && k.mat !== "SmoothPlastic" ? " " + (k.mat.replace(/SmoothPlastic/g, "plastic").replace(/DiamondPlate/g, "diamond plate").toLowerCase().replace(" / ", " and ") + " finish.").replace(/^\w/, (m) => m.toUpperCase()) : "";
    if (s === null || s > 0.12) setTx(descTx, k && k.id !== "Default" ? (k.owned || S.skinOwned.has(k.id) ? `${k.name}: a ${RARITY[k.rar].label.toLowerCase()} skin for the ${it.name}.${matTx} Yours to wear.` : `${k.name}: a ${RARITY[k.rar].label.toLowerCase()} skin for the ${it.name}.${matTx} Get it ${k.card === "BUNDLE" ? "in the TEST BUNDLE (Robux, in the Shop)" : "from the " + crateName(k)}.`) : it.desc);
    // the info icon flips the panel to the extra numbers
    const ia = t - S.infoAt, infoU = S.info ? outCubic(seg(ia, 0, 0.25)) : 1 - outCubic(seg(ia, 0, 0.2));
    setH(descMore, pasMore(it) + (it.diff ? "   ·   DIFFICULTY " + "●".repeat(it.diff) + "○".repeat(5 - it.diff) : ""));
    setO(descMore, k ? 0 : infoU); setT(descMore, `translateY(${f3(18 * (1 - infoU))}px)`);
    setO(descTx, (s === null ? 1 : s < 0.12 ? 1 - s / 0.12 : seg(s, 0.12, 0.15)) * (k ? 1 : 1 - infoU));
    descSweep.style.left = s === null ? "-300px" : f3(-260 + 1400 * outCubic(seg(s, 0, 0.45))) + "px";
    setO(infoE, seg(a, 1.45, 0.2) * (1 - CL(0.2)));
    const ih = hovU("info:");
    setT(infoE, `rotate(${f3(10 * ih * Math.sin(t * 9))}deg) scale(${f3(punch(t - (S.press.info ?? -10), 0.8, 1.15) * (1 + 0.12 * ih))})`);
    infoE.style.filter = S.info || ih > 0.01 ? `drop-shadow(0 0 ${f3(S.info ? 6 : 8 * ih)}px rgba(255, 215, 90, ${f3(S.info ? 1 : ih)}))` : "";
  }
  renderButtons(t, a, CL);
}

function renderButtons(t, a, CL) {
  const bs = buttonsNow();
  btnEls.forEach((B, i) => {
    const b = bs[i];
    setD(B.b, !!b); if (!b) return;
    B.b.className = "ab " + b.face + (b.dim ? " dim" : "");
    setH(B.tx, btnHtml(b));   // (a new label rolls: stepMotion)
    B.tx.querySelectorAll(".bd").forEach((d, j) => setT(d, `translateY(${f3(-6 * Math.max(0, Math.sin((t - S.buyingAt) * 11 - j * 0.9)))}px)`));
    const ra = t - (B.rollAt ?? -10);
    if (ra < 0.32) { setD(B.tx2, true); setH(B.tx2, B.old); const ou = outCubic(seg(ra, 0, 0.16)); setT(B.tx2, `translateY(${f3(-26 * ou)}px)`); setO(B.tx2, 1 - ou); setT(B.tx, `translateY(${f3(26 * (1 - outBack(seg(ra, 0.05, 0.26), 2)))}px)`); setO(B.tx, seg(ra, 0.05, 0.08)); }
    else { setD(B.tx2, false); setT(B.tx, ""); setO(B.tx, 1); }
    const appear = a < -5 ? outBack(seg(t, S.btnAt + 0.04 * i, 0.26), 2.2) : outBack(seg(a, 1.45 + 0.06 * i, 0.3), 2.2);
    const p = punch(t - (S.press["btn:" + b.role] ?? -10), 0.88, 1.08);
    const h = b.off ? 0 : hovU("btn:" + b.role);
    const fail = b.role === "buy" ? Math.min(t - S.failAt, t - (S.shakeAt ?? -10)) : 9;
    const shake = fail < 0.42 ? Math.sin(fail * 58) * 10 * (1 - fail / 0.42) : 0;
    const np = S.nope && S.nope.role === b.role ? t - S.nope.at : 9, nope = np < 0.36 ? Math.sin(np * 42) * 3.5 * (1 - np / 0.36) : 0;   // a disabled press wiggles
    setT(B.b, `translateX(${f3(shake)}px) translateY(${f3(120 * CL(0.25, 0.03 * i) - 3 * h)}px) rotate(${f3(nope)}deg) scale(${f3(Math.max(0, appear) * p * (1 + 0.045 * h))})`);
    B.b.style.filter = h > 0.01 ? `brightness(${f3(1 + 0.12 * h)})` : "";
    setShine(B.sh, "btn:" + b.role, b.role === "buy" ? idleGlint(4, 1) : null);   // the price glints every 4 s
    setO(B.b, (b.off ? 0.92 : 1) * (1 - CL(0.2)));
    const ring = b.armed ? 0.55 + 0.45 * Math.sin((t - S.armedAt) * 9) : 0;
    setO(B.ring, ring);
    setD(B.dot, !!b.dot); if (b.dot) setT(B.dot, `scale(${f3(1 + 0.12 * Math.sin(t * 5))})`);
  });
}

function renderDropdowns(t) {
  for (const [w, dd, x0] of [["rarity", ddRar, 117], ["owned", ddOwn, 369]]) {
    const openNow = S.dd === w, closingNow = S.ddWas === w && t - S.ddCloseAt < 0.2;
    if (!openNow && !closingNow) { setD(dd.d, false); setD(dd.drip, false); continue; }
    setD(dd.d, true);
    const age = openNow ? t - S.ddAt : 0.3;
    const u = openNow ? outBack(seg(age, 0, 0.3), 1.6) : 1 - outCubic(seg(t - S.ddCloseAt, 0, 0.18));
    setT(dd.d, `scaleY(${f3(Math.max(0.001, u))})`);
    const opts = w === "rarity" ? RAR_OPTS : OWN_OPTS, cur = w === "rarity" ? S.rar : S.own;
    const hy = dd.hiI >= 0 ? lerp(dd.hiFrom, 4 + dd.hiI * 31, outBack(seg(t, dd.hiAt, 0.2), 1.6)) : dd.hiY ?? 4;
    dd.hiY = hy; dd.hi.style.top = f3(hy) + "px";
    setO(dd.hi, dd.hiI >= 0 ? seg(t, dd.hiAt, 0.08) : 1 - seg(t, dd.hiAt, 0.12)); setT(dd.hi, `scaleY(${f3(1 + 0.3 * Math.sin(Math.PI * seg(t, dd.hiAt, 0.2)))})`);
    dd.optEls.forEach((o, i) => {
      const on = opts[i] === cur, oh = hovU(`opt:${w}:${opts[i]}`);
      o.style.background = on ? "#fff" : "transparent";
      o.firstChild.style.color = on ? "#111" : "#fff";
      const ou = openNow ? outBack(seg(age, 0.06 + 0.04 * i, 0.2), 2) : 1;
      setT(o, `scale(${f3(ou * punch(t - (S.press[`opt:${w}:${opts[i]}`] ?? -10)) * (1 + 0.05 * oh))})`);
    });
    // the goo drip under the list: stretches then pulls back up
    const da = openNow ? age : -1;
    if (da >= 0 && da < 0.9) {
      setD(dd.drip, true);
      dd.drip.style.top = 271 + dd.h - 2 + "px";
      const st = da < 0.35 ? outCubic(da / 0.35) * 1.4 : lerp(1.4, 0, outCubic(seg(da, 0.35, 0.5)));
      setT(dd.drip, `scaleY(${f3(st)}) scaleX(${f3(1 - 0.3 * seg(da, 0.2, 0.5))})`);
    } else setD(dd.drip, false);
  }
}

function renderFx(t) {
  // press splashes: 7 drops fly out (0.42 s outCubic, 46-76 px) and fall (380 px/s²), shrinking; a ring spreads (0.32 s)
  S.pops = S.pops.filter((p) => {
    const age = t - p.at;
    if (!p.els) {
      p.els = Array.from({ length: p.n }, () => { const g = el("div", "goo", fxE); g.style.background = `radial-gradient(circle at 35% 30%, #fff 0 14%, ${p.c[0]} 42%, ${p.c[1]})`; return g; });
      p.ring = el("div", "popring", fxE); p.ring.style.borderColor = p.c[0];
    }
    if (age > 0.62) { p.els.forEach((g) => g.remove()); p.ring.remove(); return false; }
    p.els.forEach((g, i) => {
      const ang = (i / p.n) * Math.PI * 2 + p.seed + Math.sin(p.seed * 3 + i * 2.1) * 0.45;
      const sp = 46 + 30 * (0.5 + 0.5 * Math.sin(p.seed * 5 + i * 1.7)), u = outCubic(seg(age, 0, 0.42));
      const gx = p.x + Math.cos(ang) * sp * u, gy = p.y + Math.sin(ang) * sp * u + 380 * age * age;
      const sz = (12 + 7 * (0.5 + 0.5 * Math.sin(p.seed + i))) * (1 - seg(age, 0.2, 0.42));
      Object.assign(g.style, { left: f3(gx - sz / 2) + "px", top: f3(gy - sz / 2) + "px", width: f3(sz) + "px", height: f3(sz * 1.12) + "px" });
      setO(g, 1 - seg(age, 0.4, 0.2));
    });
    const r = 10 + 44 * outCubic(seg(age, 0, 0.32));
    Object.assign(p.ring.style, { left: f3(p.x - r) + "px", top: f3(p.y - r) + "px", width: f3(2 * r) + "px", height: f3(2 * r) + "px" });
    setO(p.ring, 0.9 * (1 - seg(age, 0.05, 0.3)));
    return true;
  });
  // flying coins: counter → bought card, on an arc
  const live = [];
  S.fx.forEach((f) => {
    const age = t - f.at;
    if (age < 0) { live.push(f); return; }
    if (!f.e) { f.e = img(fxE, "coin_small.png", ""); f.e.style.width = f.e.style.height = "34px"; }
    const c = S.cards.get(f.id);
    const sv = scrollNow(), tx = c ? c.cx + 70 : 400, ty = c ? c.cy + 70 - sv : 400;
    const u = seg(age, 0, 0.55);
    const x = lerp(COIN_AT.x, tx, inOutSine(u)), y = lerp(COIN_AT.y, ty, u) - 180 * Math.sin(Math.PI * u);
    f.e.style.left = x + "px"; f.e.style.top = y + "px";
    setT(f.e, `rotate(${f3(age * 720)}deg) scale(${f3(1 - 0.4 * u)})`); setO(f.e, 1 - seg(age, 0.5, 0.08));
    if (age < 0.6) live.push(f); else f.e.remove();
  });
  S.fx = live;
  // unlock burst: rarity ink blobs radiating from the card + an UNLOCKED! stamp
  for (const [id, ua] of Object.entries(S.unlockAt)) {
    const age = t - ua, c = S.cards.get(id);
    let b = S["burst_" + id];
    if (!b && c) { b = S["burst_" + id] = { blobs: Array.from({ length: 12 }, (_, i) => { const g = maskDiv(fxE, "goo", "splat.svg", RARITY[byId[id].rar].ink); g.style.borderRadius = "0"; return g; }), stamp: el("div", "tx", fxE, "UNLOCKED!") }; b.stamp.style.cssText += ";font-size:36px;--ts:2.4px;color:#ffe14a;--tc:#5a3000;--sc:#5a3000;z-index:9"; }
    if (!b) continue;
    const show = age >= 0 && age < 1.6 && c;
    b.blobs.forEach((g, i) => {
      setD(g, show); if (!show) return;
      const ang = i / 12 * Math.PI * 2 + 0.3, d = 50 + 190 * outCubic(seg(age, 0, 0.5)), sz = 46 * (1 - seg(age, 0.3, 0.6)) + 8;
      g.style.left = c.cx + 87 + Math.cos(ang) * d - sz / 2 + "px"; g.style.top = c.cy - scrollNow() + 87 + Math.sin(ang) * d + 60 * age * age - sz / 2 + "px";
      g.style.width = g.style.height = sz + "px"; setO(g, 1 - seg(age, 0.7, 0.4));
    });
    setD(b.stamp, show);
    if (show) { b.stamp.style.left = c.cx - 12 + "px"; b.stamp.style.top = c.cy - scrollNow() + 66 + "px"; setT(b.stamp, `scale(${f3(lerp(1.8, 1, outBack(seg(age, 0.1, 0.3), 2.5)))}) rotate(-8deg)`); setO(b.stamp, seg(age, 0.1, 0.05) * (1 - seg(age, 1.3, 0.3))); }
  }
}

function renderTry(t) {
  // ink wipe in → room; BACK → wipe out → the list as it was
  const inAge = t - S.tryAt, outAge = t - S.tryOutAt;
  let cover = 0;
  if (S.tryOn && inAge < 0.7) cover = inAge < 0.32 ? outCubic(inAge / 0.32) : 1 - outCubic(seg(inAge, 0.42, 0.28));
  if (!S.tryOn && outAge < 0.7) cover = outAge < 0.32 ? outCubic(outAge / 0.32) : 1 - outCubic(seg(outAge, 0.42, 0.28));
  const roomShown = (S.tryOn && inAge >= 0.36) || (!S.tryOn && outAge < 0.36);
  tryE.style.display = roomShown ? "block" : "none";
  if (roomShown) {
    const it = curItem();
    const tk = curSkin(); setSrc(tryGun, tk ? tk.img : eqImg(it)); setTx(tryBanner.querySelector(".b"), tk && tk.id !== "Default" ? `${it.name} · ${tk.name}` : it.name);
    setTx(tryBanner.querySelector(".a"), isOwned(it) ? "PREVIEW · YOU OWN THIS" : "PREVIEW · TRY IT BEFORE YOU BUY");
    const last = S.fires.length ? t - S.fires[S.fires.length - 1] : 9;
    const kick = last < 0.18 ? Math.sin(Math.PI * last / 0.18) : 0;
    setT(tryGun, `translate(${f3(-26 * kick)}px, ${f3(-8 * kick)}px) rotate(${f3(-4 * kick)}deg)`);
    Object.assign(tryFlash.style, { left: "1270px", top: "470px", width: "120px", height: "120px" }); setO(tryFlash, last < 0.08 ? 1 - last / 0.08 : 0);
    const bh = hovU("tryback:");
    setT(tryBack, `translateY(${f3(-3 * bh)}px) scale(${f3(punch(t - (S.press.tryback ?? -10)) * (1 + 0.05 * bh))})`); setShine(tryBackSh, "tryback:");
  }
  setD(wipeE, cover > 0.001);
  if (cover > 0.001) { setT(wipeE, `scale(${f3(cover * 3.2)}) rotate(${f3(cover * 30)}deg)`); wipeE.style.transformOrigin = "50% 50%"; Object.assign(wipeE.style, { left: "460px", top: "40px", width: "1000px", height: "1000px", inset: "auto" }); }
}

function renderToasts(t) {
  S.toasts = S.toasts.filter((q) => t - q.at < 2.9);
  if (!S.toastEls) S.toastEls = [];
  while (S.toastEls.length < 4) { const tE = el("div", "toast", toastLayer); const blob = el("div", "blob", tE); const tx = el("div", "tx", tE); S.toastEls.push({ tE, blob, tx }); }
  const COL = { green: "linear-gradient(#3fd84a,#13a52a)", red: "linear-gradient(#ff5a6e,#d9123a)", gold: "linear-gradient(#ffd23a,#e89a00)", "": "linear-gradient(#e512cf,#a1009a)" };
  S.toastEls.forEach((T, i) => {
    const q = S.toasts[i];
    setD(T.tE, !!q); if (!q) return;
    const age = t - q.at;
    setTx(T.tx, q.text);
    const w = (q.text.length * 11.5 + 60) * (PHONE ? 1.22 : 1);
    T.blob.style.width = w + "px"; T.blob.style.background = COL[q.kind] || COL[""];
    T.blob.style.boxShadow = "0 4px 0 rgba(0,0,0,.35)";
    const u = outBack(seg(age, 0, 0.3), 2.2), out = seg(age, 2.5, 0.35);
    setT(T.tE, `translateY(${f3(i * 58 - 30 * (1 - u))}px) scale(${f3(Math.max(0, u) * (1 - 0.5 * out))}, ${f3(Math.max(0, u) * (1 - out))})`);
    setO(T.tE, 1 - out);
  });
}

// ---------------------------------------------------------------- screens (PLAN §8): one board on every device
// The panel fits the whole screen and the content (x 31-1892, y 76-1015 of the board) fits the device's safe area:
//   s = min(W / 1920, H / 1080, safeW / 1861, safeH / 939), centred, then nudged so the content clears the insets.
// Insets are [left, top, right, bottom] in the device's own units (what Roblox reports as DeviceSafeInsets).
const DEVICES = {
  pc: { name: "PC monitor", w: 1920, h: 1080, ins: [0, 0, 0, 0], u: "px", bz: 16, r: 8, topbar: true, note: "Fills the screen" },
  ultrawide: { name: "Ultrawide monitor", w: 3440, h: 1440, ins: [0, 0, 0, 0], u: "px", bz: 16, r: 8, topbar: true, note: "16:9 in the middle, the lobby at the sides" },
  ipad: { name: "iPad Air", w: 1180, h: 820, ins: [0, 0, 0, 20], u: "pt", bz: 26, r: 30, home: true, note: "Fits the width, clear of the home bar" },
  iphone: { name: "iPhone 15", w: 852, h: 393, ins: [59, 0, 59, 21], u: "pt", bz: 16, r: 52, island: true, home: true, phone: true, note: "Phone mode: fills the height, content inside the safe area" },
  android: { name: "Android phone (20:9)", w: 800, h: 360, ins: [32, 0, 0, 0], u: "dp", bz: 14, r: 38, hole: true, phone: true, note: "Phone mode: content clear of the camera" },
  deck: { name: "Steam Deck", w: 1280, h: 800, ins: [0, 0, 0, 0], u: "px", bz: 30, r: 16, note: "16:10: thin strips of lobby above and below" },
  tv: { name: "TV (Xbox / PlayStation)", w: 1920, h: 1080, ins: [96, 54, 96, 54], u: "px", bz: 12, r: 4, note: "Content inside the 5 % TV-safe area" },
};
const DEV = { name: "off", user: "off", at: -10 };
function boardFor(d) {
  const [l, tp, r, b] = d.ins, sw = d.w - l - r, sh = d.h - tp - b;
  const s = Math.min(d.w / W, d.h / H, sw / 1861, sh / 939);
  const x = clamp((d.w - W * s) / 2, l - 31 * s, d.w - r - 1892 * s), y = clamp((d.h - H * s) / 2, tp - 76 * s, d.h - b - 1015 * s);
  return { s, x, y };
}
function devDom() {
  if (DEV.area) return;
  DEV.area = el("div", "devarea", wrapE); wrapE.insertBefore(DEV.area, demoUI);
  DEV.body = el("div", "devbody", DEV.area);
  DEV.screen = el("div", "devscreen", DEV.body); DEV.screen.style.backgroundImage = `url(${ASSET("bg_lobby.jpg")})`;
  DEV.dim = el("div", "devdim", DEV.screen);
  DEV.deco = el("div", "devdeco", DEV.screen);
  DEV.safe = el("div", "devsafe", DEV.deco, "<span>SAFE AREA</span>");
  DEV.topbar = el("div", "devtopbar", DEV.deco, "<i></i><i></i>");
  DEV.island = el("div", "devisland", DEV.deco); DEV.hole = el("div", "devhole", DEV.deco); DEV.home = el("div", "devhome", DEV.deco);
  DEV.label = el("div", "devlabel", demoUI, "<b></b><span></span>");
}
function setDevice(name, quiet = false) {
  if (!DEVICES[name]) name = "off";
  devDom();
  DEV.name = name; DEV.at = S ? S.t : 0;
  const d = DEVICES[name], on = !!d;
  PHONE = !!(d && d.phone);
  stage.classList.toggle("phone", PHONE); cursorE.classList.toggle("touch", PHONE);
  setD(DEV.area, on); setD(DEV.label, on);
  if (on && stage.parentElement !== DEV.screen) DEV.screen.insertBefore(stage, DEV.deco);
  if (!on && stage.parentElement !== wrapE) wrapE.insertBefore(stage, DEV.area);
  if (on) {
    const B = boardFor(d), body = 22.1 * B.s * (PHONE ? 26 / 22.1 : 1);
    setTx(DEV.label.firstChild, `${d.name} · ${d.w} × ${d.h} ${d.u}`);
    setTx(DEV.label.lastChild, `${d.note} · board ×${B.s.toFixed(2)} · body text ${body.toFixed(1)} ${d.u === "px" ? "px" : "pt"}`);
    setD(DEV.safe, d.ins.some((v) => v > 0)); setD(DEV.topbar, !!d.topbar); setD(DEV.island, !!d.island); setD(DEV.hole, !!d.hole); setD(DEV.home, !!d.home);
  }
  fit();
  if (S && !quiet) render();
}
function layoutDevice() {
  const d = DEVICES[DEV.name]; if (!d) return;
  const Ww = wrapE.clientWidth, Wh = wrapE.clientHeight || (Ww * 9) / 16;
  const aw = Ww * 0.9, ah = Wh * 0.78, k = Math.min(aw / (d.w + 2 * d.bz), ah / (d.h + 2 * d.bz));
  const bw = (d.w + 2 * d.bz) * k, bh = (d.h + 2 * d.bz) * k;
  Object.assign(DEV.body.style, { left: f3((Ww - bw) / 2) + "px", top: f3(Wh * 0.165 + (ah - bh) / 2) + "px", width: f3(bw) + "px", height: f3(bh) + "px", padding: f3(d.bz * k) + "px", borderRadius: f3((d.r + d.bz) * k) + "px" });
  Object.assign(DEV.screen.style, { width: f3(d.w * k) + "px", height: f3(d.h * k) + "px", borderRadius: f3(d.r * k) + "px" });
  const B = boardFor(d);
  stage.style.transform = `translate(${f3(B.x * k)}px, ${f3(B.y * k)}px) scale(${f3(B.s * k)})`;
  const [l, tp, r, b] = d.ins;
  Object.assign(DEV.safe.style, { left: f3(l * k) + "px", top: f3(tp * k) + "px", width: f3((d.w - l - r) * k) + "px", height: f3((d.h - tp - b) * k) + "px" });
  Object.assign(DEV.island.style, { left: f3(11 * k) + "px", top: f3((d.h / 2 - 62) * k) + "px", width: f3(34 * k) + "px", height: f3(124 * k) + "px", borderRadius: f3(17 * k) + "px" });
  Object.assign(DEV.hole.style, { left: f3(12 * k) + "px", top: f3((d.h / 2 - 9) * k) + "px", width: f3(18 * k) + "px", height: f3(18 * k) + "px" });
  Object.assign(DEV.home.style, { left: f3((d.w / 2 - 105) * k) + "px", top: f3((d.h - 11) * k) + "px", width: f3(210 * k) + "px", height: f3(5 * k) + "px", borderRadius: f3(3 * k) + "px" });
  Object.assign(DEV.topbar.style, { left: f3(12 * k) + "px", top: f3(12 * k) + "px", gap: f3(8 * k) + "px" });   // Roblox's own buttons, 44 px
  DEV.topbar.querySelectorAll("i").forEach((i) => Object.assign(i.style, { width: f3(44 * k) + "px", height: f3(44 * k) + "px", borderRadius: f3(12 * k) + "px" }));
}
function renderDevice(t) {
  if (DEV.name === "off") return;
  const age = t - DEV.at, u = outBack(seg(age, 0, 0.4), 1.6);
  setT(DEV.body, `scale(${f3(lerp(0.93, 1, u))})`); setO(DEV.body, seg(age, 0, 0.15));
  setO(DEV.label, seg(age, 0.05, 0.2)); setT(DEV.label, `translate(-50%, ${f3(-14 * (1 - outCubic(seg(age, 0.05, 0.3))))}px)`);
}

// ---------------------------------------------------------------- demo driver (cursor, keys, captions)
function targetPos(tg) {
  if (typeof tg === "object") return tg;
  const [k, a, b] = tg.split(":");
  if (k === "card") { const c = S.cards.get(a); return c ? { x: c.x + 96, y: c.y + 96 - S.scrollTo } : { x: 400, y: 500 }; }
  if (k === "pas") return { x: PAS_X + +a * 50 + 22, y: PAS_Y + 24 };
  if (k === "info") return { x: 1862, y: 894 };
  if (k === "grid") return { x: 420, y: 760 };
  if (k === "tab") { const i = TABS.findIndex((x) => x.key === a); return { x: TAB_X[i] + 110, y: TAB_Y + 26 }; }
  if (k === "btn") { const i = buttonsNow().findIndex((x) => x.role === a); return { x: BTN_X[Math.max(0, i)] + 150, y: BTN_Y + 28 }; }
  if (k === "dd") return a === "rarity" ? { x: 160, y: 250 } : { x: 420, y: 250 };
  if (k === "opt") { const opts = a === "rarity" ? RAR_OPTS : OWN_OPTS; const i = opts.indexOf(b); return { x: (a === "rarity" ? 117 : 369) + 80, y: 290 + i * 31 }; }
  if (k === "search") return { x: 640, y: 250 };
  if (k === "close") return { x: 1810, y: 106 };
  if (k === "add") return a === "coin" ? { x: 1408, y: 109 } : { x: 1679, y: 109 };
  if (k === "lobbybtn") return { x: 612, y: 1000 };
  if (k === "tryback") return { x: 230, y: 1008 };
  return { x: 960, y: 540 };
}
function runEvent(e) {
  if (e.move) { const p = targetPos(e.move); Object.assign(S.cur, { fx: S.cur.x, fy: S.cur.y, tx: p.x + (e.dx || 0), ty: p.y + (e.dy || 0), at: S.t, dur: e.dur || 0.5 }); }
  if (e.click) { S.clickAt = S.t; pointerDown(S.cur.x, S.cur.y); }
  if (e.key) { keyDown(e.key); if (!e.silent) { S.chip = { k: e.chip || e.key, what: e.what || "" }; S.chipAt = S.t; } }
  if (e.wheel) wheel(e.wheel);
  if (e.do) e.do(S);
}
const D = (t, o) => ({ t, ...o });
const TYPE = (t, text, gap = 0.12) => [...text].map((ch, i) => D(t + i * gap, { key: ch, silent: true }));
const DEMOS = {
  open: { start: { open: false, cx: 1500, cy: 760 }, dur: 12.6, ev: [
    D(0.4, { move: "lobbybtn", dur: 0.7 }), D(1.5, { click: true }),
    D(4.0, { move: "card:InkShotgun", dur: 0.6 }), D(4.9, { move: "card:InkSniper", dur: 0.5 }), D(5.7, { move: "card:InkBurstRifle", dur: 0.5 }),
    D(6.6, { move: { x: 1480, y: 600 }, dur: 0.8 }),
    D(9.2, { move: "close", dur: 0.7 }), D(10.4, { click: true }),
    D(11.3, { move: { x: 780, y: 800 }, dur: 0.8 }),
  ] },
  walkthrough: { start: { open: false, cx: 1500, cy: 760 }, dur: 98.4, ev: [
    D(0.6, { move: "lobbybtn", dur: 0.7 }), D(1.8, { click: true }), D(4.6, { move: { x: 1600, y: 740 }, dur: 0.8 }),
    D(6.4, { do: (S) => { S.pins = { at: S.t, gap: 0.42, until: S.t + 7.8 }; } }),
    D(15.0, { move: "card:InkShotgun", dur: 0.6 }), D(15.8, { click: true }),
    D(17.4, { move: "card:InkBurstRifle", dur: 0.5 }), D(18.0, { click: true }),
    D(19.6, { move: "card:InkAK", dur: 0.5 }), D(20.2, { click: true }),
    D(21.4, { move: "tab:Secondary", dur: 0.5 }), D(22.0, { click: true }),
    D(23.2, { move: "tab:Utility", dur: 0.4 }), D(23.7, { click: true }),
    D(24.9, { move: "tab:Ability", dur: 0.4 }), D(25.4, { click: true }),
    D(26.8, { move: "tab:Primary", dur: 0.5 }), D(27.4, { click: true }),
    D(28.6, { move: "dd:rarity", dur: 0.5 }), D(29.2, { click: true }), D(29.9, { move: "opt:rarity:HIGHEST", dur: 0.35 }), D(30.4, { click: true }),
    D(31.6, { move: "dd:owned", dur: 0.5 }), D(32.2, { click: true }), D(32.9, { move: "opt:owned:OWNED", dur: 0.35 }), D(33.4, { click: true }),
    D(34.6, { move: "dd:owned", dur: 0.4 }), D(35.1, { click: true }), D(35.7, { move: "opt:owned:ALL", dur: 0.3 }), D(36.1, { click: true }),
    D(37.2, { move: "search", dur: 0.5 }), D(37.8, { click: true }), ...TYPE(38.2, "rpg", 0.14),
    D(40.4, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
    D(41.8, { move: "card:InkSniper", dur: 0.5 }), D(42.4, { click: true }), D(43.2, { move: "btn:buy", dur: 0.5 }), D(43.9, { click: true }),
    D(45.4, { move: "card:InkBurstRifle", dur: 0.5 }), D(46.0, { click: true }), D(46.8, { move: "btn:buy", dur: 0.4 }), D(47.4, { click: true }), D(48.3, { click: true }),
    D(52.6, { move: "card:InkAK", dur: 0.5 }), D(53.2, { click: true }), D(54.0, { move: "btn:skins", dur: 0.4 }), D(54.6, { click: true }),
    D(55.8, { move: "card:InkAK_Chalk", dur: 0.5 }), D(56.4, { click: true }),
    D(57.2, { move: "card:InkAK_RicePaper", dur: 0.5 }), D(57.8, { click: true }),
    D(60.0, { move: "card:InkAK_Wildstyle", dur: 0.5 }), D(60.6, { click: true }), D(61.3, { move: "btn:source", dur: 0.4 }), D(61.9, { click: true }),
    D(62.7, { move: "btn:weapons", dur: 0.4 }), D(63.3, { click: true }),
    D(64.2, { move: "pas:1", dur: 0.5 }), D(65.6, { move: "pas:0", dur: 0.4 }), D(66.4, { click: true }), D(67.4, { click: true }),
    D(68.4, { move: "info", dur: 0.5 }), D(69.2, { click: true }), D(70.6, { click: true }),
    D(71.8, { move: "btn:preview", dur: 0.5 }), D(72.6, { click: true }),
    D(74.0, { move: { x: 960, y: 520 }, dur: 0.5 }), D(74.7, { click: true }), D(75.1, { click: true }),
    D(76.2, { key: "Backspace", chip: "Backspace", what: "back to the list" }),
    D(78.4, { do: (S) => { S.hideCursor = true; } }),
    D(78.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(79.4, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(80.2, { key: "PadRB", chip: "RB", what: "next tab" }), D(81.1, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(82.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(82.9, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }),
    D(84.0, { key: "PadB", chip: "B", what: "back to the card" }),
    D(85.6, { do: (S) => { S.hideCursor = false; S.pad = false; } }),
    D(86.0, { do: () => setDevice("iphone") }), D(87.0, { move: "card:InkShotgun", dur: 0.6 }), D(87.8, { click: true }),
    D(88.8, { move: "pas:0", dur: 0.5 }), D(89.5, { click: true }), D(90.9, { click: true }),
    D(92.4, { do: () => setDevice("off") }),
    D(93.6, { move: "close", dur: 0.6 }), D(94.6, { click: true }), D(95.6, { move: "lobbybtn", dur: 0.7 }),
  ] },
  buttons: { start: { open: true, cx: 1500, cy: 640 }, dur: 58.4, ev: [
    D(0.4, { move: "close", dur: 0.6 }),
    D(2.6, { move: "add:coin", dur: 0.6 }), D(4.0, { click: true }),
    D(5.4, { move: "add:gem", dur: 0.5 }), D(6.6, { click: true }),
    D(7.8, { move: "tab:Secondary", dur: 0.6 }), D(9.1, { click: true }),
    D(10.6, { move: "tab:Primary", dur: 0.5 }), D(11.4, { click: true }),
    D(12.6, { move: "dd:rarity", dur: 0.5 }), D(13.8, { click: true }),
    D(14.4, { move: "opt:rarity:HIGHEST", dur: 0.35 }), D(15.2, { move: "opt:rarity:LOWEST", dur: 0.3 }), D(15.8, { move: "opt:rarity:HIGHEST", dur: 0.3 }), D(16.4, { click: true }),
    D(17.6, { move: "search", dur: 0.5 }), D(18.6, { click: true }), ...TYPE(19.0, "sh", 0.3),
    D(20.3, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
    D(21.0, { move: "card:InkShotgun", dur: 0.6 }), D(22.6, { click: true }),
    D(23.8, { move: "btn:skins", dur: 0.5 }), D(24.8, { click: true }),
    D(25.9, { move: "card:InkShotgun_TrafficCone", dur: 0.5 }), D(26.7, { click: true }),
    D(28.0, { move: "btn:weapons", dur: 0.4 }), D(28.8, { click: true }),
    D(31.0, { move: "btn:preview", dur: 0.4 }), D(32.0, { click: true }),
    D(33.4, { move: "tryback", dur: 0.5 }), D(34.4, { click: true }),
    D(35.6, { move: "card:InkBurstRifle", dur: 0.6 }), D(36.4, { click: true }),
    D(37.2, { move: "btn:gems", dur: 0.4 }), D(38.2, { click: true }),
    D(39.2, { move: "btn:buy", dur: 0.4 }), D(40.0, { click: true }), D(41.0, { click: true }),
    D(43.0, { move: "card:InkAK", dur: 0.6 }), D(43.7, { click: true }),
    D(44.4, { move: "pas:0", dur: 0.5 }), D(45.8, { click: true }), D(47.0, { click: true }),
    D(48.0, { move: "info", dur: 0.5 }), D(49.2, { click: true }), D(50.4, { click: true }),
    D(51.4, { move: "close", dur: 0.5 }), D(52.6, { click: true }),
    D(53.6, { move: "lobbybtn", dur: 0.6 }), D(55.0, { click: true }),
    D(56.8, { move: { x: 1480, y: 640 }, dur: 0.8 }),
  ] },
  picksOwned: { start: { open: true, cx: 1500, cy: 700 }, dur: 30, ev: [] },   // still scenes for the ★ picks gallery
  picksLocked: { start: { open: true, sel: "InkSniper", cx: 1500, cy: 700 }, dur: 30, ev: [] },
  scaling: { start: { open: true, device: "pc", cx: 1300, cy: 700 }, dur: 41.2, ev: [
    D(1.0, { move: "card:InkShotgun", dur: 0.6 }), D(1.8, { click: true }),
    D(4.8, { do: () => setDevice("ultrawide") }), D(5.8, { move: "tab:Secondary", dur: 0.6 }), D(6.6, { click: true }),
    D(9.6, { do: () => setDevice("ipad") }), D(10.6, { move: "tab:Primary", dur: 0.6 }), D(11.4, { click: true }), D(12.4, { move: "card:InkSniper", dur: 0.5 }), D(13.0, { click: true }),
    D(15.4, { do: () => setDevice("iphone") }), D(16.4, { move: "card:InkAK", dur: 0.6 }), D(17.2, { click: true }),
    D(18.4, { move: "pas:0", dur: 0.6 }), D(19.2, { click: true }), D(20.8, { click: true }),
    D(22.6, { do: () => setDevice("android") }), D(23.6, { move: "btn:skins", dur: 0.6 }), D(24.4, { click: true }), D(25.8, { move: "btn:weapons", dur: 0.5 }), D(26.5, { click: true }),
    D(28.6, { do: (S) => { setDevice("deck"); S.hideCursor = true; } }),
    D(29.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(30.4, { key: "PadRB", chip: "RB", what: "next tab" }), D(31.4, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(33.6, { do: () => setDevice("tv") }), D(34.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(35.4, { key: "PadA", chip: "A", what: "to its buttons" }), D(36.4, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }),
    D(38.6, { do: (S) => { setDevice("pc"); S.hideCursor = false; S.pad = false; } }), D(39.4, { move: { x: 1480, y: 640 }, dur: 0.7 }),
  ] },
  browse: { start: { open: true, cx: 1300, cy: 700 }, dur: 28.0, ev: [
    D(0.5, { move: "card:InkShotgun", dur: 0.6 }), D(1.3, { click: true }),
    D(2.6, { move: "card:InkBurstRifle", dur: 0.45 }), D(3.2, { click: true }),
    D(4.3, { key: "ArrowRight", chip: "→", what: "next card" }), D(5.2, { key: "ArrowLeft", chip: "←", what: "back one" }),
    D(6.2, { move: "tab:Secondary", dur: 0.6 }), D(6.9, { click: true }),
    D(8.0, { move: "tab:Utility", dur: 0.4 }), D(8.5, { click: true }),
    D(9.6, { move: "tab:Ability", dur: 0.4 }), D(10.1, { click: true }),
    D(11.0, { move: "card:RainCloud", dur: 0.5 }), D(11.6, { click: true }),
    D(12.7, { move: "tab:Primary", dur: 0.6 }), D(13.4, { click: true }),
    D(14.4, { move: "dd:rarity", dur: 0.6 }), D(15.1, { click: true }), D(15.9, { move: "opt:rarity:HIGHEST", dur: 0.35 }), D(16.4, { click: true }),
    D(17.4, { move: "dd:owned", dur: 0.5 }), D(18.0, { click: true }), D(18.7, { move: "opt:owned:OWNED", dur: 0.35 }), D(19.2, { click: true }),
    D(20.4, { move: "dd:owned", dur: 0.4 }), D(20.9, { click: true }), D(21.5, { move: "opt:owned:ALL", dur: 0.3 }), D(21.9, { click: true }),
    D(23.0, { move: "search", dur: 0.5 }), D(23.6, { click: true }), ...TYPE(24.0, "rpg"),
    D(26.2, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
  ] },
  buy: { start: { open: true, cx: 1300, cy: 700 }, dur: 17.0, ev: [
    D(0.5, { move: "card:InkSniper", dur: 0.6 }), D(1.3, { click: true }),
    D(2.4, { move: "btn:buy", dur: 0.6 }), D(3.2, { click: true }),
    D(5.0, { move: "card:InkBurstRifle", dur: 0.6 }), D(5.8, { click: true }),
    D(6.9, { move: "btn:buy", dur: 0.5 }), D(7.6, { click: true }), D(8.6, { click: true }),
    D(13.8, { move: { x: 1500, y: 640 }, dur: 0.8 }),
  ] },
  skins: { start: { open: true, cx: 1300, cy: 700 }, dur: 17.5, ev: [
    D(0.5, { move: "btn:skins", dur: 0.6 }), D(1.3, { click: true }),
    D(2.5, { move: "card:InkAK_Chalk", dur: 0.6 }), D(3.2, { click: true }),
    D(4.2, { move: "card:InkAK_RicePaper", dur: 0.6 }), D(4.9, { click: true }),
    D(7.3, { move: "grid", dur: 0.4 }), D(7.8, { wheel: 140 }), D(8.3, { wheel: 140 }),
    D(8.8, { move: "card:InkAK_KoiPond", dur: 0.5 }), D(9.4, { click: true }),
    D(10.2, { move: "btn:source", dur: 0.5 }), D(10.8, { click: true }),
    D(11.8, { move: "card:InkAK_Koi", dur: 0.6 }), D(12.5, { click: true }),
    D(13.3, { move: "btn:source", dur: 0.5 }), D(13.9, { click: true }),
    D(15.0, { move: "btn:weapons", dur: 0.5 }), D(15.6, { click: true }),
    D(16.4, { move: { x: 1500, y: 640 }, dur: 0.7 }),
  ] },
  preview: { start: { open: true, sel: "InkSniper", cx: 1300, cy: 700 }, dur: 15.5, ev: [
    D(1.0, { move: "btn:preview", dur: 0.6 }), D(1.8, { click: true }),
    D(3.1, { move: { x: 960, y: 520 }, dur: 0.6 }), D(3.9, { click: true }), D(4.4, { click: true }), D(4.9, { click: true }),
    D(6.2, { key: "Backspace", chip: "Backspace", what: "back to the list" }),
    D(8.4, { move: "add:coin", dur: 0.7 }), D(9.3, { click: true }),
    D(10.6, { move: "close", dur: 0.7 }), D(11.5, { click: true }),
  ] },
  passives: { start: { open: true, cx: 1300, cy: 700 }, dur: 22.6, ev: [
    D(0.6, { move: "pas:0", dur: 0.6 }), D(2.2, { move: "pas:1", dur: 0.4 }), D(3.4, { click: true }),
    D(4.8, { move: "tab:Secondary", dur: 0.6 }), D(5.5, { click: true }),
    D(6.6, { move: "pas:2", dur: 0.6 }), D(7.8, { click: true }),
    D(9.0, { move: "pas:0", dur: 0.4 }), D(9.6, { click: true }),
    D(10.6, { move: "pas:2", dur: 0.4 }), D(11.2, { click: true }),
    D(12.4, { move: "tab:Primary", dur: 0.6 }), D(13.1, { click: true }),
    D(14.0, { move: "card:InkShotgun", dur: 0.5 }), D(14.6, { click: true }),
    D(15.6, { move: "pas:0", dur: 0.5 }), D(16.9, { click: true }),
    D(17.6, { move: "tab:Secondary", dur: 0.5 }), D(18.2, { click: true }),
    D(18.9, { move: "info", dur: 0.5 }), D(19.5, { click: true }), D(21.2, { click: true }),
    D(21.8, { move: { x: 1480, y: 640 }, dur: 0.6 }),
  ] },
  edge: { start: { open: true, cx: 1300, cy: 700 }, dur: 16.5, ev: [
    D(0.5, { move: "search", dur: 0.5 }), D(1.1, { click: true }), ...TYPE(1.4, "zzz", 0.16),
    D(3.6, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
    D(4.6, { move: "card:InkBurstRifle", dur: 0.6 }), D(5.3, { click: true }),
    D(6.2, { move: "btn:buy", dur: 0.5, do: (S) => { S.failNext = true; } }), D(6.8, { click: true }), D(7.6, { click: true }), D(7.85, { click: true }),
    D(9.6, { move: "tab:Ability", dur: 0.6 }), D(10.3, { click: true }),
    D(11.2, { move: "card:Splash", dur: 0.5 }), D(11.8, { click: true }),
    D(12.6, { move: "btn:soon", dur: 0.4 }), D(13.1, { click: true }),
    D(14.0, { move: "dd:owned", dur: 0.5 }), D(14.6, { click: true }),
    D(15.3, { key: "Back", chip: "Backspace / B", what: "back one step" }),
  ] },
  gamepad: { start: { open: true, cx: 1300, cy: 700 }, dur: 21.0, noCursor: true, ev: [
    D(0.4, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(1.2, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(2.0, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(2.8, { key: "PadLeft", chip: "D-pad ←", what: "back one" }),
    D(3.8, { key: "PadRB", chip: "RB", what: "next tab" }), D(4.7, { key: "PadRB", chip: "RB", what: "next tab" }),
    D(5.6, { key: "PadLB", chip: "LB", what: "previous tab" }), D(6.5, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(7.5, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(8.2, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(9.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(9.9, { key: "PadRight", chip: "D-pad →", what: "next button" }),
    D(10.9, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }), D(12.0, { key: "PadA", chip: "A", what: "put it on" }),
    D(12.9, { key: "PadRight", chip: "D-pad →", what: "next passive" }), D(13.8, { key: "PadA", chip: "A", what: "locked" }),
    D(14.8, { key: "PadDown", chip: "D-pad ↓", what: "the buttons" }),
    D(16.4, { key: "PadA", chip: "A", what: "flip to skins" }), D(17.3, { key: "PadRight", chip: "D-pad →", what: "next skin" }),
    D(18.2, { key: "PadB", chip: "B", what: "back to weapons" }), D(19.4, { key: "PadB", chip: "B", what: "close" }),
  ] },
};
const CAPTIONS = {
  open: [
    [0.2, 1.5, "The lobby: hover WEAPONS and it lifts, a shine runs across it"],
    [1.5, 3.9, "Click: the panel grows out of the button like a goo blob, wobbles, then everything drops in like a list"],
    [3.9, 6.6, "Hover a card: it lifts, leans toward the pointer, and a shine runs over it"],
    [6.6, 9.2, "Idle: the title and the + buttons glint now and then, the gun bobs on its ink splat"],
    [9.2, 12.6, "✕: the X turns on hover · a click splashes red ink, the content falls, the panel shrinks back into WEAPONS"],
  ],
  walkthrough: [
    [0.2, 6.2, "From the lobby: WEAPONS grows into the screen like a goo blob, then everything drops in like a list"],
    [6.4, 10.4, "The header: title, coins + and gems + (coming soon), ✕ · then tabs, sort + filter, search and the cards"],
    [10.4, 14.6, "The details: name + tags, stats, level (kills), passives, the gun, the buttons, the description, ⓘ"],
    [14.8, 18.0, "Click a card: the white frame gloops over, the stats re-count against what's equipped (▲ ▼)"],
    [18.0, 21.2, "A locked one shows its coin price; the padlock drops onto the gun"],
    [21.4, 28.4, "Four tabs: PRIMARY · SECONDARY · UTILITY · ABILITIES (two SOON slots); the white pill gloops along"],
    [28.6, 36.9, "RARITY re-sorts the cards (they slide) · OWNED hides what you don't have (they melt) · ALL brings them back"],
    [37.1, 41.5, "Search finds any weapon or ability in any tab · Backspace / B clears it"],
    [41.7, 45.3, "Locked: your buy row (coins, and gems SOON) · not enough coins: it shakes, a toast says how many you need"],
    [45.3, 50.4, "BUY: the first press asks SURE?, the second buys: coins fly over, the ink drains, the padlock pops"],
    [50.4, 52.2, "It's yours: you pick it in your loadout when you join a match (no Equip button here)"],
    [52.4, 57.0, "SKINS flips the cards to the gun's 14 skins · a NEW tag pops off once you've seen it"],
    [57.0, 60.0, "Click a skin you own to wear it: the gun, its card and its tab show it"],
    [60.0, 63.8, "A locked skin names the crate it drops from · WEAPONS flips back"],
    [64.0, 68.2, "Passives: hover for what it does and its numbers · two at a time · gold pours in or drains out"],
    [68.2, 71.6, "ⓘ flips the description to the extra numbers, and back"],
    [71.8, 78.4, "PREVIEW: an ink splat wipes you into the try-out room · Backspace / B wipes you back, as you left it"],
    [78.6, 85.8, "On a controller: the focus ring, LB / RB for tabs, A presses, B goes back, the prompt bar on top"],
    [86.0, 93.2, "On a phone: the same screen filling the height inside the safe area · taps, and bigger small text"],
    [93.4, 98.4, "✕: red ink, the content falls away, the panel shrinks back into WEAPONS"],
  ],
  buttons: [
    [0.3, 2.6, "✕ · hover: lifts ×1.05 and the X turns 90° (0.16 s) · a shine runs across"],
    [2.6, 5.3, "Coins + · hover: ×1.12, the + turns · press: squash, gold ink, the coin hops · \"coming soon\""],
    [5.3, 7.7, "Gems + · the same in blue (both stay \"coming soon\" until you say)"],
    [7.7, 12.5, "Tab · hover: lifts 3 px, its icon wiggles · press: white ink, the pill gloops over"],
    [12.5, 14.4, "RARITY · hover: the arrow bobs, a shine runs · press: the arrow flips, the list pours open"],
    [14.4, 17.5, "Options · a highlight slides under the pointer · a pick rolls the value: LOWEST → HIGHEST"],
    [17.5, 20.9, "Search · hover: the magnifier tilts · press: the ring draws in · each letter pops · Back clears"],
    [20.9, 23.8, "Card · hover: lifts, leans toward the pointer, a shine · press: squash, a splash in its rarity's ink"],
    [23.8, 25.8, "SKINS · hover: lifts and brightens · press: blue ink, the cards flip to the gun's skins"],
    [25.8, 27.9, "A skin you own · press: its ink, the tick splats on: you wear it (no Equip button)"],
    [27.9, 31.0, "WEAPONS · blue ink, the cards flip back"],
    [31.0, 35.6, "PREVIEW · purple ink, the splat wipe into the try-out room · BACK: red ink, the wipe back"],
    [35.6, 39.1, "Your buy row: gem button · hover: lifts, shine · press: purple ink, \"Gems - coming soon\" (until you say)"],
    [39.1, 43.0, "Coin price · glints every 4 s · press 1 rolls it to SURE? · press 2: BUYING… (the dots bounce), bought"],
    [43.0, 48.0, "Passive badge · hover: grows, wobbles, the tooltip unfolds · press: gold pours in or drains out"],
    [48.0, 51.4, "ⓘ · hover: wiggles and glows · press: gold ink, the description flips to the extra numbers"],
    [51.4, 53.6, "✕ · red ink, the content falls, the panel shrinks back into WEAPONS"],
    [53.6, 58.4, "WEAPONS in the lobby · hover: lifts with a shine · press: blue ink, the panel grows out of it again"],
  ],
  scaling: [
    [0.2, 4.6, "PC 1920 × 1080: the panel fills the screen; Roblox's own buttons sit in its empty top-left corner"],
    [4.8, 9.4, "Ultrawide 3440 × 1440: the board stays 16:9 in the middle (×1.33); the dimmed lobby shows at the sides"],
    [9.6, 15.2, "iPad 1180 × 820 pt: fits the width (×0.61), the lobby above and below, clear of the home bar"],
    [15.4, 18.6, "iPhone 15: the panel fills the height (×0.36), the content stays inside the island and home-bar insets"],
    [18.6, 22.4, "Phone mode: small texts grow 18–30 %, taps instead of hover (a first tap opens a passive's tooltip)"],
    [22.6, 28.4, "Android 20:9 (×0.33), clear of the camera hole · every button keeps its motion"],
    [28.6, 33.4, "Steam Deck 1280 × 800 (×0.67), played with the pad: the focus ring and the prompt bar"],
    [33.6, 38.4, "TV: everything that matters sits inside the 5 % TV-safe area (×0.93)"],
    [38.6, 41.2, "One board, scaled to every screen: nothing moves, nothing is cut off, every line stays in proportion"],
  ],
  browse: [
    [0.2, 2.5, "Click a card: the white frame gloops over, the stats re-count, the gun swings in"],
    [2.5, 4.2, "▲ / ▼ compare it with what's equipped in that slot"],
    [4.2, 6.1, "← / → step through the cards"],
    [6.1, 10.9, "Tabs: PRIMARY · SECONDARY · UTILITY · ABILITIES (the pill slides like goo)"],
    [10.9, 12.6, "Ability slots 2 and 3 show SOON"],
    [12.6, 17.3, "RARITY: LOWEST / HIGHEST re-sorts the cards"],
    [17.3, 22.9, "OWNED: ALL / UNOWNED / OWNED · the rest melt away, ALL drops them back"],
    [22.9, 28.0, "Search finds any weapon or ability, with its slot on a chip · Backspace / B clears it"],
  ],
  buy: [
    [0.2, 2.3, "A locked weapon: your buy row shows its coin price and the gem button (SOON); the padlock drops on the gun"],
    [2.3, 4.9, "Not enough coins: the button shakes and says how many you need"],
    [4.9, 7.5, "BUY 1,500: the first press asks SURE?"],
    [7.5, 11.5, "…the second buys it: coins fly over, the ink drains off, the padlock pops"],
    [11.5, 17.0, "It's yours: you pick it in your loadout when you join a match (no Equip button here)"],
  ],
  skins: [
    [0.2, 2.4, "SKINS: the cards flip over to this gun's 14 skins (the 4 crates + the Koi bundle)"],
    [2.4, 4.1, "A NEW skin: the pink tag pops off once you look at it"],
    [4.1, 7.2, "Click a skin you own to wear it: the tick splats onto the card (no Equip button)"],
    [7.2, 9.9, "More than fit? The grid scrolls (wheel, drag or D-pad), with a goo bounce at the end"],
    [9.9, 11.7, "A locked skin says which crate it drops from"],
    [11.7, 14.9, "A bundle skin: IN BUNDLE opens that bundle's card (Robux)"],
    [14.9, 17.5, "WEAPONS flips back · the AK now wears Rice Paper: its card, the render and PREVIEW show it"],
  ],
  preview: [
    [0.2, 3.0, "PREVIEW: an ink splat wipes you into the try-out room"],
    [3.0, 6.1, "Test fire it before you buy"],
    [6.1, 8.3, "Back: the splat wipes you back to the list, as you left it"],
    [8.3, 10.5, "The + buttons stay \"coming soon\" until you say"],
    [10.5, 15.5, "✕ (or Backspace / B): the content falls away and the panel shrinks back into WEAPONS"],
  ],
  passives: [
    [0.2, 2.1, "Passives: three per weapon, unlocked at 10 / 50 / 150 kills with it"],
    [2.1, 4.7, "Hover one for what it does and its real numbers · a locked one says how many kills it needs"],
    [4.7, 8.9, "Two can be on at a time: a third says turn one off first"],
    [8.9, 12.3, "Turn one off, another on: gold pours into the badge, and the numbers it changes turn green"],
    [12.3, 15.5, "Something NEW inside? A pink dot on the tab and on the card"],
    [15.5, 17.5, "…and a NEW tag on the passive itself, gone once you've looked"],
    [17.5, 22.6, "ⓘ flips the panel to the extra numbers · green = changed by a passive you have on (Extended Clip: MAG 16)"],
  ],
  edge: [
    [0.2, 3.5, "A search that finds nothing says so (0 found)"],
    [3.5, 4.5, "Backspace / B clears it"],
    [4.5, 7.5, "If the server says no, nothing changes: same coins, still locked"],
    [7.5, 9.4, "…its reason shows in red · extra clicks while BUYING… do nothing"],
    [9.4, 13.9, "The SOON ability slots: COMING SOON, and the button says so"],
    [13.9, 16.5, "Backspace / B always goes back one step: dropdown → info → search → skins → close"],
  ],
  gamepad: [
    [0.1, 3.7, "Console: the D-pad walks the cards, the selection follows (the prompt bar shows the buttons)"],
    [3.7, 7.4, "LB / RB switch tabs, the pill gloops along"],
    [7.4, 10.8, "A on a card jumps to its buttons (SKINS, PREVIEW) · the D-pad walks along them"],
    [10.8, 14.7, "Up reaches the passives: the tooltip opens on focus · A puts one on · a locked one shakes"],
    [14.7, 18.1, "Every button can be reached · A on SKINS flips to the skins"],
    [18.1, 21.0, "B goes back one step at a time, then closes the screen"],
  ],
};
const STEPS = { walkthrough: [
  [0, 6.2, "STEP 1 / 13", "Open it from the lobby"], [6.2, 14.6, "STEP 2 / 13", "The parts"], [14.6, 21.2, "STEP 3 / 13", "Pick a card"],
  [21.2, 28.4, "STEP 4 / 13", "Tabs"], [28.4, 36.9, "STEP 5 / 13", "Sort and filter"], [36.9, 41.5, "STEP 6 / 13", "Search"],
  [41.5, 52.2, "STEP 7 / 13", "Buy"], [52.2, 63.8, "STEP 8 / 13", "Skins"], [63.8, 71.6, "STEP 9 / 13", "Passives and ⓘ"],
  [71.6, 78.4, "STEP 10 / 13", "PREVIEW"], [78.4, 85.8, "STEP 11 / 13", "Console"], [85.8, 93.2, "STEP 12 / 13", "Phone"],
  [93.2, 98.4, "STEP 13 / 13", "Close"],
] };
const DURATIONS = Object.fromEntries(Object.entries(DEMOS).map(([k, d]) => [k, d.dur]));

function stepCursor() {
  const c = S.cur;
  const u = inOutSine(seg(S.t, c.at, c.dur));
  c.x = lerp(c.fx, c.tx, u); c.y = lerp(c.fy, c.ty, u);
  if (S.demo) pointerMove(c.x, c.y);
}
function renderDemo(t) {
  const c = S.cur;
  if (S.demo && !DEMOS[S.demo].noCursor && !S.hideCursor) { setD(cursorE, true); setT(cursorE, `translate(${f3(c.x - 4)}px, ${f3(c.y - 2)}px) scale(${f3(punch(t - S.clickAt, 0.85, 1))})`); }
  else setD(cursorE, false);
  const ra = t - S.clickAt;
  setO(rippleE, ra < 0.35 ? 0.9 * (1 - ra / 0.35) : 0); rippleE.style.left = c.x + "px"; rippleE.style.top = c.y + "px"; setT(rippleE, `scale(${f3(0.4 + ra * 3)})`);
  const ka = t - S.chipAt;
  setO(keychip, S.chip && ka < 1.4 ? 1 - seg(ka, 1.1, 0.3) : 0);
  if (S.chip) { setTx(keychip.firstChild, S.chip.k); setTx(keychip.lastChild, S.chip.what); }
  // which game sound plays (AudioConfig cue names), newest first
  sfxChips.forEach((ch, i) => {
    const q = S.demo && S.captions ? S.sfx[i] : null, age = q ? t - q.at : 9;
    setD(ch, !!q && age < 1.1); if (!q || age >= 1.1) return;
    setTx(ch, "♪ " + q.name); setO(ch, (1 - seg(age, 0.8, 0.3)) * seg(age, 0, 0.05)); setT(ch, `translateY(${f3(-8 * (1 - outCubic(seg(age, 0, 0.2))))}px)`);
  });
  // the walkthrough's step chip (top left of the preview)
  const st = S.demo && S.captions ? (STEPS[S.demo] || []).find(([a, b]) => t >= a && t < b) : null;
  setO(stepE, st ? Math.min(seg(t, st[0], 0.25), 1 - seg(t, st[1] - 0.2, 0.2)) : 0);
  if (st) { setTx(stepE.firstChild, st[2]); setTx(stepE.lastChild, st[3]); }
  // numbered pins over the parts (walkthrough step 2 and the page's overview still)
  setD(pinLayer, !!S.pins);
  if (S.pins) pinEls.forEach((p, i) => { const pa = t - S.pins.at - i * S.pins.gap, out = S.pins.until ? seg(t, S.pins.until, 0.3) : 0;
    setT(p, `translateY(-50%) scale(${f3(Math.max(0, outBack(seg(pa, 0, 0.3), 2.2)) * (1 - out))})`); setO(p, seg(pa, 0, 0.08) * (1 - out)); });
  const caps = S.demo && S.captions ? CAPTIONS[S.demo] || [] : [];
  const cap = caps.find(([a, b]) => t >= a && t < b);
  if (cap) { setTx(captionE, cap[2]); setO(captionE, Math.min(seg(t, cap[0], 0.2), 1 - seg(t, cap[1] - 0.2, 0.2))); } else setO(captionE, 0);
}

// ---------------------------------------------------------------- clock
function resetScene(opt = {}) {
  S && S.cards && S.cards.forEach((c) => c.e.remove());
  if (S) for (const k of Object.keys(S)) if (k.startsWith("burst_")) { S[k].blobs.forEach((g) => g.remove()); S[k].stamp.remove(); }
  fxE.innerHTML = "";
  [ddRar, ddOwn].forEach((d) => { d.hiI = -1; d.hiY = null; d.hiAt = -10; });
  btnEls.forEach((B) => { B.lr = null; B.html = null; B.rollAt = -10; });
  S = freshState(opt);
  setDevice(opt.device || (opt.demo ? "off" : DEV.user), true);
  S.prevFramePos = null;
  if (opt.open) { S.cards.clear(); rebuild("open"); S.cards.forEach((c) => (c.bornAt = -10)); setSel(opt.sel || S.equip.Primary, true); S.selAt = -10; S.openAt = -10; }
  if (opt.demo) { S.demo = opt.demo; S.events = DEMOS[opt.demo].ev.map((e) => ({ ...e })).sort((a, b) => a.t - b.t); S.cur.x = S.cur.tx = S.cur.fx = opt.cx ?? 1500; S.cur.y = S.cur.ty = S.cur.fy = opt.cy ?? 760; }
  render();
}
function advanceTo(T) {
  if (T < S.t - 1e-9) { const d = S.demo, c = S.captions; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = c; }
  while (S.t < T - 1e-9) {
    S.t = Math.min(T, S.t + DT);
    stepCursor();
    while (S.events.length && S.events[0].t <= S.t + 1e-9) runEvent(S.events.shift());
    if (S.buyingId && S.t - S.buyingAt >= 0.5) landPurchase();
    stepMotion();
  }
  render();
}
let live = { playing: true, last: performance.now() };
const PAD_BTN = { 0: "PadA", 1: "PadB", 2: "PadX", 3: "PadY", 4: "PadLB", 5: "PadRB", 7: "PadRT", 12: "PadUp", 13: "PadDown", 14: "PadLeft", 15: "PadRight" };
const padWas = {};
function pollPads() {
  const pads = navigator.getGamepads ? navigator.getGamepads() : [];
  for (const gp of pads) { if (!gp) continue;
    for (const [b, key] of Object.entries(PAD_BTN)) { const down = !!(gp.buttons[b] && gp.buttons[b].pressed), id = gp.index + ":" + b; if (down && !padWas[id] && !S.demo) keyDown(key); padWas[id] = down; }
    const ax = gp.axes[0] || 0, ay = gp.axes[1] || 0, dir = Math.abs(ax) > 0.6 ? (ax > 0 ? "PadRight" : "PadLeft") : Math.abs(ay) > 0.6 ? (ay > 0 ? "PadDown" : "PadUp") : null, sid = gp.index + ":stick";
    if (dir && padWas[sid] !== dir && !S.demo) keyDown(dir); padWas[sid] = dir; }
}
function frame(now) {
  const dt = Math.min(0.05, (now - live.last) / 1000); live.last = now;
  if (!window.__recording) pollPads();
  if (!window.__recording && live.playing) {
    if (S.demo) { advanceTo(Math.min(S.t + dt * (DEMOS[S.demo].slow || 1), DEMOS[S.demo].dur)); if (S.t >= DEMOS[S.demo].dur - 1e-6) endDemo(); }
    else { S.t += dt; render(); }
  }
  requestAnimationFrame(frame);
}
function endDemo() { resetScene({ open: true }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); }
function toDesign(ev) { const r = stage.getBoundingClientRect(); const k = r.width / W; return { x: (ev.clientX - r.left) / k, y: (ev.clientY - r.top) / k }; }
function fit() {
  const kw = (wrapE.clientWidth || W) / W;
  demoUI.style.setProperty("--kw", kw);
  if (DEV.name !== "off") { layoutDevice(); return; }
  stage.style.transform = ""; stage.dataset.k = kw; stage.style.setProperty("--k", kw);
}
function wireLive() {
  const wrap = document.getElementById("stageWrap");
  window.addEventListener("resize", fit); fit();
  if (!wrap) return;
  wrap.addEventListener("pointermove", (ev) => { if (S.demo) return; const p = toDesign(ev); pointerMove(p.x, p.y); });
  wrap.addEventListener("pointerdown", (ev) => { if (S.demo) endDemo(); const p = toDesign(ev); pointerDown(p.x, p.y); wrap.focus(); });
  wrap.addEventListener("wheel", (ev) => { if (S.demo || !S.open) return; const p = toDesign(ev); if (inR(p.x, p.y, 0, GRID_TOP, 805, GRID_BOT - GRID_TOP)) { ev.preventDefault(); wheel(Math.sign(ev.deltaY) * 140); } }, { passive: false });
  wrap.addEventListener("keydown", (ev) => { if (S.demo) return; const k = ev.key; if (["Tab", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Escape", "Enter", "Backspace"].includes(k) || k.length === 1) { ev.preventDefault(); keyDown(k); } });
  document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => {
    const d = b.dataset.demo; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = true; live.playing = true;
    document.querySelectorAll("[data-demo]").forEach((x) => x.setAttribute("aria-pressed", x === b ? "true" : "false"));
  }));
  const reset = document.getElementById("resetBtn"); if (reset) reset.addEventListener("click", () => resetScene({ open: true }));
  document.querySelectorAll("[data-dev]").forEach((b) => b.addEventListener("click", () => {
    DEV.user = b.dataset.dev; if (S.demo) endDemo(); else setDevice(DEV.user);
    document.querySelectorAll("[data-dev]").forEach((x) => x.setAttribute("aria-pressed", x === b ? "true" : "false"));
  }));
}
resetScene({ open: true });
wireLive();
requestAnimationFrame(frame);
window.__lo = {
  demo(name, captions = true) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = captions; return name; },
  run(t) { advanceTo(t); return S.t; },
  still(name, t) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = false; advanceTo(t); cursorE.style.display = "none"; return S.t; },
  durations: DURATIONS,
  state: () => S,
  device(name) { setDevice(name); return DEV.name; },
  opt(o = {}) { Object.assign(OPT, o); stage.classList.toggle("labels-small", OPT.labels === "small"); render(); return { ...OPT }; },
  pointer(x, y) { const c = S.cur; c.x = c.fx = c.tx = x; c.y = c.fy = c.ty = y; pointerMove(x, y); return S.hover; },
  pins(on = true) { S.pins = on ? { at: S.t - 20, gap: 0, until: 0 } : null; render(); return !!S.pins; },
};
// ready once the Fredoka face and every picture have loaded (font-display: block hides text while loading)
Promise.all([
  document.fonts ? document.fonts.load('40px "FredokaLocal"').catch(() => {}) : null,
  ...[...document.images].map((i) => (i.decode ? i.decode().catch(() => {}) : null)),
]).then(() => { tagTypeTx._w = null; render(); window.isReady = true; });
// the type tag is sized to its text: measure again once the font is in (the page also waits on lazy figures)
if (document.fonts) document.fonts.load('40px "FredokaLocal"').then(() => { tagTypeTx._w = null; }).catch(() => {});
