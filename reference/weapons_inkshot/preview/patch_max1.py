# Max plan, engine patch 1 (2026-10-28): real skins for every gun, grid scrolling, NEW badges, passive badges with
# tooltips and two-at-a-time equipping, the info icon's extra numbers, the game's sound cues shown in the demos.
# Each (old, new) pair must match exactly once. Run once: python3 preview/patch_max1.py
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src/weapons.js")
s = open(P, encoding="utf-8").read()
if "function togglePassive" in s:
    sys.exit("already patched")

R = []
def r(old, new): R.append((old, new))

r('import { RARITY, RANK, TABS, ITEMS, SKINS, LEVELS, KILLS, START } from "./data.js";',
  'import { RARITY, RANK, TABS, ITEMS, SKINS, LEVELS, KILLS, START, PASSIVES, PASSIVE_SLOTS } from "./data.js";')
r('const skinById = Object.fromEntries(Object.values(SKINS).flat().map((k) => [k.id, k]));',
  'const skinOf = (itemId, id) => (SKINS[itemId] || []).find((k) => k.id === (id || "Default")) || null;   // ("Default" is every gun\'s)\n'
  'const hasSkins = (it) => (SKINS[it.id] || []).length > 1;\n'
  'const crateName = (k) => k.btn.replace(/^IN /, "").toLowerCase().replace(/(^|\\s)\\w/g, (m) => m.toUpperCase());   // "IN KOI CRATE" → "Koi Crate"\n'
  'const eqImg = (it) => { const k = S && S.skinEq ? skinOf(it.id, S.skinEq[it.id]) : null; return k ? k.img : it.img; };   // the equipped skin\'s picture')
r('const RAR_OPTS = ["LOWEST", "HIGHEST"], OWN_OPTS = ["ALL", "UNOWNED", "OWNED"];',
  'const RAR_OPTS = ["LOWEST", "HIGHEST"], OWN_OPTS = ["ALL", "UNOWNED", "OWNED"];\n'
  'const GRID_TOP = 300, GRID_BOT = 1015, PAS_X = 1745, PAS_Y = 366;\n'
  'const REFUSED = "Couldn\'t buy that right now · your coins are safe";')

# ---- DOM
r('  tabEls[i].lb.style.cssText += ";top:13px;font-size:18px;-webkit-text-stroke:0;text-shadow:none";',
  '  tabEls[i].lb.style.cssText += ";top:13px;font-size:18px;-webkit-text-stroke:0;text-shadow:none";\n'
  '  tabEls[i].dot = el("div", "dot", top);')
r('const emptyE = box(gridE, "tx", 0, 120, 760, 0, ""); emptyE.style.cssText += ";text-align:center;font-size:26px;white-space:normal";',
  'const emptyE = box(gridE, "tx", 0, 120, 760, 0, ""); emptyE.style.cssText += ";text-align:center;font-size:26px;white-space:normal";\n'
  'const sbarE = box(gridE, "sbar", 795, 13, 7, 690); const sthumbE = box(sbarE, "sthumb", 0, 0, 7, 100);')
r('const pasEls = [0, 1, 2].map((i) => { const p = box(scr, "pas", 1745 + i * 50, 366, 40, 40); el("div", "tx", p, ["I", "II", "III"][i]); return p; });',
  'const pasEls = [0, 1, 2].map((i) => {\n'
  '  const p = box(scr, "pas", PAS_X + i * 50, PAS_Y, 40, 40);\n'
  '  const fill = el("div", "fill", p), ic = img(p, "pas/lockmini.svg", "ic"), num = el("div", "num tx", p, ["I", "II", "III"][i]);\n'
  '  const tk = el("div", "tk", p, `<svg width="12" height="10" viewBox="0 0 22 18"><path d="M2 9l6 6L20 2" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>`);\n'
  '  const nw = el("div", "nw tx", p, "NEW");\n'
  '  return { p, fill, ic, num, tk, nw };\n'
  '});\n'
  '// the passive tooltip (hover or pad focus): name, tier, what it does, the real numbers, its state\n'
  'const tipE = el("div", "ptip", scr);\n'
  'const tipName = el("div", "nm tx", tipE, ""), tipTier = el("div", "tier tx", tipE, ""), tipText = el("div", "t tx soft", tipE, ""), tipDet = el("div", "d tx soft", tipE, ""), tipSt = el("div", "s tx soft", tipE, "");')
r('const descE = el("div", "desc", scr); const descTx = el("div", "tx", descE, "");',
  'const descE = el("div", "desc", scr); const descTx = el("div", "tx", descE, ""); const descMore = el("div", "more tx", descE, "");')
