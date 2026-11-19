--!strict
-- Tests for Shared/Characters/Gait (Chat 18): distance-driven gait phase, leg cycle, squid hop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Gait = require(ReplicatedStorage.Shared.Characters.Gait)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CONFIG = CharacterVisualConfig.Gait
local SQUID = CharacterVisualConfig.Squid

return function(t: TestKit.Context)
	t.describe("kid gait phase", function()
		t.it("advances one cycle per cycleLength studs travelled, at any frame rate", function()
			for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
				local speed = CONFIG.RunSpeed
				local cycle = Gait.cycleLength(speed, CONFIG)
				local travelled, phase, wraps = 0, 0, 0
				while travelled < cycle * 4 - 1e-9 do
					local nextPhase = Gait.advance(phase, speed, dt, CONFIG)
					if nextPhase < phase then
						wraps += 1
					end
					phase = nextPhase
					travelled += speed * dt
				end
				t.expect(wraps).toBeGreaterThanOrEqual(3)
				t.expect(wraps).toBeLessThanOrEqual(4)
				-- the phase equals the distance fraction (compared on the circle: 0.9999... == 0)
				local difference = math.abs(phase - (travelled / cycle) % 1)
				t.expect(math.min(difference, 1 - difference)).toBeLessThan(1e-6)
			end
		end)

		t.it("uses longer strides when running than when walking", function()
			t.expect(Gait.cycleLength(CONFIG.RunSpeed, CONFIG)).toBeCloseTo(CONFIG.MaxCycleLength)
			t.expect(Gait.cycleLength(2, CONFIG)).toBeLessThan(Gait.cycleLength(CONFIG.RunSpeed, CONFIG))
			-- run speed 24 studs/s with 7.6-stud cycles ~ 3.2 cycles/s (6.3 steps/s)
			t.expect(CONFIG.RunSpeed / Gait.cycleLength(CONFIG.RunSpeed, CONFIG)).toBeCloseTo(3.16, 0.05)
		end)

		t.it("freezes when not moving", function()
			t.expect(Gait.advance(0.3, 0, 1 / 60, CONFIG)).toBeCloseTo(0.3)
			t.expect(Gait.advance(0.3, -5, 1 / 60, CONFIG)).toBeCloseTo(0.3)
		end)
	end)

	t.describe("leg pose", function()
		t.it("is anti-symmetric: the right leg is the left leg half a cycle later", function()
			for step = 0, 19 do
				local phase = step / 20
				local a = Gait.pose(phase, CONFIG.RunSpeed, 1, CONFIG)
				local b = Gait.pose((phase + 0.5) % 1, CONFIG.RunSpeed, 1, CONFIG)
				t.expect(a.ThighL).toBeCloseTo(b.ThighR, 1e-9)
				t.expect(a.KneeL).toBeCloseTo(b.KneeR, 1e-9)
				t.expect(a.ArmL).toBeCloseTo(-a.ArmR, 1e-9)
			end
		end)

		t.it("bends the knee most while the leg swings forward and keeps knees bending backward", function()
			local swingKnee = Gait.pose(0, CONFIG.RunSpeed, 1, CONFIG).KneeL -- mid forward swing
			local stanceKnee = Gait.pose(0.5, CONFIG.RunSpeed, 1, CONFIG).KneeL
			t.expect(swingKnee).toBeLessThan(stanceKnee)
			for step = 0, 39 do
				t.expect(Gait.pose(step / 40, CONFIG.RunSpeed, 1, CONFIG).KneeL).toBeLessThanOrEqual(0)
			end
		end)

		t.it("bobs lowest at mid-stance and fades out with weight 0", function()
			local lowest = Gait.pose(0, CONFIG.RunSpeed, 1, CONFIG).Bob
			local flight = Gait.pose(0.25, CONFIG.RunSpeed, 1, CONFIG).Bob
			t.expect(lowest).toBeCloseTo(-CONFIG.BobMax, 1e-9)
			t.expect(flight).toBeCloseTo(0, 1e-9)
			local rest = Gait.pose(0.37, CONFIG.RunSpeed, 0, CONFIG)
			t.expect(rest.ThighL).toBeCloseTo(0)
			t.expect(rest.KneeL).toBeCloseTo(0)
			t.expect(rest.Bob).toBeCloseTo(0)
		end)
	end)

	t.describe("squid hop", function()
		t.it("hops once per HopLength studs (INKWAVE phase rate speed / 0.72 m)", function()
			t.expect(SQUID.HopLength).toBeCloseTo(0.72 * 4)
			local phase = Gait.advanceHop(0, SQUID.DrySpeed, SQUID.HopLength / SQUID.DrySpeed / 2, SQUID.HopLength)
			t.expect(phase).toBeCloseTo(0.5, 1e-9)
		end)

		t.it("is on the ground at take-off/landing, highest mid-air, squashed on the ground", function()
			local h0, s0 = Gait.hop(0.1, 0.8, 1.12, 0.78)
			t.expect(h0).toBe(0)
			t.expect(s0).toBeLessThan(1)
			local hMid, sMid = Gait.hop(0.52, 0.8, 1.12, 0.78)
			t.expect(hMid).toBeCloseTo(1, 1e-2)
			t.expect(sMid).toBeGreaterThan(1.1)
			local hLand, sLand = Gait.hop(0.93, 0.8, 1.12, 0.78)
			t.expect(hLand).toBe(0)
			t.expect(sLand).toBeLessThan(0.9)
			for step = 0, 99 do
				local h = Gait.hop(step / 100, 0.8, 1.12, 0.78)
				t.expect(h).toBeGreaterThanOrEqual(0)
				t.expect(h).toBeLessThanOrEqual(1)
			end
		end)
	end)
end
