--!strict
-- Hud/HudRedesignCallouts (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2, gated on the
-- screen's Redesign = true attribute): the 1 minute / 30 s call-outs, the last-10-s countdown and the notification
-- pill land and leave on the InkSplat kit (Screens/HudCallouts); the ability slots react to the special (ready, use,
-- the lock's seconds) and take MatchHud's HudMotion presence, each on ONE UIScale (Screens/AbilityBar). On DETACHED,
-- script-free copies of the redesigned GameplayHUDScreen: the live one once it carries Redesign, else
-- StarterGui.UI.Drafts.GameplayHUDScreen_Redesign; skipped (with the reason) while neither exists. A fake clock steps
-- every frame and only properties are read back, so nothing here needs Studio drawing.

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
end
