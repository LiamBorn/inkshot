"""Generates page/index.html (the shareable plan page) from tags.json + the build numbers below.

  python3 page/gen_page.py
Published with the videos in ../media and the posters in page/posters as supporting files.
"""
import html, json, os

HERE = os.path.dirname(os.path.abspath(__file__))
TAGS = json.load(open(os.path.join(HERE, "tags.json")))

RARITY = {"Common": "#b8c0d0", "Rare": "#3fa9ff", "Epic": "#b45cff", "Legendary": "#ffb21a", "Mythic": "#ff4f8b", "Developer": "#2fe0a0"}

LOOK = {
    "FreshInk": "White name, outline in the wearer's team ink (changes with the palette).",
    "BubblegumPop": "Pink to lilac gradient, white outline, soft pink glow.",
    "FrostGlint": "Cyan top to white bottom, thin navy edge, cyan bloom.",
    "TidalWave": "Water gradient that scrolls sideways, navy outline.",
    "ToxicOoze": "Acid lime to green, dark green outline, pulsing toxic glow. Caps-only font.",
    "Inferno": "Fire gradient that flickers upward, dark red outline. Caps-only font.",
    "GoldVolt": "Bright gold to cream, no outline, dark under-shadow.",
    "Glitch": "White core with cyan and magenta split copies, scanlines.",
    "HoloFoil": "Pastel iridescent foil whose colours slide as the camera moves around the player.",
    "CosmicOrbit": "White to violet, outline gradient that spins (pink / cyan).",
    "Developer": "A </> DEV badge and a white name whose outline cycles through every team ink.",
    "NebulaDrift": "Icy blue name inside a glowing blue nebula cloud.",
    "HighRoller": "Orange-to-red casino name with a yellow outline in red smoke.",
    "RoyalFireworks": "Serif fire-gradient name wrapped in gold calligraphy ribbons.",
    "GoldRush": "Gold bevelled name on a streaking molten-gold band.",
    "FangCrest": "Pink name held in the jaws of a one-eyed purple crest with flaming bat wings.",
    "BloodMoon": "Gothic blood-red name in front of a cratered red moon and dark haze.",
    "Eclipse": "Fire-gradient name with a black outline over a black sun and its corona, cut by a lens flare.",
    "Hexfire": "Hand-drawn lime name in green witch-fire.",
    "VoidShards": "Glowing violet name in a black void with crystal shards circling.",
    "AcidSplat": "Lime name on a splatter of acid goo with holes and drips.",
    "SwampGas": "Lime name in a rolling green mist with bubbles.",
    "StormVortex": "Ice-cyan name inside a spinning cyan energy vortex.",
    "ShadowAura": "Lilac name over a purple-black flame band, ringed by orbs, with aura beams down the body.",
}

