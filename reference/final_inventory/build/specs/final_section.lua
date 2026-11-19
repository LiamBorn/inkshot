------------------------------------------------------------------------------------------------
-- Final: the FinalInventory look (2026-11-04; Figma FInalInventory 1606:1144; plan reference/final_inventory/PLAN.md,
-- all 33 picks; contract reference/final_inventory/build/CONTRACT.md §4.6; binder InventoryController.InventoryScreenFinal;
-- record reference/final_inventory/build/specs/CHANGES.md; spec Tests/Inventory/InventoryModelFinal). One card per owned
-- item type in items() order, each in one of the user's five colours (D4); the pop-up's amounts (useCounts, D8) and its
-- CONTENTS list (D9, D20). Nothing above this section changed.
--   FinalColors[name] = { Face, Plate }   the five card colours: Grey, Green, Blue, Purple, Orange
--   FinalCardColor[id] = name            D4 (unknown crates Grey, unknown consumables Blue)
--   FinalTierOrder / FinalTierColor[tier]   D20: the list best first, Legendary Orange ... Common Grey
--   finalColor(item | id) -> { Name, Face, Plate }
--   finalSubtitle(item | id) -> string   "Weapon Skin Crate" / "Doubles XP for 30 min" / "Doubles coins for 30 min" /
--                                        "Swaps a weekly quest"
--   finalDesc(item | id) -> { line1, line2 }   a consumable's Desc panel ({ "", "" } for a crate)
--   finalAmounts(item | id, have?, opts?) -> { number }   the pop-up's buttons: useCounts' crate rule for crates and
--                                        boosts (x1, x5 once you own 5, your max up to 10 last: never an amount you
--                                        can't use, never two the same); Quest Reroll x1 only; have defaults to
--                                        item.Count. opts { Boosts, Now } (optional): a boost's amounts stop at the
--                                        uses that still add time before its 10 h cap, none once it's maxed (the
--                                        server refuses "Capped")
--   finalTiers(crateId, owned?) -> { FinalTier }   YOUR ODDS: the tiers best first (today's minTiers) with how many
--                                        you own, the colours, "2 skins · 1 owned", "6%" and the bar's share
--   finalCountText(n) -> string          "x12"
--   finalIcon(item | id) -> string?      crates: CrateIcons (Koi = the user's art); consumables: their Icon
------------------------------------------------------------------------------------------------

export type FinalColor = { Name: string, Face: Color3, Plate: Color3 }
export type FinalTier = {
	Tier: string, -- "Legendary"
	Label: string, -- "LEGENDARY"
	Color: Color3, -- the tier's face colour in the user's five: its text, bar and fill
	Plate: Color3,
	ColorName: string, -- "Orange"
	Skins: number, -- skins of this tier in the crate
	Owned: number, -- how many of them you own
	Chance: number, -- percent (6)
	Text: string, -- "6%"
	SkinsText: string, -- "2 skins · 1 owned"
	Fill: number, -- Chance / the crate's commonest tier (the bar's share), 0..1
}

local function finalPair(face: string, plate: string): any
	return table.freeze({ Face = Color3.fromHex(face), Plate = Color3.fromHex(plate) })
end

-- The frame's five card colours (Rectangle 10895 = the face, Rectangle 10894 = the plate; the preview's RANK).
InventoryModel.FinalColors = table.freeze({
	Grey = finalPair("#E9E9E9", "#4D4D4D"),
	Green = finalPair("#01F511", "#44BE5A"),
	Blue = finalPair("#0192F5", "#4467BE"),
	Purple = finalPair("#BC01F5", "#7844BE"),
	Orange = finalPair("#F58F01", "#C58C3C"),
})
-- D4: each item's colour.
InventoryModel.FinalCardColor = table.freeze({
	StreetPaint = "Grey",
	NeonArcade = "Green",
	CosmicVault = "Purple",
	KoiCrate = "Orange",
	XpBoost = "Blue",
	CoinBoost = "Blue",
	QuestReroll = "Blue",
})
-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin
-- (CrateConfig), so there is no Mythic row.
InventoryModel.FinalTierOrder = table.freeze({ "Legendary", "Epic", "Rare", "Uncommon", "Common" })
InventoryModel.FinalTierColor = table.freeze({
	Legendary = "Orange",
	Epic = "Purple",
	Rare = "Blue",
	Uncommon = "Green",
	Common = "Grey",
})
InventoryModel.FinalCrateSubtitle = "Weapon Skin Crate"

-- (id, kind) of an Item, a ConsumableDef or an id string; kind "Crate" | "Consumable"; (nil, nil) for anything else.
local function finalKind(item: any): (string?, string?)
	if type(item) == "string" then
		return item, if CrateConfig.IsCrate(item) then "Crate" else "Consumable"
	end
	if type(item) ~= "table" then
		return nil, nil
	end
	local id: string? = if type(item.Id) == "string" then item.Id else nil
	if item.Kind == "Crate" or item.Kind == "Consumable" then
		return id, item.Kind
	end
	if id ~= nil and CrateConfig.IsCrate(id) then
		return id, "Crate"
	end
	return id, "Consumable"
end

