--!strict
--[[
	SpawnPop — (2026-10-12, live fix "streaming pop"; reference/live_fix_streaming/CHANGES.md) whether a puppet bound
	again to a combatant plays the spawn pop (PuppetAnimator:PlaySpawn(true): the pop, the spawn-protection flash and
	the "Spawned" AnimationEvent).

	Before: every rebind within RESPAWN_WINDOW of the unbind popped while the record was alive. With
	Workspace.StreamingEnabled a living enemy whose root streamed out (past the streaming radius, a phone under memory
	pressure) and back in "spawned" again with a flash. Now a rebind pops only when the combatant's LIFE ended in
	between, as its replicated record (ReplicatedStorage.Combatants.<Id>: never streamed out) shows it:
	  * the record was in a non-alive state (Dead, Respawning, None) when the puppet was lost, or went into one while
	    the puppet was unbound (the record is watched meanwhile), or the record left / is another instance;
	  * or, during the lost binding, the record went from alive to non-alive (a death that came before the model
	    swap), or that binding started on a death state (a dead body bound: Dead / Respawning);
	and, as before, the rebind comes within the window and the record is alive now. Every new life gets a new
	character model and passes through Dead / Respawning or None on its record first (CombatantStore AttachCharacter
	/ DetachCharacter), so respawns, a spawn after a despawn and redeploys still pop; the same living combatant's root
	streaming back does not. A first bind never pops (the state transition pops a first spawn).

	Pure (no services): CharacterVisualController feeds it from its bind / unbind / record State callbacks; specs
	drive it with plain folders (Tests/Characters/SpawnPop.spec).
	Owner: Chat 18 (CharacterVisualController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local ATTR = Keys.CombatantAttributes
local ID = CharacterState.Id

export type Stats = {
	Rebinds: number, -- binds within the window of a loss, record alive
	Pops: number, -- ... that played the spawn pop (the life ended in between)
	Skipped: number, -- ... that did not (the same life: streamed back)
}

type Lost = {
	At: number, -- Clock() at the unbind
	Record: Instance,
	Downed: boolean, -- the life ended (see the header)
	Watch: RBXScriptConnection?, -- the record while unbound (until it shows a death)
}

type Data = {
	_window: number,
	_clock: () -> number,
	_downed: { [number]: boolean }, -- bound combatants: whether their life ended during this binding
	_lost: { [number]: Lost },
	_stats: Stats,
}

local SpawnPop = {}
SpawnPop.__index = SpawnPop

export type SpawnPop = typeof(setmetatable({} :: Data, SpawnPop))

local function aliveState(stateId: number): boolean
	return CharacterState.IsValidId(stateId) and CharacterState.GetInfo(stateId).Alive
end

-- Whether a record shows a life: an alive State (an Alive attribute of false overrides it).
local function recordAlive(record: Instance): boolean
	if record:GetAttribute(ATTR.Alive) == false then
		return false
	end
	local state = record:GetAttribute(ATTR.State)
	return type(state) == "number" and aliveState(state)
end

--[[
	`window`: seconds after an unbind within which a rebind may pop (the controller's RESPAWN_WINDOW);
	`clock`: default os.clock.
]]
function SpawnPop.new(window: number, clock: (() -> number)?): SpawnPop
	assert(type(window) == "number" and window > 0, "SpawnPop.new: window must be a positive number")
	return setmetatable({
		_window = window,
		_clock = clock or os.clock,
		_downed = {},
		_lost = {},
		_stats = { Rebinds = 0, Pops = 0, Skipped = 0 },
	} :: Data, SpawnPop)
end

function SpawnPop._drop(self: SpawnPop, id: number)
	local lost = self._lost[id]
	if lost == nil then
		return
	end
	self._lost[id] = nil
	local watch = lost.Watch
	lost.Watch = nil
	if watch ~= nil then
		watch:Disconnect()
	end
end

--[[
	A puppet was bound to combatant `id` (its record, the record's State `stateId`). Returns whether it plays the
	spawn pop: lost within the window, alive now, and its life ended in between.
]]
function SpawnPop.Bind(self: SpawnPop, id: number, record: Instance, stateId: number): boolean
	local lost = self._lost[id]
	self:_drop(id)
	self._downed[id] = stateId == ID.Dead or stateId == ID.Respawning
	if lost == nil or self._clock() - lost.At >= self._window or not aliveState(stateId) then
		return false
	end
	local stats = self._stats
	stats.Rebinds += 1
	if lost.Downed or lost.Record ~= record then
		stats.Pops += 1
		return true
	end
	stats.Skipped += 1
	return false
end

-- The bound combatant's record State changed from `old` to `new`.
function SpawnPop.State(self: SpawnPop, id: number, old: number, new: number)
	if self._downed[id] == false and aliveState(old) and not aliveState(new) then
		self._downed[id] = true
	end
end

--[[
	The puppet of combatant `id` was unbound (its record, the record's State `stateId` now). While it stays unbound,
	the record is watched for a death (until one shows, the rebind or the record's removal).
]]
function SpawnPop.Unbind(self: SpawnPop, id: number, record: Instance, stateId: number)
	self:_drop(id)
	local downed = self._downed[id] == true or not aliveState(stateId) or record.Parent == nil
	self._downed[id] = nil
	local lost: Lost = { At = self._clock(), Record = record, Downed = downed, Watch = nil }
	self._lost[id] = lost
	if downed then
		return
	end
	lost.Watch = record.AttributeChanged:Connect(function(name: string)
		if name ~= ATTR.State and name ~= ATTR.Alive then
			return
		end
		if self._lost[id] ~= lost then
			return
		end
		if self._clock() - lost.At >= self._window then
			self:_drop(id) -- too late to pop anyway
		elseif not recordAlive(record) then
			lost.Downed = true
			local watch = lost.Watch
			lost.Watch = nil
			if watch ~= nil then
				watch:Disconnect()
			end
		end
	end)
end

-- Copy of the counters (DevCommand / live checks: a stream-back counts as Skipped).
function SpawnPop.GetStats(self: SpawnPop): Stats
	local stats = self._stats
	return { Rebinds = stats.Rebinds, Pops = stats.Pops, Skipped = stats.Skipped }
end

function SpawnPop.Destroy(self: SpawnPop)
	local ids: { number } = {}
	for id in self._lost do
		table.insert(ids, id)
	end
	for _, id in ids do
		self:_drop(id)
	end
	table.clear(self._downed)
end

return SpawnPop
