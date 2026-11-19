--!strict
--[[
	LoadoutScreen binder (designer screen "LoadoutScreen"). Since 2026-10-05 (user request) the screen is Figma
	Group 357 (LOADOUTS); the Group 326 screen it replaced is parked in StarterGui.UI.Drafts and still binds
	(rollback). Both: a click on a loadout equips it (RequestSelectLoadout through the controller), EDIT opens
	the loadout editor, the equipped loadout is marked, gamepad rows [loadout, EDIT] x 4 with the selection
	starting on the equipped one.

	Group 357  Screen.Loadouts.Loadout1Btn-4Btn are the loadouts: the Primary / Secondary Render and Ability1
	           show the primary, secondary and utility weapon models, Ability2 the special's pictogram,
	           Ability3 / Passive1-2 the designer's empty mark. Edit1Btn-4Btn are their EDIT buttons. The
	           equipped card and its EDIT take the design's selected look, the others the normal look, both read
	           from the screen as authored: Loadout2Btn / Edit2Btn (blue gradient, glow, light outline) and
	           Loadout1Btn / Edit1Btn. Render shows the equipped loadout's primary (HasPreview: the lobby's
	           avatar steps out meanwhile). Currency: the profile's coins, gems 0 (the game has none yet); the +
	           buttons and the emote wheel are "soon"; PageNav reads PAGE 1/1 with its arrows disabled (the four
	           loadouts fit one page). BackBtn = back. The whole screen moves below Roblox's top bar (its title
	           and coins sit under it in Figma).
	Group 326  Screen.Loadouts.Loadout1-4, each a Panel with WideSlot1 (Primary), WideSlot2 (Secondary),
	           Slot1 (Utility), Slot2 (the special's name), Slot3-5 (empty for now) and an EDIT button; CloseBtn.
	           A click on a loadout's slots equips it. The equipped loadout glows lime (its rim, glow and an
	           EQUIPPED tag). The designer's EquipBtn has no art and sits under the panels: it is hidden.
]]

