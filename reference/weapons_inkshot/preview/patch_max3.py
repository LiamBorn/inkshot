# Max plan, engine patch 3 (2026-10-28): match today's Loadout rules (code_map/PARITY.md) where the preview differed.
#  * skins are per SLOT (Loadout.Skins[slot]): equipping a skin also equips its gun; equipping another gun clears it
#  * skins order: Default, owned (rarest first), locked (rarest first), ties by SortOrder (WeaponsModel.skins)
#  * the source buttons read IN CRATES / IN BUNDLE; the exact toast texts of V2 / LobbyController
#  * equipped passives change the numbers shown (LoadoutModel applies PassiveConfig mods)
#  * Back is Backspace / gamepad B (Esc is Roblox's own menu); Q / E switch tabs; "/" focuses the search
# Run once after patch_max2.py: python3 preview/patch_max3.py
import os, sys, re
HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src/weapons.js")
s = open(P, encoding="utf-8").read()
if "slotSkinOf" in s:
    sys.exit("already patched")
R = []
def r(old, new, count=1): R.append((old, new, count))

r('import { RARITY, RANK, TABS, ITEMS, SKINS, LEVELS, KILLS, START, PASSIVES, PASSIVE_SLOTS } from "./data.js";',
  'import { RARITY, RANK, TABS, ITEMS, SKINS, LEVELS, KILLS, START, PASSIVES, PASSIVE_SLOTS, PASSIVE_FX } from "./data.js";')
r('const eqImg = (it) => { const k = S && S.skinEq ? skinOf(it.id, S.skinEq[it.id]) : null; return k ? k.img : it.img; };   // the equipped skin\'s picture',
  '// skins belong to the loadout SLOT (Loadout.Skins[slot]): a gun wears its slot\'s skin only while it is the one in that slot\n'
  'const slotSkinOf = (it) => (S.equip[SLOT_OF[it.slot]] === it.id ? S.slotSkin[SLOT_OF[it.slot]] || "Default" : "Default");\n'
  'const eqImg = (it) => { const k = S && S.slotSkin ? skinOf(it.id, slotSkinOf(it)) : null; return k ? k.img : it.img; };   // the picture it wears')
r('const REFUSED = "Couldn\'t buy that right now · your coins are safe";', 'const REFUSED = "Purchase failed";   // the server\'s refusal (the reason map\'s default)')
r('skinEq: { ...START.skinEq }, prevSkin: null,', 'slotSkin: { ...START.slotSkin }, prevSkin: null,')
# skins order (WeaponsModel.skins): Default, owned rarest first, locked rarest first, ties by SortOrder
r('    const list = SKINS[S.sel] || [];\n    return list.map((k) => ({ key: k.id, skin: k, rar: k.rar, name: k.name, item: byId[S.sel] }));',
  '    const list = (SKINS[S.sel] || []).map((k, i) => ({ k, i, own: S.skinOwned.has(k.id) }));\n'
  '    list.sort((a, b) => (a.k.id !== "Default") - (b.k.id !== "Default") || b.own - a.own || RANK[b.k.rar] - RANK[a.k.rar] || a.i - b.i);\n'
  '    return list.map(({ k }) => ({ key: k.id, skin: k, rar: k.rar, name: k.name, item: byId[S.sel] }));')
r('    const k = curSkin() || skinOf(it.id, S.skinEq[it.id]);\n    const own = S.skinOwned.has(k.id), eq = (S.skinEq[it.id] || "Default") === k.id;',
  '    const k = curSkin() || skinOf(it.id, slotSkinOf(it));\n    const own = S.skinOwned.has(k.id), eq = S.equip[slotOf(it)] === it.id && slotSkinOf(it) === k.id;')
r('      { role: "source", face: k.card === "BUNDLE" ? "gold" : "grey", text: k.btn }, { role: "weapons", face: "blue", text: "WEAPONS" }];',
  '      { role: "source", face: "grey", text: k.card === "BUNDLE" ? "IN BUNDLE" : "IN CRATES" }, { role: "weapons", face: "blue", text: "WEAPONS" }];')
