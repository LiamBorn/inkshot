# Builds the GameplayHUDNew preview pages.
#   index.local.html - for a local http.server (relative files, module script)
#   index.html       - the page published as an Artifact: one file (art + font as data: URIs, scripts inlined);
#                      the videos are published next to it as separate files (videos/*.mp4)
#   check.html       - index.html wrapped in a skeleton, for one headless look before publishing
#   record.html      - the bare stage for tools/record.mjs (no page chrome; 1920x1080)
# Run: python3 build.py
import base64, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

page = rd("page.html")
plan = rd("plan.html") if os.path.exists(os.path.join(HERE, "plan.html")) else ""
page = page.replace("<!--PLAN-->", plan)
page_css, stage_css = rd("page.css"), rd("stage.css")
kit, app, xhair = rd("src/kit.js"), rd("src/hud.js"), rd("src/xhair.js")

FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600&family=Nunito+Sans:wght@400;600;700;800&family=Nunito:wght@700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
LOCAL_FONT = '<style>@font-face { font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }</style>'
TITLE = "GameplayHUDNew Plan"

open(os.path.join(HERE, "index.local.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>{TITLE}</title>
{FONTS}
{LOCAL_FONT}
<link rel="stylesheet" href="page.css"><link rel="stylesheet" href="stage.css">
</head><body>
{page}
<script src="src/xhair.js"></script>
<script type="module" src="src/hud.js"></script>
</body></html>
""")

open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>GameplayHUDNew recording</title>
{LOCAL_FONT}
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Nunito:wght@700;800&display=swap">
<link rel="stylesheet" href="stage.css">
<style>html,body{{margin:0;background:#000;overflow:hidden}} .hide{{display:none}} .stagewrap{{border-radius:0;width:1920px}}</style>
</head><body>
<div class="hide"><p id="clock"></p></div>
<div class="stagewrap" id="stageWrap" tabindex="0"><div id="stage"></div></div>
<script src="src/xhair.js"></script>
<script type="module" src="src/hud.js"></script>
</body></html>
""")

def data_uri(rel):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "ttf": "font/ttf"}[ext]
    b = open(os.path.join(HERE, rel), "rb").read()
    return f"data:{mime};base64," + base64.b64encode(b).decode("ascii")

SKIP = {"ability_tile.png", "leading.png", "well.png", "points_green.png", "points_pink.png", "crosshair.png", "border_body.png", "border_drips.png"}  # art/fig holds plan figures, inlined only where plan.html uses them
used = []
for root, _, files in os.walk(os.path.join(HERE, "art")):
    if os.path.basename(root) == "fig":
        continue
    for f in files:
        if f.rsplit(".", 1)[-1].lower() in ("png", "jpg", "webp") and f not in SKIP:
            used.append(os.path.relpath(os.path.join(root, f), os.path.join(HERE, "art")))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in sorted(used))
font = data_uri("fonts/FredokaOne-Regular.ttf")
figs = sorted(set(re.findall(r'src="(art/[A-Za-z0-9_./-]+\.(?:png|jpg|webp))"', plan)))
page_pub = page
for f in figs:
    page_pub = page_pub.replace(f'src="{f}"', f'src="{data_uri(f)}"')
page_pub = page_pub.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')

kit_inline = re.sub(r"^export\s+", "", kit, flags=re.M)
app_inline = re.sub(r'^import \* as K from "\./kit\.js";\s*$', "", app, flags=re.M)
names = sorted(set(re.findall(r"^(?:export\s+)?(?:const|function|class)\s+([A-Za-z_][A-Za-z0-9_]*)", kit, flags=re.M)))
script = kit_inline + "\nconst K = { " + ", ".join(names) + " };\n" + app_inline

pub = f"""<title>{TITLE}</title>
<meta name="claude:viewport-fit-sides" content="cover">
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{page_pub}
<script>window.GP_ASSETS = {{
{assets}
}};</script>
<script>
{xhair}
</script>
<script type="module">
{script}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
check = f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n' + pub + "\n</body></html>\n"
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(check)
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures +", len(figs), "figures inlined; plan", "yes" if plan else "no")
