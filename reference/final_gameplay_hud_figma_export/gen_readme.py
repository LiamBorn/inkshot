"""Writes README.md for the FinalGameplayHUD import (2026-10-21) from the upload records, so no asset id is retyped."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
ups = json.load(open("uploads.json"))
pieces = json.load(open("pieces.json"))
assets = json.load(open("../final_gameplay_hud/build/import/assets.json"))

# import pictures: one row per upload, listing every part that uses it
users = {}
for key, owner in pieces["owner"].items():
    users.setdefault(owner, []).append(pieces["pieces"][key]["part"])
rows = []
for owner in sorted(users, key=lambda k: int(k[1:])):
    parts = users[owner]
    seen, uniq = set(), []
    for p in parts:
        if p not in seen:
            seen.add(p)
            uniq.append(p)
    label = ", ".join(uniq) + (" (x%d)" % len(parts) if len(parts) > 1 else "")
    px = pieces["pieces"][owner]["px"]
    rows.append("| %s | %s | %dx%d | %s |" % (owner, ups[owner].replace("rbxassetid://", ""), px[0], px[1], label))
import_table = "\n".join(["| Picture | Asset id | PNG px | Used by |", "|---|---|---|---|"] + rows)

art_rows = []
for name, a in assets["art"].items():
    sc = "Rect(%s)" % ", ".join(str(v) for v in a["slice_center"]) if a.get("slice_center") else "-"
    look = a.get("figma_look") or {}
    look_s = ", ".join("%s %s" % (k, v) for k, v in look.items() if k != "note") or ("team ink (InkTint)" if a["kind"] == "inktint" else "as is")
    art_rows.append("| %s | %s | %dx%d @%gx | %s | %s | %s |" % (name, a["id"].replace("rbxassetid://", ""), a["png"][0], a["png"][1], a["px_per_design"], sc, look_s, a["purpose"]))
art_table = "\n".join(["| Name | Asset id | PNG (px per design px) | SliceCenter | Look | Purpose |", "|---|---|---|---|---|---|"] + art_rows)
icon_rows = ["| %s | %s | %dx%d | %s |" % (n, v["id"].replace("rbxassetid://", ""), v["png"][0], v["png"][1], v["purpose"]) for n, v in assets["icons"].items()]
icon_table = "\n".join(["| Name | Asset id | PNG px | Purpose |", "|---|---|---|---|"] + icon_rows)
checks = {k: a.get("cross_check") for k, a in assets["art"].items() if a.get("cross_check")}
inks = {k: a.get("base_ink") for k, a in assets["art"].items() if a.get("base_ink")}

text = r"""# FinalGameplayHUD import (Figma 1059:1884) — 2026-10-21

> "1. Import from figma into Roblox Studio 2. Make sure everything is under the WIP Place owned by Night X Liam" (Liam,
> 2026-10-21, with every FinalGameplayHUD plan pick D1-D30 chosen). This is the **import** piece of the build
> (`../final_gameplay_hud/build/CONTRACT.md`); the lead builds the runtime template from it.

**Where:** `StarterGui.UI.Drafts.FinalGameplayHUDScreen_Import` in the WIP place (116196356143708, group
NightKillerYT X LiamBorn), `Enabled = false`, not live and not read by any script. The live `UI.GameplayHUDScreen` was not
touched.

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › group **FinalGameplayHUD** `1059:1884` (1920 × 1080 at 4610,
5580; re-read after the build: unchanged, 8 layers) plus three page-level overlays that belong to the design but sit outside
the group: `Group 492` 1189:497 and `Group 493` 1189:519 (the two Points splats beside the clock) and `Announcement`
1213:823 (the orange goo plate + line under the top 10). HUD-style screen: no `--board`, every section keeps its own aspect
lock at its design spot.

## The tree (10 sections, 250 parts: CanvasGroup 2, Frame 77, ImageLabel 94, TextLabel 77; every anchor 0.5, 0.5)

- `Minimap` — `Outline` (native circle + hard drop shadow; the map itself is the live InkMinimap), `MapPlate` (the "M MAP"
  plate: `Panel`, `Gloss`, `Key` > `Cap` (circle) + `Letter` "M", `Label` "MAP").
- `Timer` — `Panel` (slanted, 10 px corners), `Clock` "01:51" (centred), `Mode` "TDM", `ModeIcon`.
- `TagCounter` — `Panel`, `Gloss`, `Icon` (target icon with its drop shadow), `Kills` "19", `Streak` "2 Streak".
- `Top10` — `Card1`…`Card7` as drawn (each `Splat` > `RimEdge`, `Rim`, `Body`, `Well`; `Avatar`; `Kills`; `Rank` from Card2
  on) and `Trophy` (one picture, shadow baked in). Card1 is the big 1st card.
