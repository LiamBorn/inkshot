--!strict
--[[
	WeaponShopScreen binder (designer screen "WeaponShopScreen"), used as the SHOP (from the lobby) and as
	the WEAPON PICKER of the loadout editor (ShopModel modes "Shop" / "Picker"):
	  Tabs            PISTOLS / AUTOMATICS / SHOTGUNS / MISC (Q E / LB RB); the open tab is lime; in the
	                  picker, tabs without an owned item for the slot are disabled
	  NetWorthPanel   Owned / For Sale / Premium grids (Slot1-9 by their Group attribute; transparent hit
	                  buttons make the designer frames clickable), WEAPONS COLLECTED n / total + bar, and
	                  (runtime, same style) NET WORTH and COINS; the picker hides For Sale and Premium
	  WeaponCard      name, exists chip, Damage Per Second / Damage / Head Damage / Fire Rate / Ammo / Fire
	                  Mode (WeaponStats), Spread Per Shot chart, and the card button: EQUIPPED / EQUIP /
	                  BUY  <price> -> CONFIRM <price>? -> BUYING... / NEED <price> / LEVEL n / SOON
	  Buttons         SKINS cycles the selected item's skins (only the default exists today: "soon"); the
	                  others "soon"
	  Runtime         the big spinnable preview of the selected item (centre), the notice line
	The controller owns the data and the requests (actions.Equip / actions.Buy); this binder keeps the
	open tab and the selected item / skin.
]]

local Common = require(script.Parent.Parent.Common)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ProfileAdapter = require(script.Parent.Parent.ProfileAdapter)
local ShopModel = require(script.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)
local WeaponStats = require(script.Parent.Parent.WeaponStats)

type LobbyData = ProfileAdapter.LobbyData
type Loadout = LoadoutRules.Loadout
type Entry = ShopModel.Entry
type Category = ShopModel.Category

export type Context = {
	Weapons: { [string]: any }?,
	Catalog: { [string]: any }?,
	Pricing: ShopModel.Pricing,
	SortOrder: ((itemId: string) -> number?)?,
	Stats: WeaponStats.Configs,
}

export type View = {
	Mode: ShopModel.Mode,
	Slot: string?, -- Picker: the edited slot
	Data: LobbyData,
	Loadout: Loadout, -- the loadout EQUIP changes
	Purchase: ShopModel.Purchase,
}

export type Actions = {
	Equip: (itemId: string, skinId: string) -> (),
	Buy: (entry: Entry) -> (),
	Soon: (button: GuiObject, what: string) -> (),
	Back: () -> (),
}

