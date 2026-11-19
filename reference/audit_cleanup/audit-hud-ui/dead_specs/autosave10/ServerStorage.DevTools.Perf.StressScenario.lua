--!strict
--[[
	StressScenario — the scripted load for the perf budgets (Chat 25, Documentation/PERFORMANCE.md):
	a bots-only Turf War match on SpecArena (the specs' arena, held for the run since 2026-10-18: Test Arena left the
	place; MatchSettings.NoRewards; the roster is limited to the
	scenario's bots through MatchService:SetEnvironmentOverrides, so the Studio player only watches and
	gains nothing), then a server capture window (AnalyticsService:BeginCapture / FinishCapture)
	announced to clients through ReplicatedStorage[Keys.BootAttributes.PerfCaptureWindow], so each
	client's DiagnosticsController captures the same window and prints its own table.

		StressScenario.Start({ Seconds = 30, Warmup = 6, Loadout = "Mixed" }) -> runId (async)
		StressScenario.Status() -> { State, RunId, Label, Text, Error }
		StressScenario.Stop()   -- ends early (cleanup still runs)

	Drivers: "BotService" (default: Chat 17's real bots through the MatchSettings.BotFill path, 4v4,
	difficulty `Difficulty`, default "Fresh") or "StressBots" (the scripted stand-in: `Bots` bots,
	InfiniteInk, Move, forced specials; for A/B experiments). Loadouts: "Mixed" (all seven weapons),
	"InkAK" (eight full-auto shooters: the ShotFired worst case) or any single WeaponId.
	A/B switches for the whole run (restored afterwards): ShotBatching (WeaponService) and
	WriteThresholds (CharacterDriver.SetServerWriteThresholds: server rigs skip negligible writes).
	States: idle -> setup -> warmup -> capturing -> cleanup -> done | stopped | failed.
	Only inside the booted game VM (DevBridge "Perf").
	Owner: Chat 25.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local ReplicationProbe = require(script.Parent.ReplicationProbe)
local StressBots = require(script.Parent.StressBots)
local SpecArena = require(script.Parent.Parent.MapBuilders.SpecArena)

local WINDOW_ATTRIBUTE = Keys.BootAttributes.PerfCaptureWindow
local SHORT_PHASES = table.freeze({ Loading = 0.3, Intro = 0.5, Ended = 1.5, Results = 0.6, Resetting = 0.3 })

-- The Chat 17 BotMatch lineup: every archetype.
local MIXED_WEAPONS = {
	"InkAK",
	"InkAK",
	"InkBurstRifle",
	"SwellRoller",
	"InkShotgun",
	"TidebucketSlosher",
	"InkSniper",
	"GyreSplatling",
}

export type Options = {
	Driver: string?, -- "BotService" (default) | "StressBots"
	Seconds: number?, -- capture window (default 30)
	Warmup: number?, -- seconds of play before the window (default 6)
	Loadout: string?, -- "Mixed" (default) | "InkAK" | a WeaponId
	Difficulty: string?, -- BotService difficulty (default "Fresh")
	Bots: number?, -- StressBots only (default 8)
	MapId: string?, -- default "SpecArena"
	Bombs: boolean?, -- StressBots only
	Specials: boolean?, -- StressBots only
	SpecialEvery: number?, -- StressBots only
	BombEvery: number?, -- StressBots only
	InfiniteInk: boolean?, -- StressBots only (default true)
	Move: boolean?, -- StressBots only (default true)
	WriteThresholds: boolean?, -- default true (false = the pre-Chat-25 server rig writes)
	ShotBatching: boolean?, -- default true (false = one legacy ShotFired per shot)
	Seed: number?,
	Label: string?,
	Announce: boolean?, -- default true: clients mirror the window (PerfCaptureWindow) and print their table
}

-- Load-independent numbers of the window, for specs (Tests/Perf/Integration/BudgetLive).
export type Numbers = {
	ShotsAccepted: number,
	ShotsSent: number, -- shots sent to at least one client
	BatchedShots: number,
	BatchMessages: number,
	BatchRecords: number,
	LegacyShots: number,
	BotTickAverageMs: number?,
	BotTickP95Ms: number?,
}

export type Status = {
	State: string,
	RunId: number,
	Label: string,
	Text: string,
	Error: string?,
	Report: PerfCapture.Report?,
	Numbers: Numbers?,
}

local StressScenario = {}

local status: Status = { State = "idle", RunId = 0, Label = "", Text = "", Error = nil, Report = nil, Numbers = nil }
local stopRequested = false

local function services(): { [string]: any }
	local folder = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local list: { [string]: any } = {}
	for _, name in {
		"AnalyticsService",
		"BombService",
		"BotService",
		"CharacterService",
		"DamageService",
		"MatchService",
		"MovementValidationService",
		"SpecialService",
		"TeamService",
		"TurfGridService",
		"WeaponService",
	} do
		local module = folder:FindFirstChild(name)
		if module ~= nil then
			list[name] = (require :: any)(module)
		end
	end
	if list.CharacterService == nil or not list.CharacterService:IsStarted() then
		error("StressScenario: services are not booted in this VM (run it through the DevBridge)", 0)
	end
	return list
end

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline or stopRequested then
			return predicate()
		end
		task.wait(0.05)
	end
	return true
end

-- Sleeps `seconds`, returning early when Stop is requested.
local function sleep(seconds: number)
	local deadline = os.clock() + seconds
	while os.clock() < deadline and not stopRequested do
		task.wait(math.min(0.1, deadline - os.clock()))
	end
end

local function weaponsFor(kind: string, count: number): { string }
	local list: { string } = {}
	for index = 1, count do
		if kind == "Mixed" then
			table.insert(list, MIXED_WEAPONS[(index - 1) % #MIXED_WEAPONS + 1])
		else
			table.insert(list, kind)
		end
	end
	return list
end

local function isIdle(S: { [string]: any }): boolean
	local phase = S.MatchService:GetPhase()
	return phase == "Waiting" or phase == "Lobby"
end

local function rejectsText(map: { [string]: number }): string
	local parts: { string } = {}
	for reason, count in map do
		table.insert(parts, reason .. "=" .. count)
	end
	table.sort(parts)
	return if #parts > 0 then " (rejects " .. table.concat(parts, " ") .. ")" else ""
end

local function standInText(before: StressBots.Counts, after: StressBots.Counts, seconds: number): string
	local shots = after.Shots - before.Shots
	return string.format(
		"stand-in bots: shots %d (%.1f/s)%s, actions %d, throws %d%s, specials %d%s, state requests %d (%d rejected), respawns %d",
		shots,
		shots / math.max(seconds, 1e-3),
		rejectsText(after.ShotRejects),
		after.Actions - before.Actions,
		after.Throws - before.Throws,
		rejectsText(after.ThrowRejects),
		after.Specials - before.Specials,
		rejectsText(after.SpecialRejects),
		after.StateRequests - before.StateRequests,
		after.StateRejects - before.StateRejects,
		after.Respawns - before.Respawns
	)
end

local function botServiceText(stats: any): string
	local tick = stats.Tick or {}
	local worst = stats.WorstSectionMs or {}
	local actions = stats.Actions or {}
	return string.format(
		"BotService %d bots: tick avg %.3f p95 %.3f max %.3f ms (%s ticks, %s over %s ms, %s deferred); worst sections ms: agents %.2f agent %.2f brain %.2f requests %.2f body %.2f paths %.2f ink %.2f; actions bombs %s specials %s superjumps %s rejected %s",
		tonumber(stats.Bots) or 0,
		tonumber(tick.AverageMs) or 0,
		tonumber(tick.P95Ms) or 0,
		tonumber(tick.MaxMs) or 0,
		tostring(tick.Ticks),
		tostring(tick.OverBudget),
		tostring(tick.BudgetMs),
		tostring(tick.Deferred),
		tonumber(worst.Agents) or 0,
		tonumber(worst.Agent) or 0,
		tonumber(worst.Brain) or 0,
		tonumber(worst.Requests) or 0,
		tonumber(worst.Body) or 0,
		tonumber(worst.Paths) or 0,
		tonumber(worst.Ink) or 0,
		tostring(actions.Bombs),
		tostring(actions.Specials),
		tostring(actions.SuperJumps),
		tostring(actions.Rejected)
	)
end

local function run(runId: number, options: Options)
	local S = services()
	local seconds = math.clamp(options.Seconds or 30, 1, 600)
	local warmup = math.clamp(options.Warmup or 6, 0, 120)
	local loadoutKind = options.Loadout or "Mixed"
	local driverKind = options.Driver or (if S.BotService ~= nil and S.BotService.FillTeams ~= nil then "BotService" else "StressBots")
	local mapId = options.MapId or SpecArena.MapId
	-- (2026-10-18) the specs' arena exists only while held (ServerStorage.Maps.SpecArena): held until the cleanup
	local releaseArena: (() -> ())? = if mapId == SpecArena.MapId then SpecArena.Hold() else nil
	local label = options.Label or string.format("Stress %s %s", driverKind, loadoutKind)
	status.Label = label

	local standInIds: { number } = {}
	local standIn: StressBots.StressBots? = nil
	local capturing = false
	local batchingBefore: boolean = S.WeaponService:IsShotBatching()
	local thresholdsBefore = CharacterDriver.GetServerWriteThresholds()

	local function cleanup()
		status.State = "cleanup"
		ReplicatedStorage:SetAttribute(WINDOW_ATTRIBUTE, nil)
		if standIn ~= nil then
			standIn:Stop()
		end
		if capturing and S.AnalyticsService:IsCapturing() then
			pcall(function()
				S.AnalyticsService:FinishCapture()
			end)
		end
		if not isIdle(S) then
			pcall(function()
				S.MatchService:EndMatch("Perf stress cleanup")
			end)
			waitFor(function(): boolean
				return isIdle(S)
			end, 15)
		end
		pcall(function()
			S.MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			S.MatchService:SetPhaseDurations(nil)
		end)
		if driverKind == "BotService" then
			pcall(function()
				S.BotService:SetEnvironmentOverrides(nil)
				S.BotService:RemoveAllBots()
			end)
		end
		for _, id in standInIds do
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		S.WeaponService:SetShotBatching(batchingBefore)
		CharacterDriver.SetServerWriteThresholds(thresholdsBefore)
		if releaseArena ~= nil then
			releaseArena()
			releaseArena = nil
		end
	end

	local function roster(ids: () -> { number })
		S.MatchService:SetEnvironmentOverrides({
			GetCombatants = function(): { any }
				local list = {}
				for _, id in ids() do
					local combatant = S.CharacterService:GetCombatant(id)
					if combatant ~= nil then
						table.insert(list, combatant)
					end
				end
				return list
			end,
		})
	end

	local ok, err = xpcall(function(): string?
		status.State = "setup"
		S.WeaponService:SetShotBatching(options.ShotBatching ~= false)
		CharacterDriver.SetServerWriteThresholds(options.WriteThresholds ~= false)
		if not isIdle(S) then
			S.MatchService:EndMatch("Perf stress")
			if not waitFor(function(): boolean
				return isIdle(S)
			end, 15) then
				error("a match is still running (phase " .. tostring(S.MatchService:GetPhase()) .. ")", 0)
			end
		end
		S.MatchService:SetPhaseDurations(SHORT_PHASES)
		local settings: { [string]: any } = {
			ModeId = "TurfWar",
			MapId = mapId,
			Duration = warmup + seconds + 60,
			NoRewards = true, -- DEV_WORKFLOW: live runs never grant rewards
		}
		if driverKind == "BotService" then
			S.BotService:SetEnvironmentOverrides({
				CountHumans = function(): number
					return 0
				end,
				Weapons = weaponsFor(loadoutKind, 8),
			})
			roster(function(): { number }
				return S.BotService:GetBots()
			end)
			S.BotService:ResetStats()
			settings.BotFill = true
			settings.BotDifficulty = options.Difficulty or "Fresh"
		else
			local count = math.clamp(math.floor(options.Bots or 8), 2, 16)
			for index, weaponId in weaponsFor(loadoutKind, count) do
				local combatant = S.CharacterService:RegisterBot(string.format("PerfBot%d", index))
				table.insert(standInIds, combatant.Id)
				S.WeaponService:Equip(combatant.Id, {
					WeaponId = weaponId,
					SubWeaponId = "InkGrenade",
					SpecialId = if index % 2 == 0 then "InkTempest" else "TidalSlam",
				})
			end
			roster(function(): { number }
				return standInIds
			end)
		end
		S.MatchService:StartMatch(settings)
		if not waitFor(function(): boolean
			return S.MatchService:GetPhase() == "Playing"
		end, 30) then
			error("the match never reached Playing (phase " .. tostring(S.MatchService:GetPhase()) .. ")", 0)
		end
		if driverKind ~= "BotService" then
			local driver = StressBots.new(S, standInIds, {
				Bombs = options.Bombs,
				Specials = options.Specials,
				SpecialEvery = options.SpecialEvery,
				BombEvery = options.BombEvery,
				InfiniteInk = options.InfiniteInk,
				Move = options.Move,
				Seed = options.Seed,
			})
			standIn = driver
			driver:Start()
		end

		status.State = "warmup"
		sleep(warmup)
		if stopRequested then
			return nil
		end

		status.State = "capturing"
		local standInBefore = if standIn ~= nil then standIn:GetCounts() else nil
		local weaponBefore = S.WeaponService:GetStats()
		local batchBefore = S.WeaponService:GetShotBatchStats()
		if driverKind == "BotService" then
			S.BotService:ResetStats()
		end
		local replication = ReplicationProbe.new()
		replication:Begin()
		S.AnalyticsService:BeginCapture(label)
		capturing = true
		if options.Announce ~= false then
			ReplicatedStorage:SetAttribute(WINDOW_ATTRIBUTE, string.format("%s|%.3f", label, Workspace:GetServerTimeNow() + seconds))
		end
		sleep(seconds)
		local report = S.AnalyticsService:FinishCapture()
		capturing = false
		ReplicatedStorage:SetAttribute(WINDOW_ATTRIBUTE, nil)
		local replicationLines = replication:Finish(report.Seconds)
		report.Extra.ReplA_Properties = replicationLines[1]
		report.Extra.ReplB_Attributes = replicationLines[2]
		report.Extra.ReplC_Added = replicationLines[3]
		report.Extra.ReplD_Removed = replicationLines[4]

		local weaponAfter = S.WeaponService:GetStats()
		local batchAfter = S.WeaponService:GetShotBatchStats()
		report.Extra.Shots = string.format(
			"accepted %d (%.1f/s), sent to clients %d; batches: %d shots in %d ShotsFired messages (%d records), %d legacy ShotFired",
			weaponAfter.Accepted - weaponBefore.Accepted,
			(weaponAfter.Accepted - weaponBefore.Accepted) / report.Seconds,
			weaponAfter.ShotFiredSent - weaponBefore.ShotFiredSent,
			batchAfter.Shots - batchBefore.Shots,
			batchAfter.Messages - batchBefore.Messages,
			batchAfter.Records - batchBefore.Records,
			batchAfter.Fallbacks - batchBefore.Fallbacks
		)
		local numbers: Numbers = {
			ShotsAccepted = weaponAfter.Accepted - weaponBefore.Accepted,
			ShotsSent = weaponAfter.ShotFiredSent - weaponBefore.ShotFiredSent,
			BatchedShots = batchAfter.Shots - batchBefore.Shots,
			BatchMessages = batchAfter.Messages - batchBefore.Messages,
			BatchRecords = batchAfter.Records - batchBefore.Records,
			LegacyShots = batchAfter.Fallbacks - batchBefore.Fallbacks,
		}
		if standIn ~= nil and standInBefore ~= nil then
			report.Extra.Bots = standInText(standInBefore, standIn:GetCounts(), report.Seconds)
		elseif driverKind == "BotService" then
			local botStats = S.BotService:GetStats()
			report.Extra.Bots = botServiceText(botStats)
			local tick = botStats.Tick or {}
			numbers.BotTickAverageMs = tonumber(tick.AverageMs)
			numbers.BotTickP95Ms = tonumber(tick.P95Ms)
		end
		status.Report = report
		status.Numbers = numbers
		report.Extra.Match = string.format(
			"phase %s, map %s, driver %s, loadout %s, writeThresholds %s, shotBatching %s",
			tostring(S.MatchService:GetPhase()),
			mapId,
			driverKind,
			loadoutKind,
			tostring(CharacterDriver.GetServerWriteThresholds()),
			tostring(S.WeaponService:IsShotBatching())
		)
		status.Text = PerfCapture.Format(report)
		print(status.Text)
		return nil
	end, function(message: any): string
		return debug.traceback(tostring(message), 2)
	end)

	cleanup()
	if status.RunId ~= runId then
		return
	end
	if ok then
		status.State = if stopRequested and status.Text == "" then "stopped" else "done"
	else
		status.State = "failed"
		status.Error = tostring(err)
		warn("[Perf] stress scenario failed: " .. tostring(err))
	end
end

function StressScenario.Start(options: Options?): number
	if status.State ~= "idle" and status.State ~= "done" and status.State ~= "failed" and status.State ~= "stopped" then
		error("StressScenario.Start: a run is in progress (" .. status.State .. ")", 2)
	end
	stopRequested = false
	local runId = status.RunId + 1
	status = { State = "setup", RunId = runId, Label = "", Text = "", Error = nil, Report = nil, Numbers = nil }
	task.spawn(run, runId, options or {})
	return runId
end

function StressScenario.Status(): Status
	return table.clone(status)
end

function StressScenario.Stop()
	stopRequested = true
end

return StressScenario
