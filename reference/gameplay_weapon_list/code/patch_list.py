#!/usr/bin/env python3
"""Weapon list on the plate (2026-10-08, user request + reference image): received/GameplayScreen.lua -> GameplayScreen.lua.

WeaponPanel = Highlight (Plate + GunName) + Slot1-3 (Gun + Key): every slot's gun as a sketch with its key, the one
in hand white / full size with the plate behind it and its name underneath, the others faded (the weapon bar's idle
look) and smaller; the plate slides to the gun in hand.
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
src = (HERE / "received" / "GameplayScreen.lua").read_text()


def sub(old: str, new: str, count: int = 1):
    global src
    found = src.count(old)
    if found != count:
        sys.exit(f"expected {count} x {old[:70]!r}, found {found}")
    src = src.replace(old, new)


# constants
sub(
    '''local PANEL_ICON_SIZE = Vector2.new(1, 1) -- (2026-10-08) the gun in hand fills the plate's Gun box
local PANEL_POP_FROM = 0.8 -- (2026-10-08) the gun and its name pop in from this scale when the gun changes
local PANEL_POP_TIME = 0.22
''',
    '''local PANEL_ICON_SIZE = Vector2.new(1, 1) -- (2026-10-08) a gun fills its slot's Gun box on the plate
local PANEL_POP_FROM = 0.8 -- (2026-10-08) the name pops in from this scale when the gun changes
local PANEL_POP_TIME = 0.22 -- (2026-10-08) the name's pop, and a gun growing to / shrinking from the hand
local PANEL_IDLE_SCALE = 0.85 -- (2026-10-08) the guns not in hand, a little smaller than the one in hand
local PANEL_SLIDE_TIME = 0.2 -- (2026-10-08) the plate sliding to the gun in hand
''',
)

# types
sub(
    '''type Item = {''',
    '''-- (2026-10-08) a gun on the plate's list (WeaponPanel.Slot1-3)
type PanelSlot = {
	Frame: GuiObject,
	Gun: GuiObject?,
	Key: GuiObject?,
	Scale: UIScale?, -- on Gun: full size in hand, PANEL_IDLE_SCALE otherwise
	WeaponKey: string,
	StateKey: string,
}

type Item = {''',
)
sub(
    '''		-- (2026-10-08, user request, GameplayPolishing2.0) the gun in hand on the dark plate, and the Grenade /
		-- Leaderboard key bar (PC / console; touch keeps the Loadout slot row)
		_panel: GuiObject?,
		_panelGun: GuiObject?,
		_panelName: GuiObject?,
		_panelKey: string,
		_panelPops: { UIScale },''',
    '''		-- (2026-10-08, user requests, GameplayPolishing2.0) the guns on the dark plate (every slot; the plate and the
		-- name on the one in hand), and the Grenade / Leaderboard key bar (PC / console; touch keeps the slot row)
		_panel: GuiObject?,
		_panelSlots: { PanelSlot },
		_panelHighlight: GuiObject?,
		_panelName: GuiObject?,
		_panelKey: string,
		_panelWeapon: string?,
		_panelActive: number?,
		_panelPops: { UIScale },''',
)

# constructor fields
sub(
    '''		_panel = Ui.gui(root, "WeaponPanel"),
		_panelGun = Ui.gui(root, "WeaponPanel.Gun"),
		_panelName = Ui.gui(root, "WeaponPanel.GunName"),
		_panelKey = "",
		_panelPops = {},''',
    '''		_panel = Ui.gui(root, "WeaponPanel"),
		_panelSlots = {},
		_panelHighlight = Ui.gui(root, "WeaponPanel.Highlight"),
		_panelName = Ui.gui(root, "WeaponPanel.Highlight.GunName"),
		_panelKey = "",
		_panelWeapon = nil,
		_panelActive = nil,
		_panelPops = {},''',
)
sub(
    '''	-- (2026-10-08) the plate: the gun and its name pop in when the gun changes; no sample name before the first gun
	for _, part in { self._panelGun, self._panelName } do
		if part ~= nil then
			table.insert(self._panelPops, Ui.scaleOf(part, "PanelPop"))
		end
	end
	Ui.setText(self._panelName, "")
''',
    '''	-- (2026-10-08) the plate's list: Slot1-3 (each gun scales in its own UIScale); the name pops when the gun
	-- changes; no sample name before the first gun
	local panel = self._panel
	if panel ~= nil then
		for index = 1, 3 do
			local frame = Ui.gui(panel, "Slot" .. index)
			if frame == nil then
				break
			end
			local gun = Ui.gui(frame, "Gun")
			table.insert(self._panelSlots, {
				Frame = frame,
				Gun = gun,
				Key = Ui.gui(frame, "Key"),
				Scale = if gun ~= nil then Ui.scaleOf(gun, "SlotScale") else nil,
				WeaponKey = "",
				StateKey = "",
			})
		end
	end
	if self._panelName ~= nil then
		table.insert(self._panelPops, Ui.scaleOf(self._panelName :: GuiObject, "PanelPop"))
	end
	Ui.setText(self._panelName, "")
''',
)

# _stepPanel
start = src.index('''-- (2026-10-08, user request, GameplayPolishing2.0) The gun in hand on the dark plate (PC / console; touch keeps''')
end = src.index('''-- (2026-10-06) The slots' key caps where the designer put them''')
src = src[:start] + '''-- (2026-10-08, user requests, GameplayPolishing2.0 + the user's reference image) The guns on the dark plate (PC /
-- console; touch keeps the slot row): every slot's gun as a white sketch with its key on the right, as the weapon bar
-- listed them. The one in hand is white at full size, with the plate behind it and its name underneath; the others
-- are faded (the weapon bar's idle look) and a little smaller. Switching guns slides the plate over, grows the new
-- gun and pops its name.
function GameplayScreen._stepPanel(self: GameplayScreen, entry: Combatant?)
	if self._panel == nil then
		return
	end
	local active = if entry ~= nil then (entry.ActiveSlot or 1) else 1
	local motion = not UiFx.IsReducedMotion()
	local inHand: string? = nil
	for index, slot in self._panelSlots do
		local weaponId = if entry ~= nil then GameplayScreen.slotWeapon(entry, index) else nil
		local weaponKey = tostring(weaponId)
		if weaponKey ~= slot.WeaponKey then
			slot.WeaponKey = weaponKey
			slot.StateKey = ""
			if slot.Gun ~= nil then
				WeaponIcon.Set(slot.Gun :: GuiObject, weaponId, PANEL_ICON_SIZE, "Sketch")
			end
			slot.Frame.Visible = weaponId ~= nil
		end
		local isActive = index == active and weaponId ~= nil
		if isActive then
			inHand = weaponId
		end
		local state = if isActive then "hand" else "idle"
		if slot.StateKey ~= state then
			local first = slot.StateKey == ""
			slot.StateKey = state
			if slot.Gun ~= nil then
				WeaponIcon.SetTint(
					slot.Gun :: GuiObject,
					if isActive then WHITE else ITEM_IDLE_COLOR,
					if isActive then 0 else ITEM_IDLE_TRANSPARENCY
				)
			end
			local scale = slot.Scale
			if scale ~= nil then
				local goal = if isActive then 1 else PANEL_IDLE_SCALE
				if first or not motion then
					scale.Scale = goal
				else
					tween(scale, PANEL_POP_TIME, { Scale = goal }, Enum.EasingStyle.Back)
				end
			end
		end
	end
	-- the plate and the name follow the gun in hand
	local key = tostring(inHand) .. "|" .. active
	if key == self._panelKey then
		return
	end
	local first = self._panelKey == ""
	self._panelKey = key
	self._panelWeapon = inHand
	self._panelActive = if inHand ~= nil then active else nil
	Ui.setText(self._panelName, if inHand ~= nil then Catalog.weapon(inHand).Name else "")
	local highlight = self._panelHighlight
	local target = self._panelSlots[active]
	if highlight ~= nil then
		highlight.Visible = inHand ~= nil
		if target ~= nil then
			if first or not motion then
				highlight.Position = target.Frame.Position
			else
				tween(highlight, PANEL_SLIDE_TIME, { Position = target.Frame.Position }, Enum.EasingStyle.Quint)
			end
		end
	end
	if not first and inHand ~= nil and motion then
		for _, pop in self._panelPops do
			pop.Scale = PANEL_POP_FROM
			tween(pop, PANEL_POP_TIME, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

''' + src[end:]

# _stepDevice: the list's keys
sub(
    '''	-- (2026-10-06) parts with a touch place (the map card top left, the special's bar back down, the prompt
	-- above the loadout row) and the map card's key cap''',
    '''	-- (2026-10-08) the plate's list: each gun's slot key ("1" - "3" on keyboard), hidden where there is none
	for index, slot in self._panelSlots do
		local key = KeyHints.text("Slot" .. index, device)
		if slot.Key ~= nil then
			(slot.Key :: GuiObject).Visible = key ~= ""
			if key ~= "" then
				Ui.setText(slot.Key, key)
			end
		end
	end
	-- (2026-10-06) parts with a touch place (the map card top left, the special's bar back down, the prompt
	-- above the loadout row) and the map card's key cap''',
)

# Inspect
sub(
    '''	-- (2026-10-08) the gun in hand on the plate (nil: the HUD has no plate) and whether the slot column / row shows
	Panel: { Weapon: string?, Name: string, Shown: boolean }?,''',
    '''	-- (2026-10-08) the plate (nil: the HUD has none): the gun in hand, its name, the listed guns, the slot the plate
	-- highlights, the keys shown; and whether the slot column / row shows
	Panel: { Weapon: string?, Name: string, Shown: boolean, Slots: { string }, Active: number?, Keys: { string } }?,''',
)
sub(
    '''	local panel = self._panel
	local panelView = if panel ~= nil
		then {
			Weapon = if self._panelKey ~= "" and self._panelKey ~= "nil" then self._panelKey else nil,
			Name = Ui.getText(self._panelName),
			Shown = shown(panel),
		}
		else nil''',
    '''	local panel = self._panel
	local panelView = nil
	if panel ~= nil then
		local slots: { string } = {}
		local keys: { string } = {}
		for _, slot in self._panelSlots do
			table.insert(slots, if slot.Frame.Visible then slot.WeaponKey else "(hidden)")
			table.insert(keys, if slot.Key ~= nil and (slot.Key :: GuiObject).Visible then Ui.getText(slot.Key) else "(hidden)")
		end
		panelView = {
			Weapon = self._panelWeapon,
			Name = Ui.getText(self._panelName),
			Shown = shown(panel),
			Slots = slots,
			Active = self._panelActive,
			Keys = keys,
		}
	end''',
)

# header
sub(
    '''in full team ink. WeaponPanel = the gun in hand on the dark plate (its sketch, its name underneath, a pop when it
changes) and KeyBar''',
    '''in full team ink. WeaponPanel = every gun listed (Slot1-3: sketch + key; user request with a reference image), the
one in hand white with the dark plate behind it and its name underneath, the others faded and smaller; KeyBar''',
)

(HERE / "GameplayScreen.lua").write_text(src)
print("ok", len(src))
