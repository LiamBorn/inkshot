"""params.json for the Shop v2 raw import: Figma FinalShop 1598:738 (1920 x 2160 since 11-11) ->
StarterGui.UI.Drafts.ShopScreen_PageImport (--board, board = Base Color 1598:739, design height 2160).
- the 'Store Menu' wrapper (1598:981) and the hidden states wrapper (2037:160) are skipped and their children
  promoted to the root (Featured, DailyDeals, CratesBoosts, GemPacks, CoinPacks; GemConfirm, GiftPicker,
  ToastCrate, ToastGift, NotEnough, each imported hidden as in Figma);
- the six corner splats stay separate pictures (keep 1613:47), the two '+' buttons are flattened (one Art each);
- the two Koi skin renders move out of the masked Featured Art group onto the Featured card (their own
  ImageLabels; nothing overlaps them, so the look is unchanged);
- dedupe: identical pictures (the 17 cards share most art) share one sheet slot and one key (planner_dd.js)."""
import json

ROOT = "1598:738"
CARDS = {  # section: (wrapper, header, header panel, cards group, card ids left to right)
    "DailyDeals": ("1598:1017", "1598:1018", "1598:1019", "1598:1022", ["1639:2301", "1639:2324", "1639:2343"]),
    "CratesBoosts": ("1598:1071", "1598:1072", "1598:1073", "1598:1075", ["1639:2387", "1639:2406", "1639:2430"]),
    "GemPacks": ("2020:310", "2019:50", "2019:51", "2020:309", ["2020:38", "2020:83", "2020:130", "2020:185", "2020:239"]),
    "CoinPacks": ("2020:583", "2019:53", "2019:54", "2020:582", ["2020:311", "2020:356", "2020:403", "2020:458", "2020:512"]),
}
STATES = {"2037:83": "GemConfirm", "2037:135": "GiftPicker", "2037:143": "ToastCrate", "2037:156": "ToastGift",
          "2037:159": "NotEnough"}

rename = {
    "1598:739": "BaseColor", "1598:740": "Pattern", "2019:38": "PatternLower",
    "1613:47": "SplatsBehind", "1613:40": "Splat1", "1613:43": "Splat2", "1613:46": "Splat3",
    "2019:41": "Splat4", "2019:44": "Splat5", "2019:47": "Splat6",
    # Featured card
    "1598:982": "Featured", "1598:983": "Border", "1598:984": "Art", "1613:51": "SplatOnBorder",
    "2014:60": "KoiAK", "2014:61": "KoiPistol",
    "1598:987": "FeaturedTag", "1598:988": "Shape",
    "1598:990": "Heading", "1598:991": "Title", "1598:992": "Subtitle",
    "1598:993": "RarityTag", "1598:994": "Tag", "1598:995": "Shape",
    "1598:1004": "Price", "1598:1007": "BuyBtn", "1598:1008": "Face", "1598:1011": "Panel",
    "2025:92": "GiftBtn", "2025:93": "Face", "2025:94": "Icon",
    "1649:38": "OldPrice", "1598:1005": "Label",
    "1598:1013": "Discount", "1598:1014": "Sticker", "1598:1015": "Shape",
    # counters, scroll bar, back
    "1598:1125": "Gems", "1598:1126": "Holder", "1598:1127": "PlusBtn", "1598:1130": "Count", "1598:1131": "Icon",
    "1598:1132": "Coins", "1598:1133": "Holder", "1598:1134": "PlusBtn", "1598:1137": "Count", "1598:1138": "Icon",
    "2037:163": "ScrollBar", "1598:1140": "BackBtn", "1598:1141": "Face",
    # Gem Confirm
    "2037:43": "Tile", "2037:41": "Plate", "2037:42": "Item", "2037:48": "Price", "2037:46": "GemIcon",
    "2037:75": "Odds", "2037:74": "Title",
    "2037:53": "Row1", "2037:58": "Row2", "2037:63": "Row3", "2037:68": "Row4", "2037:73": "Row5",
    "2037:78": "CancelBtn", "2037:76": "Face", "2037:82": "BuyBtn", "2037:79": "Face", "2037:80": "GemIcon",
    # Gift Picker
    "2037:93": "Search", "2037:90": "Box", "2037:91": "Icon",
    "2037:103": "Row1", "2037:113": "Row2", "2037:123": "Row3", "2037:131": "Row4",
    "2037:134": "CancelBtn", "2037:132": "Face",
    # toasts, bubble
    "2037:139": "OpenBtn", "2037:137": "Face", "2037:136": "Icon", "2037:144": "Icon",
    "2037:141": "Line1", "2037:142": "Line2", "2037:154": "Line1", "2037:155": "Line2",
    "2037:157": "Shape",
}
for name, (wrap, header, panel, cards, ids) in CARDS.items():
    rename[wrap] = name
    rename[header] = "Header"
    rename[panel] = "Shape"
    rename[cards] = "Cards"
    for n, cid in enumerate(ids, 1):
        rename[cid] = "Card%d" % n
