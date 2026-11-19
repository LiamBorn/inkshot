"""params.json for the FinalChallanges import (Figma GROUP 1598:407, board = its Base Color rect, D21).

Run: python3 make_params.py  -> params.json
Names follow the game's words (CONTRACT section 2) where a Figma name would mislead: the user's Figma file names
several non-buttons "WeeklyButton" / "ChallengesButton", which the planner would build as ImageButtons.
Hidden layers (Claimed (state), Sure (state), the 7 extra ClaimButtons, every "Splat Bottom Right") stay in: the
planner exports them and the builder makes them hidden parts.
"""
import json

ROOT = "1598:407"
rename = {
    # board level
    "1598:408": "BaseColor", "1598:409": "Pattern",
    "1598:498": "SplatsBehind", "1598:499": "SplatTL", "1598:502": "SplatTR", "1598:505": "SplatBR",
    "1598:508": "Menu",
    "1598:716": "BackBtn",
    "1598:719": "Gems", "1598:726": "Coins", "1598:721": "PlusBtn", "1598:728": "PlusBtn",
    # Reward Panel (left column)
    "1598:509": "RewardPanel", "1598:510": "Panel",
    "1598:511": "SplatsOnBorder", "1598:512": "SplatBL",
    "1598:515": "Rail",
    "1598:520": "NextReward", "1598:521": "NextLabel", "1598:522": "NextName",
    "1598:523": "Ring", "1598:524": "Track", "1598:525": "Arc", "1598:526": "Portrait", "1598:527": "PortraitRing",
    "1598:528": "CountPill", "1598:529": "Art", "1598:530": "Label",
    "1598:531": "ClaimableTag", "1598:532": "Tag", "1598:533": "Art", "1598:534": "Label",
    "1598:535": "PeriodTabs",
    "1598:536": "DailyBtn", "1598:537": "Art", "1598:538": "Texture", "1598:541": "Label",
    "1598:542": "TimerPill", "1598:544": "Clock", "1598:547": "Time",
    "1598:548": "ResetBtn", "1598:549": "Art", "1598:550": "Label",
    "1598:551": "Sure", "1598:552": "Art", "1598:553": "Label",
    "1598:554": "TimerPill", "1598:556": "Clock", "1598:559": "Time",
    # sub tabs
    "1598:560": "SubTabs", "1598:565": "ChallengesBtn", "1598:561": "TabSplat",
    "1598:566": "ArtOn", "1598:567": "Texture", "1598:570": "Label",
    "1598:571": "RewardsBtn", "1598:572": "ArtOff", "1598:573": "Label",
    # the card list
    "1598:574": "List",
    "1598:575": "Special", "1598:576": "SpecialTag", "1598:577": "Art", "1598:578": "Label",
    "1598:606": "Daily", "1598:607": "DailyTag", "1598:608": "Tag", "1598:609": "Art", "1598:610": "Label",
}
cards = {  # card group -> (name, its Rewards group, [(wrapper ids to drop), ...], [(chip group, name)])
    "1598:579": ("SpecialRow1", "1598:586", [], [("1598:587", "Coin")]),
    "1598:590": ("SpecialRow2", "1598:597", ["1598:598", "1598:602"], [("1598:599", "Coin"), ("1598:603", "Gem")]),
    "1598:611": ("DailyRow1", "1598:619", ["1598:620", "1598:621", "1598:625"], [("1598:622", "Coin"), ("1598:626", "Gem")]),
}
# the five plain daily rows share one id pattern (checked in the tree preview): card c, Rewards c+7,
# wrappers c+8 / c+12, Reward Coins c+9, Reward Gems c+13
for i, c in enumerate([636, 652, 668, 684, 700]):
    cards["1598:%d" % c] = ("DailyRow%d" % (i + 2), "1598:%d" % (c + 7), ["1598:%d" % (c + 8), "1598:%d" % (c + 12)],
                           [("1598:%d" % (c + 9), "Coin"), ("1598:%d" % (c + 13), "Gem")])
claims = {"1598:611": "1598:629", "1598:579": "1623:41", "1598:590": "1623:54", "1598:636": "1623:67",
          "1598:652": "1623:80", "1598:668": "1623:93", "1598:684": "1623:106", "1598:700": "1623:119"}
move, skip = {}, []
for cid, (name, rewards, wrappers, chips) in cards.items():
    rename[cid] = name
    rename[rewards] = "Chips"
    for chip, nm in chips:
        rename[chip] = nm
        if wrappers:
            move[chip] = rewards     # lift each chip out of its one-child wrapper(s)
    skip += wrappers
    rename[claims[cid]] = "ClaimBtn"

scoped = [
    {"roots": ["1598:574"], "map": {
        "Card": "Card", "Ready Stripe": "ReadyStripe", "Title": "Title", "Progress": "Progress",
        "Progress/Track": "Bar", "Progress/Fill": "Fill", "Progress/Count": "Count",
        "Amount": "Amount", "[Icon]": "Icon",
        "ClaimButton/Banner": "Art", "ClaimButton/Label": "Label",
        "Claimed (state)": "Claimed", "Banner (Claimed)": "Art", "Label (Claimed)": "Label", "Check": "Check",
        "Splat Bottom Right": "Splat"}},
    {"roots": ["1598:719", "1598:726"], "map": {"[Holder]": "Holder", "[Number]": "Amount", "[Icon]": "Icon",
                                                 "More [BT]/[Holder]": "Holder", "More [BT]/[Icon]": "Icon"}},
    {"roots": ["1598:716"], "map": {"Panel": "Art", "Label": "Label"}},
    {"roots": ["1598:542", "1598:554"], "map": {"Pill": "Pill"}},
    {"roots": ["1598:565"], "map": {"Tab Texture": "Texture"}},
]
# keep: holders the planner would otherwise flatten into ONE picture (three corner splats in a 1365 x 947 box;
# the ring's track, arc, portrait and portrait ring)
keep = ["1598:498", "1598:523"]
params = {"root": ROOT, "tint": True, "rename": rename, "scoped": scoped, "move": move, "skip": skip, "keep": keep}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json:", len(rename), "renames,", len(move), "moves,", len(skip), "skips")
