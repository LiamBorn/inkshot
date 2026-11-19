--!strict
--[[
	BaseFieldController — the local side of the team base forcefields (2026-10-11, user request: "other team members
	cannot go inside your base through it"). Shared/Maps/BaseFields, Shared/Config/BaseFieldConfig.

	The field panels are non-colliding in the map (so the base's own team and the server-driven bots pass them). For
	every panel of ANOTHER team than the local player's, this client puts an invisible, colliding copy of its box in
	Workspace.BaseFieldColliders (client-only parts, never replicated): the local character, which this client
	simulates, is stopped by it walking, swimming, wall swimming or jumping, and its ground / wall probes, the camera
	and the visual rounds see it as dry wall. Own-team panels stay passable. Free-for-all (TeamId 0) and
	BaseFieldConfig.Client.LocalCollision = false build no collider; panels with BlocksMovement = false only stop shots.
	The map's own parts are never changed: the paint grid (SurfaceMapping treats colliding map parts as solids) and the
	minimap (TurfRaster) stay identical to the server's. The server still decides: MovementValidator pulls an enemy back
	out of a zone. Shots need nothing here: Shared/Weapons/WorldQuery stops every visual round at a panel.

	Re-applied every ApplyInterval seconds (late-replicated panels, a new map) and whenever the team changes.
	DevBridge (Studio, BindableFunction child): Invoke("State") -> { Team, Panels, Zones, Colliders, InEnemyZone, ZoneTeam }.
	Owner: base forcefields helper (2026-10-11; reference/base_forcefields/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local CharacterController = require(script.Parent.CharacterController)

local APPLY_INTERVAL = 0.5

local BaseFieldController = {
	Name = "BaseFieldController",
	Dependencies = { "CharacterController" },
}

local FOLDER_NAME = "BaseFieldColliders"

-- The local collider of each enemy panel (panel part -> its client-only copy).
local colliders: { [BasePart]: BasePart } = {}
local folder: Folder? = nil
local lastTeam = -1
local accumulator = 0

local function localTeam(): number
	local value = CharacterController:GetRecordAttribute(Keys.CombatantAttributes.TeamId)
	return if type(value) == "number" then value else 0
end

local function colliderFolder(): Folder
	local existing = folder
	if existing ~= nil and existing.Parent == Workspace then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Archivable = false
	created.Parent = Workspace
	folder = created
	return created
end

local function newCollider(panel: BasePart): BasePart
	local part = Instance.new("Part")
	part.Name = "BaseFieldCollider"
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Archivable = false
	part.Size = panel.Size
	part.CFrame = panel.CFrame
	part.Parent = colliderFolder()
	return part
end

--[[
	A collider for every live panel of another team than `team` that blocks movement; the colliders of every other
	panel are removed.
]]
function BaseFieldController.Apply(team: number?)
	local myTeam = team or localTeam()
	lastTeam = myTeam
	local wanted: { [BasePart]: boolean } = {}
	if BaseFieldConfig.Enabled and BaseFieldConfig.Client.LocalCollision then
		for _, panel in BaseFields.Active().Panels do
			local part = panel.Part
			if part ~= nil and part.Parent ~= nil and panel.BlocksMovement and BaseFields.isEnemy(panel.TeamId, myTeam) then
				wanted[part] = true
			end
		end
	end
	for panel, collider in colliders do
		if not wanted[panel] or collider.Parent == nil then
			colliders[panel] = nil
			collider:Destroy()
		end
	end
	for panel in wanted do
		local collider = colliders[panel]
		if collider == nil then
			colliders[panel] = newCollider(panel)
		elseif collider.CFrame ~= panel.CFrame or collider.Size ~= panel.Size then
			collider.Size = panel.Size
			collider.CFrame = panel.CFrame
		end
	end
end

function BaseFieldController.Inspect(): { [string]: any }
	local count = 0
	for _, collider in colliders do
		if collider.Parent ~= nil then
			count += 1
		end
	end
	local fields = BaseFields.Active()
	local root = CharacterController:GetRootPart()
	return {
		Team = lastTeam,
		Panels = #fields.Panels,
		Zones = #fields.Zones,
		Colliders = count,
		InEnemyZone = root ~= nil and BaseFields.IsEnemyZone(localTeam(), root.Position),
		ZoneTeam = if root ~= nil then BaseFields.ZoneTeamAt(root.Position) else 0,
	}
end

function BaseFieldController:Init() end

function BaseFieldController:Start()
	CharacterController.RecordAttributeChanged:Connect(function(name: string)
		if name == Keys.CombatantAttributes.TeamId then
			BaseFieldController.Apply()
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < APPLY_INTERVAL then
			return
		end
		accumulator = 0
		BaseFieldController.Apply()
	end)
	BaseFieldController.Apply()
	if RunService:IsStudio() then
		local bridge = Instance.new("BindableFunction")
		bridge.Name = Keys.Instances.DevBridge
		bridge.Archivable = false
		bridge.OnInvoke = function(command: string?): any
			if command == "Apply" then
				BaseFieldController.Apply()
			end
			return BaseFieldController.Inspect()
		end
		bridge.Parent = script
	end
end

return BaseFieldController
