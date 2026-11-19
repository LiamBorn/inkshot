--!strict
-- audit-gameplay MODULAR rollback (tools/make_rollback_modular.py; CHANGES.md "Modular"). Run it BEFORE rollback.lua.
-- Paste into execute_luau (Edit). All or none: refuses unless every script is at its recorded after-checksum.
-- Each edit is undone by swapping its hunks back (new -> old), newest first; every step checks its checksums.
-- The Modular specs pin these edits: with REMOVE_SPECS = true they are removed too (they would fail).
local REMOVE_SPECS = true
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function tabs(block: string, raw: boolean): string
	if raw then
		return (string.gsub(block, "<T>", "\t"))
	end
	local lines = {}
	for _, line in string.split(block, "\n") do
		local stripped = string.gsub(line, "^ +", "")
		local spaces = #line - #stripped
		table.insert(lines, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
	end
	return table.concat(lines, "\n")
end
local function resolve(p: string): Instance?
	local segs = string.split(p, ".")
	local cur: Instance = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local FINAL: { [string]: number } = {
	["ReplicatedStorage.Shared.Paint.TurfGrid"] = 2104634810,
	["ReplicatedStorage.Shared.Maps.BaseFields"] = 3010845355,
	["ReplicatedStorage.Shared.Movement.JumpPads"] = 643799184,
	["ReplicatedStorage.Shared.Maps.MapConventions"] = 918045571,
	["ReplicatedStorage.Shared.Admin.AdminProtocol"] = 2034151831,
	["ReplicatedStorage.Shared.Movement.SquidForm"] = 1361859713,
	["ReplicatedStorage.Shared.Movement.CharacterRig"] = 1959494130,
	["ReplicatedStorage.Shared.UpdateLogModel"] = 2541329439,
	["ReplicatedStorage.Shared.Modes.MatchPhases"] = 533048212,
	["ReplicatedStorage.Shared.Config.ConsumableConfig"] = 3407865081,
	["ReplicatedStorage.Shared.Quests.QuestDraw"] = 2959293725,
	["ReplicatedStorage.Shared.Missions.MissionsTrack"] = 1653747632,
	["ReplicatedStorage.Shared.Weapons.Archetypes.Common.AutoFire"] = 3121936074,
	["ReplicatedStorage.Shared.Weapons.Archetypes.Common.Rounds"] = 2956497182,
	["ReplicatedStorage.Shared.Weapons.Archetypes.Shooter"] = 1777488853,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController"] = 2077505415,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.BombVisuals"] = 2507354101,
	["StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer.SplatGenerator"] = 1173344062,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView"] = 3247639568,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView"] = 1752809827,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView.MarkerFx"] = 928516847,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController"] = 358130783,
	["ReplicatedStorage.Shared.Types.Keys"] = 2950668167,
}
for path, want in FINAL do
	local inst = resolve(path)
	if inst == nil then
		return "REFUSED: missing " .. path
	end
	local live = sum((inst :: any).Source)
	if live ~= want then
		return string.format("REFUSED: %s is %d, not the audit's %d (changed since): nothing rolled back", path, live, want)
	end
