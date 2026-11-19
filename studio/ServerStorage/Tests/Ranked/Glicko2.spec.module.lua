--!strict
-- Glicko-2 maths (Shared/Ranked/Glicko2): Glickman's worked example, symmetry, inactivity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glicko2 = require(game:GetService("ServerScriptService").Server.Services.RankedService.Glicko2) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local OPTIONS = { Tau = 0.5 }

return function(t: TestKit.Context)
	t.describe("Glicko2", function()
		t.it("reproduces Glickman's worked example (1500/200/0.06 vs 1400, 1550, 1700)", function()
			local player = { Rating = 1500, Rd = 200, Volatility = 0.06 }
			local updated = Glicko2.update(player, {
				{ Rating = 1400, Rd = 30, Score = 1 },
				{ Rating = 1550, Rd = 100, Score = 0 },
				{ Rating = 1700, Rd = 300, Score = 0 },
			}, OPTIONS)
			t.expect(updated.Rating).toBeCloseTo(1464.06, 0.05)
			t.expect(updated.Rd).toBeCloseTo(151.52, 0.05)
			t.expect(updated.Volatility).toBeCloseTo(0.05999, 0.0001)
			-- inputs are never modified
			t.expect(player.Rating).toBe(1500)
		end)

		t.it("moves equal players by the same amount in opposite directions", function()
			local a = { Rating = 1500, Rd = 120, Volatility = 0.06 }
			local winner = Glicko2.update(a, { { Rating = 1500, Rd = 120, Score = 1 } }, OPTIONS)
			local loser = Glicko2.update(a, { { Rating = 1500, Rd = 120, Score = 0 } }, OPTIONS)
			t.expect(winner.Rating - 1500).toBeGreaterThan(0)
			t.expect(winner.Rating - 1500).toBeCloseTo(1500 - loser.Rating, 1e-6)
			t.expect(winner.Rd).toBeLessThan(120)
			local draw = Glicko2.update(a, { { Rating = 1500, Rd = 120, Score = 0.5 } }, OPTIONS)
			t.expect(draw.Rating).toBeCloseTo(1500, 1e-6)
		end)

		t.it("rewards upsets more than expected wins", function()
			local player = { Rating = 1500, Rd = 100, Volatility = 0.06 }
			local upset = Glicko2.update(player, { { Rating = 1800, Rd = 100, Score = 1 } }, OPTIONS)
			local expected = Glicko2.update(player, { { Rating = 1200, Rd = 100, Score = 1 } }, OPTIONS)
			t.expect(upset.Rating - 1500).toBeGreaterThan(expected.Rating - 1500)
		end)

		t.it("computes symmetric expected scores", function()
			local ab = Glicko2.expectedScore(1600, 1400, 80)
			local ba = Glicko2.expectedScore(1400, 1600, 80)
			t.expect(ab).toBeGreaterThan(0.5)
			t.expect(ab + ba).toBeCloseTo(1, 1e-9)
			t.expect(Glicko2.expectedScore(1500, 1500, 350)).toBeCloseTo(0.5, 1e-9)
			t.expect(Glicko2.g(0)).toBeCloseTo(1, 1e-9)
		end)

		t.it("grows only the deviation in an empty period and when inactive", function()
			local player = { Rating = 1700, Rd = 50, Volatility = 0.06 }
			local idle = Glicko2.update(player, {}, OPTIONS)
			t.expect(idle.Rating).toBe(1700)
			t.expect(idle.Rd).toBeCloseTo(math.sqrt((50 / 173.7178) ^ 2 + 0.06 ^ 2) * 173.7178, 1e-6)
			local decayed = Glicko2.decay(player, 4, 350)
			t.expect(decayed.Rd).toBeGreaterThan(idle.Rd)
			t.expect(decayed.Rating).toBe(1700)
			t.expect(Glicko2.decay(player, 100000, 350).Rd).toBe(350)
			t.expect(Glicko2.decay(player, 0, 350).Rd).toBe(50)
		end)
	end)
end
