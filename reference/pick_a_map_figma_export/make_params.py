"""Params for the Pick A Map import (NewInkShot GROUP 2246:3225, 2026-11-17).

The user: "Import this plan into Studio make sure to directly import the Figma Frame from 'InkShotNew' page into WIP
 1. Make sure to remove the current pick a map frame and replace it with the new one".
The frame got the plan's ★-pick layers the same day (clones of 2198:574's; LEVEL / build lines left out, the user removed
them in this copy). Sections: Header, Cards (Card1..3), PadHints. Left out: the board mask, the preview-only game view,
Roblox's own top bar, the hidden reference, the hidden rarity variants, the picture masks (the runtime template clips the
map photo with an overlay ring instead), Card3's empty mask-only "Card Texture", the timer's mask window (the binder
drives the fill with a UIGradient).
"""
import json

skip = ["2246:3226", "2246:3227", "2246:3239", "2246:3257",
        "2246:3262", "2246:3263", "2246:3264", "2246:3265", "2246:3268", "2246:3269", "2246:3270", "2246:3271",
        "2246:3298", "2246:3299", "2246:3301", "2246:3302", "2246:3304", "2246:3305", "2246:3307", "2246:3308",
        "2246:3273", "2246:3310", "2246:3334",
        "2246:3341",
        "2306:4"]
rename = {
    "2246:3228": "Header", "2246:3229": "Title", "2306:2": "Next", "2246:3230": "Underline", "2306:3": "Timer",
    "2306:5": "Fill", "2306:6": "Shine",
    "2246:3258": "Cards", "2246:3259": "Card1", "2246:3296": "Card2", "2246:3330": "Card3",
    "2246:3286": "MapName", "2246:3320": "MapName", "2246:3343": "MapName",
    "2306:7": "ModeTag", "2306:11": "ModeTag", "2306:15": "ModeTag",
    "2306:8": "Pill", "2306:12": "Pill", "2306:16": "Pill", "2306:9": "Label", "2306:13": "Label", "2306:17": "Label",
    "2306:10": "Replay", "2306:14": "Glow", "2246:3344": "VoterYou", "2306:18": "Ring",
    "2306:19": "PadHints", "2306:20": "Vote", "2306:21": "Glyph", "2306:22": "Key", "2306:23": "Label",
    "2306:24": "Choose", "2306:25": "Glyph", "2306:26": "Arrows", "2306:27": "Label",
    "2246:3260": "Plate", "2246:3266": "Inner", "2246:3297": "Plate", "2246:3303": "Inner",
    "2246:3331": "Plate", "2246:3332": "Inner",
    "2246:3272": "Photo", "2246:3309": "Photo", "2246:3333": "Photo",
    "2246:3274": "Picture", "2246:3311": "Picture", "2246:3335": "Picture",
    "2246:3275": "Shade", "2246:3312": "Shade", "2246:3336": "Shade",
    "2246:3276": "Checker", "2246:3313": "Checker", "2246:3337": "Checker",
    "2246:3283": "Halftone", "2246:3317": "Halftone",
}
scoped = [{"roots": ["2246:3259", "2246:3296", "2246:3330"],
           "map": {"Group 335": "Voter1", "Group 336": "Voter2", "Group 337": "Voter3", "image 6": "Splat", "image 8": "Head"}}]
params = {"root": "2246:3225", "tint": True, "skip": skip, "rename": rename, "scoped": scoped,
          "keep": ["2306:3", "2246:3272", "2246:3309", "2246:3333"], "buttons": []}
json.dump(params, open("params.json", "w"), indent=1, ensure_ascii=False)
print("params.json", len(skip), "skips,", len(rename), "renames")
