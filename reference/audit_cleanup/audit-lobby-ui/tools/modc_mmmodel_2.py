# Modular (2026-11-13, MODULAR.md "Format"), MatchmakingController.MatchmakingModel, round 2: Model.clock delegates to
# Shared.Utilities.Format.clock (the same body); its API stays.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel"
HUNKS = [
    (
        """local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)""",
        """local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Format = require(ReplicatedStorage.Shared.Utilities.Format) :: any -- (2026-11-13, audit Modular) the clock's owner""",
    ),
    (
        """function Model.clock(seconds: number): string
    local total = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", total // 60, total % 60)
end""",
        """function Model.clock(seconds: number): string
    return Format.clock(seconds) -- (audit Modular) Shared.Utilities.Format, the same "m:ss"
end""",
    ),
]
