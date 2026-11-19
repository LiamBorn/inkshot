"""params.json for the reworked FInalInventory import (Figma 1606:1144 on InkShot), 2026-11-11, inv2-import
(reference/final_inventory_v2/build/CONTRACT.md §2 / §3 / §7). Board = the group (its Base Color 1606:1145 is the
1920 x 1080 board at the group's corner). Built with --board into StarterGui.UI.Drafts.InventoryScreen_PagesImport.

- Background = Base Color (native #FF5C5C) + Pattern (mask image over black: one picture); post_build moves it from the
  Board to the Screen so it covers any aspect (as the 11-04 import).
- Wells = Empty Slots 1987:46, kept split: Well1..Well15 (black 16 %, white pictures tinted black).
- Grid = Item Cards Row 1 / 2 / 3 (Row1..Row3). Every card is an ImageButton (Card1..Card15 by slot, left to right, top
  to bottom; the hidden spares SpareRare / SpareEpic stay hidden where they are; the hidden Selected look moves into
  Row1 as SelectedCard, on the Koi slot where it sits). Each card is FLATTENED: its art (plate, face + shadow, Shade,
  sunburst, checker, corner accent, sparkles) = ONE picture `Art` (fix_plan swaps it for the rarity's 2x body export of
  the plan, reused by the runtime template); Item (moved into the card so it stays its own part), ItemName, Subtitle,
  Count (flattened: the masked green splat = Art + the "xN" Label).
- Popup = CrateOpening 1633:1803 (hidden): Box, CloseBtn (flattened red X splat + X), Art (crate picture), Owned, Title,
  Desc (hidden: Bg + Label), Open1..Open3 (flat Buy: Art + Label), the hidden selected states Open1Selected..Open3Selected
  (Art, Texture, Label, Splat), and SkinState (hidden 2001:340: InspectBtn, PreviewBtn (hidden), EquipBtn, EquippedBtn
  (hidden), Rarity, Gun). Left out: 2004:38, the CONTENTS button + its selected state the user removed (parked hidden).
- Pager = 1972:98 (35 %): PrevBtn (the 180-degree turned "Next Button" 1972:105), Count (Pill + Label), NextBtn.
- PagerSplats = the hidden click splats 2001:349: PrevSplat, NextSplat.
- Empty = the hidden "Empty (state)": Sub + ShopBtn (Art + Label). No title (removed by the user 11-11).
- Left = BACK (BackBtn: Art + Label); Right = Coins / Gems (Holder, PlusBtn { Art, Plus }, Amount, Icon).
- Left out: the Roblox top bar mock 1620:1444 (Roblox draws its own).
"""
import json

# card group, Studio name, row id, item, name text, subtitle text, count splat group, count text
CARDS = [
    ("1967:38", "Card1", "1620:1634", "1620:1525", "1620:1526", "1620:1521", "1620:1528"),
    ("1967:69", "Card2", "1620:1632", "1620:1535", "1620:1536", "1620:1530", "1620:1533"),
    ("1967:100", "Card3", "1620:1630", "1620:1541", "1620:1542", "1620:1550", "1620:1553"),
    ("1967:131", "Card4", "1620:1628", "1620:1544", "1620:1545", "1620:1555", "1620:1558"),
    ("1967:168", "Card5", "1620:1626", "1620:1547", "1620:1548", "1620:1560", "1620:1563"),
    ("1967:199", "Card6", "1620:1620", "1620:1574", "1620:1575", "1620:1570", "1620:1573"),
    ("1967:230", "Card7", "1620:1618", "1620:1584", "1620:1585", "1620:1580", "1620:1583"),
    ("2001:38", "Card8", "2001:66", "2001:67", "2001:68", "2001:69", "2001:72"),
    ("2001:73", "Card9", "2001:101", "2001:102", "2001:103", "2001:104", "2001:107"),
    ("2001:108", "Card10", "2001:136", "2001:137", "2001:138", "2001:139", "2001:142"),
    ("2001:143", "Card11", "2001:171", "2001:172", "2001:173", "2001:174", "2001:177"),
    ("2001:178", "Card12", "2001:206", "2001:207", "2001:208", "2001:209", "2001:212"),
    ("2001:213", "Card13", "2001:241", "2001:242", "2001:243", "2001:244", "2001:247"),
    ("2001:248", "Card14", "2001:276", "2001:277", "2001:278", "2001:279", "2001:282"),
    ("2001:283", "Card15", "2001:311", "2001:312", "2001:313", "2001:314", "2001:317"),
    ("1967:261", "SpareRare", "1620:1616", "1620:1590", "1620:1591", "1620:1592", "1620:1595"),
    ("1967:292", "SpareEpic", "1620:1622", "1620:1600", "1620:1601", "1620:1602", "1620:1605"),
    ("1967:323", "SelectedCard", "1620:1624", "1620:1610", "1620:1611", "1620:1612", "1620:1615"),
]
SELECTED = [  # hidden BuySelected group, panel, texture group, label, splat group, Studio name
    ("1633:1834", "1633:1835", "1637:57", "1633:1836", "1633:1840", "Open1Selected"),
    ("1633:1860", "1633:1861", "1637:60", "1633:1862", "1633:1863", "Open2Selected"),
    ("1633:1881", "1633:1882", "1637:63", "1633:1883", "1633:1884", "Open3Selected"),
]
FLAT_BUY = [("1633:1837", "1633:1838", "1633:1839", "Open1"), ("1633:1866", "1633:1867", "1633:1868", "Open2"),
            ("1633:1878", "1633:1879", "1633:1880", "Open3")]
