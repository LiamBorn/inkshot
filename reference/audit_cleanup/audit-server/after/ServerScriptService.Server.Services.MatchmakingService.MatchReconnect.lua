--!strict
--[[
	MatchReconnect — phase 2 reconnect records: when a player is sent to a reserved match server,
	their lobby server remembers { MatchId, PlaceId, AccessCode } in MemoryStore for ReconnectTtl.
	If they disconnect and rejoin the lobby place while the match runs, the lobby server sends them
	back; the match server forgets the records when the match ends. All methods YIELD.
	(Phase 1 needs none of this: a rejoining player lands in the same server where PartyService /
	MatchmakingService restore their party and custom lobby, and MatchService keeps their team by
	UserId through MatchSettings.TeamAssignments.)
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)

export type ReconnectInfo = { MatchId: string, PlaceId: number, AccessCode: string }

export type MatchReconnect = {
	RememberAsync: (self: MatchReconnect, userIds: { number }, info: ReconnectInfo) -> boolean,
	LookupAsync: (self: MatchReconnect, userId: number) -> ReconnectInfo?,
	ForgetAsync: (self: MatchReconnect, userIds: { number }, matchId: string?) -> (),
}

export type Options = {
	Store: any,
	Ttl: number,
	MapName: string?,
	Log: Log.Logger?,
}

local MatchReconnect = {}

-- (bug batch 2026-11-06, join loop) Player:GetJoinData() of a player a match server sent back to a lobby (TeleportData
-- { Kind = "Return" }, MatchPlaceReceiver.ReturnData): a lobby never reconnects them (it forgets their record). Pure.
function MatchReconnect.isTripBack(joinData: any): boolean
	local data = if type(joinData) == "table" then joinData.TeleportData else nil
	return type(data) == "table" and data.Kind == "Return"
end

-- (2026-11-06, live audit) The playlist to search again for a trip-back arrival whose match server had no match for
-- them (MatchPlaceReceiver ReturnData.Requeue: NoMatchRecord, RecordUnavailable, NotInMatch, ...), or nil. Pure.
function MatchReconnect.requeueOf(joinData: any): string?
	if not MatchReconnect.isTripBack(joinData) then
		return nil
	end
	local queueId = joinData.TeleportData.Requeue
	if type(queueId) == "string" and #queueId > 0 and #queueId <= 64 then
		return queueId
	end
	return nil
end

function MatchReconnect.new(options: Options): MatchReconnect
	assert(type(options) == "table" and options.Store ~= nil, "MatchReconnect.new: Store required")
	local log = options.Log or Log.new("MatchReconnect")
	local mapName = options.MapName or "Inkwave_Reconnect"
	local registry = {}

	local function map(): any
		return options.Store:GetSortedMap(mapName)
	end

	function registry.RememberAsync(_self: MatchReconnect, userIds: { number }, info: ReconnectInfo): boolean
		local allOk = true
		for _, userId in userIds do
			local ok, err = pcall(function()
				map():SetAsync(tostring(userId), {
					MatchId = info.MatchId,
					PlaceId = info.PlaceId,
					AccessCode = info.AccessCode,
				}, options.Ttl)
			end)
			if not ok then
				allOk = false
				log:Warn("reconnect record for %d failed: %s", userId, tostring(err))
			end
		end
		return allOk
	end

	function registry.LookupAsync(_self: MatchReconnect, userId: number): ReconnectInfo?
		local ok, value = pcall(function()
			return map():GetAsync(tostring(userId))
		end)
		if
			ok
			and type(value) == "table"
			and type(value.MatchId) == "string"
			and Validate.isInteger(value.PlaceId)
			and type(value.AccessCode) == "string"
		then
			return { MatchId = value.MatchId, PlaceId = value.PlaceId, AccessCode = value.AccessCode }
		end
		return nil
	end

	function registry.ForgetAsync(_self: MatchReconnect, userIds: { number }, matchId: string?)
		for _, userId in userIds do
			pcall(function()
				-- (audit 2026-11-12, server_match#3) with a matchId only that match's record goes: a player who moved on to
				-- another match keeps the record that sends them back to it
				if matchId ~= nil then
					local value = map():GetAsync(tostring(userId))
					if type(value) ~= "table" or value.MatchId ~= matchId then
						return
					end
				end
				map():RemoveAsync(tostring(userId))
			end)
		end
	end

	return registry :: any
end

return MatchReconnect
