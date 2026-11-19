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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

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
}

type Fields = {
	_root: GuiObject,
	_slots: { Slot },
	_visible: boolean?,
	_spawnLock: number?, -- slots 2-3: the first SpecialLockedUntil of this life (the spawn's lock)
	_deathLock: number?, -- SpecialLockedUntil while splatted (a new value is the next spawn's lock)
}

local AbilityBar = {}
AbilityBar.__index = AbilityBar

export type AbilityBar = typeof(setmetatable({} :: Fields, AbilityBar))

AbilityBar.Slots = 3
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(150, 150, 160) -- the icon while the slot can't be used
local READY_POP = 1.18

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

local function setSeconds(slot: Slot, seconds: number?)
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
	if not UiFx.IsReducedMotion() and label:IsA("GuiObject") then
		Ui.pop(label, 1.3, 0.22)
	end
end

local function setState(slot: Slot, state: string)
	if slot.State == state then
		return
	end
	local before = slot.State
	slot.State = state
	local icon = slot.Icon
	if icon ~= nil then
		icon.ImageColor3 = if state == "Ready" then WHITE else GREY
	end
	if state == "Ready" and before ~= "Off" and not UiFx.IsReducedMotion() then
		Ui.pop(slot.Button, READY_POP, 0.3)
	end
end

-- A lock ending at `lockedUntil` (ServerTime): the shade drains while Seconds counts down. False when it's over.
local function stepLock(slot: Slot, lockedUntil: number, serverNow: number): boolean
	local left = lockedUntil - serverNow
	if left <= 0 then
		return false
	end
	setState(slot, "Locked")
	setFill(slot, left / math.max(SpecialConfig.Lock.Seconds, 0.001))
	setSeconds(slot, math.ceil(left - 1e-3))
	return true
end

function AbilityBar.new(gui: ScreenGui): AbilityBar?
	local root = Ui.gui(gui, "Screen") or gui
	local bar = Ui.gui(root, "Abilities")
	if bar == nil then
		return nil
	end
	local self = setmetatable({
		_root = bar,
		_slots = {},
		_visible = nil,
		_spawnLock = nil,
		_deathLock = nil,
	} :: Fields, AbilityBar)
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
		}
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
	local visible = frame.Visible
	if self._visible ~= visible then
		self._visible = visible
		self._root.Visible = visible
	end
	if not visible then
		return
	end
	for _, slot in self._slots do
		if slot.Index ~= 1 then
			if not stepLock(slot, self._spawnLock or 0, frame.ServerNow) then
				setState(slot, "Ready")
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
		if stepLock(slot, lock, frame.ServerNow) then
			continue
		elseif not frame.SpecialReady then
			setState(slot, "Charging")
			setFill(slot, 1 - math.clamp(frame.SpecialCharge, 0, 1))
			setSeconds(slot, nil)
		else
			setState(slot, "Ready")
			setFill(slot, 0)
			setSeconds(slot, nil)
		end
	end
end

-- A new match / source: the slots start over (locked until the record says otherwise).
function AbilityBar.Reset(self: AbilityBar)
	self._spawnLock = nil
	self._deathLock = nil
	for _, slot in self._slots do
		slot.State = "Off"
		setState(slot, "Locked")
		setFill(slot, 1)
		setSeconds(slot, nil)
	end
end

function AbilityBar.Inspect(self: AbilityBar): { [string]: any }
	local slots = {}
	for _, slot in self._slots do
		local icon = slot.Icon
		table.insert(slots, {
			State = slot.State,
			Fill = math.floor(slot.Fill * 100 + 0.5) / 100,
			Seconds = slot.SecondsShown,
			Key = if slot.Key ~= nil then Ui.getText(slot.Key) else nil,
			KeyShown = slot.KeyHint ~= nil and (slot.KeyHint :: GuiObject).Visible,
			Icon = if icon ~= nil and icon.Visible then icon.Image else nil,
			IconWhite = icon ~= nil and icon.ImageColor3 == WHITE,
			Lock = slot.Lock ~= nil and (slot.Lock :: GuiObject).Visible,
		})
	end
	return {
		Visible = self._root.Visible,
		Slots = slots,
	}
end

return AbilityBar
