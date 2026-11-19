--!strict
-- Hud/HudPolish (Figma "Gameplay Polishing", user request 2026-10-06): the kill feats (Models/KillFeats), the
-- banner / final countdown / time call-outs / notification pill (Screens/HudCallouts), the designer's damage
-- arrow (Screens/DamageArcs Indicator), the map card and the touch places (Screens/GameplayScreen) and the
-- enemies' health bars (Screens/EnemyBars), on DETACHED, script-free copies of the designer's GameplayHUDScreen
-- (the place is only read; the bars' anchors are parts in a temporary Workspace folder).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local DamageArcModel = require(MatchHudFolder.Models.DamageArcModel)
local DamageArcs = require(MatchHudFolder.Screens.DamageArcs)
local EnemyBars = require(MatchHudFolder.Screens.EnemyBars)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local HitInk = require(MatchHudFolder.Screens.GameplayScreen.HitInk) -- (2026-10-16, GameplayHUDNew D26)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local HudCallouts = require(MatchHudFolder.Screens.HudCallouts)
local KillFeats = require(MatchHudFolder.Models.KillFeats)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local MinimapView = require(Controllers.MapController.MinimapView)
local MapProjection = require(Controllers.MapController.MapProjection)

local ATTR = Keys.CombatantAttributes
local MAGENTA = Color3.fromHex("#e02cd8")

local function hudCopy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(source, host)
end

local function kill(killer: number?, victim: number): KillFeats.Event
	return { VictimId = victim, KillerId = killer }
end

local function texts(lines: { KillFeats.Line }): { string }
	local out = {}
	for _, line in lines do
		table.insert(out, line.Text)
	end
	return out
end

local function state(overrides: { [string]: any }?): HudCallouts.State
	local base: { [string]: any } = {
		Visible = true,
		Remaining = 100,
		Live = true,
		Overtime = false,
		SpecialReady = false,
		SpecialKey = "F",
	}
	for key, value in overrides or {} do
		base[key] = value
	end
	return base :: any
end

-- 4 v 4: the viewer is id 1 (team 1); ids 2, 4, 6, 8 are the enemies.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 8 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.State, CharacterState.Id.KidGround)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	return store
end

