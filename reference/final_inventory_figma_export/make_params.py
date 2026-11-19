"""params.json for the FInalInventory import (Figma 1606:1144 on InkShot), 2026-11-04, inv-import
(reference/final_inventory/build/CONTRACT.md §2 / §3). Board = the group itself (its Base Color rect 1606:1145 is the
1920 x 1080 board at the group's corner, plan D24).

- Background = Base Color (native Frame #FF5C5C) + Pattern (the mask image over black: one picture); post_build moves
  it from the Board to the Screen (Crop, ZIndex 0) so it covers any aspect.
- Left out: the Roblox top bar mock (1620:1444, Roblox draws its own).
- SplatsBehind kept split: TopRight / BottomRight / BottomLeft, one picture each (mask + green Ink).
- Grid = Group 539 / 540 (Row1 / Row2) with Card1..Card10 as ImageButtons; cards 8-10 stay hidden as in Figma.
  Each card: Plate, Face (its 0,2,r6 shadow baked), Shade, Texture (card 2 + the hidden Selected card only), Count
  (flattened: the masked green splat = Art + the "xN" Label), ItemName, Subtitle, Art (the item picture).
- Popup = CrateOpening: Box, CloseBtn (flattened red X splat + its "X"), Art, Owned ("x7"), Title ("Koi Crate"),
  ContentsBtn (Art + Label), Desc (hidden consumable state: Bg + Label), Open1..Open3 (the flat Buy buttons: Art +
  Label), and the hidden selected states as drawn: ContentsSelected, Open1Selected..Open3Selected (Art, Texture,
  Splat, Label).
- Left = BACK (BackBtn: Art + Label); Right = Coins / Gems (Holder, PlusBtn { Art, Plus }, Amount, Icon).
- Empty = the hidden "Empty (state)": Title, Sub, ShopBtn (Art + Label).
"""
import json

CARDS = [  # card group, plate, face, shade, texture group or None, count splat group, count text, name, subtitle, item
    ("1620:1439", "1620:1440", "1620:1441", "1620:1442", None, "1620:1521", "1620:1528", "1620:1525", "1620:1526", "1620:1634"),
    ("1620:1459", "1620:1460", "1620:1461", "1620:1462", "1643:38", "1620:1530", "1620:1533", "1620:1535", "1620:1536", "1620:1632"),
    ("1620:1463", "1620:1464", "1620:1465", "1620:1466", None, "1620:1550", "1620:1553", "1620:1541", "1620:1542", "1620:1630"),
    ("1620:1467", "1620:1468", "1620:1469", "1620:1470", None, "1620:1555", "1620:1558", "1620:1544", "1620:1545", "1620:1628"),
    ("1620:1471", "1620:1472", "1620:1473", "1620:1474", None, "1620:1560", "1620:1563", "1620:1547", "1620:1548", "1620:1626"),
    ("1620:1566", "1620:1567", "1620:1568", "1620:1569", None, "1620:1570", "1620:1573", "1620:1574", "1620:1575", "1620:1620"),
    ("1620:1576", "1620:1577", "1620:1578", "1620:1579", None, "1620:1580", "1620:1583", "1620:1584", "1620:1585", "1620:1618"),
    ("1620:1586", "1620:1587", "1620:1588", "1620:1589", None, "1620:1592", "1620:1595", "1620:1590", "1620:1591", "1620:1616"),
    ("1620:1596", "1620:1597", "1620:1598", "1620:1599", None, "1620:1602", "1620:1605", "1620:1600", "1620:1601", "1620:1622"),
    ("1620:1606", "1620:1607", "1620:1608", "1620:1609", "1637:54", "1620:1612", "1620:1615", "1620:1610", "1620:1611", "1620:1624"),
]
SELECTED = [  # hidden selected state group, panel, texture group, label, splat group, Studio name
    ("1633:1824", "1633:1825", "1633:1826", "1633:1832", "1633:1829", "ContentsSelected"),
    ("1633:1834", "1633:1835", "1637:57", "1633:1836", "1633:1840", "Open1Selected"),
    ("1633:1860", "1633:1861", "1637:60", "1633:1862", "1633:1863", "Open2Selected"),
    ("1633:1881", "1633:1882", "1637:63", "1633:1883", "1633:1884", "Open3Selected"),
]
FLAT_BUY = [("1633:1837", "1633:1838", "1633:1839", "Open1"), ("1633:1866", "1633:1867", "1633:1868", "Open2"),
            ("1633:1878", "1633:1879", "1633:1880", "Open3")]

rename = {
    "1606:1145": "BaseColor", "1606:1146": "Pattern",
    "1637:47": "SplatsBehind", "1637:40": "TopRight", "1637:43": "BottomRight", "1637:46": "BottomLeft",
    "1606:1300": "Coins", "1606:1301": "Holder", "1606:1302": "PlusBtn", "1606:1303": "Art", "1606:1304": "Plus",
    "1606:1305": "Amount", "1606:1306": "Icon",
    "1606:1293": "Gems", "1606:1294": "Holder", "1606:1295": "PlusBtn", "1606:1296": "Art", "1606:1297": "Plus",
    "1606:1298": "Amount", "1606:1299": "Icon",
    "1606:1307": "BackBtn", "1606:1308": "Art", "1606:1309": "Label",
    "1620:1499": "Row1", "1620:1565": "Row2",
    "1633:1803": "Popup", "1633:1804": "Box", "1633:1811": "CloseBtn", "1633:1814": "X", "1633:1819": "Art",
    "1633:1817": "Owned", "1633:1816": "Title",
    "1633:1821": "ContentsBtn", "1633:1822": "Art", "1633:1823": "Label",
    "1643:43": "Desc", "1643:41": "Bg", "1643:42": "Label",
    "1643:49": "Empty", "1643:44": "Title", "1643:45": "Sub", "1643:48": "ShopBtn", "1643:46": "Art", "1643:47": "Label",
}
buttons, flatten = [], []
for i, (card, plate, face, shade, tex, cnt, cnt_t, nm, sub, item) in enumerate(CARDS):
    rename.update({card: "Card%d" % (i + 1), plate: "Plate", face: "Face", shade: "Shade", cnt: "Count",
                   cnt_t: "Label", nm: "ItemName", sub: "Subtitle", item: "Art"})
    if tex:
        rename[tex] = "Texture"
    buttons.append(card)
    flatten.append(cnt)
for grp, panel, tex, label, splat, name in SELECTED:
    rename.update({grp: name, panel: "Art", tex: "Texture", label: "Label", splat: "Splat"})
for grp, panel, label, name in FLAT_BUY:
    rename.update({grp: name, panel: "Art", label: "Label"})
    buttons.append(grp)
flatten.append("1633:1811")   # the X: its masked red splat = one Art picture, the "X" stays a label

p = {
    "root": "1606:1144",
    "tint": True,
    "from": 1, "to": 60,
    "skip": ["1620:1444"],     # Roblox Topbar (Core UI): a mock of what Roblox draws itself
    "rename": rename,
    "buttons": buttons,
    "flatten": flatten,
    "keep": ["1637:47"],       # Splats Behind: each splat its own picture
    "groups": [
        {"name": "Background", "members": ["1606:1145", "1606:1146"]},
        {"name": "Grid", "members": ["1620:1499", "1620:1565"]},
        {"name": "Left", "members": ["1606:1307"]},
        {"name": "Right", "members": ["1606:1300", "1606:1293"]},
    ],
}
json.dump(p, open("params.json", "w"), indent=1)
print("params.json: %d renames, %d buttons, %d flatten" % (len(rename), len(buttons), len(flatten)))