r('  const tx = el("div", "tx", b, ""); const ring = el("div", "ring", b);\n  return { b, tx, ring };',
  '  const tx = el("div", "tx", b, ""); const ring = el("div", "ring", b); const dot = el("div", "dot", b);\n  return { b, tx, ring, dot };')
r('const captionE = el("div", "caption", stage);',
  'const captionE = el("div", "caption", stage);\n'
  'const sfxE = el("div", "sfxchips", stage); const sfxChips = [0, 1, 2].map(() => el("div", "c", sfxE, ""));')

# ---- state
r('    skinOwned: new Set(START.skinOwned), skinEq: { InkAK: "Default" },',
  '    skinOwned: new Set(["Default", ...Object.values(SKINS).flat().filter((k) => k.owned).map((k) => k.id)]), skinEq: { ...START.skinEq }, prevSkin: null,\n'
  '    pasEq: Object.fromEntries(Object.entries(START.pasEq).map(([k, v]) => [k, [...v]])), pasAt: {}, pasFail: null, padTip: null, lvlShown: false,\n'
  '    seen: new Set(), seenAt: {}, info: false, infoAt: -10,\n'
  '    scrollTo: 0, scrollFrom: 0, scrollAt: -10, bounceAt: -10, bounceDir: 0,\n'
  '    sfx: [], failNext: false,')

# ---- model
r('const curSkin = () => (S.mode === "skins" && S.skin ? skinById[S.skin] : null);',
  'const curSkin = () => (S.mode === "skins" && S.skin ? skinOf(S.sel, S.skin) : null);\n'
  '// NEW badges (the profile\'s Seen keys "Skin:<SkinId>" / "Passive:<Item>.<Id>"): gone once looked at\n'
  'const isNewSkin = (k) => !!k.isNew && !S.seen.has("Skin:" + k.id);\n'
  'const newSkinsOf = (id) => (SKINS[id] || []).filter(isNewSkin).length;\n'
  'const isNewPas = (id, p) => START.newPassives.includes(id + "." + p.id) && !S.seen.has("Passive:" + id + "." + p.id);\n'
  'const newPasOf = (id) => (PASSIVES[id] || []).filter((p) => isNewPas(id, p)).length;\n'
  'const hasNew = (it) => isOwned(it) && !it.soon && newSkinsOf(it.id) + newPasOf(it.id) > 0;\n'
  'function markSeen(key) { if (S.seen.has(key)) return; S.seen.add(key); S.seenAt[key] = S.t; }\n'
  '// grid scrolling (more cards than fit): eased, with a goo bounce at either end\n'
  'const scrollNow = () => (S.scrollAt < -5 ? S.scrollTo : lerp(S.scrollFrom, S.scrollTo, outBack(seg(S.t, S.scrollAt, 0.42), 1.25))) + S.bounceDir * 26 * Math.sin(Math.PI * seg(S.t, S.bounceAt, 0.38));\n'
  'function maxScroll() { const n = S.order.length; return n ? Math.max(0, ROW0 + (Math.ceil(n / 4) - 1) * PITCH + CARD + 14 - GRID_BOT) : 0; }\n'
  'function setScroll(v, instant = false) { const to = clamp(v, 0, maxScroll()); if (instant) { S.scrollTo = S.scrollFrom = to; S.scrollAt = -10; return; } if (Math.abs(to - S.scrollTo) < 0.5) return; S.scrollFrom = scrollNow(); S.scrollTo = to; S.scrollAt = S.t; }\n'
  'function wheel(d) { const m = maxScroll(), to = S.scrollTo + d; if ((to < 0 && S.scrollTo <= 0) || (to > m && S.scrollTo >= m)) { S.bounceAt = S.t; S.bounceDir = d > 0 ? 1 : -1; return; } setScroll(to); }\n'
  'function ensureVisible(key) { const i = S.order.indexOf(key); if (i < 0) return; const y = ROW0 + Math.floor(i / 4) * PITCH; if (y + CARD + 14 > GRID_BOT + S.scrollTo) setScroll(y + CARD + 14 - GRID_BOT); else if (y < ROW0 + S.scrollTo) setScroll(y - ROW0); }\n'
  '// sound cues: the game\'s own AudioConfig cues (no new sounds); the demo shows which one plays\n'
  'function sfx(name) { if (!S) return; S.sfx.unshift({ name, at: S.t }); if (S.sfx.length > 3) S.sfx.pop(); }')
