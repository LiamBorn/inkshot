--!strict
--[[
	LoadoutEditScreen binder (designer screen "LoadoutEditScreen"): Header.Title ("Loadout N"), Slots.Primary /
	Secondary / Utility (weapon name + icon; a click opens the weapon picker of that slot: the shop screen
	in picker mode with the owned items), Slots.Abilities (the special: a click cycles the owned specials),
	Buttons: SKINS cycles the focused slot's owned skins; FAVORITE / CONTRACTS / CHARMS / KILL FX do nothing
	yet (a "soon" wobble); CloseBtn back to the loadouts. Every change saves at once (the controller sends
	RequestSaveLoadout); the designer's EquipBtn has no art and sits under the slots, so it is hidden.
	Runtime: a big spinnable preview (WeaponPreview) of the focused slot's weapon with its skin in the free
	area right of the slots (hover / gamepad selection focuses a slot), the special's name on Abilities, the
	notice line. Gamepad: the slots in a column, selection starts on Primary.
]]

local Common = require(script.Parent.Parent.Common)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)

type Loadout = LoadoutRules.Loadout

export type Actions = {
	Pick: (slot: string) -> (),
	CycleSpecial: () -> (),
	CycleSkin: (slot: string) -> (),
	Soon: (button: GuiObject, what: string) -> (),
	Back: () -> (),
}

