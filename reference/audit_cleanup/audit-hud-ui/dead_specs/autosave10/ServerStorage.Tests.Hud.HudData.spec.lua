--!strict
-- Hud/HudData — the match HUD's data path: Store (records -> entries, teams / inks, scores with gains,
-- rotation), Bindings on a preview source (records added / changed / removed, the viewer's attributes,
-- match attributes, valid and malformed messages) and MatchHud's screen policy (which designer screen
-- shows for deployed / lobby players, results, the vote, a hidden HUD, the map key).
-- (2026-10-22, map voting; reference/map_voting/build/mv-flow/CHANGES.md) The new vote's client flow: a match server
-- keeps only its own vote (Source "Match"), the RequestMapVote payload by the screen's design, Notify MapVote to the
-- store and the screen, ClickVote with option ids, a lobby viewer kept out of the round end (D4), and the podium hold
-- (D6: RoundEnd keeps the show's last shot while the vote shows, ends it after; MatchHud passes Hold).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local MatchHud = require(MatchHudFolder)
local RoundEnd = require(MatchHudFolder.RoundEnd) -- (2026-10-22, map voting D6) the podium hold
local Store = require(MatchHudFolder.Store)

local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens

local function flush()
	task.wait() -- Instance signals may be deferred
end

local function record(parent: Instance, id: number, attributes: { [string]: any }): Folder
	local folder = Instance.new("Folder")
	folder.Name = tostring(id)
	for name, value in attributes do
		folder:SetAttribute(name, value)
	end
	folder.Parent = parent
	return folder
end

-- A store with the viewer (id 1) on team 1 in a live round.
local function liveStore(deployed: boolean?): Store.Store
	local store = Store.new()
	store:ApplyAttribute(1, ATTR.TeamId, 1)
	store:ApplyAttribute(2, ATTR.TeamId, 2)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	if deployed ~= nil then
		store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, deployed)
	end
	store:SetMatchAttribute(Keys.MatchAttributes.MatchId, "m1")
	store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
	return store
end

local function shown(wanted: { [string]: boolean }): { string }
	local list: { string } = {}
	for name, want in wanted do
		if want then
			table.insert(list, name)
		end
	end
	table.sort(list)
	return list
end

------------------------------------------------------------------------------------------------
-- (2026-10-22, map voting) helpers for the new vote's client flow
------------------------------------------------------------------------------------------------

local RESULTS_M1: any = table.freeze({
	MatchId = "m1",
	ModeId = "TeamDeathmatch",
	MapId = "X",
	DurationPlayed = 1,
	Winner = { Kind = "Draw", Reason = "" },
	Teams = {},
	Combatants = {},
})

-- A preview folder: the viewer (1, team 1) deployed or not, the match "m1" in `phase`.
local function voteFolder(deployed: boolean, phase: string): (Folder, Folder, BindableEvent)
	local root = Instance.new("Folder")
	local folder = Bindings.ensurePreviewFolder(root)
	local player = folder:FindFirstChild("Player") :: Folder
	player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	player:SetAttribute(Keys.PlayerAttributes.Deployed, deployed)
	local match = folder:FindFirstChild("Match") :: Folder
	match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
	match:SetAttribute(Keys.MatchAttributes.MatchPhase, phase)
	record(folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder, 1, { [ATTR.TeamId] = 1 })
	return root, folder, folder:FindFirstChild("Events") :: BindableEvent
end

-- Two options on map "T" (CTF, TDM), open for `seconds`.
local function modeVote(seconds: number): any
	return {
		Options = {
			{ Id = "T:CaptureTheFlag", MapId = "T", ModeId = "CaptureTheFlag", DisplayName = "T", Replay = true, Votes = 0, Voters = {} },
			{ Id = "T:TeamDeathmatch", MapId = "T", ModeId = "TeamDeathmatch", DisplayName = "T", Votes = 0, Voters = {} },
		},
		EndsAt = workspace:GetServerTimeNow() + seconds,
	}
end

-- A vote screen stand-in: its Inspect().Design, the cards Click finds, OnVoteAnswer when `answers`.
local function fakeVoting(design: string?, cards: { string }, answers: boolean?): any
	local screen: any = { Clicks = {}, Answers = {}, Resets = 0, Steps = 0 }
	function screen.Inspect(_s: any): { [string]: any }
		return { Design = design, Open = true }
	end
	function screen.Click(_s: any, id: string): boolean
		if table.find(cards, id) == nil then
			return false
		end
		table.insert(screen.Clicks, id)
		return true
	end
	if answers then
		function screen.OnVoteAnswer(_s: any, data: any)
			table.insert(screen.Answers, data)
		end
	end
	function screen.Reset(_s: any)
		screen.Resets += 1
	end
	function screen.Step(_s: any, _frame: any)
		screen.Steps += 1
	end
	function screen.GetDefaultSelection(_s: any): any
		return nil
	end
	function screen.Destroy(_s: any) end
	return screen
end

-- A RoundEnd stand-in that records every Step input.
local function fakeRoundEnd(): any
	local fake: any = { Inputs = {} }
	function fake.Step(_s: any, input: any): any
		table.insert(fake.Inputs, input)
		return { Judge = false, Board = false, Mvp = false, Meter = false, Top5 = false }
	end
	function fake.Reset(_s: any) end
	function fake.Inspect(_s: any): any
		return { Active = false }
	end
	function fake.NoteResults(_s: any) end
	function fake.BeginEnding(_s: any) end
	return fake
end

