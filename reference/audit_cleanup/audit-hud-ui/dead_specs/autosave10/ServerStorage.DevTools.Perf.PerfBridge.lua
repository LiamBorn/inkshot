--!strict
--[[
	PerfBridge — the server DevBridge "Perf" command (Studio only; Chat 25):

		local bridge = game:GetService("ServerScriptService").Server.DevBridge
		bridge:Invoke("Perf", { Command = "Stress", Seconds = 30, Warmup = 6, Loadout = "Mixed" })  -- async
		bridge:Invoke("Perf", { Command = "Status" })   -- { State, RunId, Label, Text, Error }
		bridge:Invoke("Perf", { Command = "Stop" })
		bridge:Invoke("Perf", { Command = "Capture", Seconds = 10, Label = "Idle" })  -- blocking server capture

	"Stress" runs DevTools/Perf/StressScenario (bots-only Turf War on SpecArena, NoRewards, the Studio
	player watches); the server table lands in Status().Text and the console, the client table in the
	client console (DiagnosticsController) and in its DevBridge ("Last").

	Chat 37 (wave H rounds at the rotation fill: 16 combatants then, 10 since the 5 v 5 decision):
		bridge:Invoke("Perf", { Command = "Round", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch" })
			-- a NoRewards rotation round with the Studio player deployed (DevTools/Perf/RoundScenario)
		bridge:Invoke("Perf", { Command = "RoundStop" })  -- clears the rotation test overrides
		bridge:Invoke("Perf", { Command = "Soak", Seconds = 600 })  -- async per-bot progress + captures (SoakProbe)
		bridge:Invoke("Perf", { Command = "SoakStatus" }) / { Command = "SoakStop" }
		bridge:Invoke("Perf", { Command = "Rotation", Overrides = { ... } })  -- RotationService:SetTestOverrides
		bridge:Invoke("Perf", { Command = "BotInfo" })   -- BotService:GetBotInfo for every bot (text)
		bridge:Invoke("Perf", { Command = "Equip", WeaponId = "InkSniper" })  -- the first player's primary, this life only
	Owner: Chat 25 (Documentation/PERFORMANCE.md); Round / Soak / Rotation / BotInfo / Equip: Chat 37.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)
local RoundScenario = require(script.Parent.RoundScenario)
local SoakProbe = require(script.Parent.SoakProbe)
local StressScenario = require(script.Parent.StressScenario)

local PerfBridge = {}

function PerfBridge.Invoke(options: any): any
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	local command = opts.Command or "Status"
	if command == "Stress" then
		local runId = StressScenario.Start(opts :: any)
		return string.format("started stress run %d (poll Command = \"Status\")", runId)
	elseif command == "Status" then
		return StressScenario.Status()
	elseif command == "Stop" then
		StressScenario.Stop()
		return "stop requested"
	elseif command == "Capture" then
		local analytics = (require :: any)(ServerScriptService.Server.Services.AnalyticsService)
		local seconds = math.clamp(tonumber(opts.Seconds) or 10, 1, 120)
		analytics:BeginCapture(if type(opts.Label) == "string" then opts.Label else "Capture")
		task.wait(seconds)
		local report = analytics:FinishCapture()
		local text = PerfCapture.Format(report)
		print(text)
		return text
	elseif command == "Round" then
		return RoundScenario.Start(opts :: any)
	elseif command == "RoundStop" then
		return RoundScenario.Stop()
	elseif command == "Soak" then
		return SoakProbe.Start(opts :: any)
	elseif command == "SoakStatus" then
		return SoakProbe.Status()
	elseif command == "SoakStop" then
		return SoakProbe.Stop()
	elseif command == "Rotation" then
		local services = ServerScriptService.Server.Services
		local rotation = (require :: any)(services.RotationService)
		if opts.Enabled ~= nil then
			rotation:SetEnabled(opts.Enabled == true)
		end
		if opts.Overrides ~= nil then
			rotation:SetTestOverrides(if type(opts.Overrides) == "table" and next(opts.Overrides) ~= nil then opts.Overrides else nil)
		end
		return rotation:Describe()
	elseif command == "Equip" then
		-- (Chat 37) the first player's combatant equips { WeaponId } as its primary for this life (a weapon's feel
		-- in a NoRewards round); nothing is saved
		local weapons = (require :: any)(ServerScriptService.Server.Services.WeaponService)
		local player = Players:GetPlayers()[1]
		local id = if player ~= nil then player:GetAttribute("CombatantId") else nil
		if type(id) ~= "number" or type(opts.WeaponId) ~= "string" then
			return false
		end
		return weapons:Equip(id, { WeaponId = opts.WeaponId, SubWeaponId = "", SpecialId = "" })
	elseif command == "TickOptions" then
		-- (Chat 37) A/B: { BrainEvery = n } (nil = the config's)
		local bots = (require :: any)(ServerScriptService.Server.Services.BotService)
		bots:SetTickOptions({ BrainEvery = opts.BrainEvery })
		return true
	elseif command == "BotInfo" then
		local bots = (require :: any)(ServerScriptService.Server.Services.BotService)
		local lines: { string } = {}
		for _, id in bots:GetBots() do
			local info = bots:GetBotInfo(id)
			if info ~= nil then
				local feet = info.Feet
				table.insert(
					lines,
					string.format(
						"%d %s %s alive=%s active=%s mode=%s path=%s(%s/%s) searching=%s np=%.1f motor=%s move=%.2f fire=%s target=%s feet=%s",
						id,
						tostring(info.WeaponId),
						tostring(info.Difficulty),
						tostring(info.Alive),
						tostring(info.Active),
						tostring(info.Mode),
						tostring(info.HasPath),
						tostring(info.PathIndex),
						tostring(info.PathLength),
						tostring(info.Searching),
						tonumber(info.NoProgress) or -1,
						tostring(info.MotorState),
						tonumber(info.IntentMove) or -1,
						tostring(info.IntentFire),
						tostring(info.TargetId),
						if typeof(feet) == "Vector3" then string.format("(%.0f,%.0f,%.0f)", feet.X, feet.Y, feet.Z) else "?"
					)
				)
			end
		end
		local stats = bots:GetStats()
		local tick = stats.Tick or {}
		table.insert(
			lines,
			string.format(
				"tick avg %.3f p95 %.3f max %.3f, %s ticks, %s over, deferred %s, A* %s",
				tonumber(tick.AverageMs) or 0,
				tonumber(tick.P95Ms) or 0,
				tonumber(tick.MaxMs) or 0,
				tostring(tick.Ticks),
				tostring(tick.OverBudget),
				tostring(tick.Deferred),
				tostring(tick.PathExpansions)
			)
		)
		local averages = stats.SectionAvgMs or {}
		local parts: { string } = {}
		for key, value in averages do
			table.insert(parts, string.format("%s %.3f", key, value))
		end
		table.sort(parts)
		table.insert(lines, "section avg ms/tick: " .. table.concat(parts, ", ") .. " (" .. tostring(stats.SectionTicks) .. " ticks)")
		if opts.Reset == true then
			bots:ResetStats()
		end
		return table.concat(lines, "\n")
	end
	error("DevBridge Perf: unknown Command " .. tostring(command), 2)
end

return PerfBridge
