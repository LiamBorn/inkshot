--!strict
--[[
	Match/AdminMatchTools (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14): the paused
	round clock on the MatchFakes harness (fake environment and clock; Dummy: 30 s, final phase 5 s).
	* Without a pause nothing changes: the clock runs out on time and MatchClockPaused is never written.
	* PauseClock: nothing counts down (no time up, no FinalPhase switch, no call-outs, the play clock stands still) while
	  the published MatchEndsAt / PhaseEndsAt keep the same whole second on every client (they round up); the attribute
	  MatchClockPaused. ResumeClock: on from where it stopped.
	* SetTimeRemaining keeps a pause; an end (EndMatch, a score limit, an abort) drops it; refusals outside play.
	* (live check 2026-10-14, code review #1) MaxClockPause: a pause nobody lifts resumes by itself after the cap.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local validMode = MatchFakes.validMode
local ATTR = Keys.MatchAttributes
local PAUSED = (Keys.MatchAttributes :: any).MatchClockPaused or "MatchClockPaused"

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

local function count(list: { string }, prefix: string): number
	local n = 0
	for _, value in list do
		if string.sub(value, 1, #prefix) == prefix then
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

-- The whole seconds a client shows for `endsAt` at the fake time (TimerModel: rounded up).
local function shown(h: MatchFakes.Harness, endsAt: any): number
	return math.ceil((endsAt :: number) - h.Fake.Time)
end

local function harness(options: MatchFakes.HarnessOptions?): MatchFakes.Harness
	local opts: any = options or {}
	opts.Combatants = opts.Combatants or { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") }
	return MatchFakes.harness(opts)
end

local function play(h: MatchFakes.Harness, modeId: string?): MatchFakes.Harness
	h:Run(0.1)
	h.Machine:StartMatch({ ModeId = modeId or "Dummy", MapId = "TestMap" })
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match never reached Playing")
	return h
end

local function playing(options: MatchFakes.HarnessOptions?, modeId: string?): MatchFakes.Harness
	return play(harness(options), modeId)
end

return function(t: TestKit.Context)
	t.describe("without a pause", function()
		t.it("the clock runs out on time and MatchClockPaused is never written", function()
			local h = playing()
			local start = h.Fake.Time
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 40)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(30, 0.051)
			t.expect(h.Fake.Attributes[PAUSED]).toBeNil()
			t.expect(errors(h)).toEqual({})
		end)
	end)

	t.describe("PauseClock", function()
		t.it("stops the round clock: no time up, no FinalPhase switch, no call-outs, the play clock stands still", function()
			local h = playing()
			h:Run(20.3) -- 9.7 s left (the 10 s countdown has begun)
			local left = h.Machine:GetTimeRemaining()
			local elapsed = h.Machine:GetElapsed()
			t.expect(left).toBeCloseTo(9.7, 0.06)
			h.Fake:ClearLogs()
			local ok, reason = h.Machine:PauseClock()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(h.Machine:IsClockPaused()).toBe(true)
			t.expect(h.Fake.Attributes[PAUSED]).toBe(true)
			h:Run(60)
			t.expect(h:Phase()).toBe("Playing") -- the FinalPhase switch (5 s left) never came
			t.expect(h.Machine:GetTimeRemaining()).toBe(left)
			t.expect(h.Machine:GetElapsed()).toBe(elapsed)
			t.expect(count(h.Fake:Callouts(), "Countdown")).toBe(0)
			t.expect(#h.Ended).toBe(0)
			t.expect(errors(h)).toEqual({})
		end)

		t.it("holds a Playing clock before the FinalPhase switch too", function()
			local h = playing()
			h:Run(5)
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(40)
			t.expect(h:Phase()).toBe("Playing")
			t.expect(h.Phases).toEqual({ "Lobby", "Loading", "Intro", "Playing" })
		end)

		t.it("every client keeps showing the same whole second (MatchEndsAt / PhaseEndsAt held, refreshed)", function()
			local h = playing()
			h:Run(4.35) -- 25.65 s left: clients show 26; 20.65 s to the FinalPhase switch
			t.expect(h.Machine:PauseClock()).toBe(true)
			local stateAtPause = h.Fake:MessagesNamed("MatchStateChanged")
			t.expect(#stateAtPause).toBeGreaterThan(0)
			for _ = 1, 40 do
				t.expect(shown(h, h.Fake.Attributes[ATTR.MatchEndsAt])).toBe(26)
				t.expect(shown(h, h.Fake.Attributes[ATTR.PhaseEndsAt])).toBe(21)
				h:Run(0.25)
			end
			-- the published end never lags the clock by more than a refresh
			t.expect(h.Fake.Attributes[ATTR.MatchEndsAt] - h.Fake.Time).toBeGreaterThan(25)
		end)

		t.it("answers AlreadyPaused the second time", function()
			local h = playing()
			t.expect(h.Machine:PauseClock()).toBe(true)
			local ok, reason = h.Machine:PauseClock()
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("AlreadyPaused")
		end)
	end)

	t.describe("ResumeClock", function()
		t.it("goes on from where it stopped: the time left, the FinalPhase switch, the end", function()
			local h = playing()
			h:Run(10)
			local left = h.Machine:GetTimeRemaining()
			local elapsed = h.Machine:GetElapsed()
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(15)
			local ok, reason = h.Machine:ResumeClock()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			t.expect(h.Fake.Attributes[PAUSED]).toBe(false)
			t.expect(h.Machine:GetTimeRemaining()).toBeCloseTo(left, 1e-6)
			t.expect(h.Machine:GetElapsed()).toBeCloseTo(elapsed, 1e-6)
			t.expect(h.Fake.Attributes[ATTR.MatchEndsAt]).toBeCloseTo(h.Fake.Time + left, 1e-6)
			local resumedAt = h.Fake.Time
			h:Run(left - 5 - 0.1)
			t.expect(h:Phase()).toBe("Playing")
			h:Run(0.2)
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 6)).toBe(true)
			t.expect(h.Fake.Time - resumedAt).toBeCloseTo(left, 0.051)
			t.expect(count(h.Fake:Callouts(), "Countdown")).toBeGreaterThan(0)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].DurationPlayed).toBeCloseTo(30, 0.11) -- the pause is not play time
			t.expect(errors(h)).toEqual({})
		end)

		t.it("answers NotPaused without a pause", function()
			local h = playing()
			local ok, reason = h.Machine:ResumeClock()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotPaused")
			t.expect(h.Fake.Attributes[PAUSED]).toBeNil()
		end)
	end)

	t.describe("MaxClockPause (live check 2026-10-14)", function()
		t.it("a pause nobody lifts resumes by itself after the cap, from the same time left, and says so", function()
			local h = playing({
				Configure = function(config: any)
					config.MaxClockPause = 20
				end,
			})
			h:Run(5)
			local left = h.Machine:GetTimeRemaining()
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(19.5)
			t.expect(h.Machine:IsClockPaused()).toBe(true)
			h:Run(1)
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			t.expect(h.Fake.Attributes[PAUSED]).toBe(false)
			t.expect(h.Machine:GetTimeRemaining()).toBeCloseTo(left - 0.5, 0.15)
			local warned = 0
			for _, line in h.Log do
				if string.find(line, "MaxClockPause", 1, true) then
					warned += 1
				end
			end
			t.expect(warned).toBe(1)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), left + 1)).toBe(true)
		end)

		t.it("below the cap (default 600 s) nothing changes", function()
			local h = playing()
			h:Run(2)
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(60)
			t.expect(h.Machine:IsClockPaused()).toBe(true)
			t.expect(h:Phase()).toBe("Playing")
			t.expect(errors(h)).toEqual({})
		end)
	end)

	t.describe("with the other round tools", function()
		t.it("SetTimeRemaining on a paused clock keeps it paused, at the new time", function()
			local h = playing()
			h:Run(3)
			t.expect(h.Machine:PauseClock()).toBe(true)
			t.expect(h.Machine:SetTimeRemaining(20)).toBe(true)
			t.expect(h.Machine:IsClockPaused()).toBe(true)
			h:Run(10)
			t.expect(h.Machine:GetTimeRemaining()).toBeCloseTo(20, 1e-6)
			t.expect(shown(h, h.Fake.Attributes[ATTR.MatchEndsAt])).toBe(20)
			t.expect(h.Machine:ResumeClock()).toBe(true)
			local resumedAt = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 25)).toBe(true)
			t.expect(h.Fake.Time - resumedAt).toBeCloseTo(20, 0.051)
		end)

		t.it("SetTimeRemaining into the final phase while paused switches the phase and stays paused", function()
			local h = playing()
			t.expect(h.Machine:PauseClock()).toBe(true)
			t.expect(h.Machine:SetTimeRemaining(3)).toBe(true)
			t.expect(h:Phase()).toBe("FinalPhase")
			t.expect(h.Machine:IsClockPaused()).toBe(true)
			h:Run(10)
			t.expect(h:Phase()).toBe("FinalPhase")
		end)

		t.it("EndMatch while paused ends the round and drops the pause", function()
			local h = playing()
			h:Run(8)
			local elapsed = h.Machine:GetElapsed()
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(5)
			t.expect(h.Machine:EndMatch("Dev")).toBe(true)
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			t.expect(h.Fake.Attributes[PAUSED]).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].DurationPlayed).toBeCloseTo(elapsed, 0.051)
		end)

		t.it("a mode's end condition still ends a paused round", function()
			local done = false
			local limited = validMode({
				Id = "Limited",
				Duration = 60,
				FinalPhaseDuration = 10,
				CheckEndCondition = function(_ctx: any): string?
					return if done then "Score limit" else nil
				end,
			})
			local h = playing({ Modes = { limited } }, "Limited")
			t.expect(h.Machine:PauseClock()).toBe(true)
			h:Run(1)
			t.expect(h:Phase()).toBe("Playing")
			done = true
			h:Run(0.2)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h.Fake.Attributes[PAUSED]).toBe(false)
		end)

		t.it("AbortMatch while paused drops the pause; the next match starts unpaused", function()
			local h = playing()
			t.expect(h.Machine:PauseClock()).toBe(true)
			t.expect(h.Machine:AbortMatch("Dev")).toBe(true)
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			t.expect(h.Fake.Attributes[PAUSED]).toBe(false)
			play(h)
			t.expect(h.Machine:IsClockPaused()).toBe(false)
			local start = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 40)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(30, 0.051)
		end)
	end)

	t.describe("refusals", function()
		t.it("outside play: no match, Loading / Intro, after the end; overtime; inside a transition", function()
			local h = harness()
			h:Run(0.1)
			local ok, reason = h.Machine:PauseClock()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatch")
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			ok, reason = h.Machine:PauseClock()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotLive") -- Loading
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 10)).toBe(true)
			ok, reason = h.Machine:PauseClock()
			t.expect(reason).toBe("NotLive")
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Machine:EndMatch("Dev")
			h:Run(0.1)
			ok, reason = h.Machine:PauseClock()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoMatch")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 10)).toBe(true)
			ok, reason = h.Machine:PauseClock()
			t.expect(ok).toBe(false)
			t.expect(h.Fake.Attributes[PAUSED]).toBeNil()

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
			ok, reason = o.Machine:PauseClock()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Overtime")

			local inside: any = nil
			local b: MatchFakes.Harness
			b = harness({
				OnPhaseChanged = function(newPhase: string)
					if newPhase == "FinalPhase" then
						inside = table.pack(b.Machine:PauseClock())
					end
				end,
			})
			play(b)
			t.expect(b:RunUntil(phaseIs(b, "FinalPhase"), 30)).toBe(true)
			t.expect(inside[1]).toBe(false)
			t.expect(inside[2]).toBe("Busy")
		end)
	end)
end
