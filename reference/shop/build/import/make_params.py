"""params.json for the FinalShop (1598:738) raw import -> StarterGui.UI.Drafts.ShopScreen_Import (--board).
Figma names -> contract-ish names; the 'Store Menu' wrapper is promoted (its 3 sections move to the root);
the corner splats stay 3 pictures (keep); the two '+' buttons are flattened (one Art each).
Hidden SelectedBuy groups are imported hidden (the planner emits hidden children)."""
import json
ROOT = "1598:738"
rename = {
    # splats behind
    "1613:47": "SplatsBehind", "1613:40": "SplatTopLeft", "1613:43": "SplatTopRight", "1613:46": "SplatBottomRight",
    # featured card
    "1598:982": "Featured", "1598:983": "Border", "1598:984": "Art", "1613:51": "SplatOnBorder",
    "1598:987": "FeaturedTag", "1598:988": "Shape",
    "1598:990": "Heading", "1598:991": "Title", "1598:992": "Subtitle",
    "1598:993": "RarityTag", "1598:994": "Tag", "1598:995": "Shape",
    "1598:1004": "Price", "1598:1007": "BuyBtn", "1598:1008": "Face", "1598:1011": "Panel",
    "1649:38": "OldPrice", "1598:1005": "Label",
    "1598:1013": "Discount", "1598:1014": "Sticker", "1598:1015": "Shape",
    # daily deals / currency packs
    "1598:1017": "DailyDeals", "1598:1018": "Header", "1598:1019": "Shape", "1598:1022": "Cards",
    "1639:2301": "Card1", "1639:2324": "Card2", "1639:2343": "Card3",
    "1598:1071": "CurrencyPacks", "1598:1072": "Header", "1598:1073": "Shape", "1598:1075": "Cards",
    "1639:2387": "Card1", "1639:2406": "Card2", "1639:2430": "Card3",
    # counters, back
    "1598:1125": "Gems", "1598:1126": "Holder", "1598:1127": "PlusBtn", "1598:1130": "Count", "1598:1131": "Icon",
    "1598:1132": "Coins", "1598:1133": "Holder", "1598:1134": "PlusBtn", "1598:1137": "Count", "1598:1138": "Icon",
    "1598:1140": "BackBtn", "1598:1141": "Face",
}
scoped = [{"roots": ["1598:1022", "1598:1075"], "map": {
    "Rectangle 10894": "Plate", "Rectangle 10895": "Art", "Item (Sandino Beanie)": "Item", "Subtitle": "Sub",
    "Buy": "BuyBtn", "Buy/Panel": "Face",
    "Tag EPIC": "Tag", "Tag NEW": "Tag", "Tag POPULAR": "Tag", "Tag BEST VALUE": "Tag",
    "Tag NEW/Tag EPIC": "Inner", "Tag POPULAR/Tag EPIC": "Inner", "Tag BEST VALUE/Tag EPIC": "Inner",
    "Featured/Panel": "Shape", "Featured": "Sticker",
}}]
params = {
    "root": ROOT, "tint": True,
    "skip": ["1598:981"],
    "move": {"1598:982": ROOT, "1598:1017": ROOT, "1598:1071": ROOT},
    "keep": ["1613:47"],
    "flatten": ["1598:1127", "1598:1134"],
    "rename": rename, "scoped": scoped,
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json:", len(rename), "renames")
