# Modular (2026-11-13, client_ui_meta#35), EquipController.EquipSender, round 2 (after meta#11): the token buckets read the
# server's own rate limits from Shared.Networking.Remotes (RateLimit { Burst, PerSecond }) instead of hand copies; the
# same numbers today (4 / 1, 5 / 2, 4 / 1).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender"
HUNKS = [
    (
        """EquipSender.Limits = table.freeze({
    RequestSaveLoadout = table.freeze({ Burst = 4, PerSecond = 1 }),
    RequestSelectLoadout = table.freeze({ Burst = 5, PerSecond = 2 }),
    RequestEquipLoadout = table.freeze({ Burst = 4, PerSecond = 1 }), -- (2026-10-14, Equip frame v2)
})""",
        """-- (2026-11-13, audit Modular client_ui_meta#35) the server's own limits: Shared.Networking.Remotes' RateLimit (one owner)
local Remotes = require(game:GetService("ReplicatedStorage").Shared.Networking.Remotes) :: any
EquipSender.Limits = table.freeze({
    RequestSaveLoadout = Remotes.RequestSaveLoadout.RateLimit,
    RequestSelectLoadout = Remotes.RequestSelectLoadout.RateLimit,
    RequestEquipLoadout = Remotes.RequestEquipLoadout.RateLimit, -- (2026-10-14, Equip frame v2)
})""",
    ),
]