WELLS = ["2001:325", "2001:324", "2001:323", "2001:322", "2001:321", "2001:320", "2001:319", "1987:38", "1987:39",
         "1987:40", "1987:41", "1987:42", "1987:43", "1987:44", "1987:45"]   # Empty Slot 1..15

rename = {
    "1606:1145": "BaseColor", "1606:1146": "Pattern",
    "1987:46": "Wells",
    "1606:1300": "Coins", "1606:1301": "Holder", "1606:1302": "PlusBtn", "1606:1303": "Art", "1606:1304": "Plus",
    "1606:1305": "Amount", "1606:1306": "Icon",
    "1606:1293": "Gems", "1606:1294": "Holder", "1606:1295": "PlusBtn", "1606:1296": "Art", "1606:1297": "Plus",
    "1606:1298": "Amount", "1606:1299": "Icon",
    "1606:1307": "BackBtn", "1606:1308": "Art", "1606:1309": "Label",
    "1620:1499": "Row1", "1620:1565": "Row2", "2001:318": "Row3",
    "1633:1803": "Popup", "1633:1804": "Box", "1633:1811": "CloseBtn", "1633:1814": "X", "1633:1819": "Art",
    "1633:1817": "Owned", "1633:1816": "Title",
    "1643:43": "Desc", "1643:41": "Bg", "1643:42": "Label",
    "2001:340": "SkinState", "2001:326": "InspectBtn", "2001:327": "Art", "2001:328": "Label",
    "2001:329": "PreviewBtn", "2001:330": "Art", "2001:331": "Label",
    "2001:332": "EquipBtn", "2001:333": "Art", "2001:334": "Label",
    "2001:335": "EquippedBtn", "2001:336": "Art", "2001:337": "Label",
    "2001:338": "Rarity", "2001:339": "Gun",
    "1972:98": "Pager", "1972:99": "Count", "1972:100": "Pill", "1972:101": "Label",
    "1972:102": "NextBtn", "1972:103": "Box", "1972:104": "Label",
    "1972:105": "PrevBtn", "1972:106": "Box", "1972:107": "Label",
    "2001:349": "PagerSplats", "2001:341": "PrevSplat", "2001:345": "NextSplat",
    "1643:49": "Empty", "1643:45": "Sub", "1643:48": "ShopBtn", "1643:46": "Art", "1643:47": "Label",
}
for n, w in enumerate(WELLS, 1):
    rename[w] = "Well%d" % n
buttons, flatten, move = [], [], {}
for card, name, item, nm, sub, cnt, cnt_t in CARDS:
    rename.update({card: name, item: "Item", nm: "ItemName", sub: "Subtitle", cnt: "Count", cnt_t: "Label"})
    buttons.append(card)
    flatten += [card, cnt]
    move[item] = card              # the item picture stays its own part on top of the flattened card art
move["1967:323"] = "1620:1499"    # the hidden Selected look sits on Row 1's Koi slot: keep it in Row1
for grp, panel, tex, label, splat, name in SELECTED:
    rename.update({grp: name, panel: "Art", tex: "Texture", label: "Label", splat: "Splat"})
for grp, panel, label, name in FLAT_BUY:
    rename.update({grp: name, panel: "Art", label: "Label"})
    buttons.append(grp)
flatten.append("1633:1811")        # the X: its masked red splat = one Art picture, the "X" stays a label

p = {
    "root": "1606:1144",
    "tint": True,
    "from": 1, "to": 60,
    "skip": ["1620:1444", "2004:38"],   # the Roblox top bar mock; the CONTENTS button the user removed (parked hidden)
    "rename": rename,
    "buttons": buttons,
    "flatten": flatten,
    "move": move,
    "keep": ["1987:46", "2001:349"],   # Empty Slots: one well per slot; the pager click splats: one each
    "groups": [
        {"name": "Background", "members": ["1606:1145", "1606:1146"]},
        {"name": "Grid", "members": ["1620:1499", "1620:1565", "2001:318"]},
        {"name": "Left", "members": ["1606:1307"]},
        {"name": "Right", "members": ["1606:1300", "1606:1293"]},
    ],
}
json.dump(p, open("params.json", "w"), indent=1)
print("params.json: %d renames, %d buttons, %d flatten, %d moves" % (len(rename), len(buttons), len(flatten), len(move)))
