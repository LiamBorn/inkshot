"""Writes build/import/assets.json: every picture id the FinalGameplayHUD template needs (2026-10-21, import piece).

Inputs: art/out.json (make_art.py: PNG size, px per design px, SliceCenter, placement), art/uploads.json (art key ->
rbxassetid), the import's ../../../final_gameplay_hud_figma_export/{uploads.json, pieces.json, plan.lua} (R key -> id
and the Studio part that uses it).

Placement fields (design px at 1920 x 1080): "offset" = the picture's top-left relative to the Figma layer's own box
(its vertex bounds), "size" = the picture's size; the layer's box is "layer_box". A 9-slice picture keeps its fixed
columns when set to ScaleType.Slice with SliceCenter = slice_center and SliceScale = AbsoluteSize.Y / png height
(png px per design px = px_per_design).
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
EXP = os.path.normpath(os.path.join(HERE, "../../../final_gameplay_hud_figma_export"))
art = json.load(open(os.path.join(HERE, "art/out.json")))
art_ids = json.load(open(os.path.join(HERE, "art/uploads.json"))) if os.path.exists(os.path.join(HERE, "art/uploads.json")) else {}
imp_ids = json.load(open(os.path.join(EXP, "uploads.json")))
pieces = json.load(open(os.path.join(EXP, "pieces.json")))

PURPOSE = {
    "TimerPanel": "Timer.Panel: the clock's dark slanted panel (both ends slanted), 10 px vertex corners",
    "TimerFill": "Timer panel shape without the edge: the last-10 s red edge glow / shine mask",
    "TimerGloss": "Timer gloss (made to match the other panels; Figma's Timer has none): 10 % top gloss",
    "TagPanel": "TagCounter.Panel: kills + streak panel (right end slanted)",
    "TagFill": "TagCounter panel shape without the edge: the streak milestone shine band",
    "TagGloss": "TagCounter.Gloss (Figma 1189:770)",
    "CurrencyPanel": "Currency.Panel: the coin balance pill (right end slanted)",
    "CurrencyFill": "Currency panel shape without the edge: the arrival shine band",
    "CurrencyGloss": "Currency.Gloss (Figma 1193:782)",
    "KillStrip": "KillFeed row strip (Kill 3, 30.72 px tall, 12.48 px slant), black 1 px edge baked in",
    "KillStripFill": "KillFeed strip without the edge: 10 % gloss / shine band / gold + red row fills",
    "KillStripGloss": "KillFeed strip gloss (Figma Kill 3 Gloss 1189:549)",
    "KillStripGlow": "KillFeed gold-row glow: the strip blurred like drop-shadow(0 0 6px), 9 px margin all round",
    "MapPanel": "MapPlate.Panel: the M MAP plate under the round map",
    "MapFill": "MapPlate panel shape without the edge",
    "MapGloss": "MapPlate.Gloss (Figma 1193:794)",
    "KillArrow": "KillFeed >> arrow between the names (white; tint per row)",
    "PointsSplatL_tint": "PointsL.Splat: the left Points splat (RimEdge + Rim + Body), grey shading; ImageColor3 = team ink",
    "PointsSplatL_gloss": "PointsL.Gloss: its white highlights, drawn on top of the tint, never tinted",
    "PointsSplatR_tint": "PointsR.Splat: the right Points splat (its own shape), grey shading; ImageColor3 = team ink",
    "PointsSplatR_gloss": "PointsR.Gloss: its white highlights",
    "PointsDrop_tint": "PointsL/R.Drop1-4: the splat's droplet (draw the 15 px ones at 0.64 x), grey shading; team ink",
    "PointsDrop_gloss": "the droplet's white highlight",
    "CardSplat_tint": "Top10 CardN.Splat: the player-card ink splat (1st card size; the rest at 0.887 x), grey shading; ImageColor3 = the player's team ink",
    "CardSplat_gloss": "Top10 CardN.Gloss: its white highlights",
    "GooPlate": "Announce LaneA/LaneB + CoinFeed Plate.Body: the orange goo plate alone (no droplets, coin or text), 9-slice: the splashy ends stay, the bar stretches",
    "GooDrop1": "Plate.Drop1 (coin line Droplet 1)",
    "GooDrop2": "Plate.Drop2",
    "GooDrop3": "Plate.Drop3",
    "GooDrop4": "Plate.Drop4",
    "GooDrop5": "Plate.Drop5",
}
# where each art picture sits in the Figma frame (design px, frame-relative): the layer's own box, for the lead's layout
LAYER_AT = {
    "Timer": [831.44, 10, 256.32, 122.88], "Tag": [1700.52, 52.68, 187.2, 55.68], "Currency": [1649.6, 514.68, 237.12, 50.88],
    "KillStrip": [41, 967, 275.52, 30.72], "Map": [76, 257, 151, 51],
}

out = {"_about": {
    "screen": "StarterGui.UI.Drafts.FinalGameplayHUDScreen_Import",
    "figma": "6bTQxv11dp3IMSu63qjgwm InkShot FinalGameplayHUD 1059:1884 + page overlays Group 492 1189:497, Group 493 1189:519, Announcement 1213:823",
    "units": "design px at 1920 x 1080; png px per design px = px_per_design",
    "nine_slice": "ScaleType = Slice, SliceCenter = Rect(slice_center), SliceScale = AbsoluteSize.Y / png[2] (keeps the fixed ends at the design aspect; only the middle columns stretch)",
    "inktint": "<Name>_tint (grey, ImageColor3 = team ink, attribute InkTint = true as Trythis paints it) under <Name>_gloss (white, untinted), same box; base_ink is the ink the tint was split from (max channel = 255)",
    "white": "white pictures take their colour from ImageColor3; figma_look gives the drawn colour / transparency",
    "readme": "reference/final_gameplay_hud_figma_export/README.md",
}, "art": {}, "icons": {}, "import": {}}
missing = []
for name, rec in art.items():
    if name.startswith("_"):
        continue
    aid = art_ids.get(name)
    if aid is None:
        missing.append(name)
    r = {"id": aid, "png": rec["png"], "px_per_design": rec["px_per_design"], "kind": rec["kind"], "purpose": PURPOSE.get(name, ""),
         "figma_layer": rec["layer"], "offset": rec["offset"], "size": rec["size"], "layer_box": rec["layer_box"]}
    for k in ("slice_center", "figma_look", "base_ink", "pair", "cross_check"):
        if k in rec:
            r[k] = rec[k]
    stem = re.sub(r"(Panel|Fill|Gloss|Glow)$", "", name)
    if stem in LAYER_AT:
        r["panel_layer_at"] = LAYER_AT[stem]
    out["art"][name] = r

# the import's own pictures that the template reuses as they are
ICONS = {"Coin": ("R37", "the coin (Figma image 8739534e, 512 px source cut to 256 px); every CoinFeed / Currency Coin"),
         "Trophy": ("R36", "Top10.Trophy (with its hard drop shadow baked in)"),
         "TargetIcon": ("R7", "TagCounter.Icon: the target icon, 65 px, hard drop shadow baked in (D24: also the mode icon)"),
         "ModeIcon": ("R4", "Timer.ModeIcon: the same target icon at 23 px, no shadow"),
         "CoinBack": ("R68", "Currency.CoinBack: the dark circle behind the coin (white, tinted #08080B)")}
own = pieces["owner"]
for name, (key, why) in ICONS.items():
    info = pieces["pieces"][key]
    out["icons"][name] = {"id": imp_ids.get(own.get(key, key)), "png": info["px"], "px_per_design": 2, "import_key": key, "purpose": why}
for key in sorted(own, key=lambda k: int(k[1:])):
    out["import"][key] = {"id": imp_ids.get(own[key]), "part": pieces["pieces"][key]["part"], "png": pieces["pieces"][key]["px"], "file": "final/" + own[key] + ".png"}
json.dump(out, open(os.path.join(HERE, "assets.json"), "w"), indent=1)
print("assets.json:", len(out["art"]), "art,", len(out["icons"]), "icons,", len(out["import"]), "import pictures; missing ids:", missing,
      [k for k, v in out["import"].items() if v["id"] is None])
