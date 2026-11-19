# Plan v3.1 (2026-10-29, afternoon; after patch_v3d.py): the user's second edit of the frame. "State: Locked Kart (Buy)"
# 1404:814 is visible now and both buttons got [Icon] + [Number] layers (1429:53 / 1429:55 coin, 1429:59 / 1429:57 gem):
# a 49 px icon and a white 38.6 px Fredoka number with a 1.5 px black outline, like the counters. So:
#   - a locked item's row is your Buy row: [coin + price] [gem + SOON] [PREVIEW]; gems stay "coming soon"
#   - the other labels use the same white outlined text (30 px) so the row reads as one set; PREVIEW turns ink magenta
#     (your gem button owns the purple)
#   - button faces run top to bottom like your gradients (the preview had them left to right)
#   - the counter's gem is tilted 15° and 54.6 px, as in your frame (the preview had it upright at 66.9 px)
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

# the counters: an optional icon rotation; the gem as drawn in Figma (54.6 px box, image cropped to 85 %, -15°)
rep("""  const ic = img(c, icon, "", { left: iconBox[0] + "px", top: iconBox[1] + "px", width: iconBox[2] + "px", height: iconBox[2] + "px", transformOrigin: "50% 100%" });""",
    """  const ic = img(c, icon, "", { left: iconBox[0] + "px", top: iconBox[1] + "px", width: iconBox[2] + "px", height: iconBox[2] + "px" });""")
rep("""  return { c, n, m, flash, ic, plus, sh };""", """  return { c, n, m, flash, ic, plus, sh, rot: iconBox[3] || 0 };""")
rep("""const gemE = mkCur(0, 0, [1474.7, 83.8, 230.3, 51], "gem.png", [1442, 76, 66.9], [1506, 87, 130], [1658.8, 88.6, 41.4], "more_blue.png");""",
    """const gemE = mkCur(0, 0, [1474.7, 83.8, 230.3, 51], "gem.png", [1443.47, 77.47, 63.93, 15], [1506, 87, 130], [1658.8, 88.6, 41.4], "more_blue.png");   // Figma 1423:44: 54.6 px, -15°, 85 % crop""")
rep("""    setT(cur.ic, `translateY(${f3(hy)}px) scale(${f3(sq)}, ${f3(2 - sq)})`);""",
    """    setT(cur.ic, `translateY(${f3(hy)}px) rotate(${cur.rot}deg) scale(${f3(sq)}, ${f3(2 - sq)})`);""")

# the button row: your Buy row for a locked item
rep("""    out.push({ role: "buy", face: "gold", text: buying ? "BUYING..." : armed ? "SURE?" : fmtN(it.price), coin: !armed && !buying, armed });""",
    """    out.push({ role: "buy", face: "gold", text: buying ? "BUYING..." : armed ? "SURE?" : fmtN(it.price), icon: !armed && !buying ? "coin" : null, armed });
    out.push({ role: "gems", face: "purple", text: "SOON", icon: "gem" });   // Buy With Gems: shown as designed, "coming soon" until gems exist""")
rep("""  out.push({ role: "preview", face: "purple", text: "PREVIEW" });""", """  out.push({ role: "preview", face: "magenta", text: "PREVIEW" });""")
rep("""  else if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); }""",
    """  else if (role === "soon") { sfx("UiError"); toast("More abilities are on the way", ""); }
  else if (role === "gems") { sfx("UiClick"); toast("Gems - coming soon", ""); }""")
rep("""const btnHtml = (b) => (b.coin ? `<img src="${ASSET("coin_small.png")}">` : "") + (b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text);""",
    """// a price is your [Icon] + [Number] (Figma 1429:53-59); other labels are words in the same white outlined text
const btnHtml = (b) => b.icon ? `<img class="bic ${b.icon}" src="${ASSET(b.icon + ".png")}"><span class="bnum tx">${b.text}</span>`
  : b.text === "BUYING..." ? 'BUYING<span class="bd">.</span><span class="bd">.</span><span class="bd">.</span>' : b.text;""")

