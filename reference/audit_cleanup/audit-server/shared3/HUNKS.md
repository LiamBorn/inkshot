# shared #3: the exact hunks (audit-server, built from the live copies pulled 22:27Z)

Every `old` must match exactly once (tabs shown as ⇥ in the push). Before / after checksums are `(h * 31 + byte) mod 2^32` over the whole Source.

## ReplicatedStorage.Shared.Config.PlayerConfig  3477228132 -> 1124539814 (25315 -> 21807 bytes)

old:
```lua
⇥⇥-- Server sanity checks on client-owned movement (MovementValidationService). Reports only.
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
```
new:
```lua
⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's movement checks (MovementValidationService) moved to the
⇥⇥-- server-only SecurityService.ValidationConfig (Movement). SpeedWindow stays: Shared/Movement/Slide reads it.
⇥⇥Validation = {
⇥⇥⇥SpeedWindow = 0.5, -- average speed is measured over this window
⇥⇥},
```

old:
```lua
⇥⇥-- Server validation of squid states (MovementValidationService). Latency tolerant, never trusting.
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
```
new:
```lua
⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's squid-state checks (MovementValidationService) moved to the
⇥⇥-- server-only SecurityService.ValidationConfig (Squid).
```

## ReplicatedStorage.Shared.Config.WeaponConfig  3410578458 -> 3620812282 (37893 -> 36340 bytes)

old:
```lua
⇥⇥-- Server validation tolerances (NetworkConfig holds the transport bounds).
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
```
new:
```lua
⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's shot checks moved to the server-only
⇥⇥-- SecurityService.ValidationConfig (Weapon). IntervalTolerance stays: ShooterRules (client prediction) reads it.
⇥⇥Validation = {
⇥⇥⇥IntervalTolerance = 0.015, -- ClientTime spacing may undershoot the fire interval by this (s)
⇥⇥},
```

## ReplicatedStorage.Shared.Config.SubWeaponConfig  1428042823 -> 583646947 (7736 -> 6925 bytes)

old:
```lua
⇥-- "Cooldown". The ink cost and Validation.MinThrowInterval stay. Rollback: 0 (off).
```
new:
```lua
⇥-- "Cooldown". The ink cost and the throw spacing (server ValidationConfig.SubWeapon) stay. Rollback: 0 (off).
```

old:
```lua
⇥⇥-- Server validation of RequestThrowBomb (NetworkConfig holds the transport bounds).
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
```
new:
```lua
⇥⇥-- (audit 2026-11-12, D4 / shared#3) the server's throw checks (RequestThrowBomb) moved to the server-only
⇥⇥-- SecurityService.ValidationConfig (SubWeapon).
```

## ReplicatedStorage.Shared.Config.MeleeConfig  2089555961 -> 1350547659 (4915 -> 4534 bytes)

old:
```lua
⇥its observed velocity (the shots' origin lead), plus Server.RangeSlack studs and Server.AngleSlack degrees.
```
new:
```lua
⇥its observed velocity (the shots' origin lead), plus a range and an angle slack (server ValidationConfig.Melee).
```

old:
```lua
⇥Server: { RangeSlack: number, AngleSlack: number, CooldownSlack: number },
```
new:
```lua
(removed)
```

old:
```lua
⇥Server = {
⇥⇥RangeSlack = 0.75, -- studs: positions still differ a little after the rewind
⇥⇥AngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old
⇥⇥CooldownSlack = 0.05, -- s: client and server round their clocks differently
⇥},
```
new:
```lua
(removed)
```

old:
```lua
table.freeze(MeleeConfig.Server)
```
new:
```lua
(removed)
```

## ReplicatedStorage.Shared.Config.NetworkConfig  2400211596 -> 1557888354 (2009 -> 1919 bytes)

old:
```lua
⇥MaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)
```
new:
```lua
(removed)
```

## ServerScriptService.Server.Services.MovementValidationService.MovementValidator  1674475165 -> 2327316905 (57980 -> 58156 bytes)

old:
```lua
⇥            Squid.Validation.StateTimeout, or KidGround / SquidDry while the server keeps seeing
```
new:
```lua
⇥            ValidationConfig.Squid.StateTimeout, or KidGround / SquidDry while the server keeps seeing
```

