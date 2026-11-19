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
	Owner: Chat 21.
]]

local TeleportService = game:GetService("TeleportService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Deployment = require(script.Parent.Parent.PartyService.SocialKit.Deployment)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

export type TeleportAdapter = {
	IsMock: boolean,
	-- (true, accessCode, privateServerId) or (false, error).
	ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?),
	TeleportToReserved: (self: TeleportAdapter, players: { Player }, placeId: number, accessCode: string, data: any?) -> (boolean, string?),
	TeleportToPlace: (self: TeleportAdapter, players: { Player }, placeId: number, data: any?) -> (boolean, string?),
}

export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string }
export type MockTeleport = { Kind: "Reserved" | "Place", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any }

export type MockTeleportAdapter = {
	IsMock: boolean,
	ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?),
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

function TeleportAdapter.real(log: Log.Logger?): TeleportAdapter
	local logger = log or Log.new("TeleportAdapter")
	local adapter = { IsMock = false }

	local function teleport(placeId: number, players: { Player }, options: TeleportOptions): (boolean, string?)
		local lastError: any = nil
		for attempt = 1, TELEPORT_ATTEMPTS do
			local ok, err = pcall(function()
				TeleportService:TeleportAsync(placeId, players, options)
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

	function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?)
		-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the
		-- fallback should the new one fail or not name the private server (the match record is keyed by it)
		local ok, accessCode, privateServerId = pcall(function()
			return TeleportService:ReserveServerAsync(placeId)
		end)
		if ok and type(accessCode) == "string" and type(privateServerId) == "string" and privateServerId ~= "" then
			return true, accessCode, privateServerId
		end
		local asyncError = if ok then "no private server id" else tostring(accessCode)
		local legacyOk, legacyCode, legacyId = pcall(function()
			return (TeleportService :: any):ReserveServer(placeId)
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
		options.ReservedServerAccessCode = accessCode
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

function TeleportAdapter.mock(): MockTeleportAdapter
	local counter = 0
	local adapter: MockTeleportAdapter

	adapter = {
		IsMock = true,
		Reservations = {},
		Teleports = {},
		FailReserve = nil,
		FailTeleport = nil,
		ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?)
			if adapter.FailReserve then
				return false, adapter.FailReserve, nil
			end
			counter += 1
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
		return TeleportAdapter.mock() :: any
	end
	return TeleportAdapter.real(log)
end

return TeleportAdapter
