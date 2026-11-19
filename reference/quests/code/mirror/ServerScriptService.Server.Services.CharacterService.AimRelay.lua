--!strict
--[[
	AimRelay — the server side of AimUpdate (C->S, unreliable) and AimSnapshots (S->C, unreliable),
	messages owned by CharacterService in Networking/Remotes. Built by Chat 07 under a narrow
	permission and started by WeaponService (CharacterService itself is not edited).

	  * AimUpdate { Yaw, Pitch }: schema-validated by Net, then yaw wrapped to [-pi, pi] and pitch
	    clamped; the latest aim per combatant is kept (players only through their own combatant).
	  * Bots and accepted shots feed :SetAim(combatantId, yaw, pitch) directly.
	  * Every Framework.Aim.SendInterval (20 Hz) the aims updated within StaleAfter are packed with
	    Shared/Weapons/AimCodec (6 bytes each, at most MaxEntriesPerSnapshot) and sent to every player
	    WITHOUT its own entry (Chat 28, PERFORMANCE.md §7.4; clients skipped it anyway). Clients feed
	    CharacterVisualController:SetAim.

		local relay = AimRelay.new({ GetCombatantByPlayer = fn, IsCombatant = fn })
		relay:Init()     -- Net handler + validator (call from a service Init)
		relay:Start()    -- broadcast loop (call from a service Start)
		relay:SetAim(id, yaw, pitch), relay:GetAim(id), relay:Remove(id), relay:Stop()
		relay:BuildSnapshot(excludeId?)   -- the packed snapshot (without `excludeId`), or nil
	Owner: Chat 07 (message owner: CharacterService / Chat 03).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local AimCodec = require(ReplicatedStorage.Shared.Weapons.AimCodec)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

type Combatant = Core.Combatant

export type Options = {
	GetCombatantByPlayer: (player: Player) -> Combatant?,
	Clock: (() -> number)?, -- default os.clock
}

type AimRecord = { Yaw: number, Pitch: number, Time: number }

local AIM = WeaponConfig.Framework.Aim
local MESSAGE_UPDATE = "AimUpdate"
local MESSAGE_SNAPSHOTS = "AimSnapshots"
local MAX_ENTRIES = math.min(AIM.MaxEntriesPerSnapshot, math.floor((NetworkConfig.UnreliableMaxBytes - 64) / AimCodec.EntryBytes))

local validateAimUpdate = Schema.table({
	Yaw = Schema.number({ min = -64, max = 64 }),
	Pitch = Schema.number({ min = -4, max = 4 }),
})

local AimRelay = {}
AimRelay.__index = AimRelay

type Fields = {
	_options: Options,
	_clock: () -> number,
	_aims: { [number]: AimRecord },
	_maid: Maid.Maid,
	_elapsed: number,
	_sent: number,
}

export type Relay = typeof(setmetatable({} :: Fields, AimRelay))

function AimRelay.new(options: Options): Relay
	if type(options) ~= "table" or type(options.GetCombatantByPlayer) ~= "function" then
		error("AimRelay.new: options.GetCombatantByPlayer is required", 2)
	end
	return setmetatable({
		_options = options,
		_clock = options.Clock or os.clock,
		_aims = {},
		_maid = Maid.new(),
		_elapsed = 0,
		_sent = 0,
	} :: Fields, AimRelay)
end

function AimRelay.SetAim(self: Relay, combatantId: number, yaw: number, pitch: number)
	if type(combatantId) ~= "number" or yaw ~= yaw or pitch ~= pitch or math.abs(yaw) == math.huge or math.abs(pitch) == math.huge then
		return
	end
	self._aims[combatantId] = { Yaw = AimCodec.WrapYaw(yaw), Pitch = AimCodec.ClampPitch(pitch), Time = self._clock() }
end

function AimRelay.GetAim(self: Relay, combatantId: number): (number?, number?)
	local record = self._aims[combatantId]
	if record == nil then
		return nil, nil
	end
	return record.Yaw, record.Pitch
end

function AimRelay.Remove(self: Relay, combatantId: number)
	self._aims[combatantId] = nil
end

-- The packed snapshot of every fresh aim except `excludeId`'s (nil when there is nothing to send).
function AimRelay.BuildSnapshot(self: Relay, excludeId: number?): buffer?
	local now = self._clock()
	local entries: { AimCodec.AimEntry } = {}
	for id, record in self._aims do
		if id ~= excludeId and now - record.Time <= AIM.StaleAfter then
			table.insert(entries, { CombatantId = id, Yaw = record.Yaw, Pitch = record.Pitch })
		end
	end
	if #entries == 0 then
		return nil
	end
	if #entries > MAX_ENTRIES then
		-- Freshest first; the rest wait for the next snapshot.
		table.sort(entries, function(a, b)
			return self._aims[a.CombatantId].Time > self._aims[b.CombatantId].Time
		end)
		for index = #entries, MAX_ENTRIES + 1, -1 do
			entries[index] = nil
		end
	end
	return AimCodec.Encode(entries)
end

function AimRelay.Init(self: Relay)
	Net.Server.SetValidator(MESSAGE_UPDATE, validateAimUpdate)
	self._maid:Add(Net.Server.On(MESSAGE_UPDATE, function(player: Player, payload: any)
		local combatant = self._options.GetCombatantByPlayer(player)
		if combatant == nil then
			return
		end
		self:SetAim(combatant.Id, payload.Yaw, payload.Pitch)
	end))
end

function AimRelay.Start(self: Relay)
	self._maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("CharacterService.AimRelay", function(dt: number)
		self._elapsed += dt
		if self._elapsed < AIM.SendInterval then
			return
		end
		self._elapsed = 0
		-- (Chat 28) one snapshot per player without its own aim; nothing for a player with nothing to see
		local getCombatant = self._options.GetCombatantByPlayer
		for _, player in Players:GetPlayers() do
			local combatant = getCombatant(player)
			local data = self:BuildSnapshot(if combatant ~= nil then combatant.Id else nil)
			if data ~= nil then
				self._sent += 1
				Net.Server.Fire(MESSAGE_SNAPSHOTS, player, { Data = data })
			end
		end
	end)))
end

-- Snapshot messages sent (one per recipient since Chat 28).
function AimRelay.GetSentCount(self: Relay): number
	return self._sent
end

function AimRelay.Stop(self: Relay)
	self._maid:Cleanup()
end

return AimRelay
