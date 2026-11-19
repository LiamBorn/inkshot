--!strict
--[[
	SoakProbe — long-session server measurements for wave H rounds (Chat 37): per-bot progress (no bot may
	stand still for more than StillSeconds while alive and active in a Playing round), rounds / maps / modes
	as the rotation moves on, and periodic server captures (work per frame, BotService tick, Lua heap,
	instances) to see growth over time.

		SoakProbe.Start({ Seconds = 600, AutoDeploy = true })   -- async
		SoakProbe.Status() -> { State, Elapsed, Text, Incidents, Rounds, Captures }
		SoakProbe.Stop()

	Progress: every SampleInterval the feet of every BotService bot are compared with an anchor; moving more
	than StillStuds from it resets the anchor. Time only counts while the bot is alive, active (its match is
	live) and not scripted (super jump / special flight); death or a respawn resets the anchor. A still period
	longer than StillSeconds is an incident, logged once with the brain's state at detection (mode, path,
	search, motor state, intent) and its final length.
	AutoDeploy: the first player is deployed into each new round, only when that round has NoRewards (never
	into a rewarding round: handoff 31 §5.2).
	Only inside the booted game VM (DevBridge "Perf" { Command = "Soak" | "SoakStatus" | "SoakStop" }).
	Owner: Chat 37.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")

local PerfCapture = require(ReplicatedStorage.Shared.Diagnostics.PerfCapture)

export type Options = {
	Seconds: number?, -- default 600
	SampleInterval: number?, -- default 0.5 s
	StillStuds: number?, -- default 3
	StillSeconds: number?, -- default 10
	CaptureEvery: number?, -- seconds between server captures (default 60; 0 = none)
	CaptureSeconds: number?, -- default 10
	AutoDeploy: boolean?, -- default true (NoRewards rounds only)
	-- Rounds in turn: when a round starts, the rotation's test overrides (Overrides + NoRewards) are set so the
	-- NEXT round plays Plan[next] (the vote offers only that map; the mode is the map's only allowed one).
	Plan: { { MapId: string, ModeId: string } }?,
	Overrides: { [string]: any }?, -- e.g. { RoundDuration = 90, ResultsDuration = 3, VoteDuration = 3, MinTeamSize = 10 }
}

export type Incident = {
	BotId: number,
	Name: string,
	Round: number,
	MapId: string,
	ModeId: string,
	StartedAt: number, -- seconds since the probe started
	Seconds: number, -- length so far / final
	Open: boolean,
	Feet: string,
	Reason: string, -- the brain's state when it was detected
}

export type Round = {
	Index: number,
	MapId: string,
	ModeId: string,
	MatchId: string,
	StartedAt: number,
	PlayingSeconds: number,
	Bots: number,
	Incidents: number,
	MaxStill: number, -- longest still period of any bot (alive, active)
	MaxStillBot: string,
	Deployed: boolean,
}

export type CaptureRow = {
	At: number,
	MapId: string,
	Fps: number,
	WorkPerSecond: number, -- ms/s
	WorkPer60HzFrame: number, -- ms
	WorkAvgPerFrame: number,
	WorkP95: number,
	BotTickAvg: number,
	BotTickP95: number,
	BotTicksOver: number,
	BotTicks: number,
	BotDeferred: number,
	BotExpansions: number,
	HeapMb: number,
	Instances: number,
	Bots: number,
}

type Track = {
	Anchor: Vector3?,
	Since: number,
	Incident: Incident?,
	Name: string,
}

local SoakProbe = {}

local state = "idle"
local runId = 0
local startedAt = 0
local stopRequested = false
local incidents: { Incident } = {}
local rounds: { Round } = {}
local captures: { CaptureRow } = {}
local lastError: string? = nil
local samples = 0

local function services(): { [string]: any }
	local folder = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local list: { [string]: any } = {}
	for _, name in { "RotationService", "MatchService", "BotService", "CharacterService", "AnalyticsService" } do
		local module = folder:FindFirstChild(name)
		if module ~= nil then
			list[name] = (require :: any)(module)
		end
	end
	if list.CharacterService == nil or not list.CharacterService:IsStarted() then
		error("SoakProbe: services are not booted in this VM (run it through the DevBridge)", 0)
	end
	return list
end

local function describeInfo(info: { [string]: any }?): string
	if info == nil then
		return "no info"
	end
	return string.format(
		"mode=%s path=%s(%s/%s) searching=%s noProgress=%.1f motor=%s move=%.2f fire=%s target=%s busy=%s held=%s scripted=%s hops=%s replans=%s goals=%s fails=%s rescues=%s/%s",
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
		tostring(info.WeaponBusy),
		tostring(info.Held),
		tostring(info.Scripted),
		tostring(info.Counters and info.Counters.StuckHops),
		tostring(info.Counters and info.Counters.StuckReplans),
		tostring(info.Counters and info.Counters.PaintGoals),
		tostring(info.Counters and info.Counters.SearchFails),
		tostring(info.Counters and info.Counters.IdleRescues),
		tostring(info.Counters and info.Counters.SearchRescues)
	)
end

local function feetText(feet: Vector3?): string
	return if feet ~= nil then string.format("(%.0f,%.0f,%.0f)", feet.X, feet.Y, feet.Z) else "?"
end

local function capture(S: { [string]: any }, seconds: number, mapId: string): CaptureRow?
	local analytics = S.AnalyticsService
	if analytics == nil or analytics:IsCapturing() then
		return nil
	end
	S.BotService:ResetStats()
	analytics:BeginCapture("Soak")
	local deadline = os.clock() + seconds
	while os.clock() < deadline and not stopRequested do
		task.wait(0.2)
	end
	local report: PerfCapture.Report = analytics:FinishCapture()
	local bot = S.BotService:GetStats()
	local tick = bot.Tick or {}
	local work = report.Work
	local workPerSecond = work.AvgMs * work.Count / math.max(report.Seconds, 1e-3)
	return {
		At = os.clock() - startedAt,
		MapId = mapId,
		Fps = report.Fps,
		WorkPerSecond = workPerSecond,
		WorkPer60HzFrame = workPerSecond / 60,
		WorkAvgPerFrame = work.AvgMs,
		WorkP95 = work.P95Ms,
		BotTickAvg = tonumber(tick.AverageMs) or 0,
		BotTickP95 = tonumber(tick.P95Ms) or 0,
		BotTicksOver = tonumber(tick.OverBudget) or 0,
		BotTicks = tonumber(tick.Ticks) or 0,
		BotDeferred = tonumber(tick.Deferred) or 0,
		BotExpansions = tonumber(tick.PathExpansions) or 0,
		HeapMb = gcinfo() / 1024,
		Instances = Stats.InstanceCount,
		Bots = tonumber(bot.Bots) or 0,
	}
end

local function summary(): string
	local lines: { string } = {}
	table.insert(
		lines,
		string.format("[Soak] %s: %.0f s, %d samples, %d rounds, %d incidents (still > threshold while alive)", state, os.clock() - startedAt, samples, #rounds, #incidents)
	)
	for _, round in rounds do
		table.insert(
			lines,
			string.format(
				"  round %d %s / %s: playing %.0f s, %d bots, deployed %s, incidents %d, longest still %.1f s (%s)",
				round.Index,
				round.MapId,
				round.ModeId,
				round.PlayingSeconds,
				round.Bots,
				tostring(round.Deployed),
				round.Incidents,
				round.MaxStill,
				round.MaxStillBot
			)
		)
	end
	for _, incident in incidents do
		table.insert(
			lines,
			string.format(
				"  STILL bot %d %s round %d %s/%s at t=%.0f s: %.1f s%s at %s: %s",
				incident.BotId,
				incident.Name,
				incident.Round,
				incident.MapId,
				incident.ModeId,
				incident.StartedAt,
				incident.Seconds,
				if incident.Open then " (open)" else "",
				incident.Feet,
				incident.Reason
			)
		)
	end
	for _, row in captures do
		table.insert(
			lines,
			string.format(
				"  capture t=%.0f s %s: fps %.1f, work %.1f ms/s = %.3f ms per 60 Hz frame (avg %.3f p95 %.3f per frame); BotService %d bots tick avg %.3f p95 %.3f, %d/%d over budget, deferred %d, A* %d; heap %.1f MB, instances %d",
				row.At,
				row.MapId,
				row.Fps,
				row.WorkPerSecond,
				row.WorkPer60HzFrame,
				row.WorkAvgPerFrame,
				row.WorkP95,
				row.Bots,
				row.BotTickAvg,
				row.BotTickP95,
				row.BotTicksOver,
				row.BotTicks,
				row.BotDeferred,
				row.BotExpansions,
				row.HeapMb,
				row.Instances
			)
		)
	end
	if lastError ~= nil then
		table.insert(lines, "  ERROR " .. lastError)
	end
	return table.concat(lines, "\n")
end

local function run(id: number, options: Options)
	local S = services()
	local seconds = math.clamp(options.Seconds or 600, 5, 7200)
	local interval = math.clamp(options.SampleInterval or 0.5, 0.1, 5)
	local stillStuds = options.StillStuds or 3
	local stillSeconds = options.StillSeconds or 10
	local captureEvery = options.CaptureEvery or 60
	local captureSeconds = options.CaptureSeconds or 10
	local autoDeploy = options.AutoDeploy ~= false
	local tracks: { [number]: Track } = {}
	local round: Round? = nil
	local nextCapture = if captureEvery > 0 then os.clock() + math.min(captureEvery, 20) else math.huge
	local capturing = false
	local lastDeployTry = -math.huge
	local lastSample = os.clock()

	local function currentRound(describe: { [string]: any }): Round
		local mapId = tostring(describe.MapId)
		local modeId = tostring(describe.ModeId)
		local matchId = tostring(describe.MatchId)
		local existing = round
		if existing ~= nil and existing.MatchId == matchId and existing.MapId == mapId then
			return existing
		end
		local created: Round = {
			Index = #rounds + 1,
			MapId = mapId,
			ModeId = modeId,
			MatchId = matchId,
			StartedAt = os.clock() - startedAt,
			PlayingSeconds = 0,
			Bots = #S.BotService:GetBots(),
			Incidents = 0,
			MaxStill = 0,
			MaxStillBot = "-",
			Deployed = false,
		}
		table.insert(rounds, created)
		round = created
		table.clear(tracks) -- a new round (map reload) starts every bot afresh
		-- Plan: the round after this one plays the plan's next map / mode (the vote offers only it)
		local plan = options.Plan
		if plan ~= nil and #plan > 0 and S.RotationService ~= nil then
			local nextEntry = plan[(created.Index % #plan) + 1]
			local overrides: { [string]: any } = table.clone(options.Overrides or {})
			overrides.NoRewards = true
			overrides.Maps = { { MapId = nextEntry.MapId, Modes = { nextEntry.ModeId } } }
			local ok, problem = pcall(function()
				S.RotationService:SetTestOverrides(overrides :: any)
			end)
			if not ok then
				lastError = "plan overrides: " .. tostring(problem)
			end
		end
		return created
	end

	while os.clock() - startedAt < seconds and not stopRequested and runId == id do
		task.wait(interval)
		local now = os.clock()
		local dt = now - lastSample
		lastSample = now
		samples += 1
		local phase = S.MatchService:GetPhase()
		local describe = if S.RotationService ~= nil then S.RotationService:Describe() else {}
		local active = currentRound(describe)
		local playing = phase == "Playing"
		if playing then
			active.PlayingSeconds += dt
			active.Bots = math.max(active.Bots, #S.BotService:GetBots())
		end
		-- Auto deploy into NoRewards rounds only.
		local player = Players:GetPlayers()[1]
		if autoDeploy and playing and player ~= nil and S.RotationService ~= nil and now - lastDeployTry > 2 then
			local settings = S.MatchService:GetMatchSettings()
			if not S.RotationService:IsDeployed(player) and type(settings) == "table" and settings.NoRewards == true then
				lastDeployTry = now
				local ok = S.RotationService:Deploy(player)
				if ok then
					active.Deployed = true
				end
			elseif S.RotationService:IsDeployed(player) then
				active.Deployed = true
			end
		end
		-- Per-bot progress.
		local seen: { [number]: boolean } = {}
		for _, botId in S.BotService:GetBots() do
			seen[botId] = true
			local info = S.BotService:GetBotInfo(botId)
			local track = tracks[botId]
			if track == nil then
				local combatant = S.CharacterService:GetCombatant(botId)
				track = { Anchor = nil, Since = now, Incident = nil, Name = if combatant ~= nil then tostring(combatant.Name) else "?" }
				tracks[botId] = track
			end
			local feet = if info ~= nil then info.Feet else nil
			local counts = playing and info ~= nil and info.Alive == true and info.Active == true and info.Scripted ~= true and feet ~= nil
			if not counts then
				track.Anchor = nil
				if track.Incident ~= nil then
					(track.Incident :: Incident).Open = false
					track.Incident = nil
				end
				continue
			end
			local anchor = track.Anchor
			if anchor == nil or (feet - anchor).Magnitude > stillStuds then
				track.Anchor = feet
				track.Since = now
				if track.Incident ~= nil then
					(track.Incident :: Incident).Open = false
					track.Incident = nil
				end
				continue
			end
			local still = now - track.Since
			if still > active.MaxStill then
				active.MaxStill = still
				active.MaxStillBot = string.format("%d %s", botId, track.Name)
			end
			if still > stillSeconds then
				local incident = track.Incident
				if incident == nil then
					local created: Incident = {
						BotId = botId,
						Name = track.Name,
						Round = active.Index,
						MapId = active.MapId,
						ModeId = active.ModeId,
						StartedAt = track.Since - startedAt,
						Seconds = still,
						Open = true,
						Feet = feetText(feet),
						Reason = describeInfo(info),
					}
					track.Incident = created
					table.insert(incidents, created)
					active.Incidents += 1
				else
					incident.Seconds = still
				end
			end
		end
		for botId in tracks do
			if not seen[botId] then
				tracks[botId] = nil
			end
		end
		-- Periodic server capture on its own thread (the progress sampling never pauses).
		if now >= nextCapture and not capturing then
			nextCapture = now + captureEvery
			capturing = true
			local mapId = active.MapId
			task.spawn(function()
				local ok, row = pcall(capture, S, captureSeconds, mapId)
				if ok and row ~= nil and runId == id then
					table.insert(captures, row)
				elseif not ok then
					lastError = tostring(row)
				end
				capturing = false
			end)
		end
	end
	if runId == id then
		state = if stopRequested then "stopped" else "done"
		print(summary())
	end
end

function SoakProbe.Start(options: Options?): string
	if state == "running" then
		error("SoakProbe.Start: a soak is running", 2)
	end
	runId += 1
	state = "running"
	startedAt = os.clock()
	stopRequested = false
	incidents = {}
	rounds = {}
	captures = {}
	lastError = nil
	samples = 0
	local id = runId
	task.spawn(function()
		local ok, problem = pcall(run :: any, id, options or {})
		if not ok and runId == id then
			lastError = tostring(problem)
			state = "failed"
			warn("[Soak] failed: " .. tostring(problem))
		end
	end)
	return string.format("soak %d started", id)
end

function SoakProbe.Status(): { [string]: any }
	return {
		State = state,
		Elapsed = os.clock() - startedAt,
		Text = summary(),
		Incidents = incidents,
		Rounds = rounds,
		Captures = captures,
	}
end

function SoakProbe.Stop(): string
	stopRequested = true
	return "stop requested"
end

return SoakProbe