r('    if (S.mode === "skins") { const k = curSkin(); if (!k || !S.skinOwned.has(k.id)) return; S.skinEq[it.id] = k.id; S.equipAt["skin:" + k.id] = S.t; sfx("UiConfirm"); toast(k.id === "Default" ? `${it.name}: default look` : `${k.name} skin on ${it.name}`, "green"); return; }',
  '    const slotName = it.slot === "Ability" ? "ABILITY 1 (your Special)" : it.slot.toUpperCase();\n'
  '    if (S.mode === "skins") {   // a skin goes on with its gun: both into the slot\n'
  '      const k = curSkin(); if (!k || !S.skinOwned.has(k.id)) return;\n'
  '      const slot = slotOf(it), newGun = S.equip[slot] !== it.id;\n'
  '      S.equip[slot] = it.id; S.slotSkin[slot] = k.id === "Default" ? null : k.id; S.equipAt["skin:" + k.id] = S.t;\n'
  '      if (newGun) { S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; }\n'
  '      sfx("UiConfirm"); toast(k.id === "Default" ? `Equipped to ${slotName}` : `${k.name} skin on ${it.name}`, "green"); return;\n'
  '    }')
r('    S.equip[slotOf(it)] = it.id; S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; sfx("UiConfirm");\n    toast(`Equipped to ${it.slot === "Ability" ? "ABILITY 1" : it.slot.toUpperCase()}`, "green");',
  '    S.equip[slotOf(it)] = it.id; S.slotSkin[slotOf(it)] = null; S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; sfx("UiConfirm");   // another gun: the slot\'s skin clears\n'
  '    toast(`Equipped to ${slotName}`, "green");')
r('S.mode = "skins"; S.modeAt = S.t; S.skin = S.skinEq[it.id] || "Default";', 'S.mode = "skins"; S.modeAt = S.t; S.skin = slotSkinOf(it);')
r('toast(k.card === "BUNDLE" ? "Comes with the TEST BUNDLE (Robux, in the Shop)" : `Drops from the ${crateName(k)} · open crates in your Inventory`, "gold"); }',
  'toast(k.card === "BUNDLE" ? "Opens the bundle card: TEST BUNDLE" : `Drops from the ${crateName(k)}`, "gold"); }')
r('  else if (role === "soon") { sfx("UiError"); toast("New abilities land here soon", ""); }',
  '  else if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); }')
r('  if (kills < LEVELS[i]) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast(`${p.name} unlocks at ${LEVELS[i]} kills · ${LEVELS[i] - kills} to go`, "red"); return; }',
  '  if (kills < LEVELS[i]) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast(`${p.name} unlocks at ${LEVELS[i]} kills with this gun`, ""); return; }')
r('  if (at >= 0) { eq.splice(at, 1); S.pasAt[it.id + "." + p.id] = { on: false, at: S.t }; sfx("UiBack"); toast(`${p.name} off`, ""); return; }\n'
  '  if (eq.length >= PASSIVE_SLOTS) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast("Two passives at a time · take one off first", "red"); return; }\n'
  '  eq.push(p.id); S.pasAt[it.id + "." + p.id] = { on: true, at: S.t }; sfx("UiConfirm"); toast(`${p.name} on · ${p.text}`, "green");',
  '  if (at >= 0) { eq.splice(at, 1); S.pasAt[it.id + "." + p.id] = { on: false, at: S.t }; sfx("UiBack"); toast(`${p.name} off: ${p.detail}`, "green"); return; }\n'
  '  if (eq.length >= PASSIVE_SLOTS) { S.pasFail = { i, at: S.t }; sfx("UiError"); toast("Two passives at a time: turn one off first", "red"); return; }\n'
  '  eq.push(p.id); S.pasAt[it.id + "." + p.id] = { on: true, at: S.t }; sfx("UiConfirm"); toast(`${p.name} on: ${p.detail}`, "green");')
r('      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? "ON · click to take it off" : eqList.length >= PASSIVE_SLOTS ? "Two are on · take one off first" : "Click to put it on (2 at a time)");',
  '      setTx(tipSt, !unlocked ? `LOCKED · ${LEVELS[ti] - kills} more kills (at ${LEVELS[ti]})` : on ? "ON · click to turn it off" : eqList.length >= PASSIVE_SLOTS ? "Two are on · turn one off first" : "Click to turn it on (2 at a time)");')
