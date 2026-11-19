--!strict
--[[
	AbilityBar — the ability slots 1-3 at the bottom centre of the GameplayHUDScreen (Figma "Gameplay Polishing"
	538:2173, user request 2026-10-07: "The bottom Middle Buttons (1, 2, and 3) will consist of Abilities ... the
	only way to unlock them is by waiting for the 5 seconds to be counted down ... a gray fade out with seconds
	counting down"; the user's choices: slot 1 = the loadout's Special; keys unchanged; locked at spawn and after
	each use). Later the same day (user request: "Add these icons to the bottom icons ... keep the current frame")
	each slot shows the user's white icon (the template's Icon picture: rain cloud, splash, splash) on the designer's
	plate, and slots 2-3 count down after each spawn too.

	  Screen.Abilities.Ability1Btn   the loadout's Special: its key on the key cap (KeyHints "Special": F / the pad
	                                 button; no cap on touch). Locked for SpecialConfig.Lock.Seconds after every
	                                 spawn and every use (record SpecialLockedUntil; SpecialService enforces it):
	                                 the icon greyed, the dark shade draining away from the bottom while Seconds
	                                 counts 5 … 1. After that, while the gauge charges, the shade covers the part not
	                                 charged yet. Full: the icon white, with a pop.
	  Ability2Btn / Ability3Btn      abilities the game doesn't have yet: the same countdown after each spawn (the
	                                 first lock of each life), then they look ready (no key cap: no key uses them).

	Each slot's template parts: Plate, Icon (the slot's picture, tinted grey while it can't be used),
	KeyHint.Keycap.Key, Cooldown (clips) > Shade (the plate's shape, dark), Seconds, Lock (unused: kept hidden).
	Missing parts are skipped. The bar hides with the HUD and while the stage map is open (Visible = false).

	  AbilityBar.new(gui) -> AbilityBar?      (nil when the screen has no Screen.Abilities)
	  :Step(frame)   :Reset()   :Inspect()

	(2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §2 "Abilities"; gated on the screen's Redesign = true
	attribute, read when it binds: without it everything above is unchanged) The slots move on the InkSplat kit (the
	preview's drawAbilities and its special / useSpecial events, reference/hud_redesign/preview/src/), frame-stepped
	(no tweens), each object on ONE UIScale: the button's "UiFxScale" (UiFx's own: UiFx.Button adopts the one made
	here when it binds; today's Ui.pop put a second "HudPop" on the button), the F cap's and Seconds' "HudPop", the
	burst's "InkScale":
	  presence  MatchHud's HudMotion (options.Motion): Pose("Ability1" .. "Ability3") multiplied in, its turn added to
	            the button's own; the F key cap (Ability1Btn.KeyHint.Keycap) takes Pose("AbilityKey")
	  ready     the icon turns white (as today), the slot punches x1.12 (kit time) and one shine crosses its icon
	            (HudMotion.Shine, 0.6 s); the special's slot also throws 5 white droplets (InkSplat Spray on the
	            screen's InkFx layer, as GameplayScreen's score splats) and pops its F cap x1.18 over 0.5 s (real time)
	  use       (the special: SpecialReady true -> false while alive; its lock may only start when the special ends)
	            the slot presses (HudMotion.press: 0.93 -> 1.06 -> 1) and the player's ink (StepInfo.InkColor, else
	            white) bursts behind the plate (InkSplat.Art.Splats[1] at x1.35 the plate, InkSplat.burst); the shade
	            snaps full as today
	  lock      each new second of Seconds stamps from x1.45 (the shade's drain is today's)
	Reduced motion: no movement (the pose at rest, no punch / press / stamp / pop / shine / droplets; the burst only
	flashes).
	  AbilityBar.new(gui, options?)   options { Motion: HudMotion? }    :Destroy()
	  AbilityBar.slotScale / keyScale / secondsScale   the pure curves (specs)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- (2026-10-11, HUD redesign)
local HudMotion = require(script.Parent.Parent.HudMotion) -- (2026-10-11, HUD redesign)

export type StepInfo = {
	Now: number,
	ServerNow: number,
	Device: string,
	Visible: boolean,
	SpecialKey: string, -- the key cap text ("" on touch)
	-- the viewer's record (nil outside a round)
	Alive: boolean,
	SpecialId: string?,
	SpecialReady: boolean,
	SpecialCharge: number, -- 0..1
	SpecialLockedUntil: number, -- ServerTime; 0 = never locked
	InkColor: Color3?, -- (2026-10-11, HUD redesign) the viewer's ink: the special's burst (white when nil)
}

