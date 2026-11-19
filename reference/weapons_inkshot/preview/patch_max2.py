# Max plan, engine patch 2 (2026-10-28): console / gamepad. A goo focus ring that moves between the tabs, filters,
# cards, passives and buttons; A / B / X / Y / LB / RB; a prompt bar; real controllers through the browser's Gamepad API.
# Run once after patch_max1.py: python3 preview/patch_max2.py
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src/weapons.js")
s = open(P, encoding="utf-8").read()
if "function padKey" in s:
    sys.exit("already patched")
R = []
def r(old, new): R.append((old, new))

# DOM: the focus ring + the prompt bar (inside the screen, above the content)
r('const fxE = el("div", "L", scr); fxE.style.zIndex = 8;',
  'const fxE = el("div", "L", scr); fxE.style.zIndex = 8;\n'
  'const fringE = el("div", "fring", scr); el("div", "fdrip", fringE);\n'
  'const padBar = el("div", "padbar", scr, [["A", "Select"], ["B", "Back"], ["LB RB", "Tabs"], ["X", "Equip"], ["Y", "Preview"]]\n'
  '  .map(([k, w]) => `<span class="pk ${k.length > 1 ? "wide" : "k" + k}">${k}</span><span class="pw">${w}</span>`).join(""));')
# state
r('    sfx: [], failNext: false,',
  '    sfx: [], failNext: false,\n'
  '    pad: false, padAt: -10, pf: "card", pfAt: -10, pfFrom: null, pfRect: null, ddFocus: null,')
# input: pad keys + mouse turns pad mode off
r('function keyDown(key) {', 'function keyDown(key) {\n  if (key.startsWith("Pad")) { padKey(key); return; }')
r('function pointerMove(x, y) {\n  const h = hit(x, y), was = S.hover;',
  'function pointerMove(x, y) {\n  if (S.pad && !S.demo) { S.pad = false; }\n  const h = hit(x, y), was = S.hover;')
r('// ---------------------------------------------------------------- render helpers',
  '''// console / gamepad: D-pad moves a focus ring; A presses, B goes back, LB / RB switch tabs, X equips, Y previews
const ROW_F = ["dd:rarity", "dd:owned", "search"];
function setPf(id) {
  if (S.pf === id && S.pfAt > -5) return;
  S.pfFrom = S.pfRect; S.pf = id; S.pfAt = S.t;
  S.padTip = id.startsWith("pas:") ? +id.slice(4) : null;
  if (S.padTip != null) { const it = curItem(), p = it && (PASSIVES[it.id] || [])[S.padTip]; if (p) markSeen("Passive:" + it.id + "." + p.id); }
}
function padKey(k) {
  if (!S.pad) { S.pad = true; S.padAt = S.t; }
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
  if (k === "PadX") { const b = buttonsNow().find((x) => x.role === "equip"); if (b && !b.off) press("equip"); else sfx("UiError"); return; }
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
    else if (k === "PadA") { go("btn:0"); }
  } else if (f.startsWith("btn:")) {
    const i = Math.min(+f.slice(4), nb - 1);
    if (k === "PadLeft") go(i > 0 ? "btn:" + (i - 1) : "card");
    else if (k === "PadRight") { if (i + 1 < nb) go("btn:" + (i + 1)); }
    else if (k === "PadUp") go(S.lvlShown ? "pas:0" : "card");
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
      if (f === "search") { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }   // the console's own keyboard opens here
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
  setD(padBar, pu > 0.001); if (pu > 0.001) { setT(padBar, `translate(-50%, ${f3(70 * (1 - pu) + 90 * CL(0.2))}px)`); setO(padBar, seg(t, S.padAt, 0.12)); }
}

// ---------------------------------------------------------------- render helpers''')
r('  renderFx(t);\n  renderTry(t);', '  renderFx(t);\n  renderPad(t, a, CL);\n  renderTry(t);')
# the demo cursor is hidden in pad demos
r('  if (S.demo) { setD(cursorE, true);', '  if (S.demo && !DEMOS[S.demo].noCursor) { setD(cursorE, true);')
# real controllers in the live preview (Gamepad API): edge-detected presses → the same pad keys
r('let live = { playing: true, last: performance.now() };',
  'let live = { playing: true, last: performance.now() };\n'
  'const PAD_BTN = { 0: "PadA", 1: "PadB", 2: "PadX", 3: "PadY", 4: "PadLB", 5: "PadRB", 7: "PadRT", 12: "PadUp", 13: "PadDown", 14: "PadLeft", 15: "PadRight" };\n'
  'const padWas = {};\n'
  'function pollPads() {\n'
  '  const pads = navigator.getGamepads ? navigator.getGamepads() : [];\n'
  '  for (const gp of pads) { if (!gp) continue;\n'
  '    for (const [b, key] of Object.entries(PAD_BTN)) { const down = !!(gp.buttons[b] && gp.buttons[b].pressed), id = gp.index + ":" + b; if (down && !padWas[id] && !S.demo) keyDown(key); padWas[id] = down; }\n'
  '    const ax = gp.axes[0] || 0, ay = gp.axes[1] || 0, dir = Math.abs(ax) > 0.6 ? (ax > 0 ? "PadRight" : "PadLeft") : Math.abs(ay) > 0.6 ? (ay > 0 ? "PadDown" : "PadUp") : null, sid = gp.index + ":stick";\n'
  '    if (dir && padWas[sid] !== dir && !S.demo) keyDown(dir); padWas[sid] = dir; }\n'
  '}')
