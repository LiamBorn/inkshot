"""Turns a dump_layout.lua JSON (captures/layout_<tag>_<w>x<h>.json) into an HTML page drawn with the kit's fonts and
icons (the game's real boxes, colours and texts; 3D pictures = the game renders from screens/weapons/art), then into a
still with kit/record.mjs (headless Chrome, port 9304).
  python3 render_layout.py captures/layout_open_1920x1080.json captures/open_desktop.jpg"""
import json, os, subprocess, sys

src, out = sys.argv[1], sys.argv[2]
doc = json.load(open(src))
here = os.path.dirname(os.path.abspath(__file__))
art = os.path.relpath(os.path.join(here, "../../screens/weapons/art"), os.path.join(here, "captures"))
kit = os.path.relpath(os.path.join(here, "../../kit"), os.path.join(here, "captures"))
page = os.path.join(here, "captures", "render_" + os.path.splitext(os.path.basename(src))[0] + ".html")
html = f"""<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="{kit}/kit.css">
<style>.b{{position:absolute;box-sizing:border-box;overflow:hidden;white-space:nowrap}} .tx{{position:absolute;inset:0;display:flex;padding:0 1px}}</style>
</head><body><div id="stage"></div>
<script src="{kit}/kit.js"></script><script src="{kit}/ui.js"></script>
<script>
const DOC = {json.dumps(doc)};
const ART = "{art}/";
const GUN = {{InkAK:1,InkBurstRifle:1,InkShotgun:1,InkSniper:1,InkPistol:1,InkGrenade:1,InkRPG:1}};
const ABIL = {{TidalSlam:"ability_tidalslam.png",InkTempest:"ability_inktempest.png",Soon1:"rain_cloud.png",Soon2:"splash.png"}};
function picFor(path) {{
  let m = path.match(/Grid_(\\w+)\\.Skin_(\\w+)/);
  if (m) return m[2] === "Default" ? "guns/" + m[1] + ".png" : "skins/" + m[2] + ".webp";
  m = path.match(/Row_(\\w+)\\.Pic/);
  if (m) return ABIL[m[1]] || ("guns/" + m[1] + ".png");
  if (/Stage/.test(path)) {{
    const it = DOC.Item, sk = DOC.ShownSkin || DOC.Worn;
    if (ABIL[it]) return ABIL[it];
    return sk && sk !== "Default" ? "skins/" + sk + ".webp" : "guns/" + it + ".png";
  }}
  return null;
}}
K.demo("layout", 1, (S) => {{
  K.W = DOC.W; K.H = DOC.H;
  S.stage.style.width = DOC.W + "px"; S.stage.style.height = DOC.H + "px";
  const k = 1920 / DOC.W; S.stage.style.transform = "scale(" + k + ")"; S.stage.style.left = "0px"; S.stage.style.top = "0px";
  const bg = K.h("img", "lm-bg", S.stage); bg.src = "{kit}/art/lobby_clean.jpg"; bg.style.filter = "blur(" + 12 * DOC.Fit + "px)";
  const drawn = new Set();
  // scrolling frames clip what's under them (rows, the skin grid)
  const clips = DOC.Items.filter(x => x.c === "ScrollingFrame");
  for (const e of DOC.Items) {{
    const d = K.h("div", "b", S.stage);
    K.box(d, e.x, e.y, e.w, e.h);
    for (const c of clips) {{
      if (e.path.startsWith(c.path + ".")) {{
        const top = Math.max(0, c.y - e.y), left = Math.max(0, c.x - e.x);
        const bottom = Math.max(0, (e.y + e.h) - (c.y + c.h)), right = Math.max(0, (e.x + e.w) - (c.x + c.w));
        if (top >= e.h || bottom >= e.h || left >= e.w || right >= e.w) d.style.display = "none";
        else d.style.clipPath = "inset(" + top + "px " + right + "px " + bottom + "px " + left + "px)";
      }}
    }}
    if (e.r) d.style.transform = "rotate(" + e.r + "deg)";
    if (e.bt < 1) {{ d.style.background = "#" + e.bg; d.style.opacity = 1; d.style.backgroundColor = "rgba(" + [0,2,4].map(i => parseInt(e.bg.slice(i, i+2), 16)).join(",") + "," + (1 - e.bt) + ")"; }}
    if (e.cr) d.style.borderRadius = Math.min(e.cr, Math.min(e.w, e.h) / 2) + "px";
    if (e.sc && e.st < 1) {{ d.style.boxShadow = "inset 0 0 0 " + Math.max(1, e.sw) + "px rgba(" + [0,2,4].map(i => parseInt(e.sc.slice(i, i+2), 16)).join(",") + "," + (1 - e.st) + ")"; }}
    if (e.t !== undefined && e.t !== "" && e.tt < 0.95) {{
      const t = K.h("div", "tx", d);
      t.textContent = e.t;
      t.style.color = "#" + e.tc; t.style.opacity = 1 - e.tt; t.style.fontSize = (e.ts * 0.83) + "px";
      t.style.fontWeight = {{Regular:400, Medium:500, Bold:700, ExtraBold:800}}[e.fw] || 500;
      t.style.justifyContent = {{Left:"flex-start", Center:"center", Right:"flex-end"}}[e.ax] || "flex-start";
      t.style.alignItems = {{Top:"flex-start", Center:"center", Bottom:"flex-end"}}[e.ay] || "center";
    }}
    if (e.icon) {{
      const ic = K.h("div", "tx", d); ic.style.justifyContent = "center"; ic.style.alignItems = "center"; ic.style.opacity = 1 - (e.it || 0);
      ic.innerHTML = UI.icon(e.icon, Math.min(e.w, e.h), "#" + e.ic, 2);
    }} else if (e.im && e.c === "ImageLabel") {{
      const n = e.n;
      const img = K.h("img", "", d); img.style.cssText = "position:absolute;inset:0;width:100%;height:100%;object-fit:contain";
      img.style.opacity = 1 - (e.it || 0);
      if (/Coin/.test(n) || /71380295552106/.test(e.im)) img.src = "{kit}/art/coin.png"; else if (/Gem/.test(n) || /133025753349175/.test(e.im)) img.src = "{kit}/art/gem.png"; else img.remove();
    }}
    if (e.vp || (e.n === "Pic" || e.n === "Stage")) {{
      const key = e.path.replace(/\\.(LoadoutStage|LobbyIcon|Live|Viewport|Icon|StagePicture).*$/, "");
      const pic = picFor(e.path);
      if (pic && !drawn.has(key) && (e.n === "Pic" || e.n === "Stage")) {{
        drawn.add(key);
        const img = K.h("img", "", d); img.src = ART + pic;
        img.style.cssText = "position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);max-width:" + (e.n === "Stage" ? 62 : 100) + "%;max-height:" + (e.n === "Stage" ? 86 : 100) + "%;object-fit:contain";
        if (/Locked|Lock/.test(JSON.stringify(DOC.Items.filter(x => x.path === e.path + ".Lock")))) img.style.filter = "saturate(.3) brightness(.5)";
        const dim = DOC.Items.find(x => x.path && x.path.startsWith(e.path.replace(/\\.Pic$/, "") + ".Lock") );
        if (e.n === "Pic" && dim && /Skin_/.test(e.path)) img.style.opacity = .35;
      }}
    }}
  }}
}});
K.boot();
</script></body></html>"""
open(page, "w").write(html)
phone = doc["Mode"] == "Phone"
cmd = ["node", os.path.join(here, "../../kit/record.mjs"), page, "9304", "still", "layout", "0.1", os.path.abspath(out), "nocaptions"]
r = subprocess.run(cmd, capture_output=True, text=True)
print(r.stdout.strip()[-300:], r.stderr.strip()[-300:])
from PIL import Image
im = Image.open(out)
hh = round(1920 * doc["H"] / doc["W"])
if hh < im.size[1]:
    im.crop((0, 0, 1920, hh)).save(out, quality=92)