# the "Every button" demo presses the gem button too (everything after it moves 1.4 s later)
rep("""    D(37.2, { move: "btn:buy", dur: 0.4 }), D(38.2, { click: true }), D(39.2, { click: true }),
    D(41.6, { move: "card:InkAK", dur: 0.6 }), D(42.3, { click: true }),
    D(43.0, { move: "pas:0", dur: 0.5 }), D(44.4, { click: true }), D(45.6, { click: true }),
    D(46.6, { move: "info", dur: 0.5 }), D(47.8, { click: true }), D(49.0, { click: true }),
    D(50.0, { move: "close", dur: 0.5 }), D(51.2, { click: true }),
    D(52.2, { move: "lobbybtn", dur: 0.6 }), D(53.6, { click: true }),
    D(55.4, { move: { x: 1480, y: 640 }, dur: 0.8 }),
  ] },""", """    D(37.2, { move: "btn:gems", dur: 0.4 }), D(38.2, { click: true }),
    D(39.2, { move: "btn:buy", dur: 0.4 }), D(40.0, { click: true }), D(41.0, { click: true }),
    D(43.0, { move: "card:InkAK", dur: 0.6 }), D(43.7, { click: true }),
    D(44.4, { move: "pas:0", dur: 0.5 }), D(45.8, { click: true }), D(47.0, { click: true }),
    D(48.0, { move: "info", dur: 0.5 }), D(49.2, { click: true }), D(50.4, { click: true }),
    D(51.4, { move: "close", dur: 0.5 }), D(52.6, { click: true }),
    D(53.6, { move: "lobbybtn", dur: 0.6 }), D(55.0, { click: true }),
    D(56.8, { move: { x: 1480, y: 640 }, dur: 0.8 }),
  ] },""")
rep("""  buttons: { start: { open: true, cx: 1500, cy: 640 }, dur: 57.0, ev: [""", """  buttons: { start: { open: true, cx: 1500, cy: 640 }, dur: 58.4, ev: [""")
rep("""    [35.6, 41.6, "Price · glints every 4 s · press 1 rolls it to SURE? · press 2: BUYING… (the dots bounce), bought"],
    [41.6, 46.6, "Passive badge · hover: grows, wobbles, the tooltip unfolds · press: gold pours in or drains out"],
    [46.6, 50.0, "ⓘ · hover: wiggles and glows · press: gold ink, the description flips to the extra numbers"],
    [50.0, 52.2, "✕ · red ink, the content falls, the panel shrinks back into WEAPONS"],
    [52.2, 57.0, "WEAPONS in the lobby · hover: lifts with a shine · press: blue ink, the panel grows out of it again"],""",
    """    [35.6, 39.1, "Your buy row: gem button · hover: lifts, shine · press: purple ink, \\"Gems - coming soon\\" (until you say)"],
    [39.1, 43.0, "Coin price · glints every 4 s · press 1 rolls it to SURE? · press 2: BUYING… (the dots bounce), bought"],
    [43.0, 48.0, "Passive badge · hover: grows, wobbles, the tooltip unfolds · press: gold pours in or drains out"],
    [48.0, 51.4, "ⓘ · hover: wiggles and glows · press: gold ink, the description flips to the extra numbers"],
    [51.4, 53.6, "✕ · red ink, the content falls, the panel shrinks back into WEAPONS"],
    [53.6, 58.4, "WEAPONS in the lobby · hover: lifts with a shine · press: blue ink, the panel grows out of it again"],""")
rep("""    [0.2, 2.3, "A locked weapon: coin price on the card, the padlock drops on the gun"],""",
    """    [0.2, 2.3, "A locked weapon: your buy row shows its coin price and the gem button (SOON); the padlock drops on the gun"],""")
rep("""    [41.7, 45.3, "Not enough coins: the button shakes, the counter blinks red, a toast says how many more you need"],""",
    """    [41.7, 45.3, "Locked: your buy row (coins, and gems SOON) · not enough coins: it shakes, a toast says how many you need"],""")

open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")

C = os.path.join(HERE, "stage.css")
css = open(C, encoding="utf-8").read()
css = css.replace("#stage.phone .ab .tx { font-size: 22.5px; top: 11px; }", "#stage.phone .ab .tx { font-size: 32px; }")
css += """
/* v3.1: your Buy row (Figma 1404:814, 1429:53-59). Faces run top to bottom like the Figma gradients; labels are white
   with a black outline and a 1 px shadow; a price is a 49 px icon + a 38.6 px number in a 148 px box. */
.ab.gold { background: linear-gradient(#f0ae0a, #d99500); }
.ab.purple { background: linear-gradient(#9a12e0, #6a00c8); }
.ab.green { background: linear-gradient(#3fd84a, #13a52a); }
.ab.grey { background: linear-gradient(#8b9096, #61666c); }
.ab.blue { background: linear-gradient(#36b7ff, #1477e6); }
.ab.magenta { background: linear-gradient(#f13ee3, #a1009a); }
.ab .tx { top: 0; height: 49px; display: flex; align-items: center; justify-content: center; font-size: 30px; --ts: 2.4px; --tc: #000; --sy: 1px; --sc: #000; }
.ab .tx .bic { position: absolute; left: 51.4px; top: 0; width: 49px; height: 49px; }
.ab .tx .bic.gem { left: 47px; top: -4.2px; width: 57.4px; height: 57.4px; }
.ab .tx .bnum { position: absolute; left: 100.4px; width: 148px; top: 0; height: 49px; display: flex; align-items: center; justify-content: center;
  font-size: 38.58px; --ts: 3px; --tc: #000; --sy: 1px; --sc: #000; }
"""
open(C, "w", encoding="utf-8").write(css)
print("stage.css +v3.1")
