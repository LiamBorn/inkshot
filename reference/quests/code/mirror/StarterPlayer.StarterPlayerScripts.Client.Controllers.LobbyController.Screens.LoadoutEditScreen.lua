--!strict
--[[
	LoadoutEditScreen binder (designer screen "LoadoutEditScreen": Figma Group 362, the "LOADOUT 2" editor, since
	2026-10-05; Group 332's binder is kept in reference/group362_live/code/LoadoutEditScreen.before.lua):
	  Header.Title            "LOADOUT N"
	  Slots.PrimaryBtn / SecondaryBtn / UtilityBtn   the loadout's Primary / Secondary / Utility cards: WeaponName
	                          (capitals, as designed) + Icon (the item's 3D render; the designer's placeholder
	                          picture is cleared); a click opens the weapon picker of that slot (the shop screen in
	                          picker mode with the owned items); hover / gamepad selection focuses the card
	  Abilities.Ability1Btn   the Special: its name on the button (runtime label); a click cycles the owned specials
	  Abilities.Ability2Btn / Ability3Btn, Passives.Passive1Btn / Passive2Btn, Kill.KillEffectBtn / KillIconBtn,
	  Currency.*.AddBtn       nothing yet (a "soon" wobble)
	  Currency.Gems / Coins   Counter = gems 0 (the game has none) / the profile's coins (SetCurrency; a change
	                          counts up / down while the screen shows)
	  Preview                 the big spinnable preview (WeaponPreview) of the focused card's weapon with its skin
	                          takes the place of the designer's static Render picture
	  Footer.BackBtn          back to the loadouts
	Every change saves at once (the controller sends RequestSaveLoadout). Runtime additions (clone only): the
	special's name, the 3D renders, the preview, the notice line under the preview. Roblox's top bar: the title
	and the coin bars reach under it, so the whole content starts below it (Common.fitScreenTopbar, root mode).
	Gamepad: the cards, the special and BACK form a column; the ability / passive buttons and the kill icon a row;
	the + buttons and the kill buttons a column on the right; selection starts on the focused card (Primary).
]]

local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Common)
local LoadoutRules = require(script.Parent.Parent.LoadoutRules)
local ShopModel = require(script.Parent.Parent.ShopModel)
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
	SetCurrency: (self: Binder, coins: number, gems: number?) -> (),
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	SetInkColor: (self: Binder, color: Color3) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local LoadoutEditScreen = {}

-- the slot cards (Screen.Slots.*) of the loadout slots
LoadoutEditScreen.Cards = table.freeze({ Primary = "PrimaryBtn", Secondary = "SecondaryBtn", Utility = "UtilityBtn" } :: { [string]: string })
LoadoutEditScreen.SpecialButton = "Abilities.Ability1Btn"
-- buttons without a feature yet (paths below Screen) -> the "soon" name
LoadoutEditScreen.SoonButtons = table.freeze({
	["Abilities.Ability2Btn"] = "Abilities",
	["Abilities.Ability3Btn"] = "Abilities",
	["Passives.Passive1Btn"] = "Passive abilities",
	["Passives.Passive2Btn"] = "Passive abilities",
	["Kill.KillEffectBtn"] = "Kill effects",
	["Kill.KillIconBtn"] = "Kill icons",
	["Currency.Gems.AddBtn"] = "Gems",
	["Currency.Coins.AddBtn"] = "Buying coins",
} :: { [string]: string })
LoadoutEditScreen.Currencies = table.freeze({ "Gems", "Coins" })
LoadoutEditScreen.TitleFormat = "LOADOUT %d"
LoadoutEditScreen.IconTilt = -6 -- degrees the card renders lean (barrel slightly up)

local COUNT_TIME = 0.6 -- seconds a changed coin count takes to count up / down

local function button(gui: ScreenGui, path: string): GuiButton?
	local found = Common.find(gui, "Screen." .. path)
	return if found ~= nil and found:IsA("GuiButton") then found else nil
end

