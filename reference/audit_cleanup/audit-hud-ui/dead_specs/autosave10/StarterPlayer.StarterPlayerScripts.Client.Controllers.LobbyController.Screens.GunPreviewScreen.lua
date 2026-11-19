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

Try-out mode (2026-10-15, InkShot Loadout D13, reference/loadout_inkshot/build/tryout): View.TryOut (hooks from
LobbyController's openRoom) on a one-item request (Showroom.tryOutBundle: Kind, CanFire, HasModel) turns the HUD into
the Weapons screen's PREVIEW: a runtime banner at the top ("PREVIEW · TRY IT BEFORE YOU BUY" / "PREVIEW · YOU OWN
THIS" over the item's name), a note for what the room can't do (specials: no test fire; the grenade: no test throw), a
key bar (Input's keys for the device; none on touch), and a gold price button (TryBuyBtn, a runtime copy of PriceBtn
with the coin) in place of GiftBtn / PriceBtn and the item tiles. The button goes through the lobby's buy(entry)
(hooks.Buy, ShopModel's two presses: price -> SURE? -> BUYING...); short of coins it shakes and says how many more;
after the profile shows the gun it reads OWNED! (green) for OwnedHold seconds, the room celebrates and it leaves.
Refusals come from hooks.Results (the PurchaseResult Notify, the lobby's reason texts). Bundle mode is unchanged.
Pure helpers: GunPreviewScreen.tryOutBanner, .tryOutButton, .shortText, .tryOutKeys, .keysText, .tryOutNote.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService") -- (2026-10-15) try-out: gamepad A buys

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

-- (2026-10-15, try-out) what the lobby knows about the previewed item and its purchase (polled every frame)
export type TryOutState = {
	Ready: boolean, -- the profile has loaded (buy(entry) does nothing before)
	Owned: boolean, -- the gun itself (its own copy)
	SkinOwned: boolean, -- the previewed skin (the default skin: = Owned)
	Price: number?, -- coins; nil / 0 = not for sale
	Coins: number,
	Phase: string, -- ShopModel's purchase phase for this item: "Idle" | "Confirm" | "Pending"
}

export type TryOutHooks = {
	State: () -> TryOutState,
	Buy: () -> (), -- one press of the lobby's buy(entry) for the gun (the first arms, the second sends)
	Celebrate: (() -> ())?, -- the room's purchase moment (Showroom:Celebrate)
	-- PurchaseResult answers (ok, the lobby's reason text, itemId); returns the unsubscribe
	Results: ((handler: (ok: boolean, text: string?, itemId: string?) -> ()) -> () -> ())?,
}

export type View = {
	Bundle: Bundle,
	Index: number,
	View: string?,
	Kills: { [string]: number }?, -- WeaponKills (nil: the profile has none yet)
	TryOut: TryOutHooks?, -- (2026-10-15) a try-out request (Bundle = Showroom.tryOutBundle): the PREVIEW mode
}

export type TryOutButton = { Visible: boolean, Text: string, Coin: boolean, Face: "Gold" | "Green", Enabled: boolean }
export type KeyHint = { Key: string, Label: string }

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

-- (2026-10-15) one try-out opening
type TryRun = {
	Hooks: TryOutHooks,
	ItemId: string,
	SkinId: string,
	Plain: string, -- "Ink Sniper" (messages)
	Title: string, -- "INK SNIPER" / "INK AK · KOI" (the banner)
	Kind: string,
	CanFire: boolean,
	HasModel: boolean,
	Owned: boolean, -- as last seen: the moment it turns true is the buy landing
	Awaiting: boolean, -- a sent buy the profile doesn't show yet
	AwaitAt: number,
	BoughtAt: number?,
	Closed: boolean, -- the room is leaving (PlayOutro): no more polling or answers
	Unsubscribe: (() -> ())?,
	Button: TryOutButton?,
	Painted: string?,
}

type TryUi = { Root: Frame, Banner: Frame, Top: TextLabel, Title: TextLabel, Note: TextLabel, Keys: TextLabel }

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

-- (2026-10-15, try-out)
GunPreviewScreen.TryOutBanners = table.freeze({ Try = "PREVIEW · TRY IT BEFORE YOU BUY", Own = "PREVIEW · YOU OWN THIS" })
GunPreviewScreen.CoinImage = "rbxassetid://98454709120077" -- Equip v2's price coin (the live EquipScreen's tiles)
GunPreviewScreen.OwnedHold = 1.2 -- seconds the try-out button reads OWNED! after a buy here, then it leaves
GunPreviewScreen.BuyTimeout = 8 -- seconds a sent buy waits for the profile (ShopModel.PurchaseTimeout)
GunPreviewScreen.TryOutGold = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 228, 106)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(246, 178, 26)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(217, 138, 0)),
})
-- the room's keys (Showroom.Input) per device; Fire / Reload only when the item fires, Inspect / View with a model
local TRY_KEYS: { [string]: { [string]: string } } = {
	KeyboardMouse = { Fire = "LMB", Reload = "R", Inspect = "F", View = "V", Back = "Backspace" },
	Gamepad = { Fire = "RT", Reload = "X", Inspect = "Y", View = "D-pad Up", Back = "B", Buy = "A" },
}

