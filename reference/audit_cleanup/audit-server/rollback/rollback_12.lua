-- audit-server rollback part 12 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part12") or Instance.new("StringValue")
part.Name = "Part12"
part.Archivable = false
part.Value = [======[
return {
{ "ReplicatedStorage.Shared.Config.PlayerConfig", 1124539814, 3477228132, {
	{ [==[⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's squid-state checks (MovementValidationService) moved to the
⇥⇥-- server-only SecurityService.ValidationConfig (Squid).
]==], [==[⇥⇥-- Server validation of squid states (MovementValidationService). Latency tolerant, never trusting.
⇥⇥Validation = {
⇥⇥⇥InkRecentWindow = 0.4, -- friendly ink the server saw under the character this recently still counts
⇥⇥⇥-- Look-ahead (the replicated position trails the client): continuous checks search ahead along
⇥⇥⇥-- the observed motion for InkLookahead seconds at the observed speed; request checks search as
⇥⇥⇥-- far as the fastest locomotion could have gone (along the motion, or the facing when still).
⇥⇥⇥InkLookahead = 0.3,
⇥⇥⇥InkLookaheadSamples = 6,
⇥⇥⇥LookaheadMinSpeed = 1, -- studs/s of observed horizontal motion that gives a direction
⇥⇥⇥InkProbeDepth = 6, -- inked ground this far below the feet counts (deeper: if the fall reaches it in GroundContactTime)
⇥⇥⇥WallReach = 1.5, -- studs added to the wall probe on the server (the replicated position lags)
⇥⇥⇥WallProbeDirections = 8, -- compass directions probed for a wall (plus the body facing)
⇥⇥⇥StateTimeout = 0.75, -- a squid/ink state the server cannot support for this long is demoted
⇥⇥},
]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's movement checks (MovementValidationService) moved to the
⇥⇥-- server-only SecurityService.ValidationConfig (Movement). SpeedWindow stays: Shared/Movement/Slide reads it.
⇥⇥Validation = {
⇥⇥⇥SpeedWindow = 0.5, -- average speed is measured over this window
⇥⇥},
]==], [==[⇥⇥-- Server sanity checks on client-owned movement (MovementValidationService). Reports only.
⇥⇥Validation = {
⇥⇥⇥HistorySeconds = 2.5, -- position samples kept per combatant (2026-10-12: was 1.5; must cover SustainWindow)
⇥⇥⇥SpeedWindow = 0.5, -- average speed is measured over this window
⇥⇥⇥SpeedTolerance = 1.3, -- allowed = cap * tolerance + slack
⇥⇥⇥SpeedSlack = 6, -- studs/s
⇥⇥⇥SpeedStrikes = 2, -- consecutive over-envelope windows before a report
⇥⇥⇥RecentStateWindow = 1.5, -- momentum from faster states stays allowed this long
⇥⇥⇥MaxRiseSpeed = 48, -- studs/s upward (swim jump 37.6, ledge pop, slopes)
⇥⇥⇥TeleportSlack = 16, -- studs added to the per-tick displacement allowance
⇥⇥⇥TeleportHighFactor = 3, -- displacement beyond this many allowances is a High report
⇥⇥⇥-- (2026-10-12, live fix: lag stalls; reference/live_fix_movement) seconds of motion a root that froze while
⇥⇥⇥-- moving (a replication stall) may catch up with at once (was 1: a 1.6 s stall while swimming was pulled
⇥⇥⇥-- back and dropped a carried flag); longer stalls do not grow the allowance further
⇥⇥⇥MaxStall = 3,
⇥⇥⇥TrustedStall = 1, -- the allowance of a root that stood still; a catch-up past it is distrusted (no flag touches)
⇥⇥⇥StallMoveSpeed = 4, -- studs/s (horizontal): a root that froze slower than this stood still (TrustedStall)
⇥⇥⇥DropRepeatWindow = 10, -- seconds: a 2nd Medium speed / rise report within it drops a carried flag
⇥⇥⇥-- (2026-10-12, sustained over-speed) the average horizontal speed over SustainWindow above the window's
⇥⇥⇥-- fastest envelope (at least the run speed) x SustainTolerance is pulled back (Movement.Speed no longer
⇥⇥⇥-- promotes to evidence, so a steady speed hack was only logged)
⇥⇥⇥SustainWindow = 2,
⇥⇥⇥SustainTolerance = 1.3,
⇥⇥⇥RollMaxSpeed = 64, -- dodge roll peak (dualies 56)
⇥⇥⇥HoverTime = 1.5, -- airborne this long without falling HoverMaxDrop is flight
⇥⇥⇥HoverMinHeight = 3, -- studs above the ground before hover time counts
⇥⇥⇥HoverMaxDrop = 1,
⇥⇥⇥GroundedTolerance = 1.2, -- ground within this below the feet counts as grounded
⇥⇥⇥GroundedStateLeniency = 6, -- grounded-state requests are accepted within this height (latency)
⇥⇥⇥RecentGroundedWindow = 0.5, -- ...or when grounded this recently
⇥⇥⇥ProbeLength = 64, -- height-above-ground probe
⇥⇥⇥SpawnGrace = 1.5, -- seconds without checks after a (re)spawn or server teleport
⇥⇥⇥-- Chat 06 (latency fix): a falling character that the server sees this close (in time) to
⇥⇥⇥-- touchdown may already claim a grounded state; the replicated position lags the landing.
⇥⇥⇥GroundContactTime = 0.35,
⇥⇥⇥-- Chat 06: the spawn grace lasts until the server first sees the character grounded (+ tail),
⇥⇥⇥-- at most this long: on a join the replicated character can hang at the spawn height for
⇥⇥⇥-- seconds while the client loads, although the client already landed.
⇥⇥⇥SpawnGraceMax = 8,
⇥⇥⇥SpawnGraceTail = 0.3,
⇥⇥},
]==] },
} },
{ "ReplicatedStorage.Shared.Config.WeaponConfig", 3620812282, 3410578458, {
	{ [==[⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's shot checks moved to the server-only
⇥⇥-- SecurityService.ValidationConfig (Weapon). IntervalTolerance stays: ShooterRules (client prediction) reads it.
⇥⇥Validation = {
⇥⇥⇥IntervalTolerance = 0.015, -- ClientTime spacing may undershoot the fire interval by this (s)
⇥⇥},
]==], [==[⇥⇥-- Server validation tolerances (NetworkConfig holds the transport bounds).
⇥⇥Validation = {
⇥⇥⇥IntervalTolerance = 0.015, -- ClientTime spacing may undershoot the fire interval by this (s)
⇥⇥⇥BurstShots = 3, -- extra shots that may ARRIVE back to back (network bunching)
⇥⇥⇥-- (2026-10-12, live fix: shots) seconds of arrival gap (a network hiccup) the arrival budget may add on top
⇥⇥⇥-- of BurstShots, so every shot queued during it passes (= NetworkConfig.MaxClientTimeSkew: older shots fail
⇥⇥⇥-- ClockSkew anyway); ClientTime spacing still holds the fire rate. Was a fixed 4 intervals (0.26 s Splatling).
⇥⇥⇥BurstSeconds = 1,
⇥⇥⇥MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
⇥⇥⇥InterpolationDelay = 0.05, -- added to the measured latency when rewinding victims (s)
⇥⇥⇥MuzzleSlack = 2, -- studs on top of NetworkConfig.MaxMuzzleOffset
⇥⇥⇥MuzzleHistoryWindow = 0.15, -- extra seconds of the shooter's history searched for the chest
⇥⇥⇥-- (2026-10-12, live fix: shots) the server's copy of a moving player trails its client (jump pads ~89
⇥⇥⇥-- studs/s, falls up to 160, dolphin jumps, ping jitter): an origin too far from every chest in the history is
⇥⇥⇥-- also judged against the newest chest carried along the server-observed velocity (no carry through a wall)
⇥⇥⇥-- for one-way latency + OriginLeadSlack seconds, at most OriginLeadMax, the carry capped at
⇥⇥⇥-- OriginLeadMaxDistance studs. Bots have no lead (their positions are the server's).
⇥⇥⇥OriginLeadSlack = 0.1, -- s on top of the measured one-way latency
⇥⇥⇥OriginLeadMax = 0.35, -- s: the longest carry
⇥⇥⇥OriginLeadMaxDistance = 36, -- studs: the carry never reaches further (160 studs/s for 0.225 s)
⇥⇥⇥OriginLeadVelocitySpan = 0.1, -- s of hit history the carry velocity is measured over
⇥⇥⇥HistoryDuration = 1.0, -- seconds of hitbox history kept per combatant
⇥⇥},
]==] },
} },
{ "ReplicatedStorage.Shared.Config.SubWeaponConfig", 583646947, 1428042823, {
	{ [==[⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's throw checks (RequestThrowBomb) moved to the server-only
⇥⇥-- SecurityService.ValidationConfig (SubWeapon).
]==], [==[⇥⇥-- Server validation of RequestThrowBomb (NetworkConfig holds the transport bounds).
⇥⇥Validation = {
⇥⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
⇥⇥⇥MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
⇥⇥⇥MaxOriginOffset = 6, -- studs between the claimed origin and the server's spawn point (history)
⇥⇥⇥OriginHistoryWindow = 0.15, -- extra seconds of the thrower's history searched
⇥⇥⇥-- (2026-10-12, live fix: shots) a player's throw origin too far from the history is also judged against
⇥⇥⇥-- the newest chest carried along the server-observed velocity (the server's copy trails the client on jump
⇥⇥⇥-- pads, falls, ping) for one-way latency + OriginLeadSlack s, at most OriginLeadMax, at most
⇥⇥⇥-- OriginLeadMaxDistance studs; no carry through a wall, none for bots (WeaponConfig Validation has the same)
⇥⇥⇥OriginLeadSlack = 0.1,
⇥⇥⇥OriginLeadMax = 0.35,
⇥⇥⇥OriginLeadMaxDistance = 36,
⇥⇥⇥OriginLeadVelocitySpan = 0.1,
⇥⇥},
]==] },
	{ [==[⇥-- "Cooldown". The ink cost and the throw spacing (server ValidationConfig.SubWeapon) stay. Rollback: 0 (off).
]==], [==[⇥-- "Cooldown". The ink cost and Validation.MinThrowInterval stay. Rollback: 0 (off).
]==] },
} },
{ "ReplicatedStorage.Shared.Config.MeleeConfig", 1350547659, 2089555961, {
	{ [==[⇥victims are rewound by the shots' view delay at the strike, the attacker's chest is also tried carried forward along
⇥its observed velocity (the shots' origin lead), plus a range and an angle slack (server ValidationConfig.Melee).
⇥Rollback: the module's attribute Enabled = false (the client never swings, the server refuses every request).
]==], [==[⇥victims are rewound by the shots' view delay at the strike, the attacker's chest is also tried carried forward along
⇥its observed velocity (the shots' origin lead), plus Server.RangeSlack studs and Server.AngleSlack degrees.
⇥Rollback: the module's attribute Enabled = false (the client never swings, the server refuses every request).
]==] },
	{ [==[⇥Attribute: string,
⇥Motion: { Strike: number, Hold: number, Recover: number, HoldsTrigger: number },
]==], [==[⇥Attribute: string,
⇥Server: { RangeSlack: number, AngleSlack: number, CooldownSlack: number },
⇥Motion: { Strike: number, Hold: number, Recover: number, HoldsTrigger: number },
]==] },
	{ [==[⇥Attribute = "MeleeAt",
⇥-- the swing (Shared/Characters/MeleeMotion): wind-up = WindUp, then the strike, a hold and the recovery (s)
]==], [==[⇥Attribute = "MeleeAt",
⇥Server = {
⇥⇥RangeSlack = 0.75, -- studs: positions still differ a little after the rewind
⇥⇥AngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old
⇥⇥CooldownSlack = 0.05, -- s: client and server round their clocks differently
⇥},
⇥-- the swing (Shared/Characters/MeleeMotion): wind-up = WindUp, then the strike, a hold and the recovery (s)
]==] },
	{ [==[table.freeze(MeleeConfig.Tags)
table.freeze(MeleeConfig.Motion)
]==], [==[table.freeze(MeleeConfig.Tags)
table.freeze(MeleeConfig.Server)
table.freeze(MeleeConfig.Motion)
]==] },
} },
{ "ReplicatedStorage.Shared.Config.NetworkConfig", 1557888354, 2400211596, {
	{ [==[⇥MaxLagCompensation = 0.3, -- rewind window for hit validation (seconds)
⇥MaxVectorMagnitude = 100000, -- any |Vector3| above this is malformed
]==], [==[⇥MaxLagCompensation = 0.3, -- rewind window for hit validation (seconds)
⇥MaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)
⇥MaxVectorMagnitude = 100000, -- any |Vector3| above this is malformed
]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.FireValidator", 1165027515, 3556186968, {
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = WeaponConfig.Framework.Validation
]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.Archetypes.Common.ServerKit", 659644845, 1242989006, {
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = FRAMEWORK.Validation
]==] },
} },
{ "ServerScriptService.Server.Services.WeaponService.Melee", 2035700380, 2023153279, {
	{ [==[HalfAngle = MeleeConfig.HalfAngle + ValidationConfig.Melee.AngleSlack,]==], [==[HalfAngle = MeleeConfig.HalfAngle + MeleeConfig.Server.AngleSlack,]==] },
	{ [==[Range = MeleeConfig.Range + ValidationConfig.Melee.RangeSlack,]==], [==[Range = MeleeConfig.Range + MeleeConfig.Server.RangeSlack,]==] },
	{ [==[CooldownSlack = ValidationConfig.Melee.CooldownSlack,]==], [==[CooldownSlack = MeleeConfig.Server.CooldownSlack,]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
]==], [==[local VALIDATION = WeaponData.Framework.Validation
]==] },
} },
{ "ServerScriptService.Server.Services.ProjectileService", 865124768, 3109374271, {
	{ [==[function ProjectileService:_SetDamageSink(sink: DamageSink?)
⇥assert(RunService:IsStudio(), "ProjectileService:_SetDamageSink is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function ProjectileService:_SetDamageSink(sink: DamageSink?)
]==] },
	{ [==[local history = HitHistory.new(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon.HistoryDuration) -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local history = HitHistory.new(FRAMEWORK.Validation.HistoryDuration)
]==] },
} },
{ "ServerScriptService.Server.Services.BombService", 2291232961, 2674920433, {
	{ [==[⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it
⇥⇥lastArrival[id] = nil -- (audit 2026-11-13, round 4: shared#16)
]==], [==[⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it
]==] },
	{ [==[⇥cooldownOverride = enforced
end

-- (audit 2026-11-13, round 4: shared#16) Specs only: Validation.MinThrowArrival instead of the config (0 = off; nil restores it).
function BombService:_SetMinThrowArrival(seconds: number?)
⇥assert(RunService:IsStudio(), "BombService:_SetMinThrowArrival is a spec hook (Studio only)")
⇥arrivalOverride = seconds
end
]==], [==[⇥cooldownOverride = enforced
end
]==] },
	{ [==[⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)
⇥lastArrival[combatantId] = time -- (audit 2026-11-13, round 4: shared#16)
]==], [==[⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)
]==] },
	{ [==[⇥⇥return reject(combatantId, "Cooldown")
⇥end
⇥-- (audit 2026-11-13, round 4: shared#16) the spacing above trusts ClientTime, which may sit anywhere in the clock window: a player's
⇥-- throw must also ARRIVE MinThrowArrival s after their last accepted one (bots' times are the server's)
⇥local arrivalGap = if arrivalOverride ~= nil then arrivalOverride else VALIDATION.MinThrowArrival
⇥local lastAt = lastArrival[combatantId]
⇥if player ~= nil and arrivalGap > 0 and lastAt ~= nil and time - lastAt < arrivalGap then
⇥⇥report(player, "Bomb.Rate", "Low", string.format("arrived %.3f s after the last accepted throw", time - lastAt))
⇥⇥return reject(combatantId, "Rate")
⇥end
]==], [==[⇥⇥return reject(combatantId, "Cooldown")
⇥end
]==] },
	{ [==[local cooldownOverride: boolean? = nil
-- (audit 2026-11-13, round 4: shared#16) when each combatant's last accepted throw ARRIVED (server clock), and the spec override of
-- Validation.MinThrowArrival
local lastArrival: { [CombatantId]: number } = {}
local arrivalOverride: number? = nil
]==], [==[local cooldownOverride: boolean? = nil
]==] },
	{ [==[⇥cooldown (Cooldown, no report) -> a player's arrival spacing by the server's clock (Rate, Bomb.Rate Low;
⇥Validation.MinThrowArrival, spec hook :_SetMinThrowArrival; audit 2026-11-13, round 4: shared#16) -> origin vs
⇥the thrower's history (Origin, Bomb.Origin; an origin
]==], [==[⇥cooldown (Cooldown, no report) -> origin vs the thrower's history (Origin, Bomb.Origin; an origin
]==] },
	{ [==[-- (audit 2026-11-13, Lows: server_match#44) Steps a snapshot of the list, and the dead bombs (State.Alive false: the
-- mark) leave after the loop: a listener reached from a step (a blast's damage, an event) can remove bombs
-- (removeWhere), and removing by index inside the loop could then drop the wrong bomb.
local function stepAll(time: number)
⇥for _, bomb in table.clone(active) do
⇥⇥local steps = 0
⇥⇥while bomb.State.Alive and bomb.SimTime + STEP <= time + 1e-9 and steps < FRAMEWORK.MaxStepsPerFrame do
⇥⇥⇥table.clear(stepEvents)
⇥⇥⇥BombSim.Step(bomb.State, bomb.Params, world, STEP, stepEvents)
⇥⇥⇥bomb.SimTime += STEP
⇥⇥⇥steps += 1
⇥⇥⇥local ok, err = pcall(handleEvents, bomb, stepEvents)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Error("bomb %d event handling failed: %s", bomb.Id, tostring(err))
⇥⇥⇥⇥bomb.State.Alive = false
⇥⇥⇥end
⇥⇥end
⇥end
⇥local index = 1
⇥while index <= #active do
⇥⇥if active[index].State.Alive then
⇥⇥⇥index += 1
⇥⇥else
⇥⇥⇥removeAt(index)
⇥⇥end
⇥end
end
]==], [==[local function stepAll(time: number)
⇥local index = 1
⇥while index <= #active do
⇥⇥local bomb = active[index]
⇥⇥local steps = 0
⇥⇥while bomb.State.Alive and bomb.SimTime + STEP <= time + 1e-9 and steps < FRAMEWORK.MaxStepsPerFrame do
⇥⇥⇥table.clear(stepEvents)
⇥⇥⇥BombSim.Step(bomb.State, bomb.Params, world, STEP, stepEvents)
⇥⇥⇥bomb.SimTime += STEP
⇥⇥⇥steps += 1
⇥⇥⇥local ok, err = pcall(handleEvents, bomb, stepEvents)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Error("bomb %d event handling failed: %s", bomb.Id, tostring(err))
⇥⇥⇥⇥bomb.State.Alive = false
⇥⇥⇥end
⇥⇥end
⇥⇥if bomb.State.Alive then
⇥⇥⇥index += 1
⇥⇥else
⇥⇥⇥removeAt(index)
⇥⇥end
⇥end
end
]==] },
	{ [==[function BombService:_SetLatencyOverride(override: ((player: Player) -> number?)?)
⇥assert(RunService:IsStudio(), "BombService:_SetLatencyOverride is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BombService:_SetLatencyOverride(override: ((player: Player) -> number?)?)
]==] },
	{ [==[function BombService:_SetDamageSink(sink: DamageSink?)
⇥assert(RunService:IsStudio(), "BombService:_SetDamageSink is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BombService:_SetDamageSink(sink: DamageSink?)
]==] },
	{ [==[function BombService:_SetGrenadeLockedUntil(combatantId: CombatantId, untilTime: number?)
⇥assert(RunService:IsStudio(), "BombService:_SetGrenadeLockedUntil is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BombService:_SetGrenadeLockedUntil(combatantId: CombatantId, untilTime: number?)
]==] },
	{ [==[function BombService:_SetCooldownEnforced(enforced: boolean?)
⇥assert(RunService:IsStudio(), "BombService:_SetCooldownEnforced is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BombService:_SetCooldownEnforced(enforced: boolean?)
]==] },
	{ [==[function BombService:_SetThrowSequence(combatantId: CombatantId, seq: number)
⇥assert(RunService:IsStudio(), "BombService:_SetThrowSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BombService:_SetThrowSequence(combatantId: CombatantId, seq: number)
]==] },
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).SubWeapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = FRAMEWORK.Validation
]==] },
} },
{ "ServerStorage.Tests.Bombs.GrenadeCooldown.spec", 1262121198, 3526204195, {
	{ [==[t.expect(ValidationConfig.SubWeapon.MinThrowInterval).toBeCloseTo(0.25, 1e-9)]==], [==[t.expect(SubWeaponConfig.Framework.Validation.MinThrowInterval).toBeCloseTo(0.25, 1e-9)]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local SPACING = ValidationConfig.SubWeapon.MinThrowInterval + 0.05
]==], [==[local SPACING = SubWeaponConfig.Framework.Validation.MinThrowInterval + 0.05
]==] },
} },
{ "ServerStorage.Tests.Movement.Integration.Validation.spec", 1144913685, 2130732829, {
	{ [==[local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local V = PlayerConfig.Movement.Validation
]==] },
} },
{ "ServerStorage.Tests.Movement.Slide.spec", 842732122, 644457553, {
	{ [==[local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local V = MOVEMENT.Validation
]==] },
} },
{ "ServerStorage.Tests.QA.Probe.ThreeHitSplat.spec", 1257722025, 2884664408, {
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = WeaponData.Framework.Validation
]==] },
} },
{ "ServerStorage.Tests.Security.Integration.SpecialAndLobbyExploits.spec", 703725249, 1820820491, {
	{ [==[local rise = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement.MaxRiseSpeed]==], [==[local rise = PlayerConfig.Movement.Validation.MaxRiseSpeed]==] },
} },
{ "ServerStorage.Tests.Squid.Integration.SquidLive.spec", 1715569563, 184433234, {
	{ [==[ValidationConfig.Squid.StateTimeout + 0.6]==], [==[PlayerConfig.Squid.Validation.StateTimeout + 0.6]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
]==], [==[local V = PlayerConfig.Movement.Validation
]==] },
} },
{ "ServerStorage.Tests.Squid.SquidValidation.spec", 723184887, 3041719616, {
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
]==], [==[local V = PlayerConfig.Movement.Validation
local SQUID_V = PlayerConfig.Squid.Validation
]==] },
} },
{ "ServerStorage.Tests.Weapons.Archetypes.ArchetypeConfig.spec", 4051162140, 2738864582, {
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local MUZZLE_BOUND = ValidationConfig.Network.MaxMuzzleOffset + ValidationConfig.Weapon.MuzzleSlack]==], [==[local MUZZLE_BOUND = NetworkConfig.MaxMuzzleOffset + WeaponData.Framework.Validation.MuzzleSlack]==] },
} },
{ "ServerStorage.Tests.Weapons.FireValidator.spec", 1914066437, 3604044814, {
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = WeaponData.Framework.Validation
]==] },
} },
{ "ServerStorage.Tests.Weapons.Integration.WeaponLive.spec", 143957289, 281078548, {
	{ [==[local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local VALIDATION = WeaponData.Framework.Validation
]==] },
} },
{ "ServerStorage.Tests.Weapons.OriginLead.spec", 1931432494, 768379972, {
	{ [==[local MAX_MUZZLE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack]==], [==[local MAX_MUZZLE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
local SUB_VALIDATION = ValidationConfig.SubWeapon
]==], [==[local VALIDATION = FRAMEWORK.Validation
local SUB_VALIDATION = SubWeaponConfig.Framework.Validation
]==] },
} },
{ "ServerStorage.Tests.Weapons.ShotGeometry.spec", 1880449410, 1201415438, {
	{ [==[toBeLessThan(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset)]==], [==[toBeLessThan(NetworkConfig.MaxMuzzleOffset)]==] },
} },
{ "ServerStorage.Tests.Weapons.WeaponConfig.spec", 4096627468, 1094952719, {
	{ [==[⇥⇥local maxMuzzle = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset -- (audit 2026-11-12, D4 / shared#3) server only
⇥⇥t.expect(offset).toBeLessThan(maxMuzzle)
⇥⇥t.expect(framework.MuzzleFallbackForward).toBeLessThan(maxMuzzle)
]==], [==[⇥⇥t.expect(offset).toBeLessThan(NetworkConfig.MaxMuzzleOffset)
⇥⇥t.expect(framework.MuzzleFallbackForward).toBeLessThan(NetworkConfig.MaxMuzzleOffset)
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Registry", 2447883943, 4243201420, {
	{ [==[Registry.Groups = table.freeze(table.clone(GROUPS))
Registry.GroupOrder = table.freeze(table.clone(GROUP_ORDER)) -- (audit 2026-11-12, modular)
]==], [==[Registry.Groups = table.freeze(table.clone(GROUPS))
]==] },
	{ [==[-- (audit 2026-11-12, modular) the command groups in display order: the one list (Commands/help reads Registry.GroupOrder)
local GROUP_ORDER: { string } = { "Movement", "Players", "Match", "Data", "Moderation", "Tools" }
local GROUPS: { [string]: boolean } = {}
for _, group in GROUP_ORDER do
⇥GROUPS[group] = true
end
]==], [==[local GROUPS: { [string]: boolean } = {
⇥Movement = true,
⇥Players = true,
⇥Match = true,
⇥Data = true,
⇥Moderation = true,
⇥Tools = true,
}
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Commands.help", 1161418200, 3181671621, {
	{ [==[local GROUPS = require(script.Parent.Parent.Registry).GroupOrder -- (audit 2026-11-12, modular) the one list: AdminService.Registry
]==], [==[local GROUPS = { "Movement", "Players", "Match", "Data", "Moderation", "Tools" }
]==] },
} },
{ "ServerScriptService.Server.Services.SpawnService.SpawnModel", 3666920510, 3093415079, {
	{ [==[local SpawnModel = {}
SpawnModel.__index = SpawnModel
SpawnModel.Strategies = table.freeze(table.clone(STRATEGIES)) -- (audit 2026-11-12, modular) the one set (ModeValidator reads it)
]==], [==[local SpawnModel = {}
SpawnModel.__index = SpawnModel
]==] },
} },
{ "ServerScriptService.Server.Services.ModeService.ModeValidator", 2432767971, 2677990758, {
	{ [==[local SPAWN_STRATEGIES = require(script.Parent.Parent.SpawnService.SpawnModel).Strategies -- (audit 2026-11-12, modular) the one set: SpawnModel
]==], [==[local SPAWN_STRATEGIES = table.freeze({ TeamBase = true, Dispersed = true, FarthestFromEnemies = true, Random = true })
]==] },
} },
{ "ServerScriptService.Server.Services.DataService.Util", 209360269, 2010015523, {
	{ [==[⇥return true
end

-- (audit 2026-11-13, Lows: server_meta#18) The wait after failed attempt `attempt` (1, 2, ...): baseDelay * 2^(attempt - 1),
-- capped at maxDelay, then shortened by a random part of up to `jitter` of it (`random` returns [0, 1)), so servers that
-- failed together (an outage) do not all retry at the same moments. Never above maxDelay (nor below 0); no jitter or no
-- `random` = the exact delay. ProfileManager._call and ItemExists._call use it.
function Util.retryDelay(baseDelay: number, maxDelay: number, attempt: number, jitter: number?, random: (() -> number)?): number
⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)
⇥if jitter ~= nil and jitter > 0 and random ~= nil then
⇥⇥delay *= 1 - math.clamp(jitter * random(), 0, 1)
⇥end
⇥return delay
end

return Util]==], [==[⇥return true
end

return Util]==] },
	{ [==[-- (audit 2026-11-13, Lows: server_meta#18) + 107, 403, 509 and 511-513: the rest of the codes Roblox's "Saving correctly"
-- guidance lists as permanent (a retry only spends budget and time; 403 = Studio API access is off).
local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:", "107:", "403:", "509:", "511:", "512:", "513:" }
]==], [==[local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:" }
]==] },
	{ [==[⇥return check(value, "value", 0)
end

-- (audit 2026-11-12, modular) DataStore error codes that retrying cannot fix (invalid key / name / value, value too large):
-- the one list and test (ProfileManager and ItemExists use them).
local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:" }

function Util.isRetryable(message: string): boolean
⇥for _, code in NON_RETRYABLE do
⇥⇥if string.find(message, code, 1, true) then
⇥⇥⇥return false
⇥⇥end
⇥end
⇥return true
end

return Util]==], [==[⇥return check(value, "value", 0)
end

return Util]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 12 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
