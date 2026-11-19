--!strict
--[[
	TeleportAdapter — reserved servers and teleports behind one interface (phase 2).

	* real(): TeleportService:ReserveServerAsync + TeleportAsync with TeleportOptions (retried; every call
	  pcall-wrapped). All methods YIELD. (matchmaking 2026-10-20, F5) ReserveServer is deprecated: it is only the
	  fallback now; a TeleportAsync that fails late fires TeleportService.TeleportInitFailed, which
	  MatchmakingService.TeleportWatch handles (retries, then the search starts again).
	* mock(): the Studio / spec stand-in (TeleportService does not work in Studio). It records every
	  reservation and teleport, returns fake access codes, and can be told to fail
	  (FailReserve / FailTeleport = "reason").
	* default(): mock in Studio (QueueConfig.Deployment.UseMocksInStudio), real otherwise.
	Teleport data is only a hint for the client: match servers read their authoritative match record
	from MemoryStore (Launcher / MatchPlaceReceiver), because TeleportData passes through the client.
	(audit 2026-11-13, round 4: server_match#7) Two flows, QueueConfig.Matchmaking.ReserveFlow (real() and
	mock() take one for specs). "AccessCode", the default, is all of the above, unchanged. "ReservedServerId" (the Creator
	Hub's recommended path; ReserveServer, ReserveServerAsync and TeleportToPrivateServer are marked deprecated): ReserveServer
	calls nothing and returns one new GUID (HttpService:GenerateGUID) as the access code, the private server id and a 4th
	value, the ReservedServerId; TeleportToReserved reads its `accessCode` as that GUID: TeleportOptions.ReservedServerId (the
	first teleport starts the server, later ones join it) and a copy of the TeleportData with ReservedServerId = the GUID,
	for a match server whose game.PrivateServerId is not the GUID (MatchPlaceReceiver). mock() is "AccessCode" unless told
	(specs stay put); default() hands it the config's flow (the Studio trip follows the switch). The deprecated ReserveServer
	fallback stays in the "AccessCode" flow: that flow must not change, and the call is pcall-wrapped (a plain failure once
	Roblox removes it).
	Owner: Chat 21.
]]

local HttpService = game:GetService("HttpService") -- (audit 2026-11-13, round 4: server_match#7) the ReservedServerId GUID
local TeleportService = game:GetService("TeleportService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Deployment = require(script.Parent.Parent.PartyService.SocialKit.Deployment)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) -- (audit 2026-11-13, round 4: server_match#7) ReserveFlow

-- (audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow: how a match's reserved server is reached
export type ReserveFlow = "AccessCode" | "ReservedServerId"

export type TeleportAdapter = {
	IsMock: boolean,
	-- (true, accessCode, privateServerId) or (false, error).
	-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": (true, guid, guid, guid), the GUID being the handle
	-- TeleportToReserved takes in the access code's place, the match record's key and (4th) the ReservedServerId
	ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?, string?),
	TeleportToReserved: (self: TeleportAdapter, players: { Player }, placeId: number, accessCode: string, data: any?) -> (boolean, string?),
	TeleportToPlace: (self: TeleportAdapter, players: { Player }, placeId: number, data: any?) -> (boolean, string?),
}

-- (audit 2026-11-13, round 4: server_match#7) ReservedServerId: the "ReservedServerId" flow's GUID (a reservation's AccessCode and
-- PrivateServerId are it too; a teleport there has no AccessCode, as the real one sets none)
export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string, ReservedServerId: string? }
export type MockTeleport = { Kind: "Reserved" | "Place", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any, ReservedServerId: string? }

export type MockTeleportAdapter = {
	IsMock: boolean,
	ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?, string?), -- (audit 2026-11-13, round 4: server_match#7)
	TeleportToReserved: (self: MockTeleportAdapter, players: { Player }, placeId: number, accessCode: string, data: any?) -> (boolean, string?),
	TeleportToPlace: (self: MockTeleportAdapter, players: { Player }, placeId: number, data: any?) -> (boolean, string?),
	Reservations: { MockReservation },
	Teleports: { MockTeleport },
	FailReserve: string?,
	FailTeleport: string?,
}

local TeleportAdapter = {}

local TELEPORT_ATTEMPTS = 3

local function userIdsOf(players: { Player }): { number }
	local ids: { number } = {}
	for _, player in players do
		table.insert(ids, player.UserId)
	end
	return ids
end

-- (audit 2026-11-13, round 4: server_match#7) The flow: the one given, else QueueConfig.Matchmaking.ReserveFlow;
-- anything but "ReservedServerId" is today's "AccessCode".
local function flowOf(given: ReserveFlow?): ReserveFlow
	local value: any = if given ~= nil then given else (QueueConfig :: any).Matchmaking.ReserveFlow
	return if value == "ReservedServerId" then "ReservedServerId" else "AccessCode"
end

-- (audit 2026-11-13, round 4: server_match#7) The "ReservedServerId" flow's TeleportData: a copy with
-- ReservedServerId = the GUID (TeleportWatch resends the caller's table); a hint that is not a table stays as it is.
local function withReservedKey(data: any?, guid: string): any?
	if data ~= nil and type(data) ~= "table" then
		return data
	end
	local copy: { [string]: any } = if data ~= nil then table.clone(data) else {}
	copy.ReservedServerId = guid
	return copy
end

-- (audit 2026-11-13, round 4: server_match#7) real()'s stand-ins for specs: a fake TeleportService
-- (ReserveServerAsync, ReserveServer, TeleportAsync), the flow (default the config's) and the GUID maker (default
-- HttpService:GenerateGUID(false)).
export type RealOptions = { Service: any?, Flow: ReserveFlow?, NewGuid: (() -> string)? }

function TeleportAdapter.real(log: Log.Logger?, overrides: RealOptions?): TeleportAdapter
	local logger = log or Log.new("TeleportAdapter")
	local adapter = { IsMock = false }
	-- (audit 2026-11-13, round 4: server_match#7) TeleportService (or a spec's fake), the flow, the GUID maker
	local given: RealOptions = overrides or {}
	local service: any = given.Service or TeleportService
	local flow = flowOf(given.Flow)
	local newGuid: () -> string = given.NewGuid or function(): string
		return HttpService:GenerateGUID(false)
	end

	local function teleport(placeId: number, players: { Player }, options: TeleportOptions): (boolean, string?)
		local lastError: any = nil
		for attempt = 1, TELEPORT_ATTEMPTS do
			local ok, err = pcall(function()
				service:TeleportAsync(placeId, players, options) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
			end)
			if ok then
				return true, nil
			end
			lastError = err
			if attempt < TELEPORT_ATTEMPTS then
				task.wait(attempt)
			end
		end
		logger:Warn("TeleportAsync to %d failed: %s", placeId, tostring(lastError))
		return false, tostring(lastError)
	end

	function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?, string?)
		-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": nothing to reserve or call; the GUID names the
		-- server (the first TeleportAsync with it starts it) and keys the match record
		if flow == "ReservedServerId" then
			local guid = newGuid()
			return true, guid, guid, guid
		end
		-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the
		-- fallback should the new one fail or not name the private server (the match record is keyed by it)
		local ok, accessCode, privateServerId = pcall(function()
			return service:ReserveServerAsync(placeId) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
		end)
		if ok and type(accessCode) == "string" and type(privateServerId) == "string" and privateServerId ~= "" then
			return true, accessCode, privateServerId
		end
		local asyncError = if ok then "no private server id" else tostring(accessCode)
		local legacyOk, legacyCode, legacyId = pcall(function()
			return service:ReserveServer(placeId) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
		end)
		if legacyOk and type(legacyCode) == "string" and type(legacyId) == "string" and legacyId ~= "" then
			logger:Warn("ReserveServerAsync(%d) failed (%s); the deprecated ReserveServer worked", placeId, asyncError)
			return true, legacyCode, legacyId
		end
		logger:Warn("ReserveServer(%d) failed: %s / %s", placeId, asyncError, tostring(legacyCode))
		return false, asyncError, nil
	end

	function adapter.TeleportToReserved(
		_self: TeleportAdapter,
		players: { Player },
		placeId: number,
		accessCode: string,
		data: any?
	): (boolean, string?)
		local options = Instance.new("TeleportOptions")
		-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": `accessCode` is the match's GUID (ReserveServer's
		-- handle): TeleportOptions.ReservedServerId, and a copy of the TeleportData carries it for the match server
		if flow == "ReservedServerId" then
			(options :: any).ReservedServerId = accessCode
			data = withReservedKey(data, accessCode)
		else
			options.ReservedServerAccessCode = accessCode
		end
		if data ~= nil then
			options:SetTeleportData(data)
		end
		local ok, err = teleport(placeId, players, options)
		options:Destroy()
		return ok, err
	end

	function adapter.TeleportToPlace(_self: TeleportAdapter, players: { Player }, placeId: number, data: any?): (boolean, string?)
		local options = Instance.new("TeleportOptions")
		if data ~= nil then
			options:SetTeleportData(data)
		end
		local ok, err = teleport(placeId, players, options)
		options:Destroy()
		return ok, err
	end

	return adapter :: any
end

function TeleportAdapter.mock(reserveFlow: ReserveFlow?): MockTeleportAdapter
	local counter = 0
	local adapter: MockTeleportAdapter
	-- (audit 2026-11-13, round 4: server_match#7) "AccessCode" unless told (specs stay put whatever the switch)
	local flow: ReserveFlow = if reserveFlow == "ReservedServerId" then "ReservedServerId" else "AccessCode"

	adapter = {
		IsMock = true,
		Reservations = {},
		Teleports = {},
		FailReserve = nil,
		FailTeleport = nil,
		ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?, string?)
			if adapter.FailReserve then
				return false, adapter.FailReserve, nil
			end
			counter += 1
			-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": a stand-in GUID is the handle, the server and
			-- the 4th value (StudioTrip still finds the server by the reservation's AccessCode)
			if flow == "ReservedServerId" then
				local guid = "mock-reserved-" .. tostring(counter)
				table.insert(adapter.Reservations, { PlaceId = placeId, AccessCode = guid, PrivateServerId = guid, ReservedServerId = guid })
				return true, guid, guid, guid
			end
			local reservation: MockReservation = {
				PlaceId = placeId,
				AccessCode = "mock-access-" .. tostring(counter),
				PrivateServerId = "mock-server-" .. tostring(counter),
			}
			table.insert(adapter.Reservations, reservation)
			return true, reservation.AccessCode, reservation.PrivateServerId
		end,
		TeleportToReserved = function(
			_self: MockTeleportAdapter,
			players: { Player },
			placeId: number,
			accessCode: string,
			data: any?
		): (boolean, string?)
			if adapter.FailTeleport then
				return false, adapter.FailTeleport
			end
			-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": recorded as the real one sends it
			-- (ReservedServerId, no access code, the GUID in a copy of the data)
			if flow == "ReservedServerId" then
				table.insert(adapter.Teleports, {
					Kind = "Reserved",
					UserIds = userIdsOf(players),
					PlaceId = placeId,
					AccessCode = nil,
					ReservedServerId = accessCode,
					Data = withReservedKey(data, accessCode),
				})
				return true, nil
			end
			table.insert(adapter.Teleports, {
				Kind = "Reserved",
				UserIds = userIdsOf(players),
				PlaceId = placeId,
				AccessCode = accessCode,
				Data = data,
			})
			return true, nil
		end,
		TeleportToPlace = function(_self: MockTeleportAdapter, players: { Player }, placeId: number, data: any?): (boolean, string?)
			if adapter.FailTeleport then
				return false, adapter.FailTeleport
			end
			table.insert(adapter.Teleports, {
				Kind = "Place",
				UserIds = userIdsOf(players),
				PlaceId = placeId,
				AccessCode = nil,
				Data = data,
			})
			return true, nil
		end,
	}
	return adapter
end

function TeleportAdapter.default(log: Log.Logger?): TeleportAdapter
	if Deployment.UseMocks() then
		-- (audit 2026-11-13, round 4: server_match#7) the config's flow: the Studio trip follows the switch
		return TeleportAdapter.mock(flowOf(nil)) :: any
	end
	return TeleportAdapter.real(log)
end

return TeleportAdapter
