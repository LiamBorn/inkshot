# Plan v3, part 3 (run after patch_v3.py and patch_v3b.py): the hover clocks, button-label rolls, the dropdown
# highlight and the button row's pop-in are detected on the fixed clock (every 1/120 s step), not when a frame is drawn,
# so a still taken at any time shows exactly what a video frame shows.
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

# one step function for everything that starts a motion when something changes
rep("""// a press splashes ink in the button's colour""", """const btnHtml = (b) => (b.coin ? `<img src="${ASSET("coin_small.png")}">` : "") + (b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text);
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
  // the dropdown highlight follows the hovered option
  for (const [w, dd] of [["rarity", ddRar], ["owned", ddOwn]]) {
    const opts = w === "rarity" ? RAR_OPTS : OWN_OPTS, hiI = S.dd === w && S.hot && S.hot.startsWith(`opt:${w}:`) ? opts.indexOf(S.hot.split(":")[2]) : -1;
    if (hiI !== dd.hiI) { dd.hiFrom = dd.hiY ?? 4 + Math.max(0, hiI) * 31; dd.hiI = hiI; dd.hiAt = t; }
  }
}
// a press splashes ink in the button's colour""")

rep("""  // hover / pad focus clocks: whatever is under the pointer (or the pad's focus ring) eases in and out
  const hot = S.pad && S.open && !S.tryOn && !S.closing ? padHot() : S.hover;
  if (hot !== S.hot) { if (S.hot) S.hov[S.hot] = { on: false, at: t }; if (hot) S.hov[hot] = { on: true, at: t }; S.hot = hot; }
  const ca = S.closing ? t - S.closeAt : -1;       // closing age""", """  stepMotion();
  const ca = S.closing ? t - S.closeAt : -1;       // closing age""")

rep("""  const bs = buttonsNow();
  const sig = bs.map((b) => b.role + b.face).join(",");
  if (sig !== S.btnSig) { S.btnSig = sig; S.btnAt = t; }""", """  const bs = buttonsNow();""")
rep("""    const html = (b.coin ? `<img src="${ASSET("coin_small.png")}">` : "") + (b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text);
    if (B.lr === b.role && B.html != null && B.html !== html) { B.old = B.html; B.rollAt = t; }   // same button, new label: it rolls
    B.lr = b.role; B.html = html;
    setH(B.tx, html);""", """    setH(B.tx, btnHtml(b));   // (a new label rolls: stepMotion)""")
rep("""    const hiI = S.hot && S.hot.startsWith(`opt:${w}:`) ? opts.indexOf(S.hot.split(":")[2]) : -1;
    if (hiI !== dd.hiI) { dd.hiFrom = dd.hiY ?? 4 + Math.max(0, hiI) * 31; dd.hiI = hiI; dd.hiAt = t; }
""", "")

# the fixed clock steps the motion detection too
rep("""    while (S.events.length && S.events[0].t <= S.t + 1e-9) runEvent(S.events.shift());
    if (S.buyingId && S.t - S.buyingAt >= 0.5) landPurchase();""", """    while (S.events.length && S.events[0].t <= S.t + 1e-9) runEvent(S.events.shift());
    if (S.buyingId && S.t - S.buyingAt >= 0.5) landPurchase();
    stepMotion();""")

open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")

C = os.path.join(HERE, "stage.css")
css = open(C, encoding="utf-8").read()
css = css.replace(".dd .hi { position: absolute; left: 4px; height: 24px; border-radius: 3px; background: rgba(255, 255, 255, .22); opacity: 0; }",
                  ".dd .hi { position: absolute; left: 4px; height: 24px; border-radius: 3px; background: rgba(255, 255, 255, .32); box-shadow: inset 3px 0 0 #ffe14a; opacity: 0; }")
open(C, "w", encoding="utf-8").write(css)
