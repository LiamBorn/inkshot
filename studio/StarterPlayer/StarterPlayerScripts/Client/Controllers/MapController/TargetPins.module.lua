--!strict
--[[
	TargetPins — which Super Jump pins the tactical map shows and whether each can be picked (pure;
	INKWAVE 53b9aa3 src/ui/diorama.js:78-118, src/game/player.js:103-111):
	  * (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all") pins 1, 2, 3 ...:
	    EVERY teammate of the local player (players and bots) in combatant order (it was the first three only). Pins
	    1-9 have the number keys (1-3 the d-pad left, up, right too: InputConfig SuperJump1..SuperJump9); later ones
	    are picked with the cursor or a tap. Greyed with a respawn countdown while splatted, "↑" while super jumping;
	  * pin 0 (BaseIndex): the own spawn pad ("BASE", key 0 / d-pad down: SuperJump0; it was pin 4 on key 4);
	  * enemies are never pins.
	A pin can be picked when the local player can super jump (alive, a state with CanSuperJump,
	controls free, no jump or request pending) and the teammate is alive and not mid-jump (the pad is
	always fine). While splatted, teammates can be picked to PLAN a jump for the respawn (the server
	accepts it only when the mode's RespawnRules.SuperJumpOnRespawn allows it). The server re-checks
	everything.
	(2026-10-16, Teleporting InkShot D9 / M15) Pin.InCombat: the teammate dealt or took damage in the last 4 s (the
	server's InCombat attribute on its ReplicatedStorage.Combatants record, Keys.CombatantAttributes.InCombat; a
	missing attribute reads false). It comes from Record.InCombat when the caller filled it, else the snapshot's
	InCombat reader, else TargetPins.readInCombat (the replicated record): the one read outside the snapshot.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local STATE = CharacterState.Id
-- (2026-10-11) every teammate is a pin; pins 1..KEYED_TEAMMATES have a number key, the base is pin 0 (key 0)
local KEYED_TEAMMATES = 9
local BASE_INDEX = 0

export type Record = {
	Id: number,
	TeamId: number,
	State: number,
	Alive: boolean,
	DisplayName: string,
	RespawnAt: number?,
	InCombat: boolean?, -- (2026-10-16) nil: read through the snapshot's InCombat (or TargetPins.readInCombat)
}

export type Snapshot = {
	LocalId: number?,
	Records: { Record }, -- every combatant record (any order)
	HasPad: boolean,
	ControlsLocked: boolean,
	Busy: boolean, -- a request is pending or the local jump runs
	Now: number, -- server time, for respawn countdowns
	InCombat: ((id: number) -> boolean)?, -- (2026-10-16) a combatant's InCombat; nil = TargetPins.readInCombat
}

export type Pin = {
	Index: number, -- (2026-10-11) teammates 1, 2, 3 ... (keys 1-9), 0 the base
	Kind: "Combatant" | "Spawn",
	CombatantId: number?,
	Label: string,
	Alive: boolean,
	Jumping: boolean,
	Status: string, -- "" | "↑" | respawn seconds
	Valid: boolean, -- picking it now is expected to work
	InCombat: boolean?, -- (2026-10-16) alive and in combat (the map's red pulse); the base never
}

export type Result = {
	Pins: { Pin },
	CanJump: boolean,
	Planning: boolean, -- the local player is splatted: picks are respawn plans
	LocalTeam: number,
}

local TargetPins = {}

TargetPins.BaseIndex = BASE_INDEX
TargetPins.KeyedTeammates = KEYED_TEAMMATES

-- (2026-10-11) The InputConfig action that picks pin `index` ("SuperJump0" the base, "SuperJump1".."SuperJump9" the
-- teammates with a number key); nil for the teammates after them (the cursor or a tap picks those).
function TargetPins.actionOf(index: number): string?
	if index == BASE_INDEX or (index >= 1 and index <= KEYED_TEAMMATES and index % 1 == 0) then
		return "SuperJump" .. index
	end
	return nil
end

-- (2026-10-16) Whether combatant `id`'s replicated record says it is in combat (attribute InCombat, written by the
-- server's DamageService; missing = false).
function TargetPins.readInCombat(id: number): boolean
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
	return record ~= nil and record:GetAttribute(Keys.CombatantAttributes.InCombat) == true
end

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

-- The local player's teammates in pin order (by combatant id). (2026-10-11) All of them: no cap.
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
	local readInCombat = snapshot.InCombat or TargetPins.readInCombat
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
		local inCombat = record.InCombat
		if inCombat == nil then
			inCombat = readInCombat(record.Id)
		end
		table.insert(pins, {
			Index = index,
			Kind = "Combatant",
			CombatantId = record.Id,
			Label = record.DisplayName,
			Alive = record.Alive,
			Jumping = jumping,
			Status = status,
			Valid = (canJump and targetable) or (planning and record.Alive),
			InCombat = record.Alive and inCombat == true,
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
			InCombat = false,
		})
	end
	return { Pins = pins, CanJump = canJump, Planning = planning, LocalTeam = teamId }
end

-- The pin with index `index` (teammates 1, 2, 3 ..., the base 0), if shown.
function TargetPins.find(result: Result, index: number): Pin?
	for _, pin in result.Pins do
		if pin.Index == index then
			return pin
		end
	end
	return nil
end

return table.freeze(TargetPins)