function LoadoutEditScreen.new(gui: ScreenGui, actions: Actions): Binder
	local connections: { any } = {}
	local cards: { [string]: GuiButton } = {}
	local focus = "Primary"
	local current: Loadout = LoadoutRules.copy(LoadoutRules.Default)
	local index = 1

	-- the cards: the game draws the item itself (a 3D render in Icon), so the designer's placeholder picture
	-- goes; a turned icon (the design's knife) is set straight in the Primary card's icon box
	for slot, name in LoadoutEditScreen.Cards do
		local card = button(gui, "Slots." .. name)
		if card ~= nil then
			cards[slot] = card
		end
	end
	local primaryIcon = if cards.Primary ~= nil then cards.Primary:FindFirstChild("Icon") else nil
	for _, card in cards do
		local icon = card:FindFirstChild("Icon")
		if icon ~= nil and icon:IsA("ImageLabel") then
			icon.Image = ""
		end
		if icon ~= nil and icon:IsA("GuiObject") and icon.Rotation ~= 0 then
			icon.Rotation = 0
			if primaryIcon ~= nil and primaryIcon:IsA("GuiObject") then
				icon.Position = primaryIcon.Position
				icon.Size = primaryIcon.Size
			end
		end
	end

	-- the Special: its name on the first ability button
	local specialButton = button(gui, LoadoutEditScreen.SpecialButton)
	local specialLabel: TextLabel? = nil
	if specialButton ~= nil then
		specialLabel = Common.label(specialButton, {
			Name = "SpecialName",
			Text = "",
			Position = UDim2.fromScale(0.5, 0.84),
			Size = UDim2.fromScale(0.94, 0.22),
			ZIndex = 8,
			Stroke = 2.5,
		})
	end

	-- the preview: the live 3D weapon replaces the designer's static picture
	local previewArea = Common.find(gui, "Screen.Preview")
	local designedRender = if previewArea ~= nil then previewArea:FindFirstChild("Render") else nil
	if designedRender ~= nil and designedRender:IsA("GuiObject") then
		designedRender.Visible = false
	end
	local preview: WeaponPreview.Preview? = nil
	if previewArea ~= nil then
		preview = WeaponPreview.new(previewArea, {
			Name = "LobbyPreview",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Splat = nil, -- the design has no splat behind the weapon
		})
	end
	local notice = if previewArea ~= nil
		then Common.notice(previewArea, UDim2.fromScale(0.5, 1.065), UDim2.fromScale(0.96, 0.07))
		else nil

	-- the currency counters
	local counters: { [string]: Instance } = {}
	for _, name in LoadoutEditScreen.Currencies do
		local counter = Common.find(gui, "Screen.Currency." .. name .. ".Counter")
		if counter ~= nil then
			counters[name] = counter
		end
	end

	local self = {} :: Binder
	self.Gui = gui
	self.Preview = preview

	local function showPreview()
		local target = preview
		if target ~= nil then
			target:SetItem(LoadoutRules.itemIn(current, focus), LoadoutRules.skinIn(current, focus))
		end
	end

	function self.SetFocus(_self: Binder, slot: string)
		if (cards[slot] :: GuiButton?) == nil then
			return
		end
		focus = slot
		showPreview()
	end

	function self.GetFocus(_self: Binder): string
		return focus
	end

	for slot, card in cards do
		local handle = UiFx.Button(card)
		table.insert(connections, handle.StateChanged:Connect(function(visual: string)
			if visual == "Hot" then
				self:SetFocus(slot)
			end
		end))
		table.insert(connections, handle.Activated:Connect(function()
			self:SetFocus(slot)
			actions.Pick(slot)
		end))
	end
	if specialButton ~= nil then
		local handle = UiFx.Button(specialButton)
		table.insert(connections, handle.Activated:Connect(function()
			actions.CycleSpecial()
		end))
	end
	local soonCount = 0
	for path, what in LoadoutEditScreen.SoonButtons do
		local target = button(gui, path)
		if target ~= nil then
			soonCount += 1
			local handle = UiFx.Button(target)
			table.insert(connections, handle.Activated:Connect(function()
				actions.Soon(target, what)
			end))
		end
	end
	local back = button(gui, "Footer.BackBtn")
	if back ~= nil then
		local handle = UiFx.Button(back, { Sound = UiFx.Sounds.Back })
		table.insert(connections, handle.Activated:Connect(actions.Back))
	end
	-- (Chat 38) clear of Roblox's top bar on every screen: the title and the coin bars reach under it, so the
	-- whole content starts below it (no element moves on its own, which would put the title on the cards)
	local fit = Common.fitScreenTopbar(gui, {})
	if fit ~= nil then
		table.insert(connections, fit)
	end

	-- gamepad
	local column: { GuiObject } = {}
	for _, slot in LoadoutRules.Slots do
		local card: GuiButton? = cards[slot]
		if card ~= nil then
			table.insert(column, card)
		end
	end
	local function add(list: { GuiObject }, target: GuiObject?)
		if target ~= nil then
			table.insert(list, target)
		end
	end
	add(column, specialButton)
	add(column, back)
	UiFx.LinkSelection(column, "Vertical", false)
	local row: { GuiObject } = {}
	add(row, specialButton)
	for _, path in { "Abilities.Ability2Btn", "Abilities.Ability3Btn", "Passives.Passive1Btn", "Passives.Passive2Btn", "Kill.KillIconBtn" } do
		add(row, button(gui, path))
	end
	UiFx.LinkSelection(row, "Horizontal", false)
	local right: { GuiObject } = {}
	for _, path in { "Currency.Gems.AddBtn", "Currency.Coins.AddBtn", "Kill.KillEffectBtn", "Kill.KillIconBtn" } do
		add(right, button(gui, path))
	end
	UiFx.LinkSelection(right, "Vertical", false)
	local firstPassive = button(gui, "Passives.Passive1Btn")
	if back ~= nil and firstPassive ~= nil then
		(back :: any).NextSelectionRight = firstPassive
	end

	function self.Refresh(_self: Binder, newIndex: number, loadout: Loadout, catalog: { [string]: any }?)
		index = newIndex
		current = LoadoutRules.copy(loadout)
		Common.setLabel(Common.find(gui, "Screen.Header.Title"), string.format(LoadoutEditScreen.TitleFormat, newIndex))
		for _, slot in LoadoutRules.Slots do
			local card: GuiButton? = cards[slot]
			if card ~= nil then
				local itemId = LoadoutRules.itemIn(loadout, slot)
				local skin = LoadoutRules.skinIn(loadout, slot)
				local name = string.upper(Common.itemName(itemId, catalog))
				if skin ~= LoadoutRules.DefaultSkin then
					name ..= "  (" .. string.upper(Common.skinName(skin)) .. ")"
				end
				Common.setLabel(card:FindFirstChild("WeaponName"), name)
				local icon = card:FindFirstChild("Icon")
				if icon ~= nil and icon:IsA("GuiObject") then
					WeaponModels.icon(icon, itemId, skin, LoadoutEditScreen.IconTilt)
				end
			end
		end
		if specialLabel ~= nil then
			specialLabel.Text = string.upper(Common.itemName(loadout.Special, catalog))
		end
		showPreview()
	end

	-- The coin counters: coins, and gems (none in the game yet: 0). A change while the screen shows counts up /
	-- down; the first value and changes while it is hidden are written at once.
	local shownValues: { [string]: number } = {}
	local counting: { [string]: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection } } = {}
	function self.SetCurrency(_self: Binder, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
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
			local live = count :: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection }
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
		local focused: GuiButton? = cards[focus]
		return focused or cards.Primary
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local names: { [string]: string? } = {}
		for _, slot in LoadoutRules.Slots do
			local card: GuiButton? = cards[slot]
			names[slot] = if card ~= nil then Common.labelText(card:FindFirstChild("WeaponName")) else nil
		end
		local money: { [string]: string? } = {}
		for name, counter in counters do
			money[name] = Common.labelText(counter)
		end
		return {
			Index = index,
			Title = Common.labelText(Common.find(gui, "Screen.Header.Title")),
			Focus = focus,
			Names = names,
			Special = if specialLabel ~= nil then specialLabel.Text else nil,
			Preview = if preview ~= nil then preview:GetState() else nil,
			DesignedRenderHidden = designedRender == nil or (designedRender:IsA("GuiObject") and not designedRender.Visible),
			Currency = money,
			SoonButtons = soonCount,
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