return function(t: TestKit.Context)
	t.describe("KillFeats", function()
		t.it("names chains of splats within the window: Double, Triple, Quad, then Multi Splat", function()
			local feats = KillFeats.new()
			t.expect(texts(feats:OnElimination(kill(3, 9), 1, 0))).toEqual({}) -- someone else's first splat
			t.expect(texts(feats:OnElimination(kill(1, 2), 1, 1))).toEqual({})
			t.expect(texts(feats:OnElimination(kill(1, 4), 1, 3))).toEqual({ "Double Splat" })
			t.expect(texts(feats:OnElimination(kill(1, 6), 1, 7))).toEqual({ "Triple Splat" }) -- 4 s later
			t.expect(texts(feats:OnElimination(kill(1, 8), 1, 8))).toEqual({ "Quad Splat" })
			t.expect(texts(feats:OnElimination(kill(1, 10), 1, 9))[1]).toBe("Multi Splat")
			-- past the window the chain starts over
			t.expect(texts(feats:OnElimination(kill(1, 2), 1, 9 + KillFeats.ChainWindow + 0.1))).toEqual({})
			t.expect(feats:OnElimination(kill(1, 4), 1, 15)[1].Kind).toBe("Chain")
		end)

		t.it("ends the chain and the streak when the viewer is splatted; revenge once on that splatter", function()
			local feats = KillFeats.new()
			feats:OnElimination(kill(1, 2), 1, 0)
			feats:OnElimination(kill(4, 1), 1, 1) -- 4 splats the viewer
			t.expect(feats:Streak(1)).toBe(0)
			t.expect(texts(feats:OnElimination(kill(1, 6), 1, 2))).toEqual({}) -- no Double after a death
			t.expect(texts(feats:OnElimination(kill(1, 4), 1, 20))).toEqual({ "Revenge" })
			t.expect(texts(feats:OnElimination(kill(1, 4), 1, 40))).toEqual({}) -- once
			-- a splat nobody caused (the sea) gives no revenge target
			feats:OnElimination(kill(nil, 1), 1, 50)
			t.expect(texts(feats:OnElimination(kill(1, 4), 1, 60))).toEqual({})
		end)

		t.it("calls a Shutdown on a streak of 3+, the viewer's streaks every 5, and the match's First Splat", function()
			local feats = KillFeats.new()
			t.expect(texts(feats:OnElimination(kill(1, 2), 1, 0))).toEqual({ "First Splat" })
			for index = 1, 3 do
				feats:OnElimination(kill(4, 100 + index), 1, index * 10) -- 4 is on a streak of 3
			end
			t.expect(feats:Streak(4)).toBe(3)
			t.expect(texts(feats:OnElimination(kill(1, 4), 1, 50))).toEqual({ "Shutdown" })
			t.expect(feats:Streak(4)).toBe(0)
			feats:OnElimination(kill(1, 6), 1, 60)
			feats:OnElimination(kill(1, 8), 1, 70)
			t.expect(texts(feats:OnElimination(kill(1, 10), 1, 80))).toEqual({ "Splat Streak x5" })
			-- a new match: the next splat is a first again
			feats:Reset()
			t.expect(texts(feats:OnElimination(kill(1, 2), 1, 0))).toEqual({ "First Splat" })
		end)

		t.it("lists the feats of one splat most important first", function()
			local feats = KillFeats.new()
			feats:OnElimination(kill(2, 7), 1, 0)
			feats:OnElimination(kill(2, 9), 1, 1)
			feats:OnElimination(kill(2, 1), 1, 2) -- 2: three in a row, the last one the viewer
			feats:OnElimination(kill(1, 6), 1, 10)
			t.expect(texts(feats:OnElimination(kill(1, 2), 1, 11))).toEqual({ "Double Splat", "Shutdown", "Revenge" })
		end)
	end)

	t.describe("HudCallouts", function()
		t.it("counts the last ten seconds down in the ring, green, red from 3, gone at 0 or in overtime", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root)
			t.expect(callouts ~= nil).toBe(true)
			if callouts == nil then
				return
			end
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			local ring = countdown:FindFirstChild("Ring") :: ImageLabel
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state({ Remaining = 10.4 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(countdown.Visible).toBe(false)
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ Remaining = 9.6 }))
			local seen = callouts:Inspect()
			t.expect(seen.Countdown).toBe("10")
			t.expect(seen.CountdownRed).toBe(false)
			t.expect(ring.ImageColor3).toBe(Color3.new(1, 1, 1))
			callouts:Step({ Now = 8, Dt = 1 / 60 }, state({ Remaining = 3.5 }))
			t.expect(callouts:Inspect().CountdownRed).toBe(false)
			callouts:Step({ Now = 9, Dt = 1 / 60 }, state({ Remaining = 2.9 }))
			local red = callouts:Inspect()
			t.expect(red.Countdown).toBe("3")
			t.expect(red.CountdownRed).toBe(true)
			t.expect(ring.ImageColor3 ~= Color3.new(1, 1, 1)).toBe(true)
			callouts:Step({ Now = 10, Dt = 1 / 60 }, state({ Remaining = 0.2 }))
			t.expect(callouts:Inspect().Countdown).toBe("1")
			callouts:Step({ Now = 11, Dt = 1 / 60 }, state({ Remaining = 0 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			callouts:Step({ Now = 12, Dt = 1 / 60 }, state({ Remaining = 5, Overtime = true }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			callouts:Step({ Now = 13, Dt = 1 / 60 }, state({ Remaining = 5, Live = false }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			-- hidden with the HUD (the map, a menu)
			callouts:Step({ Now = 14, Dt = 1 / 60 }, state({ Remaining = 5, Visible = false }))
			t.expect(countdown.Visible).toBe(false)
			t.expect(HudCallouts.countdownValue(10)).toBe(10)
			t.expect(HudCallouts.countdownValue(9.0)).toBe(9)
			t.expect(HudCallouts.countdownValue(10.01)).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)

		t.it("calls out 1 minute and 30 seconds left once each as the clock crosses them", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state({ Remaining = 60.2 }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			callouts:Step({ Now = 1.5, Dt = 1 / 60 }, state({ Remaining = 59.7 }))
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			-- the server's OneMinuteLeft right after: not twice
			callouts:TimeCallout(60, 1.6)
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ Remaining = 59.2 }))
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			callouts:Step({ Now = 6, Dt = 1 / 60 }, state({ Remaining = 55 }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			local label = (root:FindFirstChild("Callout") :: Instance):FindFirstChild("Label") :: Instance
			callouts:Step({ Now = 30, Dt = 1 / 60 }, state({ Remaining = 30.1 }))
			callouts:Step({ Now = 30.3, Dt = 1 / 60 }, state({ Remaining = 29.8 }))
			t.expect(callouts:Inspect().Callout).toBe("30 Seconds Left!")
			local text = label:FindFirstChild("Text") :: TextLabel
			t.expect(text.Text).toBe("30 Seconds Left!")
			-- slides in from the right, then sits where the designer put it
			local callout = root:FindFirstChild("Callout") :: GuiObject
			callouts:Step({ Now = 31, Dt = 1 / 60 }, state({ Remaining = 29 }))
			local home = ((callout:GetAttribute("DX") :: number) + (callout:GetAttribute("DW") :: number) / 2) / 1920
			t.expect(math.abs(callout.Position.X.Scale - home) < 0.002).toBe(true)
			-- a round that starts under a mark (a late join) does not call it
			local late = HudCallouts.new(root) :: HudCallouts.HudCallouts
			late:Step({ Now = 1, Dt = 1 / 60 }, state({ Remaining = 25 }))
			t.expect(late:Inspect().Callout).toBeNil()
			-- overtime never
			local over = HudCallouts.new(root) :: HudCallouts.HudCallouts
			over:Step({ Now = 1, Dt = 1 / 60 }, state({ Remaining = 30.5, Overtime = true }))
			over:Step({ Now = 2, Dt = 1 / 60 }, state({ Remaining = 29.5, Overtime = true }))
			t.expect(over:Inspect().Callout).toBeNil()
			host:Destroy()
		end)

		t.it("prompts the ready special with the device's key, queues notes, fits the pill to the words", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local prompt = root:FindFirstChild("SpecialPrompt") :: GuiObject
			local pill = prompt:FindFirstChild("Pill") :: GuiObject
			local wide = pill.Size.X.Scale
			callouts:Step({ Now = 1, Dt = 1 / 60 }, state({ SpecialReady = true })) -- ready when first seen: no prompt
			t.expect(callouts:Inspect().Prompt).toBeNil()
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = false }))
			callouts:Notify("GO!", 2.1)
			callouts:Step({ Now = 2.2, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Prompt).toBe("GO!")
			t.expect(pill.Size.X.Scale < wide * 0.5).toBe(true) -- a short note: a short pill
			-- the special cuts in (after the note's minimum time)
			callouts:Step({ Now = 3.5, Dt = 1 / 60 }, state({ SpecialReady = true }))
			callouts:Step({ Now = 3.8, Dt = 1 / 60 }, state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBe("Special Ability! Press F")
			t.expect(math.abs(pill.Size.X.Scale - wide) < wide * 0.08).toBe(true) -- the designer's words: their pill
			-- used: it goes away
			callouts:Step({ Now = 4.5, Dt = 1 / 60 }, state({ SpecialReady = false }))
			callouts:Step({ Now = 5.2, Dt = 1 / 60 }, state({ SpecialReady = false })) -- (2026-10-11) the redesign's pill dries 0.64 s
			t.expect(callouts:Inspect().Prompt).toBeNil()
			-- touch: no key
			t.expect(HudCallouts.specialText("")).toBe("Special Ability Ready!")
			t.expect(HudCallouts.specialText("Y")).toBe("Special Ability! Press Y")
			host:Destroy()
		end)

		t.it("shows one feat at a time in the kill banner; a bigger chain takes over the one showing", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local banner = root:FindFirstChild("KillBanner") :: GuiObject
			callouts:Banner("Double Splat", "Chain", 1)
			callouts:Banner("Revenge", "Revenge", 1)
			callouts:Step({ Now = 1.05, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBe("Double Splat")
			t.expect(callouts:Inspect().BannerQueue).toEqual({ "Revenge" })
			callouts:Banner("Triple Splat", "Chain", 1.5)
			callouts:Step({ Now = 1.6, Dt = 1 / 60 }, state())
			t.expect(callouts:Inspect().Banner).toBe("Triple Splat")
			local title = (banner:FindFirstChild("Title") :: Instance):FindFirstChild("Text") :: TextLabel
			t.expect(title.Text).toBe("Triple Splat")
			-- (2026-10-09) landed: full size once the take-over's punch is over (InkSplat, 1/4 speed)
			callouts:Step({ Now = 2.45, Dt = 1 / 60 }, state())
			t.expect((banner:FindFirstChild("PolishScale") :: UIScale).Scale).toBeCloseTo(1, 1e-3)
			-- then the next line
			for step = 1, 60 do
				callouts:Step({ Now = 2.2 + step * 0.05, Dt = 0.05 }, state())
			end
			t.expect(callouts:Inspect().Banner).toBe("Revenge")
			-- hidden with the HUD
			callouts:Step({ Now = 5.3, Dt = 1 / 60 }, state({ Visible = false }))
			t.expect(banner.Visible).toBe(false)
			host:Destroy()
		end)

		t.it("gives the banner's slot to the 1 minute / 30 seconds call-out; banner lines wait behind it", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local banner = root:FindFirstChild("KillBanner") :: GuiObject
			-- a Double Splat well into its hold when the minute mark comes: it gives way and isn't shown again
			callouts:Banner("Double Splat", "Chain", 1)
			callouts:Step({ Now = 1.05, Dt = 1 / 60 }, state({ Remaining = 61.5 }))
			callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ Remaining = 60.5 }))
			t.expect(callouts:Inspect().Banner).toBe("Double Splat")
			callouts:Step({ Now = 2.6, Dt = 1 / 60 }, state({ Remaining = 59.9 }))
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			callouts:Step({ Now = 2.85, Dt = 1 / 60 }, state({ Remaining = 59.65 }))
			t.expect(callouts:Inspect().Banner).toBeNil()
			t.expect(banner.Visible).toBe(false)
			t.expect(callouts:Inspect().BannerQueue).toEqual({})
			-- a feat during the call-out waits behind it (longer than a line normally waits), then shows
			callouts:Banner("Revenge", "Revenge", 2.7)
			for step = 1, 29 do
				callouts:Step({ Now = 2.85 + step * 0.1, Dt = 0.1 }, state({ Remaining = 59.65 - step * 0.1 }))
				t.expect(callouts:Inspect().Banner).toBeNil()
			end
			callouts:Step({ Now = 6.85, Dt = 0.1 }, state({ Remaining = 55.65 })) -- (2026-10-11) the redesign holds the slot to 6.80
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect(callouts:Inspect().Banner).toBe("Revenge")
			-- a line that only just popped in when the 30 s mark comes shows again after the call-out
			callouts:Step({ Now = 29, Dt = 1 / 60 }, state({ Remaining = 31.5 }))
			callouts:Banner("Triple Splat", "Chain", 29.9)
			callouts:Step({ Now = 30, Dt = 1 / 60 }, state({ Remaining = 30.4 }))
			t.expect(callouts:Inspect().Banner).toBe("Triple Splat")
			callouts:Step({ Now = 30.1, Dt = 1 / 60 }, state({ Remaining = 29.95 }))
			t.expect(callouts:Inspect().Callout).toBe("30 Seconds Left!")
			t.expect(callouts:Inspect().BannerQueue).toEqual({ "Triple Splat" })
			callouts:Step({ Now = 32, Dt = 1 / 60 }, state({ Remaining = 28 }))
			t.expect(callouts:Inspect().Banner).toBeNil()
			callouts:Step({ Now = 34.35, Dt = 1 / 60 }, state({ Remaining = 25.65 })) -- (2026-10-11) slot free at 34.30
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect(callouts:Inspect().Banner).toBe("Triple Splat")
			host:Destroy()
		end)
	end)

	t.describe("DamageArcs with the designer's arrow", function()
		t.it("draws the IncomingShot arrow per source on the ring, turned toward it", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			t.expect(indicator ~= nil).toBe(true)
			local overlay = DamageArcs.new(root, { Indicator = indicator })
			local camera = Instance.new("Camera")
			camera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1))
			overlay:OnDamage(4, Vector3.new(20, 0, 0), MAGENTA, 60, 0) -- right
			overlay:OnDamage(6, Vector3.new(0, 0, 20), Color3.fromRGB(245, 140, 30), 30, 0) -- behind, another ink
			overlay:Step({ Now = 0.2, Dt = 1 / 60, Camera = camera, Origin = Vector3.zero, Locate = nil })
			local seen = overlay:Inspect()
			t.expect(seen.Count).toBe(2)
			t.expect(seen.Indicator).toBe(indicator.Image)
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			local right: ImageLabel? = nil
			for _, child in layer:GetChildren() do
				t.expect(child:IsA("CanvasGroup")).toBe(false)
				if child:IsA("ImageLabel") and child.Visible and math.abs(child.Rotation - 90) < 1 then
					right = child
				end
			end
			t.expect(right ~= nil).toBe(true)
			local arrow = right :: ImageLabel
			t.expect(arrow.Image).toBe(indicator.Image)
			-- the attacking team's ink on the white art; the highlights stay white and fade with it
			t.expect(arrow.ImageColor3).toBe(MAGENTA)
			local shine = arrow:FindFirstChild("Shine") :: ImageLabel
			t.expect(shine ~= nil).toBe(true)
			t.expect(shine.ImageColor3).toBe(Color3.new(1, 1, 1))
			t.expect(shine.ImageTransparency).toBeCloseTo(arrow.ImageTransparency, 1e-6)
			t.expect(math.abs(arrow.Position.X.Scale - (0.5 + DamageArcs.Geometry.Radius)) < 0.01).toBe(true)
			t.expect(math.abs(arrow.Position.Y.Scale - 0.5) < 0.01).toBe(true)
			t.expect(arrow.ImageTransparency < 0.5).toBe(true)
			-- its design size (218.5 x 72 of the 1080 p screen) in the layer (half the shorter side)
			t.expect(arrow.Size.X.Scale).toBeCloseTo(218.5 / 540, 1e-3)
			overlay:Step({ Now = 30, Dt = 1 / 60, Camera = camera, Origin = Vector3.zero, Locate = nil })
			t.expect(overlay:Inspect().Count).toBe(0)
			overlay:Destroy()
			host:Destroy()
		end)

		-- (user request 2026-10-08) "have the incoming damage indicator stay on your screen" and keep pointing
		-- where the damage came from (or is coming from) wherever the camera goes
		t.it("stays on screen after the hits and keeps pointing at the source as the camera turns", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			local overlay = DamageArcs.new(root, { Indicator = indicator })
			local camera = Instance.new("Camera")
			camera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1)) -- looking -Z: right is +X
			local attacker = Vector3.new(20, 0, 0)
			local alive = true
			local clock = 0
			local function run(to: number)
				while clock < to - 1e-9 do
					clock = math.min(clock + 1 / 60, to)
					overlay:Step({
						Now = clock,
						Dt = 1 / 60,
						Camera = camera,
						Origin = Vector3.zero,
						Locate = function(id: number): Vector3?
							return if id == 4 then attacker else nil
						end,
						Alive = function(id: number): boolean?
							return if id == 4 then alive else nil
						end,
					})
				end
			end
			local function row(key: string): { [string]: any }?
				for _, arc in overlay:Inspect().Arcs do
					if arc.Key == key then
						return arc
					end
				end
				return nil
			end
			local splashKey = DamageArcModel.keyOf(nil, Vector3.new(-12, 0, 0))
			overlay:OnDamage(4, attacker, MAGENTA, 60, 0) -- an attacker on the right
			overlay:OnDamage(nil, Vector3.new(-12, 0, 0), MAGENTA, 30, 0) -- a splash on the left
			run(0.2)
			t.expect((row("c4") :: any).Angle).toBe(90)
			-- while they keep shooting it follows them: they run in front
			attacker = Vector3.new(0, 0, -20)
			run(0.8)
			t.expect(math.abs((row("c4") :: any).Angle) <= 1).toBe(true)
			-- Track s after their latest hit it points where the shots came from (not where they hide now)
			run(DamageArcModel.Track + 0.5)
			attacker = Vector3.new(-20, 0, 0)
			run(3.5)
			local frozen = row("c4") :: any
			t.expect(frozen.Tracking).toBe(false)
			t.expect(math.abs(frozen.Angle) <= 1).toBe(true)
			-- 4 s after the hits (the old arrow was gone after ~1.5 s): the camera turns right, both arrows still
			-- show and turn with it: the attacker's spot is now on the left, the splash behind
			camera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))
			run(4.5)
			local shot, splash = row("c4"), row(splashKey)
			t.expect(shot ~= nil and splash ~= nil).toBe(true)
			t.expect(math.abs((shot :: any).Angle + 90) <= 1).toBe(true)
			t.expect(math.abs(math.abs((splash :: any).Angle) - 180) <= 1).toBe(true)
			t.expect((shot :: any).Transparency < 0.5).toBe(true) -- clearly visible
			t.expect((splash :: any).Transparency < 0.6).toBe(true)
			local layer = root:FindFirstChild("DamageArcs") :: Frame
			local leftArrow: ImageLabel? = nil
			for _, child in layer:GetChildren() do
				if child:IsA("ImageLabel") and child.Visible and math.abs(child.Rotation + 90) < 1 then
					leftArrow = child
				end
			end
			t.expect(leftArrow ~= nil).toBe(true)
			t.expect(math.abs((leftArrow :: ImageLabel).Position.X.Scale - (0.5 - DamageArcs.Geometry.Radius)) < 0.01).toBe(true)
			-- the attacker splatted: no threat, their arrow fades out at once; the splash's stays
			alive = false
			run(4.5 + DamageArcModel.GoneFade + 0.05)
			t.expect(row("c4")).toBeNil()
			t.expect(row(splashKey) ~= nil).toBe(true)
			-- the splash's goes Linger s after its hit
			run(DamageArcModel.Linger + DamageArcModel.Fade + 0.05)
			t.expect(overlay:Inspect().Count).toBe(0)
			overlay:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("GameplayScreen's polish parts", function()
		t.it("hides the driven parts, keys the map card per device and moves the touch parts", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "EnemyHealthbar", "IncomingShot" } do
				t.expect(root[name].Visible).toBe(false)
			end
			t.expect(root.Minimap.Visible).toBe(true)
			local pcMap, pcPrompt = root.Minimap.Position, root.SpecialPrompt.Position
			-- (2026-10-07, user request) the killstreak meter is gone (the ability slots show the special's charge)
			t.expect(root:FindFirstChild("Killstreak")).toBeNil()
			local function frameFor(device: string, now: number): GameplayScreen.FrameInfo
				return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = device :: any, Camera = Workspace.CurrentCamera }
			end
			screen:Step(frameFor("KeyboardMouse", 1))
			-- (2026-10-10, user request) the map is on M only: Tab holds the leaderboard
			t.expect(screen:Inspect().MapKey).toBe("M")
			-- touch: the card is top left (the MAP button), the prompt above the slots
			screen:Step(frameFor("Touch", 2))
			t.expect(screen:Inspect().MapKey).toBeNil()
			t.expect(root.Minimap.Position).toBe(root.Minimap:GetAttribute("TouchPosition"))
			t.expect(root.Minimap.Size).toBe(root.Minimap:GetAttribute("TouchSize"))
			t.expect(root.Minimap.Position.Y.Scale < 0.3).toBe(true)
			t.expect(root.SpecialPrompt.Position.Y.Scale < pcPrompt.Y.Scale).toBe(true)
			screen:Step(frameFor("Gamepad", 3))
			t.expect(root.Minimap.Position).toBe(pcMap)
			t.expect(screen:Inspect().MapKey ~= nil).toBe(true)
			-- a slot that grows (the active one, 1.1) or shrinks (0.94) keeps its key cap where the designer put it
			local button = root.Loadout.Item2Btn
			local cap = button.Keycap
			local homePosition, homeSize = cap.Position, cap.Size
			local base = button.Size
			for _, grow in { 1.1, 0.94 } do
				button.Size = UDim2.fromScale(base.X.Scale * grow, base.Y.Scale * grow)
				screen:_pinKeycaps()
				t.expect((cap.Position.X.Scale - 0.5) * grow).toBeCloseTo(homePosition.X.Scale - 0.5, 1e-6)
				t.expect(cap.Size.X.Scale * grow).toBeCloseTo(homeSize.X.Scale, 1e-6)
			end
			button.Size = base
			screen:_pinKeycaps()
			t.expect(cap.Position.X.Scale).toBeCloseTo(homePosition.X.Scale, 1e-6)
			t.expect(cap.Size.X.Scale).toBeCloseTo(homeSize.X.Scale, 1e-6)
			-- the corner minimap mounts on the card's screen and is handed back on Destroy
			local content = Instance.new("Frame")
			content.Name = "InkMinimap"
			screen:MountMinimap(content)
			t.expect(content.Parent).toBe(root.Minimap.MapScreen.MapClip) -- the screen's rounded clip
			t.expect(content.Size).toBe(UDim2.fromScale(1, 1)) -- the whole phone screen
			t.expect(content:GetAttribute("Fill")).toBe(true)
			t.expect(screen:Inspect().MinimapMounted).toBe(true)
			t.expect(screen:GetMinimapFrame()).toBe(root.Minimap)
			screen:Destroy()
			t.expect(content.Parent).toBeNil()
			content:Destroy()
			host:Destroy()
		end)

		-- (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md item 2) the gauge beside the crosshair. On a
		-- rig screen (the live template) it is the rig's horizontal gauge: Inspect().Crosshair.Gauge (Fraction / Alpha /
		-- Shown), Inspect().InkTankShown = that gauge is up, and the old vertical Crosshair.InkTank stays hidden (no refill
		-- bubbles: the 8 px bar has no room). A copy whose Crosshair has CrosshairStyle = "Classic" (the rollback) keeps
		-- the old tank with its bubbles. A screen without a rig (Inspect().Crosshair nil) runs the old tank's checks.
		local function gaugeScenario(classic: boolean)
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			if classic then
				root.Crosshair:SetAttribute("CrosshairStyle", "Classic")
			end
			local store = world()
			store:ApplyAttribute(1, ATTR.MagSize, 30)
			store:ApplyAttribute(1, ATTR.Ammo, 30)
			store:ApplyAttribute(1, ATTR.Ink, 100)
			store:ApplyAttribute(1, ATTR.MaxInk, 100)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local tank = root.Crosshair.InkTank
			local function step(now: number)
				screen:Step({ Dt = 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" :: any, Camera = Workspace.CurrentCamera })
			end
			local function rig(): any
				return (screen:Inspect() :: any).Crosshair
			end
			step(1)
			step(1.1)
			local onRig = rig() ~= nil
			if classic then
				t.expect(onRig).toBe(false) -- the rollback builds no rig
			end
			-- is the gauge up (the rig's, or the old tank), and the share it shows
			local function up(): boolean
				if onRig then
					local gauge = rig().Gauge
					t.expect(tank.Visible).toBe(false) -- the old tank never shows on a rig screen
					t.expect(screen:Inspect().InkTankShown).toBe(gauge.Shown)
					return gauge.Shown
				end
				t.expect(screen:Inspect().InkTankShown).toBe(tank.Visible)
				return tank.Visible
			end
			local function share(): number
				return if onRig then rig().Gauge.Fraction else tank.Fill.Size.Y.Scale
			end
			t.expect(up()).toBe(false) -- not shooting: no gauge
			-- shots drain the magazine (the ink tank only pays on reload): the gauge pops up and drains
			store:ApplyAttribute(1, ATTR.Ammo, 15)
			for i = 1, 10 do
				step(1.1 + i * 0.1)
			end
			t.expect(up()).toBe(true)
			t.expect(share()).toBeCloseTo(0.5, 0.02)
			if onRig then
				t.expect(rig().Gauge.Alpha).toBeCloseTo(1, 1e-3) -- faded in
			else
				t.expect(tank.BackgroundTransparency).toBeCloseTo(0, 1e-3) -- faded in
			end
			-- (2026-10-08, user request) part-used, it stays up until it is full again. (2026-10-11) Nothing tops a part-used
			-- gun up by itself any more (Weapons/AutoReload): it keeps its rounds and the gauge keeps showing them until the
			-- player reloads
			for i = 1, 40 do
				step(2.1 + i * 0.1)
			end
			t.expect(up()).toBe(true)
			-- a reload rises toward the Ready line, never past it before the rounds land
			local endsAt = Workspace:GetServerTimeNow() + 1
			store:ApplyAttribute(1, ATTR.ReloadEndsAt, endsAt)
			store:ApplyAttribute(1, ATTR.Reloading, true)
			for i = 1, 6 do
				step(6.1 + i * 0.1)
			end
			local rising = share()
			t.expect(rising >= 0.49 and rising <= GameplayScreen.TankReadyLine + 0.01).toBe(true)
			if not onRig then
				-- bubbles rise in the old tank's ink while it refills
				local bubbles = 0
				for _, child in tank.Fill:GetChildren() do
					if child:IsA("Frame") and string.sub(child.Name, 1, 6) == "Bubble" and child.Visible then
						bubbles += 1
					end
				end
				t.expect(bubbles > 0).toBe(true)
			end
			-- the rounds land: it tops off to full, then hides 2 s later (plus its fade)
			store:ApplyAttribute(1, ATTR.Reloading, false)
			store:ApplyAttribute(1, ATTR.Ammo, 30)
			for i = 1, 8 do
				step(6.7 + i * 0.1)
			end
			t.expect(share()).toBeCloseTo(1, 0.02)
			t.expect(up()).toBe(true)
			for i = 1, 30 do
				step(7.5 + i * 0.1)
			end
			t.expect(up()).toBe(false)
			if onRig then
				t.expect(rig().Gauge.Alpha).toBeCloseTo(0, 1e-3) -- faded out
			end
			-- a reload brings it back
			store:ApplyAttribute(1, ATTR.Reloading, true)
			step(10.6)
			step(10.7)
			t.expect(up()).toBe(true)
			host:Destroy()
		end

		t.it("shows the gun's magazine in the gauge while firing, refills it, hides it 2 s after full (the live template's gauge)", function()
			gaugeScenario(false)
		end)

		t.it("(Classic rollback) keeps the old vertical ink tank: drains, refills with bubbles, hides 2 s after full", function()
			gaugeScenario(true)
		end)

		t.it("shows the gooey border in the enemy's ink while the viewer stands in enemy ink", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local border = root:FindFirstChild("EnemyInkBorder") :: GuiObject
			t.expect(border ~= nil).toBe(true)
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local now = 1
			local function step(count: number)
				for _ = 1, count do
					now += 0.1
					screen:Step({ Dt = 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" :: any, Camera = Workspace.CurrentCamera })
				end
			end
			step(2)
			t.expect(border.Visible).toBe(false) -- on the viewer's own ground: nothing
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidEnemyInk)
			step(1)
			t.expect(border.Visible).toBe(true) -- oozing in
			step(4)
			t.expect(screen:Inspect().EnemyInkBorder).toBe(true)
			-- the enemy's ink (the viewer is Lime), the white shines left white, fully faded in
			local tinted, shines = 0, 0
			for _, image in border:GetDescendants() do
				if image:IsA("ImageLabel") then
					if image:GetAttribute("NoTint") == true then
						shines += 1
						t.expect(image.ImageColor3).toBe(Color3.new(1, 1, 1))
					else
						tinted += 1
						t.expect(image.ImageColor3).toBe(MAGENTA)
					end
					t.expect(image.ImageTransparency).toBeCloseTo(0, 1e-3)
				end
			end
			t.expect(tinted).toBe(8)
			t.expect(shines).toBe(8)
			-- swimming in it too; out of it: it fades away
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.SquidEnemyInk)
			step(2)
			t.expect(border.Visible).toBe(true)
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidGround)
			step(2)
			t.expect(border.Visible).toBe(true) -- still fading
			step(5)
			t.expect(border.Visible).toBe(false)
			host:Destroy()
		end)

		-- (2026-10-16, user request: GameplayHUDNew D26) a shot that hits the viewer splashes the enemy-ink goo in on the
		-- screen edge facing the shooter (the damage arcs' angle), in the shooter's ink, stronger for bigger hits, then it's gone.
		local function flatAxes(): (Vector3, Vector3, Vector3)
			local camera = Workspace.CurrentCamera
			local cf = camera.CFrame
			local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			if look.Magnitude < 1e-4 then
				look = Vector3.new(cf.UpVector.X, 0, cf.UpVector.Z)
			end
			look = look.Unit
			return cf.Position, look, Vector3.new(-look.Z, 0, look.X) -- as DamageArcModel.screenAngle reads them
		end

		t.it("(2026-10-16) splashes the goo in on the edge facing the shooter, in their ink, stronger for bigger hits", function()
			-- pure: the edge a shot comes in on, the timeline, the strength, the landing, the mask
			t.expect(HitInk.sideOf(HitInk.edgePoint(0))).toBe("Top")
			t.expect(HitInk.sideOf(HitInk.edgePoint(math.pi / 2))).toBe("Right")
			t.expect(HitInk.sideOf(HitInk.edgePoint(-math.pi / 2))).toBe("Left")
			t.expect(HitInk.sideOf(HitInk.edgePoint(math.pi))).toBe("Bottom")
			t.expect(HitInk.envelope(0.03)).toBeCloseTo(0.5, 1e-6)
			t.expect(HitInk.envelope(0.1)).toBe(1)
			t.expect(HitInk.envelope(0.46)).toBeCloseTo(0.5, 1e-6)
			t.expect(HitInk.envelope(0.8)).toBe(0)
			t.expect(HitInk.strength(0)).toBeCloseTo(0.55, 1e-6)
			t.expect(HitInk.strength(27)).toBeCloseTo(0.85, 1e-6)
			t.expect(HitInk.strength(200)).toBe(1)
			t.expect(HitInk.landScale(0)).toBeCloseTo(1.12, 1e-6)
			t.expect(HitInk.landScale(0.3)).toBe(1)
			t.expect(HitInk.landScale(0, true)).toBe(1)
			t.expect(HitInk.mask(1920, 540, 1900, 540)).toBe(1)
			t.expect(HitInk.mask(1920, 540, 0, 540)).toBe(0)
			local rotation, values = HitInk.tileRamp(1290, 351, 660, 378, 1920, 540) -- the right middle tile, a hit on the right
			t.expect(rotation).toBe(0)
			t.expect(values[#values] > 0.9 and values[1] < values[#values]).toBe(true)
			-- on the template
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local copy = root:FindFirstChild("HitInkBorder") :: GuiObject
			t.expect(copy ~= nil).toBe(true)
			t.expect(root:FindFirstChild("InkDrops") ~= nil).toBe(true)
			t.expect(copy.Visible).toBe(false)
			local now = 1
			local function step(count: number, dt: number?)
				for _ = 1, count do
					now += dt or 0.1
					screen:Step({ Dt = dt or 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" :: any, Camera = Workspace.CurrentCamera })
				end
			end
			step(1)
			local origin, ahead, right = flatAxes()
			for _, case in { { "Right", right }, { "Left", -right }, { "Top", ahead }, { "Bottom", -ahead } } do
				screen:OnDamaged(2, origin + (case[2] :: Vector3) * 60, 27, now)
				step(1) -- 0.1 s: held
				local hit = (screen:Inspect().HitInk) :: any
				t.expect(hit.HitSide).toBe(case[1])
				t.expect(hit.HitShown).toBe(true)
				t.expect(copy.Visible).toBe(true)
				t.expect(hit.HitAlpha).toBeCloseTo(0.85, 1e-3) -- 55 % + 27 / 90
				t.expect(hit.Lit > 0 and hit.Lit < hit.Pictures).toBe(true) -- masked to that side
				step(8) -- 0.9 s: gone
				t.expect(copy.Visible).toBe(false)
			end
			-- in the shooter's ink (P2: magenta), the shines white; a bigger hit is fully opaque
			screen:OnDamaged(2, origin + right * 60, 120, now)
			step(1)
			t.expect((screen:Inspect().HitInk :: any).HitAlpha).toBeCloseTo(1, 1e-3)
			for _, image in copy:GetDescendants() do
				if image:IsA("ImageLabel") then
					t.expect(image.ImageColor3).toBe(if image:GetAttribute("NoTint") == true then Color3.new(1, 1, 1) else MAGENTA)
				end
			end
			-- the tile facing the shot is opaque at its outer edge, the far side's is not shown
			t.expect(root.HitInkBorder.TileR1C2.ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(root.HitInkBorder.TileR1C0.ImageTransparency).toBeCloseTo(1, 1e-3)
			step(9)
			-- no attacker (self / environment): nothing; the map open: nothing, and nothing shows
			local hits = (screen:Inspect().HitInk :: any).Hits
			screen:OnDamaged(nil, origin + right * 60, 40, now)
			screen:SetMapOpen(true)
			screen:OnDamaged(2, origin + right * 60, 40, now)
			step(1)
			t.expect((screen:Inspect().HitInk :: any).Hits).toBe(hits)
			t.expect(copy.Visible).toBe(false)
			screen:SetMapOpen(false)
			-- HitGoo = false: no hit goo
			root.EnemyInkBorder:SetAttribute("HitGoo", false)
			screen:OnDamaged(2, origin + right * 60, 40, now)
			step(1)
			t.expect(copy.Visible).toBe(false)
			screen:Destroy()
			t.expect(root:FindFirstChild("HitInkBorder")).toBeNil() -- gone with the screen
			t.expect(root:FindFirstChild("InkDrops")).toBeNil()
			host:Destroy()
		end)

		-- (2026-10-16, user request: GameplayHUDNew D26) dropping ink: in enemy ink about 3 drops a second stretch off the
		-- border's drips and fall; a hit sends 3-6 more (and 8 droplets) off the splashed side; the border breathes and a hit
		-- squeezes it. None of it with reduced motion, with the map open, or with InkDrops = false.
		t.it("(2026-10-16) drops ink off the border in enemy ink and on hits; reduced motion, the map and InkDrops = false stop it", function()
			-- pure
			t.expect(HitInk.dropCount(0)).toBe(3)
			t.expect(HitInk.dropCount(25)).toBe(4)
			t.expect(HitInk.dropCount(75)).toBe(6)
			t.expect(HitInk.dropCount(500)).toBe(6)
			local dy1 = HitInk.dropPose(0.3, false) :: number
			local dy2 = HitInk.dropPose(0.6, false) :: number
			t.expect(dy2 > dy1 * 2).toBe(true) -- it speeds up (gravity)
			t.expect((HitInk.dropPose(1.2, false))).toBeNil() -- gone after 1.1 s
			t.expect((HitInk.dropPose(1.2, true)) ~= nil).toBe(true) -- a slide lasts longer
			local _, _, stretch = HitInk.dropPose(0.6, false)
			t.expect(stretch > 1.1).toBe(true) -- stretching with its speed
			t.expect(HitInk.ooze(0)).toBeCloseTo(1, 1e-6)
			t.expect(HitInk.ooze(0.5)).toBeCloseTo(1.45, 1e-6)
			local lowest = 1
			for index = 0, 40 do
				lowest = math.min(lowest, HitInk.squeeze(index / 100))
			end
			t.expect(lowest).toBeCloseTo(0.97, 1e-3)
			t.expect(HitInk.squeeze(0.05, true)).toBe(1)
			t.expect(math.abs(HitInk.breath(0.4) - 1) <= 0.006 + 1e-9).toBe(true)
			t.expect(HitInk.breath(0.4, true)).toBe(1)
			local n = 0
			local function random(): number
				n += 1
				return (n * 0.37) % 1
			end
			for _, drop in HitInk.hitDrops(1920, 540, 30, random, {}) do
				t.expect(drop.Slide).toBe(true) -- down the right goo
				t.expect(drop.X > 1800).toBe(true)
			end
			local tips = { { 300, 120, 60 }, { 900, 110, 40 }, { 1500, 130, 50 } }
			for _, drop in HitInk.hitDrops(950, 0, 30, random, tips) do
				t.expect(drop.Slide).toBe(false) -- off the top drips nearest the hit
				t.expect(drop.Y < 140).toBe(true)
			end
			for _, drop in HitInk.hitDrops(900, 1080, 30, random, tips) do
				t.expect(drop.Y >= 1000).toBe(true) -- off the bottom goo
			end
			-- on the template
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local border = root.EnemyInkBorder :: GuiObject
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local now = 1
			local function step(count: number)
				for _ = 1, count do
					now += 0.1
					screen:Step({ Dt = 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" :: any, Camera = Workspace.CurrentCamera })
				end
			end
			local function hitInk(): any
				return screen:Inspect().HitInk
			end
			step(10)
			t.expect(hitInk().Spawned).toBe(0) -- on the viewer's own ground: nothing falls
			store:ApplyAttribute(1, ATTR.State, CharacterState.Id.KidEnemyInk)
			step(5) -- the border lands
			local landed = hitInk().Spawned
			step(30) -- 3 s in the ink
			local falling = hitInk().Spawned - landed
			t.expect(falling >= 7 and falling <= 12).toBe(true) -- about 3 a second
			t.expect(hitInk().Tips > 0).toBe(true)
			t.expect(hitInk().Drops > 0).toBe(true)
			-- a hit adds its drops and droplets
			local origin, _, right = flatAxes()
			local before = hitInk().Spawned
			screen:OnDamaged(2, origin + right * 60, 50, now)
			t.expect(hitInk().Spawned - before >= HitInk.FlingCount + HitInk.dropCount(50)).toBe(true)
			-- the map open: everything falling goes, nothing new
			screen:SetMapOpen(true)
			step(1)
			t.expect(hitInk().Drops).toBe(0)
			before = hitInk().Spawned
			step(10)
			t.expect(hitInk().Spawned).toBe(before)
			screen:SetMapOpen(false)
			step(5)
			t.expect(hitInk().Spawned > before).toBe(true)
			-- reduced motion: nothing falls
			UiFx.Configure({ ReducedMotion = true })
			step(1)
			before = hitInk().Spawned
			step(10)
			t.expect(hitInk().Spawned).toBe(before)
			t.expect(hitInk().Drops).toBe(0)
			UiFx.Configure({ ReducedMotion = false })
			-- InkDrops = false: nothing falls (and nothing on hits)
			border:SetAttribute("InkDrops", false)
			before = hitInk().Spawned
			step(10)
			screen:OnDamaged(2, origin + right * 60, 50, now)
			t.expect(hitInk().Spawned - before).toBe(HitInk.FlingCount) -- only the hit goo's droplets
			screen:Destroy()
			host:Destroy()
		end)

		t.it("gives the player's health bar the enemy bars' hit effect: the near-white lost part and the edge line", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			t.expect(root.HealthBar:FindFirstChild("Flash") ~= nil).toBe(true)
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local now = 1
			local function step(count: number)
				for _ = 1, count do
					now += 0.05
					screen:Step({ Dt = 0.05, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse" :: any, Camera = Workspace.CurrentCamera })
				end
			end
			step(2)
			t.expect(screen:Inspect().HpFlash).toBe(false)
			store:ApplyAttribute(1, ATTR.HP, 120) -- 200 -> 120
			step(3)
			local view = screen:Inspect()
			t.expect(view.HpFlash).toBe(true)
			t.expect(view.HpGhost > view.HpFill + 0.1).toBe(true) -- the lost part held near-white
			t.expect(root.HealthBar.Ghost.BackgroundColor3).toBe(Color3.fromRGB(236, 233, 228))
			step(30)
			view = screen:Inspect()
			t.expect(view.HpFlash).toBe(false) -- faded
			t.expect(view.HpGhost).toBeCloseTo(view.HpFill, 0.01) -- caught up
			t.expect(view.HpFill).toBeCloseTo(0.6, 0.01)
			host:Destroy()
		end)

		t.it("lays the new parts out clear of the HUD and of each other on a 1920 x 1080 screen", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
			if source == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local screen = source:FindFirstChild("Screen") :: Instance
			-- a part's rect in design pixels (at 16:9 every section has its design aspect)
			local function rectOf(path: string): Rect?
				local node: Instance? = screen
				local min, size = Vector2.zero, Vector2.new(1920, 1080)
				for name in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(name) else nil
					if node == nil or not node:IsA("GuiObject") then
						return nil
					end
					local g = node :: GuiObject
					local s = Vector2.new(g.Size.X.Scale * size.X + g.Size.X.Offset, g.Size.Y.Scale * size.Y + g.Size.Y.Offset)
					local c = min + Vector2.new(g.Position.X.Scale * size.X + g.Position.X.Offset, g.Position.Y.Scale * size.Y + g.Position.Y.Offset)
					min = c - s * g.AnchorPoint
					size = s
				end
				return Rect.new(min, min + size)
			end
			local function overlaps(a: Rect, b: Rect): boolean
				return a.Min.X < b.Max.X and b.Min.X < a.Max.X and a.Min.Y < b.Max.Y and b.Min.Y < a.Max.Y
			end
			-- (2026-10-12, crosshair redesign) the rig's ink gauge is drawn at runtime (no template part): its rect comes
			-- from CrosshairConfig.Gauge (design px from the crosshair box's centre; the drop's navy border included)
			local virtual: { [string]: Rect } = {}
			local box = rectOf("Crosshair")
			if box ~= nil then
				local g: any = CrosshairConfig.Gauge
				local k = box.Width / 200
				local centre = (box.Min + box.Max) / 2
				local border = (CrosshairConfig.Look :: any).OutlineWidth
				local pixels: Vector2 = g.IconPixels
				local outline: Vector2 = if typeof(g.OutlinePixels) == "Vector2" then g.OutlinePixels else pixels
				local iconHalf = Vector2.new(g.IconHeight * outline.X / pixels.Y, g.IconHeight * outline.Y / pixels.Y) / 2
				local barHalf = Vector2.new(g.BarWidth / 2 + border, g.BarHeight / 2 + border)
				local icon, bar = Vector2.new(g.IconX, g.IconY), Vector2.new(g.BarX, g.BarY)
				local min = Vector2.new(math.min(icon.X - iconHalf.X, bar.X - barHalf.X), math.min(icon.Y - iconHalf.Y, bar.Y - barHalf.Y))
				local max = Vector2.new(math.max(icon.X + iconHalf.X, bar.X + barHalf.X), math.max(icon.Y + iconHalf.Y, bar.Y + barHalf.Y))
				virtual["CrosshairRig.Gauge"] = Rect.new(centre + min * k, centre + max * k)
			end
			local function partRect(path: string): Rect?
				return virtual[path] or rectOf(path)
			end
			local shown = { "KillBanner", "Callout", "SpecialPrompt", "Minimap" }
			-- (2026-10-06) the crosshair's visible parts: its 200 px box has empty margins the kill banner may use.
			-- (2026-10-12) Reticle / InkTank are hidden on a rig screen but kept (the Classic rollback shows them)
			local hud = {
				"Crosshair.Reticle", "Crosshair.InkTank", "CrosshairRig.Gauge", "Loadout", "HealthBar", "KillFeed", "ModeLabel",
				"Top.TopBar", "Top.Roster", "Top.GoalLabel", "Controls", "WeaponPanel", "KeyBar",
			}
			t.expect(virtual["CrosshairRig.Gauge"] ~= nil).toBe(true)
			for _, name in shown do
				local a = rectOf(name)
				t.expect(a ~= nil).toBe(true)
				for _, other in hud do
					local b = partRect(other)
					if a ~= nil and b ~= nil then
						t.expect(if overlaps(a, b) then name .. " x " .. other else "clear").toBe("clear")
					end
				end
			end
			-- (2026-10-06) the kill banner and the time call-out share one slot: HudCallouts never shows both
			local shared = { ["KillBanner x Callout"] = true }
			for index, name in shown do
				for other = index + 1, #shown do
					local a, b = rectOf(name), rectOf(shown[other])
					if a ~= nil and b ~= nil and not shared[name .. " x " .. shown[other]] then
						t.expect(if overlaps(a, b) then name .. " x " .. shown[other] else "clear").toBe("clear")
					end
				end
			end
			-- the countdown's ring (with its glow: 240 / 220 of the section) clears the kill bar and the reticle; (2026-10-07,
			-- user request) it may cover the banner / call-out slot: it draws in front of them (checked below)
			local countdown = rectOf("Countdown") :: Rect
			local centre = (countdown.Min + countdown.Max) / 2
			local radius = countdown.Height / 2 * 240 / 220
			for _, other in { "Top.Roster", "Top.TopBar", "Crosshair.Reticle", "Crosshair.InkTank", "CrosshairRig.Gauge" } do
				local b = partRect(other)
				if b ~= nil then
					local nearest = Vector2.new(math.clamp(centre.X, b.Min.X, b.Max.X), math.clamp(centre.Y, b.Min.Y, b.Max.Y))
					t.expect(if (nearest - centre).Magnitude <= radius then "Countdown x " .. other else "clear").toBe("clear")
				end
			end
			-- (user request) the kill banner: 0.85 of Figma's 591 x 197, centred right under the player leaderboard
			local banner = rectOf("KillBanner") :: Rect
			local roster = rectOf("Top.Roster") :: Rect
			t.expect(banner.Width).toBeCloseTo(591 * 0.85, 0.5)
			t.expect(banner.Height).toBeCloseTo(197 * 0.85, 0.5)
			t.expect(math.abs((banner.Min.X + banner.Max.X) / 2 - (roster.Min.X + roster.Max.X) / 2) < 1).toBe(true)
			local gap = banner.Min.Y - roster.Max.Y
			t.expect(if gap >= 0 and gap <= 8 then "under the leaderboard" else "gap " .. gap).toBe("under the leaderboard")
			-- (2026-10-07, user request) the final countdown sits right under the player leaderboard, centred, in front
			-- of every other part of the screen (the kill banner, call-outs and notifications pop up under it)
			local ring = rectOf("Countdown.Ring") :: Rect
			t.expect(math.abs((ring.Min.X + ring.Max.X) / 2 - (roster.Min.X + roster.Max.X) / 2) < 1).toBe(true)
			local ringGap = ring.Min.Y - roster.Max.Y
			t.expect(if ringGap >= 0 and ringGap <= 10 then "under the leaderboard" else "gap " .. ringGap).toBe("under the leaderboard")
			local countdownZ = (screen:FindFirstChild("Countdown") :: GuiObject).ZIndex
			for _, part in screen:GetChildren() do
				if part:IsA("GuiObject") and part.Name ~= "Countdown" then
					t.expect(if countdownZ > part.ZIndex then "in front" else "behind " .. part.Name).toBe("in front")
				end
			end
			-- (user request) "1 Minute Left!" / "30 Seconds Left!" take the banner's slot at the top, at their Figma
			-- size, in front of it
			local callout = rectOf("Callout") :: Rect
			t.expect(callout.Width).toBeCloseTo(586, 0.5)
			t.expect(callout.Height).toBeCloseTo(119, 0.5)
			t.expect(math.abs((callout.Min.X + callout.Max.X) / 2 - (banner.Min.X + banner.Max.X) / 2) < 1).toBe(true)
			t.expect(math.abs((callout.Min.Y + callout.Max.Y) / 2 - (banner.Min.Y + banner.Max.Y) / 2) < 1).toBe(true)
			t.expect((screen:FindFirstChild("Callout") :: GuiObject).ZIndex > (screen:FindFirstChild("KillBanner") :: GuiObject).ZIndex).toBe(true)
			-- (user request) no "Map M" hint at the bottom right; the card's TAB / MAP bar at 0.7 of Figma's 187 x 50
			t.expect((screen:FindFirstChild("Actions") :: Instance):FindFirstChild("MapKey")).toBeNil()
			-- (2026-10-08, user requests, GameplayPolishing2.0) the bottom-right corner: the plate's list of guns (three
			-- 320 x 102 slots, the plate - Figma's 320 x 102 - on the one in hand) and under it the Grenade / Leaderboard
			-- bar, its right end on the list's; the old hint row (Reload) is hidden (InkWarning still copies its key
			-- cap); the slot column's caps keep Settings' right edge (the column shows on touch only, as a row)
			local plate = rectOf("WeaponPanel") :: Rect
			t.expect(plate.Width).toBeCloseTo(320, 0.5)
			t.expect(plate.Max.X).toBeCloseTo(1884, 0.5)
			local highlight = rectOf("WeaponPanel.Highlight") :: Rect
			t.expect(highlight.Width).toBeCloseTo(320, 0.5)
			t.expect(highlight.Height).toBeCloseTo(102, 0.5)
			local previous: Rect? = nil
			for index = 1, 3 do
				local slot = rectOf("WeaponPanel.Slot" .. index) :: Rect
				t.expect(slot.Height).toBeCloseTo(102, 0.5)
				if previous ~= nil then
					t.expect(slot.Min.Y >= (previous :: Rect).Max.Y - 0.5).toBe(true) -- stacked, not overlapping
				end
				local gun = rectOf("WeaponPanel.Slot" .. index .. ".Gun") :: Rect
				local key = rectOf("WeaponPanel.Slot" .. index .. ".Key") :: Rect
				t.expect(key.Min.X >= gun.Max.X).toBe(true) -- the key right of the gun
				previous = slot
			end
			local keyBar = rectOf("KeyBar") :: Rect
			t.expect(keyBar.Max.X).toBeCloseTo(plate.Max.X, 1.5)
			t.expect(keyBar.Height).toBeCloseTo(50, 0.5)
			t.expect(keyBar.Min.Y > plate.Max.Y).toBe(true)
			t.expect(keyBar.Max.Y < 1080).toBe(true)
			t.expect((screen:FindFirstChild("Actions") :: GuiObject).Visible).toBe(false)
			t.expect(rectOf("Actions.ReloadKey.Keycap") ~= nil).toBe(true)
			-- (2026-10-11, HUD redesign) the row's right edge: the redesign's 36 px cap sits 8 px in on its pill
			local column = (rectOf("Controls.SettingsKey") :: Rect).Max.X
			for _, path in { "Loadout.Item1Btn.Keycap", "Loadout.Item2Btn.Keycap", "Loadout.Item3Btn.Keycap" } do
				t.expect((rectOf(path) :: Rect).Max.X).toBeCloseTo(column, 0.5)
			end
			-- a full feed (5 pills, the Kill1 -> Kill2 step apart) stays clear of the Settings hint and of the plate
			local first = rectOf("KillFeed.Kill1") :: Rect
			local second = rectOf("KillFeed.Kill2") :: Rect
			local fifth = first.Max.Y + 4 * (second.Min.Y - first.Min.Y)
			t.expect(first.Width).toBeCloseTo(380, 0.5)
			t.expect(first.Height).toBeCloseTo(48, 0.5)
			t.expect(fifth < (rectOf("Controls.SettingsKey") :: Rect).Min.Y).toBe(true)
			t.expect(fifth < plate.Min.Y).toBe(true)
			local bar = rectOf("Minimap.Pill") :: Rect
			t.expect(bar.Width).toBeCloseTo(187 * 0.7, 0.5)
			t.expect(bar.Height).toBeCloseTo(50 * 0.7, 0.5)
			-- every GuiObject of the new parts is centre-anchored (the user's 0.5, 0.5 rule)
			for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "Minimap", "EnemyHealthbar", "IncomingShot", "KillFeed", "WeaponPanel", "KeyBar" } do
				local part = screen:FindFirstChild(name) :: Instance
				for _, d in part:GetDescendants() do
					if d:IsA("GuiObject") then
						t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
					end
				end
			end
		end)
	end)

	t.describe("MinimapView on the map card", function()
		t.it("letterboxes the map at its aspect, or stretches the whole map over the slot with Fill", function()
			local view = MinimapView.new()
			local projection = MapProjection.new({ MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176 }, Vector3.zAxis, 1)
			local function update()
				view:Update({
					Projection = projection,
					SelfWorld = Vector3.zero,
					SelfFacing = Vector3.new(0, 0, -1),
					TeamColor = MAGENTA,
					Dots = {},
					Pads = {},
					Marks = {},
					ServerNow = 0,
				})
			end
			local fit = view.Root:FindFirstChild("Fit") :: Frame
			update()
			local aspect = fit:FindFirstChildOfClass("UIAspectRatioConstraint")
			t.expect(aspect ~= nil).toBe(true)
			t.expect((aspect :: UIAspectRatioConstraint).AspectRatio).toBeCloseTo(200 / 352, 1e-3)
			view.Root:SetAttribute("Fill", true)
			update()
			t.expect(fit:FindFirstChildOfClass("UIAspectRatioConstraint")).toBeNil()
			view.Root:SetAttribute("Fill", false)
			update()
			t.expect(fit:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			view:Destroy()
		end)
	end)

	t.describe("EnemyBars", function()
		t.it("shows a hurt or aimed-at enemy's health above its head, never a teammate's or a hidden swimmer's", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local template = root:FindFirstChild("EnemyHealthbar") :: GuiObject
			local camera = Workspace.CurrentCamera
			if camera == nil or camera.ViewportSize.Y <= 0 then
				return -- no viewport to project on (never in Studio's Edit mode)
			end
			-- puppet anchors 20 studs in front of the camera: 2 and 3 a little left, 4 right on the crosshair
			local scene = Instance.new("Folder")
			scene.Name = "HudPolishSpec"
			scene.Archivable = false
			local anchors: { [number]: Attachment } = {}
			for id, offset in { [2] = Vector3.new(-4, 0, -20), [3] = Vector3.new(-6, 0, -20), [4] = Vector3.new(0, 0, -20), [6] = Vector3.new(4, 0, -20) } do
				local part = Instance.new("Part")
				part.Anchored = true
				part.Transparency = 1
				part.CanCollide = false
				part.CFrame = camera.CFrame * CFrame.new(offset)
				local attachment = Instance.new("Attachment")
				attachment.Parent = part
				part.Parent = scene
				anchors[id] = attachment
			end
			scene.Parent = Workspace
			local store = world()
			store:ApplyAttribute(3, ATTR.TeamId, 1) -- a teammate
			local bars = EnemyBars.new({
				Store = store,
				Template = template,
				Parent = host,
				Attachment = function(id: number, _name: string): Attachment?
					return anchors[id]
				end,
			})
			local function step(now: number, aiming: boolean?)
				bars:Step({ Now = now, Dt = 1 / 30, Camera = camera, Aiming = aiming })
			end
			local function bar(id: number): any
				for _, entry in bars:Inspect().Bars do
					if entry.Id == id then
						return entry
					end
				end
				return nil
			end
			local function ids(): { number }
				local list = {}
				for _, entry in bars:Inspect().Bars do
					table.insert(list, entry.Id)
				end
				return list
			end
			-- (2026-10-07, bug fix) the enemy under the crosshair (4) gets its bar even without the reticle's
			-- hostile flag; nobody else (nobody hurt)
			step(1)
			step(1.05)
			t.expect(bars:Inspect().Aimed).toBe(4)
			t.expect(ids()).toEqual({ 4 })
			-- 2 and 3 lose HP: the enemy (2) gets a bar too, at its fraction; the teammate (3) never
			store:ApplyAttribute(2, ATTR.HP, 50)
			store:ApplyAttribute(3, ATTR.HP, 20)
			-- (2026-10-07, user request) the video's effect on the Figma capsule: a bright line flashing at the
			-- fill's edge on the hit, the lost part held near-white while the fill drains (no name label)
			for frame = 1, 4 do
				step(1 + frame / 30)
			end
			local hit = bar(2)
			t.expect(hit.Name).toBe("P2") -- (2026-10-07) the enemy's name above the bar again
			t.expect(hit.Flash).toBe(true)
			t.expect(hit.Ghost > hit.Fill + 0.1).toBe(true)
			for frame = 5, 30 do
				step(1 + frame / 30)
			end
			t.expect(bar(2).Flash).toBe(false) -- faded
			t.expect(ids()).toEqual({ 2, 4 })
			t.expect(bar(2).Fill).toBeCloseTo(0.25, 0.02)
			t.expect(bar(2).Shown).toBe(1)
			local folder = host:FindFirstChild("EnemyHealthbars") :: Folder
			local adorned = {}
			for _, billboard in folder:GetChildren() do
				if billboard:IsA("BillboardGui") and billboard.Enabled then
					adorned[billboard.Adornee] = true
					-- (2026-10-07) drawn on top: hats and props never hide it (walls do, by line of sight)
					t.expect(billboard.AlwaysOnTop).toBe(true)
				end
			end
			t.expect(adorned[anchors[2]]).toBe(true)
			-- aiming: the enemy on the crosshair (4) shows at full health
			step(2.1, true)
			t.expect(bars:Inspect().Aimed).toBe(4)
			-- 2 dives into its ink: hidden
			store:ApplyAttribute(2, ATTR.State, CharacterState.Id.SquidSwimming)
			for frame = 1, 15 do
				step(2.1 + frame / 30, true)
			end
			t.expect(ids()).toEqual({ 4 })
			-- 4 leaves the crosshair: its bar lingers a moment, then (nobody hurt lately) nothing shows
			local part4 = anchors[4].Parent :: BasePart
			part4.CFrame = camera.CFrame * CFrame.new(10, 0, -20)
			step(2.7)
			t.expect(bars:Inspect().Aimed).toBeNil()
			t.expect(ids()).toEqual({ 4 }) -- lingering
			for frame = 1, 20 do
				step(10 + frame / 30)
			end
			t.expect(#bars:Inspect().Bars).toBe(0)
			-- a hit of the viewer shows the bar at once; Hide drops it
			bars:OnHit(6, 11)
			step(11.05)
			t.expect(bars:Inspect().Bars[1].Id).toBe(6)
			bars:Hide()
			t.expect(#bars:Inspect().Bars).toBe(0)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
		end)

		-- (2026-10-10, user request: "Make it so that a user can also see their teammates health as well"; answers: over
		-- their heads, only when hurt, hidden behind walls)
		t.it("(2026-10-10) shows a hurt teammate's health (2026-10-11: in the player's health colours) until they heal, never behind a wall", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local template = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("EnemyHealthbar") :: GuiObject
			local camera = Workspace.CurrentCamera
			if camera == nil or camera.ViewportSize.Y <= 0 then
				return -- no viewport to project on
			end
			-- teammates 3 and 5 (the viewer 1 is on team 1, odd ids), enemy 2; 20 studs in front of the camera
			local scene = Instance.new("Folder")
			scene.Name = "HudPolishTeamSpec"
			scene.Archivable = false
			local anchors: { [number]: Attachment } = {}
			for id, offset in { [2] = Vector3.new(6, 0, -20), [3] = Vector3.new(-4, 0, -20), [5] = Vector3.new(-8, 0, -20) } do
				local part = Instance.new("Part")
				part.Anchored = true
				part.Transparency = 1
				part.CanCollide = false
				part.CFrame = camera.CFrame * CFrame.new(offset)
				local attachment = Instance.new("Attachment")
				attachment.Parent = part
				part.Parent = scene
				anchors[id] = attachment
			end
			scene.Parent = Workspace
			local store = world()
			local bars = EnemyBars.new({
				Store = store,
				Template = template,
				Parent = host,
				Attachment = function(id: number, _name: string): Attachment?
					return anchors[id]
				end,
			})
			local clock = 1
			local function run(frames: number)
				for _ = 1, frames do
					clock += 1 / 30
					bars:Step({ Now = clock, Dt = 1 / 30, Camera = camera, Aiming = false })
				end
			end
			local function team(): { [number]: any }
				local list = {}
				for _, entry in bars:Inspect().Team do
					list[entry.Id] = entry
				end
				return list
			end
			local function ids(views: { any }): { number }
				local list = {}
				for _, entry in views do
					table.insert(list, entry.Id)
				end
				return list
			end
			-- everyone at full health: no teammate bar
			run(3)
			t.expect(#bars:Inspect().Team).toBe(0)
			-- 3 and 5 get hurt: both show over their heads, with their names; never as enemy bars
			store:ApplyAttribute(3, ATTR.HP, 60)
			store:ApplyAttribute(5, ATTR.HP, 150)
			run(30)
			local view = team()
			t.expect(ids(bars:Inspect().Team)).toEqual({ 3, 5 })
			t.expect(ids(bars:Inspect().Bars)).toEqual({})
			t.expect(view[3].Fill).toBeCloseTo(0.3, 0.02)
			t.expect(view[5].Fill).toBeCloseTo(0.75, 0.02)
			t.expect(view[3].Name).toBe("P3")
			t.expect(view[3].Shown).toBe(1)
			-- (2026-10-11, user request: "look the same as the players health bar on the bottom left") in the player's
			-- health colours, not the team's ink: 5 (75 %) is the player's 75 % colour; 3 (30 %) its low-health glow,
			-- the 30 % colour brightened at most 2 x HealthPulse toward white
			local function near(a: Color3, b: Color3, tolerance: number)
				t.expect(a.R).toBeCloseTo(b.R, tolerance)
				t.expect(a.G).toBeCloseTo(b.G, tolerance)
				t.expect(a.B).toBeCloseTo(b.B, tolerance)
			end
			near(view[5].Tint, GameplayScreen.healthColor(0.75), 0.01)
			local low = GameplayScreen.healthColor(0.3)
			local brightest = low:Lerp(Color3.new(1, 1, 1), 2 * GameplayScreen.HealthPulse)
			for _, channel in { "R", "G", "B" } do
				local value = (view[3].Tint :: any)[channel] :: number
				t.expect(value).toBeGreaterThanOrEqual(math.min((low :: any)[channel], (brightest :: any)[channel]) - 0.01)
				t.expect(value).toBeLessThanOrEqual(math.max((low :: any)[channel], (brightest :: any)[channel]) + 0.01)
			end
			t.expect((view[3].Tint :: Color3) ~= store:TeamColor(1)).toBe(true)
			-- the fill wears the player's bar's shading (the HUD HealthBar.Fill's gradient), its colour underneath
			local playerBar = gui:FindFirstChild("HealthBar", true)
			local playerFill = if playerBar ~= nil then playerBar:FindFirstChild("Fill") else nil
			local playerShade = if playerFill ~= nil then playerFill:FindFirstChildOfClass("UIGradient") else nil
			t.expect(playerShade ~= nil).toBe(true)
			local folder = host:FindFirstChild("EnemyHealthbars") :: Folder
			local teamBars = 0
			for _, billboard in folder:GetChildren() do
				if billboard:IsA("BillboardGui") and billboard.Enabled and string.sub(billboard.Name, 1, 7) == "TeamBar" then
					teamBars += 1
					t.expect(billboard.AlwaysOnTop).toBe(true)
					local fill = billboard:FindFirstChild("Fill", true) :: GuiObject
					local gradient = fill:FindFirstChildOfClass("UIGradient")
					if gradient ~= nil and playerShade ~= nil then
						local mine, theirs = gradient.Color.Keypoints, playerShade.Color.Keypoints
						t.expect(#mine).toBe(#theirs)
						for index, keypoint in theirs do
							t.expect(mine[index].Time).toBeCloseTo(keypoint.Time, 1e-3)
							t.expect(mine[index].Value:ToHex()).toBe(keypoint.Value:ToHex())
						end
					end
					local shown = if billboard.Adornee == anchors[5] then view[5].Tint else view[3].Tint
					near(fill.BackgroundColor3, shown, 0.01)
				end
			end
			t.expect(teamBars).toBe(2)
			-- 5 takes another hit (75 -> 45 %): the colour sweeps with the draining fill (green-yellow -> orange), not
			-- straight to the new colour
			store:ApplyAttribute(5, ATTR.HP, 90)
			run(2)
			local sweeping = team()[5].Tint :: Color3
			t.expect(sweeping.G).toBeLessThan(GameplayScreen.healthColor(0.75).G - 0.02)
			t.expect(sweeping.G).toBeGreaterThan(GameplayScreen.healthColor(0.45).G + 0.02)
			run(30)
			near(team()[5].Tint, GameplayScreen.healthColor(0.45), 0.01)
			-- 5 heals up: its bar shrinks away; 3 stays
			store:ApplyAttribute(5, ATTR.HP, 200)
			run(30)
			t.expect(ids(bars:Inspect().Team)).toEqual({ 3 })
			-- a wall between the viewer and 3 hides its bar (only with no real map loaded: a spec never touches one)
			if Workspace:FindFirstChild("ActiveMap") == nil then
				local map = Instance.new("Folder")
				map.Name = "ActiveMap"
				map.Archivable = false
				local wall = Instance.new("Part")
				wall.Anchored = true
				wall.Size = Vector3.new(6, 6, 1)
				wall.CFrame = camera.CFrame * CFrame.new(-2, 0, -10)
				wall.Parent = map
				map.Parent = Workspace
				run(30)
				t.expect(#bars:Inspect().Team).toBe(0)
				map:Destroy()
				run(30)
				t.expect(ids(bars:Inspect().Team)).toEqual({ 3 })
			end
			-- Hide drops every bar (the map, a menu, the death screen)
			bars:Hide()
			t.expect(#bars:Inspect().Team).toBe(0)
			bars:Destroy()
			scene:Destroy()
			host:Destroy()
		end)
	end)
end
