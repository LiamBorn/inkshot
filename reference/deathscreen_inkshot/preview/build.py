# Builds the DeathScreen preview pages.
#   index.local.html - for a local look (relative files, module script)
#   index.html       - the page published as an Artifact: one file (art + font as data: URIs, scripts inlined);
#                      the videos and posters are published next to it as separate files (videos/*)
#   check.html       - index.html wrapped in a skeleton, for one headless look before publishing
#   record.html      - the bare 1920x1080 canvas for tools/record.mjs
# Run: python3 build.py
import base64, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
rd = lambda p: open(os.path.join(HERE, p), encoding="utf-8").read()

# plan.html is generated from PLAN.md (sections 1-12) so the page and the file never drift
plan = subprocess.run([sys.executable, os.path.join(HERE, "../tools/md2html.py"), os.path.join(HERE, "../PLAN.md"), "## 1. Summary", "## 13. Videos"],
                      capture_output=True, text=True, check=True).stdout
open(os.path.join(HERE, "plan.html"), "w", encoding="utf-8").write(plan)
page = rd("page.html").replace("<!--PLAN-->", plan)
# video lengths in the captions
durs = {}
dpath = os.path.join(HERE, "../videos/durations.json")
if os.path.exists(dpath):
    durs = json.load(open(dpath))
for k in ("death", "compare", "parts", "cases"):
    page = page.replace(f"VIDEO_DUR_{k}", f"{durs[k]:.1f} s" if k in durs else "video")
page_css = rd("page.css")
kit, app = rd("src/kit.js"), rd("src/ds.js")

FONTS = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Fredoka+One&family=Nunito:wght@400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap">'
HEAD = '<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
LOCAL_FONT = '<style>@font-face { font-family: "FredokaLocal"; src: url("fonts/FredokaOne-Regular.ttf") format("truetype"); font-display: block; }</style>'
TITLE = "InkShot DeathScreen"

open(os.path.join(HERE, "index.local.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>{TITLE}</title>
{FONTS}
{LOCAL_FONT}
<link rel="stylesheet" href="page.css">
</head><body>
{page}
<script type="module" src="src/ds.js"></script>
</body></html>
""")

open(os.path.join(HERE, "record.html"), "w", encoding="utf-8").write(f"""<!doctype html>
<html lang="en"><head>{HEAD}
<title>DeathScreen recording</title>
{LOCAL_FONT}
<style>html,body{{margin:0;background:#000;overflow:hidden}} canvas{{display:block;width:1920px;height:1080px}}</style>
<script>window.__RECORDING = true;</script>
</head><body>
<canvas id="stage" width="1920" height="1080"></canvas>
<script type="module" src="src/ds.js"></script>
</body></html>
""")

def data_uri(rel):
    ext = rel.rsplit(".", 1)[1].lower()
    mime = {"png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "ttf": "font/ttf"}[ext]
    b = open(os.path.join(HERE, rel), "rb").read()
    return f"data:{mime};base64," + base64.b64encode(b).decode("ascii")

# only the art the engine asks for (its ART list), plus the page's figures
art_list = re.search(r"const ART = \[(.*?)\];", app, flags=re.S).group(1)
used = set()
for root, _, files in os.walk(os.path.join(HERE, "art")):
    if os.path.basename(root) == "fig":
        continue
    for f in files:
        rel = os.path.relpath(os.path.join(root, f), os.path.join(HERE, "art"))
        if f.rsplit(".", 1)[-1].lower() in ("png", "jpg", "webp"):
            base = rel.split("/")[0]
            if rel in art_list or base in ("border", "drips") or rel.startswith("wipe/") or rel.startswith("guns/") or rel.startswith("card/"):
                used.add(rel)
assets = ",\n".join(f'  "{u}": "{data_uri("art/" + u)}"' for u in sorted(used))
font = data_uri("fonts/FredokaOne-Regular.ttf")
figs = sorted(set(re.findall(r'src="(art/[A-Za-z0-9_./-]+\.(?:png|jpg|webp))"', page)))
page_pub = page
for f in figs:
    page_pub = page_pub.replace(f'src="{f}"', f'src="{data_uri(f)}"')
page_pub = page_pub.replace('src="../videos/', 'src="videos/').replace('poster="../videos/', 'poster="videos/')

kit_inline = re.sub(r"^export\s+", "", kit, flags=re.M)
app_inline = re.sub(r'^import \* as K from "\./kit\.js";\s*$', "", app, flags=re.M)
names = sorted(set(re.findall(r"^(?:export\s+)?(?:const|function|class)\s+([A-Za-z_][A-Za-z0-9_]*)", kit, flags=re.M)))
script = kit_inline + "\nconst K = { " + ", ".join(names) + " };\n{\n" + app_inline + "\n}\n"  # a block: the app may reuse the kit's names

pub = f"""<title>{TITLE}</title>
<meta name="claude:viewport-fit-sides" content="cover">
{FONTS}
<style>
@font-face {{ font-family: "FredokaLocal"; src: url("{font}") format("truetype"); font-display: block; }}
{page_css}
</style>
{page_pub}
<script>window.DS_ASSETS = {{
{assets}
}};</script>
<script type="module">
{script}
</script>
"""
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(pub)
check = f'<!doctype html>\n<html lang="en"><head>{HEAD}</head><body>\n' + pub + "\n</body></html>\n"
open(os.path.join(HERE, "check.html"), "w", encoding="utf-8").write(check)
print("index.html", round(len(pub) / 1e6, 2), "MB;", len(used), "pictures +", len(figs), "figures inlined; plan", "yes" if plan.strip() else "no")
