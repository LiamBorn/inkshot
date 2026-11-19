--!strict
--[[
	WeaponsModel — the Weapons screen's pure logic (Weapons screen build, 2026-10-13; reference/weapons_redesign/PLAN.md
	§4, the user's decisions: all recommendations). No instances: specs test it on plain tables.

	  WeaponsModel.Categories                      { "Primary", "Secondary", "Utility", "Abilities" }
	  WeaponsModel.items(category, data, ctx)      the list's ids: owned first, then the shop order; Abilities = the
	                                               specials (sort order) then the two "soon" slots
	  WeaponsModel.row(id, data, loadout, ctx)     a list row: { Kind, Name, Sub, Chip = { Kind, Text }, Owned, Equipped,
	                                               Locked, Affordable, Badge }
	  WeaponsModel.slotOf(id, ctx)                 the loadout field an id equips into ("Primary" .. "Utility", "Special")
	  WeaponsModel.equipped(id, loadout, ctx)      the id sits in that loadout
	  WeaponsModel.button(id, view, ctx)           the card's action: { Kind, Text, Coin, Enabled }
	  WeaponsModel.mastery(kills, owned)           { Fraction (0..1 over the three tiers), Text, Nodes = {bool x3} }
	  WeaponsModel.stats(id, ctx, passiveIds?)     { Rows = { { Label, Value, Fraction, Delta?, Note?, Mode? } x5 }, Extra }
	  WeaponsModel.skins(id, data, ctx)            the tray: Default, owned skins (rarest first), locked (rarest first)
	  WeaponsModel.skinSource(skinId, ctx)         { Kind = "Crate" | "Bundle" | "Coins" | "None", Name }
	  WeaponsModel.passives(id, data)              three tiles: { Passive, Tier, Unlocked, Equipped, Have, Need, New }
	  WeaponsModel.toggle(id, passiveId, data)     the new equipped list, or (nil, reason) ("Locked", "Full", "NotOwned")
	  WeaponsModel.newKeys(id, data)               Seen keys of this weapon that are not seen yet (owned skins, unlocked
	                                               passives)
	  WeaponsModel.alert(category, data, ctx)      the tab's red "!": an affordable gun or something new in it
	Data = ProfileAdapter.LobbyData (+ Passives { [ItemId] = { id } }, Seen { [key] = true }).
	Ctx = { Catalog = ItemCatalog.Items, Skins = ItemCatalog.Skins, Weapons = WeaponConfig.Weapons, Subs, Specials,
	        Passives = PassiveConfig, Rarity = Rarity module, Crates = CrateConfig.ById, Bundles = BundleCatalog.Bundles,
	        Stats = WeaponStats.Configs, WeaponStats = the WeaponStats module, SpecialConfig }
]]

local WeaponsModel = {}

WeaponsModel.Categories = table.freeze({ "Primary", "Secondary", "Utility", "Abilities" })
WeaponsModel.SoonAbilities = table.freeze({ "Soon1", "Soon2" }) -- the AbilityBar's two placeholder slots
WeaponsModel.AbilityOrder = table.freeze({ "InkTempest", "TidalSlam" }) -- (PLAN §4.2) the Abilities tab, then the rest
WeaponsModel.DefaultSkin = "Default"

-- the class line under a name
WeaponsModel.Classes = table.freeze({
	InkAK = "Assault Rifle",
	InkBurstRifle = "Burst Rifle",
	InkShotgun = "Shotgun",
	InkSniper = "Sniper",
	InkPistol = "Pistol",
	InkGrenade = "Grenade",
	InkRPG = "Launcher",
	InkTempest = "Special",
	TidalSlam = "Special",
} :: { [string]: string })

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

local function formatCoins(amount: number): string
	local whole = tostring(math.floor(math.max(0, amount) + 0.5))
	local out = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end
WeaponsModel.formatCoins = formatCoins

function WeaponsModel.isSoon(id: string): boolean
	return table.find(WeaponsModel.SoonAbilities, id) ~= nil
end

local function item(ctx: any, id: string): any
	local catalog = ctx.Catalog
	return if type(catalog) == "table" then catalog[id] else nil
end

