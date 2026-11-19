--!strict
--[[
	Integration (playtest, Server datamodel): the live MatchService runs DummyMode through every
	phase with a short config, replicating the phase attributes, loading TestArena as the match map
	and returning to the lobby map afterwards; with fake combatants and eliminations injected
	through SetEnvironmentOverrides it returns a team winner by score limit.
	Every match here includes the Studio player and is started with NoRewards = true (Chat 09B): the
	first test also checks that the player's profile (level, XP, currency, stats) is unchanged.
	Skipped in Edit mode. Restores every override it sets.
]]

local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.3, Intro = 0.5, FinalPhase = 1, Ended = 0.4, Results = 0.6, Resetting = 0.3 }
local MATCH = Keys.MatchAttributes

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.05)
	end
	return true
end

local function activeMapCount(): number
	local count = 0
	for _, child in Workspace:GetChildren() do
		if child.Name == Keys.Instances.ActiveMap then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	if not RunService:IsRunning() or not RunService:IsServer() then
		t.skip("MatchService integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local MatchService = require(Services.MatchService) :: any
	local DataService = require(Services.DataService) :: any

	-- The first player's profile numbers (nil in a server-only playtest or before the profile loads).
	local function profileNumbers(): { [string]: number }?
		local player = Players:GetPlayers()[1]
		local view = if player ~= nil then DataService:GetView(player) else nil
		if view == nil then
			return nil
		end
		return {
			Level = view.Level,
			Xp = view.Xp,
			Currency = view.Currency,
			Matches = view.Stats.Matches,
			Wins = view.Stats.Wins,
		}
	end

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	t.afterEach(function()
		if not idle() then
			MatchService:EndMatch("Integration cleanup")
			waitFor(idle, 10)
		end
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
	end)

	t.it("runs DummyMode through every phase on the live server and replicates each phase", function()
		t.expect(idle()).toBe(true)
		MatchService:SetPhaseDurations(SHORT_PHASES)
		local phases: { string } = {}
		local attributePhases: { string } = {}
		local connection = MatchService.PhaseChanged:Connect(function(newPhase: string)
			table.insert(phases, newPhase)
			-- The attribute is written before PhaseChanged fires.
			table.insert(attributePhases, ReplicatedStorage:GetAttribute(MATCH.MatchPhase))
		end)
		local profileBefore = profileNumbers()
		local matchId = MatchService:StartMatch({ ModeId = "Dummy", MapId = "TestArena", Duration = 3, NoRewards = true })
		t.expect(MatchService:GetMatchSettings().NoRewards).toBe(true)
		t.expect(ReplicatedStorage:GetAttribute(MATCH.MatchId)).toBe(matchId)
		t.expect(ReplicatedStorage:GetAttribute(MATCH.ModeId)).toBe("Dummy")
		t.expect(ReplicatedStorage:GetAttribute(MATCH.MapId)).toBe("TestArena")
		t.expect(MatchService:GetMatchSettings().Duration).toBe(3)
		t.expect(activeMapCount()).toBe(1)

		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Playing"
		end, 5)).toBe(true)
		local endsAt = ReplicatedStorage:GetAttribute(MATCH.MatchEndsAt)
		t.expect(type(endsAt)).toBe("number")
		t.expect(math.abs((endsAt :: number) - (Workspace:GetServerTimeNow() + MatchService:GetTimeRemaining()))).toBeLessThan(0.2)

		t.expect(waitFor(idle, 15)).toBe(true)
		connection:Disconnect()
		local finalPhase = table.remove(phases)
		t.expect(finalPhase == "Waiting" or finalPhase == "Lobby").toBe(true)
		t.expect(phases).toEqual({ "Loading", "Intro", "Playing", "FinalPhase", "Ended", "Results", "Resetting" })
		t.expect(table.remove(attributePhases)).toBe(finalPhase)
		t.expect(attributePhases).toEqual(phases)

		local results = MatchService:GetLastResults()
		t.expect(results.MatchId).toBe(matchId)
		t.expect(results.ModeId).toBe("Dummy")
		t.expect(results.Winner.Kind).never.toBeNil()
		t.expect(results.DurationPlayed).toBeCloseTo(3, 0.25)
		-- Back in the lobby: a fresh lobby map, no match attributes.
		t.expect(activeMapCount()).toBe(1)
		t.expect(ReplicatedStorage:GetAttribute(MATCH.MatchId)).toBeNil()
		t.expect(ReplicatedStorage:GetAttribute(MATCH.MapId)).toBe("TestArena")
		t.expect(MatchService:GetMatchSettings()).toBeNil()
		-- A NoRewards match grants the Studio player nothing (Chat 09B).
		if profileBefore ~= nil then
			t.expect(profileNumbers()).toEqual(profileBefore)
		end
	end)

	t.it("returns a team winner by score limit with injected combatants and eliminations", function()
		t.expect(idle()).toBe(true)
		local function fakeCombatant(id: number): any
			local record = Instance.new("Folder")
			record.Name = "IntegrationRecord" .. id
			return {
				Id = 900000 + id,
				Kind = "Player",
				Player = nil,
				Name = "Fake" .. id,
				DisplayName = "Fake " .. id,
				TeamId = 0,
				PaintOwnerId = 0,
				Character = nil,
				Record = record,
			}
		end
		local alpha, bravo = fakeCombatant(1), fakeCombatant(2)
		local eliminated = Signal.new()
		MatchService:SetPhaseDurations(SHORT_PHASES)
		MatchService:SetEnvironmentOverrides({
			GetCombatants = function()
				return { alpha, bravo }
			end,
			CombatantAdded = Signal.new(),
			CombatantRemoving = Signal.new(),
			Eliminated = eliminated,
			AssignTeams = function(list: { any })
				for _, combatant in list do
					combatant.TeamId = if combatant == alpha then 1 else 2
					combatant.PaintOwnerId = combatant.TeamId
				end
			end,
		})
		local matchId = MatchService:StartMatch({ ModeId = "Dummy", MapId = "TestArena", Duration = 20, NoRewards = true })
		t.expect(MatchService:IsInMatch(alpha.Id)).toBe(true)
		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Playing"
		end, 5)).toBe(true)
		for _ = 1, 3 do
			eliminated:Fire({
				VictimId = bravo.Id,
				KillerId = alpha.Id,
				AssistIds = {},
				SourceKind = "Weapon",
				Position = Vector3.zero,
				ServerTime = Workspace:GetServerTimeNow(),
			})
		end
		t.expect(waitFor(function()
			return MatchService:GetPhase() == "Results"
		end, 5)).toBe(true)
		local results = MatchService:GetLastResults()
		t.expect(results.MatchId).toBe(matchId)
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Score limit" })
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3 }, { TeamId = 2, Score = 0 } })
		t.expect(MatchService:GetStat(alpha.Id, "Kills")).toBe(3)
		t.expect(alpha.Record:GetAttribute(Keys.CombatantAttributes.Kills)).toBe(3)
		t.expect(bravo.Record:GetAttribute(Keys.CombatantAttributes.Deaths)).toBe(3)
		t.expect(waitFor(idle, 10)).toBe(true)
		alpha.Record:Destroy()
		bravo.Record:Destroy()
	end)

	t.it("rejects a second match while one is running and ends early on EndMatch", function()
		MatchService:SetPhaseDurations(SHORT_PHASES)
		MatchService:StartMatch({ ModeId = "Dummy", MapId = "TestArena", Duration = 30, NoRewards = true })
		t.expect(function()
			MatchService:StartMatch({ ModeId = "Dummy", MapId = "TestArena", NoRewards = true })
		end).toThrow("a match is already running")
		t.expect(MatchService:EndMatch("Integration host ended")).toBe(true)
		t.expect(MatchService:GetPhase()).toBe("Ended")
		t.expect(waitFor(idle, 10)).toBe(true)
	end)
end
