"""Writes params.json for the skill's planner.js (Figma "FinalGameplayHUD" 1059:1884 on InkShot, 2026-10-21).

Sections (names follow reference/final_gameplay_hud/build/CONTRACT.md so the lead's template binds the same words):
  Minimap      the round map's Outline + the "M MAP" plate (MapPlate: Panel, Gloss, Key > Cap + Letter, Label)
  Timer        Panel, Clock ("01:51"), Mode ("TDM"), ModeIcon
  TagCounter   Panel, Gloss, Icon, Kills ("19"), Streak ("2 Streak")
  Top10        Card1..Card7 (Splat > RimEdge, Rim, Body, Well; Avatar; Kills; Rank), Trophy
  CoinFeed     Unit (the big line: Plate > Drop1-5, Outline, Body, Bar, Waves, BarLine, Gloss; Coin, Amount, Reason),
               Bonus1-3 and Hist1-2 (Coin, Amount, Reason)
  KillFeed     Kill1..Kill4 (Strip, Gloss, Attacker, Arrow, Victim)
  Currency     Panel, Gloss, CoinBack, Coin, Amount
  PointsL/R    page overlays Group 492 / 493: RimEdge, Rim, Body, Score, Label, Drop1-4
  Announcement page overlay 1213:823: Plate (as in CoinFeed) + Line
Left out on purpose: the mock background, the version line, the crosshair, the key hints and the weapon slots (all kept
as live, PLAN §10/§12), the mock map content (the live InkMinimap draws it). Wrappers with one job (Group 505 around the
top parts, Group 518 around Currency, Group 521 around the big coin line) are skipped and their children moved up.
"""
import json

ROOT = "1059:1884"
p = {"root": ROOT, "tint": True}
p["skip"] = [
    "1059:1885",  # Background (mock screenshot)
    "1059:1899",  # Version (live line kept)
    "1059:1987",  # Crosshair (live rig kept)
    "1075:2297",  # Key Hints (live KeyBar kept)
    "1098:2766",  # WeaponSlots (live Cards kept)
    "1059:2002",  # Minimap > Map (mock map content)
    "1189:324",   # Group 505 (wrapper; its five parts are moved to the root)
    "1193:773",   # Group 518 (wrapper of Currency)
    "1213:822",   # Group 521 (wrapper of Reward 1)
]
# the empty "Avatar" frame (hidden glyph) inside every card's Well
p["skip"] += ["1189:360", "1189:372", "1189:384", "1189:396", "1189:408", "1189:420", "1189:432"]

p["move"] = {
    "1189:325": ROOT,  # Timer
    "1189:339": ROOT,  # Tag Counter
    "1189:353": ROOT,  # Leaderboard
    "1189:446": ROOT,  # Points Feed
    "1189:471": ROOT,  # Kill Feed
    "1193:774": ROOT,  # Currency
    "1189:447": "1189:446",  # Reward 1 up out of Group 521
    "1189:757": "1189:447",  # the big line's coin out of the plate group, so the plate stays coin-free
    "1189:438": "1189:366",  # "2nd" label into its card
    "1189:439": "1189:378",  # "3rd" label into its card
}
p["extra"] = ["1189:497", "1189:519", "1213:823"]

