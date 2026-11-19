--!strict
--[[
	RankedService/RankedProfile — (audit 2026-11-13, decision 6; findings server_match#2 + shared#38, PLAN.txt "Ranked progress
	is not saved": the proper fix) the profile-backed ranked record. RankedService uses it only when
	RankedConfig.Storage.UseDataStores AND UseProfile are on (storeKind). While UseDataStores is off (today) every server keeps
	the in-memory sandbox and live servers refuse ranked, exactly as before.
	  * storeKind(storage, studio): the store RankedService opens: "Mock" (the sandbox: UseDataStores off, or Studio with
	    StudioMode "Mock"), "Profile" (UseProfile on) or "DataStore" (its own ranked store, RankedStoreNames).
	  * newBackend(access): the RankedStore backend of Kind "Profile" (KeyPrefix "": the key is the UserId) over the loaded
	    profiles. GetAsync = profile.Ranked (nil: never played ranked); UpdateAsync runs the transform inside
	    DataService:Update, stores normalize(result) (ProfileSchema v15 validates `Ranked`) and asks for a save. Both ERROR
	    when that player's profile is not loaded and saveable on this server (loadedPlayer): never a silent nil. It opens no
	    DataStore (the ONE DataStore rule).
	  * The ranked inbox: one key per player in the PROFILE store (access.InboxPrefix .. UserId, written only with
	    UpdateAsync, like StoreService/GiftInbox): { Format = 1, Entries = { { At, Summary } }, UpdatedAt }, one entry per
	    Summary.MatchId, oldest first, at most MaxInbox. RankedService puts a result there when the player's profile is not
	    loaded here (they left, or play on another server); claimAsync (whenever their record is loaded here: on
	    DataService.ProfileLoaded and the stale re-read) applies each entry with applyEntry (RankedRecord.applyMatch at the
	    entry's time; a MatchId already applied changes nothing), saves the profile and only then removes the entries. A
	    stored value that is not this record (garbage, a newer Format) is never overwritten.
	The record helpers are pure; the async helpers retry (InboxAttempts, doubling from InboxRetryDelay) and take the store,
	the waits and the clock from `access`. Owner: audit-server (RankedService: Chat 22).
]]

local RankedRecord = require(script.Parent.RankedRecord)
local RankedStore = require(script.Parent.RankedStore)

type Record = RankedRecord.Record
type MatchSummary = RankedRecord.MatchSummary

-- What the profile-backed store reads and writes: DataService (or a spec's fake) and the profile store it resolved.
export type Access = {
	GetPlayer: (userId: number) -> Player?, -- the player in this server, if any
	Data: any, -- DataService: :IsLoaded, :GetProfileInfo, :GetProfileData, :Update, :RequestSave, :SaveAsync
	GetStore: () -> any, -- the profile store (GetAsync / UpdateAsync(key, transform, userIds)); nil until it is chosen
	InboxPrefix: string, -- RankedStoreNames.ProfileInboxPrefix
	Wait: ((seconds: number) -> ())?, -- default task.wait
	Now: (() -> number)?, -- default os.time
}

-- One result waiting in a ranked inbox.
export type InboxEntry = {
	At: number, -- unix seconds it was written (applyEntry applies it at this time)
	Summary: MatchSummary, -- ResultResolver's summary (its MatchId: the match counts once)
}

export type Inbox = {
	Format: number,
	Entries: { InboxEntry },
	UpdatedAt: number,
}

local FORMAT = 1
local ID_LENGTH = 64 -- RankedRecord.reconcile keeps match ids of at most 64 characters
local OUTCOMES: { [string]: boolean } = { Win = true, Loss = true, Draw = true }

local RankedProfile = {}

RankedProfile.InboxFormat = FORMAT
RankedProfile.MaxInbox = 50 -- a full inbox refuses (RankedService keeps the write and retries it)
RankedProfile.InboxAttempts = 3
RankedProfile.InboxRetryDelay = 1 -- seconds before the 2nd attempt, doubled after

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function shortString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

------------------------------------------------------------------------------------------------
-- The store choice and the profile backend
------------------------------------------------------------------------------------------------

-- The store RankedService opens for `storage` (RankedConfig.Storage) on a Studio (`studio`) or live server.
function RankedProfile.storeKind(storage: any, studio: boolean): RankedStore.Kind
	if storage.UseDataStores ~= true then
		return "Mock" -- (wave H) the ONE DataStore rule: no ranked store; live servers refuse ranked
	end
	if studio and storage.StudioMode == "Mock" then
		return "Mock"
	end
	if storage.UseProfile == true then
		return "Profile"
	end
	return "DataStore"
end

-- A ranked record as the profile stores it: RankedRecord.reconcile's normal form (ProfileSchema.validate accepts exactly
-- the records reconcile keeps as they are).
function RankedProfile.normalize(record: any): Record
	return (RankedRecord.reconcile(record, 0, 0))
end

-- The player whose profile is loaded AND saveable on this server (not a read-only or temporary fallback), else nil.
function RankedProfile.loadedPlayer(access: Access, userId: number): Player?
	local player = access.GetPlayer(userId)
	if player == nil or not access.Data:IsLoaded(player) then
		return nil
	end
	local info = access.Data:GetProfileInfo(player)
	if info == nil or info.ReadOnly or info.Temporary then
		return nil
	end
	return player
end

local function notLoaded(key: string): string
	return "RankedProfile: the profile of " .. key .. " is not loaded (and saveable) on this server"
end

-- The RankedStore backend over the loaded profiles (see the header). `key` is the UserId (RankedStore KeyPrefix "").
function RankedProfile.newBackend(access: Access): RankedStore.Backend
	local function playerOf(key: string): Player
		local userId = tonumber(key)
		local player = if userId ~= nil then RankedProfile.loadedPlayer(access, userId) else nil
		if player == nil then
			error(notLoaded(key), 0)
		end
		return player :: Player
	end
	local backend = {}
	function backend.GetAsync(_self: any, key: string): any
		local profile = access.Data:GetProfileData(playerOf(key))
		if profile == nil then
			error(notLoaded(key), 0)
		end
		return if profile.Ranked ~= nil then RankedRecord.copy(profile.Ranked) else nil -- nil: never played ranked
	end
	function backend.UpdateAsync(_self: any, key: string, transform: (any, any) -> (any, any)): any
		local player = playerOf(key)
		local stored: any = nil
		local ok, why = access.Data:Update(player, function(profile: any)
			local new = transform(profile.Ranked, nil)
			if new ~= nil then
				profile.Ranked = RankedProfile.normalize(new)
			end
			stored = profile.Ranked
		end)
		if not ok then
			error("RankedProfile: the ranked record of " .. key .. " was not written: " .. tostring(why), 0)
		end
		access.Data:RequestSave(player)
		return if stored ~= nil then RankedRecord.copy(stored) else nil -- a copy: callers never alias the profile
	end
	return (backend :: any) :: RankedStore.Backend
end

------------------------------------------------------------------------------------------------
-- The ranked inbox (results for a player whose profile was not loaded on the server that wrote them)
------------------------------------------------------------------------------------------------

-- A storable match summary (ResultResolver's shape).
function RankedProfile.validSummary(summary: any): boolean
	return type(summary) == "table"
		and shortString(summary.MatchId, ID_LENGTH)
		and shortString(summary.ModeId, ID_LENGTH)
		and type(summary.Outcome) == "string"
		and OUTCOMES[summary.Outcome] == true
		and finite(summary.OwnMean)
		and finite(summary.OppMean)
		and finite(summary.OppRd)
		and finite(summary.MarginFactor)
		and (summary.GainFactor == nil or finite(summary.GainFactor))
		and (summary.LossFactor == nil or finite(summary.LossFactor))
		and (summary.Abandon == nil or type(summary.Abandon) == "boolean")
end

-- A storable inbox entry: { At (unix seconds >= 0), Summary }.
function RankedProfile.validEntry(entry: any): boolean
	return type(entry) == "table" and finite(entry.At) and entry.At >= 0 and RankedProfile.validSummary(entry.Summary)
end

local function cleanEntry(entry: any): InboxEntry
	local summary = entry.Summary
	return {
		At = entry.At,
		Summary = {
			MatchId = summary.MatchId,
			ModeId = summary.ModeId,
			Outcome = summary.Outcome,
			OwnMean = summary.OwnMean,
			OppMean = summary.OppMean,
			OppRd = summary.OppRd,
			MarginFactor = summary.MarginFactor,
			GainFactor = summary.GainFactor,
			LossFactor = summary.LossFactor,
			Abandon = summary.Abandon,
		},
	}
end

-- The stored value as a clean inbox: nil -> an empty one; a Format 1 record -> its valid entries, one per MatchId (the
-- first kept); anything else (garbage, a newer Format) -> nil + why (never overwritten).
function RankedProfile.normalizeInbox(value: any, now: number): (Inbox?, string?)
	if value == nil then
		return { Format = FORMAT, Entries = {}, UpdatedAt = now }, nil
	end
	if type(value) ~= "table" or not finite(value.Format) then
		return nil, "not a ranked inbox"
	end
	if value.Format > FORMAT then
		return nil, string.format("ranked inbox Format %s is newer than this server", tostring(value.Format))
	end
	local inbox: Inbox = { Format = FORMAT, Entries = {}, UpdatedAt = if finite(value.UpdatedAt) then value.UpdatedAt else now }
	local seen: { [string]: boolean } = {}
	if type(value.Entries) == "table" then
		for _, entry in ipairs(value.Entries) do
			if RankedProfile.validEntry(entry) and not seen[entry.Summary.MatchId] then
				seen[entry.Summary.MatchId] = true
				table.insert(inbox.Entries, cleanEntry(entry))
			end
		end
	end
	return inbox, nil
end

-- One inbox entry applied to the stored record (nil = never played ranked): reconciled, rolled into `seasonId`, then
-- RankedRecord.applyMatch at the entry's time (a lockout counts from the abandon). A MatchId already applied changes
-- nothing: applyMatch's check, kept.
function RankedProfile.applyEntry(old: any, entry: InboxEntry, seasonId: number): Record
	local record = RankedRecord.reconcile(old, seasonId, entry.At)
	local prepared = RankedRecord.prepare(record, seasonId, entry.At)
	local applied = RankedRecord.applyMatch(prepared, entry.Summary, entry.At)
	return applied
end

local function nowOf(access: Access): number
	local clock = access.Now
	return if clock ~= nil then clock() else os.time()
end

local function keyOf(access: Access, userId: number): string
	return access.InboxPrefix .. tostring(userId)
end

-- The user ids a write associates with the inbox key: its owner (none for Studio's test players).
local function userIdsOf(userId: number): { number }?
	return if userId > 0 then { userId } else nil
end

-- Runs `request` up to InboxAttempts times with doubling waits. Returns (true, result) or (false, the last error).
local function retry(access: Access, request: () -> any): (boolean, any)
	local sleep = access.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local lastError: any = nil
	for attempt = 1, RankedProfile.InboxAttempts do
		local ok, result = pcall(request)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < RankedProfile.InboxAttempts then
			sleep(RankedProfile.InboxRetryDelay * 2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

-- Puts `entry` in the ranked inbox of `userId` (one per MatchId). Yields. Returns (true, "Added" | "Present") or
-- (false, "Unreadable" | "Full" | "NoStore" | "Failed"); RankedService keeps a refused write and retries it.
function RankedProfile.addAsync(access: Access, userId: number, entry: InboxEntry): (boolean, string)
	if not RankedProfile.validEntry(entry) then
		return false, "Unreadable"
	end
	local store = access.GetStore()
	if store == nil then
		return false, "NoStore"
	end
	local clean = cleanEntry(entry)
	local outcome = "Failed"
	local ok = retry(access, function(): any
		return store:UpdateAsync(keyOf(access, userId), function(current: any): any
			local now = nowOf(access)
			local inbox = RankedProfile.normalizeInbox(current, now)
			if inbox == nil then
				outcome = "Unreadable" -- garbage or a newer Format: never overwritten
				return nil
			end
			for _, existing in inbox.Entries do
				if existing.Summary.MatchId == clean.Summary.MatchId then
					outcome = "Present"
					return nil
				end
			end
			if #inbox.Entries >= RankedProfile.MaxInbox then
				outcome = "Full"
				return nil
			end
			table.insert(inbox.Entries, clean)
			inbox.UpdatedAt = now
			outcome = "Added"
			return inbox
		end, userIdsOf(userId))
	end)
	if not ok then
		return false, "Failed"
	end
	return outcome == "Added" or outcome == "Present", outcome
end

-- Applies the ranked inbox of `userId` to their loaded, saveable profile: each entry in its own DataService:Update
-- (applyEntry, oldest first), then one profile save, then the applied entries leave the inbox (a crash in between applies
-- them again harmlessly: the MatchId check). Yields. Returns how many entries were settled: 0 when there were none, the
-- profile is not loaded and saveable here, the store is not chosen yet or the save failed (the inbox keeps them).
function RankedProfile.claimAsync(access: Access, userId: number, seasonId: number): number
	local player = RankedProfile.loadedPlayer(access, userId)
	local store = access.GetStore()
	if player == nil or store == nil then
		return 0
	end
	local key = keyOf(access, userId)
	local read, value = retry(access, function(): any
		return store:GetAsync(key)
	end)
	local inbox = if read then RankedProfile.normalizeInbox(value, nowOf(access)) else nil
	if inbox == nil or #inbox.Entries == 0 then
		return 0
	end
	local settled: { string } = {}
	for _, entry in inbox.Entries do
		local applied = access.Data:Update(player, function(profile: any)
			profile.Ranked = RankedProfile.normalize(RankedProfile.applyEntry(profile.Ranked, entry, seasonId))
		end)
		if applied then
			table.insert(settled, entry.Summary.MatchId)
		end
	end
	if #settled == 0 or not access.Data:SaveAsync(player) then
		return 0 -- the inbox keeps them: applying them again changes nothing
	end
	retry(access, function(): any
		return store:UpdateAsync(key, function(current: any): any
			local now = nowOf(access)
			local stored = RankedProfile.normalizeInbox(current, now)
			if stored == nil then
				return nil
			end
			local kept: { InboxEntry } = {}
			for _, entry in stored.Entries do
				if table.find(settled, entry.Summary.MatchId) == nil then
					table.insert(kept, entry)
				end
			end
			if #kept == #stored.Entries then
				return nil -- already gone: nothing to write
			end
			return { Format = FORMAT, Entries = kept, UpdatedAt = now }
		end, userIdsOf(userId))
	end)
	return #settled
end

return table.freeze(RankedProfile)