local function isSpecial(ctx: any, id: string): boolean
	local entry = item(ctx, id)
	return type(entry) == "table" and entry.Kind == "Special"
end

local function arsenal(ctx: any, id: string): any
	local entry = item(ctx, id)
	return if type(entry) == "table" and type(entry.Arsenal) == "table" then entry.Arsenal else nil
end

function WeaponsModel.price(id: string, ctx: any): number
	local info = arsenal(ctx, id)
	return if info ~= nil then num(info.Price) or 0 else 0
end

function WeaponsModel.name(id: string, ctx: any): string
	local entry = item(ctx, id)
	if type(entry) == "table" and type(entry.DisplayName) == "string" then
		return entry.DisplayName
	end
	return if WeaponsModel.isSoon(id) then "???" else id
end

local function owns(data: any, id: string): boolean
	local skins = data.Owned[id]
	return skins ~= nil and skins[WeaponsModel.DefaultSkin] == true -- the gun's own copy (server: Arsenal.ownsItem)
end

function WeaponsModel.owns(id: string, data: any, ctx: any): boolean
	if WeaponsModel.isSoon(id) then
		return false
	end
	if isSpecial(ctx, id) then
		return true -- specials are owned by level, and both are level 1
	end
	return owns(data, id)
end

function WeaponsModel.slotOf(id: string, ctx: any): string?
	if isSpecial(ctx, id) then
		return "Special"
	end
	local info = arsenal(ctx, id)
	return if info ~= nil then info.Slot else nil
end

function WeaponsModel.equipped(id: string, loadout: any, ctx: any): boolean
	local slot = WeaponsModel.slotOf(id, ctx)
	return slot ~= nil and loadout[slot] == id
end

function WeaponsModel.items(category: string, data: any, ctx: any): { string }
	local list: { string } = {}
	local catalog = ctx.Catalog or {}
	if category == "Abilities" then
		for id, entry in catalog do
			if type(entry) == "table" and entry.Kind == "Special" and not entry.Hidden then
				table.insert(list, id)
			end
		end
		-- (PLAN §4.2) the tab's own order first (the catalog SortOrder also drives the lobby's special cycle)
		local function rank(id: string): number
			local at = table.find(WeaponsModel.AbilityOrder, id)
			return if at ~= nil then at else 100 + (catalog[id].SortOrder or 0)
		end
		table.sort(list, function(a: string, b: string): boolean
			local ra, rb = rank(a), rank(b)
			if ra ~= rb then
				return ra < rb
			end
			return a < b
		end)
		for _, soon in WeaponsModel.SoonAbilities do
			table.insert(list, soon)
		end
		return list
	end
	for id, entry in catalog do
		local info = if type(entry) == "table" then entry.Arsenal else nil
		if type(info) == "table" and info.Slot == category and not entry.Hidden then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a: string, b: string): boolean
		local oa, ob = owns(data, a), owns(data, b)
		if oa ~= ob then
			return oa
		end
		return (catalog[a].Arsenal.ShopOrder or 0) < (catalog[b].Arsenal.ShopOrder or 0)
	end)
	return list
end

local function kills(data: any, id: string): number
	local all = data.WeaponKills
	return if type(all) == "table" then num(all[id]) or 0 else 0
end
WeaponsModel.kills = kills

local function killText(count: number): string
	return formatCoins(count) .. (if count == 1 then " kill" else " kills")
end

local function fireModeOf(id: string, ctx: any): string
	local stats = ctx.WeaponStats
	if stats == nil then
		return ""
	end
	local definition, isSub = stats.definition(id, ctx.Stats or {})
	return if definition ~= nil then stats.fireMode(definition, isSub) else ""
end

