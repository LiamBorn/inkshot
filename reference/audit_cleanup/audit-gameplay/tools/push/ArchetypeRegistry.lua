local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#23 (Low): the server required client prediction code only to ask whether a weapon's archetype exists
return "ReplicatedStorage.Shared.Weapons.ArchetypeRegistry", 980098315, {
{ [==[function ArchetypeRegistry.ForWeapon(weaponId: string): (ArchetypeModule?, WeaponDefinition?)]==], [==[-- (audit 2026-11-12, shared#23) Whether the archetype's module is there, without requiring it (the server only asks
-- this: WeaponService, GunGameMode). A module that fails to load still answers false in Get.
function ArchetypeRegistry.Exists(archetype: string): boolean
    local folder = script.Parent:FindFirstChild("Archetypes")
    local module = if folder ~= nil then folder:FindFirstChild(archetype) else nil
    return module ~= nil and module:IsA("ModuleScript")
end

function ArchetypeRegistry.ForWeapon(weaponId: string): (ArchetypeModule?, WeaponDefinition?)]==] },
}

end)()
return E(path, before, hunks, { Expect = 3618097880 })
