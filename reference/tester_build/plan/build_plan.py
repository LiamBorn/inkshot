# Builds reference/tester_build/PLAN.md from plan/PLAN.src.md + plan/items.py (+ plan/videos.json once the videos exist).
#   python3 plan/build_plan.py
import json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
subprocess.run([sys.executable, os.path.join(HERE, "items.py")], check=True, capture_output=True)
data = json.load(open(os.path.join(HERE, "items.json")))
items, sections = data["items"], dict(data["sections"])
src = open(os.path.join(HERE, "PLAN.src.md")).read()

VIDEO_TITLES = {
    "flow": "First match", "teach": "Teaching", "tools": "Tester tools", "ctf": "CTF", "combat": "Combat feel",
    "abilities": "Abilities", "world": "Ink & world", "sfx_guns": "Weapon sounds", "sfx_match": "Match sounds",
    "models": "Models", "anim": "Animation", "fixes": "Fixes",
}

def table(rows):
    out = ["| ID | Item | Kind | Pri | Eff | Video |", "|---|---|---|---|---|---|"]
    for x in rows:
        v = ", ".join(VIDEO_TITLES.get(k, k) for k in x["vid"]) or "–"
        dec = f" ({', '.join(x['dec'])})" if x["dec"] else ""
        out.append(f"| **{x['id']}** | **{x['title']}.** {x['what']}{dec} | {x['kind']} | {x['pri']} | {x['eff']} | {v} |")
    return "\n".join(out)

def tables(keys):
    parts = []
    for k in keys:
        rows = [x for x in items if x["sec"] == k]
        if k == "gate":
            rows = rows + [x for x in items if x["sec"] == "teach" and x["pri"] == "Gate"]
            parts.append(table(rows))
            continue
        if not rows: continue
        parts.append(f"### {sections[k]}\n\n" + table(rows))
    return "\n\n".join(parts)

src = re.sub(r"<!--TABLES:([a-z,]+)-->", lambda m: tables(m.group(1).split(",")), src)

vpath = os.path.join(HERE, "videos.json")
if os.path.exists(vpath):
    vids = json.load(open(vpath))
    rows = ["| # | Video | Length | Sound | Items shown | File |", "|---|---|---|---|---|---|"]
    for i, v in enumerate(vids, 1):
        ids = ", ".join(dict.fromkeys(c["id"] for c in v.get("chapters", [])))
        rows.append(f"| {i} | **{v['title']}**: {v['sub']} | {v['duration_s']:.0f} s | {'yes' if v['has_audio'] else 'no'} | {ids} | `videos/{v['key']}.mp4` |")
    src = src.replace("<!--VIDEOS-->", "\n".join(rows))
else:
    src = src.replace("<!--VIDEOS-->", "_(videos are still rendering)_")

n_gate = sum(1 for x in items if x["pri"] == "Gate")
n_dec = len(set(re.findall(r"\*\*D(\d+) ", src)))
src = src.replace("{N_ITEMS}", str(len(items))).replace("{N_GATE}", str(n_gate)).replace("{N_DEC}", str(n_dec))
open(os.path.join(ROOT, "PLAN.md"), "w").write(src)
print("PLAN.md", len(src), "chars;", len(items), "items;", n_gate, "gate;", n_dec, "decisions")
