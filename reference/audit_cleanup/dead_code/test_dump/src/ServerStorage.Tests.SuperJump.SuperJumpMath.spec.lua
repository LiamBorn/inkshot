--!strict
--[[
	SuperJump/SuperJumpMath — the INKWAVE arc maths and timings (INKWAVE_Movement.md §11):
	flight 1.15 + min(0.6, d/320) s, apex 44 + 0.08 d studs, quadratic ease-in-out horizontally,
	sin(pi k^0.86) lift, kid form after 82 %, invulnerable flight + 0.2 s, teammate landing 4.4 studs
	short on the jumper's side when the probe finds a walkable, clear floor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SuperJumpMath = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpMath)

local CONFIG = PlayerConfig.SuperJump

return function(t: TestKit.Context)
	t.describe("timings", function()
		t.it("flight lasts 1.15 s plus distance/320, capped at 1.75 s", function()
			t.expect(SuperJumpMath.FlightDuration(0)).toBeCloseTo(1.15, 1e-9)
			t.expect(SuperJumpMath.FlightDuration(80)).toBeCloseTo(1.4, 1e-9)
			-- INKWAVE derived example: a 30 m (120 stud) jump lasts 1.53 s
			t.expect(SuperJumpMath.FlightDuration(120)).toBeCloseTo(1.525, 1e-9)
			-- 48 m (192 studs) or more: 1.75 s
			t.expect(SuperJumpMath.FlightDuration(192)).toBeCloseTo(1.75, 1e-9)
			t.expect(SuperJumpMath.FlightDuration(5000)).toBeCloseTo(1.75, 1e-9)
			t.expect(SuperJumpMath.FlightDuration(-3)).toBeCloseTo(1.15, 1e-9)
			t.expect(SuperJumpMath.FlightDuration(0 / 0)).toBeCloseTo(1.15, 1e-9)
		end)

		t.it("apex is 44 studs plus 8 % of the distance (30 m jump peaks 13.4 m)", function()
			t.expect(SuperJumpMath.ApexHeight(0)).toBeCloseTo(44, 1e-9)
			t.expect(SuperJumpMath.ApexHeight(120)).toBeCloseTo(53.6, 1e-9)
			t.expect(SuperJumpMath.ApexHeight(120) / 4).toBeCloseTo(13.4, 1e-9)
		end)

		t.it("invulnerability covers the flight plus 0.2 s and the charge is 0.75 s", function()
			t.expect(SuperJumpMath.InvulnerableTime(1.4)).toBeCloseTo(1.6, 1e-9)
			t.expect(CONFIG.ChargeTime).toBe(0.75)
		end)

		t.it("progress clamps to 0..1 and a zero duration is already done", function()
			t.expect(SuperJumpMath.Progress(-1, 1.5)).toBe(0)
			t.expect(SuperJumpMath.Progress(0.75, 1.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(SuperJumpMath.Progress(9, 1.5)).toBe(1)
			t.expect(SuperJumpMath.Progress(0, 0)).toBe(1)
		end)

		t.it("the kid form shows after 82 % of the flight", function()
			t.expect(SuperJumpMath.IsKidForm(0.82)).toBe(false)
			t.expect(SuperJumpMath.IsKidForm(0.83)).toBe(true)
		end)
	end)

	t.describe("arc", function()
		local from = Vector3.new(0, 1, -84)
		local to = Vector3.new(40, 8, 20)
		local flight = SuperJumpMath.PlanFlight(from, to)

		t.it("plans distance, duration and apex from the 3D distance", function()
			local distance = (to - from).Magnitude
			t.expect(flight.Distance).toBeCloseTo(distance, 1e-9)
			t.expect(flight.Duration).toBeCloseTo(SuperJumpMath.FlightDuration(distance), 1e-9)
			t.expect(flight.Apex).toBeCloseTo(SuperJumpMath.ApexHeight(distance), 1e-9)
		end)

		t.it("starts exactly at From and ends exactly at To", function()
			t.expect(SuperJumpMath.PositionAt(flight, 0)).toEqual(from)
			t.expect(SuperJumpMath.PositionAt(flight, 1)).toEqual(to)
			t.expect(SuperJumpMath.PositionAt(flight, -0.5)).toEqual(from)
			t.expect(SuperJumpMath.PositionAt(flight, 7)).toEqual(to)
		end)

		t.it("eases the horizontal travel in and out symmetrically", function()
			t.expect(SuperJumpMath.HorizontalEase(0)).toBe(0)
			t.expect(SuperJumpMath.HorizontalEase(0.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(SuperJumpMath.HorizontalEase(1)).toBeCloseTo(1, 1e-9)
			t.expect(SuperJumpMath.HorizontalEase(0.25)).toBeCloseTo(0.125, 1e-9)
			for _, k in { 0.1, 0.2, 0.33, 0.45 } do
				t.expect(SuperJumpMath.HorizontalEase(k) + SuperJumpMath.HorizontalEase(1 - k)).toBeCloseTo(1, 1e-9)
			end
			local mid = SuperJumpMath.PositionAt(flight, 0.5)
			local line = from:Lerp(to, 0.5)
			t.expect(mid.X).toBeCloseTo(line.X, 1e-6)
			t.expect(mid.Z).toBeCloseTo(line.Z, 1e-6)
		end)

		t.it("peaks at the apex height at k = 0.5^(1/0.86), before the middle (a quick launch)", function()
			local kPeak = SuperJumpMath.ApexProgress()
			t.expect(kPeak).toBeCloseTo(0.4466, 1e-3)
			t.expect(kPeak).toBeLessThan(0.5)
			t.expect(SuperJumpMath.Lift(kPeak, flight.Apex)).toBeCloseTo(flight.Apex, 1e-6)
			for _, k in { 0.1, 0.3, 0.6, 0.9 } do
				t.expect(SuperJumpMath.Lift(k, flight.Apex)).toBeLessThan(flight.Apex)
			end
			t.expect(SuperJumpMath.Lift(0, flight.Apex)).toBe(0)
			t.expect(math.abs(SuperJumpMath.Lift(1, flight.Apex))).toBeLessThan(1e-9)
			-- quick launch: 10 % into the flight it is higher than 10 % before the landing
			t.expect(SuperJumpMath.Lift(0.1, flight.Apex)).toBeGreaterThan(SuperJumpMath.Lift(0.9, flight.Apex))
		end)

		t.it("finite-difference velocities integrate back to the displacement", function()
			local dt = 1 / 60
			local position = from
			local elapsed = 0
			while elapsed < flight.Duration - 1e-9 do
				local k = elapsed / flight.Duration
				local step = math.min(dt, flight.Duration - elapsed)
				position += SuperJumpMath.VelocityAt(flight, k, step) * step
				elapsed += step
			end
			t.expect((position - to).Magnitude).toBeLessThan(1e-3)
			-- the launch goes up
			t.expect(SuperJumpMath.VelocityAt(flight, 0, dt).Y).toBeGreaterThan(0)
			t.expect(SuperJumpMath.VelocityAt(flight, 0.95, dt).Y).toBeLessThan(0)
		end)

		t.it("rejects non-finite endpoints", function()
			t.expect(function()
				SuperJumpMath.PlanFlight(Vector3.new(0 / 0, 0, 0), to)
			end).toThrow("finite")
		end)

		t.it("faces the horizontal travel direction (Roblox yaw convention)", function()
			t.expect(SuperJumpMath.FacingYaw(Vector3.zero, Vector3.new(0, 5, -10), 1)).toBeCloseTo(0, 1e-9)
			local yaw = SuperJumpMath.FacingYaw(Vector3.zero, Vector3.new(10, 0, 0), 0)
			local look = CFrame.Angles(0, yaw, 0).LookVector
			t.expect(look.X).toBeCloseTo(1, 1e-6)
			t.expect(SuperJumpMath.FacingYaw(Vector3.zero, Vector3.new(0, 9, 0), 0.7)).toBe(0.7)
		end)
	end)

	t.describe("teammate landing", function()
		local target = Vector3.new(10, 0, 10)

		t.it("aims 4.4 studs short of the teammate, on the jumper's side, at the teammate's height", function()
			local approach = SuperJumpMath.TeammateApproach(Vector3.new(10, 30, -50), target)
			-- Vector3 components are float32
			t.expect(approach.X).toBeCloseTo(10, 1e-5)
			t.expect(approach.Z).toBeCloseTo(10 - CONFIG.TeammateOffset, 1e-5)
			t.expect(approach.Y).toBe(0)
			t.expect(SuperJumpMath.TeammateApproach(Vector3.new(10, 40, 10), target)).toEqual(target)
		end)

		t.it("probes from 2.4 studs above for 10 studs, clearance 2 studs up with radius 1.2", function()
			local origin, length = SuperJumpMath.LandingProbe(target)
			t.expect(origin).toEqual(target + Vector3.new(0, 2.4, 0))
			t.expect(length).toBe(10)
			local center, radius = SuperJumpMath.ClearanceSphere(target)
			t.expect(center).toEqual(target + Vector3.new(0, 2, 0))
			t.expect(radius).toBe(1.2)
		end)

		t.it("uses the probed floor only when it is walkable and clear", function()
			local hit = { Position = Vector3.new(10, 0.5, 5.6), Normal = Vector3.yAxis }
			t.expect(SuperJumpMath.ChooseTeammateLanding(target, hit, true)).toEqual(hit.Position)
			t.expect(SuperJumpMath.ChooseTeammateLanding(target, hit, false)).toEqual(target)
			local steep = { Position = hit.Position, Normal = Vector3.new(0.8, 0.5, 0).Unit }
			t.expect(SuperJumpMath.ChooseTeammateLanding(target, steep, true)).toEqual(target)
			t.expect(SuperJumpMath.ChooseTeammateLanding(target, nil, true)).toEqual(target)
		end)

		t.it("centres the landing splat 1.2 studs above the feet and lands at 48 studs/s", function()
			t.expect(SuperJumpMath.LandingSplatCenter(target)).toEqual(target + Vector3.new(0, 1.2, 0))
			t.expect(SuperJumpMath.LandingVelocity()).toEqual(Vector3.new(0, -48, 0))
			t.expect(CONFIG.LandingSplatRadius).toBe(5.6)
		end)
	end)
end
