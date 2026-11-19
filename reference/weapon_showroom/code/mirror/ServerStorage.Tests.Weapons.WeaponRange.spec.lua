--!strict
-- Weapons/WeaponRange — how far the wave H guns reach (Chat 42, the user's request "the bullets should travel a
-- bit further"): a level shot from a kid standing on flat ground (the gameplay muzzle: chest 4.2 studs up, 2
-- studs ahead) integrated with the shared Ballistics (the server simulation, the client prediction and the
-- renderer all use it), measured to the floor or to the lifetime's end. Before (main caae017, measured live with
-- Weapons/Playtest/RangeProbe): AK 51.6, Pistol 61.7, Burst Rifle 65.7, Shotgun 40.7, RPG 78, Sniper beam 108.
-- Every gun now reaches ~25-30 % further (the pistol stays below the AK), keeps its identity (shotgun short,
-- pistol < AK < burst rifle < sniper), drops later, its ballistic solve still lands on the crosshair at its
-- Range, and the shotgun's damage falloff ends inside its reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local BotUse = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CHEST = WeaponData.Framework.ChestHeightKid
local FORWARD = WeaponData.Framework.MuzzleForward
-- Before Chat 42 (live RangeProbe on caae017), studs from the feet.
local BEFORE: { [string]: number } = { InkAK = 51.6, InkPistol = 61.7, InkBurstRifle = 65.7, InkShotgun = 40.7, InkRPG = 78.0, InkSniper = 108 }
local DROP_BEFORE: { [string]: number } = { InkAK = 17.9, InkPistol = 24.5, InkBurstRifle = 26.0, InkShotgun = 17.0 }
-- The ranges before Chat 42 (the bots' fight distances were 0.7 x these).
local RANGE_BEFORE: { [string]: number } = { InkAK = 50, InkBurstRifle = 60, InkShotgun = 28 }

type Shot = { Reach: number, DropStart: number, OneStudDrop: number? }

-- A level shot from a kid standing on a floor at y = 0 (feet at the origin).
local function levelShot(weaponId: string): Shot
	local projectile = assert(WeaponData.Require(weaponId).Projectile)
	local origin = Vector3.new(FORWARD, CHEST, 0)
	local state = Ballistics.newState(origin, Vector3.xAxis * projectile.Speed)
	local previous = origin
	local dropStart: number? = nil
	local oneStud: number? = nil
	while state.Age + 1e-9 < projectile.Lifetime do
		Ballistics.Step(state, projectile)
		local position = state.Position
		if dropStart == nil and position.Y < CHEST - 1e-4 then
			dropStart = previous.X
		end
		if oneStud == nil and position.Y < CHEST - 1 then
			oneStud = position.X
		end
		if position.Y <= 0 then
			local alpha = previous.Y / (previous.Y - position.Y)
			return { Reach = previous.X + (position.X - previous.X) * alpha, DropStart = dropStart or position.X, OneStudDrop = oneStud }
		end
		previous = position
	end
	return { Reach = state.Position.X, DropStart = dropStart or state.Position.X, OneStudDrop = oneStud }
end

local function sniperBeam(): number
	return ChargerRules.Range(WeaponData.Require("InkSniper"), 1)
end

return function(t: TestKit.Context)
	t.describe("wave H gun reach (Chat 42)", function()
		t.it("reaches ~25-30 % further than before (the pistol a little, staying below the AK)", function()
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkRPG" } do
				local reach = levelShot(id).Reach
				t.expect(reach / BEFORE[id]).toBeGreaterThanOrEqual(1.25)
				t.expect(reach / BEFORE[id]).toBeLessThanOrEqual(1.36)
			end
			t.expect(sniperBeam() / BEFORE.InkSniper).toBeGreaterThanOrEqual(1.25)
			t.expect(sniperBeam() / BEFORE.InkSniper).toBeLessThanOrEqual(1.3)
			local pistol = levelShot("InkPistol").Reach
			t.expect(pistol).toBeGreaterThan(BEFORE.InkPistol)
			-- its Range (where rounds reach the crosshair point) grew like the others'
			t.expect(WeaponData.Require("InkPistol").Range / 46).toBeGreaterThanOrEqual(1.25)
		end)

		t.it("keeps every gun's identity: shotgun short, pistol < AK < burst rifle < sniper, the RPG between", function()
			local shotgun = levelShot("InkShotgun").Reach
			local pistol = levelShot("InkPistol").Reach
			local ak = levelShot("InkAK").Reach
			local burst = levelShot("InkBurstRifle").Reach
			local rpg = levelShot("InkRPG").Reach
			t.expect(shotgun).toBeLessThan(pistol)
			t.expect(pistol).toBeLessThan(ak)
			t.expect(ak).toBeLessThan(burst)
			t.expect(burst).toBeLessThan(rpg)
			t.expect(rpg).toBeLessThan(sniperBeam())
			local function range(id: string): number
				return WeaponData.Require(id).Range
			end
			t.expect(range("InkShotgun")).toBeLessThan(range("InkPistol"))
			t.expect(range("InkPistol")).toBeLessThan(range("InkAK"))
			t.expect(range("InkAK")).toBeLessThan(range("InkBurstRifle"))
			t.expect(range("InkBurstRifle")).toBeLessThan(range("InkSniper"))
		end)

		t.it("drops later: the straight phase and the first stud of drop moved out", function()
			for id, before in DROP_BEFORE do
				local shot = levelShot(id)
				t.expect(shot.DropStart).toBeGreaterThan(before)
			end
			t.expect((levelShot("InkAK").OneStudDrop :: number)).toBeGreaterThan(45) -- was 35
		end)

		t.it("lands on the crosshair point across its whole Range (the ballistic solve, chest-high targets)", function()
			for _, id in { "InkAK", "InkPistol", "InkBurstRifle" } do
				local definition = WeaponData.Require(id)
				local projectile = assert(definition.Projectile)
				t.expect(projectile.BallisticSolve).toBe(true)
				-- every gun reaches past its Range on a level shot
				t.expect(levelShot(id).Reach).toBeGreaterThan(definition.Range)
				local origin = Vector3.new(0, CHEST, 0)
				for _, distance in { 20, definition.Range * 0.75, definition.Range } do
					local target = Vector3.new(distance, CHEST, 0)
					local pitch = Ballistics.SolvePitch(origin, target, projectile.Speed, projectile)
					t.expect(pitch).never.toBeNil()
					local direction = Ballistics.CorrectDirection(origin, Vector3.xAxis, target, projectile.Speed, projectile, definition.Range)
					local height = Ballistics.HeightAtDistance(origin, direction, projectile.Speed, projectile, distance)
					t.expect(height).never.toBeNil()
					t.expect(math.abs(height :: number)).toBeLessThan(WeaponData.Framework.BallisticSolve.Tolerance)
				end
			end
			-- the RPG flies straight for its whole Range
			local rpg = WeaponData.Require("InkRPG")
			local rocket = assert(rpg.Projectile)
			t.expect(rocket.Speed * rocket.Lifetime).toBeCloseTo(rpg.Range, 0.5)
		end)

		t.it("keeps the shotgun's damage falloff inside its reach", function()
			local shotgun = WeaponData.Require("InkShotgun")
			local falloff = assert(shotgun.Falloff)
			local reach = levelShot("InkShotgun").Reach
			t.expect(falloff.End).toBeLessThan(reach)
			t.expect(falloff.End).toBe(shotgun.Range)
			t.expect(HitZones.Falloff(shotgun, falloff.Start)).toBe(1)
			t.expect(HitZones.Falloff(shotgun, reach)).toBeCloseTo(falloff.MinScale, 1e-9)
		end)

		t.it("keeps the bots' fight distances and lets them fire as far as the guns reach", function()
			-- INKWAVE's 0.7 x range (0.8 chargers) of the ranges before Chat 42 = BotUse.PreferredShare of today's
			for id, oldRange in RANGE_BEFORE do
				t.expect(BotUse.Profile(id).PreferredRange).toBeCloseTo(oldRange * 0.7, 1)
			end
			t.expect(BotUse.Profile("InkSniper").PreferredRange).toBeCloseTo(108 * 0.8, 1)
			-- the trigger range of the shooters ends about where their level shots land (before Chat 42 the AK
			-- fired at 54 studs with shots landing at 51.6)
			for _, id in { "InkAK", "InkPistol", "InkBurstRifle" } do
				local trigger = WeaponData.Require(id).Range * BotConfig.Fight.FireRange
				t.expect(trigger).toBeLessThan(levelShot(id).Reach + 1.5)
			end
		end)
	end)
end