r('  S.order = list.map((e) => e.key);',
  '  S.order = list.map((e) => e.key);\n  if (how !== "move") setScroll(0, how === "open"); else setScroll(S.scrollTo);')
r('  if (S.mode === "skins") { if (S.skin === key) return; S.skin = key; S.selAt = S.t; S.press["card:" + key] = S.t; return; }',
  '  if (S.mode === "skins") { markSeen("Skin:" + key); if (S.skin === key) return; S.prevSkin = S.skin; S.skin = key; S.selAt = S.t; S.press["card:" + key] = S.t; if (!quiet) { sfx("UiClick"); ensureVisible(key); } return; }')
r('  S.prev = S.sel; S.sel = key; S.selAt = quiet && S.prev == null ? -10 : S.t; S.armedAt = -10; S.press["card:" + key] = S.t;',
  '  S.prev = S.sel; S.sel = key; S.selAt = quiet && S.prev == null ? -10 : S.t; S.armedAt = -10; S.press["card:" + key] = S.t; S.info = false;\n'
  '  if (!quiet) { sfx("UiClick"); ensureVisible(key); }')
r('  S.search = ""; S.focus = false; S.mode = "items";\n  const list = ITEMS.filter((i) => i.slot === key);',
  '  S.search = ""; S.focus = false; S.mode = "items"; sfx("UiToggle");\n  const list = ITEMS.filter((i) => i.slot === key);')
r('  setSel(list.some((i) => i.id === eq) ? eq : (S.order[0] || list[0].id));\n}',
  '  setSel(list.some((i) => i.id === eq) ? eq : (S.order[0] || list[0].id), true);\n}')
r('if (S.dd) closeDD(); S.dd = which; S.ddAt = S.t; }', 'if (S.dd) closeDD(); S.dd = which; S.ddAt = S.t; sfx("UiDrip"); }')
r('  if (which === "rarity") S.rar = v; else S.own = v;', '  if (which === "rarity") S.rar = v; else S.own = v; sfx("UiClick");')
r('    const k = curSkin() || skinById[S.skinEq[it.id] || "Default"];', '    const k = curSkin() || skinOf(it.id, S.skinEq[it.id]);')
r('      { role: "source", face: k.get === "BUNDLE" ? "gold" : "grey", text: k.get === "BUNDLE" ? "IN BUNDLE" : "IN " + k.get }, { role: "weapons", face: "blue", text: "WEAPONS" }];',
  '      { role: "source", face: k.card === "BUNDLE" ? "gold" : "grey", text: k.btn }, { role: "weapons", face: "blue", text: "WEAPONS" }];')
r('    if (SKINS[it.id]) out.push({ role: "skins", face: "blue", text: "SKINS" });',
  '    if (hasSkins(it)) out.push({ role: "skins", face: "blue", text: "SKINS", dot: newSkinsOf(it.id) > 0 });')
r('S.skinEq[it.id] = k.id; S.equipAt["skin:" + k.id] = S.t; toast(`${k.name} skin on ${it.name}`, "green"); return; }',
  'S.skinEq[it.id] = k.id; S.equipAt["skin:" + k.id] = S.t; sfx("UiConfirm"); toast(k.id === "Default" ? `${it.name}: default look` : `${k.name} skin on ${it.name}`, "green"); return; }')
r('    S.equip[slotOf(it)] = it.id; S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t;',
  '    S.equip[slotOf(it)] = it.id; S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; sfx("UiConfirm");')
r('    if (S.coins < it.price) { S.failAt = S.t; toast(', '    if (S.coins < it.price) { S.failAt = S.t; sfx("UiError"); toast(')
r('S.buyingId = it.id; S.buyingAt = S.t; S.armedAt = -10; S.armedId = null; return; }\n    S.armedId = it.id; S.armedAt = S.t;',
  'S.buyingId = it.id; S.buyingAt = S.t; S.armedAt = -10; S.armedId = null; sfx("UiConfirm"); return; }\n    S.armedId = it.id; S.armedAt = S.t; sfx("UiClick");')
r('S.skin = S.skinEq[it.id] || "Default"; S.search = ""; rebuild("flip"); }\n  else if (role === "weapons") { S.mode = "items"; S.modeAt = S.t; S.skin = null; rebuild("flip"); }',
  'S.skin = S.skinEq[it.id] || "Default"; S.prevSkin = null; S.search = ""; S.info = false; sfx("UiToggle"); rebuild("flip"); }\n  else if (role === "weapons") { S.mode = "items"; S.modeAt = S.t; S.skin = null; sfx("UiToggle"); rebuild("flip"); }')
