--!strict
--[[
	WeaponShopScreen binder (designer screen "WeaponShopScreen"). Since 2026-10-05 (user request) the screen is
	Figma Group 364; the Group 317 screen it replaced is parked as StarterGui.UI.Drafts.WeaponShopScreen_Group317
	(its binder is kept in reference/group364_live for a rollback). The screen is the SHOP (from the lobby) and
	the WEAPON PICKER of the loadout editor (ShopModel modes "Shop" / "Picker"):
	  Tabs        RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC (Q E / LB RB). The open tab takes the design's selected
	              look (the authored SmgsBtn: lime face, glow, splatter), the others the normal look (RiflesBtn). A
	              tab no item belongs to (SMGS: the game has no SMG yet) is greyed out and "soon". In the picker,
	              tabs without an owned item for the slot are disabled.
	  WeaponList  OWNED / FOR SALE / NORMAL CHEST, laid out from the open tab's items: each group under its
	              header, in rows of three slots (the designer's slots; more are copied from them when needed),
	              each row centred, empty groups left out. A slot shows its weapon's 3D render (for sale: dimmed,
	              with the lock badge); the equipped item wears the check badge, the selected one the design's
	              selected look (the authored Owned2Btn: lime outline and glow). NORMAL CHEST holds premium items;
	              none exist yet, so its designer slots stay empty and locked: "Chests" soon (the user's choice).
	              The picker shows only the slot's owned items, headed by the slot's name.
	  StatsCard   name, the exists chip, Damage Per Second / Damage / Head Damage / Fire Rate / Ammo / Fire Mode
	              (WeaponStats), the Spread Per Shot chart (a bar and number per shot), and EquipBtn: EQUIPPED /
	              EQUIP / BUY <price> -> CONFIRM <price>? -> BUYING... / NEED <price> / LEVEL n / SOON
	              (2026-10-08, weapon showroom: the card's fill lives in the shared LobbyController.StatsCard, which
	              the showroom's showcase HUD uses too; this card is filled exactly as before)
	  Render      the big spinnable 3D preview of the selected item takes the designer picture's place
	  Categories  SKINS cycles the selected item's skins (only the default exists today: "soon"); FAVORITE,
	              CONTRACTS, CHARMS and KILL FX are "soon"
	  Currency    the profile's coins (counting up / down while shown), gems 0 (the game has none yet); the +
	              buttons are "soon"
	  BackBtn     back
	The whole content moves below Roblox's top bar (the tabs and coins sit under it in Figma). The controller
	owns the data and the requests (actions.Equip / actions.Buy); this binder keeps the open tab and the
	selected item / skin. Runtime additions (copied slots and badges, the preview, the notice) are marked
	LobbyRuntime and live only in the PlayerGui clone.
]]

local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Common)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ProfileAdapter = require(script.Parent.Parent.ProfileAdapter)
local ShopModel = require(script.Parent.Parent.ShopModel)
local StatsCard = require(script.Parent.Parent.StatsCard)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)
local WeaponStats = require(script.Parent.Parent.WeaponStats)

type LobbyData = ProfileAdapter.LobbyData
type Loadout = LoadoutRules.Loadout
type Entry = ShopModel.Entry
type Category = ShopModel.Category
type Group = ShopModel.Group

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

-- An outline's colour, transparency and 1080p width (UIStroke BaseThickness).
type StrokeLook = { Color: Color3, Transparency: number, Base: number? }

-- A tab face's look, read from the screen as authored.
type TabLook = {
	Gradient: ColorSequence?,
	GradientAlpha: NumberSequence?,
	Outline: StrokeLook?,
	DropColor: Color3?,
	DropAlpha: number?,
	Glow: number, -- the glow's transparency (1: none)
	Shine: number?,
	Dots: { [string]: number },
	Splatter: boolean,
}

type SlotView = {
	Button: GuiButton,
	Group: Group,
	Render: GuiObject?, -- the designer's (tilted) Render frame: the weapon's 3D render goes in it
	Check: GuiObject?, -- the equipped badge
	Lock: GuiObject?, -- the not-owned badge
	Glow: any?, -- UIShadow: the selected look's glow
	Stroke: UIStroke?, -- the slot's outline
	Rest: StrokeLook?, -- the outline when not selected
	Entry: Entry?,
	Soon: boolean, -- an empty NORMAL CHEST slot
	Selected: boolean,
}

-- The weapon list's measures in Content units (fractions of its width / height), read from the screen.
type ListMeasures = {
	Top: number,
	Header: number,
	Gap: number,
	SlotW: number,
	SlotH: number,
	PitchX: number,
	PitchY: number,
}

type Counter = { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection }

local WeaponShopScreen = {}

