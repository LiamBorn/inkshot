--!strict
--[[
	Rotation/AdminRotation (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14): the
	RotationMachine additions behind the `rotation` and `pausetimer` commands, on RotationFakes (fake MatchService /
	BotService and clock).
	* SetRoundsEnabled(false): the running round plays on; after it no new round starts on its own and the humans wait
	  in the lobby; true: the next round starts at the next Step. StartNextRound still starts one. Kept through
	  Disable / Enable. Default on: nothing changes.
	* HandleRoundClock: RoundEndsAt follows MatchService's end when it moves without a phase change (the `time`
	  command) and is nil while MatchService's clock is paused (Environment.IsClockPaused); not outside a round.
]]

local RotationFakes = require(script.Parent.Support.RotationFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Fake = RotationFakes.Fake

-- An enabled rotation whose first round is live (Playing), with `humans` players in the lobby.
local function playing(humans: number?): (Fake, { any })
	local fake = RotationFakes.new()
	local players: { any } = {}
	for index = 1, humans or 0 do
		table.insert(players, fake:AddPlayer("P" .. index))
	end
	fake.Machine:Enable()
	fake:Run(0.45)
	fake:Advance("Intro")
	fake:Advance("Playing")
	return fake, players
end

-- MatchService finishes the round: Ended, Results (the vote runs meanwhile), its reset and idle again.
local function finishRound(fake: Fake)
	fake:Advance("Ended")
	fake:Advance("Results")
	fake:Run(0.2)
	fake:Advance("Resetting")
	fake:Advance("Lobby")
end

return function(t: TestKit.Context)
	t.describe("rounds on (the default): nothing changes", function()
		t.it("the next round starts once MatchService is idle again", function()
			local fake, players = playing(1)
			t.expect(fake.Machine:AreRoundsEnabled()).toBe(true)
			t.expect(fake.Machine:Deploy(players[1])).toBe(true)
			finishRound(fake)
			fake:Run(0.2)
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Phase).toBe("Loading")
			t.expect(fake.Machine:Describe().RoundsOff).toBe(false)
		end)
	end)

	t.describe("SetRoundsEnabled", function()
		t.it("off: the running round plays on, then no new round starts and the humans wait in the lobby", function()
			local fake, players = playing(1)
			local alice = players[1]
			t.expect(fake.Machine:Deploy(alice)).toBe(true)
			fake.Machine:SetRoundsEnabled(false)
			t.expect(fake.Machine:AreRoundsEnabled()).toBe(false)
			t.expect(fake.Phase).toBe("Playing") -- untouched
			t.expect(#fake.Aborted).toBe(0)
			t.expect(fake.Machine:IsDeployed(alice)).toBe(true)
			fake:Run(5)
			t.expect(fake.Machine:GetPhase()).toBe("Round")
			finishRound(fake)
			fake:Run(10)
			t.expect(#fake.Started).toBe(1)
			t.expect(fake.Phase).toBe("Lobby")
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
			t.expect(fake.Held[alice]).toBe(true)
			t.expect(fake.DeployedAttribute[alice]).toBe(false)
			local ok, reason = fake.Machine:Deploy(alice)
			t.expect(ok).toBe(false)
			t.expect(reason).never.toBeNil()
			t.expect(fake.Machine:Describe().RoundsOff).toBe(true)
		end)

		t.it("on again: the waiting rotation starts its next round at the next Step", function()
			local fake = playing(1)
			fake.Machine:SetRoundsEnabled(false)
			finishRound(fake)
			fake:Run(3)
			t.expect(#fake.Started).toBe(1)
			fake.Machine:SetRoundsEnabled(true)
			t.expect(#fake.Started).toBe(1) -- not inside the call
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
			t.expect(fake.Phase).toBe("Loading")
		end)

		t.it("off and on again during the round: the rotation goes on as if nothing happened", function()
			local fake = playing(0)
			fake.Machine:SetRoundsEnabled(false)
			fake.Machine:SetRoundsEnabled(true)
			finishRound(fake)
			fake:Run(0.2)
			t.expect(#fake.Started).toBe(2)
		end)

		t.it("StartNextRound still starts one round while rounds are off; the one after waits", function()
			local fake = playing(0)
			fake.Machine:SetRoundsEnabled(false)
			local ok, reason = fake.Machine:StartNextRound()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(#fake.Started).toBe(2)
			fake:Run(0.45)
			fake:Advance("Intro")
			fake:Advance("Playing")
			finishRound(fake)
			fake:Run(5)
			t.expect(#fake.Started).toBe(2)
		end)

		t.it("is kept through Disable / Enable (a test suspension): Enable waits", function()
			local fake = playing(1)
			fake.Machine:SetRoundsEnabled(false)
			fake.Machine:Disable("Tests")
			fake.Machine:Enable()
			fake:Run(2)
			t.expect(#fake.Started).toBe(1)
			t.expect(fake.Machine:GetPhase()).toBe("Loading")
			fake.Machine:SetRoundsEnabled(true)
			fake:Run(0.1)
			t.expect(#fake.Started).toBe(2)
		end)

		t.it("raises for a non-boolean", function()
			local fake = RotationFakes.new()
			t.expect(function()
				fake.Machine:SetRoundsEnabled(nil :: any)
			end).toThrow("SetRoundsEnabled")
		end)
	end)

	t.describe("HandleRoundClock", function()
		t.it("RoundEndsAt follows a moved end (the time command) and is broadcast", function()
			local fake, players = playing(1)
			local alice = players[1]
			local before = fake.Machine:GetState(alice).RoundEndsAt
			t.expect(before).toBe(fake.EndsAt)
			local sent = #fake.Sent
			fake.EndsAt = (fake.EndsAt :: number) - 300
			fake.Machine:HandleRoundClock()
			t.expect(fake.Machine:GetState(alice).RoundEndsAt).toBe(fake.EndsAt)
			t.expect(fake:LastState(alice).RoundEndsAt).toBe(fake.EndsAt)
			t.expect(#fake.Sent).toBeGreaterThan(sent)
			sent = #fake.Sent
			fake.Machine:HandleRoundClock() -- unchanged: nothing sent
			t.expect(#fake.Sent).toBe(sent)
		end)

		t.it("nil while MatchService's clock is paused; back on resume", function()
			local fake, players = playing(1)
			local alice = players[1]
			local paused = false
			local env: any = fake.Env
			env.IsClockPaused = function(): boolean
				return paused
			end
			paused = true
			fake.Machine:HandleRoundClock()
			t.expect(fake:LastState(alice).RoundEndsAt).toBeNil()
			t.expect(fake.Machine:GetState(alice).Phase).toBe("Round")
			local sent = #fake.Sent
			fake.EndsAt = (fake.EndsAt :: number) + 0.25 -- a paused clock's published end moving along
			fake.Machine:HandleRoundClock()
			t.expect(#fake.Sent).toBe(sent) -- still nil: nothing sent
			fake:Advance("FinalPhase") -- a phase change while paused keeps it nil
			t.expect(fake.Machine:GetState(alice).RoundEndsAt).toBeNil()
			paused = false
			fake.Machine:HandleRoundClock()
			t.expect(fake:LastState(alice).RoundEndsAt).toBe(fake.EndsAt)
		end)

		t.it("does nothing outside a round or while the rotation is off", function()
			local fake = RotationFakes.new()
			fake.Machine:HandleRoundClock()
			t.expect(#fake.Sent).toBe(0)
			local live = playing(1)
			live:Advance("Ended")
			live:Advance("Results")
			local sent = #live.Sent
			live.EndsAt = 5
			live.Machine:HandleRoundClock()
			t.expect(#live.Sent).toBe(sent)
		end)
	end)
end
