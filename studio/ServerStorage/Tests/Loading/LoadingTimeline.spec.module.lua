--!strict
-- Loading/LoadingTimeline (2026-10-10, reference/loading_screen/PLAN.md §3, §7): the loading screen's beats, pure
-- (ReplicatedFirst.LoadingScreen.Timeline): the intro slams the halves together and is at rest by 1.0 s; the idle
-- logo sits still with a shine every 3 s; the outro cuts the texts at 0, bursts at 0.64, is zoomed x1.35 by 0.92,
-- fires the ink shot through the O, reveals at 2.35 and is gone by 3.35; reduced motion only fades; Studio's "Short"
-- outro fits in 1.5 s; the backdrop's faint splats (land, drift, swell with the outro); the droplets, the shot and the
-- sparkles.

local ReplicatedFirst = game:GetService("ReplicatedFirst")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")

return function(t: TestKit.Context)
	if module == nil or not module:IsA("ModuleScript") then
		t.skip("no ReplicatedFirst.LoadingScreen in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any
	local Timeline = LoadingScreen.Timeline
	local Times = LoadingScreen.Times

	t.describe("the intro", function()
		t.it("starts with the halves apart, turned and hidden, the texts hidden", function()
			local pose = Timeline.intro(0)
			t.expect(pose.Ink.X).toBeCloseTo(-Times.SlamFrom, 1e-6)
			t.expect(pose.Shot.X).toBeCloseTo(Times.SlamFrom, 1e-6)
			t.expect(pose.Ink.Rotation).toBeCloseTo(-Times.SlamTurn, 1e-6)
			t.expect(pose.Shot.Rotation).toBeCloseTo(Times.SlamTurn, 1e-6)
			t.expect(pose.Ink.Alpha).toBe(0)
			t.expect(pose.Texts.Rules.Alpha).toBe(0)
			t.expect(pose.Texts.Bar.Alpha).toBe(0)
			t.expect(pose.DropT).toBeLessThan(0)
		end)

		t.it("is opaque within 0.04 s and the halves meet at the slam, then punch once", function()
			t.expect(Timeline.intro(0.04).Ink.Alpha).toBe(1)
			local hit = Timeline.intro(Times.Slam)
			t.expect(hit.Ink.X).toBe(0)
			t.expect(hit.Shot.X).toBe(0)
			t.expect(hit.Ink.Rotation).toBe(0)
			local top = Timeline.intro(Times.Slam + 0.06)
			t.expect(top.Ink.Scale).toBeCloseTo(1.06, 1e-6)
			t.expect(top.Shot.Scale).toBeCloseTo(1.06, 1e-6)
			t.expect(top.Ink.Flash).toBeGreaterThan(0)
			t.expect(Timeline.intro(Times.Slam + 0.22).Ink.Scale).toBe(1)
		end)

		t.it("moves the halves inward only (eases in from the sides, never past the seam)", function()
			local last = -math.huge
			for i = 0, 18 do
				local x = Timeline.intro(i * 0.01).Ink.X
				t.expect(x).toBeLessThanOrEqual(0)
				t.expect(x).toBeGreaterThanOrEqual(last)
				last = x
			end
		end)

		t.it("locks the ring onto the O with a flash, then lets it go", function()
			t.expect(Timeline.intro(Times.LockFrom - 0.01).Reticle.Alpha).toBe(0)
			t.expect(Timeline.intro(Times.LockFrom + 0.01).Reticle.Scale).toBeGreaterThan(2)
			local landed = Timeline.intro(Times.LockLand)
			t.expect(landed.Reticle.Scale).toBeCloseTo(1, 1e-6)
			t.expect(landed.Reticle.Alpha).toBe(1)
			t.expect(landed.OFlash).toBeCloseTo(0.6, 1e-6)
			t.expect(Timeline.intro(Times.IntroEnd).Reticle.Alpha).toBe(0)
		end)

		t.it("brings the texts and the bar in one after the other, rising into place", function()
			local mid = Timeline.intro(Times.TextsIn + Times.TextGap + 0.01)
			t.expect(mid.Texts.Rules.Alpha).toBeGreaterThan(mid.Texts.Tip.Alpha)
			t.expect(mid.Texts.Tip.Alpha).toBeGreaterThan(mid.Texts.Bar.Alpha)
			t.expect(mid.Texts.Status.Alpha).toBe(0)
			t.expect(mid.Texts.Tip.Rise).toBeGreaterThan(0)
		end)

		t.it("is at rest by 1.0 s", function()
			local pose = Timeline.intro(Times.IntroEnd)
			t.expect(Timeline.introEnd(false)).toBe(1)
			for _, name in { "Ink", "Shot" } do
				t.expect(pose[name].X).toBe(0)
				t.expect(pose[name].Rotation).toBe(0)
				t.expect(pose[name].Scale).toBe(1)
				t.expect(pose[name].Alpha).toBe(1)
				t.expect(pose[name].Flash).toBe(0)
			end
			for _, name in { "Rules", "Tip", "Bar", "Status" } do
				t.expect(pose.Texts[name].Alpha).toBe(1)
				t.expect(pose.Texts[name].Rise).toBeCloseTo(0, 1e-9)
			end
			t.expect(pose.Shake).toEqual(Vector2.zero)
			t.expect(pose.Zoom).toBe(1)
		end)

		t.it("only fades with reduced motion (0.3 s, nothing moves)", function()
			t.expect(Timeline.introEnd(true)).toBe(Times.ReducedIntro)
			for _, at in { 0, 0.1, 0.18, 0.25, 0.3 } do
				local pose = Timeline.intro(at, true)
				t.expect(pose.Ink.X).toBe(0)
				t.expect(pose.Shot.Rotation).toBe(0)
				t.expect(pose.Ink.Scale).toBe(1)
				t.expect(pose.Shake).toEqual(Vector2.zero)
				t.expect(pose.Reticle.Alpha).toBe(0)
				t.expect(pose.Ink.Alpha).toBeCloseTo(math.clamp(at / 0.3, 0, 1), 1e-6)
				t.expect(pose.Texts.Tip.Alpha).toBeCloseTo(math.clamp(at / 0.3, 0, 1), 1e-6)
			end
		end)
	end)

	t.describe("the idle", function()
		t.it("keeps the logo still and sweeps the shine every 3 s (0.8 s passes, the first at 1.2 s)", function()
			t.expect(Timeline.idle(1.1).Shine).toBeNil()
			local first = Timeline.idle(1.6).Shine
			t.expect(first).never.toBeNil()
			t.expect(Timeline.idle(2.1).Shine).toBeNil()
			t.expect(Timeline.idle(4.6).Shine).toBeCloseTo(first :: number, 1e-6)
			local pose = Timeline.idle(3)
			t.expect(pose.Ink.X).toBe(0)
			t.expect(pose.Zoom).toBe(1)
			t.expect(pose.Texts.Bar.Alpha).toBe(1)
		end)

		t.it("has no shine with reduced motion", function()
			t.expect(Timeline.idle(1.6, true).Shine).toBeNil()
		end)
	end)

	t.describe("the outro", function()
		t.it("cuts the texts and the bar in 0.08 s and leaves the logo alone until the burst", function()
			t.expect(Timeline.outro(0).Texts.Bar.Alpha).toBe(1)
			local cut = Timeline.outro(Times.Cut)
			for _, name in { "Rules", "Tip", "Bar", "Status" } do
				t.expect(cut.Texts[name].Alpha).toBe(0)
			end
			local alone = Timeline.outro(Times.Burst - 0.01)
			t.expect(alone.Chevrons.Alpha).toBe(0)
			t.expect(alone.Glow).toBe(0)
			t.expect(alone.SparkT).toBeLessThan(0)
			t.expect(alone.Ink.Flash).toBe(0)
		end)

		t.it("bursts at 0.64: chevrons pop in, glow, sparkles, a brighter logo", function()
			local pose = Timeline.outro(Times.Burst + 0.06)
			t.expect(pose.Chevrons.Alpha).toBe(1)
			t.expect(pose.Chevrons.Scale).toBeCloseTo(1, 1e-6)
			t.expect(pose.Glow).toBeGreaterThan(0)
			t.expect(pose.SparkT).toBeCloseTo(0.06, 1e-9)
			t.expect(pose.Ink.Flash).toBeGreaterThan(0.2)
			t.expect(Timeline.outro(Times.Burst + 0.01).Chevrons.Scale).toBeLessThan(1)
		end)

		t.it("zooms x1.35 by 0.92 and fires the ink shot through the O at 0.86", function()
			t.expect(Timeline.outro(Times.Zoom - 0.01).Zoom).toBe(1)
			t.expect(Timeline.outro(Times.Zoom - 0.01).ShotT).toBeLessThan(0)
			local zoomed = Timeline.outro(0.92)
			t.expect(zoomed.Zoom).toBeCloseTo(1.35, 1e-6)
			t.expect(zoomed.ShotT).toBeCloseTo(0.06, 1e-9)
			t.expect(zoomed.Reticle.Alpha).toBe(1)
			local peak = Timeline.outro(Times.Zoom)
			t.expect(peak.Ink.Flash).toBeCloseTo(0.5, 1e-6)
			t.expect(Timeline.outro(Times.Settle).Ink.Flash).toBeCloseTo(0.1, 1e-6)
			t.expect(Timeline.outro(2.0).Zoom).toBeCloseTo(1.35, 1e-6)
		end)

		t.it("reveals at 2.35 and has faded out by 3.35", function()
			t.expect(Timeline.revealAt(false)).toBe(2.35)
			t.expect(Timeline.outroEnd(false)).toBe(3.35)
			t.expect(Timeline.outro(2.35).Fade).toBe(1)
			t.expect(Timeline.outro(2.85).Fade).toBeCloseTo(0.5, 1e-6)
			t.expect(Timeline.outro(3.35).Fade).toBe(0)
		end)

		t.it("with reduced motion: the flash, a hold and the fade, nothing moves", function()
			for _, at in { 0.7, 0.9, 1.2, 2.0 } do
				local pose = Timeline.outro(at, true)
				t.expect(pose.Zoom).toBe(1)
				t.expect(pose.ShotT).toBeLessThan(0)
				t.expect(pose.SparkT).toBeLessThan(0)
				t.expect(pose.Shake).toEqual(Vector2.zero)
				t.expect(pose.Chevrons.Scale).toBe(1)
			end
			t.expect(Timeline.outro(Times.Zoom, true).Ink.Flash).toBeCloseTo(0.5, 1e-6)
			t.expect(Timeline.outro(3.35, true).Fade).toBe(0)
		end)

		t.it("Studio's Short outro fits in 1.5 s, beats in the same order", function()
			t.expect(Timeline.outroEnd(true)).toBeLessThanOrEqual(1.5)
			t.expect(Timeline.revealAt(true)).toBeLessThan(Timeline.outroEnd(true))
			t.expect(Timeline.outro(Timeline.outroEnd(true), false, true).Fade).toBe(0)
			local k = Times.ShortEnd / Times.End
			t.expect(Timeline.outro(0.92 * k, false, true).Zoom).toBeCloseTo(1.35, 1e-6)
		end)
	end)

	t.describe("the backdrop's faint ink splats", function()
		t.it("are hidden until they land with the intro, one after the other, overshooting once", function()
			local first = Times.SplatIn[1]
			t.expect(Timeline.splat(1, first).Alpha).toBe(0)
			t.expect(Timeline.splat(2, Times.SplatIn[2] - 0.01).Alpha).toBe(0)
			t.expect(Timeline.splat(1, first + 0.2).Alpha).toBe(1)
			local start = Timeline.splat(1, first + 0.01)
			t.expect(start.Scale).toBeLessThan(0.9)
			t.expect(math.abs(start.Rotation)).toBeGreaterThan(10)
			t.expect(Timeline.splat(1, first + 0.22).Scale).toBeCloseTo(1.05, 1e-6)
			local landed = Timeline.splat(1, first + 0.57)
			t.expect(landed.Scale).toBeCloseTo(1, 1e-6)
			t.expect(landed.Rotation).toBeCloseTo(0, 1e-6)
			t.expect(landed.X).toBeCloseTo(0, 1e-9)
		end)

		t.it("then drift, turn and swell slowly, within small bounds and never in step", function()
			local moved = false
			local apart = false
			for k = 0, 200 do
				local at = 1 + k * 0.1
				local a, b = Timeline.splat(1, at), Timeline.splat(2, at)
				for _, sp in { a, b } do
					t.expect(math.abs(sp.X)).toBeLessThanOrEqual(0.04)
					t.expect(math.abs(sp.Y)).toBeLessThanOrEqual(0.04)
					t.expect(math.abs(sp.Rotation)).toBeLessThanOrEqual(13)
					t.expect(sp.Scale).toBeGreaterThan(0.85)
					t.expect(sp.Scale).toBeLessThan(1.15)
					t.expect(sp.Alpha).toBe(1)
				end
				if math.abs(a.X) > 0.005 or math.abs(a.Rotation) > 2 then
					moved = true
				end
				if math.abs(a.Scale - b.Scale) > 0.01 then
					apart = true
				end
			end
			t.expect(moved).toBe(true)
			t.expect(apart).toBe(true)
		end)

		t.it("move smoothly (no jumps from one frame to the next)", function()
			local last = Timeline.splat(1, 0.7)
			for k = 1, 600 do
				local sp = Timeline.splat(1, 0.7 + k / 60)
				t.expect(math.abs(sp.X - last.X)).toBeLessThan(0.002)
				t.expect(math.abs(sp.Rotation - last.Rotation)).toBeLessThan(0.5)
				t.expect(math.abs(sp.Scale - last.Scale)).toBeLessThan(0.01)
				last = sp
			end
		end)

		t.it("swell with the outro's burst and zoom and glow, and stay still with reduced motion", function()
			t.expect(Timeline.outro(Times.Burst - 0.01).SplatPunch).toBe(1)
			t.expect(Timeline.outro(Times.Burst - 0.01).SplatGlow).toBe(0)
			t.expect(Timeline.outro(Times.Burst + 0.08).SplatPunch).toBeCloseTo(1.07, 1e-6)
			t.expect(Timeline.outro(Times.Zoom + 0.06).SplatPunch).toBeCloseTo(1.1, 1e-6)
			t.expect(Timeline.outro(Times.Burst).SplatGlow).toBeCloseTo(0.7, 1e-6)
			t.expect(Timeline.outro(2).SplatPunch).toBe(1)
			t.expect(Timeline.outro(Times.Zoom + 0.06, true).SplatPunch).toBe(1)
			for _, at in { 0.2, 1, 3, 9 } do
				local sp = Timeline.splat(1, at, true)
				t.expect(sp.X).toBe(0)
				t.expect(sp.Rotation).toBe(0)
				t.expect(sp.Scale).toBe(1)
			end
			t.expect(Timeline.splat(1, Times.SplatIn[1] + 0.15, true).Alpha).toBeCloseTo(0.5, 1e-6)
		end)
	end)

	t.describe("the droplets, the shot and the sparkles", function()
		t.it("throws each droplet from the seam to its spot, one after the other (Dot: peak x1.15)", function()
			local p, s, a = Timeline.drop(1, 0)
			t.expect(p).toBe(0)
			t.expect(a).toBe(0)
			local p2, _, a2 = Timeline.drop(3, Times.DropGap * 1.5)
			t.expect(p2).toBe(0)
			t.expect(a2).toBe(0)
			local _, top = Timeline.drop(1, 0.06)
			t.expect(top).toBeCloseTo(1.15, 1e-6)
			p, s, a = Timeline.drop(9, 99)
			t.expect(p).toBe(1)
			t.expect(s).toBe(1)
			t.expect(a).toBe(1)
		end)

		t.it("sends the shot's head from the O off the right edge in 0.16 s, then dries the trail", function()
			t.expect(Timeline.shot(-0.01)).toBeNil()
			local start = Timeline.shot(0, false, 0.757) :: any
			t.expect(start.HeadX).toBeCloseTo(0.757, 1e-6)
			t.expect(start.TrailLeft).toBeCloseTo(0.757, 1e-6)
			local out = Timeline.shot(0.16, false, 0.757) :: any
			t.expect(out.HeadX).toBeGreaterThan(1.5)
			t.expect(out.TrailAlpha).toBe(1)
			local dry = Timeline.shot(0.74, false, 0.757) :: any
			t.expect(dry.TrailAlpha).toBeCloseTo(0, 1e-6)
			t.expect(dry.TrailThin).toBeCloseTo(0.85, 1e-6)
			t.expect(dry.HeadAlpha).toBe(0)
			t.expect(#(Timeline.shot(0.3, false) :: any).Drops).toBe(8)
			t.expect(#(Timeline.shot(0.3, true) :: any).Drops).toBe(4)
		end)

		t.it("pops the sparkles in 0.02 s apart, then twinkles them", function()
			t.expect(Timeline.sparkle(1, 0)).toBeNil()
			t.expect(Timeline.sparkle(2, 0.01)).toBeNil()
			local first = Timeline.sparkle(1, 0.06) :: any
			t.expect(first.Scale).toBeCloseTo(1.3, 1e-6)
			t.expect(first.Alpha).toBe(1)
			t.expect(Timeline.sparkle(14, 0.27)).never.toBeNil()
			t.expect(Timeline.sparkle(15, 1)).toBeNil()
			local seen: { [number]: boolean } = {}
			for k = 0, 20 do
				local sp = Timeline.sparkle(1, 0.3 + k * 0.05) :: any
				seen[math.floor(sp.Alpha * 4)] = true
			end
			local kinds = 0
			for _ in seen do
				kinds += 1
			end
			t.expect(kinds).toBeGreaterThan(1) -- it twinkles
		end)
	end)
end