old:
```lua
local V = MOVEMENT.Validation
local SQUID_V = PlayerConfig.Squid.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
```

## ServerScriptService.Server.Services.MovementValidationService  162507978 -> 3271643116 (30185 -> 30313 bytes)

old:
```lua
⇥server cannot support for Squid.Validation.StateTimeout is demoted (SetState) to the plausible one.
```
new:
```lua
⇥server cannot support for ValidationConfig.Squid.StateTimeout is demoted (SetState) to the plausible one.
```

old:
```lua
local V = PlayerConfig.Movement.Validation
```
new:
```lua
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerScriptService.Server.Services.SpecialService.InkTempest  3352445813 -> 3133651293 (12412 -> 12534 bytes)

old:
```lua
local MAX_RISE_SPEED = PlayerConfig.Movement.Validation.MaxRiseSpeed
```
new:
```lua
local MAX_RISE_SPEED = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement.MaxRiseSpeed -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerScriptService.Server.Services.WeaponService.FireValidator  3556186968 -> 1165027515 (8675 -> 8794 bytes)

old:
```lua
local VALIDATION = WeaponConfig.Framework.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerScriptService.Server.Services.WeaponService.Archetypes.Common.ServerKit  1242989006 -> 659644845 (7958 -> 8090 bytes)

old:
```lua
local VALIDATION = FRAMEWORK.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerScriptService.Server.Services.WeaponService  1855584495 -> 189163559 (109605 -> 109790 bytes)

old:
```lua
local VALIDATION = FRAMEWORK.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
```

old:
```lua
local MAX_MUZZLE_DISTANCE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack
```
new:
```lua
local MAX_MUZZLE_DISTANCE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack
```

## ServerScriptService.Server.Services.WeaponService.Melee  2023153279 -> 2035700380 (12437 -> 12612 bytes)

old:
```lua
local VALIDATION = WeaponData.Framework.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
```

old:
```lua
CooldownSlack = MeleeConfig.Server.CooldownSlack,
```
new:
```lua
CooldownSlack = ValidationConfig.Melee.CooldownSlack,
```

old:
```lua
Range = MeleeConfig.Range + MeleeConfig.Server.RangeSlack,
```
new:
```lua
Range = MeleeConfig.Range + ValidationConfig.Melee.RangeSlack,
```

old:
```lua
HalfAngle = MeleeConfig.HalfAngle + MeleeConfig.Server.AngleSlack,
```
new:
```lua
HalfAngle = MeleeConfig.HalfAngle + ValidationConfig.Melee.AngleSlack,
```

## ServerScriptService.Server.Services.ProjectileService  3109374271 -> 120805634 (28309 -> 28441 bytes)

old:
```lua
local history = HitHistory.new(FRAMEWORK.Validation.HistoryDuration)
```
new:
```lua
local history = HitHistory.new(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon.HistoryDuration) -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerScriptService.Server.Services.BombService  2674920433 -> 2017927102 (31374 -> 31509 bytes)

old:
```lua
local VALIDATION = FRAMEWORK.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).SubWeapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Bombs.GrenadeCooldown.spec  3526204195 -> 1262121198 (9979 -> 10130 bytes)

old:
```lua
local SPACING = SubWeaponConfig.Framework.Validation.MinThrowInterval + 0.05
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local SPACING = ValidationConfig.SubWeapon.MinThrowInterval + 0.05
```

old:
```lua
t.expect(SubWeaponConfig.Framework.Validation.MinThrowInterval).toBeCloseTo(0.25, 1e-9)
```
new:
```lua
t.expect(ValidationConfig.SubWeapon.MinThrowInterval).toBeCloseTo(0.25, 1e-9)
```

## ServerStorage.Tests.Movement.Integration.Validation.spec  2130732829 -> 1144913685 (4527 -> 4649 bytes)

old:
```lua
local V = PlayerConfig.Movement.Validation
```
new:
```lua
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Movement.LagStalls.spec  1852224202 -> 1212669970 (12212 -> 12334 bytes)

old:
```lua
local V = PlayerConfig.Movement.Validation
```
new:
```lua
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Movement.MovementValidator.spec  1768652162 -> 1095685937 (22762 -> 22919 bytes)

old:
```lua
local V = PlayerConfig.Movement.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
```