-- The banner's first line: owned (the gun and the previewed skin) or not yet.
function GunPreviewScreen.tryOutBanner(owned: boolean): string
	return if owned then GunPreviewScreen.TryOutBanners.Own else GunPreviewScreen.TryOutBanners.Try
end

-- "Not enough coins · you need 400 more" (PLAN §5.5); nil when the coins cover the price (or nothing is for sale).
function GunPreviewScreen.shortText(price: number?, coins: number): string?
	if price == nil or price <= 0 or coins >= price then
		return nil
	end
	return "Not enough coins · you need " .. ShopModel.formatCoins(price - math.max(0, coins)) .. " more"
end

-- The try-out price button for the purchase's state. awaiting = a sent buy whose gun hasn't reached the profile;
-- ownedFor = seconds since a buy here landed (nil: not bought here). Owned from the start: no button.
function GunPreviewScreen.tryOutButton(state: TryOutState, awaiting: boolean, ownedFor: number?): TryOutButton
	if state.Owned then
		local fresh = ownedFor ~= nil and ownedFor < GunPreviewScreen.OwnedHold
		return { Visible = fresh, Text = "OWNED!", Coin = false, Face = "Green", Enabled = false }
	end
	local price = state.Price
	if price == nil or price <= 0 then
		return { Visible = false, Text = "", Coin = false, Face = "Gold", Enabled = false }
	end
	if awaiting or state.Phase == "Pending" then
		return { Visible = true, Text = "BUYING...", Coin = false, Face = "Gold", Enabled = false }
	end
	if state.Phase == "Confirm" then
		return { Visible = true, Text = "SURE?", Coin = false, Face = "Gold", Enabled = true }
	end
	return { Visible = true, Text = ShopModel.formatCoins(price), Coin = true, Face = "Gold", Enabled = true }
end

-- The key bar: the room's keys for the device and what the item can do; none on touch (FIRE / RELOAD / INSPECT show).
-- canBuy: the price button takes a press (a gamepad buys with A: the room keeps the gamepad selection off the HUD).
function GunPreviewScreen.tryOutKeys(device: string, canFire: boolean, hasModel: boolean, canBuy: boolean?): { KeyHint }
	local keys = TRY_KEYS[device]
	if keys == nil then
		return {}
	end
	local list: { KeyHint } = {}
	if canBuy and keys.Buy ~= nil then
		table.insert(list, { Key = keys.Buy, Label = "Buy" })
	end
	if canFire then
		table.insert(list, { Key = keys.Fire, Label = "Test fire" })
		table.insert(list, { Key = keys.Reload, Label = "Reload" })
	end
	if hasModel then
		table.insert(list, { Key = keys.Inspect, Label = "Inspect" })
		table.insert(list, { Key = keys.View, Label = "View" })
	end
	table.insert(list, { Key = keys.Back, Label = "Back" })
	return list
end

-- The key bar's rich text: white key caps, then the label.
function GunPreviewScreen.keysText(list: { KeyHint }): string
	local parts: { string } = {}
	for _, hint in list do
		table.insert(parts, string.format('<mark color="#FFFFFF" transparency="0"><font color="#151515"> %s </font></mark> %s', hint.Key, hint.Label))
	end
	return table.concat(parts, "     ")
end