function WeaponsModel.row(id: string, data: any, loadout: any, ctx: any): { [string]: any }
	local soon = WeaponsModel.isSoon(id)
	local owned = WeaponsModel.owns(id, data, ctx)
	local equipped = not soon and WeaponsModel.equipped(id, loadout, ctx)
	local special = isSpecial(ctx, id)
	local class = WeaponsModel.Classes[id] or (if special then "Special" else "Weapon")
	local row: { [string]: any } = {
		Kind = if soon then "Soon" elseif special then "Ability" else "Weapon",
		Name = if soon then "???" else WeaponsModel.name(id, ctx),
		Owned = owned,
		Equipped = equipped,
		Locked = not owned,
		Affordable = false,
		Badge = false,
	}
	if soon then
		row.Sub = "New ability"
		row.Chip = { Kind = "Soon", Text = "SOON" }
		return row
	end
	if owned then
		row.Sub = class .. " · " .. killText(kills(data, id))
	else
		row.Sub = class .. " · " .. string.lower(fireModeOf(id, ctx))
	end
	if equipped then
		row.Chip = { Kind = "Equipped", Text = "EQUIPPED" }
	elseif owned then
		row.Chip = { Kind = "Kills", Text = formatCoins(kills(data, id)) }
	else
		local price = WeaponsModel.price(id, ctx)
		row.Affordable = price > 0 and data.Coins >= price
		row.Badge = row.Affordable
		row.Chip = { Kind = if row.Affordable then "Price" else "Poor", Text = formatCoins(price) }
	end
	if owned and #WeaponsModel.newKeys(id, data, ctx) > 0 then
		row.Badge = true
	end
	return row
end

-- The card's action button. view = { Data, Loadout, Purchase (ShopModel.Purchase), Skin (the previewed skin) }.
function WeaponsModel.button(id: string, view: any, ctx: any): { [string]: any }
	local data = view.Data
	if WeaponsModel.isSoon(id) then
		return { Kind = "Soon", Text = "SOON", Coin = false, Enabled = false }
	end
	local special = isSpecial(ctx, id)
	if special then
		if WeaponsModel.equipped(id, view.Loadout, ctx) then
			return { Kind = "Equipped", Text = "EQUIPPED", Coin = false, Enabled = false }
		end
		return { Kind = "Equip", Text = "EQUIP", Coin = false, Enabled = true }
	end
	local purchase = view.Purchase or { Phase = "Idle" }
	if not owns(data, id) then
		local price = WeaponsModel.price(id, ctx)
		local mine = purchase.ItemId == id
		if mine and purchase.Phase == "Pending" then
			return { Kind = "Pending", Text = "BUYING...", Coin = false, Enabled = false }
		end
		if price <= 0 then
			return { Kind = "Soon", Text = "SOON", Coin = false, Enabled = false }
		end
		if data.Coins < price then
			return { Kind = "Need", Text = "NEED " .. formatCoins(price - data.Coins) .. " MORE", Coin = true, Enabled = true }
		end
		if mine and purchase.Phase == "Confirm" then
			return { Kind = "Confirm", Text = "CONFIRM " .. formatCoins(price) .. "?", Coin = true, Enabled = true }
		end
		return { Kind = "Buy", Text = "BUY " .. formatCoins(price), Coin = true, Enabled = true }
	end
	local skin = view.Skin or WeaponsModel.DefaultSkin
	local slot = WeaponsModel.slotOf(id, ctx)
	local equippedHere = slot ~= nil and view.Loadout[slot] == id
	local equippedSkin = WeaponsModel.DefaultSkin
	if equippedHere and type(view.Loadout.Skins) == "table" then
		equippedSkin = view.Loadout.Skins[slot :: string] or WeaponsModel.DefaultSkin
	end
	if skin ~= WeaponsModel.DefaultSkin and not (data.Owned[id] ~= nil and data.Owned[id][skin] == true) then
		local source = WeaponsModel.skinSource(skin, ctx)
		if source.Kind == "Bundle" then
			return { Kind = "Bundle", Text = "GET IT IN THE " .. string.upper(source.Name), Coin = false, Enabled = true }
		elseif source.Kind == "Crate" then
			return { Kind = "Source", Text = "FROM " .. string.upper(source.Name), Coin = false, Enabled = true }
		end
		return { Kind = "Source", Text = "NOT OWNED", Coin = false, Enabled = true }
	end
	if equippedHere and skin == equippedSkin then
		return { Kind = "Equipped", Text = "EQUIPPED", Coin = false, Enabled = false }
	end
	if equippedHere then
		return { Kind = "Equip", Text = "EQUIP SKIN", Coin = false, Enabled = true }
	end
	return { Kind = "Equip", Text = "EQUIP", Coin = false, Enabled = true }
