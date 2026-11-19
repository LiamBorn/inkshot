--!strict
--[[
	MapUi — the small Instance helpers the map's views share (audit 2026-11-12, "Modular": the map code had the same
	helper two or three times). MapView, MinimapView and MapView.MarkerFx each carried the same `new`; MapController and
	MinimapView the same on-screen walk. Pure helpers, no state.

		MapUi.new(className, props) -> Instance   a new instance with `props` set, Parent last
		MapUi.onScreen(root) -> boolean           `root` is on screen: its ScreenGui (LayerCollector) enabled and every
		                                          GuiObject up to it Visible (false when it is in no ScreenGui)
	Owner: audit-gameplay (2026-11-12; reference/audit_cleanup/audit-gameplay/CHANGES.md).
]]

local MapUi = {}

function MapUi.new(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

function MapUi.onScreen(root: Instance?): boolean
	local node: Instance? = root
	while node ~= nil do
		if node:IsA("LayerCollector") then
			return node.Enabled
		end
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return false
end

return table.freeze(MapUi)
