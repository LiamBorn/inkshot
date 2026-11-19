--!strict
--[[
	GunPreviewScreen binder — the showcase HUD on screen the whole time the weapon showroom is open (designer
	screen "GunPreviewScreen", Figma "Splatoon UI" > Gameplay HUD > GunPreview 591:646 + Owned2Btn 592:882; weapon
	showroom, user request 2026-10-08; PLAN §§6, 8, decisions S16-S18). It talks to the room through actions; the
	controller forwards them to LobbyController.Showroom and its Changed state back here (SetState).

	Parts (Screen):
	  StatsCard.Panel   the shared StatsCard fill (the shop's: six rows + the Spread Per Shot chart) plus the S16 header:
	                    Title = the skin's name in its rarity colour; Rarity { Star1-5 > Glyph, Gap, Tier } = the
	                    tier's stars and name; Weapon = the weapon's name beside KillsChip (your kills with this weapon,
	                    any skin, all time: the profile's WeaponKills, S18; hidden while the profile has none);
	                    Description = the weapon's one-line tip (UIController.Catalog; hidden without one)
	  Offer             GiftBtn + PriceBtn (StoreButtons, binder.Buttons), ViewBtn (the view tile: SHOULDER / FRONT
	                    / ITEM ONLY, a press cycles the room's view, S17), Item1Btn, Item2Btn... (one tile per bundle
	                    item showing its gun; the selected one wears Item1Btn's look: lime outline, glow, check;
	                    the others Item2Btn's; tiles past the second are copies)
	  BackBtn           leaves the room (the controller closes it: TV-off, back to the card)
	  Touch             FIRE (hold) / RELOAD / INSPECT, on touch devices only
	Tweens (§6): opening (the stats card slides in from the right, BACK rises from the bottom left, gift / price /
	tiles rise in 0.05 s apart; rows fade in, numbers count up, bars grow; the stars stagger in from white to the
	rarity colour), switching items (the new tile's check pops 1.4 -> 1, the numbers and bars tween to the new
	weapon's), hover (tiles 1.05, buttons sink into their hard shadows on press, BACK squashes 0.9), leaving (all
	slides back out, 0.2 s), idle (the slime card bobs).
	Gamepad: the room's own keys drive it (RB / LB items, Y inspect, X reload, D-pad up view, B back; stream D binds
	them at 3090 and sinks them), so none of the HUD's buttons takes the gamepad selection (D-pad up could never move
	it); gamepad players buy and gift from the bundle card. The gift picker, when open, keeps its own selection.
	Touch FIRE: held while a finger (or the mouse) is down on it; released on its end, its cancel, InputEnded,
	MouseButton1Up, SelectionLost, a device change and the outro, so the gun never keeps firing.
	Pure helpers for specs: GunPreviewScreen.titles, .killsText, .ViewNames, .tileX, .Parts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local Common = require(script.Parent.Parent.Common)
local ShopModel = require(script.Parent.Parent.ShopModel)
local StatsCard = require(script.Parent.Parent.StatsCard)
local StoreButtons = require(script.Parent.Parent.StoreButtons)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponModels = require(script.Parent.Parent.WeaponModels)
local WeaponStats = require(script.Parent.Parent.WeaponStats)

type Bundle = BundleCatalog.Bundle

export type Context = {
	Stats: WeaponStats.Configs,
	Catalog: { [string]: any }?, -- ItemCatalog.Items (weapon names)
	Skins: { [string]: any }?, -- ItemCatalog.Skins (skin DisplayName, Rarity)
	WeaponInfo: ((itemId: string) -> any)?, -- UIController.Catalog.weapon (Description, Difficulty)
}

export type Actions = {
	SetItem: (index: number) -> (),
	CycleView: () -> (),
	Back: () -> (),
	Fire: (on: boolean) -> (),
	Reload: () -> (),
	Inspect: () -> (),
	Buy: () -> boolean,
	Gift: () -> (),
}

export type View = {
	Bundle: Bundle,
	Index: number,
	View: string?,
	Kills: { [string]: number }?, -- WeaponKills (nil: the profile has none yet)
}

export type RoomState = { Index: number?, View: string?, Open: boolean? }

export type Binder = {
	Gui: ScreenGui,
	Buttons: StoreButtons.Handle,
	Open: (self: Binder, view: View) -> (),
	SetState: (self: Binder, state: RoomState) -> (),
	SetKills: (self: Binder, kills: { [string]: number }?) -> (),
	SetDevice: (self: Binder, device: string) -> (),
	PlayIntro: (self: Binder) -> (),
	PlayOutro: (self: Binder) -> (),
	Celebrate: (self: Binder) -> (),
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

type Look = {
	Thickness: number?, -- the tile's own outline (BaseThickness)
	Corner: UDim?,
	Gradient: ColorSequence?,
	OutlineColor: Color3?,
	OutlineAlpha: number?,
	OutlineBase: number?,
	Glow: number, -- the glow UIShadow's transparency (1 = none)
	Render: number, -- the gun picture's transparency
}

type Slot = {
	Button: GuiButton,
	Render: GuiObject?,
	Check: GuiObject?,
	Glow: any?,
	Index: number,
}

type Anim = { Delay: number, Duration: number, Elapsed: number, Apply: (alpha: number) -> () }

local GunPreviewScreen = {}

GunPreviewScreen.Design = "GunPreview"
GunPreviewScreen.ViewNames = table.freeze({ Shoulder = "SHOULDER", Front = "FRONT", Item = "ITEM ONLY" } :: { [string]: string })
GunPreviewScreen.Parts = table.freeze({
	"Screen.StatsCard.Panel",
	"Screen.StatsCard.Panel.Title",
	"Screen.StatsCard.Panel.KillsChip",
	"Screen.StatsCard.Panel.Rarity.Star1.Glyph",
	"Screen.StatsCard.Panel.Rarity.Star5.Glyph",
	"Screen.StatsCard.Panel.Rarity.Tier",
	"Screen.StatsCard.Panel.Weapon",
	"Screen.StatsCard.Panel.Description",
	"Screen.StatsCard.Panel.Stat1",
	"Screen.StatsCard.Panel.Stat6",
	"Screen.StatsCard.Panel.Chart.Shot10.Bar",
	"Screen.Offer.GiftBtn",
	"Screen.Offer.PriceBtn.Content.Price",
	"Screen.Offer.PriceBtn.Content.Robux",
	"Screen.Offer.ViewBtn.Label",
	"Screen.Offer.Item1Btn.Check",
	"Screen.Offer.Item1Btn.Render",
	"Screen.Offer.Item2Btn.Render",
	"Screen.BackBtn",
	"Screen.Touch.FireBtn",
	"Screen.Touch.ReloadBtn",
	"Screen.Touch.InspectBtn",
})

local STAR_STAGGER = 0.1
local STAR_FADE = 0.2

-- The header's two names: the skin's (in its rarity colour) and the weapon's. A skin named after its weapon ("Ink
-- AK Koi") shows only its own part ("KOI") above the weapon's name; no skin: the weapon's name alone.
function GunPreviewScreen.titles(weaponName: string, skinName: string?): (string, string)
	local weapon = string.upper(weaponName)
	if skinName == nil or skinName == "" then
		return weapon, ""
	end
	local lowerSkin = string.lower(skinName)
	local lowerWeapon = string.lower(weaponName)
	if string.sub(lowerSkin, 1, #lowerWeapon + 1) == lowerWeapon .. " " and #skinName > #weaponName + 1 then
		return string.upper(string.sub(skinName, #weaponName + 2)), weapon
	end
	return string.upper(skinName), weapon
end

-- "0 KILLS", "1 KILL", "1.2K KILLS"; nil (no kill counts in the profile yet): "" (the chip hides).
function GunPreviewScreen.killsText(kills: number?): string
	if type(kills) ~= "number" then
		return ""
	end
	local n = math.max(0, math.floor(kills))
	return ShopModel.formatCount(n) .. (if n == 1 then " KILL" else " KILLS")
end

-- The x of item tile `index` of `count` (Offer units): the row centred on the designer's two tiles.
function GunPreviewScreen.tileX(index: number, count: number, center: number, pitch: number): number
	return center + (index - (count + 1) / 2) * pitch
end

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

local function lookOf(button: GuiButton?, glow: boolean): Look
	local look: Look = { Glow = 1, Render = 0 }
	if button == nil then
		return look
	end
	local own = button:FindFirstChildOfClass("UIStroke")
	if own ~= nil then
		local base = own:GetAttribute("BaseThickness")
		look.Thickness = if type(base) == "number" then base else own.Thickness
	end
	local corner = button:FindFirstChildOfClass("UICorner")
	look.Corner = if corner ~= nil then corner.CornerRadius else nil
	local gradient = button:FindFirstChildOfClass("UIGradient")
	look.Gradient = if gradient ~= nil then gradient.Color else nil
	local outline = button:FindFirstChild("Outline")
	local line = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	if line ~= nil then
		local base = line:GetAttribute("BaseThickness")
		look.OutlineColor = line.Color
		look.OutlineAlpha = line.Transparency
		look.OutlineBase = if type(base) == "number" then base else line.Thickness
	end
	local shadows = shadowsOf(button)
	if glow and #shadows >= 2 then
		look.Glow = shadows[#shadows].Transparency
	end
	local render = button:FindFirstChild("Render")
	if render ~= nil and render:IsA("ImageLabel") then
		look.Render = render.ImageTransparency
	end
	return look
end

local function setBase(stroke: UIStroke, base: number)
	local current = stroke:GetAttribute("BaseThickness")
	local ratio = if type(current) == "number" and current > 0 then stroke.Thickness / current else 1
	stroke:SetAttribute("BaseThickness", base)
	stroke.Thickness = base * ratio
end

function GunPreviewScreen.new(gui: ScreenGui, ctx: Context, actions: Actions): Binder
	local connections: { any } = {}
	local tweens: { Tween } = {}
	local anims: { Anim } = {}
	local screen = gui:FindFirstChild("Screen")
	local statsFrame = guiChild(screen, "StatsCard")
	local panel = guiChild(statsFrame, "Panel")
	local art = guiChild(statsFrame, "Frame") or guiChild(statsFrame, "Art")
	local offer = guiChild(screen, "Offer")
	local backBtn = buttonChild(screen, "BackBtn")
	local viewBtn = buttonChild(offer, "ViewBtn")
	local touch = guiChild(screen, "Touch")
	local title = guiChild(panel, "Title")
	local rarityRow = guiChild(panel, "Rarity")
	local tierLabel = guiChild(rarityRow, "Tier")
	local weaponLabel = guiChild(panel, "Weapon")
	local chip = guiChild(panel, "KillsChip")
	local description = guiChild(panel, "Description")
	local bundle: Bundle? = nil
	local index = 1
	local viewName = "Shoulder"
	local kills: { [string]: number }? = nil
	local device = "KeyboardMouse"
	local opened = false
	local self = {} :: Binder
	self.Gui = gui

	local card = StatsCard.new(panel, { Stats = ctx.Stats })
	local weaponFit = StatsCard.textFit(weaponLabel)
	local tierFit = StatsCard.textFit(tierLabel)
	-- the chip's label as the measure of "text width per box height" (the import's boxes are tight to their text)
	local chipLabel = StatsCard.valuePart(chip)
	local chipMeasure = if chipLabel ~= nil then StatsCard.textWidth(Common.labelText(chipLabel) or "0 KILLS") else 1
	local chipAuthored = if chip ~= nil and chipLabel ~= nil
		then { Width = chip.Size.X.Scale * chipLabel.Size.X.Scale, Height = chip.Size.Y.Scale * chipLabel.Size.Y.Scale }
		else nil

	local notice = if screen ~= nil and screen:IsA("GuiObject")
		then Common.notice(screen, UDim2.fromScale(0.5, 0.715), UDim2.fromScale(0.42, 0.04))
		else nil

	local function play(delay: number, duration: number, apply: (alpha: number) -> ())
		apply(0)
		table.insert(anims, { Delay = delay, Duration = math.max(duration, 1e-3), Elapsed = 0, Apply = apply })
	end

	local function tween(target: Instance, info: TweenInfo, goals: { [string]: any }): Tween?
		if UiFx.IsReducedMotion() then
			for key, value in goals do
				(target :: any)[key] = value
			end
			return nil
		end
		local created = TweenService:Create(target, info, goals)
		created:Play()
		table.insert(tweens, created)
		return created
	end

	local function on(target: GuiButton?, callback: () -> (), options: UiFx.ButtonOptions?): UiFx.ButtonHandle?
		if target == nil then
			return nil
		end
		local handle = UiFx.Button(target, options)
		table.insert(connections, handle.Activated:Connect(callback))
		return handle
	end

	-- buy / gift ------------------------------------------------------------------------------------------------------
	self.Buttons = StoreButtons.new(buttonChild(offer, "PriceBtn"), buttonChild(offer, "GiftBtn"), {
		OnBuy = actions.Buy,
		OnGift = actions.Gift,
		Notice = function(text: string, kind: string?)
			self:Notice(text, kind)
		end,
		Host = if screen ~= nil and screen:IsA("GuiObject") then screen else nil,
		OnSuccess = function()
			self:Celebrate()
		end,
	})

	-- item tiles -------------------------------------------------------------------------------------------------------
	local designer1 = buttonChild(offer, "Item1Btn")
	local designer2 = buttonChild(offer, "Item2Btn")
	local selectedLook = lookOf(designer1, true)
	local normalLook = lookOf(designer2 or designer1, false)
	local glowSource = if designer1 ~= nil then shadowsOf(designer1)[2] else nil
	local checkSource = guiChild(designer1, "Check")
	local tileCenter = 0.5
	local tilePitch = 0.36
	local tileY = 0.7
	if designer1 ~= nil and designer2 ~= nil then
		tileCenter = (designer1.Position.X.Scale + designer2.Position.X.Scale) / 2
		tilePitch = designer2.Position.X.Scale - designer1.Position.X.Scale
		tileY = designer1.Position.Y.Scale
	end
	local slots: { Slot } = {}
	local prototype: GuiButton? = nil

	local function prepare(button: GuiButton, slotIndex: number): Slot
		local render = guiChild(button, "Render")
		if render ~= nil and render:IsA("ImageLabel") then
			render.Image = "" -- the designer's picture: the gun's 3D render replaces it
		end
		local check = guiChild(button, "Check")
		if check == nil and checkSource ~= nil then
			local copy = checkSource:Clone()
			mark(copy)
			copy.Parent = button
			check = copy
		end
		local glow: any = nil
		local shadows = shadowsOf(button)
		if #shadows >= 2 then
			glow = shadows[#shadows]
		elseif glowSource ~= nil then
			glow = glowSource:Clone()
			mark(glow)
			glow.Parent = button
		end
		if glow ~= nil then
			glow.Name = "Glow"
		end
		local slot: Slot = { Button = button, Render = render, Check = check, Glow = glow, Index = slotIndex }
		button.Selectable = false -- the room's RB / LB pick items on a gamepad
		local handle = UiFx.Button(button, { HoverScale = 1.05, PressScale = 0.96 })
		table.insert(connections, handle.Activated:Connect(function()
			if slot.Index ~= index then
				actions.SetItem(slot.Index)
			end
		end))
		return slot
	end

	if designer2 ~= nil then
		local copy = designer2:Clone()
		local render = copy:FindFirstChild("Render")
		if render ~= nil and render:IsA("ImageLabel") then
			render.Image = ""
		end
		prototype = copy
	end
	if designer1 ~= nil then
		table.insert(slots, prepare(designer1, 1))
	end
	if designer2 ~= nil then
		table.insert(slots, prepare(designer2, 2))
	end

	local function slotFor(slotIndex: number): Slot?
		while #slots < slotIndex do
			local source = prototype
			if source == nil or offer == nil then
				return nil
			end
			local button = source:Clone()
			button.Name = "Item" .. (#slots + 1) .. "Btn"
			mark(button)
			button.Parent = offer
			table.insert(slots, prepare(button, #slots + 1))
		end
		return slots[slotIndex]
	end

	local function applyLook(slot: Slot, look: Look)
		local button = slot.Button
		local own = button:FindFirstChildOfClass("UIStroke")
		if own ~= nil and look.Thickness ~= nil then
			setBase(own, look.Thickness)
		end
		local corner = button:FindFirstChildOfClass("UICorner")
		if corner ~= nil and look.Corner ~= nil then
			corner.CornerRadius = look.Corner
		end
		local gradient = button:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil and look.Gradient ~= nil then
			gradient.Color = look.Gradient
		end
		local outline = button:FindFirstChild("Outline")
		local line = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
		if line ~= nil and look.OutlineColor ~= nil then
			line.Color = look.OutlineColor
			line.Transparency = look.OutlineAlpha or 0
			if look.OutlineBase ~= nil then
				setBase(line, look.OutlineBase)
			end
		end
		if slot.Glow ~= nil then
			slot.Glow.Transparency = look.Glow
		end
		local render = slot.Render
		local icon = if render ~= nil then render:FindFirstChild(WeaponModels.IconName) else nil
		if icon ~= nil and icon:IsA("ViewportFrame") then
			icon.ImageTransparency = look.Render
		end
	end

	local function paintTiles(popCheck: boolean)
		local current = bundle
		local items = if current ~= nil then current.Items else {}
		local count = #items
		for slotIndex = 1, math.max(count, #slots) do
			local slot = if slotIndex <= count then slotFor(slotIndex) else slots[slotIndex]
			if slot == nil then
				continue
			end
			local item = items[slotIndex]
			slot.Button.Visible = item ~= nil
			if item == nil then
				continue
			end
			slot.Button.Position = UDim2.fromScale(GunPreviewScreen.tileX(slotIndex, count, tileCenter, tilePitch), tileY)
			if slot.Render ~= nil then
				WeaponModels.icon(slot.Render :: GuiObject, item.ItemId, item.SkinId, 0)
			end
			local on = slotIndex == index
			applyLook(slot, if on then selectedLook else normalLook)
			if slot.Check ~= nil then
				local check = slot.Check :: GuiObject
				check.Visible = on
				if on and popCheck and not UiFx.IsReducedMotion() then
					local scale = check:FindFirstChild("LobbyPop") :: UIScale?
					if scale == nil then
						local created = Instance.new("UIScale")
						created.Name = "LobbyPop"
						mark(created)
						created.Parent = check
						scale = created
					end
					local pop = scale :: UIScale
					pop.Scale = 1.4
					tween(pop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				end
			end
		end
		if viewBtn ~= nil then
			-- the view tile: one pitch left of the first item tile
			viewBtn.Position = UDim2.fromScale(GunPreviewScreen.tileX(1, math.max(count, 1), tileCenter, tilePitch) - tilePitch, tileY)
		end
		-- gamepad: the view tile, then the items in a row; gift / buy above them
		local row: { GuiObject } = {}
		if viewBtn ~= nil then
			table.insert(row, viewBtn)
		end
		for slotIndex = 1, count do
			local slot = slots[slotIndex]
			if slot ~= nil then
				table.insert(row, slot.Button)
			end
		end
		UiFx.LinkSelection(row, "Horizontal", false)
		local gift, price = self.Buttons.Gift, self.Buttons.Price
		for _, item in row do
			(item :: any).NextSelectionUp = gift or price
		end
		if gift ~= nil then
			(gift :: any).NextSelectionDown = slots[1] and slots[1].Button or viewBtn;
			(gift :: any).NextSelectionRight = price
		end
		if price ~= nil then
			(price :: any).NextSelectionDown = slots[math.min(2, math.max(count, 1))] and slots[math.min(2, math.max(count, 1))].Button or viewBtn;
			(price :: any).NextSelectionLeft = gift
		end
	end

	-- header: rarity, names, kills, description -----------------------------------------------------------------------
	local function skinOf(skinId: string?): any
		local skins = ctx.Skins
		if skinId == nil or skins == nil then
			return nil
		end
		local entry = skins[skinId]
		return if type(entry) == "table" then entry else nil
	end

	local function starsOf(): { TextLabel }
		local list: { TextLabel } = {}
		for star = 1, 5 do
			local holder = guiChild(rarityRow, "Star" .. star)
			local glyph = if holder ~= nil then holder:FindFirstChild("Glyph") else nil
			if glyph == nil and holder ~= nil and holder:IsA("TextLabel") then
				glyph = holder
			end
			if glyph ~= nil and glyph:IsA("TextLabel") then
				table.insert(list, glyph)
			end
		end
		return list
	end

	local function staggerStars(color: Color3, count: number)
		local stars = starsOf()
		for star, glyph in stars do
			if star > count then
				continue
			end
			if UiFx.IsReducedMotion() then
				glyph.TextColor3 = color
				glyph.TextTransparency = 0
				continue
			end
			local scale = glyph:FindFirstChild("LobbyPop") :: UIScale?
			if scale == nil then
				local created = Instance.new("UIScale")
				created.Name = "LobbyPop"
				mark(created)
				created.Parent = glyph
				scale = created
			end
			local pop = scale :: UIScale
			play((star - 1) * STAR_STAGGER, STAR_FADE, function(alpha: number)
				-- each star fades in from white to the tier's colour, popping a little
				glyph.TextColor3 = Color3.new(1, 1, 1):Lerp(color, alpha)
				glyph.TextTransparency = 1 - math.min(1, alpha * 2)
				pop.Scale = 0.6 + 0.4 * alpha + 0.25 * math.sin(alpha * math.pi)
			end)
		end
	end

	-- the weapon's name and the kills chip, centred together on the panel
	local function layoutNameRow()
		if weaponLabel == nil or chip == nil then
			return
		end
		local panelAspect = 0.567 -- width / height of the panel at the design size
		if statsFrame ~= nil and panel ~= nil then
			local aspect = statsFrame:FindFirstChildOfClass("UIAspectRatioConstraint")
			if aspect ~= nil and panel.Size.Y.Scale > 0 then
				panelAspect = aspect.AspectRatio * panel.Size.X.Scale / panel.Size.Y.Scale
			end
		end
		local nameText = Common.labelText(weaponLabel) or ""
		local nameW = 0
		local authored = chipAuthored
		if nameText ~= "" and authored ~= nil and authored.Height > 0 then
			-- width per box height, in panel units, measured on the chip's authored label
			local perHeight = (authored.Width * panelAspect) / (chipMeasure * authored.Height)
			nameW = StatsCard.textWidth(nameText) * perHeight * weaponLabel.Size.Y.Scale / panelAspect
			nameW = math.min(nameW, 0.6)
		end
		local chipW = if chip.Visible then chip.Size.X.Scale else 0
		local gap = if nameW > 0 and chipW > 0 then 0.035 else 0
		local total = nameW + gap + chipW
		local left = 0.5 - total / 2
		if nameW > 0 then
			weaponLabel.Size = UDim2.new(nameW, 0, weaponLabel.Size.Y.Scale, 0)
			weaponLabel.Position = UDim2.new(left + nameW / 2, 0, weaponLabel.Position.Y.Scale, 0)
		end
		weaponLabel.Visible = nameW > 0
		if chipW > 0 then
			chip.Position = UDim2.new(left + nameW + gap + chipW / 2, 0, chip.Position.Y.Scale, 0)
		end
	end

	local function paintHeader(animate: boolean, intro: boolean)
		local current = bundle
		local item = if current ~= nil then current.Items[index] else nil
		if item == nil then
			card:Paint({ ItemId = nil, Title = "", Chip = "" })
			return
		end
		local skin = skinOf(item.SkinId)
		local weaponName = Common.itemName(item.ItemId, ctx.Catalog)
		local titleText, weaponText = GunPreviewScreen.titles(weaponName, if skin ~= nil and type(skin.DisplayName) == "string" then skin.DisplayName else nil)
		local killCount = if kills ~= nil then (kills :: { [string]: number })[item.ItemId] or 0 else nil
		card:Paint(
			{ ItemId = item.ItemId, Title = titleText, Chip = GunPreviewScreen.killsText(killCount) },
			if intro then { Intro = true } elseif animate then { Animate = true } else nil
		)
		local tier = if skin ~= nil then Rarity.get(skin.Rarity) else nil
		Common.setLabelColor(title, if tier ~= nil then tier.Color else Color3.new(1, 1, 1))
		Common.setLabel(weaponLabel, weaponText)
		if weaponLabel ~= nil then
			weaponLabel.Visible = weaponText ~= ""
		end
		-- the rarity row: the tier's stars and name in its colour
		if rarityRow ~= nil then
			rarityRow.Visible = tier ~= nil
		end
		if tier ~= nil then
			local stars = starsOf()
			for star, glyph in stars do
				local holder = glyph.Parent
				local shown = star <= tier.Stars
				if holder ~= nil and holder ~= rarityRow and holder:IsA("GuiObject") then
					holder.Visible = shown
				else
					glyph.Visible = shown
				end
				glyph.TextColor3 = tier.Color
				glyph.TextTransparency = 0
			end
			local tierText = string.upper(tier.DisplayName)
			if tierFit ~= nil then
				StatsCard.fitWidth(tierFit, tierText, 0.6)
			end
			Common.setLabel(tierLabel, tierText)
			Common.setLabelColor(tierLabel, tier.Color)
			if animate or intro then
				staggerStars(tier.Color, tier.Stars)
			end
		end
		-- the description: the weapon's tip (hidden without one)
		local info: any = nil
		if ctx.WeaponInfo ~= nil then
			local ok, result = pcall(ctx.WeaponInfo, item.ItemId)
			info = if ok then result else nil
		end
		local tip = if type(info) == "table" and type(info.Description) == "string" then info.Description else ""
		if description ~= nil then
			description.Visible = tip ~= ""
			if description:IsA("TextLabel") then
				description.Text = tip
			end
		end
		layoutNameRow()
	end

	local function paintView()
		local label = guiChild(viewBtn, "Label")
		Common.setLabel(label, GunPreviewScreen.ViewNames[viewName] or string.upper(viewName))
	end

	-- buttons -------------------------------------------------------------------------------------------------------
	on(viewBtn, function()
		actions.CycleView()
	end, { HoverScale = 1.05, PressScale = 0.96 })
	on(backBtn, actions.Back, { Sound = UiFx.Sounds.Back, PressScale = 0.9 })
	-- touch FIRE: held while a finger (or the mouse) is down on it; every end / cancel path releases the trigger
	local fireBtn = buttonChild(touch, "FireBtn")
	local firing = false
	local fireInputs: { [InputObject]: RBXScriptConnection } = {}
	local function releaseFire()
		for _, watch in fireInputs do
			watch:Disconnect()
		end
		table.clear(fireInputs)
		if firing then
			firing = false
			actions.Fire(false)
		end
	end
	if fireBtn ~= nil then
		local button: GuiButton = fireBtn
		UiFx.Button(button, { Sound = false, HoverSound = false, PressScale = 0.92 })
		table.insert(connections, button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			if fireInputs[input] ~= nil then
				return
			end
			fireInputs[input] = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					local watch = fireInputs[input]
					if watch ~= nil then
						watch:Disconnect()
						fireInputs[input] = nil
					end
					if next(fireInputs) == nil and firing then
						firing = false
						actions.Fire(false)
					end
				end
			end)
			if not firing then
				firing = true
				actions.Fire(true)
			end
		end))
		table.insert(connections, button.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				local watch = fireInputs[input]
				if watch ~= nil then
					watch:Disconnect()
					fireInputs[input] = nil
				end
				if next(fireInputs) == nil and firing then
					firing = false
					actions.Fire(false)
				end
			end
		end))
		table.insert(connections, button.MouseButton1Up:Connect(releaseFire))
		table.insert(connections, button.SelectionLost:Connect(releaseFire))
	end
	on(buttonChild(touch, "ReloadBtn"), actions.Reload, { PressScale = 0.92 })
	on(buttonChild(touch, "InspectBtn"), actions.Inspect, { PressScale = 0.92 })

	-- gamepad: none of the HUD's own buttons takes the selection (the room's keys drive it; see the header)
	for _, target in { self.Buttons.Gift, self.Buttons.Price, viewBtn, backBtn, fireBtn, buttonChild(touch, "ReloadBtn"), buttonChild(touch, "InspectBtn") } do
		if target ~= nil then
			(target :: GuiButton).Selectable = false
		end
	end

	-- the screen's rests (intro / outro slide from and back to them); the tiles and the view tile are laid out by
	-- paintTiles instead (their places depend on the bundle's size)
	local rests: { [GuiObject]: UDim2 } = {}
	local function rest(target: GuiObject?)
		if target ~= nil and rests[target] == nil then
			rests[target] = target.Position
		end
	end
	rest(statsFrame)
	rest(backBtn)
	rest(touch)
	rest(self.Buttons.Gift)
	rest(self.Buttons.Price)
	rest(art)

	local function slide(target: GuiObject?, from: UDim2, to: UDim2, info: TweenInfo)
		if target == nil then
			return
		end
		target.Position = from
		tween(target, info, { Position = to })
	end

	-- API -------------------------------------------------------------------------------------------------------------
	function self.Open(_self: Binder, view: View)
		bundle = view.Bundle
		index = math.clamp(view.Index, 1, math.max(1, #view.Bundle.Items))
		viewName = view.View or "Shoulder"
		kills = view.Kills
		opened = true
		paintTiles(false)
		paintView()
		paintHeader(false, false)
	end

	function self.SetState(_self: Binder, state: RoomState)
		local changedItem = state.Index ~= nil and state.Index ~= index
		if changedItem then
			index = state.Index :: number
			paintTiles(true)
			paintHeader(true, false)
		end
		if state.View ~= nil and state.View ~= viewName then
			viewName = state.View :: string
			paintView()
			local label = guiChild(viewBtn, "Label")
			if label ~= nil and not UiFx.IsReducedMotion() then
				local scale = label:FindFirstChild("LobbyPop") :: UIScale?
				if scale == nil then
					local created = Instance.new("UIScale")
					created.Name = "LobbyPop"
					mark(created)
					created.Parent = label
					scale = created
				end
				local pop = scale :: UIScale
				pop.Scale = 1.25
				tween(pop, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			end
		end
	end

	function self.SetKills(_self: Binder, newKills: { [string]: number }?)
		kills = newKills
		if opened then
			local current = bundle
			local item = if current ~= nil then current.Items[index] else nil
			if item ~= nil then
				local count = if newKills ~= nil then newKills[item.ItemId] or 0 else nil
				local chipText = GunPreviewScreen.killsText(count)
				local label = StatsCard.valuePart(chip)
				Common.setLabel(label, chipText)
				if chip ~= nil then
					chip.Visible = chipText ~= ""
				end
				layoutNameRow()
			end
		end
	end

	function self.SetDevice(_self: Binder, newDevice: string)
		device = newDevice
		if touch ~= nil then
			touch.Visible = device == "Touch"
		end
		if device ~= "Touch" then
			releaseFire()
		end
	end

	function self.PlayIntro(_self: Binder)
		for _, running in tweens do
			running:Cancel()
		end
		table.clear(tweens)
		for target, position in rests do
			target.Position = position
		end
		paintTiles(false)
		paintHeader(false, true)
		if UiFx.IsReducedMotion() then
			return
		end
		-- the stats card from the right edge, BACK from the bottom left, the offer row rising 0.05 s apart
		local statsRest = if statsFrame ~= nil then rests[statsFrame] else nil
		if statsFrame ~= nil and statsRest ~= nil then
			slide(statsFrame, statsRest + UDim2.fromScale(0.36, 0), statsRest, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
		end
		local backRest = if backBtn ~= nil then rests[backBtn] else nil
		if backBtn ~= nil and backRest ~= nil then
			slide(backBtn, backRest + UDim2.fromScale(-0.05, 0.16), backRest, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05))
		end
		if offer ~= nil then
			local members: { GuiObject } = {}
			for _, name in { "GiftBtn", "PriceBtn", "ViewBtn" } do
				local member = guiChild(offer, name)
				if member ~= nil then
					table.insert(members, member)
				end
			end
			for _, slot in slots do
				if slot.Button.Visible then
					table.insert(members, slot.Button)
				end
			end
			for order, member in members do
				local home = member.Position
				slide(member, home + UDim2.fromScale(0, 1.1), home, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.08 + (order - 1) * 0.05))
			end
		end
		local touchRest = if touch ~= nil then rests[touch] else nil
		if touch ~= nil and touch.Visible and touchRest ~= nil then
			slide(touch, touchRest + UDim2.fromScale(0, 0.2), touchRest, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15))
		end
		-- idle: the slime card bobs slowly
		local artRest = if art ~= nil then rests[art] else nil
		if art ~= nil and artRest ~= nil then
			art.Position = artRest - UDim2.fromScale(0, 0.004)
			tween(art, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = artRest + UDim2.fromScale(0, 0.004) })
		end
	end

	function self.PlayOutro(_self: Binder)
		releaseFire()
		for _, running in tweens do
			running:Cancel()
		end
		table.clear(tweens)
		card:Finish()
		if UiFx.IsReducedMotion() then
			return
		end
		local out = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local statsRest = if statsFrame ~= nil then rests[statsFrame] else nil
		if statsFrame ~= nil and statsRest ~= nil then
			slide(statsFrame, statsFrame.Position, statsRest + UDim2.fromScale(0.36, 0), out)
		end
		local backRest = if backBtn ~= nil then rests[backBtn] else nil
		if backBtn ~= nil and backRest ~= nil then
			slide(backBtn, backBtn.Position, backRest + UDim2.fromScale(-0.05, 0.16), out)
		end
		if offer ~= nil then
			for _, child in offer:GetChildren() do
				if child:IsA("GuiButton") and child.Visible then
					slide(child, child.Position, child.Position + UDim2.fromScale(0, 1.1), out)
				end
			end
		end
		local touchRest = if touch ~= nil then rests[touch] else nil
		if touch ~= nil and touchRest ~= nil and touch.Visible then
			slide(touch, touch.Position, touchRest + UDim2.fromScale(0, 0.2), out)
		end
	end

	-- After a purchase in the room: the stars sweep again (the room celebrates too: Showroom:Celebrate).
	function self.Celebrate(_self: Binder)
		local current = bundle
		local item = if current ~= nil then current.Items[index] else nil
		local skin = if item ~= nil then skinOf(item.SkinId) else nil
		local tier = if skin ~= nil then Rarity.get(skin.Rarity) else nil
		if tier ~= nil then
			staggerStars(tier.Color, tier.Stars)
		end
	end

	function self.Step(_self: Binder, dt: number)
		card:Step(dt)
		self.Buttons:Step(dt)
		if #anims == 0 then
			return
		end
		local keep: { Anim } = {}
		for _, anim in anims do
			anim.Elapsed += dt
			local t = anim.Elapsed - anim.Delay
			if t < 0 then
				table.insert(keep, anim)
				continue
			end
			local alpha = math.clamp(t / anim.Duration, 0, 1)
			anim.Apply(alpha)
			if alpha < 1 then
				table.insert(keep, anim)
			end
		end
		anims = keep
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		if notice ~= nil then
			notice:Show(text, kind)
		end
	end

	-- No gamepad selection in the room: the room's keys drive it (D-pad up is its View key and is sunk).
	function self.GetDefault(_self: Binder): GuiObject?
		return nil
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local missing: { string } = {}
		for _, path in GunPreviewScreen.Parts do
			if Common.find(gui, path) == nil then
				table.insert(missing, path)
			end
		end
		local tiles: { string } = {}
		local selectedTile: string? = nil
		for _, slot in slots do
			if slot.Button.Visible then
				local render = slot.Render
				local icon = if render ~= nil then render:FindFirstChild(WeaponModels.IconName) else nil
				table.insert(tiles, slot.Button.Name .. "=" .. tostring(if icon ~= nil then icon:GetAttribute("Key") else "?"))
				if slot.Check ~= nil and (slot.Check :: GuiObject).Visible then
					selectedTile = slot.Button.Name
				end
			end
		end
		local stars = 0
		for _, glyph in starsOf() do
			local holder = glyph.Parent
			if holder ~= nil and holder:IsA("GuiObject") and holder.Visible and glyph.Visible then
				stars += 1
			end
		end
		local info = card:Inspect()
		return {
			Design = GunPreviewScreen.Design,
			Bundle = if bundle ~= nil then bundle.Id else nil,
			Index = index,
			View = viewName,
			ViewLabel = Common.labelText(guiChild(viewBtn, "Label")),
			Title = info.Title,
			TitleColor = (function(): string?
				local text = if title ~= nil then title:FindFirstChild("Text") else nil
				return if text ~= nil and text:IsA("TextLabel") then text.TextColor3:ToHex() else nil
			end)(),
			Weapon = if weaponLabel ~= nil and weaponLabel.Visible then Common.labelText(weaponLabel) else nil,
			Chip = if info.ChipShown then info.Chip else nil,
			Stars = stars,
			Tier = if rarityRow ~= nil and rarityRow.Visible then Common.labelText(tierLabel) else nil,
			Description = if description ~= nil and description.Visible and description:IsA("TextLabel") then description.Text else nil,
			Stats = info.Stats,
			Spread = info.Spread,
			Animating = info.Animating or #anims > 0,
			Tiles = tiles,
			Selected = selectedTile,
			Touch = touch ~= nil and touch.Visible,
			Firing = firing,
			Device = device,
			Store = self.Buttons:Inspect(),
			Missing = missing,
			Notice = if notice ~= nil then notice.Label.Text else nil,
		}
	end

	function self.Destroy(_self: Binder)
		releaseFire()
		for _, running in tweens do
			running:Cancel()
		end
		table.clear(tweens)
		for target, position in rests do
			if target.Parent ~= nil then
				target.Position = position
			end
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		card:Destroy()
		self.Buttons:Destroy()
		if prototype ~= nil then
			(prototype :: GuiButton):Destroy()
		end
		if notice ~= nil then
			notice:Destroy()
		end
	end

	return self
end

return GunPreviewScreen
