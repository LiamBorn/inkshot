--!strict
-- Weapons/WeaponRange — how far the wave H guns reach and how their rounds fly: a level shot from a kid standing on
-- flat ground (the gameplay muzzle: chest 4.2 studs up, 2 studs ahead) integrated with the shared Ballistics (the
-- server simulation, the client prediction and the renderer all use it), measured to the floor or to the lifetime's
-- end.
-- Chat 42 (the user's request "the bullets should travel a bit further"; before it, measured live with
-- Weapons/Playtest/RangeProbe on main caae017): AK 51.6, Pistol 61.7, Burst Rifle 65.7, Shotgun 40.7, RPG 78, Sniper
-- beam 108; Chat 42 made them 68.3 / 65.8 / 84.4 / 52.4 / 100.6 / 138.
-- Straight shots (2026-10-12, the user's request "remove the ink drop, make it shoot straight, but add a little bit of
-- a bullet drop", RIVALS reference in reference/bullet_drop): every shooter round flies dead straight across its
-- gun's whole Range, then drops only a little; level shots still land on the floor (ink paints where it falls), past
-- the old reach; a shot into the sky ends before the sniper's beam length. Identity kept: shotgun short, pistol < AK
-- < burst rifle < sniper (the straight rifles now out-reach the slow RPG rocket). The ballistic solve still lands on
-- the crosshair at its Range, and the shotgun's damage falloff ends inside its reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CHEST = WeaponData.Framework.ChestHeightKid
local FORWARD = WeaponData.Framework.MuzzleForward
-- Before the straight shots (Chat 42's numbers), studs from the feet.
local BEFORE: { [string]: number } = { InkAK = 68.3, InkPistol = 65.8, InkBurstRifle = 84.4, InkShotgun = 52.4, InkRPG = 100.6, InkSniper = 138 }
-- The ranges before Chat 42 (the bots' fight distances were 0.7 x these).
local RANGE_BEFORE: { [string]: number } = { InkAK = 50, InkBurstRifle = 60, InkShotgun = 28 }
-- The guns whose rounds fly straight and then drop a little (the shotgun's pellets fade out mid-air instead).
local DROPPERS = { "InkAK", "InkPistol", "InkBurstRifle", "GyreSplatling" }
local STRAIGHT = { "InkAK", "InkPistol", "InkBurstRifle", "InkShotgun", "GyreSplatling" }

type Shot = { Reach: number, DropStart: number, OneStudDrop: number?, Floor: boolean, LandingAngle: number }

-- A level shot from a kid standing on a floor at y = 0 (feet at the origin); `noFloor` flies it into the sky.
local function levelShot(weaponId: string, noFloor: boolean?): Shot
	local projectile = assert(WeaponData.Require(weaponId).Projectile)
	local origin = Vector3.new(FORWARD, CHEST, 0)
	local state = Ballistics.newState(origin, Vector3.xAxis * projectile.Speed)
	local previous = origin
	local dropStart: number? = nil
	local oneStud: number? = nil
	local function angle(): number
		local velocity = state.Velocity
		return math.deg(math.atan2(-velocity.Y, velocity.X))
	end
	while state.Age + 1e-9 < projectile.Lifetime do
		Ballistics.Step(state, projectile)
		local position = state.Position
		if dropStart == nil and position.Y < CHEST - 1e-4 then
			dropStart = previous.X
		end
		if oneStud == nil and position.Y < CHEST - 1 then
			oneStud = position.X
		end
		if not noFloor and position.Y <= 0 then
			local alpha = previous.Y / (previous.Y - position.Y)
			return {
				Reach = previous.X + (position.X - previous.X) * alpha,
				DropStart = dropStart or position.X,
				OneStudDrop = oneStud,
				Floor = true,
				LandingAngle = angle(),
			}
		end
		previous = position
	end
	return { Reach = state.Position.X, DropStart = dropStart or state.Position.X, OneStudDrop = oneStud, Floor = false, LandingAngle = angle() }
end

-- How far below the level line (studs) a level shot is when it has flown `distance` studs from the muzzle.
local function dropAt(weaponId: string, distance: number): number?
	local projectile = assert(WeaponData.Require(weaponId).Projectile)
	local height = Ballistics.HeightAtDistance(Vector3.zero, Vector3.xAxis, projectile.Speed, projectile, distance)
	return if height ~= nil then -height else nil
end

local function sniperBeam(): number
	return ChargerRules.Range(WeaponData.Require("InkSniper"), 1)
end

return function(t: TestKit.Context)
	t.describe("straight shots (2026-10-12)", function()
		t.it("flies dead straight (no gravity, no drag) across each gun's whole Range", function()
			for _, id in STRAIGHT do
				local definition = WeaponData.Require(id)
				local projectile = assert(definition.Projectile)
				local straight = projectile.StraightTime * projectile.Speed
				t.expect(straight).toBeGreaterThanOrEqual(definition.Range - 0.75)
				t.expect(straight).toBeLessThanOrEqual(definition.Range + 1.5)
				-- no visible drop at its Range (the gravity may start inside the last fixed step): the round meets
				-- the crosshair line there
				local drop = dropAt(id, definition.Range - 0.75)
				t.expect(drop).never.toBeNil()
				t.expect(math.abs(drop :: number)).toBeLessThan(0.05)
				local step = projectile.Speed * WeaponData.Framework.SimulationStep
				t.expect(levelShot(id).DropStart).toBeGreaterThanOrEqual(definition.Range - 0.75 - step)
			end
		end)

		t.it("drops only a little past its Range, then lands on the floor further than before", function()
			for _, id in DROPPERS do
				local definition = WeaponData.Require(id)
				-- under 1.5 studs below the line 16 studs past its Range
				local drop = dropAt(id, definition.Range + 16)
				t.expect(drop).never.toBeNil()
				t.expect(drop :: number).toBeLessThan(1.5)
				local shot = levelShot(id)
				t.expect((shot.OneStudDrop :: number)).toBeGreaterThan(definition.Range + 15)
				-- a level shot still comes down (its ink paints where it lands) at a gentle angle
				t.expect(shot.Floor).toBe(true)
				t.expect(shot.LandingAngle).toBeLessThan(12.5)
				if BEFORE[id] ~= nil then
					t.expect(shot.Reach).toBeGreaterThan(BEFORE[id] + 10)
				end
			end
			-- the AK: straight for 64 studs, one stud of drop past ~89, on the floor ~109 studs out (was 68.3)
			local ak = levelShot("InkAK")
			t.expect((ak.OneStudDrop :: number)).toBeGreaterThan(85)
			t.expect(ak.Reach).toBeGreaterThan(100)
			t.expect(ak.Reach).toBeLessThan(118)
		end)

		t.it("never out-reaches the sniper: a round fired into the sky ends before the beam's length", function()
			for _, id in DROPPERS do
				local sky = levelShot(id, true)
				t.expect(sky.Floor).toBe(false)
				t.expect(sky.Reach).toBeLessThan(sniperBeam())
			end
		end)

		t.it("keeps every gun's identity: shotgun short, pistol < AK < burst rifle < sniper", function()
			local shotgun = levelShot("InkShotgun")
			local pistol = levelShot("InkPistol").Reach
			local ak = levelShot("InkAK").Reach
			local burst = levelShot("InkBurstRifle").Reach
			t.expect(shotgun.Floor).toBe(false) -- the pellets fade out mid-air ...
			t.expect(shotgun.Reach).toBeCloseTo(BEFORE.InkShotgun, 2) -- ... as far out as before
			t.expect(shotgun.Reach).toBeLessThan(pistol)
			t.expect(pistol).toBeLessThan(ak)
			t.expect(ak).toBeLessThan(burst)
			t.expect(burst).toBeLessThan(sniperBeam())
			t.expect(levelShot("InkRPG").Reach).toBeCloseTo(BEFORE.InkRPG, 0.5) -- the rocket is unchanged
			t.expect(sniperBeam()).toBeCloseTo(BEFORE.InkSniper, 0.5)
			local function range(id: string): number
				return WeaponData.Require(id).Range
			end
			t.expect(range("InkShotgun")).toBeLessThan(range("InkPistol"))
			t.expect(range("InkPistol")).toBeLessThan(range("InkAK"))
			t.expect(range("InkAK")).toBeLessThan(range("InkBurstRifle"))
			t.expect(range("InkBurstRifle")).toBeLessThan(range("InkSniper"))
		end)
	end)

	t.describe("wave H gun reach (Chat 42)", function()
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
			-- the trigger range of the shooters ends inside their level shots' reach
			for _, id in { "InkAK", "InkPistol", "InkBurstRifle" } do
				local trigger = WeaponData.Require(id).Range * BotConfig.Fight.FireRange
				t.expect(trigger).toBeLessThan(levelShot(id).Reach + 1.5)
			end
		end)
	end)
end
