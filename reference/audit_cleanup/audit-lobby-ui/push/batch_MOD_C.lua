local out = {}
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner", 3616477660, 35711, {
	{ "local function clock(seconds: number): string\n\tlocal total = math.max(0, math.floor(seconds))\n\treturn string.format(\"%d:%02d\", total // 60, total % 60)\nend", "-- (2026-11-13, audit Modular) the \"m:ss\" clock's one owner: Shared.Utilities.Format.clock (the same output)\nlocal formatClock = (require(game:GetService(\"ReplicatedStorage\").Shared.Utilities.Format) :: any).clock\nlocal function clock(seconds: number): string\n\treturn formatClock(seconds)\nend" }
}, 519619349, 35848))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner.MatchingBar", 2272300200, 54694, {
	{ "local function clock(seconds: number): string\n\tlocal total = math.max(0, math.floor(seconds))\n\treturn string.format(\"%d:%02d\", total // 60, total % 60)\nend", "-- (2026-11-13, audit Modular) the \"m:ss\" clock's one owner: Shared.Utilities.Format.clock (the same output)\nlocal formatClock = (require(game:GetService(\"ReplicatedStorage\").Shared.Utilities.Format) :: any).clock\nlocal function clock(seconds: number): string\n\treturn formatClock(seconds)\nend" }
}, 2533874687, 54831))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel", 1815290092, 30163, {
	{ "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)", "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)\nlocal Format = require(ReplicatedStorage.Shared.Utilities.Format) :: any -- (2026-11-13, audit Modular) the clock's owner" },
	{ "function Model.clock(seconds: number): string\n\tlocal total = math.max(0, math.floor(seconds))\n\treturn string.format(\"%d:%02d\", total // 60, total % 60)\nend", "function Model.clock(seconds: number): string\n\treturn Format.clock(seconds) -- (audit Modular) Shared.Utilities.Format, the same \"m:ss\"\nend" }
}, 4083142430, 30269))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyView", 2274345734, 22644, {
	{ "local TurnMath = require(script.Parent.TurnMath)", "local TurnMath = require(script.Parent.TurnMath)\n-- (2026-11-13, audit Modular) the loaded map's name: Shared.Types.Keys (one owner)\nlocal ACTIVE_MAP: string = (require(game:GetService(\"ReplicatedStorage\").Shared.Types.Keys) :: any).Instances.ActiveMap" },
	{ "local function arenaBox(): (CFrame?, Vector3?)\n\tlocal map = Workspace:FindFirstChild(\"ActiveMap\")", "local function arenaBox(): (CFrame?, Vector3?)\n\tlocal map = Workspace:FindFirstChild(ACTIVE_MAP)" },
	{ "\t\tmapRef = Workspace:FindFirstChild(\"ActiveMap\")", "\t\tmapRef = Workspace:FindFirstChild(ACTIVE_MAP)" },
	{ "\t\t\tif Workspace:FindFirstChild(\"ActiveMap\") ~= mapRef then", "\t\t\tif Workspace:FindFirstChild(ACTIVE_MAP) ~= mapRef then" }
}, 1491552757, 22845))
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController", 644555213, 66309, {
	{ "\tlocal folder = ReplicatedStorage:FindFirstChild(\"Combatants\")", "\tlocal folder = ReplicatedStorage:FindFirstChild((Keys :: any).Instances.CombatantsFolder) -- (2026-11-13, audit Modular)" }
}, 926390376, 66368))
return table.concat(out, "\n")