- `CoinFeed` — `Unit` (the big line: `Plate` > `Drop1`-`Drop5`, `Outline`, `Body`, `Bar`, `Waves`, `BarLine`, `Gloss`;
  `Coin`, `Amount` "915", `Reason` "Tagged Eva!"), `Bonus1`-`Bonus3` and `Hist1`-`Hist2` (CanvasGroups at 42 % / 22 %), each
  `Coin`, `Amount`, `Reason`.
- `KillFeed` — `Kill1`…`Kill4` (`Strip`, `Gloss`, `Attacker`, `Arrow`, `Victim`; names in Nunito ExtraBold as drawn — the
  game keeps FredokaOne, D2).
- `Currency` — `Panel`, `Gloss`, `CoinBack`, `Coin`, `Amount` "100,460".
- `PointsL` / `PointsR` — `RimEdge`, `Rim`, `Body`, `Score` "75", `Label` "Points" (both turned ±7° as drawn), `Drop1`-`Drop4`.
- `Announcement` — `Plate` (as in the coin line, stretched as drawn) and `Line` "LIAMBORN IS ON A 5 KILL STREAK".

Texts with a drop shadow are Frames holding `Shadow` + `Text` labels (the shape the HUD code reads). Names follow the
contract, so the template binds the same words.

**Left out on purpose:** the mock background, the version line, the crosshair, the key hints and the weapon slots (all kept
as live, PLAN §10/§12), and the mock map content. The wrappers `Group 505` (around the five top/bottom parts), `Group 518`
(around Currency) and `Group 521` (around the big coin line) were skipped and their children moved up.

**Recolouring:** native parts (circles, wells, gradients, strokes, texts) recolour in Studio. One-colour pictures are white +
ImageColor3 (`Outline`, `BarLine`, `CoinBack`, `Arrow`). The splats and the goo plate are baked colour here; the runtime
template uses the template art below (InkTint splats, white 9-slice panels).

## Template art (for the lead's template; `../final_gameplay_hud/build/import/assets.json` has every field)

Made from clones on the skill's TEMP page (the design itself untouched), exported at 2x (the goo plate 2.5x, the arrow 4x),
transparent: the TEMP page background is 0 % opaque, so no canvas grey (30,30,30) is baked in and nothing needed keying
(make_art.py checks it). Scripts and proofs: `../final_gameplay_hud/build/import/art/` (`make_art.py`, `verify_art.py`,
`check/nineslice.png`, `check/*_vs_*.png`).

- **9-slice panels** (Timer, Tag Counter, Currency, the kill strip, the M MAP plate; 10 px vertex corners read from
  `vectorNetwork`): `<Name>Panel` = white opaque fill + the 1 px black edge baked in (black stays black under any tint),
  `<Name>Fill` = the shape without the edge (glows, shines, gold rows), `<Name>Gloss` = the top gloss at full strength (Figma
  draws it at 10 %: ImageTransparency 0.9). Figma's Timer has no gloss; `TimerGloss` is made the same way to match. The
  SliceCenter comes from the pixels: the fixed columns hold the slanted, rounded ends and the middle row is only 2 px, so
  **SliceScale = AbsoluteSize.Y / PNG height** keeps the ends at the design aspect while only the middle stretches sideways.
  Proof: each panel tinted #08080B at its Figma opacity matches the import's own Figma render to 0.3-1.2/255 on average.
- **InkTint** (D25; the Trythis method): `<Name>_tint` (grey shading; ImageColor3 = the team ink, as Trythis paints it with
  `store:TeamColor`) under `<Name>_gloss` (white highlights, never tinted), same box. Split inks (max channel 255): INKS.
  A lime split painted pink against Figma's own pink piece: CHECKS (the Trythis cards were 12.9/255).
- **Goo plate** (`Group 516` of the coin line without droplets, coin or text): 9-slice with the splashy ends fixed and the
  bar (columns 250-650 of 872 px = 100-260 design px) stretching; it serves the coin line, lane A and lane B. Droplets
  `GooDrop1`-`5` are separate.
