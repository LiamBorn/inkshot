--!strict
-- UIKit/SplatWipe (2026-10-09, user request: the respawn as an ink splat, at 1/4 speed; reference/ui_motion/PLAN.md
-- §4.2): the cover's timing (five splats land, the backdrop seals them, covered at 0.30 plan s), the splat-shaped
-- hole that blasts open past the screen's corners, the driver on a detached copy of the live InkSplatterScreen (the
-- player's ink, the splatter's splats hidden then restored, Hold, Cancel, a screen without the wipe) and the
-- respawn's CoverLead (MatchHud uses SplatWipe.CoverLead when the screen has Screen.SplatWipe).
-- (2026-10-12, user: "Full death animation playing" in the published game) The template part's FullMotion = true plays
-- the whole wipe even with Roblox's Reduce Motion setting on (forced here with UiFx.Configure); FullMotion = false (the
-- rollback, on a copy) honours the setting again.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local SplatWipe = require(StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local RespawnFlow = require(Controllers.UIController.MatchHud.RespawnFlow)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local LIME = Color3.fromRGB(178, 240, 44)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

return function(t: TestKit.Context)
	t.describe("SplatWipe timing", function()
		t.it("covers at 0.30 plan s (x4) and starts the timer's cover early enough", function()
			t.expect(SplatWipe.coverTime()).toBeCloseTo(InkSplat.scaled(0.3), 1e-9)
			t.expect(SplatWipe.CoverLead > SplatWipe.coverTime()).toBe(true)
			t.expect(SplatWipe.CoverLead - SplatWipe.coverTime() < 0.5).toBe(true)
		end)

		t.it("blasts the hole open fast at first, and clears even its narrowest valley past the corners", function()
			local clear = SplatWipe.clearDiameter(1920, 1080)
			local to = clear * SplatWipe.Overshoot
			t.expect(SplatWipe.revealDiameter(0, 0.06, to)).toBeCloseTo(0.06, 1e-9)
			t.expect(SplatWipe.revealDiameter(1, 0.06, to)).toBeCloseTo(to, 1e-9)
			-- a splat hits: the first twentieth moves far more than the last
			local first = SplatWipe.revealDiameter(0.05, 0.06, to) - 0.06
			local last = to - SplatWipe.revealDiameter(0.95, 0.06, to)
			t.expect(first > last * 10).toBe(true)
			-- clear past the corners before the curve ends
			local u = 0
			while SplatWipe.revealDiameter(u, 0.06, to) < clear and u < 1 do
				u += 0.01
			end
			t.expect(u < 0.6).toBe(true)
			for _, size in { Vector2.new(1920, 1080), Vector2.new(2532, 1170), Vector2.new(1024, 768) } do
				local diameter = SplatWipe.clearDiameter(size.X, size.Y)
				local narrowest = diameter * size.X * (SplatWipe.HoleValley - SplatWipe.Edge)
				local halfDiagonal = math.sqrt(size.X * size.X + size.Y * size.Y) / 2 -- (Vector2.Magnitude is float32)
				t.expect(narrowest >= halfDiagonal - 1e-6).toBe(true)
			end
		end)
	end)

	t.describe("SplatWipe on the InkSplatterScreen", function()
		t.it("lands its splats in the player's ink, covers, blasts open after the release, restores the screen", function()
			local authored = template()
			t.expect(authored).never.toBeNil()
			t.expect(SplatWipe.Supports(authored)).toBe(true)
			if authored == nil then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local root = gui:FindFirstChild("Screen") :: Frame
			local wipe = root:FindFirstChild("SplatWipe") :: Frame
			local hole = wipe:FindFirstChild("Hole") :: ImageLabel
			local cover = wipe:FindFirstChild("Cover1") :: ImageLabel
			local backdrop = wipe:FindFirstChild("Backdrop") :: Frame
			local splat = root:FindFirstChild("Splat1") :: ImageLabel
			t.expect(wipe.Visible).toBe(false)
			t.expect(cover).never.toBeNil()
			local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
			t.expect(handle:IsCovered()).toBe(false)
			t.expect(handle:GetPhase()).toBe("Covering")
			t.expect(gui.Enabled).toBe(true)
			t.expect(wipe.Visible).toBe(true)
			t.expect(splat.Visible).toBe(false)
			t.expect(cover.ImageColor3).toBe(LIME)
			t.expect(hole.Visible).toBe(false)
			-- the first splat lands (x0.3 -> x1.06 at its hit), the backdrop is not there yet
			handle:StepAt(InkSplat.scaled(0.05))
			local scale = (cover:FindFirstChild("WipeScale") :: UIScale).Scale
			t.expect(scale > 0.3 and scale < 1.07).toBe(true)
			t.expect(backdrop.BackgroundTransparency).toBe(1)
			local covered = 0
			handle.Covered:Connect(function()
				covered += 1
			end)
			handle:StepAt(SplatWipe.coverTime())
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(covered).toBe(1)
			t.expect(handle:GetPhase()).toBe("Covered")
			t.expect(backdrop.BackgroundTransparency).toBe(0)
			t.expect(backdrop.BackgroundColor3).toBe(LIME)
			-- waiting for the respawn: still covered
			local wait = SplatWipe.coverTime() + 1
			handle:StepAt(wait)
			t.expect(handle:IsDone()).toBe(false)
			-- released: the hole blasts open, then the wipe is done and the screen is as authored
			handle:Release(wait)
			t.expect(handle:GetPhase()).toBe("Clearing")
			handle:StepAt(wait + InkSplat.scaled(0.05))
			t.expect(hole.Visible).toBe(true)
			t.expect(hole.ImageColor3).toBe(LIME)
			t.expect(cover.Visible).toBe(false)
			local opening = handle:GetDiameter()
			t.expect(opening > SplatWipe.StartDiameter).toBe(true)
			handle:StepAt(wait + InkSplat.scaled(0.15))
			t.expect(handle:GetDiameter() > opening).toBe(true)
			handle:StepAt(wait + InkSplat.scaled(SplatWipe.Reveal) + 0.01)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(wipe.Visible).toBe(false)
			t.expect(splat.Visible).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			host:Destroy()
		end)

		t.it("(2026-10-12) plays the whole wipe with Reduce Motion on (FullMotion); FullMotion = false honours it", function()
			local authored = template()
			if authored == nil then
				return
			end
			t.expect(((authored:FindFirstChild("Screen") :: Instance):FindFirstChild("SplatWipe") :: Instance):GetAttribute("FullMotion")).toBe(true)
			UiFx.ResetConfiguration()
			UiFx.Configure({ ReducedMotion = true })
			local ok, err = pcall(function()
				local host = Instance.new("Folder")
				local gui = ScreenCloner.CloneScreen(authored, host, 70)
				local wipe = (gui:FindFirstChild("Screen") :: Frame):FindFirstChild("SplatWipe") :: Frame
				local cover = wipe:FindFirstChild("Cover1") :: ImageLabel
				local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
				-- the splats land (reduced, they stay hidden while only the backdrop fades in) and cover at coverTime
				handle:StepAt(InkSplat.scaled(0.05))
				t.expect(cover.ImageTransparency).toBe(0)
				handle:StepAt(InkSplat.scaled(0.13))
				t.expect(handle:IsCovered()).toBe(false)
				handle:StepAt(SplatWipe.coverTime())
				t.expect(handle:IsCovered()).toBe(true)
				handle:Cancel()
				host:Destroy()
				-- FullMotion = false (the rollback): a fade, covered after the reduced fade
				local copy = authored:Clone()
				local copyWipe = (copy:FindFirstChild("Screen") :: Instance):FindFirstChild("SplatWipe") :: Instance
				copyWipe:SetAttribute("FullMotion", false)
				local stillHost = Instance.new("Folder")
				local still = ScreenCloner.CloneScreen(copy, stillHost, 70)
				local stillCover = ((still:FindFirstChild("Screen") :: Frame):FindFirstChild("SplatWipe") :: Frame):FindFirstChild("Cover1") :: ImageLabel
				local faded = SplatWipe.Play({ Color = LIME, Screen = still, Manual = true, Sound = false, Hold = 0.12 })
				faded:StepAt(InkSplat.scaled(0.05))
				t.expect(stillCover.ImageTransparency).toBe(1)
				faded:StepAt(InkSplat.scaled(0.13))
				t.expect(faded:IsCovered()).toBe(true)
				faded:Cancel()
				stillHost:Destroy()
				copy:Destroy()
			end)
			UiFx.ResetConfiguration()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("holds the cover for Hold even when released at once; no screen: done at once", function()
			local authored = template()
			if authored == nil then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
			handle:Release(0)
			handle:StepAt(SplatWipe.coverTime() + 0.05)
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(handle:GetDiameter()).toBe(0) -- still covered: the hole has not opened
			handle:StepAt(SplatWipe.coverTime() + 0.13)
			t.expect(handle:GetPhase()).toBe("Clearing")
			handle:Cancel()
			t.expect(handle:IsDone()).toBe(true)
			host:Destroy()
			local missing = SplatWipe.Play({ Color = LIME, Manual = true, Sound = false })
			t.expect(missing:IsCovered()).toBe(true)
			t.expect(missing:IsDone()).toBe(true)
			t.expect(SplatWipe.Supports(nil)).toBe(false)
		end)
	end)

	t.describe("RespawnFlow CoverLead with the splat wipe", function()
		t.it("starts the timer's cover SplatWipe.CoverLead seconds before the respawn", function()
			local flow = RespawnFlow.new({
				Play = nil,
				OnSwap = function() end,
				CoverLead = function(): number
					return SplatWipe.CoverLead
				end,
			})
			local respawnAt = 100
			local function stepAt(serverNow: number)
				flow:Step({ Now = serverNow, ServerNow = serverNow, Alive = false, RespawnAt = respawnAt, LivePhase = true, CharacterReady = false })
			end
			flow:Died(95, true)
			stepAt(respawnAt - SplatWipe.CoverLead - 0.01)
			t.expect(flow:GetPhase()).toBe("Dead")
			stepAt(respawnAt - SplatWipe.CoverLead + 0.01)
			t.expect(flow:GetPhase() ~= "Dead").toBe(true)
		end)
	end)

	-- (2026-11-06, user: "Speed up the animation/effect when someone is opening up a UI Frame or just spawning into a
	-- match"; reference/wipe_speed) Options.Speed plays the whole wipe faster; the match-entry wipes use spawnSpeed().
	t.describe("SplatWipe Speed", function()
		t.it("covers at coverTime() / Speed; a bad Speed plays at 1, a huge one at MaxSpeed", function()
			t.expect(SplatWipe.coverTime(2)).toBeCloseTo(SplatWipe.coverTime() / 2, 1e-9)
			t.expect(SplatWipe.coverTime(3)).toBeCloseTo(SplatWipe.coverTime() / 3, 1e-9)
			t.expect(SplatWipe.coverTime(0)).toBeCloseTo(SplatWipe.coverTime(), 1e-9)
			t.expect(SplatWipe.coverTime(-1)).toBeCloseTo(SplatWipe.coverTime(), 1e-9)
			t.expect(SplatWipe.coverTime(1000)).toBeCloseTo(SplatWipe.coverTime() / SplatWipe.MaxSpeed, 1e-9)
		end)

		t.it("plays the match-entry wipes at spawnSpeed(): the SpawnSpeed attribute, else 2", function()
			local module = StarterPlayer.StarterPlayerScripts.Client.UI.SplatWipe
			local saved = module:GetAttribute("SpawnSpeed")
			local ok, err = pcall(function()
				t.expect(SplatWipe.SpawnSpeed).toBeCloseTo(2, 1e-9)
				module:SetAttribute("SpawnSpeed", nil)
				t.expect(SplatWipe.spawnSpeed()).toBeCloseTo(SplatWipe.SpawnSpeed, 1e-9)
				module:SetAttribute("SpawnSpeed", 1.5)
				t.expect(SplatWipe.spawnSpeed()).toBeCloseTo(1.5, 1e-9)
				module:SetAttribute("SpawnSpeed", 0)
				t.expect(SplatWipe.spawnSpeed()).toBeCloseTo(SplatWipe.SpawnSpeed, 1e-9)
			end)
			module:SetAttribute("SpawnSpeed", saved)
			if not ok then
				error(err, 0)
			end
		end)

		t.it("runs the whole wipe faster: covered sooner, Hold still real seconds, cleared in a fraction of the time", function()
			local authored = template()
			if authored == nil then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local cover = SplatWipe.coverTime(2)
			local fast = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12, Speed = 2 })
			fast:StepAt(cover - 0.02)
			t.expect(fast:IsCovered()).toBe(false)
			fast:StepAt(cover + 1e-6)
			t.expect(fast:IsCovered()).toBe(true)
			fast:Release(0)
			fast:StepAt(cover + 0.1)
			t.expect(fast:GetDiameter()).toBe(0) -- still holding: Hold is real seconds at any Speed
			fast:StepAt(cover + 0.13)
			t.expect(fast:GetPhase()).toBe("Clearing")
			-- the blast at twice the pace: done within half of Reveal's real time
			fast:StepAt(cover + 0.12 + InkSplat.scaled(SplatWipe.Reveal) / 2 + 0.01)
			t.expect(fast:IsDone()).toBe(true)
			-- the same moment at Speed 1 is still landing
			local plain = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
			plain:StepAt(cover + 1e-6)
			t.expect(plain:IsCovered()).toBe(false)
			plain:Cancel()
			-- Skip stays in seconds of the wipe at Speed 1: Skip = coverTime() starts covered at any Speed
			local skipped = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Speed = 3, Skip = SplatWipe.coverTime() })
			t.expect(skipped:IsCovered()).toBe(true)
			t.expect(skipped:GetPhase()).toBe("Covered")
			skipped:Cancel()
			host:Destroy()
		end)
	end)
end