# skins: the tick of the slot's skin
r('    const eqd = e.skin ? (S.skinEq[it.id] || "Default") === e.skin.id : S.equip[slotOf(it)] === it.id;',
  '    const eqd = e.skin ? S.equip[slotOf(it)] === it.id && slotSkinOf(it) === e.skin.id : S.equip[slotOf(it)] === it.id;')
# equipped passives change the numbers: rows and the info line (green = changed by a passive)
r('    setH(row.val, st.v + (better ?',
  '    const fxv = pasFx(it).stat[st.k];\n'
  '    setH(row.val, (fxv ? `<span class="pv">${fxv[0]}</span>` : st.v) + (better ?')
r('      else on = j < st.seg;', '      else on = j < (pasFx(it).stat[st.k] ? pasFx(it).stat[st.k][1] : st.seg);')
r('    setTx(descMore, (it.more || "") + (it.diff ?', '    setH(descMore, pasMore(it) + (it.diff ?')
r('function togglePassive(i) {',
  '// the equipped passives\' effect on the numbers (LoadoutModel applies PassiveConfig mods): { stat: { KEY: [value, segments] }, more: [[from, to]] }\n'
  'function pasFx(it) {\n'
  '  const out = { stat: {}, more: [] };\n'
  '  if (!it || S.mode === "skins") return out;\n'
  '  for (const pid of S.pasEq[it.id] || []) { const fx = PASSIVE_FX[it.id + "." + pid]; if (!fx) continue; Object.assign(out.stat, fx.stat || {}); out.more.push(...(fx.more || [])); }\n'
  '  return out;\n'
  '}\n'
  'const pasMore = (it) => pasFx(it).more.reduce((txt, [a, b]) => txt.replace(a, `<span class="pv">${b}</span>`), it.more || "");\n'
  'function togglePassive(i) {')
# keys: Back = Backspace / gamepad B (+ Esc in this browser preview); Q / E tabs; "/" search
r('  if (key === "Escape" || (key === "Backspace" && S.tryOn)) { handleBack(); return; }',
  '  if (key === "Escape" || key === "Back" || key === "Backspace") { handleBack(); return; }\n'
  '  if (key === "/") { if (S.open && !S.tryOn) { S.focus = true; S.searchAt = S.t; S.press.search = S.t; sfx("UiClick"); } return; }\n'
  '  if (key === "q" || key === "Q" || key === "e" || key === "E") { const i = TABS.findIndex((t) => t.key === S.tab); setTab(TABS[(i + (key.toLowerCase() === "e" ? 1 : 3)) % 4].key); return; }')
r('D(26.2, { key: "Escape", chip: "Esc", what: "clear the search" }),', 'D(26.2, { key: "Back", chip: "Backspace / B", what: "clear the search" }),')
r('D(3.6, { key: "Escape", chip: "Esc", what: "clear the search" }),', 'D(3.6, { key: "Back", chip: "Backspace / B", what: "clear the search" }),')
r('D(15.3, { key: "Escape", chip: "Esc", what: "back one step" }),', 'D(15.3, { key: "Back", chip: "Backspace / B", what: "back one step" }),')
r('"Search finds any weapon or ability, with its slot on a chip · Esc clears it"', '"Search finds any weapon or ability, with its slot on a chip · Backspace / B clears it"')
r('[3.5, 4.5, "Esc clears it"],', '[3.5, 4.5, "Backspace / B clears it"],')
r('"Esc / B always goes back one step: dropdown → info → search → skins → close"', '"Backspace / B always goes back one step: dropdown → info → search → skins → close"')
r('"✕ (or Esc): the drips pull up, the slime squeezes out, back to the lobby"', '"✕ (or Backspace / B): the drips pull up, the slime squeezes out, back to the lobby"')
r('"If the server says no, nothing changes: same coins, still locked, a red note · extra clicks while BUYING… do nothing"',
  '"If the server says no, nothing changes: same coins, still locked, its reason in red · extra clicks while BUYING… do nothing"')
