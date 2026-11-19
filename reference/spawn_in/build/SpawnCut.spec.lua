--!strict
-- UIKit/SpawnCut (2026-10-10, user request: the lobby SPAWN -> match transition of their reference video; notes
-- reference/spawn_in): the measured timeline (dark cover 0.11 s, the grey line runs in from both edges, the white line
-- grows out of the centre, the halves slide apart, clear 0.46 s after the release), the driver on a detached copy of
-- the live InkSplatterScreen (the splatter's splats hidden then restored, Hold, MaxHold, Cancel, TimeScale, a screen
-- without the cut) and the template's parts.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local SpawnCut = require(StarterPlayer.StarterPlayerScripts.Client.UI.SpawnCut)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- A detached clone at a fixed 1920x1080 (a plain Folder host has no viewport).
local function clone(authored: ScreenGui): (Folder, ScreenGui, Frame)
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(authored, host, 70)
	local root = gui:FindFirstChild("Screen") :: Frame
	return host, gui, root:FindFirstChild("SpawnCut") :: Frame
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.Configure({ ReducedMotion = false })
	end)
	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.describe("SpawnCut timeline (the reference video, measured)", function()
		t.it("covers after the 0.11 s fade and clears 0.46 s after the release", function()
			t.expect(SpawnCut.coverTime()).toBeCloseTo(0.11, 1e-9)
			t.expect(SpawnCut.revealTime()).toBeCloseTo(0.46, 1e-9)
			t.expect(SpawnCut.coverAlpha(0)).toBe(0)
			t.expect(SpawnCut.coverAlpha(0.055) > 0.7).toBe(true) -- quad out: dark fast
			t.expect(SpawnCut.coverAlpha(0.11)).toBe(1)
			t.expect(SpawnCut.coverTime(2)).toBeCloseTo(0.22, 1e-9)
			t.expect(SpawnCut.revealTime(2)).toBeCloseTo(0.92, 1e-9)
		end)

		t.it("runs the grey line in from both edges, then grows the white line out of the centre", function()
			local start = SpawnCut.sample(0)
			t.expect(start.Sweep).toBe(0)
			t.expect(start.Flash).toBe(0)
			t.expect(start.Lines).toBe(true)
			t.expect(start.Split).toBe(false)
			local half = SpawnCut.sample(0.0375)
			t.expect(half.Sweep).toBeCloseTo(0.25, 1e-6) -- linear
			t.expect(half.Flash).toBe(0)
			local met = SpawnCut.sample(0.075)
			t.expect(met.Sweep).toBeCloseTo(0.5, 1e-9)
			t.expect(met.Flash > 0 and met.Flash < 0.3).toBe(true)
			local full = SpawnCut.sample(0.15)
			t.expect(full.Flash).toBe(1)
			t.expect(full.Lines).toBe(true)
			t.expect(full.Open).toBe(0)
		end)

		t.it("splits at 0.19 s: the halves slide apart (in-out), the edges settle from white to grey", function()
			local split = SpawnCut.sample(0.19)
			t.expect(split.Split).toBe(true)
			t.expect(split.Lines).toBe(false)
			t.expect(split.Open).toBe(0)
			t.expect(split.EdgeWhite).toBe(1)
			local early = SpawnCut.sample(0.19 + 0.027).Open
			local middle = SpawnCut.sample(0.19 + 0.135).Open
			local late = SpawnCut.sample(0.19 + 0.243).Open
			t.expect(middle).toBeCloseTo(0.25, 1e-6)
			t.expect(early < 0.05 * 0.5).toBe(true) -- slow start: well behind a linear slide
			t.expect(math.abs((0.5 - late) - early) < 1e-6).toBe(true) -- and a symmetric slow finish
			t.expect(SpawnCut.sample(0.19 + 0.05).EdgeWhite).toBeCloseTo(0, 1e-9)
			local done = SpawnCut.sample(0.46)
			t.expect(done.Open).toBe(0.5)
			t.expect(done.Done).toBe(true)
			t.expect(SpawnCut.sample(0.459).Done).toBe(false)
		end)
	end)

	t.describe("SpawnCut on the InkSplatterScreen", function()
		t.it("has the template frame, hidden, with its parts", function()
			local authored = template()
			t.expect(authored).never.toBeNil()
			t.expect(SpawnCut.Supports(authored)).toBe(true)
			if authored == nil then
				return
			end
			local cut = (authored:FindFirstChild("Screen") :: Frame):FindFirstChild("SpawnCut") :: Frame
			t.expect(cut.Visible).toBe(false)
			t.expect(cut:GetAttribute("TimeScale")).toBe(1)
			for _, name in { "Backdrop", "Top", "Bottom", "LineLeft", "LineRight", "Flash" } do
				t.expect(cut:FindFirstChild(name)).never.toBeNil()
			end
			t.expect((cut:FindFirstChild("Top") :: Frame):FindFirstChild("Edge")).never.toBeNil()
			t.expect((cut:FindFirstChild("Bottom") :: Frame):FindFirstChild("Edge")).never.toBeNil()
		end)

		t.it("covers, waits for the release, plays the lines and the split, restores the screen", function()
			local authored = template()
			if authored == nil then
				return
			end
			local host, gui, cut = clone(authored)
			local root = gui:FindFirstChild("Screen") :: Frame
			local splat = root:FindFirstChild("Splat1") :: ImageLabel
			local backdrop = cut:FindFirstChild("Backdrop") :: Frame
			local top = cut:FindFirstChild("Top") :: Frame
			local flash = cut:FindFirstChild("Flash") :: Frame
			local lineLeft = cut:FindFirstChild("LineLeft") :: Frame
			local edge = top:FindFirstChild("Edge") :: Frame
			local restFlashSize = flash.Size
			local restEdgeColor = edge.BackgroundColor3
			local handle = SpawnCut.Play({ Screen = gui, Manual = true, Sound = false })
			t.expect(handle:GetPhase()).toBe("Covering")
			t.expect(gui.Enabled).toBe(true)
			t.expect(cut.Visible).toBe(true)
			t.expect(splat.Visible).toBe(false)
			t.expect(backdrop.BackgroundTransparency).toBe(1)
			t.expect(top.Visible).toBe(false)
			t.expect(flash.Visible).toBe(false)
			local covered = 0
			handle.Covered:Connect(function()
				covered += 1
			end)
			handle:StepAt(0.05)
			t.expect(backdrop.BackgroundTransparency > 0 and backdrop.BackgroundTransparency < 0.5).toBe(true)
			t.expect(handle:IsCovered()).toBe(false)
			handle:StepAt(0.11)
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(covered).toBe(1)
			t.expect(handle:GetPhase()).toBe("Covered")
			t.expect(backdrop.BackgroundTransparency).toBe(0)
			-- waiting for the camera cut: still dark, no lines
			handle:StepAt(1)
			t.expect(handle:IsDone()).toBe(false)
			t.expect(lineLeft.Visible).toBe(false)
			handle:Release(1)
			t.expect(handle:GetPhase()).toBe("Clearing")
			handle:StepAt(1.04)
			t.expect(lineLeft.Visible).toBe(true)
			t.expect(lineLeft.Size.Y.Offset >= 1).toBe(true)
			t.expect(top.Visible).toBe(false)
			handle:StepAt(1.16)
			local pose = handle:GetPose()
			t.expect(pose).never.toBeNil()
			t.expect(flash.Visible).toBe(true)
			handle:StepAt(1.25)
			t.expect(top.Visible).toBe(true)
			t.expect(backdrop.Visible).toBe(false)
			t.expect(flash.Visible).toBe(false)
			t.expect(handle:GetPose().Open > 0).toBe(true)
			handle:StepAt(1 + SpawnCut.revealTime() + 0.001)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(cut.Visible).toBe(false)
			t.expect(splat.Visible).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			-- the template's look is back for the next play
			t.expect(flash.Size).toBe(restFlashSize)
			t.expect(edge.BackgroundColor3).toBe(restEdgeColor)
			t.expect(backdrop.Visible).toBe(true)
			host:Destroy()
		end)

		t.it("holds the dark for Hold when released at once, clears itself after MaxHold, follows TimeScale", function()
			local authored = template()
			if authored == nil then
				return
			end
			local host, gui, cut = clone(authored)
			local lineLeft = cut:FindFirstChild("LineLeft") :: Frame
			local handle = SpawnCut.Play({ Screen = gui, Manual = true, Sound = false })
			handle:Release(0)
			handle:StepAt(0.12)
			t.expect(handle:GetPhase()).toBe("Clearing")
			t.expect(lineLeft.Visible).toBe(false) -- the reveal waits for cover + Hold (0.14 s)
			handle:StepAt(0.16)
			t.expect(lineLeft.Visible).toBe(true)
			handle:Cancel()
			t.expect(handle:IsDone()).toBe(true)
			-- never released: it clears itself after MaxHold
			local stuck = SpawnCut.Play({ Screen = gui, Manual = true, Sound = false, MaxHold = 2 })
			stuck:StepAt(0.11)
			stuck:StepAt(2.2)
			t.expect(stuck:GetPhase()).toBe("Clearing")
			stuck:StepAt(2.2 + 0.03 + SpawnCut.revealTime() + 0.01)
			t.expect(stuck:IsDone()).toBe(true)
			-- TimeScale 2: twice as slow
			cut:SetAttribute("TimeScale", 2)
			local slow = SpawnCut.Play({ Screen = gui, Manual = true, Sound = false })
			slow:StepAt(0.15)
			t.expect(slow:IsCovered()).toBe(false)
			slow:StepAt(0.22)
			t.expect(slow:IsCovered()).toBe(true)
			slow:Cancel()
			host:Destroy()
		end)

		t.it("reduced motion: the dark fades in and out without lines; no screen: done at once", function()
			local authored = template()
			if authored == nil then
				return
			end
			UiFx.Configure({ ReducedMotion = true })
			local host, gui, cut = clone(authored)
			local backdrop = cut:FindFirstChild("Backdrop") :: Frame
			local lineLeft = cut:FindFirstChild("LineLeft") :: Frame
			local handle = SpawnCut.Play({ Screen = gui, Manual = true, Sound = false })
			handle:StepAt(0.11)
			handle:Release(0.2)
			handle:StepAt(0.3)
			t.expect(lineLeft.Visible).toBe(false)
			t.expect(backdrop.BackgroundTransparency).toBeCloseTo(0.5, 1e-6)
			handle:StepAt(0.41)
			t.expect(handle:IsDone()).toBe(true)
			host:Destroy()
			local missing = SpawnCut.Play({ Manual = true, Sound = false })
			t.expect(missing:IsCovered()).toBe(true)
			t.expect(missing:IsDone()).toBe(true)
			t.expect(SpawnCut.Supports(nil)).toBe(false)
		end)
	end)
end