r('  else if (role === "source") { const k = curSkin(); toast(k.get === "BUNDLE" ? "Comes with the Koi bundle (Shop)" : `Drops from the ${k.get.toLowerCase().replace(/(^|\\s)\\w/g, (m) => m.toUpperCase())}`, "gold"); }\n  else if (role === "soon") toast("New abilities land here soon", "");',
  '  else if (role === "source") { const k = curSkin(); sfx("UiClick"); toast(k.card === "BUNDLE" ? "Comes with the TEST BUNDLE (Robux, in the Shop)" : `Drops from the ${crateName(k)} · open crates in your Inventory`, "gold"); }\n  else if (role === "soon") { sfx("UiError"); toast("New abilities land here soon", ""); }')
r('function landPurchase() {\n  const it = byId[S.buyingId];\n',
  'function landPurchase() {\n  const it = byId[S.buyingId];\n'
  '  if (S.failNext) { S.failNext = false; S.buyingId = null; S.failAt = S.t; sfx("UiError"); toast(REFUSED, "red"); return; }   // the server said no: nothing changes\n'
  '  sfx("CoinPickup");\n')
r('function openTry() { if (S.tryOn) return; S.tryOn = true; S.tryAt = S.t; S.fires = []; }\nfunction closeTry() { if (!S.tryOn) return; S.press.tryback = S.t; S.tryOn = false; S.tryOutAt = S.t; }',
  'function togglePassive(i) {\n'
  '  const it = curItem(), p = (PASSIVES[it.id] || [])[i]; if (!p) return;\n'
  '  S.press["pas:" + i] = S.t; markSeen("Passive:" + it.id + "." + p.id);\n'
  '  const kills = S.kills[it.id] || 0;\n'
  '  if (kills < LEVELS[i]) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast(`${p.name} unlocks at ${LEVELS[i]} kills · ${LEVELS[i] - kills} to go`, "red"); return; }\n'
  '  const eq = S.pasEq[it.id] || (S.pasEq[it.id] = []), at = eq.indexOf(p.id);\n'
  '  if (at >= 0) { eq.splice(at, 1); S.pasAt[it.id + "." + p.id] = { on: false, at: S.t }; sfx("UiBack"); toast(`${p.name} off`, ""); return; }\n'
  '  if (eq.length >= PASSIVE_SLOTS) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast("Two passives at a time · take one off first", "red"); return; }\n'
  '  eq.push(p.id); S.pasAt[it.id + "." + p.id] = { on: true, at: S.t }; sfx("UiConfirm"); toast(`${p.name} on · ${p.text}`, "green");\n'
  '}\n'
  'function openTry() { if (S.tryOn) return; S.tryOn = true; S.tryAt = S.t; S.fires = []; sfx("UiSplatIn"); }\nfunction closeTry() { if (!S.tryOn) return; S.press.tryback = S.t; S.tryOn = false; S.tryOutAt = S.t; sfx("UiSplatClear"); }')
r('S.closing = false; S.press.lobbybtn = S.t;', 'S.closing = false; S.press.lobbybtn = S.t; sfx("UiOpen");')
r('S.closing = true; S.closeAt = S.t; S.press.close = S.t; closeDD(); }', 'S.closing = true; S.closeAt = S.t; S.press.close = S.t; closeDD(); sfx("UiClose"); }')
r('  if (S.dd) { closeDD(); return; }\n  if (S.focus || S.search) { S.search = ""; S.focus = false; S.searchAt = S.t; rebuild("move"); return; }',
  '  if (S.dd) { closeDD(); sfx("UiBack"); return; }\n  if (S.info) { S.info = false; S.infoAt = S.t; sfx("UiBack"); return; }\n  if (S.focus || S.search) { S.search = ""; S.focus = false; S.searchAt = S.t; sfx("UiBack"); rebuild("move"); return; }')

# ---- input
r('  if (inR(x, y, 524, 225, 266, 44)) return { k: "search" };',
  '  if (inR(x, y, 524, 225, 266, 44)) return { k: "search" };\n'
  '  if (S.lvlShown) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X + i * 50, PAS_Y, 40, 40)) return { k: "pas", i };\n'
  '  if (inR(x, y, 1840, 870, 45, 49)) return { k: "info" };')
r('  for (const key of S.order) { const c = S.cards.get(key); if (c && inR(x, y, c.x, c.y, CARD, CARD)) return { k: "card", key }; }',
  '  const sv = scrollNow();\n  if (y >= GRID_TOP && y <= GRID_BOT) for (const key of S.order) { const c = S.cards.get(key); if (c && inR(x, y, c.x, c.y - sv, CARD, CARD)) return { k: "card", key }; }')
