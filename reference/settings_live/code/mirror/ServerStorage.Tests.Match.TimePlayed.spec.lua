--!strict
-- Match/TimePlayed (Chat 49): rewards scaled by time played. MatchService measures every participant's time in
-- the round on the play clock (Playing / FinalPhase / overtime; not Loading / Intro / Ended / Results; dead time
-- counts), from its deploy (AddParticipant) or the start of play to the end or its leave, and puts it on every
-- results row: PlayedSeconds and Participation (its share of DurationPlayed). The rows feed Rewards.compute.

local ServerScriptService = game:GetService("ServerScriptService")

local MatchFakes = require(script.Parent.Support.MatchFakes)
local Rewards = require(ServerScriptService.Server.Services.ProgressionService.Rewards)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

-- Short non-play phases: Loading / Intro / Ended / Results never count, so their lengths must not matter.
local PHASES: { [string]: number } = { Loading = 0.5, Intro = 1.5, Ended = 1, Results = 2, Resetting = 0.5 }

local function botsOnly(c: any): boolean
	return c.Kind == "Bot"
end

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

-- The rows of the finished match by CombatantId.
local function rowsOf(h: MatchFakes.Harness): { [number]: any }
	local rows: { [number]: any } = {}
	for _, row in h.Ended[1].Combatants do
		rows[row.CombatantId] = row
	end
	return rows
end

-- Rows of every roster member, like the launch modes build them (MatchFakes.validMode builds none).
local function buildRows(ctx: any, winner: any): any
	local combatants = {}
	for _, member in ctx:GetCombatants() do
		table.insert(combatants, {
			CombatantId = member.Id,
			TeamId = member.TeamId,
			Score = 0,
			Kills = ctx:GetStat(member.Id, "Kills"),
			Deaths = ctx:GetStat(member.Id, "Deaths"),
			Assists = 0,
			TurfPoints = 0,
			Medals = {},
		})
	end
	return {
		MatchId = ctx.MatchId,
		ModeId = ctx.ModeId,
		MapId = ctx.MapId,
		DurationPlayed = ctx:GetElapsed(),
		Winner = winner,
		Teams = {},
		Combatants = combatants,
	}
end

-- A Dummy round of `duration` seconds of play (no early end: ScoreLimit far away) with the rotation's policy
-- (bots join on their own, humans deploy through AddParticipant).
local function rotationRound(players: { any }, duration: number): MatchFakes.Harness
	local h = MatchFakes.harness({ Combatants = players })
	h.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
	h.Machine:SetPhaseDurations(PHASES)
	h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = duration, ScoreLimit = 99 })
	return h
end

