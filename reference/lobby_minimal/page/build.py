"""Builds page/index.html (the plan page) from PLAN.md facts, each screen's NOTES.md and the rendered media.
Media are copied into page/media/ and published with the page as artifact files.   python3 page/build.py"""
import json, os, re, shutil, html
from md import convert, inline

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CFG = json.load(open(os.path.join(HERE, "content.json")))
MEDIA = os.path.join(HERE, "media"); os.makedirs(MEDIA, exist_ok=True)

def media(src):
    """copy a media file (path relative to ROOT) into page/media, return its published path"""
    p = os.path.join(ROOT, src)
    if not os.path.exists(p): return None
    import time
    if p.endswith(".mp4") and time.time() - os.path.getmtime(p) < 30: return None  # still being written
    name = src.replace("/", "__")
    dst = os.path.join(MEDIA, name)
    if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(p): shutil.copy2(p, dst)
    return "media/" + name

def video(v):
    src = media(v["file"]); poster = media(v["file"][:-4] + ".jpg")
    if not src: return f'<div class="missing">Video still rendering: {html.escape(v["file"])}</div>'
    return (f'<figure class="vid"><video controls preload="none" playsinline {"poster=" + chr(34) + poster + chr(34) if poster else ""}>'
            f'<source src="{src}" type="video/mp4"></video><figcaption><strong>{inline(v["title"])}</strong> · {inline(v["caption"])}</figcaption></figure>')

def still(s):
    src = media(s["file"])
    if not src: return ""
    return f'<figure class="still"><img loading="lazy" src="{src}" alt="{html.escape(s["caption"])}"><figcaption>{inline(s["caption"])}</figcaption></figure>'

def notes_html(path):
    p = os.path.join(ROOT, path)
    if not os.path.exists(p): return "<p class='missing'>Notes still being written.</p>"
    txt = open(p).read()
    txt = re.sub(r"^# .*\n", "", txt, count=1)  # drop the file title
    return convert(txt, shift=1)

def decisions(rows):
    out = ['<div class="tw"><table class="dec"><thead><tr><th>Id</th><th>Decision</th><th>★ Recommended</th><th>Other choice</th></tr></thead><tbody>']
    for r in rows:
        out.append(f'<tr id="dec-{r["id"]}"><td class="id">{r["id"]}</td><td>{inline(r["q"])}</td><td>{inline(r["rec"])}</td><td>{inline(r["alt"])}</td></tr>')
    return "".join(out) + "</tbody></table></div>"

sections, nav, pick_rows = [], [], []
for s in CFG["sections"]:
    nav.append(f'<a href="#{s["id"]}">{html.escape(s["nav"])}</a>')
    body = [f'<section id="{s["id"]}"><div class="eyebrow">{html.escape(s["eyebrow"])}</div><h2>{inline(s["title"])}</h2>']
    if s.get("lead"): body.append(f'<p class="lead">{inline(s["lead"])}</p>')
    if s.get("points"): body.append('<ul class="points">' + "".join(f"<li>{inline(p)}</li>" for p in s["points"]) + "</ul>")
    if s.get("videos"): body.append('<div class="vids">' + "".join(video(v) for v in s["videos"]) + "</div>")
    if s.get("stills"): body.append('<div class="stills">' + "".join(still(x) for x in s["stills"]) + "</div>")
    if s.get("html"): body.append(s["html"])
    if s.get("decisions"):
        body.append(f'<h3>Decisions</h3>' + decisions(s["decisions"]))
        pick_rows += s["decisions"]
    if s.get("notes"):
        body.append(f'<details class="full"><summary>Full plan section ({html.escape(s["notes"])})</summary><div class="md">{notes_html(s["notes"])}</div></details>')
    body.append("</section>")
    sections.append("".join(body))

picker = ['<section id="picks"><div class="eyebrow">Your answer</div><h2>Pick and copy</h2><p class="lead">Every decision starts on ★. Change the ones you want, then copy the text and paste it to me.</p><div class="picker">']
for r in pick_rows:
    rid = r["id"]
    picker.append(f'<div class="pk"><span class="id">{rid}</span><span class="q">{inline(r["short"] if r.get("short") else r["q"])}</span>'
                  f'<label><input type="radio" name="p-{rid}" id="p-{rid}-a" value="★" checked> ★</label>'
                  f'<label><input type="radio" name="p-{rid}" id="p-{rid}-b" value="alt"> Other</label></div>')
picker.append('</div><div class="copyrow"><button id="copy" type="button">Copy my picks</button><textarea id="picktext" rows="3" readonly></textarea></div></section>')

tpl = open(os.path.join(HERE, "template.html")).read()
out = (tpl.replace("{{NAV}}", "".join(nav)).replace("{{SECTIONS}}", "\n".join(sections)).replace("{{PICKER}}", "".join(picker))
          .replace("{{STATUS}}", inline(CFG["status"])))
open(os.path.join(HERE, "index.html"), "w").write(out)
size = sum(os.path.getsize(os.path.join(MEDIA, f)) for f in os.listdir(MEDIA))
print("index.html", len(out) // 1024, "KB; media", len(os.listdir(MEDIA)), "files", size // 1024 // 1024, "MB")