r('function pointerMove(x, y) { const h = hit(x, y); S.hover = h ? h.k + ":" + (h.key || h.role || h.which || "") : null; }',
  'function pointerMove(x, y) {\n'
  '  const h = hit(x, y), was = S.hover;\n'
  '  S.hover = h ? h.k + ":" + (h.key || h.role || h.which || (h.i ?? "")) : null;\n'
  '  if (S.hover !== was && h && (h.k === "btn" || h.k === "tab" || h.k === "pas")) sfx("UiHover");\n'
  '  if (h && h.k === "pas") { const it = curItem(), p = it && (PASSIVES[it.id] || [])[h.i]; if (p) markSeen("Passive:" + it.id + "." + p.id); }\n'
  '}')
r('  else if (h.k === "add") { S.press["add:" + h.which] = S.t; toast(', '  else if (h.k === "add") { S.press["add:" + h.which] = S.t; sfx("UiClick"); toast(')
r('  else if (h.k === "search") { S.focus = true; S.searchAt = S.t; S.press.search = S.t; }',
  '  else if (h.k === "search") { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); }')
r('  else if (h.k === "card") setSel(h.key);',
  '  else if (h.k === "card") setSel(h.key);\n'
  '  else if (h.k === "pas") togglePassive(h.i);\n'
  '  else if (h.k === "info") { S.info = !S.info; S.infoAt = S.t; S.press.info = S.t; sfx("UiToggle"); }')
r('  if (key === "ArrowRight" || key === "ArrowLeft") {',
  '  if (key === "ArrowDown" || key === "ArrowUp") { const i = S.order.indexOf(S.mode === "skins" ? S.skin : S.sel); const j = clamp(i + (key === "ArrowDown" ? 4 : -4), 0, S.order.length - 1); if (S.order[j]) setSel(S.order[j]); return; }\n'
  '  if (key === "ArrowRight" || key === "ArrowLeft") {')

# ---- render: tabs, cards, details, buttons, fx, try-out, demo
r('    e.lb.style.color = `rgb(${g},${g},${g})`;\n  });',
  '    e.lb.style.color = `rgb(${g},${g},${g})`;\n'
  '    const nd = ITEMS.some((it) => it.slot === tb.key && hasNew(it));\n'
  '    setD(e.dot, nd); if (nd) setT(e.dot, `scale(${f3(1 + 0.12 * Math.sin(t * 5))})`);\n'
  '  });')
r('  const selKey = S.mode === "skins" ? S.skin : S.sel;\n  const sc = S.cards.get(selKey);',
  '  const selKey = S.mode === "skins" ? S.skin : S.sel;\n  const sc = S.cards.get(selKey);\n'
  '  const sv = scrollNow(), mx = maxScroll();\n'
  '  setO(sbarE, mx > 0 ? seg(a < -5 ? 9 : a, 1.4, 0.3) * (1 - CL(0.2)) : 0);\n'
  '  if (mx > 0) { const vis = GRID_BOT - ROW0, th = Math.max(60, 690 * vis / (vis + mx)); sthumbE.style.height = f3(th) + "px"; sthumbE.style.top = f3((690 - th) * clamp(sv / mx, 0, 1)) + "px"; }')
r('    c.e.style.left = f3(c.cx) + "px"; c.e.style.top = f3(c.cy - 300) + "px";',
  '    c.e.style.left = f3(c.cx) + "px"; c.e.style.top = f3(c.cy - 300 - sv) + "px";')
r('    selFrame.style.left = f3(x) + "px"; selFrame.style.top = f3(y - 300) + "px";',
  '    selFrame.style.left = f3(x) + "px"; selFrame.style.top = f3(y - 300 - sv) + "px";')
r('    setD(c.chip, !!e.other); if (e.other) setTx(c.chip, it.slot === "Ability" ? "ABILITY" : it.slot.toUpperCase());',
  '    setD(c.chip, !!e.other); if (e.other) setTx(c.chip, it.slot === "Ability" ? "ABILITY" : it.slot.toUpperCase());\n'
  '    if (!e.skin) setSrc(c.gun, eqImg(it));\n'
  '    // NEW: a skin you just got (pink tag; it pops off once looked at) · a dot on a weapon with something new inside\n'
  '    const nk = e.skin ? "Skin:" + e.skin.id : null, nwOn = e.skin ? isNewSkin(e.skin) : false, nwAge = nk && S.seenAt[nk] != null ? t - S.seenAt[nk] : -1;\n'
  '    setD(c.nw, nwOn || (nwAge >= 0 && nwAge < 0.35));\n'
  '    setT(c.nw, nwOn ? `rotate(8deg) scale(${f3(1 + 0.08 * Math.sin(t * 6))})` : `rotate(${f3(8 + 40 * seg(nwAge, 0, 0.35))}deg) scale(${f3(1 + 0.6 * seg(nwAge, 0, 0.35))})`); setO(c.nw, nwOn ? 1 : 1 - seg(nwAge, 0.05, 0.3));\n'
  '    setD(c.dot, !e.skin && hasNew(it));')
