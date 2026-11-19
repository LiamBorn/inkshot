--!strict
--[[
	Rarity — the skin rarity tiers (weapon showroom, user request 2026-10-08; plan in
	reference/weapon_showroom/PLAN.md §6). Five tiers, 1 to 5 stars. Legendary is the reference video's coral red.
	ItemCatalog SKINS entries name their tier in `Rarity`. Pure data.

	  Rarity.Order                 tier ids, Common first
	  Rarity.Tiers[id] -> Tier     DisplayName, Stars (1-5), Color (stars, skin name, glow)
	  Rarity.get(id?) -> Tier      unknown or nil ids fall back to Common
]]

export type TierId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type Tier = {
	Id: TierId,
	DisplayName: string,
	Stars: number,
	Color: Color3,
}

local function tier(id: TierId, stars: number, color: Color3): Tier
	return table.freeze({ Id = id, DisplayName = id, Stars = stars, Color = color })
end

local Rarity = {}

Rarity.Order = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { TierId })

Rarity.Tiers = table.freeze({
	Common = tier("Common", 1, Color3.fromRGB(180, 186, 196)),
	Uncommon = tier("Uncommon", 2, Color3.fromRGB(112, 214, 120)),
	Rare = tier("Rare", 3, Color3.fromRGB(90, 160, 255)),
	Epic = tier("Epic", 4, Color3.fromRGB(184, 110, 255)),
	Legendary = tier("Legendary", 5, Color3.fromRGB(232, 96, 104)),
} :: { [string]: Tier })

function Rarity.get(id: string?): Tier
	if id ~= nil then
		local found = Rarity.Tiers[id]
		if found ~= nil then
			return found
		end
	end
	return Rarity.Tiers.Common
end

return table.freeze(Rarity)
