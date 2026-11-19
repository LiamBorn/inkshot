--!strict
-- Hud/HudMotion (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2): MatchHud.HudMotion, the
-- redesigned HUD's presence timeline and its shared curves — every intro part hidden (x0.001, not shown) before its
-- delay and at rest after its landing; the respawn's re-land moves only the player's own parts; the health bar's pour
-- and the gun list's slide; how long a cue keeps the HUD busy; the stamp / punch / press / kick curves; reduced
-- motion = every part at rest; the one-shot shine on a throwaway (detached) ImageLabel. The place is only read.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local HudMotion = require(Client.Controllers.UIController.MatchHud.HudMotion)
local InkSplat = require(Client.UI.InkSplat)
local UiFx = require(Client.UI.UiFx)

local P = InkSplat.Presets
local HIDDEN = 0.001
-- the plan's pour / slide timings (PLAN.md §2: the health bar pours in after it lands, the gun list slides in)
local POUR_INTRO_LEAD, POUR_INTRO_LENGTH = 0.25, 0.7
local POUR_RELAND_LEAD, POUR_RELAND_LENGTH = 0.1, 0.6
local SLIDE_INTRO, SLIDE_INTRO_LENGTH = 400, 0.6
local SLIDE_RELAND, SLIDE_RELAND_LENGTH = 300, 0.5

