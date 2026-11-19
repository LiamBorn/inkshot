# Round 4 (2026-11-13) perf pass, step 2 (look and behaviour identical): see the comments in the hunks.
PATH = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController'
HUNKS = [
    ('local function powersOn(): number\n\tlocal p = localPlayer()\n\tif p == nil then\n\t\treturn 0\n\tend\n\tlocal n = 0\n', "-- (2026-11-13, round 4 perf, audit client_ui_meta#13 / #28) the count depends only on the player's attributes: it is kept\n-- until one changes (AttributeChanged) instead of ~15 GetAttribute calls every Heartbeat\nlocal powersPlayer: Player? = nil\nlocal powersCount: number? = nil\nlocal function powersOn(): number\n\tlocal p = localPlayer()\n\tif p == nil then\n\t\treturn 0\n\tend\n\tif p ~= powersPlayer then\n\t\tpowersPlayer = p\n\t\tpowersCount = nil\n\t\tp.AttributeChanged:Connect(function()\n\t\t\tpowersCount = nil\n\t\tend)\n\tend\n\tif powersCount ~= nil then\n\t\treturn powersCount\n\tend\n\tlocal n = 0\n"),
    ('\tif p:GetAttribute("AdminWeapon") ~= nil then\n\t\tn += 1\n\tend\n\treturn n\nend\n', '\tif p:GetAttribute("AdminWeapon") ~= nil then\n\t\tn += 1\n\tend\n\tpowersCount = n\n\treturn n\nend\n'),
]