-- (D6) RoundEnd over fake show screens and a fake 3D stage (like MatchEnd/RoundEndShow's rig; no wipe screen: cuts).
local function holdRig(holdUnderVote: boolean?): any
	local rig: any = { Log = {}, Steps = {}, Resets = 0 }
	local store = Store.new()
	store:SetTeam(1, "Lemon", Color3.new(1, 1, 0))
	store:SetTeam(2, "Grape", Color3.new(0.5, 0, 1))
	for id = 1, 6 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	local function screen(name: string): any
		local s: any = {}
		function s.Prepare(_s: any) end
		function s.Render(_s: any) end
		function s.Reset(_s: any)
			rig.Resets += 1
			table.insert(rig.Log, name .. ":Reset")
		end
		function s.GetCardPoints(_s: any): { Vector2 }
			return { Vector2.new(960, 820), Vector2.new(680, 770), Vector2.new(1240, 770) }
		end
		function s.GetButtons(_s: any): { GuiButton }
			return {}
		end
		function s.Inspect(_s: any): { [string]: any }
			return {}
		end
		return s
	end
	local mvp, meter, top5 = screen("Mvp"), screen("Meter"), screen("Top5")
	local show: any = {}
	function show.SetMap(_s: any) end
	function show.PrepareMvp(_s: any) end
	function show.PrepareLineup(_s: any) end
	function show.FeetPoints(_s: any): { Vector2 }
		return {}
	end
	function show.Enter(_s: any, kind: string)
		table.insert(rig.Log, "Enter:" .. kind)
	end
	function show.Step(_s: any, kind: string)
		rig.Steps[kind] = (rig.Steps[kind] or 0) + 1
	end
	function show.Leave(_s: any)
		table.insert(rig.Log, "Leave")
	end
	function show.Inspect(_s: any): { [string]: any }
		return {}
	end
	rig.Store = store
	rig.RoundEnd = RoundEnd.new({
		Store = store,
		Judge = function(): any
			return nil
		end,
		Results = function(): any
			return nil
		end,
		PlayCue = function(_cue: string): boolean?
			return true
		end,
		StopCue = function(_cue: string, _fade: number?) end,
		Mvp = function(): any
			return mvp
		end,
		Meter = function(): any
			return meter
		end,
		Top5 = function(): any
			return top5
		end,
		Show = function(): any
			return show
		end,
		WipeScreen = function(): ScreenGui?
			return nil
		end,
		InkColor = function(): Color3
			return Color3.new(1, 1, 0)
		end,
		Viewport = function(): Vector2?
			return Vector2.new(1920, 1080)
		end,
		Sound = function(): boolean
			return false
		end,
		HoldUnderVote = holdUnderVote,
	})
	return rig
end

-- (D6) The round's results for the rig (with the show's Showcase unless `plain`).
local function holdResults(rig: any, matchId: string, plain: boolean?)
	local rows = {}
	for id = 1, 6 do
		table.insert(rows, { CombatantId = id, TeamId = if id % 2 == 1 then 1 else 2, Score = id, Kills = id, Deaths = 1, Assists = 0, TurfPoints = 0, Medals = {}, Left = false })
	end
	local function entry(id: number, rank: number): any
		return {
			CombatantId = id,
			TeamId = if id % 2 == 1 then 1 else 2,
			Rank = rank,
			Score = 1000 - 100 * rank,
			Kills = 7 - rank,
			Deaths = 1,
			Assists = 0,
			Captures = 0,
			Returns = 0,
			Headshots = 0,
			Dominations = 0,
			BestStreak = 2,
			Awards = { "Top5" },
			AwardValues = { 0 },
			DisplayName = "Shown" .. id,
		}
	end
	rig.Store:OnMatchState({ MatchId = matchId, Phase = "Results", ModeId = "TeamDeathmatch", MapId = "SpecArena", Overtime = false, Data = {} } :: any)
	rig.Store.Results = {
		MatchId = matchId,
		ModeId = "TeamDeathmatch",
		MapId = "SpecArena",
		DurationPlayed = 600,
		Winner = { Kind = "Team", TeamId = 1, Reason = "Score limit" },
		Teams = { { TeamId = 1, Score = 40 }, { TeamId = 2, Score = 31 } },
		Combatants = rows,
		Showcase = if plain then nil else {
			Version = 1,
			Mvp = 5,
			Spot = "AlphaStage",
			Top = { entry(5, 1), entry(4, 2), entry(3, 3) },
			Teams = {
				{ TeamId = 1, Kills = 9, Assists = 0, Deaths = 3, Captures = 0 },
				{ TeamId = 2, Kills = 6, Assists = 0, Deaths = 3, Captures = 0 },
			},
		},
	} :: any
	rig.RoundEnd:NoteResults()
end

-- (D6) Steps the rig's RoundEnd with `input` (Results / Hold) until its clock reaches `untilT`; the last wants.
local function holdStep(rig: any, untilT: number, results: boolean, hold: boolean?): any
	local wants: any = nil
	local steps = 0
	repeat
		steps += 1
		wants = rig.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = results, Hold = hold, Device = "KeyboardMouse" })
	until (rig.RoundEnd:Inspect().T or 0) >= untilT or steps > 2000
	return wants
end

