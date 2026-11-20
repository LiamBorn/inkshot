# Lobby UI scale pass, round 5 (2026-11-20, the user: "Make the CONTENTS label bigger on phones too"): the INVENTORY's
# CONTENTS pill words on a phone. On top of round 3. Run: python3 splice.py edits_r5.py --out ../push_r5.lua
R = "/Users/liamsantos/Roblox Splatoon/reference/lobby_ui_scale_pass/code/"
C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers."
EDITS = [
    {
        "name": "InventoryScreenTabs.r5",
        "path": C + "InventoryController.InventoryScreenTabs",
        "before": R + "InventoryScreenTabs.r3.after.lua",
        "edits": [
            ("\tlocal R = self.R\n\t-- the grid window (phone: taller)\n",
             "\tlocal R = self.R\n"
             "\t-- (2026-11-20, lobby UI scale pass I2; the user: \"Make the CONTENTS label bigger on phones too\") on a phone the\n"
             "\t-- CONTENTS pill's words grow 22 -> 27 board px (8.3 pt -> 10.2 on an iPhone SE, 9.1 -> 11.2 on an iPhone 15); the\n"
             "\t-- pill keeps its size (its UIScale is the hover / press motion's) and the words still fit it. Bases kept in a table:\n"
             "\t-- UiScale reads Base* attributes.\n"
             "\tdo\n"
             "\t\tlocal k = if mode == \"Phone\" then 27 / 22 else 1\n"
             "\t\tself._contentsBase = self._contentsBase or {}\n"
             "\t\tfor _, name in { \"Label\", \"LabelShadow\" } do\n"
             "\t\t\tlocal l = find(R.contents, name)\n"
             "\t\t\tif l ~= nil and l:IsA(\"TextLabel\") then\n"
             "\t\t\t\tlocal base = self._contentsBase[name] or l.TextSize\n"
             "\t\t\t\tself._contentsBase[name] = base\n"
             "\t\t\t\tl.TextSize = math.floor(base * k + 0.5)\n"
             "\t\t\tend\n"
             "\t\tend\n"
             "\tend\n"
             "\t-- the grid window (phone: taller)\n"),
        ],
    },
]