- **Kill feed extras** asked by the feed piece: `KillStrip` / `KillStripFill` (Kill 3's 30.72 px strip, 12.48 px slant),
  `KillStripGlow` (the fill blurred like the preview's `drop-shadow(0 0 6px)`, 9 px margin), `KillArrow` (white »). Kill 3's
  gloss sits at (1.16, 0.28) inside its strip in Figma.

ART_TABLE

Icons reused from the import as they are:

ICON_TABLE

## Pictures of the import (70 uploads for 94 picture parts)

IMPORT_TABLE

## Pipeline (figma-roblox-ui-import skill)

1. `make_params.py` → `params.json` (186 renames, 9 keeps, 16 skips, 10 moves, 2 flattens, 3 page overlays as `extra`).
2. Tree check, then the sheet run: TEMP page `1232:2`, sheet `1232:3` (1907 × 993), stored plan `1232:235` (17010 chars,
   hash 3746224912); `plan_raw.lua` read back in two slices, `plan_hash.py` → MATCH.
3. `download_assets` of the sheet at 2x → `sheet.png` (3814 × 1986, 76 % transparent); the 11 raw images saved by SHA-1
   prefix in `raw/` (the coin 8739534e is the only FILL source used).
4. `fix_plan.py` → `plan_fixed.lua` (186 elements): Trophy and TagCounter.Icon folded into one picture each, the big coin
   line drawn under the bonus lines again (Figma order), growing labels widened (list in its docstring).
5. `prepare.py`: 94 pictures → 70 uploads; one loose merge (Kill3's gloss = Kill1's, mean diff 1.1, same shape).
6. Uploaded from `http://127.0.0.1:8894/final/` one or two at a time (batches of 3+ timed out while other sessions were busy
   in Studio). `uploads.json`, `assets.json`.
7. `gen_build.py FinalGameplayHUDScreen_Import "1059:1884 FinalGameplayHUD"` → `build.lua` 39797 bytes, checksum
   2797986084. Studio: `… built: CanvasGroup=2, Frame=77, ImageLabel=94, TextLabel=77 | anchors not 0.5,0.5: 0`.
8. Post-build: 77 FitLine UITextSizeConstraints removed; the 8 kill-feed names set to Nunito ExtraBold (+ Italic for the
   LiamBorn rows) as drawn.

## Checks

- `probe.lua` (11 sizes, iPhone SE … 4K): nothing off screen at any size, max section error vs Figma **0.00 px**, 45
  labels, none squeezed. Overlaps: none at 1080p and at 9 other sizes; at 4K it lists `Announcement/Drop1 x Top10/Shadow`.
  That is a 0.32 design-px touch, identical at 1080p and 4K (measured: Card1's `Kills.Shadow` box ends at y 284.32, Drop1's
  transparent 1 px top margin starts at 284.00): the Announcement plate sits exactly on the top 10's bottom edge in Figma,
  and the touch only passes the probe's 0.5 screen-px tolerance when doubled. No visible pixels overlap.
- `inner.lua`: 186 parts, 250 boxes, worst **0.25 px**, none over 0.5, nothing missing, every ImageLabel has an image.
  Only 4 boxes differ at all: the Points splats' text shadows, turned ±7°. Their (0, 2) px shadow offset turns with the text
  in Studio (as Figma draws it), and the check adds it unturned: 2·sin 7° = 0.24 px. Every other part is under 0.05 px.
- All 70 import ids and the 36 template-art + icon ids load in Studio (`ContentProvider` → `AssetFetchStatus.Success`).
- **Visual check:** Studio's Edit captures drew no GUI on 2026-10-21 (`StarterGui.ShowDevelopmentGui` is off; a copy in
  CoreGui didn't draw either), so the draft was laid out at 1920 × 1080 in Edit mode, every visible part dumped
  (`check/studio_dump.json`, POSTed to a localhost receiver) and redrawn with the uploaded pictures (`check/redraw.py`,
  Studio's bundled FredokaOne / Nunito fonts). `compare.jpg`: Figma with the page overlays above, the redraw below. They
  match part for part; the map circle is empty on purpose (the live minimap draws it).
- TEMP page deleted (its sheet and art frames with it); the group's bounds and the overlays re-read afterwards: unchanged.

## Not done here

- Not live and not wired: the lead builds `Drafts.GameplayHUDScreen_Final` from this and the template art (CONTRACT.md).
- The Top 10 is drawn with 7 cards; the template makes 10 from these (1st card size and the 120 px size).
- Text boxes keep Figma's sample words: longer runtime words (OVERTIME, long names) need the template's own layout.
- The coin line and Announcement plates here are the baked Figma pictures; the runtime plates use `GooPlate` (9-slice).
"""
text = text.replace("ART_TABLE", art_table).replace("ICON_TABLE", icon_table).replace("IMPORT_TABLE", import_table)
text = text.replace("INKS", ", ".join("%s %s" % (k.replace("_tint", ""), v) for k, v in inks.items()))
text = text.replace("CHECKS", ", ".join("%s %.1f/255 (vs %s)" % (k.replace("_tint", ""), v["err"], v["other"]) for k, v in checks.items()))
open("README.md", "w").write(text)
print("README.md", len(text), "chars;", len(rows), "import rows,", len(art_rows), "art rows")
