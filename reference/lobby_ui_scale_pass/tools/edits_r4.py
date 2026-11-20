# Lobby UI scale pass, round 4 (2026-11-20, the user: "Make the console description bigger too"): the Loadout's weapon
# description on a TV, PLAN §6 "the description a step bigger (+2 px)". Run: python3 splice.py edits_r4.py --out ../push_r4.lua
R = "/Users/liamsantos/Roblox Splatoon/reference/"
C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers."
EDITS = [
    {
        "name": "WeaponLoadoutLayout",
        "path": C + "LobbyController.WeaponLoadoutLayout",
        "before": R + "weapon_loadout_plan/build/removal/before/WeaponLoadoutLayout.lua",
        "edits": [
            ("Layout.ConsoleScale = 0.92\n",
             "Layout.ConsoleScale = 0.92\n"
             "-- (2026-11-20, lobby UI scale pass W2; the user: \"Make the console description bigger too\") PLAN §6 \"the description a\n"
             "-- step bigger (+2 px)\" on a TV: the description's box grows by this from its top-left (it is left-aligned, TextScaled),\n"
             "-- so its lines draw 16 px at 1080p (14 before), 11 at 720p, 32 at 4K; it stays inside the title card\n"
             "Layout.ConsoleDescription = Vector2.new(1.06, 1.15)\n"),
            ("\t\t\tif mode == \"Console\" then\n\t\t\t\tboard.Size = UDim2.fromScale(Layout.ConsoleScale, Layout.ConsoleScale)\n\t\t\tend\n",
             "\t\t\tif mode == \"Console\" then\n\t\t\t\tboard.Size = UDim2.fromScale(Layout.ConsoleScale, Layout.ConsoleScale)\n"
             "\t\t\t\tlocal desc = find(board, \"Info.TitleCard.Description\")\n"
             "\t\t\t\tif desc ~= nil then\n"
             "\t\t\t\t\tlocal b = boxOf(desc, true)\n"
             "\t\t\t\t\tlocal g = Layout.ConsoleDescription\n"
             "\t\t\t\t\tput(desc, { x = b.x, y = b.y, w = b.w * g.X, h = b.h * g.Y }) -- restore() puts the authored box back\n"
             "\t\t\t\tend\n"
             "\t\t\tend\n"),
        ],
    },
]
