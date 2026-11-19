local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Model")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Model"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
--[[
	WeaponLoadoutModel — the WEAPONS (Weapon Loadout) screen's pure data (2026-11-17; plan reference/weapon_loadout_plan/PLAN.md,
	every ★ chosen; record build/CHANGES.md). No instances: specs test it on plain tables. Reuses WeaponsFinalModel (items,
	owning, prices, kills, skins, favourites, the toast texts) and WeaponStats unchanged; adds what the Figma frame
	(NewInkShot 2214:919) shows:
	  D3  rows in the rarity colours (your four + Common slate), card top -> bottom; the PREVIEW wipe colour per rarity
	  D4  class names in the rows (ASSAULT RIFLE, SHOTGUN…), the gun's DisplayName on the title card
	  D5  three slots = PRIMARY / SECONDARY / UTILITY (the match hotbar 1 / 2 / 3)
	  D6  the ring = mastery: the number = passive tiers reached (10 / 50 / 150 kills), the arc = kills / the next tier
	  D7  DAMAGE (per hit, "21 ×8"), AMMO (magazine), RANGE (studs), FIRE RATE (RPM), RELOAD TIME (s); throwables relabel
	      (PER TANK, THROW, COOLDOWN, FUSE)
	  D8  the game's descriptions, Burst and Pistol corrected to "six" hits
	  D9  EQUIP / EQUIPPED, D14 BUY on the action button, skins WEAR / WORN / IN CRATES
	Arguments are (id, data, ctx, loadout?) as in WeaponsFinalModel (ctx = LobbyController's Weapons ctx).
]]

local LobbyController = script.Parent
local FinalModel = require(LobbyController.WeaponsFinalModel) :: any

local M = {}

M.Slots = table.freeze({ "Primary", "Secondary", "Utility" })
M.SlotLabels = table.freeze({ "PRIMARY", "SECONDARY", "UTILITY" })
M.SkinsLabel = "SKINS"
M.DefaultSkin = "Default"
M.MasteryTiers = table.freeze({ 10, 50, 150 })

-- D4: the rows' class names (the frame's style); anything else: its short name ("INK SNIPER" -> "SNIPER")
M.RowNames = table.freeze({
	InkAK = "ASSAULT RIFLE",
	InkBurstRifle = "BURST RIFLE",
	InkShotgun = "SHOTGUN",
	InkSniper = "SNIPER",
	InkPistol = "PISTOL",
	InkGrenade = "GRENADE",
	InkRPG = "ROCKET LAUNCHER",
} :: { [string]: string })

local function hex(h: string): Color3
	return Color3.fromHex(h)
end
-- D3: the card's top -> bottom (your green / teal / purple / orange, Common slate) and the splat / wipe ink (§5d)
M.Rarity = table.freeze({
	Common = table.freeze({ Top = hex("6A6C78"), Bottom = hex("565864"), Ink = hex("9AA0AE") }),
	Uncommon = table.freeze({ Top = hex("2F8F50"), Bottom = hex("25813F"), Ink = hex("44BE5A") }),
	Rare = table.freeze({ Top = hex("1F7A92"), Bottom = hex("1A6B86"), Ink = hex("4467BE") }),
	Epic = table.freeze({ Top = hex("8A1D90"), Bottom = hex("771A86"), Ink = hex("7844BE") }),
	Legendary = table.freeze({ Top = hex("8F6A20"), Bottom = hex("845C1A"), Ink = hex("C58C3C") }),
} :: { [string]: { Top: Color3, Bottom: Color3, Ink: Color3 } })

function M.rarityColors(rarity: string?): { Top: Color3, Bottom: Color3, Ink: Color3 }
	return M.Rarity[rarity or "Common"] or M.Rarity.Common
end

function M.slotIndex(name: any): number?
	if type(name) ~= "string" then
		return nil
	end
	for i, key in M.Slots do
		if string.lower(key) == string.lower(name) then
			return i
		end
	end
	return nil
end

function M.rowName(id: string, ctx: any): string
	return M.RowNames[id] or FinalModel.shortName(FinalModel.name(id, ctx))
end

function M.title(id: string, ctx: any): string
	return string.upper(FinalModel.name(id, ctx))
end

-- the open slot's items in the live order (owned first, then price, rarity); no SOON cards
function M.items(slot: number, data: any, ctx: any, loadout: any?): { any }
	local key = M.Slots[slot]
	if key == nil then
		return {}
	end
	local out = {}
	local ok, list = pcall(FinalModel.items, key, data, ctx, loadout)
	if ok and type(list) == "table" then
		for _, item in list do
			if not item.Soon then
				table.insert(out, item)
			end
		end
	end
	return out
