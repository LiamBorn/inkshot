"""params.json for the LobbyHUDNewPolished import (Figma 1256:83 + the page-level Leaderboard 1443:69 and TopBar
1522:1791), 2026-11-02, lhp-import (reference/lobby_hud_polished/build/CONTRACT.md).
- Left out: the frame's Background (mock baseplate, 1256:84) and the Matching Bar (1528:1946: lhp-matchbar imports it).
- Hotbar = Group 522, flattened: Bar + Halftone + Grain + Bar Edge become ONE picture (renamed Plate in fix_plan.py);
  the five tab frames stay their own parts (they hold texts). The lit splat ([Glow] / [Shadow] / [Holder]) stays in
  LoadoutBtn as drawn; the template moves it to Hotbar.Light with white art.
- SpawnBtn = Group 440; its jelly (Group 368) is kept split (Bubble1-6, Body, Rim, Shade, Swirls, Shine) and the
  "SPAWN" text moves up to the button as Title.
- Party = the two AudioCategory squares (Me with the headshot, InviteBtn with the +); Me is kept split.
- Currency = Coins / Gems; each "More [BT]" becomes AddBtn (its tile picture is folded into the button in fix_plan).
- Status = Server Status (Montserrat ExtraBold texts + the pin).
- Players = the Leaderboard overlay: Row 6 = Header (Bar, Title, Trophy: the "Wins [Holder]" wrapper is skipped and
  its icon moved up), Row 1-5 = Slot1-5 (Bar, PlayerName, Wins), the arrow.
- TopBar = the TopBar overlay: Pill, SettingsBtn, CloseBtn (the "X"), NewsBtn, DailyRewardsBtn, CodesBtn,
  PlaytimeRewardsBtn (each Hover circle + Icon) and ONE shared Tip (the visible "Settings" name pill, moved up to the
  bar). The five hidden per-button name pills are skipped.
"""
import json

TABS = [  # button, icon, label, check, glyph, counter
    ("1256:377", "1256:378", "1256:379", "1258:394", "1258:395", "1258:397", "LoadoutBtn"),
    ("1256:380", "1256:381", "1256:382", "1258:399", "1258:400", "1258:402", "InventoryBtn"),
    ("1256:383", "1256:384", "1256:385", "1258:404", "1258:405", "1258:407", "ShopBtn"),
    ("1256:386", "1256:387", "1256:388", "1258:409", "1258:410", "1258:412", "GamemodesBtn"),
    ("1256:389", "1256:390", "1256:391", "1258:414", "1258:415", "1258:417", "PassBtn"),
]
ROWS = [  # row group, bar, player name text, wins text, Studio name
    ("1443:70", "1443:71", "1443:73", "1443:72", "Slot1"),
    ("1443:80", "1443:81", "1443:82", "1443:83", "Slot2"),
    ("1443:84", "1443:85", "1443:86", "1443:96", "Slot3"),
    ("1443:87", "1443:88", "1443:89", "1443:98", "Slot4"),
    ("1443:90", "1443:91", "1443:92", "1443:100", "Slot5"),
]
TOP = [  # button group, hover circle, icon (None = the X text), hidden name pill (skipped), Studio name
    ("1522:1799", "1522:1798", "1522:1800", None, "SettingsBtn"),
    ("1522:1852", "1522:1853", None, "1522:1855", "CloseBtn"),
    ("1522:1816", "1522:1817", "1522:1823", "1522:1819", "NewsBtn"),
    ("1522:1825", "1522:1826", "1522:1850", "1522:1827", "DailyRewardsBtn"),
    ("1522:1832", "1522:1833", "1522:1848", "1522:1834", "CodesBtn"),
    ("1522:1839", "1522:1840", "1522:1846", "1522:1841", "PlaytimeRewardsBtn"),
]

rename = {
    # Hotbar + the lit splat (inside LoadoutBtn as drawn)
    "1256:393": "Hotbar",
    "1456:220": "Glow", "1456:221": "Shadow", "1456:222": "Holder",
    # SPAWN
    "1256:273": "SpawnBtn", "1256:274": "Blob", "1256:299": "Body", "1256:300": "Rim", "1256:317": "Title",
    # Party
    "1510:1357": "Me", "1510:1358": "Panel", "1510:1366": "Headshot",
    "1510:1363": "InviteBtn", "1510:1364": "Panel", "1510:1365": "Plus",
    # Currency
    "1456:202": "Coins", "1456:203": "Holder", "1456:204": "AddBtn", "1456:205": "Tile", "1456:206": "Icon",
    "1456:207": "Counter", "1456:208": "Icon",
    "1456:195": "Gems", "1456:196": "Holder", "1456:197": "AddBtn", "1456:198": "Tile", "1456:199": "Icon",
    "1456:200": "Counter", "1456:201": "Icon",
    # Status
    "1456:210": "Status", "1456:211": "Region", "1456:212": "Pin", "1456:216": "Ping", "1456:217": "Fps",
    "1456:218": "Version",
    # Players
    "1443:69": "Players", "1443:74": "Header", "1443:75": "Bar", "1443:76": "Title", "1443:79": "Trophy",
    "1443:93": "Arrow",
    # TopBar
    "1522:1791": "TopBar", "1522:1792": "Pill",
    "1522:1808": "Tip", "1522:1809": "Pill", "1522:1814": "Label", "1522:1810": "Pointer",
    "1522:1859": "Label",
}
for btn, icon, label, check, glyph, counter, name in TABS:
    rename.update({btn: name, icon: "Icon", label: "Title", check: "Badge", glyph: "Dot", counter: "Count"})
for row, bar, pname, wins, name in ROWS:
    rename.update({row: name, bar: "Bar", pname: "PlayerName", wins: "Wins"})
for grp, hover, icon, tip, name in TOP:
    rename.update({grp: name, hover: "Hover"})
    if icon:
        rename[icon] = "Icon"

skip = [
    "1256:84",    # Background (the mock baseplate picture)
    "1528:1946",  # Matching Bar (lhp-matchbar's import)
    "1443:77",    # Players header's "Wins [Holder]" wrapper (its trophy is moved up; its own [Holder] is hidden)
] + [tip for _, _, _, tip, _ in TOP if tip]

params = {
    "root": "1256:83",
    "extra": ["1443:69", "1522:1791"],
    "skip": skip,
    "tint": True,
    "flatten": ["1256:393"],
    "keep": ["1256:274", "1510:1357"],
    "rename": rename,
    "move": {
        "1256:317": "1256:273",    # "SPAWN" up to the button (Title)
        "1443:79": "1443:74",      # the trophy up to the players header
        "1522:1808": "1522:1791",  # the visible name pill up to the top bar: one shared Tip
    },
    "groups": [
        {"name": "Party", "members": ["1510:1357", "1510:1363"]},
        {"name": "Currency", "members": ["1456:202", "1456:195"]},
    ],
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json written:", len(rename), "renames,", len(skip), "skips")