-- (2026-10-11, HUD redesign)
export type Options = {
	Motion: HudMotion.HudMotion?, -- MatchHud's presence timeline (the match-start assembly, the respawn's re-landing)
}

-- (2026-10-11, HUD redesign) a slot's motion parts and moments (only with the redesign)
type SlotFx = {
	Scale: UIScale, -- the button's one UIScale (UiFx's "UiFxScale")
	Written: number, -- what this module last wrote to it (UiFx's hover / press tweens own it while the slot rests)
	Turn: number, -- the button's authored Rotation
	Plate: GuiObject?,
	KeyScale: UIScale?, -- the special's F cap ("HudPop")
	SecondsScale: UIScale?, -- Seconds ("HudPop")
	Shine: HudMotion.Shine?, -- one sweep across the icon when the slot becomes ready
	Burst: ImageLabel?, -- the special's slot: the player's ink bursting behind the plate
	BurstScale: UIScale?,
	BurstShade: UIGradient?,
	ReadyAt: number, -- it became ready (the punch, shine, droplets, F cap pop)
	UsedAt: number, -- the special was used (the press, the burst)
	SecondsAt: number, -- Seconds last showed a new second (its stamp)
	SprayedAt: number, -- the ready whose droplets were thrown
}

type Slot = {
	Index: number,
	Button: GuiButton,
	Icon: ImageLabel?,
	KeyHint: GuiObject?,
	Key: Instance?,
	Cooldown: GuiObject?,
	Shade: GuiObject?,
	Seconds: Instance?,
	Lock: GuiObject?,
	-- the plate's rect in the slot (scale), the Cooldown frame's home
	PlateCenter: Vector2,
	PlateSize: Vector2,
	State: string, -- "Locked" | "Charging" | "Ready" | "Off"
	Fill: number, -- the shade's share of the plate (0..1)
	SecondsShown: number?,
	Fx: SlotFx?, -- (2026-10-11, HUD redesign)
}

type Fields = {
	_root: GuiObject,
	_slots: { Slot },
	_visible: boolean?,
	_spawnLock: number?, -- slots 2-3: the first SpecialLockedUntil of this life (the spawn's lock)
	_deathLock: number?, -- SpecialLockedUntil while splatted (a new value is the next spawn's lock)
	-- (2026-10-11, HUD redesign)
	_redesign: boolean, -- the screen's Redesign attribute when it bound
	_motion: HudMotion.HudMotion?,
	_layer: GuiObject?, -- the screen's InkFx layer (the special's droplets)
	_spray: InkSplat.Spray?,
	_specialWas: boolean?, -- SpecialReady on the last frame
	_aliveWas: boolean, -- Alive on the last frame
	_now: number,
}

local AbilityBar = {}
AbilityBar.__index = AbilityBar

export type AbilityBar = typeof(setmetatable({} :: Fields, AbilityBar))

AbilityBar.Slots = 3
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(150, 150, 160) -- the icon while the slot can't be used
local READY_POP = 1.18
-- (2026-10-11, HUD redesign) the preview's drawAbilities and its "special" / "useSpecial" events
local HIDDEN = 0.001
local BUTTON_SCALE = "UiFxScale" -- UiFx's own UIScale on a button (UiFx.Button adopts one that is already there)
local READY_PUNCH = 1.12 -- the slot's punch when it becomes ready (the kit's punch, at its time)
local READY_SHINE_AT = 0.1 -- s after it: one shine across the icon
local READY_SHINE: HudMotion.ShineOptions = { Duration = 0.6, Width = 0.2, Strength = 0.9 }
local READY_DROPS = 5 -- the special's white droplets (InkSplat.dropletCount: fewer on Medium, none on Low)
local READY_DROP_RADIUS = 0.465 -- of the plate's on-screen width (70 px at 1080p with the x0.85 plates)
local READY_DROP_DISTANCE = { 0.2, 0.6 }
local READY_DROP_SIZE = { 8, 15 }
local KEY_POP, KEY_POP_TIME = 1.18, 0.5 -- the F cap pops to this over this many real s
local SECONDS_FROM = 1.45 -- each lock second stamps down from this
local BURST_AT = 0.04 -- s after the use: the ink bursts behind the plate
local BURST_SIZE = 1.35 -- of the plate's width (square)
local BURST_DROP = 4 / 152 -- of the plate's height below its middle
local BURST_SHADE = 0.12 -- UiFx.ShadeSequence amount: a light top, the ink, a dark bottom

