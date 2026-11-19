--!strict
-- Hud/CrosshairNew (2026-10-27, polish: reference/final_gameplay_hud/build/polish/crosshair/CHANGES.md; PLAN.md §16
-- "NewCrossHair" H1-H11, every recommended pick D38-D42) — CrosshairRig's "New" style: the Figma NewCrossHair
-- (CrosshairConfig.New) drawn for every gun when the Crosshair box has CrosshairStyle = "New". Benches on DETACHED frames
-- (a ScreenGui that is never parented) driven by a synthetic clock (frames of 1/240 s, no real waiting), like
-- Hud/CrosshairRig: the switch (the box's attribute and the module's NewStyle kill switch, live both ways); the rest
-- spots (the import's), each class's rest, the box scale; bloom and kick; aiming; the hit pinch and flash; the splat's
-- diamond, ring pop and ink burst (nothing crosses the ink arc); a gun switch (shrink in place, k never under 0.45, the
-- lines clear of the arc); squid (dim, the tilt turning the lines AND the arc, which keeps full strength); the arc's drawn
-- spot only in New; no hit ticks; the sniper's charge and the rocket's re-arm; the land (H1) and when it plays; `still`;
-- the player's settings. Then GameplayScreen on detached copies of the FinalV2 draft and of the live template: the
-- template's attribute alone switches it (the live box says "Rig" until the lead's swap, "New" after).
-- The module attribute NewStyle is set on the live CrosshairRig module for one check and always restored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local RigModule = MatchHudFolder.Screens.CrosshairRig
local CrosshairRig = require(RigModule)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local DT = 1 / 240
local STYLES: any = CrosshairConfig.Styles
local MOTION: any = CrosshairConfig.Motion
local LOOK: any = CrosshairConfig.Look
local ARC: any = CrosshairConfig.Arc
local NEW: any = CrosshairConfig.New
local INK = Color3.fromHex("#a6f01a") -- the gauge's colour (Lime): the splat's ink burst
local ORDER = { "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }
local GUNS: { [string]: string } = {
	Rifle = "InkAK",
	SMG = "GyreSplatling", -- (retired, still resolves to the SMG through its Splatling reticle)
	Sniper = "InkSniper",
	Explosive = "InkRPG",
	Shotgun = "InkShotgun",
	Pistol = "InkPistol",
}
local LINES = { "TL", "TR", "BR", "BL" }
local SIGNS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

type Bench = { Rig: any, Host: ScreenGui, Crosshair: Frame, Now: number, Input: { [string]: any }, Share: number }

-- A rig in a 200 x 200 "Crosshair" frame of a ScreenGui that is never parented (CrosshairStyle = "New" and GaugeStyle =
-- "Arc", the FinalV2 template's marks, unless told otherwise), kid form, `weaponId` in hand at its first-shot cone.
local function bench(weaponId: string?, style: string?, gauge: string?): Bench
	local host = Instance.new("ScreenGui")
	host.Name = "CrosshairNewSpec"
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.BackgroundTransparency = 1
	crosshair.Size = UDim2.fromOffset(200, 200)
	crosshair:SetAttribute("CrosshairStyle", if style == nil then "New" elseif style == "" then nil else style)
	crosshair:SetAttribute("GaugeStyle", if gauge == nil then "Arc" elseif gauge == "" then nil else gauge)
	crosshair.Parent = host
	local id = weaponId or "InkAK"
	return {
		Rig = CrosshairRig.new(crosshair),
		Host = host,
		Crosshair = crosshair,
		Now = 10,
		Share = 0.6,
		Input = {
			WeaponId = id,
			Spread = CrosshairRig.minSpread(id),
			Charge = 0,
			Zoom = 0,
			Hostile = false,
			Squid = false,
			Swim = 1,
			Lateral = 0,
			YawRate = 0,
			Reloading = false,
			Ammo = 30,
			Reduced = false,
		},
	}
end

-- Steps and renders `seconds` of frames (at least one) with the gauge up at the bench's share (the arc draws), after
-- applying `changes` (they stay); `each` sees every frame's Inspect(); `still` renders as if a fade owned the screen.
local function run(b: Bench, seconds: number, changes: { [string]: any }?, each: ((view: any) -> ())?, still: boolean?): any
	for key, value in changes or {} do
		b.Input[key] = value
	end
	local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
	for _ = 1, frames do
		b.Now += DT
		b.Rig:Step(b.Now, DT, table.clone(b.Input))
		b.Rig:SetGauge(b.Share, false, INK)
		b.Rig:SetGaugeAlpha(1)
		b.Rig:Render(b.Now, still == true)
		if each ~= nil then
			each(b.Rig:Inspect())
		end
	end
	return b.Rig:Inspect()
end

local function hold(weaponId: string): { [string]: any }
	return { WeaponId = weaponId, Spread = CrosshairRig.minSpread(weaponId) }
end

local function close(b: Bench)
	b.Rig:Destroy()
	b.Host:Destroy()
end

local function part(b: Bench, name: string): any
	return b.Rig:Inspect().Root:FindFirstChild(name)
end

local function shown(b: Bench, name: string): boolean
	local item = part(b, name)
	return item ~= nil and item.Visible == true
end

-- A part's centre and size in design px from the rig's centre (Scale of the 200 px box, plus any offset).
local function spot(item: GuiObject): (Vector2, Vector2)
	local p, s = item.Position, item.Size
	return Vector2.new((p.X.Scale - 0.5) * 200 + p.X.Offset, (p.Y.Scale - 0.5) * 200 + p.Y.Offset),
		Vector2.new(s.X.Scale * 200 + s.X.Offset, s.Y.Scale * 200 + s.Y.Offset)
end

local function turn(v: Vector2, degrees: number): Vector2
	local a = math.rad(degrees)
	return Vector2.new(v.X * math.cos(a) - v.Y * math.sin(a), v.X * math.sin(a) + v.Y * math.cos(a))
end

local function sameColor(a: Color3?, b: Color3?, tolerance: number?): boolean
	if a == nil or b == nil then
		return false
	end
	local e = tolerance or 2e-3
	return math.abs(a.R - b.R) <= e and math.abs(a.G - b.G) <= e and math.abs(a.B - b.B) <= e
end

local function anyShown(b: Bench, prefix: string): boolean
	for _, item in b.Rig:Inspect().Root:GetChildren() do
		if item:IsA("GuiObject") and item.Visible and string.sub(item.Name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- the ink arc where NewCrossHair draws it (Arc.Path + New.ArcOffset): 201 points from its bottom end up
local ARC_DRAWN: { Vector2 } = {}
for step = 0, 200 do
	local point = CrosshairRig.arcAt(step / 200)
	table.insert(ARC_DRAWN, point + NEW.ArcOffset)
end

-- How far a point is from the drawn arc's outline (<= 0 on it).
local function arcGap(point: Vector2): number
	local best = math.huge
	for _, q in ARC_DRAWN do
		best = math.min(best, (point - q).Magnitude)
	end
	return best - 11.52 / 2
end

-- How far a line (centre, its half run h each way, cap radius) is from the drawn arc's outline.
local function lineArcGap(index: number, centre: Vector2, h: number, cap: number): number
	local signs = SIGNS[index]
	-- "/" for TL and BR (one end up-right), "\" for TR and BL
	local dir = if signs[1] * signs[2] > 0 then Vector2.new(1, -1) else Vector2.new(1, 1)
	local best = math.huge
	for step = 0, 10 do
		local point = centre + dir * h * (step / 5 - 1)
		best = math.min(best, arcGap(point))
	end
	return best - cap
end

-- How far a point is outside the rectangle x 35..59, |y| < 46 (the ink arc's band right of the centre).
local function bandGap(point: Vector2): number
	local dx = math.max(35 - point.X, 0, point.X - 59)
	local dy = math.max(-46 - point.Y, 0, point.Y - 46)
	return math.sqrt(dx * dx + dy * dy)
end

-- 2 v 2: the viewer is id 1 (team 1) with InkAK / InkPistol / InkGrenade, slot 1 in hand, a 30-round magazine.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", INK)
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.State, CharacterState.Id.KidGround)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.Ink] = 100,
		[ATTR.MaxInk] = 100,
		[ATTR.ActiveSlot] = 1,
		[ATTR.Ammo] = 30,
		[ATTR.MagSize] = 30,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	return store
end

local function frame(now: number): any
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end

-- GameplayScreen on a detached copy of a template ScreenGui; its rig's Inspect after a few frames (shots drain the
-- magazine so the gauge, the ink arc, shows).
local function onTemplate(source: Instance): (any, any, () -> ())
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source :: any, host)
	local store = world()
	local screen = GameplayScreen.new({ Gui = gui, Store = store })
	for i = 1, 20 do
		screen:Step(frame(1 + i / 60))
	end
	store:ApplyAttribute(1, ATTR.Ammo, 12)
	for i = 1, 60 do
		screen:Step(frame(1.4 + i / 60))
	end
	return (screen:Inspect() :: any).Crosshair, gui, function()
		screen:Destroy()
		host:Destroy()
	end