WeaponShopScreen.Design = "Group364"
WeaponShopScreen.Groups = table.freeze({ "Owned", "ForSale", "Premium" } :: { Group })
-- each group's designer frames: its header and the frame holding its slots (NORMAL CHEST holds premium items)
WeaponShopScreen.Headers = table.freeze({ Owned = "OwnedHeader", ForSale = "ForSaleHeader", Premium = "NormalChestHeader" } :: { [string]: string })
WeaponShopScreen.Holders = table.freeze({ Owned = "Owned", ForSale = "ForSale", Premium = "NormalChest" } :: { [string]: string })
local SOON_BUTTONS: { [string]: string } = {
	FavoriteBtn = "Favorites",
	ContractsBtn = "Contracts",
	CharmsBtn = "Charms",
	KillFxBtn = "Kill effects",
}
WeaponShopScreen.SoonButtons = table.freeze(SOON_BUTTONS)
WeaponShopScreen.SoonCurrency = table.freeze({ Gems = "Gems", Coins = "Buying coins" } :: { [string]: string })
WeaponShopScreen.SoonChests = "Chests" -- the NORMAL CHEST slots while no premium item exists
-- a "soon" tab's notice name (SMGS today)
WeaponShopScreen.SoonTabs = table.freeze({ Rifles = "Rifles", SMGs = "SMGs", Shotguns = "Shotguns", Snipers = "Snipers", Misc = "Misc" } :: { [string]: string })
-- the big preview: centred on the designer's Render and larger than it (the 3D weapon turns any way)
WeaponShopScreen.PreviewScale = table.freeze({ Width = 1.5, Height = 1.23 })

local FOR_SALE_DIM = 0.25 -- a for-sale weapon's render, as designed (75 % opacity)
local GREY = 0.5 -- a "soon" tab's art and text, towards black
local COUNT_TIME = 0.6 -- seconds a changed coin count takes to count up / down
local DOTS = { "Bubble", "Bubble2", "Gloss", "GlossDot" } -- a tab face's highlights
local BLACK = Color3.new(0, 0, 0)

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function buttonChild(parent: Instance?, name: string): GuiButton?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiButton") then found else nil
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

-- The UIShadows of a frame, bottom one first (Roblox draws the lower ZIndex under the higher one).
local function shadowsOf(target: Instance?): { any }
	local list: { any } = {}
	if target == nil then
		return list
	end
	for _, child in target:GetChildren() do
		if child.ClassName == "UIShadow" then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a: any, b: any): boolean
		return a.ZIndex < b.ZIndex
	end)
	return list
end

local function strokeOf(holder: Instance?): UIStroke?
	return if holder ~= nil then holder:FindFirstChildOfClass("UIStroke") else nil
end

local function strokeLook(stroke: UIStroke?): StrokeLook?
	if stroke == nil then
		return nil
	end
	local base = stroke:GetAttribute("BaseThickness")
	return { Color = stroke.Color, Transparency = stroke.Transparency, Base = if type(base) == "number" then base else nil }
end

local function applyStroke(stroke: UIStroke?, look: StrokeLook?)
	if stroke == nil or look == nil then
		return
	end
	stroke.Color = look.Color
	stroke.Transparency = look.Transparency
	local newBase = look.Base
	if newBase ~= nil then
		-- keep the screen's scale (UiScale writes Thickness = BaseThickness x factor)
		local base = stroke:GetAttribute("BaseThickness")
		local ratio = if type(base) == "number" and base > 0 then stroke.Thickness / base else 1
		stroke:SetAttribute("BaseThickness", newBase)
		stroke.Thickness = newBase * ratio
	end
end

