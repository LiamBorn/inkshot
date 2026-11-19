--!strict
--[[
	Motion — server-driven (scripted) motion of a character root during a special (ARCHITECTURE §9:
	"special rises are server-computed and applied kinematically with control locked").

	The combatant is in the server-owned `SpecialLocked` state (Locked profile), so the client's
	MovementController (and a bot's driver) goes passive. Begin anchors the root on the server (the
	server now owns its motion; the anchored CFrame replicates to every client), Move sweeps the body
	collider (a ball, PlayerConfig.Body.Radius, centred CharacterRig.GetFeetOffset() above the feet;
	rising moves also sweep the kid capsule's top ball, KidHeight, so the head stops under a ceiling)
	against the world and snaps the feet to the ground under them, End restores the anchoring and the
	network ownership the root had and hands it a velocity. Anchoring (not velocity) is what moves the
	body, so the client driver's grounded hold (Chat 06B InkwaveGroundHold, disabled while passive)
	never fights the leap.

		Motion.Begin(root, player?): Handle
		Motion.Move(handle, displacement): TidalSlamSim.MoveResult   -- also writes the root CFrame
		Motion.End(handle, velocity?)                                  -- idempotent; safe on a destroyed root
		Motion.IsValid(handle): boolean
	World rules: solid geometry only (RespectCanCollide), characters excluded, the character body's
	collision group respected (kids stand on grates).
	Owner: Chat 11.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TidalSlamSim = require(ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim)

export type Handle = {
	Root: BasePart,
	WasAnchored: boolean,
	WasAuto: boolean,
	Owner: Player?,
	Feet: Vector3,
	Rotation: CFrame,
	Params: RaycastParams,
	Released: boolean,
}

local FEET_OFFSET = CharacterRig.GetFeetOffset()
local SKIN = 0.08
local SWEEP_RADIUS = PlayerConfig.Body.Radius - SKIN
local HEAD_LIFT = PlayerConfig.Body.KidHeight - PlayerConfig.Body.Radius -- the kid top ball's centre above the feet
local GROUND_NORMAL_Y = 0.6
local MAX_SLIDES = 3
local BODY_GROUP = Keys.CollisionGroups.CharacterBody

local Motion = {}

local function buildParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local excluded: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(excluded, character)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		table.insert(excluded, bots)
	end
	params.FilterDescendantsInstances = excluded
	local ok, registered = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, BODY_GROUP)
	if ok and registered then
		params.CollisionGroup = BODY_GROUP
	end
	return params
end

-- Yaw-only rotation of a CFrame (the body stays upright).
local function yawOf(cframe: CFrame): CFrame
	local look = cframe.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.lookAt(Vector3.zero, flat.Unit)
end

function Motion.Begin(root: BasePart, _player: Player?): Handle
	local wasAnchored = root.Anchored
	local wasAuto = true
	local owner: Player? = nil
	if not wasAnchored then
		local okAuto, auto = pcall(root.GetNetworkOwnershipAuto, root)
		wasAuto = okAuto and auto == true
		local okOwner, current = pcall(root.GetNetworkOwner, root)
		if okOwner and typeof(current) == "Instance" and current:IsA("Player") then
			owner = current
		end
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	return {
		Root = root,
		WasAnchored = wasAnchored,
		WasAuto = wasAuto,
		Owner = owner,
		Feet = root.Position - Vector3.new(0, FEET_OFFSET, 0),
		Rotation = yawOf(root.CFrame),
		Params = buildParams(),
		Released = false,
	}
end

function Motion.IsValid(handle: Handle): boolean
	return not handle.Released and handle.Root.Parent ~= nil
end

function Motion.Move(handle: Handle, displacement: Vector3): TidalSlamSim.MoveResult
	-- (audit 2026-11-13, Lows: server_match#44) the exclude list is built per cast: player characters sit in the Workspace
	-- itself (no container to exclude; the bots' Workspace.BotCharacters is one), so the list taken at Begin missed a
	-- character spawned since (a respawn during the special) and the sweep counted it as world
	handle.Params = buildParams()
	local center = handle.Feet + Vector3.new(0, FEET_OFFSET, 0)
	local blockedUp = false
	local blockedNormal: Vector3? = nil
	if displacement.Y > 0 then
		-- The head: the kid capsule reaches KidHeight, above the root ball.
		local head = handle.Feet + Vector3.new(0, HEAD_LIFT, 0)
		local ceiling = Workspace:Spherecast(head, SWEEP_RADIUS, Vector3.new(0, displacement.Y, 0), handle.Params)
		if ceiling ~= nil then
			displacement = Vector3.new(displacement.X, math.min(displacement.Y, math.max(0, ceiling.Distance - SKIN)), displacement.Z)
			blockedUp = true
			blockedNormal = ceiling.Normal
		end
	end
	local remaining = displacement
	for _ = 1, MAX_SLIDES do
		local length = remaining.Magnitude
		if length < 1e-6 then
			break
		end
		local hit = Workspace:Spherecast(center, SWEEP_RADIUS, remaining, handle.Params)
		if hit == nil then
			center += remaining
			remaining = Vector3.zero
			break
		end
		local direction = remaining / length
		local travel = math.max(0, hit.Distance - SKIN)
		center += direction * travel
		local normal = hit.Normal
		blockedNormal = normal
		if normal.Y < -0.3 and remaining.Y > 0 then
			blockedUp = true
		end
		local leftover = remaining - direction * travel
		local into = leftover:Dot(normal)
		remaining = if into < 0 then leftover - normal * into else leftover
	end

	-- The ball sits above the feet: probe the legs' length for the ground when not rising.
	local feet = center - Vector3.new(0, FEET_OFFSET, 0)
	local grounded = false
	if displacement.Y <= 0 then
		local probe = Workspace:Raycast(center, Vector3.new(0, -(FEET_OFFSET + 0.05), 0), handle.Params)
		if probe ~= nil and probe.Normal.Y > GROUND_NORMAL_Y then
			feet = Vector3.new(feet.X, probe.Position.Y, feet.Z)
			grounded = true
		end
	end
	handle.Feet = feet
	local root = handle.Root
	if not handle.Released and root.Parent ~= nil then
		root.CFrame = CFrame.new(feet + Vector3.new(0, FEET_OFFSET, 0)) * handle.Rotation
	end
	return {
		Feet = feet,
		Grounded = grounded,
		BlockedUp = blockedUp,
		BlockedNormal = blockedNormal,
	}
end

function Motion.End(handle: Handle, velocity: Vector3?)
	if handle.Released then
		return
	end
	handle.Released = true
	local root = handle.Root
	if root.Parent == nil then
		return
	end
	root.Anchored = handle.WasAnchored
	if handle.WasAnchored then
		return
	end
	root.AssemblyLinearVelocity = velocity or Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	pcall(function()
		if handle.WasAuto then
			root:SetNetworkOwnershipAuto()
		else
			root:SetNetworkOwner(handle.Owner)
		end
	end)
end

return table.freeze(Motion)
