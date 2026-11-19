--!strict
--[[
	BundleCatalog — the Robux skin bundles (weapon showroom, user request 2026-10-08; plan in
	reference/weapon_showroom/PLAN.md §§2, 9, 10). Read by the server's StoreService (prompts, receipts, sale
	windows) and by the client (the bundle card MonetizationPackScreen and the showroom GunPreviewScreen).

	Product ids come from the Creator Dashboard (Monetization > Developer Products of this experience):
	ProductId is the "buy for me" product, GiftProductId the "gift" product at the same price. 0 means the product
	isn't created yet: the bundle still shows, but it can't be bought or gifted (StoreService refuses, reason
	"NoProduct").

	Every skin in Items is an ItemCatalog SKINS entry with BundleId = the bundle's Id and Premium = true.

	  BundleCatalog.Order                         bundle ids, newest first
	  BundleCatalog.Bundles[id] -> Bundle
	  BundleCatalog.get(id?) -> Bundle?
	  BundleCatalog.isOnSale(bundle, now) -> boolean       StartsAt <= now < EndsAt
	  BundleCatalog.isNew(bundle, now) -> boolean          now < NewUntil (default StartsAt + NewDays)
	  BundleCatalog.secondsLeft(bundle, now) -> number     >= 0
	  BundleCatalog.formatCountdown(seconds) -> string     "100D 00H 43M 23S" (the card's format)
	  BundleCatalog.ofSkin(skinId) -> Bundle?
	  BundleCatalog.ofProduct(productId) -> (Bundle?, "Buy" | "Gift" | nil)
]]

export type Item = {
	ItemId: string, -- the weapon (ItemCatalog item id)
	SkinId: string, -- the skin (ItemCatalog SKINS id)
}

export type Bundle = {
	Id: string,
	DisplayName: string, -- the card's Title
	CardImage: string, -- the card's Render picture
	ValueText: string, -- the card's ValueLabel
	Items: { Item }, -- in showroom tile order
	ProductId: number, -- 0 = not created yet
	GiftProductId: number, -- 0 = not created yet
	StartsAt: number, -- unix seconds (UTC)
	EndsAt: number, -- unix seconds (UTC), exclusive
	NewUntil: number?, -- unix seconds; default StartsAt + NewDays
	Limited: boolean, -- sold once; every copy gets a serial number
}

local DAY = 86400

local BundleCatalog = {}

BundleCatalog.NewDays = 7

BundleCatalog.Bundles = table.freeze({
	TestBundle = table.freeze({
		Id = "TestBundle",
		DisplayName = "KOI SKIN BUNDLE", -- (audit 2026-11-13, round 4) the player-facing name (was the 10-08 placeholder "TEST BUNDLE"; the Id stays)
		CardImage = "rbxassetid://140281075155576", -- the chest from the designer's card (Figma ChestSingle)
		ValueText = "4x Value",
		Items = table.freeze({
			table.freeze({ ItemId = "InkAK", SkinId = "InkAK_Koi" }),
			table.freeze({ ItemId = "InkPistol", SkinId = "InkPistol_Koi" }),
		}),
		ProductId = 3730873410, -- (audit 2026-11-13, round 4) "Koi Skin Bundle" (created 2026-11-13)
		GiftProductId = 3730873447, -- (audit 2026-11-13, round 4) "Gift: Koi Skin Bundle"
		StartsAt = 1791417600, -- 2026-10-08 00:00 UTC
		EndsAt = 1791417600 + 100 * DAY, -- the card's "100D"
		NewUntil = nil,
		Limited = true,
	}),
} :: { [string]: Bundle })

BundleCatalog.Order = table.freeze({ "TestBundle" })

function BundleCatalog.get(id: string?): Bundle?
	if id == nil then
		return nil
	end
	return BundleCatalog.Bundles[id]
end

function BundleCatalog.isOnSale(bundle: Bundle, now: number): boolean
	return now >= bundle.StartsAt and now < bundle.EndsAt
end

function BundleCatalog.isNew(bundle: Bundle, now: number): boolean
	local untilAt = bundle.NewUntil or (bundle.StartsAt + BundleCatalog.NewDays * DAY)
	return now >= bundle.StartsAt and now < untilAt
end

function BundleCatalog.secondsLeft(bundle: Bundle, now: number): number
	return math.max(0, bundle.EndsAt - now)
end

function BundleCatalog.formatCountdown(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local days = s // DAY
	local hours = (s % DAY) // 3600
	local minutes = (s % 3600) // 60
	return string.format("%dD %02dH %02dM %02dS", days, hours, minutes, s % 60)
end

function BundleCatalog.ofSkin(skinId: string): Bundle?
	for _, id in BundleCatalog.Order do
		local bundle = BundleCatalog.Bundles[id]
		for _, item in bundle.Items do
			if item.SkinId == skinId then
				return bundle
			end
		end
	end
	return nil
end

function BundleCatalog.ofProduct(productId: number): (Bundle?, ("Buy" | "Gift")?)
	if productId == 0 then
		return nil, nil
	end
	for _, id in BundleCatalog.Order do
		local bundle = BundleCatalog.Bundles[id]
		if bundle.ProductId == productId then
			return bundle, "Buy"
		elseif bundle.GiftProductId == productId then
			return bundle, "Gift"
		end
	end
	return nil, nil
end

return table.freeze(BundleCatalog)
