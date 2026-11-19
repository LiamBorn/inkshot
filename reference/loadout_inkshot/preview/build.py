# Builds the InkShot Loadout preview page.
#   index.html   - the page published as an Artifact: one file (art + font as data: URIs, scripts inlined);
#                  the videos and their posters are published next to it as separate files (videos/*)
#   check.html   - index.html wrapped in a skeleton, for one local look before publishing
#   record.html  - the bare stage for tools/record.mjs (no page chrome; 1920x1080)
# Run: python3 preview/bake_art.py && python3 preview/build.py
import base64, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

page = rd("page.html").replace("<!--PLAN-->", rd("plan.html"))
page_css, stage_css = rd("page.css"), rd("stage.css")
data = re.sub(r"^export ", "", rd("src/data.js"), flags=re.M)
app = re.sub(r"^import .*?;\n", "", rd("src/loadout.js"), flags=re.M)
bundle = data + "\n" + app

FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
LOCAL_FONT = '<style>@font-face { font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }</style>'

open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>InkShot Loadout recording</title>
{LOCAL_FONT}
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Nunito:wght@600;700;800&display=swap">
<link rel="stylesheet" href="stage.css">
<style>html,body{{margin:0;background:#000;overflow:hidden}} .stagewrap{{border-radius:0;width:1920px}}</style>
</head><body>
<div class="stagewrap" id="stageWrap" tabindex="0"><div id="stage"></div></div>
<script type="module" src="src/loadout.js"></script>
</body></html>
""")

def data_uri(rel):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "ttf": "font/ttf", "webp": "image/webp"}[ext]
    return f"data:{mime};base64," + base64.b64encode(open(os.path.join(HERE, rel), "rb").read()).decode("ascii")

used = set(re.findall(r'"([A-Za-z0-9_]+\.(?:png|jpg))"', bundle))
used |= {f"c_tile_{r}.png" for r in ["common", "uncommon", "rare", "epic", "legendary"]} | {f"c_pic_{r}.png" for r in ["common", "uncommon", "rare", "epic", "legendary"]}
used = sorted(used)
missing = [u for u in used if not os.path.exists(os.path.join(HERE, "art", u))]
if missing:
    raise SystemExit("missing art: " + ", ".join(missing))
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in used)
figs = sorted(set(re.findall(r'src="(art/[A-Za-z0-9_./-]+\.(?:png|jpg))"', page)))
pub_page = page
for f in figs:
    pub_page = pub_page.replace(f'src="{f}"', f'src="{data_uri(f)}"')
pub_page = pub_page.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')
font = data_uri("fonts/FredokaOne-Regular.ttf")

pub = f"""<title>InkShot Loadout</title>
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
{stage_css}
</style>
{pub_page}
<script>window.LO_ASSETS = {{
{assets}
}};</script>
<script type="module">
{bundle}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n{pub}\n</body></html>\n')
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures +", len(figs), "figures inlined")
