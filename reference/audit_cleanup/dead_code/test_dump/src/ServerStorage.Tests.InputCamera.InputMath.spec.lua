--!strict
-- Pure input math: radial dead zones, the gamepad look curve, the edge boost, digital move vectors
-- and frame-rate independent smoothing (INKWAVE_Movement.md §14.6, §15).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InputMath = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PAD = InputConfig.Gamepad

local function curve(m: number): number
	return InputMath.lookCurve(m, PAD.LookCurveKnee, PAD.LookCurveKneeOutput, PAD.LookCurveExponent)
end

local function edge(timer: number, magnitude: number, dt: number): (number, number)
	return InputMath.stepEdgeBoost(
		timer,
		magnitude,
		dt,
		PAD.EdgeBoostThreshold,
		PAD.EdgeBoostDelay,
		PAD.EdgeBoostRampTime,
		PAD.EdgeBoostAmount,
		PAD.EdgeBoostTimerCap,
		PAD.EdgeBoostDecayMultiplier
	)
end

return function(t: TestKit.Context)
	t.describe("radialDeadZone", function()
		t.it("ignores deflection inside the inner radius (move 0.14, look 0.11)", function()
			local vector, magnitude = InputMath.radialDeadZone(Vector2.new(0.13, 0), PAD.MoveDeadZone, PAD.MoveOuterDeadZone)
			t.expect(vector).toBe(Vector2.zero)
			t.expect(magnitude).toBe(0)
			local look = InputMath.radialDeadZone(Vector2.new(0, 0.1), PAD.LookDeadZone, PAD.LookOuterDeadZone)
			t.expect(look).toBe(Vector2.zero)
		end)

		t.it("rescales inner..outer to 0..1 and saturates past the outer radius", function()
			local _, atOuter = InputMath.radialDeadZone(Vector2.new(0.95, 0), 0.14, 0.95)
			t.expect(atOuter).toBeCloseTo(1, 1e-5)
			local _, beyond = InputMath.radialDeadZone(Vector2.new(1, 0), 0.14, 0.95)
			t.expect(beyond).toBeCloseTo(1, 1e-5)
			local _, halfway = InputMath.radialDeadZone(Vector2.new(0.545, 0), 0.14, 0.95)
			t.expect(halfway).toBeCloseTo(0.5, 1e-5)
		end)

		t.it("keeps the direction (no axis snapping on diagonals)", function()
			local raw = Vector2.new(0.6, 0.8) * 0.5
			local vector, magnitude = InputMath.radialDeadZone(raw, 0.14, 0.95)
			t.expect(magnitude).toBeCloseTo((0.5 - 0.14) / 0.81, 1e-5)
			t.expect(vector.Unit).toBeCloseTo(Vector2.new(0.6, 0.8), 1e-5)
		end)
	end)

	t.describe("lookCurve", function()
		t.it("hits the INKWAVE knee points: 0 -> 0, 0.75 -> 0.62, 1 -> 1", function()
			t.expect(curve(0)).toBe(0)
			t.expect(curve(0.75)).toBeCloseTo(0.62, 1e-5)
			t.expect(curve(1)).toBeCloseTo(1, 1e-5)
			t.expect(curve(0.5)).toBeCloseTo(0.62 * (0.5 / 0.75) ^ 1.6, 1e-5)
			t.expect(curve(0.875)).toBeCloseTo(0.62 + 0.5 * 0.38, 1e-5)
		end)

		t.it("is continuous at the knee and monotonic", function()
			t.expect(math.abs(curve(0.7499) - curve(0.7501))).toBeLessThan(0.001)
			local previous = -1
			for step = 0, 100 do
				local value = curve(step / 100)
				t.expect(value).toBeGreaterThanOrEqual(previous)
				previous = value
			end
		end)
	end)

	t.describe("stepEdgeBoost", function()
		t.it("adds nothing until the stick has been at the rim for 0.16 s", function()
			local timer, boost = 0, 1
			for _ = 1, 9 do -- 0.15 s
				timer, boost = edge(timer, 1, 1 / 60)
			end
			t.expect(boost).toBeCloseTo(1, 1e-5)
		end)

		t.it("ramps yaw up by 55 % over 0.3 s and caps the timer at 0.5", function()
			local timer, boost = 0, 1
			for _ = 1, 60 do -- 1 s at the rim
				timer, boost = edge(timer, 0.97, 1 / 60)
			end
			t.expect(timer).toBeCloseTo(0.5, 1e-5)
			t.expect(boost).toBeCloseTo(1.55, 1e-5)
			local _, midRamp = edge(0.31 - 1 / 60, 1, 1 / 60)
			t.expect(midRamp).toBeCloseTo(1 + 0.55 * 0.5, 1e-6)
		end)

		t.it("ignores deflection below 0.93 and decays three times faster", function()
			local timer = edge(0, 0.9, 0.1)
			t.expect(timer).toBe(0)
			local decayed = edge(0.5, 0.5, 0.1)
			t.expect(decayed).toBeCloseTo(0.2, 1e-5)
		end)
	end)

	t.describe("digitalMove / clampMagnitude", function()
		t.it("normalises diagonals and cancels opposite keys", function()
			t.expect(InputMath.digitalMove(true, false, true, false)).toBeCloseTo(Vector2.new(1, 1).Unit, 1e-5)
			t.expect(InputMath.digitalMove(true, true, false, false)).toBe(Vector2.zero)
			t.expect(InputMath.digitalMove(false, false, true, false)).toBe(Vector2.new(0, 1))
		end)

		t.it("clamps to a maximum length and drops NaN", function()
			t.expect(InputMath.clampMagnitude(Vector2.new(3, 4), 1)).toBeCloseTo(Vector2.new(0.6, 0.8), 1e-5)
			t.expect(InputMath.clampMagnitude(Vector2.new(0.3, 0.4), 1)).toBe(Vector2.new(0.3, 0.4))
			t.expect(InputMath.clampMagnitude(Vector2.new(0 / 0, 1), 1)).toBe(Vector2.zero)
		end)
	end)

	t.describe("isFiniteVector2", function()
		t.it("rejects NaN, infinities and non-vectors", function()
			t.expect(InputMath.isFiniteVector2(Vector2.new(1, -2))).toBe(true)
			t.expect(InputMath.isFiniteVector2(Vector2.new(0 / 0, 0))).toBe(false)
			t.expect(InputMath.isFiniteVector2(Vector2.new(math.huge, 0))).toBe(false)
			t.expect(InputMath.isFiniteVector2(Vector3.new(1, 2, 3))).toBe(false)
			t.expect(InputMath.isFiniteVector2(nil)).toBe(false)
		end)
	end)
end
