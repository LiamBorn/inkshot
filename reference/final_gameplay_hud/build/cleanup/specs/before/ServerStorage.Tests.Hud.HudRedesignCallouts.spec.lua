--!strict
-- Hud/HudRedesignCallouts (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2, gated on the
-- screen's Redesign = true attribute): the 1 minute / 30 s call-outs, the last-10-s countdown and the notification
-- pill land and leave on the InkSplat kit (Screens/HudCallouts); the ability slots react to the special (ready, use,
-- the lock's seconds) and take MatchHud's HudMotion presence, each on ONE UIScale (Screens/AbilityBar). On DETACHED,
-- script-free copies of the redesigned GameplayHUDScreen: the live one once it carries Redesign, else
-- StarterGui.UI.Drafts.GameplayHUDScreen_Redesign; skipped (with the reason) while neither exists. A fake clock steps
-- every frame and only properties are read back, so nothing here needs Studio drawing.
-- (2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/callouts/CHANGES.md) The new HUD's countdown (the clock's
-- red ring, stamp + pulse, the burst at 0), team call-outs (one line: the ink word over a slime blob, the rest sliding
-- in), the as-drawn pink damage arc (NoTint, the jelly pop, RingRadius) and the points feed's switch, on a detached
-- copy of the new HUD (the live GameplayHUDScreen once its Layout is "GameplayHUDNew", else
-- Drafts.GameplayHUDScreen_HUDNew, else the raw Figma import Drafts.GameplayHUDNewScreen_Import shaped like the lead's
-- template); the parked templates keep today's behaviour.
-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) on a Design = "Final" template
-- HudCallouts:TeamCallout shows nothing (the announcement plate shows the CTF flag lines; Hud/FinalAnnounce covers
-- that), so the two team call-out cases run on the parked Drafts.GameplayHUDScreen_TrythisCards once Final is live.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)
local HudCallouts = require(MatchHudFolder.Screens.HudCallouts)
local DamageArcs = require(MatchHudFolder.Screens.DamageArcs) -- (2026-10-16)
local CombatTextScreen = require(MatchHudFolder.Screens.CombatTextScreen) -- (2026-10-16)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards) -- (2026-10-16)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig) -- (2026-10-16)
local HudMotion = require(MatchHudFolder.HudMotion)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)

local PANEL = InkSplat.Presets.Panel
local STAMP = InkSplat.Presets.Stamp
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromHex("#ff8a14") -- the player's ink (Tangerine)

-- The redesigned template and where it came from, or nil and why there is none.
local function redesignTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil, "no UI templates folder"
	end
	local live = V1(folder:FindFirstChild("GameplayHUDScreen"))
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
		return live, "GameplayHUDScreen"
	end
	local drafts = folder:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Redesign") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft, "Drafts.GameplayHUDScreen_Redesign"
	end
	return nil, "no redesigned HUD yet: GameplayHUDScreen has no Redesign attribute and Drafts.GameplayHUDScreen_Redesign is missing"
end

-- (2026-10-16) The new HUD and where it came from, or nil and why there is none.
local function hudNewTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil, "no UI templates folder"
	end
	local live = folder:FindFirstChild("GameplayHUDScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
		return live, "GameplayHUDScreen"
	end
	local drafts = folder:FindFirstChild("Drafts")
	for _, name in { "GameplayHUDScreen_HUDNew", "GameplayHUDNewScreen_Import" } do
		local draft = if drafts ~= nil then drafts:FindFirstChild(name) else nil
		if draft ~= nil and draft:IsA("ScreenGui") then
			return draft, "Drafts." .. name
		end
	end
	return nil, "no GameplayHUDNew template yet (GameplayHUDScreen, Drafts.GameplayHUDScreen_HUDNew, Drafts.GameplayHUDNewScreen_Import)"
end

-- (2026-10-21, FinalGameplayHUD) The new HUD with team call-outs: hudNewTemplate's, unless that is the Final template
-- (TeamCallout shows nothing there), then the parked Drafts.GameplayHUDScreen_TrythisCards.
local function teamCalloutTemplate(): (ScreenGui?, string)
	local template, why = hudNewTemplate()
	if template == nil or template:GetAttribute("Design") ~= "Final" then
		return template, why
	end
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_TrythisCards") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Design") == "Trythis" then
		return parked, "Drafts.GameplayHUDScreen_TrythisCards"
	end
	return nil, "the live HUD is the Final template (no team call-outs) and Drafts.GameplayHUDScreen_TrythisCards is missing"
end

-- The visible TextLabel of a word: the label itself, or a designer text frame's Text.
local function textOf(node: Instance): TextLabel
	local text = node:FindFirstChild("Text")
	return (if text ~= nil and text:IsA("TextLabel") then text else node) :: TextLabel
end

local function at(now: number): HudCallouts.FrameInfo
	return { Now = now, Dt = 1 / 60 }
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

-- The ability bar's frame: alive and shown, the special charging, no lock (the tests change fields as they go).
local function abilityFrame(): any
	return {
		Now = 1,
		ServerNow = 100,
		Device = "KeyboardMouse",
		Visible = true,
		SpecialKey = "F",
		Alive = true,
		SpecialId = "TidalSlam",
		SpecialReady = false,
		SpecialCharge = 0.5,
		SpecialLockedUntil = 0,
		InkColor = INK,
	}
end

local function uiScales(object: Instance): number
	local count = 0
	for _, child in object:GetChildren() do
		if child:IsA("UIScale") then
			count += 1
		end
	end
	return count
end

