# Collects the 12 videos' metadata for the plan page: titles from the briefs, chapters from the latest agent result
# (build → revisions → polish; later wins), length and sound read from the MP4 itself (afinfo).
#   python3 plan/make_videos_json.py
import json, os, re, subprocess

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
VIDEOS = [  # page order: the story first, then by asset type
    ("flow", "FLOW", "A tester's first match", "Join → teach → play → splat → results → feedback"),
    ("teach", "UI", "Teaching the game", "Every new tester learns the basics in their first match"),
    ("tools", "UI", "Tester tools", "Report bugs, rate matches, read the build, know who is a bot"),
    ("ctf", "UI", "Capture the Flag, made clear", "Where the flags are, who has them, what you must do"),
    ("combat", "VFX", "Combat feel", "Hits, headshots, multi-splats and danger you can read"),
    ("abilities", "VFX", "Abilities you can read and counter", "Telegraphs, ready cues and finished moves"),
    ("world", "VFX", "Ink and the world", "Feet in enemy ink, jump pads, water, bases"),
    ("sfx_guns", "SFX", "Weapon sounds", "Every gun sounds like itself"),
    ("sfx_match", "SFX", "Match, movement and UI sounds", "What is silent today, and what it should sound like"),
    ("models", "MODEL", "Models for the test", "Placeholder props to replace grey boxes (Blender, FBX exported)"),
    ("anim", "ANIM", "Animations testers will notice", "Blocky mock-ups of the missing moves"),
    ("fixes", "FIX", "Fixes testers would hit", "Today → after the fix"),
]
ITEM = re.compile(r"^(G|F|U|K|Q|V|S|C|MD|AN|M|MP|B|N|I|L)\d{1,2}([ /·+&,]+(G|F|U|K|Q|V|S|C|MD|AN|M|MP|B|N|I|L)\d{1,2})*$")
SKIP = {"title", "intro", "recap", "end", "outro", "close", "closing"}

latest = {}
for f in ["audit/video_build.json", "audit/video_revisions.json", "audit/video_polish.json"]:
    p = os.path.join(ROOT, f)
    if os.path.exists(p):
        for r in json.load(open(p)): latest[r["key"]] = r

out = []
for key, cat, title, sub in VIDEOS:
    mp4 = os.path.join(ROOT, "videos", key + ".mp4")
    if not os.path.exists(mp4): print("missing", mp4); continue
    info = subprocess.run(["afinfo", mp4], capture_output=True, text=True).stdout
    m = re.search(r"estimated duration: ([\d.]+)", info)
    dur = float(m.group(1)) if m else latest.get(key, {}).get("duration_s", 0)
    chs = []
    for c in latest.get(key, {}).get("chapters", []):
        cid, ct = str(c["id"]).strip(), re.sub(r"&amp;", "&", str(c["title"]).strip())
        if cid.lower() in SKIP: continue
        m2 = re.match(r"^((?:G|F|U|K|Q|V|S|C|MD|AN|M|MP|B|N|I|L)\d{1,2})-", cid)
        if m2: cid = m2.group(1)            # e.g. "S6-lobby" -> "S6"
        if not ITEM.match(cid): cid = ""
        if cid and ct.startswith(cid + " "): ct = ct[len(cid) + 1:]
        chs.append({"t": round(float(c["t"]), 1), "id": cid, "title": ct})
    out.append({"key": key, "cat": cat, "title": title, "sub": sub, "duration_s": dur, "has_audio": "aac" in info,
                "size_mb": round(os.path.getsize(mp4) / 1e6, 2), "chapters": chs})
json.dump(out, open(os.path.join(HERE, "videos.json"), "w"), indent=1)
for v in out: print(f"{v['key']:10s} {v['duration_s']:5.1f}s {'audio' if v['has_audio'] else 'silent':6s} {v['size_mb']:5.2f}MB {len(v['chapters'])} chapters")