old:
```lua
t.expect(time).toBeGreaterThan(PlayerConfig.Squid.Validation.StateTimeout)
```
new:
```lua
t.expect(time).toBeGreaterThan(ValidationConfig.Squid.StateTimeout)
```

## ServerStorage.Tests.Movement.Slide.spec  644457553 -> 842732122 (20084 -> 20219 bytes)

old:
```lua
local V = MOVEMENT.Validation
```
new:
```lua
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.QA.Probe.ThreeHitSplat.spec  2884664408 -> 1257722025 (9048 -> 9169 bytes)

old:
```lua
local VALIDATION = WeaponData.Framework.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Security.Integration.SpecialAndLobbyExploits.spec  1820820491 -> 703725249 (6559 -> 6632 bytes)

old:
```lua
local rise = PlayerConfig.Movement.Validation.MaxRiseSpeed
```
new:
```lua
local rise = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement.MaxRiseSpeed
```

## ServerStorage.Tests.Squid.Integration.SquidLive.spec  184433234 -> 1715569563 (12526 -> 12683 bytes)

old:
```lua
local V = PlayerConfig.Movement.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
```

old:
```lua
PlayerConfig.Squid.Validation.StateTimeout + 0.6
```
new:
```lua
ValidationConfig.Squid.StateTimeout + 0.6
```

## ServerStorage.Tests.Squid.SquidValidation.spec  3041719616 -> 723184887 (30587 -> 30744 bytes)

old:
```lua
local V = PlayerConfig.Movement.Validation
local SQUID_V = PlayerConfig.Squid.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
```

## ServerStorage.Tests.Weapons.Archetypes.ArchetypeConfig.spec  2738864582 -> 4051162140 (6485 -> 6659 bytes)

old:
```lua
local MUZZLE_BOUND = NetworkConfig.MaxMuzzleOffset + WeaponData.Framework.Validation.MuzzleSlack
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local MUZZLE_BOUND = ValidationConfig.Network.MaxMuzzleOffset + ValidationConfig.Weapon.MuzzleSlack
```

## ServerStorage.Tests.Weapons.FireValidator.spec  3604044814 -> 1914066437 (12459 -> 12580 bytes)

