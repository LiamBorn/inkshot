--!strict
-- BombAim: the aim a bot sends with a throw lands the arc on the target under the SHARED throw
-- formula (ThrowMath.LaunchVelocity: pitch offset, clamps, UpBoost, inherited velocity) and the
-- config gravity; sideways drift from the thrower's velocity is cancelled; out-of-reach targets get
-- the farthest throw; the Ink Tempest canister's CanisterLifetime caps the flight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BombAim = (require :: any)(Bots:WaitForChild("BombAim"))

local BOMB = SubWeaponConfig.Subs.InkGrenade
local TEMPEST = SpecialConfig.Specials.InkTempest
local MAX_INHERIT = SubWeaponConfig.Framework.MaxInheritSpeed

-- Where a throw first descends through `targetY` (or where it is after `maxTime`), no drag.
local function landing(origin: Vector3, velocity: Vector3, gravity: number, targetY: number, maxTime: number?): Vector3
	local h = targetY - origin.Y
	local disc = velocity.Y * velocity.Y - 2 * gravity * h
	local time = if disc >= 0 then (velocity.Y + math.sqrt(disc)) / gravity else (maxTime or 0)
	if maxTime ~= nil then
		time = math.min(time, maxTime)
	end
	return Vector3.new(origin.X + velocity.X * time, targetY, origin.Z + velocity.Z * time)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

