--!strict
--[[
	Admin/MatchCommands (match helper, admin panel 2026-10-08; CONTRACT §4.2 / §4.4, PLAN §6): the round and
	server commands startround, endround, skip, time, map, mode, bots, clearink and announce, against fake
	Services and Effects only (no real round is started or ended, no remote fires, no profile is written).
	* definitions: group, prompts, ranges, confirm, span;
	* the round guard: every round command refuses while tests hold the rotation paused, inside a match phase
	  transition and without the engine API, and calls nothing then;
	* each command's calls and answers, rotation on and off; no round command pays rewards (endround NoRewards,
	  startround's own rounds NoRewards / Source "Test", time cut short NoRewards);
	* announce: filtered through FilterBroadcast, sent with FireAll as AdminAnnouncement, refused on a filter failure;
	* ranked rounds (live check 2026-10-08): RankedService rates them on MatchEnded whatever the Source, so
	  endround, time, startround, clearink and bots refuse them; skip, map, mode and announce don't touch the result;
	* the real pipeline (AdminService.new + the shared ArgTypes; skipped while they are missing): number ranges,
	  the confirm flag, the announce span.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local COMMANDS = AdminFolder.Commands
local Context = require(AdminFolder.Context) :: any

local ROUND_COMMANDS = { "startround", "endround", "skip", "time", "map", "mode", "bots", "clearink" }
local ALL = { "startround", "endround", "skip", "time", "map", "mode", "bots", "clearink", "announce" }
local ADMIN = 2353469988
local RANKED_GUARDED = { "endround", "time", "startround", "clearink", "bots" }

local function load(name: string): any
	local module = COMMANDS:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "missing command module " .. name)
	return (require :: any)(module)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

type Call = { Name: string, Args: { any } }

-- A fake game: MatchService, RotationService and friends as plain tables over `w` (the world state).
local function world(): any
	local w: any = {
		Phase = "Playing",
		Rotation = true,
		Suspended = false,
		Transitioning = false,
		TimeRemaining = 100,
		Settings = { ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza" },
		LastResults = nil,
		EndResult = true,
		EndError = nil,
		SkipResult = true,
		TimeResult = { true, nil },
		StartNext = { true, nil },
		SetNext = nil, -- function(mapId, modeId) -> (ok, reason)
		NextRound = nil,
		SkipVoteResult = { false, "NotVoting" },
		Overrides = { NoRewards = true, RoundDuration = 30 },
		StartError = nil,
		Missing = { Gone = true }, -- maps MapService doesn't have
		RankedActive = nil, -- RankedService:GetActiveMatch() (a ranked match it tracks)
		RankedError = nil,
		Calls = {} :: { Call },
	}
	local function record(name: string, ...: any)
		table.insert(w.Calls, { Name = name, Args = table.pack(...) })
	end
	w.Services = {
		CharacterService = {
			GetCombatantByPlayer = function(_self: any, _player: any): any
				return nil
			end,
		},
		MatchService = {
			GetPhase = function(_self: any): string
				return w.Phase
			end,
			IsTransitioning = function(_self: any): boolean
				return w.Transitioning
			end,
			GetMatchSettings = function(_self: any): any
				return w.Settings
			end,
			GetLastResults = function(_self: any): any
				return w.LastResults
			end,
			GetTimeRemaining = function(_self: any): number
				return w.TimeRemaining
			end,
			EndMatch = function(_self: any, reason: string, options: any): boolean
				record("EndMatch", reason, options)
				if w.EndError ~= nil then
					error(w.EndError)
				end
				return w.EndResult
			end,
			SkipPhase = function(_self: any, after: number?): boolean
				record("SkipPhase", after)
				return w.SkipResult
			end,
			SetTimeRemaining = function(_self: any, seconds: number, options: any): (boolean, string?)
				record("SetTimeRemaining", seconds, options)
				return w.TimeResult[1], w.TimeResult[2]
			end,
			StartMatch = function(_self: any, settings: any): string
				record("StartMatch", settings)
				if w.StartError ~= nil then
					error(w.StartError)
				end
				w.Phase = "Loading"
				w.Settings = { ModeId = settings.ModeId, MapId = settings.MapId }
				return "match-1"
			end,
		},
		RotationService = {
			IsEnabled = function(_self: any): boolean
				return w.Rotation
			end,
			IsSuspendedForTests = function(_self: any): boolean
				return w.Suspended
			end,
			StartNextRound = function(_self: any): (boolean, string?)
				record("StartNextRound")
				return w.StartNext[1], w.StartNext[2]
			end,
			SetNextRound = function(_self: any, mapId: string?, modeId: string?): (boolean, string?)
				record("SetNextRound", mapId, modeId)
				if w.SetNext ~= nil then
					return w.SetNext(mapId, modeId)
				end
				w.NextRound = { MapId = mapId, ModeId = modeId, Pinned = true }
				return true, nil
			end,
			GetNextRound = function(_self: any): any
				return w.NextRound
			end,
			SkipVote = function(_self: any): (boolean, string?)
				record("SkipVote")
				return w.SkipVoteResult[1], w.SkipVoteResult[2]
			end,
			Describe = function(_self: any): any
				return { Enabled = w.Rotation, Overrides = table.clone(w.Overrides) }
			end,
			SetTestOverrides = function(_self: any, overrides: any)
				record("SetTestOverrides", overrides)
				w.Overrides = overrides
			end,
		},
		RankedService = {
			GetActiveMatch = function(_self: any): any
				if w.RankedError ~= nil then
					error(w.RankedError)
				end
				return w.RankedActive
			end,
		},
		BotService = {
			FillTeams = function(_self: any, perTeam: number, difficulty: string)
				record("FillTeams", perTeam, difficulty)
			end,
		},
		TurfGridService = {
			ResetPaint = function(_self: any)
				record("ResetPaint")
			end,
		},
		PaintService = {
			ResetMatchStats = function(_self: any)
				record("ResetMatchStats")
			end,
		},
		MapService = {
			HasMap = function(_self: any, mapId: string): boolean
				return w.Missing[mapId] == nil
			end,
			SupportsMode = function(_self: any, mapId: string, _modeId: string): boolean
				return w.Missing[mapId] == nil
			end,
		},
		ModeService = {
			Get = function(_self: any, modeId: string): any
				return { Id = modeId }
			end,
		},
	}
	w.Filtered = {} :: { any }
	w.Announced = {} :: { any }
	w.FilterResult = nil -- nil: the text upper-cased; else { ok, text } or "error"
	w.Effects = {
		FilterBroadcast = function(text: string, fromUserId: number): (boolean, string)
			table.insert(w.Filtered, { Text = text, From = fromUserId })
			local result = w.FilterResult
			if result == "error" then
				error("TextService is down")
			elseif result ~= nil then
				return result[1], result[2]
			end
			return true, string.upper(text)
		end,
		FireAll = function(payload: any)
			table.insert(w.Announced, payload)
		end,
	}
	w.Caller = { UserId = ADMIN, Name = "LiamBorn", DisplayName = "Liam" }
	w.Env = {
		Caller = w.Caller,
		Players = { w.Caller },
		Teams = { { Id = 1, Name = "Lime" }, { Id = 2, Name = "Magenta" } },
		Bots = {},
		MapInfo = {
			{ Id = "TestArena", DisplayName = "Test Arena" },
			{ Id = "TidewaterPlaza", DisplayName = "Tidewater Plaza" },
		},
		ModeCatalog = {
			{ Id = "TeamDeathmatch", DisplayName = "Team Deathmatch" },
			{ Id = "CaptureTheFlag", DisplayName = "Capture the Flag" },
			{ Id = "TurfWar", DisplayName = "Turf War" },
		},
	}
	return w
end

local function names(w: any): { string }
	local list: { string } = {}
	for _, call in w.Calls do
		table.insert(list, call.Name)
	end
	return list
end

local function callNamed(w: any, name: string): { any }?
	for _, call in w.Calls do
		if call.Name == name then
			return call.Args
		end
	end
	return nil
end

-- Runs a command like the dispatcher does after parsing: Guards in order, then Run; the result normalized.
local function run(w: any, name: string, ...: any): any
	local def = load(name)
	local ctx = Context.new({
		Caller = w.Caller,
		Command = def,
		Args = table.pack(...),
		Raw = {},
		IsStudio = false,
		DryRun = false,
		Services = w.Services,
		Actions = nil,
		Admins = nil,
		Audit = nil,
		Effects = w.Effects,
		Env = w.Env,
		Limits = nil,
		Catalog = function(): any
			return { Version = 1, Commands = {} }
		end,
		Logger = { Info = function(...: any) end },
	})
	for _, guard in def.Guards or {} do
		local refusal = guard(ctx)
		if refusal ~= nil then
			return { Ok = false, Text = refusal, Guarded = true }
		end
	end
	return Context.normalize(def.Run(ctx, ...))
end

local function contains(text: string, part: string): boolean
	return string.find(text, part, 1, true) ~= nil
end

return function(t: TestKit.Context)
	t.describe("definitions", function()
		t.it("are Match commands named after their modules, with plain-data prompts", function()
			for _, name in ALL do
				local def = load(name)
				t.expect(def.Name).toBe(name)
				t.expect(def.Group).toBe("Match")
				t.expect(type(def.Run)).toBe("function")
				t.expect(type(def.Order)).toBe("number")
				t.expect(#def.Description <= 120).toBe(true)
				for _, arg in def.Args or {} do
					for _, value in arg do
						t.expect(type(value) ~= "function").toBe(true)
					end
				end
			end
		end)

		t.it("ask for the right things", function()
			local time = load("time").Args
			t.expect(#time).toBe(1)
			t.expect(time[1].Type).toBe("Number")
			t.expect(time[1].Options.Min).toBe(5)
			t.expect(time[1].Options.Max).toBe(600)
			local bots = load("bots").Args
			t.expect(bots[1].Type).toBe("Number")
			t.expect(bots[1].Options.Min).toBe(0)
			t.expect(bots[1].Options.Max).toBe(8)
			t.expect(load("map").Args[1].Type).toBe("Map")
			t.expect(load("mode").Args[1].Type).toBe("Mode")
			local endround = load("endround")
			t.expect(endround.Confirm).toBe(true)
			t.expect(endround.Args[1].Type).toBe("Team")
			t.expect(endround.Args[1].Optional).toBe(true)
			local announce = load("announce").Args
			t.expect(#announce).toBe(1)
			t.expect(announce[1].Type).toBe("Text")
			t.expect(announce[1].Options.Span).toBe(true)
			for _, name in { "startround", "skip", "clearink" } do
				t.expect(#(load(name).Args or {})).toBe(0)
			end
		end)
	end)

	t.describe("the round guard", function()
		t.it("refuses every round command while tests hold the rotation paused, and calls nothing", function()
			for _, name in ROUND_COMMANDS do
				local w = world()
				w.Suspended = true
				local result = run(w, name, 60)
				t.expect(result.Ok).toBe(false)
				t.expect(contains(result.Text, "Tests are running")).toBe(true)
				t.expect(#w.Calls).toBe(0)
			end
		end)

		t.it("refuses every round command inside a match phase transition, and calls nothing", function()
			for _, name in ROUND_COMMANDS do
				local w = world()
				w.Transitioning = true
				local result = run(w, name, 60)
				t.expect(result.Ok).toBe(false)
				t.expect(contains(result.Text, "changing phase")).toBe(true)
				t.expect(#w.Calls).toBe(0)
			end
		end)

		t.it("fails closed without the engine API", function()
			for _, name in ROUND_COMMANDS do
				local w = world()
				w.Services.RotationService.IsSuspendedForTests = nil
				local result = run(w, name, 60)
				t.expect(result.Ok).toBe(false)
				t.expect(#w.Calls).toBe(0)
			end
		end)

		t.it("lets announce through while tests run (it is not a round command)", function()
			local w = world()
			w.Suspended = true
			w.Transitioning = true
			t.expect(run(w, "announce", "hi").Ok).toBe(true)
		end)
	end)

	t.describe("ranked rounds", function()
		t.it("endround, time, startround, clearink and bots refuse a match whose settings say Ranked, and call nothing", function()
			for _, name in RANKED_GUARDED do
				local w = world()
				w.Settings = { ModeId = "TurfWar", MapId = "TidewaterPlaza", Ranked = true }
				local result = run(w, name, 60)
				t.expect(result.Ok).toBe(false)
				t.expect(result.Guarded).toBe(true)
				t.expect(contains(result.Text, "ranked")).toBe(true)
				t.expect(#w.Calls).toBe(0)
			end
		end)

		t.it("also refuse while RankedService tracks a ranked match (rotation off too)", function()
			for _, name in RANKED_GUARDED do
				for _, rotation in { true, false } do
					local w = world()
					w.Rotation = rotation
					w.RankedActive = { MatchId = "ranked-1", QueueId = "RankedTurfWar", ModeId = "TurfWar", Dev = true }
					local result = run(w, name, 60)
					t.expect(result.Ok).toBe(false)
					t.expect(contains(result.Text, "ranked")).toBe(true)
					t.expect(#w.Calls).toBe(0)
				end
			end
		end)

		t.it("fail closed when the ranked check can't run", function()
			for _, name in RANKED_GUARDED do
				local missing = world()
				missing.Services.MatchService.GetMatchSettings = nil
				t.expect(run(missing, name, 60).Ok).toBe(false)
				t.expect(#missing.Calls).toBe(0)
				local raising = world()
				raising.Services.MatchService.GetMatchSettings = function(_self: any): any
					error("no machine")
				end
				local raised = run(raising, name, 60)
				t.expect(raised.Ok).toBe(false)
				t.expect(contains(raised.Text, "ranked")).toBe(true)
				local broken = world()
				broken.RankedError = "ranked is down"
				t.expect(run(broken, name, 60).Ok).toBe(false)
				t.expect(#broken.Calls).toBe(0)
			end
		end)

		t.it("an unranked round (Ranked false or missing, no tracked match) is not affected", function()
			local w = world()
			w.Settings = { ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", Ranked = false }
			t.expect(run(w, "endround", nil).Ok).toBe(true)
			t.expect(callNamed(w, "EndMatch")).never.toBeNil()
		end)

		t.it("skip, map, mode and announce still work on a ranked round (they never touch its result)", function()
			local function ranked(): any
				local w = world()
				w.Settings = { ModeId = "TurfWar", MapId = "TidewaterPlaza", Ranked = true }
				w.RankedActive = { MatchId = "ranked-1" }
				return w
			end
			local intro = ranked()
			intro.Phase = "Intro"
			t.expect(run(intro, "skip").Ok).toBe(true)
			t.expect(run(ranked(), "map", "TidewaterPlaza").Ok).toBe(true)
			t.expect(run(ranked(), "mode", "TeamDeathmatch").Ok).toBe(true)
			t.expect(run(ranked(), "announce", "gg").Ok).toBe(true)
		end)
	end)

	t.describe("startround", function()
		t.it("rotation on: the next round now (the old one is abandoned: no results, no rewards)", function()
			local w = world()
			local result = run(w, "startround")
			t.expect(result.Ok).toBe(true)
			t.expect(names(w)).toEqual({ "StartNextRound" })
			t.expect(result.Text).toBe("Started the next round: Team Deathmatch on Tidewater Plaza")
		end)

		t.it("rotation on: passes the rotation's refusal on", function()
			local w = world()
			w.StartNext = { false, "Busy" }
			local result = run(w, "startround")
			t.expect(result.Ok).toBe(false)
			t.expect(contains(result.Text, "changing phase")).toBe(true)
		end)

		t.it("rotation off: StartMatch from the lobby on the last round's mode and map, bots, no rewards", function()
			local w = world()
			w.Rotation = false
			w.Phase = "Lobby"
			w.LastResults = { ModeId = "TeamDeathmatch", MapId = "TestArena" }
			local result = run(w, "startround")
			t.expect(result.Ok).toBe(true)
			local args = callNamed(w, "StartMatch") :: { any }
			t.expect(args[1]).toEqual({ ModeId = "TeamDeathmatch", MapId = "TestArena", BotFill = true, NoRewards = true, Source = "Test" })
			t.expect(callNamed(w, "StartNextRound")).toBeNil()
			t.expect(contains(result.Text, "no rewards")).toBe(true)
		end)

		t.it("rotation off: falls back to MatchConfig.AutoRotation when the last round can't be played", function()
			local w = world()
			w.Rotation = false
			w.Phase = "Waiting"
			w.LastResults = { ModeId = "CaptureTheFlag", MapId = "Gone" }
			t.expect(run(w, "startround").Ok).toBe(true)
			local settings = (callNamed(w, "StartMatch") :: { any })[1]
			t.expect(settings.ModeId).toBe(MatchConfig.AutoRotation[1].ModeId)
			t.expect(settings.MapId).toBe(MatchConfig.AutoRotation[1].MapId)
			t.expect(settings.NoRewards).toBe(true)
			t.expect(settings.Source).toBe("Test")
		end)

		t.it("rotation off: only from Waiting / Lobby, and a refused StartMatch answers a failure", function()
			local w = world()
			w.Rotation = false
			local result = run(w, "startround")
			t.expect(result.Ok).toBe(false)
			t.expect(callNamed(w, "StartMatch")).toBeNil()
			local failing = world()
			failing.Rotation = false
			failing.Phase = "Lobby"
			failing.StartError = "no"
			t.expect(run(failing, "startround").Ok).toBe(false)
		end)
	end)

	t.describe("endround", function()
		t.it("ends the round with NoRewards and the mode's winner", function()
			local w = world()
			local result = run(w, "endround", nil)
			t.expect(result.Ok).toBe(true)
			local args = callNamed(w, "EndMatch") :: { any }
			t.expect(args[1]).toBe("Ended by an admin")
			t.expect(args[2]).toEqual({ NoRewards = true })
			t.expect(result.Text).toBe("Ended the round (no rewards)")
		end)

		t.it("passes a forced winner and names the team", function()
			local w = world()
			local result = run(w, "endround", 2)
			t.expect(result.Ok).toBe(true)
			t.expect((callNamed(w, "EndMatch") :: { any })[2]).toEqual({ Winner = 2, NoRewards = true })
			t.expect(result.Text).toBe("Ended the round: Magenta wins (no rewards)")
		end)

		t.it("refuses when there is nothing to end, and when EndMatch says no or raises", function()
			for _, phase in { "Waiting", "Lobby", "Ended", "Results", "Resetting" } do
				local w = world()
				w.Phase = phase
				t.expect(run(w, "endround", nil).Ok).toBe(false)
				t.expect(#w.Calls).toBe(0)
			end
			local refused = world()
			refused.EndResult = false
			t.expect(run(refused, "endround", nil).Ok).toBe(false)
			local raised = world()
			raised.EndError = "options.Winner needs a team mode"
			local result = run(raised, "endround", 1)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Lime can't win this round")
		end)
	end)

	t.describe("skip", function()
		t.it("never skips play", function()
			for _, phase in { "Playing", "FinalPhase" } do
				local w = world()
				w.Phase = phase
				t.expect(run(w, "skip").Ok).toBe(false)
				t.expect(#w.Calls).toBe(0)
			end
		end)

		t.it("skips a timed phase with SkipPhase", function()
			local w = world()
			w.Phase = "Intro"
			local result = run(w, "skip")
			t.expect(result.Ok).toBe(true)
			t.expect(names(w)).toEqual({ "SkipPhase" })
			t.expect(result.Text).toBe("Skipped the intro")
			local none = world()
			none.Phase = "Waiting"
			none.SkipResult = false
			t.expect(run(none, "skip").Ok).toBe(false)
		end)

		t.it("rotation on, Results: opens or locks the vote, then skips the results once it locked", function()
			local opened = world()
			opened.Phase = "Results"
			opened.SkipVoteResult = { true, "Opened" }
			t.expect(run(opened, "skip").Text).toBe("Skipped the results: the map vote is open")
			t.expect(names(opened)).toEqual({ "SkipVote" })
			local locked = world()
			locked.Phase = "Results"
			locked.SkipVoteResult = { true, "Locked" }
			t.expect(contains(run(locked, "skip").Text, "Locked the map vote")).toBe(true)
			t.expect(names(locked)).toEqual({ "SkipVote" })
			local after = world()
			after.Phase = "Results"
			t.expect(run(after, "skip").Text).toBe("Skipped the results")
			t.expect(names(after)).toEqual({ "SkipVote", "SkipPhase" })
			local off = world()
			off.Phase = "Results"
			off.Rotation = false
			t.expect(run(off, "skip").Ok).toBe(true)
			t.expect(names(off)).toEqual({ "SkipPhase" })
		end)
	end)

	t.describe("time", function()
		t.it("cutting the round short pays no rewards", function()
			local w = world()
			w.TimeRemaining = 200
			local result = run(w, "time", 60)
			t.expect(result.Ok).toBe(true)
			local args = callNamed(w, "SetTimeRemaining") :: { any }
			t.expect(args[1]).toBe(60)
			t.expect(args[2]).toEqual({ NoRewards = true })
			t.expect(result.Text).toBe("1:00 left in the round (cut short: no rewards this round)")
		end)

		t.it("lengthening keeps the rewards", function()
			local w = world()
			w.TimeRemaining = 30
			local result = run(w, "time", 300)
			t.expect((callNamed(w, "SetTimeRemaining") :: { any })[2]).toEqual({ NoRewards = false })
			t.expect(result.Text).toBe("5:00 left in the round")
		end)

		t.it("explains a refusal", function()
			local w = world()
			w.TimeResult = { false, "NotLive" }
			local result = run(w, "time", 60)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("The round timer only runs while the round is played")
		end)
	end)

	t.describe("map and mode", function()
		t.it("need the rotation", function()
			for _, name in { "map", "mode" } do
				local w = world()
				w.Rotation = false
				t.expect(run(w, name, "TestArena").Ok).toBe(false)
				t.expect(callNamed(w, "SetNextRound")).toBeNil()
			end
		end)

		t.it("map pins the map and keeps a pinned mode the map hosts", function()
			local w = world()
			w.NextRound = { ModeId = "CaptureTheFlag", Pinned = true }
			local result = run(w, "map", "TidewaterPlaza")
			t.expect(result.Ok).toBe(true)
			t.expect((callNamed(w, "SetNextRound") :: { any })[1]).toBe("TidewaterPlaza")
			t.expect((callNamed(w, "SetNextRound") :: { any })[2]).toBe("CaptureTheFlag")
			t.expect(result.Text).toBe("Next round: Capture the Flag on Tidewater Plaza")
		end)

		t.it("map drops a pinned mode the map can't host, and explains an unknown map", function()
			local w = world()
			w.NextRound = { ModeId = "CaptureTheFlag", Pinned = true }
			w.SetNext = function(mapId: string?, modeId: string?): (boolean, string?)
				if modeId ~= nil then
					return false, "MapCannotHostMode"
				end
				w.NextRound = { MapId = mapId, Pinned = true }
				return true, nil
			end
			local result = run(w, "map", "TestArena")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Next round: Test Arena")
			local unknown = world()
			unknown.SetNext = function(): (boolean, string?)
				return false, "UnknownMap"
			end
			local refused = run(unknown, "map", "TestArena")
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toBe("Test Arena can't host a rotation round")
		end)

		t.it("mode pins the mode, keeps a pinned map that hosts it, and explains an unknown mode", function()
			local w = world()
			w.NextRound = { MapId = "TestArena", Pinned = true }
			local result = run(w, "mode", "TeamDeathmatch")
			t.expect(result.Ok).toBe(true)
			t.expect((callNamed(w, "SetNextRound") :: { any })[1]).toBe("TestArena")
			t.expect(result.Text).toBe("Next round: Team Deathmatch on Test Arena")
			local refused = world()
			refused.SetNext = function(): (boolean, string?)
				return false, "UnknownMode"
			end
			local answer = run(refused, "mode", "TurfWar")
			t.expect(answer.Ok).toBe(false)
			t.expect(answer.Text).toBe("No rotation map hosts Turf War")
		end)
	end)

	t.describe("bots", function()
		t.it("rotation on: MinTeamSize merged into the test overrides (nothing else is lost)", function()
			local w = world()
			local result = run(w, "bots", 4)
			t.expect(result.Ok).toBe(true)
			t.expect((callNamed(w, "SetTestOverrides") :: { any })[1]).toEqual({ NoRewards = true, RoundDuration = 30, MinTeamSize = 4 })
			t.expect(callNamed(w, "FillTeams")).toBeNil()
		end)

		t.it("rotation off: BotService:FillTeams with the default difficulty", function()
			local w = world()
			w.Rotation = false
			t.expect(run(w, "bots", 3).Ok).toBe(true)
			local args = callNamed(w, "FillTeams") :: { any }
			t.expect(args[1]).toBe(3)
			t.expect(args[2]).toBe(BotConfig.DefaultDifficulty)
		end)
	end)

	t.describe("clearink", function()
		t.it("wipes the paint and the turf count", function()
			local w = world()
			t.expect(run(w, "clearink").Ok).toBe(true)
			t.expect(names(w)).toEqual({ "ResetPaint", "ResetMatchStats" })
		end)
	end)

	t.describe("announce", function()
		t.it("filters the text for broadcast and sends AdminAnnouncement to everyone", function()
			local w = world()
			local result = run(w, "announce", "gg everyone")
			t.expect(result.Ok).toBe(true)
			t.expect(w.Filtered).toEqual({ { Text = "gg everyone", From = ADMIN } })
			t.expect(w.Announced).toEqual({ { Kind = "AdminAnnouncement", Text = "GG EVERYONE", Data = { From = "Liam" } } })
		end)

		t.it("refuses and sends nothing when filtering fails", function()
			for _, outcome in { { false, "Couldn't filter the text" } :: any, "error", { true, "   " } } do
				local w = world()
				w.FilterResult = outcome
				local result = run(w, "announce", "hello")
				t.expect(result.Ok).toBe(false)
				t.expect(contains(result.Text, "wasn't sent")).toBe(true)
				t.expect(#w.Announced).toBe(0)
			end
		end)
	end)

	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	if ArgTypes == nil or ArgWalk == nil then
		t.skip("the real pipeline (needs Shared.Admin.ArgTypes / ArgWalk)", function() end)
		return
	end

	t.describe("the real pipeline (AdminService.new, the shared ArgTypes)", function()
		local AdminService = require(AdminFolder) :: any

		local function runtime(w: any): any
			w.Warnings = {}
			local commands = {}
			for _, name in ALL do
				table.insert(commands, COMMANDS[name])
			end
			local caller: any = w.Caller
			caller.GetAttribute = function(_self: any, _key: string): any
				return nil
			end
			return AdminService.new({
				Admins = { ADMIN },
				Commands = commands,
				ArgTypes = ArgTypes,
				ArgWalk = ArgWalk,
				Services = w.Services,
				Actions = false,
				Logger = { Info = function(...: any) end },
				Warn = function(message: string)
					table.insert(w.Warnings, message)
				end,
				Register = function(_name: string, _handler: any): any
					return function() end
				end,
				Effects = {
					IsStudio = function(): boolean
						return false
					end,
					Now = function(): number
						return 5000
					end,
					Fire = function(_player: any, _payload: any) end,
					FireAll = w.Effects.FireAll,
					FilterBroadcast = w.Effects.FilterBroadcast,
					GetEnv = function(_caller: any): any
						return w.Env
					end,
				},
			})
		end

		t.it("checks the time range before anything runs", function()
			local w = world()
			local r = runtime(w)
			t.expect(r:Dispatch(w.Caller, "time", { 700 }).Ok).toBe(false)
			t.expect(r:Dispatch(w.Caller, "time", { 2 }).Ok).toBe(false)
			t.expect(callNamed(w, "SetTimeRemaining")).toBeNil()
			t.expect(r:Dispatch(w.Caller, "time", { 90 }).Ok).toBe(true)
			t.expect((callNamed(w, "SetTimeRemaining") :: { any })[1]).toBe(90)
			t.expect(w.Warnings).toEqual({})
		end)

		t.it("ends a round only with the confirm flag", function()
			local w = world()
			local r = runtime(w)
			t.expect(r:Dispatch(w.Caller, "endround", {}).Ok).toBe(false)
			t.expect(callNamed(w, "EndMatch")).toBeNil()
			t.expect(r:Dispatch(w.Caller, "endround", { true }).Ok).toBe(true)
			t.expect((callNamed(w, "EndMatch") :: { any })[2]).toEqual({ NoRewards = true })
			local withWinner = world()
			t.expect(runtime(withWinner):Dispatch(withWinner.Caller, "endround", { 1, true }).Ok).toBe(true)
			t.expect((callNamed(withWinner, "EndMatch") :: { any })[2]).toEqual({ Winner = 1, NoRewards = true })
			local badTeam = world()
			t.expect(runtime(badTeam):Dispatch(badTeam.Caller, "endround", { 7, true }).Ok).toBe(false)
			t.expect(callNamed(badTeam, "EndMatch")).toBeNil()
		end)

		t.it("refuses endround on a ranked round even with the confirm flag", function()
			local w = world()
			w.Settings = { ModeId = "TurfWar", MapId = "TidewaterPlaza", Ranked = true }
			local result = runtime(w):Dispatch(w.Caller, "endround", { true })
			t.expect(result.Ok).toBe(false)
			t.expect(callNamed(w, "EndMatch")).toBeNil()
			t.expect(w.Warnings).toEqual({})
		end)

		t.it("joins an announcement's span slots before filtering", function()
			local w = world()
			local r = runtime(w)
			local result = r:Dispatch(w.Caller, "announce", { "the next round ", "starts soon" })
			t.expect(result.Ok).toBe(true)
			t.expect(w.Filtered[1].Text).toBe("the next round starts soon")
			t.expect(w.Announced[1].Text).toBe("THE NEXT ROUND STARTS SOON")
			t.expect(r:Dispatch(w.Caller, "announce", { "   " }).Ok).toBe(false)
		end)
	end)
end