local Common = require(script.Parent.Parent.Common)
local Icons = require(script.Parent.Parent.Parent.UIController.UI.Icons)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ProfileAdapter = require(script.Parent.Parent.ProfileAdapter)
local ShopModel = require(script.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

type LobbyData = ProfileAdapter.LobbyData

export type Actions = {
	Select: (index: number) -> (),
	Edit: (index: number) -> (),
	Back: () -> (),
	Soon: ((button: GuiObject, what: string) -> ())?, -- (Group 357) the + buttons and the emote wheel
}

export type Binder = {
	Gui: ScreenGui,
	HasPreview: boolean, -- (Group 357) the screen shows its own big weapon render
	Refresh: (self: Binder, data: LobbyData, catalog: { [string]: any }?) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

-- (Group 357) a card's or EDIT button's look, read from the screen as authored
type Look = {
	Gradient: ColorSequence?,
	GradientAlpha: NumberSequence?,
	OutlineColor: Color3?,
	OutlineAlpha: number?,
	OutlineBase: number?,
	Drop: Color3?,
	Glow: number,
}

type Row = {
	Index: number,
	Select: { GuiButton }, -- clicks that equip this loadout
	Head: GuiButton?, -- the gamepad row's first stop and the default selection
	Edit: GuiButton?,
	Icons: { [string]: GuiObject }, -- slot -> where its weapon model is drawn
	-- Group 326
	Stroke: UIStroke?,
	BaseStroke: Color3?,
	Glow: Instance?,
	Tag: TextLabel?,
	SpecialLabel: TextLabel?,
	-- Group 357
	Card: GuiObject?,
	SpecialIcon: Frame?,
	Selected: boolean,
}

local LoadoutScreen = {}

LoadoutScreen.EquippedText = "EQUIPPED"
LoadoutScreen.EmoteSoon = "Emotes" -- (Group 357) the emote wheel's "soon" notice
LoadoutScreen.SoonCurrency = table.freeze({ Gems = "Gems", Coins = "Buying coins" } :: { [string]: string })

local WHITE = Color3.new(1, 1, 1)
local SLOT_INK = Color3.fromRGB(18, 14, 35) -- (Group 357) a small slot's dark fill: the pictogram's holes
local ICON_TILT = -8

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

local function lookOf(target: Instance?): Look
	local look: Look = { Glow = 1 }
	if target == nil then
		return look
	end
	local gradient = target:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil then
		look.Gradient = gradient.Color
		look.GradientAlpha = gradient.Transparency
	end
	local outline = target:FindFirstChild("Outline")
	local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	if stroke ~= nil then
		look.OutlineColor = stroke.Color
		look.OutlineAlpha = stroke.Transparency
		local base = stroke:GetAttribute("BaseThickness")
		look.OutlineBase = if type(base) == "number" then base else stroke.Thickness
	end
	local drop = target:FindFirstChild("DropShadow")
	if drop ~= nil then
		look.Drop = (drop :: any).Color
	end
	local glow = target:FindFirstChild("Glow")
	if glow ~= nil then
		look.Glow = (glow :: any).Transparency
	end
	return look
end

local function applyLook(target: Instance?, look: Look)
	if target == nil then
		return
	end
	local gradient = target:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil and look.Gradient ~= nil and look.GradientAlpha ~= nil then
		gradient.Color = look.Gradient
		gradient.Transparency = look.GradientAlpha
	end
	local outline = target:FindFirstChild("Outline")
	local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	if stroke ~= nil and look.OutlineColor ~= nil then
		stroke.Color = look.OutlineColor
		stroke.Transparency = look.OutlineAlpha or stroke.Transparency
		if look.OutlineBase ~= nil then
			-- keep the screen's scale (UiScale writes Thickness = BaseThickness x factor)
			local base = stroke:GetAttribute("BaseThickness")
			local ratio = if type(base) == "number" and base > 0 then stroke.Thickness / base else 1
			stroke:SetAttribute("BaseThickness", look.OutlineBase)
			stroke.Thickness = look.OutlineBase * ratio
		end
	end
	local drop = target:FindFirstChild("DropShadow")
	if drop ~= nil and look.Drop ~= nil then
		(drop :: any).Color = look.Drop
	end
	local glow = target:FindFirstChild("Glow")
	if glow ~= nil then
		(glow :: any).Transparency = look.Glow
	end
end

-- (Group 357) the designer's placeholder art under a model / pictogram: hidden when the screen is built, before
-- a show's fade records the screen's transparencies (UiScreens Transitions write them back when it ends)
local function holder(root: Instance?, path: string): GuiObject?
	local found = Common.find(root, path)
	if found == nil or not found:IsA("GuiObject") then
		return nil
	end
	if found:IsA("ImageLabel") then
		found.ImageTransparency = 1
	end
	return found
end

function LoadoutScreen.new(gui: ScreenGui, actions: Actions): Binder
	local connections: { any } = {}
	local rows: { Row } = {}
	local selected = 1
	local screen = gui:FindFirstChild("Screen")
	local loadouts = Common.find(gui, "Screen.Loadouts")
	local designed = button(loadouts, "Loadout1Btn") ~= nil -- Group 357 (else Group 326)
	local equip = Common.find(gui, "Screen.EquipBtn")
	if equip ~= nil and equip:IsA("GuiObject") then
		equip.Visible = false -- (Group 326) no art, under the panels: equipping is the click on a loadout
	end

	local function on(target: GuiButton?, callback: () -> ())
		if target ~= nil then
			local handle = UiFx.Button(target)
			table.insert(connections, handle.Activated:Connect(callback))
		end
	end
	local function soon(target: GuiButton?, what: string)
		if target == nil then
			return
		end
		local pressed: GuiButton = target
		pressed.Selectable = false -- gamepad rows stay [loadout, EDIT]
		on(pressed, function()
			local notify = actions.Soon
			if notify ~= nil then
				notify(pressed, what)
			end
		end)
	end

	-- (Group 357) the selected / normal looks, as authored, before any row is restyled
	local cardLooks = { Selected = lookOf(button(loadouts, "Loadout2Btn")), Normal = lookOf(button(loadouts, "Loadout1Btn")) }
	local editLooks = { Selected = lookOf(button(loadouts, "Edit2Btn")), Normal = lookOf(button(loadouts, "Edit1Btn")) }
	local emptyMark: ImageLabel? = nil
	if designed then
		local mark = Common.find(loadouts, "Loadout1Btn.Passive1.Icon")
		emptyMark = if mark ~= nil and mark:IsA("ImageLabel") then mark else nil
	end

	for index = 1, LoadoutRules.LoadoutCount do
		local row: Row = {
			Index = index,
			Select = {},
			Head = nil,
			Edit = nil,
			Icons = {},
			Stroke = nil,
			BaseStroke = nil,
			Glow = nil,
			Tag = nil,
			SpecialLabel = nil,
			Card = nil,
			SpecialIcon = nil,
			Selected = false,
		}
		if designed then
			local card = button(loadouts, "Loadout" .. index .. "Btn")
			if card == nil then
				continue
			end
			row.Card = card
			row.Head = card
			row.Select = { card }
			row.Edit = button(loadouts, "Edit" .. index .. "Btn")
			for slot, path in { Primary = "Primary.Render", Secondary = "Secondary.Render", Utility = "Ability1.Icon" } do
				local target = holder(card, path)
				if target ~= nil then
					row.Icons[slot] = target
				end
			end
			local special = holder(card, "Ability2.Icon")
			if special ~= nil then
				local pictogram = Icons.create(special, Icons.forSpecial(nil), WHITE, SLOT_INK, {
					Name = "SpecialIcon",
					ZIndex = special.ZIndex + 1,
				})
				pictogram:SetAttribute(Common.RuntimeAttribute, true)
				row.SpecialIcon = pictogram
			end
			-- the slot with nothing in it yet shows the designer's empty mark, like the passives
			local spare = Common.find(card, "Ability3.Icon")
			if spare ~= nil and spare:IsA("ImageLabel") and emptyMark ~= nil then
				spare.Image = emptyMark.Image
				spare.ImageTransparency = emptyMark.ImageTransparency
				spare.Size = emptyMark.Size
				spare.Position = emptyMark.Position
			end
		else
			local holderFrame = if loadouts ~= nil then loadouts:FindFirstChild("Loadout" .. index) else nil
			local panel = if holderFrame ~= nil then holderFrame:FindFirstChild("Panel") else nil
			local primary = button(panel, "WideSlot1")
			local secondary = button(panel, "WideSlot2")
			local utility = button(panel, "Slot1")
			local special = button(panel, "Slot2")
			row.Head = primary
			row.Edit = button(holderFrame, "EditBtn")
			for _, target in { primary, secondary, utility, special } do
				if target ~= nil then
					table.insert(row.Select, target)
				end
			end
			for slot, target in { Primary = primary, Secondary = secondary, Utility = utility } :: { [string]: GuiButton? } do
				local icon = if target ~= nil then target:FindFirstChild("Icon") else nil
				if icon ~= nil and icon:IsA("GuiObject") then
					row.Icons[slot] = icon
				end
			end
			for slot = 3, 5 do
				local extra = button(panel, "Slot" .. slot)
				if extra ~= nil then
					table.insert(row.Select, extra)
					extra.Selectable = false
				end
			end
			for _, target in { secondary, utility, special } do
				if target ~= nil then
					target.Selectable = false -- gamepad rows stay short: [Primary, EDIT]
				end
			end
			local rim = if panel ~= nil then panel:FindFirstChild("Rim") else nil
			local stroke = if rim ~= nil then rim:FindFirstChildOfClass("UIStroke") else nil
			if stroke ~= nil then
				row.Stroke = stroke
				row.BaseStroke = stroke.Color
			end
			row.Glow = if panel ~= nil then panel:FindFirstChild("Glow") else nil
			if holderFrame ~= nil then
				row.Tag = Common.label(holderFrame, {
					Name = "EquippedTag",
					Text = LoadoutScreen.EquippedText,
					Position = UDim2.fromScale(0.855, 0.17),
					Size = UDim2.fromScale(0.29, 0.2),
					Color = Common.LobbyInk,
					ZIndex = 8,
					Stroke = 2,
				})
			end
			if special ~= nil then
				row.SpecialLabel = Common.label(special, {
					Name = "SpecialName",
					Text = "",
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.9, 0.42),
					ZIndex = 8,
					Stroke = 1.5,
				})
			end
		end
		local select = function()
			actions.Select(index)
		end
		for _, target in row.Select do
			on(target, select)
		end
		on(row.Edit, function()
			actions.Edit(index)
		end)
		table.insert(rows, row)
	end

	-- back: Group 357's BACK button, Group 326's close button
	local back = button(screen, "BackBtn") or button(screen, "CloseBtn")
	on(back, function()
		actions.Back()
	end)

	-- (Group 357) the coin rows, the + buttons, the emote wheel and the page navigation
	local counters: { [string]: Instance } = {}
	local currency = Common.find(gui, "Screen.Currency")
	if currency ~= nil then
		for name, what in LoadoutScreen.SoonCurrency do
			local row = currency:FindFirstChild(name)
			local counter = if row ~= nil then row:FindFirstChild("Counter") else nil
			if counter ~= nil then
				counters[name] = counter
			end
			soon(button(row, "AddBtn"), what)
		end
	end
	local wheel = Common.find(gui, "Screen.EmoteWheel")
	if wheel ~= nil then
		for _, child in wheel:GetChildren() do
			if child:IsA("GuiButton") and string.match(child.Name, "^Emote%d+Btn$") ~= nil then
				soon(child, LoadoutScreen.EmoteSoon)
			end
		end
	end
	local pageText: string? = nil
	local nav = Common.find(gui, "Screen.Loadouts.PageNav")
	if nav ~= nil and designed then
		local pages = math.max(1, math.ceil(LoadoutRules.LoadoutCount / math.max(#rows, 1)))
		pageText = string.format("PAGE 1/%d", pages)
		Common.setLabel(nav:FindFirstChild("Counter"), pageText)
		for _, name in { "PrevBtn", "NextBtn" } do
			local arrow = button(nav, name)
			if arrow ~= nil then
				arrow.Selectable = false
				UiFx.Button(arrow):SetDisabled(pages <= 1) -- every loadout is on this page
			end
		end
	end
	local render = if designed then holder(screen, "Render") else nil

	-- (Chat 38) clear of Roblox's top bar on every screen: Group 357's title and coins sit under it in Figma
	-- and the cards come right after, so its whole content moves below the bar; Group 326's close button alone
	local tops: { string } = if designed then {} else { "Screen.CloseBtn" }
	local fit = Common.fitScreenTopbar(gui, tops)
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- the notice line (the "soon" messages): bottom centre, clear of the panels
	local notice = if screen ~= nil then Common.notice(screen, UDim2.fromScale(0.5, 0.905), UDim2.fromScale(0.3, 0.05)) else nil

	-- Gamepad grid: [loadout, EDIT] per row.
	local grid: { { GuiObject } } = {}
	for _, row in rows do
		local line: { GuiObject } = {}
		if row.Head ~= nil then
			table.insert(line, row.Head)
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
	self.HasPreview = render ~= nil

	local function mark(row: Row, isSelected: boolean)
		row.Selected = isSelected
		if designed then
			applyLook(row.Card, if isSelected then cardLooks.Selected else cardLooks.Normal)
			applyLook(row.Edit, if isSelected then editLooks.Selected else editLooks.Normal)
			return
		end
		if row.Stroke ~= nil then
			row.Stroke.Color = if isSelected then Common.LobbyInk else (row.BaseStroke or row.Stroke.Color)
		end
		setGlow(row.Glow, isSelected)
		if row.Tag ~= nil then
			row.Tag.Visible = isSelected
		end
	end

	function self.Refresh(_self: Binder, data: LobbyData, catalog: { [string]: any }?)
		selected = data.Selected
		for _, row in rows do
			local loadout = data.Loadouts[row.Index] or LoadoutRules.Default
			for slot, target in row.Icons do
				WeaponModels.icon(target, LoadoutRules.itemIn(loadout, slot), LoadoutRules.skinIn(loadout, slot), ICON_TILT)
			end
			if row.SpecialLabel ~= nil then
				local name = Common.itemName(loadout.Special, catalog)
				row.SpecialLabel.Text = string.upper((string.gsub(name, "^Ink ", "")))
			end
			if row.SpecialIcon ~= nil then
				Icons.set(row.SpecialIcon, Icons.forSpecial(loadout.Special), WHITE, SLOT_INK)
			end
			mark(row, row.Index == selected)
		end
		if render ~= nil then
			local loadout = data.Loadouts[selected] or LoadoutRules.Default
			WeaponModels.icon(render, LoadoutRules.itemIn(loadout, "Primary"), LoadoutRules.skinIn(loadout, "Primary"), 0)
		end
		local values: { [string]: number } = { Coins = data.Coins, Gems = 0 } -- the game has no gems yet
		for name, counter in counters do
			Common.setLabel(counter, ShopModel.formatCoins(math.floor(math.max(0, values[name] or 0) + 0.5)))
		end
	end

	function self.GetDefault(_self: Binder): GuiObject?
		local row = rows[selected] or rows[1]
		return if row ~= nil then row.Head else nil
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		if notice ~= nil then
			notice:Show(text, kind)
		end
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local tags: { boolean } = {}
		local icons: { string } = {}
		local specials: { string } = {}
		for _, row in rows do
			table.insert(tags, if designed then row.Selected else (row.Tag ~= nil and row.Tag.Visible))
			local primary = row.Icons.Primary
			local viewport = if primary ~= nil then primary:FindFirstChild(WeaponModels.IconName) else nil
			table.insert(icons, if viewport ~= nil then tostring(viewport:GetAttribute("Key")) else "")
			table.insert(specials, if row.SpecialIcon ~= nil then tostring(row.SpecialIcon:GetAttribute("IconName")) else "")
		end
		local renderView = if render ~= nil then render:FindFirstChild(WeaponModels.IconName) else nil
		local currencyText: { [string]: string? } = {}
		for name, counter in counters do
			currencyText[name] = Common.labelText(counter)
		end
		return {
			Design = if designed then "Group357" else "Group326",
			Selected = selected,
			Rows = #rows,
			Tags = tags,
			PrimaryIcons = icons,
			Specials = specials,
			Render = if renderView ~= nil then tostring(renderView:GetAttribute("Key")) else nil,
			Currency = currencyText,
			Page = pageText,
			Notice = if notice ~= nil then notice.Label.Text else nil,
		}
	end

	function self.Destroy(_self: Binder)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if notice ~= nil then
			notice:Destroy()
		end
	end

	return self
end

return LoadoutScreen
