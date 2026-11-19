--!strict
--[[
	FlagRules — the Capture the Flag state machine. Pure: no services, no instances, no clock of its
	own. ObjectiveService feeds it a snapshot of the match participants every tick and forwards the
	events it returns to the mode (MatchService -> CaptureTheFlagMode.OnObjectiveEvent) and to the
	clients (ObjectiveUpdated).

	Rules (Chat 15 decisions, Documentation/handoffs/15-modes.md; INKWAVE has no flags):
	  * One flag per team, standing at its base (HomePosition).
	  * Touch = the combatant's root within TouchRadius (horizontal) and TouchHeight (vertical) of the
	    flag's ground point.
	  * Pickup: a living enemy of the flag's team (TeamId ~= flag team, not 0) that may carry, is not
	    already carrying, and is not on its pickup cooldown takes a Home or Dropped flag by touching
	    it ("FlagTaken", Data.FromBase). Several at once: the nearest, then the lower id.
	  * Carrier restriction: the flag is carried in kid form only. A carrier that turns into a squid
	    (swimming, squid jumps, Super Jump) drops it where they are and cannot retake it for
	    PickupCooldown ("FlagDropped", Reason "Squid"). So the carrier walks, stays visible and can
	    still shoot.
	  * Drop on death ("Splatted"), when the carrier leaves the match ("Left"), or on request
	    ("Request", cooldown as above): the flag rests where it fell (the resolver snaps it to the
	    ground); a fall with no ground below (sea, void) sends it home at once ("FlagReturned",
	    Reason "Lost").
	  * Return: a Dropped flag goes home when a living member of its own team touches it ("Touch",
	    CombatantId = the returner; this wins over an enemy touching it on the same tick) or after
	    ReturnTime seconds ("Timeout"). The owning team never carries its own flag.
	  * Capture: a carrier touching its OWN team's base (its own flag's stand, HomePosition) scores
	    ("FlagCaptured", TeamId = the carrier's team); the captured flag goes home.
	    (2026-10-11, user request: "make it so that they are able to do this even if there flag is gone")
	    It scores whether its own flag is home, carried by an enemy or dropped: that flag is left as it
	    is (still carried / still on the ground with its return timer). Settings.RequireOwnFlagHome =
	    true (FlagConfig.RequireOwnFlagHome, the rollback) brings back the classic rule: with its own
	    flag away the carrier has to wait (or its team has to return it) first.
	    A capture happens once: the captured flag is home again at once, so later ticks at the stand
	    find no carrier. Nothing is evaluated outside the live phases (ObjectiveService ticks only then).
	Event shape: Types/Match.ObjectiveEvent { ObjectiveId, Kind, CombatantId?, TeamId?, Position?,
	Data = { FlagTeamId, FromBase? | Reason? | ReturnAt? } }.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagConfig = require(script.Parent.FlagConfig)
local Match = require(ReplicatedStorage.Shared.Types.Match)

export type Event = Match.ObjectiveEvent

export type FlagStatus = "Home" | "Carried" | "Dropped"

export type Flag = {
	ObjectiveId: string,
	TeamId: number, -- the team that owns and defends this flag
	Status: FlagStatus,
	HomePosition: Vector3,
	Position: Vector3, -- where the flag is now (the carrier's position while carried)
	CarrierId: number?,
	DroppedAt: number?,
	ReturnAt: number?, -- automatic return time while Dropped
}

export type Participant = {
	Id: number,
	TeamId: number,
	Position: Vector3?, -- root position; nil = unknown this tick (no character)
	Alive: boolean,
	CanCarry: boolean, -- alive in a form that may hold the flag (kid form)
}

-- Where a dropped flag comes to rest, or nil when it cannot rest there (no ground below).
export type DropResolver = (position: Vector3) -> Vector3?

export type Settings = {
	TouchRadius: number,
	TouchHeight: number,
	ReturnTime: number,
	PickupCooldown: number,
	-- (2026-10-11) nil = FlagConfig.RequireOwnFlagHome; true = a capture needs the own flag home
	RequireOwnFlagHome: boolean?,
}

type FlagData = Flag & {
	CarrierTeamId: number?,
}

type RulesData = {
	_settings: Settings,
	_requireOwnFlagHome: boolean, -- (2026-10-11) the resolved capture rule switch
	_flags: { [string]: FlagData },
	_order: { string },
	_cooldowns: { [number]: number },
	_lastPositions: { [number]: Vector3 },
}

local FlagRules = {}
FlagRules.__index = FlagRules

export type FlagRules = typeof(setmetatable({} :: RulesData, FlagRules))

FlagRules.Kinds = table.freeze({
	Taken = "FlagTaken",
	Dropped = "FlagDropped",
	Returned = "FlagReturned",
	Captured = "FlagCaptured",
})

FlagRules.DropReasons = table.freeze({
	Splatted = "Splatted",
	Squid = "Squid",
	Left = "Left",
	Request = "Request",
})

FlagRules.ReturnReasons = table.freeze({
	Touch = "Touch",
	Timeout = "Timeout",
	Lost = "Lost",
})

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function copyFlag(flag: FlagData): Flag
	return {
		ObjectiveId = flag.ObjectiveId,
		TeamId = flag.TeamId,
		Status = flag.Status,
		HomePosition = flag.HomePosition,
		Position = flag.Position,
		CarrierId = flag.CarrierId,
		DroppedAt = flag.DroppedAt,
		ReturnAt = flag.ReturnAt,
	}
end

function FlagRules.new(settings: Settings?): FlagRules
	local resolved: Settings = settings
		or {
			TouchRadius = FlagConfig.TouchRadius,
			TouchHeight = FlagConfig.TouchHeight,
			ReturnTime = FlagConfig.ReturnTime,
			PickupCooldown = FlagConfig.PickupCooldown,
			RequireOwnFlagHome = FlagConfig.RequireOwnFlagHome,
		}
	for _, field in { "TouchRadius", "TouchHeight", "ReturnTime", "PickupCooldown" } do
		local value = (resolved :: any)[field]
		if not isFinite(value) or value < 0 then
			error("FlagRules.new: settings." .. field .. " must be a finite number >= 0", 2)
		end
	end
	-- (2026-10-11) settings without the switch follow FlagConfig
	local requireHome: any = resolved.RequireOwnFlagHome
	if requireHome == nil then
		requireHome = FlagConfig.RequireOwnFlagHome
	elseif type(requireHome) ~= "boolean" then
		error("FlagRules.new: settings.RequireOwnFlagHome must be a boolean or nil", 2)
	end
	local data: RulesData = {
		_settings = table.clone(resolved),
		_requireOwnFlagHome = requireHome == true,
		_flags = {},
		_order = {},
		_cooldowns = {},
		_lastPositions = {},
	}
	return setmetatable(data, FlagRules)
end

------------------------------------------------------------------------------------------------
-- Setup and queries
------------------------------------------------------------------------------------------------

function FlagRules.AddFlag(self: FlagRules, objectiveId: string, teamId: number, homePosition: Vector3)
	if type(objectiveId) ~= "string" or objectiveId == "" then
		error("FlagRules:AddFlag: objectiveId must be a non-empty string", 2)
	end
	if not isFinite(teamId) or teamId % 1 ~= 0 or teamId < 1 then
		error("FlagRules:AddFlag: teamId must be an integer >= 1", 2)
	end
	if typeof(homePosition) ~= "Vector3" then
		error("FlagRules:AddFlag: homePosition must be a Vector3", 2)
	end
	if self._flags[objectiveId] ~= nil then
		error(string.format("FlagRules:AddFlag: objective %q already exists", objectiveId), 2)
	end
	for _, flag in self._flags do
		if flag.TeamId == teamId then
			error(string.format("FlagRules:AddFlag: team %d already has a flag", teamId), 2)
		end
	end
	self._flags[objectiveId] = {
		ObjectiveId = objectiveId,
		TeamId = teamId,
		Status = "Home" :: FlagStatus,
		HomePosition = homePosition,
		Position = homePosition,
		CarrierId = nil,
		DroppedAt = nil,
		ReturnAt = nil,
		CarrierTeamId = nil,
	}
	table.insert(self._order, objectiveId)
	local flags = self._flags
	table.sort(self._order, function(a: string, b: string): boolean
		if flags[a].TeamId ~= flags[b].TeamId then
			return flags[a].TeamId < flags[b].TeamId
		end
		return a < b
	end)
end

function FlagRules.GetFlag(self: FlagRules, objectiveId: string): Flag?
	local flag = self._flags[objectiveId]
	return if flag ~= nil then copyFlag(flag) else nil
end

-- Every flag, ordered by owning team.
function FlagRules.GetFlags(self: FlagRules): { Flag }
	local list: { Flag } = {}
	for _, id in self._order do
		table.insert(list, copyFlag(self._flags[id]))
	end
	return list
end

function FlagRules.GetFlagOfTeam(self: FlagRules, teamId: number): Flag?
	for _, id in self._order do
		local flag = self._flags[id]
		if flag.TeamId == teamId then
			return copyFlag(flag)
		end
	end
	return nil
end

-- The objective id of the flag `combatantId` carries, or nil.
function FlagRules.GetCarried(self: FlagRules, combatantId: number): string?
	for _, id in self._order do
		local flag = self._flags[id]
		if flag.Status == "Carried" and flag.CarrierId == combatantId then
			return id
		end
	end
	return nil
end

-- (2026-10-11) Whether a capture needs the carrier's own flag at home (Settings / FlagConfig.RequireOwnFlagHome).
function FlagRules.RequiresOwnFlagHome(self: FlagRules): boolean
	return self._requireOwnFlagHome
end

-- Every flag back home, carriers and cooldowns forgotten (no events).
function FlagRules.ResetAll(self: FlagRules)
	for _, flag in self._flags do
		flag.Status = "Home"
		flag.Position = flag.HomePosition
		flag.CarrierId = nil
		flag.CarrierTeamId = nil
		flag.DroppedAt = nil
		flag.ReturnAt = nil
	end
	table.clear(self._cooldowns)
	table.clear(self._lastPositions)
end

------------------------------------------------------------------------------------------------
-- Transitions
------------------------------------------------------------------------------------------------

function FlagRules._touches(self: FlagRules, rootPosition: Vector3, point: Vector3): boolean
	local settings = self._settings
	local dx, dz = rootPosition.X - point.X, rootPosition.Z - point.Z
	return dx * dx + dz * dz <= settings.TouchRadius * settings.TouchRadius
		and math.abs(rootPosition.Y - point.Y) <= settings.TouchHeight
end

function FlagRules._flagOfTeam(self: FlagRules, teamId: number): FlagData?
	for _, id in self._order do
		local flag = self._flags[id]
		if flag.TeamId == teamId then
			return flag
		end
	end
	return nil
end

function FlagRules._goHome(self: FlagRules, flag: FlagData, reason: string, returnerId: number?, events: { Event })
	flag.Status = "Home"
	flag.Position = flag.HomePosition
	flag.CarrierId = nil
	flag.CarrierTeamId = nil
	flag.DroppedAt = nil
	flag.ReturnAt = nil
	table.insert(events, {
		ObjectiveId = flag.ObjectiveId,
		Kind = FlagRules.Kinds.Returned,
		CombatantId = returnerId,
		TeamId = flag.TeamId,
		Position = flag.HomePosition,
		Data = { FlagTeamId = flag.TeamId, Reason = reason },
	})
end

function FlagRules._drop(
	self: FlagRules,
	flag: FlagData,
	position: Vector3?,
	reason: string,
	now: number,
	resolveDrop: DropResolver?,
	events: { Event }
)
	local carrierId = flag.CarrierId
	local carrierTeamId = flag.CarrierTeamId
	local fallen = position or (if carrierId ~= nil then self._lastPositions[carrierId] else nil) or flag.Position
	local rest: Vector3? = fallen
	if resolveDrop ~= nil then
		rest = resolveDrop(fallen)
	end
	flag.CarrierId = nil
	flag.CarrierTeamId = nil
	if carrierId ~= nil then
		self._lastPositions[carrierId] = nil
	end
	if rest == nil then
		table.insert(events, {
			ObjectiveId = flag.ObjectiveId,
			Kind = FlagRules.Kinds.Dropped,
			CombatantId = carrierId,
			TeamId = carrierTeamId,
			Position = fallen,
			Data = { FlagTeamId = flag.TeamId, Reason = reason },
		})
		self:_goHome(flag, FlagRules.ReturnReasons.Lost, nil, events)
		return
	end
	local restPosition = rest :: Vector3
	flag.Status = "Dropped"
	flag.Position = restPosition
	flag.DroppedAt = now
	flag.ReturnAt = now + self._settings.ReturnTime
	table.insert(events, {
		ObjectiveId = flag.ObjectiveId,
		Kind = FlagRules.Kinds.Dropped,
		CombatantId = carrierId,
		TeamId = carrierTeamId,
		Position = restPosition,
		Data = { FlagTeamId = flag.TeamId, Reason = reason, ReturnAt = flag.ReturnAt },
	})
end

function FlagRules._take(self: FlagRules, flag: FlagData, taker: Participant, now: number, events: { Event })
	local fromBase = flag.Status == "Home"
	flag.Status = "Carried"
	flag.CarrierId = taker.Id
	flag.CarrierTeamId = taker.TeamId
	flag.DroppedAt = nil
	flag.ReturnAt = nil
	local position = taker.Position or flag.Position
	flag.Position = position
	self._lastPositions[taker.Id] = position
	self._cooldowns[taker.Id] = nil
	table.insert(events, {
		ObjectiveId = flag.ObjectiveId,
		Kind = FlagRules.Kinds.Taken,
		CombatantId = taker.Id,
		TeamId = taker.TeamId,
		Position = position,
		Data = { FlagTeamId = flag.TeamId, FromBase = fromBase },
	})
end

-- The nearest participant (then the lower id) touching `point` that `accept` allows.
function FlagRules._nearestToucher(
	self: FlagRules,
	participants: { Participant },
	point: Vector3,
	accept: (Participant) -> boolean
): Participant?
	local best: Participant? = nil
	local bestDistance = math.huge
	for _, participant in participants do
		local position = participant.Position
		if position ~= nil and accept(participant) and self:_touches(position, point) then
			local dx, dz = position.X - point.X, position.Z - point.Z
			local distance = dx * dx + dz * dz
			if distance < bestDistance or (distance == bestDistance and best ~= nil and participant.Id < best.Id) then
				best, bestDistance = participant, distance
			end
		end
	end
	return best
end

function FlagRules._canTake(self: FlagRules, participant: Participant, flag: FlagData, now: number): boolean
	if not participant.Alive or not participant.CanCarry or participant.Position == nil then
		return false
	end
	if participant.TeamId == 0 or participant.TeamId == flag.TeamId then
		return false
	end
	local cooldown = self._cooldowns[participant.Id]
	if cooldown ~= nil and now < cooldown then
		return false
	end
	return self:GetCarried(participant.Id) == nil
end

--[[
	One rule evaluation at time `now` (seconds on any monotonic clock) with the current participant
	snapshot. Returns the events in the order they happened.
]]
function FlagRules.Step(self: FlagRules, now: number, participants: { Participant }, resolveDrop: DropResolver?): { Event }
	if not isFinite(now) then
		error("FlagRules:Step: now must be a finite number", 2)
	end
	if type(participants) ~= "table" then
		error("FlagRules:Step: participants must be an array", 2)
	end
	local events: { Event } = {}
	local byId: { [number]: Participant } = {}
	for _, participant in participants do
		byId[participant.Id] = participant
	end
	for id, untilTime in self._cooldowns do
		if now >= untilTime then
			self._cooldowns[id] = nil
		end
	end

	-- 1. Carriers: follow them, or drop the flag when they are gone, splatted or squid.
	for _, id in self._order do
		local flag = self._flags[id]
		local carrierId = flag.CarrierId
		if flag.Status == "Carried" and carrierId ~= nil then
			local carrier = byId[carrierId]
			if carrier == nil then
				self:_drop(flag, nil, FlagRules.DropReasons.Left, now, resolveDrop, events)
			elseif not carrier.Alive then
				self:_drop(flag, carrier.Position, FlagRules.DropReasons.Splatted, now, resolveDrop, events)
			elseif carrier.TeamId == flag.TeamId or carrier.TeamId == 0 then
				-- Moved to the flag's own team (or out of the teams) mid-match: it cannot hold it.
				self:_drop(flag, carrier.Position, FlagRules.DropReasons.Left, now, resolveDrop, events)
			elseif not carrier.CanCarry then
				self:_drop(flag, carrier.Position, FlagRules.DropReasons.Squid, now, resolveDrop, events)
				self._cooldowns[carrierId] = now + self._settings.PickupCooldown
			elseif carrier.Position ~= nil then
				flag.Position = carrier.Position
				self._lastPositions[carrierId] = carrier.Position
			end
		end
	end

	-- 2. Dropped flags: time out, returned by the owners (first), or picked up by an enemy. Before
	-- the captures, so a flag returned this tick lets its carrier score on the same tick.
	for _, id in self._order do
		local flag = self._flags[id]
		if flag.Status == "Dropped" then
			if flag.ReturnAt ~= nil and now >= flag.ReturnAt then
				self:_goHome(flag, FlagRules.ReturnReasons.Timeout, nil, events)
			else
				local returner = self:_nearestToucher(participants, flag.Position, function(participant: Participant): boolean
					return participant.Alive and participant.TeamId == flag.TeamId
				end)
				if returner ~= nil then
					self:_goHome(flag, FlagRules.ReturnReasons.Touch, returner.Id, events)
				else
					local taker = self:_nearestToucher(participants, flag.Position, function(participant: Participant): boolean
						return self:_canTake(participant, flag, now)
					end)
					if taker ~= nil then
						self:_take(flag, taker, now, events)
					end
				end
			end
		end
	end

	-- 3. Captures: a carrier at its own base (the own flag's stand, HomePosition).
	-- (2026-10-11, user request: "make it so that they are able to do this even if there flag is gone") With
	-- RequireOwnFlagHome off (the default) the own flag may be home, carried by an enemy or dropped, and is left
	-- as it is; on (the classic rule, rollback) it must be home. The captured flag is home again at once, so
	-- one arrival scores exactly once (this loop visits each flag once; later ticks find no carrier).
	local requireHome = self._requireOwnFlagHome
	for _, id in self._order do
		local flag = self._flags[id]
		local carrierId = flag.CarrierId
		if flag.Status == "Carried" and carrierId ~= nil then
			local carrier = byId[carrierId]
			local own = if carrier ~= nil then self:_flagOfTeam(carrier.TeamId) else nil
			if
				carrier ~= nil
				and own ~= nil
				and (own.Status == "Home" or not requireHome)
				and carrier.Position ~= nil
				and self:_touches(carrier.Position :: Vector3, own.HomePosition)
			then
				flag.Status = "Home"
				flag.Position = flag.HomePosition
				flag.CarrierId = nil
				flag.CarrierTeamId = nil
				self._lastPositions[carrierId] = nil
				table.insert(events, {
					ObjectiveId = flag.ObjectiveId,
					Kind = FlagRules.Kinds.Captured,
					CombatantId = carrierId,
					TeamId = carrier.TeamId,
					Position = own.HomePosition,
					Data = { FlagTeamId = flag.TeamId },
				})
			end
		end
	end

	-- 4. Flags at home: taken by an enemy touching the base.
	for _, id in self._order do
		local flag = self._flags[id]
		if flag.Status == "Home" then
			local taker = self:_nearestToucher(participants, flag.HomePosition, function(participant: Participant): boolean
				return self:_canTake(participant, flag, now)
			end)
			if taker ~= nil then
				self:_take(flag, taker, now, events)
			end
		end
	end
	return events
end

--[[
	Drops the flag `combatantId` carries at `position` (or its last known position), e.g. on a drop
	request. The dropper cannot retake it for PickupCooldown. Returns the events (none when the
	combatant carries nothing).
]]
function FlagRules.Drop(
	self: FlagRules,
	combatantId: number,
	position: Vector3?,
	now: number,
	reason: string,
	resolveDrop: DropResolver?
): { Event }
	if not isFinite(now) then
		error("FlagRules:Drop: now must be a finite number", 2)
	end
	local events: { Event } = {}
	local id = self:GetCarried(combatantId)
	if id == nil then
		return events
	end
	self:_drop(self._flags[id], position, reason, now, resolveDrop, events)
	self._cooldowns[combatantId] = now + self._settings.PickupCooldown
	return events
end

return FlagRules
