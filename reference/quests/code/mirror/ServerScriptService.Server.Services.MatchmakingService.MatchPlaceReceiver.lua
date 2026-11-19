--!strict
--[[
	MatchPlaceReceiver — phase 2, runs on a reserved server of the match place.

	Loads the authoritative match record the lobby-side Launcher wrote under this server's
	PrivateServerId (never trusting TeleportData, which passes through clients), waits up to
	RosterWait seconds for the roster to arrive, then calls MatchService:StartMatch(settings) through
	the MatchPort (bots fill whoever did not arrive when BotFill is on). When the match ends it sends
	everyone back to the lobby place and clears their reconnect records. Run/HandleMatchEnded YIELD.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local Launcher = require(script.Parent.Launcher)
local MatchPort = require(script.Parent.MatchPort)
local MatchReconnect = require(script.Parent.MatchReconnect)
local SettingsRules = require(script.Parent.SettingsRules)
local TeleportAdapter = require(script.Parent.TeleportAdapter)

type MatchSettings = MatchTypes.MatchSettings

export type MatchRecord = {
	MatchId: string,
	Settings: MatchSettings,
	UserIds: { number },
	CreatedAt: number,
}

export type Options = {
	Store: any,
	PrivateServerId: string,
	Port: MatchPort.MatchPort,
	Teleport: TeleportAdapter.TeleportAdapter,
	Reconnect: MatchReconnect.MatchReconnect?,
	LobbyPlaceId: number,
	RosterWait: number,
	Now: () -> number,
	GetPlayers: () -> { Player },
	Wait: ((seconds: number) -> ())?,
	RecordMapName: string?,
	Log: Log.Logger?,
}

export type MatchPlaceReceiver = {
	Run: (self: MatchPlaceReceiver) -> (boolean, string?),
	HandleMatchEnded: (self: MatchPlaceReceiver, matchId: string?) -> (),
	GetRecord: (self: MatchPlaceReceiver) -> MatchRecord?,
}

local POLL_INTERVAL = 0.5
local MAX_ROSTER = 64

local MatchPlaceReceiver = {}

function MatchPlaceReceiver.parseRecord(value: any): MatchRecord?
	if type(value) ~= "table" or type(value.MatchId) ~= "string" or not Validate.isFiniteNumber(value.CreatedAt) then
		return nil
	end
	if not Validate.isArrayOf(value.UserIds, MAX_ROSTER, Validate.isUserId) then
		return nil
	end
	local settings = SettingsRules.FromStorable(value.Settings)
	if settings == nil then
		return nil
	end
	return {
		MatchId = value.MatchId,
		Settings = settings,
		UserIds = table.clone(value.UserIds),
		CreatedAt = value.CreatedAt,
	}
end

function MatchPlaceReceiver.new(options: Options): MatchPlaceReceiver
	local log = options.Log or Log.new("MatchPlaceReceiver")
	local wait: (seconds: number) -> () = options.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP
	local record: MatchRecord? = nil
	local receiver = {}

	local function presentCount(userIds: { number }): number
		local present = 0
		for _, player in options.GetPlayers() do
			if table.find(userIds, player.UserId) then
				present += 1
			end
		end
		return present
	end

	function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)
		local ok, value = pcall(function()
			return options.Store:GetSortedMap(mapName):GetAsync(options.PrivateServerId)
		end)
		if not ok then
			log:Warn("match record could not be read: %s", tostring(value))
			return false, "RecordUnavailable"
		end
		local parsed = MatchPlaceReceiver.parseRecord(value)
		if parsed == nil then
			return false, "NoMatchRecord"
		end
		record = parsed
		local deadline = options.Now() + options.RosterWait
		while presentCount(parsed.UserIds) < #parsed.UserIds and options.Now() < deadline do
			wait(POLL_INTERVAL)
		end
		if presentCount(parsed.UserIds) == 0 then
			return false, "NobodyArrived"
		end
		local started, result = options.Port:StartMatch(parsed.Settings)
		if not started then
			return false, result
		end
		return true, nil
	end

	function receiver.HandleMatchEnded(_self: MatchPlaceReceiver, _matchId: string?)
		local current = record
		local players = options.GetPlayers()
		if #players > 0 and options.LobbyPlaceId ~= 0 then
			options.Teleport:TeleportToPlace(players, options.LobbyPlaceId, {
				FromMatchId = if current then current.MatchId else nil,
			})
		end
		local reconnect = options.Reconnect
		if reconnect and current then
			reconnect:ForgetAsync(current.UserIds)
		end
	end

	function receiver.GetRecord(_self: MatchPlaceReceiver): MatchRecord?
		return record
	end

	return receiver :: any
end

return MatchPlaceReceiver