local function tabLook(face: Instance?): TabLook
	local look: TabLook = { Glow = 1, Dots = {}, Splatter = false }
	if face == nil then
		return look
	end
	local gradient = face:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil then
		look.Gradient = gradient.Color
		look.GradientAlpha = gradient.Transparency
	end
	look.Outline = strokeLook(strokeOf(face:FindFirstChild("Outline")))
	local shadows = shadowsOf(face)
	if shadows[1] ~= nil then
		look.DropColor = shadows[1].Color
		look.DropAlpha = shadows[1].Transparency
	end
	if #shadows >= 2 then
		look.Glow = shadows[#shadows].Transparency
	end
	local shine = face:FindFirstChild("Shine")
	if shine ~= nil and shine:IsA("ImageLabel") then
		look.Shine = shine.ImageTransparency
	end
	for _, name in DOTS do
		local dot = guiChild(face, name)
		if dot ~= nil then
			look.Dots[name] = dot.BackgroundTransparency
		end
	end
	local splatter = guiChild(face, "Splatter")
	look.Splatter = splatter ~= nil and splatter.Visible
	return look
end

local function applyTabLook(face: Instance?, look: TabLook)
	if face == nil then
		return
	end
	local gradient = face:FindFirstChildOfClass("UIGradient")
	if gradient ~= nil and look.Gradient ~= nil and look.GradientAlpha ~= nil then
		gradient.Color = look.Gradient
		gradient.Transparency = look.GradientAlpha
	end
	applyStroke(strokeOf(face:FindFirstChild("Outline")), look.Outline)
	local drop: any = face:FindFirstChild("Drop")
	if drop ~= nil and look.DropColor ~= nil and look.DropAlpha ~= nil then
		drop.Color = look.DropColor
		drop.Transparency = look.DropAlpha
	end
	local glow: any = face:FindFirstChild("Glow")
	if glow ~= nil then
		glow.Transparency = look.Glow
	end
	local shine = face:FindFirstChild("Shine")
	if shine ~= nil and shine:IsA("ImageLabel") and look.Shine ~= nil then
		shine.ImageTransparency = look.Shine
	end
	for name, alpha in look.Dots do
		local dot = guiChild(face, name)
		if dot ~= nil then
			dot.BackgroundTransparency = alpha
		end
	end
	local splatter = guiChild(face, "Splatter")
	if splatter ~= nil then
		splatter.Visible = look.Splatter
	end
end

-- A "soon" tab: its art and text go grey (it stays clickable for its notice).
local function greyOut(target: Instance)
	for _, item in target:GetDescendants() do
		if item:IsA("ImageLabel") or item:IsA("ImageButton") then
			item.ImageColor3 = item.ImageColor3:Lerp(BLACK, GREY)
		elseif item:IsA("TextLabel") then
			item.TextColor3 = item.TextColor3:Lerp(BLACK, GREY)
		end
	end
end

-- Resizes a designer label's box for `text` the way its authored text fills it (centre and height kept);
-- returns the new width (of its parent), at most `maxWidth` (shared with the stats card: StatsCard).
type TextFit = StatsCard.TextFit

local textFit = StatsCard.textFit
local fitWidth = StatsCard.fitWidth

-- The weapon list's measures from the designer's OWNED header and slots and its FOR SALE grid.
local function listMeasures(content: Instance?): ListMeasures
	-- the design (Content 344 x 700): header 31 high from 12.5, 20.5 gaps, 100 px slots every 118 px
	local m: ListMeasures = { Top = 12.5 / 700, Header = 31 / 700, Gap = 20.5 / 700, SlotW = 100 / 344, SlotH = 100 / 700, PitchX = 118 / 344, PitchY = 118 / 700 }
	local header = guiChild(content, "OwnedHeader")
	local owned = guiChild(content, "Owned")
	if header ~= nil and owned ~= nil then
		m.Top = header.Position.Y.Scale - header.Size.Y.Scale / 2
		m.Header = header.Size.Y.Scale
		m.Gap = math.max(0, (owned.Position.Y.Scale - owned.Size.Y.Scale / 2) - (m.Top + m.Header))
	end
	local grid = guiChild(content, "ForSale")
	local first, second, below = guiChild(grid, "ForSale1Btn"), guiChild(grid, "ForSale2Btn"), guiChild(grid, "ForSale4Btn")
	if grid ~= nil and first ~= nil then
		m.SlotW = first.Size.X.Scale * grid.Size.X.Scale
		m.SlotH = first.Size.Y.Scale * grid.Size.Y.Scale
		if second ~= nil then
			m.PitchX = (second.Position.X.Scale - first.Position.X.Scale) * grid.Size.X.Scale
		end
		if below ~= nil then
			m.PitchY = (below.Position.Y.Scale - first.Position.Y.Scale) * grid.Size.Y.Scale
		end
	end
	return m
end

function WeaponShopScreen.new(gui: ScreenGui, ctx: Context, actions: Actions): Binder
	local connections: { any } = {}
	local screen = gui:FindFirstChild("Screen")
	local tabsFrame = Common.find(gui, "Screen.Tabs")
	local content = Common.find(gui, "Screen.WeaponList.Content")
	local card = Common.find(gui, "Screen.StatsCard.Panel")
	local render = guiChild(screen, "Render")
	local view: View? = nil
	local tab: Category = ShopModel.Categories[1]
	local selectedItem: string? = nil
	local selectedSkin: string = LoadoutRules.DefaultSkin
	local self = {} :: Binder
	self.Gui = gui

	local function on(target: GuiButton?, callback: () -> (), options: UiFx.ButtonOptions?)
		if target ~= nil then
			local handle = UiFx.Button(target, options)
			table.insert(connections, handle.Activated:Connect(callback))
		end
	end
	local function soon(target: GuiButton?, what: string)
		if target == nil then
			return
		end
		local pressed: GuiButton = target
		pressed.Selectable = false -- gamepad stops stay on the shop's own buttons
		on(pressed, function()
			actions.Soon(pressed, what)
		end)
	end

	-- Weapon list ------------------------------------------------------------------------------------
	local headers: { [Group]: GuiObject } = {}
	local headerText: { [Group]: string } = {}
	local headerFits: { [Group]: { Label: TextFit?, Gap: number } } = {}
	local holders: { [Group]: GuiObject } = {}
	local pools: { [Group]: { SlotView } } = { Owned = {}, ForSale = {}, Premium = {} }
	local prototypes: { [Group]: GuiButton } = {}
	local measures = listMeasures(content)
	local selectedStroke: StrokeLook? = nil
	local glowAlpha = 1
	local chestSlots = 0 -- the designer's NORMAL CHEST slots ("soon" while no premium item exists)

	-- the designer's slots of a group, by their number
	local function designerSlots(group: Group): { GuiButton }
		local list: { { Button: GuiButton, Number: number } } = {}
		local holder = holders[group]
		local prefix = WeaponShopScreen.Holders[group]
		if holder ~= nil then
			for _, child in holder:GetChildren() do
				local number = string.match(child.Name, "^" .. prefix .. "(%d+)Btn$")
				if number ~= nil and child:IsA("GuiButton") then
					table.insert(list, { Button = child, Number = tonumber(number) or 0 })
				end
			end
		end
		table.sort(list, function(a, b): boolean
			return a.Number < b.Number
		end)
		local buttons: { GuiButton } = {}
		for _, item in list do
			table.insert(buttons, item.Button)
		end
		return buttons
	end

	for _, group in WeaponShopScreen.Groups do
		local header = guiChild(content, WeaponShopScreen.Headers[group])
		local holder = guiChild(content, WeaponShopScreen.Holders[group])
		if header ~= nil then
			headers[group] = header
			local label = guiChild(header, "Label")
			headerText[group] = Common.labelText(label) or ""
			local gap = 0.03
			local left = guiChild(header, "LineLeft")
			if label ~= nil and left ~= nil then
				gap = math.max(0, (label.Position.X.Scale - label.Size.X.Scale / 2) - (left.Position.X.Scale + left.Size.X.Scale / 2))
			end
			headerFits[group] = { Label = textFit(label), Gap = gap }
		end
		if holder ~= nil then
			holders[group] = holder
		end
	end

	-- The designer's selected slot (the one with a glow: Owned2Btn) lends its look and badges; every slot gets
	-- a Render frame, a check and a lock badge and a glow (copies marked LobbyRuntime), the designer's
	-- placeholder pictures go.
	local donors: { Render: Instance?, Check: Instance?, Lock: Instance?, Glow: any?, Selected: GuiButton? } = {}
	local designer: { [Group]: { GuiButton } } = {}
	for _, group in WeaponShopScreen.Groups do
		designer[group] = designerSlots(group)
		for _, button in designer[group] do
			donors.Render = donors.Render or button:FindFirstChild("Render")
			donors.Check = donors.Check or button:FindFirstChild("Check")
			donors.Lock = donors.Lock or button:FindFirstChild("Lock")
			local shadows = shadowsOf(button)
			if donors.Selected == nil and #shadows >= 2 then
				donors.Selected = button
				donors.Glow = shadows[#shadows]
			end
		end
	end
	chestSlots = #designer.Premium
	if donors.Glow ~= nil then
		glowAlpha = donors.Glow.Transparency
	end
	if donors.Selected ~= nil then
		selectedStroke = strokeLook(strokeOf(donors.Selected:FindFirstChild("Outline")))
	end
	-- each group's outline at rest: its first slot that is not the selected one
	local rests: { [Group]: StrokeLook? } = {}
	for _, group in WeaponShopScreen.Groups do
		for _, button in designer[group] do
			if button ~= donors.Selected then
				rests[group] = strokeLook(strokeOf(button:FindFirstChild("Outline")))
				break
			end
		end
		rests[group] = rests[group] or rests.Owned
	end

	local function ensure(button: GuiButton, name: string, donor: Instance?): GuiObject?
		local found = guiChild(button, name)
		if found ~= nil then
			return found
		end
		if donor == nil then
			return nil
		end
		local copy = donor:Clone()
		mark(copy)
		copy.Parent = button
		return if copy:IsA("GuiObject") then copy else nil
	end

	local function prepare(button: GuiButton)
		local placeholder = guiChild(button, "Icon") -- the designer's stand-in art (a dice)
		if placeholder ~= nil then
			placeholder.Visible = false
		end
		local frame = ensure(button, "Render", donors.Render)
		if frame ~= nil and frame:IsA("ImageLabel") then
			frame.Image = "" -- the designer's picture: the weapon's 3D render replaces it
			frame.ImageTransparency = 0
		end
		ensure(button, "Check", donors.Check)
		ensure(button, "Lock", donors.Lock)
		local shadows = shadowsOf(button)
		if #shadows >= 2 then
			shadows[#shadows].Name = "Glow"
		elseif donors.Glow ~= nil then
			local glow = donors.Glow:Clone()
			glow.Name = "Glow"
			glow.Transparency = 1
			mark(glow)
			glow.Parent = button
		end
	end

	-- prototypes (detached, prepared, at rest) for the slots a group needs beyond the designer's
	for _, group in WeaponShopScreen.Groups do
		local source = designer[group][1]
		if source ~= nil then
			if source == donors.Selected then
				source = designer[group][2] or source
			end
			local prototype = source:Clone()
			prepare(prototype)
			local glow: any = prototype:FindFirstChild("Glow")
			if glow ~= nil then
				glow.Transparency = 1
			end
			applyStroke(strokeOf(prototype:FindFirstChild("Outline")), rests[group])
			prototypes[group] = prototype
		end
	end

	local function setSelected(slot: SlotView, on: boolean)
		slot.Selected = on
		applyStroke(slot.Stroke, if on then selectedStroke else slot.Rest)
		if slot.Glow ~= nil then
			slot.Glow.Transparency = if on then glowAlpha else 1
		end
	end

	local function addSlot(group: Group, button: GuiButton): SlotView
		local slot: SlotView = {
			Button = button,
			Group = group,
			Render = guiChild(button, "Render"),
			Check = guiChild(button, "Check"),
			Lock = guiChild(button, "Lock"),
			Glow = button:FindFirstChild("Glow"),
			Stroke = strokeOf(button:FindFirstChild("Outline")),
			Rest = rests[group],
			Entry = nil,
			Soon = false,
			Selected = false,
		}
		table.insert(pools[group], slot)
		on(button, function()
			local entry = slot.Entry
			if entry ~= nil then
				self:Select(entry.ItemId, entry.SkinId)
			elseif slot.Soon then
				actions.Soon(button, WeaponShopScreen.SoonChests)
			end
		end)
		return slot
	end

	for _, group in WeaponShopScreen.Groups do
		for _, button in designer[group] do
			prepare(button)
			addSlot(group, button)
		end
	end

	-- The group's slot `index` (copies of its prototype past the designer's).
	local function slotFor(group: Group, index: number): SlotView?
		local pool = pools[group]
		while #pool < index do
			local prototype = prototypes[group]
			local holder = holders[group]
			if prototype == nil or holder == nil then
				return nil
			end
			local button = prototype:Clone()
			button.Name = WeaponShopScreen.Holders[group] .. (#pool + 1) .. "Btn"
			mark(button)
			button.Parent = holder
			addSlot(group, button)
		end
		return pool[index]
	end

	-- Lays the groups out: each under its header, rows of RowSize slots centred; shrinks everything evenly if
	-- the list would run past the bottom.
	local function layoutList(counts: { [Group]: number })
		local m = measures
		local perRow = ShopModel.RowSize
		local function stack(k: number, apply: boolean): number
			local y = m.Top
			local bottom = m.Top
			for _, group in WeaponShopScreen.Groups do
				local count = counts[group] or 0
				local header = headers[group]
				local holder = holders[group]
				local shown = count > 0
				if apply then
					if header ~= nil then
						header.Visible = shown
					end
					if holder ~= nil then
						holder.Visible = shown
					end
				end
				if not shown then
					continue
				end
				local headerH = m.Header * k
				if apply and header ~= nil then
					header.Position = UDim2.new(header.Position.X.Scale, header.Position.X.Offset, y + headerH / 2, 0)
					header.Size = UDim2.new(header.Size.X.Scale, header.Size.X.Offset, headerH, 0)
				end
				y += headerH + m.Gap * k
				local cols = math.min(count, perRow)
				local rows = math.ceil(count / perRow)
				local slotW, slotH = m.SlotW * k, m.SlotH * k
				local pitchX, pitchY = m.PitchX * k, m.PitchY * k
				local width = slotW + (cols - 1) * pitchX
				local height = slotH + (rows - 1) * pitchY
				if apply and holder ~= nil then
					holder.Position = UDim2.new(holder.Position.X.Scale, holder.Position.X.Offset, y + height / 2, 0)
					holder.Size = UDim2.new(width, 0, height, 0)
					for index = 1, count do
						local slot = slotFor(group, index)
						if slot == nil then
							break
						end
						local row = (index - 1) // perRow
						local col = (index - 1) % perRow
						local inRow = math.min(perRow, count - row * perRow)
						local rowWidth = slotW + (inRow - 1) * pitchX
						local x = (width - rowWidth) / 2 + slotW / 2 + col * pitchX
						local cy = slotH / 2 + row * pitchY
						slot.Button.Position = UDim2.fromScale(x / width, cy / height)
						slot.Button.Size = UDim2.fromScale(slotW / width, slotH / height)
					end
				end
				bottom = y + height
				y = bottom + m.Gap * k
			end
			return bottom
		end
		local bottom = stack(1, false)
		local k = if bottom > 1 then math.max(0.2, (1 - m.Top) / (bottom - m.Top)) else 1
		stack(k, true)
	end

	-- A header's text (the picker's OWNED reads the slot's name), its lines following the text's width.
	local function setHeader(group: Group, text: string)
		local header = headers[group]
		local fits = headerFits[group]
		if header == nil or fits == nil then
			return
		end
		local label = guiChild(header, "Label")
		Common.setLabel(label, text)
		local fit = fits.Label
		if label == nil or fit == nil then
			return
		end
		local width = fitWidth(fit, text, 0.8)
		local centre = label.Position.X.Scale
		local left, right = guiChild(header, "LineLeft"), guiChild(header, "LineRight")
		local leftEnd = math.max(0, centre - width / 2 - fits.Gap)
		local rightStart = math.min(1, centre + width / 2 + fits.Gap)
		if left ~= nil then
			left.Visible = leftEnd > 0.01
			left.Size = UDim2.new(leftEnd, 0, left.Size.Y.Scale, left.Size.Y.Offset)
			left.Position = UDim2.new(leftEnd / 2, 0, left.Position.Y.Scale, left.Position.Y.Offset)
		end
		if right ~= nil then
			right.Visible = 1 - rightStart > 0.01
			right.Size = UDim2.new(1 - rightStart, 0, right.Size.Y.Scale, right.Size.Y.Offset)
			right.Position = UDim2.new((1 + rightStart) / 2, 0, right.Position.Y.Scale, right.Position.Y.Offset)
		end
	end

	-- Tabs -------------------------------------------------------------------------------------------
	local tabButtons: { [Category]: GuiButton } = {}
	local soonTabs: { [Category]: boolean } = {}
	local selectedTabLook: TabLook = { Glow = 1, Dots = {}, Splatter = false }
	local normalTabLook: TabLook = { Glow = 1, Dots = {}, Splatter = false }
	if tabsFrame ~= nil then
		for category, name in ShopModel.TabButtons do
			local target = buttonChild(tabsFrame, name)
			if target ~= nil then
				tabButtons[category] = target
			end
		end
		-- the looks as authored: the tab with a glow is the selected one (SMGS), any other the normal one
		local selectedFace: Instance? = nil
		local normalFace: Instance? = nil
		for _, category in ShopModel.Categories do
			local face = Common.find(tabButtons[category], "Face")
			if face ~= nil then
				if selectedFace == nil and #shadowsOf(face) >= 2 then
					selectedFace = face
				elseif normalFace == nil then
					normalFace = face
				end
			end
		end
		selectedTabLook = tabLook(selectedFace)
		normalTabLook = tabLook(normalFace or selectedFace)
		local glowSource = if selectedFace ~= nil then shadowsOf(selectedFace)[2] else nil
		local splatterSource = guiChild(selectedFace, "Splatter")
		-- every face gets the parts both looks use: a "Drop" shadow, a "Glow" and a splatter
		for _, category in ShopModel.Categories do
			local face = Common.find(tabButtons[category], "Face")
			if face == nil then
				continue
			end
			local shadows = shadowsOf(face)
			if shadows[1] ~= nil then
				shadows[1].Name = "Drop"
			end
			if #shadows >= 2 then
				shadows[#shadows].Name = "Glow"
			elseif glowSource ~= nil then
				local glow = glowSource:Clone()
				glow.Name = "Glow"
				mark(glow)
				glow.Parent = face
			end
			if guiChild(face, "Splatter") == nil and splatterSource ~= nil then
				local splatter = splatterSource:Clone()
				local shine = guiChild(face, "Shine")
				splatter.ZIndex = if shine ~= nil then shine.ZIndex - 1 else splatterSource.ZIndex
				mark(splatter)
				splatter.Parent = face
			end
		end
		for category, target in tabButtons do
			if not ShopModel.offered(category, ctx.Weapons, ctx.SortOrder) then
				-- no item of the game belongs here (SMGS): greyed out, "soon"
				soonTabs[category] = true
				applyTabLook(Common.find(target, "Face"), normalTabLook)
				greyOut(target)
				target.Selectable = false
				on(target, function()
					actions.Soon(target, WeaponShopScreen.SoonTabs[category] or category)
				end)
			else
				on(target, function()
					self:SelectTab(category)
				end)
			end
		end
		local ordered: { GuiObject } = {}
		for _, category in ShopModel.Categories do
			local target: GuiButton? = tabButtons[category]
			if target ~= nil and not soonTabs[category] then
				table.insert(ordered, target)
			end
		end
		UiFx.LinkSelection(ordered, "Horizontal", false)
	end

	-- Stats card (the shared fill: name, chip, rows, chart) ------------------------------------------
	local statsCard = StatsCard.new(card, { Stats = ctx.Stats })
	local equipButton = buttonChild(card, "EquipBtn")

	-- Preview, currency, notice ----------------------------------------------------------------------
	local preview: WeaponPreview.Preview? = nil
	if screen ~= nil then
		local scale = WeaponShopScreen.PreviewScale
		local position = if render ~= nil then render.Position else UDim2.fromScale(0.4955, 0.459)
		local size = if render ~= nil
			then UDim2.fromScale(render.Size.X.Scale * scale.Width, render.Size.Y.Scale * scale.Height)
			else UDim2.fromScale(0.406, 0.592)
		local created = WeaponPreview.new(screen, {
			Name = "LobbyPreview",
			Position = position,
			Size = size,
			ZIndex = if render ~= nil then render.ZIndex else 3,
			Splat = nil, -- the design has no splat behind the weapon
		})
		local w = gui:GetAttribute("DesignWidth")
		local h = gui:GetAttribute("DesignHeight")
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = (size.X.Scale * (if type(w) == "number" then w else 1920)) / (size.Y.Scale * (if type(h) == "number" then h else 1080))
		aspect.Parent = created.Frame
		preview = created
	end
	if render ~= nil then
		render.Visible = false -- the designer's picture: the 3D preview takes its place
	end
	self.Preview = preview

	local counters: { [string]: Instance } = {}
	local currency = Common.find(gui, "Screen.Currency")
	for name, what in WeaponShopScreen.SoonCurrency do
		local row = if currency ~= nil then currency:FindFirstChild(name) else nil
		local counter = if row ~= nil then row:FindFirstChild("Counter") else nil
		if counter ~= nil then
			counters[name] = counter
		end
		soon(buttonChild(row, "AddBtn"), what)
	end

	local notice = if screen ~= nil
		then Common.notice(screen, UDim2.fromScale(if render ~= nil then render.Position.X.Scale else 0.4955, 0.8), UDim2.fromScale(0.42, 0.04))
		else nil

	-- Helpers ----------------------------------------------------------------------------------------
	local function shopContext(): ShopModel.Context?
		local current = view
		if current == nil then
			return nil
		end
		return {
			Mode = current.Mode,
			Slot = current.Slot,
			Weapons = ctx.Weapons,
			Pricing = ctx.Pricing,
			SortOrder = ctx.SortOrder,
		}
	end

	local function grid(): ShopModel.Grid
		local current = view
		local context = shopContext()
		if current == nil or context == nil then
			return { Owned = {}, ForSale = {}, Premium = {} }
		end
		return ShopModel.grid(current.Data, tab, context)
	end

	local function availableTabs(): { Category }
		local current = view
		local context = shopContext()
		if current == nil or context == nil then
			return {}
		end
		return ShopModel.tabs(current.Data, context)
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

	local function paintGrid()
		local current = view
		local g = grid()
		local chosen = selectedEntry()
		local picker = current ~= nil and current.Mode == "Picker"
		local lists: { [Group]: { Entry } } = {
			Owned = g.Owned,
			ForSale = if picker then {} else g.ForSale,
			Premium = if picker then {} else g.Premium,
		}
		local counts: { [Group]: number } = { Owned = #lists.Owned, ForSale = #lists.ForSale, Premium = #lists.Premium }
		local chestSoon = not picker and counts.Premium == 0
		if chestSoon then
			counts.Premium = chestSlots -- empty, locked: "Chests" soon
		end
		layoutList(counts)
		for _, group in WeaponShopScreen.Groups do
			local text = headerText[group] or ""
			if picker and group == "Owned" and current ~= nil and current.Slot ~= nil then
				text = string.upper(current.Slot)
			end
			setHeader(group, text)
			local list = lists[group]
			for index, slot in pools[group] do
				local shown = index <= (counts[group] or 0)
				slot.Button.Visible = shown
				local entry = if shown then list[index] else nil
				slot.Entry = entry
				slot.Soon = shown and entry == nil and group == "Premium" and chestSoon
				slot.Button.Selectable = entry ~= nil
				if slot.Render ~= nil then
					local viewport = WeaponModels.icon(slot.Render, if entry ~= nil then entry.ItemId else nil, if entry ~= nil then entry.SkinId else nil, 0)
					if viewport ~= nil then
						viewport.ImageTransparency = if entry ~= nil and entry.Group == "ForSale" then FOR_SALE_DIM else 0
					end
				end
				local equipped = entry ~= nil and entry.Owned and current ~= nil and ShopModel.isEquipped(entry, current.Loadout, ctx.Weapons)
				if slot.Check ~= nil then
					slot.Check.Visible = equipped
				end
				if slot.Lock ~= nil then
					slot.Lock.Visible = slot.Soon or (entry ~= nil and not entry.Owned)
				end
				setSelected(
					slot,
					entry ~= nil
						and chosen ~= nil
						and entry.ItemId == chosen.ItemId
						and entry.Group == chosen.Group
						and (entry.Group ~= "Premium" or entry.SkinId == chosen.SkinId)
				)
			end
		end
		-- gamepad: the list's rows (left to right), the card button to their right
		local rows: { { GuiObject } } = {}
		for _, group in WeaponShopScreen.Groups do
			local row: { GuiObject } = {}
			for index, slot in pools[group] do
				if slot.Entry ~= nil and slot.Button.Visible then
					table.insert(row, slot.Button)
				end
				if #row > 0 and (index % ShopModel.RowSize == 0) then
					table.insert(rows, row)
					row = {}
				end
			end
			if #row > 0 then
				table.insert(rows, row)
			end
		end
		UiFx.LinkGrid(rows, false)
		if equipButton ~= nil then
			for _, row in rows do
				(row[#row] :: any).NextSelectionRight = equipButton
			end
			(equipButton :: any).NextSelectionLeft = if rows[1] ~= nil then rows[1][1] else nil
		end
	end

	local function paintTabs()
		local available = availableTabs()
		for category, target in tabButtons do
			if soonTabs[category] then
				continue
			end
			applyTabLook(Common.find(target, "Face"), if category == tab then selectedTabLook else normalTabLook)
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
		local itemId = if entry ~= nil then entry.ItemId else nil
		local name = if itemId ~= nil then string.upper(Common.itemName(itemId, ctx.Catalog)) else ""
		local chipText = ""
		if itemId ~= nil and current ~= nil then
			local exists = ProfileAdapter.exists(current.Data, itemId, if entry ~= nil then entry.SkinId else nil)
			local serial = ProfileAdapter.serial(current.Data, itemId, if entry ~= nil then entry.SkinId else nil)
			if exists ~= nil and serial ~= nil then
				chipText = "#" .. tostring(serial) .. " OF " .. ShopModel.formatCount(exists)
			elseif exists ~= nil then
				chipText = ShopModel.formatCount(exists) .. " EXIST"
			else
				-- no exists count in the profile view yet (profile v3): ownership instead
				chipText = if entry ~= nil and entry.Owned then "OWNED" else "FOR SALE"
			end
		end
		statsCard:Paint({ ItemId = itemId, Title = name, Chip = chipText })
		local button = equipButton
		if button ~= nil then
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
			-- EQUIPPED keeps the design's bright look (a click does nothing); other states that can't be
			-- pressed are dimmed
			local equipped = kind == "Equipped"
			UiFx.Button(button, { Sound = if equipped then false else UiFx.Sounds.Confirm })
			local handle = UiFx.Get(button)
			local disabled = not enabled and not equipped
			if handle ~= nil and handle:IsDisabled() ~= disabled then
				handle:SetDisabled(disabled)
			end
		end
		local target = preview
		if target ~= nil then
			target:SetItem(itemId, if entry ~= nil then entry.SkinId else nil)
		end
	end

	-- The coin counters: coins (counting up / down while the screen shows), gems 0 (none in the game yet).
	local shownValues: { [string]: number } = {}
	local counting: { [string]: Counter } = {}
	local function setCurrency(coins: number)
		local values: { [string]: number } = { Coins = coins, Gems = 0 }
		for name, counter in counters do
			local value = math.floor(math.max(0, values[name] or 0) + 0.5)
			local from = shownValues[name]
			if from == value then
				continue
			end
			shownValues[name] = value
			local count = counting[name]
			if count ~= nil and count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
				count.Tween = nil
			end
			if from == nil or not gui.Enabled or UiFx.IsReducedMotion() then
				Common.setLabel(counter, ShopModel.formatCoins(value))
				continue
			end
			if count == nil then
				local number = Instance.new("NumberValue")
				local connection = number.Changed:Connect(function(currentValue: number)
					Common.setLabel(counter, ShopModel.formatCoins(currentValue))
				end)
				count = { Value = number, Tween = nil, Connection = connection }
				counting[name] = count
			end
			local live = count :: Counter
			live.Value.Value = from
			local tween = TweenService:Create(live.Value, TweenInfo.new(COUNT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = value })
			live.Tween = tween
			tween.Completed:Connect(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed then
					Common.setLabel(counter, ShopModel.formatCoins(value))
				end
			end)
			tween:Play()
		end
	end

	local function paint()
		paintTabs()
		paintGrid()
		paintCard()
		local current = view
		if current ~= nil then
			setCurrency(current.Data.Coins)
		end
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

	-- Buttons ----------------------------------------------------------------------------------------
	if equipButton ~= nil then
		on(equipButton, function()
			local entry = selectedEntry()
			local kind = (equipButton :: GuiButton):GetAttribute("Kind")
			if entry == nil then
				return
			end
			if kind == "Equip" then
				actions.Equip(entry.ItemId, entry.SkinId)
			elseif kind == "Buy" or kind == "Confirm" then
				actions.Buy(entry)
			end
		end, { Sound = UiFx.Sounds.Confirm })
	end
	local categories = Common.find(gui, "Screen.Categories")
	if categories ~= nil then
		for name, what in SOON_BUTTONS do
			local target = buttonChild(categories, name)
			if target ~= nil then
				on(target, function()
					actions.Soon(target, what)
				end)
			end
		end
		local skins = buttonChild(categories, "SkinsBtn")
		if skins ~= nil then
			on(skins, function()
				if not self:CycleSkin() then
					actions.Soon(skins, "Skins")
				end
			end)
		end
	end
	on(buttonChild(screen, "BackBtn"), actions.Back, { Sound = UiFx.Sounds.Back })
	-- (Chat 38) clear of Roblox's top bar on every screen: the tabs and the coin rows sit under it in Figma, so
	-- the whole content moves below it
	local fit = Common.fitScreenTopbar(gui, {})
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- API --------------------------------------------------------------------------------------------
	function self.Open(_self: Binder, newView: View)
		view = newView
		selectedItem = nil
		selectedSkin = LoadoutRules.DefaultSkin
		local tabs = availableTabs()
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
		if view == nil or category == tab or table.find(availableTabs(), category) == nil then
			return
		end
		tab = category
		selectedItem = nil
		ensureSelection()
		paint()
	end

	function self.CycleTab(_self: Binder, direction: number)
		if view == nil then
			return
		end
		local nextTab = LoadoutRules.cycle(availableTabs(), tab, direction)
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
		for _, group in WeaponShopScreen.Groups do
			for _, slot in pools[group] do
				if slot.Entry ~= nil and slot.Button.Visible and slot.Selected then
					return slot.Button
				end
			end
		end
		for _, group in WeaponShopScreen.Groups do
			for _, slot in pools[group] do
				if slot.Entry ~= nil and slot.Button.Visible then
					return slot.Button
				end
			end
		end
		return nil
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local current = view
		local slots: { [string]: { string } } = {}
		local checks: { string } = {}
		local locks: { string } = {}
		local shownHeaders: { [string]: string | boolean } = {}
		local selectedSlot: string? = nil
		local chestSoon = 0
		for _, group in WeaponShopScreen.Groups do
			local names: { string } = {}
			for _, slot in pools[group] do
				if not slot.Button.Visible then
					continue
				end
				if slot.Entry ~= nil then
					local entry = slot.Entry :: Entry
					table.insert(names, entry.ItemId .. "/" .. entry.SkinId)
				end
				if slot.Soon then
					chestSoon += 1
				end
				if slot.Check ~= nil and slot.Check.Visible then
					table.insert(checks, slot.Button.Name)
				end
				if slot.Lock ~= nil and slot.Lock.Visible then
					table.insert(locks, slot.Button.Name)
				end
				if slot.Selected then
					selectedSlot = slot.Button.Name
				end
			end
			slots[group] = names
			local header = headers[group]
			shownHeaders[group] = if header ~= nil and header.Visible then (Common.labelText(guiChild(header, "Label")) or "") else false
		end
		local soonList: { string } = {}
		local disabled: { string } = {}
		for _, category in ShopModel.Categories do
			if soonTabs[category] then
				table.insert(soonList, category)
			else
				local target = tabButtons[category]
				local handle = if target ~= nil then UiFx.Get(target) else nil
				if handle ~= nil and handle:IsDisabled() then
					table.insert(disabled, category)
				end
			end
		end
		local currencyText: { [string]: string? } = {}
		for name, counter in counters do
			currencyText[name] = Common.labelText(counter)
		end
		local cardInfo = statsCard:Inspect()
		return {
			Design = WeaponShopScreen.Design,
			Mode = if current ~= nil then current.Mode else nil,
			Slot = if current ~= nil then current.Slot else nil,
			Tab = tab,
			Item = selectedItem,
			Skin = selectedSkin,
			Grid = slots,
			Headers = shownHeaders,
			Selected = selectedSlot,
			Checks = checks,
			Locks = locks,
			ChestSoon = chestSoon,
			SoonTabs = soonList,
			DisabledTabs = disabled,
			Title = cardInfo.Title,
			Chip = cardInfo.Chip,
			Stats = cardInfo.Stats,
			Spread = cardInfo.Spread,
			Button = Common.labelText(Common.find(equipButton, "Face.Title")),
			ButtonKind = if equipButton ~= nil then equipButton:GetAttribute("Kind") else nil,
			Coins = currencyText.Coins,
			Gems = currencyText.Gems,
			Preview = if preview ~= nil then preview:GetState() else nil,
			DesignedRenderHidden = render == nil or not render.Visible,
			Notice = if notice ~= nil then notice.Label.Text else nil,
		}
	end

	function self.Destroy(_self: Binder)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, count in counting do
			if count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
			end
			count.Connection:Disconnect()
			count.Value:Destroy()
		end
		table.clear(counting)
		for _, prototype in prototypes do
			prototype:Destroy()
		end
		statsCard:Destroy()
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