return function(t: TestKit.Context)
	t.it("lands a standing throw's first contact on targets within its reach", function()
		local feet = Vector3.new(10, 2, -5)
		local origin = ThrowMath.SpawnOrigin(feet, BOMB.Throw)
		-- (the reach at the thrower's feet level runs from ~14.6 studs at MinPitch to ~65.3; Speed 72 since 2026-10-10)
		for _, distance in { 16, 24, 40, 60 } do
			for _, angle in { 0, 1.1, 2.7, 4.2 } do
				local target = feet + Vector3.new(math.sin(angle) * distance, 0, math.cos(angle) * distance)
				local direction, miss = BombAim.Solve(origin, target, BOMB.Throw, BOMB.Gravity, Vector3.zero, MAX_INHERIT)
				t.expect(math.abs(direction.Magnitude - 1) < 1e-4).toBe(true)
				t.expect(miss < 0.5).toBe(true)
				local velocity = ThrowMath.LaunchVelocity(direction, BOMB.Throw, Vector3.zero, MAX_INHERIT)
				local point = landing(origin, velocity, BOMB.Gravity, target.Y)
				t.expect(flatDistance(point, target) < 0.6).toBe(true)
			end
		end
	end)

	t.it("prefers the low arc and reaches targets above and below the thrower", function()
		local feet = Vector3.zero
		local origin = ThrowMath.SpawnOrigin(feet, BOMB.Throw)
		local low = BombAim.Solve(origin, Vector3.new(0, 0, -24), BOMB.Throw, BOMB.Gravity)
		local aimPitch = ThrowMath.AimPitch(low)
		t.expect(ThrowMath.LaunchPitch(aimPitch, BOMB.Throw) < 0.6).toBe(true) -- low arc, not a lob
		for _, height in { -8, 6 } do
			local target = Vector3.new(12, height, -30)
			local direction, miss = BombAim.Solve(origin, target, BOMB.Throw, BOMB.Gravity)
			t.expect(miss < 0.5).toBe(true)
			local point = landing(origin, ThrowMath.LaunchVelocity(direction, BOMB.Throw), BOMB.Gravity, target.Y)
			t.expect(flatDistance(point, target) < 0.6).toBe(true)
		end
	end)

	t.it("cancels the thrower's inherited velocity (along and across the throw)", function()
		local feet = Vector3.new(0, 0, 0)
		local origin = ThrowMath.SpawnOrigin(feet, BOMB.Throw)
		local target = Vector3.new(0, 0, -30)
		for _, velocity in { Vector3.new(20, 0, 0), Vector3.new(-16, 3, 12), Vector3.new(0, 0, -24), Vector3.new(90, 0, 0) } do
			local direction, miss = BombAim.Solve(origin, target, BOMB.Throw, BOMB.Gravity, velocity, MAX_INHERIT)
			t.expect(miss < 0.5).toBe(true)
			local launch = ThrowMath.LaunchVelocity(direction, BOMB.Throw, velocity, MAX_INHERIT)
			local point = landing(origin, launch, BOMB.Gravity, target.Y)
			t.expect(flatDistance(point, target) < 0.6).toBe(true)
		end
	end)

	t.it("throws as far as it can at an unreachable target", function()
		local origin = ThrowMath.SpawnOrigin(Vector3.zero, BOMB.Throw)
		local target = Vector3.new(0, 0, -400)
		local direction, miss = BombAim.Solve(origin, target, BOMB.Throw, BOMB.Gravity)
		t.expect(miss > 100).toBe(true)
		local reached = flatDistance(landing(origin, ThrowMath.LaunchVelocity(direction, BOMB.Throw), BOMB.Gravity, 0), Vector3.zero)
		-- No other pitch in the clamp range goes farther.
		local best = 0
		local pitch = BOMB.Throw.MinPitch
		while pitch <= BOMB.Throw.MaxPitch do
			best = math.max(best, BombAim.Landing(BOMB.Throw, BOMB.Gravity, pitch, -origin.Y, 0) or 0)
			pitch += 0.01
		end
		t.expect(reached > best - 1).toBe(true)
	end)

	t.it("makes a Ink Grenade EXPLODE on the target: the roll after the first contact is taken off the aim", function()
		local step = SubWeaponConfig.Framework.SimulationStep
		-- (the bot window starts at 24 studs: shorter explosions than ~23 are not possible, the lowest
		-- throw still rolls on; Speed 72 since 2026-10-10)
		for _, velocity in { Vector3.zero, Vector3.new(12, 0, -8) } do
			for _, distance in { 26, 34, 44, 54 } do
				local feet = Vector3.new(-6, 1, 3)
				local origin = ThrowMath.SpawnOrigin(feet, BOMB.Throw)
				local target = feet + Vector3.new(distance * 0.6, 0, -distance * 0.8)
				local direction, miss = BombAim.SolveBomb(origin, target, BOMB, velocity, MAX_INHERIT, step)
				t.expect(miss < 1).toBe(true)
				local explosion = BombAim.Explosion(origin, direction, BOMB, target.Y, velocity, MAX_INHERIT, step)
				t.expect(explosion).never.toBeNil()
				t.expect(flatDistance(explosion :: Vector3, target) < 1).toBe(true)
				-- The plain first-contact aim would overshoot: the bomb rolls on after landing.
				local contact = BombAim.Solve(origin, target, BOMB.Throw, BOMB.Gravity, velocity, MAX_INHERIT)
				local rolled = BombAim.Explosion(origin, contact, BOMB, target.Y, velocity, MAX_INHERIT, step)
				t.expect(flatDistance(rolled :: Vector3, feet) > flatDistance(target, feet) + 1).toBe(true)
			end
		end
	end)

	t.it("puts the Ink Tempest cloud over the target (contact or CanisterLifetime in the air)", function()
		local feet = Vector3.new(0, 0, 0)
		local origin = ThrowMath.SpawnOrigin(feet, TEMPEST.Throw)
		-- (the canister reaches ~54 studs before CanisterLifetime; the cloud's radius and drift cover the
		-- rest of the 64-stud bot range)
		for _, distance in { 16, 40, 52 } do
			local target = Vector3.new(distance, 0, 0)
			local direction, miss = BombAim.Solve(origin, target, TEMPEST.Throw, TEMPEST.Gravity, nil, MAX_INHERIT, TEMPEST.CanisterLifetime)
			t.expect(miss < 0.5).toBe(true)
			local velocity = ThrowMath.LaunchVelocity(direction, TEMPEST.Throw)
			local point = landing(origin, velocity, TEMPEST.Gravity, target.Y, TEMPEST.CanisterLifetime)
			t.expect(flatDistance(point, target) < 0.6).toBe(true)
		end
	end)
end
