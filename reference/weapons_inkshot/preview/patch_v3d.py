# Plan v3, part 4 (after patch_v3c.py): the passive tooltip's open clock also runs on the fixed step (stills on a phone
# showed it closed); two walkthrough pins moved off the caption and the PREVIEW button.
import os
HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src", "weapons.js")
src = open(P, encoding="utf-8").read()
def rep(old, new, count=1):
    global src
    n = src.count(old)
    if n != count: raise SystemExit(f"expected {count} x, found {n}:\n{old[:160]}")
    src = src.replace(old, new)
rep("""  // the dropdown highlight follows the hovered option""", """  // the passive tooltip opens on hover, pad focus or (phone) the first tap
  { const it = curItem(), pl = it ? PASSIVES[it.id] || [] : [];
    const ti = PHONE ? S.tipTap ?? -1 : S.hover && S.hover.startsWith("pas:") ? +S.hover.slice(4) : S.padTip ?? -1, tp = S.lvlShown && ti >= 0 ? pl[ti] : null;
    if (tp && S.tipFor !== it.id + ti) { S.tipFor = it.id + ti; S.tipAt = t; }
    if (!tp) S.tipFor = null; }
  // the dropdown highlight follows the hovered option""")
rep("""    if (tp && S.tipFor !== it.id + ti) { S.tipFor = it.id + ti; S.tipAt = t; }
    if (!tp) S.tipFor = null;
    setD(tipE, !!tp);""", """    setD(tipE, !!tp);   // (its open clock: stepMotion)""")
rep("""[838, 800, "Buttons"], [838, 1040, "Description"],
  [1640, 862, "ⓘ extra numbers"]];""", """[838, 800, "Buttons"], [1700, 1000, "Description"],
  [1660, 846, "ⓘ extra numbers"]];""")
open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")

# the passive badges are pressable when the item shows them: read from the state, not from the last drawn frame
src = open(P, encoding="utf-8").read()
rep("""const hasNew = (it) =>""", """const pasShown = () => { const it = curItem(); return !!it && isOwned(it) && !it.soon && !it.ability && (PASSIVES[it.id] || []).length === 3; };
const hasNew = (it) =>""")
rep("""  if (S.lvlShown) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X""", """  if (pasShown()) for (let i = 0; i < 3; i++) if (inR(x, y, PAS_X""")
rep("""    else if (k === "PadUp") go(S.lvlShown ? "pas:0" : "card");""", """    else if (k === "PadUp") go(pasShown() ? "pas:0" : "card");""")
rep("""tp = S.lvlShown && ti >= 0 ? pl[ti] : null;
    if (tp && S.tipFor""", """tp = pasShown() && ti >= 0 ? pl[ti] : null;
    if (tp && S.tipFor""")
open(P, "w", encoding="utf-8").write(src)
print("patched (pasShown)", len(src), "bytes")

# captions: room for the long ones; the key chip sits above the caption line
C = os.path.join(HERE, "stage.css")
css = open(C, encoding="utf-8").read()
css += """
.demoui .caption { max-width: 1780px; }
.demoui .keychip { top: 905px; }
"""
open(C, "w", encoding="utf-8").write(css)
src = open(P, encoding="utf-8").read()
rep('''"Click: the panel grows out of the button like a goo blob, lands with a wobble, then everything drops in like a list"''',
    '''"Click: the panel grows out of the button like a goo blob, wobbles, then everything drops in like a list"''')
open(P, "w", encoding="utf-8").write(src)

# a refused third passive (two are on already) shakes without ink, like a locked one
src = open(P, encoding="utf-8").read()
rep("""if (!it || (S.kills[it.id] || 0) < LEVELS[h.i] || (PHONE && S.tipTap !== h.i)) return; c = "gold"; }""",
    """if (!it || (S.kills[it.id] || 0) < LEVELS[h.i] || (PHONE && S.tipTap !== h.i)) return;
    const eq = S.pasEq[it.id] || [], p = (PASSIVES[it.id] || [])[h.i]; if (p && !eq.includes(p.id) && eq.length >= PASSIVE_SLOTS) return; c = "gold"; }""")
open(P, "w", encoding="utf-8").write(src)
