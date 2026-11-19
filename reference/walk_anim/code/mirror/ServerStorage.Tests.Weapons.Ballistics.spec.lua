--!strict
-- Ballistics specs: INKWAVE stream-shot integrator and ballistic pitch correction
-- (Reference/INKWAVE_Weapons.md §A.4, §A.5, §B.1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- The INKWAVE 53b9aa3 Spritzer flight: the integrator's reference numbers (the Ink AK flew with them until
-- Chat 42 made its round faster and flatter; Tests/Weapons/WeaponRange covers the live guns).
local SPRITZER = {
	Range = 50,
	Projectile = { Speed = 136, StraightTime = 0.13, Gravity = 112, Drag = 0.8, Lifetime = 1.2, Radius = 0.6, BallisticSolve = true },
}
local PROJECTILE = SPRITZER.Projectile
local STEP = WeaponData.Framework.SimulationStep

-- Horizontal distance at which the level-fired trajectory first reaches `height`.
local function distanceAtHeight(points: { Vector3 }, height: number): number?
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		if a.Y > height and b.Y <= height then
			local t = (a.Y - height) / (a.Y - b.Y)
			return a.X + (b.X - a.X) * t
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("integrator", function()
		t.it("flies straight during the straight phase, then gravity and drag take over", function()
			local state = Ballistics.newState(Vector3.zero, Vector3.new(PROJECTILE.Speed, 0, 0))
			local straightSteps = 0
			while state.Age + STEP <= PROJECTILE.StraightTime + 1e-9 do
				Ballistics.Step(state, PROJECTILE)
				straightSteps += 1
				t.expect(state.Velocity).toBeCloseTo(Vector3.new(PROJECTILE.Speed, 0, 0), 1e-5)
			end
			t.expect(straightSteps).toBe(7) -- 0.13 s at 60 Hz
			t.expect(state.Position.X).toBeCloseTo(PROJECTILE.Speed * 7 * STEP, 1e-4)
			Ballistics.Step(state, PROJECTILE)
			t.expect(state.Velocity.Y).toBeLessThan(0)
			t.expect(state.Velocity.X).toBeLessThan(PROJECTILE.Speed)
		end)

		t.it("reproduces the INKWAVE derived InkAK reach (level fire from 1 m)", function()
			local points = Ballistics.Trajectory(Vector3.new(0, 4, 0), Vector3.new(PROJECTILE.Speed, 0, 0), PROJECTILE)
			t.expect(#points).toBe(73) -- origin + 72 steps of the 1.2 s lifetime
			-- "drops 0.5 m by 9.8 m; hits floor ~12.2 m" (INKWAVE_Weapons.md §B.1)
			t.expect(distanceAtHeight(points, 2)).toBeCloseTo(39.2, 0.5)
			t.expect(distanceAtHeight(points, 0)).toBeCloseTo(48.6, 0.5)
		end)

		t.it("is deterministic and Advance matches repeated steps", function()
			local a = Ballistics.newState(Vector3.new(1, 2, 3), Vector3.new(40, 30, -90))
			local b = Ballistics.newState(Vector3.new(1, 2, 3), Vector3.new(40, 30, -90))
			for _ = 1, 30 do
				Ballistics.Step(a, PROJECTILE)
			end
			t.expect(Ballistics.Advance(b, PROJECTILE, 30 * STEP)).toBe(30)
			t.expect(a.Position).toEqual(b.Position)
			t.expect(a.Velocity).toEqual(b.Velocity)
		end)

		t.it("never applies gravity to a round whose straight phase never ends", function()
			local params = { StraightTime = math.huge, Gravity = 0, Drag = 0, Lifetime = 0.457 }
			local points = Ballistics.Trajectory(Vector3.zero, Vector3.new(92, 0, 0), params)
			t.expect(points[#points].Y).toBe(0)
			t.expect(points[#points].X).toBeCloseTo(92 * 27 * STEP, 1e-4)
		end)
	end)

	t.describe("ballistic correction", function()
		t.it("re-solves the launch pitch so the round passes through targets inside the range", function()
			local origin = Vector3.new(0, 5, 0)
			for _, target in
				{
					Vector3.new(0, 5, -20),
					Vector3.new(15, 1, -30),
					Vector3.new(-10, 9, -40),
					Vector3.new(0, 0, -48),
				}
			do
				local direct = (target - origin).Unit
				local corrected = Ballistics.CorrectDirection(origin, direct, target, PROJECTILE.Speed, PROJECTILE, SPRITZER.Range)
				local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
				local height = Ballistics.HeightAtDistance(origin, corrected, PROJECTILE.Speed, PROJECTILE, flat.Magnitude)
				t.expect(height).never.toBeNil()
				t.expect(math.abs((height :: number) - (target.Y - origin.Y))).toBeLessThanOrEqual(WeaponData.Framework.BallisticSolve.Tolerance)
				-- same heading, aimed a little higher than the straight line
				t.expect(Vector3.new(corrected.X, 0, corrected.Z).Unit).toBeCloseTo(flat.Unit, 1e-5)
				t.expect(corrected.Y).toBeGreaterThanOrEqual(direct.Y - 1e-6)
			end
		end)

		t.it("leaves targets outside [MinDistance, range] alone", function()
			local origin = Vector3.new(0, 5, 0)
			local near = Vector3.new(0, 5, -4)
			local far = Vector3.new(0, 5, -80)
			for _, target in { near, far } do
				local direct = (target - origin).Unit
				t.expect(Ballistics.CorrectDirection(origin, direct, target, PROJECTILE.Speed, PROJECTILE, SPRITZER.Range)).toEqual(direct)
			end
		end)

		t.it("gives up on unreachable targets instead of aiming wildly", function()
			local params = { StraightTime = 0, Gravity = 400, Drag = 3, Lifetime = 0.4 }
			t.expect(Ballistics.SolvePitch(Vector3.zero, Vector3.new(0, 0, -45), 60, params)).toBeNil()
		end)
	end)
end
