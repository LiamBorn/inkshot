--!strict
-- UIKit/InkSplat (2026-10-09, user request: every gooey UI animation becomes an ink splat, everything at 1/4 speed;
-- reference/ui_motion/PLAN.md §2): the kit's curves (a landing overshoots once and never dips under its size, a punch
-- and a burst end at rest, drying fades out), the 1/4 speed (TimeScale 4), reduced motion (fades only, no droplets),
-- the droplets (they fly out, slow down, sit, dry and go back to the pool) and the graphics tiers.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)

local P = InkSplat.Presets

return function(t: TestKit.Context)
	t.describe("InkSplat curves", function()
		t.it("plays everything at 1/4 speed (the plan's times x4)", function()
			t.expect(InkSplat.TimeScale).toBe(4)
			t.expect(InkSplat.scaled(0.09)).toBeCloseTo(0.36, 1e-9)
			t.expect(InkSplat.landEnd(P.Splat)).toBeCloseTo((0.09 + 0.14) * 4, 1e-9)
			t.expect(InkSplat.punchEnd()).toBeCloseTo(0.22 * 4, 1e-9)
			t.expect(InkSplat.dryEnd()).toBeCloseTo(0.16 * 4, 1e-9)
		end)

		t.it("lands from its start size to one overshoot, then at rest without dipping under 1", function()
			for name, preset in P do
				local start = InkSplat.land(0, preset, 1)
				t.expect(start.Scale).toBeCloseTo(preset.From, 1e-9)
				t.expect(start.Alpha).toBe(0)
				local hit = InkSplat.land(InkSplat.scaled(preset.Hit), preset, 1)
				t.expect(hit.Scale).toBeCloseTo(preset.Peak, 1e-6)
				local rest = InkSplat.land(InkSplat.landEnd(preset), preset, 1)
				t.expect(rest.Scale).toBeCloseTo(1, 1e-9)
				t.expect(rest.Rotation).toBeCloseTo(0, 1e-9)
				t.expect(rest.Alpha).toBe(1)
				-- after the hit it only heads back to 1: no wobble, no dip (Stamp lands from above: it never goes over)
				local previous = hit.Scale
				for i = 1, 20 do
					local at = InkSplat.scaled(preset.Hit) + (InkSplat.landEnd(preset) - InkSplat.scaled(preset.Hit)) * i / 20
					local scale = InkSplat.land(at, preset, 1).Scale
					if preset.Peak >= 1 then
						t.expect(scale <= previous + 1e-9 and scale >= 1 - 1e-9).toBe(true)
					else
						t.expect(scale >= previous - 1e-9 and scale <= 1 + 1e-9).toBe(true)
					end
					previous = scale
				end
				t.expect(InkSplat.land(60, preset, 1).Scale).toBeCloseTo(1, 1e-9)
				t.expect(name ~= "").toBe(true)
			end
			-- it turns in from Turn degrees, the sign picks the side
			t.expect(InkSplat.land(0.001, P.Splat, 1).Rotation < -20).toBe(true)
			t.expect(InkSplat.land(0.001, P.Splat, -1).Rotation > 20).toBe(true)
			-- a stamp can start from any size (the killer's name: x1.9)
			t.expect(InkSplat.land(0, P.Stamp, 1, 1.9).Scale).toBeCloseTo(1.9, 1e-9)
		end)

		t.it("punches 1 -> peak -> 1, bursts and fades away, and dries smaller while fading", function()
			t.expect(InkSplat.punch(0)).toBe(1)
			t.expect(InkSplat.punch(InkSplat.scaled(0.06), 1.12)).toBeCloseTo(1.12, 1e-6)
			t.expect(InkSplat.punch(InkSplat.punchEnd())).toBe(1)
			t.expect(InkSplat.burst(0).Alpha).toBe(0)
			t.expect(InkSplat.burst(InkSplat.scaled(0.08)).Scale).toBeCloseTo(1, 1e-6)
			t.expect(InkSplat.burst(InkSplat.scaled(0.08)).Alpha).toBeCloseTo(0.9, 1e-6)
			t.expect(InkSplat.burst(InkSplat.burstEnd()).Alpha).toBe(0)
			local dried = InkSplat.dry(InkSplat.dryEnd())
			t.expect(dried.Alpha).toBeCloseTo(0, 1e-9)
			t.expect(dried.Scale).toBeCloseTo(0.85, 1e-9)
			t.expect(InkSplat.dry(0).Alpha).toBe(1)
		end)

		t.it("reduced motion: fades only (no scale, no turn, no punch)", function()
			local pose = InkSplat.land(InkSplat.scaled(0.06), P.Splat, 1, nil, true)
			t.expect(pose.Scale).toBe(1)
			t.expect(pose.Rotation).toBe(0)
			t.expect(pose.Alpha).toBeCloseTo(0.5, 1e-9)
			t.expect(InkSplat.punch(InkSplat.scaled(0.06), 1.12, true)).toBe(1)
			t.expect(InkSplat.dry(InkSplat.scaled(0.06), true).Scale).toBe(1)
		end)
	end)

	t.describe("InkSplat droplets", function()
		t.it("fly out, slow to a stop stretched less and less, sit, then dry away", function()
			local drops = InkSplat.drops(8, nil, 7)
			t.expect(#drops).toBe(8)
			local again = InkSplat.drops(8, nil, 7)
			t.expect(again[3].Angle).toBe(drops[3].Angle) -- seeded
			local drop = drops[1]
			local early = InkSplat.drop(InkSplat.scaled(drop.Delay + 0.02), drop, 100) :: InkSplat.DropPose
			local later = InkSplat.drop(InkSplat.scaled(drop.Delay + 0.3), drop, 100) :: InkSplat.DropPose
			t.expect(early).never.toBeNil()
			t.expect(later).never.toBeNil()
			local function distance(pose: InkSplat.DropPose): number
				return math.sqrt(pose.X * pose.X + pose.Y * pose.Y)
			end
			t.expect(distance(later) > distance(early)).toBe(true)
			t.expect(distance(early) >= 90 - 1e-6).toBe(true) -- from the splat's edge (0.9 of the radius)
			t.expect(early.Width / early.Height > later.Width / later.Height).toBe(true) -- stretched while fast
			t.expect(InkSplat.drop(InkSplat.dropEnd(drop) + 0.01, drop, 100)).toBeNil()
			-- inward (negative distance): they fly toward the centre
			local inward = InkSplat.drops(1, { Start = 1, Distance = { -0.2, -0.2 } }, 3)[1]
			local pose = InkSplat.drop(InkSplat.scaled(inward.Delay + 0.3), inward, 100, { Start = 1, Distance = { -0.2, -0.2 } })
			t.expect(pose ~= nil and distance(pose :: InkSplat.DropPose) < 100).toBe(true)
		end)

		t.it("throws a spray of round frames that go back to the pool; none on Low or with reduced motion", function()
			InkSplat.Configure({ Tier = function(): string
				return "High"
			end })
			local gui = Instance.new("ScreenGui")
			local layer = InkSplat.layer(gui, "InkFx", 5)
			t.expect(InkSplat.layer(gui, "InkFx", 5)).toBe(layer) -- found again by name
			t.expect(layer.Archivable).toBe(false)
			t.expect(layer.BackgroundTransparency).toBe(1)
			local spray = InkSplat.Spray.new(layer)
			spray:Launch(0, Vector2.new(100, 100), 50, Color3.new(1, 0, 0), { Count = 6 })
			t.expect(spray:Count()).toBe(6)
			spray:Step(InkSplat.scaled(0.1))
			local shown = 0
			for _, child in layer:GetChildren() do
				if child:IsA("Frame") and child.Visible then
					shown += 1
					t.expect(child.BackgroundColor3).toBe(Color3.new(1, 0, 0))
					t.expect(child:FindFirstChildOfClass("UICorner")).never.toBeNil()
				end
			end
			t.expect(shown).toBe(6)
			spray:Step(InkSplat.scaled(2))
			t.expect(spray:Count()).toBe(0)
			-- the pool is reused
			spray:Launch(10, Vector2.new(0, 0), 50, Color3.new(0, 1, 0), { Count = 6 })
			local frames = 0
			for _, child in layer:GetChildren() do
				if child:IsA("Frame") then
					frames += 1
				end
			end
			t.expect(frames).toBe(6)
			spray:Clear()
			t.expect(spray:Count()).toBe(0)
			spray:Launch(20, Vector2.new(0, 0), 50, Color3.new(0, 1, 0), { Count = 6 }, true)
			t.expect(spray:Count()).toBe(0) -- reduced motion
			InkSplat.Configure({ Tier = function(): string
				return "Low"
			end })
			t.expect(InkSplat.dropletCount(10)).toBe(0)
			InkSplat.Configure({ Tier = function(): string
				return "Medium"
			end })
			t.expect(InkSplat.dropletCount(10)).toBe(6)
			InkSplat.Configure({ Tier = nil })
			spray:Destroy()
			gui:Destroy()
		end)
	end)
end
