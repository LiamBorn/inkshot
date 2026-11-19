--!strict
--[[
	Adapter — SuperJumpService's single seam to CharacterService, SpawnService, TeamService,
	ModeService, PaintService, MovementValidationService, WeaponService, the character body, the replicated match
	attributes and the network. SuperJumpModel only sees the Environment built here (specs pass fakes).

	The body during a jump (ARCHITECTURE §9: scripted motion is server-computed and applied
	kinematically with control locked):
	  * BeginScripted takes network ownership of a player's root (bots are server-owned already). The
	    client driver is passive in the Locked states (handoffs/03), so nothing fights the server.
	  * Pose writes the root CFrame (feet + CharacterRig.GetFeetOffset(), facing yaw) and velocity every
	    server frame; the root stays unanchored so every client interpolates the replicated flight.
	    During the flight the root does not collide (INKWAVE: no collision in flight).
	  * EndScripted restores the collision, places the body (landing) and gives a player's root back
	    to its client.
	Landing probes ignore characters by casting with the character body collision group and respect
	CanCollide (markers, bounds and decor are ignored).
	(2026-10-11, base forcefields) IsFenced: the landing feet (+ the root height) inside a base zone of another team
	than the jumper's (Shared/Maps/BaseFields; BaseFieldConfig.SuperJump.Enabled).
	Owner: Chat 13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local LateJoinReplay = require(ReplicatedStorage.Shared.Networking.LateJoinReplay)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local SuperJumpMath = require(script.Parent.SuperJumpMath)
local SuperJumpModel = require(script.Parent.SuperJumpModel)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Environment = SuperJumpModel.Environment

export type Services = {
	CharacterService: any,
	SpawnService: any,
	TeamService: any,
	ModeService: any,
	PaintService: any,
	MovementValidationService: any,
	WeaponService: any,
}

export type Options = {
	Logger: Log.Logger?,
	MatchRoot: Instance?, -- where the match attributes live (default ReplicatedStorage)
	Now: (() -> number)?,
	-- Chat 25: broadcast Charge / Launch events of jumps in progress (Land / Cancel end them), for
	-- the service to replay to late joiners.
	Replay: LateJoinReplay.LateJoinReplay?,
}

local MESSAGE_EVENT = "SuperJumpEvent"
local TRUST_WARN_EVERY = 30 -- (audit 2026-11-13, Lows: server_match#29) seconds between two "IsTrusted failed" warnings

local Adapter = {}

-- The running match's ModeDefinition, or nil outside a match (same rule as RespawnService).
function Adapter.activeMode(modeService: any, root: Instance): Match.ModeDefinition?
	local phase = root:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if type(phase) ~= "string" or not MatchPhases.IsInMatch(phase) then
		return nil
	end
	local modeId = root:GetAttribute(Keys.MatchAttributes.ModeId)
	if type(modeId) ~= "string" then
		return nil
	end
	local definition = modeService:Get(modeId)
	return if type(definition) == "table" then definition else nil
end

-- RespawnRules.SuperJumpOnRespawn of a mode definition (false outside a match).
function Adapter.allowsRespawnPlans(definition: Match.ModeDefinition?): boolean
	local rules = if definition ~= nil then (definition :: any).RespawnRules else nil
	return type(rules) == "table" and rules.SuperJumpOnRespawn == true
end

-- True when a sphere overlaps an oriented box (exact for blocks, conservative for other shapes).
function Adapter.sphereTouchesBox(center: Vector3, radius: number, boxCFrame: CFrame, boxSize: Vector3): boolean
	local localPoint = boxCFrame:PointToObjectSpace(center)
	local half = boxSize / 2
	local closest = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	return (localPoint - closest).Magnitude < radius
end

local function bodyGroup(): string?
	local ok, registered = pcall(function()
		return game:GetService("PhysicsService"):IsCollisionGroupRegistered(Keys.CollisionGroups.CharacterBody)
	end)
	return if ok and registered then Keys.CollisionGroups.CharacterBody else nil
end

function Adapter.live(services: Services, options: Options?): Environment
	local opts: Options = options or {}
	local log = opts.Logger or Log.new("SuperJumpService")
	local root: Instance = opts.MatchRoot or ReplicatedStorage
	local characters = services.CharacterService
	local spawns = services.SpawnService
	local teams = services.TeamService
	local modes = services.ModeService
	local paint = services.PaintService
	local movement = services.MovementValidationService
	local weapons = services.WeaponService
	local feetOffset = CharacterRig.GetFeetOffset()
	local lift = Vector3.new(0, feetOffset, 0)
	local savedCollide: { [CombatantId]: boolean } = {}
	local lastTrustWarn = -math.huge -- (audit 2026-11-13, Lows: server_match#29) os.clock() of the last IsTrusted warning

	local function rootOf(id: CombatantId): BasePart?
		local part = characters:GetRootPart(id)
		if part ~= nil and part.Parent ~= nil then
			return part
		end
		return nil
	end

	local function rayParams(): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {}
		params.RespectCanCollide = true
		local group = bodyGroup()
		if group ~= nil then
			params.CollisionGroup = group -- character roots and visual parts never collide with it
		end
		return params
	end

	local function overlapParams(): OverlapParams
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {}
		params.RespectCanCollide = true
		local group = bodyGroup()
		if group ~= nil then
			params.CollisionGroup = group
		end
		return params
	end

	local function pose(part: BasePart, feet: Vector3, velocity: Vector3, yaw: number)
		part.CFrame = CFrame.new(feet + lift) * CFrame.Angles(0, yaw, 0)
		part.AssemblyLinearVelocity = velocity
		part.AssemblyAngularVelocity = Vector3.zero
	end

	local environment: Environment = {
		Now = opts.Now or function(): number
			return Workspace:GetServerTimeNow()
		end,

		GetCombatant = function(id: CombatantId): Combatant?
			return characters:GetCombatant(id)
		end,
		GetCombatants = function(): { Combatant }
			return characters:GetCombatants()
		end,
		GetState = function(id: CombatantId): number
			return characters:GetState(id)
		end,
		SetState = function(id: CombatantId, state: number, reason: string): boolean
			return characters:SetState(id, state, reason) == true
		end,
		AddModifier = function(id: CombatantId, name: string, duration: number)
			characters:AddModifier(id, name, duration)
		end,
		RemoveModifier = function(id: CombatantId, name: string)
			characters:RemoveModifier(id, name)
		end,
		GetFeet = function(id: CombatantId): Vector3?
			local part = rootOf(id)
			return if part ~= nil then part.Position - lift else nil
		end,
		GetYaw = function(id: CombatantId): number?
			local part = rootOf(id)
			if part == nil then
				return nil
			end
			local _, yaw, _ = part.CFrame:ToOrientation()
			return yaw
		end,
		AreTeammates = function(a: CombatantId, b: CombatantId): boolean
			local team = teams:GetTeam(a)
			return team ~= 0 and teams:GetTeam(b) == team and not teams:AreHostile(a, b)
		end,
		GetSpawnPoint = function(id: CombatantId): Vector3?
			local team = teams:GetTeam(id)
			local pad: BasePart? = if team ~= 0 then spawns:GetTeamSpawnPad(team) else nil
			if pad == nil then
				pad = spawns:GetSpawnPad(id)
			end
			if pad == nil or pad.Parent == nil then
				return nil
			end
			return MapQuery.getPadTop(pad)
		end,
		ProbeGround = function(origin: Vector3, length: number): SuperJumpMath.GroundHit?
			local result = Workspace:Raycast(origin, Vector3.new(0, -length, 0), rayParams())
			if result == nil then
				return nil
			end
			return { Position = result.Position, Normal = result.Normal }
		end,
		IsSpotClear = function(center: Vector3, radius: number): boolean
			for _, part in Workspace:GetPartBoundsInRadius(center, radius, overlapParams()) do
				if Adapter.sphereTouchesBox(center, radius, part.CFrame, part.Size) then
					return false
				end
			end
			return true
		end,
		IsControlsLocked = function(): boolean
			local phase = root:GetAttribute(Keys.MatchAttributes.MatchPhase)
			return MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil)
		end,
		AllowsRespawnPlans = function(): boolean
			return Adapter.allowsRespawnPlans(Adapter.activeMode(modes, root))
		end,

		BeginScripted = function(id: CombatantId): boolean
			local part = rootOf(id)
			if part == nil then
				return false
			end
			if savedCollide[id] == nil then
				savedCollide[id] = part.CanCollide
			end
			local combatant = characters:GetCombatant(id)
			if combatant ~= nil and combatant.Player ~= nil and not part.Anchored then
				local ok, err = pcall(part.SetNetworkOwner, part, nil)
				if not ok then
					log:Warn("combatant %d: could not take network ownership: %s", id, tostring(err))
				end
			end
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			return true
		end,
		Pose = function(id: CombatantId, feet: Vector3, velocity: Vector3, yaw: number, collide: boolean)
			local part = rootOf(id)
			if part == nil then
				return
			end
			if part.CanCollide ~= collide then
				part.CanCollide = collide
			end
			pose(part, feet, velocity, yaw)
		end,
		EndScripted = function(id: CombatantId, feet: Vector3?, velocity: Vector3, yaw: number?)
			local collide = savedCollide[id]
			savedCollide[id] = nil
			local part = rootOf(id)
			if part == nil then
				return
			end
			part.CanCollide = if collide ~= nil then collide else true
			if feet ~= nil then
				local _, currentYaw, _ = part.CFrame:ToOrientation()
				pose(part, feet, velocity, yaw or currentYaw)
			else
				part.AssemblyLinearVelocity = velocity
				part.AssemblyAngularVelocity = Vector3.zero
			end
			local combatant = characters:GetCombatant(id)
			local player = if combatant ~= nil then combatant.Player else nil
			if player ~= nil and player.Parent ~= nil and not part.Anchored then
				local ok, err = pcall(part.SetNetworkOwner, part, player)
				if not ok then
					log:Warn("combatant %d: could not return network ownership: %s", id, tostring(err))
				end
			end
		end,
		Paint = function(id: CombatantId, center: Vector3, radius: number)
			local ownerId = teams:GetPaintOwnerId(id)
			if type(ownerId) ~= "number" or ownerId <= 0 then
				return
			end
			local ok, err = pcall(function()
				paint:Paint({ OwnerId = ownerId, CombatantId = id, Kind = "System" }, { Position = center, Radius = radius })
			end)
			if not ok then
				log:Warn("landing splat for %d failed: %s", id, tostring(err))
			end
		end,
		ResetWeapon = function(id: CombatantId)
			local ok, err = pcall(weapons.ResetCombatant, weapons, id)
			if not ok then
				log:Debug("ResetCombatant(%d) failed: %s", id, tostring(err))
			end
		end,
		GrantGrace = function(id: CombatantId, seconds: number)
			local ok, err = pcall(movement.GrantGrace, movement, id, seconds)
			if not ok then
				log:Debug("GrantGrace(%d) failed: %s", id, tostring(err))
			end
		end,
		-- (Chat 28, security J1) teammates MovementValidationService distrusts are no landing target
		IsTrusted = function(id: CombatantId): boolean
			local ok, trusted = pcall(movement.IsTrusted, movement, id)
			-- (audit 2026-11-13, Lows: server_match#29) a failing check still counts as trusted (fail open, as before) but is
			-- logged now, at most once per TRUST_WARN_EVERY s (respawn plans ask every frame)
			if not ok and os.clock() - lastTrustWarn >= TRUST_WARN_EVERY then
				lastTrustWarn = os.clock()
				log:Warn("IsTrusted(%d) failed, treated as trusted: %s", id, tostring(trusted))
			end
			return not ok or trusted ~= false
		end,
		-- (audit 2026-11-13, Lows: server_match#29) S2: the movement checks run before the charge (SuperJumpModel), players
		-- only (bots are server-driven), as SpecialService does
		CheckNow = function(id: CombatantId)
			local combatant = characters:GetCombatant(id)
			if combatant == nil or combatant.Player == nil then
				return
			end
			local ok, err = pcall(movement.CheckNow, movement, id)
			if not ok then
				log:Warn("CheckNow(%d) failed: %s", id, tostring(err))
			end
		end,
		-- (2026-10-11, base forcefields) no landing inside another team's base zone
		IsFenced = function(id: CombatantId, feet: Vector3): boolean
			if not BaseFieldConfig.SuperJump.Enabled then
				return false
			end
			local ok, team = pcall(teams.GetTeam, teams, id)
			return ok and type(team) == "number" and BaseFields.IsEnemyZone(team, feet + lift)
		end,
		Emit = function(event: NetTypes.SuperJumpEvent, onlyTo: CombatantId?)
			if onlyTo ~= nil then
				local combatant = characters:GetCombatant(onlyTo)
				local player = if combatant ~= nil then combatant.Player else nil
				if player ~= nil and player.Parent ~= nil then
					Net.Server.Fire(MESSAGE_EVENT, player, event)
				end
				return
			end
			Net.Server.FireAll(MESSAGE_EVENT, event)
			local replay = opts.Replay
			if replay ~= nil then
				if event.Phase == "Charge" then
					replay:Start(event.CombatantId, event)
				elseif event.Phase == "Launch" then
					replay:Add(event.CombatantId, event)
				else
					replay:Finish(event.CombatantId)
				end
			end
		end,
	}
	return environment
end

return Adapter