r('"The Koi skin comes with the TEST BUNDLE (Robux, in the Shop)"', '"A bundle skin: IN BUNDLE opens that bundle\'s card (Robux)"')
r('"WEAPONS flips back · the AK now wears Rice Paper on its card, the render and in PREVIEW"', '"WEAPONS flips back · Rice Paper is on the AK\'s slot: its card, the render and PREVIEW wear it"')
r('"Hover one for what it does and its real numbers · a locked one says how many kills to go"', '"Hover one for what it does and its real numbers · a locked one says how many kills it needs"')
r('"Two can be on at a time: a third asks you to take one off first"', '"Two can be on at a time: a third says turn one off first"')
r('"Click to take one off, click another to put it on: gold pours into the badge"', '"Turn one off, another on: gold pours into the badge, and the numbers it changes turn green"')

for old, new, count in R:
    n = s.count(old)
    if n != count:
        sys.exit(f"expected {count} match(es), found {n}:\n{old[:170]}")
    s = s.replace(old, new)
left = [l.strip() for l in s.split("\n") if "skinEq" in l]
if left:
    sys.exit("skinEq still used: " + " | ".join(left))
open(P, "w", encoding="utf-8").write(s)
print("patched", len(R), "places;", len(s), "bytes")

# data: per-slot skins, the 10 s lock after a use, the passives' effect on the numbers (PassiveConfig details)
D = os.path.join(HERE, "src/data.js")
d = open(D, encoding="utf-8").read()
d = d.replace('  skinEq: { InkPistol: "InkPistol_Stencil" },', '  slotSkin: { Secondary: "InkPistol_Stencil" },   // Loadout.Skins[slot]')
assert d.count('ST("LOCK AFTER USE", "st_lock.svg", "5 s", 3)') == 2
d = d.replace('ST("LOCK AFTER USE", "st_lock.svg", "5 s", 3)', 'ST("LOCK AFTER USE", "st_lock.svg", "10 s", 2)')
d = d.replace("KEY Q / 4 · PAD Y · LOCKED 5 s AFTER USE · OWNED FROM LEVEL 1", "KEY Q / 4 · PAD Y · LOCKED 10 s AFTER A USE, 5 s AFTER A SPAWN · OWNED FROM LEVEL 1")
if "PASSIVE_FX" not in d:
    d = d.replace("// weapon level from kills", '''// what an equipped passive changes on screen (PassiveConfig details): stat rows [value, segments] and info-line swaps
export const PASSIVE_FX = {
  "InkAK.QuickMag": { more: [["RELOAD 1.6 s", "RELOAD 1.36 s"]] },
  "InkAK.DeepMag": { more: [["MAG 30", "MAG 36"]] },
  "InkBurstRifle.SnapBurst": { stat: { "FIRE RATE": ["454 RPM", 4] } },
  "InkShotgun.FastPump": { more: [["RELOAD 2.2 s", "RELOAD 1.87 s"]] },
  "InkSniper.HairTrigger": { more: [["CHARGE 0.55 s", "CHARGE 0.5 s"]] },
  "InkSniper.BoltOil": { more: [["RELOAD 2.4 s", "RELOAD 2.04 s"]] },
  "InkPistol.ExtendedClip": { more: [["MAG 12", "MAG 16"]] },
  "InkGrenade.LongThrow": { stat: { "THROW SPEED": ["81", 5] } },
  "InkGrenade.ShortFuse": { more: [["FUSE 0.95 s", "FUSE 0.71 s"]] },
  "InkGrenade.BigSplash": { stat: { "BLAST RADIUS": ["13.2 STUDS", 3] } },
  "InkRPG.BigBang": { more: [["SPLASH 10 STUDS", "SPLASH 11.2 STUDS"]] },
  "InkRPG.HotLoader": { more: [["RELOAD 2.0 s", "RELOAD 1.7 s"]] },
  "InkRPG.LongFlight": { stat: { RANGE: ["118 STUDS", 5] } },
};
// weapon level from kills''')
open(D, "w", encoding="utf-8").write(d)
print("data ok:", "slotSkin" in d, "PASSIVE_FX" in d)
