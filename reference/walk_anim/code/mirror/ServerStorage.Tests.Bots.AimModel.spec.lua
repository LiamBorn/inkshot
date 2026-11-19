--!strict
-- AimModel: aim error distribution, reaction timing, the aim spring (tracking) and firing tolerance
-- per difficulty (INKWAVE bots.js:117-136, 247-266; BotConfig.Difficulties).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local AimModel = (require :: any)(Bots:WaitForChild("AimModel"))
local BotMath = (require :: any)(Bots:WaitForChild("BotMath"))

local DIFFICULTIES = BotConfig.Difficulties
local ORDER = BotConfig.DifficultyOrder

-- RMS and max |yaw error| over `seconds` of wander (no acquisition), sampled at 60 Hz.
local function wanderStats(profile: any, seed: number, seconds: number): (number, number, number)
	local state = AimModel.newError(Random.new(seed))
	local sum, sumSq, maxAbs, n = 0, 0, 0, 0
	for i = 0, seconds * 60 do
		local yaw = AimModel.ErrorOffsets(state, profile, i / 60)
		sum += yaw
		sumSq += yaw * yaw
		maxAbs = math.max(maxAbs, math.abs(yaw))
		n += 1
	end
	return math.sqrt(sumSq / n), maxAbs, sum / n
end

