--!strict
--[[
	StoreService/GiftInbox — gifts waiting for a recipient who was not in the buyer's server (weapon showroom,
	2026-10-08; PLAN §10). One key per recipient in the profile store (StoreConfig.InboxKeyPrefix .. userId),
	written only with UpdateAsync:
	  Record (Format 1): { Format = 1, Entries = { Entry }, UpdatedAt }
	  Entry: { PurchaseId, BundleId, FromUserId, FromName, At }   (deduplicated by PurchaseId, oldest first)
	The recipient's server claims the entries on their next join (StoreService/Store.ClaimInboxAsync): it grants
	them, saves the profile (whose Receipts remember "gift:<PurchaseId>", so a claim is idempotent) and only then
	removes them here. A stored value that is not this record (garbage, a newer Format) is never overwritten.
	The record helpers are pure (specs drive them directly); the async helpers retry with backoff and take the
	store (RobloxDataStore / MockDataStore shape) and their waits as arguments.
	Owner: weapon showroom stream B.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7) Gifts of deals and packs: an Entry may
	also carry Kind ("Bundle" | "Deal" | "Pack") and Id; BundleId stays required and holds the gift's ref (the bundle id,
	"Deal:<DealId>" or "Pack:<PackId>"), so an 11-05 server keeps such an entry (it finds no bundle and leaves it) instead
	of dropping it. An entry without Kind is a bundle's (11-05 entries claim as before). Same Format 1.
]]

export type Entry = {
	PurchaseId: string,
	BundleId: string, -- (Shop v2) the gift's ref
	Kind: string?, -- (Shop v2) "Bundle" | "Deal" | "Pack"; nil = a bundle (11-05)
	Id: string?, -- (Shop v2) with Kind
	FromUserId: number,
	FromName: string,
	At: number,
}

local KINDS: { [string]: boolean } = { Bundle = true, Deal = true, Pack = true } -- (Shop v2)

export type Record = {
	Format: number,
	Entries: { Entry },
	UpdatedAt: number,
}

-- The store shape (DataService RobloxDataStore / MockDataStore).
export type Store = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, transform: (any) -> any, userIds: { number }?) -> any,
}

export type Options = {
	Max: number?, -- entries an inbox may hold (default 50)
	Attempts: number?, -- default 3
	RetryDelay: number?, -- seconds before the 2nd attempt, doubled after (default 1)
	Wait: ((seconds: number) -> ())?, -- default task.wait
	Now: (() -> number)?, -- default os.time
	UserIds: { number }?, -- associated with the key on every write (the recipient)
}

local FORMAT = 1
local ID_LENGTH = 128
local NAME_LENGTH = 64

local GiftInbox = {}

GiftInbox.Format = FORMAT

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function shortString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