local function rgb(color: Color3): string
	return string.format("%d,%d,%d", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

return function(t: TestKit.Context)
	local template, why = redesignTemplate()
	-- every test needs the redesigned screen: skipped, with the reason, while there is none
	local it: (string, () -> ()) -> () = if template ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. why .. "]", function() end)
		end

	local function copy(host: Instance): ScreenGui
		local gui = ScreenCloner.CloneScreen(template :: ScreenGui, host)
		t.expect(gui:GetAttribute("Redesign")).toBe(true) -- the template contract
		return gui
	end

	t.afterEach(function()
		UiFx.ResetConfiguration()
		InkSplat.Configure({ Tier = nil })
	end)

	t.describe("HudCallouts on the kit", function()
		it("lands the 1 minute call-out as a Panel where it sits, stamps its words from x1.5, holds 2.6 s, then dries", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Redesign).toBe(true)
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local label = callout:FindFirstChild("Label") :: GuiObject
			local words = label:FindFirstChild("Text") :: TextLabel
			local home, turn = callout.Position, callout.Rotation
			callouts:Step(at(1), state({ Remaining = 60.2 }))
			callouts:Step(at(2), state({ Remaining = 59.8 })) -- the minute mark: it starts landing now
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			local scale = callout:FindFirstChild("PolishScale") :: UIScale
			local slam = label:FindFirstChild("SlamScale") :: UIScale
			-- its first frame: x0.6, turned in, see-through, the words not out yet, where the designer put it (no slide)
			t.expect(scale.Scale).toBeCloseTo(PANEL.From, 1e-3)
			t.expect(callout.Rotation).toBeCloseTo(turn - PANEL.Turn, 1e-3)
			t.expect(words.TextTransparency).toBeCloseTo(1, 1e-3)
			t.expect(slam.Scale < 0.01).toBe(true)
			t.expect(callout.Position).toBe(home)
			-- the words stamp in 0.16 s in, from x1.5
			local stampAt = InkSplat.scaled(0.04)
			callouts:Step(at(2 + stampAt - 0.02), state({ Remaining = 59.7 }))
			t.expect(slam.Scale < 0.01).toBe(true)
			callouts:Step(at(2 + stampAt + 0.005), state({ Remaining = 59.6 }))
			t.expect(slam.Scale > 1.45).toBe(true)
			-- the landing's peak: x1.04 at the preset's Hit (0.4 s), opaque, the words stamping down
			local peak = InkSplat.scaled(PANEL.Hit)
			callouts:Step(at(2 + peak), state({ Remaining = 59.4 }))
			t.expect(scale.Scale).toBeCloseTo(PANEL.Peak, 1e-3)
			t.expect(words.TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect(slam.Scale).toBeCloseTo(InkSplat.land(peak - stampAt, STAMP, 1, 1.5).Scale, 1e-3)
			t.expect(HudCallouts.calloutLook(peak, nil, false).Scale).toBeCloseTo(PANEL.Peak, 1e-3)
			-- landed: at rest, where the designer put it
			local landed = InkSplat.landEnd(PANEL)
			callouts:Step(at(2 + landed + 0.05), state({ Remaining = 58.8 }))
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(slam.Scale).toBeCloseTo(1, 1e-4)
			t.expect(callout.Rotation).toBeCloseTo(turn, 1e-3)
			t.expect(callout.Position).toBe(home)
			-- it holds CalloutHold (2.6 s) once landed, then dries: smaller while it fades
			local ends = 2 + landed + HudCallouts.CalloutHold
			callouts:Step(at(ends - 0.05), state({ Remaining = 56.4 }))
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(words.TextTransparency).toBeCloseTo(0, 1e-3)
			local half = InkSplat.dryEnd() / 2
			callouts:Step(at(ends + half), state({ Remaining = 56 }))
			local dry = InkSplat.dry(half)
			t.expect(scale.Scale).toBeCloseTo(dry.Scale, 1e-3)
			t.expect(words.TextTransparency).toBeCloseTo(1 - dry.Alpha, 1e-3)
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			callouts:Step(at(ends + InkSplat.dryEnd() + 0.05), state({ Remaining = 55.5 }))
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect(callout.Visible).toBe(false)
			-- reduced motion: no movement, a fade
			UiFx.Configure({ ReducedMotion = true })
			callouts:Step(at(30), state({ Remaining = 30.2 }))
			callouts:Step(at(31), state({ Remaining = 29.8 }))
			t.expect(callouts:Inspect().Callout).toBe("30 Seconds Left!")
			callouts:Step(at(31.2), state({ Remaining = 29.6 }))
			t.expect(scale.Scale).toBe(1)
			t.expect(slam.Scale).toBe(1)
			t.expect(callout.Rotation).toBeCloseTo(turn, 1e-3)
			t.expect(words.TextTransparency > 0.05 and words.TextTransparency < 0.95).toBe(true) -- fading in
			callouts:Destroy()
			host:Destroy()
		end)

		it("lands the countdown at 10; each second the number stamps from x1.45 and the ring punches x1.1; red from 3", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			local ring = countdown:FindFirstChild("Ring") :: ImageLabel
			local number = countdown:FindFirstChild("Number") :: GuiObject
			local digits = number:FindFirstChild("Text") :: TextLabel
			local turn = countdown.Rotation
			callouts:Step(at(1), state({ Remaining = 10.4 }))
			t.expect(countdown.Visible).toBe(false)
			-- 10: it lands as a Panel (x0.6, see-through, turned in), the number stamps from x1.45
			callouts:Step(at(2), state({ Remaining = 10 }))
			t.expect(callouts:Inspect().Countdown).toBe("10")
			local scale = countdown:FindFirstChild("PolishScale") :: UIScale
			local stamp = number:FindFirstChild("PolishScale") :: UIScale
			t.expect(scale.Scale).toBeCloseTo(PANEL.From, 1e-3)
			t.expect(stamp.Scale).toBeCloseTo(1.45, 1e-3)
			t.expect(countdown.Rotation).toBeCloseTo(turn - PANEL.Turn, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(1, 1e-3)
			-- 0.24 s in: the ring's punch at its peak (x1.1) on the landing; opaque
			local p = InkSplat.scaled(0.06)
			callouts:Step(at(2 + p), state({ Remaining = 10 - p }))
			t.expect(scale.Scale).toBeCloseTo(InkSplat.land(p, PANEL).Scale * 1.1, 1e-3)
			t.expect(stamp.Scale).toBeCloseTo(InkSplat.land(p, STAMP, 1, 1.45).Scale, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(0, 1e-3)
			-- 9 (landed by now): the number stamps again and the whole ring punches x1.1
			callouts:Step(at(3), state({ Remaining = 9 }))
			t.expect(callouts:Inspect().Countdown).toBe("9")
			t.expect(stamp.Scale).toBeCloseTo(1.45, 1e-3)
			callouts:Step(at(3 + p), state({ Remaining = 9 - p }))
			t.expect(scale.Scale).toBeCloseTo(1.1, 1e-3)
			t.expect(countdown.Rotation).toBeCloseTo(turn, 1e-3)
			-- at rest before the next second
			callouts:Step(at(3.95), state({ Remaining = 8.05 }))
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			t.expect(stamp.Scale).toBeCloseTo(1, 1e-4)
			t.expect((ring:FindFirstChild("PolishScale") :: UIScale).Scale).toBe(1)
			-- 4 is white; 3 is red: today's ring tint, the number in the damage numbers' red gradient
			callouts:Step(at(8), state({ Remaining = 3.5 }))
			t.expect(callouts:Inspect().CountdownRed).toBe(false)
			t.expect(ring.ImageColor3).toBe(WHITE)
			callouts:Step(at(9), state({ Remaining = 2.9 }))
			local red = callouts:Inspect()
			t.expect(red.Countdown).toBe("3")
			t.expect(red.CountdownRed).toBe(true)
			t.expect(ring.ImageColor3 ~= WHITE).toBe(true)
			local gradient = digits:FindFirstChild("RedGradient") :: UIGradient
			t.expect(gradient ~= nil and gradient.Enabled).toBe(true)
			t.expect(gradient.Archivable).toBe(false)
			local keys = gradient.Color.Keypoints
			t.expect(rgb(keys[1].Value)).toBe("253,182,186")
			t.expect(rgb(keys[2].Value)).toBe("251,71,84")
			t.expect(rgb(keys[#keys].Value)).toBe("235,15,35")
			t.expect(digits.TextColor3).toBe(WHITE) -- the gradient gives the colour
			-- gone at 0
			callouts:Step(at(12), state({ Remaining = 0 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(countdown.Visible).toBe(false)
			callouts:Destroy()
			host:Destroy()
		end)

		it("lands the pill as a Panel and dries it; the special's prompt shines every 2 s, other notes never", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local prompt = root:FindFirstChild("SpecialPrompt") :: GuiObject
			local pill = prompt:FindFirstChild("Pill") :: GuiObject
			local shine = pill:FindFirstChild("HudShine") :: Frame
			t.expect(shine ~= nil).toBe(true)
			t.expect(shine.Archivable).toBe(false)
			t.expect(shine.Visible).toBe(false)
			local band = shine:FindFirstChildOfClass("UIGradient") :: UIGradient
			-- a note: a Panel landing, never a shine
			callouts:Notify("GO!", 1)
			callouts:Step(at(1), state())
			t.expect(callouts:Inspect().Prompt).toBe("GO!")
			local scale = prompt:FindFirstChild("PolishScale") :: UIScale
			t.expect(scale.Scale).toBeCloseTo(PANEL.From, 1e-3)
			for _, age in { 0.6, 0.9, 1.1, 2.9 } do
				callouts:Step(at(1 + age), state())
				t.expect(shine.Visible).toBe(false)
			end
			-- it holds PromptHold once landed, then dries
			local ends = 1 + InkSplat.landEnd(PANEL) + HudCallouts.PromptHold
			callouts:Step(at(ends - 0.05), state())
			t.expect(scale.Scale).toBeCloseTo(1, 1e-4)
			callouts:Step(at(ends + InkSplat.dryEnd() / 2), state())
			t.expect(scale.Scale).toBeCloseTo(InkSplat.dry(InkSplat.dryEnd() / 2).Scale, 1e-3)
			callouts:Step(at(ends + InkSplat.dryEnd() + 0.05), state())
			t.expect(callouts:Inspect().Prompt).toBeNil()
			-- the special ready: its prompt lands and a soft band sweeps the pill every 2 s, the first 0.6 s in
			local start = 8
			callouts:Step(at(start - 0.5), state({ SpecialReady = false }))
			callouts:Step(at(start), state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBe("Special Ability! Press F")
			local function sweep(age: number): (boolean, number)
				callouts:Step(at(start + age), state({ SpecialReady = true }))
				return shine.Visible, band.Offset.X
			end
			t.expect((sweep(0.5))).toBe(false) -- not yet
			local shown, offset = sweep(0.6 + 0.3) -- the first sweep's middle: the band across the pill's middle
			t.expect(shown).toBe(true)
			t.expect(offset).toBeCloseTo(0, 1e-3)
			t.expect(callouts:Inspect().PromptShine).toBe(true)
			t.expect((sweep(1.3))).toBe(false) -- between sweeps
			shown, offset = sweep(2.6 + 0.3) -- 2 s later: the next one
			t.expect(shown).toBe(true)
			t.expect(offset).toBeCloseTo(0, 1e-3)
			-- the pure shine: the band's middle from 2 band widths (0.12 each) left of the pill to 2 past it, every 2 s
			t.expect(HudCallouts.promptShine(0.6) :: number).toBeCloseTo(-0.24, 1e-6)
			t.expect(HudCallouts.promptShine(2.6) :: number).toBeCloseTo(-0.24, 1e-6)
			t.expect(HudCallouts.promptShine(1.2 - 1e-9) :: number).toBeCloseTo(1.24, 1e-3)
			t.expect(HudCallouts.promptShine(1.25)).toBeNil()
			t.expect(HudCallouts.promptShine(0.3)).toBeNil()
			-- the special used: the prompt dries away, its shine with it
			callouts:Step(at(start + 3.5), state({ SpecialReady = false }))
			callouts:Step(at(start + 3.5 + InkSplat.dryEnd() / 2), state({ SpecialReady = false }))
			t.expect(scale.Scale).toBeCloseTo(InkSplat.dry(InkSplat.dryEnd() / 2).Scale, 1e-3)
			callouts:Step(at(start + 3.5 + InkSplat.dryEnd() + 0.05), state({ SpecialReady = false }))
			t.expect(callouts:Inspect().Prompt).toBeNil()
			t.expect(shine.Visible).toBe(false)
			-- a note cut short by the special clears out of the way at once (not the kit's whole drying)
			callouts:Notify("GO!", 14)
			callouts:Step(at(14), state({ SpecialReady = false }))
			callouts:Step(at(15), state({ SpecialReady = true }))
			callouts:Step(at(15.25), state({ SpecialReady = true }))
			t.expect(callouts:Inspect().Prompt).toBe("Special Ability! Press F")
			callouts:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("AbilityBar on the kit", function()
		it("special ready: white icon, a x1.12 punch on the slot's one UIScale, a shine, 5 white droplets, the F cap pops x1.18", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			InkSplat.Configure({ Tier = function(): string
				return "High"
			end })
			local root = gui:FindFirstChild("Screen") :: any
			local bar = AbilityBar.new(gui) :: AbilityBar.AbilityBar
			t.expect(bar:Inspect().Redesign).toBe(true)
			local button = root.Abilities.Ability1Btn :: GuiButton
			local keycap = root.Abilities.Ability1Btn.KeyHint.Keycap :: GuiObject
			local icon = root.Abilities.Ability1Btn.Icon :: ImageLabel
			local frame = abilityFrame()
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].State).toBe("Charging")
			frame.Now = 2
			frame.SpecialReady = true
			frame.SpecialCharge = 1
			bar:Step(frame)
			local slot = bar:Inspect().Slots[1]
			t.expect(slot.State).toBe("Ready")
			t.expect(slot.IconWhite).toBe(true)
			-- one UIScale on the button: UiFx's own (no second "HudPop" from today's tween pop)
			t.expect(uiScales(button)).toBe(1)
			local scale = button:FindFirstChild("UiFxScale") :: UIScale
			t.expect(scale ~= nil).toBe(true)
			-- 5 droplets thrown off the plate (High quality)
			t.expect(bar:Inspect().Droplets).toBe(5)
			-- the punch's peak (0.06 plan s): x1.12; the droplets are white, on the screen's ink layer
			frame.Now = 2 + InkSplat.scaled(0.06)
			bar:Step(frame)
			t.expect(scale.Scale).toBeCloseTo(1.12, 1e-3)
			local white = 0
			for _, drop in (root.InkFx :: Frame):GetChildren() do
				if drop:IsA("Frame") and drop.Visible then
					t.expect(drop.BackgroundColor3).toBe(WHITE)
					white += 1
				end
			end
			t.expect(white).toBe(5)
			-- the F cap: x1.18 half way through its 0.5 s pop (real time), on its one UIScale
			frame.Now = 2.25
			bar:Step(frame)
			local pop = keycap:FindFirstChild("HudPop") :: UIScale
			t.expect(pop.Scale).toBeCloseTo(1.18, 1e-3)
			t.expect(uiScales(keycap)).toBe(1)
			-- the shine crosses the icon from 0.1 s, for 0.6 s
			local overlay = icon:FindFirstChild("HudShine") :: ImageLabel
			t.expect(overlay ~= nil).toBe(true)
			t.expect(overlay.Visible).toBe(true)
			t.expect(bar:Inspect().Slots[1].Shine).toBe(true)
			frame.Now = 2.75
			bar:Step(frame)
			t.expect(overlay.Visible).toBe(false)
			t.expect(pop.Scale).toBe(1)
			-- at rest again
			frame.Now = 2 + InkSplat.punchEnd() + 0.05
			bar:Step(frame)
			t.expect(scale.Scale).toBe(1)
			-- reduced motion: ready again without a punch or droplets
			UiFx.Configure({ ReducedMotion = true })
			frame.Now = 6
			frame.SpecialReady = false
			bar:Step(frame)
			frame.Now = 7
			frame.SpecialReady = true
			bar:Step(frame)
			t.expect(bar:Inspect().Droplets).toBe(0)
			frame.Now = 7 + InkSplat.scaled(0.06)
			bar:Step(frame)
			t.expect(scale.Scale).toBe(1)
			t.expect(pop.Scale).toBe(1)
			bar:Destroy()
			host:Destroy()
		end)

		it("special used: the slot presses 0.93 -> 1.06 -> 1 and the player's ink bursts behind the plate, then goes", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local bar = AbilityBar.new(gui) :: AbilityBar.AbilityBar
			local button = root.Abilities.Ability1Btn :: GuiButton
			local plate = root.Abilities.Ability1Btn.Plate :: ImageLabel
			local scale = button:FindFirstChild("UiFxScale") :: UIScale
			local burst = button:FindFirstChild("InkBurst") :: ImageLabel
			t.expect(burst ~= nil).toBe(true)
			t.expect(burst.Archivable).toBe(false)
			t.expect(burst.Visible).toBe(false)
			t.expect(burst.ZIndex < plate.ZIndex).toBe(true) -- behind the plate
			t.expect(burst.Image).toBe(InkSplat.Art.Splats[1])
			t.expect(burst.Size.X.Scale).toBeCloseTo(plate.Size.X.Scale * 1.35, 1e-4)
			local frame = abilityFrame()
			frame.SpecialReady = true
			frame.SpecialCharge = 1
			bar:Step(frame) -- ready
			frame.Now = 5
			frame.SpecialReady = false
			frame.SpecialCharge = 0
			bar:Step(frame) -- used (its lock starts when the special ends): the shade snaps full
			t.expect(bar:Inspect().Slots[1].State).toBe("Charging")
			t.expect(bar:Inspect().Slots[1].Fill).toBe(1)
			frame.Now = 5 + InkSplat.scaled(0.05)
			bar:Step(frame)
			t.expect(scale.Scale).toBeCloseTo(0.93, 1e-3)
			frame.Now = 5 + InkSplat.scaled(0.12)
			bar:Step(frame)
			t.expect(scale.Scale).toBeCloseTo(1.06, 1e-3)
			-- the burst lands 0.04 s after the use, in the player's ink (shaded: light top, the ink, dark bottom)
			frame.Now = 5 + 0.04 + InkSplat.scaled(0.08)
			bar:Step(frame)
			t.expect(burst.Visible).toBe(true)
			t.expect(burst.ImageTransparency).toBeCloseTo(1 - 0.9, 1e-3)
			t.expect(bar:Inspect().Slots[1].Burst).toBeCloseTo(0.9, 1e-3)
			local shade = burst:FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(rgb(shade.Color.Keypoints[2].Value)).toBe(rgb(INK))
			-- then it is gone and the slot at rest
			frame.Now = 5 + 0.04 + InkSplat.burstEnd() + 0.05
			bar:Step(frame)
			t.expect(burst.Visible).toBe(false)
			t.expect(scale.Scale).toBe(1)
			-- a splat is no use: SpecialReady going false with the death neither presses nor bursts
			frame.Now = 9
			frame.SpecialReady = true
			bar:Step(frame)
			frame.Now = 10
			frame.Alive = false
			frame.Visible = false
			frame.SpecialReady = false
			bar:Step(frame)
			frame.Now = 10 + 0.04 + InkSplat.scaled(0.08)
			frame.Alive = true
			frame.Visible = true
			bar:Step(frame)
			t.expect(burst.Visible).toBe(false)
			bar:Destroy()
			host:Destroy()
		end)

		it("the lock's seconds: each new second stamps from x1.45 (frame-stepped); the shade drains as today", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local bar = AbilityBar.new(gui) :: AbilityBar.AbilityBar
			local seconds = root.Abilities.Ability1Btn.Seconds :: GuiObject
			local frame = abilityFrame()
			frame.SpecialLockedUntil = 104.5 -- 4.5 s left: "5"
			bar:Step(frame)
			local slot = bar:Inspect().Slots[1]
			t.expect(slot.Seconds).toBe(5)
			t.expect(slot.Fill).toBe(0.9)
			local stamp = seconds:FindFirstChild("HudPop") :: UIScale
			t.expect(stamp.Scale).toBeCloseTo(1.45, 1e-3) -- its first frame
			t.expect(uiScales(seconds)).toBe(1)
			frame.Now = 1 + InkSplat.scaled(STAMP.Hit) -- the stamp's hit: x0.96
			bar:Step(frame)
			t.expect(stamp.Scale).toBeCloseTo(STAMP.Peak, 1e-3)
			frame.Now = 1 + HudMotion.stampEnd() + 0.02
			bar:Step(frame)
			t.expect(stamp.Scale).toBe(1)
			-- the next second stamps again
			frame.Now = 2
			frame.ServerNow = 100.6 -- 3.9 s left: "4"
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].Seconds).toBe(4)
			t.expect(stamp.Scale).toBeCloseTo(1.45, 1e-3)
			frame.Now = 2.2
			bar:Step(frame)
			t.expect(stamp.Scale).toBeCloseTo(InkSplat.land(0.2, STAMP, 1, 1.45).Scale, 1e-3)
			-- the same second: no new stamp
			frame.Now = 2.9
			frame.ServerNow = 100.9
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].Seconds).toBe(4)
			t.expect(stamp.Scale).toBe(1)
			t.expect(AbilityBar.secondsScale(0, false)).toBe(1.45)
			t.expect(AbilityBar.secondsScale(0.2, true)).toBe(1)
			bar:Destroy()
			host:Destroy()
		end)

		it("presence: the HUD's re-landing poses each slot on its one UIScale and turn; the F cap takes AbilityKey", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: any
			local motion = HudMotion.new({ Reduced = function(): boolean
				return false
			end })
			local bar = AbilityBar.new(gui, { Motion = motion }) :: AbilityBar.AbilityBar
			local buttons: { GuiButton } = { root.Abilities.Ability1Btn, root.Abilities.Ability2Btn, root.Abilities.Ability3Btn }
			local turns = {}
			for index, button in buttons do
				turns[index] = button.Rotation
			end
			local keycap = root.Abilities.Ability1Btn.KeyHint.Keycap :: GuiObject
			local frame = abilityFrame()
			frame.SpecialLockedUntil = 105 -- locked: no ready on the way
			frame.Now = 9
			bar:Step(frame) -- no cue yet: at rest
			for _, button in buttons do
				t.expect((button:FindFirstChild("UiFxScale") :: UIScale).Scale).toBe(1)
			end
			motion:Reland(10) -- the respawn's reveal
			local now = 10 + HudMotion.RelandSteps.Ability1.Delay + 0.1
			frame.Now = now
			bar:Step(frame)
			for index, button in buttons do
				local pose = motion:Pose("Ability" .. index, now)
				t.expect((button:FindFirstChild("UiFxScale") :: UIScale).Scale).toBeCloseTo(math.max(pose.Scale, 0.001), 1e-4)
				t.expect(button.Rotation).toBeCloseTo(turns[index] + pose.Rotation, 1e-3)
				t.expect(uiScales(button)).toBe(1)
			end
			-- slot 1 landing, slot 3 not out yet
			t.expect((buttons[1]:FindFirstChild("UiFxScale") :: UIScale).Scale > 0.5).toBe(true)
			t.expect((buttons[3]:FindFirstChild("UiFxScale") :: UIScale).Scale < 0.01).toBe(true)
			-- the F cap lands with AbilityKey (a Dot, after the slots)
			local keyNow = 10 + HudMotion.RelandSteps.AbilityKey.Delay + 0.1
			frame.Now = keyNow
			bar:Step(frame)
			local pop = keycap:FindFirstChild("HudPop") :: UIScale
			t.expect(pop.Scale).toBeCloseTo(motion:Pose("AbilityKey", keyNow).Scale, 1e-4)
			-- all at rest once the re-landing is over
			frame.Now = 10 + HudMotion.RelandLength + 0.1
			bar:Step(frame)
			for index, button in buttons do
				t.expect((button:FindFirstChild("UiFxScale") :: UIScale).Scale).toBe(1)
				t.expect(button.Rotation).toBeCloseTo(turns[index], 1e-3)
			end
			t.expect(pop.Scale).toBe(1)
			bar:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("the Redesign gate", function()
		it("a copy without the attribute keeps today's motion: the call-out slides in, no shine band, no burst", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			gui:SetAttribute("Redesign", nil)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts:Inspect().Redesign).toBeNil()
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local home = callout.Position
			callouts:Step(at(1), state({ Remaining = 60.2 }))
			callouts:Step(at(1.5), state({ Remaining = 59.7 }))
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			t.expect(callout.Position.X.Scale > home.X.Scale + 0.01).toBe(true) -- today's slide from the right
			local pill = (root:FindFirstChild("SpecialPrompt") :: Instance):FindFirstChild("Pill") :: Instance
			t.expect(pill:FindFirstChild("HudShine")).toBeNil()
			local bar = AbilityBar.new(gui) :: AbilityBar.AbilityBar
			t.expect(bar:Inspect().Redesign).toBeNil()
			local button = (root:FindFirstChild("Abilities") :: Instance):FindFirstChild("Ability1Btn") :: Instance
			t.expect(button:FindFirstChild("InkBurst")).toBeNil()
			t.expect(button:FindFirstChild("UiFxScale")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)
	end)

	------------------------------------------------------------------------------------------------
	-- (2026-10-16) GameplayHUDNew: the countdown, the team call-out, the as-drawn arc, the points feed's switch
	------------------------------------------------------------------------------------------------

	local newTemplate, newWhy = hudNewTemplate()
	local itNew: (string, () -> ()) -> () = if newTemplate ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. newWhy .. "]", function() end)
		end
	-- (2026-10-21) the team call-out cases: a template whose call-out takes team words (teamCalloutTemplate)
	local calloutTemplate, calloutWhy = teamCalloutTemplate()
	local itCallout: (string, () -> ()) -> () = if calloutTemplate ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. calloutWhy .. "]", function() end)
		end

	-- A detached copy of the new HUD, shaped like the lead's template (Layout, Redesign, Countdown.Number,
	-- IncomingShot > Indicator with NoTint): the draft / live template already is; the raw import gets reshaped.
	local function newCopy(host: Instance, source: ScreenGui?): (ScreenGui, Instance)
		local gui = ScreenCloner.CloneScreen((source or newTemplate) :: ScreenGui, host) -- (2026-10-21) source: another template
		gui:SetAttribute("Layout", "GameplayHUDNew")
		gui:SetAttribute("Redesign", true)
		local root = gui:FindFirstChild("Screen") :: Instance
		local countdown = root:FindFirstChild("Countdown") :: Instance
		local count = countdown:FindFirstChild("Count")
		if count ~= nil and countdown:FindFirstChild("Number") == nil then
			count.Name = "Number"
		end
		local shot = root:FindFirstChild("IncomingShot")
		if shot ~= nil and shot:IsA("ImageLabel") then
			local holder = Instance.new("Frame")
			holder.Name = "IncomingShot"
			holder.BackgroundTransparency = 1
			holder.AnchorPoint = shot.AnchorPoint
			holder.Position = shot.Position
			holder.Size = shot.Size
			shot.Name = "Indicator"
			shot.Position = UDim2.fromScale(0.5, 0.5)
			shot.Size = UDim2.fromScale(1, 1)
			shot.Parent = holder
			holder.Parent = root
		end
		local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: Instance
		if indicator:GetAttribute("NoTint") == nil then
			indicator:SetAttribute("NoTint", true)
		end
		return gui, root
	end

	t.describe("(2026-10-16) GameplayHUDNew countdown", function()
		itNew("the clock's red ring while it counts; the box stamps on and pulses each second; the number stamps; pale red from 3; it bursts at 0", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			local ring = countdown:FindFirstChild("Ring") :: ImageLabel
			local number = countdown:FindFirstChild("Number") :: GuiObject
			local digits = textOf(number)
			t.expect(callouts:Inspect().CountdownLook).toBe("HudNew")
			local authored = countdown:GetAttribute("RingTint")
			local tint = if typeof(authored) == "Color3" then authored:ToHex() else "ff4b4b" -- the clock's red by default
			callouts:Step(at(1), state({ Remaining = 10.4 }))
			t.expect(countdown.Visible).toBe(false)
			callouts:Step(at(2), state({ Remaining = 9.9 }))
			local seen = callouts:Inspect()
			t.expect(seen.Countdown).toBe("10")
			t.expect(seen.CountdownRing).toBe(tint)
			t.expect(ring.ImageColor3:ToHex()).toBe(tint)
			-- its first frame: the box at the Stamp's x1.6 (and the second's x1.08 pulse), the number at x1.6
			local box = countdown:FindFirstChild("PolishScale") :: UIScale
			local numberScale = number:FindFirstChild("PolishScale") :: UIScale
			local first = HudCallouts.newCountdownLook(0, 0, nil, false)
			t.expect(first.Scale).toBeCloseTo(STAMP.From * 1.08, 1e-3)
			t.expect(box.Scale).toBeCloseTo(first.Scale, 1e-3)
			t.expect(numberScale.Scale).toBeCloseTo(STAMP.From, 1e-3)
			-- landed (the Stamp at half speed: 0.36 s), the pulse dying away, the number settling
			callouts:Step(at(2.4), state({ Remaining = 9.5 }))
			t.expect(box.Scale).toBeCloseTo(1 + 0.08 * math.exp(-0.4 * 7), 1e-3)
			t.expect(numberScale.Scale).toBeCloseTo(InkSplat.land(0.4 * InkSplat.TimeScale, STAMP, 1).Scale, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(0, 1e-3)
			-- the next second: the number stamps from x1.6 again and the box pulses x1.08
			callouts:Step(at(3), state({ Remaining = 8.9 }))
			t.expect(callouts:Inspect().Countdown).toBe("9")
			t.expect(numberScale.Scale).toBeCloseTo(STAMP.From, 1e-3)
			t.expect(box.Scale).toBeCloseTo(1.08, 1e-3)
			t.expect(callouts:Inspect().CountdownRed).toBe(false)
			-- from 3 the number is pale red; the ring stays the clock's red
			callouts:Step(at(9), state({ Remaining = 2.9 }))
			t.expect(callouts:Inspect().Countdown).toBe("3")
			t.expect(callouts:Inspect().CountdownRed).toBe(true)
			t.expect(digits.TextColor3:ToHex()).toBe(HudCallouts.HotNumber:ToHex())
			t.expect(ring.ImageColor3:ToHex()).toBe(tint)
			-- 0: "0" shows, the box grows to x1.5 while it fades over 0.5 s, a white ink ring bursts out of it
			callouts:Step(at(12), state({ Remaining = 0 }))
			seen = callouts:Inspect()
			t.expect(seen.Countdown).toBe("0")
			t.expect(seen.CountdownBurst).toBe(true)
			local burst = root:FindFirstChild("CountdownBurst") :: Frame
			t.expect(burst).never.toBeNil()
			callouts:Step(at(12.25), state({ Remaining = 0 }))
			t.expect(box.Scale).toBeCloseTo(1.25, 1e-3)
			t.expect(digits.TextTransparency).toBeCloseTo(0.5, 1e-2)
			t.expect(burst.Visible).toBe(true)
			t.expect((burst:FindFirstChildOfClass("UIStroke") :: UIStroke).Color:ToHex()).toBe("ffffff")
			callouts:Step(at(12.6), state({ Remaining = 0 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(countdown.Visible).toBe(false)
			t.expect(burst.Visible).toBe(false)
			-- overtime / a new round's clock: no countdown, and a clock jumping back above 10 never bursts
			callouts:Step(at(20), state({ Remaining = 5.5 }))
			t.expect(callouts:Inspect().Countdown).toBe("6")
			callouts:Step(at(20.5), state({ Remaining = 120 }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			t.expect(callouts:Inspect().CountdownBurst).toBe(false)
			callouts:Step(at(21), state({ Remaining = 5, Overtime = true }))
			t.expect(callouts:Inspect().Countdown).toBeNil()
			callouts:Destroy()
			t.expect(root:FindFirstChild("CountdownBurst")).toBeNil()
			host:Destroy()
		end)

		itNew("Countdown.RingTint picks the ring's colour; RingTint = false keeps the old look on the new layout", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local countdown = root:FindFirstChild("Countdown") :: GuiObject
			countdown:SetAttribute("RingTint", Color3.fromHex("#00c8ff"))
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:Step(at(1), state({ Remaining = 9.9 }))
			t.expect(callouts:Inspect().CountdownRing).toBe("00c8ff")
			callouts:Destroy()
			local _, other = newCopy(host)
			local otherCountdown = other:FindFirstChild("Countdown") :: GuiObject
			otherCountdown:SetAttribute("RingTint", false)
			local old = HudCallouts.new(other) :: HudCallouts.HudCallouts
			t.expect(old:Inspect().CountdownLook).toBeNil()
			t.expect(other:FindFirstChild("CountdownBurst")).toBeNil()
			old:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew call-out", function()
		itCallout("TeamCallout: 'Magenta' stamps in its ink over a slime blob, 'Took Your Flag!' slides in 70 px; one centred line; 2.6 s, then it drips away", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host, calloutTemplate)
			UiFx.Configure({ ReducedMotion = false })
			InkSplat.Configure({ Tier = function(): string
				return "High"
			end })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local team = callout:FindFirstChild("Team") :: GuiObject
			local rest = callout:FindFirstChild("Rest") :: GuiObject
			local home = callout.Position
			local authoredBlob = callout:FindFirstChild("Blob") ~= nil
			t.expect(callout:FindFirstChild("Label")).toBeNil()
			t.expect(callouts:Inspect().CalloutLook).toBe("HudNew")
			local ink = Color3.fromHex("#e02cd8")
			callouts:TeamCallout("Magenta", ink, "Took Your Flag!", 1)
			callouts:Step(at(1), state())
			local seen = callouts:Inspect()
			t.expect(seen.Callout).toBe("Magenta Took Your Flag!")
			t.expect(seen.CalloutTeam).toBe("Magenta")
			t.expect(seen.CalloutRest).toBe("Took Your Flag!")
			t.expect(seen.CalloutInk).toBe(ink:ToHex())
			-- the team word in its ink (light -> ink -> dark), the rest as authored
			local teamText = textOf(team)
			t.expect(teamText.Text).toBe("Magenta")
			t.expect(textOf(rest).Text).toBe("Took Your Flag!")
			local gradient = teamText:FindFirstChildOfClass("UIGradient")
			if gradient ~= nil then
				t.expect(gradient.Color.Keypoints[2].Value:ToHex()).toBe(ink:ToHex())
				t.expect(gradient.Color.Keypoints[1].Value:ToHex()).toBe(HudCallouts.inkGradient(ink).Keypoints[1].Value:ToHex())
			else
				t.expect(teamText.TextColor3:ToHex()).toBe(ink:ToHex())
			end
			-- one line centred on the call-out: the team word ends a space before the rest begins
			local constraint = callout:FindFirstChildOfClass("UIAspectRatioConstraint")
			local aspect = if constraint ~= nil then constraint.AspectRatio else 666 / 91
			local line = HudCallouts.calloutLine("Magenta", "Took Your Flag!", team.Size.Y.Scale, aspect)
			t.expect((line.TeamRight - line.TeamWidth + line.RestLeft + line.RestWidth) / 2).toBeCloseTo(0.5, 1e-4)
			t.expect(line.RestLeft > line.TeamRight).toBe(true)
			t.expect(team.Position.X.Scale + team.Size.X.Scale * (1 - team.AnchorPoint.X)).toBeCloseTo(line.TeamRight, 1e-4)
			t.expect(team.Size.X.Scale >= line.TeamWidth).toBe(true)
			t.expect(rest.Size.X.Scale >= line.RestWidth).toBe(true)
			t.expect(teamText.TextXAlignment).toBe(Enum.TextXAlignment.Right)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Left)
			-- its first frame: the word at x1.6, the rest 70 px to the right and not out yet
			local slam = team:FindFirstChild("SlamScale") :: UIScale
			t.expect(slam.Scale).toBeCloseTo(STAMP.From, 1e-3)
			local px = 1 / (91 * aspect)
			local function restLeft(): number
				return rest.Position.X.Scale - rest.Size.X.Scale * rest.AnchorPoint.X
			end
			t.expect(restLeft()).toBeCloseTo(line.RestLeft + 70 * px, 1e-4)
			t.expect(textOf(rest).TextTransparency).toBeCloseTo(1, 1e-3)
			-- 7 droplets fly off the blob (High graphics)
			local layer = root:FindFirstChild("InkFx") :: Instance
			local drops = 0
			for _, child in layer:GetChildren() do
				if child.Name == "Droplet" then
					drops += 1
				end
			end
			t.expect(drops).toBe(7)
			-- 0.2 s: the slime blob at its strongest (42 %) behind the word, in its ink
			callouts:Step(at(1.2), state())
			local blob = callout:FindFirstChild("Blob") :: ImageLabel
			t.expect(blob.Visible).toBe(true)
			t.expect(blob.ImageColor3:ToHex()).toBe(ink:ToHex())
			t.expect(blob.ImageTransparency).toBeCloseTo(1 - 0.42, 1e-3)
			t.expect(blob.Position.X.Scale).toBeCloseTo(line.TeamCentre, 1e-4)
			-- 0.4 s: the word has landed, the rest is in place
			callouts:Step(at(1.4), state())
			t.expect(slam.Scale).toBeCloseTo(1, 1e-3)
			t.expect(team.Rotation).toBeCloseTo(0, 1e-3)
			t.expect(restLeft()).toBeCloseTo(line.RestLeft, 1e-4)
			t.expect(textOf(rest).TextTransparency).toBeCloseTo(0, 1e-3)
			-- it holds 2.6 s from its start; then it drips away: halfway it has fallen 6.5 px at half strength
			callouts:Step(at(3.5), state())
			t.expect(callout.Position).toBe(home)
			t.expect(blob.Visible).toBe(false) -- the blob went long ago (0.9 s)
			callouts:Step(at(1 + HudCallouts.CalloutHold + HudCallouts.CalloutDrip / 2), state())
			t.expect(callout.Position.Y.Scale).toBeCloseTo(home.Y.Scale + 26 * 0.25 / 91 * callout.Size.Y.Scale, 1e-5)
			t.expect(teamText.TextTransparency).toBeCloseTo(0.5, 1e-2)
			callouts:Step(at(1 + HudCallouts.CalloutHold + HudCallouts.CalloutDrip + 0.05), state())
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect(callout.Visible).toBe(false)
			callouts:Destroy()
			if not authoredBlob then
				t.expect(callout:FindFirstChild("Blob")).toBeNil() -- the runtime blob goes with it
			end
			host:Destroy()
		end)

		itCallout("the other call-outs show in Rest alone, centred, without the blob: '1 Minute Left!', QUEST COMPLETE!", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host, calloutTemplate)
			UiFx.Configure({ ReducedMotion = false })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local team = callout:FindFirstChild("Team") :: GuiObject
			local rest = callout:FindFirstChild("Rest") :: GuiObject
			callouts:Step(at(1), state({ Remaining = 60.2 }))
			callouts:Step(at(2), state({ Remaining = 59.8 }))
			local seen = callouts:Inspect()
			t.expect(seen.Callout).toBe("1 Minute Left!")
			t.expect(seen.CalloutTeam).toBeNil()
			t.expect(seen.CalloutRest).toBe("1 Minute Left!")
			t.expect(team.Visible).toBe(false)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Center)
			-- once it has slid in (0.36 s), its words sit centred on the call-out
			callouts:Step(at(2.5), state({ Remaining = 59.4 }))
			t.expect(rest.Position.X.Scale - rest.Size.X.Scale * (rest.AnchorPoint.X - 0.5)).toBeCloseTo(0.5, 1e-4)
			local blob = callout:FindFirstChild("Blob") :: ImageLabel
			t.expect(blob.Visible).toBe(false)
			t.expect(callout.Visible).toBe(true)
			-- the quest call-out takes the free slot: its title in Rest
			callouts:QuestComplete({ Key = "q1", Text = "Splat 5 enemies", Amount = 500, Kind = "Coins" }, 10)
			callouts:Step(at(10), state({ Remaining = 40 }))
			seen = callouts:Inspect()
			t.expect(seen.Callout).toBe(HudCallouts.QuestTitle)
			t.expect(seen.CalloutRest).toBe(HudCallouts.QuestTitle)
			t.expect((seen.Quest :: any).Title).toBe(HudCallouts.QuestTitle)
			-- a team call-out after it: the team word comes back, left of the rest
			callouts:TeamCallout("Lime", Color3.fromHex("#a6f01a"), "Captured The Flag!", 11)
			callouts:Step(at(11), state({ Remaining = 39 }))
			t.expect(callouts:Inspect().Callout).toBe("Lime Captured The Flag!")
			t.expect(team.Visible).toBe(true)
			t.expect(textOf(rest).TextXAlignment).toBe(Enum.TextXAlignment.Left)
			callouts:Destroy()
			host:Destroy()
		end)

		it("TeamCallout on a call-out with a Label (the parked templates): the whole line in the Label, today's motion", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			UiFx.Configure({ ReducedMotion = false })
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local seen = callouts:Inspect()
			t.expect(seen.CalloutLook).toBeNil()
			t.expect(seen.CountdownLook).toBeNil()
			callouts:TeamCallout("Magenta", Color3.fromHex("#e02cd8"), "Took Your Flag!", 1)
			callouts:Step(at(1.5), state())
			t.expect(callouts:Inspect().Callout).toBe("Magenta Took Your Flag!")
			local label = (root:FindFirstChild("Callout") :: Instance):FindFirstChild("Label") :: Instance
			t.expect(textOf(label).Text).toBe("Magenta Took Your Flag!")
			t.expect(root:FindFirstChild("CountdownBurst")).toBeNil()
			callouts:Destroy()
			host:Destroy()
		end)

		t.it("inkName: the palette's ink name for a team (by palette, its Id or the team's ink)", function()
			t.expect(HudCallouts.inkName(2, "LimeMagenta")).toBe("Magenta")
			t.expect(HudCallouts.inkName(1, "LimeMagenta")).toBe("Lime")
			t.expect(HudCallouts.inkName(1)).toBe("Tangerine") -- TeamConfig.DefaultPaletteId
			t.expect(HudCallouts.inkName(2, Color3.fromHex("#e02cd8"))).toBe("Magenta")
			t.expect(HudCallouts.inkName(2, Color3.fromHex("#2a52ff"))).toBe("Sea") -- the colourblind palette
			t.expect(HudCallouts.inkName(2, TeamConfig.Palettes[3])).toBe("Grape")
			t.expect(HudCallouts.inkName(3, "LimeMagenta")).toBe("")
			t.expect(HudCallouts.inkName(1, "NoSuchPalette")).toBe("")
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew damage arc", function()
		local function arcImage(stage: Instance): ImageLabel?
			local layer = stage:FindFirstChild("DamageArcs")
			for _, child in (if layer ~= nil then layer:GetChildren() else {}) do
				if child:IsA("ImageLabel") and child.Visible then
					return child
				end
			end
			return nil
		end

		local function camera(): Camera
			local made = Instance.new("Camera")
			made.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1))
			return made
		end

		itNew("NoTint: the pink arc as drawn for every shooter; it pops 0.55 -> 1.08 -> 1 about the ring's centre with a jelly wobble", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			indicator:SetAttribute("NoTint", true) -- (lead, 2026-10-16) the as-drawn switch (the live arc wears the shooter's ink)
			local drawn = indicator.ImageColor3:ToHex()
			-- this case checks the pop itself: on by default with NoTint (a template switching it off is switched on here)
			local defaultPop = indicator:GetAttribute("JellyPop") == nil
			if not defaultPop then
				indicator:SetAttribute("JellyPop", true)
			end
			-- (the template's ring and size: its RingRadius / DW / DH, else the live ring and the old arrow's size)
			local radius = DamageArcs.indicatorStyle(indicator).Radius
			local size = DamageArcs.indicatorSize(indicator)
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = camera()
			local function step(now: number)
				overlay:Step({ Now = now, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			end
			local seen = overlay:Inspect()
			t.expect(seen.Tinted).toBe(false)
			t.expect(seen.JellyPop).toBe(true)
			local ringPx = indicator:GetAttribute("RingRadius")
			t.expect(seen.RingRadius).toBeCloseTo(if type(ringPx) == "number" and ringPx > 0 then ringPx else DamageArcs.Geometry.Radius * DamageArcs.Geometry.LayerScale * 1080, 0.06)
			local cobalt = Color3.fromHex("#2f5bff")
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1) -- straight ahead
			step(1) -- it fades in from its next frame
			step(1.05)
			local row = overlay:Inspect().Arcs[1]
			t.expect(row.Tint).toBe(drawn) -- never the shooter's ink
			t.expect(row.Jelly).toBeCloseTo(DamageArcs.JellyFrom, 1e-3)
			-- it comes out from the crosshair: its middle at 0.55 of the ring's radius
			local image = arcImage(stage) :: ImageLabel
			t.expect(image.Position.X.Scale).toBeCloseTo(0.5, 1e-4)
			t.expect(image.Position.Y.Scale).toBeCloseTo(0.5 - radius * DamageArcs.JellyFrom, 1e-4)
			-- and at 0.55 of its drawn size (DW x DH)
			t.expect(image.Size.X.Scale).toBeCloseTo(size.X * DamageArcs.JellyFrom, 1e-4)
			t.expect(image.Size.Y.Scale).toBeCloseTo(size.Y * DamageArcs.JellyFrom, 1e-4)
			-- the peak (0.18 s): x1.08 with the wobble
			step(1.05 + 0.18)
			local s, w = DamageArcs.jelly(0.18, DamageArcs.JellyFrom)
			t.expect(s).toBeCloseTo(DamageArcs.JellyPeak, 1e-6)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(s * w, 1e-3)
			-- settled, still as drawn
			step(1.05 + 1.5)
			row = overlay:Inspect().Arcs[1]
			t.expect(math.abs(row.Jelly - 1) < 0.01).toBe(true)
			t.expect(row.Tint).toBe(drawn)
			-- a hit while it shows re-pops it from 0.9 (and a hit during that pop doesn't restart it)
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 10, 2.6)
			step(2.6)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(DamageArcs.JellyAgain, 1e-3)
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 10, 2.7)
			step(2.7)
			local again, wobble = DamageArcs.jelly(0.1, DamageArcs.JellyAgain)
			t.expect(overlay:Inspect().Arcs[1].Jelly).toBeCloseTo(again * wobble, 1e-3)
			-- the live rules stay: it lingers (6 s at 80 %) and fades when the shooter is splatted
			step(2.7 + 4)
			t.expect(overlay:Inspect().Count).toBe(1)
			overlay:Step({ Now = 7, Dt = 1 / 60, Camera = view, Origin = Vector3.zero, Alive = function(_id: number): boolean?
				return false
			end })
			overlay:Step({ Now = 7.5, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			t.expect(overlay:Inspect().Count).toBe(0)
			overlay:Destroy()
			host:Destroy()
		end)

		itNew("RingRadius puts the arc where the frame draws it; JellyPop = false keeps today's pop; without NoTint it is tinted as today", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			UiFx.Configure({ ReducedMotion = false })
			local indicator = (root:FindFirstChild("IncomingShot") :: Instance):FindFirstChild("Indicator") :: ImageLabel
			indicator:SetAttribute("NoTint", true) -- (lead, 2026-10-16) the as-drawn switch (the live arc wears the shooter's ink)
			local drawn = indicator.ImageColor3:ToHex()
			indicator:SetAttribute("RingRadius", 67.5)
			indicator:SetAttribute("JellyPop", false)
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = camera()
			local seen = overlay:Inspect()
			t.expect(seen.RingRadius).toBe(67.5)
			t.expect(seen.JellyPop).toBe(false)
			t.expect(seen.Tinted).toBe(false)
			local cobalt = Color3.fromHex("#2f5bff")
			overlay:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1)
			overlay:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			overlay:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			local image = arcImage(stage) :: ImageLabel
			t.expect(image.Position.Y.Scale).toBeCloseTo(0.5 - 67.5 / (DamageArcs.Geometry.LayerScale * 1080), 1e-4)
			local row = overlay:Inspect().Arcs[1]
			t.expect(row.Jelly).toBeNil()
			t.expect(row.Tint).toBe(drawn)
			overlay:Destroy()
			-- the parked templates' white arrow (no NoTint): the shooter's ink, no jelly, today's ring
			indicator:SetAttribute("NoTint", nil)
			indicator:SetAttribute("JellyPop", nil)
			indicator:SetAttribute("RingRadius", nil)
			local tinted = DamageArcs.new(stage, { Indicator = indicator })
			seen = tinted:Inspect()
			t.expect(seen.Tinted).toBe(true)
			t.expect(seen.JellyPop).toBe(false)
			tinted:OnDamage(4, Vector3.new(0, 0, -20), cobalt, 40, 1)
			tinted:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			tinted:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
			t.expect(tinted:Inspect().Arcs[1].Tint).toBe(cobalt:ToHex())
			local arc = arcImage(stage) :: ImageLabel
			t.expect(arc.Position.Y.Scale).toBeCloseTo(0.5 - DamageArcs.Geometry.Radius, 1e-4)
			tinted:Destroy()
			host:Destroy()
		end)

		t.it("jelly: 0.55 -> 1.08 at 0.18 s -> 1 at 0.38 s; the wobble dies away", function()
			local s0, w0 = DamageArcs.jelly(0)
			t.expect(s0).toBeCloseTo(0.55, 1e-6)
			t.expect(w0).toBeCloseTo(1, 1e-6)
			t.expect((DamageArcs.jelly(0.18))).toBeCloseTo(1.08, 1e-6)
			t.expect((DamageArcs.jelly(0.38))).toBeCloseTo(1, 1e-6)
			local s9, w9 = DamageArcs.jelly(9)
			t.expect(s9).toBe(1)
			t.expect(w9).toBe(1)
			local _, w1 = DamageArcs.jelly(0.08)
			t.expect(math.abs(w1 - 1) > 0.03).toBe(true) -- it wobbles early on
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew points feed switch", function()
		t.it("SetPointsFeedEnabled(false): no '+5p' feed for splats / assists, damage numbers stay; PointsFeedOnHudNew = true overrides", function()
			local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
			local template = if folder ~= nil then folder:FindFirstChild("CombatTextScreen") else nil
			if template == nil or not template:IsA("ScreenGui") then
				t.fail("no CombatTextScreen template")
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(template, host)
			local screen = CombatTextScreen.new(gui)
			local camera = workspace.CurrentCamera
			local magenta = Color3.fromHex("#e02cd8")
			local reward = KillRewards.forSplat(false, 1, nil)
			t.expect(screen:Inspect().FeedEnabled).toBe(true) -- on by default
			screen:SetPointsFeedEnabled(false)
			screen:OnHit(7, 30, "Body", Vector3.new(0, 5, 0), false, false, 1)
			screen:OnKill(7, "P7", reward, 1.1, magenta)
			screen:OnAssist(9, KillRewards.forAssist(nil), 1.2, magenta)
			screen:Step({ Dt = 1 / 60, Now = 1.3, Camera = camera })
			local view = screen:Inspect()
			t.expect(view.FeedEnabled).toBe(false)
			t.expect(view.FeedShown).toBe(false)
			t.expect(view.FeedSkipped).toBe(2)
			t.expect(view.ActiveNumbers).toBe(1) -- the damage number stays
			-- back on: it shows; switched off while it shows: it goes at once
			screen:SetPointsFeedEnabled(true)
			screen:OnKill(8, "P8", reward, 2, magenta)
			screen:Step({ Dt = 1 / 60, Now = 2.1, Camera = camera })
			t.expect(screen:Inspect().FeedShown).toBe(true)
			screen:SetPointsFeedEnabled(false)
			t.expect(screen:Inspect().FeedShown).toBe(false)
			-- the rollback: the module's PointsFeedOnHudNew = true keeps the feed on whatever MatchHud asks
			local module = MatchHudFolder.Screens.CombatTextScreen
			local before = module:GetAttribute("PointsFeedOnHudNew")
			module:SetAttribute("PointsFeedOnHudNew", true)
			local ok, problem = pcall(function()
				t.expect(screen:Inspect().FeedEnabled).toBe(true)
				screen:OnKill(10, "P10", reward, 5, magenta)
				screen:Step({ Dt = 1 / 60, Now = 5.1, Camera = camera })
				t.expect(screen:Inspect().FeedShown).toBe(true)
			end)
			module:SetAttribute("PointsFeedOnHudNew", before)
			host:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