return function(t: TestKit.Context)
	t.describe("Store", function()
		t.it("keeps typed entries, bumps versions and survives removal for names", function()
			local store = Store.new()
			local roster = store.RosterVersion
			store:ApplyAttribute(5, ATTR.DisplayName, "Kelp")
			store:ApplyAttribute(5, ATTR.Kills, 3)
			store:ApplyAttribute(5, ATTR.WeaponPrimary, "InkAK")
			store:ApplyAttribute(5, ATTR.ActiveSlot, 7) -- clamped to 3
			store:ApplyAttribute(5, ATTR.HP, "bad")
			local entry = store:Get(5) :: Store.Combatant
			t.expect(entry.Name).toBe("Kelp")
			t.expect(entry.Kills).toBe(3)
			t.expect(entry.Weapons[1]).toBe("InkAK")
			t.expect(entry.ActiveSlot).toBe(3)
			t.expect(entry.HP).toBe(0)
			t.expect(store.RosterVersion).toBeGreaterThan(roster)
			store:MarkRemoved(5)
			t.expect(entry.Present).toBe(false)
			t.expect(store:Name(5)).toBe("Kelp")
			t.expect(#store:Participants()).toBe(0)
			t.expect(store:Name(99)).toBe("Player 99")
		end)

		t.it("colours teams and inks with fallbacks, and reports score gains", function()
			local store = Store.new()
			store:SetTeam(1, "Sun", Color3.new(1, 1, 0))
			store:ApplyAttribute(3, ATTR.TeamId, 1)
			store:ApplyAttribute(3, ATTR.PaintOwnerId, 1)
			t.expect(store:TeamName(1)).toBe("Sun")
			t.expect(store:TeamName(2)).toBe("Bravo")
			t.expect(store:InkColor(3)).toBe(Color3.new(1, 1, 0))
			local colors = store.ColorVersion
			store:SetOwnerColor(1, Color3.new(0, 0, 1))
			t.expect(store:InkColor(3)).toBe(Color3.new(0, 0, 1))
			t.expect(store.ColorVersion).toBeGreaterThan(colors)
			local first = store:OnScores({ MatchId = "m", Hidden = false, Teams = { { Id = 1, Score = 4 } }, Combatants = { { Id = 3, Score = 2 } } })
			t.expect(first[3]).toBeNil() -- no earlier score: no gain
			local second = store:OnScores({ MatchId = "m", Hidden = false, Teams = { { Id = 1, Score = 5 } }, Combatants = { { Id = 3, Score = 3 } } })
			t.expect(second[3]).toBe(1)
			t.expect(store.Match.TeamScores[1]).toBe(5)
		end)
	end)

	t.describe("Bindings", function()
		t.it("follows records, the viewer and the match of a source, and its messages, until destroyed", function()
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder) :: Folder
			local teams = folder:FindFirstChild(Keys.Instances.TeamsFolder) :: Folder
			local team = Instance.new("Folder")
			team.Name = "1"
			team:SetAttribute(Keys.TeamAttributes.DisplayName, "Lime")
			team:SetAttribute(Keys.TeamAttributes.Color, Color3.new(0, 1, 0))
			team.Parent = teams
			local existing = record(combatants, 1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Kills] = 2 })
			local player = folder:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local match = folder:FindFirstChild("Match") :: Folder
			match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			local store = Store.new()
			local received: { string } = {}
			local binding = Bindings.bind(store, Bindings.preview(folder), function(name: string)
				table.insert(received, name)
			end)
			t.expect(store:Name(1)).toBe("Me")
			t.expect(store.Player.CombatantId).toBe(1)
			t.expect(store.Player.Deployed).toBe(true)
			t.expect(store.Match.Phase).toBe("Playing")
			t.expect(store:TeamColor(1)).toBe(Color3.new(0, 1, 0))
			t.expect((store:Local() :: Store.Combatant).Kills).toBe(2)

			existing:SetAttribute(ATTR.Kills, 3)
			record(combatants, 2, { [ATTR.DisplayName] = "Bot", [ATTR.TeamId] = 2 })
			match:SetAttribute(Keys.MatchAttributes.ModeId, "TeamDeathmatch")
			flush()
			t.expect((store:Get(1) :: Store.Combatant).Kills).toBe(3)
			t.expect(store:Name(2)).toBe("Bot")
			t.expect(store.Match.ModeId).toBe("TeamDeathmatch")
			t.expect(#store:Participants()).toBe(2)

			local events = folder:FindFirstChild("Events") :: BindableEvent
			events:Fire("MatchScoreUpdated", { MatchId = "m", Hidden = false, Teams = { { Id = 1, Score = 7 } }, Combatants = {} })
			events:Fire("CombatantEliminated", "malformed")
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "Y", Deployed = false })
			flush()
			t.expect(store.Match.TeamScores[1]).toBe(7)
			t.expect(received).toEqual({ "MatchScoreUpdated", "RotationStateChanged" })
			t.expect(store.Player.Deployed).toBe(false) -- RotationState.Deployed is per recipient

			local removed = combatants:FindFirstChild("2") :: Instance
			removed:Destroy()
			flush()
			t.expect((store:Get(2) :: Store.Combatant).Present).toBe(false)
			binding:Destroy()
			t.expect(binding:IsBound()).toBe(false)
			existing:SetAttribute(ATTR.Kills, 9)
			flush()
			t.expect((store:Get(1) :: Store.Combatant).Kills).toBe(3)
			root:Destroy()
		end)

		t.it("validates message shapes", function()
			t.expect(Bindings.validate("CombatFeedback", { VictimId = 2, Amount = 30 })).toBe(true)
			t.expect(Bindings.validate("CombatFeedback", { VictimId = 2 })).toBe(false)
			t.expect(Bindings.validate("MatchResults", { MatchId = "m" })).toBe(false)
			t.expect(Bindings.validate("RotationStateChanged", { Phase = 3 })).toBe(false)
			t.expect(Bindings.validate("Notify", "text")).toBe(false)
			-- (2026-10-22, map voting B11) a vote answer carries its Data
			t.expect(Bindings.validate("Notify", { Kind = "MapVote" })).toBe(false)
			t.expect(Bindings.validate("Notify", { Kind = "MapVote", Data = { Ok = true } })).toBe(true)
		end)
	end)

	t.describe("screen policy", function()
		t.it("shows the HUD and combat text to a deployed player in a running round", function()
			local wanted = MatchHud.wanted(liveStore(true), true, false, nil, nil)
			t.expect(shown(wanted)).toEqual({ SCREENS.CombatTextScreen, SCREENS.GameplayHUDScreen })
			local map = MatchHud.wanted(liveStore(true), true, true, nil, nil)
			t.expect(map[SCREENS.StageMapScreen]).toBe(true)
		end)

		t.it("shows nothing in the lobby, or while a menu hides the HUD", function()
			t.expect(#shown(MatchHud.wanted(liveStore(false), true, false, nil, nil))).toBe(0)
			t.expect(#shown(MatchHud.wanted(liveStore(true), false, true, nil, nil))).toBe(0)
		end)

		t.it("falls back to the record's team while no rotation writes Deployed", function()
			local store = liveStore(nil)
			t.expect(MatchHud.isDeployed(store)).toBe(true)
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Waiting")
			t.expect(MatchHud.isDeployed(store)).toBe(false)
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
			store:ApplyAttribute(1, ATTR.TeamId, 0)
			t.expect(MatchHud.isDeployed(store)).toBe(false)
		end)

		t.it("shows the results until LOBBY, then the vote unless closed", function()
			local store = liveStore(true)
			store.Results = { MatchId = "m1", ModeId = "TeamDeathmatch", MapId = "X", DurationPlayed = 1, Winner = { Kind = "Draw", Reason = "" }, Teams = {}, Combatants = {} }
			store:OnRotation({ Phase = "Results", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true }, 0)
			local results = MatchHud.wanted(store, true, false, nil, nil)
			t.expect(shown(results)).toEqual({ SCREENS.ResultsScreen })
			t.expect(#shown(MatchHud.wanted(store, true, false, "m1", nil))).toBe(0) -- LOBBY pressed
			t.expect(shown(MatchHud.wanted(store, false, false, nil, nil))).toEqual({ SCREENS.ResultsScreen }) -- above menus
			local vote = { Options = { { MapId = "X", DisplayName = "X", Votes = 0, Voters = {} } }, EndsAt = 50 }
			store:OnRotation({ Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			t.expect(shown(MatchHud.wanted(store, true, false, nil, nil))).toEqual({ SCREENS.MapVotingScreen })
			t.expect(#shown(MatchHud.wanted(store, true, false, nil, 50))).toBe(0) -- closed for this vote
			store:OnRotation({ Phase = "Loading", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			t.expect(MatchHud.wanted(store, true, false, nil, nil)[SCREENS.MapVotingScreen]).toBe(true) -- winner reveal
		end)

		t.it("uses MatchPhase Results for the results screen without a rotation", function()
			local store = liveStore(nil)
			store.Results = { MatchId = "m1", ModeId = "TeamDeathmatch", MapId = "X", DurationPlayed = 1, Winner = { Kind = "Draw", Reason = "" }, Teams = {}, Combatants = {} }
			t.expect(MatchHud.wanted(store, true, false, nil, nil)[SCREENS.ResultsScreen]).toBe(false)
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Results")
			t.expect(shown(MatchHud.wanted(store, true, false, nil, nil))).toEqual({ SCREENS.ResultsScreen })
		end)

		t.it("(Chat 43) the round end: the end callout and the judge on the JudgingScreen, then the board", function()
			local store = liveStore(true)
			store:OnRotation({ Phase = "Round", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true }, 0)
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Ended")
			t.expect(MatchHud.endingWanted(store, 0.5)).toBe(true)
			t.expect(MatchHud.endingWanted(store, 7)).toBe(false) -- never waits for results forever
			t.expect(MatchHud.endingWanted(store, nil)).toBe(false)
			local ending = MatchHud.wanted(store, true, false, nil, nil, false, { Judge = true, Board = false })
			t.expect(ending[SCREENS.JudgingScreen]).toBe(true)
			t.expect(ending[SCREENS.GameplayHUDScreen]).toBe(true) -- the frozen round stays under the callout
			-- the rotation's results: the judge first, the board when the round end opens it
			store.Results = { MatchId = "m1", ModeId = "TeamDeathmatch", MapId = "X", DurationPlayed = 1, Winner = { Kind = "Team", TeamId = 2, Reason = "Score limit" }, Teams = {}, Combatants = {} }
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Results")
			t.expect(MatchHud.endingWanted(store, 2.7)).toBe(true) -- the rotation's Results may come a step later
			store:OnRotation({ Phase = "Results", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true }, 0)
			t.expect(MatchHud.endingWanted(store, 2.7)).toBe(false)
			t.expect(shown(MatchHud.wanted(store, true, false, nil, nil, false, { Judge = true, Board = false }))).toEqual({ SCREENS.JudgingScreen })
			t.expect(shown(MatchHud.wanted(store, true, false, nil, nil, false, { Judge = true, Board = true }))).toEqual({
				SCREENS.JudgingScreen,
				SCREENS.ResultsScreen,
			})
			t.expect(shown(MatchHud.wanted(store, true, false, "m1", nil, false, { Judge = false, Board = false }))).toEqual({}) -- LOBBY
			local showResults, showVote = MatchHud.resultsLayers(store, nil, nil)
			t.expect(showResults).toBe(true)
			t.expect(showVote).toBe(false)
			-- a previous round's results never show again (two rounds in a row)
			store.Results = { MatchId = "m0", ModeId = "TeamDeathmatch", MapId = "X", DurationPlayed = 1, Winner = { Kind = "Draw", Reason = "" }, Teams = {}, Combatants = {} }
			t.expect(MatchHud.wanted(store, true, false, nil, nil, false, { Judge = false, Board = true })[SCREENS.ResultsScreen]).toBe(false)
			t.expect((MatchHud.resultsLayers(store, nil, nil))).toBe(false)
		end)

		t.it("(Chat 43) a vote panel closed with X stays closed for that vote, also when an early lock moves EndsAt", function()
			local store = liveStore(false)
			local vote: any = { Options = { { MapId = "X", DisplayName = "X", Votes = 0, Voters = {} } }, EndsAt = 50 }
			store:OnRotation({ Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			t.expect(MatchHud.voteOpen(store)).toBe(true)
			t.expect(MatchHud.wanted(store, true, false, nil, true)[SCREENS.MapVotingScreen]).toBe(false)
			vote.EndsAt = 45 -- every human voted: the lock moved up
			t.expect(MatchHud.wanted(store, true, false, nil, true)[SCREENS.MapVotingScreen]).toBe(false)
			t.expect(MatchHud.wanted(store, true, false, nil, 50)[SCREENS.MapVotingScreen]).toBe(true) -- older callers: an EndsAt
			t.expect(MatchHud.wanted(store, true, false, nil, nil)[SCREENS.MapVotingScreen]).toBe(true)
			vote.WinnerMapId = "X"
			store:OnRotation({ Phase = "Loading", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote }, 0)
			t.expect(MatchHud.voteOpen(store)).toBe(false)
		end)
	end)

	t.describe("(Chat 43) MatchHud vote panel close / reopen (preview source)", function()
		t.it("X closes the panel and asks for the lobby; the VOTE plate reopens it while the vote runs; a new vote starts open", function()
			local root = Instance.new("Folder")
			local folder = Bindings.ensurePreviewFolder(root)
			local player = folder:FindFirstChild("Player") :: Folder
			player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
			player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
			local closed = 0
			local hud = MatchHud.new({
				AutoStep = false,
				Source = Bindings.preview(folder),
				OnVoteClosed = function()
					closed += 1
				end,
			})
			local events = folder:FindFirstChild("Events") :: BindableEvent
			local vote = { Options = { { MapId = "X", DisplayName = "X", Votes = 0, Voters = {} } }, EndsAt = workspace:GetServerTimeNow() + 9 }
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true, Vote = vote })
			flush()
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(false)
			hud:_closeVote() -- the panel's X
			t.expect(closed).toBe(1)
			t.expect(hud:IsVoteClosed()).toBe(true)
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(true)
			t.expect(hud:ReopenVote()).toBe(true)
			t.expect(hud:IsVoteClosed()).toBe(false)
			hud:_closeVote()
			-- the vote locks: nothing to reopen; the next round, then a new vote starts open
			local locked = table.clone(vote) :: any
			locked.WinnerMapId = "X"
			events:Fire("RotationStateChanged", { Phase = "Loading", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true, Vote = locked })
			flush()
			hud:Step(1 / 60)
			t.expect(hud:ReopenVote()).toBe(false)
			events:Fire("RotationStateChanged", { Phase = "Round", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true })
			flush()
			hud:Step(1 / 60)
			-- (2026-10-22, map voting D4) the round's player again (a lobby viewer's vote starts closed: see below)
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true, Vote = vote })
			flush()
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(false)
			t.expect(table.find(hud:Inspect().History, "vote:new")).never.toBeNil()
			hud:Destroy()
			root:Destroy()
		end)
	end)

	t.describe("(2026-10-22, map voting) the new vote's client flow", function()
		t.it("(D1) a match server keeps only its own vote (Source Match, Voting / Loading) until a match phase is live", function()
			local store = liveStore(true)
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Results")
			local vote = modeVote(9)
			store:OnRotation({ Phase = "Voting", MapId = "T", ModeId = "CaptureTheFlag", Deployed = false, Vote = vote, Source = "Match" } :: any, 0)
			t.expect(store.Player.Deployed).toBe(true) -- a match server's vote never writes Deployed
			t.expect(MatchHud.keepsRotation(store, true)).toBe(true)
			t.expect(MatchHud.wanted(store, true, false, nil, nil)[SCREENS.MapVotingScreen]).toBe(true)
			t.expect(MatchHud.voteOpen(store)).toBe(true)
			-- the lock: Loading with the winner still stands (the reveal), until the next match's Intro
			local locked = table.clone(vote)
			locked.WinnerOptionId = "T:TeamDeathmatch"
			locked.WinnerMapId = "T"
			store:OnRotation({ Phase = "Loading", MapId = "T", ModeId = "TeamDeathmatch", Deployed = false, Vote = locked, Source = "Match" } :: any, 0)
			t.expect(MatchHud.voteOpen(store)).toBe(false)
			t.expect(MatchHud.wanted(store, true, false, nil, nil)[SCREENS.MapVotingScreen]).toBe(true)
			for _, phase in { "Resetting", "Loading", "Lobby" } do
				store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, phase)
				t.expect(MatchHud.keepsRotation(store, true)).toBe(true)
			end
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Intro")
			t.expect(MatchHud.keepsRotation(store, true)).toBe(false)
			t.expect(MatchHud.keepsRotation(store, false)).toBe(true) -- a lobby server keeps its rotation
			-- the lobby's own state (no Source: the Studio trip) and a Round state never stand on a match server
			store:SetMatchAttribute(Keys.MatchAttributes.MatchPhase, "Results")
			store:OnRotation({ Phase = "Voting", MapId = "T", ModeId = "CaptureTheFlag", Deployed = true, Vote = vote }, 0)
			t.expect(MatchHud.keepsRotation(store, true)).toBe(false)
			store:OnRotation({ Phase = "Round", MapId = "T", ModeId = "CaptureTheFlag", Deployed = true, Source = "Match" } :: any, 0)
			t.expect(MatchHud.keepsRotation(store, true)).toBe(false)
			store.Rotation = nil
			t.expect(MatchHud.keepsRotation(store, true)).toBe(true)
		end)

		t.it("(D1) a match server shows MatchVote's Voting / Loading, and the next match's results, show and vote open again", function()
			local root, folder, events = voteFolder(true, "Results")
			local match = folder:FindFirstChild("Match") :: Folder
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			local fake = fakeRoundEnd()
			local internals = hud :: any
			internals._roundEnd = fake
			internals._ready = true
			local realRole = MatchHud.isMatchServer
			MatchHud.isMatchServer = function(): boolean
				return true -- this client is on a match server (ServerRole "Match")
			end
			local ok, problem = pcall(function()
				events:Fire("MatchResults", RESULTS_M1)
				flush()
				hud:Step(1 / 60)
				t.expect(fake.Inputs[#fake.Inputs].Results).toBe(true) -- MatchPhase Results: match 1's show
				local vote = modeVote(9)
				events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "T", ModeId = "CaptureTheFlag", Deployed = true, Vote = vote, Source = "Match" })
				flush()
				hud:Step(1 / 60)
				local last = fake.Inputs[#fake.Inputs]
				t.expect(last.Results).toBe(false)
				t.expect(last.Hold).toBe(true) -- the podium holds under the match server's vote
				t.expect(hud:Inspect().MatchVote).toBe(true)
				t.expect(hud:Inspect().LobbyViewer).toBe(false)
				t.expect(MatchHud.voteOpen(hud:GetStore())).toBe(true)
				local locked = table.clone(vote)
				locked.WinnerOptionId = "T:TeamDeathmatch"
				locked.WinnerMapId = "T"
				events:Fire("RotationStateChanged", { Phase = "Loading", MapId = "T", ModeId = "TeamDeathmatch", Deployed = true, Vote = locked, Source = "Match" })
				match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Resetting")
				flush()
				hud:Step(1 / 60)
				t.expect(hud:GetStore().Rotation ~= nil).toBe(true) -- the reveal stays up
				t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(true)
				-- the next match here: Loading, then MatchVote's Phase "Round" (no Vote) at its Intro: the vote leaves
				match:SetAttribute(Keys.MatchAttributes.MatchId, "m2")
				match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Loading")
				events:Fire("RotationStateChanged", { Phase = "Round", MapId = "T", ModeId = "TeamDeathmatch", Deployed = true, Source = "Match" })
				flush()
				hud:Step(1 / 60)
				t.expect(hud:GetStore().Rotation).toBeNil() -- consumed: the Results gate goes back to MatchPhase
				t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(false) -- the held show ends
				match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Intro")
				flush()
				hud:Step(1 / 60)
				-- match 2 ends: its results, show and vote open again
				match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Results")
				local results2 = table.clone(RESULTS_M1)
				results2.MatchId = "m2"
				events:Fire("MatchResults", results2)
				flush()
				hud:Step(1 / 60)
				t.expect(fake.Inputs[#fake.Inputs].Results).toBe(true)
				events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "T", ModeId = "TeamDeathmatch", Deployed = true, Vote = modeVote(9), Source = "Match" })
				flush()
				hud:Step(1 / 60)
				t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(true)
				t.expect(hud:IsVoteClosed()).toBe(false)
				local news = 0
				for _, entry in hud:Inspect().History do
					if entry == "vote:new" then
						news += 1
					end
				end
				t.expect(news).toBe(2)
			end)
			MatchHud.isMatchServer = realRole
			hud:Destroy()
			root:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("RequestMapVote's payload follows the screen's design: { OptionId } on the new screen, { MapId } on today's", function()
			t.expect(MatchHud.votePayload(fakeVoting("V2", {}), "TidewaterPlaza:TeamDeathmatch")).toEqual({ OptionId = "TidewaterPlaza:TeamDeathmatch" })
			t.expect(MatchHud.votePayload(fakeVoting(nil, {}), "TidewaterPlaza")).toEqual({ MapId = "TidewaterPlaza" })
			t.expect(MatchHud.votePayload(fakeVoting("V1", {}), "TidewaterPlaza")).toEqual({ MapId = "TidewaterPlaza" })
			t.expect(MatchHud.votePayload(nil, "X")).toEqual({ MapId = "X" })
			local broken: any = {
				Inspect = function()
					error("boom")
				end,
			}
			t.expect(MatchHud.votePayload(broken, "X")).toEqual({ MapId = "X" })
		end)

		t.it("(B11) Notify MapVote lands in the store and on the screen's OnVoteAnswer; ClickVote takes option ids (a MapId: its first option)", function()
			local root, folder, events = voteFolder(true, "Results")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			local screen = fakeVoting("V2", { "T:CaptureTheFlag", "T:TeamDeathmatch" }, true)
			local internals = hud :: any
			internals._screens.Voting = screen
			internals._ready = true -- no UiScreens here: the screens' policy still runs
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "T", ModeId = "CaptureTheFlag", Deployed = true, Vote = modeVote(9) })
			events:Fire("Notify", { Kind = "MapVote", Data = { Ok = false, Reason = "NotVoting", OptionId = "T:TeamDeathmatch" } })
			flush()
			t.expect(#screen.Answers).toBe(1)
			t.expect(screen.Answers[1].Ok).toBe(false)
			t.expect(screen.Answers[1].Reason).toBe("NotVoting")
			t.expect(screen.Answers[1].OptionId).toBe("T:TeamDeathmatch")
			local store = hud:GetStore()
			t.expect(store.VoteAnswer ~= nil and (store.VoteAnswer :: any).Reason).toBe("NotVoting")
			t.expect(table.find(hud:Inspect().History, "vote:answer:NotVoting")).never.toBeNil()
			hud:Step(1 / 60) -- the vote shows
			t.expect(hud:ClickVote("T:TeamDeathmatch")).toBe(true)
			t.expect(hud:ClickVote("T")).toBe(true)
			t.expect(hud:ClickVote("Nowhere")).toBe(false)
			t.expect(screen.Clicks).toEqual({ "T:TeamDeathmatch", "T:CaptureTheFlag" })
			-- today's screen (no OnVoteAnswer): the answer is still kept, nothing breaks; its cards are maps
			local old = fakeVoting(nil, { "T" })
			internals._screens.Voting = old
			events:Fire("Notify", { Kind = "MapVote", Data = { Ok = true, MapId = "T" } })
			flush()
			t.expect((store.VoteAnswer :: any).Ok).toBe(true)
			t.expect(hud:ClickVote("T")).toBe(true)
			t.expect(old.Clicks).toEqual({ "T" })
			-- no toast for a vote answer
			t.expect(hud:Inspect().Toast).toBeNil()
			hud:Destroy()
			root:Destroy()
		end)

		t.it("(D4) a lobby viewer is not pulled into the round end: no results show, the vote starts closed, the Vote button opens it", function()
			local store = liveStore(false)
			t.expect(MatchHud.lobbyViewer(store, false)).toBe(true)
			t.expect(MatchHud.lobbyViewer(store, true)).toBe(false) -- a match server has no lobby
			t.expect(MatchHud.lobbyViewer(liveStore(true), false)).toBe(false)
			t.expect(MatchHud.lobbyViewer(liveStore(nil), false)).toBe(false) -- no rotation yet: never a lobby viewer
			local root, folder, events = voteFolder(false, "Results")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			events:Fire("MatchResults", RESULTS_M1)
			events:Fire("RotationStateChanged", { Phase = "Results", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false })
			flush()
			hud:Step(1 / 60)
			local internals = hud :: any
			t.expect(table.find(hud:Inspect().History, "results:lobby")).never.toBeNil()
			t.expect(internals._dismissedResults).toBe("m1")
			t.expect((MatchHud.resultsLayers(hud:GetStore(), internals._dismissedResults, nil))).toBe(false)
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = modeVote(9) })
			flush()
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(true) -- not pulled in
			t.expect(table.find(hud:Inspect().History, "vote:lobby")).never.toBeNil()
			t.expect(hud:Inspect().LobbyViewer).toBe(true)
			t.expect(hud:ReopenVote()).toBe(true) -- the lobby's Vote button
			t.expect(hud:IsVoteClosed()).toBe(false)
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(false) -- once per vote: it stays open
			hud:Destroy()
			root:Destroy()
			-- the round's player: the results and the vote take over as before
			local root2, folder2, events2 = voteFolder(true, "Results")
			local hud2 = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder2) })
			events2:Fire("MatchResults", RESULTS_M1)
			events2:Fire("RotationStateChanged", { Phase = "Results", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true })
			flush()
			hud2:Step(1 / 60)
			t.expect(table.find(hud2:Inspect().History, "results:lobby")).toBeNil()
			t.expect((MatchHud.resultsLayers(hud2:GetStore(), (hud2 :: any)._dismissedResults, nil))).toBe(true)
			events2:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true, Vote = modeVote(9) })
			flush()
			hud2:Step(1 / 60)
			t.expect(hud2:IsVoteClosed()).toBe(false)
			hud2:Destroy()
			root2:Destroy()
			-- the rollback switch (LobbyFlow.PullLobbyIntoRoundEnd): everyone is pulled in again
			local LobbyFlow = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyFlow) :: any
			local before = LobbyFlow.PullLobbyIntoRoundEnd
			LobbyFlow.PullLobbyIntoRoundEnd = true
			local pulled = MatchHud.lobbyViewer(store, false)
			LobbyFlow.PullLobbyIntoRoundEnd = before
			t.expect(pulled).toBe(false)
		end)

		t.it("(D6) the vote over the show's last shot: the stage holds and keeps stepping, no screen, until the vote leaves", function()
			local rig = holdRig()
			holdResults(rig, "M-hold")
			holdStep(rig, 14, true) -- MVP 0, bars 6.2, the line-up from 12.7 (cuts)
			t.expect(table.find(rig.Log, "Enter:Lineup")).never.toBeNil()
			t.expect(table.find(rig.Log, "Leave")).toBeNil()
			local before = rig.Steps.Lineup or 0
			-- the vote opens: Results off, Hold on
			local wants: any = nil
			for _ = 1, 40 do
				wants = rig.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			end
			t.expect(table.find(rig.Log, "Leave")).toBeNil() -- the show is not ended while the vote shows
			t.expect(rig.Resets).toBe(0)
			t.expect((rig.Steps.Lineup or 0) - before).toBe(40) -- the stage keeps stepping (the drift, the sway)
			for _, key in { "Judge", "Board", "Mvp", "Meter", "Top5" } do
				t.expect(wants[key] == true).toBe(false) -- no screen: the vote's own is up
			end
			local info = rig.RoundEnd:Inspect()
			t.expect(info.Holding).toBe(true)
			t.expect(info.Show.Held).toBe(true)
			t.expect(info.Show.Finished).toBe(false)
			-- the vote leaves (the next round's Intro): the show ends as a hide does, and never resumes
			rig.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = false, Device = "KeyboardMouse" })
			t.expect(table.find(rig.Log, "Leave")).never.toBeNil()
			t.expect(rig.Resets).toBe(3) -- the MVP, bars and line-up screens
			t.expect(rig.RoundEnd:Inspect().Holding).toBe(false)
			t.expect(rig.RoundEnd:Inspect().Show.Finished).toBe(true)
			local steps = rig.Steps.Lineup
			rig.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			t.expect(rig.Steps.Lineup).toBe(steps)
			rig.RoundEnd:Reset()
		end)

		t.it("(D6) nothing to hold: a vote mid-show, the switch off, no show, no round end at all — as before", function()
			-- a vote mid-show (admin skip during the MVP shot): ended at once
			local early = holdRig()
			holdResults(early, "M-early")
			holdStep(early, 3, true)
			early.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			t.expect(table.find(early.Log, "Leave")).never.toBeNil()
			t.expect(early.RoundEnd:Inspect().Show.Held).toBe(false)
			early.RoundEnd:Reset()
			-- the switch off (RoundEnd.HoldUnderVote / options.HoldUnderVote = false): the vote ends the show when it opens
			local off = holdRig(false)
			holdResults(off, "M-off")
			holdStep(off, 14, true)
			off.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			t.expect(table.find(off.Log, "Leave")).never.toBeNil()
			off.RoundEnd:Reset()
			-- results without a Showcase (the judge + board): the vote hides them as before
			local plain = holdRig()
			holdResults(plain, "M-plain", true)
			holdStep(plain, 1, true)
			plain.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			t.expect(plain.RoundEnd:Inspect().Interrupted).toBe(true)
			t.expect(#plain.Log).toBe(0)
			plain.RoundEnd:Reset()
			-- nothing ran (a lobby viewer, a late joiner): nothing happens
			local none = holdRig()
			local wants = none.RoundEnd:Step({ Dt = 0.05, Ending = false, Results = false, Hold = true, Device = "KeyboardMouse" })
			t.expect(wants.Top5 == true).toBe(false)
			t.expect(none.RoundEnd:Inspect().Active).toBe(false)
		end)

		t.it("(D6) MatchHud asks RoundEnd to hold while the vote shows and lets go when it leaves", function()
			local root, folder, events = voteFolder(true, "Results")
			local hud = MatchHud.new({ AutoStep = false, Source = Bindings.preview(folder) })
			local fake = fakeRoundEnd()
			local internals = hud :: any
			internals._roundEnd = fake
			internals._ready = true
			events:Fire("MatchResults", RESULTS_M1)
			events:Fire("RotationStateChanged", { Phase = "Results", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true })
			flush()
			hud:Step(1 / 60)
			local last = fake.Inputs[#fake.Inputs]
			t.expect(last.Results).toBe(true)
			t.expect(last.Hold).toBe(false)
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true, Vote = modeVote(9) })
			flush()
			hud:Step(1 / 60)
			last = fake.Inputs[#fake.Inputs]
			t.expect(last.Results).toBe(false)
			t.expect(last.Hold).toBe(true)
			hud:_closeVote() -- the panel closed (V1's X): the vote no longer shows
			hud:Step(1 / 60)
			t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(false)
			t.expect(hud:ReopenVote()).toBe(true)
			hud:Step(1 / 60)
			t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(true)
			-- the lock on a lobby server takes the round's player out (the lobby view takes the camera): the hold ends
			-- while the reveal still shows
			local locked = modeVote(0)
			locked.WinnerOptionId = "T:TeamDeathmatch"
			locked.WinnerMapId = "T"
			events:Fire("RotationStateChanged", { Phase = "Loading", MapId = "T", ModeId = "TeamDeathmatch", Deployed = false, Vote = locked })
			flush()
			hud:Step(1 / 60)
			local showResults, showVote = MatchHud.resultsLayers(hud:GetStore(), nil, nil)
			t.expect(showResults).toBe(false)
			t.expect(showVote).toBe(true) -- the reveal shows
			t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(false)
			events:Fire("RotationStateChanged", { Phase = "Round", MapId = "X", ModeId = "TeamDeathmatch", Deployed = true })
			flush()
			hud:Step(1 / 60)
			t.expect(fake.Inputs[#fake.Inputs].Hold).toBe(false) -- the next round's Intro cleared the vote
			hud:Destroy()
			root:Destroy()
		end)
	end)
end