r('  c.gun = img(c.e, e.skin ? e.item.img : e.item.img, "gun"); if (e.skin && e.skin.look) c.gun.style.filter = e.skin.look;',
  '  c.gun = img(c.e, e.skin ? e.skin.img : eqImg(e.item), "gun");')
r('  c.chip = el("div", "chip tx", c.e, "");',
  '  c.chip = el("div", "chip tx", c.e, "");\n  c.nw = el("div", "nw tx", c.e, "NEW"); c.dot = el("div", "dot", c.e);')
r('    const src = it.img;\n    const look = k ? k.look : (it.id === "InkAK" && S.skinEq.InkAK && S.skinEq.InkAK !== "Default" ? skinById[S.skinEq.InkAK].look : "");',
  '    const src = k ? k.img : eqImg(it);\n    const look = "";')
r('    if (s !== null && s < 0.5 && prevIt) {\n      const pb = prevIt; setSrc(renB, pb.img); renB.style.filter = "";',
  '    const oldSrc = k ? (skinOf(S.sel, S.prevSkin) || {}).img : prevIt ? eqImg(prevIt) : null;\n'
  '    if (s !== null && s < 0.5 && oldSrc) {\n      const pb = k ? it : prevIt; setSrc(renB, oldSrc); renB.style.filter = "";')

# passives block (render)
a0 = s.index("    pasEls.forEach((p, i) => {")
a1 = s.index("    void ua;\n  }", a0)
old_pas = s[a0:a1]
r(old_pas,
  '    const pl = PASSIVES[it.id] || [], kills = S.kills[it.id] || 0, eqList = S.pasEq[it.id] || [];\n'
  '    S.lvlShown = !!lv && pl.length === 3;\n'
  '    pasEls.forEach((P, i) => {\n'
  '      const p = pl[i]; setD(P.p, S.lvlShown); if (!S.lvlShown) return;\n'
  '      const unlocked = kills >= LEVELS[i], on = eqList.includes(p.id), ch = S.pasAt[it.id + "." + p.id];\n'
  '      const ca2 = ch ? t - ch.at : 9, fillU = ch && ca2 < 0.45 ? (ch.on ? outBack(seg(ca2, 0, 0.4), 1.6) : 1 - outCubic(seg(ca2, 0, 0.3))) : on ? 1 : 0;\n'
  '      P.p.classList.toggle("locked", !unlocked); P.p.classList.toggle("on", on);\n'
  '      P.fill.style.clipPath = `inset(${f3((1 - clamp(fillU, 0, 1)) * 100)}% 0 0 0 round 50%)`;   // gold pours in from the bottom\n'
  '      setSrc(P.ic, unlocked ? "pas/" + p.icon + ".svg" : "pas/lockmini.svg");\n'
  '      P.ic.style.filter = on && fillU > 0.5 ? "brightness(0.12)" : "";\n'
  '      setD(P.tk, on); setT(P.tk, `scale(${f3(ch && ch.on && ca2 < 0.5 ? lerp(2, 1, outBack(seg(ca2, 0.1, 0.3), 2.4)) : 1)})`);\n'
  '      const nw = isNewPas(it.id, p), na = S.seenAt["Passive:" + it.id + "." + p.id] != null ? t - S.seenAt["Passive:" + it.id + "." + p.id] : -1;\n'
  '      setD(P.nw, nw || (na >= 0 && na < 0.35)); setO(P.nw, nw ? 1 : 1 - seg(na, 0.05, 0.3)); setT(P.nw, `translateX(-50%) scale(${f3(nw ? 1 + 0.08 * Math.sin(t * 6) : 1 + 0.6 * seg(na, 0, 0.35))})`);\n'
  '      const pu = a < -5 ? 1 : outBack(seg(a, 1.4 + 0.06 * i, 0.3), 2.4);\n'
  '      const pf = S.pasFail && S.pasFail.i === i ? t - S.pasFail.at : 9, shake = pf < 0.4 ? Math.sin(pf * 60) * 5 * (1 - pf / 0.4) : 0;\n'
  '      const hov = S.hover === "pas:" + i || S.padTip === i ? 1.08 : 1;\n'
  '      setT(P.p, `translateX(${f3(shake)}px) scale(${f3(Math.max(0, pu) * (1 - CL(0.2)) * hov * punch(t - (S.press["pas:" + i] ?? -10), 0.85, 1.12))})`);\n'
  '    });\n'
  '    const next = lv ? LEVELS.find((L) => kills < L) : null;\n'
  '    setTx(pasNote, S.lvlShown ? `PASSIVES ${eqList.length}/${PASSIVE_SLOTS} ON · ` + (next ? `${["I", "II", "III"][LEVELS.indexOf(next)]} AT ${next} KILLS` : "ALL UNLOCKED") : "");\n'
  '    setO(pasNote, seg(a, 1.5, 0.2) * (1 - CL(0.2)));\n'
  '    // the tooltip of the hovered (or pad-focused) passive\n'
  '    const ti = S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1;\n'
  '    const tp = S.lvlShown && ti >= 0 ? pl[ti] : null;\n'
  '    if (tp && S.tipFor !== it.id + ti) { S.tipFor = it.id + ti; S.tipAt = t; }\n'
  '    if (!tp) S.tipFor = null;\n'
  '    setD(tipE, !!tp);\n'
  '    if (tp) {\n'
  '      const unlocked = kills >= LEVELS[ti], on = eqList.includes(tp.id);\n'
  '      setTx(tipName, tp.name.toUpperCase()); setTx(tipTier, "PASSIVE " + ["I", "II", "III"][ti]); setTx(tipText, tp.text); setTx(tipDet, tp.detail);\n'
  '      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? "ON · click to take it off" : eqList.length >= PASSIVE_SLOTS ? "Two are on · take one off first" : "Click to put it on (2 at a time)");\n'
  '      tipSt.style.color = !unlocked ? "#ff8a9a" : on ? "#7cff5a" : "#ffd75a";\n'
  '      tipE.style.setProperty("--ax", (PAS_X + ti * 50 + 20 - 1526) + "px");\n'
  '      const tu = outBack(seg(t - S.tipAt, 0, 0.22), 1.8);\n'
  '      setT(tipE, `scaleY(${f3(Math.max(0.01, tu))})`); setO(tipE, seg(t - S.tipAt, 0, 0.08) * (1 - CL(0.15)));\n'
  '    }\n')
