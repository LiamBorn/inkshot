--!strict
-- Tests for Shared/Utilities/Spring (Chat 01): exactness, frame-rate independence at 1/30, 1/60 and
-- 1/144 s, INKWAVE stepDamped behaviour and edge cases.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FRAME_TIMES = { 1 / 30, 1 / 60, 1 / 144 }

-- Critically damped solution from rest at 0 towards `target`.
local function criticalFromRest(target: number, omega: number, time: number): number
	local offset = -target
	return target + (offset + (omega * offset) * time) * math.exp(-omega * time)
end

-- Under-damped solution from rest at 0 towards `target`.
local function underDampedFromRest(target: number, omega: number, zeta: number, time: number): number
	local offset = -target
	local damped = omega * math.sqrt(1 - zeta * zeta)
	local b = (zeta * omega * offset) / damped
	return target + math.exp(-zeta * omega * time) * (offset * math.cos(damped * time) + b * math.sin(damped * time))
end

local function underDampedPeak(target: number, zeta: number): number
	return target + target * math.exp(-math.pi * zeta / math.sqrt(1 - zeta * zeta))
end

return function(t: TestKit.Context)
	t.describe("Step (exact critically damped)", function()
		t.it("matches the analytic solution at every step for 1/30, 1/60 and 1/144", function()
			for _, dt in FRAME_TIMES do
				local spring = Spring.new(0, 8)
				spring.Target = 10
				local steps = math.round(2 / dt)
				for index = 1, steps do
					local position = spring:Step(dt)
					t.expect(position).toBeCloseTo(criticalFromRest(10, 8, index * dt), 1e-9)
				end
			end
		end)

		t.it("gives the same position at the same time regardless of frame rate", function()
			local results: { number } = {}
			for _, dt in FRAME_TIMES do
				local spring = Spring.new(0, 12)
				spring.Target = 5
				for _ = 1, math.round(1 / dt) do
					spring:Step(dt)
				end
				table.insert(results, spring.Position)
			end
			t.expect(results[1]).toBeCloseTo(results[2], 1e-9)
			t.expect(results[1]).toBeCloseTo(results[3], 1e-9)
		end)

		t.it("converges from rest without overshooting", function()
			for _, dt in FRAME_TIMES do
				local spring = Spring.new(0, 10)
				spring.Target = 10
				for _ = 1, math.round(2 / dt) do
					local position = spring:Step(dt)
					t.expect(position).toBeLessThanOrEqual(10)
				end
				t.expect(spring.Position).toBeCloseTo(10, 1e-3)
				t.expect(spring.Velocity).toBeCloseTo(0, 1e-2)
			end
		end)

		t.it("works for Vector3 values", function()
			local target = Vector3.new(10, -5, 2)
			local spring = Spring.new(Vector3.zero, 10)
			spring.Target = target
			for _ = 1, 120 do
				spring:Step(1 / 60)
			end
			t.expect(spring.Position).toBeCloseTo(target, 1e-3)
			t.expect(typeof(spring.Velocity)).toBe("Vector3")
		end)

		t.it("exposes the same exact step as a free function", function()
			local x, v = Spring.step(0, 0, 10, 8, 0.25)
			local spring = Spring.new(0, 8)
			spring.Target = 10
			spring:Step(0.25)
			t.expect(x).toBe(spring.Position)
			t.expect(v).toBe(spring.Velocity)
		end)

		t.it("applies impulses and responds to a new Omega", function()
			local spring = Spring.new(0, 10)
			spring:Impulse(5)
			t.expect(spring.Velocity).toBe(5)
			local moved = spring:Step(0.05)
			t.expect(moved).toBeGreaterThan(0)
			spring.Omega = 30
			for _ = 1, 60 do
				spring:Step(1 / 60)
			end
			t.expect(spring.Position).toBeCloseTo(0, 1e-6)
		end)

		t.it("Reset rests at the new value", function()
			local spring = Spring.new(Vector3.zero, 10)
			spring:Impulse(Vector3.new(1, 2, 3))
			spring:Reset(Vector3.new(4, 5, 6))
			t.expect(spring.Position).toBe(Vector3.new(4, 5, 6))
			t.expect(spring.Target).toBe(Vector3.new(4, 5, 6))
			t.expect(spring.Velocity).toBe(Vector3.zero)
		end)

		t.it("ignores zero, negative and NaN dt and snaps on an infinite dt", function()
			local spring = Spring.new(0, 10)
			spring.Target = 10
			spring:Step(0)
			spring:Step(-1)
			spring:Step(0 / 0)
			t.expect(spring.Position).toBe(0)
			spring:Step(math.huge)
			t.expect(spring.Position).toBe(10)
			t.expect(spring.Velocity).toBe(0)
			spring.Target = 20
			spring:Step(1e6)
			t.expect(spring.Position).toBe(20)
		end)

		t.it("validates construction, Reset and Impulse", function()
			t.expect(function()
				Spring.new("0" :: any, 1)
			end).toThrow("initial must be a finite number or Vector3")
			t.expect(function()
				Spring.new(0 / 0, 1)
			end).toThrow("initial must be")
			t.expect(function()
				Spring.new(Vector3.new(math.huge, 0, 0), 1)
			end).toThrow("initial must be")
			t.expect(function()
				Spring.new(0, -1)
			end).toThrow("omega must be a finite number >= 0")
			local spring = Spring.new(0, 1)
			t.expect(function()
				spring:Reset(Vector3.zero :: any)
			end).toThrow("value must be a finite number")
			t.expect(function()
				spring:Impulse(0 / 0)
			end).toThrow("velocity must be a finite number")
		end)
	end)

	t.describe("stepDamped (INKWAVE sub-stepped)", function()
		t.it("uses ceil(omega * dt / 0.12) semi-implicit Euler sub-steps", function()
			local omega, zeta, dt = 12, 0.5, 1 / 30
			local steps = math.ceil(omega * dt / 0.12)
			t.expect(steps).toBe(4)
			local x, v = 0, 0
			local h = dt / steps
			for _ = 1, steps do
				v += (-omega * omega * (x - 10) - 2 * zeta * omega * v) * h
				x += v * h
			end
			local sx, sv = Spring.stepDamped(0, 0, 10, omega, zeta, dt)
			t.expect(sx).toBe(x)
			t.expect(sv).toBe(v)
		end)

		t.it("overshoots like the analytic spring and settles at 1/30, 1/60 and 1/144", function()
			local omega, zeta = 12, 0.5
			local analyticPeak = underDampedPeak(10, zeta)
			for _, dt in FRAME_TIMES do
				local x, v = 0, 0
				local peak = 0
				for _ = 1, math.round(3 / dt) do
					x, v = Spring.stepDamped(x, v, 10, omega, zeta, dt)
					peak = math.max(peak, x)
				end
				t.expect(peak).toBeGreaterThan(10)
				t.expect(math.abs(peak - analyticPeak) / analyticPeak).toBeLessThan(0.02)
				t.expect(x).toBeCloseTo(10, 1e-3)
				t.expect(v).toBeCloseTo(0, 1e-2)
			end
		end)

		t.it("agrees across frame rates and with the analytic curve", function()
			for _, params in { { 12, 0.5 }, { 20, 0.3 }, { 6, 0.8 } } do
				local omega, zeta = params[1], params[2]
				local samples: { { number } } = {}
				for _, dt in FRAME_TIMES do
					local x, v = 0, 0
					local perSample = math.round((1 / 6) / dt)
					local trace: { number } = {}
					for _ = 1, 18 do
						for _ = 1, perSample do
							x, v = Spring.stepDamped(x, v, 10, omega, zeta, dt)
						end
						table.insert(trace, x)
					end
					table.insert(samples, trace)
				end
				for index = 1, 18 do
					local a, b, c = samples[1][index], samples[2][index], samples[3][index]
					local spread = math.max(a, b, c) - math.min(a, b, c)
					t.expect(spread).toBeLessThan(0.3) -- 3% of the 10-unit move
					local exact = underDampedFromRest(10, omega, zeta, index / 6)
					t.expect(math.abs(a - exact)).toBeLessThan(0.5)
					t.expect(math.abs(c - exact)).toBeLessThan(0.5)
				end
			end
		end)

		t.it("works for Vector3 values", function()
			local x, v = Vector3.zero, Vector3.zero
			local target = Vector3.new(0, 8, -4)
			for _ = 1, 180 do
				x, v = Spring.stepDamped(x, v, target, 15, 0.4, 1 / 60)
			end
			t.expect(x).toBeCloseTo(target, 1e-3)
		end)

		t.it("handles degenerate dt and bounds the work of a huge hitch", function()
			local x, v = Spring.stepDamped(1, 2, 10, 12, 0.5, 0)
			t.expect(x).toBe(1)
			t.expect(v).toBe(2)
			x, v = Spring.stepDamped(1, 2, 10, 12, 0.5, 0 / 0)
			t.expect(x).toBe(1)
			x, v = Spring.stepDamped(1, 2, 10, 12, 0.5, math.huge)
			t.expect(x).toBe(10)
			t.expect(v).toBe(0)
			local started = os.clock()
			x, v = Spring.stepDamped(1, 2, 10, 12, 0.5, 1e9)
			t.expect(os.clock() - started).toBeLessThan(0.1)
			t.expect(x).toBeCloseTo(10, 1e-6)
		end)
	end)
end
