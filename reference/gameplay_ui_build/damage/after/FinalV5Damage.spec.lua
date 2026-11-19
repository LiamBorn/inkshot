--!strict
-- Hud/FinalV5Damage - the FinalV5 damage numbers (2026-11-18; reference/gameplay_ui_build/CONTRACT.md piece D, record
-- reference/gameplay_ui_build/damage/CHANGES.md; plan reference/gameplay_ui_plan/PLAN.md round 3 point 3, M20, D26-D28):
-- CombatTextScreen's "Video" look, run on DETACHED, script-free copies of the CombatTextScreen template (the place is only
-- read) with a fake GameplayHUDScreen beside it, the way UiScreens puts both in PlayerGui: its Version alone decides the
-- look (FinalV5 = Video, FinalV4 = Pop). One running total per enemy in Luckiest Guy, coloured by the latest hit (body
-- pink, headshot cream -> yellow), the x1.25 pop with its white flash, the settle to x0.65 while the colour deepens, the
-- 1.5 s hold + 0.2 s fade, the splat pinned in its hit colour (no red), the 0.06 s merge window, the world size and the
-- digits' bottom-left corner on the Pop spot; and "Pop" unchanged beside FinalV4 (the rollback).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CombatTextScreen = require(Controllers.UIController.MatchHud.Screens.CombatTextScreen) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local LUCKIEST = "rbxasset://fonts/families/LuckiestGuy.json"
local POP_PAD = 6 -- CombatTextScreen's POP_PAD: px at TextSize 100 either side of the digits

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- a detached copy of the CombatTextScreen template in a host folder with a GameplayHUDScreen of `version` beside it (none
-- when nil), like UiScreens' copies in PlayerGui
local function screenBeside(version: string?): (any, GuiObject?, Instance)
	local host = Instance.new("Folder")
	local source = template("CombatTextScreen")
	if source == nil then
		return nil, nil, host
	end
	local gui = ScreenCloner.CloneScreen(source, host)
	if version ~= nil then
		local hud = Instance.new("ScreenGui")
		hud.Name = "GameplayHUDScreen"
		hud:SetAttribute("Version", version)
		hud.Parent = host
	end
	local holder = gui:FindFirstChild("DamageNumbers", true)
	if holder == nil or not holder:IsA("GuiObject") then
		return nil, nil, host
	end
	return CombatTextScreen.new(gui), holder, host
end

-- a point straight ahead of the camera: on screen
local function ahead(): Vector3
	local camera = Workspace.CurrentCamera
	return camera.CFrame.Position + camera.CFrame.LookVector * 30
end

local function frameAt(now: number): any
	return { Dt = 1 / 60, Now = now, Camera = Workspace.CurrentCamera }
end

-- the plan's Quad Out
local function quadOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v
end

-- colours within `tolerance` / 255 per channel
local function near(a: Color3, b: Color3, tolerance: number?): boolean
	local e = (tolerance or 1.5) / 255
	return math.abs(a.R - b.R) <= e and math.abs(a.G - b.G) <= e and math.abs(a.B - b.B) <= e
end

-- a Video number's parts (the frame "Number<index>": its fill label + gradient, its outline label + stroke, its UIScale)
local function partsOf(holder: GuiObject, index: number): (GuiObject, TextLabel, UIGradient, TextLabel, UIStroke, UIScale)
	local frame = holder:FindFirstChild("Number" .. index) :: GuiObject
	local text = frame:FindFirstChild("Text") :: TextLabel
	local outline = frame:FindFirstChild("Outline") :: TextLabel
	return frame,
		text,
		text:FindFirstChildOfClass("UIGradient") :: UIGradient,
		outline,
		outline:FindFirstChildOfClass("UIStroke") :: UIStroke,
		frame:FindFirstChild("HudPop") :: UIScale
end

-- the digits' bottom-left corner on screen (viewport px), from the frame's spot, size and UIScale
local function cornerOf(holder: GuiObject, frame: GuiObject, scale: number): Vector2
	local video = CombatTextScreen.Video
	local centre = Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset) + holder.AbsolutePosition
		+ CombatTextScreen.guiInset()
	return centre - Vector2.new(frame.Size.X.Offset / 2 - POP_PAD, -(video.DigitBottom - 0.5) * 100) * scale
end