end

-- the loadout's item in a slot (nil = empty)
function M.slotItem(loadout: any, slot: number): string?
	local key = M.Slots[slot]
	local id = if type(loadout) == "table" and key ~= nil then loadout[key] else nil
	return if type(id) == "string" and id ~= "" then id else nil
end

-- which slot an item belongs in (from the item lists)
function M.slotOf(id: string, data: any, ctx: any, loadout: any?): number?
	for slot = 1, #M.Slots do
		for _, item in M.items(slot, data, ctx, loadout) do
			if item.Id == id then
				return slot
			end
		end
	end
	return nil
end

-- D6: mastery from the gun's kills
function M.mastery(kills: number?): { Tier: number, Now: number, Goal: number?, Frac: number }
	local k = math.max(0, math.floor(tonumber(kills) or 0))
	local tier = 0
	while tier < #M.MasteryTiers and k >= M.MasteryTiers[tier + 1] do
		tier += 1
	end
	local goal = M.MasteryTiers[tier + 1]
	return { Tier = tier, Now = k, Goal = goal, Frac = if goal ~= nil then math.clamp(k / goal, 0, 1) else 1 }
end

local function num(v: any): number?
	return if type(v) == "number" and v == v then v else nil
end
local function fmt1(v: number): string
	local r = math.floor(v * 10 + 0.5) / 10
	return string.format("%.1f", r)
end
local function fmt2(v: number): string
	local r = math.floor(v * 100 + 0.5) / 100
	return if r == math.floor(r) then tostring(r) else (string.gsub(string.format("%.2f", r), "0$", ""))
end

local subConfig: any = nil
local function grenadeCooldown(def: any): number?
	if subConfig == nil then
		local ok, value = pcall(function()
			return require(game:GetService("ReplicatedStorage").Shared.Config.SubWeaponConfig) :: any
		end)
		subConfig = if ok and type(value) == "table" then value else false
	end
	local fromConfig = if type(subConfig) == "table" then num(subConfig.GrenadeCooldown) else nil
	return fromConfig or num(def.Cooldown)
end

export type Stat = { Label: string, Value: string, Number: number?, Suffix: string? }

local function stat(label: string, value: string?): Stat
	local v = if value ~= nil and value ~= "" then value else "–"
	local n, rest = string.match(v, "^([%d%.]+)(.*)$")
	return { Label = label, Value = v, Number = if n ~= nil then tonumber(n) else nil, Suffix = rest }
end

-- D7: the five rows (guns incl. the RPG; the grenade relabelled); "–" where a number is missing
function M.stats(id: string, data: any, ctx: any): { Stat }
	local stats = if type(ctx) == "table" then ctx.WeaponStats else nil
	local def, isSub = nil, false
	if stats ~= nil then
		local ok, d, sub = pcall(stats.definition, id, (ctx :: any).Stats or {})
		if ok then
			def, isSub = d, sub == true
		end
	end
	if type(def) == "table" and isSub then
		local blast = if type(def.Blast) == "table" then def.Blast else {}
		local maxInk = num(((ctx :: any).Stats or {}).MaxInk) or 100
		local cost = num(def.InkCost)
		local projectile = if type(def.Projectile) == "table" then def.Projectile else {}
		local throw = num(projectile.Speed) or num(def.ThrowSpeed) or num(def.Speed)
		local cooldown = grenadeCooldown(def)
		local fuse = num(def.Fuse)
		return {
			stat("DAMAGE", if num(blast.DamageMax) then tostring(math.floor(blast.DamageMax :: number)) else nil),
			stat("Per Tank", if cost ~= nil and cost > 0 then tostring(math.floor(maxInk / cost + 1e-6)) else nil),
			stat("Throw", if throw ~= nil then tostring(math.floor(throw + 0.5)) else nil),
			stat("Cooldown", if cooldown ~= nil then fmt2(cooldown) .. " s" else nil),
			stat("Fuse", if fuse ~= nil then fmt2(fuse) .. " s" else nil),
		}
	end
	local rows = {}
	local ok, final = pcall(FinalModel.stats, id, data, ctx)
	if ok and type(final) == "table" then
		rows = final
	end
	local function cell(i: number): string?
		local r = rows[i]
		local v = if type(r) == "table" then r.Value else nil
		return if type(v) == "string" and v ~= "–" and v ~= "" then v else nil
	end
	local damage = cell(2)
	if damage ~= nil then
		damage = string.gsub(damage, "×", " ×")
	end
	local magazine = if type(def) == "table" and type(def.Magazine) == "table" then def.Magazine else {}
	local ammo = num(magazine.Size) or (if type(def) == "table" then num(def.MagSize) else nil)
	local reload = num(magazine.ReloadTime)
	local rpm: number? = nil
	if type(def) == "table" and stats ~= nil then
		local okRate, rate = pcall(stats.fireRate, def)
		if okRate and type(rate) == "number" then
			rpm = math.floor(rate * 60 + 0.5)
		end
	end
	return {
		stat("DAMAGE", damage),
		stat("Ammo", if ammo ~= nil then tostring(math.floor(ammo)) else nil),
		stat("Range", cell(5)),
		stat("Fire Rate", if rpm ~= nil then tostring(rpm) else cell(4)),
		stat("Reload Time", if reload ~= nil then fmt1(reload) .. "s" else nil),
	}
