--!strict
--[[
	LoadoutScreen binder (designer screen "LoadoutScreen"): Screen.Loadouts.Loadout1-4, each a Panel with
	WideSlot1 (Primary), WideSlot2 (Secondary), Slot1 (Utility), Slot2 (the special's name), Slot3-5 (empty
	for now) and an EDIT button; CloseBtn. A click on a loadout's slots equips that loadout
	(RequestSelectLoadout through the controller); EDIT opens the loadout editor. The equipped loadout
	glows lime (its rim, glow and an EQUIPPED tag). The designer's EquipBtn has no art and sits under the
	panels: it is hidden (equipping is the click on a loadout). Gamepad: rows [Primary, EDIT] x 4,
	selection starts on the equipped loadout.
]]

local Common = require(script.Parent.Parent.Common)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ProfileAdapter = require(script.Parent.Parent.ProfileAdapter)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

type LobbyData = ProfileAdapter.LobbyData

export type Actions = {
	Select: (index: number) -> (),
	Edit: (index: number) -> (),
	Back: () -> (),
}

export type Binder = {
	Gui: ScreenGui,
	Refresh: (self: Binder, data: LobbyData, catalog: { [string]: any }?) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

type Row = {
	Index: number,
	Panel: GuiObject?,
	Primary: GuiButton?,
	Secondary: GuiButton?,
	Utility: GuiButton?,
	Special: GuiButton?,
	Extra: { GuiButton },
	Edit: GuiButton?,
	Stroke: UIStroke?,
	BaseStroke: Color3?,
	Glow: Instance?,
	Tag: TextLabel?,
	SpecialLabel: TextLabel?,
}

local LoadoutScreen = {}

LoadoutScreen.EquippedText = "EQUIPPED"

local function button(parent: Instance?, name: string): GuiButton?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiButton") then found else nil
end

local function setGlow(glow: Instance?, on: boolean)
	if glow == nil then
		return
	end
	pcall(function()
		(glow :: any).Enabled = on
	end)
end

function LoadoutScreen.new(gui: ScreenGui, actions: Actions): Binder
	local connections: { any } = {}
	local rows: { Row } = {}
	local selected = 1
	local loadouts = Common.find(gui, "Screen.Loadouts")
	local equip = Common.find(gui, "Screen.EquipBtn")
	if equip ~= nil and equip:IsA("GuiObject") then
		equip.Visible = false -- no art, under the panels: equipping is the click on a loadout
	end

	local function on(target: GuiButton?, callback: () -> ())
		if target ~= nil then
			local handle = UiFx.Button(target)
			table.insert(connections, handle.Activated:Connect(callback))
		end
	end

	for index = 1, LoadoutRules.LoadoutCount do
		local holder = if loadouts ~= nil then loadouts:FindFirstChild("Loadout" .. index) else nil
		local panel = if holder ~= nil then holder:FindFirstChild("Panel") else nil
		local row: Row = {
			Index = index,
			Panel = if panel ~= nil and panel:IsA("GuiObject") then panel else nil,
			Primary = button(panel, "WideSlot1"),
			Secondary = button(panel, "WideSlot2"),
			Utility = button(panel, "Slot1"),
			Special = button(panel, "Slot2"),
			Extra = {},
			Edit = button(holder, "EditBtn"),
			Stroke = nil,
			BaseStroke = nil,
			Glow = if panel ~= nil then panel:FindFirstChild("Glow") else nil,
			Tag = nil,
			SpecialLabel = nil,
		}
		for slot = 3, 5 do
			local extra = button(panel, "Slot" .. slot)
			if extra ~= nil then
				table.insert(row.Extra, extra)
			end
		end
		local rim = if panel ~= nil then panel:FindFirstChild("Rim") else nil
		local stroke = if rim ~= nil then rim:FindFirstChildOfClass("UIStroke") else nil
		if stroke ~= nil then
			row.Stroke = stroke
			row.BaseStroke = stroke.Color
		end
		if holder ~= nil then
			row.Tag = Common.label(holder, {
				Name = "EquippedTag",
				Text = LoadoutScreen.EquippedText,
				Position = UDim2.fromScale(0.855, 0.17),
				Size = UDim2.fromScale(0.29, 0.2),
				Color = Common.LobbyInk,
				ZIndex = 8,
				Stroke = 2,
			})
		end
		if row.Special ~= nil then
			row.SpecialLabel = Common.label(row.Special, {
				Name = "SpecialName",
				Text = "",
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.9, 0.42),
				ZIndex = 8,
				Stroke = 1.5,
			})
		end
		local select = function()
			actions.Select(index)
		end
		for _, target in { row.Primary, row.Secondary, row.Utility, row.Special } do
			on(target, select)
		end
		for _, target in row.Extra do
			on(target, select)
			target.Selectable = false
		end
		for _, target in { row.Secondary, row.Utility, row.Special } do
			if target ~= nil then
				target.Selectable = false -- gamepad rows stay short: [Primary, EDIT]
			end
		end
		on(row.Edit, function()
			actions.Edit(index)
		end)
		table.insert(rows, row)
	end
	on(button(Common.find(gui, "Screen"), "CloseBtn"), function()
		actions.Back()
	end)
	-- (Chat 38) clear of Roblox's top bar on every screen
	local fit = Common.fitScreenTopbar(gui, { "Screen.CloseBtn" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- Gamepad grid: [Primary, EDIT] per loadout.
	local grid: { { GuiObject } } = {}
	for _, row in rows do
		local line: { GuiObject } = {}
		if row.Primary ~= nil then
			table.insert(line, row.Primary)
		end
		if row.Edit ~= nil then
			table.insert(line, row.Edit)
		end
		if #line > 0 then
			table.insert(grid, line)
		end
	end
	UiFx.LinkGrid(grid, false)

	local self = {} :: Binder
	self.Gui = gui

	function self.Refresh(_self: Binder, data: LobbyData, catalog: { [string]: any }?)
		selected = data.Selected
		for _, row in rows do
			local loadout = data.Loadouts[row.Index] or LoadoutRules.Default
			local function iconOf(target: GuiButton?, slot: string)
				local icon = if target ~= nil then target:FindFirstChild("Icon") else nil
				if icon ~= nil and icon:IsA("GuiObject") then
					WeaponModels.icon(icon, LoadoutRules.itemIn(loadout, slot), LoadoutRules.skinIn(loadout, slot), -8)
				end
			end
			iconOf(row.Primary, "Primary")
			iconOf(row.Secondary, "Secondary")
			iconOf(row.Utility, "Utility")
			if row.SpecialLabel ~= nil then
				local name = Common.itemName(loadout.Special, catalog)
				row.SpecialLabel.Text = string.upper((string.gsub(name, "^Ink ", "")))
			end
			local isSelected = row.Index == selected
			if row.Stroke ~= nil then
				row.Stroke.Color = if isSelected then Common.LobbyInk else (row.BaseStroke or row.Stroke.Color)
			end
			setGlow(row.Glow, isSelected)
			if row.Tag ~= nil then
				row.Tag.Visible = isSelected
			end
		end
	end

	function self.GetDefault(_self: Binder): GuiObject?
		local row = rows[selected] or rows[1]
		return if row ~= nil then row.Primary else nil
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local tags: { boolean } = {}
		local icons: { string } = {}
		for _, row in rows do
			table.insert(tags, row.Tag ~= nil and row.Tag.Visible)
			local icon = if row.Primary ~= nil then row.Primary:FindFirstChild("Icon") else nil
			local viewport = if icon ~= nil then icon:FindFirstChild(WeaponModels.IconName) else nil
			table.insert(icons, if viewport ~= nil then tostring(viewport:GetAttribute("Key")) else "")
		end
		return { Selected = selected, Rows = #rows, Tags = tags, PrimaryIcons = icons }
	end

	function self.Destroy(_self: Binder)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return self
end

return LoadoutScreen