for sid, name in STATES.items():
    rename[sid] = name

PILE_IDS = ["2020:82", "2020:129", "2020:179", "2020:238", "2020:303", "2020:355", "2020:402", "2020:452", "2020:511", "2020:576"]
PILES = ["Item (gem pile ×%d)" % k for k in (1, 3, 6, 10, 21)] + ["Item (coin pile ×%d)" % k for k in (1, 3, 6, 10, 21)]
card_map = {
    "RaritiesBackground": "Plate", "RaritiesMain": "Main", "Card Texture": "Texture",
    "Item (skin picture)": "Item", "Item": "Item",
    "Subtitle": "Sub", "Buy": "BuyBtn", "Buy/Panel": "Face", "Buy/Gem Icon": "GemIcon",
    "Gift": "GiftBtn", "Gift/Panel": "Face", "Gift Icon": "Icon",
    "Tag EPIC": "Tag", "Tag NEW": "Tag", "Tag POPULAR": "Tag", "Tag BEST VALUE": "Tag",
    "Tag NEW/Tag EPIC": "Inner", "Tag POPULAR/Tag EPIC": "Inner", "Tag BEST VALUE/Tag EPIC": "Inner",
    "Featured/Panel": "Shape", "Featured": "Sticker", "Count Splat": "CountSplat",
}
for p in PILES:
    card_map[p] = "Item"
state_map = {
    "Panel": "Panel", "Subtitle": "Sub", "Dot": "Dot", "Rarity": "Rarity", "Chance": "Percent", "Bar": "Bar",
    "Row": "Bg", "Avatar": "Avatar", "Circle": "Circle", "Initial": "Initial", "Username": "Handle",
    "Gift": "GiftBtn", "Gift/Panel": "Face", "Gift Icon": "Glyph", "Icon (gift)/Panel": "Face",
    "Placeholder": "Placeholder", "Lens": "Lens", "Handle": "Stick", "Bubble": "Shape",
}
scoped = [
    {"roots": [v[3] for v in CARDS.values()], "map": card_map},
    {"roots": list(STATES), "map": state_map},
]
params = {
    "root": ROOT, "tint": True, "dedupe": True,
    # the two patterns (= 11-05's R1, checked: mean |diff| 0.03 / 255) are added in fix_plan.py, not exported again
    "skip": ["1598:981", "2037:160", "1598:740", "2019:38"],
    "move": dict({v[0]: ROOT for v in CARDS.values()}, **{"1598:982": ROOT}, **{k: ROOT for k in STATES},
                 **{"2014:60": "1598:982", "2014:61": "1598:982"}),
    "keep": ["1613:47"],
    # '+' buttons; the ten gem / coin piles (image gems with soft drop shadows: one picture each, a UIShadow would draw
    # boxes); the x5 count splat (a masked splat beside its text: the planner can't keep a mask split)
    "flatten": ["1598:1127", "1598:1134"] + PILE_IDS + ["2013:116"],
    "rename": rename, "scoped": scoped,
}
json.dump(params, open("params.json", "w"), indent=1, ensure_ascii=False)
print("params.json:", len(rename), "renames,", len(params["move"]), "moves")
