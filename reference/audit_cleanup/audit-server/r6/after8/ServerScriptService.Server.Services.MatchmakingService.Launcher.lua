--!strict
--[[
	Launcher — how a formed match (queue plan or custom lobby) is started.

	* inServer(port) — phase 1: MatchService:StartMatch(settings) on this server, only while the
	  server is idle (one match per server) and (Chat 44) not reserved (the wave H rotation runs its
	  matches: "RotationRunning", also in the idle gap between two rotation rounds). Synchronous.
	* reservedServer(options) — phase 2: reserve a server of the match place (TeleportAdapter),
	  write the authoritative match record { MatchId, Settings, UserIds } to MemoryStore keyed by
	  the reserved server's PrivateServerId (the match server reads it; TeleportData is only a hint
	  because it passes through the client), then teleport custom-lobby players directly. Queue
	  players are spread over lobby servers, so the matchmaker posts MatchTickets instead and each
	  player's own server teleports them. YIELDS.
	Chat 24B (security L1): both stamp MatchSettings.Source = the request Kind ("Queue" / "Custom"), so
	MatchService tags the results and ProgressionService grants nothing for custom-lobby matches.
	(matchmaking 2026-10-20) The record also names its playlist and seats (QueueId, Seats: the match server's arrival
	screen and arcade registry read them); a "Solo" launch (one human vs bots, from the player's own server) is
	sourced like a queue match and teleported by MatchmakingService (Found -> TeleportDelay -> Joining), not here.
	(audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow "ReservedServerId": the adapter's
	"reservation" is a new GUID (no Roblox call) that stands as the access code (the teleport handle) and the private server
	id (the record's key); the record and the result also name it ReservedServerId (nil in the "AccessCode" flow).
	(audit 2026-11-14, round 6: server_match#37) ReservedOptions.Watch (a TeleportWatch; nil = today): a custom-lobby teleport
	that was sent is tracked there (a late TeleportInitFailed is retried); Launch's answer is the same either way.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MatchPort = require(script.Parent.MatchPort)
local SettingsRules = require(script.Parent.SettingsRules)
local TeleportAdapter = require(script.Parent.TeleportAdapter)

type MatchSettings = MatchTypes.MatchSettings

export type LaunchRequest = {
	Kind: "Queue" | "Custom" | "Solo",
	MatchId: string, -- matchmaking's id (claim token; the canonical id in phase 2)
	Settings: MatchSettings,
	UserIds: { number },
	Players: { Player }, -- the local players (custom lobbies teleport them directly)
	QueueId: string?, -- (matchmaking 2026-10-20) the playlist (queue / solo matches)
	Seats: number?, -- (matchmaking 2026-10-20) humans + bots the match holds (the plan's MaxPlayers)
	-- (PartyUI r2 2026-11-08, D9 / D10) the parties of a queue match (the plan's entries with a PartyId and 2+ players): the
	-- match server keeps them on one team and brings them back together
	Parties: { { Id: string, Leader: number, Members: { number } } }?,
}

export type LaunchResult = {
	MatchId: string, -- the id players see (MatchService's own id in phase 1)
	Teleporting: boolean,
	PlaceId: number?,
	AccessCode: string?,
	PrivateServerId: string?,
	ReservedServerId: string?, -- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID; nil otherwise
}

export type Launcher = {
	Kind: "InServer" | "ReservedServer",
	CanLaunch: (self: Launcher) -> (boolean, string?),
	-- (true, result) or (false, nil, reason).
	Launch: (self: Launcher, request: LaunchRequest) -> (boolean, LaunchResult?, string?),
}

export type ReservedOptions = {
	Teleport: TeleportAdapter.TeleportAdapter,
	Store: any, -- MemoryStoreService or MockMemoryStore
	MatchPlaceId: number,
	RecordTtl: number,
	Now: () -> number,
	RecordMapName: string?,
	RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)
	Log: Log.Logger?,
	Watch: any?, -- (audit 2026-11-14, round 6: server_match#37) a TeleportWatch that tracks the custom-lobby teleport (nil = today)
}

local Launcher = {}

Launcher.MATCH_RECORDS_MAP = "Inkwave_Matches"
-- (audit 2026-11-13, Lows: server_match#36) the match record write: attempts in all, and the default wait between two
Launcher.RECORD_ATTEMPTS = 3
local RECORD_RETRY_DELAY = 0.5

-- Chat 24B (L1 / L2): the request's settings with the match source (the Kind that formed it); a
-- custom match also names its players, so nobody else on the server is pulled into it.
local function sourced(request: LaunchRequest): MatchSettings
	local settings = table.clone(request.Settings)
	if request.Kind == "Custom" then
		settings.Source = "Custom"
		settings.RosterUserIds = table.clone(request.UserIds)
	else
		settings.Source = "Queue" -- (matchmaking 2026-10-20) Solo too: rewards as any queue match (DC8)
	end
	return settings
end

function Launcher.inServer(port: MatchPort.MatchPort): Launcher
	local launcher = { Kind = "InServer" }

	function launcher.CanLaunch(_self: Launcher): (boolean, string?)
		if not port:IsAvailable() then
			return false, "MatchServiceUnavailable"
		end
		-- (Chat 44) feature-detected: hand-made ports in specs may not have it
		local reserved = (port :: any).IsReserved
		if type(reserved) == "function" and reserved(port) == true then
			return false, "RotationRunning"
		end
		if not port:IsIdle() then
			return false, "ServerBusy"
		end
		return true, nil
	end

	function launcher.Launch(self: Launcher, request: LaunchRequest): (boolean, LaunchResult?, string?)
		local can, reason = launcher.CanLaunch(self)
		if not can then
			return false, nil, reason
		end
		local ok, matchIdOrError = port:StartMatch(sourced(request))
		if not ok then
			return false, nil, "StartFailed"
		end
		return true, { MatchId = matchIdOrError, Teleporting = false }, nil
	end

	return launcher :: any
end

function Launcher.reservedServer(options: ReservedOptions): Launcher
	local log = options.Log or Log.new("Launcher")
	local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP
	local launcher = { Kind = "ReservedServer" }

	function launcher.CanLaunch(_self: Launcher): (boolean, string?)
		if options.MatchPlaceId == 0 then
			return false, "NoMatchPlace"
		end
		return true, nil
	end

	function launcher.Launch(self: Launcher, request: LaunchRequest): (boolean, LaunchResult?, string?)
		local can, reason = launcher.CanLaunch(self)
		if not can then
			return false, nil, reason
		end
		local placeId = options.MatchPlaceId
		-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's 4th value: the GUID (the access code and
		-- the private server id are it too there); nil in the "AccessCode" flow
		local reserved, accessCode, privateServerId, reservedServerId = options.Teleport:ReserveServer(placeId)
		if not reserved or accessCode == nil or privateServerId == nil then
			return false, nil, "ReserveFailed"
		end
		local record = {
			MatchId = request.MatchId,
			Settings = SettingsRules.ToStorable(sourced(request)),
			UserIds = table.clone(request.UserIds),
			CreatedAt = options.Now(),
			QueueId = request.QueueId, -- (matchmaking 2026-10-20)
			Seats = request.Seats,
			Parties = request.Parties, -- (PartyUI r2 2026-11-08, D9 / D10) MatchPlaceReceiver.parseRecord validates them
			-- (audit 2026-11-13, round 4: server_match#7) the key it is written under, in that flow: a match server takes a
			-- record found under an arrival's TeleportData key only when it names that key (MatchPlaceReceiver)
			ReservedServerId = reservedServerId,
		}
		-- (audit 2026-11-13, Lows: server_match#36) retried (RECORD_ATTEMPTS in all, a short wait between): one MemoryStore
		-- hiccup no longer throws the reserved server and the formed match away (a repeated write stores the same record)
		local stored: boolean, err: any = false, nil
		for attempt = 1, Launcher.RECORD_ATTEMPTS do
			stored, err = pcall(function()
				options.Store:GetSortedMap(mapName):SetAsync(privateServerId, record, options.RecordTtl)
			end)
			if stored then
				break
			end
			local delay = options.RecordRetryDelay or RECORD_RETRY_DELAY
			if attempt < Launcher.RECORD_ATTEMPTS and delay > 0 then
				task.wait(delay)
			end
		end
		if not stored then
			log:Warn("match record for %s could not be written (%d attempts): %s", request.MatchId, Launcher.RECORD_ATTEMPTS, tostring(err))
			return false, nil, "RecordFailed"
		end
		local result: LaunchResult = {
			MatchId = request.MatchId,
			Teleporting = true,
			PlaceId = placeId,
			AccessCode = accessCode,
			PrivateServerId = privateServerId,
			ReservedServerId = reservedServerId, -- (audit 2026-11-13, round 4: server_match#7)
		}
		if request.Kind == "Custom" and #request.Players > 0 then
			-- (audit 2026-11-12, server_match#9) only players still in the game (a real Player leaves the DataModel when it
			-- disconnects; spec fakes are plain tables): one who left while the launch yielded would fail the group teleport
			local present: { Player } = {}
			for _, player in request.Players do
				if typeof(player) ~= "Instance" or player.Parent ~= nil then
					table.insert(present, player)
				end
			end
			if #present == 0 then
				return false, nil, "TeleportFailed"
			end
			local data = { MatchId = request.MatchId }
			local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, data)
			if not teleported then
				return false, nil, "TeleportFailed"
			end
			-- (audit 2026-11-14, round 6: server_match#37) options.Watch (QueueConfig.Matchmaking.WatchAllTeleports): the sent
			-- teleport is tracked, so a late TeleportInitFailed is retried; an immediate failure (above) is not (the custom
			-- lobby handles it), and the answer is the same either way
			local watch = options.Watch
			if watch ~= nil then
				local tracked, problem = pcall(watch.Track, watch, {
					Kind = "ToMatch",
					Players = present,
					PlaceId = placeId,
					AccessCode = accessCode,
					Data = data,
				})
				if not tracked then
					log:Warn("custom match %s: its teleport is not watched: %s", request.MatchId, tostring(problem))
				end
			end
		end
		return true, result, nil
	end

	return launcher :: any
end

return Launcher
