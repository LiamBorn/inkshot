--!strict
-- Hud/AmmoModel — the crosshair ammo text "28 | 90" (magazine | rounds the ink tank can still reload),
-- the low-magazine rule and the reload progress (WAVE_H §4.3 / §4.4).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local AmmoModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.AmmoModel)

return function(t: TestKit.Context)
	t.describe("AmmoModel", function()
		t.it("counts the rounds the tank can still reload (whole rounds, never negative)", function()
			t.expect(AmmoModel.reserve(90, 1)).toBe(90)
			t.expect(AmmoModel.reserve(100, 100 / 210)).toBe(210) -- a full tank = 210 rounds (float-safe)
			t.expect(AmmoModel.reserve(62, 0.5)).toBe(124)
			t.expect(AmmoModel.reserve(0.4, 0.5)).toBe(0)
			t.expect(AmmoModel.reserve(-5, 1)).toBe(0)
			t.expect(AmmoModel.reserve(nil, 1)).toBeNil()
			t.expect(AmmoModel.reserve(50, nil)).toBeNil()
			t.expect(AmmoModel.reserve(50, 0)).toBeNil()
			t.expect(AmmoModel.reserve(0 / 0, 1)).toBeNil()
		end)

		t.it("writes magazine | reserve, the magazine alone, or nothing without a magazine", function()
			t.expect(AmmoModel.text(28, 30, 90)).toBe("28 | 90")
			t.expect(AmmoModel.text(0, 30, 0)).toBe("0 | 0")
			t.expect(AmmoModel.text(12.6, 12, 40.9)).toBe("12 | 40")
			t.expect(AmmoModel.text(5, 5, nil)).toBe("5")
			t.expect(AmmoModel.text(5, nil, 10)).toBeNil()
			t.expect(AmmoModel.text(5, 0, 10)).toBeNil()
			t.expect(AmmoModel.text(nil, 30, 10)).toBeNil()
		end)

		t.it("reads a magazine at a quarter or less (at least one round) as low", function()
			t.expect(AmmoModel.isLow(7, 30)).toBe(true)
			t.expect(AmmoModel.isLow(8, 30)).toBe(false)
			t.expect(AmmoModel.isLow(1, 5)).toBe(true)
			t.expect(AmmoModel.isLow(2, 5)).toBe(false)
			t.expect(AmmoModel.isLow(0, 1)).toBe(true)
			t.expect(AmmoModel.isLow(nil, 30)).toBe(false)
			t.expect(AmmoModel.isLow(3, nil)).toBe(false)
		end)

		t.it("measures the reload from when it was seen to ReloadEndsAt", function()
			t.expect(AmmoModel.reloadProgress(10, 12, 10)).toBe(0)
			t.expect(AmmoModel.reloadProgress(10, 12, 11)).toBeCloseTo(0.5, 1e-9)
			t.expect(AmmoModel.reloadProgress(10, 12, 13)).toBe(1)
			t.expect(AmmoModel.reloadProgress(nil, 12, 11)).toBe(0) -- unseen start: starts now
			t.expect(AmmoModel.reloadProgress(10, nil, 11)).toBeNil()
			t.expect(AmmoModel.reloadProgress(12, 12, 12)).toBe(1)
		end)
	end)
end
