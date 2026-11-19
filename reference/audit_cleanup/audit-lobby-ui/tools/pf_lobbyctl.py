# Round 4 (2026-11-13) perf pass, step 2 (look and behaviour identical): see the comments in the hunks.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController'
HUNKS = [
    ('local function step(dt: number)\n\tlocal now = os.clock()\n', "-- (2026-11-13, round 4 perf, audit client_ui_lobby#29) the settings-menu check is one function made once (it was a new\n-- closure every frame); a field, not a local (this chunk is near Luau's 200 locals)\nfunction LobbyController._menuOpen(): boolean\n\treturn UIController:IsMenuOpen()\nend\n\nlocal function step(dt: number)\n\tlocal now = os.clock()\n"),
    ('\t-- settings panel open / closed (it can also close itself: BACK)\n\tlocal ok, open = pcall(function(): boolean\n\t\treturn UIController:IsMenuOpen()\n\tend)\n', '\t-- settings panel open / closed (it can also close itself: BACK)\n\tlocal ok, open = pcall(LobbyController._menuOpen)\n'),
]
