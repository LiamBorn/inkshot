# Lobby UI scale pass, round 3 (2026-11-20): INVENTORY card names (I1), the readable-size rule. On top of round 2.
R = "/Users/liamsantos/Roblox Splatoon/reference/lobby_ui_scale_pass/code/"
C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers."
EDITS = [
    {
        "name": "InventoryScreenTabs.r3",
        "path": C + "InventoryController.InventoryScreenTabs",
        "before": R + "InventoryScreenTabs.after.lua",
        "edits": [
            ("-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor\n"
             "-- size (phones, tablets: \"NEON ARCADE CRATE\" lost its last word below the box) drops its trailing CRATE; the card shows\n"
             "-- the crate and the info panel keeps the whole name. Checked again after every build and layout (Binder._fitNames).\n",
             "-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor\n"
             "-- size, or only fits drawn under 11 px tall (phones, tablets: \"NEON ARCADE CRATE\" lost its last word below the box or\n"
             "-- squeezed to 8 pt), drops its trailing CRATE; the card shows the crate and the info panel keeps the whole name.\n"
             "-- Checked again after every build and layout (Binder._fitNames).\n"),
            ("\tif label.AbsoluteSize.X > 1 and not label.TextFits then\n",
             "\tif label.AbsoluteSize.X > 1 and (not label.TextFits or (label.TextBounds.Y > 0 and label.TextBounds.Y < 11)) then\n"),
        ],
    },
]