r('  if (!window.__recording && live.playing) {', '  if (!window.__recording) pollPads();\n  if (!window.__recording && live.playing) {')

for old, new in R:
    n = s.count(old)
    if n != 1:
        sys.exit(f"expected 1 match, found {n}:\n{old[:160]}")
    s = s.replace(old, new)

# the gamepad demo + captions
a = s.index("\n};\nconst CAPTIONS")
s = s[:a] + '''
  gamepad: { start: { open: true, cx: 1300, cy: 700 }, dur: 21.0, noCursor: true, ev: [
    D(0.4, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(1.2, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(2.0, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(2.8, { key: "PadLeft", chip: "D-pad ←", what: "back one" }),
    D(3.8, { key: "PadRB", chip: "RB", what: "next tab" }), D(4.7, { key: "PadRB", chip: "RB", what: "next tab" }),
    D(5.6, { key: "PadLB", chip: "LB", what: "previous tab" }), D(6.5, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(7.5, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(8.2, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(9.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(9.9, { key: "PadA", chip: "A", what: "EQUIP" }),
    D(10.9, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }), D(12.0, { key: "PadA", chip: "A", what: "put it on" }),
    D(12.9, { key: "PadRight", chip: "D-pad →", what: "next passive" }), D(13.8, { key: "PadA", chip: "A", what: "locked" }),
    D(14.8, { key: "PadDown", chip: "D-pad ↓", what: "the buttons" }), D(15.6, { key: "PadRight", chip: "D-pad →", what: "SKINS" }),
    D(16.4, { key: "PadA", chip: "A", what: "flip to skins" }), D(17.3, { key: "PadRight", chip: "D-pad →", what: "next skin" }),
    D(18.2, { key: "PadB", chip: "B", what: "back to weapons" }), D(19.4, { key: "PadB", chip: "B", what: "close" }),
  ] },''' + s[a:]
a = s.index("\n};\nconst DURATIONS")
s = s[:a] + '''
  gamepad: [
    [0.1, 3.7, "Console: the D-pad walks the cards, the selection follows (the prompt bar shows the buttons)"],
    [3.7, 7.4, "LB / RB switch tabs, the pill gloops along"],
    [7.4, 10.8, "A on a card jumps to its buttons · A again presses one (here EQUIP)"],
    [10.8, 14.7, "Up reaches the passives: the tooltip opens on focus · A puts one on · a locked one shakes"],
    [14.7, 18.1, "Every button can be reached · A on SKINS flips to the skins"],
    [18.1, 21.0, "B goes back one step at a time, then closes the screen"],
  ],''' + s[a:]
open(P, "w", encoding="utf-8").write(s)
print("patched", len(R), "places + the gamepad demo;", len(s), "bytes")
