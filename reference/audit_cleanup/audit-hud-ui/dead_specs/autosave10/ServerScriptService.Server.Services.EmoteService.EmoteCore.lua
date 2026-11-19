--!strict
--[[
	EmoteCore — EmoteService's rules, free of Roblox services so specs drive them with fakes (2026-10-14, GameplayNew
	HUD build, emote session; PLAN.md D9 ★A).

	Handle(player, payload) answers one RequestEmote { Index }:
	  * Index 0 (EmoteConfig.StopIndex) stops the emote that plays (no rate limit: it only ever clears);
	  * Index 1..#EmoteConfig.Emotes starts that emote when EmoteConfig.startRefusal finds nothing wrong (deployed,
	    alive, a live match phase, kid form on the ground, at least MinInterval seconds after this player's last
	    start); it writes the replicated attributes (Deps.Write: Emote = name, EmoteAt = now) and schedules its end.
	Check(player) ends a playing emote when EmoteConfig.endReason says so (left the round, splatted, squid form or
	another non-kid state, HP lower than when it started = a hit). EmoteService calls it whenever the player's
	record or Deployed attribute changes.
	Stop(player, reason) clears the attributes (Deps.Write(player, nil, nil)); Forget(player) drops a leaving player.
	Owner: GameplayNew emote session, 2026-10-14 (reference/gameplay_new_live/emote/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)

-- The live state the rules read for one player.
export type Snapshot = {
	Deployed: boolean,
	Alive: boolean,
	State: number?,
	Phase: string?,
	Hp: number?,
}

export type Deps = {
	Now: () -> number, -- server time (workspace:GetServerTimeNow())
	Read: (player: any) -> Snapshot,
	Write: (player: any, name: string?, at: number?) -> (), -- the replicated attributes (nil, nil = cleared)
	Schedule: (seconds: number, callback: () -> ()) -> (), -- task.delay
	Started: ((player: any, name: string) -> ())?, -- EmoteService watches the player's record meanwhile
	Ended: ((player: any, reason: string) -> ())?,
}

type Entry = {
	LastStart: number?,
	Name: string?,
	At: number?,
	Hp: number?,
	Token: number,
}

export type Result = { Ok: boolean, Reason: string?, Emote: string? }

export type EmoteCore = {
	Handle: (self: EmoteCore, player: any, payload: any) -> Result,
	Check: (self: EmoteCore, player: any) -> string?,
	Stop: (self: EmoteCore, player: any, reason: string) -> boolean,
	Forget: (self: EmoteCore, player: any) -> (),
	Playing: (self: EmoteCore, player: any) -> (string?, number?),
	State: (self: EmoteCore) -> { [string]: any },
	_deps: Deps,
	_entries: { [any]: Entry },
	_counts: { [string]: number },
}

local EmoteCore = {}
EmoteCore.__index = EmoteCore

function EmoteCore.new(deps: Deps): EmoteCore
	local self = setmetatable({
		_deps = deps,
		_entries = {},
		_counts = {},
	}, EmoteCore)
	return (self :: any) :: EmoteCore
end

local function entryOf(self: EmoteCore, player: any): Entry
	local entry = self._entries[player]
	if entry == nil then
		entry = { Token = 0 }
		self._entries[player] = entry
	end
	return entry
end

local function count(self: EmoteCore, key: string)
	self._counts[key] = (self._counts[key] or 0) + 1
end

function EmoteCore.Playing(self: EmoteCore, player: any): (string?, number?)
	local entry = self._entries[player]
	if entry == nil or entry.Name == nil then
		return nil, nil
	end
	return entry.Name, entry.At
end

function EmoteCore.Stop(self: EmoteCore, player: any, reason: string): boolean
	local entry = self._entries[player]
	if entry == nil or entry.Name == nil then
		return false
	end
	entry.Name = nil
	entry.At = nil
	entry.Hp = nil
	entry.Token += 1
	self._deps.Write(player, nil, nil)
	count(self, "End:" .. reason)
	local ended = self._deps.Ended
	if ended ~= nil then
		ended(player, reason)
	end
	return true
end

function EmoteCore.Handle(self: EmoteCore, player: any, payload: any): Result
	local index = if type(payload) == "table" then payload.Index else nil
	if index == EmoteConfig.StopIndex then
		local stopped = self:Stop(player, "Request")
		return { Ok = true, Reason = if stopped then "Stopped" else "NotPlaying" }
	end
	local deps = self._deps
	local now = deps.Now()
	local snapshot = deps.Read(player)
	local entry = entryOf(self, player)
	local refusal = EmoteConfig.startRefusal({
		Index = index,
		Deployed = snapshot.Deployed,
		Alive = snapshot.Alive,
		State = snapshot.State,
		Phase = snapshot.Phase,
		Now = now,
		LastStart = entry.LastStart,
	})
	if refusal ~= nil then
		count(self, "Refused:" .. refusal)
		return { Ok = false, Reason = refusal }
	end
	local emote = EmoteConfig.byIndex(index) :: EmoteConfig.Emote
	entry.LastStart = now
	entry.Name = emote.Name
	entry.At = now
	entry.Hp = snapshot.Hp
	entry.Token += 1
	local token = entry.Token
	deps.Write(player, emote.Name, now)
	count(self, "Started")
	local started = deps.Started
	if started ~= nil then
		started(player, emote.Name)
	end
	deps.Schedule(emote.Duration, function()
		local current = self._entries[player]
		if current ~= nil and current.Token == token then
			self:Stop(player, "Done")
		end
	end)
	return { Ok = true, Emote = emote.Name }
end

function EmoteCore.Check(self: EmoteCore, player: any): string?
	local entry = self._entries[player]
	if entry == nil or entry.Name == nil then
		return nil
	end
	local snapshot = self._deps.Read(player)
	local hp, startHp = snapshot.Hp, entry.Hp
	local reason = EmoteConfig.endReason({
		Deployed = snapshot.Deployed,
		Alive = snapshot.Alive,
		State = snapshot.State,
		Hit = type(hp) == "number" and type(startHp) == "number" and hp < startHp,
	})
	if reason ~= nil then
		self:Stop(player, reason)
		return reason
	end
	-- healing while emoting raises the bar a later hit is measured from
	if type(hp) == "number" and type(startHp) == "number" and hp > startHp then
		entry.Hp = hp
	end
	return nil
end

function EmoteCore.Forget(self: EmoteCore, player: any)
	local entry = self._entries[player]
	if entry ~= nil then
		entry.Token += 1
	end
	self._entries[player] = nil
end

function EmoteCore.State(self: EmoteCore): { [string]: any }
	local playing = {}
	for player, entry in self._entries do
		if entry.Name ~= nil then
			local key = if typeof(player) == "Instance" then (player :: Instance).Name else tostring(player)
			playing[key] = { Emote = entry.Name, At = entry.At }
		end
	end
	return { Playing = playing, Counts = table.clone(self._counts) }
end

return EmoteCore