rename = {
    # Minimap + M MAP plate
    "1059:2000": "Minimap", "1059:2001": "Outline",
    "1193:791": "MapPlate", "1193:793": "Panel", "1193:794": "Gloss", "1193:801": "Key", "1193:795": "Cap",
    "1193:799": "Letter", "1193:797": "Label",
    # Timer
    "1189:325": "Timer", "1189:326": "Panel", "1189:327": "Clock", "1189:328": "Mode", "1189:329": "ModeIcon",
    # Tag Counter
    "1189:339": "TagCounter", "1189:340": "Panel", "1189:770": "Gloss", "1189:341": "Icon", "1189:351": "Kills",
    "1189:352": "Streak",
    # Top 10 row
    "1189:353": "Top10", "1189:440": "Trophy",
    # Coin feed
    "1189:446": "CoinFeed", "1189:447": "Unit", "1189:701": "Plate", "1189:757": "Coin", "1189:449": "Amount",
    "1189:450": "Reason",
    "1189:723": "Outline", "1189:724": "Body", "1189:725": "Bar", "1189:726": "Waves", "1189:735": "BarLine",
    "1189:736": "Gloss",
    "1189:702": "Drop1", "1189:707": "Drop2", "1189:711": "Drop3", "1189:715": "Drop4", "1189:719": "Drop5",
    # Kill feed
    "1189:471": "KillFeed",
    # Currency
    "1193:774": "Currency", "1193:775": "Panel", "1193:782": "Gloss", "1193:776": "CoinBack", "1193:780": "Coin",
    "1193:778": "Amount",
    # Points splats (page overlays)
    "1189:497": "PointsL", "1189:498": "RimEdge", "1189:499": "Rim", "1189:500": "Body", "1189:501": "Score",
    "1189:502": "Label", "1189:503": "Drop1", "1189:507": "Drop2", "1189:511": "Drop3", "1189:515": "Drop4",
    "1189:519": "PointsR", "1189:520": "RimEdge", "1189:521": "Rim", "1189:522": "Body", "1189:523": "Score",
    "1189:524": "Label", "1189:525": "Drop1", "1189:529": "Drop2", "1189:533": "Drop3", "1189:537": "Drop4",
    # Announcement (page overlay)
    "1213:823": "Announcement", "1213:825": "Plate", "1213:882": "Line",
    "1213:847": "Outline", "1213:848": "Body", "1213:849": "Bar", "1213:850": "Waves", "1213:859": "BarLine",
    "1213:860": "Gloss",
    "1213:826": "Drop1", "1213:831": "Drop2", "1213:835": "Drop3", "1213:839": "Drop4", "1213:843": "Drop5",
}
# Top 10 cards: (card, splat, rimEdge, rim, body, well, avatar, kills, rank or None)
CARDS = [
    ("1189:354", "1189:355", "1189:356", "1189:357", "1189:358", "1189:359", "1189:364", "1189:365", None),
    ("1189:366", "1189:367", "1189:368", "1189:369", "1189:370", "1189:371", "1189:376", "1189:377", "1189:438"),
    ("1189:378", "1189:379", "1189:380", "1189:381", "1189:382", "1189:383", "1189:388", "1189:389", "1189:439"),
    ("1189:390", "1189:391", "1189:392", "1189:393", "1189:394", "1189:395", "1189:400", "1189:401", "1195:802"),
    ("1189:402", "1189:403", "1189:404", "1189:405", "1189:406", "1189:407", "1189:412", "1189:413", "1195:804"),
    ("1189:414", "1189:415", "1189:416", "1189:417", "1189:418", "1189:419", "1189:424", "1189:425", "1195:806"),
    ("1189:426", "1189:427", "1189:428", "1189:429", "1189:430", "1189:431", "1189:436", "1189:437", "1195:808"),
]
keep = ["1189:701", "1213:825"]  # both goo plates stay split (droplets, outline, body, bar, waves, bar line, gloss)
for n, (card, splat, rim_edge, rim, body, well, avatar, kills, rank) in enumerate(CARDS, 1):
    rename.update({card: "Card%d" % n, splat: "Splat", rim_edge: "RimEdge", rim: "Rim", body: "Body", well: "Well",
                   avatar: "Avatar", kills: "Kills"})
    if rank:
        rename[rank] = "Rank"
    keep.append(splat)
# Kill rows: (row, strip, gloss, attacker, arrow, victim)
KILLS = [
    ("1189:472", "1189:473", "1189:545", "1189:474", "1189:475", "1189:477"),
    ("1189:478", "1189:479", "1189:547", "1189:480", "1189:481", "1189:483"),
    ("1189:484", "1189:485", "1189:549", "1189:486", "1189:487", "1189:489"),
    ("1189:490", "1189:491", "1189:551", "1189:492", "1189:493", "1189:495"),
]
for n, (row, strip, gloss, attacker, arrow, victim) in enumerate(KILLS, 1):
    rename.update({row: "Kill%d" % n, strip: "Strip", gloss: "Gloss", attacker: "Attacker", arrow: "Arrow",
                   victim: "Victim"})
# Coin feed bonus / history lines: (line, amount, reason, coin)
LINES = [
    ("Bonus1", "1189:451", "1189:453", "1189:454", "1189:759"),
    ("Bonus2", "1189:455", "1189:457", "1189:458", "1189:761"),
    ("Bonus3", "1189:459", "1189:461", "1189:462", "1189:763"),
    ("Hist1", "1189:463", "1189:465", "1189:466", "1189:765"),
    ("Hist2", "1189:467", "1189:469", "1189:470", "1189:767"),
]
for name, line, amount, reason, coin in LINES:
    rename.update({line: name, amount: "Amount", reason: "Reason", coin: "Coin"})

p["rename"] = rename
p["keep"] = keep
# the trophy and the tag icon carry a hard drop shadow on a fill-less frame: one picture each (shadow baked in),
# not a Frame with a box UIShadow (fix_plan folds the Art back into one ImageLabel)
p["flatten"] = ["1189:440", "1189:341"]
json.dump(p, open("params.json", "w"), indent=1)
print("params.json:", len(rename), "renames,", len(keep), "keeps,", len(p["skip"]), "skips,", len(p["move"]), "moves")
