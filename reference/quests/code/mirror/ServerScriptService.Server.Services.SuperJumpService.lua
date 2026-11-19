--!strict
--[[
	SuperJumpService — server-authoritative Super Jump (CONTRACTS §6 SuperJumpService; INKWAVE
	53b9aa3 src/game/actor.js:690-761; GAMEPLAY §5 Q3/Q5/Q6).

	  * RequestSuperJump (clients) and SubmitJump (bots) -> SuperJumpModel: validation, the vulnerable
	    SuperJumpCharge (0.75 s, body held by the server, weapon state reset as in INKWAVE), the
	    server-computed arc in SuperJumpTravel
	    (Invulnerable modifier, no collision), the landing (KidAir, landing splat through PaintService,
	    movement-validation grace) and every cancellation rule (death, removed character/combatant,
	    target lost at the end of the charge, controls locked by the match phase, Cancel()).
	  * SuperJumpEvent (every client): Charge (marker at the target), Launch (From/To/StartTime/
	    LandTime), Land, Cancel. Refused requests and dropped respawn plans get a private Cancel.
	  * Respawn plans when the running mode's RespawnRules.SuperJumpOnRespawn is true (INKWAVE HEAD):
	    a splatted player picks a teammate on the map; the jump starts after the respawn.
	  * RequestCancelSuperJump is refused while PlayerConfig.SuperJump.AllowPlayerCancel is false
	    (INKWAVE: no input cancel).
	Rules: ./SuperJumpModel (pure, unit-tested), maths: ./SuperJumpMath, effects: ./Adapter.

	Public API (CONTRACTS §6):
		Landed: Signal<(CombatantId, Vector3)>
		:GetTargets(id) -> { { Kind: "Spawn" | "Combatant", CombatantId: CombatantId?, Position: Vector3 } }
		:SubmitJump(id, request: SuperJumpRequest) -> (boolean, string?)
		:Cancel(id, reason)
	Additive: JumpEvent: Signal<(SuperJumpEvent)> (every network event, for bots/analytics),
		:IsJumping(id), :GetJump(id) -> SessionInfo?, :HasPlan(id), :GetPlanTarget(id).
	Late joiners (Chat 25): the Charge / Launch events of jumps in progress are replayed to a client
	when it sends ClientReady, so its map and world markers show them (Shared/Networking/LateJoinReplay).
	Owner: Chat 13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local LateJoinReplay = require(ReplicatedStorage.Shared.Networking.LateJoinReplay)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local CharacterService = require(script.Parent.CharacterService)
local ModeService = require(script.Parent.ModeService)
local MovementValidationService = require(script.Parent.MovementValidationService)
local PaintService = require(script.Parent.PaintService)
local RespawnService = require(script.Parent.RespawnService)
local SecurityService = require(script.Parent.SecurityService)
local SpawnService = require(script.Parent.SpawnService)
local TeamService = require(script.Parent.TeamService)
local WeaponService = require(script.Parent.WeaponService)

local Adapter = require(script.Adapter)
local SuperJumpModel = require(script.SuperJumpModel)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Signal<T...> = Core.Signal<T...>
type SuperJumpEvent = NetTypes.SuperJumpEvent
type SuperJumpRequest = NetTypes.SuperJumpRequest

local MESSAGE_REQUEST = "RequestSuperJump"
local MESSAGE_CANCEL = "RequestCancelSuperJump"
local MAX_CLIENT_VERSION_LENGTH = 32

local log = Log.new("SuperJumpService")
local replay = LateJoinReplay.new() -- Chat 25: jumps in progress, for late joiners

local validateRequest = Schema.table({
	TargetKind = Schema.string({ oneOf = { "Spawn", "Combatant" } }),
	TargetCombatantId = Schema.optional(Schema.number({ min = 1, integer = true })),
})

local validateCancel = Schema.table({
	ClientVersion = Schema.optional(Schema.string({ maxLength = MAX_CLIENT_VERSION_LENGTH })),
})

local SuperJumpService = {
	Name = "SuperJumpService",
	Dependencies = {
		"CharacterService",
		"SpawnService",
		"TeamService",
		"SecurityService",
		"RespawnService",
		"MovementValidationService",
		"PaintService",
		"ModeService",
		"WeaponService",
	},

	Landed = Signal.new() :: Signal<CombatantId, Vector3>,
	JumpEvent = Signal.new() :: Signal<SuperJumpEvent>, -- additive: mirrors every SuperJumpEvent
}

local model: SuperJumpModel.Model? = nil

local function current(method: string): SuperJumpModel.Model
	local active = model
	if active == nil then
		error("SuperJumpService:" .. method .. " called before Init", 3)
	end
	return active
end

local function checkId(id: any, method: string)
	if type(id) ~= "number" or id ~= id or id % 1 ~= 0 then
		error(string.format("SuperJumpService:%s: combatantId must be an integer (got %s)", method, tostring(id)), 3)
	end
end

local function onRequest(player: Player, payload: any)
	local active = model
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if active == nil or combatant == nil then
		return
	end
	local request: SuperJumpRequest = {
		TargetKind = payload.TargetKind,
		TargetCombatantId = payload.TargetCombatantId,
	}
	local ok, reason = active:Submit(combatant.Id, request)
	if ok then
		return
	end
	-- the requester's map shows the failure (Chat 28: with the reason) and releases its lock
	active:NotifyRefused(combatant.Id, reason)
	if SuperJumpModel.IsSuspicious(reason) then
		SecurityService:ReportViolation(player, "SuperJump.Target", "Low", tostring(reason))
	end
	log:Debug("request from %s refused: %s", player.Name, tostring(reason))
end

local function onCancelRequest(player: Player, _payload: any)
	local active = model
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if active == nil or combatant == nil then
		return
	end
	local ok, reason = active:PlayerCancel(combatant.Id)
	if not ok then
		log:Debug("cancel from %s refused: %s", player.Name, tostring(reason))
	end
end

local function onMatchPhase()
	local active = model
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if active ~= nil and MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		active:CancelAll("ControlsLocked")
	end
end

function SuperJumpService:Init()
	local environment = Adapter.live({
		CharacterService = CharacterService,
		SpawnService = SpawnService,
		TeamService = TeamService,
		ModeService = ModeService,
		PaintService = PaintService,
		MovementValidationService = MovementValidationService,
		WeaponService = WeaponService,
	}, { Logger = log, Replay = replay })
	local built = SuperJumpModel.new(environment, { Landed = self.Landed, JumpEvent = self.JumpEvent })
	model = built

	CharacterService.ClientReady:Connect(function(combatant: Combatant)
		local player = combatant.Player
		if player == nil or replay:Count() == 0 then
			return
		end
		for _, event in replay:Entries(function(key: any): boolean
			return type(key) == "number" and built:IsJumping(key)
		end) do
			Net.Server.Fire("SuperJumpEvent", player, event)
		end
	end)

	CharacterService.StateChanged:Connect(function(combatant: Combatant, newState: number, _oldState: number)
		built:OnStateChanged(combatant.Id, newState)
	end)
	CharacterService.CharacterRemoving:Connect(function(combatant: Combatant, _model: Model)
		built:OnCharacterRemoving(combatant.Id)
	end)
	CharacterService.CombatantRemoving:Connect(function(combatant: Combatant)
		built:OnCombatantRemoving(combatant.Id)
	end)
	RespawnService.Respawned:Connect(function(combatant: Combatant)
		built:OnRespawned(combatant.Id)
	end)
	ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(onMatchPhase)

	Net.Server.SetValidator(MESSAGE_REQUEST, validateRequest)
	Net.Server.On(MESSAGE_REQUEST, onRequest)
	Net.Server.SetValidator(MESSAGE_CANCEL, validateCancel)
	Net.Server.On(MESSAGE_CANCEL, onCancelRequest)
end

function SuperJumpService:Start()
	local active = current("Start")
	RunService.Heartbeat:Connect(PerfProbe.Wrap("SuperJumpService", function()
		local ok, err = pcall(function(): string?
			active:Step()
			return nil
		end)
		if not ok then
			log:Error("step failed: %s", tostring(err))
		end
	end))
end

--------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS §6)
--------------------------------------------------------------------------------------------------

-- Every target `combatantId` could super jump to right now (its spawn pad first, then teammates).
function SuperJumpService:GetTargets(combatantId: CombatantId): { SuperJumpModel.Target }
	checkId(combatantId, "GetTargets")
	return current("GetTargets"):GetTargets(combatantId)
end

--[[
	Starts a Super Jump (remotes AND bots). (true, nil) = the charge started; (true, "Planned") = a
	splatted combatant's respawn plan was stored (mode RespawnRules.SuperJumpOnRespawn); (false, reason)
	otherwise (reasons: SuperJumpModel.Reason).
]]
function SuperJumpService:SubmitJump(combatantId: CombatantId, request: SuperJumpRequest): (boolean, string?)
	checkId(combatantId, "SubmitJump")
	return current("SubmitJump"):Submit(combatantId, request)
end

-- Ends the combatant's jump (a charge returns to control, a flight drops) and drops its plan.
function SuperJumpService:Cancel(combatantId: CombatantId, reason: string)
	checkId(combatantId, "Cancel")
	if type(reason) ~= "string" then
		error("SuperJumpService:Cancel: reason must be a string", 2)
	end
	current("Cancel"):Cancel(combatantId, reason)
end

--------------------------------------------------------------------------------------------------
-- Additive API
--------------------------------------------------------------------------------------------------

function SuperJumpService:IsJumping(combatantId: CombatantId): boolean
	checkId(combatantId, "IsJumping")
	return current("IsJumping"):IsJumping(combatantId)
end

function SuperJumpService:GetJump(combatantId: CombatantId): SuperJumpModel.SessionInfo?
	checkId(combatantId, "GetJump")
	return current("GetJump"):GetSession(combatantId)
end

function SuperJumpService:HasPlan(combatantId: CombatantId): boolean
	checkId(combatantId, "HasPlan")
	return current("HasPlan"):HasPlan(combatantId)
end

function SuperJumpService:GetPlanTarget(combatantId: CombatantId): CombatantId?
	checkId(combatantId, "GetPlanTarget")
	return current("GetPlanTarget"):GetPlanTarget(combatantId)
end

return SuperJumpService
