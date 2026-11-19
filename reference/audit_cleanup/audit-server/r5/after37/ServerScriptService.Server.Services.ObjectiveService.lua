--!strict
--[[
	ObjectiveService — mode objectives. Today: the two flags of Capture the Flag.

	MatchService calls Setup(map, modeId) in Loading for modes with UsesObjectives and Clear() when
	the match resets; ObjectiveEvent is forwarded to the mode's OnObjectiveEvent. The rules live in
	Shared/Objectives/FlagRules (pure); this unit feeds them and publishes the results:
	  * Bases: FlagSetup (FlagBase markers, else in front of each team's spawn pad, snapped to the
	    ground).
	  * A 20 Hz rule tick (FlagConfig.TickRate) while the match is live (MatchPhases.IsLive on the
	    replicated MatchPhase): participants are the combatants on teams 1 and 2 with their root
	    position (CharacterService:GetPosition), alive state and form (kid form may carry), limited
	    to the match roster through the filter MatchService passes (SetParticipantFilter, Chat 09B).
	  * Drops rest on the ground below (map Geometry / Spawns); a drop into a kill volume or with no
	    ground below is lost and the flag goes home.
	  * Every event: ObjectiveEvent (server), ObjectiveUpdated to every client (and a snapshot to
	    late joiners), placeholder visuals (FlagVisual) updated; carried flags follow their carrier.
	  * RequestObjectiveAction { ObjectiveId, Action = "DropFlag" }: the carrier drops its flag
	    (rejects are reported to SecurityService as "Objective.Action"); (audit 2026-11-13, Lows: server_match#48)
	    not within DROP_REQUEST_COOLDOWN (1.5 s) of its pickup.
	  * Security (Chat 24B, SECURITY.md §4 F): participant positions are the positions
	    MovementValidationService validated (GetTrustedPosition: continuous by construction, a teleported
	    position never is one) and nil while it distrusts the combatant (no pickup, return or capture);
	    a carrier it distrusts drops the flag at its last trusted position (reason "Unverified"); since 2026-10-12 only
	    when lag does not explain it (MovementValidationService:ShouldDropCarried, live fix: lag stalls).
	Public API (CONTRACTS §6): ObjectiveEvent, Setup, Clear, GetObjectiveState.
	Additive (+): GetObjectiveIds(), GetModeId(), DropFlag(combatantId, reason?) -> boolean,
	SetParticipantFilter(filter?) (Chat 09B: MatchService's roster query),
	SetEnvironmentOverrides(overrides?) (tests only: GetParticipants, IsLive, Now, IncludeCombatant).
	Owner: Chat 15.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterService = require(script.Parent.CharacterService)
local MapService = require(script.Parent.MapService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local SecurityService = require(script.Parent.SecurityService)
local TeamService = require(script.Parent.TeamService)

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local FlagSetup = require(script.FlagSetup)
local FlagVisual = require(script.FlagVisual)
local Participants = require(script.Participants)

type CombatantId = Core.CombatantId
type ObjectiveEvent = Match.ObjectiveEvent
type Participant = FlagRules.Participant

export type Environment = {
	GetParticipants: () -> { Participant },
	IsLive: () -> boolean,
	Now: () -> number,
}

local MODE_CTF = "CaptureTheFlag"
local TEAM_IDS = table.freeze({ 1, 2 })
local MESSAGE_UPDATED = "ObjectiveUpdated"
local MESSAGE_ACTION = "RequestObjectiveAction"
local ACTION_DROP = "DropFlag"
local DROP_UNVERIFIED = "Unverified" -- Chat 24B: the carrier's movement failed validation
-- (audit 2026-11-13, Lows: server_match#48) a carrier's drop request is refused this long (s) after it took the flag:
-- no drop / pass spam (banners to everyone, inflated Pickups). As long as FlagConfig.PickupCooldown and FlagCarry's
-- PendingSeconds, so a press refused for it always passes when the client sends it again.
local DROP_REQUEST_COOLDOWN = 1.5
local RUNTIME_FOLDER = "ObjectiveRuntime"

local log = Log.new("ObjectiveService")

local ObjectiveService = {
	Name = "ObjectiveService",
	Dependencies = { "MapService", "CharacterService", "TeamService", "SecurityService", "MovementValidationService" },
}

-- Created at require time so MatchService (which depends on this unit) can connect in its Init.
ObjectiveService.ObjectiveEvent = Signal.new() :: Core.Signal<ObjectiveEvent>

local modeId: string? = nil
local activeMap: Model? = nil
local rules: FlagRules.FlagRules? = nil
local visuals: { [string]: FlagVisual.FlagVisual } = {}
local runtimeFolder: Folder? = nil
local killVolumes: { BasePart } = {}
local rayParams: RaycastParams? = nil
local accumulator = 0
local overrides: { [string]: any }? = nil
local participantFilter: Participants.Filter? = nil -- the match roster query (SetParticipantFilter)
local takenAt: { [string]: number } = {} -- (audit 2026-11-13, Lows: server_match#48) objective id -> when it was last taken

------------------------------------------------------------------------------------------------
-- Environment (live, or test overrides)
------------------------------------------------------------------------------------------------

local function isLivePhase(): boolean
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return type(phase) == "string" and MatchPhases.IsValid(phase) and MatchPhases.IsLive(phase :: any)
end

local function stateAllows(stateId: number): (boolean, boolean)
	if not CharacterState.IsValidId(stateId) then
		return false, false
	end
	local info = CharacterState.GetInfo(stateId)
	return info.Alive, info.Alive and info.Form == "Kid"
end

local function liveParticipants(): { Participant }
	local include = if overrides ~= nil then overrides.IncludeCombatant else nil
	local list: { Participant } = {}
	for _, combatant in CharacterService:GetCombatants() do
		local id = combatant.Id
		local teamId = TeamService:GetTeam(id)
		if table.find(TEAM_IDS, teamId) ~= nil and (include == nil or include(id)) then
			local alive, canCarry = stateAllows(CharacterService:GetState(id))
			table.insert(list, {
				Id = id,
				TeamId = teamId,
				-- F (Chat 24B): the validated position, nil (touches nothing) while it is not trusted.
				Position = MovementValidationService:GetTrustedPosition(id),
				Alive = alive,
				CanCarry = canCarry,
			})
		end
	end
	return list
end

local function environment(): Environment
	local current: { [string]: any } = overrides or {}
	return {
		GetParticipants = current.GetParticipants or liveParticipants,
		IsLive = current.IsLive or isLivePhase,
		Now = current.Now or function(): number
			return Workspace:GetServerTimeNow()
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Geometry helpers
------------------------------------------------------------------------------------------------

local function raycastDown(origin: Vector3, direction: Vector3): Vector3?
	local params = rayParams
	if params == nil then
		return nil
	end
	local hit = Workspace:Raycast(origin, direction, params)
	return if hit ~= nil then hit.Position else nil
end

-- Where a flag dropped at `position` comes to rest, or nil when it is lost (kill volume, no ground).
local function resolveDrop(position: Vector3): Vector3?
	if MapQuery.isInKillVolume(killVolumes, position) then
		return nil
	end
	local rest = FlagSetup.snap(position, raycastDown)
	if rest == nil or MapQuery.isInKillVolume(killVolumes, rest) then
		return nil
	end
	return rest
end

------------------------------------------------------------------------------------------------
-- Replication and visuals
------------------------------------------------------------------------------------------------

local function statePayload(objectiveId: string): { [string]: any }?
	local current = rules
	local flag = if current ~= nil then current:GetFlag(objectiveId) else nil
	if flag == nil then
		return nil
	end
	return {
		Kind = "Flag",
		ModeId = modeId,
		TeamId = flag.TeamId,
		Status = flag.Status,
		Position = flag.Position,
		HomePosition = flag.HomePosition,
		CarrierId = flag.CarrierId,
		DroppedAt = flag.DroppedAt,
		ReturnAt = flag.ReturnAt,
	}
end

local function send(player: Player?, objectiveId: string, state: { [string]: any })
	local payload = { ObjectiveId = objectiveId, Kind = "Flag", State = state }
	local ok, problem = pcall(function()
		if player ~= nil then
			Net.Server.Fire(MESSAGE_UPDATED, player, payload)
		else
			Net.Server.FireAll(MESSAGE_UPDATED, payload)
		end
	end)
	if not ok then
		log:Warn("ObjectiveUpdated failed: %s", tostring(problem))
	end
end

local function publish(objectiveId: string)
	local state = statePayload(objectiveId)
	if state == nil then
		return
	end
	local visual = visuals[objectiveId]
	if visual ~= nil and state.Status ~= "Carried" then
		visual:SetStanding(state.Position)
	end
	send(nil, objectiveId, state)
end

local function followCarriers()
	local current = rules
	if current == nil then
		return
	end
	for _, flag in current:GetFlags() do
		local carrierId = flag.CarrierId
		local visual = visuals[flag.ObjectiveId]
		if flag.Status == "Carried" and carrierId ~= nil and visual ~= nil then
			local root = CharacterService:GetRootPart(carrierId)
			if root ~= nil then
				visual:SetCarried(root.CFrame)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Rules
------------------------------------------------------------------------------------------------

local function handle(events: { ObjectiveEvent })
	local touched: { [string]: boolean } = {}
	for _, event in events do
		touched[event.ObjectiveId] = true
		if event.Kind == FlagRules.Kinds.Taken then
			takenAt[event.ObjectiveId] = environment().Now() -- (audit 2026-11-13, Lows: server_match#48) DROP_REQUEST_COOLDOWN
		end
		if event.Kind == FlagRules.Kinds.Captured then
			log:Info("flag %s captured by combatant %s for team %s", event.ObjectiveId, tostring(event.CombatantId), tostring(event.TeamId))
		else
			log:Debug("flag %s %s (combatant %s)", event.ObjectiveId, event.Kind, tostring(event.CombatantId))
		end
		ObjectiveService.ObjectiveEvent:Fire(table.clone(event))
	end
	for objectiveId in touched do
		publish(objectiveId)
	end
end

local function evaluate()
	local current = rules
	if current == nil then
		return
	end
	local env = environment()
	if not env.IsLive() then
		return
	end
	local now = env.Now()
	-- F (Chat 24B): a carrier whose movement failed validation (teleport, speed, flight) drops the flag
	-- where it was last trusted, so it cannot carry it home once the distrust window is over.
	-- (2026-10-12, live fix: lag stalls) only when lag does not explain it (ShouldDropCarried): a stall catch-up or one
	-- Medium speed report only distrusts the carrier (no capture meanwhile, GetTrustedPosition is nil); it keeps the flag.
	for _, flag in current:GetFlags() do
		local carrierId = flag.CarrierId
		if flag.Status == "Carried" and carrierId ~= nil and MovementValidationService:ShouldDropCarried(carrierId) then
			handle(current:Drop(carrierId, nil, now, DROP_UNVERIFIED, resolveDrop))
		end
	end
	-- Only the match roster (MatchService's filter) may take, return or capture flags.
	handle(current:Step(now, Participants.filter(env.GetParticipants(), participantFilter), resolveDrop))
end

local function onHeartbeat(dt: number)
	if rules == nil then
		return
	end
	accumulator += dt
	local interval = 1 / FlagConfig.TickRate
	if accumulator >= interval then
		accumulator = math.min(accumulator - interval, interval)
		local ok, problem = pcall(function(): any
			evaluate()
			return nil
		end)
		if not ok then
			log:Error("flag rules tick failed: %s", tostring(problem))
		end
	end
	followCarriers()
end

local function report(player: Player, severity: "Info" | "Low" | "Medium" | "High", detail: string)
	local ok, problem = pcall(function()
		SecurityService:ReportViolation(player, "Objective.Action", severity, detail)
	end)
	if not ok then
		log:Warn("ReportViolation failed: %s", tostring(problem))
	end
end

local function onActionRequest(player: Player, payload: any)
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant == nil then
		return
	end
	local current = rules
	if current == nil or not environment().IsLive() then
		report(player, "Info", "no live objective")
		return
	end
	if payload.Action ~= ACTION_DROP then
		report(player, "Low", "unknown action " .. tostring(payload.Action))
		return
	end
	if current:GetCarried(combatant.Id) ~= payload.ObjectiveId then
		report(player, "Low", "not carrying " .. tostring(payload.ObjectiveId))
		return
	end
	-- (audit 2026-11-13, Lows: server_match#48) not within DROP_REQUEST_COOLDOWN of the pickup (Info: a quick press is no cheat)
	local sinceTaken = environment().Now() - (takenAt[payload.ObjectiveId] or -math.huge)
	if sinceTaken < DROP_REQUEST_COOLDOWN then
		report(player, "Info", string.format("drop request %.2f s after the pickup", sinceTaken))
		return
	end
	ObjectiveService:DropFlag(combatant.Id, FlagRules.DropReasons.Request)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

--[[
	Builds the objectives of `modeId` on `map` (MatchService, Loading). Modes without objectives
	get none. Replaces anything set up before.
]]
function ObjectiveService:Setup(map: Model, setupModeId: string)
	if typeof(map) ~= "Instance" or not map:IsA("Model") then
		error("ObjectiveService:Setup: map must be a Model", 2)
	end
	if type(setupModeId) ~= "string" or setupModeId == "" then
		error("ObjectiveService:Setup: modeId must be a non-empty string", 2)
	end
	self:Clear()
	if setupModeId ~= MODE_CTF then
		log:Debug("mode %s has no objectives", setupModeId)
		return
	end
	modeId = setupModeId
	activeMap = map
	killVolumes = MapQuery.getKillVolumes(map)
	local include: { Instance } = {}
	for _, folderName in { Keys.MapFolders.Geometry, Keys.MapFolders.Spawns } do
		local folder = map:FindFirstChild(folderName)
		if folder ~= nil then
			table.insert(include, folder)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	rayParams = params

	local bases, problems = FlagSetup.find(map, TEAM_IDS :: any, raycastDown)
	for _, problem in problems do
		log:Warn("%s on %s: %s", setupModeId, map.Name, problem)
	end
	local folder = Instance.new("Folder")
	folder.Name = RUNTIME_FOLDER
	folder.Parent = map
	runtimeFolder = folder
	local created = FlagRules.new()
	local sources: { string } = {}
	for _, base in bases do
		created:AddFlag(base.ObjectiveId, base.TeamId, base.Position)
		local ok, color = pcall(function(): Color3
			return TeamService:GetOwnerColor(base.TeamId)
		end)
		visuals[base.ObjectiveId] =
			FlagVisual.new(folder, base.ObjectiveId, base.TeamId, base.Position, if ok then color else Color3.new(1, 1, 1))
		table.insert(sources, string.format("%s team %d %s", base.ObjectiveId, base.TeamId, base.Source))
	end
	rules = created
	accumulator = 0
	for _, base in bases do
		publish(base.ObjectiveId)
	end
	log:Info("%s on %s: %d flag(s) [%s]", setupModeId, map.Name, #bases, table.concat(sources, ", "))
end

-- Removes every objective (MatchService, Resetting). Clients hear Status = "Removed".
function ObjectiveService:Clear()
	local current = rules
	local ids: { string } = {}
	if current ~= nil then
		for _, flag in current:GetFlags() do
			table.insert(ids, flag.ObjectiveId)
		end
	end
	rules = nil
	modeId = nil
	activeMap = nil
	rayParams = nil
	killVolumes = {}
	participantFilter = nil
	table.clear(takenAt) -- (audit 2026-11-13, Lows: server_match#48)
	for _, visual in visuals do
		visual:Destroy()
	end
	table.clear(visuals)
	if runtimeFolder ~= nil then
		runtimeFolder:Destroy()
		runtimeFolder = nil
	end
	for _, id in ids do
		send(nil, id, { Kind = "Flag", Status = "Removed" })
	end
end

-- A copy of one objective's state ({ Kind = "Flag", TeamId, Status, Position, ... }), or nil.
function ObjectiveService:GetObjectiveState(objectiveId: string): { [string]: any }?
	if type(objectiveId) ~= "string" then
		error("ObjectiveService:GetObjectiveState: objectiveId must be a string", 2)
	end
	return statePayload(objectiveId)
end

-- (+) The ids of the current objectives (flags in team order).
function ObjectiveService:GetObjectiveIds(): { string }
	local ids: { string } = {}
	local current = rules
	if current ~= nil then
		for _, flag in current:GetFlags() do
			table.insert(ids, flag.ObjectiveId)
		end
	end
	return ids
end

-- (+) The mode the objectives were set up for, or nil.
function ObjectiveService:GetModeId(): string?
	return modeId
end

-- (+) Makes `combatantId` drop the flag it carries (drop requests, other systems); false if none.
function ObjectiveService:DropFlag(combatantId: CombatantId, reason: string?): boolean
	if type(combatantId) ~= "number" then
		error("ObjectiveService:DropFlag: combatantId must be a CombatantId", 2)
	end
	local current = rules
	if current == nil or current:GetCarried(combatantId) == nil then
		return false
	end
	local events = current:Drop(
		combatantId,
		MovementValidationService:GetTrustedPosition(combatantId), -- F: nil = where it was last carried
		environment().Now(),
		reason or FlagRules.DropReasons.Request,
		resolveDrop
	)
	handle(events)
	return #events > 0
end

--[[
	(+, Chat 09B) Who may interact with the current objectives: MatchService passes its roster
	query right after Setup, so combatants outside the match roster are ignored by the flag rules.
	nil = every combatant on teams 1/2. Setup and Clear drop the filter.
]]
function ObjectiveService:SetParticipantFilter(filter: ((combatantId: CombatantId) -> boolean)?)
	if filter ~= nil and type(filter) ~= "function" then
		error("ObjectiveService:SetParticipantFilter: filter must be a function or nil", 2)
	end
	participantFilter = filter
end

--[[
	(+) Tests only: replace GetParticipants / IsLive / Now, or keep the live participants but only
	those IncludeCombatant(id) accepts (nil restores the live environment).
]]
function ObjectiveService:SetEnvironmentOverrides(newOverrides: { [string]: any }?)
	if newOverrides ~= nil then
		for key, value in newOverrides do
			if key ~= "GetParticipants" and key ~= "IsLive" and key ~= "Now" and key ~= "IncludeCombatant" then
				error("ObjectiveService:SetEnvironmentOverrides: unknown entry " .. tostring(key), 2)
			end
			if type(value) ~= "function" then
				error("ObjectiveService:SetEnvironmentOverrides: " .. tostring(key) .. " must be a function", 2)
			end
		end
	end
	overrides = newOverrides
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function ObjectiveService:Init()
	Net.Server.SetValidator(
		MESSAGE_ACTION,
		Schema.table({
			ObjectiveId = Schema.string({ maxLength = 64, minLength = 1 }),
			Action = Schema.string({ maxLength = 32, minLength = 1 }),
		})
	)
	Net.Server.On(MESSAGE_ACTION, onActionRequest)
	MapService.MapUnloading:Connect(function(_mapId: string, map: Model)
		if map == activeMap then
			self:Clear()
		end
	end)
end

function ObjectiveService:Start()
	RunService.Heartbeat:Connect(PerfProbe.Wrap("ObjectiveService", onHeartbeat))
	Players.PlayerAdded:Connect(function(player: Player)
		local current = rules
		if current == nil then
			return
		end
		for _, flag in current:GetFlags() do
			local state = statePayload(flag.ObjectiveId)
			if state ~= nil then
				send(player, flag.ObjectiveId, state)
			end
		end
	end)
end

return ObjectiveService