end

function WeaponsModel.mastery(count: number, owned: boolean, unlocks: { number }): { [string]: any }
	local nodes = {}
	local fraction = 1
	local found = false
	for index, need in unlocks do
		nodes[index] = owned and count >= need
		if not found and count < need then
			found = true
			local previous = if index > 1 then unlocks[index - 1] else 0
			fraction = ((index - 1) + (count - previous) / math.max(1, need - previous)) / #unlocks
		end
	end
	local nextNeed: number? = nil
	for _, need in unlocks do
		if count < need then
			nextNeed = need
			break
		end
	end
	local text = if not owned then "Buy to start" elseif nextNeed ~= nil then string.format("%s / %s kills", formatCoins(count), formatCoins(nextNeed)) else "MAXED"
	return { Fraction = if owned then math.clamp(fraction, 0, 1) else 0, Text = text, Nodes = nodes }
end

-- A deep copy of a definition with the passives' mods applied.
local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

function WeaponsModel.applyMods(definition: any, passives: { any }): any
	local copy = deepCopy(definition)
	for _, passive in passives do
		for _, mod in passive.Mods do
			local keys = string.split(mod.Path, ".")
			local node = copy
			for i = 1, #keys - 1 do
				local nextNode = node[keys[i]]
				if type(nextNode) ~= "table" then
					node = nil
					break
				end
				node = nextNode
			end
			local last = keys[#keys]
			if node ~= nil and type(node[last]) == "number" then
				node[last] = if mod.Op == "*" then node[last] * mod.Value else node[last] + mod.Value
			end
		end
	end
	return copy
end

local function fmt(value: number): string
	if math.abs(value - math.round(value)) < 0.05 then
		return tostring(math.round(value))
	end
	return string.format("%.1f", value)
end

-- a stat delta: "+5" / "-5"
local function signed(value: number): string
	return (if value >= 0 then "+" else "") .. fmt(value)
end
local function fmt2(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return text
end

-- The best value of each stat across the arsenal (the bars' full length).
local function maxima(ctx: any): { [string]: number }
	if ctx._maxima ~= nil then
		return ctx._maxima
	end
	local best = { DPS = 1, Damage = 1, Head = 1, Rate = 1 }
	for id, entry in ctx.Catalog or {} do
		if type(entry) == "table" and type(entry.Arsenal) == "table" and not entry.Hidden then
			local rows = WeaponsModel.stats(id, ctx, nil, true)
			for _, row in rows.Rows do
				if row.Key ~= nil and row.Number ~= nil then
					best[row.Key] = math.max(best[row.Key] or 1, row.Number)
				end
			end
		end
	end
	ctx._maxima = best
	return best
end

-- The five stats (+ the extras line) of a weapon; `passiveIds` change them only while PassiveConfig.EffectsEnabled.
function WeaponsModel.stats(id: string, ctx: any, passiveIds: { string }?, raw: boolean?): { [string]: any }
	local stats = ctx.WeaponStats
	local configs = ctx.Stats or {}
	local definition, isSub = stats.definition(id, configs)
	local rows: { { [string]: any } } = {}
	if definition == nil then
		return { Rows = rows, Extra = "" }
	end
	local passiveConfig = ctx.Passives
	local chosen: { any } = {}
	if passiveIds ~= nil and passiveConfig ~= nil and passiveConfig.EffectsEnabled then
		for _, passiveId in passiveIds do
			local passive = passiveConfig.find(id, passiveId)
			if passive ~= nil then
				table.insert(chosen, passive)
			end
		end
	end
	local base = definition
	local def = if #chosen > 0 then WeaponsModel.applyMods(definition, chosen) else definition
	local headMultiplier = configs.HeadMultiplier or 1.75
	local maxInk = configs.MaxInk or 100
	local function numbers(d: any): (number?, number?, number?, number)
		if isSub then
			local blast = d.Blast
			return nil, if type(blast) == "table" then blast.DamageMax else nil, nil, 1
		end
		local pellets = stats.pellets(d)
		local rate = stats.fireRate(d)
		local damage = num(d.Damage)
		local head: number? = nil
		if damage ~= nil then
			local zones = d.Zones
			local own = if type(zones) == "table" then num(zones.Head) else nil
			head = if d.Archetype == "Blaster" then damage else math.max(1, math.floor(damage * (own or headMultiplier) + 0.5))
		end
		local dps = if damage ~= nil and rate ~= nil then damage * pellets * rate else nil
		return dps, damage, head, pellets
	end
	local dps, damage, head, pellets = numbers(def)
	local baseDps = numbers(base)
	local rate = if isSub then nil else stats.fireRate(def)
	local baseRate = if isSub then nil else stats.fireRate(base)
	local best = if raw then nil else maxima(ctx)
	local function fraction(key: string, value: number?): number
		if best == nil or value == nil then
			return 0
		end
		return math.clamp(value / (best[key] or 1), 0, 1)
	end
	local mode = stats.fireMode(def, isSub)
	if isSub then
		local blast = def.Blast or {}
		table.insert(rows, { Label = "Damage Per Second", Value = "—", Note = "Blasts deal burst damage", Fraction = 0 })
		table.insert(rows, { Key = "Damage", Number = blast.DamageMax, Label = "Damage", Value = string.format("%s → %s", fmt(blast.DamageMax or 0), fmt(blast.DamageMin or 0)), Fraction = fraction("Damage", blast.DamageMax) })
		table.insert(rows, { Label = "Head Damage", Value = "—", Note = "Blasts ignore headshots", Fraction = 0 })
		local cost = num(def.InkCost) or 0
		local perTank = if cost > 0 then math.floor(maxInk / cost + 1e-6) else 0
		table.insert(rows, { Label = "Fire Rate", Value = string.format("%d / tank", perTank), Fraction = 0, Note = "" })
		table.insert(rows, { Label = "Fire Mode", Value = string.upper(mode), Mode = true })
		local extra = string.format("Fuse %s s · Blast %s studs · %s ink a throw", fmt2(num(def.Fuse) or 0), fmt2(num(blast.Radius) or 0), fmt(cost))
		return { Rows = rows, Extra = extra }
	end
	local pelletText = if pellets > 1 then " x" .. tostring(pellets) else ""
	table.insert(rows, {
		Key = "DPS", Number = dps, Label = "Damage Per Second", Value = if dps ~= nil then fmt(dps) else "—",
		Fraction = fraction("DPS", dps), Delta = if dps ~= nil and baseDps ~= nil and math.abs(dps - baseDps) > 0.05 then signed(dps - baseDps) else nil,
	})
	table.insert(rows, { Key = "Damage", Number = if damage ~= nil then damage * pellets else nil, Label = "Damage", Value = if damage ~= nil then fmt(damage) .. pelletText else "—", Fraction = fraction("Damage", if damage ~= nil then damage * pellets else nil) })
	table.insert(rows, { Key = "Head", Number = if head ~= nil then head * pellets else nil, Label = "Head Damage", Value = if head ~= nil then fmt(head) .. pelletText else "—", Fraction = fraction("Head", if head ~= nil then head * pellets else nil) })
	table.insert(rows, {
		Key = "Rate", Number = rate, Label = "Fire Rate", Value = if rate ~= nil then fmt(rate) .. " /s" else "—", Fraction = fraction("Rate", rate),
		Delta = if rate ~= nil and baseRate ~= nil and math.abs(rate - baseRate) > 0.05 then signed(rate - baseRate) else nil,
	})
	table.insert(rows, { Label = "Fire Mode", Value = string.upper(mode), Mode = true })
	local magazine = if type(def.Magazine) == "table" then def.Magazine else {}
	local perRound = num(magazine.InkPerRound) or num(def.InkCost) or 1
	local reserve = math.floor(maxInk / math.max(perRound, 0.01) + 1e-6)
	local extra = string.format("Mag %d | %d · Reload %s s · Range %s studs", math.floor(num(magazine.Size) or 0), reserve, fmt2(num(magazine.ReloadTime) or 0), fmt(num(def.Range) or 0))
	return { Rows = rows, Extra = extra }
end

-- The abilities' card rows (SpecialConfig numbers).
function WeaponsModel.abilityRows(id: string, ctx: any): ({ { [string]: any } }, string)
	local config = ctx.SpecialConfig
	local specials = if type(config) == "table" then config.Specials else nil
	local special = if type(specials) == "table" then specials[id] else nil
	local lock = if type(config) == "table" and type(config.Lock) == "table" then config.Lock.Seconds else 5
	if WeaponsModel.isSoon(id) or type(special) ~= "table" then
		return { { Label = "Slot", Value = "Coming soon" } }, "The Abilities bar keeps two more slots. New abilities land here."
	end
	if special.Kind == "Storm" then
		local cloud = special.Cloud or {}
		local damage = special.Damage or {}
		return {
			{ Label = "Damage", Value = fmt(damage.PerSecond or 0) .. " /s" },
			{ Label = "Area", Value = fmt2(cloud.Radius or 0) .. " studs" },
			{ Label = "Lasts", Value = fmt2(cloud.Duration or 0) .. " s" },
			{ Label = "Cooldown", Value = fmt(lock) .. " s" },
			{ Label = "Fire Mode", Value = "THROW", Mode = true },
		}, string.format("Throw a storm cloud that rains ink for %s s. Anyone under it takes %s damage a second.", fmt2(cloud.Duration or 0), fmt(damage.PerSecond or 0))
	end
	local blast = special.Blast or {}
	return {
		{ Label = "Damage", Value = string.format("%s → %s", fmt(blast.DamageMax or 0), fmt(blast.DamageMin or 0)) },
		{ Label = "Area", Value = string.format("%s – %s studs", fmt2(blast.KillRadius or 0), fmt2(blast.Radius or 0)) },
		{ Label = "Armor", Value = "x" .. fmt2(special.ArmorMultiplier or 1) .. " hits" },
		{ Label = "Cooldown", Value = fmt(lock) .. " s" },
		{ Label = "Fire Mode", Value = "SLAM", Mode = true },
	}, string.format("Leap up and slam down: %s damage close in, %s at the edge. You take less damage while slamming.", fmt(blast.DamageMax or 0), fmt(blast.DamageMin or 0))
end

function WeaponsModel.skinSource(skinId: string, ctx: any): { Kind: string, Name: string }
	local skins = ctx.Skins
	local skin = if type(skins) == "table" then skins[skinId] else nil
	if type(skin) ~= "table" then
		return { Kind = "None", Name = "" }
	end
	if type(skin.Crate) == "string" then
		local crates = ctx.Crates
		local crate = if type(crates) == "table" then crates[skin.Crate] else nil
		return { Kind = "Crate", Name = if type(crate) == "table" then (crate.DisplayName or crate.ShortName or skin.Crate) else skin.Crate }
	end
	if type(skin.BundleId) == "string" then
		local bundles = ctx.Bundles
		local bundle = if type(bundles) == "table" then bundles[skin.BundleId] else nil
		return { Kind = "Bundle", Name = if type(bundle) == "table" and type(bundle.DisplayName) == "string" then bundle.DisplayName else skin.BundleId }
	end
	if num(skin.Price) ~= nil and (skin.Price :: number) > 0 then
		return { Kind = "Coins", Name = formatCoins(skin.Price) }
	end
	return { Kind = "None", Name = "" }
end

local function rarityRank(ctx: any, rarity: string?): number
	local module = ctx.Rarity
	local order = if type(module) == "table" then module.Order else nil
	if type(order) == "table" and rarity ~= nil then
		return table.find(order, rarity) or 0
	end
	return 0
end

function WeaponsModel.skins(id: string, data: any, ctx: any): { { [string]: any } }
	local list: { { [string]: any } } = {}
	local owned = data.Owned[id] or {}
	local skins = ctx.Skins or {}
	for skinId, skin in skins do
		if type(skin) == "table" and skin.ItemId == id then
			table.insert(list, {
				SkinId = skinId,
				Name = skin.DisplayName or skinId,
				Rarity = skin.Rarity or "Common",
				Owned = owned[skinId] == true,
				Source = WeaponsModel.skinSource(skinId, ctx),
				SortOrder = skin.SortOrder or 0,
				New = owned[skinId] == true and not (data.Seen ~= nil and data.Seen["Skin:" .. skinId] == true),
			})
		end
	end
	table.sort(list, function(a, b): boolean
		if a.Owned ~= b.Owned then
			return a.Owned
		end
		local ra, rb = rarityRank(ctx, a.Rarity), rarityRank(ctx, b.Rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a.SortOrder < b.SortOrder
	end)
	table.insert(list, 1, { SkinId = WeaponsModel.DefaultSkin, Name = "Default", Rarity = nil, Owned = true, Source = { Kind = "None", Name = "" }, SortOrder = 0, New = false })
	return list
end

function WeaponsModel.equippedPassives(id: string, data: any): { string }
	local all = data.Passives
	local list = if type(all) == "table" then all[id] else nil
	return if type(list) == "table" then list else {}
end

function WeaponsModel.passives(id: string, data: any, ctx: any): { { [string]: any } }
	local config = ctx.Passives
	local list = if config ~= nil then config.get(id) else nil
	local tiles: { { [string]: any } } = {}
	if list == nil then
		return tiles
	end
	local owned = owns(data, id)
	local count = kills(data, id)
	local on = WeaponsModel.equippedPassives(id, data)
	for tier, passive in list do
		local need = config.Unlocks[tier]
		local unlocked = owned and count >= need
		table.insert(tiles, {
			Passive = passive,
			Tier = tier,
			Unlocked = unlocked,
			Equipped = table.find(on, passive.Id) ~= nil,
			Have = if owned then math.min(count, need) else 0,
			Need = need,
			New = unlocked and not (data.Seen ~= nil and data.Seen["Passive:" .. id .. "." .. passive.Id] == true),
		})
	end
	return tiles
end

function WeaponsModel.toggle(id: string, passiveId: string, data: any, ctx: any): ({ string }?, string?)
	local config = ctx.Passives
	if not owns(data, id) then
		return nil, "NotOwned"
	end
	if not config.isUnlocked(id, passiveId, kills(data, id)) then
		return nil, "Locked"
	end
	local on = table.clone(WeaponsModel.equippedPassives(id, data))
	local at = table.find(on, passiveId)
	if at ~= nil then
		table.remove(on, at)
		return on, nil
	end
	if #on >= config.Slots then
		return nil, "Full"
	end
	table.insert(on, passiveId)
	return on, nil
end

function WeaponsModel.newKeys(id: string, data: any, ctx: any): { string }
	local keys: { string } = {}
	local seen = data.Seen or {}
	local owned = data.Owned[id]
	if owned ~= nil then
		for skinId in owned do
			if skinId ~= WeaponsModel.DefaultSkin and not seen["Skin:" .. skinId] then
				table.insert(keys, "Skin:" .. skinId)
			end
		end
	end
	local config = ctx.Passives
	local list = if config ~= nil then config.get(id) else nil
	if list ~= nil and owned ~= nil then
		local unlocked = config.unlockedCount(kills(data, id))
		for tier, passive in list do
			local key = "Passive:" .. id .. "." .. passive.Id
			if tier <= unlocked and not seen[key] then
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys)
	return keys
end

function WeaponsModel.alert(category: string, data: any, ctx: any): boolean
	if category == "Abilities" then
		return false
	end
	for _, id in WeaponsModel.items(category, data, ctx) do
		local price = WeaponsModel.price(id, ctx)
		if not owns(data, id) and price > 0 and data.Coins >= price then
			return true
		end
		if owns(data, id) and #WeaponsModel.newKeys(id, data, ctx) > 0 then
			return true
		end
	end
	return false
end

-- The tab's "2/4": owned / all (soon abilities left out).
function WeaponsModel.count(category: string, data: any, ctx: any): (number, number)
	local have, total = 0, 0
	for _, id in WeaponsModel.items(category, data, ctx) do
		if not WeaponsModel.isSoon(id) then
			total += 1
			if WeaponsModel.owns(id, data, ctx) then
				have += 1
			end
		end
	end
	return have, total
end

return WeaponsModel