r('    const lv = own ? levelOf(it.id) : null;\n    setD(lvlE,', '    const lv = own ? levelOf(it.id) : null;\n    if (!lv) S.lvlShown = false;\n    setD(lvlE,')

# description: skins' sources + materials, the info icon's extra numbers
d0 = s.index('    if (s === null || s > 0.12) setTx(descTx, k && k.id !== "Default"')
d1 = s.index("\n", d0)
r(s[d0:d1],
  '    const matTx = k && k.mat && k.mat !== "SmoothPlastic" ? ` ${k.mat.replace(/SmoothPlastic/g, "plastic").replace(/DiamondPlate/g, "diamond plate").toLowerCase()} finish.` : "";\n'
  '    if (s === null || s > 0.12) setTx(descTx, k && k.id !== "Default" ? (k.owned || S.skinOwned.has(k.id) ? `${k.name}: a ${RARITY[k.rar].label.toLowerCase()} skin for the ${it.name}.${matTx} Yours to wear.` : `${k.name}: a ${RARITY[k.rar].label.toLowerCase()} skin for the ${it.name}.${matTx} Get it ${k.card === "BUNDLE" ? "in the TEST BUNDLE (Robux, in the Shop)" : "from the " + crateName(k)}.`) : it.desc);\n'
  '    // the info icon flips the panel to the extra numbers\n'
  '    const ia = t - S.infoAt, infoU = S.info ? outCubic(seg(ia, 0, 0.25)) : 1 - outCubic(seg(ia, 0, 0.2));\n'
  '    setTx(descMore, (it.more || "") + (it.diff ? "   ·   DIFFICULTY " + "●".repeat(it.diff) + "○".repeat(5 - it.diff) : ""));\n'
  '    setO(descMore, k ? 0 : infoU); setT(descMore, `translateY(${f3(18 * (1 - infoU))}px)`);')
r('    setO(descTx, s === null ? 1 : s < 0.12 ? 1 - s / 0.12 : seg(s, 0.12, 0.15));',
  '    setO(descTx, (s === null ? 1 : s < 0.12 ? 1 - s / 0.12 : seg(s, 0.12, 0.15)) * (k ? 1 : 1 - infoU));')
