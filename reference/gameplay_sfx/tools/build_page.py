"""
Builds the review page (page/index.html + page/a/*.mp4 (AAC audio) + page/v/*) from catalog.json, picks.json, analysis.json,
videos.json and the rendered videos.

  python3 tools/build_page.py          (plain python3: numpy)

The page lists every cue with its takes (play, tick which to use, redo, note) and saves the owner's choices in the
artifact's db: review/<Cue> = {use: [takes], redo, note, at}, decisions/<Dn> = {choice, note, at}.
"""

import html
import json
import os
import shutil
import subprocess
import wave

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAGE = os.path.join(HERE, "page")

DECISIONS = [
    {"id": "D1", "title": "Coin pickup sound",
     "why": "On 10-08 you picked the Daily Sounds coin. A new ElevenLabs coin was made too (CoinPickup takes).",
     "options": [["keep", "Keep your Daily Sounds coin", True], ["new", "Use the new coin take", False]]},
    {"id": "D2", "title": "Low-health heartbeat",
     "why": "A soft heartbeat under 20 % HP tells you by ear that you're nearly splatted. It can get tiring.",
     "options": [["off", "Off", True], ["on", "On, quiet", False]]},
    {"id": "D3", "title": "Map ambience",
     "why": "Between fights a match is silent apart from music. A quiet breeze-and-water bed fills it.",
     "options": [["on", "On, quiet", True], ["off", "Off", False]]},
    {"id": "D4", "title": "While spectating",
     "why": "During the death cam the effects can be muffled under the spectate bed, so it feels like you're out.",
     "options": [["muffle", "Muffle effects + spectate bed", True], ["bed", "Spectate bed only", False],
                 ["none", "No change", False]]},
    {"id": "D5", "title": "Other players' reloads",
     "why": "Today only your own reload makes a sound. Hearing an enemy reload nearby is useful.",
     "options": [["3d", "Audible nearby (3D, quiet)", True], ["own", "Only your own", False]]},
    {"id": "D6", "title": "Hit tick climb",
     "why": "Quick hits in a row rise in pitch (+1.5 semitones each, reset after 0.6 s), so a fast splat feels fast.",
     "options": [["climb", "Climb", True], ["flat", "Same pitch every hit", False]]},
    {"id": "D7", "title": "Random variations",
     "why": "Shots, footsteps, splats and clicks have 2-3 takes. Rotating them stops the machine-gun repeat sound. "
            "Needs a small AudioController change (a cue lists several regions).",
     "options": [["vary", "Rotate the takes", True], ["one", "One take each", False]]},
    {"id": "D8", "title": "How the sounds get uploaded",
     "why": "Roblox caps audio uploads per month. Ten category sheets need ten uploads; one file per sound needs 205.",
     "options": [["sheets", "10 sound sheets (regions)", True], ["single", "One upload per sound", False]]},
    {"id": "D9", "title": "Music (not in this plan)",
     "why": "Lobby, battle, final-minute and results music still use the old APM tracks. ElevenLabs can make "
            "music too, as a separate plan.",
     "options": [["later", "Not now: finish the sound effects first", True], ["next", "Plan new music next", False]]},
    {"id": "D10", "title": "Announcer voice",
     "why": "Call-outs are stingers today. An ElevenLabs voice could say Ready? / GO! / One minute! (your old "
            "tester-plan option D25).",
     "options": [["none", "No voice, stingers only", True], ["voice", "Add voice lines", False]]},
]

KEPT = [
    ["Coin pickup", "Your 10-08 Daily Sounds coin stays the default (D1)."],
    ["Grenade fuse", "A soft wet tick, not a beep: you rejected a harsh beep before."],
    ["Ability slots", "No new effects on the HUD ability slots (your 10-16 call). Ready sounds are sound only."],
    ["LOW INK", "The LOW INK text stays removed (10-12). Only the low-ink sound plays."],
    ["Gun sound direction", "A punchy body with a wet ink tail, the tester plan's recommended D23 look."],
    ["Your HUD and screens", "Nothing on screen changes. Every sound hooks into what is live today."],
]

CHECKED = [
    ["All 93 cues the game plays today get a new sound",
     "Every cue in AudioConfig that a script plays now points at a new ElevenLabs take. Not changed: ShootDualies "
     "and DodgeRoll (no gun uses them), and the three music tracks (D9)."],
    ["One cue existed but never played", "BombBeep. It becomes the grenade's soft fuse tick."],
    ["Moments that were silent", "Slide, zoom, inspect, melee hits, jump pads, emote wheel and emotes, grenade "
     "bounce (borrowed a splat), rocket flight, near-miss whizz, sniper bolt, per-gun reloads, all 8 kill banners, "
     "XP feed lines, +5p points, assists, score pop, Leading!, 30 seconds, Quest Completed, vote result, match found, "
     "crates, purchases, equip, unlock, boosts, pass tier, rank up/down, Gun Game upgrade, falling into the sea, the TELEPORTING screen, "
     "Super Jump charge / flight / landing marker, map open and close, spectating, RESPAWN NOW ready, admin "
     "spectate, base force field, CTF ours-vs-theirs, grenade ready, ability not ready."],
    ["Spectating", "The death cam (following your killer) and the admin spectate command are the two spectate "
     "views in the code; both are covered."],
    ["Teleporting to a player", "That is the Super Jump to a teammate (M map). The server trip's TELEPORTING "
     "screen is covered too."],
    ["Every sound was checked", "413 takes were measured for silence, clipping, late starts, gaps and loop seams. "
     "Near-silent and clipped takes were remade or kept out of the plan."],
    ["Not in this plan", "Music (D9), an announcer voice (D10) and the lobby walker's default Roblox footsteps, "
     "which skip the volume sliders; the build routes them to StepDry."],
]