end

-- D8: the game's line (UIController.Catalog), Burst / Pistol corrected to "six" hits (the 11-03 rebalance)
local catalog: any = nil
function M.description(id: string): string
	if catalog == nil then
		local ok, value = pcall(function()
			return require(LobbyController.Parent.UIController.Catalog) :: any
		end)
		catalog = if ok and type(value) == "table" then value else false
	end
	if catalog == false then
		return ""
	end
	local ok, info = pcall(catalog.weapon, id)
	local text = if ok and type(info) == "table" and type(info.Description) == "string" then info.Description else ""
	if id == "InkBurstRifle" then
		text = string.gsub(text, "five hits", "six hits")
	elseif id == "InkPistol" then
		text = string.gsub(text, "seven body", "six body")
	end
	return text
end

export type Action = { State: string, Text: string, Color: Color3, Inert: boolean }
M.ActionColors = table.freeze({
	Equipped = Color3.new(1, 1, 1), -- your EQUIPPED as drawn
	Equip = hex("49F365"),
	Buy = hex("FFC83D"),
	Wear = hex("49F365"),
	Worn = Color3.new(1, 1, 1),
	InCrates = hex("9AA0AE"),
	None = Color3.new(1, 1, 1),
} :: { [string]: Color3 })

-- the action button follows the selection (M7): guns EQUIPPED / EQUIP / BUY <price>; skins WORN / WEAR / IN CRATES
function M.action(view: string, item: any?, skin: any?): Action
	local state, text = "None", ""
	if view == "Skins" and type(skin) == "table" then
		if skin.Worn then
			state, text = "Worn", "WORN"
		elseif skin.Owned then
			state, text = "Wear", "WEAR"
		else
			state, text = "InCrates", "IN CRATES"
		end
	elseif type(item) == "table" and not item.Soon then
		if item.Locked then
			if (item.Price or 0) > 0 then
				state, text = "Buy", "BUY " .. FinalModel.fmt(item.Price)
			end
		elseif item.InLoadout then
			state, text = "Equipped", "EQUIPPED"
		else
			state, text = "Equip", "EQUIP"
		end
	end
	return {
		State = state,
		Text = text,
		Color = M.ActionColors[state] or Color3.new(1, 1, 1),
		Inert = state == "Equipped" or state == "Worn" or state == "None",
	}
end

-- the skins view's title card: the look's name, and where it comes from
function M.skinTitle(skin: any): string
	return string.upper(if type(skin) == "table" and type(skin.Name) == "string" then skin.Name else "DEFAULT")
end
function M.skinLine(skin: any, gunName: string): string
	if type(skin) ~= "table" then
		return ""
	end
	if skin.SkinId == M.DefaultSkin then
		return "The plain look of your " .. gunName .. "."
	elseif skin.Owned then
		return "Yours: wear it on your " .. gunName .. " any time."
	end
	local ok, text = pcall(FinalModel.toast, "Source", { Source = skin.Source })
	return if ok and type(text) == "string" and text ~= "" then text else "Not yours yet."
end

-- D22: equipping the RPG replaces the grenade (one Utility slot); the toast's words
function M.replaceText(newId: string, oldId: string?, ctx: any): string?
	if oldId == nil or oldId == newId then
		return nil
	end
	return string.upper(FinalModel.name(newId, ctx)) .. " REPLACES YOUR " .. string.upper(FinalModel.name(oldId, ctx))
end

return table.freeze(M)
]====]
return "WL_Model part 1/1: " .. #v.Value
