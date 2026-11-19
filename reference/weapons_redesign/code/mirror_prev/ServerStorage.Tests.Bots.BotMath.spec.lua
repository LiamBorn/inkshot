--!strict
-- BotMath: GAMEPLAY Q9 (INKWAVE per-frame probabilities converted to rates), angles, ranges.

local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotMath = (require :: any)(Bots:WaitForChild("BotMath"))

-- Probability that an event happens within `seconds` when rolled every `dt` with BotMath.Roll.
local function chanceOver(rate: number, dt: number, seconds: number): number
	local steps = math.floor(seconds / dt + 0.5)
	local miss = 1
	for _ = 1, steps do
		miss *= 1 - BotMath.ChanceInStep(rate, dt)
	end
	return 1 - miss
end

return function(t: TestKit.Context)
	t.describe("rate conversion (Q9)", function()
		t.it("converts a per-frame probability at 60 fps into an equivalent rate", function()
			for _, p in { 0.01, 0.02, 0.036, 0.3, 0.48 } do
				local rate = BotMath.RateFromPerFrame(p)
				t.expect(rate).toBeCloseTo(-math.log(1 - p) * 60, 1e-9)
				-- One 1/60 s step reproduces INKWAVE's per-frame chance exactly.
				t.expect(BotMath.ChanceInStep(rate, 1 / 60)).toBeCloseTo(p, 1e-9)
			end
		end)

		t.it("makes the same choice over a second at any tick rate (INKWAVE's per-frame rolls did not)", function()
			local rate = BotMath.RateFromPerFrame(0.02) -- INKWAVE bomb chance per frame
			local reference = chanceOver(rate, 1 / 60, 1)
			for _, dt in { 1 / 240, 1 / 30, 1 / 20, 1 / 10 } do
				t.expect(chanceOver(rate, dt, 1)).toBeCloseTo(reference, 1e-9)
			end
			-- A per-frame roll without dt would differ by frame rate: 30 fps rolls half as often.
			local perFrame30 = 1 - (1 - 0.02) ^ 30
			local perFrame60 = 1 - (1 - 0.02) ^ 60
			t.expect(math.abs(perFrame30 - perFrame60) > 0.1).toBe(true)
			t.expect(reference).toBeCloseTo(perFrame60, 1e-9)
		end)

		t.it("handles the edges: zero, certainty, non-positive dt", function()
			t.expect(BotMath.RateFromPerFrame(0)).toBe(0)
			t.expect(BotMath.RateFromPerFrame(-1)).toBe(0)
			t.expect(BotMath.RateFromPerFrame(1) > 1000).toBe(true)
			t.expect(BotMath.ChanceInStep(5, 0)).toBe(0)
			t.expect(BotMath.ChanceInStep(0, 1)).toBe(0)
			t.expect(function()
				BotMath.RateFromPerFrame(0.5, 0)
			end).toThrow("frameRate")
		end)

		t.it("rolls events at the expected frequency (seeded)", function()
			local rng = Random.new(42)
			local rate = 2.2
			local dt = 1 / 30
			local hits = 0
			local steps = 30 * 600 -- ten minutes of ticks
			for _ = 1, steps do
				if BotMath.Roll(rng, rate, dt) then
					hits += 1
				end
			end
			local expected = steps * BotMath.ChanceInStep(rate, dt)
			t.expect(math.abs(hits - expected) / expected < 0.08).toBe(true)
		end)
	end)

	t.describe("angles and ranges", function()
		t.it("wraps angle differences into [-pi, pi]", function()
			t.expect(BotMath.AngleDiff(0, math.pi / 2)).toBeCloseTo(math.pi / 2, 1e-9)
			t.expect(BotMath.AngleDiff(3, -3)).toBeCloseTo(2 * math.pi - 6, 1e-9)
			t.expect(BotMath.AngleDiff(-3, 3)).toBeCloseTo(6 - 2 * math.pi, 1e-9)
			t.expect(BotMath.WrapAngle(3 * math.pi)).toBeCloseTo(-math.pi, 1e-9)
		end)

		t.it("round-trips Roblox yaw/pitch and directions", function()
			for _, yaw in { 0, 1, -2, 3 } do
				for _, pitch in { -0.8, 0, 0.5 } do
					local direction = BotMath.DirectionOf(yaw, pitch)
					t.expect(direction.Magnitude).toBeCloseTo(1, 1e-5)
					local cf = CFrame.fromOrientation(pitch, yaw, 0)
					t.expect((cf.LookVector - direction).Magnitude < 1e-5).toBe(true)
					local y2, p2, d = BotMath.AnglesTo(Vector3.zero, direction * 10)
					t.expect(BotMath.AngleDiff(y2, yaw)).toBeCloseTo(0, 1e-4)
					t.expect(p2).toBeCloseTo(pitch, 1e-4)
					t.expect(d).toBeCloseTo(10, 1e-4)
				end
			end
		end)

		t.it("keeps the aim wander in [-1, 1] and uniform draws in range", function()
			local rng = Random.new(3)
			for i = 0, 400 do
				local w = BotMath.Wander(i * 0.37)
				t.expect(w >= -1 and w <= 1).toBe(true)
				local u = BotMath.Uniform(rng, { 0.7, 1.3 })
				t.expect(u >= 0.7 and u <= 1.3).toBe(true)
			end
		end)
	end)
end
