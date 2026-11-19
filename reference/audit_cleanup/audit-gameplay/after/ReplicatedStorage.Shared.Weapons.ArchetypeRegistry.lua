--!strict
--[[
	ArchetypeRegistry — finds the client archetype module for a weapon.

	An archetype is a ModuleScript named after its Types/Combat.ArchetypeId in Shared/Weapons/Archetypes
	(Shooter.luau today; Chat 12 adds Roller, Charger, Blaster, Dualies, Slosher, Splatling by dropping
	modules there — no registry edit needed). A module returns:

		{
			Archetype: ArchetypeId,
			new: (definition, context: WeaponClient.Context) -> WeaponClient.Weapon,
			RenderRemoteShot: (renderer, definition, shot: Net.ShotFired, color: Color3, age: number,
				remote: RemoteHelpers?) -> (),
			GetRemoteActions: ((shot: Net.ShotFired) -> { string }?)?,   -- optional (Chat 12)
		}

		ArchetypeRegistry.Get(archetype): ArchetypeModule?
		ArchetypeRegistry.ForWeapon(weaponId): (ArchetypeModule?, WeaponDefinition?)
		ArchetypeRegistry.IsImplemented(weaponId): boolean

	Chat 12 additions (additive): `remote` helpers passed by WeaponController to RenderRemoteShot (live
	aim and root of the shooter, for visuals that follow a remote combatant such as the charger's laser
	sight) and `GetRemoteActions` (puppet actions for a remote ShotFired; default { "Fire" }).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local WeaponClient = require(script.Parent.WeaponClient)
local WeaponData = require(script.Parent.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

-- What a remote visual may read about another combatant (WeaponController's AimSnapshots decoder).
export type RemoteHelpers = {
	Now: () -> number,
	GetAim: (combatantId: number) -> (number?, number?), -- latest yaw, pitch (radians, Roblox yaw)
	GetRootPart: (combatantId: number) -> BasePart?,
	PlayCue: ((cue: string, position: Vector3?) -> ())?, -- positional one-shot (blaster boom, slosh landing)
}

export type ArchetypeModule = {
	Archetype: Combat.ArchetypeId,
	new: (definition: WeaponDefinition, context: WeaponClient.Context) -> WeaponClient.Weapon,
	RenderRemoteShot: (
		renderer: WeaponClient.Renderer,
		definition: WeaponDefinition,
		shot: Net.ShotFired,
		color: Color3,
		age: number,
		remote: RemoteHelpers?
	) -> (),
	-- Puppet actions (CharacterVisualController:PlayAction) for a remote ShotFired; nil = { "Fire" }.
	GetRemoteActions: ((shot: Net.ShotFired) -> { string }?)?,
}

local cache: { [string]: ArchetypeModule } = {}
local missing: { [string]: boolean } = {}

local ArchetypeRegistry = {}

function ArchetypeRegistry.Get(archetype: string): ArchetypeModule?
	local cached = cache[archetype]
	if cached ~= nil or missing[archetype] then
		return cached
	end
	local folder = script.Parent:FindFirstChild("Archetypes")
	local module = if folder ~= nil then folder:FindFirstChild(archetype) else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type((result :: any).new) == "function" then
			cache[archetype] = result :: any
			return result :: any
		end
		warn(string.format("[ArchetypeRegistry] archetype module %s failed to load: %s", archetype, tostring(result)))
	end
	missing[archetype] = true
	return nil
end

-- (audit 2026-11-12, shared#23) Whether the archetype's module is there, without requiring it (the server only asks
-- this: WeaponService, GunGameMode). A module that fails to load still answers false in Get.
function ArchetypeRegistry.Exists(archetype: string): boolean
	local folder = script.Parent:FindFirstChild("Archetypes")
	local module = if folder ~= nil then folder:FindFirstChild(archetype) else nil
	return module ~= nil and module:IsA("ModuleScript")
end

function ArchetypeRegistry.ForWeapon(weaponId: string): (ArchetypeModule?, WeaponDefinition?)
	local definition = WeaponData.Get(weaponId)
	if definition == nil then
		return nil, nil
	end
	return ArchetypeRegistry.Get(definition.Archetype), definition
end

function ArchetypeRegistry.IsImplemented(weaponId: string): boolean
	local module = ArchetypeRegistry.ForWeapon(weaponId)
	return module ~= nil
end

return table.freeze(ArchetypeRegistry)