old:
```lua
local VALIDATION = WeaponData.Framework.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Weapons.Integration.WeaponLive.spec  281078548 -> 143957289 (29373 -> 29494 bytes)

old:
```lua
local VALIDATION = WeaponData.Framework.Validation
```
new:
```lua
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
```

## ServerStorage.Tests.Weapons.OriginLead.spec  768379972 -> 1931432494 (16053 -> 16228 bytes)

old:
```lua
local VALIDATION = FRAMEWORK.Validation
local SUB_VALIDATION = SubWeaponConfig.Framework.Validation
```
new:
```lua
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
local SUB_VALIDATION = ValidationConfig.SubWeapon
```

old:
```lua
local MAX_MUZZLE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack
```
new:
```lua
local MAX_MUZZLE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack
```

## ServerStorage.Tests.Weapons.ShotGeometry.spec  1201415438 -> 1880449410 (6411 -> 6502 bytes)

old:
```lua
toBeLessThan(NetworkConfig.MaxMuzzleOffset)
```
new:
```lua
toBeLessThan(require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset)
```

## ServerStorage.Tests.Weapons.WeaponConfig.spec  1094952719 -> 4096627468 (4848 -> 4998 bytes)

old:
```lua
⇥⇥t.expect(offset).toBeLessThan(NetworkConfig.MaxMuzzleOffset)
⇥⇥t.expect(framework.MuzzleFallbackForward).toBeLessThan(NetworkConfig.MaxMuzzleOffset)
```
new:
```lua
⇥⇥local maxMuzzle = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Network.MaxMuzzleOffset -- (audit 2026-11-12, D4 / shared#3) server only
⇥⇥t.expect(offset).toBeLessThan(maxMuzzle)
⇥⇥t.expect(framework.MuzzleFallbackForward).toBeLessThan(maxMuzzle)
```

## ServerStorage.Tests.Audit.Server.FutureClientTime.spec  3728434658 -> 4241244325 (4998 -> 5117 bytes)

old:
```lua
local AHEAD = WeaponConfig.Framework.Validation.MaxFutureSkew
```
new:
```lua
local AHEAD = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon.MaxFutureSkew -- (audit 2026-11-12, D4 / shared#3) server only
```

## NEW ServerScriptService.Server.Services.SecurityService.ValidationConfig  4233862557 (8695 bytes)

```lua
--!strict
--[[
	ValidationConfig — (audit 2026-11-12, D4 / shared#3) the server's checking tolerances for client-owned movement,
	squid states, shots, throws and melee swings. SERVER ONLY: they moved here from the Shared configs every client
	loads (PlayerConfig.Movement.Validation and .Squid.Validation, WeaponConfig.Framework.Validation,
	SubWeaponConfig.Framework.Validation, MeleeConfig.Server, NetworkConfig.MaxMuzzleOffset), so a client no longer
	reads the exact limits. Pure data (no yields at require), deep-frozen like the configs.
	Two fields stay in Shared because client / Shared code reads them; they are re-read here so a server reader keeps
	one table: Movement.SpeedWindow (Shared/Movement/Slide) and Weapon.IntervalTolerance (ShooterRules). SlideConfig.Server
	and NetworkConfig's Schema / RequestGate bounds stay in Shared (client or Shared code reads them).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

return Immutable.deepFreeze({
	-- was PlayerConfig.Movement.Validation: server sanity checks on client-owned movement (MovementValidationService).
	-- Reports only.
	Movement = {
		HistorySeconds = 2.5, -- position samples kept per combatant (2026-10-12: was 1.5; must cover SustainWindow)
		SpeedTolerance = 1.3, -- allowed = cap * tolerance + slack
		SpeedSlack = 6, -- studs/s
		SpeedStrikes = 2, -- consecutive over-envelope windows before a report
		RecentStateWindow = 1.5, -- momentum from faster states stays allowed this long
		MaxRiseSpeed = 48, -- studs/s upward (swim jump 37.6, ledge pop, slopes)
		TeleportSlack = 16, -- studs added to the per-tick displacement allowance
		TeleportHighFactor = 3, -- displacement beyond this many allowances is a High report
		-- (2026-10-12, live fix: lag stalls; reference/live_fix_movement) seconds of motion a root that froze while
		-- moving (a replication stall) may catch up with at once (was 1: a 1.6 s stall while swimming was pulled
		-- back and dropped a carried flag); longer stalls do not grow the allowance further
		MaxStall = 3,
		TrustedStall = 1, -- the allowance of a root that stood still; a catch-up past it is distrusted (no flag touches)
		StallMoveSpeed = 4, -- studs/s (horizontal): a root that froze slower than this stood still (TrustedStall)
		DropRepeatWindow = 10, -- seconds: a 2nd Medium speed / rise report within it drops a carried flag
		-- (2026-10-12, sustained over-speed) the average horizontal speed over SustainWindow above the window's
		-- fastest envelope (at least the run speed) x SustainTolerance is pulled back (Movement.Speed no longer
		-- promotes to evidence, so a steady speed hack was only logged)
		SustainWindow = 2,
		SustainTolerance = 1.3,
		RollMaxSpeed = 64, -- dodge roll peak (dualies 56)
		HoverTime = 1.5, -- airborne this long without falling HoverMaxDrop is flight
		HoverMinHeight = 3, -- studs above the ground before hover time counts
		HoverMaxDrop = 1,
		GroundedTolerance = 1.2, -- ground within this below the feet counts as grounded
		GroundedStateLeniency = 6, -- grounded-state requests are accepted within this height (latency)
		RecentGroundedWindow = 0.5, -- ...or when grounded this recently
		ProbeLength = 64, -- height-above-ground probe
		SpawnGrace = 1.5, -- seconds without checks after a (re)spawn or server teleport
		-- Chat 06 (latency fix): a falling character that the server sees this close (in time) to
		-- touchdown may already claim a grounded state; the replicated position lags the landing.
		GroundContactTime = 0.35,
		-- Chat 06: the spawn grace lasts until the server first sees the character grounded (+ tail),
		-- at most this long: on a join the replicated character can hang at the spawn height for
		-- seconds while the client loads, although the client already landed.
		SpawnGraceMax = 8,
		SpawnGraceTail = 0.3,
		SpeedWindow = PlayerConfig.Movement.Validation.SpeedWindow, -- stays in Shared (Shared/Movement/Slide reads it)
	},

	-- was PlayerConfig.Squid.Validation: server validation of squid states (MovementValidationService). Latency tolerant,
	-- never trusting.
	Squid = {
		InkRecentWindow = 0.4, -- friendly ink the server saw under the character this recently still counts
		-- Look-ahead (the replicated position trails the client): continuous checks search ahead along
		-- the observed motion for InkLookahead seconds at the observed speed; request checks search as
		-- far as the fastest locomotion could have gone (along the motion, or the facing when still).
		InkLookahead = 0.3,
		InkLookaheadSamples = 6,
		LookaheadMinSpeed = 1, -- studs/s of observed horizontal motion that gives a direction
		InkProbeDepth = 6, -- inked ground this far below the feet counts (deeper: if the fall reaches it in GroundContactTime)
		WallReach = 1.5, -- studs added to the wall probe on the server (the replicated position lags)
		WallProbeDirections = 8, -- compass directions probed for a wall (plus the body facing)
		StateTimeout = 0.75, -- a squid/ink state the server cannot support for this long is demoted
	},

	-- was WeaponConfig.Framework.Validation: server validation tolerances of shots (NetworkConfig holds the transport
	-- bounds).
	Weapon = {
		BurstShots = 3, -- extra shots that may ARRIVE back to back (network bunching)
		-- (2026-10-12, live fix: shots) seconds of arrival gap (a network hiccup) the arrival budget may add on top
		-- of BurstShots, so every shot queued during it passes (= NetworkConfig.MaxClientTimeSkew: older shots fail
		-- ClockSkew anyway); ClientTime spacing still holds the fire rate. Was a fixed 4 intervals (0.26 s Splatling).
		BurstSeconds = 1,
		MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
		InterpolationDelay = 0.05, -- added to the measured latency when rewinding victims (s)
		MuzzleSlack = 2, -- studs on top of Network.MaxMuzzleOffset (below)
		MuzzleHistoryWindow = 0.15, -- extra seconds of the shooter's history searched for the chest
		-- (2026-10-12, live fix: shots) the server's copy of a moving player trails its client (jump pads ~89
		-- studs/s, falls up to 160, dolphin jumps, ping jitter): an origin too far from every chest in the history is
		-- also judged against the newest chest carried along the server-observed velocity (no carry through a wall)
		-- for one-way latency + OriginLeadSlack seconds, at most OriginLeadMax, the carry capped at
		-- OriginLeadMaxDistance studs. Bots have no lead (their positions are the server's).
		OriginLeadSlack = 0.1, -- s on top of the measured one-way latency
		OriginLeadMax = 0.35, -- s: the longest carry
		OriginLeadMaxDistance = 36, -- studs: the carry never reaches further (160 studs/s for 0.225 s)
		OriginLeadVelocitySpan = 0.1, -- s of hit history the carry velocity is measured over
		HistoryDuration = 1.0, -- seconds of hitbox history kept per combatant
		IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)
	},

	-- was SubWeaponConfig.Framework.Validation: server validation of RequestThrowBomb.
	SubWeapon = {
		MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
		MaxFutureSkew = 0.25, -- ClientTime may lead the server clock by at most this (s)
		MaxOriginOffset = 6, -- studs between the claimed origin and the server's spawn point (history)
		OriginHistoryWindow = 0.15, -- extra seconds of the thrower's history searched
		-- (2026-10-12, live fix: shots) a player's throw origin too far from the history is also judged against
		-- the newest chest carried along the server-observed velocity (the server's copy trails the client on jump
		-- pads, falls, ping) for one-way latency + OriginLeadSlack s, at most OriginLeadMax, at most
		-- OriginLeadMaxDistance studs; no carry through a wall, none for bots (WeaponConfig Validation has the same)
		OriginLeadSlack = 0.1,
		OriginLeadMax = 0.35,
		OriginLeadMaxDistance = 36,
		OriginLeadVelocitySpan = 0.1,
	},

	-- was MeleeConfig.Server: the server's melee tolerances (WeaponService.Melee).
	Melee = {
		RangeSlack = 0.75, -- studs: positions still differ a little after the rewind
		AngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old
		CooldownSlack = 0.05, -- s: client and server round their clocks differently
	},

	-- was NetworkConfig.MaxMuzzleOffset (the shot origin bound)
	Network = {
		MaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)
	},
})
```