local function rectOf(object: GuiObject): (Vector2, Vector2)
	return Vector2.new(object.Position.X.Scale, object.Position.Y.Scale), Vector2.new(object.Size.X.Scale, object.Size.Y.Scale)
end

-- The shade covers the top `fill` of the plate (the bright part grows from the bottom): the Cooldown frame is
-- that band of the plate (it clips), the Shade inside it keeps the plate's full shape and place.
local function setFill(slot: Slot, fill: number)
	local cooldown, shade = slot.Cooldown, slot.Shade
	fill = math.clamp(fill, 0, 1)
	slot.Fill = fill
	if cooldown == nil then
		return
	end
	if fill < 0.005 then
		cooldown.Visible = false
		return
	end
	cooldown.Visible = true
	local center, size = slot.PlateCenter, slot.PlateSize
	local top = center.Y - size.Y / 2
	cooldown.Size = UDim2.fromScale(size.X, size.Y * fill)
	cooldown.Position = UDim2.fromScale(center.X, top + size.Y * fill / 2)
	if shade ~= nil then
		shade.Size = UDim2.fromScale(1, 1 / fill)
		shade.Position = UDim2.fromScale(0.5, 0.5 / fill)
	end
end

local function setSeconds(slot: Slot, seconds: number?, now: number?)
	if slot.SecondsShown == seconds then
		return
	end
	slot.SecondsShown = seconds
	local label = slot.Seconds
	if label == nil then
		return
	end
	if seconds == nil then
		(label :: GuiObject).Visible = false
		return
	end
	(label :: GuiObject).Visible = true
	Ui.setText(label, tostring(seconds))
	local fx = slot.Fx
	if fx ~= nil then
		fx.SecondsAt = now or -math.huge -- (2026-10-11, HUD redesign) it stamps (stepFx), no tween
		return
	end
	if not UiFx.IsReducedMotion() and label:IsA("GuiObject") then
		Ui.pop(label, 1.3, 0.22)
	end
end

local function setState(slot: Slot, state: string, now: number?)
	if slot.State == state then
		return
	end
	local before = slot.State
	slot.State = state
	local icon = slot.Icon
	if icon ~= nil then
		icon.ImageColor3 = if state == "Ready" then WHITE else GREY
	end
	local fx = slot.Fx
	if fx ~= nil then
		-- (2026-10-11, HUD redesign) ready: the punch, the shine, the special's droplets and F cap (stepFx); no tween
		if state == "Ready" and before ~= "Off" and now ~= nil then
			fx.ReadyAt = now
			local shine = fx.Shine
			if shine ~= nil then
				shine:Play(now + READY_SHINE_AT)
			end
		end
		return
	end
	if state == "Ready" and before ~= "Off" and not UiFx.IsReducedMotion() then
		Ui.pop(slot.Button, READY_POP, 0.3)
	end
end

-- A lock ending at `lockedUntil` (ServerTime): the shade drains while Seconds counts down. False when it's over.
local function stepLock(slot: Slot, lockedUntil: number, serverNow: number, now: number?): boolean
	local left = lockedUntil - serverNow
	if left <= 0 then
		return false
	end
	setState(slot, "Locked", now)
	setFill(slot, left / math.max(SpecialConfig.Lock.Seconds, 0.001))
	setSeconds(slot, math.ceil(left - 1e-3), now)
	return true
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, HUD redesign) the slots' motion
------------------------------------------------------------------------------------------------

