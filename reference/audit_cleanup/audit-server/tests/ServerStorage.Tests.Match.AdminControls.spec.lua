--!strict
--[[
	Match/AdminControls (match helper, admin panel 2026-10-08; reference/admin_panel PLAN §6, CONTRACT §4): the
	MatchMachine additions the admin round commands use, on the MatchFakes harness (fake environment and clock).
	* EndMatch(reason, { Winner?, NoRewards? }): the one-argument end is unchanged; a forced team winner replaces
	  the mode's pick (DetermineWinner still runs); NoRewards tags the match Source "Test"; bad options raise and
	  change nothing; options wait with a deferred end.
	* SkipPhase(after?): a timed phase ends now (or `after` s from now, never later), the way its timer would.
	* SetTimeRemaining(seconds, { NoRewards? }): the regulation clock, Playing <-> FinalPhase, call-outs, replication.
	* IsTransitioning().
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RewardPolicy = require(ServerScriptService.Server.Services.ProgressionService.RewardPolicy)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local validMode = MatchFakes.validMode
local ATTR = Keys.MatchAttributes

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

local function lastState(h: MatchFakes.Harness): any
	local states = h.Fake:MessagesNamed("MatchStateChanged")
	return states[#states]
end

local function count(list: { string }, item: string): number
	local n = 0
	for _, value in list do
		if value == item then
			n += 1
		end
	end
	return n
end

local function errors(h: MatchFakes.Harness): { string }
	local list = {}
	for _, line in h.Log do
		if string.sub(line, 1, 5) == "ERROR" or string.sub(line, 1, 4) == "WARN" then
			table.insert(list, line)
		end
	end
	return list
end

-- A harness with two humans and two bots (not started yet: phase handlers may use it).
local function harness(options: MatchFakes.HarnessOptions?): MatchFakes.Harness
	local opts: any = options or {}
	opts.Combatants = opts.Combatants or { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") }
	return MatchFakes.harness(opts)
end

-- Starts a match on `h` (Dummy: 30 s, final phase 5 s, unless `modeId`) and plays it to Playing.
local function play(h: MatchFakes.Harness, modeId: string?): MatchFakes.Harness
	h:Run(0.1)
	h.Machine:StartMatch({ ModeId = modeId or "Dummy", MapId = "TestMap" })
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match never reached Playing")
	return h
end

-- A match live in Playing.
local function playing(options: MatchFakes.HarnessOptions?, modeId: string?): MatchFakes.Harness
	return play(harness(options), modeId)
end

return function(t: TestKit.Context)
	t.describe("EndMatch options", function()
		t.it("keeps the one-argument end as it was: the mode's winner, Source Queue", function()
			local h = playing()
			h.Fake:Eliminate(2, 1)
			h:Run(0.1)
			t.expect(h.Machine:EndMatch("Dev")).toBe(true)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(lastState(h).Data.EndReason).toBe("Dev")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most splats" })
			t.expect(results.Source).toBe("Queue")
			t.expect(RewardPolicy.isUnrewardedSource(results.Source)).toBe(false)
			t.expect(errors(h)).toEqual({})
		end)

		t.it("lets a forced team winner replace the mode's pick (DetermineWinner still runs for its state)", function()
			local asked = 0
			local spy = validMode({
				Id = "Spy",
				DetermineWinner = function(_ctx: any): any
					asked += 1
					return { Kind = "Team", TeamId = 1, Reason = "Mode pick" }
				end,
			})
			local h = playing({ Modes = { spy } }, "Spy")
			t.expect(h.Machine:EndMatch("Ended by an admin", { Winner = 2 })).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(asked).toBe(1)
			local results = h.Ended[1]
			t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Ended by an admin" })
			t.expect(lastState(h).Data.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Ended by an admin" })
			t.expect(results.Source).toBe("Queue") -- a winner alone keeps the rewards
		end)

		t.it("tags the match Source Test with NoRewards: its results grant nothing", function()
			local h = playing()
			t.expect(h.Machine:GetMatchSource()).toBe("Queue")
			t.expect(h.Machine:EndMatch("Ended by an admin", { NoRewards = true })).toBe(true)
			t.expect(h.Machine:GetMatchSource()).toBe("Test")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Source).toBe("Test")
			t.expect(RewardPolicy.isUnrewardedSource(h.Ended[1].Source)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Draw", Reason = "Tie" }) -- the mode's pick (no winner given)
		end)

		t.it("also pays nothing for an end during Loading (which would otherwise pay a full share)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:Phase()).toBe("Loading")
			t.expect(h.Machine:EndMatch("Ended by an admin", { Winner = 1, NoRewards = true })).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Source).toBe("Test")
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Ended by an admin" })
		end)

		t.it("raises for options the match can't take, and changes nothing", function()
			local ffa = validMode({ Id = "Ffa", TeamType = "FreeForAll", TeamCount = 0 })
			local h = playing({ Modes = { ffa } }, "Ffa")
			t.expect(function()
				h.Machine:EndMatch("x", { Winner = 1 })
			end).toThrow("free-for-all")
			local teams = playing()
			for _, bad in { { Winner = 3 }, { Winner = 0 }, { Winner = 1.5 }, { NoRewards = "yes" }, { Loser = 1 } } do
				t.expect(function()
					teams.Machine:EndMatch("x", bad :: any)
				end).toThrow("MatchService:EndMatch")
			end
			t.expect(function()
				teams.Machine:EndMatch("x", "options" :: any)
			end).toThrow("options must be a table")
			t.expect(teams:Phase()).toBe("Playing")
			t.expect(teams.Machine:GetMatchSource()).toBe("Queue")
			t.expect(h:Phase()).toBe("Playing")
		end)

		t.it("returns false and applies nothing when there is nothing to end", function()
			local idle = MatchFakes.harness({ Combatants = { combatant(1) } })
			idle:Run(0.1)
			t.expect(idle.Machine:EndMatch("x", { NoRewards = true })).toBe(false)
			local h = playing()
			t.expect(h.Machine:EndMatch("First")).toBe(true)
			t.expect(h.Machine:EndMatch("Second", { Winner = 2, NoRewards = true })).toBe(false)
			t.expect(h.Machine:GetMatchSource()).toBe("Queue")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Source).toBe("Queue")
			t.expect(h.Ended[1].Winner.Reason).toBe("Tie")
			t.expect(h.Machine:EndMatch("Third", { NoRewards = true })).toBe(false) -- Results
		end)

		t.it("keeps the options of an end deferred from inside a transition", function()
			local deferred: boolean? = nil
			local h: MatchFakes.Harness
			h = harness({
				OnPhaseChanged = function(newPhase: string)
					if newPhase == "FinalPhase" then
						deferred = h.Machine:EndMatch("Ended by an admin", { Winner = 2, NoRewards = true })
					end
				end,
			})
			play(h)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 40)).toBe(true)
			t.expect(deferred).toBe(true)
			t.expect(lastState(h).Data.EndReason).toBe("Ended by an admin")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Ended by an admin" })
			t.expect(h.Ended[1].Source).toBe("Test")
		end)
	end)

	t.describe("SkipPhase", function()
		t.it("ends Loading, Intro, Ended, Results and Resetting now, the way their timers would", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h:Run(0.1)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h.Machine:SkipPhase()).toBe(true)
			t.expect(h.Machine:GetPhaseEndsAt()).toBe(h.Fake.Time)
			t.expect(h.Fake.Attributes[ATTR.PhaseEndsAt]).toBe(h.Fake.Time)
			h:Run(0.05)
			t.expect(h:Phase()).toBe("Intro")
			t.expect(h.Machine:SkipPhase()).toBe(true)
			h:Run(0.05)
			t.expect(h:Phase()).toBe("Playing")
			t.expect(h.Machine:SkipPhase()).toBe(false) -- play runs on the match clock
			h.Machine:EndMatch("Dev")
			t.expect(h.Machine:SkipPhase()).toBe(true)
			h:Run(0.05)
			t.expect(h:Phase()).toBe("Results")
			t.expect(#h.Ended).toBe(1)
			t.expect(h.Machine:SkipPhase()).toBe(true)
			h:Run(0.05)
			t.expect(h:Phase()).toBe("Resetting") -- Results still passes through Resetting
			t.expect(h.Machine:SkipPhase()).toBe(true)
			h:Run(0.05)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(h.Phases).toEqual({ "Lobby", "Loading", "Intro", "Playing", "Ended", "Results", "Resetting", "Lobby" })
			t.expect(errors(h)).toEqual({})
		end)

		t.it("with `after` ends the phase that many seconds from now, never later than its own timer", function()
			local h = playing()
			h.Machine:EndMatch("Dev")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			local own = h.Machine:GetPhaseEndsAt() :: number
			t.expect(own - h.Fake.Time).toBeGreaterThan(3)
			t.expect(h.Machine:SkipPhase(2)).toBe(true)
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time + 2, 1e-6)
			t.expect(h.Machine:SkipPhase(1000)).toBe(true)
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time + 2, 1e-6)
			h:Run(1.9)
			t.expect(h:Phase()).toBe("Results")
			h:Run(0.2)
			t.expect(h:Phase()).toBe("Resetting")
			t.expect(function()
				h.Machine:SkipPhase(-1)
			end).toThrow("after must be")
			t.expect(function()
				h.Machine:SkipPhase(0 / 0)
			end).toThrow("after must be")
		end)

		t.it("refuses untimed phases, play, overtime and calls from inside a transition", function()
			local idle = MatchFakes.harness({ Combatants = { combatant(1) } })
			t.expect(idle.Machine:SkipPhase()).toBe(false) -- Waiting
			idle:Run(0.1)
			t.expect(idle:Phase()).toBe("Lobby")
			t.expect(idle.Machine:SkipPhase()).toBe(false) -- no auto-start countdown
			local inside: boolean? = nil
			local h: MatchFakes.Harness
			h = harness({
				OnPhaseChanged = function(newPhase: string)
					if newPhase == "Intro" then
						inside = h.Machine:SkipPhase()
					end
				end,
			})
			play(h)
			t.expect(inside).toBe(false)
			t.expect(h.Machine:SkipPhase()).toBe(false)
			h.Machine:SetTimeRemaining(3)
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h.Machine:SkipPhase()).toBe(false)
		end)
	end)

	t.describe("SetTimeRemaining", function()
		t.it("moves the regulation clock and replicates MatchEndsAt / PhaseEndsAt", function()
			local h = playing()
			h:Run(2)
			local now = h.Fake.Time
			t.expect(h.Machine:SetTimeRemaining(20)).toBe(true)
			t.expect(h.Machine:GetTimeRemaining()).toBeCloseTo(20, 1e-6)
			t.expect(h.Fake.Attributes[ATTR.MatchEndsAt]).toBeCloseTo(now + 20, 1e-6)
			t.expect(h.Fake.Attributes[ATTR.PhaseEndsAt]).toBeCloseTo(now + 15, 1e-6) -- FinalPhase (5 s) starts then
			local state = lastState(h)
			t.expect(state.MatchEndsAt).toBeCloseTo(now + 20, 1e-6)
			t.expect(state.Data.Duration).toBeCloseTo(h.Machine:GetElapsed() + 20, 1e-6)
			t.expect(h:Phase()).toBe("Playing")
			h:Run(14.9)
			t.expect(h:Phase()).toBe("Playing")
			h:Run(0.2)
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 6)).toBe(true)
			t.expect(h.Fake.Time - now).toBeCloseTo(20, 0.051)
			t.expect(lastState(h).Data.EndReason).toBe("Time")
			t.expect(errors(h)).toEqual({})
		end)

		t.it("switches into FinalPhase and back to Playing as the new time requires", function()
			local h = playing()
			t.expect(h.Machine:SetTimeRemaining(3)).toBe(true)
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time + 3, 1e-6)
			t.expect(h.Machine:SetTimeRemaining(4)).toBe(true) -- still final: only the end moves
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time + 4, 1e-6)
			t.expect(h.Machine:SetTimeRemaining(25)).toBe(true)
			t.expect(h:Phase()).toBe("Playing")
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time + 20, 1e-6)
			t.expect(h.Phases).toEqual({ "Lobby", "Loading", "Intro", "Playing", "FinalPhase", "Playing" })
			h:Run(1)
			t.expect(h:Phase()).toBe("Playing")
		end)

		t.it("re-arms the one-minute call-out above the mark, skips it below, and restarts the countdown", function()
			local long = validMode({ Id = "Long", Duration = 120, FinalPhaseDuration = 10 })
			local h = playing({ Modes = { long } }, "Long")
			h:Run(70.5, 0.25) -- 49.5 s left: the call-out came
			t.expect(count(h.Fake:Callouts(), "OneMinuteLeft")).toBe(1)
			t.expect(h.Machine:SetTimeRemaining(90)).toBe(true)
			h:Run(40, 0.25) -- crosses 60 s again
			t.expect(count(h.Fake:Callouts(), "OneMinuteLeft")).toBe(2)

			local fresh = playing({ Modes = { validMode({ Id = "Long", Duration = 120, FinalPhaseDuration = 10 }) } }, "Long")
			t.expect(fresh.Machine:SetTimeRemaining(45)).toBe(true) -- under the mark: "1 minute left" would be wrong
			fresh:Run(10, 0.25)
			t.expect(count(fresh.Fake:Callouts(), "OneMinuteLeft")).toBe(0)
			fresh.Fake:ClearLogs()
			t.expect(fresh.Machine:SetTimeRemaining(8)).toBe(true)
			fresh:Run(0.05)
			t.expect(fresh.Fake:Callouts()[1]).toBe("Countdown:8")
		end)

		t.it("refuses outside play and in overtime, and raises for a bad time", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h:Run(0.1)
			local ok, reason = h.Machine:SetTimeRemaining(30)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatch")
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			ok, reason = h.Machine:SetTimeRemaining(30)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotLive")
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			for _, bad in { 0, -5, 0 / 0, math.huge, 4000 } do
				t.expect(function()
					h.Machine:SetTimeRemaining(bad)
				end).toThrow("SetTimeRemaining")
			end
			t.expect(function()
				h.Machine:SetTimeRemaining(10, { NoRewards = "yes" } :: any)
			end).toThrow("options")
			h.Machine:EndMatch("Dev")
			ok, reason = h.Machine:SetTimeRemaining(30)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatch")

			local sudden = validMode({
				Id = "Sudden",
				Duration = 3,
				FinalPhaseDuration = 1,
				AllowOvertime = true,
				ShouldEnterOvertime = function(_ctx: any): boolean
					return true
				end,
			})
			local o = playing({ Modes = { sudden } }, "Sudden")
			t.expect(o:RunUntil(function()
				return o.Machine:IsOvertime()
			end, 10)).toBe(true)
			ok, reason = o.Machine:SetTimeRemaining(30)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Overtime")
		end)

		t.it("tags the match Source Test with NoRewards; without it the source stays", function()
			local h = playing()
			t.expect(h.Machine:SetTimeRemaining(25)).toBe(true)
			t.expect(h.Machine:GetMatchSource()).toBe("Queue")
			t.expect(h.Machine:SetTimeRemaining(6, { NoRewards = true })).toBe(true)
			t.expect(h.Machine:GetMatchSource()).toBe("Test")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 12)).toBe(true)
			t.expect(h.Ended[1].Source).toBe("Test")
		end)

		t.it("answers Busy inside a transition", function()
			local inside: any = nil
			local h: MatchFakes.Harness
			h = harness({
				OnPhaseChanged = function(newPhase: string)
					if newPhase == "FinalPhase" then
						inside = table.pack(h.Machine:SetTimeRemaining(20))
					end
				end,
			})
			play(h)
			t.expect(h:RunUntil(phaseIs(h, "FinalPhase"), 30)).toBe(true)
			t.expect(inside[1]).toBe(false)
			t.expect(inside[2]).toBe("Busy")
		end)
	end)

	t.describe("IsTransitioning", function()
		t.it("is true only while a phase transition runs", function()
			local seen: { boolean } = {}
			local h: MatchFakes.Harness
			h = harness({
				OnPhaseChanged = function()
					table.insert(seen, h.Machine:IsTransitioning())
				end,
			})
			play(h)
			t.expect(#seen).toBeGreaterThan(0)
			for _, value in seen do
				t.expect(value).toBe(true)
			end
			t.expect(h.Machine:IsTransitioning()).toBe(false)
		end)
	end)
end
