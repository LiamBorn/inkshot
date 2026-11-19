--!strict
-- DummyMode against a hand-made MatchContext: the mode's rules work without MatchService at all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local ModeValidator = require(ServerScriptService.Server.Services.ModeService.ModeValidator)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type FakeContext = {
	Context: any,
	TeamScores: { [number]: number },
	CombatantScores: { [number]: number },
	Stats: { [number]: { [string]: number } },
	EndRequests: { string },
}

-- A minimal MatchContext implemented by the test itself (no MatchService, no clock).
local function fakeContext(combatants: { any }, scoreLimit: number?): FakeContext
	local fake: FakeContext = { TeamScores = {}, CombatantScores = {}, Stats = {}, EndRequests = {}, Context = nil }
	local byId: { [number]: any } = {}
	for _, combatant in combatants do
		byId[combatant.Id] = combatant
	end
	fake.Context = {
		MatchId = "match-1",
		ModeId = "Dummy",
		MapId = "SpecArena",
		Settings = { ModeId = "Dummy", MapId = "SpecArena", ScoreLimit = scoreLimit },
		State = nil,
		GetPhase = function()
			return "Playing"
		end,
		GetElapsed = function()
			return 42
		end,
		GetTimeRemaining = function()
			return 0
		end,
		IsOvertime = function()
			return false
		end,
		GetCombatants = function()
			return combatants
		end,
		GetCombatant = function(_self: any, id: number)
			return byId[id]
		end,
		GetTeamCombatants = function(_self: any, teamId: number)
			local list = {}
			for _, combatant in combatants do
				if combatant.TeamId == teamId then
					table.insert(list, combatant)
				end
			end
			return list
		end,
		GetTeamScore = function(_self: any, teamId: number)
			return fake.TeamScores[teamId] or 0
		end,
		SetTeamScore = function(_self: any, teamId: number, score: number)
			fake.TeamScores[teamId] = score
		end,
		AddTeamScore = function(_self: any, teamId: number, delta: number)
			fake.TeamScores[teamId] = (fake.TeamScores[teamId] or 0) + delta
		end,
		GetCombatantScore = function(_self: any, id: number)
			return fake.CombatantScores[id] or 0
		end,
		SetCombatantScore = function(_self: any, id: number, score: number)
			fake.CombatantScores[id] = score
		end,
		AddCombatantScore = function(_self: any, id: number, delta: number)
			fake.CombatantScores[id] = (fake.CombatantScores[id] or 0) + delta
		end,
		GetStat = function(_self: any, id: number, stat: string)
			local stats = fake.Stats[id]
			return if stats then stats[stat] or 0 else 0
		end,
		GetTurfCoverage = function()
			return { TotalScoreableCells = 0, ByOwner = {} }
		end,
		RequestEnd = function(_self: any, reason: string)
			table.insert(fake.EndRequests, reason)
		end,
		SetRespawnEnabled = function() end,
		SetCombatantWeapon = function()
			return true
		end,
		Announce = function() end,
	}
	fake.Context.State = DummyMode.CreateState(fake.Context)
	return fake
end

local function teamCombatant(id: number, teamId: number): any
	local combatant = MatchFakes.combatant(id, "Player")
	combatant.TeamId = teamId
	combatant.PaintOwnerId = teamId
	return combatant
end

local function kill(ctx: any, victimId: number, killerId: number?)
	DummyMode.OnPlayerKilled(ctx, {
		VictimId = victimId,
		KillerId = killerId,
		AssistIds = {},
		SourceKind = "Weapon",
		Position = Vector3.zero,
		ServerTime = 0,
	})
end