-- A stamp `age` s after it starts (HudMotion.stamp, the kit's Stamp from `from`): on its very first frame it is already
-- at `from` (never one frame at rest first); 1 outside it.
local function stamped(age: number, from: number): number
	if age < 0 or age >= HudMotion.stampEnd() then
		return 1
	end
	return if age == 0 then from else HudMotion.stamp(age, from)
end

-- A slot's scale: its presence pose (HudMotion), the ready punch `readyAge` s after it became ready and the press
-- `usedAge` s after the special was used, multiplied (one UIScale). Reduced motion: the pose alone.
function AbilityBar.slotScale(poseScale: number, readyAge: number, usedAge: number, reduced: boolean?): number
	local scale = poseScale
	if not reduced then
		scale *= HudMotion.punch(readyAge, READY_PUNCH) * HudMotion.press(usedAge)
	end
	return math.max(scale, HIDDEN)
end

-- The F cap's scale: its presence pose and the ready pop (x1.18 and back over 0.5 real s).
function AbilityBar.keyScale(poseScale: number, readyAge: number, reduced: boolean?): number
	local scale = poseScale
	if not reduced then
		scale *= HudMotion.kick(readyAge, KEY_POP - 1, KEY_POP_TIME)
	end
	return math.max(scale, HIDDEN)
end

-- Seconds' scale `age` s after it showed a new second: it stamps down from x1.45.
function AbilityBar.secondsScale(age: number, reduced: boolean?): number
	return if reduced then 1 else stamped(age, SECONDS_FROM)
end

-- A named, non-archivable UIScale on `gui` (the one there already, else a new one): one UIScale per object.
local function scaleOn(gui: Instance, name: string): UIScale
	local existing = gui:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Archivable = false
	scale.Parent = gui
	return scale
end

local function setScale(scale: UIScale, value: number)
	if math.abs(scale.Scale - value) > 1e-4 then
		scale.Scale = value
	end
end

-- The special's burst: a white splat behind the plate (one ZIndex under the slot's lowest part), shaded with the
-- player's ink when it is used, hidden until then.
local function addBurst(slot: Slot, fx: SlotFx)
	local button = slot.Button
	local lowest = math.huge
	for _, child in button:GetChildren() do
		if child:IsA("GuiObject") then
			lowest = math.min(lowest, child.ZIndex)
		end
	end
	local burst = Instance.new("ImageLabel")
	burst.Name = "InkBurst"
	burst.Archivable = false
	burst.BackgroundTransparency = 1
	burst.BorderSizePixel = 0
	burst.Image = InkSplat.Art.Splats[1]
	burst.ImageTransparency = 1
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	local center, size = slot.PlateCenter, slot.PlateSize
	burst.Position = UDim2.fromScale(center.X, center.Y + size.Y * BURST_DROP)
	burst.Size = UDim2.fromScale(size.X * BURST_SIZE, size.X * BURST_SIZE)
	burst.ZIndex = if lowest < math.huge then lowest - 1 else 0
	burst.Active = false
	burst.Visible = false
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.DominantAxis = Enum.DominantAxis.Width
	square.Archivable = false
	square.Parent = burst
	local shade = Instance.new("UIGradient")
	shade.Name = "InkShade"
	shade.Archivable = false
	shade.Rotation = 90
	shade.Color = UiFx.ShadeSequence(WHITE, BURST_SHADE)
	shade.Parent = burst
	burst:SetAttribute("InkSplatFx", true)
	burst.Parent = button
	fx.Burst = burst
	fx.BurstScale = scaleOn(burst, "InkScale")
	fx.BurstShade = shade
end

-- A slot's motion parts: the button's one UIScale, the F cap's and Seconds' scales, the icon's shine, the burst.
local function newFx(slot: Slot, plate: GuiObject?): SlotFx
	local button = slot.Button
	local scale = scaleOn(button, BUTTON_SCALE)
	local fx: SlotFx = {
		Scale = scale,
		Written = scale.Scale,
		Turn = button.Rotation,
		Plate = plate,
		KeyScale = nil,
		SecondsScale = nil,
		Shine = nil,
		Burst = nil,
		BurstScale = nil,
		BurstShade = nil,
		ReadyAt = -math.huge,
		UsedAt = -math.huge,
		SecondsAt = -math.huge,
		SprayedAt = -math.huge,
	}
	local keycap = if slot.Index == 1 then Ui.gui(button, "KeyHint.Keycap") else nil
	if keycap ~= nil then
		fx.KeyScale = scaleOn(keycap, "HudPop")
	end
	local seconds = slot.Seconds
	if seconds ~= nil and seconds:IsA("GuiObject") then
		fx.SecondsScale = scaleOn(seconds, "HudPop")
	end
	local icon = slot.Icon
	if icon ~= nil then
		fx.Shine = HudMotion.Shine.new(icon, READY_SHINE)
	end
	if slot.Index == 1 then
		addBurst(slot, fx)
	end
	return fx