export type Binder = {
	Gui: ScreenGui,
	Preview: WeaponPreview.Preview?,
	Open: (self: Binder, view: View) -> (),
	Refresh: (self: Binder, view: View) -> (),
	SelectTab: (self: Binder, category: Category) -> (),
	CycleTab: (self: Binder, direction: number) -> (),
	CycleSkin: (self: Binder) -> boolean,
	Select: (self: Binder, itemId: string, skinId: string?) -> (),
	GetSelection: (self: Binder) -> Entry?,
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	SetInkColor: (self: Binder, color: Color3) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

type SlotView = {
	Frame: Frame,
	Group: string,
	Hit: TextButton,
	Price: TextLabel,
	Check: TextLabel,
	Stroke: UIStroke?,
	BaseStroke: Color3?,
	Entry: Entry?,
}

local WeaponShopScreen = {}

WeaponShopScreen.Groups = table.freeze({ "Owned", "ForSale", "Premium" })
local SOON_BUTTONS: { [string]: string } = {
	FavoriteBtn = "Favorites",
	ContractsBtn = "Contracts",
	CharmsBtn = "Charms",
	KillFxBtn = "Kill effects",
}
WeaponShopScreen.SoonButtons = table.freeze(SOON_BUTTONS)
WeaponShopScreen.PreviewLayout = table.freeze({
	Position = UDim2.fromScale(0.465, 0.47),
	Size = UDim2.fromScale(0.44, 0.6),
	Aspect = 1.3,
})
WeaponShopScreen.Splat = "rbxassetid://86700261523352" -- an InkSplatterScreen splat (designer art)
WeaponShopScreen.HeaderText = table.freeze({ Owned = "Owned", ForSale = "For Sale", Premium = "Premium" })

local HEADERS = { Owned = "OwnedHeader", ForSale = "ForSaleHeader", Premium = "PremiumHeader" }
local CHART_TOP = 0.996 -- the bars stand on this line (authored)
local CHART_COUNTER_GAP = 0.172 -- counter above its bar (authored)
local SELECTED_STROKE = Color3.fromRGB(178, 240, 44)
-- every closed tab gets the designer's PISTOLS look (the authored tabs differ: SHOTGUNS / MISC are lighter)
local TAB_IDLE = ColorSequence.new(Color3.fromRGB(76, 75, 80), Color3.fromRGB(29, 29, 32))

local function groupSlots(panel: Instance?): { [string]: { Frame } }
	local groups: { [string]: { Frame } } = { Owned = {}, ForSale = {}, Premium = {} }
	if panel == nil then
		return groups
	end
	for _, child in panel:GetChildren() do
		if child:IsA("Frame") and string.match(child.Name, "^Slot%d+$") ~= nil then
			local group = child:GetAttribute("Group")
			if type(group) == "string" and groups[group] ~= nil then
				table.insert(groups[group], child)
			end
		end
	end
	for _, list in groups do
		table.sort(list, function(a: Frame, b: Frame): boolean
			return a.Position.X.Scale < b.Position.X.Scale
		end)
	end
	return groups
end

function WeaponShopScreen.new(gui: ScreenGui, ctx: Context, actions: Actions): Binder
	local connections: { any } = {}
	local screen = gui:FindFirstChild("Screen")
	local panel = Common.find(gui, "Screen.NetWorthPanel.Panel")
	local card = Common.find(gui, "Screen.WeaponCard.Panel")
	local tabsFrame = Common.find(gui, "Screen.Tabs")
	local view: View? = nil
	local tab: Category = ShopModel.Categories[1]
	local selectedItem: string? = nil
	local selectedSkin: string = LoadoutRules.DefaultSkin
	local slotViews: { SlotView } = {}
	local byGroup: { [string]: { SlotView } } = { Owned = {}, ForSale = {}, Premium = {} }
	local tabButtons: { [Category]: GuiButton } = {}
	local self = {} :: Binder
	self.Gui = gui

	-- Grid slots -------------------------------------------------------------------------------
	for group, frames in groupSlots(panel) do
		for _, frame in frames do
			local hit = Common.hitButton(frame)
			local price = Common.label(frame, {
				Name = "LobbyPrice",
				Text = "",
				Position = UDim2.fromScale(0.5, 0.86),
				Size = UDim2.fromScale(0.95, 0.26),
				ZIndex = 9,
				Stroke = 1.5,
				Color = Color3.fromRGB(255, 221, 90),
			})
			local check = Common.label(frame, {
				Name = "LobbyCheck",
				Text = "EQUIPPED",
				Position = UDim2.fromScale(0.5, 0.14),
				Size = UDim2.fromScale(0.95, 0.22),
				ZIndex = 9,
				Stroke = 1.5,
				Color = Common.LobbyInk,
			})
			local outline = frame:FindFirstChild("Outline")
			local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
			local slot: SlotView = {
				Frame = frame,
				Group = group,
				Hit = hit,
				Price = price,
				Check = check,
				Stroke = stroke,
				BaseStroke = if stroke ~= nil then stroke.Color else nil,
				Entry = nil,
			}
			table.insert(slotViews, slot)
			table.insert(byGroup[group], slot)
		end
	end
	for _, list in byGroup do
		table.sort(list, function(a: SlotView, b: SlotView): boolean
			return a.Frame.Position.X.Scale < b.Frame.Position.X.Scale
		end)
	end

	-- Runtime labels: net worth and coins (styled like WEAPONS COLLECTED) -----------------------
	local function cloneLabel(name: string, sourceName: string, y: number): Instance?
		local source = if panel ~= nil then panel:FindFirstChild(sourceName) else nil
		if source == nil or not source:IsA("GuiObject") or panel == nil then
			return nil
		end
		local existing = panel:FindFirstChild(name)
		if existing ~= nil then
			return existing
		end
		local copy = source:Clone()
		copy.Name = name
		copy:SetAttribute("LobbyRuntime", true)
		copy.Position = UDim2.new(source.Position.X.Scale, source.Position.X.Offset, y, 0)
		copy.Parent = panel
		return copy
	end
	local netTitle = cloneLabel("NetWorthTitle", "CollectTitle", 0.56)
	local netValue = cloneLabel("NetWorthCounter", "CollectCounter", 0.588)
	local coinTitle = cloneLabel("CoinsTitle", "CollectTitle", 0.68)
	local coinValue = cloneLabel("CoinsCounter", "CollectCounter", 0.708)
	Common.setLabel(netTitle, "NET WORTH")
	Common.setLabel(coinTitle, "COINS")

	-- Preview and notice -----------------------------------------------------------------------
	local preview: WeaponPreview.Preview? = nil
	if screen ~= nil then
		local layout = WeaponShopScreen.PreviewLayout
		local created = WeaponPreview.new(screen, {
			Name = "LobbyPreview",
			Position = layout.Position,
			Size = layout.Size,
			ZIndex = 1,
			Splat = WeaponShopScreen.Splat,
		})
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = layout.Aspect
		aspect.Parent = created.Frame
		preview = created
	end
	self.Preview = preview
	local notice = if screen ~= nil
		then Common.notice(screen, UDim2.fromScale(0.465, 0.8), UDim2.fromScale(0.42, 0.04))
		else nil

	-- Helpers ----------------------------------------------------------------------------------
	local function grid(): ShopModel.Grid
		local current = view
		if current == nil then
			return { Owned = {}, ForSale = {}, Premium = {} }
		end
		return ShopModel.grid(current.Data, tab, {
			Mode = current.Mode,
			Slot = current.Slot,
			Weapons = ctx.Weapons,
			Pricing = ctx.Pricing,
			SortOrder = ctx.SortOrder,
		})
	end

	-- The entry the card shows: the selected item in the selected skin.
	local function selectedEntry(): Entry?
		local current = view
		local itemId = selectedItem
		if current == nil or itemId == nil then
			return nil
		end
		local g = grid()
		if current.Mode == "Picker" then
			local base = ShopModel.find(g, itemId, nil)
			if base == nil then
				return nil
			end
			local skin = if ProfileAdapter.owns(current.Data, itemId, selectedSkin) then selectedSkin else LoadoutRules.DefaultSkin
			return { ItemId = itemId, SkinId = skin, Group = base.Group, Owned = true, Price = nil }
		end
		if selectedSkin ~= LoadoutRules.DefaultSkin then
			local premium = ShopModel.find({ Owned = {}, ForSale = {}, Premium = g.Premium }, itemId, selectedSkin)
			if premium ~= nil then
				return premium
			end
		end
		return ShopModel.find({ Owned = g.Owned, ForSale = g.ForSale, Premium = {} }, itemId, nil)
			or ShopModel.find(g, itemId, nil)
	end

	local function setStroke(slot: SlotView, selected: boolean)
		local stroke = slot.Stroke
		if stroke ~= nil then
			stroke.Color = if selected then SELECTED_STROKE else (slot.BaseStroke or stroke.Color)
		end
	end

	local function paintGrid()
		local current = view
		local g = grid()
		local chosen = selectedEntry()
		local entries: { [string]: { Entry } } = { Owned = g.Owned, ForSale = g.ForSale, Premium = g.Premium }
		local picker = current ~= nil and current.Mode == "Picker"
		for group, slots in byGroup do
			local list = entries[group] or {}
			local groupVisible = not picker or group == "Owned"
			local header = if panel ~= nil then panel:FindFirstChild(HEADERS[group]) else nil
			if header ~= nil and header:IsA("GuiObject") then
				header.Visible = groupVisible
				local text = WeaponShopScreen.HeaderText[group]
				if picker and group == "Owned" and current ~= nil and current.Slot ~= nil then
					text = current.Slot
				end
				Common.setLabel(header:FindFirstChild("Header"), text)
			end
			for index, slot in slots do
				local entry = list[index]
				slot.Entry = entry
				slot.Frame.Visible = groupVisible
				local icon = slot.Frame:FindFirstChild("Icon")
				local title = slot.Frame:FindFirstChild("Title")
				if icon ~= nil and icon:IsA("ImageLabel") then
					icon.Image = "" -- the designer placeholder art
					WeaponModels.icon(icon, if entry ~= nil then entry.ItemId else nil, if entry ~= nil then entry.SkinId else nil, -8)
				end
				if title ~= nil and title:IsA("GuiObject") then
					title.Visible = entry == nil
				end
				slot.Hit.Selectable = entry ~= nil and groupVisible
				local priceText = ""
				local equipped = false
				if entry ~= nil and current ~= nil then
					if not entry.Owned then
						priceText = if entry.Price ~= nil and entry.Price > 0 then ShopModel.formatCoins(entry.Price) else "SOON"
					elseif entry.Group == "Premium" then
						priceText = "OWNED"
					end
					equipped = entry.Owned and ShopModel.isEquipped(entry, current.Loadout, ctx.Weapons)
				end
				slot.Price.Text = priceText
				slot.Price.Visible = priceText ~= ""
				slot.Check.Visible = equipped
				setStroke(slot, entry ~= nil and chosen ~= nil and entry.ItemId == chosen.ItemId and entry.Group == chosen.Group)
			end
		end
		-- gamepad: the visible grid rows, the card button to their right
		local rows: { { GuiObject } } = {}
		for _, group in WeaponShopScreen.Groups do
			local row: { GuiObject } = {}
			for _, slot in byGroup[group] do
				if slot.Entry ~= nil and slot.Frame.Visible then
					table.insert(row, slot.Hit)
				end
			end
			if #row > 0 then
				table.insert(rows, row)
			end
		end
		UiFx.LinkGrid(rows, false)
		local equipButton = if card ~= nil then card:FindFirstChild("EquipBtn") else nil
		if equipButton ~= nil and equipButton:IsA("GuiButton") then
			for _, row in rows do
				(row[#row] :: any).NextSelectionRight = equipButton
			end
			(equipButton :: any).NextSelectionLeft = if rows[1] ~= nil then rows[1][1] else nil
		end
	end

	local function paintTabs()
		local current = view
		local available: { Category } = if current ~= nil
			then ShopModel.tabs(current.Data, {
				Mode = current.Mode,
				Slot = current.Slot,
				Weapons = ctx.Weapons,
				Pricing = ctx.Pricing,
				SortOrder = ctx.SortOrder,
			})
			else ShopModel.Categories
		for category, target in tabButtons do
			local face = target:FindFirstChild("Face")
			if face ~= nil and face:IsA("GuiObject") then
				face.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient carries the colour
				if category == tab then
					UiFx.Gradient(face, Common.LobbyInk, { Amount = 0.28 })
				else
					UiFx.Gradient(face, TAB_IDLE)
				end
			end
			local handle = UiFx.Get(target)
			local enabled = table.find(available, category) ~= nil
			if handle ~= nil and handle:IsDisabled() == enabled then
				handle:SetDisabled(not enabled)
			end
		end
	end

	local function paintCard()
		local current = view
		local entry = selectedEntry()
		if card == nil then
			return
		end
		local itemId = if entry ~= nil then entry.ItemId else nil
		Common.setLabel(card:FindFirstChild("Title"), if itemId ~= nil then string.upper(Common.itemName(itemId, ctx.Catalog)) else "")
		local chip = Common.find(card, "KillsChip.Counter")
		if itemId ~= nil and current ~= nil then
			local exists = ProfileAdapter.exists(current.Data, itemId, if entry ~= nil then entry.SkinId else nil)
			local serial = ProfileAdapter.serial(current.Data, itemId, if entry ~= nil then entry.SkinId else nil)
			local text: string
			if exists ~= nil and serial ~= nil then
				text = "#" .. tostring(serial) .. " OF " .. ShopModel.formatCount(exists)
			elseif exists ~= nil then
				text = ShopModel.formatCount(exists) .. " EXIST"
			else
				-- no exists count in the profile view yet (profile v3): ownership instead
				text = if entry ~= nil and entry.Owned then "OWNED" else "FOR SALE"
			end
			Common.setLabel(chip, text)
		else
			Common.setLabel(chip, "")
		end
		local rows = if itemId ~= nil then WeaponStats.rows(itemId, ctx.Stats) else {}
		for index = 1, #WeaponStats.Labels do
			local stat = card:FindFirstChild("Stat" .. index)
			if stat ~= nil then
				local row = rows[index]
				Common.setLabel(stat:FindFirstChild("Label"), WeaponStats.Labels[index])
				Common.setLabel(stat:FindFirstChild("Counter"), if row ~= nil then row.Value else "—")
			end
		end
		local spread = if itemId ~= nil then WeaponStats.spread(itemId, ctx.Stats) else {}
		local chart = card:FindFirstChild("Chart")
		for shot = 1, WeaponStats.ChartShots do
			local column = if chart ~= nil then chart:FindFirstChild("Shot" .. shot) else nil
			local bar = if column ~= nil then column:FindFirstChild("Bar") else nil
			local counter = if column ~= nil then column:FindFirstChild("Counter") else nil
			local value = spread[shot] or 0
			local height = math.max(0.03, WeaponStats.barHeight(value) * 0.95)
			if bar ~= nil and bar:IsA("GuiObject") then
				bar.Size = UDim2.new(bar.Size.X.Scale, bar.Size.X.Offset, height, 0)
				bar.Position = UDim2.new(bar.Position.X.Scale, bar.Position.X.Offset, CHART_TOP - height, 0)
			end
			if counter ~= nil and counter:IsA("GuiObject") then
				counter.Position = UDim2.new(counter.Position.X.Scale, counter.Position.X.Offset, math.max(0, CHART_TOP - height - CHART_COUNTER_GAP), 0)
				Common.setLabel(counter, WeaponStats.formatNumber(value))
			end
		end
		local button = card:FindFirstChild("EquipBtn")
		if button ~= nil and button:IsA("GuiButton") then
			local text, enabled, kind = "", false, "Unavailable"
			if entry ~= nil and current ~= nil then
				local unlock = if ctx.Pricing.UnlockLevel ~= nil then ctx.Pricing.UnlockLevel(entry.ItemId) else nil
				local state = ShopModel.button(entry, {
					Data = current.Data,
					Loadout = current.Loadout,
					Weapons = ctx.Weapons,
					Purchase = current.Purchase,
					UnlockLevel = unlock,
				})
				text, enabled, kind = state.Text, state.Enabled, state.Kind
			end
			Common.setLabel(Common.find(button, "Face.Title"), text)
			button:SetAttribute("Kind", kind)
			local handle = UiFx.Get(button)
			if handle ~= nil and handle:IsDisabled() == enabled then
				handle:SetDisabled(not enabled)
			end
		end
		local target = preview
		if target ~= nil then
			target:SetItem(itemId, if entry ~= nil then entry.SkinId else nil)
		end
	end

	local function paintTotals()
		local current = view
		if current == nil or panel == nil then
			return
		end
		local owned, total = ShopModel.collected(current.Data, ctx.Weapons)
		Common.setLabel(panel:FindFirstChild("CollectCounter"), tostring(owned) .. " / " .. tostring(total))
		local fill = Common.find(panel, "Bar.Fill")
		if fill ~= nil and fill:IsA("GuiObject") then
			local fraction = if total > 0 then owned / total else 0
			fill.Size = UDim2.new(math.max(0.02, fraction), 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
		end
		Common.setLabel(netValue, ShopModel.formatCoins(ShopModel.netWorth(current.Data, ctx.Pricing)))
		Common.setLabel(coinValue, ShopModel.formatCoins(current.Data.Coins))
	end

	local function paint()
		paintTabs()
		paintGrid()
		paintCard()
		paintTotals()
	end

	local function ensureSelection()
		local g = grid()
		local current = view
		if selectedItem ~= nil and ShopModel.find(g, selectedItem, nil) ~= nil then
			return
		end
		local first: Entry? = nil
		if current ~= nil then
			-- the equipped item of the slot first (picker), else the first entry
			local slot = current.Slot
			local equipped = if slot ~= nil then LoadoutRules.itemIn(current.Loadout, slot) else nil
			if equipped ~= nil then
				first = ShopModel.find(g, equipped, nil)
			end
		end
		first = first or ShopModel.find(g, nil, nil)
		selectedItem = if first ~= nil then first.ItemId else nil
		selectedSkin = if first ~= nil then first.SkinId else LoadoutRules.DefaultSkin
	end

	-- Buttons ----------------------------------------------------------------------------------
	for _, slot in slotViews do
		local handle = UiFx.Button(slot.Hit, { HoverScale = 1, PressScale = 1 })
		table.insert(connections, handle.Activated:Connect(function()
			local entry = slot.Entry
			if entry ~= nil then
				self:Select(entry.ItemId, entry.SkinId)
			end
		end))
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			local stroke = slot.Stroke
			if stroke ~= nil and slot.Entry ~= nil and slot.Entry.ItemId ~= selectedItem then
				stroke.Color = if visual == "Hot" then Color3.new(1, 1, 1) else (slot.BaseStroke or stroke.Color)
			end
		end))
	end
	if tabsFrame ~= nil then
		for category, name in ShopModel.TabButtons do
			local target = tabsFrame:FindFirstChild(name)
			if target ~= nil and target:IsA("GuiButton") then
				tabButtons[category] = target
				local handle = UiFx.Button(target)
				table.insert(connections, handle.Activated:Connect(function()
					self:SelectTab(category)
				end))
			end
		end
		local ordered: { GuiObject } = {}
		for _, category in ShopModel.Categories do
			local target: GuiButton? = tabButtons[category]
			if target ~= nil then
				table.insert(ordered, target)
			end
		end
		UiFx.LinkSelection(ordered, "Horizontal", false)
	end
	if card ~= nil then
		local button = card:FindFirstChild("EquipBtn")
		if button ~= nil and button:IsA("GuiButton") then
			local handle = UiFx.Button(button, { Sound = UiFx.Sounds.Confirm })
			table.insert(connections, handle.Activated:Connect(function()
				local entry = selectedEntry()
				local kind = button:GetAttribute("Kind")
				if entry == nil then
					return
				end
				if kind == "Equip" then
					actions.Equip(entry.ItemId, entry.SkinId)
				elseif kind == "Buy" or kind == "Confirm" then
					actions.Buy(entry)
				end
			end))
		end
	end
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
				if not self:CycleSkin() then
					actions.Soon(skins, "Skins")
				end
			end))
		end
	end
	local close = Common.find(gui, "Screen.CloseBtn")
	if close ~= nil and close:IsA("GuiButton") then
		local handle = UiFx.Button(close, { Sound = UiFx.Sounds.Back })
		table.insert(connections, handle.Activated:Connect(actions.Back))
	end
	-- (Chat 38) clear of Roblox's top bar on every screen (the tabs sit under its left buttons otherwise)
	local fit = Common.fitScreenTopbar(gui, { "Screen.CloseBtn", "Screen.Tabs" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- API --------------------------------------------------------------------------------------
	function self.Open(_self: Binder, newView: View)
		view = newView
		selectedItem = nil
		selectedSkin = LoadoutRules.DefaultSkin
		local data = newView.Data
		local tabs = ShopModel.tabs(data, {
			Mode = newView.Mode,
			Slot = newView.Slot,
			Weapons = ctx.Weapons,
			Pricing = ctx.Pricing,
			SortOrder = ctx.SortOrder,
		})
		-- open on the tab of the slot's equipped item (picker) / the selected loadout's primary (shop)
		local focusItem = if newView.Slot ~= nil
			then LoadoutRules.itemIn(newView.Loadout, newView.Slot)
			else newView.Loadout.Primary
		local wanted = ShopModel.categoryOf(focusItem, ctx.Weapons)
		tab = if table.find(tabs, wanted) ~= nil then wanted else (tabs[1] or ShopModel.Categories[1])
		if newView.Slot ~= nil then
			selectedItem = focusItem
			selectedSkin = LoadoutRules.skinIn(newView.Loadout, newView.Slot)
		end
		ensureSelection()
		paint()
	end

	function self.Refresh(_self: Binder, newView: View)
		view = newView
		ensureSelection()
		paint()
	end

	function self.SelectTab(_self: Binder, category: Category)
		local current = view
		if current == nil or category == tab then
			return
		end
		local tabs = ShopModel.tabs(current.Data, {
			Mode = current.Mode,
			Slot = current.Slot,
			Weapons = ctx.Weapons,
			Pricing = ctx.Pricing,
			SortOrder = ctx.SortOrder,
		})
		if table.find(tabs, category) == nil then
			return
		end
		tab = category
		selectedItem = nil
		ensureSelection()
		paint()
	end

	function self.CycleTab(_self: Binder, direction: number)
		local current = view
		if current == nil then
			return
		end
		local tabs = ShopModel.tabs(current.Data, {
			Mode = current.Mode,
			Slot = current.Slot,
			Weapons = ctx.Weapons,
			Pricing = ctx.Pricing,
			SortOrder = ctx.SortOrder,
		})
		local nextTab = LoadoutRules.cycle(tabs, tab, direction)
		if nextTab ~= nil and nextTab ~= tab then
			UiFx.PlaySound(UiFx.Sounds.Click)
			self:SelectTab(nextTab)
		end
	end

	-- Selects an item (switching to its tab when it is in another one).
	function self.Select(_self: Binder, itemId: string, skinId: string?)
		if ShopModel.find(grid(), itemId, nil) == nil then
			local category = ShopModel.categoryOf(itemId, ctx.Weapons)
			if category ~= tab then
				tab = category
				paintTabs()
			end
		end
		selectedItem = itemId
		selectedSkin = skinId or LoadoutRules.DefaultSkin
		paintGrid()
		paintCard()
	end

	-- The next skin of the selected item: owned ones in the picker, every offered one in the shop (the
	-- default + its premium entries). False when there is no other skin (today: always).
	function self.CycleSkin(_self: Binder): boolean
		local current = view
		local itemId = selectedItem
		if current == nil or itemId == nil then
			return false
		end
		local skins: { string }
		if current.Mode == "Picker" then
			skins = ProfileAdapter.ownedSkins(current.Data, itemId)
		else
			skins = { LoadoutRules.DefaultSkin }
			for _, entry in grid().Premium do
				if entry.ItemId == itemId and table.find(skins, entry.SkinId) == nil then
					table.insert(skins, entry.SkinId)
				end
			end
		end
		local nextSkin = LoadoutRules.cycle(skins, selectedSkin, 1)
		if nextSkin == nil or nextSkin == selectedSkin then
			return false
		end
		selectedSkin = nextSkin
		paintGrid()
		paintCard()
		return true
	end

	function self.GetSelection(_self: Binder): Entry?
		return selectedEntry()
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
		for _, slot in slotViews do
			if slot.Entry ~= nil and slot.Entry.ItemId == selectedItem and slot.Frame.Visible then
				return slot.Hit
			end
		end
		for _, group in WeaponShopScreen.Groups do
			for _, slot in byGroup[group] do
				if slot.Entry ~= nil and slot.Frame.Visible then
					return slot.Hit
				end
			end
		end
		return nil
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local current = view
		local slots: { [string]: { string } } = {}
		for group, list in byGroup do
			local names: { string } = {}
			for _, slot in list do
				table.insert(names, if slot.Entry ~= nil then slot.Entry.ItemId .. "/" .. slot.Entry.SkinId else "")
			end
			slots[group] = names
		end
		local button = if card ~= nil then card:FindFirstChild("EquipBtn") else nil
		return {
			Mode = if current ~= nil then current.Mode else nil,
			Slot = if current ~= nil then current.Slot else nil,
			Tab = tab,
			Item = selectedItem,
			Skin = selectedSkin,
			Grid = slots,
			Title = Common.labelText(if card ~= nil then card:FindFirstChild("Title") else nil),
			Chip = Common.labelText(Common.find(card, "KillsChip.Counter")),
			Stats = (function(): { string }
				local values: { string } = {}
				for index = 1, #WeaponStats.Labels do
					table.insert(values, Common.labelText(Common.find(card, "Stat" .. index .. ".Counter")) or "")
				end
				return values
			end)(),
			Button = Common.labelText(Common.find(button, "Face.Title")),
			ButtonKind = if button ~= nil then button:GetAttribute("Kind") else nil,
			Collected = Common.labelText(Common.find(panel, "CollectCounter")),
			NetWorth = Common.labelText(netValue),
			Coins = Common.labelText(coinValue),
			Preview = if preview ~= nil then preview:GetState() else nil,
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

return WeaponShopScreen
