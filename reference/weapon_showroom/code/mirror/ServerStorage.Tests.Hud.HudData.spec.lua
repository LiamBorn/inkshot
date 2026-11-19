--!strict
-- Hud/HudData — the match HUD's data path: Store (records -> entries, teams / inks, scores with gains,
-- rotation), Bindings on a preview source (records added / changed / removed, the viewer's attributes,
-- match attributes, valid and malformed messages) and MatchHud's screen policy (which designer screen
-- shows for deployed / lobby players, results, the vote, a hidden HUD, the map key).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Bindings = require(MatchHudFolder.Bindings)
local MatchHud = require(MatchHudFolder)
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
			events:Fire("RotationStateChanged", { Phase = "Round", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false })
			flush()
			hud:Step(1 / 60)
			events:Fire("RotationStateChanged", { Phase = "Voting", MapId = "X", ModeId = "TeamDeathmatch", Deployed = false, Vote = vote })
			flush()
			hud:Step(1 / 60)
			t.expect(hud:IsVoteClosed()).toBe(false)
			t.expect(table.find(hud:Inspect().History, "vote:new")).never.toBeNil()
			hud:Destroy()
			root:Destroy()
		end)
	end)
end