BUILD = [
    ["Apply your picks", "Your ticks and redo marks on this page are read back; redo takes are made again."],
    ["Pack and upload", "The chosen takes go into 10 sound sheets. You upload them to the group (Studio Asset "
     "Manager → Bulk Import, or Creator Hub → the group → Audio) and send me the 10 asset ids. Roblox moderates "
     "new audio, so allow some minutes."],
    ["Wire AudioConfig", "A new sample set reads each sound as a region of a sheet. The old set stays behind a "
     "SoundSet switch, so one attribute rolls everything back."],
    ["Add the hooks", "One small call per new cue, in the scripts named on each sound below."],
    ["Test", "The AudioFX specs, the full suite and the catalogue check (every region loads), then a playtest "
     "you listen to."],
]


def peaks(path, n=36):
    with wave.open(path) as w:
        x = np.abs(np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(float) / 32768)
    if len(x) < n:
        return "0" * n
    bins = np.array_split(x, n)
    v = np.array([b.max() for b in bins])
    v = v / (v.max() or 1)
    return "".join(str(min(9, int(round(a * 9)))) for a in v)


def main():
    catalog = json.load(open(os.path.join(HERE, "catalog.json")))
    picks = json.load(open(os.path.join(HERE, "picks.json")))
    analysis = json.load(open(os.path.join(HERE, "sounds", "analysis.json")))
    videos = json.load(open(os.path.join(HERE, "videos.json")))
    shutil.rmtree(PAGE, ignore_errors=True)
    os.makedirs(os.path.join(PAGE, "a"))
    os.makedirs(os.path.join(PAGE, "v"))
    cues = []
    for e in catalog["entries"]:
        p = picks[e["id"]]
        takes = []
        for key, a in sorted(analysis.items(), key=lambda kv: kv[1]["take"]):
            if a["cue"] != e["id"]:
                continue
            k = a["take"]
            if a["problems"] and k not in p["use"]:
                continue
            src = os.path.join(HERE, "sounds", "final", f"{key}.m4a")
            shutil.copy(src, os.path.join(PAGE, "a", f"{key}.mp4"))
            takes.append({"k": k, "len": a["final"]["length"],
                          "w": peaks(os.path.join(HERE, "sounds", "final", f"{key}.wav"))})
        prompt = e["prompt"].split(", stylized cartoon")[0].split(", short video game")[0]
        prompt = prompt.split(", clean modern mobile")[0].split(", cartoon game character")[0]
        cues.append({"id": e["id"], "cat": e["cat"], "status": e["status"], "moment": e["moment"],
                     "hook": e["hook"], "prompt": prompt, "note": e.get("note", ""), "loop": e["loop"],
                     "variants": e["variants"], "use": p["use"], "takes": takes,
                     "video": next((n for n, v in videos.items() if e["id"] in v["cues"]), "")})
    vids = []
    for name, v in videos.items():
        src = os.path.join(HERE, "videos", name + ".mp4")
        if not os.path.exists(src):
            continue
        out = os.path.join(PAGE, "v", name + ".mp4")
        subprocess.run([os.path.join(HERE, "tools", "enc720"), src, out, "1400000"], check=True, capture_output=True)
        shutil.copy(os.path.join(HERE, "videos", name + ".jpg"), os.path.join(PAGE, "v", name + ".jpg"))
        dur = json.load(open(os.path.join(HERE, "videos", name + ".cues.json")))["duration"]
        vids.append({"name": name, "title": v["title"], "count": len(v["cues"]), "dur": dur})
    data = {"cats": catalog["categories"], "cues": cues, "videos": vids, "decisions": DECISIONS,
            "kept": KEPT, "checked": CHECKED, "build": BUILD}
    counts = {}
    for e in catalog["entries"]:
        counts[e["status"]] = counts.get(e["status"], 0) + 1
    stats = {"cues": len(cues), "sounds": sum(len(c["use"]) for c in cues),
             "takes": sum(len(c["takes"]) for c in cues), "new": counts.get("New", 0) + counts.get("Wire", 0),
             "replace": counts.get("Replace", 0), "videos": len(vids)}
    tpl = open(os.path.join(HERE, "tools", "page_template.html")).read()
    page = (tpl.replace("/*DATA*/null", json.dumps(data, separators=(",", ":")))
               .replace("{{CUES}}", str(stats["cues"])).replace("{{SOUNDS}}", str(stats["sounds"]))
               .replace("{{TAKES}}", str(stats["takes"])).replace("{{NEW}}", str(stats["new"]))
               .replace("{{REPLACE}}", str(stats["replace"])).replace("{{VIDEOS}}", str(stats["videos"])))
    with open(os.path.join(PAGE, "index.html"), "w") as f:
        f.write(page)
    files = sorted(os.listdir(os.path.join(PAGE, "a"))) + sorted(os.listdir(os.path.join(PAGE, "v")))
    size = sum(os.path.getsize(os.path.join(PAGE, d, f)) for d in ("a", "v") for f in os.listdir(os.path.join(PAGE, d)))
    print(f"page: {stats}, {len(files)} files, {size / 1e6:.1f} MB, index {os.path.getsize(os.path.join(PAGE, 'index.html')) / 1e3:.0f} KB")


if __name__ == "__main__":
    main()