-- The note under the banner for what the room can't do with the item (nil: it does everything).
function GunPreviewScreen.tryOutNote(kind: string?, canFire: boolean): string?
	if kind == "Special" then
		return "Specials can't be tried in the room yet · use yours in a match"
	elseif not canFire then
		return "Test throws come later · throw it in a match"
	end
	return nil
end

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
	local tryOut: TryRun? = nil -- (2026-10-15) the try-out mode's opening; nil = bundle mode
	local tryUi: TryUi? = nil
	local tryBuy: GuiButton? = nil
	local layoutTryOut: () -> () -- defined with the try-out mode below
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
	-- (2026-10-15) the try-out mode's gold price button starts as a pristine copy of PriceBtn (before StoreButtons dresses it)
	local priceSource = buttonChild(offer, "PriceBtn")
	local tryBuyProto: GuiButton? = if priceSource ~= nil then priceSource:Clone() else nil
	local priceRestY = if priceSource ~= nil then priceSource.Position.Y.Scale else 0.139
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
		if tryOut ~= nil then
			layoutTryOut() -- (2026-10-15) the try-out mode: no tiles, the price button over the view tile
			return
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
		-- (2026-10-15) try-out: the kills chip only for a gun you own
		local run = tryOut
		local killCount = if kills ~= nil and (run == nil or run.Owned) then (kills :: { [string]: number })[item.ItemId] or 0 else nil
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

	-- try-out mode (2026-10-15) ------------------------------------------------------------------------------------------
	local BANNER_REST = UDim2.fromScale(0.5, 0.068)
	local limeGradient: ColorSequence? = nil
	local limeOutline: Color3? = nil

	local function textLabel(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3, stroke: number?): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = position
		label.Size = size
		label.BackgroundTransparency = 1
		label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = ""
		if stroke ~= nil then
			local line = Instance.new("UIStroke")
			line.Color = Color3.fromRGB(10, 7, 18)
			line.Thickness = stroke
			line.Parent = label
		end
		label.Parent = parent
		return label
	end

	-- the banner (top centre), the note under it and the key bar (bottom centre): runtime parts, built once
	local function buildTryUi(): TryUi?
		if tryUi ~= nil or screen == nil then
			return tryUi
		end
		local root = Instance.new("Frame")
		root.Name = "TryOut"
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = UDim2.fromScale(0.5, 0.5)
		root.Size = UDim2.fromScale(1, 1)
		root.BackgroundTransparency = 1
		root.ZIndex = 5
		root.Visible = false
		mark(root)
		local banner = Instance.new("Frame")
		banner.Name = "Banner"
		banner.AnchorPoint = Vector2.new(0.5, 0.5)
		banner.Position = BANNER_REST
		banner.Size = UDim2.fromScale(0.3125, 0.085)
		banner.BackgroundColor3 = Color3.new(1, 1, 1)
		banner.BorderSizePixel = 0
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 600 / 92
		aspect.Parent = banner
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.11, 0)
		corner.Parent = banner
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(Color3.fromRGB(29, 29, 31), Color3.fromRGB(11, 11, 12))
		gradient.Parent = banner
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = Color3.new(0, 0, 0)
		edge.Thickness = 3
		edge.Parent = banner
		banner.Parent = root
		local top = textLabel(banner, "Top", UDim2.fromScale(0.5, 0.25), UDim2.fromScale(0.92, 0.25), Color3.fromRGB(255, 216, 74), nil)
		local title = textLabel(banner, "ItemName", UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0.92, 0.46), Color3.new(1, 1, 1), 2)
		local note = textLabel(root, "Note", UDim2.fromScale(0.5, 0.138), UDim2.fromScale(0.42, 0.03), Color3.fromRGB(235, 235, 235), 1.5)
		local keys = textLabel(root, "Keys", UDim2.fromScale(0.5, 0.972), UDim2.fromScale(0.5, 0.032), Color3.new(1, 1, 1), 1.5)
		keys.RichText = true
		root.Parent = screen
		local built: TryUi = { Root = root, Banner = banner, Top = top, Title = title, Note = note, Keys = keys }
		tryUi = built
		return built
	end

	local onTryBuy: () -> ()

	-- the gold price button: a copy of PriceBtn (its shine, gloss, outline, shadow) in gold with the coin
	local function buildTryBuy(): GuiButton?
		if tryBuy ~= nil or tryBuyProto == nil or offer == nil then
			return tryBuy
		end
		local button = (tryBuyProto :: GuiButton):Clone()
		button.Name = "TryBuyBtn"
		mark(button)
		local gradient = button:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			limeGradient = gradient.Color
			gradient.Color = GunPreviewScreen.TryOutGold
		end
		local outline = button:FindFirstChild("Outline")
		local line = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
		if line ~= nil then
			limeOutline = line.Color
			line.Color = Color3.fromRGB(255, 243, 176)
		end
		for _, child in button:GetChildren() do
			if child.ClassName == "UIShadow" then
				pcall(function()
					(child :: any).Color = Color3.fromRGB(122, 74, 0)
				end)
			end
		end
		local robux = Common.find(button, "Content.Robux")
		if robux ~= nil then
			for _, part in robux:GetChildren() do
				if part:IsA("ImageLabel") then
					if part.Name == "Icon" then
						part.Image = GunPreviewScreen.CoinImage
						part.ImageColor3 = Color3.new(1, 1, 1)
					else
						part.Visible = false -- the Robux glyph's drop and outline
					end
				end
			end
		end
		button.Visible = false
		button.Selectable = false -- the room's keys drive the gamepad (A buys: see the try-out input below)
		button.Parent = offer
		local handle = UiFx.Button(button, { HoverScale = 1.05, PressScale = 0.94 })
		table.insert(connections, handle.Activated:Connect(function()
			onTryBuy()
		end))
		tryBuy = button
		return button
	end

	local function paintTryBuy(view: TryOutButton)
		local run = tryOut
		local button = buildTryBuy()
		if button == nil or run == nil then
			return
		end
		run.Button = view
		local key = string.format("%s|%s|%s|%s", tostring(view.Visible), view.Text, tostring(view.Coin), view.Face)
		if run.Painted == key then
			return
		end
		run.Painted = key
		button.Visible = view.Visible
		local gradient = button:FindFirstChildOfClass("UIGradient")
		if gradient ~= nil then
			gradient.Color = if view.Face == "Green" and limeGradient ~= nil then limeGradient :: ColorSequence else GunPreviewScreen.TryOutGold
		end
		local outline = button:FindFirstChild("Outline")
		local line = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
		if line ~= nil then
			line.Color = if view.Face == "Green" and limeOutline ~= nil then limeOutline :: Color3 else Color3.fromRGB(255, 243, 176)
		end
		local price = Common.find(button, "Content.Price")
		local coin = Common.find(button, "Content.Robux")
		if price ~= nil and price:IsA("GuiObject") then
			Common.setLabel(price, view.Text)
			-- beside the coin at the design's place; alone, centred across the content
			price.Position = if view.Coin then UDim2.fromScale(0.694, 0.5) else UDim2.fromScale(0.5, 0.5)
			price.Size = if view.Coin then UDim2.fromScale(0.613, 0.962) else UDim2.fromScale(1, 0.962)
		end
		if coin ~= nil and coin:IsA("GuiObject") then
			coin.Visible = view.Coin
		end
	end

	local function shakeTryBuy()
		local button = tryBuy
		if button == nil or UiFx.IsReducedMotion() then
			return
		end
		local home = UDim2.new(button.Position.X.Scale, 0, button.Position.Y.Scale, 0)
		play(0, 0.36, function(alpha: number)
			button.Position = home + UDim2.fromOffset(math.sin(alpha * 0.36 * 52) * 9 * (1 - alpha), 0)
		end)
	end

	local function tryState(run: TryRun): TryOutState?
		local ok, state = pcall(run.Hooks.State)
		return if ok and type(state) == "table" then state else nil
	end

	-- the banner's lines, the note and the key bar (the device, the item, whether A can buy)
	local function paintTryText(state: TryOutState?)
		local ui = tryUi
		local run = tryOut
		if ui == nil or run == nil then
			return
		end
		local owned = state ~= nil and state.Owned and state.SkinOwned
		ui.Top.Text = GunPreviewScreen.tryOutBanner(owned)
		ui.Title.Text = run.Title
		local note = GunPreviewScreen.tryOutNote(run.Kind, run.CanFire)
		ui.Note.Text = note or ""
		ui.Note.Visible = note ~= nil
		local button = run.Button
		local canBuy = button ~= nil and button.Visible and button.Enabled
		local keys = GunPreviewScreen.tryOutKeys(device, run.CanFire, run.HasModel, canBuy)
		ui.Keys.Text = GunPreviewScreen.keysText(keys)
		ui.Keys.Visible = #keys > 0
	end

	local function syncTouch()
		if touch == nil then
			return
		end
		touch.Visible = device == "Touch"
		local run = tryOut
		local fires = run == nil or run.CanFire
		local holds = run == nil or run.HasModel
		for name, shown in { FireBtn = fires, ReloadBtn = fires, InspectBtn = holds } do
			local button = buttonChild(touch, name)
			if button ~= nil then
				button.Visible = shown
			end
		end
	end

	-- the try-out offer: one column, the price button over the view tile (a lone view: no tile); no gift, no tiles
	layoutTryOut = function()
		local run = tryOut
		if run == nil then
			return
		end
		for _, slot in slots do
			slot.Button.Visible = false
		end
		if viewBtn ~= nil then
			viewBtn.Visible = run.HasModel
			viewBtn.Position = UDim2.fromScale(0.5, tileY)
		end
		for _, button in { self.Buttons.Gift, self.Buttons.Price } do
			if button ~= nil then
				(button :: GuiButton).Visible = false
			end
		end
		local button = buildTryBuy()
		if button ~= nil then
			button.Position = UDim2.fromScale(0.5, priceRestY)
		end
	end

	-- the buy landed (the profile has the gun): OWNED!, the room's moment, the stars, UNLOCKED!, the message
	local function celebrateTryOut(run: TryRun)
		local celebrate = run.Hooks.Celebrate
		if celebrate ~= nil then
			pcall(celebrate)
		end
		self:Celebrate()
		self:SetKills(kills) -- the kills chip shows for a gun you own
		if screen ~= nil and screen:IsA("GuiObject") then
			pcall(StoreButtons.Slam, screen, "UNLOCKED!")
		end
		self:Notice(run.Plain .. " unlocked!", "Good")
		local ui = tryUi
		if ui ~= nil and not UiFx.IsReducedMotion() then
			local pop = ui.Banner:FindFirstChild("LobbyPop") :: UIScale?
			if pop == nil then
				local created = Instance.new("UIScale")
				created.Name = "LobbyPop"
				mark(created)
				created.Parent = ui.Banner
				pop = created
			end
			local scale = pop :: UIScale
			scale.Scale = 1.12
			tween(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		end
	end

	-- every frame while a try-out room is up: ownership (the buy landing), the wait for it, the button and the texts
	local function stepTryOut()
		local run = tryOut
		if run == nil or run.Closed or not opened then
			return
		end
		local state = tryState(run)
		if state == nil then
			return
		end
		local now = os.clock()
		if state.Owned and not run.Owned then
			run.Owned = true
			run.Awaiting = false
			run.BoughtAt = now
			celebrateTryOut(run)
		elseif not state.Owned and run.Owned then
			run.Owned = false
			run.BoughtAt = nil
		end
		if run.Awaiting and now - run.AwaitAt > GunPreviewScreen.BuyTimeout then
			run.Awaiting = false
			self:Notice("Purchase failed - try again", "Error")
		end
		local before = run.Painted
		paintTryBuy(GunPreviewScreen.tryOutButton(state, run.Awaiting, if run.BoughtAt ~= nil then now - run.BoughtAt else nil))
		local ui = tryUi
		if run.Painted ~= before or (ui ~= nil and ui.Top.Text ~= GunPreviewScreen.tryOutBanner(state.Owned and state.SkinOwned)) then
			paintTryText(state)
		end
	end

	onTryBuy = function()
		local run = tryOut
		if run == nil or run.Closed then
			return
		end
		local state = tryState(run)
		if state == nil or state.Owned or run.Awaiting or state.Phase == "Pending" then
			return
		end
		if state.Price == nil or (state.Price :: number) <= 0 then
			return
		end
		if not state.Ready then
			self:Notice("Your profile is still loading", "Error")
			shakeTryBuy()
			return
		end
		local short = GunPreviewScreen.shortText(state.Price, state.Coins)
		if short ~= nil then
			UiFx.PlaySound(UiFx.Sounds.Error)
			self:Notice(short, "Error")
			shakeTryBuy()
			return
		end
		local before = state.Phase
		local ok, problem = pcall(run.Hooks.Buy)
		if not ok then
			warn("[GunPreviewScreen] try-out buy failed: " .. tostring(problem))
		end
		local after = tryState(run)
		local phase = if after ~= nil then after.Phase else before
		if phase == "Pending" then
			run.Awaiting = true
			run.AwaitAt = os.clock()
		elseif before == "Confirm" and phase ~= "Confirm" then
			self:Notice("Please wait a moment", "Error") -- the lobby's request spacing (or the request didn't leave)
		end
		stepTryOut()
	end

	-- a refused buy (PurchaseResult): the lobby's reason, the shake; a granted one waits for the profile (stepTryOut)
	local function onTryResult(ok: boolean, text: string?, itemId: string?)
		local run = tryOut
		if run == nil or run.Closed or (itemId ~= nil and itemId ~= run.ItemId) or ok then
			return
		end
		run.Awaiting = false
		self:Notice(text or "Purchase failed", "Error")
		shakeTryBuy()
		stepTryOut()
	end

	-- gamepad: A buys (the room keeps the selection off the HUD; it doesn't bind A)
	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.ButtonA then
			return
		end
		-- (2026-11-12, audit client_ui_lobby#20) not while the Test Range is up (its HUD is this gui's Range frame): there
		-- A is JUMP, and BUY in the range has no confirm step, so only `processed` kept a jump from being a purchase
		local rangeFrame = gui:FindFirstChild("Range")
		if rangeFrame ~= nil and rangeFrame:IsA("GuiObject") and rangeFrame.Visible then
			return
		end
		local run = tryOut
		local button = if run ~= nil then run.Button else nil
		if run ~= nil and not run.Closed and opened and button ~= nil and button.Visible and button.Enabled and gui.Enabled then
			onTryBuy()
		end
	end))

	local function leaveTryOut()
		local run = tryOut
		tryOut = nil
		if run ~= nil then
			run.Closed = true
			local unsubscribe = run.Unsubscribe
			run.Unsubscribe = nil
			if unsubscribe ~= nil then
				pcall(unsubscribe)
			end
		end
		local ui = tryUi
		if ui ~= nil then
			ui.Root.Visible = false
		end
		if tryBuy ~= nil then
			(tryBuy :: GuiButton).Visible = false
		end
		for _, button in { self.Buttons.Gift, self.Buttons.Price, viewBtn } do
			if button ~= nil then
				(button :: GuiButton).Visible = true
			end
		end
		syncTouch()
	end

	local function enterTryOut(view: View)
		leaveTryOut()
		local hooks = view.TryOut
		local request = view.Bundle :: any
		local item = view.Bundle.Items[1]
		if hooks == nil or item == nil then
			return
		end
		local plain = Common.itemName(item.ItemId, ctx.Catalog)
		local skin = skinOf(item.SkinId)
		local skinName = if skin ~= nil and type(skin.DisplayName) == "string" then skin.DisplayName else nil
		local skinPart = if skinName ~= nil then (GunPreviewScreen.titles(plain, skinName)) else nil
		local run: TryRun = {
			Hooks = hooks,
			ItemId = item.ItemId,
			SkinId = item.SkinId,
			Plain = plain,
			Title = string.upper(plain) .. (if skinPart ~= nil then " · " .. skinPart else ""),
			Kind = if type(request.Kind) == "string" then request.Kind else "Gun",
			CanFire = request.CanFire ~= false,
			HasModel = request.HasModel ~= false,
			Owned = false,
			Awaiting = false,
			AwaitAt = 0,
			BoughtAt = nil,
			Closed = false,
			Unsubscribe = nil,
			Button = nil,
			Painted = nil,
		}
		local state = tryState(run)
		run.Owned = state ~= nil and state.Owned
		tryOut = run
		local results = hooks.Results
		if results ~= nil then
			local ok, unsubscribe = pcall(results, onTryResult)
			run.Unsubscribe = if ok and type(unsubscribe) == "function" then unsubscribe else nil
		end
		local ui = buildTryUi()
		if ui ~= nil then
			ui.Root.Visible = true
			ui.Banner.Position = BANNER_REST
		end
		syncTouch()
		layoutTryOut()
		if state ~= nil then
			paintTryBuy(GunPreviewScreen.tryOutButton(state, false, nil))
		end
		paintTryText(state)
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
		-- (2026-10-15) a try-out request turns the PREVIEW mode on; a bundle turns it off (the HUD as it always was)
		if view.TryOut ~= nil then
			enterTryOut(view)
		elseif tryOut ~= nil or tryUi ~= nil then
			leaveTryOut()
		end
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
				local run = tryOut
		local count = if newKills ~= nil and (run == nil or run.Owned) then newKills[item.ItemId] or 0 else nil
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
		syncTouch() -- (2026-10-15) the touch row; in try-out only the buttons the item can use
		if device ~= "Touch" then
			releaseFire()
		end
		if tryOut ~= nil then
			local run = tryOut :: TryRun
			paintTryText(tryState(run)) -- the key bar follows the device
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
			for _, name in { "GiftBtn", "PriceBtn", "TryBuyBtn", "ViewBtn" } do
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
		-- (2026-10-15) try-out: the banner drops in as the slit opens (0.34 s, PLAN M14)
		local ui = tryUi
		if tryOut ~= nil and ui ~= nil then
			slide(ui.Banner, BANNER_REST - UDim2.fromScale(0, 0.14), BANNER_REST, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.12))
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
		-- (2026-10-15) try-out: the room is leaving: no more polling or purchase answers here (the lobby keeps its own)
		local run = tryOut
		if run ~= nil then
			run.Closed = true
			local unsubscribe = run.Unsubscribe
			run.Unsubscribe = nil
			if unsubscribe ~= nil then
				pcall(unsubscribe)
			end
		end
		if UiFx.IsReducedMotion() then
			return
		end
		local ui = tryUi
		if run ~= nil and ui ~= nil then
			slide(ui.Banner, ui.Banner.Position, BANNER_REST - UDim2.fromScale(0, 0.14), TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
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
		stepTryOut() -- (2026-10-15) try-out: ownership, the button, the texts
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
			-- (2026-10-15) the try-out mode (the Weapons screen's PREVIEW)
			Mode = if tryOut ~= nil then "TryOut" else "Bundle",
			TryOut = (function(): { [string]: any }?
				local run = tryOut
				if run == nil then
					return nil
				end
				local ui = tryUi
				local button = tryBuy
				local view = run.Button
				local touchShown: { string } = {}
				for _, name in { "FireBtn", "ReloadBtn", "InspectBtn" } do
					local found = buttonChild(touch, name)
					if found ~= nil and found.Visible then
						table.insert(touchShown, name)
					end
				end
				return {
					ItemId = run.ItemId,
					SkinId = run.SkinId,
					Kind = run.Kind,
					CanFire = run.CanFire,
					HasModel = run.HasModel,
					Owned = run.Owned,
					Awaiting = run.Awaiting,
					Closed = run.Closed,
					Subscribed = run.Unsubscribe ~= nil,
					Banner = if ui ~= nil and ui.Root.Visible then ui.Top.Text else nil,
					Title = if ui ~= nil then ui.Title.Text else nil,
					Note = if ui ~= nil and ui.Note.Visible then ui.Note.Text else nil,
					Keys = if ui ~= nil and ui.Keys.Visible then ui.Keys.Text else nil,
					Button = if view ~= nil
						then { Visible = button ~= nil and button.Visible, Text = view.Text, Coin = view.Coin, Face = view.Face, Enabled = view.Enabled }
						else nil,
					GiftShown = self.Buttons.Gift ~= nil and (self.Buttons.Gift :: GuiButton).Visible,
					PriceShown = self.Buttons.Price ~= nil and (self.Buttons.Price :: GuiButton).Visible,
					ViewShown = viewBtn ~= nil and viewBtn.Visible,
					TouchShown = touchShown,
				}
			end)(),
		}
	end

	function self.Destroy(_self: Binder)
		releaseFire()
		-- (2026-10-15) try-out: its answers' subscription and its runtime parts
		leaveTryOut()
		if tryUi ~= nil then
			(tryUi :: TryUi).Root:Destroy()
			tryUi = nil
		end
		if tryBuy ~= nil then
			(tryBuy :: GuiButton):Destroy()
			tryBuy = nil
		end
		if tryBuyProto ~= nil then
			(tryBuyProto :: GuiButton):Destroy()
			tryBuyProto = nil
		end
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
