--!strict
-- Wave H hit zones (Shared/Weapons/HitZones, Chat 32): the zone thresholds on the logical kid hurtbox,
-- the closest-approach rule (a steep shot at the chest is not a headshot), squids are all Body, the
-- multipliers and their per-weapon overrides, the rounding, the shotgun falloff and the zone tags.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local KID = PlayerConfig.Hurtbox.KidHeight
local SQUID = PlayerConfig.Hurtbox.SquidHeight
local ZONES = WeaponConfig.Framework.HitZones
local FEET = Vector3.new(10, 2, -4)

-- A horizontal shot along +X passing the hurtbox axis at `height` above the feet, `offset` studs aside.
local function across(height: number, offset: number?): (Vector3, Vector3)
	local y = FEET.Y + height
	local z = FEET.Z + (offset or 0)
	return Vector3.new(FEET.X - 6, y, z), Vector3.new(FEET.X - 1, y, z)
end

return function(t: TestKit.Context)
	t.describe("Classify", function()
		t.it("splits the kid hurtbox at HeadMin and LimbMax (WAVE_H §4.4: 4.6 / 2.4 of 5.8)", function()
			t.expect(ZONES.HeadMin).toBe(4.6)
			t.expect(ZONES.LimbMax).toBe(2.4)
			t.expect(KID).toBe(5.8)
			t.expect(HitZones.Classify(5.8, KID)).toBe("Head")
			t.expect(HitZones.Classify(4.6, KID)).toBe("Head")
			t.expect(HitZones.Classify(4.59, KID)).toBe("Body")
			t.expect(HitZones.Classify(2.4, KID)).toBe("Body")
			t.expect(HitZones.Classify(2.39, KID)).toBe("Limb")
			t.expect(HitZones.Classify(0, KID)).toBe("Limb")
		end)

		t.it("makes every hit on a squid (a shorter hurtbox) a Body hit", function()
			for _, height in { 0, 1, 2.2, 5, 9 } do
				t.expect(HitZones.Classify(height, SQUID)).toBe("Body")
			end
			t.expect(HitZones.Classify(0 / 0, KID)).toBe("Body")
		end)
	end)

	t.describe("ForSegment (where the shot line passes closest to the hurtbox axis)", function()
		t.it("reads level shots by their height", function()
			local p0, p1 = across(5.1)
			t.expect((HitZones.ForSegment(p0, p1, FEET, KID))).toBe("Head")
			p0, p1 = across(3.6)
			t.expect((HitZones.ForSegment(p0, p1, FEET, KID))).toBe("Body")
			p0, p1 = across(1.2)
			t.expect((HitZones.ForSegment(p0, p1, FEET, KID))).toBe("Limb")
			-- grazing the side of the head (1.9 studs from the axis, still inside the hit distance)
			p0, p1 = across(5.2, 1.9)
			t.expect(1.9 < Hurtbox.HitDistance(0.6)).toBe(true)
			t.expect((HitZones.ForSegment(p0, p1, FEET, KID))).toBe("Head")
		end)

		t.it("does not turn a steep shot at the chest into a headshot", function()
			-- 45 degrees down onto the chest (4.2 above the feet): the round touches the hit sphere above the
			-- head first, but its line crosses the body at the chest.
			local chest = FEET + Vector3.new(0, 4.2, 0)
			local down = Vector3.new(1, -1, 0).Unit
			local first = Hurtbox.TestSegment(chest - down * 6, chest - down * 1, FEET, KID, 0.6)
			t.expect(first).never.toBeNil()
			local contact = (chest - down * 6):Lerp(chest - down * 1, first :: number)
			t.expect(contact.Y - FEET.Y).toBeGreaterThan(ZONES.HeadMin) -- the first contact alone would say Head
			-- the 60 Hz step that made the contact (an AK round flies 2.3 studs per step)
			local zone, height = HitZones.ForSegment(chest - down * 3, chest - down * 0.7, FEET, KID)
			t.expect(zone).toBe("Body")
			t.expect(height).toBeCloseTo(4.2, 0.05)
		end)

		t.it("reads a shot from straight above as a headshot and anything on a squid as Body", function()
			local top = FEET + Vector3.new(0.3, 9, 0)
			t.expect((HitZones.ForSegment(top, top - Vector3.new(0, 2, 0), FEET, KID))).toBe("Head")
			-- straight up from below (a grate): the feet; a near-vertical drop starting beside the body: there
			local below = FEET + Vector3.new(0.3, -3, 0)
			t.expect((HitZones.ForSegment(below, below + Vector3.new(0, 2, 0), FEET, KID))).toBe("Limb")
			local beside = FEET + Vector3.new(1.2, 3.5, 0)
			t.expect((HitZones.ForSegment(beside, beside + Vector3.new(-0.2, -2, 0), FEET, KID))).toBe("Body")
			local p0, p1 = across(5.1)
			t.expect((HitZones.ForSegment(p0, p1, FEET, SQUID))).toBe("Body")
		end)
	end)

	t.describe("damage", function()
		t.it("scales by the zone (x1.75 head, x0.8 limb) rounded to whole HP", function()
			t.expect(HitZones.Multiplier("Head")).toBe(1.75)
			t.expect(HitZones.Multiplier("Body")).toBe(1)
			t.expect(HitZones.Multiplier("Limb")).toBe(0.8)
			t.expect(HitZones.Multiplier(nil)).toBe(1)
			local ak = WeaponData.Require("InkAK")
			t.expect(HitZones.Apply(ak.Damage, "Head", ak)).toBe(60) -- 59.5 rounds up
			t.expect(HitZones.Apply(ak.Damage, "Body", ak)).toBe(34)
			t.expect(HitZones.Apply(ak.Damage, "Limb", ak)).toBe(27)
			t.expect(HitZones.Apply(0, "Head", ak)).toBe(0)
			t.expect(HitZones.Apply(0.2, "Limb", ak)).toBe(1) -- a landed hit never rounds to nothing
		end)

		t.it("uses a weapon's own multipliers (shotgun pellets: x1.2 head since 2026-11-03)", function()
			local shotgun = WeaponData.Require("InkShotgun")
			t.expect(HitZones.Multiplier("Head", shotgun)).toBe(1.2)
			t.expect(HitZones.Multiplier("Limb", shotgun)).toBe(0.8)
			t.expect(HitZones.Apply(shotgun.Damage, "Head", shotgun)).toBe(25) -- 21 x 1.2 = 25.2
		end)

		t.it("lets shotgun pellets fall off after 13 studs, to 40 % at 36 (Chat 42: was 10 -> 28)", function()
			local shotgun = WeaponData.Require("InkShotgun")
			t.expect(HitZones.Falloff(shotgun, 3)).toBe(1)
			t.expect(HitZones.Falloff(shotgun, 13)).toBe(1)
			t.expect(HitZones.Falloff(shotgun, 24.5)).toBeCloseTo(0.7, 1e-6)
			t.expect(HitZones.Falloff(shotgun, 36)).toBeCloseTo(0.4, 1e-6)
			t.expect(HitZones.Falloff(shotgun, 60)).toBeCloseTo(0.4, 1e-6)
			t.expect(HitZones.Falloff(WeaponData.Require("InkAK"), 60)).toBe(1)
		end)

		t.it("carries the zone in the damage tags without touching the shared base list", function()
			local base = table.freeze({ "Direct" })
			local tags = HitZones.Tags(base, "Head")
			t.expect(tags).toEqual({ "Direct", "Head" })
			t.expect(#base).toBe(1)
			t.expect(HitZones.FromTags(tags)).toBe("Head")
			t.expect(HitZones.FromTags({ "Splash" })).toBeNil()
			t.expect(HitZones.FromTags(nil)).toBeNil()
			t.expect(HitZones.Tags(nil, nil)).toEqual({})
		end)
	end)
end
