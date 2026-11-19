"""Draws dump_layout.lua JSON as an HTML page (+ checks), screenshotted by kit/record.mjs page.
   python3 render_dump.py <dump.json> <out.html> [--lobby]   -> prints the checks"""
import json, sys, os, html
HERE = os.path.dirname(os.path.abspath(__file__))
ICONS = json.load(open(os.path.join(HERE, "../lead/icons/ids.json")))
BYID = {"rbxassetid://" + v: k for k, v in ICONS.items()}
BYID["rbxassetid://71380295552106"] = "coin"; BYID["rbxassetid://133025753349175"] = "gem"
d = json.load(open(sys.argv[1])); out = sys.argv[2]
W, H = d["w"], d["h"]
kit = os.path.relpath(os.path.join(HERE, "../../kit"), os.path.dirname(os.path.abspath(out)))
icons = os.path.relpath(os.path.join(HERE, "../lead/icons"), os.path.dirname(os.path.abspath(out)))
def rgb(c, t=0): return f"rgba({c[0]},{c[1]},{c[2]},{1 - t:.3f})"
W8 = {"Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700, "ExtraBold": 800, "Heavy": 800}
parts = []; issues = []
phone = d.get("mode") == "Phone"
for i, e in enumerate(d["nodes"]):
    st = f"left:{e['x']:.1f}px;top:{e['y']:.1f}px;width:{e['w']:.1f}px;height:{e['h']:.1f}px;z-index:{e['z'] * 100 + i // 50};"
    if e.get("r"): st += f"transform:rotate({e['r']}deg);"
    if e["bt"] < 1: st += f"background:{rgb(e['bg'], e['bt'])};"
    k = e.get("k", 1)
    if "cr" in e: st += f"border-radius:{min(e['cr'] * k, 999)}px;"
    if "st" in e and e["st"][1] < 1: st += f"box-shadow:inset 0 0 0 {max(0.5, e['st'][2] * k):.1f}px {rgb(e['st'][0], e['st'][1])};"
    inner = ""
    if "t" in e and e["t"] and e.get("tt", 0) < 1:
        ax = {"Left": "flex-start", "Center": "center", "Right": "flex-end"}[e["ax"]]
        ay = {"Top": "flex-start", "Center": "center", "Bottom": "flex-end"}[e["ay"]]
        ta = {"Left": "left", "Center": "center", "Right": "right"}[e["ax"]]
        ws = "normal" if e.get("wr") else "nowrap"
        ov = "hidden" if e.get("wr") else "visible"  # one-line labels: Roblox measured them; the browser's glyphs differ a little
        inner = (f'<div style="position:absolute;inset:0;display:flex;align-items:{ay};justify-content:{ax};text-align:{ta};white-space:{ws};overflow:{ov};'
                 f'color:{rgb(e["tc"], e["tt"])};font-size:{e["ts"] * k:.1f}px;font-weight:{W8.get(e["tw"], 500)};line-height:1.15">{html.escape(e["t"])}</div>')
        if e["ts"] * k < 13 * (0.77 if phone else 0.5) and e["ts"] * k > 0:
            issues.append(f"small text {e['ts']*k:.1f}px: {e['n']} '{e['t'][:30]}'")
    if "i" in e and e["i"] and e.get("it", 0) < 1:
        name = BYID.get(e["i"])
        if name:
            tint = rgb(e["ic"], e["it"])
            inner += (f'<div style="position:absolute;inset:0;background:{tint};-webkit-mask:url({icons}/{name}.png) center/contain no-repeat"></div>'
                      if name not in ("coin", "gem") else f'<img src="{icons}/{name}.png" style="position:absolute;inset:0;width:100%;height:100%;object-fit:contain">')
        else:
            inner += '<div style="position:absolute;inset:0;background:repeating-linear-gradient(45deg,#2a2d38 0 6px,#20232c 6px 12px);opacity:.6"></div>'
    parts.append(f'<div title="{html.escape(e["n"])}" style="position:absolute;{st}">{inner}</div>')
    off = e["x"] < -0.5 or e["y"] < -0.5 or e["x"] + e["w"] > W + 0.5 or e["y"] + e["h"] > H + 0.5
    if off and e["n"] not in ("Scrim",) and not e["n"].endswith("Dim") and e["w"] > 0:
        issues.append(f"off root: {e['n']} ({e['x']:.0f},{e['y']:.0f},{e['w']:.0f}x{e['h']:.0f})")
    # boxes are screen pt; on a phone a tap target should be >= 32 pt (44 design px x 0.77)
    if phone and e.get("btn") and e["w"] > 0 and min(e["w"], e["h"]) < 32:
        issues.append(f"small target {e['w']:.0f}x{e['h']:.0f} pt: {e['n']}")
page = f"""<!doctype html><html><head><meta charset="utf-8"><title>dump</title><link rel="stylesheet" href="{kit}/kit.css">
<style>html,body{{margin:0;background:#000}} #s{{position:relative;width:{W}px;height:{H}px;overflow:hidden;font-family:'Builder Sans';
background:url({kit}/art/lobby_clean.jpg) center/cover}} #s>div{{box-sizing:border-box}}</style></head><body><div id="s">{''.join(parts)}</div></body></html>"""
open(out, "w").write(page)
print(f"{os.path.basename(sys.argv[1])}: {len(d['nodes'])} nodes, mode {d.get('mode')}, {len(issues)} issues")
for x in issues[:30]: print("  -", x)
