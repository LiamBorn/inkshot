# Modular (2026-11-13, the literals audit-gameplay passed on), LobbyController.LobbyView: the loaded map's folder name
# reads Keys.Instances.ActiveMap (one owner; "ActiveMap" today) instead of three copies.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyView"
HUNKS = [
    (
        """local TurnMath = require(script.Parent.TurnMath)""",
        """local TurnMath = require(script.Parent.TurnMath)
-- (2026-11-13, audit Modular) the loaded map's name: Shared.Types.Keys (one owner)
local ACTIVE_MAP: string = (require(game:GetService("ReplicatedStorage").Shared.Types.Keys) :: any).Instances.ActiveMap""",
    ),
    (
        """local function arenaBox(): (CFrame?, Vector3?)
    local map = Workspace:FindFirstChild("ActiveMap")""",
        """local function arenaBox(): (CFrame?, Vector3?)
    local map = Workspace:FindFirstChild(ACTIVE_MAP)""",
    ),
    (
        """        mapRef = Workspace:FindFirstChild("ActiveMap")""",
        """        mapRef = Workspace:FindFirstChild(ACTIVE_MAP)""",
    ),
    (
        """            if Workspace:FindFirstChild("ActiveMap") ~= mapRef then""",
        """            if Workspace:FindFirstChild(ACTIVE_MAP) ~= mapRef then""",
    ),
]
