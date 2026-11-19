-- audit-server rollback part 1 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local lib = SS.DevTools:FindFirstChild("AuditServerEditLib") or Instance.new("StringValue")
lib.Name = "AuditServerEditLib"
lib.Archivable = false
lib.Value = [===[
-- audit-server edit helper (kept in Studio as the non-Archivable StringValue ServerStorage.DevTools.AuditServerEditLib).
-- Use:  local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
--   H.sum(s)                         (h * 31 + byte) mod 2^32
--   H.resolve("A.B.Name.spec")       an instance by dotted path (names may hold dots)
--   H.splice(path, before, hunks, apply)  hunks = { { old, new }, ... } written with "⇥" for each tab; every old must
--       match exactly once (in order, on the running result); the result must compile (loadstring) and the live checksum
--       must equal `before` first. apply = false: dry run. Returns "ok <bytes> <before> -> <after>" or raises.
--   H.write(path, source, className?, apply)  creates (or replaces, gated by the caller) a script's whole source.
local ScriptEditorService = game:GetService("ScriptEditorService")
local H = {}
local TAB = "\226\135\165" -- ⇥

function H.sum(s: string): number
	local h = 0
	local n = #s
	local i = 1
	while i <= n do
		local j = math.min(i + 4095, n)
		for _, b in { string.byte(s, i, j) } do
			h = (h * 31 + b) % 4294967296
		end
		i = j + 1
	end
	return h
end

function H.resolve(path: string): Instance?
	local segs = string.split(path, ".")
	local cur: Instance = game
	local i = 1
	if segs[1] == "game" then
		i = 2
	end
	while i <= #segs do
		local found: Instance? = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end

function H.tabs(text: string): string
	return (string.gsub(text, TAB, "\t"))
end

function H.splice(path: string, before: number, hunks: { { string } }, apply: boolean): string
	local inst = H.resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script " .. path)
	local src = (inst :: any).Source :: string
	local live = H.sum(src)
	assert(live == before, string.format("%s: live checksum %d, expected %d (changed by someone else?)", path, live, before))
	assert(string.find(src, TAB, 1, true) == nil, path .. " already holds the tab marker")
	for index, hunk in hunks do
		local old, new = H.tabs(hunk[1]), H.tabs(hunk[2])
		local a, b = string.find(src, old, 1, true)
		assert(a ~= nil, string.format("%s hunk %d: not found", path, index))
		assert(string.find(src, old, b + 1, true) == nil, string.format("%s hunk %d: matches twice", path, index))
		src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	end
	local fn, err = loadstring(src)
	assert(fn ~= nil, path .. ": does not compile: " .. tostring(err))
	assert(string.sub(src, 1, 9) == "--!strict", path .. ": lost --!strict")
	local after = H.sum(src)
	if apply then
		ScriptEditorService:UpdateSourceAsync(inst, function()
			return src
		end)
		assert(H.sum((inst :: any).Source) == after, path .. ": the write did not land")
	end
	return string.format("%s %s %d bytes %d -> %d", if apply then "ok" else "dry", path, #src, before, after)
end

function H.write(parentPath: string, name: string, className: string, source: string, apply: boolean): string
	local parent = H.resolve(parentPath)
	assert(parent ~= nil, "no parent " .. parentPath)
	local text = H.tabs(source)
	local fn, err = loadstring(text)
	assert(fn ~= nil, name .. ": does not compile: " .. tostring(err))
	if not apply then
		return string.format("dry %s.%s %d bytes %d", parentPath, name, #text, H.sum(text))
	end
	local inst = parent:FindFirstChild(name)
	if inst == nil then
		inst = Instance.new(className)
		inst.Name = name
		inst.Archivable = true
		inst.Parent = parent
	end
	ScriptEditorService:UpdateSourceAsync(inst, function()
		return text
	end)
	assert(H.sum((inst :: any).Source) == H.sum(text), name .. ": the write did not land")
	return string.format("ok %s.%s %d bytes %d", parentPath, name, #text, H.sum(text))
end

return H
]===]
lib.Parent = SS.DevTools
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part1") or Instance.new("StringValue")
part.Name = "Part1"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.DataService.ProfileSchema", 3476784778, 1594820641, {
	{ [==[⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)
⇥if not purchaseLogOk then
⇥⇥return false, purchaseLogReason
⇥end
⇥-- (v15, audit 2026-11-13, decision 6) Ranked: absent (never played ranked) or a record RankedRecord.reconcile keeps as it is
⇥if data.Ranked ~= nil and not (type(data.Ranked) == "table" and Util.deepEqual((RankedRecord.reconcile(data.Ranked, 0, 0)), data.Ranked)) then
⇥⇥return false, "Ranked must be a ranked record (RankedService/RankedRecord)"
⇥end
]==], [==[⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)
⇥if not purchaseLogOk then
⇥⇥return false, purchaseLogReason
⇥end
]==] },
	{ [==[⇥⇥PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)
⇥⇥Ranked = ranked, -- (v15, audit 2026-11-13, decision 6)
]==], [==[⇥⇥PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)
]==] },
	{ [==[⇥note("PurchaseLog", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))
⇥-- (v15, audit 2026-11-13, decision 6) the ranked record: absent (never played ranked, or saved before v15) stays absent
⇥-- without a repair; a table is normalised by RankedRecord.reconcile; anything else is dropped
⇥local ranked: RankedRecord.Record? = if type(data.Ranked) == "table" then (RankedRecord.reconcile(data.Ranked, 0, now)) else nil
⇥note("Ranked", data.Ranked ~= nil and not Util.deepEqual(ranked, data.Ranked))
]==], [==[⇥note("PurchaseLog", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))
]==] },
	{ [==[⇥⇥PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet
⇥⇥-- (v15, audit 2026-11-13, decision 6) no Ranked: it stays absent until the first ranked match
]==], [==[⇥⇥PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet
]==] },
	{ [==[⇥PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)
⇥Ranked = true, -- (v15, audit 2026-11-13, decision 6)
]==], [==[⇥PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)
]==] },
	{ [==[⇥PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)
⇥Ranked: RankedRecord.Record?, -- (v15, audit 2026-11-13, decision 6) the ranked record, absent until the first ranked match (server-only)
]==], [==[⇥PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)
]==] },
	{ [==[local SettingsSchema = require(script.Parent.SettingsSchema)
local Util = require(script.Parent.Util)
local RankedRecord = require(script.Parent.Parent.RankedService.RankedRecord) -- (v15, audit 2026-11-13, decision 6) the record's one shape
]==], [==[local SettingsSchema = require(script.Parent.SettingsSchema)
local Util = require(script.Parent.Util)
]==] },
	{ [==[⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).
(audit 2026-11-13, decision 6, server_match#2: v15, a version-only bump, Migrations v14ToV15; RankedService is its only writer,
through DataService:Update (RankedService/RankedProfile), while RankedConfig.Storage.UseDataStores and UseProfile are on)
⇥  Ranked = the ranked record (RankedService/RankedRecord: rating, visible rank, placements, season and career stats, the
⇥    abandon penalty, RecentMatchIds so a match counts once, history, pending season rewards). Absent until the player's
⇥    first ranked match: reconcile keeps it absent WITHOUT a repair, normalises a stored table with RankedRecord.reconcile
⇥    and drops anything else; validate accepts it absent or as a record RankedRecord.reconcile keeps as it is. Server-only:
⇥    the owner view never carries it (RankedStatus does).
]==], [==[⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).
]==] },
	{ [==[⇥if not missionsOk then
⇥⇥return false, missionsReason
⇥end
⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)
⇥if not purchaseLogOk then
⇥⇥return false, purchaseLogReason
⇥end
]==], [==[⇥if not missionsOk then
⇥⇥return false, missionsReason
⇥end
]==] },
	{ [==[-- (v14, audit 2026-11-13, decision 1) PurchaseLog: absent (a migrated profile not reconciled yet) or an array of at most
-- MaxPurchaseLog rows { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }.
local function validatePurchaseLog(data: any): (boolean, string?)
⇥local log = data.PurchaseLog
⇥if log == nil then
⇥⇥return true, nil
⇥end
⇥if not Util.isArray(log) or #log > ProfileSchema.MaxPurchaseLog then
⇥⇥return false, string.format("PurchaseLog must be an array of at most %d", ProfileSchema.MaxPurchaseLog)
⇥end
⇥for index, entry in log do
⇥⇥if not validPurchaseLogEntry(entry) then
⇥⇥⇥return false, string.format("PurchaseLog[%d] must be { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }", index)
⇥⇥end
⇥end
⇥return true, nil
end

-- (v9, weapons screen) Passives: at most MaxPassiveWeapons item ids -> arrays of at most PassiveConfig.Slots unique passive
]==], [==[-- (v9, weapons screen) Passives: at most MaxPassiveWeapons item ids -> arrays of at most PassiveConfig.Slots unique passive
]==] },
	{ [==[⇥⇥Missions = missions, -- (2026-11-04, Missions build)
⇥⇥PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)
]==], [==[⇥⇥Missions = missions, -- (2026-11-04, Missions build)
]==] },
	{ [==[⇥note("Missions", data.Missions ~= nil and missionsChanged)
⇥-- (v14, audit 2026-11-13, decision 1) the Robux purchase log: absent (saved before v14) becomes {} without a repair
⇥local purchaseLog = reconcilePurchaseLog(data.PurchaseLog, now)
⇥note("PurchaseLog", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))
]==], [==[⇥note("Missions", data.Missions ~= nil and missionsChanged)
]==] },
	{ [==[⇥while #list > ProfileSchema.MaxCrateLog do
⇥⇥table.remove(list, 1)
⇥end
⇥return list
end

-- (v14, audit 2026-11-13, decision 1) The fields of one stored PurchaseLog row.
local PURCHASE_LOG_FIELDS: { [string]: boolean } = {
⇥At = true,
⇥PurchaseId = true,
⇥ProductId = true,
⇥Robux = true,
⇥Kind = true,
⇥Id = true,
⇥Grant = true,
}

-- (v14) One stored PurchaseLog row, strictly (StoreService/Store.logPurchase writes only rows like this).
local function validPurchaseLogEntry(value: any): boolean
⇥if type(value) ~= "table" then
⇥⇥return false
⇥end
⇥for key in value do
⇥⇥if not PURCHASE_LOG_FIELDS[key] then
⇥⇥⇥return false
⇥⇥end
⇥end
⇥return MathUtil.isFinite(value.At)
⇥⇥and value.At >= 0
⇥⇥and Util.isShortString(value.PurchaseId, ProfileSchema.ReceiptIdLength)
⇥⇥and Util.isInteger(value.ProductId)
⇥⇥and value.ProductId >= 0
⇥⇥and Util.isInteger(value.Robux)
⇥⇥and value.Robux >= 0
⇥⇥and Util.isShortString(value.Kind, ProfileSchema.PurchaseLogTextLength)
⇥⇥and Util.isShortString(value.Id, ProfileSchema.PurchaseLogTextLength)
⇥⇥and Util.isShortString(value.Grant, ProfileSchema.PurchaseLogTextLength)
end

-- (v14) The purchase log: each row normalised (unknown fields dropped, a bad time -> now, a bad product id / Robux -> 0)
-- and kept only when readable (PurchaseId, Kind, Id, Grant short strings); the newest MaxPurchaseLog kept, oldest first.
local function reconcilePurchaseLog(raw: any, now: number): { PurchaseLogEntry }
⇥local list: { PurchaseLogEntry } = {}
⇥if type(raw) ~= "table" then
⇥⇥return list
⇥end
⇥for _, value in ipairs(raw) do
⇥⇥if type(value) == "table" then
⇥⇥⇥local candidate = {
⇥⇥⇥⇥At = if MathUtil.isFinite(value.At) and value.At >= 0 then value.At else now,
⇥⇥⇥⇥PurchaseId = value.PurchaseId,
⇥⇥⇥⇥ProductId = wholeInRange(value.ProductId, 0, math.huge) or 0,
⇥⇥⇥⇥Robux = wholeInRange(value.Robux, 0, math.huge) or 0,
⇥⇥⇥⇥Kind = value.Kind,
⇥⇥⇥⇥Id = value.Id,
⇥⇥⇥⇥Grant = value.Grant,
⇥⇥⇥}
⇥⇥⇥if validPurchaseLogEntry(candidate) then
⇥⇥⇥⇥table.insert(list, (candidate :: any) :: PurchaseLogEntry)
⇥⇥⇥end
⇥⇥end
⇥end
⇥while #list > ProfileSchema.MaxPurchaseLog do
⇥⇥table.remove(list, 1)
⇥end
⇥return list
end
]==], [==[⇥while #list > ProfileSchema.MaxCrateLog do
⇥⇥table.remove(list, 1)
⇥end
⇥return list
end
]==] },
	{ [==[⇥⇥Gems = 0, -- (2026-11-04, Shop build) no gems
⇥⇥PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet
]==], [==[⇥⇥Gems = 0, -- (2026-11-04, Shop build) no gems
]==] },
	{ [==[⇥Missions = true, -- (2026-11-04, Missions build; additive at v12)
⇥PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)
]==], [==[⇥Missions = true, -- (2026-11-04, Missions build; additive at v12)
]==] },
	{ [==[ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax
-- (audit 2026-11-13, decision 1) PurchaseLog bounds (StoreService reads them): the purchases logged (as many as the receipts
-- kept), the longest Kind / Id / Grant text.
ProfileSchema.MaxPurchaseLog = ProfileSchema.MaxReceipts
ProfileSchema.PurchaseLogTextLength = 64
]==], [==[ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax
]==] },
	{ [==[⇥Missions: any?, -- (2026-11-04, Missions build; additive at v12) dailies, specials, RESET, track (Shared/Missions/MissionsStore)
⇥PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)
]==], [==[⇥Missions: any?, -- (2026-11-04, Missions build; additive at v12) dailies, specials, RESET, track (Shared/Missions/MissionsStore)
]==] },
	{ [==[⇥Refund: number, -- coins refunded (0 unless Dupe)
}

-- (v14, audit 2026-11-13, decision 1) One Robux purchase in the PurchaseLog (StoreService/Store.logPurchase appends; oldest first).
export type PurchaseLogEntry = {
⇥At: number, -- unix seconds
⇥PurchaseId: string, -- the receipt's PurchaseId (also in Receipts)
⇥ProductId: number, -- the developer product bought (0 = a Studio test purchase)
⇥Robux: number, -- the receipt's CurrencySpent
⇥Kind: string, -- "Buy" (a bundle), "Gift" (a bundle / deal / pack gift), "Pack", "Deal"
⇥Id: string, -- the bundle / pack / deal id, or the gift's ref ("Deal:<id>" / "Pack:<id>"; "Tier:<rarity>" refunded)
⇥Grant: string, -- the bundle id, the deal's skin id, "Gems:<n>", "Coins:<n>", "GiftToken", "Refund:<gems>"
}
]==], [==[⇥Refund: number, -- coins refunded (0 unless Dupe)
}
]==] },
	{ [==[⇥    MissionsStore's. The owner view carries it as ProfileView.Missions (Shared/Missions/MissionsView; nil until drawn).
(audit 2026-11-13, decision 1, server_meta#5: v14, a version-only bump, Migrations v13ToV14; StoreService/Store.logPurchase
is its only writer, inside the update that records the buyer's receipt)
⇥  PurchaseLog = { { At, PurchaseId, ProductId, Robux, Kind, Id, Grant } } (one row per Robux purchase the player made:
⇥    the receipt's PurchaseId and ProductId, Robux = its CurrencySpent, Kind "Buy" | "Gift" | "Pack" | "Deal", Id the
⇥    bundle / pack / deal id or the gift's ref, Grant a short text: the bundle id, the deal's skin id, "Gems:<n>",
⇥    "Coins:<n>", "GiftToken" or "Refund:<gems>"; the newest MaxPurchaseLog (= MaxReceipts), oldest first). A profile
⇥    saved before v14 has none: reconcile makes it {} WITHOUT a repair and validate accepts it absent. reconcile drops
⇥    unreadable rows (a bad time -> now, a bad number -> 0) and trims the log; validate refuses anything else.
⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).
]==], [==[⇥    MissionsStore's. The owner view carries it as ProfileView.Missions (Shared/Missions/MissionsView; nil until drawn).
]==] },
	{ [==[⇥if not Util.isArray(tokens) or #tokens > ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)
]==], [==[⇥if not Util.isArray(tokens) or #tokens > ProfileSchema.MaxGiftTokens then
]==] },
	{ [==[⇥for _, value in ipairs(raw) do
⇥⇥if #list >= ProfileSchema.MaxGiftTokensStored then -- (audit 2026-11-12, server_meta#26)
]==], [==[⇥for _, value in ipairs(raw) do
⇥⇥if #list >= ProfileSchema.MaxGiftTokens then
]==] },
	{ [==[ProfileSchema.MaxGiftTokens = 50
-- (audit 2026-11-12, server_meta#25 #26) a paid receipt always fits: prompts stop at MaxGiftTokens, the stored list
-- may hold this many (a purchase that turns into a token, gift receipts that were already in flight)
ProfileSchema.MaxGiftTokensStored = ProfileSchema.MaxGiftTokens + 10
]==], [==[ProfileSchema.MaxGiftTokens = 50
]==] },
	{ [==[⇥⇥Consumables = knownCopy(data.Consumables, ConsumableConfig.IsItem), -- (audit 2026-11-12) known ids only
⇥⇥Boosts = knownCopy(data.Boosts, isBoostKind) :: any,]==], [==[⇥⇥Consumables = if type(data.Consumables) == "table" then table.clone(data.Consumables) else {},
⇥⇥Boosts = if type(data.Boosts) == "table" then table.clone(data.Boosts) :: any else {},]==] },
	{ [==[⇥⇥-- (v7, titles) (audit 2026-11-12, server_meta#1) a stored title this build does not know shows as none
⇥⇥EquippedTitle = if TitleConfig.IsTitle(data.EquippedTitle) then data.EquippedTitle else TitleConfig.None,
⇥⇥Crates = knownCopy(data.Crates, CrateConfig.IsCrate), -- (v8, skin crates) the counts (audit 2026-11-12: known ids)]==], [==[⇥⇥EquippedTitle = if type(data.EquippedTitle) == "string" then data.EquippedTitle else TitleConfig.None, -- (v7, titles)
⇥⇥Crates = if type(data.Crates) == "table" then table.clone(data.Crates) else {}, -- (v8, skin crates) the counts]==] },
	{ [==[-- (v9, weapons screen) A deep copy of the equipped passives per weapon. (audit 2026-11-12, server_meta#1) Only
-- PassiveConfig weapons and their own passive ids: ids this build does not know stay stored, unseen.
local function passivesView(data: ProfileData): { [string]: { string } }
⇥local copy: { [string]: { string } } = {}
⇥if type(data.Passives) == "table" then
⇥⇥for itemId, list in data.Passives do
⇥⇥⇥if not isPassiveWeapon(itemId) then
⇥⇥⇥⇥continue
⇥⇥⇥end
⇥⇥⇥local known: { string } = {}
⇥⇥⇥for _, id in list do
⇥⇥⇥⇥if PassiveConfig.find(itemId, id) ~= nil then
⇥⇥⇥⇥⇥table.insert(known, id)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #known > 0 then
⇥⇥⇥⇥copy[itemId] = known
⇥⇥⇥end
⇥⇥end
⇥end
⇥return copy
end

-- (audit 2026-11-12, server_meta#1) A copy of an id -> number table with only the ids `known` accepts (the owner view
-- of Crates, Consumables and Boosts: ids this build does not know stay stored, unseen).
local function knownCopy(raw: any, known: (string) -> boolean): { [string]: number }
⇥local copy: { [string]: number } = {}
⇥if type(raw) == "table" then
⇥⇥for id, value in raw do
⇥⇥⇥if type(id) == "string" and known(id) then
⇥⇥⇥⇥copy[id] = value
⇥⇥⇥end
⇥⇥end
⇥end
⇥return copy
end]==], [==[-- (v9, weapons screen) A deep copy of the equipped passives per weapon.
local function passivesView(data: ProfileData): { [string]: { string } }
⇥local copy: { [string]: { string } } = {}
⇥if type(data.Passives) == "table" then
⇥⇥for itemId, list in data.Passives do
⇥⇥⇥copy[itemId] = table.clone(list)
⇥⇥end
⇥end
⇥return copy
end]==] },
	{ [==[-- (v10, Inventory build) Consumables: at most MaxConsumableKinds item ids -> whole counts in 0..MaxConsumablesOwned;
-- Boosts: at most MaxBoostKinds kinds -> whole unix seconds in 0..MaxBoostUntil. (audit 2026-11-12, server_meta#1) Any
-- short id / kind: the ones this build does not know are kept by reconcile.
local function validateConsumables(data: any): (boolean, string?)
⇥local owned = data.Consumables
⇥if type(owned) ~= "table" then
⇥⇥return false, "Consumables must be a table"
⇥end
⇥local kinds = 0
⇥for id, count in owned do
⇥⇥kinds += 1
⇥⇥if not Util.isShortString(id, ID_LENGTH) then
⇥⇥⇥return false, "Consumables keys must be item ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
⇥⇥⇥return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
⇥⇥end
⇥end
⇥if kinds > ProfileSchema.MaxConsumableKinds then
⇥⇥return false, "Consumables holds too many kinds"
⇥end
⇥local boosts = data.Boosts
⇥if type(boosts) ~= "table" then
⇥⇥return false, "Boosts must be a table"
⇥end
⇥local boostKinds = 0
⇥for kind, untilValue in boosts do
⇥⇥boostKinds += 1
⇥⇥if not Util.isShortString(kind, ID_LENGTH) then
⇥⇥⇥return false, "Boosts keys must be boost kinds"
⇥⇥end
⇥⇥if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
⇥⇥⇥return false, string.format("Boosts.%s must be a whole unix time", kind)
⇥⇥end
⇥end
⇥if boostKinds > ProfileSchema.MaxBoostKinds then
⇥⇥return false, "Boosts holds too many kinds"
⇥end
⇥return true, nil
end]==], [==[-- (v10, Inventory build) Consumables: known item ids -> whole counts in 0..MaxConsumablesOwned; Boosts: BoostKinds ->
-- whole unix seconds in 0..MaxBoostUntil.
local function validateConsumables(data: any): (boolean, string?)
⇥local owned = data.Consumables
⇥if type(owned) ~= "table" then
⇥⇥return false, "Consumables must be a table"
⇥end
⇥for id, count in owned do
⇥⇥if not ConsumableConfig.IsItem(id) then
⇥⇥⇥return false, "Consumables keys must be item ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
⇥⇥⇥return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
⇥⇥end
⇥end
⇥local boosts = data.Boosts
⇥if type(boosts) ~= "table" then
⇥⇥return false, "Boosts must be a table"
⇥end
⇥for kind, untilValue in boosts do
⇥⇥if type(kind) ~= "string" or table.find(ConsumableConfig.BoostKinds, kind) == nil then
⇥⇥⇥return false, "Boosts keys must be boost kinds"
⇥⇥end
⇥⇥if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
⇥⇥⇥return false, string.format("Boosts.%s must be a whole unix time", kind)
⇥⇥end
⇥end
⇥return true, nil
end]==] },
	{ [==[-- (v8, skin crates) Crates: at most MaxCrateKinds crate ids -> whole counts in 0..MaxCratesOwned (audit 2026-11-12,
-- server_meta#1: any short id, the ones this build does not know are kept); CrateLog: at most MaxCrateLog entries.
local function validateCrates(data: any): (boolean, string?)
⇥local crates = data.Crates
⇥if type(crates) ~= "table" then
⇥⇥return false, "Crates must be a table"
⇥end
⇥local kinds = 0
⇥for id, count in crates do
⇥⇥kinds += 1
⇥⇥if not Util.isShortString(id, ID_LENGTH) then
⇥⇥⇥return false, "Crates keys must be crate ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxCratesOwned) then
⇥⇥⇥return false, string.format("Crates.%s must be a whole number in 0..%d", id, ProfileSchema.MaxCratesOwned)
⇥⇥end
⇥end
⇥if kinds > ProfileSchema.MaxCrateKinds then
⇥⇥return false, "Crates holds too many kinds"
⇥end
⇥local log = data.CrateLog]==], [==[-- (v8, skin crates) Crates: known crate ids -> whole counts in 0..MaxCratesOwned; CrateLog: at most MaxCrateLog entries.
local function validateCrates(data: any): (boolean, string?)
⇥local crates = data.Crates
⇥if type(crates) ~= "table" then
⇥⇥return false, "Crates must be a table"
⇥end
⇥for id, count in crates do
⇥⇥if not CrateConfig.IsCrate(id) then
⇥⇥⇥return false, "Crates keys must be crate ids"
⇥⇥end
⇥⇥if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxCratesOwned) then
⇥⇥⇥return false, string.format("Crates.%s must be a whole number in 0..%d", id, ProfileSchema.MaxCratesOwned)
⇥⇥end
⇥end
⇥local log = data.CrateLog]==] },
	{ [==[-- (v7, titles build) EquippedTitle: "" or a title id the profile owns (in OwnedCosmetics). (audit 2026-11-12,
-- server_meta#1) An owned id no config of this build knows counts as a title too (keepableTitle: a newer build's).
local function validateTitle(data: any): (boolean, string?)
⇥local id = data.EquippedTitle
⇥if type(id) ~= "string" then
⇥⇥return false, "EquippedTitle must be a string"
⇥end
⇥if id == TitleConfig.None then
⇥⇥return true, nil
⇥end
⇥if not TitleConfig.IsTitle(id) and not (Util.isShortString(id, ID_LENGTH) and ItemCatalog.Items[id] == nil) then]==], [==[-- (v7, titles build) EquippedTitle: "" or a known title id the profile owns (in OwnedCosmetics).
local function validateTitle(data: any): (boolean, string?)
⇥local id = data.EquippedTitle
⇥if type(id) ~= "string" then
⇥⇥return false, "EquippedTitle must be a string"
⇥end
⇥if id == TitleConfig.None then
⇥⇥return true, nil
⇥end
⇥if not TitleConfig.IsTitle(id) then]==] },
	{ [==[-- (v10, Inventory build) Consumables: counts floored and clamped into 0..MaxConsumablesOwned (a negative, NaN or
-- non-number count becomes 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings;
-- ConsumableConfig ids first, at most MaxConsumableKinds): ConsumableService uses only ConsumableConfig ids and the
-- owner view lists only those.
local function reconcileConsumables(raw: any): { [string]: number }
⇥local owned: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return owned
⇥end
⇥for _, id in keptIds(raw, anyValue, ConsumableConfig.IsItem, ProfileSchema.MaxConsumableKinds) do
⇥⇥owned[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxConsumablesOwned) or 0
⇥end
⇥return owned
end

local function readableBoost(value: any): boolean
⇥return wholeInRange(value, 0, ProfileSchema.MaxBoostUntil) ~= nil
end

-- (v10) Boosts: kinds with a readable time (floored, clamped into 0..MaxBoostUntil); an unreadable time is dropped (the
-- boost reads as never used). (audit 2026-11-12, server_meta#1) Kinds this build does not know are kept the same way
-- (short strings; BoostKinds first, at most MaxBoostKinds); ConsumableService reads only BoostKinds.
local function reconcileBoosts(raw: any): { [string]: number }
⇥local boosts: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return boosts
⇥end
⇥for _, kind in keptIds(raw, readableBoost, isBoostKind, ProfileSchema.MaxBoostKinds) do
⇥⇥boosts[kind] = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil) :: number
⇥end
⇥return boosts
end]==], [==[-- (v10, Inventory build) Consumables: known ConsumableConfig ids only (others dropped), counts floored and clamped into
-- 0..MaxConsumablesOwned (a negative, NaN or non-number count becomes 0).
local function reconcileConsumables(raw: any): { [string]: number }
⇥local owned: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return owned
⇥end
⇥for id, count in raw do
⇥⇥if ConsumableConfig.IsItem(id) then
⇥⇥⇥owned[id] = wholeInRange(count, 0, ProfileSchema.MaxConsumablesOwned) or 0
⇥⇥end
⇥end
⇥return owned
end

-- (v10) Boosts: only ConsumableConfig.BoostKinds keys with a readable time (floored, clamped into 0..MaxBoostUntil);
-- anything else is dropped (the boost reads as never used).
local function reconcileBoosts(raw: any): { [string]: number }
⇥local boosts: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return boosts
⇥end
⇥for _, kind in ConsumableConfig.BoostKinds do
⇥⇥local value = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil)
⇥⇥if value ~= nil then
⇥⇥⇥boosts[kind] = value
⇥⇥end
⇥end
⇥return boosts
end]==] },
	{ [==[-- (v9, weapons screen) Equipped passives: per weapon the stored order without duplicates, at most PassiveConfig.Slots;
-- empty lists are dropped. Unlocks are not checked here (kills only grow; InventoryService checks them on every
-- change). (audit 2026-11-12, server_meta#1) Weapons and passive ids this build does not know are KEPT (short strings;
-- at most MaxPassiveWeapons weapons, PassiveConfig weapons first): WeaponTuning.effective and InventoryService use only
-- PassiveConfig ids and the owner view lists only those.
local function reconcilePassives(raw: any): { [string]: { string } }
⇥local passives: { [string]: { string } } = {}
⇥if type(raw) ~= "table" then
⇥⇥return passives
⇥end
⇥local lists: { [string]: { string } } = {}
⇥for itemId, list in raw do
⇥⇥if not Util.isShortString(itemId, ID_LENGTH) or type(list) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥local kept: { string } = {}
⇥⇥for _, id in ipairs(list) do
⇥⇥⇥if #kept >= PassiveConfig.Slots then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥if Util.isShortString(id, ID_LENGTH) and table.find(kept, id) == nil then
⇥⇥⇥⇥table.insert(kept, id)
⇥⇥⇥end
⇥⇥end
⇥⇥if #kept > 0 then
⇥⇥⇥lists[itemId] = kept
⇥⇥end
⇥end
⇥for _, itemId in keptIds(lists, anyValue, isPassiveWeapon, ProfileSchema.MaxPassiveWeapons) do
⇥⇥passives[itemId] = lists[itemId]
⇥end
⇥return passives
end]==], [==[-- (v9, weapons screen) Equipped passives: only PassiveConfig weapons, only that weapon's own passive ids, in the stored
-- order without duplicates, at most PassiveConfig.Slots per weapon; empty lists are dropped. Unlocks are not checked
-- here (kills only grow; InventoryService checks them on every change).
local function reconcilePassives(raw: any): { [string]: { string } }
⇥local passives: { [string]: { string } } = {}
⇥if type(raw) ~= "table" then
⇥⇥return passives
⇥end
⇥for itemId, list in raw do
⇥⇥if type(itemId) ~= "string" or PassiveConfig.get(itemId) == nil or type(list) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥local kept: { string } = {}
⇥⇥for _, id in ipairs(list) do
⇥⇥⇥if #kept >= PassiveConfig.Slots then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥if type(id) == "string" and PassiveConfig.find(itemId, id) ~= nil and table.find(kept, id) == nil then
⇥⇥⇥⇥table.insert(kept, id)
⇥⇥⇥end
⇥⇥end
⇥⇥if #kept > 0 then
⇥⇥⇥passives[itemId] = kept
⇥⇥end
⇥end
⇥return passives
end]==] },
	{ [==[-- (v8) Unopened crates: counts floored and clamped into 0..MaxCratesOwned (a negative, NaN or non-number count becomes
-- 0). (audit 2026-11-12, server_meta#1) Ids this build does not know are KEPT (short strings; CrateConfig ids first, at
-- most MaxCrateKinds): a newer build's crate or a retired one survives a load and save here. CrateService only opens
-- CrateConfig ids and the owner view lists only those.
local function reconcileCrates(raw: any): { [string]: number }
⇥local crates: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return crates
⇥end
⇥for _, id in keptIds(raw, anyValue, CrateConfig.IsCrate, ProfileSchema.MaxCrateKinds) do
⇥⇥crates[id] = wholeInRange(raw[id], 0, ProfileSchema.MaxCratesOwned) or 0
⇥end
⇥return crates
end]==], [==[-- (v8) Unopened crates: known CrateConfig ids only (others dropped), counts floored and clamped into
-- 0..MaxCratesOwned (a negative, NaN or non-number count becomes 0).
local function reconcileCrates(raw: any): { [string]: number }
⇥local crates: { [string]: number } = {}
⇥if type(raw) ~= "table" then
⇥⇥return crates
⇥end
⇥for id, count in raw do
⇥⇥if CrateConfig.IsCrate(id) then
⇥⇥⇥crates[id] = wholeInRange(count, 0, ProfileSchema.MaxCratesOwned) or 0
⇥⇥end
⇥end
⇥return crates
end]==] },
	{ [==[-- (audit 2026-11-12, server_meta#1) The ids of `raw` (a table) with short-string keys whose value passes `valid`, at most
-- `limit`: the ids this build knows (`known`) first, then the others, each group sorted.
local function keptIds(raw: { [any]: any }, valid: (any) -> boolean, known: (string) -> boolean, limit: number): { string }
⇥local first: { string } = {}
⇥local rest: { string } = {}
⇥for id, value in raw do
⇥⇥if Util.isShortString(id, ID_LENGTH) and valid(value) then
⇥⇥⇥table.insert(if known(id) then first else rest, id)
⇥⇥end
⇥end
⇥table.sort(first)
⇥table.sort(rest)
⇥local ids: { string } = {}
⇥for _, group in { first, rest } do
⇥⇥for _, id in group do
⇥⇥⇥if #ids >= limit then
⇥⇥⇥⇥return ids
⇥⇥⇥end
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥end
⇥return ids
end

local function anyValue(_value: any): boolean
⇥return true
end

local function isBoostKind(kind: string): boolean
⇥return table.find(ConsumableConfig.BoostKinds, kind) ~= nil
end

local function isPassiveWeapon(itemId: string): boolean
⇥return PassiveConfig.get(itemId) ~= nil
end

-- (audit 2026-11-12, server_meta#1) Whether `id` is a worn title this build may keep: a short id the profile owns that is
-- a known title, or that no config of this build knows at all (a newer build's title: stored as it is, TitleService
-- publishes it as none and the owner view shows none). An id this build knows as something else is never a title.
local function keepableTitle(id: any, owned: any): boolean
⇥if not Util.isShortString(id, ID_LENGTH) or type(owned) ~= "table" or table.find(owned, id) == nil then
⇥⇥return false
⇥end
⇥return TitleConfig.IsTitle(id) or ItemCatalog.Items[id] == nil
end

-- (v7, titles build) The stored EquippedTitle, kept only when it is a title the profile owns (in `owned`, the reconciled
-- OwnedCosmetics: keepableTitle), else "". The Developer title follows the same rule (owned = granted to a developer by
-- TitleService, which also takes it back from anyone who is not a developer on load).
local function reconcileTitle(raw: any, owned: { string }): string
⇥if keepableTitle(raw, owned) then]==], [==[-- (v7, titles build) The stored EquippedTitle, kept only when it is a known title the profile owns (in `owned`, the
-- reconciled OwnedCosmetics), else "". The Developer title follows the same rule (owned = granted to a developer by
-- TitleService, which also takes it back from anyone who is not a developer on load).
local function reconcileTitle(raw: any, owned: { string }): string
⇥if TitleConfig.IsTitle(raw) and table.find(owned, raw) ~= nil then]==] },
	{ [==[}

-- (audit 2026-11-12) Every stored top-level field, sorted (Audit/Server's resetdata spec checks each one is classified).
function ProfileSchema.knownFields(): { string }
⇥local list: { string } = {}
⇥for key in KNOWN_FIELDS do
⇥⇥table.insert(list, key)
⇥end
⇥table.sort(list)
⇥return list
end

local function isSkinSlot(key: any): boolean]==], [==[}

local function isSkinSlot(key: any): boolean]==] },
	{ [==[ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
-- (audit 2026-11-12, server_meta#1) Id-keyed fields keep ids this build does not know (a crate, consumable or boost kind
-- from a newer build, or one a rolled-back config dropped): these caps bound the kinds stored (known ids kept first).
ProfileSchema.MaxCrateKinds = 64
ProfileSchema.MaxConsumableKinds = 64
ProfileSchema.MaxBoostKinds = 16
]==], [==[ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
]==] },
	{ [==[(audit 2026-11-12, server_meta#1) Id-keyed fields (Crates, Consumables, Boosts, Passives, EquippedTitle) keep ids this build
does not know (a newer build's or a retired config's): reconcile and validate check only shape and range (MaxCrateKinds,
MaxConsumableKinds, MaxBoostKinds, MaxPassiveWeapons), the owning services ignore unknown ids and the owner view lists
known ids only. Where the notes above say reconcile "drops unknown ids", it now keeps them.
(2026-11-06, live audit: v13 is a version-only bump, Migrations v12ToV13.]==], [==[(2026-11-06, live audit: v13 is a version-only bump, Migrations v12ToV13.]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 1 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
