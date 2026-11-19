--!strict
--[[
	No-false-positive run (Chat 24, extended by Chat 24B): a normal bot match with the Studio player
	playing in it must not punish anyone, nor flag or correct the bots. It does NOTHING unless its own
	ModuleScript carries a `Command` attribute (set from execute_luau on the Server datamodel during a
	playtest; the play datamodel is discarded when the playtest stops):

		local spec = game.ServerStorage.Tests.Security.Playtest["NoFalsePositive.spec"]
		spec:SetAttribute("Command", "Begin")   -- resets the Studio player's score, records every report
		                                         -- and level change, starts a bot-filled Turf War
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Security/Playtest" })
		... drive the Studio player from the Client datamodel (MovementController.DevBridge Override /
		    Jump, WeaponController.DevBridge Trigger + SetLatency(0.35, 0.1) for ~350-450 ms weapon
		    latency, SubSpecialController.DevBridge Throw / UseSpecial, MapController.DevBridge Select for
		    a super jump) ...
		spec:SetAttribute("Command", "End")     -- stops recording, ends the match
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Security/Playtest" })
		return spec:GetAttribute("Result")       -- JSON summary

	The match includes the Studio player (spawns, intro lock, respawns: the usual false-positive
	sources) and uses MatchSettings.NoRewards = true (DEV_WORKFLOW §3), so ProgressionService grants
	nothing to the real profile. Bots come from the match's BotFill (BotService drives them through the
	same validation as players). Chat 24B: WeaponService measures the Studio player's latency as the
	round trip the client simulates (SetLatencyOverride: 2 x 0.45 s; Studio's own ping is ~0), the
	special gauge is filled 20 s in (so the run can use the special), and End asserts: the Studio player
	stayed Clean with no evidence-grade report (nothing Integrity / Plausibility, nothing Medium+ outside the
	Lag class), no bot was flagged for teleport / speed / flight,
	and the bots' state rejections stay low (BotService:GetBotInfo StateRejects).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Report = { Category: string, Severity: string }

local SHORT_PHASES = table.freeze({ Loading = 0.5, Intro = 1, Ended = 1.5, Results = 0.6, Resetting = 0.3 })
local SIMULATED_ROUND_TRIP = 0.9 -- WeaponController SetLatency(0.35, 0.1): up to 0.45 s each way
local MAX_BOT_STATE_REJECTS = 5 -- Chat 17 saw 1 in a 60 s 8-bot match (an enemy-ink timing race)

-- Recording state lives in the module (the live VM caches it between Begin and End).
local recording = {
	Active = false,
	StartedAt = 0,
	Reports = {} :: { Report },
	BotReports = {} :: { Report },
	Levels = {} :: { string },
	MaxLevel = 0,
	Phases = {} :: { string },
	Connections = {} :: { any },
}

return function(t: TestKit.Context)
	local command = script:GetAttribute("Command")
	if type(command) ~= "string" or command == "" then
		t.skip("no-false-positive run (no Command attribute)", function() end)
		return
	end
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("no-false-positive run (needs a playtest: Server datamodel)", function() end)
		return
	end
	local player = Players:GetPlayers()[1]
	if player == nil then
		t.skip("no-false-positive run (needs the Studio player)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local SecurityService = require(Services.SecurityService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local MatchService = require(Services.MatchService) :: any
	local WeaponService = require(Services.WeaponService) :: any
	local SpecialService = require(Services.SpecialService) :: any
	local BotService = require(Services.BotService) :: any

	local function levelIndex(name: string): number
		if name == "Clean" then
			return 0
		end
		for index, level in SecurityService:GetPolicy().Levels do
			if level.Name == name then
				return index
			end
		end
		return 0
	end

	local function levelName(index: number): string
		local level = SecurityService:GetPolicy().Levels[index]
		return if level then level.Name else "Clean"
	end

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	local function stopRecording()
		recording.Active = false
		SecurityService:SetReportListener(nil)
		for _, connection in recording.Connections do
			connection:Disconnect()
		end
		table.clear(recording.Connections)
		WeaponService:SetLatencyOverride(nil)
	end

	local function endMatch()
		if not idle() then
			MatchService:EndMatch("Security no-false-positive run")
			local deadline = os.clock() + 12
			while not idle() and os.clock() < deadline do
				task.wait(0.1)
			end
		end
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
	end

	if command == "Begin" then
		t.it("begins recording and starts a bot-filled Turf War with the Studio player (NoRewards)", function()
			script:SetAttribute("Command", nil)
			stopRecording()
			endMatch()
			t.expect(idle()).toBe(true)
			SecurityService:SetPolicyOverrides(nil) -- the shipped policy, join grace included
			SecurityService:ResetPlayer(player)
			table.clear(recording.Reports)
			table.clear(recording.BotReports)
			table.clear(recording.Levels)
			table.clear(recording.Phases)
			recording.MaxLevel = 0
			recording.StartedAt = os.clock()
			recording.Active = true
			WeaponService:SetLatencyOverride(function(who: Player): number?
				return if who == player then SIMULATED_ROUND_TRIP else nil
			end)
			SecurityService:SetReportListener(function(who: Player?, category: string, severity: string)
				if not recording.Active then
					return
				end
				if who == player then
					table.insert(recording.Reports, { Category = category, Severity = severity })
				elseif who == nil then
					table.insert(recording.BotReports, { Category = category, Severity = severity })
				end
			end)
			table.insert(recording.Connections, SecurityService.LevelChanged:Connect(function(who: Player, level: string)
				if who == player and recording.Active then
					table.insert(recording.Levels, level)
					recording.MaxLevel = math.max(recording.MaxLevel, levelIndex(level))
				end
			end))
			table.insert(recording.Connections, MatchService.PhaseChanged:Connect(function(phase: string)
				table.insert(recording.Phases, phase)
			end))
			MatchService:SetPhaseDurations(SHORT_PHASES)
			local matchId = MatchService:StartMatch({
				ModeId = "TurfWar",
				MapId = "TestArena",
				Duration = 75,
				BotFill = true,
				NoRewards = true,
			})
			-- The special gauge fills 20 s in, so the run can use the special (painting may be slower).
			task.delay(20, function()
				local combatant = CharacterService:GetCombatantByPlayer(player)
				if recording.Active and combatant ~= nil then
					pcall(function()
						SpecialService:SetCharge(combatant.Id, 1)
					end)
				end
			end)
			script:SetAttribute("Result", HttpService:JSONEncode({ Started = true, MatchId = matchId }))
			t.expect(type(matchId)).toBe("string")
		end)
		return
	end

	if command == "End" then
		t.it("normal play was never punished and no bot was flagged", function()
			script:SetAttribute("Command", nil)
			local reports = table.clone(recording.Reports)
			local botReports = table.clone(recording.BotReports)
			local levels = table.clone(recording.Levels)
			local maxLevel = recording.MaxLevel
			local phases = table.clone(recording.Phases)
			local seconds = math.floor(os.clock() - recording.StartedAt)
			stopRecording()
			local inMatch = false
			local combatant = CharacterService:GetCombatantByPlayer(player)
			if combatant ~= nil then
				inMatch = MatchService:IsInMatch(combatant.Id)
			end
			-- The bots' own view of their rejections (BotService, Chat 17), before the match removes them.
			local botStateRejects, botShotRejects, bots = 0, 0, 0
			local rejectReasons: { [string]: number } = {}
			for _, id in BotService:GetBots() do
				local info = BotService:GetBotInfo(id)
				if info ~= nil then
					bots += 1
					for reason, n in info.StateRejects or {} do
						botStateRejects += n
						rejectReasons["State." .. reason] = (rejectReasons["State." .. reason] or 0) + n
					end
					for reason, n in info.ShotRejects or {} do
						botShotRejects += n
						rejectReasons["Shot." .. reason] = (rejectReasons["Shot." .. reason] or 0) + n
					end
				end
			end
			endMatch()

			local policy = SecurityService:GetPolicy()
			local byCategory: { [string]: number } = {}
			-- Evidence-grade reports: anything outside the Lag class at Medium or above, or any Integrity /
			-- Plausibility report (a lone Low Noise report, e.g. one Movement.Speed after a swim-jump
			-- transition, is listed in Result but is not evidence).
			local evidenceReports = 0
			for _, report in reports do
				local key = report.Category .. " (" .. report.Severity .. ")"
				byCategory[key] = (byCategory[key] or 0) + 1
				local class = policy.Categories[report.Category]
				if class == "Integrity" or class == "Plausibility" or (class ~= "Lag" and report.Severity ~= "Low" and report.Severity ~= "Info") then
					evidenceReports += 1
				end
			end
			local botByCategory: { [string]: number } = {}
			local botMovementFlags = 0
			for _, report in botReports do
				local key = report.Category .. " (" .. report.Severity .. ")"
				botByCategory[key] = (botByCategory[key] or 0) + 1
				if report.Category == "Movement.Teleport" or report.Category == "Movement.Speed" or report.Category == "Movement.Flight" then
					botMovementFlags += 1
				end
			end
			local snapshot = SecurityService:GetSnapshot(player)
			script:SetAttribute("Result", HttpService:JSONEncode({
				Seconds = seconds,
				StudioPlayerWasInMatch = inMatch,
				Reports = byCategory,
				LevelChanges = levels,
				MaxLevel = levelName(maxLevel),
				Score = if snapshot then math.floor(snapshot.Score * 100) / 100 else 0,
				Evidence = if snapshot then math.floor(snapshot.Hard * 100) / 100 else 0,
				PingMs = if snapshot then snapshot.PingMs else nil,
				MatchPhases = phases,
				Bots = bots,
				BotReports = botByCategory,
				BotStateRejects = botStateRejects,
				BotShotRejects = botShotRejects,
				BotRejectReasons = rejectReasons,
			}))
			t.expect(maxLevel).toBe(0) -- Clean throughout
			t.expect(evidenceReports).toBe(0) -- no Medium+ report outside the Lag class, no Integrity / Plausibility
			t.expect(botMovementFlags).toBe(0) -- bots are never flagged for teleport / speed / flight
			t.expect(botStateRejects).toBeLessThanOrEqual(MAX_BOT_STATE_REJECTS)
		end)
		return
	end

	t.skip("no-false-positive run (unknown Command " .. command .. ")", function() end)
end
