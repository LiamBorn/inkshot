--!strict
--[[
	CrateConfig — skin crates (skin crates build, lead, 2026-10-12; reference/skin_crates/PLAN.md and
	build/CONTRACT.md §2). Pure data, deep-frozen.

	User decisions (2026-10-12):
	  * crates open only in the lobby; every lobby player watches (CrateController / CrateStage);
	  * a crate rolls Mythic only if its pool holds a Mythic skin. None does yet, so no crate can roll Mythic;
	  * a duplicate skin refunds half the crate's Value in coins (RefundFraction);
	  * no pity; the seam glow hints the rarity during the charge; all crates of one opening open together;
	  * admin commands give and open crates; players open their own from the Inventory (below) and buy NeonArcade /
	    CosmicVault with gems in the Shop (Shop v2) (audit 2026-11-13, round 5: server_meta#55): this said "no shop, no player request".
	(2026-10-13, InkShot Inventory build) players open their crates from the Inventory (RequestOpenCrate, CrateService);
	MenuLead is that opening's start delay.

	  CrateConfig.Tiers                 tier ids, Common first (Mythic last; Rarity.lua has no Mythic yet)
	  CrateConfig.List / ById           the crates (SortOrder order)
	  CrateConfig.Skins / SkinById      every crate skin (SkinId = "<ItemId>_<Name without spaces/dashes>")
	  CrateConfig.IsCrate(id) -> boolean
	  CrateConfig.oddsOf(crateId) -> { {Tier, Percent} }   only tiers the crate has skins for, Common first
	  CrateConfig.skinsOf(crateId, tier) -> { Skin }
	  CrateConfig.refundOf(crateId) -> number               coins for a duplicate
	  CrateConfig.finalOdds(crateId) -> { FinalOdd }         (audit 2026-11-12, D5) every final outcome's chance: one row per
	                                                         skin { SkinId, ItemId, Name, Tier, Percent } in roll order
	                                                         (tiers Common first, then the crate's skin order); Percent =
	                                                         tier percent / that tier's skins in the crate (0..100,
	                                                         unrounded; the rows sum to 100). CrateService.CrateRoll draws
	                                                         from exactly these rows; a duplicate pays refundOf instead.
	  CrateConfig.tierOrder(tier) -> number                 1 (Common) .. 6 (Mythic)
	  Crate.Style                                           "Default" or "Koi" (2026-10-12: the Koi Crate's own opening, PLAN §14)
	Skin.Look is the PLACEHOLDER look (SkinLook Configurations "Ivory" / "Dark"); every skin gets its own model and
	VFX later (user decision D10), which replaces it.
]]

export type Tier = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type PartLook = { Color: Color3, Material: string }
export type Skin = {
	SkinId: string,
	ItemId: string,
	Name: string,
	Rarity: Tier,
	CrateId: string,
	SortOrder: number,
	Look: { Ivory: PartLook, Dark: PartLook },
}
-- (audit 2026-11-12, D5) one final outcome of a crate and its chance (percent of 100)
export type FinalOdd = { SkinId: string, ItemId: string, Name: string, Tier: Tier, Percent: number }

export type Crate = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Accent: Color3, -- landing ink, marker, seam before the climb
	Accent2: Color3,
	Value: number, -- placeholder shop price (coins); a duplicate refunds Value * RefundFraction
	SortOrder: number,
	Style: string, -- the opening animation: "Default" (Part-built placeholder crates) or "Koi" (the user's chest model)
	Icon: string, -- (audit 2026-11-12, modular / client_ui_meta#34) the crate's picture: the one copy (Inventory, crate opening)
	Rarity: Tier, -- (audit 2026-11-12, modular) the tier colour of the crate's card
	Odds: { [Tier]: number }, -- percent; sums to 100; only tiers with skins
	Skins: { Skin },
}

local CrateConfig = {}

CrateConfig.Tiers = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } :: { Tier })
CrateConfig.RefundFraction = 0.5
CrateConfig.MaxOpen = 10 -- crates per opening
CrateConfig.MaxOwned = 999 -- per crate type
CrateConfig.MaxGive = 100 -- admin `crate` per call
CrateConfig.LogSize = 50 -- profile CrateLog entries kept
CrateConfig.FeedTier = 5 -- Legendary and up post the server-wide "unboxed" line
-- (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/PLAN.md §6, D4) an opening from the Inventory
-- (RequestOpenCrate) starts MenuLead seconds after the server answers instead of Timing.StartDelay, so the opener's
-- splat wipe is covered when the marker ring appears; the admin `opencrate` keeps StartDelay.
CrateConfig.MenuLead = 1.6
-- (Lobby Minimal C11, 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md, build/crates/CHANGES.md) the opener
-- reads the results in the 2-D crate frame and may open more at once: a new opening while their plate show still runs
-- is queued behind it (StartAt = the running show's end) unless that show ends more than QueueMax seconds from now
-- (one queued show). CrateService passes it to CrateCore; 0 = one opening per player until its show ends (as before).
CrateConfig.QueueMax = 12

-- Show timing (seconds), shared by the server busy lock and the client show (CrateMath).
CrateConfig.Timing = table.freeze({
	StartDelay = 0.35, -- StartAt = server now + StartDelay (payload travel time)
	Stagger = 0.09, -- between drops, middle first
	Lead = 0.1, -- marker before the fall
	Fall = 0.55,
	Settle = 0.55, -- after the last landing, before the charge
	Charge = 1.9,
	Thumps = table.freeze({ 0.35, 0.95, 1.5 }), -- into the charge
	Hold = 3.4,
	HoldBig = 4.4, -- best tier Legendary or up
	Collect = 0.5,
	Melt = 0.6,
	Tail = 0.3,
})

local hex = Color3.fromHex
local function look(ivory: string, dark: string, ivoryMaterial: string?, darkMaterial: string?)
	return table.freeze({
		Ivory = table.freeze({ Color = hex(ivory), Material = ivoryMaterial or "SmoothPlastic" }),
		Dark = table.freeze({ Color = hex(dark), Material = darkMaterial or "SmoothPlastic" }),
	})
end

local function idOf(itemId: string, name: string): string
	return itemId .. "_" .. (string.gsub(name, "[%s%-]", ""))
end

local DEFS: { any } = {
	{
		Id = "StreetPaint", DisplayName = "Street Paint Crate", ShortName = "Street Paint",
		Accent = "#C6FF3D", Accent2 = "#FF4FA3", Value = 1500,
		Icon = "rbxassetid://103799298909626", Rarity = "Common", -- (audit 2026-11-12, modular)
		Odds = { Common = 52, Uncommon = 27, Rare = 13, Epic = 6, Legendary = 2 },
		Skins = {
			{ "InkPistol", "Primer Grey", "Common", look("#8D929B", "#5D6169") },
			{ "InkShotgun", "Traffic Cone", "Common", look("#FF7A1A", "#FFFFFF") },
			{ "InkBurstRifle", "Brick Red", "Common", look("#B5452F", "#6E2216") },
			{ "InkAK", "Chalk", "Common", look("#ECEBE4", "#A9A79C") },
			{ "InkAK", "Drip Stripes", "Uncommon", look("#1F2430", "#C6FF3D") },
			{ "InkSniper", "Checker Tag", "Uncommon", look("#F4F4F4", "#111111") },
			{ "InkPistol", "Stencil", "Uncommon", look("#2A2F3A", "#FF4FA3") },
			{ "InkShotgun", "Bubble Letters", "Rare", look("#FF4FA3", "#3DF0FF", "SmoothPlastic", "Neon") },
			{ "InkRPG", "Hazard Tape", "Rare", look("#FFD400", "#151515", "DiamondPlate") },
			{ "InkBurstRifle", "Throw-Up", "Epic", look("#7B2CFF", "#C6FF3D", "SmoothPlastic", "Neon") },
			{ "InkAK", "Wildstyle", "Legendary", look("#FF4FA3", "#3DF0FF", "Foil", "Neon") },
			{ "InkSniper", "Masterpiece", "Legendary", look("#FFD400", "#FF3D6E", "Foil", "Neon") },
		},
	},
	{
		Id = "NeonArcade", DisplayName = "Neon Arcade Crate", ShortName = "Neon Arcade",
		Accent = "#2EF2FF", Accent2 = "#FF38D1", Value = 3000,
		Icon = "rbxassetid://103735045190258", Rarity = "Uncommon", -- (audit 2026-11-12, modular)
		Odds = { Common = 45, Uncommon = 28, Rare = 15, Epic = 8, Legendary = 4 },
		Skins = {
			{ "InkPistol", "Cabinet Black", "Common", look("#24242C", "#0F0F14") },
			{ "InkAK", "Button Blue", "Common", look("#2F6DFF", "#16348A") },
			{ "InkShotgun", "Joystick Red", "Common", look("#E8323C", "#7D1218") },
			{ "InkSniper", "Token Gold", "Common", look("#D6A733", "#7A5A12", "Metal", "Metal") },
			{ "InkBurstRifle", "Scanline", "Uncommon", look("#13131C", "#2EF2FF", "SmoothPlastic", "Neon") },
			{ "InkAK", "Pixel Camo", "Uncommon", look("#5B2BD6", "#2EF2FF") },
			{ "InkRPG", "Grid Runner", "Uncommon", look("#0D0D1A", "#FF38D1", "SmoothPlastic", "Neon") },
			{ "InkShotgun", "Neon Tube", "Rare", look("#0B0B12", "#2EF2FF", "Glass", "Neon") },
			{ "InkPistol", "Holo Chip", "Rare", look("#9FF7FF", "#E7A8FF", "Foil", "Foil") },
			{ "InkSniper", "Synthwave", "Epic", look("#FF38D1", "#2EF2FF", "SmoothPlastic", "Neon") },
			{ "InkAK", "Hi-Score", "Legendary", look("#0B0B12", "#FF38D1", "Glass", "Neon") },
			{ "InkBurstRifle", "Overclock", "Legendary", look("#0B0B12", "#4FE36B", "Glass", "Neon") },
		},
	},
	{
		Id = "CosmicVault", DisplayName = "Cosmic Vault Crate", ShortName = "Cosmic Vault",
		Accent = "#FFD166", Accent2 = "#8A5CFF", Value = 6000,
		Icon = "rbxassetid://78237156454492", Rarity = "Epic", -- (audit 2026-11-12, modular)
		Odds = { Common = 35, Uncommon = 30, Rare = 18, Epic = 11, Legendary = 6 },
		Skins = {
			{ "InkPistol", "Moon Dust", "Common", look("#C9C6D6", "#7F7B91", "Slate") },
			{ "InkShotgun", "Night Sky", "Common", look("#1D2350", "#0B0E26") },
			{ "InkAK", "Comet Grey", "Common", look("#7D8597", "#40465A") },
			{ "InkRPG", "Satellite", "Common", look("#F2F2F2", "#9AA0AD", "Metal") },
			{ "InkBurstRifle", "Starfield", "Uncommon", look("#0D1030", "#FFFFFF", "SmoothPlastic", "Neon") },
			{ "InkSniper", "Orbit Rings", "Uncommon", look("#151A3D", "#8A5CFF", "SmoothPlastic", "Neon") },
			{ "InkPistol", "Aurora", "Uncommon", look("#0B1A3A", "#4FE36B", "SmoothPlastic", "Neon") },
			{ "InkAK", "Meteorite", "Rare", look("#3B3330", "#FF7A1A", "Slate", "Neon") },
			{ "InkShotgun", "Gilded Comet", "Rare", look("#E0A92A", "#1D2350", "Foil") },
			{ "InkPistol", "Supernova", "Epic", look("#FF5EC4", "#FFE066", "Foil", "Neon") },
			{ "InkSniper", "Nebula", "Legendary", look("#8A5CFF", "#FF3D6E", "Glass", "Neon") },
			{ "InkAK", "Event Horizon", "Legendary", look("#05030C", "#FFD166", "Glass", "Neon") },
		},
	},
	-- (2026-10-12, PLAN §14, user approved) the user's KoiCrate model with its own opening (Style "Koi"): the Koi
	-- Garden collection. No Mythic skin, so no Mythic odds.
	{
		Id = "KoiCrate", DisplayName = "Koi Crate", ShortName = "Koi", Style = "Koi",
		Accent = "#FF3B3B", Accent2 = "#FFF3E2", Value = 5000,
		Icon = "rbxassetid://84947905280829", Rarity = "Legendary", -- (audit 2026-11-12, modular) (the user's art)
		Odds = { Common = 35, Uncommon = 30, Rare = 18, Epic = 11, Legendary = 6 },
		Skins = {
			{ "InkPistol", "River Stone", "Common", look("#8F96A3", "#4C525E", "Slate") },
			{ "InkShotgun", "Bamboo", "Common", look("#8FBF5A", "#5D8A32", "Wood") },
			{ "InkAK", "Rice Paper", "Common", look("#EFE6D2", "#B9AB8C", "Fabric") },
			{ "InkRPG", "Ink Wash", "Common", look("#3A3D48", "#191B22") },
			{ "InkBurstRifle", "Cherry Blossom", "Uncommon", look("#2A1B2E", "#FFB7D5", "SmoothPlastic", "Neon") },
			{ "InkSniper", "Tide", "Uncommon", look("#0F3A6B", "#E8F6FF") },
			{ "InkPistol", "Paper Lantern", "Uncommon", look("#E8322C", "#FFCF4A", "SmoothPlastic", "Neon") },
			{ "InkAK", "Tide Pool", "Rare", look("#0A5C6B", "#BFF7FF", "Glass", "Neon") },
			{ "InkShotgun", "Lotus", "Rare", look("#FFB3CF", "#C2367A", "Foil") },
			{ "InkSniper", "Golden Carp", "Epic", look("#B3121C", "#FFCC4D", "SmoothPlastic", "Foil") },
			{ "InkAK", "Koi Pond", "Legendary", look("#151A33", "#FF3B3B", "Glass", "Neon") },
			{ "InkBurstRifle", "Dragon Gate", "Legendary", look("#3D0508", "#FFB21F", "Foil", "Neon") },
		},
	},
}

local TIER_ORDER: { [string]: number } = {}
for i, tier in CrateConfig.Tiers do
	TIER_ORDER[tier] = i
end

local list: { Crate } = {}
local byId: { [string]: Crate } = {}
local skins: { Skin } = {}
local skinById: { [string]: Skin } = {}

for order, def in DEFS do
	local crateSkins: { Skin } = {}
	for index, row in def.Skins do
		local itemId: string, name: string, rarity: Tier, partLook: any = row[1], row[2], row[3], row[4]
		local skin: Skin = table.freeze({
			SkinId = idOf(itemId, name),
			ItemId = itemId,
			Name = name,
			Rarity = rarity,
			CrateId = def.Id,
			SortOrder = 100 + (order - 1) * 20 + index, -- after the bundle skins (SortOrder 1)
			Look = partLook,
		})
		assert(skinById[skin.SkinId] == nil, "CrateConfig: duplicate skin " .. skin.SkinId)
		table.insert(crateSkins, skin)
		table.insert(skins, skin)
		skinById[skin.SkinId] = skin
	end
	local total = 0
	for tier, percent in def.Odds do
		assert(TIER_ORDER[tier] ~= nil, "CrateConfig: unknown tier " .. tier)
		local has = false
		for _, skin in crateSkins do
			if skin.Rarity == tier then
				has = true
			end
		end
		assert(has, "CrateConfig: " .. def.Id .. " has odds for " .. tier .. " but no skin of it")
		total += percent
	end
	assert(math.abs(total - 100) < 1e-6, "CrateConfig: " .. def.Id .. " odds sum to " .. total)
	local crate: Crate = table.freeze({
		Id = def.Id,
		DisplayName = def.DisplayName,
		ShortName = def.ShortName,
		Accent = hex(def.Accent),
		Accent2 = hex(def.Accent2),
		Value = def.Value,
		SortOrder = order,
		Style = def.Style or "Default",
		Icon = def.Icon, -- (audit 2026-11-12, modular)
		Rarity = def.Rarity,
		Odds = table.freeze(table.clone(def.Odds)) :: any,
		Skins = table.freeze(crateSkins),
	})
	table.insert(list, crate)
	byId[crate.Id] = crate
end

CrateConfig.List = table.freeze(list)
CrateConfig.ById = table.freeze(byId)
CrateConfig.Skins = table.freeze(skins)
CrateConfig.SkinById = table.freeze(skinById)

function CrateConfig.IsCrate(id: any): boolean
	return type(id) == "string" and byId[id] ~= nil
end

function CrateConfig.tierOrder(tier: string?): number
	return if tier ~= nil then TIER_ORDER[tier] or 1 else 1
end

function CrateConfig.oddsOf(crateId: string): { { Tier: Tier, Percent: number } }
	local crate = byId[crateId]
	local out = {}
	if crate == nil then
		return out
	end
	for _, tier in CrateConfig.Tiers do
		local percent = crate.Odds[tier]
		if percent ~= nil and percent > 0 then
			table.insert(out, { Tier = tier, Percent = percent })
		end
	end
	return out
end

function CrateConfig.skinsOf(crateId: string, tier: string): { Skin }
	local crate = byId[crateId]
	local out = {}
	if crate ~= nil then
		for _, skin in crate.Skins do
			if skin.Rarity == tier then
				table.insert(out, skin)
			end
		end
	end
	return out
end

function CrateConfig.refundOf(crateId: string): number
	local crate = byId[crateId]
	return if crate ~= nil then math.floor(crate.Value * CrateConfig.RefundFraction) else 0
end

-- (audit 2026-11-12, D5 / server_meta#6 / shared#6) The chance of every final outcome of one crate (see the header):
-- one row per skin, roll order, Percent = the tier's percent / that crate's skins in the tier. Unknown crate: {}.
function CrateConfig.finalOdds(crateId: string): { FinalOdd }
	local out: { FinalOdd } = {}
	for _, entry in CrateConfig.oddsOf(crateId) do
		local skins = CrateConfig.skinsOf(crateId, entry.Tier)
		for _, skin in skins do
			table.insert(out, {
				SkinId = skin.SkinId,
				ItemId = skin.ItemId,
				Name = skin.Name,
				Tier = entry.Tier,
				Percent = entry.Percent / #skins,
			})
		end
	end
	return out
end

return table.freeze(CrateConfig)
