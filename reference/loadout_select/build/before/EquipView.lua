--!strict
--[[
	EquipController.EquipView — picks the Equip frame binder for the screen it is handed (2026-10-14,
	reference/equip_frame_v2/build/CHANGES.md):
	  * the Figma design (the screen's Version attribute is "EquipV2", or it has Screen.Board.QuickLoadouts.CardRing)
	    -> EquipViewV2, LIVE
	  * the previous temp design (parked as StarterGui.UI.Drafts.EquipScreen_Temp) -> EquipViewV1, rollback
	Rollback = put the previous template back as StarterGui.UI.EquipScreen (rollback.lua); no code changes. Both
	binders share the API EquipController uses: EquipView.new(gui, options) -> view; a V2 view says view.Design == "V2"
	and adds :Save(state, index, changed, now) and :Refused(now) (the controller's draft mode).
]]

local Dispatcher = {}

Dispatcher.RuntimeAttribute = "EquipV2Runtime"
Dispatcher.Version = "EquipV2"
Dispatcher.DetectPath = "Screen.Board.QuickLoadouts.CardRing"

-- "V2" for the Figma design, "V1" for anything else (V1 names what it misses).
function Dispatcher.designOf(gui: Instance?): string
	if gui == nil then
		return "V1"
	end
	if gui:GetAttribute("Version") == Dispatcher.Version then
		return "V2"
	end
	local current: Instance? = gui
	for part in string.gmatch(Dispatcher.DetectPath, "[^%.]+") do
		if current == nil then
			return "V1"
		end
		current = current:FindFirstChild(part)
	end
	return if current ~= nil then "V2" else "V1"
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
