--!strict
--[[
	ShopModel — the weapon shop / weapon picker (WeaponShopScreen) as data, pure: category tabs, the
	Owned / For Sale / Premium grids, the card button (EQUIPPED / EQUIP / BUY / CONFIRM / BUYING / NEED /
	LEVEL / SOON), affordability, the purchase round trip, weapons collected and net worth.

	Modes: "Shop" (from the lobby: every wave H item; Owned = owned weapons, For Sale = the others) and
	"Picker" (from the loadout editor: only the OWNED items that fit the edited slot). Grid entries are
	weapons in their default skin (skins are picked on the card once more than the default exists).
	Premium holds premium items once the catalog has some (Pricing.Premium); none exist yet (the screen's
	NORMAL CHEST slots are "soon" meanwhile). Prices are injected (Pricing) so the screen reads them from
	ItemCatalog the way the catalog provides them; the server (InventoryService) prices and validates every
	purchase.
	Tabs (Figma Group 364, 2026-10-05): RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC. The game has no SMG yet:
	the shop leaves a tab no item belongs to out of its tabs (ShopModel.offered) and the screen shows it as
	"soon"; the Ink Pistol is in MISC (the user's choice).
]]

local LoadoutRules = require(script.Parent.LoadoutRules)
local ProfileAdapter = require(script.Parent.ProfileAdapter)

type LobbyData = ProfileAdapter.LobbyData
type Loadout = LoadoutRules.Loadout
type SlotName = LoadoutRules.SlotName

export type Category = string -- "Rifles" | "SMGs" | "Shotguns" | "Snipers" | "Misc"
export type Group = "Owned" | "ForSale" | "Premium"
export type Mode = "Shop" | "Picker"

export type Entry = {
	ItemId: string,
	SkinId: string,
	Group: Group,
	Owned: boolean, -- the weapon (Owned / ForSale) or the skin (Premium) is owned
	Price: number?, -- coins; nil = not for sale (or unknown)
}

-- (2026-11-13, audit Modular client_ui_lobby#37) what a buy press needs: the item and skin (an Entry is one too); the
-- price is the server's and ownership is the profile's, never the request's
export type BuyRef = { ItemId: string, SkinId: string }

export type Grid = { Owned: { Entry }, ForSale: { Entry }, Premium: { Entry } }

export type Pricing = {
	ItemPrice: (itemId: string) -> number?,
	SkinPrice: (itemId: string, skinId: string) -> number?,
	UnlockLevel: ((itemId: string) -> number?)?,
	-- premium entries of an item (future premium skins / items): { SkinId, Price? }; nil = none
	Premium: ((itemId: string) -> { { SkinId: string, Price: number? } })?,
}

export type Context = {
	Mode: Mode,
	Slot: SlotName?, -- Picker: the edited slot
	Weapons: { [string]: any }?, -- WeaponConfig.Weapons
	Pricing: Pricing,
	SortOrder: ((itemId: string) -> number?)?,
}

export type PurchasePhase = "Idle" | "Confirm" | "Pending"

export type Purchase = {
	Phase: PurchasePhase,
	ItemId: string?,
	SkinId: string?,
	Until: number, -- Confirm: the confirm window ends; Pending: the answer times out
}

export type ButtonKind = "Equipped" | "Equip" | "Buy" | "Confirm" | "Pending" | "Poor" | "Locked" | "Unavailable"

export type ButtonView = { Kind: ButtonKind, Text: string, Enabled: boolean }

local ShopModel = {}

ShopModel.Categories = table.freeze({ "Rifles", "SMGs", "Shotguns", "Snipers", "Misc" } :: { Category })
ShopModel.TabButtons = table.freeze({
	Rifles = "RiflesBtn",
	SMGs = "SmgsBtn",
	Shotguns = "ShotgunsBtn",
	Snipers = "SnipersBtn",
	Misc = "MiscBtn",
} :: { [Category]: string })
ShopModel.RowSize = 3 -- slots per row of the screen's weapon list (the designer's FOR SALE grid)
ShopModel.ConfirmWindow = 3 -- seconds a BUY waits for its confirming press
ShopModel.PurchaseTimeout = 8 -- seconds without the profile showing the item: failed

-- stylua: ignore
local FALLBACK_CATEGORY: { [string]: Category } = {
	InkAK = "Rifles", InkBurstRifle = "Rifles",
	InkShotgun = "Shotguns",
	InkSniper = "Snipers",
	InkPistol = "Misc", InkRPG = "Misc", InkGrenade = "Misc",
}

local function isCategory(value: any): boolean
	return type(value) == "string" and table.find(ShopModel.Categories, value :: any) ~= nil
end

function ShopModel.categoryOf(itemId: string, weapons: { [string]: any }?): Category
	local definition = if weapons ~= nil then weapons[itemId] else nil
	local own = if type(definition) == "table" then definition.ShopCategory or definition.Category else nil
	if isCategory(own) then
		return own :: Category
	end
	return FALLBACK_CATEGORY[itemId] or "Misc"
end

-- "1,250"
function ShopModel.formatCoins(amount: number): string
	local whole = math.floor(math.max(0, amount) + 0.5)
	local text = tostring(whole)
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return formatted
end

-- Compact counts for chips: 999, 1.2K, 34K, 1.5M.
function ShopModel.formatCount(count: number): string
	local n = math.max(0, math.floor(count))
	if n < 1000 then
		return tostring(n)
	elseif n < 10000 then
		return string.format("%.1fK", math.floor(n / 100) / 10)
	elseif n < 1000000 then
		return string.format("%dK", math.floor(n / 1000))
	end
	return string.format("%.1fM", math.floor(n / 100000) / 10)
end

local function pricedEntry(itemId: string, skinId: string, group: Group, owned: boolean, price: number?): Entry
	return { ItemId = itemId, SkinId = skinId, Group = group, Owned = owned, Price = price }
end

local function itemsOf(category: Category, ctx: Context): { string }
	local list: { string } = {}
	for _, id in LoadoutRules.items(ctx.Weapons, ctx.SortOrder) do
		if ShopModel.categoryOf(id, ctx.Weapons) == category then
			if ctx.Mode ~= "Picker" or LoadoutRules.slotOf(id, ctx.Weapons) == ctx.Slot then
				table.insert(list, id)
			end
		end
	end
	return list
end

-- The three groups of a category tab.
function ShopModel.grid(data: LobbyData, category: Category, ctx: Context): Grid
	local grid: Grid = { Owned = {}, ForSale = {}, Premium = {} }
	for _, id in itemsOf(category, ctx) do
		local owned = ProfileAdapter.owns(data, id, nil)
		if owned then
			table.insert(grid.Owned, pricedEntry(id, LoadoutRules.DefaultSkin, "Owned", true, nil))
		elseif ctx.Mode == "Shop" then
			table.insert(grid.ForSale, pricedEntry(id, LoadoutRules.DefaultSkin, "ForSale", false, ctx.Pricing.ItemPrice(id)))
		end
		local premium = ctx.Pricing.Premium
		if ctx.Mode == "Shop" and premium ~= nil then
			for _, offer in premium(id) do
				local skin = LoadoutRules.normalSkin(offer.SkinId)
				table.insert(grid.Premium, pricedEntry(id, skin, "Premium", ProfileAdapter.owns(data, id, skin), offer.Price))
			end
		end
	end
	return grid
end

-- Whether any item of the game belongs to a category (SMGS: none yet, its tab is "soon").
function ShopModel.offered(category: Category, weapons: { [string]: any }?, sortOrder: ((itemId: string) -> number?)?): boolean
	for _, id in LoadoutRules.items(weapons, sortOrder) do
		if ShopModel.categoryOf(id, weapons) == category then
			return true
		end
	end
	return false
end

-- Tabs that have something to show in this mode (the shop: every tab some item belongs to).
function ShopModel.tabs(data: LobbyData, ctx: Context): { Category }
	local list: { Category } = {}
	for _, category in ShopModel.Categories do
		if ctx.Mode == "Shop" then
			if ShopModel.offered(category, ctx.Weapons, ctx.SortOrder) then
				table.insert(list, category)
			end
		else
			local grid = ShopModel.grid(data, category, ctx)
			if #grid.Owned > 0 then
				table.insert(list, category)
			end
		end
	end
	return list
end

-- The first entry of a grid (Owned, then For Sale, then Premium), or the one matching itemId / skinId.
function ShopModel.find(grid: Grid, itemId: string?, skinId: string?): Entry?
	for _, group in { grid.Owned, grid.ForSale, grid.Premium } do
		for _, entry in group do
			if itemId == nil or (entry.ItemId == itemId and (skinId == nil or entry.SkinId == skinId)) then
				return entry
			end
		end
	end
	return nil
end

-- The loadout slot an entry equips into and the skin it shows there.
function ShopModel.isEquipped(entry: Entry, loadout: Loadout, weapons: { [string]: any }?): boolean
	local slot = LoadoutRules.slotOf(entry.ItemId, weapons)
	if slot == nil or LoadoutRules.itemIn(loadout, slot) ~= entry.ItemId then
		return false
	end
	if entry.Group == "Premium" then
		return LoadoutRules.skinIn(loadout, slot) == entry.SkinId
	end
	return true
end

function ShopModel.affordable(price: number?, coins: number): boolean
	return price ~= nil and price >= 0 and coins >= price
end

export type ButtonContext = {
	Data: LobbyData,
	Loadout: Loadout, -- the loadout an EQUIP changes (Shop: the selected one; Picker: the edited one)
	Weapons: { [string]: any }?,
	Purchase: Purchase,
	UnlockLevel: number?, -- of the entry's item (ForSale entries without a price)
}

function ShopModel.button(entry: Entry, ctx: ButtonContext): ButtonView
	local purchase = ctx.Purchase
	local mine = purchase.ItemId == entry.ItemId and purchase.SkinId == entry.SkinId
	if entry.Owned then
		local weaponOwned = ProfileAdapter.owns(ctx.Data, entry.ItemId, nil)
		if not weaponOwned then
			return { Kind = "Unavailable", Text = "OWNED", Enabled = false }
		end
		if ShopModel.isEquipped(entry, ctx.Loadout, ctx.Weapons) then
			return { Kind = "Equipped", Text = "EQUIPPED", Enabled = false }
		end
		return { Kind = "Equip", Text = "EQUIP", Enabled = true }
	end
	if mine and purchase.Phase == "Pending" then
		return { Kind = "Pending", Text = "BUYING...", Enabled = false }
	end
	local price = entry.Price
	if price == nil or price <= 0 then
		local level = ctx.UnlockLevel
		if entry.Group ~= "Premium" and level ~= nil and level > ctx.Data.Level then
			return { Kind = "Locked", Text = "LEVEL " .. tostring(level), Enabled = false }
		end
		return { Kind = "Unavailable", Text = "SOON", Enabled = false }
	end
	if not ShopModel.affordable(price, ctx.Data.Coins) then
		return { Kind = "Poor", Text = "NEED " .. ShopModel.formatCoins(price), Enabled = false }
	end
	if mine and purchase.Phase == "Confirm" then
		return { Kind = "Confirm", Text = "CONFIRM " .. ShopModel.formatCoins(price) .. "?", Enabled = true }
	end
	return { Kind = "Buy", Text = "BUY  " .. ShopModel.formatCoins(price), Enabled = true }
end

------------------------------------------------------------------------------------------------
-- Purchase round trip: BUY -> CONFIRM (second press within ConfirmWindow) -> request -> the profile
-- shows the item (Done) / a refusal or PurchaseTimeout (Failed).
------------------------------------------------------------------------------------------------

function ShopModel.idle(): Purchase
	return { Phase = "Idle", ItemId = nil, SkinId = nil, Until = 0 }
end

-- A press on the card's BUY / CONFIRM button. Returns the new state and whether to send the request.
function ShopModel.press(purchase: Purchase, entry: BuyRef, now: number): (Purchase, boolean)
	if purchase.Phase == "Pending" then
		return purchase, false
	end
	local same = purchase.ItemId == entry.ItemId and purchase.SkinId == entry.SkinId
	if purchase.Phase == "Confirm" and same and now <= purchase.Until then
		return { Phase = "Pending", ItemId = entry.ItemId, SkinId = entry.SkinId, Until = now + ShopModel.PurchaseTimeout }, true
	end
	return { Phase = "Confirm", ItemId = entry.ItemId, SkinId = entry.SkinId, Until = now + ShopModel.ConfirmWindow }, false
end

export type Outcome = "Done" | "Failed" | "Expired"

-- Advances the purchase with the latest profile and clock. Outcome: Done (the profile owns it),
-- Failed (no answer in time), Expired (the confirm window closed); nil = nothing happened.
function ShopModel.resolve(purchase: Purchase, data: LobbyData, now: number): (Purchase, Outcome?)
	local itemId = purchase.ItemId
	if purchase.Phase == "Pending" and itemId ~= nil then
		local skin = purchase.SkinId
		local owned = if skin ~= nil and skin ~= LoadoutRules.DefaultSkin
			then ProfileAdapter.owns(data, itemId, skin)
			else ProfileAdapter.owns(data, itemId, nil)
		if owned then
			return ShopModel.idle(), "Done"
		elseif now > purchase.Until then
			return ShopModel.idle(), "Failed"
		end
	elseif purchase.Phase == "Confirm" and now > purchase.Until then
		return ShopModel.idle(), "Expired"
	end
	return purchase, nil
end

-- A refusal from the server (or a failed send) ends a pending purchase.
function ShopModel.refuse(purchase: Purchase): Purchase
	if purchase.Phase == "Pending" then
		return ShopModel.idle()
	end
	return purchase
end

------------------------------------------------------------------------------------------------
-- Collection and value
------------------------------------------------------------------------------------------------

-- Weapons collected: (owned wave H items, all wave H items).
function ShopModel.collected(data: LobbyData, weapons: { [string]: any }?): (number, number)
	local owned, total = 0, 0
	for _, id in LoadoutRules.items(weapons, nil) do
		total += 1
		if ProfileAdapter.owns(data, id, nil) then
			owned += 1
		end
	end
	return owned, total
end

-- The profile's net worth: the server's value when the view has one, else the sum of the prices of
-- what it owns (value = price until a RAP system exists, WAVE_H §4.5).
function ShopModel.netWorth(data: LobbyData, pricing: Pricing): number
	local server = data.NetWorth
	if server ~= nil then
		return server
	end
	local total = 0
	for itemId, skins in data.Owned do
		for skin in skins do
			local price = if skin == LoadoutRules.DefaultSkin then pricing.ItemPrice(itemId) else pricing.SkinPrice(itemId, skin)
			if price ~= nil and price > 0 then
				total += price
			end
		end
	end
	return total
end

return ShopModel
