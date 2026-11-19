"""params.json for the Party Invite import (Figma 2292:3354, NewInkShot). Run: python3 make_params.py"""
import json
ROOT = "2292:3354"
cards = ["2292:3645", "2292:3656", "2292:3667", "2292:3678", "2292:3689", "2292:3700", "2292:3711", "2292:3722",
         "2292:3733", "2292:3744", "2292:3755", "2292:3766"]                    # rows 1-4 (row 5 is the cut placeholder)
cut_row = ["2292:3777", "2292:3788", "2292:3799"]
card_dots = ["2292:3647", "2292:3658", "2292:3669", "2292:3680", "2292:3691", "2292:3702", "2292:3713", "2292:3724",
             "2292:3735", "2292:3746", "2292:3757", "2292:3768"]
skip = ["2292:3355", "2320:2",            # Background (preview window) + World (preview only)
        "2292:3598",                      # Board Clip: the squares are rebuilt natively (tiled + UIGradient)
        "2292:3644",                      # List Mask: the binder's ScrollingFrame clips
        "2292:3609", "2292:3625", "2292:3631", "2292:3636"] + card_dots + cut_row   # mask-only "Dots" groups
rename = {
    "2292:3401": "ServerStatus",
    "2292:3603": "YourParty", "2292:3604": "Header", "2292:3605": "Title", "2292:3606": "Divider",
    "2292:3607": "Member1", "2292:3608": "Plate", "2292:3611": "Avatar", "2292:3612": "PlayerName", "2292:3613": "DevicePC",
    "2292:3617": "Username", "2320:17": "OtherDevices", "2320:12": "DeviceConsole", "2320:16": "DevicePhone", "2320:5": "Crown",
    "2292:3618": "EmptySlots", "2292:3619": "Slot2", "2292:3620": "Slot3", "2292:3621": "Slot4",
    "2320:21": "SlotHover", "2320:18": "Plus2", "2320:19": "Plus3", "2320:20": "Plus4",
    "2320:63": "MemberOptions", "2320:56": "MakeLeaderBtn", "2320:59": "RemoveBtn", "2320:62": "LeaveBtn",
    "2292:3622": "TopRow", "2292:3623": "SearchBox", "2292:3624": "Plate", "2292:3627": "Placeholder",
    "2320:53": "SearchFocus", "2320:47": "FocusOutline", "2320:48": "Caret", "2320:52": "ClearBtn",
    "2292:3628": "Tabs", "2292:3629": "AllTab", "2292:3634": "FriendsTab", "2292:3630": "Plate", "2292:3635": "Plate",
    "2292:3633": "Label", "2292:3638": "Label",
    "2292:3639": "CloseBtn", "2292:3640": "Rim", "2292:3641": "Face", "2292:3642": "X",
    "2320:76": "PadGlyphs",
    "2292:3643": "PlayerList",
    "2320:22": "HoverOutline", "2320:40": "InviteStates", "2320:23": "Sent", "2320:28": "Joined", "2320:32": "Declined",
    "2320:36": "NoAnswer", "2320:27": "Timer", "2320:43": "WhereLines", "2320:41": "InMatch", "2320:42": "OnRoblox",
    "2320:46": "PadA", "2320:45": "Glyph",
    "2320:77": "EmptyList",
}
for i, cid in enumerate(cards):
    rename[cid] = f"Card{i + 1}"
scoped = [{"roots": cards, "map": {"Card": "Plate", "Avatar (placeholder · reference crop)": "Avatar", "Display Name": "PlayerName",
                                    "Invite Button": "InviteBtn"}}]
buttons = ["2292:3607", "2292:3619", "2292:3620", "2292:3621", "2292:3629", "2292:3634"]   # Member1, the slots, the tabs
params = {"root": ROOT, "tint": True, "skip": skip, "rename": rename, "scoped": scoped, "buttons": buttons}
json.dump(params, open("params.json", "w"), indent=1, ensure_ascii=False)
print("params.json:", len(skip), "skipped,", len(rename), "renamed")
