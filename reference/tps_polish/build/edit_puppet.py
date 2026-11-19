"""CharacterVisualController.Puppet: the held gun's recoil strength for the animator, the gun's kick in the hand."""
NAME = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet"


def edit(s):
    s.insert_after("local WALL_STATE = CharacterState.Id.SquidWallSwimming", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil, reference/tps_polish) the body's recoil:
-- nil while that part is off or the section is missing
local RECOIL = (function(): any
    local polish = (CharacterVisualConfig :: any).Polish
    local recoil = if polish ~= nil then polish.Recoil else nil
    return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
''')
    s.insert_before("local function setGunShown(self: Puppet, shown: boolean)", '''
--[[
    (2026-11-11, third-person polish) The kick strength (0..1) of gun `weaponId` for the puppet's animator, which needs
    it for shots that carry none (remote players, bots: "Fire" without data). ONE recoil model for both views: it is
    Shared.Weapons.Recoil's (the first-person polish build: Recoil.get(weaponId), Recoil.shot(profile, nil).Strength)
    when that module exists, looked up softly so this works before it lands; else CharacterVisualConfig.Polish.Recoil's
    Strengths / Default. nil: the part is off or there is no gun (the animator then plays the old kick).
]]
local recoilModel: any = nil
local recoilModelTried = false
local function recoilStrength(weaponId: string?): number?
    local config = RECOIL
    if config == nil or weaponId == nil then
        return nil
    end
    if not recoilModelTried then
        recoilModelTried = true
        local weapons = ReplicatedStorage.Shared:FindFirstChild("Weapons")
        local module = if weapons ~= nil then weapons:FindFirstChild("Recoil") else nil
        if module ~= nil and module:IsA("ModuleScript") then
            local ok, result = pcall(require :: any, module)
            recoilModel = if ok and type(result) == "table" then result else nil
        end
    end
    local model = recoilModel
    if model ~= nil and type(model.get) == "function" and type(model.shot) == "function" then
        local ok, strength = pcall(function(): any
            local profile = model.get(weaponId)
            local shot = if profile ~= nil then model.shot(profile, nil) else nil
            return if type(shot) == "table" then shot.Strength else nil
        end)
        if ok and type(strength) == "number" and strength == strength and strength > 0 then
            return strength
        end
    end
    local known = config.Strengths[weaponId]
    return if type(known) == "number" then known else config.Default
end

-- (2026-11-11, third-person polish) The share of a shot's muzzle rise the gun turns in the hand (the forearm takes the
-- rest: KidPoser), about its grip (the Grip frame: X right, Y up, -Z the barrel), with the sideways jump. nil = none.
local function gunKick(kid: KidPoser.Params): CFrame?
    local config = RECOIL
    local rise = kid.RecoilRise
    if config == nil or rise == nil or (rise == 0 and (kid.RecoilSide or 0) == 0) then
        return nil
    end
    return CFrame.Angles(rise * config.WristShare, kid.RecoilSide or 0, 0)
end

''')
    # the support hand reaches for its point on the kicked gun
    s.replace("local grip = avatar.GripOverride or solved[avatar.RightHand] * avatar.GripOffset",
              "grip *= kid.InspectGun", '''
local grip = avatar.GripOverride or solved[avatar.RightHand] * avatar.GripOffset
local kicked = gunKick(kid) -- (2026-11-11, third-person polish) the free hand stays on the kicked gun
if kicked ~= nil then
    grip *= kicked
end
if shown > 0.001 then
    grip *= kid.InspectGun
''')
    s.replace_line("local grip = avatar.GripOverride or world[avatar.RightHand] * avatar.GripOffset", '''
local grip = avatar.GripOverride or world[avatar.RightHand] * avatar.GripOffset
-- (2026-11-11, third-person polish) a shot turns the gun in the hand (the muzzle rises about the grip)
local gripKick = gunKick(kid)
if gripKick ~= nil then
    grip *= gripKick
end
''')
    s.replace_line("self.WeaponSkin = skin", '''
self.WeaponSkin = skin
-- (2026-11-11, third-person polish) the gun's kick strength, for shots that carry none (remote players, bots)
local animator = self.Animator :: any
if animator ~= nil and animator.SetRecoilStrength ~= nil then
    animator:SetRecoilStrength(recoilStrength(weaponId))
end
''')