end

-- The special used: SpecialReady true -> false while alive and shown (the lock may only start when the special ends):
-- its slot presses and the player's ink bursts behind it.
local function noteUse(self: AbilityBar, frame: StepInfo)
	local ready = frame.SpecialReady
	if self._specialWas == true and not ready and frame.Alive and self._aliveWas and frame.Visible then
		for _, slot in self._slots do
			local fx = slot.Fx
			if slot.Index == 1 and fx ~= nil then
				fx.UsedAt = frame.Now
				local shade = fx.BurstShade
				if shade ~= nil then
					shade.Color = UiFx.ShadeSequence(frame.InkColor or WHITE, BURST_SHADE)
				end
			end
		end
	end
	self._specialWas = ready
	self._aliveWas = frame.Alive
end

-- The special's white droplets off its plate (the screen's InkFx layer).
local function launchDrops(self: AbilityBar, slot: Slot, fx: SlotFx, now: number, reduced: boolean)
	local spray, layer = self._spray, self._layer
	if spray == nil or layer == nil then
		return
	end
	local anchor: GuiObject = fx.Plate or slot.Button
	local centre = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 - layer.AbsolutePosition
	spray:Launch(now, centre, anchor.AbsoluteSize.X * READY_DROP_RADIUS, WHITE, {
		Count = READY_DROPS,
		Distance = READY_DROP_DISTANCE,
		Size = READY_DROP_SIZE,
	}, reduced)
end

local function stepBurst(fx: SlotFx, now: number, reduced: boolean)
	local burst, scale = fx.Burst, fx.BurstScale
	if burst == nil or scale == nil then
		return
	end
	local pose = InkSplat.burst(now - fx.UsedAt - BURST_AT, reduced)
	local shown = pose.Alpha > 0.002
	if burst.Visible ~= shown then
		burst.Visible = shown
	end
	if shown then
		burst.ImageTransparency = 1 - pose.Alpha
		setScale(scale, math.max(pose.Scale, HIDDEN))
	end
end

-- Every slot's motion `now`: presence x punch x press on the button, the F cap, Seconds' stamp, the shine, the burst,
-- the droplets.
local function stepFx(self: AbilityBar, frame: StepInfo)
	local now = frame.Now
	local reduced = UiFx.IsReducedMotion()
	local motion = self._motion
	local keyPose = if motion ~= nil then motion:Pose("AbilityKey", now) else nil
	for _, slot in self._slots do
		local fx = slot.Fx
		if fx == nil then
			continue
		end
		local pose = if motion ~= nil then motion:Pose("Ability" .. slot.Index, now) else nil
		local scale = AbilityBar.slotScale(if pose ~= nil then pose.Scale else 1, now - fx.ReadyAt, now - fx.UsedAt, reduced)
		if math.abs(scale - fx.Written) > 1e-4 then
			fx.Written = scale
			fx.Scale.Scale = scale
		end
		local button = slot.Button
		local turn = fx.Turn + (if pose ~= nil then pose.Rotation else 0)
		if math.abs(button.Rotation - turn) > 1e-3 then
			button.Rotation = turn
		end
		local keyScale = fx.KeyScale
		if keyScale ~= nil then
			setScale(keyScale, AbilityBar.keyScale(if keyPose ~= nil then keyPose.Scale else 1, now - fx.ReadyAt, reduced))
		end
		local secondsScale = fx.SecondsScale
		if secondsScale ~= nil then
			setScale(secondsScale, AbilityBar.secondsScale(now - fx.SecondsAt, reduced))
		end
		local shine = fx.Shine
		if shine ~= nil then
			shine:Step(now)
		end
		stepBurst(fx, now, reduced)
		if slot.Index == 1 and fx.SprayedAt < fx.ReadyAt then
			fx.SprayedAt = fx.ReadyAt
			launchDrops(self, slot, fx, now, reduced)
		end
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Step(now)
	end
end

