--!strict
--[[
	Commands/resetdata — resets a player's progress and keeps everything paid for (Robux purchases and gifts, Gems,
	Currency, Crates, Consumables, Boosts and their logs) and the ranked record: KEEP below (PLAN §6 Data;
	audit 2026-11-13, round 5: server_meta#55).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (definition, Confirm), §4.5 (ctx), §5 (Player, Confirm).

	ONE DataService:Update copies the fields of ProfileSchema.new(now) onto the profile, except:
	  * kept as they are: Receipts, GiftTokens, PendingGift (Robux purchases and gifts in flight),
	    RecentMatchIds (reward idempotency: a match already paid is never paid twice), Settings (the
	    player's controls and audio, not progress), CreatedAt / LastLoginAt / Logins (account history)
	    and SchemaVersion;
	  * Inventory: only the premium (paid) skin copies (ItemCatalog.Skins[SkinId].Premium), the base
	    copy of each weapon that has one, and the existing copy of each starter item stay, with their
	    instance ids, serials and NextId (no id is ever reused, no serial is taken again); everything
	    else bought or granted goes;
	  * Favorites: the old favourites that are still owned (so they stay valid).
	Level 1, 0 XP, 0 coins, empty stats / medals / match history / weapon kills, the starter loadouts
	and the start-owned cosmetics come from ProfileSchema.new. Then InventoryService:SyncUnlocks (missing
	starter items, level-1 unlocks, loadout repair, LoadoutChanged) and DataService:SaveAsync (yields;
	a failed save falls back to RequestSave). Players only, no bots. In Studio this writes the Studio
	profile store (or the Studio mock), and the result says so.
	(titles build 2026-10-12) Then TitleService:Refresh, so the TitleId attributes drop the old title at once
	(a developer gets the Developer title back the same way).
	(audit 2026-11-12, server_meta#2 / #12) Every paid field is kept too: Gems (gem packs are Robux products), Currency (coin
	packs are Robux products too, Shop v2 D45), Crates / Consumables / Boosts (bought with gems) and CrateLog (the record of
	those openings); crate skin copies stay like premium ones. Only the RESET fields are reset: a field added to the profile
	later is KEPT until someone lists it (Audit/Server/ResetData fails until every profile field is in KEEP or RESET). First
	the old profile is written to the player's backup key (DataService:BackupProfile; no backup, no reset); the save runs in
	pcall; another admin's data can't be reset (an admin may reset their own).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Guards = require(script.Parent.Parent.Guards)
local ProfileSchema = require(script.Parent.Parent.Parent.DataService.ProfileSchema)

-- Top-level fields the reset leaves alone. (audit 2026-11-12, server_meta#2) Every paid field is here; a field in neither
-- list is kept too (never wiped by accident).
local KEEP: { [string]: boolean } = {
	SchemaVersion = true,
	Receipts = true,
	GiftTokens = true,
	PendingGift = true,
	RecentMatchIds = true,
	Settings = true,
	CreatedAt = true,
	LastLoginAt = true,
	Logins = true,
	Gems = true, -- (audit 2026-11-12) gem packs are Robux products
	Currency = true, -- (audit 2026-11-12) coin packs are Robux products too (Shop v2 D45)
	Crates = true, -- (audit 2026-11-12) bought with gems (or earned: kept either way)
	Consumables = true, -- (audit 2026-11-12) bought with gems
	Boosts = true, -- (audit 2026-11-12) running boosts, bought with gems
	CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)
	PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)
	Ranked = true, -- (audit 2026-11-13, decision 6) the ranked record: earned rank and rating, abandon lockouts
}

-- (audit 2026-11-12, server_meta#2) The progress a reset clears: each takes ProfileSchema.new's value (Inventory and
-- Favorites as the header says). Every other field is kept.
local RESET: { [string]: boolean } = {
	Level = true,
	Xp = true,
	TotalXp = true,
	OwnedCosmetics = true,
	Stats = true,
	Medals = true,
	RecentMatches = true,
	Loadouts = true,
	SelectedLoadout = true,
	Inventory = true,
	Favorites = true,
	WeaponKills = true,
	Quests = true,
	EquippedTitle = true,
	Passives = true,
	Seen = true,
	KeyBinds = true,
	SkinByGun = true,
	Missions = true,
}

local STARTER: { [string]: boolean } = {}
for _, itemId in ItemCatalog.StarterItems do
	STARTER[itemId] = true
end

local REASONS: { [string]: string } = {
	NotLoaded = "profile isn't loaded yet",
	NotReady = "profiles aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
}

local function reasonText(reason: any): string
	local text = if reason == nil then "unknown error" else tostring(reason)
	return REASONS[text] or text
end

local function storeNote(ctx: any): string
	if not ctx.IsStudio then
		return ""
	end
	local kind: any = nil
	pcall(function()
		kind = ctx.Services.DataService:GetStoreKind()
	end)
	return if kind == "Mock" then " (Studio mock store)" else " (Studio profile store)"
end

local function isPremium(copy: any): boolean
	if type(copy) ~= "table" or type(copy.SkinId) ~= "string" then
		return false
	end
	local skin = ItemCatalog.Skins[copy.SkinId]
	-- (audit 2026-11-12, server_meta#2) crate skins too: they come from crates, which are bought with gems
	return skin ~= nil and (skin.Premium == true or skin.Crate ~= nil)
end

local function instanceNumber(id: string): number
	local digits = string.match(id, "^i(%d+)$")
	return if digits ~= nil then (tonumber(digits) or 0) else math.huge
end

-- The copies a reset keeps (see the header) and how many of them are premium skins.
local function keptInventory(inventory: any): (any, number)
	local ids: { string } = {}
	for id in inventory.Items do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string): boolean
		local na, nb = instanceNumber(a), instanceNumber(b)
		if na ~= nb then
			return na < nb
		end
		return a < b
	end)
	local items: { [string]: any } = {}
	local premiumItems: { [string]: boolean } = {}
	local premium = 0
	for _, id in ids do
		local copy = inventory.Items[id]
		if isPremium(copy) then
			items[id] = copy
			premiumItems[copy.ItemId] = true
			premium += 1
		end
	end
	local baseKept: { [string]: boolean } = {}
	for _, id in ids do
		local copy = inventory.Items[id]
		if
			type(copy) == "table"
			and copy.SkinId == nil
			and not baseKept[copy.ItemId]
			and (STARTER[copy.ItemId] or premiumItems[copy.ItemId])
		then
			items[id] = copy
			baseKept[copy.ItemId] = true
		end
	end
	return { Items = items, NextId = inventory.NextId }, premium
end

-- Resets `profile` in place from `fresh` (a ProfileSchema.new table). Returns the premium copies kept.
local function resetProfile(profile: any, fresh: any): number
	local inventory, premium = keptInventory(profile.Inventory)
	local oldFavorites = if type(profile.Favorites) == "table" then profile.Favorites else {}
	local keys: { string } = {}
	for key in profile do
		table.insert(keys, key)
	end
	for key in fresh do
		if profile[key] == nil then
			table.insert(keys, key)
		end
	end
	for _, key in keys do
		if RESET[key] and not KEEP[key] then -- (audit 2026-11-12) only the listed progress
			profile[key] = fresh[key]
		end
	end
	profile.Inventory = inventory
	local favorites: { string } = {}
	for _, id in oldFavorites do
		if inventory.Items[id] ~= nil and table.find(favorites, id) == nil then
			table.insert(favorites, id)
		end
	end
	profile.Favorites = favorites
	return premium
end

-- (audit 2026-11-12, server_meta#12) another admin's data can't be reset (an admin may reset their own: test profiles).
local function notAnotherAdmin(ctx: any): (string?, number?)
	for _, target in Guards.targetsOf(ctx.Args[1]) do
		if target.Player ~= ctx.Caller and Guards.isAdminTarget(ctx.Admins, target) then
			return string.format("%s is an admin", tostring(target.Name)), 1
		end
	end
	return nil
end

local function run(ctx: any, target: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local data = ctx.Services.DataService
	local inventory = ctx.Services.InventoryService
	if data == nil then
		return ctx.Fail("Player data isn't available")
	end
	local player = target.Player
	if data:GetProfileData(player) == nil then
		return ctx.Fail("%s's profile isn't loaded yet", target.Name)
	end
	local now = os.time()
	if type(ctx.Effects) == "table" and type(ctx.Effects.Now) == "function" then
		local ok, value = pcall(ctx.Effects.Now)
		if ok and type(value) == "number" then
			now = value
		end
	end
	-- (audit 2026-11-12, server_meta#2 / #12) a copy of the old profile first: no backup, no reset
	local caller = ctx.Caller
	local by = if type(caller) == "table" or typeof(caller) == "Instance" then tostring((caller :: any).UserId) else "?"
	local called, backedUp, backupWhy = pcall(function()
		return data:BackupProfile(player, string.format("resetdata by %s", by))
	end)
	if not called or backedUp ~= true then
		return ctx.Fail(
			"Couldn't back up %s's data first, so nothing was reset: %s",
			target.Name,
			reasonText(if called then backupWhy else backedUp)
		)
	end
	ctx.Log("backed up the data of %s (%d) before the reset", target.Name, target.UserId)
	local fresh = ProfileSchema.new(now)
	local premium = 0
	local ok, why = data:Update(player, function(profile: any)
		premium = resetProfile(profile, fresh)
	end)
	if not ok then
		return ctx.Fail("Couldn't reset %s's data: %s", target.Name, reasonText(why))
	end
	if inventory ~= nil then
		inventory:SyncUnlocks(player)
	end
	local titles = ctx.Services.TitleService
	if titles ~= nil then
		pcall(function()
			titles:Refresh(player)
		end)
	end
	local saveRan, saveResult = pcall(function() -- (audit 2026-11-12, server_meta#12)
		return data:SaveAsync(player)
	end)
	local saved = saveRan and saveResult == true
	if not saved then
		data:RequestSave(player)
	end
	ctx.Log("reset the data of %s (%d), kept %d premium copies", target.Name, target.UserId, premium)
	local kept = if premium > 0
		then string.format("kept %d paid item%s and the Robux receipts", premium, if premium == 1 then "" else "s")
		else "kept the Robux receipts"
	local where = storeNote(ctx)
	if not saved then
		return ctx.Ok("Reset %s's data; %s. The save failed, so it saves at the next autosave%s", target.Name, kept, where)
	end
	return ctx.Ok("Reset %s's data and saved it; %s%s", target.Name, kept, where)
end

return {
	Name = "resetdata",
	Group = "Data",
	Description = "Reset a player's progress (keeps Robux purchases)",
	Order = 430,
	Confirm = true,
	Args = {
		{ Name = "player", Type = "Player" },
	},
	Guards = { notAnotherAdmin }, -- (audit 2026-11-12, server_meta#12)
	Run = run,
}