BUILD = {
    "FreshInk": [
        "Fill white · UIStroke 3.2 px = team ink (record PaintOwnerId → InkColors) · shadow copy +2.6 px, 0.45",
        "Drip every 2.6 s ±25 % on a letter without a descender: form 0.35 s (bulb 0→2.7 px, back-out), stretch 0.5 s (stem → 13 px), release 0.45 s (drop falls 35 px, quad-in, fades)",
        "Equip: scale 1.45→1, back-out 2.4, 0.45 s · 6-drop radial splash 0.5 s",
        "Idle: bob ±1.1 px, 3 s sine",
        "Instances: label + stroke + shadow copy, 2 ImageLabels",
    ],
    "BubblegumPop": [
        "Fill #FFA6EA → #FF5FC8 (0.5) → #B07BFF, rotation 90 · white stroke 2.7 px · 2 pink glow copies",
        "Bubbles: one per 0.42 s, life 2 s, rise 48 px (ease-out), wobble ±2.6 px, r 1.9–4.2 px, 35 % in front · pop ring ×2.1 in 0.16 s · pool 6",
        "Equip: elastic inflate 0.7 s + 8-bubble burst",
        "Idle: every 3 s letters hop 5.8 px + scale 1.1 (0.32 s, stagger 0.06 s), per-letter labels",
    ],
    "FrostGlint": [
        "Fill #00B8FF → #1FCBFF (0.4) → #A8EEFF (0.66) → #FFFFFF · stroke 1 px #0A4A78 · 2 cyan glow copies",
        "Twinkles (star4): one per 0.42 s ±80 %, life 0.75 s, scale 0→1 (first third, back-out) → 0 (quad-in), spin 1.2 rad/s, r 5–10.5 px, pool 4 (1–3 alive, like the reference)",
        "Frost dust: soft dots fall 45 px over 2.6 s",
        "Equip: 0.86→1 out-cubic 0.45 s, fade 0.3 s, white sweep 0.7 s, 5 twinkles",
        "Idle: shine copy, 20° band (0.16 wide) every 4.5 s, 0.7 s in-out sine",
    ],
    "TidalWave": [
        "Fill horizontal, periodic #0A3FD6 · #1AA6F0 · #9AF7FF · #1AA6F0 · #0A3FD6, UIGradient.Offset scrolls one period / 2.4 s and wraps",
        "Per-letter wave: dy = −4.5 px · sin(2πt/1.5 − 0.6·i), tilt ±0.09 rad; each letter's gradient Offset set from its x",
        "Spray: 2 drops / 0.12 s from the crest letter, vx ±35, vy −70…−115 px/s, gravity 224 px/s², life 0.65 s",
        "Foam line: scrolling foam-strip ImageLabel 20 px under the name",
        "Equip: letters rise 29 px, back-out, stagger 0.05 s + 10-drop splash",
    ],
    "ToxicOoze": [
        "Fill #EFFF5A → #82F21E (0.45) → #25A82C · stroke 3.2 px #0A3A10 · glow copies pulse (3.2 rad/s)",
        "3 drips staggered 1.3 s, 3.9 s cycle: rest 5 px 0.8 s → ooze to 14 px 1.2 s → hang + jiggle 0.6 s → blob drops 51 px in 0.8 s → snap to 0.7× (back-out 0.4 s) → recover 0.9 s. Same cycle as the lobby's DripStyle \"Ooze\" (DripMath.oozeStretch)",
        "Bubbles pop on top, one per 0.55 s",
        "Equip: letters drop from −35 px (quad-in 0.35 s, stagger 0.06 s), land with spring scale +18 % (2.6 Hz, damping 6)",
        "Idle: whole tag wobbles ±1.7°, 2.4 s",
    ],
    "Inferno": [
        "Fill #FFF4A8 → #FFC22A (0.3) → #FF6A1A (0.62) → #D0161C, Offset flickers ±0.08 (11 + 17.3 rad/s sines) · stroke 2.9 px #3A0505",
        "Flames: 5 flipbook ImageLabels behind the top edge, 24–35 px, each flickering on its own rate",
        "Embers: 3-D ParticleEmitter on HeadTop: Rate 10, Lifetime 1.3, Speed 1.5–2.5 studs/s up, Spread 25, Size 0.08→0, #FFE27A→#FF3A12, LightEmission 1, Drag 1",
        "Equip: letters ignite 0.06 s apart: charcoal → white flash → fire, scale 1.25→1 in 0.18 s, flame grows 0.3 s",
        "Idle: breathe 1 ± 0.02 (5.1 + 8.7 rad/s sines)",
    ],
    "GoldVolt": [
        "Fill #FFF07A → #FFD92E (0.35) → #FFE56B (0.72) → #FFF6C8 · no stroke · shadow #2A1A00 0.75 +2.6 px · gold glow copies",
        "Bolts: one per 0.16 s ±90 %, life 0.22 s; arc over the top 45 % / side whip 30 % / across the letters 25 %; re-jittered every 0.045 s; glow 8 px @0.14, mid 3 px @0.45, core 1.3 px @0.95; 60 % branch",
        "Roblox bolts: 8 segments each = thin rotated Frame (core) + stretched soft-line ImageLabel (glow), pool ≈ 48",
        "Pixel glints: one per 0.24 s, life 0.5 s, 3–9 px squares, hold 60 % then fade",
        "Equip: bolt draws down from 4 name-heights (0.2 s), white flash 1→0 in 0.35 s, scale 1.25→1, 6 pixels burst · Idle: 35 % of strikes flash 0.5 for 0.06 s + ±1 px jolt",
    ],
    "Glitch": [
        "Builder Mono Bold, tracking 1.3 px · white + 1.6 px dark stroke · cyan #00E6FF / magenta #FF2BD6 copies ±1.1 px",
        "Bursts every 1.9 s ±50 %, 0.3 s: split jumps to ±2.6–5.8 px; 5 bands (ClipsDescendants Frames holding copies) shift ±14 px, re-rolled every 0.05 s; up to 7 digital blocks",
        "Scanline strip at 13 % scrolls down · pixel dust rises · a random letter shows #$%&@!?01<>/ for 0.07 s every 0.9 s",
        "Equip: types in one letter / 0.045 s behind a blinking cyan block cursor, then a burst",
    ],
    "HoloFoil": [
        "Fill rotation 30°, periodic #FF9AE8 · #B9A8FF · #7CE8FF · #8DFFC8 · #FFF3A0 · #FF9AE8",
        "Offset = 0.6 × the viewer's camera yaw relative to the wearer + 0.05·t (the holo-card shift)",
        "Stroke 2.2 px white→lavender, shifting the opposite way · prism diamonds one per 0.38 s, life 0.6 s, 4.5–8 px · motes rise 42 px / 2.2 s",
        "Equip: scale 0.5→1 (back-out) + rotation −17°→0 in 0.55 s + white sweep · Idle: rainbow sheen 30° every 3.5 s (0.8 s)",
    ],
    "CosmicOrbit": [
        "Fill #FFFFFF → #E0CEFF (0.45) → #8A6BFF · stroke 2.4 px gradient #FF4FD8 · #4FD8FF · #FF4FD8, UIGradient.Rotation spins 60°/s · glow pulses 2.5 s",
        "3 orbiters on an ellipse rx = name/2 + 18 px, ry 13 px, tilt −7°, 1.5 rad/s; far half drawn behind the text (ZIndex swap, 62 % size, 55 % alpha); 7 trail ghosts each",
        "Nebula: purple + teal soft blobs breathing behind · twinkles one per 0.28 s",
        "Equip: star streak from the left 0.25 s, shockwave ring 0.6 s, name pops 0→1 (back-out 2.2, 0.45 s), orbiters fade in",
    ],
    "Developer": [
        "Badge: dark pill 72×30 px, 2.2 px outline gradient cycling the inks, \"</>\" Builder Mono in the current ink + \"DEV\" Builder Sans ExtraBold, shine every 3 s",
        "Name: Builder Sans ExtraBold white→#E4E8FF, stroke 3.2 px cycling tangerine · cobalt · mint · bubblegum · lemon · grape · aqua · magenta, 1.6 s each (smoothstep)",
        "Ink splats behind a random letter every 1.7 s (0.18 s pop, fade over the last 30 %), 3 flung drops each",
        "Equip: badge slams in from −70 px at −20° (back-out 0.35 s), big splat behind the name, letters pop (stagger 0.03 s)",
        "Only for the developer list; refused for anyone else",
    ],
    "NebulaDrift": [
        "Name: Montserrat Black, fill #F4FBFF → #A8D6FF (0.45) → #5B9DFF, stroke 1.6 px #0B2A66, blue glow copy",
        "Cloud: 3-D ParticleEmitter (Center attachment) · smoke-puff flipbook · Color #1F5FE0 / #3C8CFF / #0E2F8A · LightEmission 1 · Rate 6, Lifetime 2.5 s, RotSpeed ±15°/s, Size 1.8→2.6 studs, Transparency 0.5→1",
        "Stars: 5-point star ImageLabels (UI layer), one per 0.22 s, life 0.9 s, 4–8.5 px, scale-in back-out then out · star dust: tiny dots, one per 0.07 s",
        "Equip: cloud blooms 0→1 in 0.7 s (emitter :Emit(10) + Size curve), name rises 10 px and fades in 0.5 s",
    ],
    "HighRoller": [
        "Name: Oswald Bold ×1.06, fill #FFE680 → #FF9A1A (0.4) → #E8261A, stroke 2 px #FFE38A (the yellow outline), dark red glow copy",
        "Smoke: 3-D emitter, Color #C0120A / #FF2A12, LightEmission 1, Rate 5",
        "Cards: card ImageLabels (front + back art), one per 0.2 s from the name's ends, fly outward on an arc (gravity 45 px/s²), spin ±2.5 rad/s, flip = Size.X × cos(3–8 rad/s · age), life 1.5 s; 25 % pass in front",
        "Equip: 12-card burst fanning out over 1 s + name slam 1.5→1 (back-out 2) · Idle: jackpot pulse every 2.2 s (spring scale +7 %, 3 Hz)",
    ],
    "RoyalFireworks": [
        "Name: Merriweather made bold with a 1.1 px UIStroke in the fill gradient + a 3.8 px dark outline copy; fill #FFE08A → #FF8A1A (0.45) → #C8160C",
        "Ribbons: 2 gold tapered ribbons (ImageLabel sprites, or Beams with a ribbon texture on 4 attachments) revealed with a UIGradient Transparency wipe in 0.7 s; a glint (soft dot + star) rides each one every 2.9 s",
        "Fireworks: burst flipbook (16 spokes) every 1.3 s on alternating sides, 0.9 s, gold / orange; ember smoke behind (3-D, LightEmission 1); falling gold sparks",
        "Equip: ribbons draw in, name fades 0.9→1, first firework at 0.55 s",
    ],
    "GoldRush": [
        "Band: a gold glow ImageLabel (W + 2.6 × text size wide) with a horizontal transparency gradient, opened by Size.X 0→1 (out-cubic 0.4 s)",
        "Streaks: 16 thin Frames inside the band (ClipsDescendants), lengths 10–50 px, scrolling left at 45–135 px/s, 30 % white · sparks fly off both ends",
        "Name: Titillium Web Bold, fill #FFF7C8 → #FFD23A (0.4) → #F0A21A (0.75) → #C27410, stroke 1.9 px #4A2A00, shine copy every 2.6 s (15°)",
        "Row: the band fits the 50 px row as-is, the best Set 2 row tag",
    ],
    "FangCrest": [
        "Crest art (one sprite sheet, separate pieces so they can move): 2 wings, face, eye, upper and lower fang rows, purple flame flipbook",
        "Wings: unfold from −63° to 0 (back-out 1.4, 0.6 s), then flap ±3.4° (3 rad/s) · fangs bite in from ±16 px (back-out 2, 0.25–0.55 s) · eye opens at 0.6 s, blinks every 4 s (0.15 s)",
        "Name: Denk One, fill #FF9AD0 → #E0287A, stroke 1.9 px #2A0420, purple glow; orange embers (3-D emitter, LightEmission 1)",
        "Big: needs the Showcase billboard (§3.3). Row: fangs + glow only",
    ],
    "BloodMoon": [
        "Moon: sphere ImageLabel (red shading baked) + crater layer that rotates 0.08 rad/s inside a circular mask (UICorner 1) + red rim · glow: soft dot, pulse every 3 s",
        "Haze: dark smoke puffs (UI ImageLabels, normal blending: dark smoke can't be additive)",
        "Name: Grenze Gotisch Bold ×1.1, fill #FF6A5A → #A00C0C, stroke 2.2 px #0D0000, black glow copy",
        "Equip: moon rises 38 px (out-cubic 0.8 s), name fades in from 0.3 s · red embers drift",
    ],
    "Eclipse": [
        "Corona: radial glow + 18 ray triangles (one rotating ImageLabel, 0.15 rad/s) with flickering length; black disc ImageLabel with a thin gold rim",
        "Flare: long horizontal streak ImageLabel (≈ 3 × name width) breathing on a 2.9 s sine; flashes at equip",
        "Name: Arimo Bold, fill #FFD04A → #FF6A1A (0.5) → #D0161C, stroke 2.9 px black (reads over the disc)",
        "Equip: sun appears, disc slides in from the right (in-out cubic 0.5 s), flare flash, then the name fades in · diamond-ring star every 3 s",
    ],
    "Hexfire": [
        "Flames: green flame flipbook ImageLabels (the Inferno flipbook with ImageColor3 green), 6 of them at the ends and over the top, each flickering at its own rate",
        "Wisps: 3 orbiting dot trails (or 3-D Trails on spinning attachments), green embers rise",
        "Name: Permanent Marker, fill #EAFF7A → #7CF21E (0.5) → #18B02A, stroke 2.2 px #062A05",
        "Equip: green ring flash (0.5 s) and flames grow from 0 (0.4 s)",
    ],
    "VoidShards": [
        "Void: dark smoke puffs (normal) + purple rim puffs (additive 3-D emitter, LightEmission 1)",
        "Shards: 9 crystal ImageLabels on tilted elliptical orbits (0.4–0.9 rad/s, ZIndex swaps behind / in front), spinning; implode from 4× radius in 0.7 s",
        "Name: Zekton ×1.12, bolded with a 1.3 px stroke in its own gradient + a 3.8 px dark outline copy; fill #F7E2FF → #B56BFF",
        "Row: dark haze + 3 small shards",
    ],
    "AcidSplat": [
        "Goo: 5 splat ImageLabels (art with burned holes) that slam in 0→1.15→1 and wobble ±5 % · a new splat plops every 2.2 s and fades",
        "Drips: 3 drips on a 2.4 s cycle (grow 1.6 s, drop 0.8 s), lime #7AD81A · equip spray of 10 drops",
        "Name: FredokaOne, fill #F6FF9A → #A6EC2A, stroke 2.9 px #1F3A05",
    ],
    "SwampGas": [
        "Mist: 3-D emitter, Color #2A8A1A / #4AC82A / #6AE04A, LightEmission 1, rises from below and rolls sideways (attachment sways ±8 px)",
        "Bubbles: bubble ImageLabels, one per 0.35 s, rise 38 px and pop · 5 dark specks buzz around (fast jitter)",
        "Name: Builder Sans Bold ×1.04, fill #EEFF9A → #6AD81A, stroke 1.9 px #0E2A06, green glow",
    ],
    "StormVortex": [
        "Arcs: 5 cyan energy arcs on tilted orbits. Best built as 3-D Beams (or Trails) on attachments spinning around the head, LightEmission 1, width tapering to 0",
        "Dark core: dark smoke puffs · crackle: a short bolt (the Gold Volt bolt module, cyan) about every 0.7 s",
        "Name: Roboto Bold, fill #F0FFFF → #5FE6FF, stroke 1.6 px #002A33",
        "Equip: spin ramps from 0 over 0.8 s, name pops (back-out 2)",
    ],
    "ShadowAura": [
        "Band: dark smoke puffs + 9 purple flame flipbooks rolling along it (additive 3-D emitter)",
        "Orbs: 12 glowing orbs on an ellipse, 0.9 rad/s, ZIndex swap behind / in front; spiral in from 3× radius",
        "Aura: 3 Beams from the HeadTop rig down to the feet (Width0 0.5, Width1 1.2 studs, purple, LightEmission 1, texture scrolls), fade in 0.6 s after equip",
        "Name: Builder Sans ExtraBold, fill #F6D6FF → #B04BFF, stroke 1.9 px #1A0030",
    ],
}