export type Binder = {
	Gui: ScreenGui,
	Preview: WeaponPreview.Preview?,
	Refresh: (self: Binder, index: number, loadout: Loadout, catalog: { [string]: any }?) -> (),
	SetFocus: (self: Binder, slot: string) -> (),
	GetFocus: (self: Binder) -> string,
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	SetInkColor: (self: Binder, color: Color3) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local LoadoutEditScreen = {}

local SOON_BUTTONS: { [string]: string } = {
	FavoriteBtn = "Favorites",
	ContractsBtn = "Contracts",
	CharmsBtn = "Charms",
	KillFxBtn = "Kill effects",
}
LoadoutEditScreen.SoonButtons = table.freeze(SOON_BUTTONS)
LoadoutEditScreen.PreviewLayout = table.freeze({
	Position = UDim2.fromScale(0.655, 0.47),
	Size = UDim2.fromScale(0.5, 0.6),
	Aspect = 1.45,
})
LoadoutEditScreen.Splat = "rbxassetid://109015510302567" -- an InkSplatterScreen splat (designer art)

function LoadoutEditScreen.new(gui: ScreenGui, actions: Actions): Binder
	local connections: { any } = {}
	local slotsFrame = Common.find(gui, "Screen.Slots")
	local screen = gui:FindFirstChild("Screen")
	local slots: { [string]: GuiButton } = {}
	local focus = "Primary"
	local current: Loadout = LoadoutRules.copy(LoadoutRules.Default)
	local index = 1

	local equip = Common.find(gui, "Screen.EquipBtn")
	if equip ~= nil and equip:IsA("GuiObject") then
		equip.Visible = false
	end

	for _, name in { "Primary", "Secondary", "Utility", "Abilities" } do
		local found = if slotsFrame ~= nil then slotsFrame:FindFirstChild(name) else nil
		if found ~= nil and found:IsA("GuiButton") then
			slots[name] = found
		end
	end

	local specialLabel: TextLabel? = nil
	local abilities: GuiButton? = slots.Abilities
	if abilities ~= nil then
		specialLabel = Common.label(abilities, {
			Name = "SpecialName",
			Text = "",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.86, 0.34),
			ZIndex = 8,
			Stroke = 2,
		})
	end

	local preview: WeaponPreview.Preview? = nil
	if screen ~= nil then
		local layout = LoadoutEditScreen.PreviewLayout
		local created = WeaponPreview.new(screen, {
			Name = "LobbyPreview",
			Position = layout.Position,
			Size = layout.Size,
			ZIndex = 2,
			Splat = LoadoutEditScreen.Splat,
		})
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = layout.Aspect
		aspect.Parent = created.Frame
		preview = created
	end
	local notice = if screen ~= nil
		then Common.notice(screen, UDim2.fromScale(0.655, 0.8), UDim2.fromScale(0.45, 0.04))
		else nil

	local self = {} :: Binder
	self.Gui = gui
	self.Preview = preview

	local function showPreview()
		local target = preview
		if target == nil then
			return
		end
		if focus == "Abilities" then
			return -- specials have no model: keep the last weapon
		end
		target:SetItem(LoadoutRules.itemIn(current, focus), LoadoutRules.skinIn(current, focus))
	end

	function self.SetFocus(_self: Binder, slot: string)
		if (slots[slot] :: GuiButton?) == nil or slot == "Abilities" then
			return
		end
		focus = slot
		showPreview()
	end

	function self.GetFocus(_self: Binder): string
		return focus
	end

	for name, target in slots do
		local handle = UiFx.Button(target)
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			if visual == "Hot" then
				self:SetFocus(name)
			end
		end))
		table.insert(connections, handle.Activated:Connect(function()
			if name == "Abilities" then
				actions.CycleSpecial()
			else
				self:SetFocus(name)
				actions.Pick(name)
			end
		end))
	end
	local column: { GuiObject } = {}
	for _, name in { "Primary", "Secondary", "Utility", "Abilities" } do
		local target: GuiButton? = slots[name]
		if target ~= nil then
			table.insert(column, target)
		end
	end
	UiFx.LinkSelection(column, "Vertical", false)

	local buttons = Common.find(gui, "Screen.Buttons")
	if buttons ~= nil then
		for name, what in SOON_BUTTONS do
			local target = buttons:FindFirstChild(name)
			if target ~= nil and target:IsA("GuiButton") then
				local handle = UiFx.Button(target)
				table.insert(connections, handle.Activated:Connect(function()
					actions.Soon(target, what)
				end))
			end
		end
		local skins = buttons:FindFirstChild("SkinsBtn")
		if skins ~= nil and skins:IsA("GuiButton") then
			local handle = UiFx.Button(skins)
			table.insert(connections, handle.Activated:Connect(function()
				actions.CycleSkin(focus)
			end))
		end
	end
	local close = Common.find(gui, "Screen.CloseBtn")
	if close ~= nil and close:IsA("GuiButton") then
		local handle = UiFx.Button(close, { Sound = UiFx.Sounds.Back })
		table.insert(connections, handle.Activated:Connect(actions.Back))
	end
	-- (Chat 38) clear of Roblox's top bar on every screen
	local fit = Common.fitScreenTopbar(gui, { "Screen.CloseBtn", "Screen.Header" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	function self.Refresh(_self: Binder, newIndex: number, loadout: Loadout, catalog: { [string]: any }?)
		index = newIndex
		current = LoadoutRules.copy(loadout)
		Common.setLabel(Common.find(gui, "Screen.Header.Title"), "Loadout " .. tostring(newIndex))
		for _, slot in LoadoutRules.Slots do
			local target: GuiButton? = slots[slot]
			if target ~= nil then
				local itemId = LoadoutRules.itemIn(loadout, slot)
				local skin = LoadoutRules.skinIn(loadout, slot)
				local name = Common.itemName(itemId, catalog)
				if skin ~= LoadoutRules.DefaultSkin then
					name ..= "  (" .. Common.skinName(skin) .. ")"
				end
				Common.setLabel(target:FindFirstChild("WeaponName"), name)
				local icon = target:FindFirstChild("Icon")
				if icon ~= nil and icon:IsA("GuiObject") then
					WeaponModels.icon(icon, itemId, skin, -6)
				end
			end
		end
		if specialLabel ~= nil then
			specialLabel.Text = string.upper(Common.itemName(loadout.Special, catalog))
		end
		showPreview()
	end

	function self.Step(_self: Binder, dt: number)
		local target = preview
		if target ~= nil then
			target:Step(dt)
		end
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		if notice ~= nil then
			notice:Show(text, kind)
		end
	end

	function self.SetInkColor(_self: Binder, color: Color3)
		local target = preview
		if target ~= nil then
			target:SetColor(color)
		end
	end

	function self.GetDefault(_self: Binder): GuiObject?
		local focused: GuiButton? = slots[focus]
		return focused or slots.Primary
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local names: { [string]: string? } = {}
		for _, slot in LoadoutRules.Slots do
			local target: GuiButton? = slots[slot]
			names[slot] = if target ~= nil then Common.labelText(target:FindFirstChild("WeaponName")) else nil
		end
		return {
			Index = index,
			Title = Common.labelText(Common.find(gui, "Screen.Header.Title")),
			Focus = focus,
			Names = names,
			Special = if specialLabel ~= nil then specialLabel.Text else nil,
			Preview = if preview ~= nil then preview:GetState() else nil,
			EquipHidden = equip == nil or (equip:IsA("GuiObject") and not equip.Visible),
		}
	end

	function self.Destroy(_self: Binder)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if preview ~= nil then
			preview:Destroy()
		end
		if notice ~= nil then
			notice:Destroy()
		end
	end

	return self
end

return LoadoutEditScreen