end
local EDITS: { any } = {
	{ Name = "Keys", Path = "ReplicatedStorage.Shared.Types.Keys", Raw = false, After = 2950668167, Before = 3014588491, Hunks = {
		{ [==[
        IsAdmin = "IsAdmin", -- boolean: the player's UserId is on the admin list (enables the command bar)
]==], [==[
        IsAdmin = "IsAdmin", -- boolean: the player's UserId is on the admin list (enables the command bar)
        CanPickR15 = "CanPickR15", -- boolean: may pick R15 in Settings (AvatarService sets it; the list is server-only) (audit 2026-11-12, shared#47)
]==] },
	} },
	{ Name = "MapController", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController", Raw = false, After = 358130783, Before = 4090128864, Hunks = {
		{ [==[
local function minimapOnScreen(root: GuiObject): boolean
    local node: Instance? = root
    while node ~= nil do
        if node:IsA("LayerCollector") then
            return node.Enabled
        end
        if node:IsA("GuiObject") and not node.Visible then
            return false
        end
        node = node.Parent
    end
    return false
end]==], [==[
local minimapOnScreen = require(script.MapUi).onScreen -- (audit 2026-11-12, Modular) one copy, shared with MinimapView]==] },
	} },
	{ Name = "MarkerFx", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView.MarkerFx", Raw = false, After = 928516847, Before = 2453345882, Hunks = {
		{ [==[
local function new(className: string, props: { [string]: any }): any
    local instance = Instance.new(className)
    local parent = props.Parent
    for key, value in props do
        if key ~= "Parent" then
            (instance :: any)[key] = value
        end
    end
    if parent ~= nil then
        instance.Parent = parent
    end
    return instance
end]==], [==[
local new = require(script.Parent.Parent.MapUi).new -- (audit 2026-11-12, Modular) the map views share one copy]==] },
	} },
	{ Name = "MinimapView", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView", Raw = false, After = 1752809827, Before = 1804740130, Hunks = {
		{ [==[
local function new(className: string, props: { [string]: any }): any
    local instance = Instance.new(className)
    local parent = props.Parent
    for key, value in props do
        if key ~= "Parent" then
            (instance :: any)[key] = value
        end
    end
    if parent ~= nil then
        instance.Parent = parent
    end
    return instance
end]==], [==[
local MapUi = require(script.Parent.MapUi)
local new = MapUi.new -- (audit 2026-11-12, Modular) the map views share one copy
local MapUiOnScreen = MapUi.onScreen]==] },
		{ [==[
    local function onScreen(): boolean
        local node: Instance? = root
        while node ~= nil do
            if node:IsA("LayerCollector") then
                return node.Enabled
            end
            if node:IsA("GuiObject") and not node.Visible then
                return false
            end
            node = node.Parent
        end
        return false
    end]==], [==[
    local function onScreen(): boolean
        return MapUiOnScreen(root) -- (audit 2026-11-12, Modular) MapController.MapUi.onScreen
    end]==] },
	} },
	{ Name = "MapView", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView", Raw = false, After = 3247639568, Before = 2127385703, Hunks = {
		{ [==[
local function new(className: string, props: { [string]: any }): any
    local instance = Instance.new(className)
    local parent = props.Parent
    for key, value in props do
        if key ~= "Parent" then
            (instance :: any)[key] = value
        end
    end
    if parent ~= nil then
        instance.Parent = parent
    end
    return instance
end]==], [==[
local new = require(script.Parent.MapUi).new -- (audit 2026-11-12, Modular) the map views share one copy]==] },
	} },
	{ Name = "SplatGenerator", Path = "StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer.SplatGenerator", Raw = false, After = 1173344062, Before = 1593318273, Hunks = {
		{ [==[
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)
]==], [==[
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)

-- (audit 2026-11-12, client_gameplay#65) a smeared blob reaches 1 + BEHIND * stretch behind its centre: the grid's rule
local BEHIND = PaintConfig.SmearBehindFactor
]==] },
		{ [==[
    local delta = along * ((if along > 0 then 1 + sa else 1 + 0.25 * sa) - 1)]==], [==[
    local delta = along * ((if along > 0 then 1 + sa else 1 + BEHIND * sa) - 1)]==] },
		{ [==[
        local s = if side > 0 then 1 + params.Stretch else 1 + 0.25 * params.Stretch]==], [==[
        local s = if side > 0 then 1 + params.Stretch else 1 + BEHIND * params.Stretch]==] },
		{ [==[
        InvBehind = 1 / (1 + 0.25 * params.Stretch),]==], [==[
        InvBehind = 1 / (1 + BEHIND * params.Stretch),]==] },
	} },
	{ Name = "BombVisuals", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.BombVisuals", Raw = false, After = 2507354101, Before = 2995628465, Hunks = {
		{ [==[
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
]==], [==[
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
		{ [==[
    local folder = ReplicatedStorage:FindFirstChild("Combatants")]==], [==[
    local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder) -- (audit 2026-11-12, client_gameplay#62)]==] },
	} },
	{ Name = "MovementController", Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController", Raw = false, After = 2077505415, Before = 149067462, Hunks = {
		{ [==[
export type Form = "Kid" | "Squid"
export type CameraProfile = "Kid" | "Squid" | "Submerged"]==], [==[
export type Form = SquidForm.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
export type CameraProfile = "Kid" | "Squid" | "Submerged"]==] },
	} },
	{ Name = "Shooter", Path = "ReplicatedStorage.Shared.Weapons.Archetypes.Shooter", Raw = false, After = 1777488853, Before = 2022646233, Hunks = {
		{ [==[
    Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
    to the previous shot — the spacing the server's rate check expects.]==], [==[
    Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
    to the previous shot — the spacing the server's rate check expects. (audit 2026-11-12, shared#25) The loop is
    Common/AutoFire's (it was a copy here) and each round spawns through Common/Rounds.Spawn.]==] },
		{ [==[
local ShooterRules = require(script.Parent.Common.ShooterRules)
]==], [==[
local ShooterRules = require(script.Parent.Common.ShooterRules)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)
]==] },
		{ [==[
type ShooterState = {
    Cooldown: number,
    BloomAfter: number, -- bloom right after the last shot
    LastShotTime: number?, -- ClientTime of the last shot
    BurstCount: number, -- the last shot's place in its burst (0 = none / cut)
    Spacing: number, -- spacing owed after the last shot (ShooterRules.SpacingAfter)
}

local MAX_SHOTS_PER_FRAME = WeaponData.Framework.MaxShotsPerFrame
]==], [==[
type ShooterState = {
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
		{ [==[
local function reset(weapon: Weapon)
    local state = stateOf(weapon)
    state.Cooldown = 0
    state.BloomAfter = 0
    state.LastShotTime = nil
    state.BurstCount = 0
    state.Spacing = weapon.Definition.FireInterval
end]==], [==[
local function reset(weapon: Weapon)
    local state = stateOf(weapon)
    AutoFire.Reset(state :: any, weapon.Definition.FireInterval)
    state.BloomAfter = 0
    state.BurstCount = 0
    state.Out = nil
    state.StepShots = 0
end]==] },
		{ [==[
        state.BurstCount = 0
        state.Spacing = definition.FireInterval
    end
end]==], [==[
        state.BurstCount = 0
        state.NextInterval = definition.FireInterval
    end
end]==] },
		{ [==[
local function step(weapon: Weapon, dt: number, out: { ShotSpec })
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
end]==], [==[
-- One shot for Common/AutoFire at `shotTime` (the moment the accumulator crossed zero, never closer than the owed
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
		{ [==[
    for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
        renderer:Spawn("Shot", shot.Origin, pellet * projectile.Speed, {
            Params = projectile,
            Radius = projectile.Radius,
            Color = color,
            Predicted = true,
            HitTargets = weapon.Context.GetHitTargets,
            OnImpact = onImpact,
        })
    end]==], [==[
    local extra = { Predicted = true, HitTargets = weapon.Context.GetHitTargets, OnImpact = onImpact }
    for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
        Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
    end]==] },
		{ [==[
    for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
        renderer:Spawn("Shot", shot.Origin, pellet * projectile.Speed, {
            Params = projectile,
            Radius = projectile.Radius,
            Color = color,
            Age = age,
            Predicted = false,
            ImpactSize = if paint then paint.ImpactRadius else nil,
        })
    end]==], [==[
    local extra = { Age = age, Predicted = false, ImpactSize = if paint then paint.ImpactRadius else nil }
    for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
        Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
    end]==] },
	} },
	{ Name = "Rounds", Path = "ReplicatedStorage.Shared.Weapons.Archetypes.Common.Rounds", Raw = false, After = 2956497182, Before = 1392574988, Hunks = {
		{ [==[
    Rounds — client visuals for ballistic rounds shared by the Chat 12 archetypes (the Shooter keeps
    its own identical renderer). Local predictions fly along the direction the server will resolve]==], [==[
    Rounds — client visuals for ballistic rounds shared by the Chat 12 archetypes and (audit 2026-11-12, shared#25)
    the Shooter's pellets (Rounds.Spawn). Local predictions fly along the direction the server will resolve]==] },
	} },
	{ Name = "AutoFire", Path = "ReplicatedStorage.Shared.Weapons.Archetypes.Common.AutoFire", Raw = false, After = 3121936074, Before = 39175369, Hunks = {
		{ [==[
    built on the WeaponClient framework (Dualies, Blaster, the Splatling stream). The Shooter archetype
    (Chat 07) keeps its own identical loop.]==], [==[
    built on the WeaponClient framework (Dualies, Blaster, the Splatling stream) and, since the audit (2026-11-12,
    shared#25), the Shooter archetype (it kept its own identical loop until then).]==] },
	} },
	{ Name = "MissionsTrack", Path = "ReplicatedStorage.Shared.Missions.MissionsTrack", Raw = false, After = 1653747632, Before = 577975506, Hunks = {
		{ [==[
local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
]==], [==[
local TitleConfig = require(script.Parent.Parent.Config.TitleConfig)
local Format = require(script.Parent.Parent.Utilities.Format)
]==] },
		{ [==[
local function commas(n: number): string
    local text = tostring(math.floor(n))
    local sign, digits = string.match(text, "^(%-?)(%d+)$")
    if digits == nil then
        return text
    end
    local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
    if string.sub(out, 1, 1) == "," then
        out = string.sub(out, 2)
    end
    return (sign or "") .. out
end]==], [==[
local commas = Format.commas -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/Format]==] },
	} },
	{ Name = "QuestDraw", Path = "ReplicatedStorage.Shared.Quests.QuestDraw", Raw = false, After = 2959293725, Before = 2213383849, Hunks = {
		{ [==[
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig)
]==], [==[
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig)
local Format = require(script.Parent.Parent.Utilities.Format)
]==] },
		{ [==[
local function commas(n: number): string
    local text = tostring(math.floor(n))
    local sign, digits = string.match(text, "^(%-?)(%d+)$")
    if digits == nil then
        return text
    end
    local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
    if string.sub(out, 1, 1) == "," then
        out = string.sub(out, 2)
    end
    return (sign or "") .. out
end]==], [==[
local commas = Format.commas -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/Format]==] },
	} },
	{ Name = "ConsumableConfig", Path = "ReplicatedStorage.Shared.Config.ConsumableConfig", Raw = false, After = 3407865081, Before = 1600074305, Hunks = {
		{ [==[
    Icon: string, -- the Inventory tile's picture (rbxassetid)
    Desc: string,
}]==], [==[
    Icon: string, -- the Inventory tile's picture (rbxassetid)
    Desc: string,
    Rarity: string, -- (audit 2026-11-12, Modular) the card's rarity (ItemCatalog rarity names): all "Rare" today
}]==] },
		{ [==[
Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, ]==], [==[
Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, Rarity = "Rare", ]==] },
		{ [==[
Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, ]==], [==[
Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, Rarity = "Rare", ]==] },
		{ [==[
Kind = "QuestReroll",                         Order = 3, ]==], [==[
Kind = "QuestReroll",                         Order = 3, Rarity = "Rare", ]==] },
		{ [==[
        Icon = def.Icon,
        Desc = def.Desc,
    })]==], [==[
        Icon = def.Icon,
        Desc = def.Desc,
        Rarity = def.Rarity,
    })]==] },
	} },
	{ Name = "MatchPhases", Path = "ReplicatedStorage.Shared.Modes.MatchPhases", Raw = false, After = 533048212, Before = 487092014, Hunks = {
		{ [==[
local CONTROLS_LOCKED: { [string]: boolean } =
    { Loading = true, Intro = true, Ended = true, Results = true, Resetting = true }
]==], [==[
local CONTROLS_LOCKED: { [string]: boolean } =
    { Loading = true, Intro = true, Ended = true, Results = true, Resetting = true }

-- (audit 2026-11-12, Modular) The match is starting or running: from the map load to the end of play (the server's
-- join / leave / quit rules).
local UNDERWAY: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
]==] },
		{ [==[
function MatchPhases.ControlsLocked(phase: string?): boolean
    return phase ~= nil and CONTROLS_LOCKED[phase] == true
end
]==], [==[
function MatchPhases.ControlsLocked(phase: string?): boolean
    return phase ~= nil and CONTROLS_LOCKED[phase] == true
end

-- (audit 2026-11-12, Modular) Loading, Intro, Playing or FinalPhase.
function MatchPhases.IsUnderway(phase: string?): boolean
    return phase ~= nil and UNDERWAY[phase] == true
end
]==] },
	} },
	{ Name = "UpdateLogModel", Path = "ReplicatedStorage.Shared.UpdateLogModel", Raw = false, After = 2541329439, Before = 1654937146, Hunks = {
		{ [==[
local MAX_UPDATE = 1000000 -- = SettingsConfig.Fields.LastSeenUpdate.Max]==], [==[
-- (audit 2026-11-12, shared#46) the seen mark's ceiling is SettingsConfig's (it was a copy: 1000000)
local MAX_UPDATE = (require(script.Parent.Config.SettingsConfig) :: any).Fields.LastSeenUpdate.Max :: number]==] },
	} },
	{ Name = "CharacterRig", Path = "ReplicatedStorage.Shared.Movement.CharacterRig", Raw = false, After = 1959494130, Before = 2747800564, Hunks = {
		{ [==[
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==], [==[
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
]==] },
		{ [==[
export type Form = "Kid" | "Squid"
]==], [==[
export type Form = RigContract.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
]==] },
	} },
	{ Name = "SquidForm", Path = "ReplicatedStorage.Shared.Movement.SquidForm", Raw = false, After = 1361859713, Before = 3553022937, Hunks = {
		{ [==[
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
]==], [==[
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
]==] },
		{ [==[
export type Form = "Kid" | "Squid"
]==], [==[
export type Form = RigContract.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
]==] },
	} },
	{ Name = "AdminProtocol", Path = "ReplicatedStorage.Shared.Admin.AdminProtocol", Raw = true, After = 2034151831, Before = 4230015760, Hunks = {
		{ [==[
<T>  * Attributes: the Player attributes, the same strings as Keys.PlayerAttributes (server-written).]==], [==[
<T>  * Attributes: the Player attributes, read from Keys.PlayerAttributes (server-written; audit 2026-11-12, shared#46).]==] },
		{ [==[
local Immutable = require(script.Parent.Parent.Core.Immutable)
]==], [==[
local Immutable = require(script.Parent.Parent.Core.Immutable)
local Keys = require(script.Parent.Parent.Types.Keys)
]==] },
		{ [==[
<T>Attributes = { IsAdmin = "IsAdmin", Fly = "AdminFly", Frozen = "AdminFrozen" },]==], [==[
<T>Attributes = {
<T><T>IsAdmin = Keys.PlayerAttributes.IsAdmin,
<T><T>Fly = Keys.PlayerAttributes.AdminFly,
<T><T>Frozen = Keys.PlayerAttributes.AdminFrozen,
<T>},]==] },
	} },
	{ Name = "MapConventions", Path = "ReplicatedStorage.Shared.Maps.MapConventions", Raw = false, After = 918045571, Before = 3079678231, Hunks = {
		{ [==[
local Immutable = require(script.Parent.Parent.Core.Immutable)
]==], [==[
local Immutable = require(script.Parent.Parent.Core.Immutable)
-- (audit 2026-11-12, shared#29) the paint thresholds below are PaintConfig's (they were copies)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
]==] },
		{ [==[
        WallMaxNormalY = 0.5, -- |ny| below this is a wall (PAINT_API kinds)
        TurfMinNormalY = 0.7, -- default Scoreable threshold (PAINT_API)
        FloorMinNormalY = 0.96, -- PAINT_API Floor kind]==], [==[
        WallMaxNormalY = PaintConfig.SlopeMinNormalY, -- |ny| below this is a wall (PAINT_API kinds; 0.5)
        TurfMinNormalY = PaintConfig.ScoreableMinNormalY, -- default Scoreable threshold (PAINT_API; 0.7)
        FloorMinNormalY = PaintConfig.FloorMinNormalY, -- PAINT_API Floor kind (0.96)]==] },
		{ [==[
        DeadCellProbe = 0.24,]==], [==[
        DeadCellProbe = PaintConfig.DeadCellProbeOffset, -- (0.24)]==] },
	} },
	{ Name = "JumpPads", Path = "ReplicatedStorage.Shared.Movement.JumpPads", Raw = false, After = 643799184, Before = 2525611102, Hunks = {
		{ [==[
local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
]==], [==[
local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
		{ [==[
local ACTIVE_MAP = "ActiveMap" -- Keys.Instances.ActiveMap]==], [==[
local ACTIVE_MAP = Keys.Instances.ActiveMap -- (audit 2026-11-12, shared#29) was a copy of the name]==] },
	} },
	{ Name = "BaseFields", Path = "ReplicatedStorage.Shared.Maps.BaseFields", Raw = false, After = 3010845355, Before = 272630489, Hunks = {
		{ [==[
local BaseFieldConfig = require(script.Parent.Parent.Config.BaseFieldConfig)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
]==], [==[
local BaseFieldConfig = require(script.Parent.Parent.Config.BaseFieldConfig)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)
local Keys = require(script.Parent.Parent.Types.Keys)
local TurfGrid = require(script.Parent.Parent.Paint.TurfGrid)
]==] },
		{ [==[
local ACTIVE_MAP = "ActiveMap" -- Keys.Instances.ActiveMap]==], [==[
local ACTIVE_MAP = Keys.Instances.ActiveMap -- (audit 2026-11-12, shared#29) was a copy of the name]==] },
		{ [==[
function BaseFields.splatReach(spec: SplatLike): number
    local radius = spec.Radius
    local reach: number
    if spec.Shape == "Stripe" then
        local length = spec.Length
        local halfLength = if type(length) == "number" then length * 0.5 else PaintConfig.StripeHalfLength * radius
        local halfWidth = PaintConfig.StripeHalfWidth * radius
        reach = math.sqrt(halfLength * halfLength + halfWidth * halfWidth)
            + (PaintConfig.StripeCorner + PaintConfig.StripeExtentMargin) * radius
    else
        reach = radius * (1 + math.max(0, spec.Stretch or 0)) * PaintConfig.WobbleClip
    end
    reach = math.max(reach, radius) + 0.01
    return math.sqrt(reach * reach + radius * radius) + CLIP_MARGIN
end]==], [==[
function BaseFields.splatReach(spec: SplatLike): number
    local radius = spec.Radius
    -- (audit 2026-11-12, shared#29) the footprint reach is TurfGrid's own formula (it was a copy here)
    local stripe = spec.Shape == "Stripe"
    local length = spec.Length
    local reach = TurfGrid.Reach(
        radius,
        stripe,
        if stripe and type(length) == "number" then length else nil,
        if stripe then 0 else math.max(0, spec.Stretch or 0)
    )
    return math.sqrt(reach * reach + radius * radius) + CLIP_MARGIN
end]==] },
	} },
	{ Name = "TurfGrid", Path = "ReplicatedStorage.Shared.Paint.TurfGrid", Raw = false, After = 2104634810, Before = 2234917296, Hunks = {
		{ [==[
local function prepare(record: SplatRecord): Prepared]==], [==[
--[[
    (audit 2026-11-12, shared#29) How far from its centre a record can claim a cell on a face (the footprint reach):
    the one formula, used by prepare below and by Maps/BaseFields.splatReach. `length` = a Stripe's Length (nil = the
    default), `stretch` = a Round's smear (>= 0; 0 for a Stripe).
]]
function TurfGrid.Reach(radius: number, stripe: boolean, length: number?, stretch: number): number
    local reach
    if stripe then
        local halfLength = if length ~= nil then length * 0.5 else STRIPE_HALF_LENGTH * radius
        local halfWidth = STRIPE_HALF_WIDTH * radius
        reach = sqrt(halfLength * halfLength + halfWidth * halfWidth) + (STRIPE_CORNER + STRIPE_MARGIN) * radius
    else
        reach = radius * (1 + stretch) * WOBBLE_CLIP
    end
    return max(reach, radius) + 0.01
end

local function prepare(record: SplatRecord): Prepared]==] },
		{ [==[
    local reach
    if stripe then
        local halfLength = if length ~= nil then length * 0.5 else STRIPE_HALF_LENGTH * radius
        local halfWidth = STRIPE_HALF_WIDTH * radius
        reach = sqrt(halfLength * halfLength + halfWidth * halfWidth) + (STRIPE_CORNER + STRIPE_MARGIN) * radius
    else
        reach = radius * (1 + stretch) * WOBBLE_CLIP
    end
    reach = max(reach, radius) + 0.01
]==], [==[
    local reach = TurfGrid.Reach(radius, stripe, length, stretch)
]==] },
	} },
}
local done = {}
for _, edit in EDITS do
	local inst = resolve(edit.Path) :: any
	local src = inst.Source
	assert(sum(src) == edit.After, edit.Name .. ": not at its after-checksum")
	local outSrc = src
	for index = #edit.Hunks, 1, -1 do
		local pair = edit.Hunks[index]
		local old, new = tabs(pair[1], edit.Raw), tabs(pair[2], edit.Raw)
		local a, b = string.find(outSrc, new, 1, true)
		assert(a ~= nil and string.find(outSrc, new, b + 1, true) == nil, edit.Name .. ": hunk " .. index .. " not found once")
		outSrc = string.sub(outSrc, 1, a - 1) .. old .. string.sub(outSrc, b + 1)
	end
	assert(sum(outSrc) == edit.Before, edit.Name .. ": result is not its before-checksum")
	assert(loadstring(outSrc) ~= nil, edit.Name .. ": does not compile")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return outSrc
	end)
	table.insert(done, edit.Name .. " -> " .. edit.Before)
end
if REMOVE_SPECS then
	local folder = game.ServerStorage.Tests:FindFirstChild("Audit")
	local gameplay = if folder ~= nil then folder:FindFirstChild("Gameplay") else nil
	for _, name in { "ModularFormat.spec", "ModularOwners.spec" } do
		local spec = if gameplay ~= nil then gameplay:FindFirstChild(name) else nil
		if spec ~= nil then
			spec:Destroy()
			table.insert(done, "removed " .. spec:GetFullName())
		end
	end
end
-- the two new modules (Shared.Utilities.Format, MapController.MapUi) stay: unused once these edits are undone
return "ROLLED BACK\n" .. table.concat(done, "\n")