def esc(s):
    return html.escape(s, quote=True)


def card(i, t, wide=False):
    rid = t["id"]
    col = RARITY[t["rarity"]]
    ref = f'<span class="badge ref">Matches {esc(t["ref"].replace("your ", ""))}</span>' if t.get("ref") else ""
    build = "".join(f"<li>{esc(b)}</li>" for b in BUILD[rid])
    return f'''
<article class="tag{' wide' if wide else ''}" id="{rid}">
  <div class="vid"><video muted loop playsinline preload="none" controls poster="posters/{rid}.jpg" src="media/title_{rid}.mp4" aria-label="{esc(t["name"])} preview video"></video></div>
  <div class="tag-body">
    <header class="tag-head">
      <span class="num">{'DEV' if t.get('dev') else f'{i:02d}'}</span>
      <h3>{esc(t["name"])}</h3>
      <span class="chip" style="--chip:{col}">{esc(t["rarity"])}</span>
      {ref}
    </header>
    <p class="meta"><code>{rid}</code> · {esc(t["font"])} · {esc(t["price"])}</p>
    <dl class="spec">
      <dt>Look</dt><dd>{esc(LOOK[rid])}</dd>
      <dt>VFX</dt><dd>{esc(t["vfx"])}</dd>
      <dt>Motion</dt><dd>{esc(t["motion"])}</dd>
      <dt>Server list</dt><dd>{esc(t["rowNote"])}</dd>
    </dl>
    <details><summary>Roblox build numbers</summary><ul class="build">{build}</ul></details>
  </div>
</article>'''


