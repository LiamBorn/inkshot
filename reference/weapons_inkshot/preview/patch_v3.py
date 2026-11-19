# Plan v3 (2026-10-29): the frame lost its slime border (Figma 1404:445 is now a rounded panel: 10 px #BFBFBF edge,
# 50 px corners) and its Coins / Gems holders moved (1423:45 / 1423:38). This patch moves the preview engine onto it:
#   - the panel replaces the slime border; it grows out of the lobby's WEAPONS button as a goo blob and shrinks back in
#   - every button gets the same motion language: eased hover lift, a shine sweep, press squash, an ink splash in its
#     colour on release, label rolls, disabled wiggles (PLAN.md §6)
#   - screens: the board on 7 devices (the panel fits the screen, the content fits the safe area) + phone mode (§8)
#   - demos: open (new), buttons, scaling, walkthrough (new); goo removed (it showed the slime border)
# Run once on the v2 engine (v2_backup/ holds the files from before): python3 preview/patch_v3.py
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src", "weapons.js")
src = open(P, encoding="utf-8").read()

def rep(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        raise SystemExit(f"expected {count} x, found {n}:\n{old[:160]}")
    src = src.replace(old, new)

def rep_re(pat, new, count=1):
    global src
    found = re.findall(pat, src, flags=re.S)
    if len(found) != count:
        raise SystemExit(f"regex expected {count}, found {len(found)}: {pat[:120]}")
    src = re.sub(pat, new, src, flags=re.S)

# ---------------------------------------------------------------- header comment
rep("""// Weapons (Figma 1404:444, Splatoon UI → InkShot) rebuilt at 1920 x 1080 with the game's items, animated with ink /
// goo effects and fully clickable.""", """// Weapons (Figma 1404:444, Splatoon UI → InkShot) rebuilt at 1920 x 1080 with the game's items, animated with ink /
// goo effects and fully clickable. Plan v3 (2026-10-29): the rounded panel, every button's motion, 7 device screens.""")

# ---------------------------------------------------------------- easing
rep("""const inCubic = (u) => u * u * u;""", """const inCubic = (u) => u * u * u;
const inBack = (u, s = 1.70158) => (s + 1) * u * u * u - s * u * u;
const mixHex = (a, b, u) => { const p = (h, i) => parseInt(h.slice(1 + 2 * i, 3 + 2 * i), 16); return "#" + [0, 1, 2].map((i) => Math.round(lerp(p(a, i), p(b, i), clamp(u, 0, 1))).toString(16).padStart(2, "0")).join(""); };""")

# ---------------------------------------------------------------- constants
rep("""const DRIPS = [[29, 147, 49, 71], [165, 62, 84, 75], [291, 60, 61, 68], [449, 89, 70, 143], [510, 80, 65, 121], [656, 42, 66, 87],
  [868, 48, 67, 36], [1175, 58, 66, 72], [1422, 48, 52, 73], [1535, 82, 86, 143], [1743, 106, 60, 69]];
const COIN_AT = { x: 1214, y: 108 };""", """const LOBBY_BTN = { x: 532, y: 940, w: 160, h: 120 };   // the lobby's WEAPONS button: the panel grows out of it and back in
const COIN_AT = { x: 1200, y: 108 };
// press splashes: [light, dark] ink per button colour (PLAN §6)
const INK = { red: ["#ff6a84", "#c40a33"], gold: ["#ffe066", "#d98a00"], blue: ["#7ad3ff", "#1667d6"], green: ["#6ef27a", "#11962a"],
  purple: ["#d07bff", "#5d00b8"], white: ["#ffffff", "#aab8ca"], grey: ["#d0d4d9", "#6b7077"], pink: ["#ff8af2", "#b8009f"] };
let PHONE = false;   // phone mode (screens under 500 pt tall): bigger small texts, touch instead of hover (PLAN §8)""")

# ---------------------------------------------------------------- DOM helpers: the shine sweep
rep("""const maskDiv = (parent, cls, src, color) => {""", """// the shine: a white band that sweeps across a button once on hover (and on some buttons now and then)
const mkShine = (parent) => { const w = el("div", "shw", parent); return el("div", "sh", w); };
const maskDiv = (parent, cls, src, color) => {""")

# the lobby button gets a shine; the dim over the lobby
rep("""img(lobbyBtn, "guns/InkAK.png", "", { left: "18px", top: "8px", width: "124px", height: "70px", objectFit: "contain", transform: "rotate(-18deg)" });
""", """img(lobbyBtn, "guns/InkAK.png", "", { left: "18px", top: "8px", width: "124px", height: "70px", objectFit: "contain", transform: "rotate(-18deg)" });
const lobbySh = mkShine(lobbyBtn.querySelector(".plate"));
const dimE = el("div", "scrdim", stage);   // the lobby dims while the screen is open
""")

# ---------------------------------------------------------------- the panel replaces the slime border
rep_re(r"""const scr = el\("div", "W", stage\);
const bgE = el\("div", "bg", scr\);.*?const glints = \[.*?\n""", """const scr = el("div", "W", stage);
// the panel (Figma "Background" 1404:445): the game view inside a 10 px #BFBFBF edge with 50 px corners. On open it grows
// out of the lobby's WEAPONS button as a goo blob (the button's blue jelly fades into the sky) and lands with a wobble;
// on close it shrinks back into the button.
const panelE = el("div", "panel", scr);
const bgE = el("div", "bg", panelE); bgE.style.backgroundImage = `url(${ASSET("bg.jpg")})`;
el("div", "bgshade", panelE);
const jellyE = el("div", "jelly", panelE);
const edgeE = el("div", "edge", panelE);
""")

# header: the title's shine; the ✕ drawn so its X can turn
rep("""const titleE = img(scr, "title.svg", "", { left: "31px", top: "74px", width: "251px", height: "88px" });
const closeE = img(scr, "close.svg", "", { left: "1728px", top: "77px", width: "161px", height: "53px" });""",
"""const titleE = img(scr, "title.svg", "", { left: "31px", top: "74px", width: "251px", height: "88px" });
const titleShine = maskDiv(scr, "tshine", "title.svg", ""); Object.assign(titleShine.style, { left: "31px", top: "74px", width: "251px", height: "88px" });
// ✕ (Figma "Close Button" 1404:660: #ff3d5e → #e8163f, r 3.9, a white X with a 7 px stroke); the X turns a quarter on hover
const closeE = box(scr, "xbtn", 1731, 83, 161, 51);
const closeX = el("div", "x", closeE, `<svg width="31" height="30" viewBox="0 0 31 30"><path d="M5.5 5l20 20M25.5 5l-20 20" stroke="#fff" stroke-width="7" stroke-linecap="round"/></svg>`);
const closeSh = mkShine(closeE);""")

# currency holders: Figma 1423:45 / 1423:38 boxes; the + turns on hover, the icon hops on a press
rep("""  const n = box(c, "n tx", numBox[0], numBox[1], numBox[2], 0, "0");
  img(c, icon, "", { left: iconBox[0] + "px", top: iconBox[1] + "px", width: iconBox[2] + "px", height: iconBox[2] + "px" });
  const m = box(c, "more", moreBox[0], moreBox[1], moreBox[2], moreBox[2]);
  img(m, more, "");
  el("div", "", m, `<svg width="19" height="18" viewBox="0 0 19 18"><path d="M9.5 2v14M2.5 9h14" stroke="#1a1a1a" stroke-width="4.5" stroke-linecap="round"/></svg>`).style.cssText = "position:absolute;inset:0;display:flex;align-items:center;justify-content:center";
  const flash = box(c, "hold", hold[0], hold[1], hold[2], hold[3]); flash.style.background = "#ff2b4a"; flash.style.opacity = 0;
  return { c, n, m, flash };
};
const coinE = mkCur(0, 0, [1215, 82, 233, 52], "coin.png", [1185, 79, 58], [1244, 86, 148], [1401, 87, 42], "more_gold.png");
const gemE = mkCur(0, 0, [1489, 83, 230, 51], "gem.png", [1456, 75, 67], [1520, 86, 130], [1673, 88, 41], "more_blue.png");""",
"""  const n = box(c, "n tx", numBox[0], numBox[1], numBox[2], 0, "0");
  const ic = img(c, icon, "", { left: iconBox[0] + "px", top: iconBox[1] + "px", width: iconBox[2] + "px", height: iconBox[2] + "px", transformOrigin: "50% 100%" });
  const m = box(c, "more", moreBox[0], moreBox[1], moreBox[2], moreBox[2]);
  img(m, more, "");
  const plus = el("div", "plus", m, `<svg width="19" height="18" viewBox="0 0 19 18"><path d="M9.5 2v14M2.5 9h14" stroke="#1a1a1a" stroke-width="4.5" stroke-linecap="round"/></svg>`);
  const sh = mkShine(m);
  const flash = box(c, "hold", hold[0], hold[1], hold[2], hold[3]); flash.style.background = "#ff2b4a"; flash.style.opacity = 0;
  return { c, n, m, flash, ic, plus, sh };
};
const coinE = mkCur(0, 0, [1200.6, 82.9, 233.4, 51.6], "coin.png", [1171, 79.5, 57.8], [1229.8, 86.9, 147.6], [1387.2, 87.8, 42], "more_gold.png");
const gemE = mkCur(0, 0, [1474.7, 83.8, 230.3, 51], "gem.png", [1442, 76, 66.9], [1506, 87, 130], [1658.8, 88.6, 41.4], "more_blue.png");""")

# tabs / filters / search get shines; the filter values can roll
rep("""  const b = box(scr, "bx tab", TAB_X[i], TAB_Y, TAB_W, TAB_H);
  return { b };""", """  const b = box(scr, "bx tab", TAB_X[i], TAB_Y, TAB_W, TAB_H);
  return { b, sh: mkShine(b) };""")
rep("""  const vb = box(b, "vb", vbX, 10, vbW, 24); const v = el("div", "v tx", vb, "");
  const ch = img(b, "chev.svg", "chev", { left: (w - 22) + "px" });
  return { b, v, ch, vb };""", """  const vb = box(b, "vb", vbX, 10, vbW, 24); const v = el("div", "v tx", vb, ""), v2 = el("div", "v tx", vb, "");
  const ch = img(b, "chev.svg", "chev", { left: (w - 22) + "px" });
  return { b, v, v2, ch, vb, sh: mkShine(b) };""")
rep("""img(searchE, "mag.svg", "mag");""", """const searchMag = img(searchE, "mag.svg", "mag");
const searchSh = mkShine(searchE);""")

# passive badges: a round shine
rep("""  const nw = el("div", "nw tx", p, "NEW");
  return { p, fill, ic, num, tk, nw };""", """  const nw = el("div", "nw tx", p, "NEW");
  return { p, fill, ic, num, tk, nw, sh: mkShine(p) };""")

# action buttons: labels inside a clip so they can roll; a shine
rep("""  const tx = el("div", "tx", b, ""); const ring = el("div", "ring", b); const dot = el("div", "dot", b);
  return { b, tx, ring, dot };""", """  const lw = el("div", "lw", b); const tx = el("div", "tx", lw, ""), tx2 = el("div", "tx", lw, "");
  const sh = mkShine(b); const ring = el("div", "ring", b); const dot = el("div", "dot", b);
  return { b, tx, tx2, sh, ring, dot };""")

# dropdowns: a highlight that slides under the hovered option
rep("""  const d = box(scr, "dd", x, 271, 135, 8 + opts.length * 31);
  const optEls""", """  const d = box(scr, "dd", x, 271, 135, 8 + opts.length * 31);
  const hi = box(d, "hi", 4, 4, 127, 24);
  const optEls""")
rep("""  return { d, optEls, drip, h: 8 + opts.length * 31 };""", """  return { d, optEls, drip, hi, hiI: -1, hiY: null, hiFrom: 4, hiAt: -10, h: 8 + opts.length * 31 };""")

# the ink splashes live on the stage (they also play while the screen is closed: the WEAPONS press)
rep("""const fxE = el("div", "L", scr); fxE.style.zIndex = 8;""", """const fxE = el("div", "L", stage); fxE.style.zIndex = 8;""")

# try-out BACK: a shine
rep("""const tryBack = el("div", "back", tryE, `<div class="tx">BACK</div>`);""", """const tryBack = el("div", "back", tryE, `<div class="tx">BACK</div>`);
const tryBackSh = mkShine(tryBack);""")

# demo layer: captions, key chips and sound chips sit on the preview (not on the board), so they keep their size when
# the board shrinks onto a device; numbered pins for the walkthrough's overview
rep("""const rippleE = el("div", "ripple", stage);
const keychip = el("div", "keychip", stage, `<span class="keycap"></span><span class="what"></span>`);
const captionE = el("div", "caption", stage);
const sfxE = el("div", "sfxchips", stage); const sfxChips = [0, 1, 2].map(() => el("div", "c", sfxE, ""));""",
"""const rippleE = el("div", "ripple", stage);
const wrapE = document.getElementById("stageWrap") || stage.parentElement;
const demoUI = el("div", "demoui", wrapE);
const keychip = el("div", "keychip", demoUI, `<span class="keycap"></span><span class="what"></span>`);
const captionE = el("div", "caption", demoUI);
const sfxE = el("div", "sfxchips", demoUI); const sfxChips = [0, 1, 2].map(() => el("div", "c", sfxE, ""));
const stepE = el("div", "stepchip", demoUI, `<span class="n"></span><span class="w"></span>`);
// the walkthrough's parts, numbered (design px of the board; label left edge, middle)
const PINS = [[285, 118, "Title"], [1300, 168, "Coins +"], [1580, 168, "Gems +"], [1762, 168, "Close"], [768, 188, "Tabs"],
  [96, 298, "Sort + filter"], [560, 298, "Search"], [250, 712, "Cards"], [1100, 384, "Name + tags"], [1100, 520, "Stats"],
  [1530, 268, "Level (kills)"], [1588, 446, "Passives"], [1330, 700, "The gun"], [838, 800, "Buttons"], [838, 1040, "Description"],
  [1640, 862, "ⓘ extra numbers"]];
const pinLayer = el("div", "pins", demoUI);
const pinEls = PINS.map(([x, y, w], i) => { const p = el("div", "pin", pinLayer, `<b>${i + 1}</b><span>${w}</span>`); p.style.left = x + "px"; p.style.top = y + "px"; return p; });""")

# ---------------------------------------------------------------- state
rep("""    unlockAt: {}, equipAt: {}, press: {}, hover: null, toasts: [], fx: [],""", """    unlockAt: {}, equipAt: {}, press: {}, hover: null, toasts: [], fx: [],
    panelAt: opt.open ? -10 : -10, catchAt: -10, hov: {}, hot: null, pops: [], hopAt: {}, chev: {}, vroll: {}, nope: null, focusAt: -10,
    px: 0, py: 0, tipTap: null, pins: null, hideCursor: false, step: null,""")

# ---------------------------------------------------------------- open / close, chevrons, rolls, disabled presses
rep("""function openDD(which) { S.press["dd:" + which] = S.t; if (S.dd === which) { closeDD(); return; } if (S.dd) closeDD(); S.dd = which; S.ddAt = S.t; sfx("UiDrip"); }
function closeDD() { if (!S.dd) return; S.ddWas = S.dd; S.ddCloseAt = S.t; S.dd = null; }""",
"""function openDD(which) { S.press["dd:" + which] = S.t; if (S.dd === which) { closeDD(); return; } if (S.dd) closeDD(); S.dd = which; S.ddAt = S.t; S.chev[which] = { open: true, at: S.t }; sfx("UiDrip"); }
function closeDD() { if (!S.dd) return; S.chev[S.dd] = { open: false, at: S.t }; S.ddWas = S.dd; S.ddCloseAt = S.t; S.dd = null; }""")
rep("""  S.press["opt:" + which + ":" + v] = S.t;
  if (which === "rarity") S.rar = v; else S.own = v; sfx("UiClick");""", """  S.press["opt:" + which + ":" + v] = S.t;
  const old = which === "rarity" ? S.rar : S.own; if (old !== v) S.vroll[which] = { old, at: S.t };   // the value rolls over
  if (which === "rarity") S.rar = v; else S.own = v; sfx("UiClick");""")
rep("""function press(role) {
  S.press["btn:" + role] = S.t;
  const it = curItem();""", """function press(role) {
  S.press["btn:" + role] = S.t;
  const it = curItem();
  const bt = buttonsNow().find((q) => q.role === role);
  if (bt && bt.off) { S.nope = { role, at: S.t }; if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); } return; }   // EQUIPPED / COMING SOON: a wiggle""")
rep("""function openScreen() { if (S.open) return; S.open = true; S.openAt = S.t; S.closing = false;""",
    """function openScreen() { if (S.open) return; S.open = true; S.panelAt = S.t; S.openAt = S.t + 0.6; S.closing = false;""")

# ---------------------------------------------------------------- input: hover keys carry the option; touch has no hover
rep("""function pointerMove(x, y) {
  if (S.pad && !S.demo) { S.pad = false; }
  const h = hit(x, y), was = S.hover;
  S.hover = h ? h.k + ":" + (h.key || h.role || h.which || (h.i ?? "")) : null;""", """function pointerMove(x, y) {
  if (S.pad && !S.demo) { S.pad = false; }
  S.px = x; S.py = y;
  const h = PHONE ? null : hit(x, y), was = S.hover;   // a phone has no hover: taps only (PLAN §8)
  S.hover = h ? h.k + ":" + (h.k === "opt" ? h.which + ":" + h.v : h.key || h.role || h.which || (h.i ?? "")) : null;""")
rep("""function pointerDown(x, y) {
  const h = hit(x, y);
  if (S.dd && (!h || (h.k !== "opt" && h.k !== "dd"))) closeDD();
  if (!h) { S.focus = false; return; }
  if (h.k !== "search") S.focus = false;""", """function pointerDown(x, y) {
  const h = hit(x, y);
  if (S.dd && (!h || (h.k !== "opt" && h.k !== "dd"))) closeDD();
  if (!h) { S.focus = false; S.tipTap = null; return; }
  if (h.k !== "search") S.focus = false;
  if (h.k !== "pas") S.tipTap = null;
  popFor(h, x, y);""")
rep("""  else if (h.k === "search") { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }
  else if (h.k === "btn") press(h.role);""", """  else if (h.k === "search") { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }
  else if (h.k === "btn") press(h.role);""")
rep("""  else if (h.k === "pas") togglePassive(h.i);""", """  else if (h.k === "pas") { if (PHONE && S.tipTap !== h.i) { S.tipTap = h.i; S.tipAt = S.t; sfx("UiHover"); return; } togglePassive(h.i); }   // touch: the first tap shows the tooltip""")
rep("""  if (key === "/") { if (S.open && !S.tryOn) { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); } return; }""",
    """  if (key === "/") { if (S.open && !S.tryOn) { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); } return; }""")
rep("""      if (f === "search") { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }   // the console's own keyboard opens here""",
    """      if (f === "search") { if (!S.focus) S.focusAt = S.t; S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }   // the console's own keyboard opens here""")
# phones: bigger invisible hit pads on the small buttons that have room around them (PLAN §8)
rep("""  if (inR(x, y, 1728, 77, 161, 53)) return { k: "close" };
  if (inR(x, y, 1401, 87, 42, 42)) return { k: "add", which: "coin" };
  if (inR(x, y, 1673, 88, 41, 41)) return { k: "add", which: "gem" };""", """  const pd = PHONE ? 1 : 0;   // touch pads: ✕, + and ⓘ grow to about 44 pt where nothing else is
  if (inR(x, y, 1731 - 10 * pd, 83 - 30 * pd, 161 + 20 * pd, 51 + 60 * pd)) return { k: "close" };
  if (inR(x, y, 1387 - 14 * pd, 88 - 34 * pd, 42 + 28 * pd, 42 + 70 * pd)) return { k: "add", which: "coin" };
  if (inR(x, y, 1659 - 14 * pd, 89 - 34 * pd, 41 + 28 * pd, 41 + 70 * pd)) return { k: "add", which: "gem" };""")
rep("""  if (inR(x, y, 1840, 870, 45, 49)) return { k: "info" };""", """  if (inR(x, y, 1840 - 20 * pd, 870 - 30 * pd, 45 + 40 * pd, 49 + 40 * pd)) return { k: "info" };""")
rep("""  if (S.lvlShown) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X + i * 50, PAS_Y, 40, 40)) return { k: "pas", i };""",
    """  if (S.lvlShown) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X + i * 50 - 5 * pd, PAS_Y - 26 * pd, 40 + 10 * pd, 40 + 52 * pd)) return { k: "pas", i };""")

# the pad's A press splashes too
rep("""function padKey(k) {
  if (!S.pad) { S.pad = true; S.padAt = S.t; }""", """function padKey(k) {
  if (!S.pad) { S.pad = true; S.padAt = S.t; }
  if (k === "PadA" && S.open && !S.tryOn && !S.closing) { const R = pfRectOf(S.pf), h = pfHit(); if (R && h) popFor(h, R.x + R.w / 2, R.y + R.h / 2); }""")

# ---------------------------------------------------------------- motion helpers (hover clocks, shines, splashes)
rep("""// ---------------------------------------------------------------- render helpers""", """// ---------------------------------------------------------------- button motion (PLAN §6): one language for every button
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
  } else if (h.k === "pas") { const it = curItem(); if (!it || (S.kills[it.id] || 0) < LEVELS[h.i] || (PHONE && S.tipTap !== h.i)) return; c = "gold"; }
  if (c) inkPop(x, y, c, n);
}

// ---------------------------------------------------------------- render helpers""")

# ---------------------------------------------------------------- render(): hover clocks, the lobby button, the panel
rep("""function render() {
  const t = S.t;
  const open = S.open;
  setD(lobbyE, true); setD(lobbyBtn, true);
  const lb = punch(t - (S.press.lobbybtn ?? -10));
  setT(lobbyBtn, `scale(${f3(lb * (S.hover === "lobbybtn:" ? 1.05 : 1))})`);
  if (!open) { setD(scr, false); renderTry(t); renderToasts(t); renderDemo(t); return; }
  setD(scr, true);
  const a = t - S.openAt;                          // opening age (-10 = already open)
  const ca = S.closing ? t - S.closeAt : -1;       // closing age
  const CL = (d, delay = 0) => (ca < 0 ? 0 : outCubic(seg(ca, delay, d)));  // 0 → 1 while closing
  if (S.closing && ca > 0.75) { S.open = false; S.closing = false; setD(scr, false); }
""", """function render() {
  const t = S.t;
  // hover / pad focus clocks: whatever is under the pointer (or the pad's focus ring) eases in and out
  const hot = S.pad && S.open && !S.tryOn && !S.closing ? padHot() : S.hover;
  if (hot !== S.hot) { if (S.hot) S.hov[S.hot] = { on: false, at: t }; if (hot) S.hov[hot] = { on: true, at: t }; S.hot = hot; }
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
""")

rep_re(r"""  // ---- background \+ slime border
.*?  // ---- header
""", """  // ---- the panel: grows out of the WEAPONS button as a goo blob (x and y on different clocks = the stretch), lands with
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
""")

# title: idle shine every 7 s (and once as it lands); ✕: lift + the X turns; coins / gems: + turns, glints, the icon hops
rep("""  setT(titleE, `translateY(${f3(-120 * (1 - hdr(0.3)) - 160 * CL(0.3))}px) rotate(${f3(-6 * (1 - hdr(0.3)))}deg)`); setO(titleE, 1 - CL(0.25));
  setT(closeE, `scale(${f3(Math.max(0, hdr(0.5)) * punch(t - (S.press.close ?? -10)) * (S.hover === "close:" ? 1.05 : 1) * (1 - CL(0.2)))})`);
  closeE.style.transformOrigin = "50% 50%";""", """  const titleT = `translateY(${f3(-120 * (1 - hdr(0.3)) - 160 * CL(0.3))}px) rotate(${f3(-6 * (1 - hdr(0.3)))}deg)`;
  setT(titleE, titleT); setO(titleE, (a < -5 ? 1 : seg(a, 0.3, 0.1)) * (1 - CL(0.25)));
  { const ts = ((t - (a < -5 ? -3 : S.openAt + 0.75)) % 7 + 7) % 7; setT(titleShine, titleT); setO(titleShine, ts < 0.9 && a > 0.7 - (a < -5 ? 99 : 0) ? 1 - CL(0.2) : 0); titleShine.style.backgroundPositionX = f3(lerp(110, -10, inOutSine(clamp(ts / 0.9, 0, 1)))) + "%"; }
  const xh = hovU("close:");
  setT(closeE, `translateY(${f3(-2 * xh)}px) scale(${f3(Math.max(0, hdr(0.5)) * punch(t - (S.press.close ?? -10)) * (1 + 0.05 * xh) * (1 - CL(0.2)))})`);
  setT(closeX, `rotate(${f3(90 * xh)}deg)`); setShine(closeSh, "close:");""")
rep("""  setT(coinE.c, `translateX(${f3(300 * (1 - curIn(0.38)) + 900 * CL(0.3))}px)`); setO(coinE.c, 1 - CL(0.25));
  setT(gemE.c, `translateX(${f3(300 * (1 - curIn(0.44)) + 900 * CL(0.3, 0.04))}px)`); setO(gemE.c, 1 - CL(0.25, 0.04));""",
"""  setT(coinE.c, `translateX(${f3(300 * (1 - curIn(0.38)) + 900 * CL(0.3))}px)`); setO(coinE.c, (a < -5 ? 1 : seg(a, 0.38, 0.12)) * (1 - CL(0.25)));
  setT(gemE.c, `translateX(${f3(300 * (1 - curIn(0.44)) + 900 * CL(0.3, 0.04))}px)`); setO(gemE.c, (a < -5 ? 1 : seg(a, 0.44, 0.12)) * (1 - CL(0.25, 0.04)));""")
rep("""  for (const [k, cur] of [["coin", coinE], ["gem", gemE]]) setT(cur.m, `scale(${f3(punch(t - (S.press["add:" + k] ?? -10)) * (S.hover === "add:" + k ? 1.1 : 1))})`);""",
"""  for (const [k, cur, ph] of [["coin", coinE, 0], ["gem", gemE, 3]]) {
    const hk = "add:" + k, h = hovU(hk);
    setT(cur.m, `scale(${f3(punch(t - (S.press[hk] ?? -10), 0.8, 1.15) * (1 + 0.12 * h))})`);
    setT(cur.plus, `rotate(${f3(90 * h)}deg)`);
    setShine(cur.sh, hk, idleGlint(6, ph));   // a glint every 6 s, coins and gems 3 s apart
    const hp = t - (S.hopAt[k] ?? -10);   // a press: the coin / gem hops and lands with a squash
    const hy = hp < 0.36 ? -30 * Math.sin(Math.PI * hp / 0.36) : 0, sq = hp >= 0.36 && hp < 0.54 ? 1 + 0.2 * Math.sin(Math.PI * (hp - 0.36) / 0.18) : 1;
    setT(cur.ic, `translateY(${f3(hy)}px) scale(${f3(sq)}, ${f3(2 - sq)})`);
  }""")

# tabs: hover lifts 3 px, the icon wiggles, a shine
rep("""    const p = punch(t - (S.press["tab:" + tb.key] ?? -10));
    const tf = `translateY(${f3(-40 * (1 - u) - 300 * CL(0.25, 0.03 * i))}px) scale(${f3(p)})`;""", """    const p = punch(t - (S.press["tab:" + tb.key] ?? -10));
    const th = hovU("tab:" + tb.key);
    const tf = `translateY(${f3(-40 * (1 - u) - 300 * CL(0.25, 0.03 * i) - 3 * th)}px) scale(${f3(p * (1 + 0.03 * th))})`;
    setShine(e.sh, "tab:" + tb.key);""")
rep("""    setSrc(e.ic, eq.img); e.ic.style.transform = eq.ability ? "" : "rotate(-20deg)";""",
    """    setSrc(e.ic, eqImg(eq)); e.ic.style.transform = `rotate(${f3((eq.ability ? 0 : -20) + 9 * th * Math.sin(t * 9))}deg)`;""")

# filters + search: hover lift, the arrow bobs, it flips on a tween, the values roll, the search ring draws in
rep("""  [[rarF.b, 0.7], [ownF.b, 0.76], [searchE, 0.82]].forEach(([e, d], i) => {
    const u = a < -5 ? 1 : outBack(seg(a, d, 0.32), 2);
    setT(e, `translateY(${f3(-30 * (1 - u) - 300 * CL(0.25, 0.03 * i))}px) scaleY(${f3(clamp(u, 0, 1.2))})`); setO(e, seg(a, d, 0.1));
  });
  setTx(rarF.v, S.rar); setTx(ownF.v, S.own);
  for (const [w, f] of [["rarity", rarF], ["owned", ownF]]) { setT(f.ch, `rotate(${S.dd === w ? 180 : 0}deg)`); f.b.style.scale = f3(punch(t - (S.press["dd:" + w] ?? -10))); }""",
"""  [[rarF.b, 0.7, "dd:rarity"], [ownF.b, 0.76, "dd:owned"], [searchE, 0.82, "search:"]].forEach(([e, d, hk], i) => {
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
  }""")
rep("""  setO(ringE2, S.focus ? 1 : 0);
  searchE.style.scale = f3(punch(t - (S.press.search ?? -10)));""", """  const sh2 = hovU("search:"), ffa = t - S.focusAt, ka = t - S.searchAt;
  setO(ringE2, S.focus ? seg(ffa, 0, 0.12) : 0); setT(ringE2, `scale(${f3(S.focus ? lerp(1.08, 1, outBack(seg(ffa, 0, 0.24), 2)) : 1)})`);   // the ring draws in
  setT(searchMag, `rotate(${f3(-14 * sh2 + (S.focus && ffa < 0.5 ? 10 * Math.sin(ffa * 26) * (1 - ffa / 0.5) : 0))}deg)`);   // the magnifier tilts, then looks around
  searchV.style.scale = f3(S.focus && q ? punch(ka, 0.95, 1.06) : 1);   // each letter pops
  searchE.style.scale = f3(punch(t - (S.press.search ?? -10)) * (1 + 0.02 * sh2));
  setShine(searchSh, "search:");""")

# ---------------------------------------------------------------- cards: eased hover, a lean toward the pointer, a shine
rep("""    const closeA = CL(0.25, 0.02 * (c.idx || 0)); dy += 400 * closeA; op *= 1 - closeA;
    const hov = S.hover === "card:" + key ? 1 : 0;""", """    const closeA = CL(0.25, 0.02 * Math.min(c.idx || 0, 6)); dy += 400 * closeA; op *= 1 - closeA;
    const hov = hovU("card:" + key);
    rot += S.pad ? 0 : hov * clamp((S.px - (c.cx + 87.5)) / 87.5, -1, 1) * 3;   // leans toward the pointer (±3°)
    setShine(c.sh, "card:" + key);""")
rep("""    setT(c.e, `translateY(${f3(dy - hov * 5)}px) scale(${f3(sx * p * (1 + hov * 0.04))}, ${f3(sy * p * (1 + hov * 0.04))}) rotate(${rot}deg)`);""",
    """    setT(c.e, `translateY(${f3(dy - hov * 5)}px) scale(${f3(sx * p * (1 + hov * 0.04))}, ${f3(sy * p * (1 + hov * 0.04))}) rotate(${f3(rot)}deg)`);""")
rep("""    c.e.style.zIndex = isSel ? 3 : hov ? 2 : 1;""", """    c.e.style.zIndex = isSel ? 3 : hov > 0.01 ? 2 : 1;""")
rep("""  c.splat = maskDiv(c.e, "splat", "splat.svg", RARITY[r].ink);
  return c;""", """  c.splat = maskDiv(c.e, "splat", "splat.svg", RARITY[r].ink);
  c.sh = mkShine(c.e);
  return c;""")

# ---------------------------------------------------------------- passives: eased hover with a wobble, a shine; touch tooltip
rep("""      const hov = S.hover === "pas:" + i || S.padTip === i ? 1.08 : 1;
      setT(P.p, `translateX(${f3(shake)}px) scale(${f3(Math.max(0, pu) * (1 - CL(0.2)) * hov * punch(t - (S.press["pas:" + i] ?? -10), 0.85, 1.12))})`);""",
"""      const ph = Math.max(hovU("pas:" + i), PHONE && S.tipTap === i ? 1 : 0), hov = 1 + 0.1 * ph;
      setT(P.p, `translateX(${f3(shake)}px) rotate(${f3(6 * ph * Math.sin(t * 8))}deg) scale(${f3(Math.max(0, pu) * (1 - CL(0.2)) * hov * punch(t - (S.press["pas:" + i] ?? -10), 0.85, 1.12))})`);
      setShine(P.sh, "pas:" + i);""")
rep("""    const ti = S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1;""",
    """    const ti = PHONE ? S.tipTap ?? -1 : S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1;""")
rep("""      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? "ON · click to turn it off" : eqList.length >= PASSIVE_SLOTS ? "Two are on · turn one off first" : "Click to turn it on (2 at a time)");""",
    """      const verb = PHONE ? "tap again" : "click";
      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? `ON · ${verb} to turn it off` : eqList.length >= PASSIVE_SLOTS ? "Two are on · turn one off first" : `${PHONE ? "Tap again" : "Click"} to turn it on (2 at a time)`);""")

# ⓘ: wiggles and glows on hover
rep("""    setT(infoE, `scale(${f3(punch(t - (S.press.info ?? -10), 0.8, 1.15) * (S.hover === "info:" ? 1.1 : 1))})`); infoE.style.filter = S.info ? "drop-shadow(0 0 6px #ffd75a)" : "";""",
    """    const ih = hovU("info:");
    setT(infoE, `rotate(${f3(10 * ih * Math.sin(t * 9))}deg) scale(${f3(punch(t - (S.press.info ?? -10), 0.8, 1.15) * (1 + 0.12 * ih))})`);
    infoE.style.filter = S.info || ih > 0.01 ? `drop-shadow(0 0 ${f3(S.info ? 6 : 8 * ih)}px rgba(255, 215, 90, ${f3(S.info ? 1 : ih)}))` : "";""")

# ---------------------------------------------------------------- the button row: eased hover + brighten, shine, roll, dots, wiggle
rep("""    B.b.className = "ab " + b.face;
    setH(B.tx, (b.coin ? `<img src="${ASSET("coin_small.png")}">` : "") + b.text);""", """    B.b.className = "ab " + b.face;
    const html = (b.coin ? `<img src="${ASSET("coin_small.png")}">` : "") + (b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text);
    if (B.lr === b.role && B.html != null && B.html !== html) { B.old = B.html; B.rollAt = t; }   // same button, new label: it rolls
    B.lr = b.role; B.html = html;
    setH(B.tx, html);
    B.tx.querySelectorAll(".bd").forEach((d, j) => setT(d, `translateY(${f3(-6 * Math.max(0, Math.sin((t - S.buyingAt) * 11 - j * 0.9)))}px)`));
    const ra = t - (B.rollAt ?? -10);
    if (ra < 0.32) { setD(B.tx2, true); setH(B.tx2, B.old); const ou = outCubic(seg(ra, 0, 0.16)); setT(B.tx2, `translateY(${f3(-26 * ou)}px)`); setO(B.tx2, 1 - ou); setT(B.tx, `translateY(${f3(26 * (1 - outBack(seg(ra, 0.05, 0.26), 2)))}px)`); setO(B.tx, seg(ra, 0.05, 0.08)); }
    else { setD(B.tx2, false); setT(B.tx, ""); setO(B.tx, 1); }""")
rep("""    const hov = S.hover === "btn:" + b.role && !b.off ? 1.03 : 1;
    const fail = b.role === "buy" ? Math.min(t - S.failAt, t - (S.shakeAt ?? -10)) : 9;
    const shake = fail < 0.42 ? Math.sin(fail * 58) * 10 * (1 - fail / 0.42) : 0;
    setT(B.b, `translateX(${f3(shake)}px) translateY(${f3(120 * CL(0.25, 0.03 * i))}px) scale(${f3(Math.max(0, appear) * p * hov)})`);""",
"""    const h = b.off ? 0 : hovU("btn:" + b.role);
    const fail = b.role === "buy" ? Math.min(t - S.failAt, t - (S.shakeAt ?? -10)) : 9;
    const shake = fail < 0.42 ? Math.sin(fail * 58) * 10 * (1 - fail / 0.42) : 0;
    const np = S.nope && S.nope.role === b.role ? t - S.nope.at : 9, nope = np < 0.36 ? Math.sin(np * 42) * 3.5 * (1 - np / 0.36) : 0;   // a disabled press wiggles
    setT(B.b, `translateX(${f3(shake)}px) translateY(${f3(120 * CL(0.25, 0.03 * i) - 3 * h)}px) rotate(${f3(nope)}deg) scale(${f3(Math.max(0, appear) * p * (1 + 0.045 * h))})`);
    B.b.style.filter = h > 0.01 ? `brightness(${f3(1 + 0.12 * h)})` : "";
    setShine(B.sh, "btn:" + b.role, b.role === "buy" ? idleGlint(4, 1) : null);   // the price glints every 4 s""")

# ---------------------------------------------------------------- dropdowns: the option highlight slides like goo
rep("""    const opts = w === "rarity" ? RAR_OPTS : OWN_OPTS, cur = w === "rarity" ? S.rar : S.own;
    dd.optEls.forEach((o, i) => {
      const on = opts[i] === cur, hov = S.hover === `opt:${w}`;
      o.style.background = on ? "#fff" : "transparent";
      o.firstChild.style.color = on ? "#111" : "#fff";
      const ou = openNow ? outBack(seg(age, 0.06 + 0.04 * i, 0.2), 2) : 1;
      setT(o, `scale(${f3(ou * punch(t - (S.press[`opt:${w}:${opts[i]}`] ?? -10)))})`); void hov;
    });""", """    const opts = w === "rarity" ? RAR_OPTS : OWN_OPTS, cur = w === "rarity" ? S.rar : S.own;
    const hiI = S.hot && S.hot.startsWith(`opt:${w}:`) ? opts.indexOf(S.hot.split(":")[2]) : -1;
    if (hiI !== dd.hiI) { dd.hiFrom = dd.hiY ?? 4 + Math.max(0, hiI) * 31; dd.hiI = hiI; dd.hiAt = t; }
    const hy = dd.hiI >= 0 ? lerp(dd.hiFrom, 4 + dd.hiI * 31, outBack(seg(t, dd.hiAt, 0.2), 1.6)) : dd.hiY ?? 4;
    dd.hiY = hy; dd.hi.style.top = f3(hy) + "px";
    setO(dd.hi, dd.hiI >= 0 ? seg(t, dd.hiAt, 0.08) : 1 - seg(t, dd.hiAt, 0.12)); setT(dd.hi, `scaleY(${f3(1 + 0.3 * Math.sin(Math.PI * seg(t, dd.hiAt, 0.2)))})`);
    dd.optEls.forEach((o, i) => {
      const on = opts[i] === cur, oh = hovU(`opt:${w}:${opts[i]}`);
      o.style.background = on ? "#fff" : "transparent";
      o.firstChild.style.color = on ? "#111" : "#fff";
      const ou = openNow ? outBack(seg(age, 0.06 + 0.04 * i, 0.2), 2) : 1;
      setT(o, `scale(${f3(ou * punch(t - (S.press[`opt:${w}:${opts[i]}`] ?? -10)) * (1 + 0.05 * oh))})`);
    });""")

# ---------------------------------------------------------------- splashes (renderFx) + the try-out BACK
rep("""function renderFx(t) {
  // flying coins: counter → bought card, on an arc""", """function renderFx(t) {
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
  // flying coins: counter → bought card, on an arc""")
rep("""    setT(tryBack, `scale(${f3(punch(t - (S.press.tryback ?? -10)))})`);""", """    const bh = hovU("tryback:");
    setT(tryBack, `translateY(${f3(-3 * bh)}px) scale(${f3(punch(t - (S.press.tryback ?? -10)) * (1 + 0.05 * bh))})`); setShine(tryBackSh, "tryback:");""")

# toasts are wider in phone mode (bigger text)
rep("""    const w = q.text.length * 11.5 + 60;""", """    const w = (q.text.length * 11.5 + 60) * (PHONE ? 1.22 : 1);""")

# ---------------------------------------------------------------- the demo cursor: hidden on request; the step chip; the pins
rep("""  if (S.demo && !DEMOS[S.demo].noCursor) { setD(cursorE, true);""", """  if (S.demo && !DEMOS[S.demo].noCursor && !S.hideCursor) { setD(cursorE, true);""")
rep("""  const caps = S.demo && S.captions ? CAPTIONS[S.demo] || [] : [];""", """  // the walkthrough's step chip (top left of the preview)
  const st = S.demo && S.captions ? (STEPS[S.demo] || []).find(([a, b]) => t >= a && t < b) : null;
  setO(stepE, st ? Math.min(seg(t, st[0], 0.25), 1 - seg(t, st[1] - 0.2, 0.2)) : 0);
  if (st) { setTx(stepE.firstChild, st[2]); setTx(stepE.lastChild, st[3]); }
  // numbered pins over the parts (walkthrough step 2 and the page's overview still)
  setD(pinLayer, !!S.pins);
  if (S.pins) pinEls.forEach((p, i) => { const pa = t - S.pins.at - i * S.pins.gap, out = S.pins.until ? seg(t, S.pins.until, 0.3) : 0;
    setT(p, `translateY(-50%) scale(${f3(Math.max(0, outBack(seg(pa, 0, 0.3), 2.2)) * (1 - out))})`); setO(p, seg(pa, 0, 0.08) * (1 - out)); });
  const caps = S.demo && S.captions ? CAPTIONS[S.demo] || [] : [];""")

# ---------------------------------------------------------------- reset: dropdown highlights, the device
rep("""  fxE.innerHTML = "";
  S = freshState(opt);""", """  fxE.innerHTML = "";
  [ddRar, ddOwn].forEach((d) => { d.hiI = -1; d.hiY = null; d.hiAt = -10; });
  btnEls.forEach((B) => { B.lr = null; B.html = null; B.rollAt = -10; });
  S = freshState(opt);
  setDevice(opt.device || (opt.demo ? "off" : DEV.user), true);""")

open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")
