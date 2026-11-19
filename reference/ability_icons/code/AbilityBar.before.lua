--!strict
--[[
	AbilityBar — the ability slots 1-3 at the bottom centre of the GameplayHUDScreen (Figma "Gameplay Polishing"
	538:2173, user request 2026-10-07: "The bottom Middle Buttons (1, 2, and 3) will consist of Abilities ... the
	only way to unlock them is by waiting for the 5 seconds to be counted down ... a gray fade out with seconds
	counting down"; the user's choices: slot 1 = the loadout's Special, slots 2-3 locked; keys unchanged; locked at
	spawn and after each use):

	  Screen.Abilities.Ability1Btn   the loadout's Special (Ability 1 of the loadout editor): its pictogram, its key
	                                 on the key cap (KeyHints "Special": F / the pad button; no cap on touch).
	                                 Locked for SpecialConfig.Lock.Seconds after every spawn and every use (record
	                                 SpecialLockedUntil; SpecialService enforces it): greyed, the dark shade draining
	                                 away from the bottom while Seconds counts 5 … 1. After that, while the gauge
	                                 charges, the shade covers the part not charged yet. Full: bright, with a pop.
	  Ability2Btn / Ability3Btn      abilities the game doesn't have yet: greyed and locked (the padlock), no key cap.

	Each slot's template parts: Plate, Icon (the designer's picture: the slot draws a pictogram in it instead),
	KeyHint.Keycap.Key, Cooldown (clips) > Shade (the plate's shape, dark), Seconds, Lock. Missing parts are skipped.
	The bar hides with the HUD and while the stage map is open (Visible = false).

	  AbilityBar.new(gui) -> AbilityBar?      (nil when the screen has no Screen.Abilities)
	  :Step(frame)   :Reset()   :Inspect()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local Icons = require(script.Parent.Parent.Parent.UI.Icons)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

export type StepInfo = {
	Now: number,
	ServerNow: number,
	Device: string,
	Visible: boolean,
	SpecialKey: string, -- the key cap text ("" on touch)
	-- the viewer's record (nil outside a round)
	SpecialId: string?,
	SpecialReady: boolean,
	SpecialCharge: number, -- 0..1
	SpecialLockedUntil: number, -- ServerTime; 0 = never locked
}

type Slot = {
	Index: number,
	Button: GuiButton,
	Icon: ImageLabel?,
	Pictogram: GuiObject?, -- drawn in Icon (slot 1)
	KeyHint: GuiObject?,
	Key: Instance?,
	Cooldown: GuiObject?,
	Shade: GuiObject?,
	Seconds: Instance?,
	Lock: GuiObject?,
	-- the plate's rect in the slot (scale), the Cooldown frame's home
	PlateCenter: Vector2,
	PlateSize: Vector2,
	State: string, -- "Soon" | "Locked" | "Charging" | "Ready" | "Off"
	Fill: number, -- the shade's share of the plate (0..1)
	SecondsShown: number?,
}

type Fields = {
	_root: GuiObject,
	_slots: { Slot },
	_visible: boolean?,
	_specialId: string?,
}

local AbilityBar = {}
AbilityBar.__index = AbilityBar

export type AbilityBar = typeof(setmetatable({} :: Fields, AbilityBar))

AbilityBar.Slots = 3
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(150, 150, 160) -- the pictogram while the special can't be used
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
	local pictogram = slot.Pictogram
	if pictogram ~= nil then
		Icons.recolor(pictogram, if state == "Ready" then WHITE else GREY, nil)
	end
	if slot.Lock ~= nil then
		(slot.Lock :: GuiObject).Visible = state == "Soon"
	end
	if state == "Ready" and before ~= "Off" and not UiFx.IsReducedMotion() then
		Ui.pop(slot.Button, READY_POP, 0.3)
	end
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
		_specialId = nil,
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
		local icon = Ui.image(button, "Icon")
		local slot: Slot = {
			Index = index,
			Button = button,
			Icon = icon,
			Pictogram = nil,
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
		if icon ~= nil then
			if index == 1 then
				-- the special's pictogram replaces the designer's picture (set before any fade records it)
				icon.ImageTransparency = 1
				slot.Pictogram = Icons.create(icon, Icons.forSpecial(nil), GREY, nil, {
					Name = "SpecialIcon",
					Size = UDim2.fromScale(0.82, 0.82),
					ZIndex = icon.ZIndex + 1,
				})
			else
				icon.Visible = false -- no ability yet
			end
		end
		if index > 1 and slot.KeyHint ~= nil then
			(slot.KeyHint :: GuiObject).Visible = false
		end
		setSeconds(slot, nil)
		setFill(slot, 1)
		setState(slot, if index == 1 then "Locked" else "Soon")
		table.insert(self._slots, slot)
	end
	return self
end

function AbilityBar.Step(self: AbilityBar, frame: StepInfo)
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
			continue -- locked: as built
		end
		local specialId = frame.SpecialId
		if slot.Pictogram ~= nil and specialId ~= nil and specialId ~= "" and self._specialId ~= specialId then
			self._specialId = specialId
			Icons.set(slot.Pictogram :: any, Icons.forSpecial(specialId), if slot.State == "Ready" then WHITE else GREY, nil)
		end
		local key = slot.Key
		if key ~= nil then
			Ui.setText(key, frame.SpecialKey)
		end
		if slot.KeyHint ~= nil then
			(slot.KeyHint :: GuiObject).Visible = frame.SpecialKey ~= ""
		end
		local left = frame.SpecialLockedUntil - frame.ServerNow
		if left > 0 then
			setState(slot, "Locked")
			setFill(slot, left / math.max(SpecialConfig.Lock.Seconds, 0.001))
			setSeconds(slot, math.ceil(left - 1e-3))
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
	self._specialId = nil
	for _, slot in self._slots do
		if slot.Index == 1 then
			slot.State = "Off"
			setState(slot, "Locked")
			setFill(slot, 1)
			setSeconds(slot, nil)
		end
	end
end

function AbilityBar.Inspect(self: AbilityBar): { [string]: any }
	local slots = {}
	for _, slot in self._slots do
		table.insert(slots, {
			State = slot.State,
			Fill = math.floor(slot.Fill * 100 + 0.5) / 100,
			Seconds = slot.SecondsShown,
			Key = if slot.Key ~= nil then Ui.getText(slot.Key) else nil,
			KeyShown = slot.KeyHint ~= nil and (slot.KeyHint :: GuiObject).Visible,
			Icon = if slot.Pictogram ~= nil then (slot.Pictogram :: GuiObject):GetAttribute("IconName") else nil,
			Lock = slot.Lock ~= nil and (slot.Lock :: GuiObject).Visible,
		})
	end
	return {
		Visible = self._root.Visible,
		Slots = slots,
	}
end

return AbilityBar
