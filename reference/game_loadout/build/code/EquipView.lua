--!strict
--[[
	EquipController.EquipView — picks the Equip frame binder for the screen it is handed:
	  * (2026-11-08, GameLoadout: reference/game_loadout/build/CHANGES.md) the user's Figma GameLoadout (Version
	    "GameLoadout", or it has Screen.Board.Content.Random.Group.Hit) -> EquipViewV5, LIVE as StarterGui.UI.EquipScreen
	  * (2026-10-27, LoadoutSelect v2: reference/loadout_select_v2/build/CONTRACT.md) the user's Figma LoadoutSelectNew
	    (Version "LoadoutSelectNew", or it has Screen.Board.Content.Templates.Card.Sel) -> EquipViewV4, LIVE once its
	    template is StarterGui.UI.EquipScreen (the lead's swap)
	  * (2026-10-17, LoadoutSelect: reference/loadout_select/build/binder/CHANGES.md) the user's Figma LoadoutSelect (the
	    screen's Version attribute is "LoadoutSelect", or it has Screen.Board.Content.Slots.Abilities) -> EquipViewV3, the
	    rollback after the swap (parked as StarterGui.UI.Drafts.EquipScreen_V3)
	  * (2026-10-14, reference/equip_frame_v2/build/CHANGES.md) the Figma Equip frame v2 (Version "EquipV2", or it has
	    Screen.Board.QuickLoadouts.CardRing) -> EquipViewV2, the rollback (parked as StarterGui.UI.Drafts.EquipScreen_V2)
	  * the previous temp design (parked as StarterGui.UI.Drafts.EquipScreen_Temp) -> EquipViewV1
	A Version attribute wins over the parts. Rollback = put an older template back as StarterGui.UI.EquipScreen
	(rollback.lua); no code changes. Every binder shares the API EquipController uses: EquipView.new(gui, options) -> view;
	a V2 view says view.Design == "V2" and adds :Save(state, index, changed, now) and :Refused(now) (the controller's draft
	mode); a V3 view says view.Design == "V3" and adds :Category(state, cat, now), options.OnCategory(cat), and :Picked
	returns the All-set time (CONTRACT.md); a V4 view has V3's API (:Category does nothing), says view.Design == "V4" and
	view.AutoDeployDelay == 0, and its :Picked returns the time the screen is gone (loadout_select_v2 CONTRACT.md).
]]

local Dispatcher = {}

Dispatcher.RuntimeAttribute = "EquipV2Runtime"
Dispatcher.Version = "EquipV2"
Dispatcher.DetectPath = "Screen.Board.QuickLoadouts.CardRing"
-- (2026-10-17) the LoadoutSelect design
Dispatcher.RuntimeAttributeV3 = "EquipV3Runtime"
Dispatcher.VersionV3 = "LoadoutSelect"
Dispatcher.DetectPathV3 = "Screen.Board.Content.Slots.Abilities"
-- (2026-10-27) the LoadoutSelect v2 design (LoadoutSelectNew)
Dispatcher.RuntimeAttributeV4 = "EquipV4Runtime"
Dispatcher.VersionV4 = "LoadoutSelectNew"
Dispatcher.DetectPathV4 = "Screen.Board.Content.Templates.Card.Sel"
-- (2026-11-08) the GameLoadout design
Dispatcher.RuntimeAttributeV5 = "EquipV5Runtime"
Dispatcher.VersionV5 = "GameLoadout"
Dispatcher.DetectPathV5 = "Screen.Board.Content.Random.Group.Hit"

local function has(gui: Instance, path: string): boolean
	local current: Instance? = gui
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return false
		end
		current = current:FindFirstChild(part)
	end
	return current ~= nil
end

-- "V5" for GameLoadout, "V4" for LoadoutSelect v2, "V3" for the LoadoutSelect design, "V2" for the Figma Equip frame, "V1" for anything else
-- (V1 names what it misses).
function Dispatcher.designOf(gui: Instance?): string
	if gui == nil then
		return "V1"
	end
	local version = gui:GetAttribute("Version")
	if version == Dispatcher.VersionV5 then
		return "V5"
	end
	if version == Dispatcher.VersionV4 then
		return "V4"
	end
	if version == Dispatcher.VersionV3 then
		return "V3"
	end
	if version == Dispatcher.Version then
		return "V2"
	end
	if has(gui, Dispatcher.DetectPathV5) then
		return "V5"
	end
	if has(gui, Dispatcher.DetectPathV4) then
		return "V4"
	end
	if has(gui, Dispatcher.DetectPathV3) then
		return "V3"
	end
	return if has(gui, Dispatcher.DetectPath) then "V2" else "V1"
end

function Dispatcher.moduleFor(gui: Instance?): ModuleScript
	local name = "EquipView" .. Dispatcher.designOf(gui)
	local module = script.Parent:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "EquipView: the binder " .. name .. " is missing")
	return module
end

function Dispatcher.new(gui: ScreenGui, options: any): any
	local Binder = require(Dispatcher.moduleFor(gui)) :: any
	return Binder.new(gui, options)
end

return table.freeze(Dispatcher)
