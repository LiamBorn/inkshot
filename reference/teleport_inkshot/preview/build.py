# Builds the Teleporting (InkShot) preview pages.
#   index.local.html - for a local http.server (relative files, module scripts, three.js from INKWAVE's vendored copy)
#   index.html       - the page published as an Artifact: one file (art, stage and font as data: URIs, scripts inlined,
#                      three.js from jsDelivr through an import map); the videos are published next to it (videos/*)
#   check.html       - index.html wrapped in a skeleton, for one headless look before publishing
#   record.html      - the bare 1920x1080 stage for tools/record.mjs
# Run: python3 build.py
import base64, json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

TITLE = "Teleporting Plan"
THREE_CDN = "https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js"
THREE_LOCAL = "../../inkwave/vendor/three/build/three.module.js"
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600&family=Nunito+Sans:wght@400;600;700;800&family=Nunito:wght@700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
LOCAL_FONT = '<style>@font-face { font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }</style>'
imap = lambda url: '<script type="importmap">{ "imports": { "three": "%s" } }</script>' % url

page = rd("page.html").replace("<!--PLAN-->", rd("plan.html"))
page_css, stage_css = rd("page.css"), rd("stage.css")
kit, app, ctl = rd("src/kit.js"), rd("src/tp.js"), rd("src/page.js")

open(os.path.join(HERE, "index.local.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>{TITLE}</title>
{FONTS}
{LOCAL_FONT}
<link rel="stylesheet" href="page.css"><link rel="stylesheet" href="stage.css">
{imap(THREE_LOCAL)}
</head><body>
{page}
<script type="module" src="src/tp.js"></script>
<script src="src/page.js"></script>
</body></html>
""")

open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>Teleporting recording</title>
{LOCAL_FONT}
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Nunito:wght@700;800&display=swap">
<link rel="stylesheet" href="stage.css">
<style>html,body{{margin:0;background:#000;overflow:hidden}} .tp-wrap{{border-radius:0;width:1920px;height:1080px}}</style>
<script>window.__gpRecord = true;</script>
{imap(THREE_LOCAL)}
</head><body>
<div class="tp-wrap" id="stageWrap" tabindex="0"><div id="stage"></div></div>
<script type="module" src="src/tp.js"></script>
</body></html>
""")

def data_uri(rel):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "ttf": "font/ttf"}[ext]
    return f"data:{mime};base64," + base64.b64encode(open(os.path.join(HERE, rel), "rb").read()).decode("ascii")

# only the pictures tp.js asks for: the backdrop, the slime frame, every gun, the four teammates' headshots
used = ["bg_arena1.jpg", "slime_us.png"] + [f"guns/{f}" for f in sorted(os.listdir(os.path.join(HERE, "art/guns"))) if f.endswith(".png")]
used += sorted(set(re.findall(r'av: "(av/[A-Za-z0-9_]+\.png)"', app)))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in used)
stage = json.dumps(json.load(open(os.path.join(HERE, "art/stage_tidewater.json"))), separators=(",", ":"))
font = data_uri("fonts/FredokaOne-Regular.ttf")

page_pub = page
for f in sorted(set(re.findall(r'src="(art/[A-Za-z0-9_./-]+\.(?:png|jpg|webp))"', page))):
    page_pub = page_pub.replace(f'src="{f}"', f'src="{data_uri(f)}"')
page_pub = page_pub.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')

kit_inline = re.sub(r"^export\s+", "", kit, flags=re.M)
names = sorted(set(re.findall(r"^export\s+(?:const|function|class)\s+([A-Za-z_][A-Za-z0-9_]*)", kit, flags=re.M)))
app_inline = re.sub(r'^import \* as K from "\./kit\.js";\s*$', "", app, flags=re.M)
app_inline = re.sub(r'^import \* as THREE from "three";\s*$', "", app_inline, flags=re.M)
module = 'import * as THREE from "three";\n' + kit_inline + "\nconst K = { " + ", ".join(names) + " };\n" + app_inline

pub = f"""<title>{TITLE}</title>
<meta name="claude:viewport-fit-sides" content="cover">
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{imap(THREE_CDN)}
{page_pub}
<script>window.GP_ASSETS = {{
{assets}
}};
window.GP_STAGE = {stage};</script>
<script type="module">
{module}
</script>
<script>
{ctl}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n{pub}\n</body></html>\n')
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures; kit names", len(names))