return function(t: TestKit.Context)
	t.describe("time played on the results rows", function()
		t.it("a late deployer counts from its deploy to the end; the bots in from the start have the whole round", function()
			local h = rotationRound({ combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }, 100)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h:Run(40)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 120)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.DurationPlayed).toBeCloseTo(100, 0.1)
			local rows = rowsOf(h)
			t.expect(rows[1].PlayedSeconds).toBeCloseTo(60, 0.1)
			t.expect(rows[1].Participation).toBeCloseTo(0.6, 0.002)
			for _, bot in { 2, 3 } do
				t.expect(rows[bot].PlayedSeconds).toBe(results.DurationPlayed) -- Ended / Results not counted
				t.expect(rows[bot].Participation).toBe(1)
			end
			-- the clients' MatchResults carry the same rows
			local sent = h.Fake:MessagesNamed("MatchResults")[1]
			t.expect(sent.Combatants[1].Participation).toBe(rows[sent.Combatants[1].CombatantId].Participation)
		end)

		t.it("Loading and Intro are not play time: a deploy there counts the whole round", function()
			local h = rotationRound({ combatant(1), combatant(4), combatant(2, "Bot"), combatant(3, "Bot") }, 40)
			t.expect(h:Phase()).toBe("Loading")
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- during Loading
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 10)).toBe(true)
			h:Run(1)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[4]))).toBe(true) -- during Intro
			t.expect(h:RunUntil(phaseIs(h, "Results"), 60)).toBe(true)
			local rows = rowsOf(h)
			local duration = h.Ended[1].DurationPlayed
			t.expect(duration).toBeCloseTo(40, 0.1)
			for _, id in { 1, 4 } do
				t.expect(rows[id].PlayedSeconds).toBe(duration)
				t.expect(rows[id].Participation).toBe(1)
			end
		end)

		t.it("dead time counts: a deployer splatted at once and never respawned keeps counting", function()
			local h = rotationRound({ combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }, 100)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h:Run(20)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			h:Run(1)
			h.Fake:Eliminate(1, 2) -- splatted one second after the deploy; the fakes never respawn it
			t.expect(h.Machine:GetStat(1, "Deaths")).toBe(1)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 120)).toBe(true)
			local row = rowsOf(h)[1]
			t.expect(row.Deaths).toBe(1)
			t.expect(row.PlayedSeconds).toBeCloseTo(80, 0.1)
			t.expect(row.Participation).toBeCloseTo(0.8, 0.002)
		end)

		t.it("overtime counts for the player and the round (DurationPlayed includes it)", function()
			local overtimeMode = MatchFakes.validMode({
				Id = "OvertimeMode",
				Duration = 30,
				FinalPhaseDuration = 5,
				AllowOvertime = true,
				ShouldEnterOvertime = function(_ctx: any): boolean
					return true
				end,
				BuildResults = buildRows,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") }, Modes = { overtimeMode } })
			h.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
			local phases = table.clone(PHASES)
			phases.Overtime = 20 -- the sudden-death cap (the rotation sets 60 s)
			h.Machine:SetPhaseDurations(phases)
			h.Machine:StartMatch({ ModeId = "OvertimeMode", MapId = "TestMap" })
			t.expect(h:RunUntil(function(): boolean
				return h.Machine:IsOvertime()
			end, 60)).toBe(true)
			h:Run(10)
			t.expect(h:Phase()).toBe("Playing") -- overtime keeps Playing
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- deployed 10 s into sudden death
			t.expect(h:RunUntil(phaseIs(h, "Results"), 60)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.DurationPlayed).toBeCloseTo(50, 0.1) -- 30 s regulation + 20 s overtime
			local rows = rowsOf(h)
			t.expect(rows[1].PlayedSeconds).toBeCloseTo(10, 0.1)
			t.expect(rows[1].Participation).toBeCloseTo(0.2, 0.003)
			t.expect(rows[2].PlayedSeconds).toBe(results.DurationPlayed)
			t.expect(rows[2].Participation).toBe(1)
		end)

		t.it("a player who leaves the server keeps its time up to the leave on its Left row", function()
			local h = rotationRound({ combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }, 100)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h:Run(10)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			h:Run(30)
			h.Fake:RemoveCombatant(1) -- disconnects after 30 s in the round
			t.expect(h:RunUntil(phaseIs(h, "Results"), 120)).toBe(true)
			local row = rowsOf(h)[1]
			t.expect(row.Left).toBe(true)
			t.expect(row.PlayedSeconds).toBeCloseTo(30, 0.1)
			t.expect(row.Participation).toBeCloseTo(0.3, 0.002)
		end)

		t.it("QUIT MATCH then a new deploy: both stints add up", function()
			local h = rotationRound({ combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }, 100)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- from 0 s
			h:Run(20)
			t.expect((h.Machine:LeaveMatch(1, h.Machine:GetMatchId()))).toBe(true) -- out at 20 s
			h:Run(30)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- back at 50 s
			t.expect(h:RunUntil(phaseIs(h, "Results"), 120)).toBe(true)
			local row = rowsOf(h)[1]
			t.expect(row.Left).toBe(false)
			t.expect(row.PlayedSeconds).toBeCloseTo(70, 0.1)
			t.expect(row.Participation).toBeCloseTo(0.7, 0.002)
		end)

		t.it("a round ended before play began: those still in have the whole (empty) round, a leaver nothing", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3, "Bot") } })
			h.Machine:SetPhaseDurations(PHASES)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 10)).toBe(true)
			h.Fake:RemoveCombatant(2)
			t.expect(h.Machine:EndMatch("Test")).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].DurationPlayed).toBe(0)
			local rows = rowsOf(h)
			t.expect(rows[1].PlayedSeconds).toBe(0)
			t.expect(rows[1].Participation).toBe(1)
			t.expect(rows[3].Participation).toBe(1)
			t.expect(rows[2].Left).toBe(true)
			t.expect(rows[2].Participation).toBe(0)
		end)
	end)

	t.describe("the rows feed the rewards", function()
		t.it("a deployer at half time gets half the base, a player in from the start the full one", function()
			local h = rotationRound({ combatant(1), combatant(4), combatant(2, "Bot"), combatant(3, "Bot") }, 100)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- in from Loading
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h:Run(50)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[4]))).toBe(true) -- at half time
			t.expect(h:RunUntil(phaseIs(h, "Results"), 120)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.Winner.Kind).toBe("Draw") -- no splats: Dummy's tie
			local rows = rowsOf(h)
			local full = Rewards.compute(rows[1], results.Winner, results.ModeId)
			local half = Rewards.compute(rows[4], results.Winner, results.ModeId)
			t.expect(full.Share).toBe(1)
			t.expect(full.Lines[1]).toEqual({ Label = "Draw", Amount = 600 })
			t.expect(full.Currency).toBe(100)
			t.expect(half.Share).toBeCloseTo(0.5, 0.002)
			t.expect(half.Lines[1]).toEqual({ Label = "Draw", Amount = 300 })
			t.expect(half.Currency).toBe(50)
		end)
	end)
end
