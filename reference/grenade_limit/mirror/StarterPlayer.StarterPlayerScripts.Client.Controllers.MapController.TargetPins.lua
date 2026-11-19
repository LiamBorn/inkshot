--!strict
--[[
	TargetPins — which Super Jump pins the tactical map shows and whether each can be picked (pure;
	INKWAVE 53b9aa3 src/ui/diorama.js:78-118, src/game/player.js:103-111):
	  * pins 1-3: the local player's first three teammates in combatant order (keys 1-3 / d-pad
	    left, up, right), greyed with a respawn countdown while splatted, "↑" while super jumping;
	  * pin 4: the own spawn pad ("BASE", key 4 / d-pad down);
	  * enemies are never pins.
	A pin can be picked when the local player can super jump (alive, a state with CanSuperJump,
	controls free, no jump or request pending) and the teammate is alive and not mid-jump (the pad is
	always fine). While splatted, teammates can be picked to PLAN a jump for the respawn (the server
	accepts it only when the mode's RespawnRules.SuperJumpOnRespawn allows it). The server re-checks
	everything.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

local STATE = CharacterState.Id
local MAX_TEAMMATES = 3
local BASE_INDEX = 4

export type Record = {
	Id: number,
	TeamId: number,
	State: number,
	Alive: boolean,
	DisplayName: string,
	RespawnAt: number?,
}

export type Snapshot = {
	LocalId: number?,
	Records: { Record }, -- every combatant record (any order)
	HasPad: boolean,
	ControlsLocked: boolean,
	Busy: boolean, -- a request is pending or the local jump runs
	Now: number, -- server time, for respawn countdowns
}

export type Pin = {
	Index: number, -- 1..3 teammates, 4 base
	Kind: "Combatant" | "Spawn",
	CombatantId: number?,
	Label: string,
	Alive: boolean,
	Jumping: boolean,
	Status: string, -- "" | "↑" | respawn seconds
	Valid: boolean, -- picking it now is expected to work
}

export type Result = {
	Pins: { Pin },
	CanJump: boolean,
	Planning: boolean, -- the local player is splatted: picks are respawn plans
	LocalTeam: number,
}

local TargetPins = {}

TargetPins.BaseIndex = BASE_INDEX
TargetPins.MaxTeammates = MAX_TEAMMATES

function TargetPins.isJumpState(state: number): boolean
	return state == STATE.SuperJumpCharge or state == STATE.SuperJumpTravel
end

-- Whether the local player may START a jump (the server's CheckJumper, as far as the client knows).
function TargetPins.canJump(record: Record?, controlsLocked: boolean, busy: boolean): boolean
	if record == nil or controlsLocked or busy then
		return false
	end
	if not CharacterState.IsValidId(record.State) then
		return false
	end
	local info = CharacterState.GetInfo(record.State)
	return record.Alive and info.Alive and info.CanSuperJump
end

-- The local player's teammates in pin order (by combatant id), at most MaxTeammates.
function TargetPins.teammates(records: { Record }, localId: number?, teamId: number): { Record }
	local list: { Record } = {}
	if teamId == 0 then
		return list
	end
	for _, record in records do
		if record.Id ~= localId and record.TeamId == teamId then
			table.insert(list, record)
		end
	end
	table.sort(list, function(a: Record, b: Record): boolean
		return a.Id < b.Id
	end)
	while #list > MAX_TEAMMATES do
		table.remove(list)
	end
	return list
end

function TargetPins.build(snapshot: Snapshot): Result
	local localRecord: Record? = nil
	for _, record in snapshot.Records do
		if record.Id == snapshot.LocalId then
			localRecord = record
			break
		end
	end
	local teamId = if localRecord ~= nil then localRecord.TeamId else 0
	local canJump = TargetPins.canJump(localRecord, snapshot.ControlsLocked, snapshot.Busy)
	local planning = localRecord ~= nil and not localRecord.Alive and not snapshot.ControlsLocked and not snapshot.Busy
	local pins: { Pin } = {}
	for index, record in TargetPins.teammates(snapshot.Records, snapshot.LocalId, teamId) do
		local jumping = TargetPins.isJumpState(record.State)
		local status = ""
		if not record.Alive then
			local respawnAt = record.RespawnAt
			local seconds = if respawnAt ~= nil then math.max(1, math.ceil(respawnAt - snapshot.Now)) else nil
			status = if seconds ~= nil then tostring(seconds) else "X"
		elseif jumping then
			status = "↑"
		end
		local targetable = record.Alive and not jumping
		table.insert(pins, {
			Index = index,
			Kind = "Combatant",
			CombatantId = record.Id,
			Label = record.DisplayName,
			Alive = record.Alive,
			Jumping = jumping,
			Status = status,
			Valid = (canJump and targetable) or (planning and record.Alive),
		})
	end
	if snapshot.HasPad then
		table.insert(pins, {
			Index = BASE_INDEX,
			Kind = "Spawn",
			CombatantId = nil,
			Label = "BASE",
			Alive = true,
			Jumping = false,
			Status = "",
			Valid = canJump,
		})
	end
	return { Pins = pins, CanJump = canJump, Planning = planning, LocalTeam = teamId }
end

-- The pin with key `index` (1-4), if shown.
function TargetPins.find(result: Result, index: number): Pin?
	for _, pin in result.Pins do
		if pin.Index == index then
			return pin
		end
	end
	return nil
end

return table.freeze(TargetPins)
