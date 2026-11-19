--!strict
-- Tests for Shared/Characters/InspectMotion (gun inspect build, stream A, 2026-10-10): the match inspect's keys sit on
-- InspectConfig.Beats, the flip is the reference's snap, the end pose is exactly the hold, the blend, the per-gun lift.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BEATS = InspectConfig.Beats
local DURATION = InspectConfig.Duration

-- The angle (degrees) of the rotation that takes `a` to `b`. (lead fix) atan2 of the rotation's sine and cosine
-- parts: ToAxisAngle's acos is float32 noise (~0.03 deg) near zero.
local function turnBetween(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (a.Rotation:Inverse() * b.Rotation):GetComponents()
	local sine = Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2
	local cosine = (r00 + r11 + r22 - 1) / 2
	return math.deg(math.atan2(sine, cosine))
end

-- The gun's total turning (degrees) between two times, summed over small steps.
local function turning(from: number, to: number): number
	local total = 0
	local steps = math.max(1, math.ceil((to - from) * 960))
	local last = InspectMotion.sample(from).Gun
	for index = 1, steps do
		local gun = InspectMotion.sample(from + (to - from) * index / steps).Gun
		total += turnBetween(last, gun)
		last = gun
	end
	return total
end

return function(t: TestKit.Context)
	t.describe("timeline", function()
		t.it("lasts InspectConfig.Duration and puts its keys on the beats", function()
			t.expect(InspectMotion.Duration).toBe(DURATION)
			local keys = InspectMotion.Keys
			local want = { 0, BEATS.FirstSide, BEATS.Flip, BEATS.SecondSide, BEATS.Return, BEATS.Settle, DURATION }
			t.expect(#keys).toBe(#want)
			for index, time in want do
				t.expect(keys[index].T).toBe(time)
			end
		end)

		t.it("samples each key's values exactly on its beat", function()
			for _, key in InspectMotion.Keys do
				if key.T >= DURATION then
					continue
				end
				local pose = InspectMotion.sample(key.T)
				t.expect(pose.Weight).toBeCloseTo(key.Weight, 1e-9)
				t.expect(pose.AimPitch).toBeCloseTo(key.AimPitch, 1e-9)
				t.expect(pose.AimYaw).toBeCloseTo(key.AimYaw, 1e-9)
				t.expect(pose.Gun.Position).toBeCloseTo(key.Lift, 1e-6)
			end
		end)

		t.it("starts from the hold and holds the arm fully up from the first side to the return", function()
			local start = InspectMotion.sample(0)
			t.expect(start.Weight).toBe(0)
			t.expect(turnBetween(start.Gun, CFrame.identity)).toBeLessThan(1e-3)
			for time = BEATS.FirstSide, BEATS.Return, 0.05 do
				t.expect(InspectMotion.sample(time).Weight).toBeCloseTo(1, 1e-9)
			end
			for time = 0, DURATION, 0.01 do
				local weight = InspectMotion.sample(time).Weight
				t.expect(weight).toBeGreaterThanOrEqual(0)
				t.expect(weight).toBeLessThanOrEqual(1)
			end
		end)

		t.it("raises the arm above the shoulder while it shows the gun", function()
			for time = BEATS.FirstSide, BEATS.Return, 0.1 do
				t.expect(InspectMotion.sample(time).AimPitch).toBeGreaterThan(0.8)
			end
		end)
	end)

	t.describe("the flip", function()
		-- (2026-10-10, smoother) 0.2-0.3 s: quick like the reference, but no longer a one-frame pop (0.15 s peaked at
		-- about 2000 deg/s)
		t.it("turns the gun at least 170 degrees in a quick but readable 0.2-0.3 s", function()
			t.expect(BEATS.SecondSide - BEATS.Flip).toBeGreaterThanOrEqual(0.2)
			t.expect(BEATS.SecondSide - BEATS.Flip).toBeLessThanOrEqual(0.3 + 1e-9)
			t.expect(turning(BEATS.Flip, BEATS.SecondSide)).toBeGreaterThanOrEqual(170)
		end)

		t.it("turns slowly on each side (the drift and the slow turn)", function()
			local firstSide = turning(BEATS.FirstSide, BEATS.Flip) / (BEATS.Flip - BEATS.FirstSide)
			local secondSide = turning(BEATS.SecondSide, BEATS.Return) / (BEATS.Return - BEATS.SecondSide)
			local flip = turning(BEATS.Flip, BEATS.SecondSide) / (BEATS.SecondSide - BEATS.Flip)
			t.expect(firstSide).toBeLessThan(flip / 10)
			t.expect(secondSide).toBeLessThan(flip / 10)
		end)

		t.it("shows the other side afterwards: the gun's right side points the other way", function()
			local before = InspectMotion.sample(BEATS.Flip).Gun
			local after = InspectMotion.sample(BEATS.SecondSide).Gun
			local yaw = CFrame.Angles(0, InspectMotion.GunYaw, 0)
			local rightBefore = (before.Rotation * yaw).RightVector
			local rightAfter = (after.Rotation * yaw).RightVector
			t.expect(rightBefore:Dot(rightAfter)).toBeLessThan(-0.3)
		end)
	end)

	t.describe("the end", function()
		t.it("ends exactly in the hold", function()
			for _, time in { DURATION, DURATION + 0.5, math.huge } do
				local pose = InspectMotion.sample(time)
				t.expect(pose.Weight).toBe(0)
				t.expect(pose.AimPitch).toBe(0)
				t.expect(pose.AimYaw).toBe(0)
				t.expect(pose.Gun == CFrame.identity).toBe(true)
			end
			local rest = InspectMotion.rest()
			t.expect(rest.Weight).toBe(0)
			t.expect(rest.Gun == CFrame.identity).toBe(true)
		end)

		t.it("reaches the hold continuously (the full roll ends where it started)", function()
			local nearEnd = InspectMotion.sample(DURATION - 1e-4)
			t.expect(turnBetween(nearEnd.Gun, CFrame.identity)).toBeLessThan(0.05)
			t.expect(nearEnd.Weight).toBeLessThan(1e-3)
			local settle = InspectMotion.sample(BEATS.Settle)
			t.expect(settle.Weight).toBeLessThan(0.25)
			t.expect(turnBetween(settle.Gun, CFrame.identity)).toBeLessThan(10)
		end)

		t.it("never jumps between frames outside the flip", function()
			local last = InspectMotion.sample(0)
			for index = 1, math.floor(DURATION * 240) do
				local time = index / 240
				local pose = InspectMotion.sample(time)
				local inFlip = time > BEATS.Flip and time <= BEATS.SecondSide + 1e-9
				t.expect(turnBetween(last.Gun, pose.Gun)).toBeLessThan(if inFlip then 12 else 4)
				t.expect(math.abs(pose.Weight - last.Weight)).toBeLessThan(0.05)
				last = pose
			end
		end)

		t.it("treats NaN and negative times as the start", function()
			t.expect(InspectMotion.sample(0 / 0).Weight).toBe(0)
			t.expect(InspectMotion.sample(-1).Gun == InspectMotion.sample(0).Gun).toBe(true)
		end)
	end)

	-- (2026-10-10, smoother; the user: "make the animation look smoother") the motion flows through its keys: the
	-- gun never stops dead between the start and the end, and its speed changes gradually from frame to frame
	t.describe("smoothness", function()
		local HZ = 240
		local function speeds(): { number }
			local list = {}
			local last = InspectMotion.sample(0).Gun
			for index = 1, math.floor(DURATION * HZ) do
				local gun = InspectMotion.sample(index / HZ).Gun
				list[index] = turnBetween(last, gun) * HZ -- deg/s over the step ending at index / HZ
				last = gun
			end
			return list
		end

		t.it("never stops the gun dead between the start and the end (no stop on the keys)", function()
			local list = speeds()
			for index = math.ceil(0.02 * HZ), math.floor((DURATION - 0.02) * HZ) do
				t.expect(list[index]).toBeGreaterThan(3)
			end
		end)

		t.it("changes the gun's speed gradually, also through the flip", function()
			local list = speeds()
			local step = HZ / 60 -- one 60 fps frame
			local peak, jump = 0, 0
			for index = step + 1, #list do
				peak = math.max(peak, list[index])
				jump = math.max(jump, math.abs(list[index] - list[index - step]))
			end
			t.expect(peak).toBeLessThan(1300) -- was about 2000 deg/s
			t.expect(jump).toBeLessThan(200) -- deg/s per 60 fps frame (was about 840)
		end)

		t.it("eases in from the hold and out into it", function()
			local list = speeds()
			t.expect(list[1]).toBeLessThan(40) -- the first 1/240 s barely moves
			t.expect(list[#list]).toBeLessThan(40)
			local first = InspectMotion.sample(1 / HZ)
			t.expect(first.Weight).toBeLessThan(0.01)
		end)
	end)

	-- (2026-10-10, gun inspect: first person) the view gun's offset (Pose.View): the same beats and the same smoothness
	t.describe("first person (Pose.View)", function()
		local HZ = 240
		t.it("starts and ends exactly at the hold, with its keys on the beats", function()
			t.expect(#InspectMotion.ViewKeys).toBe(#InspectMotion.Keys)
			for index, key in InspectMotion.ViewKeys do
				t.expect(key.T).toBe(InspectMotion.Keys[index].T)
			end
			t.expect(InspectMotion.sample(0).View == CFrame.identity).toBe(true)
			t.expect(InspectMotion.sample(DURATION).View == CFrame.identity).toBe(true)
			t.expect(InspectMotion.rest().View == CFrame.identity).toBe(true)
			local nearEnd = InspectMotion.sample(DURATION - 1e-4).View
			t.expect(turnBetween(nearEnd, CFrame.identity)).toBeLessThan(0.05)
			t.expect(nearEnd.Position.Magnitude).toBeLessThan(1e-3)
		end)

		-- (2026-10-11, walk anim polish) the keys were redone: ViewGun turns the gun about its middle (View.Position = where
		-- the middle goes), first its left side with the barrel up and left, then turned round: its right side with the
		-- barrel up and right; a wrist turn, never a full spin
		t.it("brings the gun up to the middle, barrel up and left, then turned round: barrel up and right", function()
			for time = BEATS.FirstSide, BEATS.Return, 0.05 do
				local view = InspectMotion.sample(time).View
				t.expect(view.Position.X).toBeLessThan(-0.5) -- toward the middle (the hold is bottom right)
				t.expect(view.Position.Y).toBeGreaterThan(0.2) -- up
				t.expect(view.Position.Z).toBeLessThan(0.05) -- never pulled toward the eye
				t.expect(view.LookVector.Y).toBeGreaterThan(0.1) -- the barrel up
				if time <= BEATS.Flip then
					t.expect(view.LookVector.X).toBeLessThan(-0.3) -- ... and left
				elseif time >= BEATS.SecondSide then
					t.expect(view.LookVector.X).toBeGreaterThan(0.3) -- ... and right
				end
			end
		end)

		t.it("turns the gun round (at least 120 degrees) in the flip to show its other side, without a full spin", function()
			local total = 0
			local last = InspectMotion.sample(BEATS.Flip).View
			for index = 1, 200 do
				local view = InspectMotion.sample(BEATS.Flip + (BEATS.SecondSide - BEATS.Flip) * index / 200).View
				total += turnBetween(last, view)
				last = view
			end
			t.expect(total).toBeGreaterThanOrEqual(120)
			t.expect(total).toBeLessThan(200)
			local before = InspectMotion.sample(BEATS.Flip).View
			local after = InspectMotion.sample(BEATS.SecondSide).View
			t.expect(before.RightVector:Dot(after.RightVector)).toBeLessThan(-0.5)
			-- the whole inspect turns the gun well under two full turns (the old one rolled it all the way round)
			local all = 0
			last = InspectMotion.sample(0).View
			for index = 1, 600 do
				local view = InspectMotion.sample(DURATION * index / 600).View
				all += turnBetween(last, view)
				last = view
			end
			t.expect(all).toBeLessThan(450)
		end)

		t.it("keeps the gun's middle out from the eye: never more than 0.2 studs toward it", function()
			for index = 0, 300 do
				local view = InspectMotion.sample(DURATION * index / 300).View
				t.expect(view.Position.Z).toBeLessThan(0.2)
			end
		end)

		t.it("never stops dead and changes its speed gradually", function()
			local speeds = {}
			local last = InspectMotion.sample(0).View
			for index = 1, math.floor(DURATION * HZ) do
				local view = InspectMotion.sample(index / HZ).View
				speeds[index] = turnBetween(last, view) * HZ + (view.Position - last.Position).Magnitude * HZ * 30
				last = view
			end
			for index = math.ceil(0.02 * HZ), math.floor((DURATION - 0.02) * HZ) do
				t.expect(speeds[index]).toBeGreaterThan(3)
			end
			local jump = 0
			for index = 5, #speeds do
				jump = math.max(jump, math.abs(speeds[index] - speeds[index - 4]))
			end
			t.expect(jump).toBeLessThan(260)
		end)

		t.it("fades with the blend like the rest of the pose", function()
			local a = InspectMotion.sample(1.0)
			local half = InspectMotion.blend(a, InspectMotion.rest(), 0.5)
			t.expect((half.View.Position - a.View.Position / 2).Magnitude).toBeLessThan(1e-4)
			t.expect(InspectMotion.blend(a, InspectMotion.rest(), 1).View.Position.Magnitude).toBeLessThan(1e-6)
		end)
	end)

	t.describe("blend", function()
		t.it("goes from a to b by w", function()
			local a = InspectMotion.sample(1.0)
			local b = InspectMotion.rest()
			local zero = InspectMotion.blend(a, b, 0)
			t.expect(zero.Weight).toBeCloseTo(a.Weight, 1e-9)
			t.expect(zero.AimPitch).toBeCloseTo(a.AimPitch, 1e-9)
			t.expect(turnBetween(zero.Gun, a.Gun)).toBeLessThan(1e-3)
			local one = InspectMotion.blend(a, b, 1)
			t.expect(one.Weight).toBeCloseTo(0, 1e-9)
			t.expect(turnBetween(one.Gun, CFrame.identity)).toBeLessThan(1e-3)
			local half = InspectMotion.blend(a, b, 0.5)
			t.expect(half.Weight).toBeCloseTo(a.Weight / 2, 1e-9)
			t.expect(half.AimYaw).toBeCloseTo(a.AimYaw / 2, 1e-9)
			t.expect(turnBetween(half.Gun, a.Gun)).toBeCloseTo(turnBetween(a.Gun, CFrame.identity) / 2, 0.5)
			local clamped = InspectMotion.blend(a, b, 7)
			t.expect(clamped.Weight).toBeCloseTo(0, 1e-9)
		end)
	end)

	t.describe("per-gun lift (decision I5 = A)", function()
		t.it("lifts the long sniper and RPG a little more, every other gun the same", function()
			t.expect(InspectMotion.lift("InkSniper")).toBeGreaterThan(1)
			t.expect(InspectMotion.lift("InkRPG")).toBeGreaterThan(1)
			t.expect(InspectMotion.lift("InkSniper")).toBeLessThan(2.5)
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkPistol" } do
				t.expect(InspectMotion.lift(id)).toBe(1)
			end
			t.expect(InspectMotion.lift(nil)).toBe(1)
			t.expect(InspectMotion.lift("NoSuchGun")).toBe(1)
		end)

		t.it("scales the lift only, never the turn", function()
			local plain = InspectMotion.sample(1.0)
			local sniper = InspectMotion.sample(1.0, "InkSniper")
			t.expect(sniper.Gun.Position).toBeCloseTo(plain.Gun.Position * InspectMotion.lift("InkSniper"), 1e-6)
			t.expect(turnBetween(sniper.Gun, plain.Gun)).toBeLessThan(1e-3)
			t.expect(sniper.Weight).toBe(plain.Weight)
			local lifted = InspectMotion.withLift(plain.Gun, "InkRPG")
			t.expect(lifted.Position).toBeCloseTo(sniper.Gun.Position, 1e-6)
			t.expect(InspectMotion.withLift(plain.Gun, "InkAK") == plain.Gun).toBe(true)
			t.expect(InspectMotion.withLift(CFrame.identity, "InkSniper") == CFrame.identity).toBe(true)
		end)
	end)
end