-- A storable gift entry. (Shop v2) Kind / Id: both absent (a bundle's, 11-05), or a known Kind with its Id.
function GiftInbox.validEntry(entry: any): boolean
	return type(entry) == "table"
		and shortString(entry.PurchaseId, ID_LENGTH)
		and shortString(entry.BundleId, ID_LENGTH)
		and isFinite(entry.FromUserId)
		and math.floor(entry.FromUserId) == entry.FromUserId
		and entry.FromUserId ~= 0
		and type(entry.FromName) == "string"
		and #entry.FromName <= NAME_LENGTH
		and isFinite(entry.At)
		and entry.At >= 0
		and (
			(entry.Kind == nil and entry.Id == nil)
			or (type(entry.Kind) == "string" and KINDS[entry.Kind] == true and shortString(entry.Id, ID_LENGTH))
		)
end

local function cleanEntry(entry: Entry): Entry
	return {
		PurchaseId = entry.PurchaseId,
		BundleId = entry.BundleId,
		Kind = entry.Kind, -- (Shop v2)
		Id = entry.Id,
		FromUserId = entry.FromUserId,
		FromName = entry.FromName,
		At = entry.At,
	}
end

-- An empty record.
function GiftInbox.empty(now: number): Record
	return { Format = FORMAT, Entries = {}, UpdatedAt = now }
end

--[[
	The stored value as a clean record: nil -> an empty record; a Format 1 record -> its valid, unique entries;
	anything else (garbage, a newer Format) -> nil + why (never overwritten).
]]
function GiftInbox.normalize(value: any, now: number): (Record?, string?)
	if value == nil then
		return GiftInbox.empty(now), nil
	end
	if type(value) ~= "table" or not isFinite(value.Format) then
		return nil, "not an inbox record"
	end
	if value.Format > FORMAT then
		return nil, string.format("inbox Format %s is newer than this server", tostring(value.Format))
	end
	local record = GiftInbox.empty(if isFinite(value.UpdatedAt) then value.UpdatedAt else now)
	local seen: { [string]: boolean } = {}
	if type(value.Entries) == "table" then
		for _, entry in ipairs(value.Entries) do
			if GiftInbox.validEntry(entry) and not seen[entry.PurchaseId] then
				seen[entry.PurchaseId] = true
				table.insert(record.Entries, cleanEntry(entry))
			end
		end
	end
	return record, nil
end

-- `record` with `entry` appended: "Added", "Present" (that PurchaseId is already there: unchanged) or "Full".
function GiftInbox.withEntry(record: Record, entry: Entry, max: number, now: number): (Record, "Added" | "Present" | "Full")
	for _, existing in record.Entries do
		if existing.PurchaseId == entry.PurchaseId then
			return record, "Present"
		end
	end
	if #record.Entries >= max then
		return record, "Full"
	end
	local entries = table.clone(record.Entries)
	table.insert(entries, cleanEntry(entry))
	return { Format = FORMAT, Entries = entries, UpdatedAt = now }, "Added"
end

-- `record` without the entries whose PurchaseId is listed, and how many were removed.
function GiftInbox.without(record: Record, purchaseIds: { string }, now: number): (Record, number)
	local drop: { [string]: boolean } = {}
	for _, id in purchaseIds do
		drop[id] = true
	end
	local entries: { Entry } = {}
	local removed = 0
	for _, entry in record.Entries do
		if drop[entry.PurchaseId] then
			removed += 1
		else
			table.insert(entries, entry)
		end
	end
	return { Format = FORMAT, Entries = entries, UpdatedAt = now }, removed
end

-- Runs `request` up to Attempts times with doubling delays. Returns (true, result) or (false, last error).
local function retry(options: Options?, request: () -> any): (boolean, any)
	local opts: Options = options or {}
	local attempts = math.max(1, math.floor(opts.Attempts or 3))
	local delay = opts.RetryDelay or 1
	local wait = opts.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local lastError: any = nil
	for attempt = 1, attempts do
		local ok, result = pcall(request)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < attempts then
			wait(delay * 2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

local function nowOf(options: Options?): number
	local opts: Options = options or {}
	return if opts.Now ~= nil then opts.Now() else os.time()
end

--[[
	Appends `entry` to the inbox under `key` (deduplicated by PurchaseId). Yields. Returns (true, "Added" |
	"Present") or (false, "Full" | "Unreadable" | "Failed").
]]
function GiftInbox.addAsync(store: Store, key: string, entry: Entry, options: Options?): (boolean, string)
	if not GiftInbox.validEntry(entry) then
		return false, "Unreadable"
	end
	local opts: Options = options or {}
	local max = opts.Max or 50
	local outcome = "Failed"
	local ok = retry(options, function(): any
		return store:UpdateAsync(key, function(current: any): any
			local now = nowOf(options)
			local record = GiftInbox.normalize(current, now)
			if record == nil then
				outcome = "Unreadable" -- garbage or a newer Format: never overwritten
				return nil
			end
			local nextRecord, result = GiftInbox.withEntry(record, entry, max, now)
			outcome = result
			if result ~= "Added" then
				return nil
			end
			return nextRecord
		end, opts.UserIds)
	end)
	if not ok then
		return false, "Failed"
	end
	if outcome == "Added" or outcome == "Present" then
		return true, outcome
	end
	return false, outcome
end

-- The inbox's entries (oldest first). Yields. Returns (true, entries) or (false, nil).
function GiftInbox.readAsync(store: Store, key: string, options: Options?): (boolean, { Entry }?)
	local ok, value = retry(options, function(): any
		return store:GetAsync(key)
	end)
	if not ok then
		return false, nil
	end
	local record = GiftInbox.normalize(value, nowOf(options))
	if record == nil then
		return false, nil
	end
	return true, record.Entries
end

-- Removes the claimed entries. Yields. Returns whether the inbox no longer holds them.
function GiftInbox.removeAsync(store: Store, key: string, purchaseIds: { string }, options: Options?): boolean
	if #purchaseIds == 0 then
		return true
	end
	local opts: Options = options or {}
	local readable = true
	local ok = retry(options, function(): any
		return store:UpdateAsync(key, function(current: any): any
			local now = nowOf(options)
			local record = GiftInbox.normalize(current, now)
			if record == nil then
				readable = false
				return nil
			end
			readable = true
			local nextRecord, removed = GiftInbox.without(record, purchaseIds, now)
			if removed == 0 then
				return nil -- already gone: nothing to write
			end
			return nextRecord
		end, opts.UserIds)
	end)
	return ok and readable
end

return table.freeze(GiftInbox)
