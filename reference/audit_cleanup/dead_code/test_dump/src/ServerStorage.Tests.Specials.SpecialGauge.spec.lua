--!strict
--[[
	Unit (Edit mode): the special gauge rules (Shared/Weapons/Specials/SpecialGauge) and the special
	data — per-weapon costs (INKWAVE specialCost), charge from claimed cells (16 cells = 1 point),
	no overflow, no charge while active, Q12 (special paint never charges), Q1 (death keeps 50 %,
	carried), ready flag, attribute quantisation; SpecialConfig vs ItemCatalog and INKWAVE x4.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SpecialGauge = require(ReplicatedStorage.Shared.Weapons.Specials.SpecialGauge)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SPECIALS = SpecialConfig.Specials :: any

return function(t: TestKit.Context)
	t.describe("SpecialConfig", function()
		t.it("has an entry for every Special of the ItemCatalog and nothing else", function()
			local catalog: { [string]: boolean } = {}
			for id, item in (ItemCatalog :: any).Items do
				if type(item) == "table" and item.Kind == "Special" then
					catalog[id] = true
				end
			end
			t.expect(catalog.TidalSlam).toBe(true)
			t.expect(catalog.InkTempest).toBe(true)
			for id, entry in SPECIALS do
				t.expect(catalog[id]).toBe(true)
				t.expect(entry.Id).toBe(id)
				t.expect(entry.Kind == "Slam" or entry.Kind == "Storm").toBe(true)
			end
		end)

		t.it("carries INKWAVE 53b9aa3's numbers at 4 studs per metre", function()
			local slam = SPECIALS.TidalSlam
			t.expect(slam.Rise.Speed).toBe(46)
			t.expect(slam.Rise.Gravity).toBe(90)
			t.expect(slam.Fall.Speed).toBe(136)
			-- (2026-11-03, weapon balance: BalanceConfig) radius 20.8 -> 16, kill radius 12.8 -> 8, armour x0.25 -> x0.5,
			-- untouchable 0.3 -> 0.15 s; the paint below keeps INKWAVE's
			t.expect(slam.Blast.Radius).toBeCloseTo(16, 1e-9)
			t.expect(slam.Blast.KillRadius).toBeCloseTo(8, 1e-9)
			t.expect(slam.ArmorMultiplier).toBeCloseTo(0.5, 1e-9)
			t.expect(slam.InvulnerableAfter).toBeCloseTo(0.15, 1e-9)
			t.expect(slam.Paint.CenterRadius).toBeCloseTo(0.72 * 20.8, 1e-9)
			local storm = SPECIALS.InkTempest
			t.expect(storm.Throw.Speed).toBe(64)
			t.expect(storm.Cloud.Height).toBeCloseTo(18.4, 1e-9)
			t.expect(storm.Cloud.Radius).toBeCloseTo(13.6, 1e-9)
			t.expect(storm.Cloud.DriftSpeed).toBeCloseTo(4.4, 1e-9)
			t.expect(storm.Cloud.Duration).toBeCloseTo(6.5, 1e-9)
			t.expect(storm.Damage.PerSecond).toBe(76) -- (2026-11-03, weapon balance; wave H 68 = INKWAVE 34 x2)
			t.expect(storm.Rain.Interval).toBeCloseTo(0.045, 1e-9)
		end)
	end)

	t.describe("SpecialGauge", function()
		t.it("costs the weapon's SpecialPoints, else the special's default", function()
			t.expect(SpecialGauge.CostFor("InkAK", "TidalSlam")).toBe(190)
			t.expect(SpecialGauge.CostFor("SwellRoller", "TidalSlam")).toBe(170)
			t.expect(SpecialGauge.CostFor("InkSniper", "InkTempest")).toBe(180)
			t.expect(SpecialGauge.CostFor("GyreSplatling", "InkTempest")).toBe(195)
			t.expect(SpecialGauge.CostFor("NoSuchWeapon", "InkTempest")).toBe(SPECIALS.InkTempest.DefaultPoints)
			t.expect(SpecialGauge.CostFor(nil, nil)).toBeGreaterThan(0)
		end)

		t.it("turns claimed cells into points (1 point per 16 cells x ChargeRate)", function()
			t.expect(SpecialGauge.PointsForCells(16)).toBeCloseTo(PlayerConfig.Special.ChargeRate, 1e-9)
			t.expect(SpecialGauge.PointsForCells(0)).toBe(0)
			t.expect(SpecialGauge.PointsForCells(-5)).toBe(0)
			t.expect(SpecialGauge.PointsForCells(0 / 0)).toBe(0)
		end)

		t.it("fills to the cost without overflow and reports the moment it becomes ready", function()
			local gauge = SpecialGauge.new(190)
			local added, ready = SpecialGauge.AddPoints(gauge, 100)
			t.expect(added).toBe(100)
			t.expect(ready).toBe(false)
			t.expect(SpecialGauge.Fraction(gauge)).toBeCloseTo(100 / 190, 1e-9)
			added, ready = SpecialGauge.AddPoints(gauge, 500)
			t.expect(added).toBe(90)
			t.expect(ready).toBe(true)
			t.expect(gauge.Points).toBe(190)
			added, ready = SpecialGauge.AddPoints(gauge, 5)
			t.expect(added).toBe(0)
			t.expect(ready).toBe(false)
			t.expect(SpecialGauge.IsReady(gauge)).toBe(true)
		end)

		t.it("does not charge while the special is active and is not ready while active", function()
			local gauge = SpecialGauge.new(180)
			SpecialGauge.SetFraction(gauge, 1)
			gauge.Active = true
			t.expect(SpecialGauge.IsReady(gauge)).toBe(false)
			SpecialGauge.Consume(gauge)
			t.expect((SpecialGauge.AddPoints(gauge, 50))).toBe(0)
			gauge.Active = false
			t.expect((SpecialGauge.AddPoints(gauge, 50))).toBe(50)
		end)

		t.it("never charges from special paint or paint without a combatant (GAMEPLAY Q12)", function()
			t.expect(SpecialGauge.ChargesFrom("Special", 3)).toBe(false)
			t.expect(SpecialGauge.ChargesFrom("Weapon", nil)).toBe(false)
			for _, kind in { "Weapon", "Trail", "Roller", "Bomb", "System", "Environment" } do
				t.expect(SpecialGauge.ChargesFrom(kind, 3)).toBe(true)
			end
		end)

		t.it("keeps 50 % through death, repeatedly (GAMEPLAY Q1)", function()
			local gauge = SpecialGauge.new(200)
			SpecialGauge.AddPoints(gauge, 200)
			SpecialGauge.ApplyDeath(gauge)
			t.expect(gauge.Points).toBeCloseTo(200 * PlayerConfig.Special.KeepOnDeath, 1e-9)
			t.expect(SpecialGauge.IsReady(gauge)).toBe(false)
			SpecialGauge.ApplyDeath(gauge)
			t.expect(gauge.Points).toBeCloseTo(50, 1e-9)
			SpecialGauge.ApplyDeath(gauge, 0)
			t.expect(gauge.Points).toBe(0)
		end)

		t.it("clamps the points when the cost drops (weapon change)", function()
			local gauge = SpecialGauge.new(195)
			SpecialGauge.AddPoints(gauge, 190)
			SpecialGauge.SetCost(gauge, 170)
			t.expect(gauge.Points).toBe(170)
			t.expect(SpecialGauge.IsReady(gauge)).toBe(true)
			SpecialGauge.SetCost(gauge, -1)
			t.expect(gauge.Cost).toBe(170)
		end)

		t.it("quantises the replicated fraction without showing a full orb early", function()
			t.expect(SpecialGauge.Quantize(0.12345, 0.001)).toBeCloseTo(0.123, 1e-9)
			t.expect(SpecialGauge.Quantize(0.99991, 0.001)).toBeCloseTo(0.999, 1e-9)
			t.expect(SpecialGauge.Quantize(1, 0.001)).toBe(1)
			t.expect(SpecialGauge.Quantize(-2, 0.001)).toBe(0)
		end)

		-- Chat 28 (PERFORMANCE.md §7.2): paint-driven SpecialCharge writes are throttled per combatant.
		t.it("writes paint-driven charge changes at most every ReplicationInterval, except READY and big jumps", function()
			local RULES = PlayerConfig.Special
			local jump = RULES.ReplicationJump
			t.expect(RULES.ReplicationInterval).toBeCloseTo(0.2, 1e-9) -- 5 Hz per combatant
			t.expect(SpecialGauge.WriteNow(nil, 0.1, false, 10, 10.2)).toBe(true) -- first value
			t.expect(SpecialGauge.WriteNow(0.1, 0.11, false, 10, nil)).toBe(true) -- no write yet
			t.expect(SpecialGauge.WriteNow(0.1, 0.11, false, 10.1, 10.2)).toBe(false) -- held back
			t.expect(SpecialGauge.WriteNow(0.1, 0.11, false, 10.2, 10.2)).toBe(true) -- due
			t.expect(SpecialGauge.WriteNow(0.1, 0.1 + jump / 2, false, 10.1, 10.2)).toBe(false) -- small step
			t.expect(SpecialGauge.WriteNow(0.1, 0.1 + 2 * jump, false, 10.1, 10.2)).toBe(true) -- big jump
			t.expect(SpecialGauge.WriteNow(0.5, 0.5 - 2 * jump, false, 10.1, 10.2)).toBe(true) -- big drop
			t.expect(SpecialGauge.WriteNow(0.97, 1, true, 10.1, 10.2)).toBe(true) -- READY at once
		end)
	end)
end
