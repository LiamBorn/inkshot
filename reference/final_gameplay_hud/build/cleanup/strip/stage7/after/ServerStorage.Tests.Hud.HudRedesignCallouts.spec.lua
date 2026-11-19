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
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 / HUDNew / Trythis templates, the redesign
-- draft and the GameplayHUDNew import are gone: the V1 kit cases (call-outs, countdown and pill on the V1 parts, the
-- V1 AbilityBar, the Redesign gate) and the team call-out cases (they only ran on the parked Trythis template; Final
-- shows team call-outs on its announcement plate) went with them. The GameplayHUDNew cases run on the live template.
-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts draws only today's countdown
-- and call-out: RingTint = false now means no countdown at all (the old look went); + 2 cases: the live template's
-- bind makes no red gradient / pill shine / slime blob, and an older template (a Label call-out, no ring tint, no
-- Redesign) binds with every part hidden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudCallouts = require(MatchHudFolder.Screens.HudCallouts)
local DamageArcs = require(MatchHudFolder.Screens.DamageArcs) -- (2026-10-16)
local CombatTextScreen = require(MatchHudFolder.Screens.CombatTextScreen) -- (2026-10-16)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards) -- (2026-10-16)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig) -- (2026-10-16)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(Client.UI.UiFx)
local InkSplat = require(Client.UI.InkSplat)

local STAMP = InkSplat.Presets.Stamp

-- (2026-10-16) The new HUD and where it came from, or nil and why there is none. (2026-10-28, old HUD cleanup) the live
-- template only: the parked HUDNew template and the GameplayHUDNew import are gone.
local function hudNewTemplate(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil, "no UI templates folder"
	end
	local live = folder:FindFirstChild("GameplayHUDScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
		return live, "GameplayHUDScreen"
	end
	return nil, "the live GameplayHUDScreen is not a GameplayHUDNew layout"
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

return function(t: TestKit.Context)
	t.afterEach(function()
		UiFx.ResetConfiguration()
		InkSplat.Configure({ Tier = nil })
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

		itNew("Countdown.RingTint picks the ring's colour; (2026-10-29) RingTint = false: no countdown at all, it stays hidden", function()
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
			otherCountdown.Visible = true -- (as an old template may have it authored)
			local old = HudCallouts.new(other) :: HudCallouts.HudCallouts
			t.expect(old:Inspect().CountdownLook).toBeNil()
			t.expect(other:FindFirstChild("CountdownBurst")).toBeNil()
			-- (2026-10-29, old HUD cleanup stage 7) the old look went: nothing draws it; it stays hidden and holds no spot
			for _, left in { 9.9, 5.5, 2.5, 0 } do
				old:Step(at(12 - left), state({ Remaining = left }))
				t.expect(otherCountdown.Visible).toBe(false)
				t.expect(old:Inspect().Countdown).toBeNil()
			end
			t.expect(other:GetAttribute("SpotCountdown")).toBe(false)
			old:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("(2026-10-16) GameplayHUDNew call-out", function()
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

	t.describe("(2026-10-29) what a template binds (old HUD cleanup stage 7)", function()
		-- (2026-10-29, old HUD cleanup stage 7) the live template: the bind makes today's parts only. The 10-11 redesign's
		-- red number gradient and pill shine and the 10-16 team call-out's slime blob were made here too (never shown on
		-- the Final template); they went with their looks
		itNew("(2026-10-29) on the live template the bind makes no red gradient, pill shine or slime blob, only today's parts", function()
			local host = Instance.new("Folder")
			local _, root = newCopy(host)
			local had: { [Instance]: boolean } = {}
			for _, part in root:GetDescendants() do
				had[part] = true
			end
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local made: { string } = {}
			for _, part in root:GetDescendants() do
				if not had[part] then
					table.insert(made, part.Name)
				end
			end
			t.expect(table.find(made, "CountdownBurst")).never.toBeNil() -- today's countdown: its burst ring
			for _, name in { "RedGradient", "HudShine", "Blob" } do
				t.expect(table.find(made, name)).toBeNil()
			end
			for _, name in { "KillBanner", "SpecialPrompt" } do
				t.expect((root:FindFirstChild(name) :: GuiObject).Visible).toBe(false)
			end
			callouts:Destroy()
			host:Destroy()
		end)

		-- (2026-10-29, old HUD cleanup stage 7) the old templates are .rbxm backups now (build/cleanup/backup/templates); one
		-- revived for a rollback still binds without an error and shows nothing half-drawn: a copy of the live template made
		-- to look like the 10-11 redesign / pre-redesign ones (no Design, Layout or Redesign; a Label in the call-out, so no
		-- ring tint and no one-line call-out), every part authored visible. Nothing draws its parts any more
		itNew("(2026-10-29) an older template (a Label call-out, no ring tint, no Redesign) binds: kill banner, pill, countdown and call-out stay hidden; nothing is made", function()
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(newTemplate :: ScreenGui, host)
			for _, name in { "Design", "Layout", "Redesign" } do
				gui:SetAttribute(name, nil)
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callout = root:FindFirstChild("Callout") :: GuiObject
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Parent = callout
			local parts: { GuiObject } = {}
			for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt" } do
				local part = root:FindFirstChild(name) :: GuiObject
				part.Visible = true
				table.insert(parts, part)
			end
			local made = #root:GetDescendants()
			UiFx.Configure({ ReducedMotion = false })
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			t.expect(callouts).never.toBeNil()
			t.expect(callouts:HasCallout()).toBe(false) -- MatchHud's toast line says "1 MINUTE LEFT!" instead
			t.expect(callouts:HasPrompt()).toBe(false) -- and shows the notifications
			local seen = callouts:Inspect()
			t.expect(seen.CountdownLook).toBeNil()
			t.expect(seen.CalloutLook).toBeNil()
			t.expect(seen.Final).toBeNil()
			callouts:Banner("Double Splat", "Chain", 1)
			callouts:Notify("GO!", 1, 2.6)
			callouts:TimeCallout(60, 1)
			callouts:QuestComplete({ Key = "q", Text = "Win 3 rounds", Amount = 500, Kind = "Coins" }, 1)
			for step = 0, 40 do
				callouts:Step(at(1 + step * 0.25), state({ Remaining = 11 - step * 0.25, SpecialReady = step > 2 }))
				for _, part in parts do
					t.expect(part.Visible).toBe(false)
				end
			end
			seen = callouts:Inspect()
			t.expect(seen.Countdown).toBeNil()
			t.expect(seen.Callout).toBeNil()
			t.expect(seen.Quest).toBeNil()
			t.expect(#root:GetDescendants()).toBe(made) -- no burst ring, quest labels, droplet layer or scales made
			t.expect(root:GetAttribute("SpotCallout")).toBeNil()
			t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
			callouts:Destroy()
			t.expect(#root:GetDescendants()).toBe(made)
			host:Destroy()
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
