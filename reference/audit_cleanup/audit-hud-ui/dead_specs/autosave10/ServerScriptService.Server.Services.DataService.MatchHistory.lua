--!strict
--[[
	DataService/MatchHistory — the stored RecentMatches list (profile schema v2, Chat 27B): finished,
	rewarded matches as Types/Player.MatchSummary, newest first, at most
	ProgressionConfig.RecentMatchesKept entries. Pure: builds entries from server MatchResults data
	(ProgressionService), repairs loaded lists (ProfileSchema.reconcile) and validates them strictly
	(ProfileSchema.validate). Entries are bounded (short ids, whole non-negative numbers), so a summary
	can never make a reward mutation fail validation.
	Owner: Chat 20 (history: Chat 27B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)

type MatchSummary = PlayerTypes.MatchSummary

local MatchHistory = {}

MatchHistory.Max = ProgressionConfig.RecentMatchesKept
MatchHistory.MaxIdLength = 64 -- ModeId / MapId
MatchHistory.MaxCount = 1000000000 -- per-number cap (Xp, Currency, Turf, Kills, Deaths)

local RESULTS: { [string]: boolean } = { Win = true, Loss = true, Draw = true, NoContest = true }
local NUMBER_KEYS = { "Xp", "Currency", "Turf", "Kills", "Deaths" }
local KNOWN_KEYS: { [string]: boolean } = {
	MatchId = true,
	ModeId = true,
	MapId = true,
	Result = true,
	Xp = true,
	Currency = true,
	Turf = true,
	Kills = true,
	Deaths = true,
	EndedAt = true,
}

local function shortString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength and utf8.len(value) ~= nil
end

local function count(value: any): number
	if not MathUtil.isFinite(value) then
		return 0
	end
	return math.clamp(math.floor(value + 0.5), 0, MatchHistory.MaxCount)
end

local function isCount(value: any): boolean
	return MathUtil.isFinite(value) and value % 1 == 0 and value >= 0 and value <= MatchHistory.MaxCount
end

--[[
	A clean summary from untrusted-shape input (server data or a loaded entry), or nil when it cannot
	be one: MatchId / ModeId / MapId must be non-empty short strings and Result a known outcome.
	Numbers are rounded to whole, non-negative counts; EndedAt must be a finite timestamp >= 0.
]]
function MatchHistory.sanitize(entry: any): MatchSummary?
	if type(entry) ~= "table" then
		return nil
	end
	if not shortString(entry.MatchId, ProgressionConfig.MatchIdMaxLength) then
		return nil
	end
	if not shortString(entry.ModeId, MatchHistory.MaxIdLength) or not shortString(entry.MapId, MatchHistory.MaxIdLength) then
		return nil
	end
	if type(entry.Result) ~= "string" or not RESULTS[entry.Result] then
		return nil
	end
	if not (MathUtil.isFinite(entry.EndedAt) and entry.EndedAt >= 0) then
		return nil
	end
	return {
		MatchId = entry.MatchId,
		ModeId = entry.ModeId,
		MapId = entry.MapId,
		Result = entry.Result :: any, -- checked against RESULTS above
		Xp = count(entry.Xp),
		Currency = count(entry.Currency),
		Turf = count(entry.Turf),
		Kills = count(entry.Kills),
		Deaths = count(entry.Deaths),
		EndedAt = math.floor(entry.EndedAt),
	}
end

-- A copy of `list` with `summary` in front, trimmed to Max (the oldest entries drop off).
function MatchHistory.push(list: { MatchSummary }, summary: MatchSummary): { MatchSummary }
	local result: { MatchSummary } = { summary }
	for _, entry in list do
		if #result >= MatchHistory.Max then
			break
		end
		table.insert(result, entry)
	end
	return result
end

--[[
	Repair of a loaded list: invalid entries are dropped, the rest sanitised, at most Max kept (newest
	first). Returns the list and whether anything changed.
]]
function MatchHistory.repair(source: any): ({ MatchSummary }, boolean)
	local result: { MatchSummary } = {}
	if type(source) ~= "table" then
		return result, true
	end
	local changed = false
	local length = #source
	local entries = 0
	for _ in source do
		entries += 1
	end
	if entries ~= length then
		changed = true -- not an array
	end
	for index = 1, length do
		local clean = MatchHistory.sanitize(source[index])
		if clean == nil or #result >= MatchHistory.Max then
			changed = true
			continue
		end
		for key, value in source[index] do
			if not KNOWN_KEYS[key] or (clean :: any)[key] ~= value then
				changed = true
				break
			end
		end
		table.insert(result, clean)
	end
	return result, changed
end

-- Strict check (ProfileSchema.validate): an array of at most Max exact summaries.
function MatchHistory.validate(list: any): (boolean, string?)
	if type(list) ~= "table" then
		return false, "RecentMatches must be an array"
	end
	local length = #list
	local entries = 0
	for _ in list do
		entries += 1
	end
	if entries ~= length or length > MatchHistory.Max then
		return false, "RecentMatches must be a short array"
	end
	for index, entry in list do
		local clean = MatchHistory.sanitize(entry)
		if clean == nil then
			return false, string.format("RecentMatches[%d] is not a match summary", index)
		end
		for key, value in entry do
			if not KNOWN_KEYS[key] then
				return false, string.format("RecentMatches[%d] has an unknown field", index)
			end
			if (clean :: any)[key] ~= value then
				return false, string.format("RecentMatches[%d].%s is out of range", index, tostring(key))
			end
		end
		for _, key in NUMBER_KEYS do
			if not isCount(entry[key]) then
				return false, string.format("RecentMatches[%d].%s must be a whole number >= 0", index, key)
			end
		end
	end
	return true, nil
end

-- Fresh copies for the owner's view.
function MatchHistory.copy(list: { MatchSummary }): { MatchSummary }
	local result: { MatchSummary } = {}
	for _, entry in list do
		table.insert(result, table.clone(entry))
	end
	return result
end

return table.freeze(MatchHistory)
