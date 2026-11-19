--!strict
--[[
	Walker — one lobby player's walker on the plate (LobbyPlateService): the rig, where it appears and whether it is
	still on the plate. Pure apart from build(), which only makes instances (unparented).

	The rig is a HumanoidRootPart and an R15 Humanoid standing on its HipHeight (no limbs: nothing to load, nothing
	to animate). The root never collides with anything but the plate (collision group Walker), cannot be hit by rays
	(CanQuery false) and touches nothing. Its owner's client runs its physics (LobbyPlateService sets the network
	owner) and every client draws the player's avatar on it (LobbyController.LobbyWalk).
	Owner: lobby plate (2026-10-12).
]]

local LobbyPlateConfig = require(game:GetService("ReplicatedStorage").Shared.Config.LobbyPlateConfig)

type Config = LobbyPlateConfig.LobbyPlateConfig

local Walker = {}

-- Studs from the root's centre down to the feet (the floor under a standing walker).
function Walker.feetDrop(config: Config): number
	return config.Walker.RootSize.Y / 2 + config.Walker.HipHeight
end

-- The root's CFrame at a spawn spot: `u`, `v` in [0, 1) pick the angle and the (area-even) distance from the centre.
function Walker.spawnFrame(config: Config, u: number, v: number): CFrame
	local angle = u * 2 * math.pi
	local distance = math.sqrt(math.clamp(v, 0, 1)) * config.SpawnRadius
	local position = config.Origin + Vector3.new(math.cos(angle) * distance, Walker.feetDrop(config), math.sin(angle) * distance)
	return CFrame.new(position) * CFrame.Angles(0, config.SpawnFacing, 0)
end

-- Whether a root at `position` is still on (or just above) the plate.
function Walker.inBounds(config: Config, position: Vector3): boolean
	if position ~= position then
		return false -- NaN
	end
	local offset = position - config.Origin
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	local bounds = config.Bounds
	return flat <= config.Radius + bounds.Margin and offset.Y >= -bounds.Below and offset.Y <= bounds.Above
end

export type Info = {
	UserId: number,
	DisplayName: string,
	CombatantId: number?,
}

-- The walker Model (unparented), named by the UserId, standing at `cframe` (a root CFrame).
function Walker.build(config: Config, info: Info, cframe: CFrame): Model
	local model = Instance.new("Model")
	model.Name = tostring(info.UserId)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local attributes = config.Attributes
	model:SetAttribute(attributes.UserId, info.UserId)
	model:SetAttribute(attributes.DisplayName, info.DisplayName)
	if info.CombatantId ~= nil then
		model:SetAttribute(attributes.CombatantId, info.CombatantId)
	end

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = config.Walker.RootSize
	root.CFrame = cframe
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Anchored = false
	root.CollisionGroup = config.CollisionGroups.Walker
	root.Parent = model
	model.PrimaryPart = root

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = config.Walker.HipHeight
	humanoid.WalkSpeed = config.Walker.WalkSpeed
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = config.Walker.JumpHeight
	humanoid.MaxSlopeAngle = config.Walker.MaxSlopeAngle
	humanoid.AutoRotate = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 0
	humanoid.HealthDisplayDistance = 0
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	return model
end

return Walker
