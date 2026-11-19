-- audit-server round 8b: installs the A/B probe as a temp, non-Archivable server Script (Play server only)
local old = game:GetService("ServerScriptService"):FindFirstChild("AuditServerR8bProbe")
if old then old:Destroy() end
local s = Instance.new("Script")
s.Name = "AuditServerR8bProbe"
s.Archivable = false
s.Source = [==[
-- audit-server round 8b playtest probe (the lead's A/B of the two bot optimizations). A temp, non-Archivable server Script in
-- the Play server (live modules); results as its attributes (JSON). One forced Team Deathmatch round on TestingMap, 10 v 10
-- bots (as R8-3), five blocks of BLOCK s: both off, the tick split on, the validation fast path on, both on, both off
-- again; the switches through their dev / A-B setters (BotService:SetTickOptions SplitFrames,
-- MovementValidationService:SetBotFastPath), cleared at the end. Per block: the step total and every service per frame,
-- the bot tick, and what players could see: bot distance and swim time, kills / deaths, enemy-ink damage on bots, base-
-- fence flags on bots, stuck hops, failed searches, refused actions.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local me = script
local BLOCK = 50
local WARMUP = 8
local function note(k: string, v: any)
	me:SetAttribute(k, v)
end
local Services = SSS.Server.Services
local PerfProbe = require(RS.Shared.Diagnostics.PerfProbe) :: any
local Match = require(Services.MatchService) :: any
local Rotation = require(Services.RotationService) :: any
local Bots = require(Services.BotService) :: any
local Chars = require(Services.CharacterService) :: any
local Movement = require(Services.MovementValidationService) :: any
local Damage = require(Services.DamageService) :: any
local BotConfig = require(RS.Shared.Config.BotConfig) :: any
local CharacterState = require(RS.Shared.Types.CharacterState) :: any
local PROTECTED = CharacterState.Modifier.SpawnProtected

note("QuirkFixes", BotConfig.QuirkFixes == true)
local t0 = os.clock()
local function el(): string
	return string.format("%.1f", os.clock() - t0)
end
local function step(name: string, fn: () -> ()): boolean
	note("Step", name .. " @" .. el())
	local ok, err = pcall(fn)
	if not ok then
		note("Err_" .. name, string.sub(tostring(err), 1, 300))
	end
	return ok
end
local function ms(seconds: number): number
	return math.floor(seconds * 1e6 + 0.5) / 1000
end
local function clean(value: any, depth: number?): any
	local d = depth or 0
	local kind = type(value)
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return tostring(value)
		end
		return math.floor(value * 1000 + 0.5) / 1000
	elseif kind == "string" or kind == "boolean" then
		return value
	elseif kind == "table" and d < 4 then
		local out = {}
		for k, v in value do
			out[tostring(k)] = clean(v, d + 1)
		end
		return out
	end
	return tostring(value)
end
local function phase(): string?
	local ok, p = pcall(Match.GetPhase, Match)
	return if ok then p else nil
end
local function modeId(): string?
	local ok, settings = pcall(Match.GetMatchSettings, Match)
	return if ok and type(settings) == "table" then settings.ModeId else nil
end

local function setSwitches(split: boolean?, fast: boolean?)
	Bots:SetTickOptions(if split == nil then nil else { SplitFrames = split })
	Movement:SetBotFastPath(fast)
end

local function forceRound(mode: string, overrides: any)
	Rotation:SetTestOverrides(overrides)
	local ok1, r1 = Rotation:SetNextRound("TestingMap", mode)
	assert(ok1, "SetNextRound: " .. tostring(r1))
	local started = false
	for _ = 1, 30 do -- Busy / Retrying: try again
		local ok2, r2 = Rotation:StartNextRound()
		if ok2 then
			started = true
			break
		end
		note("StartRetry", tostring(r2))
		task.wait(0.5)
	end
	assert(started, "StartNextRound failed")
	local deadline = os.clock() + 75
	while os.clock() < deadline do
		local p = phase()
		if (p == "Playing" or p == "FinalPhase") and modeId() == mode and #Bots:GetBots() >= 18 then
			return
		end
		task.wait(0.5)
	end
	error(string.format("no %s round with bots (phase %s, mode %s, bots %d)", mode, tostring(phase()), tostring(modeId()), #Bots:GetBots()))
end

local function measure(label: string)
	local works: { number } = {}
	local frames = 0
	Bots:ResetStats()
	PerfProbe.Reset()
	PerfProbe.SetEnabled(true)
	PerfProbe.TakeFrameWork()
	local beat = RunService.Heartbeat:Connect(function()
		frames += 1
		works[frames] = PerfProbe.TakeFrameWork()
	end)
	local samples, aimed, aimedProtected, zoneInside, zoneStuck = 0, 0, 0, 0, 0
	local inkHits, inkAmount, fenceFlags, otherFlags = 0, 0, 0, 0
	local damaged = Damage.Damaged:Connect(function(request: any, result: any)
		if type(request) == "table" and request.SourceKind == "EnemyInk" and Bots:IsBot(request.VictimId) then
			inkHits += 1
			local dealt = if type(result) == "table" then (result.Applied or result.Amount) else nil
			inkAmount += if type(dealt) == "number" then dealt else (request.Amount or 0)
		end
	end)
	local flagged = Movement.Flagged:Connect(function(id: number, category: string)
		if Bots:IsBot(id) then
			if category == "Movement.BaseField" then
				fenceFlags += 1
			else
				otherFlags += 1
			end
		end
	end)
	local started = os.clock()
	while os.clock() - started < BLOCK do
		task.wait(0.25)
		for _, id in Bots:GetBots() do
			local info = Bots:GetBotInfo(id)
			if info ~= nil and info.Alive and info.Active then
				samples += 1
				local target = info.TargetId
				if target ~= nil then
					aimed += 1
					if Chars:HasModifier(target, PROTECTED) then
						aimedProtected += 1
					end
				end
				if info.ZoneSince ~= nil then
					zoneInside += 1
					if not info.HasPath and (info.IntentMove or 0) < 0.05 then
						zoneStuck += 1
					end
				end
			end
		end
	end
	local seconds = os.clock() - started
	beat:Disconnect()
	damaged:Disconnect()
	flagged:Disconnect()
	local snapshot = PerfProbe.Snapshot()
	PerfProbe.SetEnabled(false)
	local stats = Bots:GetStats()
	local counters: { [string]: number } = {}
	local stuckSpots, kills, deaths, noProgress, bots = 0, 0, 0, 0, 0
	local distance, swim = 0, 0
	for _, id in Bots:GetBots() do
		local info = Bots:GetBotInfo(id)
		if info ~= nil then
			bots += 1
			for k, v in info.Counters do
				if type(v) == "number" then
					counters[k] = (counters[k] or 0) + v
				end
			end
			stuckSpots += #info.StuckSpots
			distance += if type(info.Distance) == "number" then info.Distance else 0
			swim += if type(info.SwimTime) == "number" then info.SwimTime else 0
			kills += info.Kills or 0
			deaths += info.Deaths or 0
			if type(info.NoProgress) == "number" and info.NoProgress > 0 then
				noProgress += 1
			end
		end
	end
	local sorted = table.clone(works)
	table.sort(sorted)
	local total, over5, over8 = 0, 0, 0
	for _, w in works do
		total += w
		if w > 0.005 then
			over5 += 1
		end
		if w > 0.008 then
			over8 += 1
		end
	end
	local function pct(p: number): number
		return if #sorted == 0 then 0 else sorted[math.clamp(math.ceil(#sorted * p), 1, #sorted)]
	end
	local rows = {}
	for lbl, e in snapshot do
		table.insert(rows, { L = lbl, T = e.Total, C = e.Calls, M = e.Max })
	end
	table.sort(rows, function(a, b)
		return a.T > b.T
	end)
	local labels = {}
	for i, r in rows do
		if i > 18 then
			break
		end
		labels[r.L] = { PerFrame = ms(r.T / math.max(frames, 1)), Max = ms(r.M), Calls = r.C }
	end
	local result = {
		Label = label,
		Quirk = BotConfig.QuirkFixes == true,
		Mode = modeId(),
		Phase = phase(),
		Bots = bots,
		Seconds = seconds,
		Frames = frames,
		Fps = frames / math.max(seconds, 0.001),
		Step = {
			Mean = ms(total / math.max(frames, 1)),
			P50 = ms(pct(0.5)),
			P90 = ms(pct(0.9)),
			P95 = ms(pct(0.95)),
			P99 = ms(pct(0.99)),
			Max = ms(pct(1)),
			Over5 = over5,
			Over8 = over8,
		},
		Labels = labels,
		Tick = stats.Tick,
		Sections = stats.SectionAvgMs,
		Worst = stats.WorstSectionMs,
		Actions = stats.Actions,
		Counters = counters,
		StuckSpots = stuckSpots,
		Kills = kills,
		Deaths = deaths,
		NoProgressBots = noProgress,
		Aim = { Samples = samples, Aimed = aimed, Protected = aimedProtected, ZoneInside = zoneInside, ZoneStuck = zoneStuck },
		Visible = { Distance = distance, SwimTime = swim, InkHits = inkHits, InkDamage = inkAmount, FenceFlags = fenceFlags, OtherFlags = otherFlags },
	}
	note("R_" .. label, HttpService:JSONEncode(clean(result)))
end

step("Boot", function()
	local deadline = os.clock() + 60
	while os.clock() < deadline do
		local okE, enabled = pcall(Rotation.IsEnabled, Rotation)
		if okE and enabled and phase() ~= nil then
			return
		end
		task.wait(0.5)
	end
	error("rotation not enabled")
end)
if step("TDM", function()
	setSwitches(false, false)
	forceRound("TeamDeathmatch", { NoRewards = true })
end) then
	task.wait(WARMUP)
	local blocks = {
		{ "Off", false, false },
		{ "Split", true, false },
		{ "Fast", false, true },
		{ "Both", true, true },
	}
	for _, block in blocks do
		step("Measure" .. block[1], function()
			setSwitches(block[2], block[3])
			measure(block[1])
		end)
	end
end
step("Restore", function()
	setSwitches(nil, nil)
	Rotation:SetTestOverrides(nil)
	Rotation:SetNextRound(nil, nil)
end)
note("Done", el())
]==]
s.Parent = game:GetService("ServerScriptService")
return "probe installed " .. #s.Source .. " bytes"
