--!strict
-- UIKit/GooWipe (2026-10-07, user request: the respawn transition of their reference video): the wipe's timing (the
-- glow dot while covered, the reveal that speeds up until the hole is past the corners), the driver on a detached
-- copy of the live InkSplatterScreen (the player's ink, the splats hidden then restored) and RespawnFlow's
-- CoverLead option (the instant cover starts just before the timer's respawn).
-- (2026-10-08, user request: "Make the respawn transition tween smoother too") The ink closes in from the edges
-- (closeDiameter) before it counts as covered, the dot swells from rest, and the hole opens from rest ever faster.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local GooWipe = require(StarterPlayer.StarterPlayerScripts.Client.UI.GooWipe)
local RespawnFlow = require(Controllers.UIController.MatchHud.RespawnFlow)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local LIME = Color3.fromRGB(178, 240, 44)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

return function(t: TestKit.Context)
	t.describe("GooWipe timing", function()
		t.it("covers with a small glow dot that swells a little while the respawn is awaited", function()
			t.expect(GooWipe.coverDiameter(0)).toBeCloseTo(GooWipe.StartDiameter, 1e-9)
			t.expect(GooWipe.coverDiameter(GooWipe.WaitGrow / 2)).toBeGreaterThan(GooWipe.StartDiameter)
			t.expect(GooWipe.coverDiameter(GooWipe.WaitGrow)).toBeCloseTo(GooWipe.WaitDiameter, 1e-9)
			t.expect(GooWipe.coverDiameter(5)).toBeCloseTo(GooWipe.WaitDiameter, 1e-9)
		end)

		t.it("(2026-10-08) closes in from past the corners onto the dot, easing to a stop; the dot swells from rest", function()
			local from = GooWipe.clearDiameter(1920, 1080)
			t.expect(GooWipe.closeDiameter(0, from)).toBeCloseTo(from, 1e-9)
			t.expect(GooWipe.closeDiameter(GooWipe.Close, from)).toBeCloseTo(GooWipe.StartDiameter, 1e-9)
			t.expect(GooWipe.Close >= 0.15 and GooWipe.Close <= 0.4).toBe(true)
			local previous, previousStep = from, math.huge
			for i = 1, 20 do
				local value = GooWipe.closeDiameter(GooWipe.Close * i / 20, from)
				t.expect(value < previous + 1e-12).toBe(true)
				t.expect(previous - value <= previousStep + 1e-9).toBe(true) -- it slows down onto the dot
				previousStep = previous - value
				previous = value
			end
			t.expect(previousStep < 0.002).toBe(true) -- (no jolt at the dot)
			-- the swell starts from rest where the close stopped
			t.expect(GooWipe.coverDiameter(0.01) - GooWipe.StartDiameter < 0.0002).toBe(true)
			-- the timer's cover starts the close earlier, so the cover is complete as before
			t.expect(GooWipe.CoverLead).toBeCloseTo(0.2 + GooWipe.Close, 1e-9)
		end)

		t.it("opens from rest, ever faster, and ends with the hole past the screen's corners", function()
			local to = GooWipe.clearDiameter(1920, 1080)
			t.expect(GooWipe.revealDiameter(0, 0.06, to)).toBeCloseTo(0.06, 1e-9)
			t.expect(GooWipe.revealDiameter(1, 0.06, to)).toBeCloseTo(to, 1e-9)
			-- (2026-10-08) no jump to full speed: the first twentieth barely moves
			t.expect(GooWipe.revealDiameter(0.05, 0.06, to) - 0.06 < 0.005).toBe(true)
			local previous, previousStep = 0.06, 0
			for i = 1, 20 do
				local value = GooWipe.revealDiameter(i / 20, 0.06, to)
				t.expect(value > previous).toBe(true)
				t.expect(value - previous >= previousStep - 1e-9).toBe(true) -- it speeds up all the way
				previousStep = value - previous
				previous = value
			end
			-- the reference video: about a third of the screen wide halfway through
			local half = GooWipe.revealDiameter(0.5, 0.06, to)
			t.expect(half > 0.28 and half < 0.45).toBe(true)
			-- cleared: the hole's narrowest radius (soft edge included) reaches past the corners
			for _, size in { Vector2.new(1920, 1080), Vector2.new(2532, 1170), Vector2.new(1024, 768) } do
				local diameter = GooWipe.clearDiameter(size.X, size.Y)
				local picture = diameter * size.X / GooWipe.HoleRadius
				local narrowest = picture / 2 * (GooWipe.HoleRadius * GooWipe.MinFactor - GooWipe.Edge)
				t.expect(narrowest >= size.Magnitude / 2).toBe(true)
			end
		end)
	end)

	t.describe("GooWipe on the InkSplatterScreen", function()
		t.it("closes in the player's ink, hides the splats, opens after the release and restores the screen", function()
			local authored = template()
			t.expect(authored).never.toBeNil()
			t.expect(GooWipe.Supports(authored)).toBe(true)
			if authored == nil then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local root = gui:FindFirstChild("Screen") :: Frame
			local wipe = root:FindFirstChild("GooWipe") :: Frame
			local hole = wipe:FindFirstChild("Hole") :: ImageLabel
			local splat = root:FindFirstChild("Splat1") :: ImageLabel
			t.expect(wipe.Visible).toBe(false)
			t.expect(wipe.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
			local handle = GooWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
			-- (2026-10-08) the ink closes in first: covered only once it has
			t.expect(handle:IsCovered()).toBe(false)
			t.expect(handle:GetPhase()).toBe("Closing")
			t.expect(handle:GetDiameter() > 1).toBe(true) -- open past the corners
			handle:StepAt(GooWipe.Close / 2)
			t.expect(handle:IsCovered()).toBe(false)
			t.expect(handle:GetDiameter() > GooWipe.StartDiameter and handle:GetDiameter() < 1).toBe(true)
			local covered = 0
			handle.Covered:Connect(function()
				covered += 1
			end)
			handle:StepAt(GooWipe.Close)
			t.expect(handle:IsCovered()).toBe(true)
			t.expect(covered).toBe(1)
			t.expect(handle:GetPhase()).toBe("Covered")
			t.expect(handle:GetDiameter()).toBeCloseTo(GooWipe.StartDiameter, 1e-9)
			t.expect(gui.Enabled).toBe(true)
			t.expect(wipe.Visible).toBe(true)
			t.expect(splat.Visible).toBe(false)
			t.expect(hole.ImageColor3).toBe(LIME)
			t.expect((wipe:FindFirstChild("GooPanelTop") :: Frame).BackgroundColor3).toBe(LIME)
			local glowColor = (wipe:FindFirstChild("Glow") :: ImageLabel).ImageColor3
			t.expect(glowColor.R > 0.8 and glowColor.G > 0.8 and glowColor.B > 0.8).toBe(true) -- near white
			-- waiting for the respawn: still covered, the dot a little bigger
			local wait = GooWipe.Close + 0.3
			handle:StepAt(wait)
			t.expect(handle:IsDone()).toBe(false)
			t.expect(handle:GetDiameter()).toBeCloseTo(GooWipe.coverDiameter(0.3), 1e-9)
			-- released: the hole opens, then the wipe is done and the screen is as authored
			handle:Release(wait)
			t.expect(handle:GetPhase()).toBe("Clearing")
			local before = handle:GetDiameter()
			handle:StepAt(wait + GooWipe.Reveal / 2)
			t.expect(handle:GetDiameter()).toBeGreaterThan(before)
			handle:StepAt(wait + GooWipe.Reveal + 0.01)
			t.expect(handle:IsDone()).toBe(true)
			t.expect(wipe.Visible).toBe(false)
			t.expect(splat.Visible).toBe(true)
			t.expect(gui.Enabled).toBe(false)
			host:Destroy()
		end)

		t.it("holds the cover for Hold even when released at once; no screen: done at once", function()
			local authored = template()
			if authored == nil then
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local handle = GooWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
			handle:Release(0)
			handle:StepAt(GooWipe.Close + 0.05)
			t.expect(handle:IsCovered()).toBe(true) -- (2026-10-08) the close runs, then Hold counts
			t.expect(handle:GetDiameter()).toBeCloseTo(GooWipe.coverDiameter(0.05), 1e-9) -- still the dot
			handle:Cancel()
			t.expect(handle:IsDone()).toBe(true)
			host:Destroy()
			local missing = GooWipe.Play({ Color = LIME, Manual = true, Sound = false })
			t.expect(missing:IsCovered()).toBe(true)
			t.expect(missing:IsDone()).toBe(true)
			t.expect(GooWipe.Supports(nil)).toBe(false)
		end)
	end)

	t.describe("RespawnFlow CoverLead", function()
		t.it("starts the timer cover CoverLead seconds before the respawn (the option, else the splatter's)", function()
			local function flow(lead: number?): RespawnFlow.RespawnFlow
				return RespawnFlow.new({
					Play = nil,
					OnSwap = function() end,
					CoverLead = if lead ~= nil then function(): number
						return lead
					end else nil,
				})
			end
			local respawnAt = 100
			local function stepAt(f: RespawnFlow.RespawnFlow, serverNow: number)
				f:Step({ Now = serverNow, ServerNow = serverNow, Alive = false, RespawnAt = respawnAt, LivePhase = true, CharacterReady = false })
			end
			local goo = flow(GooWipe.CoverLead)
			goo:Died(95, true)
			stepAt(goo, respawnAt - RespawnFlow.CoverLead + 0.01)
			t.expect(goo:GetPhase()).toBe("Dead") -- the splatter's lead is too early for the instant wipe
			stepAt(goo, respawnAt - GooWipe.CoverLead + 0.01)
			t.expect(goo:GetPhase() ~= "Dead").toBe(true)
			local splatter = flow(nil)
			splatter:Died(95, true)
			stepAt(splatter, respawnAt - RespawnFlow.CoverLead + 0.01)
			t.expect(splatter:GetPhase() ~= "Dead").toBe(true)
		end)
	end)
end