-- A slot's motion back at rest (a new match / source).
local function resetFx(slot: Slot, fx: SlotFx)
	fx.ReadyAt = -math.huge
	fx.UsedAt = -math.huge
	fx.SecondsAt = -math.huge
	fx.SprayedAt = -math.huge
	if fx.Written ~= 1 then
		fx.Written = 1
		fx.Scale.Scale = 1
	end
	if slot.Button.Rotation ~= fx.Turn then
		slot.Button.Rotation = fx.Turn
	end
	if fx.KeyScale ~= nil then
		setScale(fx.KeyScale :: UIScale, 1)
	end
	if fx.SecondsScale ~= nil then
		setScale(fx.SecondsScale :: UIScale, 1)
	end
	if fx.Shine ~= nil then
		(fx.Shine :: HudMotion.Shine):Step(math.huge) -- a sweep stops
	end
	if fx.Burst ~= nil then
		(fx.Burst :: ImageLabel).Visible = false
	end
end

function AbilityBar.new(gui: ScreenGui, options: Options?): AbilityBar?
	local root = Ui.gui(gui, "Screen") or gui
	local bar = Ui.gui(root, "Abilities")
	if bar == nil then
		return nil
	end
	local redesign = gui:GetAttribute("Redesign") == true -- (2026-10-11, HUD redesign) read once, at bind
	local self = setmetatable({
		_root = bar,
		_slots = {},
		_visible = nil,
		_spawnLock = nil,
		_deathLock = nil,
		_redesign = redesign,
		_motion = if options ~= nil then options.Motion else nil,
		_layer = nil,
		_spray = nil,
		_specialWas = nil,
		_aliveWas = false,
		_now = 0,
	} :: Fields, AbilityBar)
	if redesign then
		-- (2026-10-11, HUD redesign) the special's droplets fly on the screen's full-size InkFx layer (GameplayScreen's
		-- and the kill banner's): the kit sizes droplets by their layer's height, so never a layer inside the bar
		local layer = InkSplat.layer(root, "InkFx", 15)
		self._layer = layer
		self._spray = InkSplat.Spray.new(layer)
	end
	for index = 1, AbilityBar.Slots do
		local found = bar:FindFirstChild("Ability" .. index .. "Btn")
		if found == nil or not found:IsA("GuiButton") then
			continue
		end
		local button = found :: GuiButton
		button.Selectable = false -- the bar only shows state: its keys are the game's own
		local plate = Ui.gui(button, "Plate")
		local center, size = Vector2.new(0.5, 0.5), Vector2.new(1, 1)
		if plate ~= nil then
			center, size = rectOf(plate)
		end
		local slot: Slot = {
			Index = index,
			Button = button,
			Icon = Ui.image(button, "Icon"),
			KeyHint = Ui.gui(button, "KeyHint"),
			Key = Ui.find(button, "KeyHint.Keycap.Key"),
			Cooldown = Ui.gui(button, "Cooldown"),
			Shade = Ui.gui(button, "Cooldown.Shade"),
			Seconds = Ui.find(button, "Seconds"),
			Lock = Ui.gui(button, "Lock"),
			PlateCenter = center,
			PlateSize = size,
			State = "Off",
			Fill = 0,
			SecondsShown = -1,
			Fx = nil,
		}
		if redesign then
			slot.Fx = newFx(slot, plate)
		end
		if slot.Lock ~= nil then
			(slot.Lock :: GuiObject).Visible = false
		end
		if index > 1 and slot.KeyHint ~= nil then
			(slot.KeyHint :: GuiObject).Visible = false
		end
		setSeconds(slot, nil)
		setFill(slot, 1)
		setState(slot, "Locked")
		table.insert(self._slots, slot)
	end
	return self
end

function AbilityBar.Step(self: AbilityBar, frame: StepInfo)
	-- slots 2-3 count down the spawn's lock only (the special's own uses lock slot 1): the first lock value of each life
	local lock = frame.SpecialLockedUntil
	if not frame.Alive then
		self._deathLock = lock
		self._spawnLock = nil
	elseif self._spawnLock == nil and lock > 0 and lock ~= self._deathLock then
		self._spawnLock = lock
	end
	local now = frame.Now
	if self._redesign then
		self._now = now
		noteUse(self, frame) -- (2026-10-11, HUD redesign)
	end
	local visible = frame.Visible
	if self._visible ~= visible then
		self._visible = visible
		self._root.Visible = visible
	end
	if not visible then
		local spray = self._spray
		if spray ~= nil then
			spray:Clear() -- (2026-10-11, HUD redesign) the droplets are on the screen's layer, not in the bar
		end
		return
	end
	for _, slot in self._slots do
		if slot.Index ~= 1 then
			if not stepLock(slot, self._spawnLock or 0, frame.ServerNow, now) then
				setState(slot, "Ready", now)
				setFill(slot, 0)
				setSeconds(slot, nil)
			end
			continue
		end
		local key = slot.Key
		if key ~= nil then
			Ui.setText(key, frame.SpecialKey)
		end
		if slot.KeyHint ~= nil then
			(slot.KeyHint :: GuiObject).Visible = frame.SpecialKey ~= ""
		end
		if stepLock(slot, lock, frame.ServerNow, now) then
			continue
		elseif not frame.SpecialReady then
			setState(slot, "Charging", now)
			setFill(slot, 1 - math.clamp(frame.SpecialCharge, 0, 1))
			setSeconds(slot, nil)
		else
			setState(slot, "Ready", now)
			setFill(slot, 0)
			setSeconds(slot, nil)
		end
	end
	if self._redesign then
		stepFx(self, frame) -- (2026-10-11, HUD redesign)
	end