return function(t: TestKit.Context)
	local roster: { any }
	t.beforeEach(function()
		roster = { teamCombatant(1, 1), teamCombatant(2, 2), teamCombatant(3, 1), teamCombatant(4, 2) }
	end)

	t.it("is a valid ModeDefinition with a hidden catalog entry", function()
		local ok, problem = ModeValidator.Validate(DummyMode)
		t.expect(problem).toBeNil()
		t.expect(ok).toBe(true)
		local entry = ModeCatalog.Get(DummyMode.Id)
		t.expect(entry).never.toBeNil()
		if entry then
			t.expect(entry.Hidden).toBe(true)
			t.expect(entry.TeamType).toBe(DummyMode.TeamType)
		end
	end)

	t.it("scores a splat of an enemy for the killer's team and the killer", function()
		local fake = fakeContext(roster, 3)
		kill(fake.Context, 2, 1)
		kill(fake.Context, 1, 4)
		kill(fake.Context, 4, 3)
		t.expect(fake.TeamScores[1]).toBe(2)
		t.expect(fake.TeamScores[2]).toBe(1)
		t.expect(fake.CombatantScores[1]).toBe(1)
		t.expect(fake.CombatantScores[3]).toBe(1)
		t.expect(fake.CombatantScores[4]).toBe(1)
		t.expect(fake.Context.State.ScoringSplats).toBe(3)
	end)

	t.it("ignores self, environment and friendly-fire splats", function()
		local fake = fakeContext(roster, 3)
		kill(fake.Context, 1, 1) -- self
		kill(fake.Context, 1, nil) -- environment (sea)
		kill(fake.Context, 3, 1) -- teammate
		kill(fake.Context, 2, 99) -- killer not in the match
		t.expect(fake.TeamScores[1]).toBeNil()
		t.expect(fake.TeamScores[2]).toBeNil()
		t.expect(fake.Context.State.ScoringSplats).toBe(0)
	end)

	t.it("ends at the score limit taken from ctx.Settings", function()
		local fake = fakeContext(roster, 5)
		for _ = 1, 4 do
			kill(fake.Context, 2, 1)
		end
		t.expect(DummyMode.CheckEndCondition(fake.Context)).toBeNil()
		kill(fake.Context, 2, 1)
		t.expect(DummyMode.CheckEndCondition(fake.Context)).toBe("Score limit")
	end)

	t.it("never ends early without a score limit", function()
		local fake = fakeContext(roster, nil)
		for _ = 1, 50 do
			kill(fake.Context, 2, 1)
		end
		t.expect(DummyMode.CheckEndCondition(fake.Context)).toBeNil()
	end)

	t.it("names the team with more splats, with the right reason, and calls an exact tie a draw", function()
		local fake = fakeContext(roster, 3)
		t.expect(DummyMode.DetermineWinner(fake.Context)).toEqual({ Kind = "Draw", Reason = "Tie" })
		kill(fake.Context, 1, 2)
		t.expect(DummyMode.DetermineWinner(fake.Context)).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most splats" })
		kill(fake.Context, 2, 1)
		t.expect(DummyMode.DetermineWinner(fake.Context)).toEqual({ Kind = "Draw", Reason = "Tie" })
		kill(fake.Context, 2, 1)
		kill(fake.Context, 4, 3)
		t.expect(DummyMode.DetermineWinner(fake.Context)).toEqual({ Kind = "Team", TeamId = 1, Reason = "Score limit" })
		t.expect(DummyMode.ShouldEnterOvertime(fake.Context)).toBe(false)
	end)

	t.it("builds results for every combatant with the winner and its stats", function()
		local fake = fakeContext(roster, 3)
		fake.Stats[1] = { Kills = 2, Deaths = 1, Assists = 3, TurfPoints = 120.5 }
		kill(fake.Context, 2, 1)
		local winner = DummyMode.DetermineWinner(fake.Context)
		local results = DummyMode.BuildResults(fake.Context, winner)
		t.expect(results.MatchId).toBe("match-1")
		t.expect(results.ModeId).toBe("Dummy")
		t.expect(results.MapId).toBe("SpecArena")
		t.expect(results.DurationPlayed).toBe(42)
		t.expect(results.Winner).toBe(winner)
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 1 }, { TeamId = 2, Score = 0 } })
		t.expect(#results.Combatants).toBe(4)
		t.expect(results.Combatants[1]).toEqual({
			CombatantId = 1,
			TeamId = 1,
			Score = 1,
			Kills = 2,
			Deaths = 1,
			Assists = 3,
			TurfPoints = 120.5,
			Medals = {},
		})
		t.expect(results.ModeData).toEqual({ ScoringSplats = 1 })
	end)
end
