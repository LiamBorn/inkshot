--!strict
--[[
	SpawnZoneProbe — where bots spend a live round (Chat 45: "bots camp the enemy spawn"). Reads only replicated
	state (ReplicatedStorage.Combatants records, Workspace.BotCharacters, the active map's SpawnPoint pads and flag
	models) plus the Studio DevBridge "Perf" BotInfo text (modes, BotService tick), so it also runs in the
	`execute_luau` Server VM next to the game (no service is required):

		local Probe = require(game.ServerStorage.Tests.Bots.Support.SpawnZoneProbe)
		Probe.Start("after-SpecArena-TDM", 240)   -- samples once per second while the match phase is live
		Probe.Report()                           -- text; Probe.IsRunning(), Probe.Stop()

	Per second, every living bot's feet: the share of bot-time within 20 / 40 / 60 studs (horizontal) of its ENEMY
	pad top (40 = the Deathmatch spawn zone, BotConfig.Tactics), within 40 of its own pad, the thirds of the field
	(progress 0 own pad .. 1 enemy pad), per bot the share inside 40 and its longest continuous stay. Events (record
	attribute signals): kills per team and per minute, spawn kills (a death within SPAWN_KILL_WINDOW seconds of the
	victim's spawn), victims inside 40 of their own pad, killers inside 40 of the victim's pad, spawn protection
	periods (SpawnProtected true -> false), spawns without protection, HP lost while protected; stuck bots (within
	3 studs for more than 10 s while alive); flags taken / captured / returned (Capture the Flag); every 5 s the
	bots' modes (all, and inside 40 of the enemy pad) and the BotService tick (10 s windows).
	Owner: Chat 45.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local RADII = { 20, 40, 60 }
local MAIN = 2 -- RADII[MAIN]: the camp zone
local STILL_STUDS, STILL_SECONDS = 3, 10
local SPAWN_KILL_WINDOW = 3

type Death = { Id: number, Team: number?, Time: number, SinceSpawn: number, Pos: Vector3? }
type Kill = { Id: number, Team: number?, Time: number, Pos: Vector3? }
type Bot = { Samples: number, InMain: number, Run: number, MaxRun: number, Visits5: number, Anchor: Vector3?, AnchorAt: number, Flagged: boolean }
type FlagPrev = { Away: boolean, Pos: Vector3 }

type State = {
	Label: string,
	Seconds: number,
	Running: boolean,
	StartedAt: number,
	LiveSeconds: number,
	BotSamples: number,
	InZone: { number },
	InOwnZone: number,
	Thirds: { Own: number, Mid: number, Enemy: number },
	PerBot: { [number]: Bot },
	Deaths: { Death },
	Kills: { Kill },
	Spawns: number,
	ProtOn: { [number]: number },
	ProtDur: { number },
	ProtectedHits: number,
	SpawnedWithoutProt: number,
	LastSpawn: { [number]: number },
	Stuck: { Incidents: number, Longest: number, Open: { string } },
	ModesAll: { [string]: number },
	ModesZone: { [string]: number },
	Ticks: { { number } },
	Errors: { string },
	Conns: { [Instance]: { RBXScriptConnection } },
	Flags: { Taken: number, Captures: number, Returns: number, Cache: { Model }?, CacheAt: number, Prev: { [Model]: FlagPrev } },
	MapId: string,
	ModeId: string,
	Pads: number,
}

local SpawnZoneProbe = {}

local state: State? = nil

local function live(): boolean
	local phase = ReplicatedStorage:GetAttribute("MatchPhase")
	return phase == "Playing" or phase == "FinalPhase"
end

local function flat(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function note(s: State, message: any)
	if #s.Errors < 10 then
		table.insert(s.Errors, tostring(message))
	end
end

local function pads(): { [number]: Vector3 }
	local result: { [number]: Vector3 } = {}
	local map = Workspace:FindFirstChild("ActiveMap")
	for _, pad in CollectionService:GetTagged("SpawnPoint") do
		if pad:IsA("BasePart") and (map == nil or pad:IsDescendantOf(map)) then
			local team = pad:GetAttribute("TeamId")
			if type(team) == "number" then
				result[team] = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
			end
		end
	end
	return result
end

local function positionOf(id: number): Vector3?
	local folder = Workspace:FindFirstChild("BotCharacters")
	if folder ~= nil then
		for _, model in folder:GetChildren() do
			if model:IsA("Model") and model:GetAttribute("CombatantId") == id then
				return model:GetPivot().Position
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player:GetAttribute("CombatantId") == id and character ~= nil then
			return character:GetPivot().Position
		end
	end
	return nil
end

local function records(): { Instance }
	local folder = ReplicatedStorage:FindFirstChild("Combatants")
	return if folder ~= nil then folder:GetChildren() else {}
end

local function number(value: any): number?
	return if type(value) == "number" then value else nil
end

local function watch(s: State, record: Instance)
	local id = number(record:GetAttribute("Id"))
	if id == nil or s.Conns[record] ~= nil then
		return
	end
	local combatantId = id :: number
	local conns: { RBXScriptConnection } = {}
	s.Conns[record] = conns
	local lastHP = number(record:GetAttribute("HP"))
	local lastKills = number(record:GetAttribute("Kills")) or 0
	table.insert(conns, record:GetAttributeChangedSignal("Alive"):Connect(function()
		if not s.Running then
			return
		end
		local ok, problem = pcall(function()
			local now = os.clock()
			if record:GetAttribute("Alive") == true then
				s.LastSpawn[combatantId] = now
				if live() then
					s.Spawns += 1
					task.delay(0.25, function()
						if record:GetAttribute("SpawnProtected") ~= true and s.ProtOn[combatantId] == nil then
							s.SpawnedWithoutProt += 1
						end
					end)
				end
			elseif live() then
				local spawnAt = s.LastSpawn[combatantId]
				table.insert(s.Deaths, {
					Id = combatantId,
					Team = number(record:GetAttribute("TeamId")),
					Time = now,
					SinceSpawn = if spawnAt ~= nil then now - spawnAt else math.huge,
					Pos = positionOf(combatantId),
				})
			end
		end)
		if not ok then
			note(s, problem)
		end
	end))
	table.insert(conns, record:GetAttributeChangedSignal("Kills"):Connect(function()
		if not s.Running then
			return
		end
		local kills = number(record:GetAttribute("Kills")) or 0
		if kills > lastKills and live() then
			table.insert(s.Kills, {
				Id = combatantId,
				Team = number(record:GetAttribute("TeamId")),
				Time = os.clock(),
				Pos = positionOf(combatantId),
			})
		end
		lastKills = kills
	end))
	table.insert(conns, record:GetAttributeChangedSignal("SpawnProtected"):Connect(function()
		if not s.Running then
			return
		end
		local now = os.clock()
		if record:GetAttribute("SpawnProtected") == true then
			s.ProtOn[combatantId] = now
		else
			local on = s.ProtOn[combatantId]
			if on ~= nil then
				table.insert(s.ProtDur, now - on)
			end
			s.ProtOn[combatantId] = nil
		end
	end))
	table.insert(conns, record:GetAttributeChangedSignal("HP"):Connect(function()
		if not s.Running then
			return
		end
		local hp = number(record:GetAttribute("HP"))
		if hp ~= nil and lastHP ~= nil and hp < (lastHP :: number) and record:GetAttribute("SpawnProtected") == true then
			s.ProtectedHits += 1
		end
		lastHP = hp
	end))
end

local function flagModels(s: State): { Model }
	local flags = s.Flags
	local now = os.clock()
	local cache = flags.Cache
	local valid = cache ~= nil and now - flags.CacheAt < 10
	if valid and cache ~= nil then
		for _, model in cache do
			if model.Parent == nil then
				valid = false
			end
		end
	end
	if not valid then
		local found: { Model } = {}
		local map = Workspace:FindFirstChild("ActiveMap")
		if map ~= nil then
			for _, descendant in map:GetDescendants() do
				if
					descendant:IsA("Model")
					and type(descendant:GetAttribute("TeamId")) == "number"
					and descendant:FindFirstChild("Pole") ~= nil
					and descendant:FindFirstChild("Base") ~= nil
				then
					table.insert(found, descendant)
				end
			end
		end
		flags.Cache = found
		flags.CacheAt = now
		return found
	end
	return cache :: { Model }
end

local function sampleFlags(s: State)
	local flags = s.Flags
	local homes: { [number]: Vector3 } = {}
	local models = flagModels(s)
	for _, model in models do
		homes[model:GetAttribute("TeamId") :: number] = (model:FindFirstChild("Base") :: BasePart).Position
	end
	for _, model in models do
		local team = model:GetAttribute("TeamId") :: number
		local position = (model:FindFirstChild("Pole") :: BasePart).Position
		local home: Vector3? = homes[team]
		local otherHome: Vector3? = homes[3 - team]
		local away = home ~= nil and flat(position, home) > 12
		local previous = flags.Prev[model]
		if previous ~= nil then
			if away and not previous.Away then
				flags.Taken += 1
			elseif not away and previous.Away then
				if otherHome ~= nil and flat(previous.Pos, otherHome) < 30 then
					flags.Captures += 1
				else
					flags.Returns += 1
				end
			end
		end
		flags.Prev[model] = { Away = away, Pos = position }
	end
end

local function sampleBotInfo(s: State)
	local server = ServerScriptService:FindFirstChild("Server")
	local bridge = if server ~= nil then server:FindFirstChild("DevBridge") else nil
	if bridge == nil or not bridge:IsA("BindableFunction") then
		return
	end
	local ok, text = pcall(function(): any
		return (bridge :: BindableFunction):Invoke("Perf", { Command = "BotInfo" })
	end)
	if not ok or type(text) ~= "string" then
		note(s, "BotInfo " .. tostring(text))
		return
	end
	local padTops = pads()
	local folder = ReplicatedStorage:FindFirstChild("Combatants")
	for line in string.gmatch(text, "[^\n]+") do
		local id, alive, mode, x, y, z =
			string.match(line, "^(%d+) %S+ %S+ alive=(%S+) active=%S+ mode=(%S+) .* feet=%(([%-%d]+),([%-%d]+),([%-%d]+)%)")
		if id ~= nil and alive == "true" and mode ~= nil then
			s.ModesAll[mode] = (s.ModesAll[mode] or 0) + 1
			local record = if folder ~= nil then folder:FindFirstChild(id) else nil
			local team = if record ~= nil then number(record:GetAttribute("TeamId")) else nil
			local enemyPad = if team ~= nil then padTops[3 - team] else nil
			local feet = Vector3.new(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
			if enemyPad ~= nil and flat(feet, enemyPad) < RADII[MAIN] then
				s.ModesZone[mode] = (s.ModesZone[mode] or 0) + 1
			end
		end
		local average, p95 = string.match(line, "^tick avg ([%d%.]+) p95 ([%d%.]+)")
		if average ~= nil then
			table.insert(s.Ticks, { tonumber(average) or 0, tonumber(p95) or 0 })
		end
	end
end

local function sample(s: State, dt: number)
	if not live() then
		return
	end
	s.MapId = tostring(ReplicatedStorage:GetAttribute("MapId"))
	s.ModeId = tostring(ReplicatedStorage:GetAttribute("ModeId"))
	s.LiveSeconds += dt
	local flagsOk, flagsProblem = pcall(function()
		sampleFlags(s)
	end)
	if not flagsOk then
		note(s, flagsProblem)
	end
	local padTops = pads()
	s.Pads = 0
	for _ in padTops do
		s.Pads += 1
	end
	local now = os.clock()
	for _, record in records() do
		watch(s, record)
		local id = number(record:GetAttribute("Id"))
		if record:GetAttribute("Kind") ~= "Bot" or id == nil then
			continue
		end
		local botId = id :: number
		local bot = s.PerBot[botId]
		if bot == nil then
			bot = { Samples = 0, InMain = 0, Run = 0, MaxRun = 0, Visits5 = 0, Anchor = nil, AnchorAt = 0, Flagged = false }
			s.PerBot[botId] = bot
		end
		if record:GetAttribute("Alive") ~= true then
			bot.Anchor = nil
			if bot.Run >= 5 then
				bot.Visits5 += 1
			end
			bot.Run = 0
			continue
		end
		local position = positionOf(botId)
		local team = number(record:GetAttribute("TeamId"))
		if position == nil or team == nil then
			continue
		end
		local feet = position :: Vector3
		local enemyPad: Vector3?, ownPad: Vector3? = padTops[3 - (team :: number)], padTops[team :: number]
		if enemyPad == nil or ownPad == nil then
			continue
		end
		s.BotSamples += 1
		bot.Samples += 1
		local toEnemy = flat(feet, enemyPad)
		for index, radius in RADII do
			if toEnemy < radius then
				s.InZone[index] += 1
			end
		end
		if flat(feet, ownPad) < RADII[MAIN] then
			s.InOwnZone += 1
		end
		local progress = 1 - toEnemy / math.max(flat(ownPad, enemyPad), 1)
		if progress < 1 / 3 then
			s.Thirds.Own += 1
		elseif progress > 2 / 3 then
			s.Thirds.Enemy += 1
		else
			s.Thirds.Mid += 1
		end
		if toEnemy < RADII[MAIN] then
			bot.InMain += 1
			bot.Run += dt
			bot.MaxRun = math.max(bot.MaxRun, bot.Run)
		else
			if bot.Run >= 5 then
				bot.Visits5 += 1
			end
			bot.Run = 0
		end
		local anchor = bot.Anchor
		if anchor == nil or flat(feet, anchor) >= STILL_STUDS or math.abs(feet.Y - anchor.Y) >= STILL_STUDS then
			bot.Anchor = feet
			bot.AnchorAt = now
			bot.Flagged = false
		elseif now - bot.AnchorAt > STILL_SECONDS then
			local length = now - bot.AnchorAt
			if not bot.Flagged then
				bot.Flagged = true
				s.Stuck.Incidents += 1
				table.insert(s.Stuck.Open, string.format("%d@(%.0f,%.0f,%.0f)", botId, feet.X, feet.Y, feet.Z))
			end
			s.Stuck.Longest = math.max(s.Stuck.Longest, length)
		end
	end
end

-- Stops the sampling and the record listeners (the report stays).
function SpawnZoneProbe.Stop()
	local s = state
	if s == nil then
		return
	end
	s.Running = false
	for _, conns in s.Conns do
		for _, connection in conns do
			connection:Disconnect()
		end
	end
	table.clear(s.Conns)
end

function SpawnZoneProbe.IsRunning(): boolean
	return state ~= nil and (state :: State).Running
end

-- Starts a probe for `seconds` of live match time (a running probe is stopped first).
function SpawnZoneProbe.Start(label: string, seconds: number): string
	SpawnZoneProbe.Stop()
	local s: State = {
		Label = label,
		Seconds = seconds,
		Running = true,
		StartedAt = os.clock(),
		LiveSeconds = 0,
		BotSamples = 0,
		InZone = { 0, 0, 0 },
		InOwnZone = 0,
		Thirds = { Own = 0, Mid = 0, Enemy = 0 },
		PerBot = {},
		Deaths = {},
		Kills = {},
		Spawns = 0,
		ProtOn = {},
		ProtDur = {},
		ProtectedHits = 0,
		SpawnedWithoutProt = 0,
		LastSpawn = {},
		Stuck = { Incidents = 0, Longest = 0, Open = {} },
		ModesAll = {},
		ModesZone = {},
		Ticks = {},
		Errors = {},
		Conns = {},
		Flags = { Taken = 0, Captures = 0, Returns = 0, Cache = nil, CacheAt = 0, Prev = {} },
		MapId = "?",
		ModeId = "?",
		Pads = 0,
	}
	state = s
	task.spawn(function()
		local last = os.clock()
		local nextInfo = last + 5
		while s.Running and os.clock() - s.StartedAt < seconds + 180 do
			task.wait(1)
			local now = os.clock()
			local dt = math.min(now - last, 2)
			last = now
			local ok, problem = pcall(function()
				sample(s, dt)
			end)
			if not ok then
				note(s, problem)
			end
			if now >= nextInfo then
				nextInfo = now + 5
				if live() then
					local infoOk, infoProblem = pcall(function()
						sampleBotInfo(s)
					end)
					if not infoOk then
						note(s, infoProblem)
					end
				end
			end
			if s.LiveSeconds >= seconds then
				s.Running = false
			end
		end
		if state == s then
			SpawnZoneProbe.Stop()
		end
	end)
	return "probe started: " .. label
end

-- The measurements so far (text).
function SpawnZoneProbe.Report(): string
	local s = state
	if s == nil then
		return "no probe"
	end
	local lines: { string } = {}
	local function add(text: string)
		table.insert(lines, text)
	end
	local samples = math.max(s.BotSamples, 1)
	add(string.format("[%s] map=%s mode=%s live=%.0fs botSamples=%d pads=%d running=%s", s.Label, s.MapId, s.ModeId, s.LiveSeconds, s.BotSamples, s.Pads, tostring(s.Running)))
	add(string.format(
		"enemy-zone share: r20 %.1f%%  r40 %.1f%%  r60 %.1f%% | own-zone(r40) %.1f%% | thirds own %.0f%% mid %.0f%% enemy %.0f%%",
		100 * s.InZone[1] / samples,
		100 * s.InZone[2] / samples,
		100 * s.InZone[3] / samples,
		100 * s.InOwnZone / samples,
		100 * s.Thirds.Own / samples,
		100 * s.Thirds.Mid / samples,
		100 * s.Thirds.Enemy / samples
	))
	local maxRun, visits = 0, 0
	local perBot: { string } = {}
	for id, bot in s.PerBot do
		visits += bot.Visits5 + (if bot.Run >= 5 then 1 else 0)
		maxRun = math.max(maxRun, bot.MaxRun)
		table.insert(perBot, string.format("%d:%.0f%%/%.0fs", id, 100 * bot.InMain / math.max(bot.Samples, 1), bot.MaxRun))
	end
	add("per bot (r40 share / longest stay): " .. table.concat(perBot, " "))
	add(string.format("longest continuous r40 stay %.0fs, stays >= 5 s: %d", maxRun, visits))
	local spawnKills, campKills, victimsNearPad = 0, 0, 0
	local padTops = pads()
	for _, death in s.Deaths do
		if death.SinceSpawn <= SPAWN_KILL_WINDOW then
			spawnKills += 1
		end
		local victimPad = if death.Team ~= nil then padTops[death.Team :: number] else nil
		if victimPad ~= nil and death.Pos ~= nil and flat(death.Pos :: Vector3, victimPad) < RADII[MAIN] then
			victimsNearPad += 1
		end
		for _, kill in s.Kills do
			if math.abs(kill.Time - death.Time) < 0.5 and kill.Team ~= death.Team then
				if victimPad ~= nil and kill.Pos ~= nil and flat(kill.Pos :: Vector3, victimPad) < RADII[MAIN] then
					campKills += 1
				end
				break
			end
		end
	end
	local byTeam: { [number]: number } = {}
	for _, kill in s.Kills do
		local team = kill.Team or 0
		byTeam[team] = (byTeam[team] or 0) + 1
	end
	add(string.format(
		"kills %d (team1 %d, team2 %d) = %.1f/min; deaths %d; spawn kills (<= %ds after spawn) %d; victims within r40 of own pad %d; killer within r40 of victim's pad %d",
		#s.Kills,
		byTeam[1] or 0,
		byTeam[2] or 0,
		#s.Kills / math.max(s.LiveSeconds / 60, 1e-3),
		#s.Deaths,
		SPAWN_KILL_WINDOW,
		spawnKills,
		victimsNearPad,
		campKills
	))
	local sum, low, high = 0, math.huge, 0
	for _, duration in s.ProtDur do
		sum += duration
		low = math.min(low, duration)
		high = math.max(high, duration)
	end
	add(string.format(
		"spawns %d; protection periods %d avg %.2fs min %.2fs max %.2fs; spawned without protection %d; HP lost while protected %d",
		s.Spawns,
		#s.ProtDur,
		if #s.ProtDur > 0 then sum / #s.ProtDur else 0,
		if #s.ProtDur > 0 then low else 0,
		high,
		s.SpawnedWithoutProt,
		s.ProtectedHits
	))
	add(string.format("stuck (still > %ds while alive): %d incidents, longest %.1fs %s", STILL_SECONDS, s.Stuck.Incidents, s.Stuck.Longest, table.concat(s.Stuck.Open, " ")))
	local modes, zone = {}, {}
	for mode, count in s.ModesAll do
		table.insert(modes, mode .. "=" .. count)
	end
	for mode, count in s.ModesZone do
		table.insert(zone, mode .. "=" .. count)
	end
	add(string.format("modes (5 s samples) all: %s | inside r40: %s", table.concat(modes, " "), table.concat(zone, " ")))
	local averageSum, p95Sum = 0, 0
	for _, tick in s.Ticks do
		averageSum += tick[1]
		p95Sum += tick[2]
	end
	add(string.format(
		"BotService tick (10 s windows, %d samples): avg %.3f ms, p95 %.3f ms",
		#s.Ticks,
		averageSum / math.max(#s.Ticks, 1),
		p95Sum / math.max(#s.Ticks, 1)
	))
	add(string.format("flags: taken %d, captures %d, returns/resets %d", s.Flags.Taken, s.Flags.Captures, s.Flags.Returns))
	if #s.Errors > 0 then
		add("probe errors: " .. table.concat(s.Errors, " | "))
	end
	return table.concat(lines, "\n")
end

return SpawnZoneProbe
