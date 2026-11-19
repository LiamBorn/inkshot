-- shared#25 (Low): Shooter kept its own copy of Common/AutoFire's fire loop and of Common/Rounds' round spawn
return "ReplicatedStorage.Shared.Weapons.Archetypes.Shooter", 2022646233, {
{ [==[    Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
    to the previous shot — the spacing the server's rate check expects.]==], [==[    Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
    to the previous shot — the spacing the server's rate check expects. (audit 2026-11-12, shared#25) The loop is
    Common/AutoFire's (it was a copy here) and each round spawns through Common/Rounds.Spawn.]==] },
{ [==[local ShooterRules = require(script.Parent.Common.ShooterRules)
]==], [==[local ShooterRules = require(script.Parent.Common.ShooterRules)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)
]==] },
{ [==[type ShooterState = {
    Cooldown: number,
    BloomAfter: number, -- bloom right after the last shot
    LastShotTime: number?, -- ClientTime of the last shot
    BurstCount: number, -- the last shot's place in its burst (0 = none / cut)
    Spacing: number, -- spacing owed after the last shot (ShooterRules.SpacingAfter)
}

local MAX_SHOTS_PER_FRAME = WeaponData.Framework.MaxShotsPerFrame
]==], [==[type ShooterState = {
    -- Common/AutoFire's State: the accumulator, the last shot's ClientTime and the spacing it owes
    Cooldown: number,
    LastShotTime: number?, -- ClientTime of the last shot
    NextInterval: number, -- spacing owed after the last shot (ShooterRules.SpacingAfter)
    BloomAfter: number, -- bloom right after the last shot
    BurstCount: number, -- the last shot's place in its burst (0 = none / cut)
    Out: { ShotSpec }?, -- this frame's shot list while step runs
    StepShots: number, -- shots fired this frame (a semi-auto shot ends the frame's firing)
    FireOne: ((shotTime: number) -> (AutoFire.Outcome, number?))?, -- this weapon's AutoFire callback (made once)
}
]==] },
{ [==[local function reset(weapon: Weapon)
    local state = stateOf(weapon)
    state.Cooldown = 0
    state.BloomAfter = 0
    state.LastShotTime = nil
    state.BurstCount = 0
    state.Spacing = weapon.Definition.FireInterval
end]==], [==[local function reset(weapon: Weapon)
    local state = stateOf(weapon)
    AutoFire.Reset(state :: any, weapon.Definition.FireInterval)
    state.BloomAfter = 0
    state.BurstCount = 0
    state.Out = nil
    state.StepShots = 0
end]==] },
{ [==[        state.BurstCount = 0
        state.Spacing = definition.FireInterval
    end
end]==], [==[        state.BurstCount = 0
        state.NextInterval = definition.FireInterval
    end
end]==] },
{ [==[local function step(weapon: Weapon, dt: number, out: { ShotSpec })
    local state = stateOf(weapon)
    local definition = weapon.Definition
    local burst = ShooterRules.Burst(definition)
    state.Cooldown -= dt
    -- A started burst finishes on its own (while the weapon stays usable).
    local finishing = burst ~= nil and state.BurstCount > 0 and state.BurstCount < burst.Shots
    local usable = weapon:CanUseWeapon()
    if not usable then
        cutBurst(state, definition)
    end
    local semiAuto = ShooterRules.SemiAuto(definition)
    local triggered = if semiAuto then weapon:HasPendingPress() else weapon:IsTriggerActive()
    if not (triggered or finishing) or not usable then
        if state.Cooldown < 0 then
            state.Cooldown = 0
        end
        return
    end
    weapon:MarkFiring()
    local now = weapon.Context.Now()
    local spreadParams = spreadOf(definition)
    local fired = 0
    while state.Cooldown <= 0 and fired < MAX_SHOTS_PER_FRAME do
        local last = state.LastShotTime
        local shotTime = math.max(now + state.Cooldown, if last ~= nil then last + state.Spacing else -math.huge)
        if shotTime > now then
            break
        end
        local solution = weapon:GetAimSolution()
        if solution == nil then
            break
        end
        if not weapon:TrySpendInk(definition.InkCost) then
            weapon:EmptyClick()
            weapon:ConsumePress()
            state.Cooldown += definition.FireInterval
            cutBurst(state, definition)
            break
        end
        local bloom = bloomAt(weapon, shotTime)
        local cone = Spread.ConeDegrees(spreadParams, weapon:IsGrounded(), bloom) * weapon:GetZoomSpreadScale(shotTime)
        state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
        state.BurstCount = ShooterRules.BurstCount(definition, state.BurstCount, last, shotTime)
        state.Spacing = ShooterRules.SpacingAfter(definition, state.BurstCount)
        state.LastShotTime = shotTime
        table.insert(out, weapon:FireShot(solution, shotTime, cone))
        state.Cooldown += state.Spacing
        fired += 1
        if semiAuto then
            break -- the shot used the press (FireShot); the next one needs a new press
        end
    end
    -- A long hitch never turns into an endless catch-up burst.
    state.Cooldown = math.max(state.Cooldown, -state.Spacing)
end]==], [==[-- One shot for Common/AutoFire at `shotTime` (the moment the accumulator crossed zero, never closer than the owed
-- spacing): "Stop" without an aim (or after a semi-auto shot this frame), "Empty" (and the burst cut) on a dry tank,
-- else the shot into this frame's list and the spacing it owes.
local function fire(weapon: Weapon, shotTime: number): (AutoFire.Outcome, number?)
    local state = stateOf(weapon)
    local definition = weapon.Definition
    if state.StepShots > 0 and ShooterRules.SemiAuto(definition) then
        return "Stop" -- the shot used the press (FireShot); the next one needs a new press
    end
    local solution = weapon:GetAimSolution()
    if solution == nil then
        return "Stop"
    end
    if not weapon:TrySpendInk(definition.InkCost) then
        cutBurst(state, definition)
        return "Empty", definition.FireInterval -- AutoFire clicks, uses up the press and waits one FireInterval
    end
    local last = state.LastShotTime
    local spreadParams = spreadOf(definition)
    local bloom = bloomAt(weapon, shotTime)
    local cone = Spread.ConeDegrees(spreadParams, weapon:IsGrounded(), bloom) * weapon:GetZoomSpreadScale(shotTime)
    state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
    state.BurstCount = ShooterRules.BurstCount(definition, state.BurstCount, last, shotTime)
    local spacing = ShooterRules.SpacingAfter(definition, state.BurstCount)
    state.NextInterval = spacing
    state.LastShotTime = shotTime
    table.insert(state.Out :: { ShotSpec }, weapon:FireShot(solution, shotTime, cone))
    state.StepShots += 1
    return "Shot", spacing
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
    local state = stateOf(weapon)
    local definition = weapon.Definition
    local burst = ShooterRules.Burst(definition)
    -- A started burst finishes on its own (while the weapon stays usable).
    local finishing = burst ~= nil and state.BurstCount > 0 and state.BurstCount < burst.Shots
    local usable = weapon:CanUseWeapon()
    if not usable then
        cutBurst(state, definition)
    end
    local triggered = if ShooterRules.SemiAuto(definition) then weapon:HasPendingPress() else weapon:IsTriggerActive()
    local fireOne = state.FireOne
    if fireOne == nil then
        fireOne = function(shotTime: number): (AutoFire.Outcome, number?)
            return fire(weapon, shotTime)
        end
        state.FireOne = fireOne
    end
    state.Out, state.StepShots = out, 0
    -- AutoFire: cooldown -= dt; inactive clamps it up to 0; at most Framework.MaxShotsPerFrame shots; a long hitch never
    -- turns into an endless catch-up burst
    AutoFire.Step(weapon, state :: any, dt, (triggered or finishing) and usable, fireOne :: any)
    state.Out = nil
end]==] },
{ [==[    for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
        renderer:Spawn("Shot", shot.Origin, pellet * projectile.Speed, {
            Params = projectile,
            Radius = projectile.Radius,
            Color = color,
            Predicted = true,
            HitTargets = weapon.Context.GetHitTargets,
            OnImpact = onImpact,
        })
    end]==], [==[    local extra = { Predicted = true, HitTargets = weapon.Context.GetHitTargets, OnImpact = onImpact }
    for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
        Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
    end]==] },
{ [==[    for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
        renderer:Spawn("Shot", shot.Origin, pellet * projectile.Speed, {
            Params = projectile,
            Radius = projectile.Radius,
            Color = color,
            Age = age,
            Predicted = false,
            ImpactSize = if paint then paint.ImpactRadius else nil,
        })
    end]==], [==[    local extra = { Age = age, Predicted = false, ImpactSize = if paint then paint.ImpactRadius else nil }
    for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
        Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
    end]==] },
}
