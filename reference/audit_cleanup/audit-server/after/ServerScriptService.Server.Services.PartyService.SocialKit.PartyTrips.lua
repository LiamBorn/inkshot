--!strict
--[[
	PartyTrips — the record of a party on its way back from a match (PartyUI D9, reference/party_ui/build/r2/CONTRACT.md).

	The match server writes one record per party it sends back to a lobby (a MemoryStore sorted map, key = the party's id,
	life = QueueConfig.Party.TripTtl). The trip's TeleportData only carries { Kind = "Return", Party = { Id } }: who is in the
	party and who leads it always come from this record, because a client can start a teleport with any data it likes.
	The lobby (PartyService's arrival path) reads the record back and re-forms the party.

	`store` is MemoryStoreService on live servers and SocialKit.MockMemoryStore in specs and Studio. Stored data is never
	trusted: every read goes through parse, which keeps the known fields only. write and read YIELD and never throw.
	Owner: party-server (2026-11-08).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Validate)

export type Trip = { Id: string, Leader: number, Members: { number }, MatchId: string?, At: number }

local MAX_ID_LENGTH = 64 -- PartyCore's limit on a party id
local MAX_MEMBERS = 8
local MAX_MATCH_ID_LENGTH = 128 -- the RequestLeaveMatch schema's limit on a match id

local log = Log.new("PartyTrips")
-- (audit 2026-11-13, Lows: server_match#52) a failed store call is tried again: TRIES calls at most, RETRY_WAIT s apart
local TRIES = 3
local RETRY_WAIT = 0.25

local PartyTrips = {}

PartyTrips.MAP_NAME = "Inkwave_PartyTrips"

-- 1..MAX_MEMBERS valid, different UserIds in their order (the order decides who leads next), or nil.
local function parseMembers(value: any): { number }?
	if not Validate.isArrayOf(value, MAX_MEMBERS, Validate.isUserId) or #value == 0 then
		return nil
	end
	local seen: { [number]: boolean } = {}
	local members: { number } = {}
	for _, userId in value do
		if seen[userId] then
			return nil
		end
		seen[userId] = true
		table.insert(members, userId)
	end
	return members
end

--[[
	A clean copy of a stored trip, or nil when anything is off: Id is 1..64 characters of [A-Za-z0-9_-] (a party id), Leader
	and Members are valid UserIds (1..8 different members, the Leader among them), MatchId is absent or a 1..128 character
	string, At is a finite number. Unknown fields are dropped.
]]
function PartyTrips.parse(value: any): Trip?
	if type(value) ~= "table" then
		return nil
	end
	local id = value.Id
	local leader = value.Leader
	local at = value.At
	local matchId = value.MatchId
	if not Validate.isId(id, MAX_ID_LENGTH) or not Validate.isUserId(leader) or not Validate.isFiniteNumber(at) then
		return nil
	end
	if matchId ~= nil and (type(matchId) ~= "string" or #matchId == 0 or #matchId > MAX_MATCH_ID_LENGTH) then
		return nil
	end
	local members = parseMembers(value.Members)
	if members == nil or table.find(members, leader) == nil then
		return nil
	end
	return { Id = id, Leader = leader, Members = members, MatchId = matchId, At = at }
end

--[[
	YIELDS. Stores `trip` under its Id for `ttl` seconds. False when the trip is malformed or the store refuses (never throws):
	the party then simply doesn't re-form, the players still get back.
]]
function PartyTrips.write(store: any, trip: Trip, ttl: number): boolean
	local clean = PartyTrips.parse(trip)
	if clean == nil then
		log:Warn("write: a malformed trip was refused")
		return false
	end
	for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) one store error no longer drops the trip
		local ok, err = pcall(function()
			store:GetSortedMap(PartyTrips.MAP_NAME):SetAsync(clean.Id, clean, ttl)
		end)
		if ok then
			return true
		end
		log:Warn("write failed (%d/%d): %s", attempt, TRIES, tostring(err))
		if attempt < TRIES then
			task.wait(RETRY_WAIT)
		end
	end
	return false
end

--[[
	YIELDS. The trip stored under `id`, or nil (none, expired, malformed, stored under another id, or the store failed).
]]
function PartyTrips.read(store: any, id: string): Trip?
	if not Validate.isId(id, MAX_ID_LENGTH) then
		return nil
	end
	local value: any = nil
	for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) a store error is tried again
		local ok, result = pcall(function(): any
			return store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync(id)
		end)
		if ok then
			value = result
			break
		end
		log:Warn("read failed (%d/%d): %s", attempt, TRIES, tostring(result))
		if attempt == TRIES then
			return nil
		end
		task.wait(RETRY_WAIT)
	end
	local trip = PartyTrips.parse(value)
	if trip == nil or trip.Id ~= id then
		return nil
	end
	return trip
end

-- The party id a trip back from a match carries (TeleportData Kind "Return" with Party = { Id }), else nil.
function PartyTrips.partyIdOf(teleportData: any): string?
	if type(teleportData) ~= "table" or teleportData.Kind ~= "Return" then
		return nil
	end
	local party = teleportData.Party
	if type(party) ~= "table" or not Validate.isId(party.Id, MAX_ID_LENGTH) then
		return nil
	end
	return party.Id
end

return PartyTrips