r('    setO(infoE, seg(a, 1.45, 0.2) * (1 - CL(0.2)));',
  '    setO(infoE, seg(a, 1.45, 0.2) * (1 - CL(0.2)));\n'
  '    setT(infoE, `scale(${f3(punch(t - (S.press.info ?? -10), 0.8, 1.15) * (S.hover === "info:" ? 1.1 : 1))})`); infoE.style.filter = S.info ? "drop-shadow(0 0 6px #ffd75a)" : "";')
r('    const ring = b.armed ? 0.55 + 0.45 * Math.sin((t - S.armedAt) * 9) : 0;\n    setO(B.ring, ring);',
  '    const ring = b.armed ? 0.55 + 0.45 * Math.sin((t - S.armedAt) * 9) : 0;\n    setO(B.ring, ring);\n'
  '    setD(B.dot, !!b.dot); if (b.dot) setT(B.dot, `scale(${f3(1 + 0.12 * Math.sin(t * 5))})`);')
r('    const tx = c ? c.cx + 70 : 400, ty = c ? c.cy + 70 : 400;', '    const sv = scrollNow(), tx = c ? c.cx + 70 : 400, ty = c ? c.cy + 70 - sv : 400;')
r('g.style.top = c.cy + 87 + Math.sin(ang) * d', 'g.style.top = c.cy - scrollNow() + 87 + Math.sin(ang) * d')
r('b.stamp.style.top = c.cy + 66 + "px";', 'b.stamp.style.top = c.cy - scrollNow() + 66 + "px";')
r('    setSrc(tryGun, it.img); setTx(tryBanner.querySelector(".b"), it.name);',
  '    const tk = curSkin(); setSrc(tryGun, tk ? tk.img : eqImg(it)); setTx(tryBanner.querySelector(".b"), tk && tk.id !== "Default" ? `${it.name} · ${tk.name}` : it.name);')
r('  const caps = S.demo && S.captions ? CAPTIONS[S.demo] || [] : [];',
  '  // which game sound plays (AudioConfig cue names), newest first\n'
  '  sfxChips.forEach((ch, i) => {\n'
  '    const q = S.demo && S.captions ? S.sfx[i] : null, age = q ? t - q.at : 9;\n'
  '    setD(ch, !!q && age < 1.1); if (!q || age >= 1.1) return;\n'
  '    setTx(ch, "♪ " + q.name); setO(ch, (1 - seg(age, 0.8, 0.3)) * seg(age, 0, 0.05)); setT(ch, `translateY(${f3(-8 * (1 - outCubic(seg(age, 0, 0.2))))}px)`);\n'
  '  });\n'
  '  const caps = S.demo && S.captions ? CAPTIONS[S.demo] || [] : [];')
r('  if (k === "card") { const c = S.cards.get(a); return c ? { x: c.x + 96, y: c.y + 96 } : { x: 400, y: 500 }; }',
  '  if (k === "card") { const c = S.cards.get(a); return c ? { x: c.x + 96, y: c.y + 96 - S.scrollTo } : { x: 400, y: 500 }; }\n'
  '  if (k === "pas") return { x: PAS_X + +a * 50 + 22, y: PAS_Y + 24 };\n'
  '  if (k === "info") return { x: 1862, y: 894 };\n'
  '  if (k === "grid") return { x: 420, y: 760 };')
r('  if (e.do) e.do(S);', '  if (e.wheel) wheel(e.wheel);\n  if (e.do) e.do(S);')
r('  wrap.addEventListener("keydown", (ev) => {',
  '  wrap.addEventListener("wheel", (ev) => { if (S.demo || !S.open) return; const p = toDesign(ev); if (inR(p.x, p.y, 0, GRID_TOP, 805, GRID_BOT - GRID_TOP)) { ev.preventDefault(); wheel(Math.sign(ev.deltaY) * 140); } }, { passive: false });\n'
  '  wrap.addEventListener("keydown", (ev) => {')
r('["Tab", "ArrowLeft", "ArrowRight", "Escape", "Enter", "Backspace"]', '["Tab", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Escape", "Enter", "Backspace"]')

for old, new in R:
    n = s.count(old)
    if n != 1:
        sys.exit(f"expected 1 match, found {n}:\n{old[:160]}")
    s = s.replace(old, new)
assert "skinById" not in s, [l for l in s.split("\n") if "skinById" in l]
open(P, "w", encoding="utf-8").write(s)
print("patched", len(R), "places;", len(s), "bytes")
