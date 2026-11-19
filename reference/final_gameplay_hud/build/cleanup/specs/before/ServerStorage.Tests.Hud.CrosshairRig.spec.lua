--!strict
-- Hud/CrosshairRig (2026-10-12, the crosshair redesign: reference/crosshair_redesign/PLAN.md, every recommendation
-- accepted) — ReplicatedStorage.Shared.Config.CrosshairConfig and UIController.MatchHud.Screens.CrosshairRig on a
-- DETACHED frame (a ScreenGui that is never parented: the place is only read), driven by a synthetic clock (frames of
-- 1/240 s, no real waiting): the weapon -> class map and the first-shot cone; the gauge's spot and size (the reference
-- video's recharge widget x 2/3); every class building and rendering; the squid-mode tilt toward the way the player
-- moves (D1 / D2: 20 degrees, a sharp snap in and across, eased back upright; none with reduced motion, D9); the arms
-- (bloom rates, a shot's kick, the squid pop); the gauge; the pose; the hit marks; the ready pop. Then GameplayScreen on
-- a detached copy of the live GameplayHUDScreen: its rig in Inspect().Crosshair, and none with the Classic rollback
-- (CrosshairStyle = "Classic" on the template's Crosshair). Those two are skipped, with the reason, until the MatchHud
-- integration is in Studio.
-- (2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/crosshair/CHANGES.md) The reference video's look (D23:
-- white parts with a faint 0.7 px soft edge at ~26 %, the sniper's 3.8 brackets; the Stroke Transparency mapping; the
-- SoftEdge switch back to the navy outline), the whole-rig hit colours (D22: white / #ffd23f / #ff3b3b, their holds and
-- fades, a stronger colour never cut short, the ticks' own colours, the HitTint switch) and the recharge bubbles (D24:
-- while the share rises, ~15 a second in the gauge's colour, rising off the bar / out of the drop, turning with the rig,
-- popping, none when full, after a shot, with reduced motion, in a fade, after a gun switch or with the Bubbles switch).
-- (2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md) The ink arc (CrosshairConfig.Arc, the
-- Figma "Ink Arc" 1059:1993) on a Crosshair box with GaugeStyle = "Arc": the geometry and pictures, the switch (absent =
-- the pill, live both ways), the fill cropped along the arc as SetGauge moves with its round end on the crop line, the
-- fade, the ghost (I1), the meniscus + bubbles off the outer side only while it rises (I2), the shine + x1.1 pop when it
-- fills (I3), the low pulse (I4), Refused's shake + two red flashes (I5), the squid tilt carrying it (I7), Reset; and
-- GameplayScreen building it from the template's attribute with no change of its own.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local CrosshairRig = require(MatchHudFolder.Screens.CrosshairRig)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local DT = 1 / 240 -- the synthetic frame
local STYLES: any = CrosshairConfig.Styles
local MOTION: any = CrosshairConfig.Motion
local GAUGE: any = CrosshairConfig.Gauge
local LOOK: any = CrosshairConfig.Look -- (2026-10-16, GameplayHUDNew)
local TINT: any = CrosshairConfig.HitTint
local BUBBLES: any = CrosshairConfig.Bubbles
local ARC: any = CrosshairConfig.Arc -- (2026-10-19, Trythis HUD)
local ORDER ={ "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }
-- a gun per class; no SMG is live yet (D8): the retired GyreSplatling still resolves to it through its Splatling reticle
local GUNS: { [string]: string } = {
	Rifle = "InkAK",
	SMG = "GyreSplatling",
	Sniper = "InkSniper",
	Explosive = "InkRPG",
	Shotgun = "InkShotgun",
	Pistol = "InkPistol",
}

type Bench = { Rig: any, Host: ScreenGui, Crosshair: Frame, Now: number, Input: { [string]: any } }

-- A rig in a 200 x 200 "Crosshair" frame of a ScreenGui that is never parented, in kid form with `weaponId` in hand and
-- its spread at the first-shot cone (no bloom).
local function bench(weaponId: string?): Bench
	local host = Instance.new("ScreenGui")
	host.Name = "CrosshairRigSpec"
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.BackgroundTransparency = 1
	crosshair.Size = UDim2.fromOffset(200, 200)
	crosshair.Parent = host
	local id = weaponId or "InkAK"
	return {
		Rig = CrosshairRig.new(crosshair),
		Host = host,
		Crosshair = crosshair,
		Now = 10,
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

-- Steps and renders `seconds` of frames (at least one) after applying `changes` to the bench's input (they stay for
-- later runs); `each` sees every frame's Inspect(). Returns the last Inspect().
local function run(b: Bench, seconds: number, changes: { [string]: any }?, each: ((view: any) -> ())?): any
	for key, value in changes or {} do
		b.Input[key] = value
	end
	local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
	for _ = 1, frames do
		b.Now += DT
		b.Rig:Step(b.Now, DT, table.clone(b.Input))
		b.Rig:Render(b.Now, false)
		if each ~= nil then
			each(b.Rig:Inspect())
		end
	end
	return b.Rig:Inspect()
end

-- That gun in hand with its spread at its first-shot cone.
local function hold(weaponId: string): { [string]: any }
	return { WeaponId = weaponId, Spread = CrosshairRig.minSpread(weaponId) }
end

local function close(b: Bench)
	b.Rig:Destroy()
	b.Host:Destroy()
end

local function guiCount(root: Instance, visibleOnly: boolean): number
	local count = 0
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") and (not visibleOnly or item.Visible) then
			count += 1
		end
	end
	return count
end

-- The drawing carries the turn: the root, or one of its shown parts, is rotated by `degrees` (mod 360).
local function turnedBy(root: GuiObject, degrees: number): boolean
	local function near(rotation: number): boolean
		local diff = (rotation - degrees) % 360
		return math.min(diff, 360 - diff) < 0.5
	end
	if near(root.Rotation) then
		return true
	end
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") and item.Visible and near(item.Rotation) then
			return true
		end
	end
	return false
end

-- (2026-10-16, GameplayHUDNew) helpers for the look, the hit colours and the bubbles
local INK = Color3.fromHex("#a6f01a") -- the gauge's colour in the bubble checks (Lime)

local function part(b: Bench, name: string): any
	return b.Rig:Inspect().Root:FindFirstChild(name)
end

local function strokeOf(item: Instance?): UIStroke?
	return if item ~= nil then item:FindFirstChildOfClass("UIStroke") else nil
end

local function sameColor(a: Color3?, b: Color3?, tolerance: number?): boolean
	if a == nil or b == nil then
		return false
	end
	local e = tolerance or 1e-3
	return math.abs(a.R - b.R) <= e and math.abs(a.G - b.G) <= e and math.abs(a.B - b.B) <= e
end

local function colorText(c: Color3?): string
	return if c == nil then "nil" else string.format("(%d, %d, %d)", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

-- The shown bubble bodies under the rig's root.
local function shownBubbles(root: Instance): { Frame }
	local list = {}
	for _, item in root:GetChildren() do
		if item:IsA("Frame") and item.Visible and string.match(item.Name, "^Bubble%d+$") ~= nil then
			table.insert(list, item)
		end
	end
	return list
end

-- Steps and renders `seconds` of frames with the gauge shown (opts.Alpha, default 1) at share(t) (t = seconds since
-- the call), filled with INK; opts.Still renders as if a fade owned the screen. Like run() otherwise.
local function gaugeRun(b: Bench, seconds: number, share: (number) -> number, changes: { [string]: any }?, each: ((view: any) -> ())?, opts: { Still: boolean?, Alpha: number? }?): any
	for key, value in changes or {} do
		b.Input[key] = value
	end
	local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
	local start = b.Now
	local still = opts ~= nil and opts.Still == true
	local alpha = if opts ~= nil and opts.Alpha ~= nil then opts.Alpha else 1
	for _ = 1, frames do
		b.Now += DT
		b.Rig:Step(b.Now, DT, table.clone(b.Input))
		b.Rig:SetGauge(share(b.Now - start), false, INK)
		b.Rig:SetGaugeAlpha(alpha)
		b.Rig:Render(b.Now, still)
		if each ~= nil then
			each(b.Rig:Inspect())
		end
	end
	return b.Rig:Inspect()
end

local function rising(from: number, rate: number): (number) -> number
	return function(t: number): number
		return math.min(1, from + rate * t)
	end
end

local function level(value: number): (number) -> number
	return function(): number
		return value
	end
end

-- GameplayScreen on a detached copy of the live template (the place is only read).
local function hudCopy(host: Instance, classic: boolean): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	local gui = ScreenCloner.CloneScreen(source, host)
	-- (2026-10-27, polish) these are the per-class rig's checks: the copy says "Rig" whatever the template says (a live
	-- FinalV2 box says "New" after the swap: Hud/CrosshairNew checks that one), "Classic" for the rollback
	local screen = gui:FindFirstChild("Screen")
	local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
	if crosshair ~= nil then
		crosshair:SetAttribute("CrosshairStyle", if classic then "Classic" else "Rig")
	end
	return gui
end

-- 2 v 2: the viewer is id 1 (team 1) with InkAK / InkPistol / InkGrenade, slot 1 in hand, a 30-round magazine.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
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

local function frame(now: number): GameplayScreen.FrameInfo
	return {
		Dt = 1 / 60,
		Now = now,
		ServerNow = Workspace:GetServerTimeNow(),
		Device = "KeyboardMouse",
		Camera = Workspace.CurrentCamera,
	}
end

-- Is GameplayScreen wired to the rig? (Edit mode reads its source; a game VM, which can't, asks a screen.) The live
-- template rolled back to Classic is reported separately.
local function integration(): (boolean, string)
	local ok, mentions = pcall(function(): boolean
		return string.find((MatchHudFolder.Screens.GameplayScreen :: any).Source, "CrosshairRig", 1, true) ~= nil
	end)
	if ok then
		return mentions, if mentions then "" else "GameplayScreen doesn't use CrosshairRig yet: the MatchHud integration isn't in Studio"
	end
	local host = Instance.new("Folder")
	local built, has = pcall(function(): boolean
		local gui = hudCopy(host, false)
		if gui == nil then
			return false
		end
		local screen = GameplayScreen.new({ Gui = gui, Store = world() })
		screen:Step(frame(1))
		local found = (screen:Inspect() :: any).Crosshair ~= nil
		screen:Destroy()
		return found
	end)
	host:Destroy()
	if built and has then
		return true, ""
	end
	return false, "GameplayScreen:Inspect() has no Crosshair: the MatchHud integration isn't in Studio"
end

local function rolledBack(): boolean
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	local screen = if source ~= nil then source:FindFirstChild("Screen") else nil
	local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
	return crosshair ~= nil and crosshair:GetAttribute("CrosshairStyle") == "Classic"
end

-- (2026-10-19, Trythis HUD) helpers for the ink arc
local ARC_CENTRE = Vector2.new(-40, -3.066) -- design px from the crosshair's centre: the circle the arc nearly lies on
local ARC_RADIUS = 72.96

-- A bench whose Crosshair box has GaugeStyle = "Arc" (the Trythis template's mark), as bench() otherwise.
local function arcBench(weaponId: string?): Bench
	local host = Instance.new("ScreenGui")
	host.Name = "CrosshairRigSpec"
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.BackgroundTransparency = 1
	crosshair.Size = UDim2.fromOffset(200, 200)
	crosshair:SetAttribute("GaugeStyle", "Arc")
	crosshair.Parent = host
	local id = weaponId or "InkAK"
	return {
		Rig = CrosshairRig.new(crosshair),
		Host = host,
		Crosshair = crosshair,
		Now = 10,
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

-- An arc picture's centre and size in design px from the rig's centre (the arc places with Scale of the 200 px box).
local function fine(item: GuiObject): (Vector2, Vector2)
	local p, s = item.Position, item.Size
	return Vector2.new((p.X.Scale - 0.5) * 200 + p.X.Offset, (p.Y.Scale - 0.5) * 200 + p.Y.Offset),
		Vector2.new(s.X.Scale * 200 + s.X.Offset, s.Y.Scale * 200 + s.Y.Offset)
end

-- The span of a picture its "Crop" gradient shows solid: its first and last solid times (0 top .. 1 bottom).
local function cropSpan(item: Instance): (number, number)
	local gradient = item:FindFirstChild("Crop")
	if gradient == nil or not gradient:IsA("UIGradient") then
		return 0, 1
	end
	local top, bottom = nil :: number?, nil :: number?
	for _, key in gradient.Transparency.Keypoints do
		if key.Value <= 1e-3 then
			top = top or key.Time
			bottom = key.Time
		end
	end
	return top or 1, bottom or 0
end

-- Where a share's point of the arc sits down the arc pictures (0 top .. 1 bottom).
local function vOf(point: Vector2): number
	return (point.Y - ARC.Box.Y) / ARC.Box.Height
end

local function arcPoint(share: number): Vector2
	local point = CrosshairRig.arcAt(share)
	return point
end

local function turn(v: Vector2, degrees: number): Vector2
	local a = math.rad(degrees)
	return Vector2.new(v.X * math.cos(a) - v.Y * math.sin(a), v.X * math.sin(a) + v.Y * math.cos(a))
end

-- The arc parts (ArcTrack, ArcFill, ...) shown under the rig's root.
local function shownArc(root: Instance): { string }
	local list = {}
	for _, item in root:GetChildren() do
		if item:IsA("GuiObject") and item.Visible and string.sub(item.Name, 1, 3) == "Arc" then
			table.insert(list, item.Name)
		end
	end
	table.sort(list)
	return list
end

local INTEGRATED, WHY = integration()
local ROLLED_BACK = rolledBack()

return function(t: TestKit.Context)
	t.describe("CrosshairConfig: the class map, the first-shot cone and the gauge's spot", function()
		t.it("gives every live gun one of the six crosshairs; unknown guns get the default", function()
			local live = 0
			for weaponId, def in WeaponConfig.Weapons :: any do
				if type(def) == "table" and def.Retired ~= true then
					live += 1
					local style = CrosshairRig.styleFor(weaponId)
					t.expect(if STYLES[style] ~= nil then "a class" else weaponId .. " -> " .. tostring(style)).toBe("a class")
				end
			end
			t.expect(live >= 6).toBe(true)
			for style, weaponId in GUNS do
				t.expect(CrosshairRig.styleFor(weaponId)).toBe(style)
			end
			t.expect(CrosshairRig.styleFor("InkBurstRifle")).toBe("Rifle") -- the burst rifle is an assault rifle too
			-- the map and the fallbacks only name real classes
			for _, style in CrosshairConfig.Weapons :: any do
				t.expect(STYLES[style] ~= nil).toBe(true)
			end
			for _, style in CrosshairConfig.ByReticle :: any do
				t.expect(STYLES[style] ~= nil).toBe(true)
			end
			t.expect(STYLES[CrosshairConfig.Default] ~= nil).toBe(true)
			for _, unknown in { "NoSuchGun", "" } do
				t.expect(CrosshairRig.styleFor(unknown)).toBe(CrosshairConfig.Default)
			end
			t.expect(CrosshairRig.styleFor(nil)).toBe(CrosshairConfig.Default)
			for _, style in ORDER do
				t.expect(STYLES[style] ~= nil).toBe(true)
			end
		end)

		t.it("measures the bloom from the first-shot cone: Spread.Ground x FirstShotScale (0 when the gun has none)", function()
			t.expect(CrosshairRig.minSpread("InkAK")).toBeCloseTo(5.5 * 0.45, 1e-6)
			for weaponId, def in WeaponConfig.Weapons :: any do
				local spread = if type(def) == "table" then def.Spread else nil
				if type(spread) == "table" and type(spread.Ground) == "number" then
					local scale = if type(spread.FirstShotScale) == "number" then spread.FirstShotScale else 1
					t.expect(CrosshairRig.minSpread(weaponId)).toBeCloseTo(spread.Ground * scale, 1e-6)
				else
					t.expect(CrosshairRig.minSpread(weaponId)).toBe(0)
				end
			end
			t.expect(CrosshairRig.minSpread("NoSuchGun")).toBe(0)
			t.expect(CrosshairRig.minSpread(nil)).toBe(0)
		end)

		t.it("puts the ink gauge at the reference video's recharge widget x 2/3 (design px from the crosshair's centre)", function()
			-- the plan's numbers
			t.expect(GAUGE.IconX).toBeCloseTo(63.7, 1e-6)
			t.expect(GAUGE.IconY).toBeCloseTo(63, 1e-6)
			t.expect(GAUGE.IconHeight).toBeCloseTo(30.7, 1e-6)
			t.expect(GAUGE.BarX).toBeCloseTo(63.7, 1e-6)
			t.expect(GAUGE.BarY).toBeCloseTo(93.3, 1e-6)
			t.expect(GAUGE.BarWidth).toBeCloseTo(42, 1e-6)
			t.expect(GAUGE.BarHeight).toBeCloseTo(8, 1e-6)
			-- ... are the video's (physical px: icon 46 tall at (+95.5, +94.5); bar 63 x 12 centred at (+95.5, +140))
			local k = 2 / 3
			t.expect(GAUGE.IconX).toBeCloseTo(95.5 * k, 0.05)
			t.expect(GAUGE.IconY).toBeCloseTo(94.5 * k, 0.05)
			t.expect(GAUGE.IconHeight).toBeCloseTo(46 * k, 0.05)
			t.expect(GAUGE.BarY).toBeCloseTo(140 * k, 0.05)
			t.expect(GAUGE.BarWidth).toBeCloseTo(63 * k, 0.05)
			t.expect(GAUGE.BarHeight).toBeCloseTo(12 * k, 0.05)
			-- the bar sits under the drop, inside the 200 x 200 crosshair box
			t.expect(GAUGE.BarY - GAUGE.BarHeight / 2 > GAUGE.IconY + GAUGE.IconHeight / 2).toBe(true)
			t.expect(GAUGE.BarX + GAUGE.BarWidth / 2 <= 100).toBe(true)
			t.expect(GAUGE.BarY + GAUGE.BarHeight / 2 <= 100).toBe(true)
		end)

		t.it("keeps the motion the plan measured: 20 degree tilt in 0.05 s, out with tau 0.075 s, a 27 px squid pop", function()
			t.expect(MOTION.Tilt).toBe(20)
			t.expect(MOTION.TiltIn).toBeCloseTo(0.05, 1e-6)
			t.expect(MOTION.TiltOutTau).toBeCloseTo(0.075, 1e-6)
			t.expect(MOTION.SquidPop).toBe(27)
			t.expect(MOTION.SquidHold).toBe(12)
			t.expect(MOTION.SideDead).toBeCloseTo(0.3, 1e-6)
			t.expect((MOTION :: any).SideTurn).toBe(nil) -- (2026-10-12) the camera's turn no longer picks a side
			t.expect(MOTION.SidePop).toBe(10)
			t.expect(MOTION.SwitchOut).toBeCloseTo(0.08, 1e-6)
			t.expect(MOTION.SwitchIn).toBeCloseTo(0.22, 1e-6)
			t.expect((CrosshairConfig.Reduced :: any).Tilt).toBe(0)
			t.expect(STYLES.Rifle.Rest).toBe(25)
			t.expect(STYLES.Rifle.Kick).toBe(5)
		end)
	end)

	t.describe("CrosshairRig on a detached frame", function()
		t.it("builds its parts in a CrosshairRig frame, renders every class, and Destroy removes it", function()
			local b = bench("InkAK")
			local root = b.Rig:Inspect().Root
			t.expect(root).never.toBeNil()
			t.expect(root:IsA("Frame")).toBe(true)
			t.expect(root.Name).toBe("CrosshairRig")
			t.expect(root.Parent).toBe(b.Crosshair)
			local most = 0
			for _, style in ORDER do
				local view = run(b, 0.4, hold(GUNS[style]))
				t.expect(view.Style).toBe(style)
				for _, still in { false, true } do
					local ok, err = pcall(function()
						b.Rig:Render(b.Now, still)
					end)
					t.expect(if ok then "rendered" else style .. ": " .. tostring(err)).toBe("rendered")
				end
				t.expect(guiCount(root, true) > 0).toBe(true) -- something shows
				most = math.max(most, guiCount(root, false))
			end
			t.expect(most > 20).toBe(true)
			b.Rig:Destroy()
			t.expect(root.Parent).toBeNil()
			t.expect(b.Crosshair:FindFirstChild("CrosshairRig")).toBeNil()
			b.Host:Destroy()
		end)

		t.it("follows the gun in hand: the class changes on the Step after WeaponId does", function()
			local b = bench("InkAK")
			t.expect(run(b, DT).Style).toBe("Rifle")
			for _, case in {
				{ "InkSniper", "Sniper" },
				{ "InkRPG", "Explosive" },
				{ "InkBurstRifle", "Rifle" },
				{ "InkShotgun", "Shotgun" },
				{ "InkPistol", "Pistol" },
				{ "GyreSplatling", "SMG" },
				{ "NoSuchGun", CrosshairConfig.Default },
			} do
				t.expect(run(b, DT, hold(case[1])).Style).toBe(case[2])
			end
			-- a switch ends at rest: no leftover spread or turn
			local view = run(b, 0.6, hold("InkAK"))
			t.expect(view.Style).toBe("Rifle")
			t.expect(view.Arms < 1).toBe(true)
			t.expect(math.abs(view.Tilt) < 0.01).toBe(true)
			close(b)
		end)

		t.it("renders each class's states: sniper charge and zoom, the rocket unloaded and reloading, hostile", function()
			local b = bench("InkSniper")
			for _, charge in { 0, 0.3, 0.7, 1 } do
				run(b, 0.05, { Charge = charge, Zoom = if charge > 0.5 then 1 else 0 })
			end
			local view = run(b, 0.3, { Charge = 1 })
			t.expect(view.Charge).toBeCloseTo(1, 0.05)
			view = run(b, 0.3, { Charge = 0, Zoom = 0 })
			t.expect(view.Charge).toBeCloseTo(0, 0.05)
			-- the rocket: dimmed while unloaded, re-armed after the reload
			run(b, 0.3, hold("InkRPG"))
			view = run(b, 0.2, { Ammo = 0 })
			t.expect(view.Loaded).toBe(false)
			view = run(b, 0.2, { Reloading = true })
			t.expect(view.Loaded).toBe(false)
			view = run(b, 0.5, { Reloading = false, Ammo = 1 })
			t.expect(view.Loaded).toBe(true)
			-- an enemy under the crosshair tints it red within a few frames, and back
			for _, style in ORDER do
				run(b, 0.1, hold(GUNS[style]))
				run(b, 0.1, { Reloading = true, Ammo = 0 })
				run(b, 0.1, { Reloading = false, Ammo = 30 })
			end
			view = run(b, 0.3, { Hostile = true })
			t.expect(view.Hostile > 0.9).toBe(true)
			view = run(b, 0.3, { Hostile = false })
			t.expect(view.Hostile < 0.1).toBe(true)
			close(b)
		end)
	end)

	t.describe("CrosshairRig squid-mode tilt (toward the way the player moves)", function()
		t.it("snaps 20 degrees toward the movement on a dive (right = clockwise) and across on a direction change; the centre stays", function()
			local b = bench("InkAK")
			local view = run(b, 0.2, { Lateral = 1 }) -- strafing right in kid form
			t.expect(view.Squid).toBe(false)
			t.expect(math.abs(view.Tilt) < 0.01).toBe(true)
			local root = view.Root :: GuiObject
			local position, anchor, size = root.Position, root.AnchorPoint, root.Size
			view = run(b, 0.06, { Squid = true, Swim = 1 })
			t.expect(view.Squid).toBe(true)
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			t.expect(view.Side).toBe(1)
			view = run(b, 0.3) -- holds while swimming
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			t.expect(turnedBy(root, view.Tilt)).toBe(true)
			-- the centre never moves: the root keeps its place and size
			t.expect(root.Position).toBe(position)
			t.expect(root.AnchorPoint).toBe(anchor)
			t.expect(root.Size).toBe(size)
			view = run(b, 0.06, { Lateral = -1 }) -- the other way: just as sharp
			t.expect(view.Tilt).toBeCloseTo(-20, 0.6)
			t.expect(view.Side).toBe(-1)
			t.expect(turnedBy(root, view.Tilt)).toBe(true)
			t.expect(root.Position).toBe(position)
			close(b)
		end)

		t.it("keeps the last side when moving straight or turning the camera, ignores small sideways input", function()
			local b = bench("InkAK")
			run(b, 0.1, { Lateral = -1 })
			run(b, 0.06, { Squid = true })
			local view = run(b, 0.3, { Lateral = 0, YawRate = 0 })
			t.expect(view.Tilt).toBeCloseTo(-20, 0.6)
			t.expect(view.Side).toBe(-1)
			view = run(b, 0.3, { Lateral = 0.1 }) -- inside the 0.3 dead zone
			t.expect(view.Tilt).toBeCloseTo(-20, 0.6)
			t.expect(view.Side).toBe(-1)
			view = run(b, 0.3, { Lateral = 0, YawRate = 30 }) -- a slow turn doesn't pick a side
			t.expect(view.Side).toBe(-1)
			-- (2026-10-12, user: "Crosshair shifting right and left when in squid mode") steering with the mouse while
			-- swimming straight keeps the side: fast turns either way, flipping every few frames, never flip the tilt
			local largest, smallest = -math.huge, math.huge
			local function watch(frameView: any)
				largest = math.max(largest, frameView.Tilt)
				smallest = math.min(smallest, frameView.Tilt)
			end
			for flip = 1, 8 do
				run(b, 0.05, { Lateral = 0, YawRate = if flip % 2 == 0 then 300 else -300 }, watch)
			end
			t.expect(smallest).toBeCloseTo(-20, 0.6)
			t.expect(largest).toBeCloseTo(-20, 0.6)
			view = run(b, 0.1, { Lateral = 0, YawRate = 100 }) -- turning right while moving straight
			t.expect(view.Tilt).toBeCloseTo(-20, 0.6)
			t.expect(view.Side).toBe(-1)
			-- moving sideways does pick the side, whatever the camera does
			view = run(b, 0.1, { Lateral = 1, YawRate = -100 })
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			t.expect(view.Side).toBe(1)
			view = run(b, 0.3, { Lateral = -0.1, YawRate = 0 })
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			t.expect(view.Side).toBe(1)
			close(b)
		end)

		t.it("dives already tilted left while strafing left (the side is tracked in kid form)", function()
			local b = bench("InkAK")
			local view = run(b, 0.2, { Lateral = -1 })
			t.expect(view.Side).toBe(-1)
			t.expect(math.abs(view.Tilt) < 0.01).toBe(true) -- kid form stays upright
			local highest = -math.huge
			view = run(b, 0.06, { Squid = true }, function(frameView)
				highest = math.max(highest, frameView.Tilt)
			end)
			t.expect(highest <= 0.01).toBe(true) -- never swung right first
			t.expect(view.Tilt).toBeCloseTo(-20, 0.6)
			t.expect(view.Side).toBe(-1)
			close(b)
		end)

		t.it("eases back upright when the squid pops out: steadily, under 1.05 degrees after 0.25 s", function()
			local b = bench("InkAK")
			run(b, 0.1, { Lateral = 1 })
			run(b, 0.3, { Squid = true })
			local last = 20
			local steady, flipped = true, false
			local at = 0
			local midway = nil :: number?
			local view = run(b, 0.25, { Squid = false }, function(frameView)
				at += DT
				local tilt = frameView.Tilt
				if math.abs(tilt) > last + 1e-6 then
					steady = false
				end
				if tilt < -1e-6 then
					flipped = true
				end
				last = math.abs(tilt)
				if midway == nil and at >= 0.05 - 1e-9 then
					midway = tilt
				end
			end)
			t.expect(view.Squid).toBe(false)
			t.expect(steady).toBe(true) -- monotonic toward 0
			t.expect(flipped).toBe(false)
			t.expect(math.abs(view.Tilt) < 1.05).toBe(true)
			-- an ease, not a snap (the reference: 20 -> 14 -> 10 -> 4 -> 1 -> 0 at 30 fps)
			t.expect(midway ~= nil and (midway :: number) > 5 and (midway :: number) < 15).toBe(true)
			view = run(b, 0.5)
			t.expect(math.abs(view.Tilt) < 0.05).toBe(true)
			close(b)
		end)

		t.it("never tilts with reduced motion (D9)", function()
			local b = bench("InkAK")
			local largest = 0
			local function watch(frameView: any)
				largest = math.max(largest, math.abs(frameView.Tilt))
			end
			run(b, 0.1, { Lateral = 1, Reduced = true }, watch)
			run(b, 0.3, { Squid = true }, watch)
			run(b, 0.3, { Lateral = -1 }, watch)
			run(b, 0.3, { Lateral = 0, YawRate = 200 }, watch)
			local view = run(b, 0.3, { Squid = false }, watch)
			t.expect(largest < 1e-3).toBe(true)
			t.expect(view.Squid).toBe(false)
			close(b)
		end)
	end)

	t.describe("CrosshairRig arms (bloom, kick, squid pop)", function()
		t.it("kicks the rifle's arms out by its Kick on a shot, then closes them back to the bloom", function()
			local b = bench("InkAK")
			local before = run(b, 0.5).Arms
			t.expect(before < 0.5).toBe(true) -- at rest: no bloom at the first-shot cone
			b.Rig:Shot(b.Now)
			local peak = b.Rig:Inspect().Arms
			run(b, 0.05, nil, function(frameView)
				peak = math.max(peak, frameView.Arms)
			end)
			t.expect(peak - before).toBeCloseTo(STYLES.Rifle.Kick, 1.25)
			local view = run(b, 0.5)
			t.expect(view.Arms < 1).toBe(true)
			close(b)
		end)

		t.it("opens with the spread fast and closes slower (rates 30/s and 14/s), up to the class's Max", function()
			local b = bench("InkAK")
			local cone = CrosshairRig.minSpread("InkAK")
			run(b, 0.5)
			local target = 5 * STYLES.Rifle.PerDeg -- 5 degrees above the cone
			local opened = run(b, 0.08, { Spread = cone + 5 }).Arms
			t.expect(opened >= 0.8 * target and opened <= target + 0.5).toBe(true)
			t.expect(run(b, 0.5).Arms).toBeCloseTo(target, 0.5)
			local closing = run(b, 0.08, { Spread = cone }).Arms
			t.expect(closing > target - opened).toBe(true) -- slower to close than to open
			t.expect(run(b, 0.4).Arms < 1).toBe(true)
			t.expect(run(b, 0.8, { Spread = cone + 100 }).Arms).toBeCloseTo(STYLES.Rifle.Max, 1)
			-- under the cone: no bloom, never inward
			local view = run(b, 0.8, { Spread = 0 })
			t.expect(view.Arms >= -0.01 and view.Arms < 0.5).toBe(true)
			close(b)
		end)

		t.it("bursts the arms open by SquidPop on a dive, settles to the swim spread, opens a little on a side switch", function()
			local b = bench("InkAK")
			local before = run(b, 0.5, { Swim = 1 }).Arms
			local peak = -math.huge
			run(b, 0.15, { Squid = true }, function(frameView)
				peak = math.max(peak, frameView.Arms)
			end)
			t.expect(peak - before >= 0.8 * MOTION.SquidPop and peak - before <= MOTION.SquidPop + 3).toBe(true)
			t.expect(run(b, 1.5).Arms - before).toBeCloseTo(MOTION.SquidHold, 2) -- full swim speed
			t.expect(run(b, 1.5, { Swim = 0 }).Arms - before).toBeCloseTo(0, 1.5) -- still in the ink
			-- a side switch (Swim 0, so nothing else holds them open)
			peak = -math.huge
			run(b, 0.06, { Lateral = -1 }, function(frameView)
				peak = math.max(peak, frameView.Arms)
			end)
			t.expect(peak - before >= 0.6 * MOTION.SidePop and peak - before <= MOTION.SidePop + 2).toBe(true)
			-- popping out closes them with the bloom
			t.expect(run(b, 0.6, { Squid = false, Lateral = 0 }).Arms < 1).toBe(true)
			close(b)
		end)
	end)

	t.describe("CrosshairRig gauge, pose, hits and resets", function()
		t.it("shows the gauge's share and fade as GameplayScreen sets them, and the low state", function()
			local b = bench("InkAK")
			local root = b.Rig:Inspect().Root
			run(b, 0.1)
			local hidden = guiCount(root, true)
			b.Rig:SetGauge(0.5, false)
			b.Rig:SetGaugeAlpha(1)
			b.Rig:Render(b.Now, false)
			local gauge = b.Rig:Inspect().Gauge
			t.expect(gauge.Fraction).toBeCloseTo(0.5, 0.01)
			t.expect(gauge.Shown).toBe(true)
			t.expect(gauge.Alpha > 0.99).toBe(true)
			t.expect(gauge.Low).toBe(false)
			t.expect(guiCount(root, true) > hidden).toBe(true) -- its parts draw
			-- it turns with the rig in squid form
			run(b, 0.1, { Lateral = 1 })
			local view = run(b, 0.2, { Squid = true })
			t.expect(view.Gauge.Shown).toBe(true)
			t.expect(turnedBy(root, view.Tilt)).toBe(true)
			run(b, 0.6, { Squid = false, Lateral = 0 })
			b.Rig:SetGaugeAlpha(0)
			view = run(b, 0.1)
			t.expect(view.Gauge.Shown).toBe(false)
			t.expect(view.Gauge.Alpha < 0.01).toBe(true)
			t.expect(guiCount(root, true)).toBe(hidden)
			b.Rig:SetGauge(0.1, true)
			b.Rig:SetGaugeAlpha(1)
			view = run(b, 0.1)
			t.expect(view.Gauge.Low).toBe(true)
			t.expect(view.Gauge.Fraction).toBeCloseTo(0.1, 0.01)
			close(b)
		end)

		t.it("hides with the HUD's pose and shows again; the pose's scale reaches the rig", function()
			local b = bench("InkAK")
			run(b, 0.1)
			b.Rig:SetPose(1, false, 1, 0)
			b.Rig:Render(b.Now, false)
			t.expect(b.Rig:Inspect().Visible).toBe(false)
			b.Rig:SetPose(1, true, 1, 0)
			b.Rig:Render(b.Now, false)
			t.expect(b.Rig:Inspect().Visible).toBe(true)
			local rest = b.Rig:Inspect().Scale
			b.Rig:SetPose(0.5, true, 1.1, 0.5) -- an entrance, a hit kick, a splat's red
			local view = run(b, 0.05)
			if type(rest) == "number" and type(view.Scale) == "number" then
				t.expect(view.Scale).toBeCloseTo(rest * 0.5 * 1.1, 0.02)
			end
			b.Rig:SetPose(1, true, 1, 0)
			t.expect(run(b, 0.05).Visible).toBe(true)
			close(b)
		end)

		t.it("pops x1.12 when a reload ends (not with reduced motion)", function()
			for _, reduced in { false, true } do
				local b = bench("InkAK")
				local rest = run(b, 0.2, { Reduced = reduced }).Scale
				run(b, 0.3, { Reloading = true })
				local peak = -math.huge
				run(b, MOTION.ReadyPop, { Reloading = false }, function(frameView)
					peak = math.max(peak, frameView.Scale)
				end)
				if reduced then
					t.expect(peak).toBeCloseTo(rest, 1e-3)
				else
					t.expect(peak / rest).toBeCloseTo(1 + MOTION.ReadyPopScale, 0.02)
				end
				t.expect(run(b, 0.3).Scale).toBeCloseTo(rest, 1e-3)
				close(b)
			end
		end)

		t.it("marks hits, head hits and splats, and starts over on Reset", function()
			local b = bench("InkAK")
			run(b, 0.1)
			for _, kind in { "hit", "head", "kill" } do
				local ok, err = pcall(function()
					b.Rig:Hit(b.Now, kind)
					run(b, 0.05)
				end)
				t.expect(if ok then "drawn" else kind .. ": " .. tostring(err)).toBe("drawn")
			end
			run(b, 0.5)
			-- a reset mid-dive, mid-kick, with the gauge up
			run(b, 0.1, { Lateral = 1 })
			run(b, 0.1, { Squid = true })
			b.Rig:Shot(b.Now)
			b.Rig:SetGauge(0.4, true)
			b.Rig:SetGaugeAlpha(1)
			local ok, err = pcall(function()
				b.Rig:Reset()
				b.Rig:Render(b.Now, false)
			end)
			t.expect(if ok then "reset" else tostring(err)).toBe("reset")
			local view = run(b, 0.6, { Squid = false, Lateral = 0 })
			t.expect(view.Style).toBe("Rifle")
			t.expect(math.abs(view.Tilt) < 0.05).toBe(true)
			t.expect(view.Arms < 1).toBe(true)
			close(b)
		end)
	end)

	t.describe("CrosshairRig look (D23: the reference video's pure white with a faint soft edge)", function()
		t.it("keeps the video's sizes, draws pure white parts over a 0.7 px edge at about 26 %, the sniper's brackets at 3.8", function()
			t.expect(LOOK.Outline).toBe(Color3.fromRGB(10, 14, 24))
			t.expect(LOOK.OutlineWidth).toBeCloseTo(0.7, 1e-6)
			t.expect(1 - LOOK.Soft.Transparency).toBeCloseTo(0.26, 0.02)
			t.expect(LOOK.Soft.TrackTransparency > LOOK.Soft.Transparency).toBe(true) -- the gauge's edges fainter still
			t.expect(LOOK.Soft.DropTransparency > LOOK.Soft.Transparency).toBe(true)
			t.expect(STYLES.Sniper.Width).toBeCloseTo(3.8, 1e-6)
			-- the sizes stay (dashes 2.7 x 8 at 25, the dot)
			t.expect(STYLES.Rifle.Len).toBe(8)
			t.expect(STYLES.Rifle.Width).toBeCloseTo(2.7, 1e-6)
			t.expect(STYLES.Rifle.Dot).toBeCloseTo(2.7, 1e-6)
			t.expect(STYLES.Rifle.Rest).toBe(25)
			-- the 10-12 look stays one switch away
			t.expect(LOOK.Navy.Outline).toBe(Color3.fromRGB(14, 22, 32))
			t.expect(LOOK.Navy.OutlineWidth).toBeCloseTo(1.4, 1e-6)
			t.expect(LOOK.Navy.SniperWidth).toBeCloseTo(2.8, 1e-6)
			for _, name in { "SoftEdge", "Bubbles", "HitTint" } do
				t.expect((CrosshairConfig.Switches :: any)[name]).toBe(true)
			end
			local st = STYLES.Rifle
			local ow = LOOK.OutlineWidth
			local b = bench("InkAK")
			b.Rig:SetGauge(0.5, false, INK)
			b.Rig:SetGaugeAlpha(1)
			local view = run(b, 0.4)
			t.expect(view.SoftEdge).toBe(true)
			local bar, back = part(b, "Rifle1"), part(b, "Rifle1Back")
			t.expect(bar.BackgroundColor3).toBe(LOOK.White)
			t.expect(bar.BackgroundTransparency).toBeCloseTo(0, 1e-6)
			t.expect(bar.Size).toBe(UDim2.fromOffset(st.Len, st.Width))
			t.expect(back.BackgroundColor3).toBe(LOOK.Outline)
			t.expect(back.BackgroundTransparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3)
			t.expect(back.Size).toBe(UDim2.fromOffset(st.Len + 2 * ow, st.Width + 2 * ow))
			t.expect(part(b, "Rifle5Back").BackgroundTransparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3) -- the dot's
			-- the gauge's edges: fainter, the same dark
			local track = part(b, "GaugeTrackBack")
			t.expect(track.BackgroundColor3).toBe(LOOK.Outline)
			t.expect(track.BackgroundTransparency).toBeCloseTo(LOOK.Soft.TrackTransparency, 1e-3)
			local drop = part(b, "GaugeDropOutline")
			t.expect(drop.ImageColor3).toBe(LOOK.Outline)
			t.expect(drop.ImageTransparency).toBeCloseTo(LOOK.Soft.DropTransparency, 1e-3)
			-- the sniper's chunkier "( )" (Frame offsets are whole px: 3.8 draws 3, the navy 2.8 drew 2)
			run(b, 0.4, hold("InkSniper"))
			local bracket = part(b, "Sniper1")
			t.expect(bracket.Size.Y.Offset).toBe(math.floor(STYLES.Sniper.Width))
			t.expect(bracket.Size.Y.Offset > math.floor(LOOK.Navy.SniperWidth)).toBe(true)
			-- a ring's edge
			run(b, 0.4, hold("InkRPG"))
			local ringBack = strokeOf(part(b, "ExplosiveRingBack"))
			t.expect(ringBack ~= nil).toBe(true)
			if ringBack ~= nil then
				t.expect(ringBack.Color).toBe(LOOK.Outline)
				t.expect(ringBack.Thickness).toBeCloseTo(STYLES.Explosive.Width + 2 * ow, 1e-4)
				t.expect(ringBack.Transparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3)
			end
			close(b)
		end)

		t.it("maps the Stroke Transparency setting onto the soft edge: its default draws ~26 %, 0 stays solid, 1 none", function()
			local edge = CrosshairRig.edgeTransparency
			t.expect(edge(LOOK.OutlineTransparency, true)).toBeCloseTo(LOOK.Soft.Transparency, 1e-9)
			t.expect(edge(0, true)).toBeCloseTo(0, 1e-9)
			t.expect(edge(1, true)).toBeCloseTo(1, 1e-9)
			local last = -1
			for step = 0, 20 do
				local value = edge(step / 20, true)
				t.expect(value >= last).toBe(true) -- never backwards
				t.expect(edge(step / 20, false)).toBeCloseTo(step / 20, 1e-9) -- without the soft edge: as it is
				last = value
			end
			local b = bench("InkAK")
			for _, value in { 0, 0.5, 1 } do
				b.Rig:ApplySettings({ CrosshairOutlineT = value })
				run(b, DT)
				t.expect(part(b, "Rifle5Back").BackgroundTransparency).toBeCloseTo(edge(value, true), 1e-3)
			end
			close(b)
		end)

		t.it("SoftEdge = false on the Crosshair box brings back the navy outline and the 2.8 brackets, live", function()
			local st = STYLES.Rifle
			local b = bench("InkAK")
			b.Rig:SetGauge(0.5, false, INK)
			b.Rig:SetGaugeAlpha(1)
			run(b, 0.3)
			b.Crosshair:SetAttribute("SoftEdge", false)
			t.expect(CrosshairRig.switchOn(b.Crosshair, "SoftEdge")).toBe(false)
			local view = run(b, DT)
			t.expect(view.SoftEdge).toBe(false)
			local back = part(b, "Rifle1Back")
			local ow = LOOK.Navy.OutlineWidth
			t.expect(back.BackgroundColor3).toBe(LOOK.Navy.Outline)
			t.expect(back.BackgroundTransparency).toBeCloseTo(LOOK.OutlineTransparency, 1e-3)
			t.expect(back.Size).toBe(UDim2.fromOffset(st.Len + 2 * ow, st.Width + 2 * ow))
			t.expect(part(b, "GaugeTrackBack").BackgroundTransparency).toBeCloseTo(GAUGE.OutlineTransparency, 1e-3)
			t.expect(part(b, "GaugeDropOutline").ImageTransparency).toBeCloseTo(LOOK.OutlineTransparency, 1e-3)
			run(b, 0.4, hold("InkSniper"))
			t.expect(part(b, "Sniper1").Size.Y.Offset).toBe(math.floor(LOOK.Navy.SniperWidth))
			run(b, 0.4, hold("InkShotgun"))
			local ringBack = strokeOf(part(b, "ShotgunRingBack"))
			t.expect(ringBack ~= nil and math.abs(ringBack.Thickness - (STYLES.Shotgun.Width + 2 * ow)) < 1e-4).toBe(true)
			t.expect(ringBack ~= nil and ringBack.Color == LOOK.Navy.Outline).toBe(true)
			-- and back
			b.Crosshair:SetAttribute("SoftEdge", nil)
			t.expect(CrosshairRig.switchOn(b.Crosshair, "SoftEdge")).toBe(true)
			run(b, 0.4, hold("InkAK"))
			t.expect(b.Rig:Inspect().SoftEdge).toBe(true)
			t.expect(part(b, "Rifle1Back").BackgroundColor3).toBe(LOOK.Outline)
			t.expect(part(b, "Rifle1Back").BackgroundTransparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3)
			ringBack = strokeOf(part(b, "ShotgunRingBack"))
			t.expect(ringBack ~= nil).toBe(true)
			close(b)
		end)
	end)

	t.describe("CrosshairRig hit colours (D22: the whole crosshair white / yellow / red)", function()
		t.it("tints every part for each hit's hold, then eases back over its fade; the ticks and the gauge keep their colours", function()
			t.expect(TINT.Hit.Color).toBe(Color3.new(1, 1, 1))
			t.expect(TINT.Head.Color).toBe(Color3.fromHex("#ffd23f"))
			t.expect(TINT.Kill.Color).toBe(Color3.fromHex("#ff3b3b"))
			t.expect(TINT.Hit.Priority < TINT.Head.Priority and TINT.Head.Priority < TINT.Kill.Priority).toBe(true)
			local cases = {
				{ Kind = "hit", Key = "Hit", Hold = 0.1, Fade = 0.15, Tick = LOOK.White },
				{ Kind = "head", Key = "Head", Hold = 0.25, Fade = 0.2, Tick = LOOK.Gold },
				{ Kind = "kill", Key = "Kill", Hold = 0.45, Fade = 0.25, Tick = LOOK.Red },
			}
			for _, case in cases do
				local tint = TINT[case.Key]
				t.expect(tint.Hold).toBeCloseTo(case.Hold, 1e-6)
				t.expect(tint.Fade).toBeCloseTo(case.Fade, 1e-6)
				-- an enemy under the crosshair, so even the white flash shows (the hover red turns white)
				local b = bench("InkAK")
				b.Rig:SetGauge(0.5, false, INK)
				b.Rig:SetGaugeAlpha(1)
				local rest = run(b, 0.3, { Hostile = true })
				t.expect(sameColor(rest.Color, LOOK.Hostile, 0.01)).toBe(true)
				b.Rig:Hit(b.Now, case.Kind)
				local view = run(b, DT)
				t.expect(case.Kind .. " " .. colorText(view.Color)).toBe(case.Kind .. " " .. colorText(tint.Color))
				t.expect(view.Tint.Kind).toBe(case.Kind)
				t.expect(view.Tint.Amount).toBeCloseTo(1, 1e-6)
				t.expect(sameColor(part(b, "Rifle1").BackgroundColor3, tint.Color)).toBe(true) -- the whole crosshair
				t.expect(sameColor(part(b, "Rifle5").BackgroundColor3, tint.Color)).toBe(true) -- its dot too
				t.expect(part(b, "Ticks1").BackgroundColor3).toBe(case.Tick) -- the ticks keep their own colour
				t.expect(part(b, "GaugeTrack").BackgroundColor3).toBe(LOOK.White) -- the gauge keeps its own
				t.expect(sameColor(part(b, "GaugeFill").BackgroundColor3, INK)).toBe(true)
				-- holds ...
				view = run(b, case.Hold - 2 * DT)
				t.expect(view.Tint.Amount).toBeCloseTo(1, 1e-6)
				-- ... then eases back
				view = run(b, case.Fade / 2 + DT)
				t.expect(view.Tint.Amount > 0.3 and view.Tint.Amount < 0.7).toBe(true)
				view = run(b, case.Fade / 2 + 2 * DT)
				t.expect(view.Tint.Amount).toBe(0)
				t.expect(sameColor(view.Color, LOOK.Hostile, 0.01)).toBe(true)
				close(b)
			end
			-- reduced motion keeps the colours (only the motion goes)
			local b = bench("InkAK")
			run(b, 0.1, { Reduced = true })
			b.Rig:Hit(b.Now, "kill")
			t.expect(sameColor(run(b, DT).Color, TINT.Kill.Color)).toBe(true)
			close(b)
		end)

		t.it("never cuts a stronger colour short with a weaker hit while it holds; a weaker one takes over after", function()
			local b = bench("InkAK")
			run(b, 0.2)
			b.Rig:Hit(b.Now, "kill")
			run(b, 0.1)
			b.Rig:Hit(b.Now, "hit") -- a pellet after the splat
			local view = run(b, DT)
			t.expect(view.Tint.Kind).toBe("kill")
			t.expect(sameColor(view.Color, TINT.Kill.Color)).toBe(true)
			b.Rig:Hit(b.Now, "head")
			view = run(b, DT)
			t.expect(view.Tint.Kind).toBe("kill")
			t.expect(part(b, "Ticks1").BackgroundColor3).toBe(LOOK.Gold) -- the ticks mark each hit as it comes
			-- the splat's hold is over: a regular hit flashes white
			run(b, TINT.Kill.Hold)
			b.Rig:Hit(b.Now, "hit")
			view = run(b, DT)
			t.expect(view.Tint.Kind).toBe("hit")
			t.expect(sameColor(view.Color, TINT.Hit.Color)).toBe(true)
			-- a stronger one takes over at once; an equal one starts over
			b.Rig:Hit(b.Now, "head")
			view = run(b, DT)
			t.expect(view.Tint.Kind).toBe("head")
			t.expect(sameColor(view.Color, TINT.Head.Color)).toBe(true)
			run(b, TINT.Head.Hold - 0.05)
			b.Rig:Hit(b.Now, "head")
			view = run(b, 0.1)
			t.expect(view.Tint.Amount).toBeCloseTo(1, 1e-6) -- held again from the second head hit
			b.Rig:Hit(b.Now, "kill")
			view = run(b, DT)
			t.expect(view.Tint.Kind).toBe("kill")
			-- Reset forgets it
			b.Rig:Reset()
			view = run(b, DT)
			t.expect(view.Tint.Kind).toBeNil()
			t.expect(view.Tint.Amount).toBe(0)
			close(b)
		end)

		t.it("HitTint = false on the Crosshair box: only the ticks colour", function()
			local b = bench("InkAK")
			run(b, 0.2)
			b.Crosshair:SetAttribute("HitTint", false)
			b.Rig:Hit(b.Now, "kill")
			local view = run(b, DT)
			t.expect(view.Tint.Amount).toBe(0)
			t.expect(view.Color).toBe(LOOK.White)
			t.expect(part(b, "Rifle1").BackgroundColor3).toBe(LOOK.White)
			t.expect(part(b, "Ticks1").BackgroundColor3).toBe(LOOK.Red)
			b.Crosshair:SetAttribute("HitTint", nil)
			view = run(b, DT)
			t.expect(sameColor(view.Color, TINT.Kill.Color)).toBe(true) -- the splat still holds
			close(b)
		end)
	end)

	t.describe("CrosshairRig recharge bubbles (D24)", function()
		t.it("rise while the share rises, about 15 a second, in the gauge's colour; none while level or full", function()
			t.expect(BUBBLES.Rate).toBe(15)
			t.expect(BUBBLES.Radius[1]).toBeCloseTo(1.6, 1e-6)
			t.expect(BUBBLES.Radius[2]).toBeCloseTo(3.4, 1e-6)
			t.expect(BUBBLES.Rise[1]).toBe(10)
			t.expect(BUBBLES.Rise[2]).toBe(22)
			local b = bench("InkAK")
			local root = b.Rig:Inspect().Root
			local view = gaugeRun(b, 0.4, level(0.3)) -- shown but not refilling (just fired)
			t.expect(view.BubblesMade).toBe(0)
			t.expect(view.Bubbles).toBe(0)
			local most, wrong, big = 0, 0, 0
			view = gaugeRun(b, 1, rising(0.3, 0.4), nil, function(frameView)
				most = math.max(most, frameView.Bubbles)
				for _, body in shownBubbles(root) do
					if body.BackgroundTransparency < 0.999 and not sameColor(body.BackgroundColor3, INK) then
						wrong += 1
					end
					-- radius 1.6-3.4 px, growing to x1.2; the pop's ring to x2
					if body.Size.X.Offset > 2 * BUBBLES.Radius[2] * 1.2 * 2 + 1 then
						big += 1
					end
				end
			end)
			t.expect(view.BubblesMade).toBeCloseTo(BUBBLES.Rate, 2.5)
			t.expect(view.Refilling).toBe(true)
			t.expect(most > 3 and most <= BUBBLES.Pool).toBe(true)
			t.expect(wrong).toBe(0)
			t.expect(big).toBe(0)
			-- full: no more, and the last ones pop and go
			gaugeRun(b, 0.25, rising(0.7, 2))
			local made = b.Rig:Inspect().BubblesMade
			view = gaugeRun(b, 1.2, level(1))
			t.expect(view.BubblesMade).toBe(made)
			t.expect(view.Bubbles).toBe(0)
			t.expect(#shownBubbles(root)).toBe(0)
			t.expect(view.Refilling).toBe(false)
			close(b)
		end)

		t.it("each rises 9-22 px off the bar or out of the drop, then pops in a tiny white ring", function()
			local b = bench("InkAK")
			gaugeRun(b, 0.3, level(0.3))
			gaugeRun(b, DT, level(0.35)) -- one rise: Bubble1 is the first out of the pool
			local first = part(b, "Bubble1")
			t.expect(first.Visible).toBe(true)
			local startY = first.Position.Y.Offset
			local highest = startY
			local popped, shineInPop, ringWhite = false, false, true
			gaugeRun(b, 1.1, level(0.35), nil, function()
				if first.Visible then
					if first.BackgroundTransparency < 0.999 then
						if not popped then
							highest = math.min(highest, first.Position.Y.Offset)
						end
					else
						popped = true
						local ring = strokeOf(first)
						if ring == nil or ring.Transparency >= 1 or ring.Color ~= LOOK.White then
							ringWhite = false
						end
						if part(b, "Bubble1Shine").Visible then
							shineInPop = true
						end
					end
				end
			end)
			local rise = startY - highest
			t.expect(rise >= BUBBLES.DropRise[1] - 2 and rise <= BUBBLES.Rise[2] + 1).toBe(true)
			t.expect(popped).toBe(true)
			t.expect(ringWhite).toBe(true)
			t.expect(shineInPop).toBe(false)
			t.expect(first.Visible).toBe(false) -- gone after its pop
			close(b)
		end)

		t.it("turn with the rig in squid form: the spots are the upright ones turned by the tilt", function()
			local b = bench("InkAK")
			run(b, 0.1, { Lateral = 1 })
			local view = run(b, 0.2, { Squid = true })
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			local root = view.Root
			local seen, outside, moved = 0, 0, 0
			local function inUpright(x: number, y: number): boolean
				-- where bubbles live upright: over the bar (x 42.7-84.7, from y 90 up 22) or the drop (63.7 +- 10, y 56-71)
				return x >= 35 and x <= 92 and y >= 45 and y <= 95
			end
			gaugeRun(b, 0.8, rising(0.2, 0.6), nil, function(frameView)
				local a = math.rad(-frameView.Tilt)
				for _, body in shownBubbles(root) do
					local x, y = body.Position.X.Offset, body.Position.Y.Offset
					seen += 1
					local ux, uy = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
					if not inUpright(ux, uy) then
						outside += 1
					end
					if not inUpright(x, y) then
						moved += 1
					end
				end
			end)
			t.expect(seen > 0).toBe(true)
			t.expect(outside).toBe(0)
			t.expect(moved > 0).toBe(true)
			close(b)
		end)

		t.it("none with reduced motion, in a fade, with the gauge hidden, just after a gun switch or with Bubbles off; a shot clears them", function()
			local b = bench("InkAK")
			local root = b.Rig:Inspect().Root
			gaugeRun(b, 0.3, level(0.2))
			local made = b.Rig:Inspect().BubblesMade
			-- reduced motion
			local view = gaugeRun(b, 0.5, rising(0.2, 0.3), { Reduced = true })
			t.expect(view.BubblesMade).toBe(made)
			t.expect(#shownBubbles(root)).toBe(0)
			-- a fade owns the screen
			view = gaugeRun(b, 0.5, rising(0.35, 0.3), { Reduced = false }, nil, { Still = true })
			t.expect(view.BubblesMade).toBe(made)
			t.expect(#shownBubbles(root)).toBe(0)
			-- the gauge barely shown
			view = gaugeRun(b, 0.5, rising(0.5, 0.3), nil, nil, { Alpha = 0.1 })
			t.expect(view.BubblesMade).toBe(made)
			-- the switch
			b.Crosshair:SetAttribute("Bubbles", false)
			view = gaugeRun(b, 0.5, rising(0.2, 0.3))
			t.expect(view.BubblesMade).toBe(made)
			t.expect(#shownBubbles(root)).toBe(0)
			b.Crosshair:SetAttribute("Bubbles", nil)
			view = gaugeRun(b, 0.3, rising(0.2, 0.3))
			t.expect(view.BubblesMade > made).toBe(true)
			t.expect(#shownBubbles(root) > 0).toBe(true)
			-- a shot: the rising ones go at once, none while the share stays put
			b.Rig:Shot(b.Now)
			view = gaugeRun(b, DT, level(0.25))
			t.expect(view.Bubbles).toBe(0)
			t.expect(#shownBubbles(root)).toBe(0)
			made = view.BubblesMade
			view = gaugeRun(b, 0.3, level(0.25))
			t.expect(view.BubblesMade).toBe(made)
			-- a gun switch: the share eases to the new gun's, so no bubbles for SwitchQuiet
			view = gaugeRun(b, BUBBLES.SwitchQuiet - 0.05, rising(0.25, 0.5), hold("InkPistol"))
			t.expect(view.BubblesMade).toBe(made)
			view = gaugeRun(b, 0.3, rising(0.45, 0.5))
			t.expect(view.BubblesMade > made).toBe(true)
			close(b)
		end)

		t.it("never uses more than the pool, and Reset clears them", function()
			local b = bench("InkAK")
			gaugeRun(b, 0.2, level(0))
			local most = 0
			gaugeRun(b, 3, rising(0, 0.3), nil, function(frameView)
				most = math.max(most, frameView.Bubbles)
			end)
			t.expect(most > 0 and most <= BUBBLES.Pool).toBe(true)
			t.expect(b.Rig:Inspect().Bubbles > 0).toBe(true)
			b.Rig:Reset()
			t.expect(b.Rig:Inspect().Bubbles).toBe(0)
			run(b, DT)
			t.expect(#shownBubbles(b.Rig:Inspect().Root)).toBe(0)
			close(b)
		end)
	end)

	t.describe("CrosshairRig ink arc (2026-10-19, Trythis: GaugeStyle = \"Arc\")", function()
		t.it("draws the Figma Ink Arc: its path, strokes and colours, its pictures, inside the crosshair box", function()
			-- the Figma values (1059:1993, design px; the crosshair's centre at (960, 540))
			t.expect(ARC.Centre).toBe(Vector2.new(960, 540))
			local path = ARC.Path
			t.expect(#path).toBe(2)
			t.expect((path[1][1] - Vector2.new(981.2, 497.2)).Magnitude < 1e-3).toBe(true)
			t.expect((path[1][2] - Vector2.new(988.881, 509.029)).Magnitude < 1e-3).toBe(true)
			t.expect((path[1][4] - Vector2.new(992.969, 536.934)).Magnitude < 1e-3).toBe(true)
			t.expect((path[2][3] - Vector2.new(988.881, 564.84)).Magnitude < 1e-3).toBe(true)
			t.expect((path[2][4] - Vector2.new(981.2, 576.669)).Magnitude < 1e-3).toBe(true)
			t.expect(ARC.Width).toBeCloseTo(6.72, 1e-6)
			t.expect(ARC.HighlightWidth).toBeCloseTo(2.11, 1e-6)
			t.expect(ARC.TrackColor).toBe(Color3.fromHex("#2A2440"))
			t.expect(ARC.Low.Color).toBe(Color3.fromHex("#ff4b4b"))
			t.expect(ARC.Refused.Color).toBe(Color3.fromHex("#ff4b4b"))
			-- the plan's motion numbers (PLAN.md §5)
			t.expect(ARC.Ghost.Hold).toBeCloseTo(0.18, 1e-6)
			t.expect(ARC.Ghost.Drain).toBeCloseTo(1.6, 1e-6)
			t.expect(ARC.Ghost.Max).toBeCloseTo(0.14, 1e-6)
			t.expect(ARC.Full.Shine).toBeCloseTo(0.3, 1e-6)
			t.expect(ARC.Full.PopScale).toBeCloseTo(1.1, 1e-6)
			t.expect(ARC.Low.Mix).toBeCloseTo(0.6, 1e-6)
			t.expect(GAUGE.LowPulseRate).toBe(9)
			t.expect(ARC.Refused.Amplitude).toBeCloseTo(3.2, 1e-6)
			t.expect(ARC.Refused.Shake).toBeCloseTo(0.3, 1e-6)
			t.expect(ARC.Refused.Flash).toBeCloseTo(0.125, 1e-6)
			t.expect(ARC.Refused.Flashes).toBe(2)
			t.expect(ARC.Bubbles.InnerShare).toBe(0) -- the outer side only (the plan)
			for _, key in { "TrackImage", "StrokeImage", "ShineImage", "HighlightImage", "DotImage" } do
				t.expect(key .. " " .. tostring(string.match(tostring(ARC[key]), "^rbxassetid://%d+$") ~= nil)).toBe(key .. " true")
			end
			-- the length table: from the bottom end (share 0) up to the top end (share 1), ~84 px, monotonic in y (the
			-- crops need it), the normal on the outer side (away from the circle the arc nearly lies on)
			t.expect(CrosshairRig.ArcLength).toBeCloseTo(84.04, 0.1)
			t.expect((arcPoint(0) - Vector2.new(21.2, 36.669)).Magnitude < 1e-3).toBe(true)
			t.expect((arcPoint(1) - Vector2.new(21.2, -42.8)).Magnitude < 1e-3).toBe(true)
			t.expect((arcPoint(0.5) - Vector2.new(32.969, -3.066)).Magnitude < 0.02).toBe(true)
			local lastY, outward, onCircle = math.huge, true, true
			for step = 0, 50 do
				local point, normal = CrosshairRig.arcAt(step / 50)
				t.expect(point.Y < lastY).toBe(true)
				lastY = point.Y
				if normal:Dot((point - ARC_CENTRE).Unit) < 0.99 then
					outward = false
				end
				if math.abs((point - ARC_CENTRE).Magnitude - ARC_RADIUS) > 0.6 then
					onCircle = false
				end
			end
			t.expect(outward).toBe(true)
			t.expect(onCircle).toBe(true)
			-- the pictures' box holds the outline (11.52 px, round caps) and sits inside the 200 px crosshair box; the
			-- pop's pivot is the arc's middle (Figma (987, 537))
			local box = ARC.Box
			local half = 11.52 / 2
			for step = 0, 50 do
				local point = arcPoint(step / 50)
				t.expect(point.X - half >= box.X and point.X + half <= box.X + box.Width).toBe(true)
				t.expect(point.Y - half >= box.Y and point.Y + half <= box.Y + box.Height).toBe(true)
			end
			t.expect(box.X >= -100 and box.X + box.Width <= 100 and box.Y >= -100 and box.Y + box.Height <= 100).toBe(true)
			t.expect(ARC.Pivot).toBe(Vector2.new(987, 537) - ARC.Centre)
			t.expect(ARC.Pivot).toBe(Vector2.new(box.X + box.Width / 2, box.Y + box.Height / 2))
		end)

		t.it("is switched by the box's GaugeStyle: absent = the pill (no arc parts), \"Arc\" = the arc in its place, live both ways", function()
			-- absent: today's pill, and no arc part is even made
			local b = bench("InkAK")
			local root = b.Rig:Inspect().Root
			local view = gaugeRun(b, 0.2, level(0.5))
			t.expect(view.Gauge.Style).toBe("Pill")
			t.expect(view.Arc).toBeNil()
			t.expect(root:FindFirstChild("ArcTrack")).toBeNil()
			t.expect(part(b, "GaugeTrack").Visible).toBe(true)
			t.expect(part(b, "GaugeFill").Visible).toBe(true)
			t.expect(CrosshairRig.gaugeStyle(b.Crosshair)).toBe("Pill")
			-- turned on live: the arc draws, the pill hides
			b.Crosshair:SetAttribute("GaugeStyle", "Arc")
			view = gaugeRun(b, 0.2, level(0.5))
			t.expect(view.Gauge.Style).toBe("Arc")
			t.expect(view.Arc).never.toBeNil()
			t.expect(part(b, "ArcTrack").Visible).toBe(true)
			t.expect(part(b, "ArcFill").Visible).toBe(true)
			for _, name in { "GaugeTrack", "GaugeTrackBack", "GaugeFill", "GaugeDrop", "GaugeDropFill", "GaugeDropOutline" } do
				t.expect(name .. " " .. tostring(part(b, name).Visible)).toBe(name .. " false")
			end
			-- and off again
			b.Crosshair:SetAttribute("GaugeStyle", nil)
			view = gaugeRun(b, 0.2, level(0.5))
			t.expect(view.Gauge.Style).toBe("Pill")
			t.expect(#shownArc(root)).toBe(0)
			t.expect(part(b, "GaugeTrack").Visible).toBe(true)
			close(b)
			-- built as an Arc box: its parts exist from the bind (a screen fade records them), hidden until drawn
			local a = arcBench("InkAK")
			root = a.Rig:Inspect().Root
			for _, name in { "ArcTrack", "ArcRed", "ArcGhost", "ArcGhostEnd", "ArcFill", "ArcFillEnd", "ArcHighlight", "ArcHighlightEnd", "ArcShine", "ArcMeniscus" } do
				local item = root:FindFirstChild(name)
				t.expect(name .. " " .. tostring(item ~= nil and item:IsA("ImageLabel"))).toBe(name .. " true")
				t.expect(item ~= nil and item.AnchorPoint == Vector2.new(0.5, 0.5)).toBe(true)
			end
			t.expect(#shownArc(root)).toBe(0)
			view = gaugeRun(a, 0.2, level(0.5))
			t.expect(view.Gauge.Style).toBe("Arc")
			close(a)
		end)

		t.it("sits at its Figma spot and crops the fill along the arc as SetGauge moves; the round end sits on the crop line", function()
			local b = arcBench("InkAK")
			local root = b.Rig:Inspect().Root
			local lastTop = math.huge
			for _, share in { 0.1, 0.25, 0.5, 0.75, 0.9 } do
				-- (each step up is a rise: the meniscus shows for Bubbles.RiseHold, so the level settles first)
				local view = gaugeRun(b, 0.3, level(share))
				t.expect(view.Gauge.Fraction).toBeCloseTo(share, 1e-6)
				local track = part(b, "ArcTrack")
				local at, size = fine(track)
				t.expect((at - Vector2.new(27, -3)).Magnitude < 1e-3).toBe(true)
				t.expect((size - Vector2.new(30, 98)).Magnitude < 1e-3).toBe(true)
				t.expect(track.Rotation).toBeCloseTo(0, 1e-3)
				local fill = part(b, "ArcFill")
				t.expect(fill.Visible).toBe(true)
				t.expect(sameColor(fill.ImageColor3, INK)).toBe(true)
				local fat, fsize = fine(fill)
				t.expect((fat - at).Magnitude < 1e-3 and (fsize - size).Magnitude < 1e-3).toBe(true)
				local top, bottom = cropSpan(fill)
				t.expect(top).toBeCloseTo(vOf(arcPoint(share)), 2e-3)
				t.expect(bottom).toBe(1)
				t.expect(top < lastTop).toBe(true) -- a bigger share shows more of the arc, from the bottom up
				lastTop = top
				-- the round end: a 6.72 px dot on the fill's top point, its upper half shown
				local finish = part(b, "ArcFillEnd")
				t.expect(finish.Visible).toBe(true)
				local eat, esize = fine(finish)
				t.expect((eat - arcPoint(share)).Magnitude < 0.01).toBe(true)
				t.expect(esize.X).toBeCloseTo(ARC.Width, 1e-3)
				local etop, ebottom = cropSpan(finish)
				t.expect(etop).toBe(0)
				t.expect(ebottom).toBeCloseTo(0.5, 1e-3)
				t.expect(sameColor(finish.ImageColor3, INK)).toBe(true)
				-- the light line: lighter ink, toward the outer side, stopping 2.5 px short of the fill's top
				local light = part(b, "ArcHighlight")
				t.expect(light.Visible).toBe(true)
				t.expect(sameColor(light.ImageColor3, INK:Lerp(Color3.new(1, 1, 1), ARC.HighlightLighten))).toBe(true)
				local lineTop = arcPoint((share * CrosshairRig.ArcLength - ARC.HighlightInset) / CrosshairRig.ArcLength) + ARC.HighlightOffset
				local ltop = cropSpan(light)
				t.expect(ltop).toBeCloseTo(vOf(lineTop), 2e-3)
				t.expect(ltop > top).toBe(true)
				-- no ghost, red, shine or meniscus at rest
				for _, name in { "ArcGhost", "ArcRed", "ArcShine", "ArcMeniscus" } do
					t.expect(name .. " " .. tostring(part(b, name).Visible)).toBe(name .. " false")
				end
			end
			-- full: the whole picture (its own round end), no dot; empty: no fill at all
			gaugeRun(b, 0.1, level(1))
			local top, bottom = cropSpan(part(b, "ArcFill"))
			t.expect(top).toBe(0)
			t.expect(bottom).toBe(1)
			t.expect(part(b, "ArcFillEnd").Visible).toBe(false)
			gaugeRun(b, 0.1, level(0))
			t.expect(part(b, "ArcFill").Visible).toBe(false)
			t.expect(part(b, "ArcFillEnd").Visible).toBe(false)
			t.expect(part(b, "ArcHighlight").Visible).toBe(false)
			t.expect(part(b, "ArcTrack").Visible).toBe(true) -- the track stays
			-- the fade: SetGaugeAlpha as the pill (GameplayScreen's in 0.18 s on use / out 0.45 s 2 s after full)
			gaugeRun(b, 0.1, level(0.5), nil, nil, { Alpha = 0.5 })
			t.expect(part(b, "ArcTrack").ImageTransparency).toBeCloseTo(0.5, 0.01) -- smooth(0.5) = 0.5
			t.expect(part(b, "ArcFill").ImageTransparency).toBeCloseTo(0.5, 0.01)
			local view = gaugeRun(b, 0.1, level(0.5), nil, nil, { Alpha = 0 })
			t.expect(view.Gauge.Shown).toBe(false)
			t.expect(#shownArc(root)).toBe(0)
			close(b)
		end)

		t.it("I1: a pale ghost of what was just spent holds 0.18 s, drains at 1.6 / s, never more than 0.14 over the fill", function()
			local b = arcBench("InkAK")
			gaugeRun(b, 0.3, level(0.8))
			b.Rig:Shot(b.Now)
			local view = gaugeRun(b, DT, level(0.5))
			t.expect(view.Arc.Ghost).toBeCloseTo(0.5 + ARC.Ghost.Max, 1e-3) -- capped at +0.14
			local ghost = part(b, "ArcGhost")
			t.expect(ghost.Visible).toBe(true)
			local expected = ARC.TrackColor:Lerp(INK:Lerp(Color3.new(1, 1, 1), ARC.Ghost.Lighten), ARC.Ghost.Opacity)
			t.expect(sameColor(ghost.ImageColor3, expected)).toBe(true)
			local top, bottom = cropSpan(ghost)
			t.expect(top).toBeCloseTo(vOf(arcPoint(0.5 + ARC.Ghost.Max)), 2e-3)
			t.expect(bottom).toBeCloseTo(vOf(arcPoint(0.5)), 2e-3) -- from the fill's top up
			local finish = part(b, "ArcGhostEnd")
			t.expect(finish.Visible).toBe(true)
			t.expect((fine(finish) - arcPoint(0.5 + ARC.Ghost.Max)).Magnitude < 0.01).toBe(true)
			-- holds ...
			view = gaugeRun(b, ARC.Ghost.Hold - 2 * DT, level(0.5))
			t.expect(view.Arc.Ghost).toBeCloseTo(0.5 + ARC.Ghost.Max, 1e-3)
			-- ... then drains at 1.6 a second
			view = gaugeRun(b, 0.05, level(0.5))
			t.expect(view.Arc.Ghost).toBeCloseTo(0.5 + ARC.Ghost.Max - ARC.Ghost.Drain * 0.05, 0.012)
			view = gaugeRun(b, 0.1, level(0.5))
			t.expect(view.Arc.Ghost).toBeCloseTo(0.5, 1e-6)
			t.expect(part(b, "ArcGhost").Visible).toBe(false)
			t.expect(part(b, "ArcGhostEnd").Visible).toBe(false)
			-- a smaller drop shows all of it; a rising share never leaves a ghost
			b.Rig:Shot(b.Now)
			view = gaugeRun(b, DT, level(0.45))
			t.expect(view.Arc.Ghost).toBeCloseTo(0.5, 1e-3)
			gaugeRun(b, 0.4, level(0.45))
			local most = 0
			gaugeRun(b, 0.4, rising(0.45, 0.5), nil, function(frameView)
				most = math.max(most, frameView.Arc.Ghost - frameView.Arc.Fraction)
			end)
			t.expect(most < 1e-6).toBe(true)
			close(b)
		end)

		t.it("I2: while the share rises a meniscus pulses on the fill's top and ink bubbles rise off the arc's outer side; none when level or full", function()
			local b = arcBench("InkAK")
			local root = b.Rig:Inspect().Root
			local view = gaugeRun(b, 0.4, level(0.2))
			t.expect(view.BubblesMade).toBe(0)
			t.expect(view.Arc.Meniscus).toBe(false)
			t.expect(part(b, "ArcMeniscus").Visible).toBe(false)
			local seen, inside, beyond, meniscus, frames, wrongTop, below = 0, 0, 0, 0, 0, 0, 0
			view = gaugeRun(b, 1, rising(0.2, 0.4), nil, function(frameView)
				frames += 1
				if frameView.Arc.Meniscus then
					meniscus += 1
					local dot = part(b, "ArcMeniscus")
					if (fine(dot) - arcPoint(frameView.Arc.Fraction)).Magnitude > 0.01 then
						wrongTop += 1
					end
				end
				for _, body in shownBubbles(root) do
					if body.BackgroundTransparency < 0.999 then
						seen += 1
						local at = Vector2.new(body.Position.X.Offset, body.Position.Y.Offset)
						local distance = (at - ARC_CENTRE).Magnitude
						if distance < ARC_RADIUS - ARC.Width / 2 - 1.5 then
							inside += 1 -- on the crosshair's side of the fill
						elseif distance > ARC_RADIUS + ARC.Width / 2 then
							beyond += 1
						end
						if body.ZIndex <= part(b, "ArcMeniscus").ZIndex then
							below += 1
						end
					end
				end
			end)
			t.expect(view.BubblesMade).toBeCloseTo(BUBBLES.Rate, 2.5)
			t.expect(seen > 0).toBe(true)
			t.expect(inside).toBe(0)
			t.expect(beyond > 0).toBe(true)
			t.expect(below).toBe(0) -- drawn over the arc
			t.expect(meniscus > 0.9 * frames).toBe(true)
			t.expect(wrongTop).toBe(0)
			-- full: no more bubbles, no meniscus
			local made = view.BubblesMade
			view = gaugeRun(b, 1.2, level(1))
			t.expect(view.BubblesMade).toBe(made)
			t.expect(view.Bubbles).toBe(0)
			t.expect(view.Arc.Meniscus).toBe(false)
			-- a shot clears the rising ones
			gaugeRun(b, 0.3, rising(0.3, 0.3))
			b.Rig:Shot(b.Now)
			view = gaugeRun(b, DT, level(0.35))
			t.expect(view.Bubbles).toBe(0)
			close(b)
		end)

		t.it("I3: on reaching full a white shine runs up the arc for 0.3 s and it pops x1.1 about its middle; not after a gun switch", function()
			local b = arcBench("InkAK")
			gaugeRun(b, 0.4, level(0.9))
			local peak, shining, shineSeen = 1, 0, false
			local view = gaugeRun(b, 0.6, rising(0.9, 1), nil, function(frameView)
				peak = math.max(peak, frameView.Arc.Pop)
				if frameView.Arc.Shining then
					shining += 1
					if part(b, "ArcShine").Visible then
						shineSeen = true
					end
				end
			end)
			t.expect(peak).toBeCloseTo(ARC.Full.PopScale, 0.005)
			t.expect(shining * DT).toBeCloseTo(ARC.Full.Shine, 2 * DT)
			t.expect(shineSeen).toBe(true)
			t.expect(view.Arc.Pop).toBe(1)
			t.expect(view.Arc.Shining).toBe(false)
			local at, size = fine(part(b, "ArcTrack"))
			t.expect((size - Vector2.new(30, 98)).Magnitude < 1e-3).toBe(true)
			t.expect((at - ARC.Pivot).Magnitude < 1e-3).toBe(true)
			-- mid-pop the pictures grow about the pivot (the arc's middle stays put)
			gaugeRun(b, 0.3, level(0.95))
			gaugeRun(b, DT, level(1))
			view = gaugeRun(b, 0.09, level(1))
			at, size = fine(part(b, "ArcTrack"))
			t.expect(size.Y / 98).toBeCloseTo(view.Arc.Pop, 1e-3)
			t.expect(view.Arc.Pop > 1.05).toBe(true)
			t.expect((at - ARC.Pivot).Magnitude < 1e-3).toBe(true)
			-- a gun switch eases the share to a fuller gun: no shine, no pop
			gaugeRun(b, 0.5, level(0.4))
			peak, shining = 1, 0
			gaugeRun(b, 0.6, rising(0.4, 3), hold("InkPistol"), function(frameView)
				peak = math.max(peak, frameView.Arc.Pop)
				if frameView.Arc.Shining then
					shining += 1
				end
			end)
			t.expect(peak).toBe(1)
			t.expect(shining).toBe(0)
			close(b)
		end)

		t.it("I4: low pulses the fill toward #ff4b4b at 9 rad/s, up to 60 % of the way; otherwise the fill is the ink", function()
			local b = arcBench("InkAK")
			local low = ARC.Low.Color
			local least, most = math.huge, -math.huge
			for _ = 1, math.ceil(1 / DT) do
				b.Now += DT
				b.Rig:Step(b.Now, DT, table.clone(b.Input))
				b.Rig:SetGauge(0.2, true, INK)
				b.Rig:SetGaugeAlpha(1)
				b.Rig:Render(b.Now, false)
				local c = part(b, "ArcFill").ImageColor3
				local share = (c.G - INK.G) / (low.G - INK.G) -- how far toward the red (G moves most)
				least, most = math.min(least, share), math.max(most, share)
				local expected = ARC.Low.Mix * (0.5 + 0.5 * math.sin(b.Now * GAUGE.LowPulseRate))
				t.expect(math.abs(share - expected) < 0.01).toBe(true)
			end
			t.expect(most).toBeCloseTo(ARC.Low.Mix, 0.02)
			t.expect(least).toBeCloseTo(0, 0.02)
			t.expect(sameColor(part(b, "ArcFillEnd").ImageColor3, part(b, "ArcFill").ImageColor3)).toBe(true) -- its round end too
			t.expect(b.Rig:Inspect().Gauge.Low).toBe(true)
			gaugeRun(b, 0.2, level(0.2))
			t.expect(sameColor(part(b, "ArcFill").ImageColor3, INK)).toBe(true)
			close(b)
		end)

		t.it("I5: Refused shakes the arc +-3.2 px for 0.3 s and flashes its empty part red twice; the pill ignores it", function()
			local b = arcBench("InkAK")
			gaugeRun(b, 0.3, level(0.3))
			b.Rig:Refused(b.Now)
			local largest, flashes, wasRed, after = 0, 0, false, nil :: number?
			local start = b.Now
			local wrongCrop = 0
			gaugeRun(b, 0.6, level(0.3), nil, function(frameView)
				local since = b.Now - start
				local at = fine(part(b, "ArcTrack"))
				local dx = at.X - 27
				largest = math.max(largest, math.abs(dx))
				t.expect(math.abs(frameView.Arc.Shake - dx) < 1e-3).toBe(true)
				if since > ARC.Refused.Shake + DT then
					t.expect(math.abs(dx) < 1e-3).toBe(true)
				end
				local red = part(b, "ArcRed").Visible
				t.expect(red).toBe(frameView.Arc.Red)
				if red and not wasRed then
					flashes += 1
				end
				if red then
					local top, bottom = cropSpan(part(b, "ArcRed"))
					if top ~= 0 or math.abs(bottom - vOf(arcPoint(0.3))) > 2e-3 then
						wrongCrop += 1 -- the empty part: from the arc's top end down to the fill
					end
					after = since
				end
				wasRed = red
				-- on in [0, 0.125) and [0.25, 0.375), off between and after
				local window = math.floor(since / ARC.Refused.Flash)
				if since > 0.01 and math.abs(since / ARC.Refused.Flash - math.round(since / ARC.Refused.Flash)) > 0.05 then
					t.expect(red).toBe(window < 2 * ARC.Refused.Flashes and window % 2 == 0)
				end
			end)
			t.expect(largest <= ARC.Refused.Amplitude + 1e-3).toBe(true)
			t.expect(largest > 2).toBe(true)
			t.expect(flashes).toBe(2)
			t.expect(wrongCrop).toBe(0)
			t.expect(after ~= nil and (after :: number) < 0.375 + DT).toBe(true)
			-- calls inside the 0.5 s gap are ignored; later ones work; empty: the whole arc flashes
			b.Rig:Refused(b.Now)
			gaugeRun(b, 0.05, level(0))
			t.expect(part(b, "ArcRed").Visible).toBe(true)
			local top, bottom = cropSpan(part(b, "ArcRed"))
			t.expect(top).toBe(0)
			t.expect(bottom).toBe(1)
			b.Rig:Refused(b.Now) -- 0.05 s later: ignored, the flash doesn't restart
			local view = gaugeRun(b, 0.1, level(0))
			t.expect(view.Arc.Red).toBe(false) -- [0.125, 0.25) of the first one
			-- reduced motion: the red still flashes, no shake
			gaugeRun(b, 0.6, level(0.3), { Reduced = true })
			b.Rig:Refused(b.Now)
			largest = 0
			local red = false
			gaugeRun(b, 0.3, level(0.3), nil, function(frameView)
				largest = math.max(largest, math.abs(frameView.Arc.Shake))
				red = red or frameView.Arc.Red
			end)
			t.expect(largest).toBe(0)
			t.expect(red).toBe(true)
			close(b)
			-- the pill: nothing to draw for it
			local p = bench("InkAK")
			gaugeRun(p, 0.2, level(0.3))
			local ok = pcall(function()
				p.Rig:Refused(p.Now)
				gaugeRun(p, 0.1, level(0.3))
			end)
			t.expect(ok).toBe(true)
			t.expect(p.Rig:Inspect().Root:FindFirstChild("ArcRed")).toBeNil()
			t.expect(p.Rig:Inspect().Arc).toBeNil()
			close(p)
		end)

		t.it("I7: the squid tilt carries the whole arc about the crosshair's centre (its round end and bubbles too)", function()
			local b = arcBench("InkAK")
			local root = b.Rig:Inspect().Root
			gaugeRun(b, 0.1, level(0.5), { Lateral = 1 })
			local view = gaugeRun(b, 0.2, level(0.5), { Squid = true })
			t.expect(view.Tilt).toBeCloseTo(20, 0.6)
			t.expect(view.Arc.Tilt).toBeCloseTo(view.Tilt, 1e-6)
			local track = part(b, "ArcTrack")
			t.expect(track.Rotation).toBeCloseTo(view.Tilt, 0.02)
			t.expect((fine(track) - turn(ARC.Pivot, view.Tilt)).Magnitude < 0.01).toBe(true)
			local finish = part(b, "ArcFillEnd")
			t.expect(finish.Rotation).toBeCloseTo(view.Tilt, 0.02) -- its half-crop stays parallel to the fill's
			t.expect((fine(finish) - turn(arcPoint(0.5), view.Tilt)).Magnitude < 0.01).toBe(true)
			t.expect(turnedBy(root, view.Tilt)).toBe(true)
			-- bubbles while it rises: turned back by the tilt they lie off the arc's outer side
			local seen, inside = 0, 0
			gaugeRun(b, 0.6, rising(0.3, 0.5), nil, function(frameView)
				for _, body in shownBubbles(root) do
					if body.BackgroundTransparency < 0.999 then
						seen += 1
						local upright = turn(Vector2.new(body.Position.X.Offset, body.Position.Y.Offset), -frameView.Tilt)
						if (upright - ARC_CENTRE).Magnitude < ARC_RADIUS - ARC.Width / 2 - 2.5 then
							inside += 1
						end
					end
				end
			end)
			t.expect(seen > 0).toBe(true)
			t.expect(inside).toBe(0)
			-- popping out: back upright
			view = gaugeRun(b, 0.6, level(1), { Squid = false, Lateral = 0 })
			t.expect(math.abs(part(b, "ArcTrack").Rotation) < 0.06).toBe(true)
			close(b)
		end)

		t.it("Reset starts the arc over: no ghost, pop, shake or red flash carries over a respawn", function()
			local b = arcBench("InkAK")
			gaugeRun(b, 0.3, level(0.9))
			b.Rig:Shot(b.Now)
			gaugeRun(b, DT, level(0.6))
			b.Rig:Refused(b.Now)
			gaugeRun(b, 0.05, level(0.6))
			b.Rig:Reset()
			local view = gaugeRun(b, DT, level(1))
			t.expect(view.Arc.Ghost).toBeCloseTo(1, 1e-6)
			t.expect(view.Arc.Shake).toBe(0)
			t.expect(view.Arc.Red).toBe(false)
			t.expect(view.Arc.Pop).toBe(1) -- a respawn's full gun doesn't pop
			t.expect(view.Arc.Shining).toBe(false)
			close(b)
		end)
	end)

	t.describe("GameplayScreen with the rig", function()
		local function test(name: string, body: () -> (), needsLive: boolean)
			if not INTEGRATED then
				t.skip(name .. " (" .. WHY .. ")", body)
			elseif needsLive and ROLLED_BACK then
				t.skip(name .. " (the live template is rolled back: Crosshair.CrosshairStyle = \"Classic\")", body)
			else
				t.it(name, body)
			end
		end

		test("builds the rig in the live template's Crosshair, hides the old reticle and tank, and follows the gun in hand", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host, false)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			for i = 1, 30 do
				screen:Step(frame(1 + i / 60))
			end
			local rig = (screen:Inspect() :: any).Crosshair
			t.expect(rig).never.toBeNil()
			if rig ~= nil then
				t.expect(rig.Style).toBe("Rifle") -- InkAK in hand
				t.expect(rig.Gauge).never.toBeNil()
				t.expect(rig.Root).never.toBeNil()
				t.expect(rig.Root ~= nil and (rig.Root :: Instance):IsDescendantOf(root.Crosshair)).toBe(true)
				t.expect(root.Crosshair.InkTank.Visible).toBe(false)
				local reticle = root.Crosshair.Reticle
				t.expect(not reticle.Visible or reticle.ImageTransparency >= 0.99).toBe(true)
				store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
				for i = 1, 30 do
					screen:Step(frame(2 + i / 60))
				end
				t.expect((screen:Inspect() :: any).Crosshair.Style).toBe("Pistol")
			end
			screen:Destroy()
			host:Destroy()
		end, true)

		test("builds no rig when the template's Crosshair has CrosshairStyle = \"Classic\" (the rollback)", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host, true)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local screen = GameplayScreen.new({ Gui = gui, Store = world() })
			for i = 1, 30 do
				screen:Step(frame(1 + i / 60))
			end
			t.expect((screen:Inspect() :: any).Crosshair).toBeNil()
			t.expect(root.Crosshair:FindFirstChild("CrosshairRig", true)).toBeNil()
			screen:Destroy()
			host:Destroy()
		end, false)

		-- (2026-10-19, Trythis HUD) the template's Crosshair attribute alone switches the gauge: GameplayScreen keeps
		-- feeding SetGauge / SetGaugeAlpha and the rig draws the arc (no GameplayScreen change)
		test("draws the ink arc when the template's Crosshair has GaugeStyle = \"Arc\", the pill without it", function()
			for _, arc in { true, false } do
				local host = Instance.new("Folder")
				local gui = hudCopy(host, false)
				if gui == nil then
					t.fail("no GameplayHUDScreen template")
					return
				end
				local root = gui:FindFirstChild("Screen") :: any
				root.Crosshair:SetAttribute("GaugeStyle", if arc then "Arc" else nil)
				local store = world()
				local screen = GameplayScreen.new({ Gui = gui, Store = store })
				for i = 1, 20 do
					screen:Step(frame(1 + i / 60))
				end
				-- shots drain the magazine: the gauge shows
				store:ApplyAttribute(1, ATTR.Ammo, 12)
				for i = 1, 40 do
					screen:Step(frame(1.4 + i / 60))
				end
				local rig = (screen:Inspect() :: any).Crosshair
				t.expect(rig).never.toBeNil()
				if rig ~= nil then
					t.expect(rig.Gauge.Style).toBe(if arc then "Arc" else "Pill")
					t.expect(rig.Gauge.Shown).toBe(true)
					t.expect(rig.Gauge.Fraction).toBeCloseTo(12 / 30, 0.02)
					local rigRoot = rig.Root :: Instance
					local fill = rigRoot:FindFirstChild("ArcFill") :: GuiObject?
					if arc then
						t.expect(fill ~= nil and fill.Visible).toBe(true)
						t.expect(rigRoot:FindFirstChild("GaugeFill").Visible).toBe(false)
						t.expect(rig.Arc).never.toBeNil()
					else
						t.expect(fill).toBeNil()
						t.expect(rigRoot:FindFirstChild("GaugeFill").Visible).toBe(true)
					end
				end
				screen:Destroy()
				host:Destroy()
			end
		end, false)
	end)
end
