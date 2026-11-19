local HUNKS = {
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet",
[==[    return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
]==],
[==[    return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
-- (2026-11-12, third-person polish round 3) the firing stance's numbers (Polish.Shoot.GunLift); nil while it is off
local SHOOT = (function(): any
    local polish = (CharacterVisualConfig :: any).Polish
    local shoot = if polish ~= nil then polish.Shoot else nil
    return if shoot ~= nil and shoot.Enabled == true then shoot else nil
end)()
]==] },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet",
[==[local function gunKick(kid: KidPoser.Params): CFrame?
    local config = RECOIL
    local rise = kid.RecoilRise
    if config == nil or rise == nil or (rise == 0 and (kid.RecoilSide or 0) == 0) then
        return nil
    end
    return CFrame.Angles(rise * config.WristShare, kid.RecoilSide or 0, 0)
end]==],
[==[local function gunKick(kid: KidPoser.Params): CFrame?
    local config = RECOIL
    local rise = kid.RecoilRise
    local kicked = config ~= nil and rise ~= nil and (rise ~= 0 or (kid.RecoilSide or 0) ~= 0)
    -- (2026-11-12, round 3; the user: "When the player wants to fire make it so that they can see the weapon of the
    -- gun") the firing stance raises the gun in the hand (Polish.Shoot.GunLift, studs along the grip's up): on R6 the
    -- arm hid all but the muzzle tip from the 3RD PERSON camera. The free hand reaches for the raised gun (placeKid).
    local shoot = SHOOT
    local lift = if shoot ~= nil and type(shoot.GunLift) == "number" then shoot.GunLift * (kid.Brace or 0) else 0
    if not kicked and lift == 0 then
        return nil
    end
    local turn = if kicked then CFrame.Angles((rise :: number) * config.WristShare, kid.RecoilSide or 0, 0) else CFrame.identity
    return if lift ~= 0 then CFrame.new(0, lift, 0) * turn else turn
end]==] },
	{ "ReplicatedStorage.Shared.Config.CharacterVisualConfig",
[==[            LegCounter = 0,
]==],
[==[            LegCounter = 0,
            -- (2026-11-12, round 3; the user on 2026-11-11: "When the player wants to fire make it so that they can see
            -- the weapon of the gun") studs the gun rides up in the hand while the firing stance is up. On R6 the arm
            -- hid all but the muzzle tip from the 3RD PERSON camera. 0 = level with the fist, as before (the switch).
            GunLift = 0.45,
]==] },
}
