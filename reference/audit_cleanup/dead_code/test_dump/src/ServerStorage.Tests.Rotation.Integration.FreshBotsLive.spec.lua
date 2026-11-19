--!strict
--[[
	Rotation/Integration/FreshBotsLive (Chat 44, user request 2026-10-04: "each round, the bots should have new
	usernames — and also new avatars") — two consecutive SHORT rotation rounds on the LIVE services (playtest,
	Server datamodel, through the DevBridge, which pauses the rotation; this spec switches it on with test
	overrides: NoRewards, short phases, a fixed seed):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Rotation/Integration/FreshBotsLive" })
	  1. round 1 starts with 2 x MinTeamSize bots (5 v 5); their looks are built on demand (the first round);
	  2. round 1 ends: its bots stay through the results (their rows carry their names) and the vote, while the
	     next round's looks are prebuilt (AvatarService:GetStagedLooks);
	  3. round 2: ALL its bots are new (ids, names never seen in round 1, new AvatarUserIds), each wears a real
	     avatar (template + Random / Friend look + AvatarUserId) already at the Intro (no Default look), every
	     one of them took a prebuilt look, 5 v 5;
	  4. frame times (Heartbeat dt) of Loading and Intro, and the swap's own cost (RotationService LastSwap /
	     LastRetire), are printed: "[FreshBotsLive] ...";
	  5. off again: no rotation bot, no prebuilt look left, the Studio profile unchanged.
	Leave the Studio player's input alone while it runs (about 70 s). Owner: Chat 44.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PER_TEAM = RotationConfig.MinTeamSize

-- (map voting 2026-10-22) FreeForAll joined the rotation (RotationConfig, D3) and these checks count two teams: the
-- rounds here use the rotation's maps with their team modes only (TestOverrides.Maps; MinTeamSize per map as live).
local function teamMaps(): { any }
	local maps: { any } = {}
	for _, entry in RotationConfig.Maps do
		local modes: { string } = {}
		for _, modeId in entry.Modes do
			local mode = ModeCatalog.Get(modeId)
			if mode ~= nil and mode.TeamType == "Teams" then
				table.insert(modes, modeId)
			end
		end
		table.insert(maps, { MapId = entry.MapId, Modes = modes, MinTeamSize = entry.MinTeamSize })
	end
	return maps
end

-- Short rounds; the results + vote (16.5 s with Ended) leave time to prebuild ten looks.
local OVERRIDES = {
	NoRewards = true,
	ResultsDuration = 10,
	VoteDuration = 6,
	Phases = { Loading = 1, Intro = 2.5, Ended = 0.5, Resetting = 0.5 },
	Seed = 44,
	Maps = teamMaps(), -- (map voting 2026-10-22)
}

type Snapshot = {
	Count: number,
	Ids: { [number]: boolean },
	Names: { [number]: string },
	AvatarUserIds: { [number]: number },
	Sources: { [number]: string },
	Templates: number, -- bots with a published template of their own
	Problems: { string },
}

type Frame = { T: number, Dt: number } -- os.clock() at the Heartbeat, the frame time it closes
-- PerfProbe labels reported (per-call maxima while round 2 is set up: who owns the slow frames)
local PROBE_LABELS = { "MatchService", "RespawnService", "CharacterService", "BotService", "RotationService", "PaintService" }

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("fresh bots live (needs a running playtest with the Studio player)", function() end)
		return
	end
	local S = QaKit.services({
		"RotationService",
		"MatchService",
		"AvatarService",
		"CharacterService",
		"ProgressionService",
		"DataService",
	})
	local connections: { any } = {} -- RBXScriptConnections and Signal connections

	local function progress(): { [string]: any }?
		local view = S.DataService:GetView(player)
		if view == nil then
			return nil
		end
		return { Level = view.Level, Xp = view.Xp, Currency = view.Currency, Matches = view.Stats.Matches }
	end

	local function teams(): { [number]: { Players: number, Humans: number, Bots: number } }
		local sizes = { [1] = { Players = 0, Humans = 0, Bots = 0 }, [2] = { Players = 0, Humans = 0, Bots = 0 } }
		for teamId, members in S.MatchService:GetRoster() do
			local size = sizes[teamId]
			if size ~= nil then
				for _, member in members do
					size.Players += 1
					if member.Kind == "Player" then
						size.Humans += 1
					else
						size.Bots += 1
					end
				end
			end
		end
		return sizes
	end

	-- The rotation's bots now: names, AvatarUserIds, what they wear (never yields or raises).
	local function snapshot(): Snapshot
		local snap: Snapshot = { Count = 0, Ids = {}, Names = {}, AvatarUserIds = {}, Sources = {}, Templates = 0, Problems = {} }
		for _, id in S.RotationService:GetBots() do
			snap.Count += 1
			snap.Ids[id] = true
			local combatant = S.CharacterService:GetCombatant(id)
			if combatant == nil then
				table.insert(snap.Problems, string.format("bot %d has no record", id))
				continue
			end
			local name = combatant.DisplayName
			if type(name) ~= "string" or #name == 0 then
				table.insert(snap.Problems, string.format("bot %d has a blank name", id))
			else
				snap.Names[id] = name
			end
			local avatarUserId = combatant.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)
			if type(avatarUserId) == "number" and avatarUserId > 0 then
				snap.AvatarUserIds[id] = avatarUserId
			end
			local template = S.AvatarService:GetTemplate(id)
			if template ~= nil and template.Name == tostring(id) then
				snap.Templates += 1
			end
			local look = S.AvatarService:GetLook(id)
			snap.Sources[id] = if look ~= nil then look.Source else "None"
		end
		return snap
	end

	local function allDressed(): boolean
		local snap = snapshot()
		return snap.Count == 2 * PER_TEAM and snap.Templates == snap.Count
	end

	local function cleanUp()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if S.RotationService:IsEnabled() then
			S.RotationService:SetEnabled(false)
		end
		S.RotationService:SetTestOverrides(nil)
		S.ProgressionService:SetTestMode(false)
	end

	t.afterEach(cleanUp)

	t.it("two short rounds: round 2 has all-new bots (names, AvatarUserIds) in real looks at its Intro, 5 v 5", function()
		-- The DevBridge just respawned the player (rotation paused): let the character settle first (AvatarMood).
		task.wait(3)
		S.ProgressionService:SetTestMode(true) -- belt and braces: the rounds are NoRewards anyway
		local profileBefore = progress()

		-- Round 2's Intro, seen at the very phase change (before anything can change a look), and the frame times.
		local watching = false
		local intro: Snapshot? = nil
		local introLooks: { [string]: any }? = nil
		local frames: { [string]: { Frame } } = {} -- per MatchService phase
		local phaseStart: { [string]: number } = {} -- os.clock() when round 2's phases began
		table.insert(
			connections,
			S.MatchService.PhaseChanged:Connect(function(newPhase: string, _old: string)
				if not watching then
					return
				end
				if phaseStart[newPhase] == nil then
					phaseStart[newPhase] = os.clock()
				end
				if newPhase == "Intro" and intro == nil then
					local ok, result = pcall(snapshot)
					intro = if ok then result else nil
					local okLooks, looks = pcall(function(): any
						return S.AvatarService:GetStagedLooks()
					end)
					introLooks = if okLooks then looks else nil
				end
			end)
		)
		table.insert(
			connections,
			RunService.Heartbeat:Connect(function(dt: number)
				if not watching then
					return
				end
				local phase = S.MatchService:GetPhase()
				local list = frames[phase]
				if list == nil then
					list = {}
					frames[phase] = list
				end
				table.insert(list, { T = os.clock(), Dt = dt })
			end)
		)

		S.RotationService:SetTestOverrides(OVERRIDES)
		S.RotationService:SetEnabled(true)

		-- Round 1: 5 v 5 bots, dressed on demand (the first round after the rotation starts)
		t.expect(QaKit.waitFor(function(): boolean
			return S.RotationService:GetState(player).Phase == "Round" and S.MatchService:GetPhase() == "Playing"
		end, 15)).toBe(true)
		t.expect(teams()[1]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(teams()[2]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		local dressed = QaKit.waitFor(allDressed, 60)
		t.expect(dressed).toBe(true)
		local first = snapshot()
		t.expect(first.Problems).toEqual({})
		local firstRound = S.MatchService:GetMatchId()
		local looksBefore = S.AvatarService:GetStagedLooks()

		-- Round 1 ends: its bots stay for the results and the vote; the next round's looks are prebuilt
		t.expect(S.MatchService:EndMatch("FreshBotsLive")).toBe(true) -- a Test round (NoRewards)
		t.expect(QaKit.waitFor(function(): boolean
			return S.RotationService:GetState(player).Phase == "Results"
		end, 10)).toBe(true)
		local results = S.MatchService:GetLastResults()
		local rows = 0
		for _, row in results.Combatants do
			if first.Ids[row.CombatantId] then
				rows += 1
				t.expect(row.DisplayName).toBe(first.Names[row.CombatantId]) -- the row carries the bot's name
				t.expect(row.AvatarUserId).toBe(first.AvatarUserIds[row.CombatantId])
			end
		end
		t.expect(rows).toBe(2 * PER_TEAM)
		local stagingStarted = os.clock()
		local stagedInTime = QaKit.waitFor(function(): boolean
			return S.AvatarService:GetStagedLooks().Ready >= 2 * PER_TEAM
		end, 16)
		local stagingSeconds = os.clock() - stagingStarted
		t.expect(stagedInTime).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			return S.RotationService:GetState(player).Phase == "Voting"
		end, 12)).toBe(true)
		local duringVote = snapshot()
		t.expect(duringVote.Count).toBe(2 * PER_TEAM)
		for id in duringVote.Ids do
			t.expect(first.Ids[id]).toBe(true) -- the vote still has round 1's bots
		end
		-- the prebuilt looks wait in the Avatars folder under staging names (clients ignore them)
		local folder = ReplicatedStorage:FindFirstChild(RigContract.AvatarsFolderName)
		local stagedTemplates = 0
		if folder ~= nil then
			for _, child in folder:GetChildren() do
				if string.sub(child.Name, 1, 6) == "Staged" then
					stagedTemplates += 1
					t.expect(child:GetAttribute(RigContract.TemplateAttributes.Ready)).toBe(true)
				end
			end
		end
		t.expect(stagedTemplates >= 2 * PER_TEAM).toBe(true)

		-- Round 2 (frame times and PerfProbe per-call maxima from the end of the vote to round 2's Playing)
		local probeWas = PerfProbe.IsEnabled()
		PerfProbe.Reset()
		PerfProbe.SetEnabled(true)
		watching = true
		local reachedPlaying = QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() == "Playing" and S.MatchService:GetMatchId() ~= firstRound
		end, 40)
		watching = false
		local probe = PerfProbe.Snapshot()
		PerfProbe.SetEnabled(probeWas)
		t.expect(reachedPlaying).toBe(true)
		local seen = intro
		t.expect(seen).never.toBeNil()
		if seen == nil then
			return
		end
		t.expect(seen.Problems).toEqual({})
		t.expect(seen.Count).toBe(2 * PER_TEAM)
		local firstNames: { [string]: boolean } = {}
		local firstAvatars: { [number]: boolean } = {}
		for id, name in first.Names do
			firstNames[string.lower(name)] = true
			local avatar = first.AvatarUserIds[id]
			if avatar ~= nil then
				firstAvatars[avatar] = true
			end
		end
		for id in seen.Ids do
			t.expect(first.Ids[id]).toBeNil() -- a new bot
			local name = seen.Names[id]
			t.expect(name).never.toBeNil()
			t.expect(firstNames[string.lower(name or "")]).toBeNil() -- a new name
			local avatar = seen.AvatarUserIds[id]
			t.expect(type(avatar)).toBe("number") -- a real avatar, thumbnail ready, at the Intro
			t.expect(firstAvatars[avatar or 0]).toBeNil() -- a new avatar
			local source = seen.Sources[id]
			t.expect(source == "Random" or source == "Friend").toBe(true)
		end
		t.expect(seen.Templates).toBe(seen.Count) -- every bot's own template exists at the Intro: no Default look
		t.expect(teams()[1]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		t.expect(teams()[2]).toEqual({ Players = PER_TEAM, Humans = 0, Bots = PER_TEAM })
		local looksAfter = S.AvatarService:GetStagedLooks()
		local handed = (looksAfter.Handed - looksBefore.Handed) + (looksAfter.Adopted - looksBefore.Adopted)
		t.expect(handed >= 2 * PER_TEAM).toBe(true) -- every new bot took a prebuilt look
		local described = S.RotationService:Describe()
		local swap = described.LastSwap or {}
		local retire = described.LastRetire or {}
		t.expect(swap.Spawned).toBe(2 * PER_TEAM)
		t.expect(retire.Retired).toBe(2 * PER_TEAM)

		-- per phase: frames, average and the three slowest frame times with their time into the phase (s)
		local function framesOf(phase: string): string
			local list = frames[phase]
			local start = phaseStart[phase]
			if list == nil or #list == 0 then
				return phase .. " -"
			end
			local total, over = 0, 0
			for _, frame in list do
				total += frame.Dt
				if frame.Dt > 1 / 30 then
					over += 1
				end
			end
			local sorted = table.clone(list)
			table.sort(sorted, function(a: Frame, b: Frame): boolean
				return a.Dt > b.Dt
			end)
			local top: { string } = {}
			for index = 1, math.min(3, #sorted) do
				local frame = sorted[index]
				table.insert(top, string.format("%.1f@+%.2f", frame.Dt * 1000, if start then frame.T - start else -1))
			end
			return string.format(
				"%s %d frames, dt avg %.1f ms, %d over 33 ms, slowest %s",
				phase,
				#list,
				total / #list * 1000,
				over,
				table.concat(top, " ")
			)
		end
		-- when the batches ran, in seconds into their phase (retire: Resetting, spawn: Loading)
		local function batchTimes(record: { [string]: any }, phase: string): string
			local at = record.At
			local start = phaseStart[phase]
			if type(at) ~= "table" or start == nil then
				return "-"
			end
			local parts: { string } = {}
			for _, when in at do
				table.insert(parts, string.format("+%.2f", when - start))
			end
			return table.concat(parts, " ")
		end
		local probeParts: { string } = {}
		for _, label in PROBE_LABELS do
			local entry = probe[label]
			if entry ~= nil then
				table.insert(probeParts, string.format("%s %.1f", label, entry.Max * 1000))
			end
		end
		print(
			string.format(
				"[FreshBotsLive] round change: retire batches %s (Resetting), spawn batches %s (Loading); PerfProbe max ms per call: %s",
				batchTimes(retire, "Resetting"),
				batchTimes(swap, "Loading"),
				table.concat(probeParts, ", ")
			)
		)
		local names: { string } = {}
		for _, name in seen.Names do
			table.insert(names, name)
		end
		table.sort(names)
		local sources: { [string]: number } = {}
		for _, source in seen.Sources do
			sources[source] = (sources[source] or 0) + 1
		end
		print(
			string.format(
				"[FreshBotsLive] round 2 bots at Intro: %d new, %d with own templates, sources Random %d Friend %d; prebuilt %d in %.1f s (stock at Intro: Ready %d, Building %d, Handed %d, Adopted %d); retire %d batches %.2f ms (max %.2f), spawn %d batches %.2f ms (max %.2f); %s; %s; %s; names: %s",
				seen.Count,
				seen.Templates,
				sources.Random or 0,
				sources.Friend or 0,
				2 * PER_TEAM,
				stagingSeconds,
				if introLooks then introLooks.Ready else -1,
				if introLooks then introLooks.Building else -1,
				looksAfter.Handed - looksBefore.Handed,
				looksAfter.Adopted - looksBefore.Adopted,
				tonumber(retire.Batches) or -1,
				tonumber(retire.Ms) or -1,
				tonumber(retire.MaxBatchMs) or -1,
				tonumber(swap.Batches) or -1,
				tonumber(swap.SpawnMs) or -1,
				tonumber(swap.MaxBatchMs) or -1,
				framesOf("Resetting"),
				framesOf("Loading"),
				framesOf("Intro"),
				table.concat(names, ", ")
			)
		)

		-- Off again: no rotation bot, no prebuilt look, the Studio profile unchanged
		S.RotationService:SetEnabled(false)
		t.expect(S.RotationService:GetBots()).toEqual({})
		t.expect(S.AvatarService:GetStagedLooks().Ready).toBe(0)
		t.expect(S.AvatarService:GetStagedLooks().Target).toBe(0)
		if profileBefore ~= nil then
			t.expect(progress()).toEqual(profileBefore)
		end
	end)
end