-- A timeline with its own reduced-motion switch (never the Studio user's accessibility setting).
local function motion(reduced: boolean?): HudMotion.HudMotion
	return HudMotion.new({
		Reduced = function(): boolean
			return reduced == true
		end,
	})
end

local function lastLanding(steps: { [string]: any }): number
	local latest = 0
	for _, s in steps do
		latest = math.max(latest, s.Delay + InkSplat.landEnd(s.Preset))
	end
	return latest
end

return function(t: TestKit.Context)
	t.describe("HudMotion presence", function()
		t.it("hides every intro part before its delay (also before the cue) and leaves it at rest once landed", function()
			local m = motion()
			local at = 10
			m:Intro(at)
			t.expect(#HudMotion.Keys).toBeGreaterThan(20)
			for _, key in HudMotion.Keys do
				local s = HudMotion.IntroSteps[key]
				t.expect(s).never.toBeNil()
				for _, now in { at - 1, at + s.Delay - 0.01 } do
					local waiting = m:Pose(key, now)
					t.expect(waiting.Scale).toBe(HIDDEN)
					t.expect(waiting.Shown).toBe(false)
					t.expect(waiting.Busy).toBe(true)
				end
				local landing = m:Pose(key, at + s.Delay + 0.02)
				t.expect(landing.Shown).toBe(true)
				t.expect(landing.Busy).toBe(true)
				t.expect(landing.Scale).toBeGreaterThanOrEqual(HIDDEN)
				local landed = m:Pose(key, at + s.Delay + InkSplat.landEnd(s.Preset) + 1e-3)
				t.expect(landed.Scale).toBe(1)
				t.expect(landed.Rotation).toBe(0)
				t.expect(landed.Shown).toBe(true)
				t.expect(landed.Busy).toBe(false)
			end
		end)

		t.it("assembles in the plan's order: the timer first, the kill bar from the middle out, the reticle near the end", function()
			local steps = HudMotion.IntroSteps
			t.expect(steps.Timer.Delay).toBe(0)
			t.expect(steps.ScoreL.Delay).toBeCloseTo(0.16)
			t.expect(steps.ScoreR.Sign).toBe(-steps.ScoreL.Sign) -- the scores turn in from either side
			t.expect(steps.Health.Delay).toBeCloseTo(0.56)
			t.expect(steps.Reticle.Delay).toBeCloseTo(1.22)
			for key, s in steps do
				if key ~= "Reticle" and key ~= "MapPill" then
					t.expect(s.Delay).toBeLessThan(steps.Reticle.Delay)
				end
			end
			-- Card1..Card10 are the kill bar's slots in order: slots 5 and 6 (the middle) land first, 1 and 10 last
			t.expect(steps.Card5.Delay).toBeCloseTo(0.4)
			t.expect(steps.Card6.Delay).toBeCloseTo(0.45)
			t.expect(steps.Card1.Delay).toBeCloseTo(0.8)
			t.expect(steps.Card10.Delay).toBeCloseTo(0.85)
			t.expect(steps.Card0).toBeNil()
			t.expect(steps.Timer.Preset).toBe(P.Splat)
			t.expect(steps.Goal.Preset).toBe(P.Stamp)
			t.expect(steps.Card5.Preset).toBe(P.Dot)
		end)

		t.it("re-lands only the player's own parts after a respawn (the rest stays at rest)", function()
			local m = motion()
			m:Intro(0) -- long over by the respawn
			m:Reland(20)
			for key, s in HudMotion.RelandSteps do
				t.expect(HudMotion.IntroSteps[key]).never.toBeNil() -- a re-land part is an intro part too
				local waiting = m:Pose(key, 20 + s.Delay - 0.01)
				t.expect(waiting.Shown).toBe(false)
				t.expect(waiting.Scale).toBe(HIDDEN)
				local landed = m:Pose(key, 20 + s.Delay + InkSplat.landEnd(s.Preset) + 1e-3)
				t.expect(landed.Scale).toBe(1)
				t.expect(landed.Shown).toBe(true)
			end
			for _, key in HudMotion.Keys do
				if HudMotion.RelandSteps[key] == nil then
					for _, now in { 19.9, 20, 20.3, 21, 23 } do
						local pose = m:Pose(key, now)
						t.expect(pose.Scale).toBe(1)
						t.expect(pose.Shown).toBe(true)
						t.expect(pose.Busy).toBe(false)
					end
				end
			end
			-- the kit's re-land: the reticle and the health bar first, the abilities after
			t.expect(HudMotion.RelandSteps.Reticle.Delay).toBe(0)
			t.expect(HudMotion.RelandSteps.Health.Delay).toBe(0)
			t.expect(HudMotion.RelandSteps.Ability3.Delay).toBeGreaterThan(HudMotion.RelandSteps.Ability1.Delay)
			t.expect(HudMotion.RelandSteps.Timer).toBeNil()
			t.expect(HudMotion.RelandSteps.Map).toBeNil()
			t.expect(HudMotion.RelandSteps.Key1).toBeNil()
		end)

		t.it("pours the health bar in after it lands and slides the gun list in from the right", function()
			local m = motion()
			m:Intro(0)
			local health = HudMotion.IntroSteps.Health
			t.expect(m:Pour("Health", health.Delay)).toBe(0)
			t.expect(m:Pour("Health", health.Delay + POUR_INTRO_LEAD)).toBe(0)
			local half = m:Pour("Health", health.Delay + POUR_INTRO_LEAD + POUR_INTRO_LENGTH / 2)
			t.expect(half).toBeGreaterThan(0.5) -- an ease-out: more than half full halfway
			t.expect(half).toBeLessThan(1)
			t.expect(m:Pour("Health", health.Delay + POUR_INTRO_LEAD + POUR_INTRO_LENGTH)).toBeCloseTo(1)
			local weapons = HudMotion.IntroSteps.Weapons
			t.expect(m:Slide("Weapons", weapons.Delay - 0.1)).toBeCloseTo(SLIDE_INTRO)
			t.expect(m:Slide("Weapons", weapons.Delay)).toBeCloseTo(SLIDE_INTRO)
			t.expect(m:Slide("Weapons", weapons.Delay + SLIDE_INTRO_LENGTH / 2)).toBeLessThan(SLIDE_INTRO / 2)
			t.expect(m:Slide("Weapons", weapons.Delay + SLIDE_INTRO_LENGTH)).toBeCloseTo(0)
			-- the re-land pours and slides sooner and shorter
			m:Reland(10)
			local rh = HudMotion.RelandSteps.Health
			t.expect(m:Pour("Health", 10 + rh.Delay + POUR_RELAND_LEAD)).toBe(0)
			t.expect(m:Pour("Health", 10 + rh.Delay + POUR_RELAND_LEAD + POUR_RELAND_LENGTH)).toBeCloseTo(1)
			local rw = HudMotion.RelandSteps.Weapons
			t.expect(m:Slide("Weapons", 10 + rw.Delay)).toBeCloseTo(SLIDE_RELAND)
			t.expect(m:Slide("Weapons", 10 + rw.Delay + SLIDE_RELAND_LENGTH)).toBeCloseTo(0)
			-- no cue: full and in place; a part without a landing in the cue too
			local idle = motion()
			t.expect(idle:Pour("Health", 5)).toBe(1)
			t.expect(idle:Slide("Weapons", 5)).toBe(0)
			t.expect(idle:Since("Health", 5)).toBeNil()
			t.expect(m:Since("Health", 10 + rh.Delay + 0.5)).toBeCloseTo(0.5)
		end)

		t.it("keeps the HUD busy until IntroLength / RelandLength after the cue; Clear ends it at once", function()
			local m = motion()
			t.expect(m:Busy(0)).toBe(false)
			m:Intro(5)
			t.expect(m:Busy(4)).toBe(true) -- a cue still to come (an intro waiting for the deploy's cover)
			t.expect(m:Busy(5 + HudMotion.IntroLength - 0.01)).toBe(true)
			t.expect(m:Busy(5 + HudMotion.IntroLength + 0.01)).toBe(false)
			m:Reland(20)
			t.expect(m:Busy(20 + HudMotion.RelandLength - 0.01)).toBe(true)
			t.expect(m:Busy(20 + HudMotion.RelandLength + 0.01)).toBe(false)
			-- the lengths cover every landing and the pour after it
			t.expect(HudMotion.IntroLength).toBeCloseTo(lastLanding(HudMotion.IntroSteps) + POUR_INTRO_LEAD + POUR_INTRO_LENGTH)
			t.expect(HudMotion.RelandLength).toBeCloseTo(lastLanding(HudMotion.RelandSteps) + POUR_RELAND_LEAD + POUR_RELAND_LENGTH)
			t.expect(HudMotion.IntroLength).toBeLessThan(3.5) -- PLAN.md: about 2 s of assembly
			m:Intro(30)
			m:Clear()
			t.expect(m:Busy(30.5)).toBe(false)
			t.expect(m:Pose("Reticle", 30.5).Shown).toBe(true)
			local seen = m:Inspect()
			t.expect(seen.IntroAt).toBeNil()
			t.expect(seen.IntroLength).toBe(HudMotion.IntroLength)
		end)

		t.it("with reduced motion every part is at rest, full and in place", function()
			local m = motion(true)
			m:Intro(0)
			for _, key in HudMotion.Keys do
				local pose = m:Pose(key, 0.1)
				t.expect(pose.Scale).toBe(1)
				t.expect(pose.Rotation).toBe(0)
				t.expect(pose.Shown).toBe(true)
			end
			t.expect(m:Pour("Health", 0.6)).toBe(1)
			t.expect(m:Slide("Weapons", 0.7)).toBe(0)
			m:Reland(5)
			t.expect(m:Pose("Reticle", 5).Shown).toBe(true)
			t.expect(m:Pose("Health", 5).Scale).toBe(1)
		end)
	end)

	t.describe("HudMotion reaction curves", function()
		t.it("stamp: from x1.6 down to x0.96 at the hit, then at rest", function()
			t.expect(HudMotion.stamp(0)).toBe(1)
			t.expect(HudMotion.stamp(-1)).toBe(1)
			t.expect(HudMotion.stamp(1e-4)).toBeCloseTo(1.6, 0.01)
			t.expect(HudMotion.stamp(1e-4, 1.4)).toBeCloseTo(1.4, 0.01)
			t.expect(HudMotion.stamp(InkSplat.scaled(P.Stamp.Hit))).toBeCloseTo(0.96, 1e-6)
			t.expect(HudMotion.stampEnd()).toBeCloseTo(InkSplat.scaled(P.Stamp.Hit + P.Stamp.Settle))
			t.expect(HudMotion.stamp(HudMotion.stampEnd())).toBe(1)
		end)

		t.it("punch: 1 -> x1.12 (or the peak given) -> 1", function()
			t.expect(HudMotion.punch(0)).toBe(1)
			t.expect(HudMotion.punch(InkSplat.scaled(0.06))).toBeCloseTo(1.12, 1e-6)
			t.expect(HudMotion.punch(InkSplat.scaled(0.06), 1.18)).toBeCloseTo(1.18, 1e-6)
			t.expect(HudMotion.punch(HudMotion.punchEnd())).toBe(1)
			t.expect(HudMotion.punchEnd()).toBeCloseTo(InkSplat.scaled(0.22))
		end)

		t.it("press: 0.93 -> 1.06 -> 1 (plan s 0.05 / 0.12 / 0.26 at the kit's speed)", function()
			t.expect(HudMotion.press(0)).toBe(1)
			t.expect(HudMotion.press(InkSplat.scaled(0.05))).toBeCloseTo(0.93, 1e-6)
			t.expect(HudMotion.press(InkSplat.scaled(0.12))).toBeCloseTo(1.06, 1e-6)
			t.expect(HudMotion.pressEnd()).toBeCloseTo(InkSplat.scaled(0.26))
			t.expect(HudMotion.press(HudMotion.pressEnd())).toBe(1)
			local lowest, highest = 1, 1
			for step = 1, 100 do
				local value = HudMotion.press(HudMotion.pressEnd() * step / 100)
				lowest = math.min(lowest, value)
				highest = math.max(highest, value)
			end
			t.expect(lowest).toBeCloseTo(0.93, 0.005)
			t.expect(highest).toBeCloseTo(1.06, 0.005)
		end)

		t.it("kick: real time, 1 -> 1 + amount halfway -> 1 at its length", function()
			t.expect(HudMotion.kick(-1, 0.07, 0.09)).toBe(1)
			t.expect(HudMotion.kick(0, 0.07, 0.09)).toBe(1)
			t.expect(HudMotion.kick(0.045, 0.07, 0.09)).toBeCloseTo(1.07, 1e-6)
			t.expect(HudMotion.kick(0.09, 0.07, 0.09)).toBe(1)
			t.expect(HudMotion.kick(0.2, 0.16, 0.16)).toBe(1)
		end)
	end)

	t.describe("HudMotion.Shine (a throwaway ImageLabel)", function()
		t.beforeEach(function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = false })
		end)
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		t.it("adds one hidden white copy that sweeps across once, then hides again", function()
			local image = Instance.new("ImageLabel")
			image.Image = "rbxassetid://1"
			image.ZIndex = 3
			local shine = HudMotion.Shine.new(image, { Duration = 0.5 })
			local overlay = image:FindFirstChild("HudShine")
			t.expect(overlay).never.toBeNil()
			if overlay == nil or not overlay:IsA("ImageLabel") then
				image:Destroy()
				return
			end
			t.expect(overlay.Archivable).toBe(false)
			t.expect(overlay:GetAttribute("InkSplatFx")).toBe(true)
			t.expect(overlay.Image).toBe("rbxassetid://1")
			t.expect(overlay.ImageColor3).toEqual(Color3.new(1, 1, 1))
			t.expect(overlay.ZIndex).toBe(3)
			t.expect(overlay.Visible).toBe(false)
			local gradient = overlay:FindFirstChildOfClass("UIGradient")
			t.expect(gradient).never.toBeNil()
			if gradient == nil then
				image:Destroy()
				return
			end
			shine:Step(9) -- not played yet
			t.expect(overlay.Visible).toBe(false)
			shine:Play(10)
			t.expect(shine:IsPlaying(9.9)).toBe(false)
			t.expect(shine:IsPlaying(10.25)).toBe(true)
			shine:Step(10)
			t.expect(overlay.Visible).toBe(true)
			t.expect(gradient.Offset.X).toBeCloseTo(-1, 1e-6)
			shine:Step(10.25)
			t.expect(gradient.Offset.X).toBeCloseTo(0, 1e-6) -- halfway across (in-out sine)
			shine:Step(10.5)
			t.expect(overlay.Visible).toBe(false)
			t.expect(shine:IsPlaying(10.5)).toBe(false)
			shine:Destroy()
			t.expect(image:FindFirstChild("HudShine")).toBeNil()
			image:Destroy()
		end)

		t.it("uses a mask picture when given one; reduced motion plays nothing", function()
			local image = Instance.new("ImageLabel")
			image.Image = "rbxassetid://1"
			local shine = HudMotion.Shine.new(image, { Mask = "rbxassetid://2" })
			local overlay = image:FindFirstChild("HudShine")
			t.expect(overlay).never.toBeNil()
			if overlay == nil or not overlay:IsA("ImageLabel") then
				image:Destroy()
				return
			end
			t.expect(overlay.Image).toBe("rbxassetid://2")
			UiFx.Configure({ ReducedMotion = true })
			shine:Play(1)
			shine:Step(1.1)
			t.expect(overlay.Visible).toBe(false)
			t.expect(shine:IsPlaying(1.1)).toBe(false)
			shine:Destroy()
			image:Destroy()
		end)
	end)
end
