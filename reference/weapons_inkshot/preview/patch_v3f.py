# Plan v3.1, the ★ picks gallery (after patch_v3e.py): switches for the few alternatives the gallery shows next to a
# ★ pick (D5 gems, D40 labels, D41 PREVIEW's colour), two still scenes, and hooks for the stills.
#   window.__lo.opt({ gems: "soon" | "price" | "hide", labels: "big" | "small", preview: "magenta" | "purple" })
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

rep("""let PHONE = false;""", """let PHONE = false;
// the options the ★ picks gallery shows beside a pick (PLAN §11): ★ = gems "soon", labels "big", preview "magenta"
const OPT = { gems: "soon", labels: "big", preview: "magenta" };""")
rep("""    out.push({ role: "gems", face: "purple", text: "SOON", icon: "gem" });   // Buy With Gems: shown as designed, "coming soon" until gems exist""",
    """    if (OPT.gems !== "hide") out.push(OPT.gems === "price" ? { role: "gems", face: "purple", text: fmtN(Math.round(it.price / 10)), icon: "gem", dim: true }
      : { role: "gems", face: "purple", text: "SOON", icon: "gem" });   // Buy With Gems: shown as designed, "coming soon" until gems exist (D5)""")
rep("""  out.push({ role: "preview", face: "magenta", text: "PREVIEW" });""", """  out.push({ role: "preview", face: OPT.preview, text: "PREVIEW" });""")
rep("""    B.b.className = "ab " + b.face;""", """    B.b.className = "ab " + b.face + (b.dim ? " dim" : "");""")
rep("""  scaling: { start: { open: true, device: "pc", cx: 1300, cy: 700 },""", """  picksOwned: { start: { open: true, cx: 1500, cy: 700 }, dur: 30, ev: [] },   // still scenes for the ★ picks gallery
  picksLocked: { start: { open: true, sel: "InkSniper", cx: 1500, cy: 700 }, dur: 30, ev: [] },
  scaling: { start: { open: true, device: "pc", cx: 1300, cy: 700 },""")
rep("""  pins(on = true) {""", """  opt(o = {}) { Object.assign(OPT, o); stage.classList.toggle("labels-small", OPT.labels === "small"); render(); return { ...OPT }; },
  pointer(x, y) { const c = S.cur; c.x = c.fx = c.tx = x; c.y = c.fy = c.ty = y; pointerMove(x, y); return S.hover; },
  pins(on = true) {""")
open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")

C = os.path.join(HERE, "stage.css")
css = open(C, encoding="utf-8").read()
css += """
/* the ★ picks gallery's alternatives: D40 B (the morning's small labels), D5 B (a proposed gem price, not buyable) */
#stage.labels-small .ab .lw > .tx { font-size: 18.6px; --ts: 1.3px; --tc: #111; --sy: 2.6px; --sc: rgba(0, 0, 0, .85); }
.ab.dim { filter: grayscale(.7) brightness(.85); }
"""
open(C, "w", encoding="utf-8").write(css)
print("stage.css +picks")