import re as _re
_IDS = [("NameTagController", "TitleController"), ("NameTagConfig", "TitleConfig"), ("NameTagId", "TitleId"),
        ("Slot = \"NameTag\"", "Slot = \"Title\""), ("NameTag", "EquippedTitle")]
def _words(t):
    t = t.replace("nametags", "\x00K")
    for a, b in _IDS:
        t = t.replace(a, b)
    for a, b in (("Name Tags", "Titles"), ("Name tags", "Titles"), ("name tags", "titles"), ("Name tag", "Title"), ("name tag", "title"),
                 ("givetag", "givetitle")):
        t = t.replace(a, b)
    t = _re.sub(r"\bnametag\b", "title", t)
    t = _re.sub(r"\btags\b", "titles", t)
    t = _re.sub(r"\bTags\b", "Titles", t)
    t = _re.sub(r"\btag\b", "title", t)
    t = _re.sub(r"\bTag\b", "Title", t)
    return t.replace("\x00K", "nametags")
def retext(html):
    parts = _re.split(r"(<style.*?</style>|<script.*?</script>|<title>.*?</title>)", html, flags=_re.S)
    for i, p in enumerate(parts):
        if p.startswith("<style") or p.startswith("<script") or p.startswith("<title>"):
            continue
        p = _re.sub(r">([^<]+)<", lambda m: ">" + _words(m.group(1)) + "<", p)
        p = _re.sub(r'(alt|aria-label)="([^"]*)"', lambda m: m.group(1) + '="' + _words(m.group(2)) + '"', p)
        parts[i] = p
    return "".join(parts)


