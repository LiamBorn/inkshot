--!strict
-- UIKit/InkSplatter (Chat 30): the transition's timing (Timeline: splash in, covered, hold / release,
-- clear with drip, done; reduced motion; determinism) and the driver on a detached fake screen
-- (recolour, backdrop, cancel restores the authored look, no screen = immediate completion).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local InkSplatter = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplatter)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local Timeline = InkSplatter.Timeline
local D = Timeline.Defaults

local function fakeScreen(count: number): (ScreenGui, { ImageLabel })
	local gui = Instance.new("ScreenGui")
	gui.Enabled = false
	local root = Instance.new("Frame")
	root.Name = "Screen"
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local splats: { ImageLabel } = {}
	for i = 1, count do
		local splat = Instance.new("ImageLabel")
		splat.Name = "Splat" .. i
		splat.Position = UDim2.fromScale(0.1 * i, 0.5)
		splat.Rotation = 3 * i
		splat.ImageColor3 = Color3.new(1, 1, 1)
		splat.ZIndex = i
		splat.Parent = root
		table.insert(splats, splat)
	end
	return gui, splats
end

return function(t: TestKit.Context)
	t.describe("Timeline", function()
		t.it("covers the screen once every splat has landed: InEnd = 4 staggers + one splash", function()
			local tl = Timeline.new({ Count = 5, Hold = 0.3, Seed = 7 })
			t.expect(tl.InEnd).toBeCloseTo(4 * D.Stagger + D.SplatIn, 1e-9)
			t.expect(tl.HoldEnd).toBeCloseTo(tl.InEnd + 0.3, 1e-9)
			t.expect(Timeline.clearEnd(tl)).toBeCloseTo(tl.HoldEnd + 4 * D.ClearStagger + D.SplatClear, 1e-9)
			t.expect(Timeline.phase(tl, 0)).toBe("In")
			t.expect(Timeline.phase(tl, tl.InEnd)).toBe("Hold")
			t.expect(Timeline.phase(tl, tl.HoldEnd + 0.01)).toBe("Clear")
			t.expect(Timeline.phase(tl, Timeline.clearEnd(tl))).toBe("Done")
		end)

		t.it("starts invisible, is fully opaque at InEnd and stays still while holding", function()
			local tl = Timeline.new({ Count = 5, Hold = 0.5, Seed = 3 })
			t.expect(Timeline.sampleBackdrop(tl, 0)).toBe(1)
			for i = 1, 5 do
				local start = Timeline.sampleSplat(tl, i, 0)
				t.expect(start.Transparency).toBe(1)
				t.expect(start.Scale).toBeCloseTo(D.StartScale, 1e-9)
				local covered = Timeline.sampleSplat(tl, i, tl.InEnd)
				t.expect(covered.Transparency).toBeCloseTo(0, 1e-9)
				t.expect(covered.Scale).toBeCloseTo(tl.CoverScales[i], 1e-9)
				t.expect(covered.Rotation).toBeCloseTo(tl.EndRotations[i], 1e-9)
				t.expect(covered.DropY).toBe(0)
				local held = Timeline.sampleSplat(tl, i, tl.InEnd + 0.4)
				t.expect(held.Scale).toBeCloseTo(covered.Scale, 1e-9)
				t.expect(held.Transparency).toBeCloseTo(0, 1e-9)
			end
			t.expect(Timeline.sampleBackdrop(tl, tl.InEnd)).toBe(0)
			t.expect(Timeline.sampleBackdrop(tl, tl.InEnd + 0.4)).toBe(0)
		end)

		t.it("staggers the splats and fades the backdrop in monotonically", function()
			local tl = Timeline.new({ Count = 5, Seed = 1 })
			-- splat 5 has not started when splat 1 is half way
			t.expect(Timeline.sampleSplat(tl, 5, D.SplatIn / 2).Transparency).toBe(1)
			t.expect(Timeline.sampleSplat(tl, 1, D.SplatIn / 2).Transparency).toBeLessThan(1)
			local last = 2
			for step = 0, 50 do
				local value = Timeline.sampleBackdrop(tl, tl.InEnd * step / 50)
				t.expect(value <= last + 1e-9).toBe(true)
				last = value
			end
			t.expect(last).toBe(0)
		end)

		t.it("clears with a drip: the splats slide down and fade, the backdrop first", function()
			local tl = Timeline.new({ Count = 5, Hold = 0.2, Seed = 5 })
			local clearEnd = Timeline.clearEnd(tl)
			local previousDrop = -1
			for step = 0, 20 do
				local at = tl.HoldEnd + (clearEnd - tl.HoldEnd) * step / 20
				local sample = Timeline.sampleSplat(tl, 1, at)
				t.expect(sample.DropY >= previousDrop).toBe(true)
				previousDrop = sample.DropY
			end
			t.expect(previousDrop).toBeCloseTo(D.DripDistance, 1e-9)
			t.expect(Timeline.sampleBackdrop(tl, tl.HoldEnd + D.BackdropOut)).toBeCloseTo(1, 1e-9)
			for i = 1, 5 do
				t.expect(Timeline.sampleSplat(tl, i, clearEnd).Transparency).toBeCloseTo(1, 1e-9)
				t.expect(Timeline.sampleSplat(tl, i, clearEnd + 5).Transparency).toBeCloseTo(1, 1e-9)
			end
		end)

		t.it("holds until release, never clearing before the screen was covered for Hold", function()
			local tl = Timeline.new({ Count = 5, Hold = 0.3, WaitForRelease = true, Seed = 2 })
			t.expect(tl.HoldEnd).toBe(math.huge)
			t.expect(Timeline.phase(tl, 60)).toBe("Hold")
			t.expect(Timeline.release(tl, 0.1)).toBeCloseTo(tl.InEnd + 0.3, 1e-9) -- released early
			t.expect(Timeline.release(tl, 9)).toBeCloseTo(tl.InEnd + 0.3, 1e-9) -- once only
			local late = Timeline.new({ Count = 5, Hold = 0.3, WaitForRelease = true, Seed = 2 })
			t.expect(Timeline.release(late, 4)).toBe(4)
			t.expect(Timeline.phase(late, 4.01)).toBe("Clear")
		end)

		t.it("only fades with reduced motion (no scale, rotation or slide)", function()
			local tl = Timeline.new({ Count = 5, Hold = 0.2, ReducedMotion = true, Seed = 9 })
			t.expect(tl.InEnd).toBeCloseTo(D.ReducedIn, 1e-9)
			t.expect(Timeline.clearEnd(tl)).toBeCloseTo(tl.InEnd + 0.2 + D.ReducedClear, 1e-9)
			for i = 1, 5 do
				for _, at in { 0, tl.InEnd / 2, tl.InEnd, tl.HoldEnd + 0.1, Timeline.clearEnd(tl) } do
					local sample = Timeline.sampleSplat(tl, i, at)
					t.expect(sample.Scale).toBe(1)
					t.expect(sample.Rotation).toBe(0)
					t.expect(sample.DropY).toBe(0)
				end
			end
			t.expect(Timeline.sampleSplat(tl, 3, tl.InEnd / 2).Transparency).toBeCloseTo(0.5, 1e-9)
		end)

		t.it("is deterministic per seed with bounded rotations and cover scales", function()
			local a = Timeline.new({ Count = 5, Seed = 42 })
			local b = Timeline.new({ Count = 5, Seed = 42 })
			t.expect(a.StartRotations).toEqual(b.StartRotations)
			t.expect(a.CoverScales).toEqual(b.CoverScales)
			for i = 1, 5 do
				t.expect(math.abs(a.StartRotations[i]) <= D.StartRotation + 1e-9).toBe(true)
				t.expect(math.abs(a.EndRotations[i]) <= D.EndRotation + 1e-9).toBe(true)
				t.expect(math.abs(a.CoverScales[i] - D.CoverScale) <= D.CoverVariation + 1e-9).toBe(true)
			end
		end)
	end)

	t.describe("driver (detached screen)", function()
		t.beforeEach(function()
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = false })
		end)
		t.afterEach(function()
			InkSplatter.Stop()
			InkSplatter.SetDefaultScreen(nil)
			UiFx.ResetConfiguration()
		end)

		t.it("gives every splat its own palette ink, adds the ink backdrop, enables the screen and restores it on cancel", function()
			local gui, splats = fakeScreen(5)
			local ink = Color3.fromRGB(214, 38, 206)
			local completed: boolean? = nil
			local handle = InkSplatter.Play({ Color = ink, Screen = gui, Sound = false, Seed = 1 })
			handle.Done:Connect(function(done: boolean)
				completed = done
			end)
			t.expect(gui.Enabled).toBe(true)
			t.expect(InkSplatter.IsPlaying()).toBe(true)
			local seen: { [string]: boolean } = {}
			for _, splat in splats do
				t.expect(table.find(InkSplatter.Palette, splat.ImageColor3)).never.toBeNil()
				t.expect(seen[tostring(splat.ImageColor3)]).toBeNil() -- five splats, five different inks
				seen[tostring(splat.ImageColor3)] = true
				t.expect(splat.ImageTransparency).toBe(1) -- t = 0: invisible
				t.expect(splat:FindFirstChild("UiFxSplatScale")).never.toBeNil()
			end
			local backdrop = (gui :: any).Screen:FindFirstChild("UiFxBackdrop") :: Frame
			t.expect(backdrop).never.toBeNil()
			t.expect(backdrop.BackgroundColor3).toBe(ink:Lerp(Color3.new(0, 0, 0), 0.22))
			t.expect(backdrop.ZIndex).toBe(0)
			handle:Cancel()
			t.expect(completed).toBe(false)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(handle:GetPhase()).toBe("Done")
			t.expect(gui.Enabled).toBe(false)
			t.expect(InkSplatter.IsPlaying()).toBe(false)
			for i, splat in splats do
				t.expect(splat.ImageColor3).toBe(Color3.new(1, 1, 1))
				t.expect(splat.ImageTransparency).toBe(0)
				t.expect(splat.Rotation).toBe(3 * i)
				t.expect(splat.Position).toBe(UDim2.fromScale(0.1 * i, 0.5))
			end
			t.expect(backdrop.BackgroundTransparency).toBe(1)
			gui:Destroy()
		end)

		t.it("can force one colour on every splat (SingleColor), and changes the set between plays", function()
			local gui, splats = fakeScreen(5)
			local ink = Color3.fromRGB(30, 200, 90)
			local single = InkSplatter.Play({ Color = ink, SingleColor = true, Screen = gui, Sound = false })
			for _, splat in splats do
				t.expect(splat.ImageColor3).toBe(ink)
			end
			single:Cancel()
			local function colors(seed: number): string
				local handle = InkSplatter.Play({ Screen = gui, Sound = false, Seed = seed })
				local list: { string } = {}
				for _, splat in splats do
					table.insert(list, tostring(splat.ImageColor3))
				end
				handle:Cancel()
				return table.concat(list, "|")
			end
			t.expect(colors(7)).toBe(colors(7)) -- seeded: repeatable (specs)
			t.expect(colors(7) ~= colors(8)).toBe(true) -- another play, another set
			local unseeded = InkSplatter.Play({ Screen = gui, Sound = false }) -- no Color at all: fine
			t.expect(table.find(InkSplatter.Palette, splats[1].ImageColor3)).never.toBeNil()
			unseeded:Cancel()
			gui:Destroy()
		end)

		t.it("picks distinct inks, never the same twice in a row, deterministic per seed", function()
			local palette = InkSplatter.Palette
			t.expect(#palette >= 8).toBe(true)
			local five = InkSplatter.pickColors(5, palette, Random.new(3))
			t.expect(#five).toBe(5)
			for i = 1, 5 do
				for j = i + 1, 5 do
					t.expect(five[i] ~= five[j]).toBe(true)
				end
			end
			for seed = 1, 20 do
				local many = InkSplatter.pickColors(30, palette, Random.new(seed))
				for i = 2, #many do
					if many[i] == many[i - 1] then
						t.fail(string.format("seed %d: splats %d and %d share a colour", seed, i - 1, i))
					end
				end
			end
			local a = InkSplatter.pickColors(6, palette, Random.new(11))
			local b = InkSplatter.pickColors(6, palette, Random.new(11))
			t.expect(a).toEqual(b)
			t.expect(InkSplatter.pickColors(3, {}, Random.new(1))).toEqual({})
			local two = { Color3.new(1, 0, 0), Color3.new(0, 0, 1) }
			local alternating = InkSplatter.pickColors(9, two, Random.new(5))
			for i = 2, #alternating do
				t.expect(alternating[i] ~= alternating[i - 1]).toBe(true)
			end
		end)

		t.it("cancels the previous splatter when a new one starts", function()
			local gui = fakeScreen(5)
			InkSplatter.SetDefaultScreen(gui)
			local first = InkSplatter.Play({ Color = Color3.new(1, 0, 0), Sound = false })
			local firstDone: boolean? = nil
			first.Done:Connect(function(done: boolean)
				firstDone = done
			end)
			local second = InkSplatter.Play({ Color = Color3.new(0, 1, 0), Sound = false })
			t.expect(firstDone).toBe(false)
			t.expect(second:IsDone()).toBe(false)
			second:Cancel()
			gui:Destroy()
		end)

		t.it("completes at once without a screen (Covered, then Done(true))", function()
			local covered, done = false, nil :: boolean?
			local handle = InkSplatter.Play({
				Color = Color3.new(0, 0, 1),
				Sound = false,
				OnCovered = function()
					covered = true
				end,
				OnDone = function(completed: boolean)
					done = completed
				end,
			})
			task.wait()
			task.wait()
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(covered).toBe(true)
			t.expect(done).toBe(true)
		end)

		t.it("plays the splash-in sound and checks its options", function()
			local played: { string } = {}
			UiFx.Configure({
				PlaySound = function(cue: string)
					table.insert(played, cue)
				end,
			})
			local gui = fakeScreen(5)
			local handle = InkSplatter.Play({ Color = Color3.new(1, 1, 0), Screen = gui })
			t.expect(played).toEqual({ "UiSplatIn" })
			handle:Cancel()
			t.expect(function()
				InkSplatter.Play({ Color = 5 } :: any)
			end).toThrow("Color")
			t.expect(function()
				InkSplatter.Play({ SingleColor = true } :: any)
			end).toThrow("SingleColor")
			gui:Destroy()
		end)
	end)
end
