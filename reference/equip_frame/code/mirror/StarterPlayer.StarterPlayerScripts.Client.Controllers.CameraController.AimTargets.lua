--!strict
--[[
	AimTargets — the default target provider for the crosshair, bullet magnetism and aim assist:
	every hostile, living combatant with a character, read from the replicated state only
	(CONTRACTS §4): character models carry Keys.CharacterAttributes.CombatantId, records live in
	ReplicatedStorage.Combatants.<Id> with TeamId / State / Alive attributes.

	Hostility (ARCHITECTURE §7): team 0 (free-for-all) is hostile to everyone, otherwise different
	teams. If either team is unknown the target is skipped (never assist onto a possible teammate).
	Submerged states are Hidden; modifiers (spawn protection) are not replicated, so Protected is
	always false here (see the Chat 02 handoff). (2026-10-11, aim assist rework) CharacterService now replicates spawn
	protection as the record's SpawnProtected attribute: Protected reads it, so the assist never pulls onto an enemy
	that cannot be hit yet.
	Owner: Chat 02 (private helper of CameraController).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AimSolver = require(script.Parent.AimSolver)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Subject = require(script.Parent.Subject)

type AimTarget = AimSolver.AimTarget

local COMBATANT = Keys.CombatantAttributes
local HURTBOX = PlayerConfig.Hurtbox
local ROOT_PART_NAME = "HumanoidRootPart"

local AimTargets = {}

local function findRecord(records: Instance?, id: number): Instance?
	if records == nil then
		return nil
	end
	return records:FindFirstChild(tostring(id))
end

local function isHostile(localTeam: any, team: any): boolean
	if type(localTeam) ~= "number" or type(team) ~= "number" then
		return false
	end
	return localTeam == 0 or team == 0 or localTeam ~= team
end

local function addCharacter(out: { AimTarget }, model: Instance, records: Instance?, localId: any, localTeam: any)
	if not model:IsA("Model") then
		return
	end
	local id = model:GetAttribute(Keys.CharacterAttributes.CombatantId)
	if type(id) ~= "number" or id == localId then
		return
	end
	local record = findRecord(records, id)
	if record == nil or record:GetAttribute(COMBATANT.Alive) == false then
		return
	end
	if not isHostile(localTeam, record:GetAttribute(COMBATANT.TeamId)) then
		return
	end
	local stateId = record:GetAttribute(COMBATANT.State)
	local info = if CharacterState.IsValidId(stateId) then CharacterState.GetInfo(stateId :: number) else nil
	if info ~= nil and not info.Alive and info.Id ~= CharacterState.Id.None then
		return
	end
	local root = model:FindFirstChild(ROOT_PART_NAME) or model.PrimaryPart
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local squid = info ~= nil and info.Form == "Squid"
	table.insert(out, {
		Id = id,
		Feet = Subject.feetPosition(root, nil),
		Height = if squid then HURTBOX.SquidHeight else HURTBOX.KidHeight,
		Radius = HURTBOX.Radius,
		Squid = squid,
		Hidden = info ~= nil and info.Submerged,
		Protected = record:GetAttribute(COMBATANT.SpawnProtected) == true, -- (2026-10-11)
	})
end

-- Appends every current target to `out` (cleared first) and returns it.
function AimTargets.collect(out: { AimTarget }): { AimTarget }
	table.clear(out)
	local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if records == nil then
		return out
	end
	local localPlayer = Players.LocalPlayer
	local localId = if localPlayer ~= nil then localPlayer:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local localRecord = if type(localId) == "number" then findRecord(records, localId) else nil
	local localTeam = if localRecord ~= nil then localRecord:GetAttribute(COMBATANT.TeamId) else nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			addCharacter(out, character, records, localId, localTeam)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		for _, model in bots:GetChildren() do
			addCharacter(out, model, records, localId, localTeam)
		end
	end
	return out
end

return AimTargets