end

-- A new match / source: the slots start over (locked until the record says otherwise).
function AbilityBar.Reset(self: AbilityBar)
	self._spawnLock = nil
	self._deathLock = nil
	self._specialWas = nil -- (2026-10-11, HUD redesign) no use carried over
	self._aliveWas = false
	for _, slot in self._slots do
		slot.State = "Off"
		setState(slot, "Locked")
		setFill(slot, 1)
		setSeconds(slot, nil)
		local fx = slot.Fx
		if fx ~= nil then
			resetFx(slot, fx)
		end
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Clear()
	end
end

function AbilityBar.Inspect(self: AbilityBar): { [string]: any }
	local slots = {}
	for _, slot in self._slots do
		local icon = slot.Icon
		local entry: { [string]: any } = {
			State = slot.State,
			Fill = math.floor(slot.Fill * 100 + 0.5) / 100,
			Seconds = slot.SecondsShown,
			Key = if slot.Key ~= nil then Ui.getText(slot.Key) else nil,
			KeyShown = slot.KeyHint ~= nil and (slot.KeyHint :: GuiObject).Visible,
			Icon = if icon ~= nil and icon.Visible then icon.Image else nil,
			IconWhite = icon ~= nil and icon.ImageColor3 == WHITE,
			Lock = slot.Lock ~= nil and (slot.Lock :: GuiObject).Visible,
		}
		local fx = slot.Fx
		if fx ~= nil then
			-- (2026-10-11, HUD redesign) the button's one UIScale and turn, the F cap's and Seconds' scales, the shine
			-- crossing the icon, the burst's opacity
			local burst = fx.Burst
			entry.Scale = fx.Scale.Scale
			entry.Turn = slot.Button.Rotation
			entry.KeyScale = if fx.KeyScale ~= nil then (fx.KeyScale :: UIScale).Scale else nil
			entry.SecondsScale = if fx.SecondsScale ~= nil then (fx.SecondsScale :: UIScale).Scale else nil
			entry.Shine = fx.Shine ~= nil and (fx.Shine :: HudMotion.Shine):IsPlaying(self._now)
			entry.Burst = if burst ~= nil and burst.Visible then 1 - burst.ImageTransparency else 0
		end
		table.insert(slots, entry)
	end
	local spray = self._spray
	return {
		Visible = self._root.Visible,
		Slots = slots,
		Redesign = if self._redesign then true else nil, -- (2026-10-11, HUD redesign)
		Droplets = if spray ~= nil then spray:Count() else nil, -- the special's droplets in the air or sitting
	}
end

-- (2026-10-11, HUD redesign) The runtime parts go (the screen's clone usually takes them with it).
function AbilityBar.Destroy(self: AbilityBar)
	local spray = self._spray
	if spray ~= nil then
		spray:Destroy()
		self._spray = nil
	end
	for _, slot in self._slots do
		local fx = slot.Fx
		if fx ~= nil then
			if fx.Shine ~= nil then
				(fx.Shine :: HudMotion.Shine):Destroy()
			end
			if fx.Burst ~= nil then
				(fx.Burst :: ImageLabel):Destroy()
			end
			slot.Fx = nil
		end
	end
end

return AbilityBar
