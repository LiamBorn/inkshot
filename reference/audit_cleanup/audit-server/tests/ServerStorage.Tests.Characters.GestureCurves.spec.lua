--!strict
-- Tests for Shared/Characters/GestureCurves (Chat 18): the INKWAVE kid <-> squid transform gesture.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local GestureCurves = require(ReplicatedStorage.Shared.Characters.GestureCurves)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TIMING: GestureCurves.Timing = CharacterVisualConfig.Gesture :: any
local KID_REST = GestureCurves.restShape(true)
local SQUID_REST = GestureCurves.restShape(false)

return function(t: TestKit.Context)
	t.describe("kid -> squid", function()
		t.it("keeps the kid until 0.07 s, gone by 0.10 s", function()
			local early = GestureCurves.evaluate("ToSquid", 0.05, KID_REST, TIMING)
			t.expect(early.KidPresence).toBeCloseTo(1, 1e-9)
			t.expect(early.KidScaleY).toBeLessThan(1) -- flattening while it dips
			t.expect(early.KidOffsetY).toBeLessThan(0)
			local gone = GestureCurves.evaluate("ToSquid", 0.1, KID_REST, TIMING)
			t.expect(gone.KidPresence).toBeCloseTo(0, 1e-9)
		end)

		t.it("grows the squid between 0.045 and 0.08 s", function()
			t.expect(GestureCurves.evaluate("ToSquid", 0.04, KID_REST, TIMING).SquidPresence).toBeCloseTo(0, 1e-9)
			local mid = GestureCurves.evaluate("ToSquid", 0.06, KID_REST, TIMING).SquidPresence
			t.expect(mid).toBeGreaterThan(0)
			t.expect(mid).toBeLessThan(1)
			t.expect(GestureCurves.evaluate("ToSquid", 0.08, KID_REST, TIMING).SquidPresence).toBeCloseTo(1, 1e-9)
		end)

		t.it("stretches the squid to 1.3x at 0.13 s and settles by 0.38 s", function()
			t.expect(GestureCurves.evaluate("ToSquid", 0.13, KID_REST, TIMING).SquidScaleY).toBeCloseTo(1.3, 1e-6)
			local settled = GestureCurves.evaluate("ToSquid", 0.38, KID_REST, TIMING)
			t.expect(settled.SquidScaleY).toBeCloseTo(1, 1e-9)
			t.expect(settled.Done).toBe(true)
			-- it wobbles (goes below 1) on the way
			local minimum = 2
			for step = 0, 250 do
				local s = GestureCurves.evaluate("ToSquid", 0.13 + step * 0.001, KID_REST, TIMING).SquidScaleY
				minimum = math.min(minimum, s)
			end
			t.expect(minimum).toBeLessThan(1)
		end)
	end)

	t.describe("squid -> kid", function()
		t.it("pops the kid in between 0.045 and 0.10 s, stretched 1.36x", function()
			local before = GestureCurves.evaluate("ToKid", 0.04, SQUID_REST, TIMING, 1.2)
			t.expect(before.KidPresence).toBeCloseTo(0, 1e-9)
			local pop = GestureCurves.evaluate("ToKid", 0.045, SQUID_REST, TIMING, 1.2)
			t.expect(pop.KidScaleY).toBeCloseTo(1.36, 1e-6)
			t.expect(GestureCurves.evaluate("ToKid", 0.1, SQUID_REST, TIMING, 1.2).KidPresence).toBeCloseTo(1, 1e-9)
		end)

		t.it("squashes to 0.88 at 0.16 s and settles by 0.42 s", function()
			t.expect(GestureCurves.evaluate("ToKid", 0.16, SQUID_REST, TIMING, 1.2).KidScaleY).toBeCloseTo(0.88, 1e-6)
			local done = GestureCurves.evaluate("ToKid", 0.42, SQUID_REST, TIMING, 1.2)
			t.expect(done.KidScaleY).toBeCloseTo(1, 1e-9)
			t.expect(done.Done).toBe(true)
		end)

		t.it("rises from the depth of the state it left", function()
			local depths = CharacterVisualConfig.Gesture.RiseDepth
			t.expect(GestureCurves.riseDepth("Swim", depths)).toBeCloseTo(1.2) -- 0.3 m
			t.expect(GestureCurves.riseDepth("Dry", depths)).toBeCloseTo(0.48) -- 0.12 m
			t.expect(GestureCurves.riseDepth("Wall", depths)).toBeCloseTo(0.2) -- 0.05 m
			local start = GestureCurves.evaluate("ToKid", 0.045, SQUID_REST, TIMING, 1.2)
			t.expect(start.KidOffsetY).toBeCloseTo(-1.2, 1e-6)
			t.expect(GestureCurves.evaluate("ToKid", 0.16, SQUID_REST, TIMING, 1.2).KidOffsetY).toBeCloseTo(0, 1e-9)
		end)

		t.it("shrinks the squid away by 0.09 s after a crouch", function()
			local crouch = GestureCurves.evaluate("ToKid", 0.045, SQUID_REST, TIMING, 0.48)
			t.expect(crouch.SquidScaleY).toBeCloseTo(0.75, 1e-6)
			t.expect(GestureCurves.evaluate("ToKid", 0.09, SQUID_REST, TIMING, 0.48).SquidPresence).toBeCloseTo(0, 1e-9)
		end)
	end)

	t.describe("re-toggling mid-gesture", function()
		t.it("never pops: the new gesture starts exactly at the current shape and moves at bounded rates", function()
			local dt = 1 / 240
			for _, switchAt in { 0.03, 0.06, 0.09, 0.2 } do
				local previous = GestureCurves.evaluate("ToSquid", switchAt, KID_REST, TIMING)
				local start: GestureCurves.StartShape = {
					KidPresence = previous.KidPresence,
					KidScaleY = previous.KidScaleY,
					KidOffsetY = previous.KidOffsetY,
					SquidPresence = previous.SquidPresence,
					SquidScaleY = previous.SquidScaleY,
					SquidOffsetY = previous.SquidOffsetY,
				}
				local first = GestureCurves.evaluate("ToKid", 0, start, TIMING, 0.48)
				t.expect(first.KidPresence).toBeCloseTo(previous.KidPresence, 1e-9)
				t.expect(first.SquidPresence).toBeCloseTo(previous.SquidPresence, 1e-9)
				t.expect(first.SquidScaleY).toBeCloseTo(previous.SquidScaleY, 1e-9)
				if previous.KidPresence > 0.01 then
					t.expect(first.KidScaleY).toBeCloseTo(previous.KidScaleY, 1e-9)
					t.expect(first.KidOffsetY).toBeCloseTo(previous.KidOffsetY, 1e-9)
				end
				local last = first
				for step = 1, 120 do
					local frame = GestureCurves.evaluate("ToKid", step * dt, start, TIMING, 0.48)
					-- the designed pop-in takes ~55 ms, so no channel jumps by more than this per frame
					t.expect(math.abs(frame.KidPresence - last.KidPresence)).toBeLessThan(0.3)
					t.expect(math.abs(frame.SquidPresence - last.SquidPresence)).toBeLessThan(0.3)
					if last.SquidPresence > 0.05 then
						t.expect(math.abs(frame.SquidScaleY - last.SquidScaleY)).toBeLessThan(0.1)
					end
					last = frame
				end
			end
		end)

		t.it("starts the new gesture from the current presence (a half-grown squid does not restart at 0)", function()
			local mid = GestureCurves.evaluate("ToSquid", 0.06, KID_REST, TIMING)
			local start: GestureCurves.StartShape = {
				KidPresence = mid.KidPresence,
				KidScaleY = mid.KidScaleY,
				KidOffsetY = mid.KidOffsetY,
				SquidPresence = mid.SquidPresence,
				SquidScaleY = mid.SquidScaleY,
				SquidOffsetY = mid.SquidOffsetY,
			}
			local next = GestureCurves.evaluate("ToKid", 0, start, TIMING, 0.48)
			t.expect(next.SquidPresence).toBeCloseTo(mid.SquidPresence, 1e-9)
			t.expect(next.KidPresence).toBeCloseTo(mid.KidPresence, 1e-9)
		end)
	end)

	t.it("keeps volume roughly constant", function()
		t.expect(GestureCurves.horizontalScale(1)).toBeCloseTo(1)
		local sy = 1.3
		local sxz = GestureCurves.horizontalScale(sy)
		t.expect(sy * sxz * sxz).toBeCloseTo(1, 1e-9)
	end)
end
