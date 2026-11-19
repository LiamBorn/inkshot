# Modular (2026-11-13, MODULAR.md "Format": audit-gameplay's Shared.Utilities.Format), MatchmakingController.Banner.MatchingBar: the
# "m:ss" clock delegates to Format.clock (the same body: max(0, floor(s)), "%d:%02d").
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner.MatchingBar"
HUNKS = [
    (
        """local function clock(seconds: number): string
    local total = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", total // 60, total % 60)
end""",
        """-- (2026-11-13, audit Modular) the "m:ss" clock's one owner: Shared.Utilities.Format.clock (the same output)
local formatClock = (require(game:GetService("ReplicatedStorage").Shared.Utilities.Format) :: any).clock
local function clock(seconds: number): string
    return formatClock(seconds)
end""",
    ),
]