def main():
    tpl = open(os.path.join(HERE, "template.html"), encoding="utf-8").read()
    shop = [t for t in TAGS if not t.get("dev")]
    num = {t["id"]: i + 1 for i, t in enumerate(shop)}
    set1 = [t for t in shop if t["set"] == 1]
    set2 = [t for t in shop if t["set"] == 2]
    dev = [t for t in TAGS if t.get("dev")]
    cards1 = "\n".join(card(num[t["id"]], t) for t in set1)
    cards2 = "\n".join(card(num[t["id"]], t, wide=(len(set2) % 2 == 1 and j == len(set2) - 1)) for j, t in enumerate(set2))
    cardsd = "\n".join(card(0, t, wide=True) for t in dev)
    toc = "".join(f'<a href="#{t["id"]}"><span style="--chip:{RARITY[t["rarity"]]}"></span>{esc(t["name"])}</a>' for t in shop + dev)
    out = (tpl.replace("<!--CARDS1-->", cards1).replace("<!--CARDS2-->", cards2).replace("<!--CARDSDEV-->", cardsd)
              .replace("<!--TOC-->", toc))
    out = retext(out).replace('Renamed from "titles" to Titles', 'Renamed from "name tags" to Titles')
    open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(out)
    print("index.html", len(out) // 1024, "KB", len(set1), len(set2), len(dev))


if __name__ == "__main__":
    main()