return function(t: TestKit.Context)
	t.describe("aim error", function()
		t.it("wanders around zero with an amplitude that shrinks with difficulty", function()
			local previousRms = math.huge
			for _, name in ORDER do
				local profile = DIFFICULTIES[name]
				local rms, maxAbs, mean = wanderStats(profile, 11, 120)
				-- Bounded by 0.75 * AimError (|wander| <= 1) and centred.
				t.expect(maxAbs <= 0.75 * profile.AimError + 1e-9).toBe(true)
				t.expect(math.abs(mean) < 0.2 * profile.AimError).toBe(true)
				t.expect(rms > 0.2 * profile.AimError).toBe(true)
				t.expect(rms < previousRms).toBe(true)
				previousRms = rms
			end
		end)

		t.it("overshoots on a new target and settles over max(0.12, 0.9 x reaction)", function()
			for _, name in ORDER do
				local profile = DIFFICULTIES[name]
				local rng = Random.new(5)
				local state = AimModel.newError(rng)
				AimModel.Acquire(state, rng, 10)
				t.expect(math.abs(state.SignYaw) >= 0.5 and math.abs(state.SignYaw) <= 1).toBe(true)
				t.expect(math.abs(state.SignPitch) <= 0.6).toBe(true)
				t.expect(AimModel.AcquisitionWeight(state, profile, 10)).toBeCloseTo(1, 1e-9)
				local tau = math.max(0.12, 0.9 * profile.Reaction)
				t.expect(AimModel.AcquisitionWeight(state, profile, 10 + tau)).toBeCloseTo(math.exp(-1), 1e-9)
				t.expect(AimModel.AcquisitionWeight(state, profile, 10 + 5 * tau) < 0.01).toBe(true)
				-- Right after acquisition the error can exceed the wander bound, never the documented max.
				local yaw = AimModel.ErrorOffsets(state, profile, 10)
				t.expect(math.abs(yaw) <= AimModel.MaxYawError(profile) + 1e-9).toBe(true)
			end
		end)
	end)

	t.describe("reaction timing", function()
		t.it("samples Reaction x U(0.7, 1.3) and fires 0.2 s earlier (INKWAVE's acquiring-tick credit)", function()
			local means: { number } = {}
			for index, name in ORDER do
				local profile = DIFFICULTIES[name]
				local rng = Random.new(100 + index)
				local total = 0
				for _ = 1, 2000 do
					local reaction = AimModel.SampleReaction(profile, rng)
					t.expect(reaction >= 0.7 * profile.Reaction - 1e-9 and reaction <= 1.3 * profile.Reaction + 1e-9).toBe(true)
					local delay = AimModel.ReactionDelay(reaction)
					t.expect(delay).toBeCloseTo(math.max(0, reaction - 0.2), 1e-9)
					total += delay
				end
				means[index] = total / 2000
			end
			-- Chill waits longest, Fierce shoots almost at once (INKWAVE: "Fierce usually none").
			t.expect(means[1] > means[2] and means[2] > means[3]).toBe(true)
			t.expect(means[1]).toBeCloseTo(0.55 - 0.2, 0.03)
			t.expect(means[3] < 0.03).toBe(true)
		end)
	end)

	t.describe("aim spring (tracking)", function()
		t.it("converges on a still target and never turns faster than the cap", function()
			for _, name in ORDER do
				local profile = DIFFICULTIES[name]
				local spring = AimModel.newSpring(0, 0)
				local previous = 0
				for _ = 1, 60 do
					AimModel.StepSpring(spring, 2.0, 0.3, profile.AimOmega, profile.AimTurnRate, 1 / 30)
					local turned = math.abs(BotMath.AngleDiff(previous, spring.Yaw))
					t.expect(turned <= profile.AimTurnRate / 30 + 1e-6).toBe(true)
					previous = spring.Yaw
				end
				t.expect(BotMath.AngleDiff(spring.Yaw, 2.0)).toBeCloseTo(0, 0.01)
				t.expect(spring.Pitch).toBeCloseTo(0.3, 0.01)
			end
		end)

		t.it("lags a moving target less at higher difficulty", function()
			local lags: { number } = {}
			for index, name in ORDER do
				local profile = DIFFICULTIES[name]
				local spring = AimModel.newSpring(0, 0)
				local rate = 1.5 -- rad/s target sweep
				local worst = 0
				for step = 1, 90 do
					local target = rate * step / 30
					AimModel.StepSpring(spring, target, 0, profile.AimOmega, profile.AimTurnRate, 1 / 30)
					if step > 45 then
						worst = math.max(worst, math.abs(BotMath.AngleDiff(spring.Yaw, target)))
					end
				end
				lags[index] = worst
				-- Steady-state lag of a critically damped spring tracking a ramp: 2 * rate / omega.
				t.expect(worst).toBeCloseTo(2 * rate / profile.AimOmega, 0.05)
			end
			t.expect(lags[1] > lags[2] and lags[2] > lags[3]).toBe(true)
		end)

		t.it("clamps the pitch to [-1.1, 1.0]", function()
			local spring = AimModel.newSpring(0, 0)
			for _ = 1, 120 do
				AimModel.StepSpring(spring, 0, -3, 13, 10, 1 / 30)
			end
			t.expect(spring.Pitch).toBeCloseTo(-1.1, 1e-6)
		end)
	end)

	t.describe("lead and firing tolerance", function()
		t.it("leads horizontally by the flight time (none for chargers)", function()
			t.expect(AimModel.LeadTime("Shooter", 68, 136)).toBeCloseTo(0.5, 1e-9)
			t.expect(AimModel.LeadTime("Charger", 68, 136)).toBe(0)
			t.expect(AimModel.LeadTime("Slosher", 88, 100, 0.2)).toBeCloseTo(0.2 + 1, 1e-9)
			local point = AimModel.AimPoint(Vector3.new(0, 0, 0), Vector3.new(10, 50, 0), false, 0.5)
			t.expect(point).toEqual(Vector3.new(5, BotConfig.Aim.TargetHeightKid, 0))
			local squid = AimModel.AimPoint(Vector3.new(0, 0, 0), Vector3.zero, true, 0)
			t.expect(squid.Y).toBeCloseTo(BotConfig.Aim.TargetHeightSquid, 1e-5)
		end)

		t.it("accepts more aim error close up and while already firing", function()
			local near = AimModel.FireTolerance(10, false)
			local far = AimModel.FireTolerance(100, false)
			t.expect(near > far).toBe(true)
			t.expect(far).toBeCloseTo(math.max(0.05, math.atan2(2.2, 100)) * 1.5, 1e-9)
			t.expect(AimModel.FireTolerance(40, true) / AimModel.FireTolerance(40, false)).toBeCloseTo(2.4 / 1.5, 1e-9)
		end)

		t.it("follows the target velocity with the difficulty's tracking lag", function()
			local estimate = Vector3.zero
			local actual = Vector3.new(24, 5, 0)
			estimate = AimModel.TrackVelocity(estimate, actual, 0.15, 0.15)
			t.expect(estimate.X).toBeCloseTo(24 * (1 - math.exp(-1)), 1e-4)
			t.expect(estimate.Y).toBe(0) -- horizontal only
			t.expect(AimModel.TrackVelocity(Vector3.zero, actual, 0, 1 / 30)).toEqual(Vector3.new(24, 0, 0))
		end)
	end)
end