return function(t: TestKit.Context)
	t.describe("FinalV5Damage", function()
		-- a failed expectation ends a test before its own reset: reset after each one
		t.afterEach(function()
			UiFx.ResetConfiguration()
		end)

		t.it("the switch: Video by itself beside the FinalV5 HUD (nothing to set); Pop beside FinalV4 or alone; Look 'Video' forces it; AutoVideo = false keeps Pop", function()
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			-- the template keeps Look "Pop" (the rollback) and does not block the automatic switch
			t.expect(holder:GetAttribute("Look")).toBe("Pop")
			t.expect(holder:GetAttribute("AutoVideo") ~= false).toBe(true)
			local view = screen:Inspect()
			t.expect(view.Look).toBe("Video")
			t.expect(view.HudVersion).toBe("FinalV5")
			t.expect(view.Stacked).toBe(false) -- one running total, never stacked
			t.expect(CombatTextScreen.VideoHuds.FinalV5).toBe(true)
			-- the rollback of the numbers alone: AutoVideo = false keeps Pop beside FinalV5
			holder:SetAttribute("AutoVideo", false)
			t.expect(screen:Inspect().Look).toBe("Pop")
			holder:SetAttribute("AutoVideo", nil)
			-- the older looks stay explicit
			holder:SetAttribute("Look", "Ink")
			t.expect(screen:Inspect().Look).toBe("Ink")
			holder:SetAttribute("Look", "Classic")
			t.expect(screen:Inspect().Look).toBe("Classic")
			holder:SetAttribute("Look", "Pop")
			-- the HUD swapped back to FinalV4 (rollback.lua): Pop again, read at the next hit
			local hud = host:FindFirstChild("GameplayHUDScreen") :: Instance
			hud:SetAttribute("Version", "FinalV4")
			t.expect(screen:Inspect().Look).toBe("Pop")
			t.expect(screen:Inspect().Stacked).toBe(true)
			-- Look "Video" forces it beside any HUD
			holder:SetAttribute("Look", "Video")
			t.expect(screen:Inspect().Look).toBe("Video")
			host:Destroy()
			-- alone (no HUD beside it: a spec's copy, a preview): Pop
			local alone, _, other = screenBeside(nil)
			t.expect(alone ~= nil and alone:Inspect().Look).toBe("Pop")
			other:Destroy()
		end)

		t.it("one running total per enemy in Luckiest Guy, written at once: upright, never stacked, no shards; another enemy its own", function()
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:VideoBody" })
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1.3) -- the new total at once (no count-up)
			t.expect(screen:Inspect().Numbers).toEqual({ "24:VideoBody" })
			screen:OnHit(7, 24, "Head", ahead(), false, false, 1.6)
			t.expect(screen:Inspect().Numbers).toEqual({ "48:VideoHead" })
			screen:OnHit(9, 12, "Body", nil, false, false, 1.65) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.66) -- blocked (spawn protection): nothing
			screen:OnHit(9, 0, "Body", nil, false, false, 1.67) -- no damage: nothing
			local view = screen:Inspect()
			t.expect(view.Hits).toBe(4)
			t.expect(view.Numbers).toEqual({ "48:VideoHead", "12:VideoBody" })
			t.expect(view.Shards).toBe(0)
			screen:Step(frameAt(1.7))
			local frame, text, _, outline, stroke = partsOf(holder, 1)
			t.expect(frame.Visible).toBe(true)
			t.expect(text.Text).toBe("48")
			t.expect(outline.Text).toBe("48")
			t.expect(text.FontFace.Family).toBe(LUCKIEST)
			t.expect(outline.FontFace.Family).toBe(LUCKIEST)
			t.expect(outline.TextTransparency).toBe(1) -- the outline is its stroke only
			t.expect(stroke.Transparency).toBe(0)
			t.expect(frame.Rotation).toBe(0) -- upright (no Pop.Tilt)
			-- its frame is the text's line box (TextSize 100) as wide as the digits
			t.expect(frame.Size.Y.Offset).toBe(100)
			t.expect(text.TextSize).toBe(100)
			t.expect(frame.Size.X.Offset > 2 * POP_PAD).toBe(true)
			-- the template, built in code at the first Video number (hidden)
			local template = holder:FindFirstChild("VideoHit")
			t.expect(template ~= nil and template:IsA("GuiObject") and not template.Visible).toBe(true)
			host:Destroy()
		end)

		t.it("the colour follows the latest hit: body pink, headshot cream -> yellow (fill, aged fill, lower-left edge, outline)", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local video = CombatTextScreen.Video
			-- the plan's colours (PLAN.md round 3; CONTRACT piece D)
			t.expect(video.Body.Light:ToHex()).toBe("ffdceb")
			t.expect(video.Body.Aged:ToHex()).toBe("f25a8a")
			t.expect(video.Body.Edge:ToHex()).toBe("d8336a")
			t.expect(video.Body.Outline:ToHex()).toBe("3a1519")
			t.expect(video.Head.Light:ToHex()).toBe("fff8e0")
			t.expect(video.Head.Aged:ToHex()).toBe("f7e07a")
			t.expect(video.Head.Edge:ToHex()).toBe("e8b83a")
			t.expect(video.Head.Outline:ToHex()).toBe("3a2a14")
			-- a body hit, settled: the aged pink fill to its deeper edge lower-left, the dark outline
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			screen:Step(frameAt(1.12)) -- the flash just over, the colour not aged yet: the light fill
			local _, _, fill, outline, stroke = partsOf(holder, 1)
			t.expect(near(fill.Color.Keypoints[1].Value, video.Body.Light, 2)).toBe(true)
			screen:Step(frameAt(1.6))
			local keys = fill.Color.Keypoints
			t.expect(fill.Rotation).toBe(135) -- from the top-right (light) to the lower-left (the edge)
			t.expect(#keys).toBe(3)
			t.expect(keys[1].Value:ToHex()).toBe("f25a8a")
			t.expect(keys[2].Time).toBeCloseTo(0.42, 1e-3)
			t.expect(keys[2].Value:ToHex()).toBe("f25a8a")
			t.expect(keys[3].Value:ToHex()).toBe("d8336a")
			t.expect(stroke.Color:ToHex()).toBe("3a1519")
			t.expect(outline.TextColor3:ToHex()).toBe("3a1519")
			local state = screen:Inspect().VideoNumbers[1]
			t.expect(state.Kind).toBe("Body")
			t.expect(state.Fill).toBe("f25a8a")
			t.expect(state.Edge).toBe("d8336a")
			t.expect(state.Outline).toBe("3a1519")
			-- a headshot: cream (after its flash), then yellow once aged; its own outline
			screen:OnHit(7, 24, "Head", ahead(), false, false, 2)
			screen:Step(frameAt(2.12))
			t.expect(screen:Inspect().Numbers).toEqual({ "36:VideoHead" })
			t.expect(near(fill.Color.Keypoints[1].Value, video.Head.Light, 2)).toBe(true)
			screen:Step(frameAt(2.6))
			keys = fill.Color.Keypoints
			t.expect(keys[1].Value:ToHex()).toBe("f7e07a")
			t.expect(keys[3].Value:ToHex()).toBe("e8b83a")
			t.expect(stroke.Color:ToHex()).toBe("3a2a14")
			-- the next body hit: pink again (the latest hit decides)
			screen:OnHit(7, 12, "Body", ahead(), false, false, 3)
			screen:Step(frameAt(3.6))
			t.expect(screen:Inspect().Numbers).toEqual({ "48:VideoBody" })
			t.expect(fill.Color.Keypoints[1].Value:ToHex()).toBe("f25a8a")
			t.expect(stroke.Color:ToHex()).toBe("3a1519")
			host:Destroy()
		end)

		t.it("a hit pops it x1 -> 1.25 in 0.03 s and back in 0.12 s (Quad Out) about its bottom-left corner; the fill white 0.05 s, back in 0.08 s", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local video = CombatTextScreen.Video
			t.expect(video.Peak).toBe(1.25)
			t.expect(video.PopUp).toBe(0.03)
			t.expect(video.PopBack).toBe(0.12)
			t.expect(video.White).toBe(0.05)
			t.expect(video.WhiteOut).toBe(0.08)
			local chest = ahead()
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest else nil
			end)
			screen:OnHit(7, 12, "Body", chest, false, false, 1)
			local function at(dt: number): any
				screen:Step(frameAt(1 + dt))
				return screen:Inspect().VideoNumbers[1]
			end
			local frame, _, fill, _, _, uiScale = partsOf(holder, 1)
			local s = at(0) -- the hit's frame: x1, all white
			t.expect(s.Scale).toBeCloseTo(1, 1e-3)
			t.expect(s.White).toBeCloseTo(1, 1e-3)
			t.expect(s.Fill).toBe("ffffff")
			t.expect(near(fill.Color.Keypoints[3].Value, video.Body.Edge:Lerp(Color3.new(1, 1, 1), video.EdgeFlash))).toBe(true)
			-- the spot: the digits' bottom-left corner just above the shoulder (whole px: within 0.5 px a side)
			local camera = Workspace.CurrentCamera
			local across = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z).Unit
			local pop = CombatTextScreen.Pop
			local p = camera:WorldToViewportPoint(chest + Vector3.new(0, CombatTextScreen.ShoulderLift + pop.ShoulderGap, 0) + across * pop.ShoulderIn)
			local spot = Vector2.new(p.X, p.Y)
			t.expect((cornerOf(holder, frame, uiScale.Scale) - spot).Magnitude < 0.75).toBe(true)
			s = at(0.015)
			t.expect(s.Scale).toBeCloseTo(1 + 0.25 * quadOut(0.5), 2e-3)
			s = at(0.03) -- the peak
			t.expect(s.Scale).toBeCloseTo(1.25, 2e-3)
			t.expect(s.White).toBeCloseTo(1, 1e-3)
			-- it grows up and right from that corner: the corner stays on the spot
			t.expect((cornerOf(holder, frame, uiScale.Scale) - spot).Magnitude < 0.75).toBe(true)
			s = at(0.09)
			t.expect(s.Scale).toBeCloseTo(1.25 - 0.25 * quadOut(0.5), 2e-3)
			t.expect(s.White).toBeCloseTo(1 - quadOut(0.5), 2e-3)
			s = at(0.13)
			t.expect(s.White).toBeCloseTo(0, 1e-3)
			s = at(0.15) -- back to x1 as the settle starts
			t.expect(s.Scale).toBeCloseTo(1, 2e-3)
			-- the next hit pops it again, from the settled size straight to its pop
			screen:OnHit(7, 12, "Body", chest, false, false, 2)
			screen:Step(frameAt(2))
			t.expect(screen:Inspect().VideoNumbers[1].Scale).toBeCloseTo(1, 2e-3)
			screen:Step(frameAt(2.03))
			s = screen:Inspect().VideoNumbers[1]
			t.expect(s.Scale).toBeCloseTo(1.25, 2e-3)
			t.expect(s.Text).toBe("24")
			-- reduced motion (the user's switch, if ever honoured): no pop or settle, the colours as ever
			UiFx.Configure({ ReducedMotion = true })
			screen:Step(frameAt(2.03))
			s = screen:Inspect().VideoNumbers[1]
			t.expect(s.Scale).toBeCloseTo(1, 1e-3)
			t.expect(s.White).toBeCloseTo(1, 1e-3)
			host:Destroy()
		end)

		t.it("no new hit: from +0.15 s it settles to x0.65 (0.25 s Quad Out) while the fill ages from +0.12 s (0.35 s Linear)", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local video = CombatTextScreen.Video
			t.expect(video.SettleAt).toBe(0.15)
			t.expect(video.Settle).toBe(0.25)
			t.expect(video.Small).toBe(0.65)
			t.expect(video.AgeAt).toBe(0.12)
			t.expect(video.Age).toBe(0.35)
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			local function at(dt: number): any
				screen:Step(frameAt(1 + dt))
				return screen:Inspect().VideoNumbers[1]
			end
			local s = at(0.12)
			t.expect(s.Age).toBeCloseTo(0, 1e-3)
			s = at(0.275)
			t.expect(s.Scale).toBeCloseTo(1 + (0.65 - 1) * quadOut(0.5), 2e-3)
			s = at(0.295) -- half aged: halfway from the light fill to the aged one
			t.expect(s.Age).toBeCloseTo(0.5, 2e-3)
			local _, _, fill = partsOf(holder, 1)
			t.expect(near(fill.Color.Keypoints[1].Value, video.Body.Light:Lerp(video.Body.Aged, 0.5))).toBe(true)
			s = at(0.4)
			t.expect(s.Scale).toBeCloseTo(0.65, 2e-3)
			s = at(0.47)
			t.expect(s.Age).toBeCloseTo(1, 1e-3)
			t.expect(s.Fill).toBe("f25a8a")
			s = at(1.2) -- small and deep until the next hit
			t.expect(s.Scale).toBeCloseTo(0.65, 1e-3)
			-- a new hit: x1 again at once, white, its colour fresh
			screen:OnHit(7, 12, "Body", ahead(), false, false, 2.3)
			screen:Step(frameAt(2.3))
			s = screen:Inspect().VideoNumbers[1]
			t.expect(s.Scale).toBeCloseTo(1, 2e-3)
			t.expect(s.White).toBeCloseTo(1, 1e-3)
			t.expect(s.Age).toBeCloseTo(0, 1e-3)
			host:Destroy()
		end)

		t.it("it holds 1.5 s after the latest hit, then fades in 0.2 s (Quad Out); a hit while it fades adds on", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local video = CombatTextScreen.Video
			t.expect(video.Hold).toBe(1.5)
			t.expect(video.Fade).toBe(0.2)
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			local frame, text, _, _, stroke = partsOf(holder, 1)
			screen:Step(frameAt(2.49)) -- still held
			t.expect(text.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(stroke.Transparency).toBeCloseTo(0, 1e-3)
			local y = frame.Position.Y.Offset
			screen:Step(frameAt(2.6)) -- halfway through the fade: Quad Out
			local alpha = 1 - quadOut(0.5)
			t.expect(text.TextTransparency).toBeCloseTo(1 - alpha, 0.01)
			t.expect(stroke.Transparency).toBeCloseTo(1 - alpha, 0.01)
			t.expect(frame.Position.Y.Offset).toBeCloseTo(y, 0.01) -- no rise
			t.expect(screen:Inspect().ActiveNumbers).toBe(1)
			screen:Step(frameAt(2.71))
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			t.expect(frame.Visible).toBe(false)
			-- a hit while it fades: the same running total, back in full
			screen:OnHit(8, 12, "Body", ahead(), false, false, 5)
			screen:Step(frameAt(6.55))
			screen:OnHit(8, 12, "Body", ahead(), false, false, 6.56)
			t.expect(screen:Inspect().Numbers).toEqual({ "24:VideoBody" })
			screen:Step(frameAt(6.6))
			t.expect(screen:Inspect().VideoNumbers[1].Alpha).toBeCloseTo(1, 1e-3)
			-- gone, the next hit starts over
			screen:Step(frameAt(6.56 + 1.71))
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			screen:OnHit(8, 30, "Body", ahead(), false, false, 9)
			t.expect(screen:Inspect().Numbers).toEqual({ "30:VideoBody" })
			host:Destroy()
		end)

		t.it("a splat pins it where the enemy fell and keeps its hit colour (no red); the enemy's next life gets a new number", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			local camera = Workspace.CurrentCamera
			local chest = ahead()
			local other = ahead() + camera.CFrame.RightVector * 6
			screen:SetLocate(function(id: number): Vector3?
				return if id == 7 then chest elseif id == 9 then other else nil
			end)
			screen:OnHit(7, 12, "Body", chest, false, false, 1)
			screen:Step(frameAt(1.05))
			-- (the frame's centre moves as it pops and settles; its digits' bottom-left corner is the spot)
			local frame, _, _, _, _, uiScale = partsOf(holder, 1)
			local x0 = cornerOf(holder, frame, uiScale.Scale).X
			chest = chest + camera.CFrame.RightVector * 2 -- the enemy moves: its number follows
			screen:Step(frameAt(1.1))
			t.expect(cornerOf(holder, frame, uiScale.Scale).X > x0 + 5).toBe(true)
			screen:OnHit(7, 24, "Head", chest, false, true, 1.2) -- the splat, a headshot
			screen:Step(frameAt(1.25))
			local before = cornerOf(holder, frame, uiScale.Scale)
			chest = chest + camera.CFrame.RightVector * 40 -- the puppet flies off / respawns
			screen:Step(frameAt(1.3))
			t.expect(frame.Visible).toBe(true)
			t.expect((cornerOf(holder, frame, uiScale.Scale) - before).Magnitude < 1.5).toBe(true) -- (whole px either time)
			-- its hit colour, aged: yellow (Pop's red is gone)
			screen:Step(frameAt(1.9))
			local state = screen:Inspect().VideoNumbers[1]
			t.expect(screen:Inspect().Numbers).toEqual({ "36:VideoHead" })
			t.expect(state.Killed).toBe(true)
			t.expect(state.Pinned).toBe(true)
			t.expect(state.Kind).toBe("Head")
			t.expect(state.Fill).toBe("f7e07a")
			t.expect(state.Outline).toBe("3a2a14")
			-- the enemy's next life: a new number (the pinned one stays)
			screen:OnHit(7, 12, "Body", chest, false, false, 1.95)
			t.expect(screen:Inspect().Numbers).toEqual({ "36:VideoHead", "12:VideoBody" })
			-- the pinned one holds 1.5 s after the splat, then fades like any other
			screen:Step(frameAt(1.2 + 1.5 - 0.01))
			t.expect(frame.Visible).toBe(true)
			screen:Step(frameAt(1.2 + 1.7 + 0.01))
			t.expect(frame.Visible).toBe(false)
			-- a body splat stays pink
			screen:OnHit(9, 200, "Body", other, false, true, 5)
			screen:Step(frameAt(5.6))
			local list = screen:Inspect().VideoNumbers
			local found = nil
			for _, item in list do
				if item.Total == 200 then
					found = item
				end
			end
			t.expect(found ~= nil).toBe(true)
			if found ~= nil then
				t.expect(found.Kind).toBe("Body")
				t.expect(found.Fill).toBe("f25a8a")
				t.expect(found.Pinned).toBe(true)
			end
			host:Destroy()
		end)

		t.it("hits within 0.06 s (a shotgun's pellets) are one hit: one pop from the first pellet, cream if any pellet was a headshot", function()
			UiFx.Configure({ ReducedMotion = false })
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			t.expect(CombatTextScreen.Pop.MergeWindow).toBe(0.06)
			for i = 1, 5 do
				screen:OnHit(7, 8, if i == 2 then "Head" else "Body", ahead(), false, false, 1 + (i - 1) * 0.01)
			end
			t.expect(screen:Inspect().Numbers).toEqual({ "40:VideoHead" })
			screen:Step(frameAt(1.06)) -- 0.06 s after the first pellet (0.02 s after the last)
			local s = screen:Inspect().VideoNumbers[1]
			t.expect(s.Scale).toBeCloseTo(1.25 - 0.25 * quadOut((0.06 - 0.03) / 0.12), 2e-3)
			t.expect(s.Kind).toBe("Head")
			-- the next blast, out of the window: a new pop, its own colour
			for i = 1, 3 do
				screen:OnHit(7, 8, "Body", ahead(), false, false, 1.5 + (i - 1) * 0.01)
			end
			screen:Step(frameAt(1.53))
			s = screen:Inspect().VideoNumbers[1]
			t.expect(s.Total).toBe(64)
			t.expect(s.Kind).toBe("Body")
			t.expect(s.Scale).toBeCloseTo(1.25, 2e-3)
			host:Destroy()
		end)

		t.it("sized in the world like Pop: LuckiestGuy digits 1.5 studs tall within 30..74 px at 1080p, the digits' bottom-left corner on the Pop spot", function()
			UiFx.Configure({ ReducedMotion = false })
			local camera = Workspace.CurrentCamera
			local view = camera.ViewportSize
			if view.X < 200 or view.Y < 200 then
				t.fail("Studio isn't drawing (camera viewport " .. tostring(view) .. ")")
				return
			end
			-- (2026-11-10 note) a level camera: the Edit camera may look straight down
			local saved = camera.CFrame
			local look = saved.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
			camera.CFrame = CFrame.lookAt(saved.Position, saved.Position + flat)
			local screen, holder, host = screenBeside("FinalV5")
			local ok, err = pcall(function()
				if screen == nil or holder == nil then
					error("no CombatTextScreen template", 0)
				end
				local pop, video = CombatTextScreen.Pop, CombatTextScreen.Video
				t.expect(pop.DigitStuds).toBe(1.5)
				t.expect(pop.MinDigit).toBe(30)
				t.expect(pop.MaxDigit).toBe(74)
				t.expect(video.DigitRatio).toBeCloseTo(0.73, 1e-3) -- LuckiestGuy, measured (FredokaOne's is 0.63)
				t.expect(pop.Place).toBe("Shoulder") -- the live Pop spot (the user's 11-07 pick)
				local eye = camera.CFrame.Position
				local across = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z).Unit
				local chests = {
					eye + flat * 15 - Vector3.new(0, 2, 0), -- close: MaxDigit
					eye + flat * 35 - Vector3.new(0, 2, 0), -- mid: world-sized
					eye + flat * 90 - Vector3.new(0, 2, 0), -- far: MinDigit
				}
				screen:SetLocate(function(id: number): Vector3?
					return chests[id]
				end)
				for id = 1, 3 do
					screen:OnHit(id, 100 + id, "Body", chests[id], false, false, 1)
				end
				screen:Step(frameAt(1.6)) -- settled
				local list = screen:Inspect().VideoNumbers
				t.expect(#list).toBe(3)
				local k = math.max((holder.Parent :: GuiObject).AbsoluteSize.Y, 1) / 1080
				local digits = {}
				for id = 1, 3 do
					local anchor = chests[id] + Vector3.new(0, CombatTextScreen.ShoulderLift + pop.ShoulderGap, 0) + across * pop.ShoulderIn
					local p = camera:WorldToViewportPoint(anchor)
					local perStud = view.Y / (2 * p.Z * math.tan(math.rad(camera.FieldOfView) / 2))
					local digit = math.clamp(pop.DigitStuds * perStud, pop.MinDigit * k, pop.MaxDigit * k)
					t.expect(list[id].Digit).toBeCloseTo(digit / k, 0.06)
					digits[id] = list[id].Digit
					-- the UIScale: the digits' height through LuckiestGuy's ratio, settled to Small
					local frame, _, _, _, _, uiScale = partsOf(holder, id)
					t.expect(uiScale.Scale).toBeCloseTo(digit / video.DigitRatio / 100 * video.Small, 1e-3)
					-- the digits' bottom-left corner on the spot just above the shoulder (whole px: within 0.5 px a side)
					local corner = cornerOf(holder, frame, uiScale.Scale)
					t.expect((corner - Vector2.new(p.X, p.Y)).Magnitude < 0.75).toBe(true)
				end
				t.expect(digits[1]).toBeCloseTo(pop.MaxDigit, 0.06)
				t.expect(digits[3]).toBeCloseTo(pop.MinDigit, 0.06)
				t.expect(digits[2] < digits[1] and digits[2] > digits[3]).toBe(true)
				-- the outline scales with the number: StrokePerDigit of the digits' height
				local _, _, _, _, stroke = partsOf(holder, 2)
				t.expect(stroke.Thickness).toBeCloseTo(video.StrokePerDigit * video.DigitRatio * 100, 1e-3)
			end)
			camera.CFrame = saved
			host:Destroy()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("beside the FinalV4 HUD (the rollback) the Pop look is unchanged: FredokaOne, white / yellow / red, stacked, tilted; no VideoHit", function()
			local screen, holder, host = screenBeside("FinalV4")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			t.expect(screen:Inspect().Look).toBe("Pop")
			t.expect(screen:Inspect().Stacked).toBe(true)
			screen:OnHit(7, 35, "Body", ahead(), false, false, 1)
			screen:OnHit(7, 35, "Head", ahead(), false, false, 1.2)
			screen:Step(frameAt(1.21))
			local view = screen:Inspect()
			t.expect(view.Numbers).toEqual({ "35:PopWhite", "35:PopGold" })
			t.expect(#view.VideoNumbers).toBe(0)
			local frame = holder:FindFirstChild("Number1") :: GuiObject
			local label = frame:FindFirstChild("Text") :: TextLabel
			t.expect(label.FontFace.Family).toBe("rbxasset://fonts/families/FredokaOne.json")
			t.expect(frame.Rotation).toBe(CombatTextScreen.Pop.Tilt)
			screen:OnHit(7, 200, "Body", ahead(), false, true, 1.3)
			t.expect(table.find(screen:Inspect().Numbers, "200:PopRed")).never.toBeNil()
			t.expect(holder:FindFirstChild("VideoHit")).toBeNil()
			host:Destroy()
		end)

		t.it("Destroy takes the VideoHit template and its copies away", function()
			local screen, holder, host = screenBeside("FinalV5")
			if screen == nil or holder == nil then
				t.fail("no CombatTextScreen template")
				host:Destroy()
				return
			end
			screen:OnHit(7, 12, "Body", ahead(), false, false, 1)
			screen:Step(frameAt(1.01))
			t.expect(holder:FindFirstChild("VideoHit") ~= nil).toBe(true)
			t.expect(holder:FindFirstChild("Number1") ~= nil).toBe(true)
			screen:Destroy()
			task.wait() -- Destroying handlers run deferred
			t.expect(holder:FindFirstChild("VideoHit")).toBeNil()
			t.expect(holder:FindFirstChild("Number1")).toBeNil()
			host:Destroy()
		end)
	end)
end
