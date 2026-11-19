# Plan v3.2 (2026-10-29, after "There is not going to be any Equip button so remove that" and "No need on a Equip
# weapon because when a player joins in the match it'll allow the user to be able to pick there loadout"):
#   - no EQUIP / EQUIPPED anywhere: an owned weapon's row is SKINS · PREVIEW; the green tick = "in your loadout"
#     (picked when you join a match, in the live loadout screen)
#   - skins: clicking a skin you own wears it on that gun (kept per gun, for whenever you pick it); a skins row is
#     WEAPONS, or IN CRATES / IN BUNDLE · WEAPONS for a locked one
#   - pad X = SKINS (was EQUIP); a purchase adds "Pick it in your loadout when you join a match"
#   - the demos and captions lose their EQUIP presses (run after patch_v3f.py)
import os

HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src", "weapons.js")
src = open(P, encoding="utf-8").read()

def rep(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        raise SystemExit(f"expected {count} x, found {n}:\n{old[:160]}")
    src = src.replace(old, new)

# skins are worn per gun (no Equip button: the loadout is picked when you join a match)
rep("""const slotSkinOf = (it) => (S.equip[SLOT_OF[it.slot]] === it.id ? S.slotSkin[SLOT_OF[it.slot]] || "Default" : "Default");
const eqImg = (it) => { const k = S && S.slotSkin ? skinOf(it.id, slotSkinOf(it)) : null; return k ? k.img : it.img; };   // the picture it wears""",
"""// no Equip button here (your call, 2026-10-29): the loadout is picked when you join a match, so a skin is worn per gun
const slotSkinOf = (it) => (S && S.wear && S.wear[it.id]) || "Default";
const eqImg = (it) => { const k = S && S.wear ? skinOf(it.id, slotSkinOf(it)) : null; return k ? k.img : it.img; };   // the picture it wears""")
rep("""slotSkin: { ...START.slotSkin }, prevSkin: null,""",
    """wear: Object.fromEntries(Object.entries(START.slotSkin).map(([slot, k]) => [START.equip[slot], k])), prevSkin: null,""")

# the button rows
rep("""    const k = curSkin() || skinOf(it.id, slotSkinOf(it));
    const own = S.skinOwned.has(k.id), eq = S.equip[slotOf(it)] === it.id && slotSkinOf(it) === k.id;
    return [own ? (eq ? { role: "equip", face: "grey", text: "EQUIPPED", off: true } : { role: "equip", face: "green", text: "EQUIP" }) :
      { role: "source", face: "grey", text: k.card === "BUNDLE" ? "IN BUNDLE" : "IN CRATES" }, { role: "weapons", face: "blue", text: "WEAPONS" }];""",
"""    const k = curSkin() || skinOf(it.id, slotSkinOf(it));   // a skin you own is worn by clicking its card
    return [...(S.skinOwned.has(k.id) ? [] : [{ role: "source", face: "grey", text: k.card === "BUNDLE" ? "IN BUNDLE" : "IN CRATES" }]), { role: "weapons", face: "blue", text: "WEAPONS" }];""")
rep("""  if (isOwned(it)) {
    const eq = S.equip[slotOf(it)] === it.id;
    out.push(eq ? { role: "equip", face: "grey", text: "EQUIPPED", off: true } : { role: "equip", face: "green", text: "EQUIP" });
    if (hasSkins(it))""", """  if (isOwned(it)) {   // no EQUIP: you pick your loadout when you join a match
    if (hasSkins(it))""")
rep("""   // EQUIPPED / COMING SOON: a wiggle""", """   // COMING SOON: a wiggle""")
rep("""  if (role === "equip") {
    const slotName = it.slot === "Ability" ? "ABILITY 1 (your Special)" : it.slot.toUpperCase();
    if (S.mode === "skins") {   // a skin goes on with its gun: both into the slot
      const k = curSkin(); if (!k || !S.skinOwned.has(k.id)) return;
      const slot = slotOf(it), newGun = S.equip[slot] !== it.id;
      S.equip[slot] = it.id; S.slotSkin[slot] = k.id === "Default" ? null : k.id; S.equipAt["skin:" + k.id] = S.t;
      if (newGun) { S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; }
      sfx("UiConfirm"); toast(k.id === "Default" ? `Equipped to ${slotName}` : `${k.name} skin on ${it.name}`, "green"); return;
    }
    if (S.equip[slotOf(it)] === it.id) return;
    S.equip[slotOf(it)] = it.id; S.slotSkin[slotOf(it)] = null; S.equipAt[it.id] = S.t; S.equipAt["tab:" + it.slot] = S.t; sfx("UiConfirm");   // another gun: the slot's skin clears
    toast(`Equipped to ${slotName}`, "green");
  } else if (role === "buy") {""", """  if (role === "buy") {""")

# a press on a skin you own wears it (a click, Enter or pad A; moving the selection with the keys or D-pad doesn't)
rep("""function setSel(key, quiet = false) {
  if (S.mode === "skins") { markSeen("Skin:" + key); if (S.skin === key) return; S.prevSkin = S.skin; S.skin = key; S.selAt = S.t; S.press["card:" + key] = S.t; if (!quiet) { sfx("UiClick"); ensureVisible(key); } return; }""",
"""// a skin you own goes on its gun when you press it, kept for whenever you pick that gun when you join a match
function wearSkin(key) {
  const it = curItem(), k = it && skinOf(it.id, key);
  if (!k || !S.skinOwned.has(k.id) || slotSkinOf(it) === k.id) return false;
  S.wear[it.id] = k.id === "Default" ? null : k.id; S.equipAt["skin:" + k.id] = S.t; S.press["card:" + key] = S.t; sfx("UiConfirm");
  toast(k.id === "Default" ? `${it.name}: the default look` : `${k.name} skin on ${it.name}`, "green");
  return true;
}
function setSel(key, quiet = false, silent = false) {
  if (S.mode === "skins") { markSeen("Skin:" + key); if (S.skin === key) return; S.prevSkin = S.skin; S.skin = key; S.selAt = S.t; S.press["card:" + key] = S.t; if (!quiet) { if (!silent) sfx("UiClick"); ensureVisible(key); } return; }""")
rep("""  else if (h.k === "card") setSel(h.key);""",
    """  else if (h.k === "card") { if (S.mode === "skins") { setSel(h.key, false, true); if (!wearSkin(h.key)) sfx("UiClick"); } else setSel(h.key); }""")
rep("""  if (key === "Enter") { const b = buttonsNow()[0]; if (b && !b.off) press(b.role); }""",
    """  if (key === "Enter") { if (S.mode === "skins" && S.skin && wearSkin(S.skin)) return; const b = buttonsNow()[0]; if (b && !b.off) press(b.role); }""")
rep("""    else if (k === "PadA") { go("btn:0"); }""", """    else if (k === "PadA") { if (!(S.mode === "skins" && wearSkin(S.skin))) go("btn:0"); }""")
rep("""    const eqd = e.skin ? S.equip[slotOf(it)] === it.id && slotSkinOf(it) === e.skin.id : S.equip[slotOf(it)] === it.id;""",
    """    const eqd = e.skin ? slotSkinOf(it) === e.skin.id : S.equip[slotOf(it)] === it.id;   // a skin: worn · a weapon: in your loadout""")

# after a purchase: how to use it
rep("""  toast(`${it.name} unlocked! Get 10 kills with it for its first passive`, "gold");""",
    """  toast("Pick it in your loadout when you join a match", "");
  toast(`${it.name} unlocked! Get 10 kills with it for its first passive`, "gold");""")

# the pad: X = SKINS
rep("""const padBar = el("div", "padbar", scr, [["A", "Select"], ["B", "Back"], ["LB RB", "Tabs"], ["X", "Equip"], ["Y", "Preview"]]""",
    """const padBar = el("div", "padbar", scr, [["A", "Select"], ["B", "Back"], ["LB RB", "Tabs"], ["X", "Skins"], ["Y", "Preview"]]""")
rep("""  if (k === "PadX") { const b = buttonsNow().find((x) => x.role === "equip"); if (b && !b.off) press("equip"); else sfx("UiError"); return; }""",
    """  if (k === "PadX") { const b = buttonsNow().find((x) => x.role === "skins" || x.role === "weapons"); if (b) { press(b.role); setPf("card"); } else sfx("UiError"); return; }""")

# demos without EQUIP
rep("""    D(50.6, { move: "btn:equip", dur: 0.4 }), D(51.2, { click: true }),
""", "")
rep("""    D(57.2, { move: "card:InkAK_RicePaper", dur: 0.5 }), D(57.8, { click: true }), D(58.6, { move: "btn:equip", dur: 0.4 }), D(59.2, { click: true }),""",
    """    D(57.2, { move: "card:InkAK_RicePaper", dur: 0.5 }), D(57.8, { click: true }),""")
rep("""    D(23.8, { move: "btn:equip", dur: 0.5 }), D(25.0, { click: true }), D(26.1, { click: true }),
    D(27.0, { move: "btn:skins", dur: 0.4 }), D(28.0, { click: true }),
    D(29.4, { move: "btn:weapons", dur: 0.4 }), D(30.0, { click: true }),""",
    """    D(23.8, { move: "btn:skins", dur: 0.5 }), D(24.8, { click: true }),
    D(25.9, { move: "card:InkShotgun_TrafficCone", dur: 0.5 }), D(26.7, { click: true }),
    D(28.0, { move: "btn:weapons", dur: 0.4 }), D(28.8, { click: true }),""")
rep("""    D(11.6, { move: "btn:equip", dur: 0.4 }), D(12.2, { click: true }),
""", "")
rep("""    D(5.7, { move: "btn:equip", dur: 0.5 }), D(6.3, { click: true }),
""", "")
rep("""    D(9.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(9.9, { key: "PadA", chip: "A", what: "EQUIP" }),""",
    """    D(9.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(9.9, { key: "PadRight", chip: "D-pad →", what: "next button" }),""")
rep("""    D(14.8, { key: "PadDown", chip: "D-pad ↓", what: "the buttons" }), D(15.6, { key: "PadRight", chip: "D-pad →", what: "SKINS" }),""",
    """    D(14.8, { key: "PadDown", chip: "D-pad ↓", what: "the buttons" }),""")

# captions
rep("""    [50.4, 52.2, "EQUIP: the tick splats on, the label rolls to EQUIPPED"],""",
    """    [50.4, 52.2, "It's yours: you pick it in your loadout when you join a match (no Equip button here)"],""")
rep("""    [57.0, 60.0, "Equip one you own: the gun, its card and its tab all wear it"],""",
    """    [57.0, 60.0, "Click a skin you own to wear it: the gun, its card and its tab show it"],""")
rep("""    [23.8, 27.0, "EQUIP · hover: lifts and brightens · press: green ink, the label rolls to EQUIPPED · EQUIPPED just wiggles"],
    [27.0, 31.0, "SKINS / WEAPONS · blue ink, the cards flip to the skins and back"],""",
    """    [23.8, 25.8, "SKINS · hover: lifts and brightens · press: blue ink, the cards flip to the gun's skins"],
    [25.8, 27.9, "A skin you own · press: its ink, the tick splats on: you wear it (no Equip button)"],
    [27.9, 31.0, "WEAPONS · blue ink, the cards flip back"],""")
rep("""    [11.5, 17.0, "EQUIP: the tick splats on, the tab shows your new gun"],""",
    """    [11.5, 17.0, "It's yours: you pick it in your loadout when you join a match (no Equip button here)"],""")
rep("""    [4.1, 7.2, "Pick one you own and EQUIP it: the tick splats onto the card"],""",
    """    [4.1, 7.2, "Click a skin you own to wear it: the tick splats onto the card (no Equip button)"],""")
rep("""    [14.9, 17.5, "WEAPONS flips back · Rice Paper is on the AK's slot: its card, the render and PREVIEW wear it"],""",
    """    [14.9, 17.5, "WEAPONS flips back · the AK now wears Rice Paper: its card, the render and PREVIEW show it"],""")
rep("""    [7.4, 10.8, "A on a card jumps to its buttons · A again presses one (here EQUIP)"],""",
    """    [7.4, 10.8, "A on a card jumps to its buttons (SKINS, PREVIEW) · the D-pad walks along them"],""")
rep("""[41.5, 52.2, "STEP 7 / 13", "Buy and equip"]""", """[41.5, 52.2, "STEP 7 / 13", "Buy"]""")

open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")