-- A consumable's boost ("Xp" | "Coins", nil for Quest Reroll) and its whole minutes per use (the item's own fields,
-- else its ConsumableConfig definition).
local function finalBoost(item: any, id: string?): (string?, number)
	local boost: any = if type(item) == "table" then item.Boost else nil
	local minutes: any = if type(item) == "table" then item.Minutes else nil
	if boost == nil and id ~= nil then
		local def = (InventoryModel.consumables().Items :: any)[id]
		if type(def) == "table" and def.Kind == "Boost" then
			boost = def.Boost
			minutes = if minutes ~= nil then minutes else def.Minutes
		end
	end
	local m = tonumber(minutes) or 30
	return (if boost == "Xp" or boost == "Coins" then boost else nil), math.max(1, math.floor(m + 0.5))
end

function InventoryModel.finalColor(item: any): FinalColor
	local id, kind = finalKind(item)
	local name: string? = if id ~= nil then (InventoryModel.FinalCardColor :: any)[id] else nil
	if name == nil then
		name = if kind == "Consumable" then "Blue" else "Grey"
	end
	local pair = (InventoryModel.FinalColors :: any)[name]
	return { Name = name :: string, Face = pair.Face, Plate = pair.Plate }
end

function InventoryModel.finalSubtitle(item: any): string
	local id, kind = finalKind(item)
	if kind == nil then
		return ""
	elseif kind == "Crate" then
		return InventoryModel.FinalCrateSubtitle
	end
	local boost, minutes = finalBoost(item, id)
	if boost == "Xp" then
		return "Doubles XP for " .. minutes .. " min"
	elseif boost == "Coins" then
		return "Doubles coins for " .. minutes .. " min"
	end
	return "Swaps a weekly quest"
end

function InventoryModel.finalDesc(item: any): { string }
	local id, kind = finalKind(item)
	if kind ~= "Consumable" then
		return { "", "" }
	end
	local boost, minutes = finalBoost(item, id)
	if boost == "Xp" then
		return { "Doubles XP", minutes .. " min each use" }
	elseif boost == "Coins" then
		return { "Doubles coins", minutes .. " min each use" }
	end
	return { "Swaps one", "weekly quest" }
end

-- Uses of a boost that still add time before its cap (math.huge without opts.Boosts, or for anything else).
local function finalRoom(boost: string?, minutes: number, opts: any): number
	if boost == nil or type(opts) ~= "table" or type(opts.Boosts) ~= "table" then
		return math.huge
	end
	local now = if type(opts.Now) == "number" then opts.Now else os.time()
	local left = math.max(0, math.floor(InventoryModel.boostUntil(opts.Boosts, boost) - now))
	local cap = InventoryModel.minBoostCap()
	if left >= cap - 1 then
		return 0 -- maxed (minButtons' "Maxed (10 h)")
	end
	return math.ceil((cap - left) / (minutes * 60))
end

function InventoryModel.finalAmounts(item: any, have: number?, opts: any?): { number }
	local n = count(if have ~= nil then have elseif type(item) == "table" then item.Count else 0)
	if n < 1 then
		return {}
	end
	local id, kind = finalKind(item)
	if kind == "Consumable" then
		local boost, minutes = finalBoost(item, id)
		if boost == nil then
			return { 1 } -- Quest Reroll: one at a time (the controller swaps the first unfinished quest)
		end
		n = math.min(n, finalRoom(boost, minutes, opts))
		if n < 1 then
			return {}
		end
	end
	return InventoryModel.useCounts(nil, n)
end

function InventoryModel.finalTiers(crateId: string, owned: { [string]: boolean }?): { FinalTier }
	local out: { FinalTier } = {}
	local crate = CrateConfig.ById[crateId]
	if crate == nil then
		return out
	end
	local top = 0
	for _, tier in InventoryModel.FinalTierOrder do
		local percent = (crate.Odds :: any)[tier]
		if type(percent) == "number" and #CrateConfig.skinsOf(crateId, tier) > 0 then
			top = math.max(top, percent)
		end
	end
	for _, tier in InventoryModel.FinalTierOrder do
		local percent = (crate.Odds :: any)[tier]
		local skins = CrateConfig.skinsOf(crateId, tier)
		if type(percent) == "number" and percent > 0 and #skins > 0 then
			local have = 0
			for _, skin in skins do
				if owned ~= nil and (owned :: any)[skin.SkinId] == true then
					have += 1
				end
			end
			local name = (InventoryModel.FinalTierColor :: any)[tier] :: string
			local pair = (InventoryModel.FinalColors :: any)[name]
			table.insert(out, {
				Tier = tier,
				Label = string.upper(tier),
				Color = pair.Face,
				Plate = pair.Plate,
				ColorName = name,
				Skins = #skins,
				Owned = have,
				Chance = percent,
				Text = InventoryModel.percentText(percent),
				SkinsText = #skins .. (if #skins == 1 then " skin" else " skins") .. InventoryModel.MinSep .. have .. " owned",
				Fill = if top > 0 then percent / top else 0,
			})
		end
	end
	return out
end

function InventoryModel.finalCountText(n: number): string
	return "x" .. tostring(count(n))
end

function InventoryModel.finalIcon(item: any): string?
	local id, kind = finalKind(item)
	if id == nil then
		return nil
	elseif kind == "Crate" then
		return (InventoryModel.CrateIcons :: any)[id]
	elseif type(item) == "table" and type(item.Icon) == "string" then
		return item.Icon
	end
	local def = (InventoryModel.consumables().Items :: any)[id]
	return if type(def) == "table" and type(def.Icon) == "string" then def.Icon else nil
end