end

return function(t: TestKit.Context)
	t.describe("CrosshairConfig.New: the Figma NewCrossHair (1308:2)", function()
		t.it("keeps the drawing, the import's spots and the plan's numbers (H1-H11)", function()
			for _, key in { "RingImage", "DotImage" } do
				t.expect(key .. " " .. tostring(string.match(tostring(NEW[key]), "^rbxassetid://%d+$") ~= nil)).toBe(key .. " true")
			end
			t.expect(NEW.RingImage).toBe("rbxassetid://71385350160873")
			t.expect(NEW.DotImage).toBe("rbxassetid://101600187796117")
			t.expect(NEW.LineImages.TL).toBe("rbxassetid://90526589149233")
			t.expect(NEW.LineImages.TR).toBe("rbxassetid://82634968309458")
			t.expect(NEW.LineImages.BL).toBe("rbxassetid://126226550603299")
			t.expect(NEW.LineImages.BR).toBe("rbxassetid://93523841522781")
			t.expect(NEW.RingBox).toBe(69)
			t.expect(NEW.DotBox).toBe(19)
			t.expect(NEW.LineBox).toBe(31)
			t.expect(NEW.RingRadius).toBeCloseTo(29.2, 1e-6)
			t.expect(NEW.RingOpacity).toBeCloseTo(0.48, 1e-6)
			t.expect(NEW.LineHalf * math.sqrt(2) * 2).toBeCloseTo(25, 1e-6) -- a 25 px stroke on a 17.68 px diagonal
			t.expect(NEW.Spread).toBe(Vector2.new(177, 56))
			t.expect(NEW.Diamond).toBe(52)
			t.expect(NEW.MinSpread).toBeCloseTo(0.45, 1e-6)
			t.expect(NEW.ArcOffset).toBe(Vector2.new(19.91, 3.11))
			t.expect(NEW.ArcHalf).toBeCloseTo(5.76, 1e-6)
			-- per class (D38, H3): the drawing is the rifle's rest
			local classes = NEW.Classes
			local want = {
				Rifle = { 1, 0.05, 0.14 },
				Pistol = { 0.85, 0.14, 0.05 },
				SMG = { 1.1, 0.04, 0.18 },
				Shotgun = { 1.3, 0.34, 0 },
				Sniper = { 1, 0.45, 0 },
				Explosive = { 1, 0.2, 0 },
			}
			for _, style in ORDER do
				local c = classes[style]
				t.expect(c ~= nil).toBe(true)
				t.expect(c.Rest).toBeCloseTo(want[style][1], 1e-6)
				t.expect(c.Kick).toBeCloseTo(want[style][2], 1e-6)
				t.expect(c.Grow).toBeCloseTo(want[style][3], 1e-6)
			end
			-- the motion (final.js NEWCROSSHAIR)
			t.expect(NEW.Land.Ring).toBeCloseTo(0.3, 1e-6)
			t.expect(NEW.Land.LineFrom).toBeCloseTo(1.6, 1e-6)
			t.expect(NEW.Land.Stagger).toBeCloseTo(0.04, 1e-6)
			t.expect(NEW.Land.LineTime).toBeCloseTo(0.32, 1e-6)
			t.expect(NEW.Land.DotPeak).toBeCloseTo(1.3, 1e-6)
			t.expect(NEW.Shot.Dot).toBeCloseTo(1.25, 1e-6)
			t.expect(NEW.Shot.Ring).toBeCloseTo(1.03, 1e-6)
			t.expect(NEW.Hit.Pinch).toBeCloseTo(0.14, 1e-6)
			t.expect(NEW.Hit.In + NEW.Hit.Out).toBeCloseTo(0.16, 1e-6)
			t.expect(NEW.Hit.HeadDot).toBeCloseTo(1.7, 1e-6)
			t.expect(NEW.Splat.In).toBeCloseTo(0.09, 1e-6)
			t.expect(NEW.Splat.Hold).toBeCloseTo(0.22, 1e-6)
			t.expect(NEW.Splat.Back).toBeCloseTo(0.33, 1e-6)
			t.expect(NEW.Splat.Ring).toBeCloseTo(1.3, 1e-6)
			t.expect(NEW.Burst.From).toBe(68)
			t.expect(NEW.Burst.To).toBe(118)
			t.expect(NEW.Burst.Time).toBeCloseTo(0.42, 1e-6)
			t.expect(NEW.Drops.PerLine * 4).toBe(8)
			t.expect(NEW.Switch.Out).toBeCloseTo(0.08, 1e-6)
			t.expect(NEW.Switch.In).toBeCloseTo(0.22, 1e-6)
			t.expect(NEW.Switch.Length).toBeCloseTo(0.2, 1e-6)
			t.expect(NEW.Aim.Lines).toBeCloseTo(0.5, 1e-6)
			t.expect(NEW.Aim.Ring).toBeCloseTo(0.85, 1e-6)
			t.expect(NEW.Squid.Alpha).toBeCloseTo(0.3, 1e-6)
			t.expect(NEW.Hostile.Ring).toBeCloseTo(0.75, 1e-6)
			-- H11 by numbers: the burst starts outside the arc's farthest point; the ring's biggest pop and the floor keep
			-- clear of it
			local far = 0
			for _, q in ARC_DRAWN do
				far = math.max(far, q.Magnitude + NEW.ArcHalf)
			end
			t.expect(NEW.Burst.From - NEW.Burst.Width / 2 > far).toBe(true)
			local nearest = math.huge
			for _, q in ARC_DRAWN do
				nearest = math.min(nearest, q.Magnitude - NEW.ArcHalf)
			end
			t.expect(NEW.RingRadius * NEW.Splat.Ring * NEW.Shot.Ring + (NEW.RingWidth + NEW.Splat.RingWiden) < nearest - 3).toBe(true)
			local h = NEW.LineHalf
			t.expect(bandGap(Vector2.new(NEW.Spread.X * NEW.MinSpread - h, NEW.Spread.Y * NEW.MinSpread - h)) >= 3 + NEW.LineCap).toBe(true)
		end)
	end)

	t.describe("CrosshairRig New style on a detached frame", function()
		t.it("is switched by the box's CrosshairStyle = \"New\" and the module's NewStyle kill switch, live both ways", function()
			-- no attribute: today's per-class rig, and no NewCrossHair part is even made
			local b = bench("InkAK", "")
			local root = b.Rig:Inspect().Root
			local view = run(b, 0.3)
			t.expect(view.New).toBeNil()
			t.expect(root:FindFirstChild("NewRing")).toBeNil()
			t.expect(shown(b, "Rifle1")).toBe(true)
			t.expect(CrosshairRig.newStyleOn(b.Crosshair)).toBe(false)
			t.expect(view.Arc.Offset).toBe(Vector2.zero)
			-- "New", live: NewCrossHair in place of the class's shape
			b.Crosshair:SetAttribute("CrosshairStyle", "New")
			view = run(b, 0.6)
			t.expect(CrosshairRig.newStyleOn(b.Crosshair)).toBe(true)
			t.expect(view.New).never.toBeNil()
			t.expect(view.New.On).toBe(true)
			t.expect(view.Style).toBe("Rifle") -- the class still follows the gun
			for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
				local item = part(b, name)
				t.expect(name .. " " .. tostring(item ~= nil and item:IsA("ImageLabel") and item.Visible)).toBe(name .. " true")
			end
			t.expect(anyShown(b, "Rifle")).toBe(false)
			t.expect(view.Arc.Offset).toBe(NEW.ArcOffset)
			-- the module's kill switch (always restored)
			local before = RigModule:GetAttribute("NewStyle")
			local ok, err = pcall(function()
				RigModule:SetAttribute("NewStyle", false)
				local off = run(b, 0.3)
				t.expect(off.New).toBeNil()
				t.expect(CrosshairRig.newStyleOn(b.Crosshair)).toBe(false)
				t.expect(shown(b, "Rifle1")).toBe(true)
				t.expect(anyShown(b, "NewLine")).toBe(false)
				t.expect(shown(b, "NewRing")).toBe(false)
				t.expect(off.Arc.Offset).toBe(Vector2.zero)
				RigModule:SetAttribute("NewStyle", nil)
				local on = run(b, 0.6)
				t.expect(on.New).never.toBeNil()
				t.expect(shown(b, "NewRing")).toBe(true)
			end)
			RigModule:SetAttribute("NewStyle", before)
			if not ok then
				t.fail(tostring(err))
			end
			-- "Rig" is today's per-class rig
			b.Crosshair:SetAttribute("CrosshairStyle", "Rig")
			view = run(b, 0.3)
			t.expect(view.New).toBeNil()
			t.expect(shown(b, "Rifle1")).toBe(true)
			t.expect(anyShown(b, "New")).toBe(false)
			close(b)
			-- built as a New box: its parts exist from the bind (a screen fade records them), hidden until drawn
			local n = bench("InkAK")
			root = n.Rig:Inspect().Root
			for _, name in { "NewRing", "NewRingHalfR", "NewRingHalfL", "NewRingBoost", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL", "NewTick1", "NewBurst1", "NewDrop1" } do
				local item = root:FindFirstChild(name)
				t.expect(name .. " " .. tostring(item ~= nil and not item.Visible and item.AnchorPoint == Vector2.new(0.5, 0.5))).toBe(name .. " true")
			end
			close(n)
		end)

		t.it("rests the lines at (+-177, +-56) for the rifle (the import's spots), each class at its own rest, x the box's scale", function()
			local b = bench("InkAK")
			local view = run(b, 0.8)
			local art: Vector2 = NEW.LineArt
			for index, line in view.New.Lines do
				local signs = SIGNS[index]
				t.expect(line.Name).toBe(LINES[index])
				t.expect(line.X).toBeCloseTo(signs[1] * 177, 1e-3)
				t.expect(line.Y).toBeCloseTo(signs[2] * 56, 1e-3)
				t.expect(line.Alpha).toBeCloseTo(1, 1e-3)
				local centre, size = spot(part(b, "NewLine" .. line.Name))
				t.expect((centre - Vector2.new(signs[1] * 177 + art.X, signs[2] * 56 + art.Y)).Magnitude < 0.01).toBe(true)
				t.expect((size - Vector2.new(31, 31)).Magnitude < 0.01).toBe(true)
			end
			-- the import's picture spots (StarterGui.UI.Drafts.NewPolishedHUDScreen_Import): TL (-176.85, -55.85)
			local tl = spot(part(b, "NewLineTL"))
			t.expect((tl - Vector2.new(-176.85, -55.85)).Magnitude < 0.01).toBe(true)
			local ring, ringSize = spot(part(b, "NewRing"))
			t.expect((ring - NEW.RingArt).Magnitude < 0.01).toBe(true)
			t.expect((ringSize - Vector2.new(69, 69)).Magnitude < 0.01).toBe(true)
			local dot, dotSize = spot(part(b, "NewDot"))
			t.expect((dot - NEW.DotArt).Magnitude < 0.01).toBe(true)
			t.expect((dotSize - Vector2.new(19, 19)).Magnitude < 0.01).toBe(true)
			t.expect(part(b, "NewRing").Image).toBe(NEW.RingImage)
			t.expect(part(b, "NewLineTR").Image).toBe(NEW.LineImages.TR)
			t.expect(view.New.K).toBeCloseTo(1, 1e-3)
			t.expect(view.New.Ring).toBeCloseTo(1, 1e-3)
			t.expect(view.New.RingOpacity).toBeCloseTo(0.48, 1e-3)
			t.expect(shown(b, "NewRingBoost")).toBe(false) -- the art's own 48 %
			-- each class at its rest
			for _, style in ORDER do
				view = run(b, 0.9, hold(GUNS[style]))
				t.expect(view.Style).toBe(style)
				local rest = NEW.Classes[style].Rest
				t.expect(style .. " " .. string.format("%.3f", view.New.K)).toBe(style .. " " .. string.format("%.3f", rest))
				t.expect(view.New.Lines[2].X).toBeCloseTo(177 * rest, 0.01)
				t.expect(view.New.Lines[2].Y).toBeCloseTo(-56 * rest, 0.01)
			end
			-- the box's size scales the whole drawing (root UIScale = box px / 200)
			run(b, 0.9, hold("InkAK"))
			b.Rig:SetBoxSize(300)
			view = run(b, 0.05)
			t.expect(view.Scale).toBeCloseTo(1.5, 1e-4)
			t.expect(view.Root:FindFirstChildOfClass("UIScale").Scale).toBeCloseTo(1.5, 1e-4)
			local tr = spot(part(b, "NewLineTR"))
			t.expect(tr.X * view.Scale).toBeCloseTo((177 + art.X) * 1.5, 0.02) -- screen px from the box's centre
			-- the HUD's entrance scale and per-shot kick don't scale NewCrossHair (H1 / H2 are its own)
			b.Rig:SetBoxSize(nil)
			b.Rig:SetPose(0.8, true, 1.07, 0)
			t.expect(run(b, 0.05).Scale).toBeCloseTo(1, 1e-4)
			close(b)
		end)

		t.it("grows k with the class's bloom and each shot's kick, then settles back (H2, H3)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			-- full bloom (well over the rifle's Max): + Grow
			local view = run(b, 0.6, { Spread = CrosshairRig.minSpread("InkAK") + 40 })
			t.expect(view.New.K).toBeCloseTo(1 + NEW.Classes.Rifle.Grow, 0.01)
			view = run(b, 1.2, { Spread = CrosshairRig.minSpread("InkAK") })
			t.expect(view.New.K).toBeCloseTo(1, 0.01)
			-- one shot: + the class's Kick at once (drawn before the next Step decays it), then it closes
			for _, style in { "Rifle", "Pistol", "Shotgun", "Sniper", "Explosive" } do
				view = run(b, 0.9, hold(GUNS[style]))
				local rest = view.New.K
				b.Rig:Shot(b.Now)
				b.Rig:Render(b.Now, false)
				view = b.Rig:Inspect()
				t.expect(style .. " " .. string.format("%.3f", view.New.K - rest)).toBe(style .. " " .. string.format("%.3f", NEW.Classes[style].Kick))
				view = run(b, 1.2)
				t.expect(view.New.K).toBeCloseTo(rest, 0.01)
			end
			-- the shot's dot and ring bumps (x1.25, x1.03)
			run(b, 0.9, hold("InkAK"))
			local dot, ring = 0, 0
			b.Rig:Shot(b.Now)
			run(b, 0.12, nil, function(v)
				dot = math.max(dot, v.New.Dot)
				ring = math.max(ring, v.New.Ring)
			end)
			t.expect(dot).toBeCloseTo(NEW.Shot.Dot, 0.01)
			t.expect(ring).toBeCloseTo(NEW.Shot.Ring, 0.005)
			close(b)
		end)

		t.it("aiming brings the lines in to half and the ring to x0.85 (eased over ~0.15 s); firing kicks half as much (H7)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local view = run(b, 0.05, { Zoom = 1 })
			t.expect(view.New.K > 0.5 and view.New.K < 1).toBe(true) -- gliding in
			view = run(b, 0.4)
			t.expect(view.New.K).toBeCloseTo(0.5, 0.005)
			t.expect(view.New.Ring).toBeCloseTo(0.85, 0.005)
			t.expect(view.New.Lines[2].X).toBeCloseTo(88.5, 0.5)
			t.expect(view.New.Lines[2].Y).toBeCloseTo(-28, 0.5)
			local rest = view.New.K
			b.Rig:Shot(b.Now)
			b.Rig:Render(b.Now, false)
			view = b.Rig:Inspect()
			t.expect(view.New.K - rest).toBeCloseTo(NEW.Classes.Rifle.Kick * 0.5, 1e-3)
			view = run(b, 0.8, { Zoom = 0 })
			t.expect(view.New.K).toBeCloseTo(1, 0.01)
			t.expect(view.New.Ring).toBeCloseTo(1, 0.01)
			close(b)
		end)

		t.it("a hit pinches the lines in 14 % and back over 0.16 s and flashes the ring to full; a headshot pops the dot x1.7 (H4)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local least, most, boosted = math.huge, 0, false
			b.Rig:Hit(b.Now, "hit")
			b.Rig:Render(b.Now, false) -- the hit's own frame: the flash at full
			most = b.Rig:Inspect().New.RingOpacity
			run(b, 0.2, nil, function(v)
				least = math.min(least, v.New.K)
				most = math.max(most, v.New.RingOpacity)
				boosted = boosted or shown(b, "NewRingBoost")
			end)
			t.expect(least).toBeCloseTo(1 - NEW.Hit.Pinch, 0.005)
			t.expect(most).toBeCloseTo(1, 1e-3)
			t.expect(boosted).toBe(true)
			local view = run(b, 0.3)
			t.expect(view.New.K).toBeCloseTo(1, 1e-3)
			t.expect(view.New.RingOpacity).toBeCloseTo(0.48, 1e-3)
			t.expect(shown(b, "NewRingBoost")).toBe(false)
			-- an enemy under the aim: the ring at 75 % (and the colour red)
			view = run(b, 0.4, { Hostile = true })
			t.expect(view.New.RingOpacity).toBeCloseTo(0.75, 0.01)
			t.expect(shown(b, "NewRingBoost")).toBe(true)
			t.expect(sameColor(part(b, "NewLineTL").ImageColor3, view.Color)).toBe(true)
			t.expect(view.Color.G < 0.5).toBe(true)
			run(b, 0.4, { Hostile = false })
			-- a headshot: the dot x1.7
			local dot = 0
			b.Rig:Hit(b.Now, "head")
			run(b, 0.3, nil, function(v)
				dot = math.max(dot, v.New.Dot)
			end)
			t.expect(dot).toBeCloseTo(NEW.Hit.HeadDot, 0.02)
			close(b)
		end)

		t.it("a splat closes the lines into the diamond at (+-52, +-52) framing the ring and the arc, springs back past rest, pops the ring x1.3 and bursts the team's ink; nothing crosses the arc (H5, H11)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local ringMost, wLeast, burstLeast, burstMost, dropsMost = 0, 1, math.huge, 0, 0
			local crossed: string? = nil
			local burstColor = false
			b.Rig:Hit(b.Now, "kill")
			local at = b.Now
			run(b, 0.9, nil, function(v)
				local since = b.Now - at
				ringMost = math.max(ringMost, v.New.Ring)
				wLeast = math.min(wLeast, v.New.Diamond)
				dropsMost = math.max(dropsMost, v.New.Drops)
				if since > 0.1 and since < 0.21 then
					-- held in the diamond
					t.expect(v.New.Diamond).toBeCloseTo(1, 1e-3)
					for index, line in v.New.Lines do
						local signs = SIGNS[index]
						t.expect(line.X).toBeCloseTo(signs[1] * 52, 1e-3)
						t.expect(line.Y).toBeCloseTo(signs[2] * 52, 1e-3)
					end
				end
				-- the lines, the ring and every droplet stay clear of the ink arc
				for index, line in v.New.Lines do
					local gap = lineArcGap(index, Vector2.new(line.X, line.Y), NEW.LineHalf * line.Length, NEW.LineCap * line.Length)
					if gap < 3 and crossed == nil then
						crossed = string.format("%s at %.2f s: %.2f px", line.Name, since, gap)
					end
				end
				for _, item in v.Root:GetChildren() do
					if item:IsA("Frame") and item.Visible and string.match(item.Name, "^NewDrop%d+$") ~= nil then
						local centre, size = spot(item)
						local gap = arcGap(centre) - math.max(size.X, size.Y) / 2 - NEW.Drops.Stroke
						if gap < 0 and crossed == nil then
							crossed = string.format("%s at %.2f s: %.2f px", item.Name, since, gap)
						end
						t.expect(sameColor(item.BackgroundColor3, INK)).toBe(true)
					elseif item:IsA("Frame") and item.Visible and string.match(item.Name, "^NewBurst%d+$") ~= nil then
						local _, size = spot(item)
						local stroke = item:FindFirstChildOfClass("UIStroke") :: UIStroke
						burstLeast = math.min(burstLeast, size.X / 2) -- the stroke draws outside the frame's edge
						burstMost = math.max(burstMost, size.X / 2 + stroke.Thickness)
						burstColor = burstColor or sameColor(stroke.Color, INK)
					end
				end
			end)
			t.expect(crossed).toBeNil()
			t.expect(ringMost).toBeCloseTo(NEW.Splat.Ring, 0.01)
			t.expect(wLeast < -0.05).toBe(true) -- springs back out past rest
			t.expect(dropsMost).toBe(8)
			t.expect(burstColor).toBe(true)
			t.expect(burstLeast >= NEW.Burst.From - NEW.Burst.Width / 2 - 0.05).toBe(true)
			t.expect(burstMost > 100).toBe(true)
			local view = run(b, 0.6)
			t.expect(view.New.Diamond).toBeCloseTo(0, 1e-3)
			t.expect(view.New.Lines[2].X).toBeCloseTo(177, 1e-3)
			t.expect(view.New.Bursts).toBe(0)
			t.expect(view.New.Drops).toBe(0)
			t.expect(anyShown(b, "NewDrop")).toBe(false)
			t.expect(anyShown(b, "NewBurst")).toBe(false)
			close(b)
		end)

		t.it("a gun switch shrinks the lines in place to 20 % and grows them back at the new class's rest: no crossfade, k never under 0.45, the lines clear of the arc (H3, H11)", function()
			for _, aimed in { false, true } do
				local b = bench("InkShotgun")
				run(b, 0.8, { Zoom = if aimed then 1 else 0 })
				for _, gun in { "InkPistol", "InkSniper", "InkAK", "InkRPG", "InkPistol", "InkShotgun" } do
					local before = b.Rig:Inspect().New.Lines[2]
					local leastK, leastLength, worst = math.huge, math.huge, math.huge
					local moved = 0
					local start = b.Now
					run(b, 0.4, hold(gun), function(v)
						leastK = math.min(leastK, v.New.K)
						for index, line in v.New.Lines do
							leastK = math.min(leastK, line.K)
							leastLength = math.min(leastLength, line.Length)
							if index == 2 or index == 3 then
								-- the right lines' inner ends (TR "\" up-left, BR "/" down-left) and caps vs the arc's band
								local h, cap = NEW.LineHalf * line.Length, NEW.LineCap * line.Length
								local inner = Vector2.new(line.X - h, if index == 2 then line.Y - h else line.Y + h)
								worst = math.min(worst, bandGap(inner) - cap)
							end
						end
						if b.Now - start < NEW.Switch.Out then
							moved = math.max(moved, math.abs(v.New.Lines[2].X - before.X))
						end
						t.expect(anyShown(b, "Rifle") or anyShown(b, "Pistol") or anyShown(b, "Sniper")).toBe(false)
					end)
					local label = (if aimed then "aimed " else "") .. gun
					t.expect(label .. " " .. tostring(leastK >= NEW.MinSpread - 1e-9)).toBe(label .. " true")
					t.expect(label .. " " .. tostring(worst >= 3)).toBe(label .. " true")
					t.expect(leastLength).toBeCloseTo(NEW.Switch.Length, 0.03)
					t.expect(moved < 1).toBe(true) -- no pull to the centre while they shrink
					local rest = NEW.Classes[CrosshairRig.styleFor(gun)].Rest * (if aimed then 0.5 else 1)
					local view = run(b, 0.6)
					t.expect(label .. " " .. string.format("%.3f", view.New.K)).toBe(label .. " " .. string.format("%.3f", math.max(rest, NEW.MinSpread)))
					t.expect(view.New.Lines[1].Length).toBeCloseTo(1, 1e-3)
				end
				close(b)
			end
			-- the floor holds through an aimed pistol's hit pinch too
			local p = bench("InkPistol")
			run(p, 0.8, { Zoom = 1 })
			local least = math.huge
			p.Rig:Hit(p.Now, "hit")
			run(p, 0.2, nil, function(v)
				least = math.min(least, v.New.K)
			end)
			t.expect(least).toBeCloseTo(NEW.MinSpread, 1e-6)
			close(p)
		end)

		t.it("squid: dims the lines, ring and dot to 30 %; the tilt turns the lines AND the ink arc, which keeps full strength (H8)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local view = run(b, 0.3, { Squid = true, Lateral = 1 })
			t.expect(view.Tilt).toBeCloseTo(MOTION.Tilt, 0.01)
			t.expect(view.New.Alpha).toBeCloseTo(NEW.Squid.Alpha, 0.01)
			local line = part(b, "NewLineTR")
			t.expect(line.Rotation).toBeCloseTo(view.Tilt, 0.05)
			t.expect(line.ImageTransparency).toBeCloseTo(1 - NEW.Squid.Alpha, 0.01)
			t.expect(part(b, "NewRing").ImageTransparency).toBeCloseTo(1 - NEW.Squid.Alpha, 0.01)
			t.expect(part(b, "NewDot").ImageTransparency).toBeCloseTo(1 - NEW.Squid.Alpha, 0.01)
			local tr = view.New.Lines[2]
			local want = turn(Vector2.new(tr.X, tr.Y) + NEW.LineArt, view.Tilt)
			t.expect((spot(line) - want).Magnitude < 0.02).toBe(true)
			-- the squid pop opens the lines a little (the Sim's Pop / 100)
			t.expect(view.New.K > 1.1).toBe(true)
			-- the arc turns with it about the centre, at its drawn spot, at full strength
			local box = ARC.Box
			local arcCentre = Vector2.new(box.X + box.Width / 2, box.Y + box.Height / 2) + NEW.ArcOffset
			local track = part(b, "ArcTrack")
			t.expect((spot(track) - turn(arcCentre, view.Tilt)).Magnitude < 0.05).toBe(true)
			t.expect(track.Rotation).toBeCloseTo(view.Tilt, 0.05)
			t.expect(track.ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect(view.Arc.Tilt).toBeCloseTo(view.Tilt, 1e-3)
			-- out of squid: upright and full again
			view = run(b, 0.8, { Squid = false, Lateral = 0 })
			t.expect(math.abs(view.Tilt) < 0.05).toBe(true)
			t.expect(view.New.Alpha).toBeCloseTo(1, 1e-3)
			close(b)
		end)

		t.it("draws the ink arc at its drawn spot (Arc.Path + (19.91, 3.11)) only in New; the Rig keeps the 10-21 spot (H11)", function()
			local box = ARC.Box
			local centre = Vector2.new(box.X + box.Width / 2, box.Y + box.Height / 2)
			local n = bench("InkAK")
			local view = run(n, 0.8)
			t.expect(view.Gauge.Style).toBe("Arc")
			t.expect((spot(part(n, "ArcTrack")) - (centre + NEW.ArcOffset)).Magnitude < 0.01).toBe(true)
			t.expect((spot(part(n, "ArcTrack")) - Vector2.new(46.91, 0.11)).Magnitude < 0.01).toBe(true)
			-- its fill's round end sits on the share's point, moved too
			local tip = CrosshairRig.arcAt(n.Share) + NEW.ArcOffset
			t.expect((spot(part(n, "ArcFillEnd")) - tip).Magnitude < 0.01).toBe(true)
			close(n)
			local r = bench("InkAK", "Rig")
			view = run(r, 0.8)
			t.expect(view.Arc.Offset).toBe(Vector2.zero)
			t.expect((spot(part(r, "ArcTrack")) - centre).Magnitude < 0.01).toBe(true)
			t.expect((spot(part(r, "ArcFillEnd")) - CrosshairRig.arcAt(r.Share)).Magnitude < 0.01).toBe(true)
			close(r)
		end)

		t.it("draws no hit ticks in New (the lines are the marker)", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local ticks = false
			for _, kind in { "hit", "head", "kill" } do
				b.Rig:Hit(b.Now, kind)
				run(b, 0.4, nil, function()
					ticks = ticks or anyShown(b, "Ticks")
				end)
			end
			t.expect(ticks).toBe(false)
			-- the Rig still marks them
			b.Crosshair:SetAttribute("CrosshairStyle", "Rig")
			b.Rig:Hit(b.Now, "hit")
			run(b, 0.03)
			t.expect(anyShown(b, "Ticks")).toBe(true)
			close(b)
		end)

		t.it("the sniper's charge closes the lines toward the diamond and fills the ring with ticks clockwise, gold at full; the rocket's ring sits at 45 % until loaded, refills and pops (H9)", function()
			local b = bench("InkSniper")
			run(b, 0.8)
			local view = run(b, 0.1, { Charge = 0.5 })
			t.expect(view.New.Ticks).toBe(8)
			t.expect(view.New.Diamond).toBeCloseTo(1 - 0.5 ^ 3, 1e-3) -- cubic out
			t.expect(shown(b, "NewTick1")).toBe(true)
			t.expect(shown(b, "NewTick8")).toBe(true)
			t.expect(shown(b, "NewTick9")).toBe(false)
			-- the first tick is the one just right of 12 o'clock (clockwise from the top), on the ring
			local first = spot(part(b, "NewTick1"))
			local angle = math.deg(math.atan2(first.Y - NEW.RingCentre.Y, first.X - NEW.RingCentre.X))
			t.expect(angle).toBeCloseTo(-90 + 360 / 32, 0.5)
			t.expect((first - NEW.RingCentre).Magnitude).toBeCloseTo(NEW.RingRadius, 0.05)
			view = run(b, DT, { Charge = 1 })
			t.expect(view.New.Ticks).toBe(16)
			t.expect(view.New.Diamond).toBeCloseTo(1, 1e-3)
			local tick = part(b, "NewTick1")
			t.expect(sameColor(tick.BackgroundColor3, LOOK.Gold, 0.05)).toBe(true)
			view = run(b, 0.4)
			t.expect(sameColor(part(b, "NewTick1").BackgroundColor3, view.Color)).toBe(true)
			view = run(b, 0.4, { Charge = 0 })
			t.expect(view.New.Ticks).toBe(0)
			t.expect(anyShown(b, "NewTick")).toBe(false)
			-- the rocket
			run(b, 0.8, hold("InkRPG"))
			view = run(b, 0.2, { Ammo = 0 })
			t.expect(view.Loaded).toBe(false)
			t.expect(part(b, "NewRing").ImageTransparency).toBeCloseTo(1 - STYLES.Explosive.UnloadedAlpha, 0.01)
			local most, pop = 0, 0
			view = run(b, 0.7, { Ammo = 1 }, function(v)
				most = math.max(most, v.New.Ticks)
				pop = math.max(pop, v.New.Ring)
			end)
			t.expect(view.Loaded).toBe(true)
			t.expect(most >= 14).toBe(true)
			t.expect(view.New.Ticks).toBe(0)
			t.expect(pop).toBeCloseTo(NEW.Ticks.ArmPop, 0.01)
			t.expect(part(b, "NewRing").ImageTransparency).toBeCloseTo(0, 0.01)
			close(b)
		end)

		t.it("lands (H1) on its first frame, after Reset, after being hidden and when the HUD's reticle entrance starts: the ring draws clockwise from 12 o'clock, the dot pops, the lines fly in from x1.6 0.04 s apart", function()
			local b = bench("InkAK")
			local view = run(b, DT)
			t.expect(view.New.Land < 0.05).toBe(true)
			t.expect(view.New.Lines[1].K).toBeCloseTo(NEW.Land.LineFrom, 0.05) -- TL from x1.6 out
			view = run(b, 0.05)
			-- the right half sweeps first; the left waits for 6 o'clock; the whole ring waits for the draw to end
			t.expect(shown(b, "NewRingHalfR")).toBe(true)
			t.expect(shown(b, "NewRingHalfL")).toBe(false)
			t.expect(shown(b, "NewRing")).toBe(false)
			local sweep = part(b, "NewRingHalfR"):FindFirstChild("Art"):FindFirstChild("Sweep")
			t.expect(sweep.Rotation > 0 and sweep.Rotation < 180).toBe(true)
			t.expect(shown(b, "NewDot")).toBe(false) -- it pops at +0.1 s
			t.expect(shown(b, "NewLineTL")).toBe(true)
			t.expect(shown(b, "NewLineBL")).toBe(false) -- 0.12 s after TL
			view = run(b, 0.1)
			t.expect(shown(b, "NewRingHalfL")).toBe(true)
			local left = part(b, "NewRingHalfL"):FindFirstChild("Art"):FindFirstChild("Sweep")
			t.expect(left.Rotation > 180 and left.Rotation <= 360).toBe(true)
			-- the halves hold the ring picture centred on their inner edges
			local half, halfSize = spot(part(b, "NewRingHalfR"))
			t.expect(half.X - halfSize.X / 2).toBeCloseTo(NEW.RingArt.X, 0.01)
			t.expect(part(b, "NewRingHalfR").ClipsDescendants).toBe(true)
			local dot = 0
			view = run(b, 0.4, nil, function(v)
				dot = math.max(dot, v.New.Dot)
			end)
			t.expect(dot).toBeCloseTo(NEW.Land.DotPeak, 0.02)
			t.expect(view.New.Land).toBeCloseTo(1, 1e-3)
			t.expect(shown(b, "NewRing")).toBe(true)
			t.expect(shown(b, "NewRingHalfR") or shown(b, "NewRingHalfL")).toBe(false)
			t.expect(view.New.Lines[4].K).toBeCloseTo(1, 1e-3)
			-- Reset lands it again
			local landed = view.New.LandAt
			b.Rig:Reset()
			view = run(b, DT)
			t.expect(view.New.LandAt > landed).toBe(true)
			t.expect(view.New.Land < 0.05).toBe(true)
			run(b, 0.6)
			-- hidden by the HUD's pose, then shown: it lands again
			landed = b.Rig:Inspect().New.LandAt
			b.Rig:SetPose(1, false, 1, 0)
			run(b, 0.1)
			t.expect(b.Rig:Inspect().Visible).toBe(false)
			b.Rig:SetPose(1, true, 1, 0)
			view = run(b, DT)
			t.expect(view.New.LandAt > landed).toBe(true)
			run(b, 0.6)
			-- the HUD's reticle entrance (its pose scale from nearly nothing, a respawn's Reland): it lands once
			landed = b.Rig:Inspect().New.LandAt
			b.Rig:SetPose(0.2, true, 1, 0)
			view = run(b, DT)
			t.expect(view.New.LandAt > landed).toBe(true)
			landed = view.New.LandAt
			b.Rig:SetPose(0.4, true, 1, 0)
			run(b, 0.05)
			b.Rig:SetPose(1, true, 1, 0)
			view = run(b, 0.6)
			t.expect(view.New.LandAt).toBe(landed)
			-- reduced motion: no land (at rest at once)
			b.Rig:Reset()
			view = run(b, DT, { Reduced = true })
			t.expect(view.New.Land).toBe(1)
			t.expect(shown(b, "NewRing")).toBe(true)
			t.expect(view.New.Lines[1].K).toBeCloseTo(1, 1e-3)
			close(b)
		end)

		t.it("writes no transparencies while a fade owns the screen (`still`) but keeps placing the parts", function()
			local b = bench("InkAK")
			run(b, 0.8)
			local root = b.Rig:Inspect().Root
			local function transparencies(): { [string]: number }
				local list = {}
				for _, item in root:GetDescendants() do
					if item:IsA("ImageLabel") then
						list[item:GetFullName() .. ".Image"] = item.ImageTransparency
					end
					if item:IsA("GuiObject") then
						list[item:GetFullName() .. ".Background"] = item.BackgroundTransparency
					end
					if item:IsA("UIStroke") then
						list[item:GetFullName() .. ".Stroke"] = item.Transparency
					end
				end
				return list
			end
			local before = transparencies()
			local moved = false
			local tl = spot(part(b, "NewLineTL"))
			b.Rig:Hit(b.Now, "kill")
			run(b, 0.15, nil, function()
				moved = moved or (spot(part(b, "NewLineTL")) - tl).Magnitude > 50
			end, true)
			b.Rig:Shot(b.Now)
			run(b, 0.3, { Squid = true, Lateral = 1, Hostile = true }, nil, true)
			b.Rig:Reset()
			run(b, 0.1, nil, nil, true)
			local after = transparencies()
			local changed: string? = nil
			for key, value in after do
				local was = before[key]
				if was ~= nil and math.abs(was - value) > 1e-6 then
					changed = key
					break
				end
			end
			t.expect(changed).toBeNil()
			t.expect(moved).toBe(true) -- the diamond still moved the lines
			t.expect(anyShown(b, "NewDrop")).toBe(false) -- the burst waits for the fade
			close(b)
		end)

		t.it("follows the player's crosshair settings: the colour, Dot x the dot, Length x the lines; 0 hides them", function()
			local b = bench("InkAK")
			run(b, 0.8)
			b.Rig:ApplySettings({ CrosshairDot = 6, CrosshairLength = 4, CrosshairR = 255, CrosshairG = 0, CrosshairB = 0 })
			local view = run(b, 0.1)
			local _, dotSize = spot(part(b, "NewDot"))
			t.expect(dotSize.X).toBeCloseTo(NEW.DotBox * 2, 0.01)
			local _, lineSize = spot(part(b, "NewLineTR"))
			t.expect(lineSize.X).toBeCloseTo(NEW.LineBox * 0.5, 0.01)
			t.expect(sameColor(part(b, "NewRing").ImageColor3, Color3.fromRGB(255, 0, 0))).toBe(true)
			t.expect(sameColor(part(b, "NewLineTR").ImageColor3, Color3.fromRGB(255, 0, 0))).toBe(true)
			t.expect(view.New.Lines[2].X).toBeCloseTo(177, 1e-3) -- the spot stays
			b.Rig:ApplySettings({ CrosshairDot = 0, CrosshairLength = 0 })
			run(b, 0.1)
			t.expect(shown(b, "NewDot")).toBe(false)
			t.expect(anyShown(b, "NewLine")).toBe(false)
			t.expect(shown(b, "NewRing")).toBe(true)
			b.Rig:ApplySettings(nil)
			run(b, 0.1)
			t.expect(shown(b, "NewDot")).toBe(true)
			t.expect(sameColor(part(b, "NewRing").ImageColor3, LOOK.White)).toBe(true)
			close(b)
		end)
	end)

	t.describe("GameplayScreen with NewCrossHair (the template's attribute alone)", function()
		local ui = StarterGui:FindFirstChild("UI")
		local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
		local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV2") else nil
		local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
		local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil

		local function checkNew(rig: any, gui: Instance)
			t.expect(rig).never.toBeNil()
			if rig == nil then
				return
			end
			t.expect(rig.New).never.toBeNil()
			t.expect(rig.Style).toBe("Rifle") -- InkAK in hand
			local root = rig.Root :: Instance
			t.expect(root:IsDescendantOf(gui)).toBe(true)
			for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
				local item = root:FindFirstChild(name) :: GuiObject?
				t.expect(name .. " " .. tostring(item ~= nil and item.Visible)).toBe(name .. " true")
			end
			t.expect(rig.Gauge.Style).toBe("Arc")
			t.expect(rig.Gauge.Shown).toBe(true)
			t.expect(rig.Arc.Offset).toBe(NEW.ArcOffset)
			local box = ARC.Box
			local track = root:FindFirstChild("ArcTrack") :: GuiObject
			t.expect(track ~= nil and track.Visible).toBe(true)
			if track ~= nil then
				t.expect((spot(track) - (Vector2.new(box.X + box.Width / 2, box.Y + box.Height / 2) + NEW.ArcOffset)).Magnitude < 0.01).toBe(true)
			end
			local rifle = root:FindFirstChild("Rifle1") :: GuiObject?
			t.expect(rifle == nil or not rifle.Visible).toBe(true)
		end

		if draft ~= nil then
			t.it("the FinalV2 draft (Crosshair: CrosshairStyle = \"New\") builds NewCrossHair with the ink arc at its drawn spot", function()
				local crosshair = draft:FindFirstChild("Screen") and draft.Screen:FindFirstChild("Crosshair")
				t.expect(crosshair ~= nil and crosshair:GetAttribute("CrosshairStyle")).toBe("New")
				local rig, gui, done = onTemplate(draft)
				checkNew(rig, gui)
				done()
			end)
		else
			t.skip("the FinalV2 draft builds NewCrossHair (no StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2: swapped or parked)", function() end)
		end

		if live ~= nil then
			t.it("the live template follows its Crosshair's CrosshairStyle: NewCrossHair for \"New\" (after the swap), the per-class rig otherwise, none for \"Classic\"", function()
				local screen = live:FindFirstChild("Screen")
				local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
				local style = if crosshair ~= nil then crosshair:GetAttribute("CrosshairStyle") else nil
				local rig, gui, done = onTemplate(live)
				if style == "New" then
					checkNew(rig, gui)
				elseif style == "Classic" then
					t.expect(rig).toBeNil()
				else
					t.expect(rig).never.toBeNil()
					if rig ~= nil then
						t.expect(rig.New).toBeNil()
						t.expect(rig.Style).toBe("Rifle")
						t.expect((rig.Root :: Instance):FindFirstChild("NewRing")).toBeNil()
					end
				end
				done()
			end)
		else
			t.skip("the live template follows its Crosshair's CrosshairStyle (no GameplayHUDScreen template)", function() end)
		end
	end)
end
