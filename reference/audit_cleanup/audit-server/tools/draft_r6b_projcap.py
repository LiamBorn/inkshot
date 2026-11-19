#!/usr/bin/env python3
"""Draft R6B (round 5, ROUND5.md "audit-server" item 2): server_match #43, a per-owner cap on live projectiles.

findings/server_match.md #43: there is no cap on active projectiles (and a piercing round could pass a wall in the same
step, but no hook uses pierce today). The audit's fix: a per-owner cap. ValidationConfig.Weapon.MaxActiveProjectilesPerOwner
= 128: the busiest weapon keeps about 30 rounds in the air (the roller's flick: 9 drops, 1.4 s, every 0.62 s; the
splatling stream 0.066 s x 0.8 s = 12; shotgun 8 pellets x 0.31 s), so normal play never reaches it. Past the cap a Spawn
returns 0 and spawns nothing (no caller uses the id except WeaponService's explosive round, which passes it on), counted
in GetStats().Capped and warned at most once a second per owner. Pierce: a header note (unused; re-test the segment if a
hook ever asks for it). Spec hooks :_SetMaxActivePerOwner, :_StepForSpec; :GetActiveCountFor(ownerId).
Base: ValidationConfig = R5C's after copy (window C).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6b_projcap.py
"""

NAME = "R6B"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_match#43)"

JOBS = [
    (S + "SecurityService.ValidationConfig", "after", [
        ("⇥⇥IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)\n",
         "⇥⇥IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)\n"
         f"⇥⇥-- {NOTE} live projectiles one owner may have at once (ProjectileService): far above normal play\n"
         "⇥⇥-- (the busiest weapon, the roller's 9-drop flicks, keeps about 30 in the air); a spawn past it is refused\n"
         "⇥⇥MaxActiveProjectilesPerOwner = 128,\n"),
    ]),
    (S + "ProjectileService", "after", [
        ("⇥what the signal calls (specs).\n⇥Owner: Chat 07.\n",
         "⇥what the signal calls (specs).\n"
         f"⇥{NOTE} At most Validation.Weapon.MaxActiveProjectilesPerOwner (128) live projectiles per\n"
         "⇥owner, far above normal play: a Spawn past it returns 0 and spawns nothing (GetStats().Capped; a warning at most once a\n"
         "⇥second per owner). Pierce: no hook asks for it today; one that does must re-test the rest of the step's segment against\n"
         "⇥the world first (a pierced combatant's step could pass a wall).\n"
         "⇥Owner: Chat 07.\n"),
        ("⇥CancelledAtReset: number, -- (Chat 41) in flight when the paint session changed: dropped unpainted\n}\n",
         "⇥CancelledAtReset: number, -- (Chat 41) in flight when the paint session changed: dropped unpainted\n"
         f"⇥Capped: number, -- {NOTE} spawns refused at the per-owner cap\n"
         "}\n"),
        ("⇥⇥CancelledAtReset = 0,\n⇥}\nend\nstats = freshStats()\n",
         "⇥⇥CancelledAtReset = 0,\n"
         "⇥⇥Capped = 0,\n"
         "⇥}\nend\nstats = freshStats()\n"),
        ("local nextId = 0\n",
         "local nextId = 0\n"
         f"-- {NOTE} live projectiles per owner (kept with `active`), the cap's spec override, and when each\n"
         "-- owner was last warned about the cap\n"
         "local VALIDATION_WEAPON = require(game:GetService(\"ServerScriptService\").Server.Services.SecurityService.ValidationConfig).Weapon\n"
         "local activeByOwner: { [CombatantId]: number } = {}\n"
         "local capOverride: number? = nil\n"
         "local cappedWarnAt: { [CombatantId]: number } = {}\n"),
        ("local function removeAt(index: number)\n⇥local projectile = active[index]\n",
         "local function removeAt(index: number)\n"
         "⇥local projectile = active[index]\n"
         f"⇥-- {NOTE} the owner's live count\n"
         "⇥local owner = projectile.Sim.OwnerId\n"
         "⇥local left = (activeByOwner[owner] or 1) - 1\n"
         "⇥activeByOwner[owner] = if left > 0 then left else nil\n"),
        ("⇥local time = now()\n⇥local spawnTime = math.clamp(if type(spec.SpawnTime) == \"number\" then spec.SpawnTime else time, time - MAX_LAG, time)\n",
         f"⇥-- {NOTE} the per-owner cap: past it nothing spawns (0)\n"
         "⇥local cap = if capOverride ~= nil then capOverride else VALIDATION_WEAPON.MaxActiveProjectilesPerOwner\n"
         "⇥if (activeByOwner[spec.OwnerId] or 0) >= cap then\n"
         "⇥⇥stats.Capped += 1\n"
         "⇥⇥local clock = os.clock()\n"
         "⇥⇥if clock - (cappedWarnAt[spec.OwnerId] or -math.huge) >= 1 then\n"
         "⇥⇥⇥cappedWarnAt[spec.OwnerId] = clock\n"
         "⇥⇥⇥log:Warn(\"combatant %d is at the cap of %d live projectiles: a spawn was refused\", spec.OwnerId, cap)\n"
         "⇥⇥end\n"
         "⇥⇥return 0\n"
         "⇥end\n"
         "⇥local time = now()\n"
         "⇥local spawnTime = math.clamp(if type(spec.SpawnTime) == \"number\" then spec.SpawnTime else time, time - MAX_LAG, time)\n"),
        ("⇥table.insert(active, projectile)\n⇥byId[nextId] = projectile\n",
         "⇥table.insert(active, projectile)\n"
         "⇥byId[nextId] = projectile\n"
         f"⇥activeByOwner[spec.OwnerId] = (activeByOwner[spec.OwnerId] or 0) + 1 -- {NOTE}\n"),
        ("function ProjectileService:GetActiveCount(): number\n⇥return #active\nend\n",
         "function ProjectileService:GetActiveCount(): number\n⇥return #active\nend\n\n"
         f"-- {NOTE} live projectiles of one owner (the cap counts these)\n"
         "function ProjectileService:GetActiveCountFor(ownerId: CombatantId): number\n"
         "⇥return activeByOwner[ownerId] or 0\n"
         "end\n\n"
         f"-- {NOTE} Specs only: the per-owner cap instead of the config (nil restores it).\n"
         "function ProjectileService:_SetMaxActivePerOwner(cap: number?)\n"
         "⇥assert(RunService:IsStudio(), \"ProjectileService:_SetMaxActivePerOwner is a spec hook (Studio only)\")\n"
         "⇥capOverride = cap\n"
         "end\n\n"
         f"-- {NOTE} Specs only: one step of every live projectile up to `time` (Edit mode has no Heartbeat).\n"
         "function ProjectileService:_StepForSpec(time: number)\n"
         "⇥assert(RunService:IsStudio(), \"ProjectileService:_StepForSpec is a spec hook (Studio only)\")\n"
         "⇥stepAll(time)\n"
         "end\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_match#43), Edit mode: ProjectileService caps the live projectiles of one owner
-- (ValidationConfig.Weapon.MaxActiveProjectilesPerOwner, 128: far above normal play). Past the cap a Spawn returns 0 and
-- spawns nothing (GetStats().Capped); other owners are not affected; a projectile that ends frees its slot.

local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ValidationConfig = require(ServerScriptService.Server.Services.SecurityService.ValidationConfig)

local OWNER_A, OWNER_B = 987801, 987802

local function spec(owner: number): any
⇥return {
⇥⇥OwnerId = owner,
⇥⇥PaintOwnerId = 0,
⇥⇥Origin = Vector3.new(0, 5000, 0),
⇥⇥Velocity = Vector3.new(0, 0, -50),
⇥⇥Params = { StraightTime = 0, Gravity = 0, Drag = 0, Lifetime = 0.05 },
⇥⇥HitCombatants = false,
⇥⇥HitWorld = false,
⇥}
end

return function(t: TestKit.Context)
⇥t.describe("the cap (server_match#43)", function()
⇥⇥t.it("is 128 per owner: about four times the busiest weapon's live rounds", function()
⇥⇥⇥t.expect(ValidationConfig.Weapon.MaxActiveProjectilesPerOwner).toBe(128)
⇥⇥end)
⇥end)

⇥if RunService:IsRunning() then
⇥⇥t.skip("ProjectileService cap (Edit mode only: the live service is never patched)", function() end)
⇥⇥return
⇥end
⇥local ProjectileService = (require :: any)(ServerScriptService.Server.Services.ProjectileService)

⇥t.afterEach(function()
⇥⇥ProjectileService:_SetMaxActivePerOwner(nil)
⇥⇥ProjectileService:_StepForSpec(Workspace:GetServerTimeNow() + 5) -- every spec round ends and is removed
⇥end)

⇥t.describe("ProjectileService per-owner cap", function()
⇥⇥t.it("refuses an owner's spawn past the cap (0, counted); another owner still spawns", function()
⇥⇥⇥ProjectileService:_SetMaxActivePerOwner(3)
⇥⇥⇥local before = ProjectileService:GetStats().Capped
⇥⇥⇥for _ = 1, 3 do
⇥⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(3)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A))).toBe(0)
⇥⇥⇥t.expect(ProjectileService:GetStats().Capped).toBe(before + 1)
⇥⇥⇥t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(3)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_B)) > 0).toBe(true)
⇥⇥end)

⇥⇥t.it("a projectile that ends frees its owner's slot", function()
⇥⇥⇥ProjectileService:_SetMaxActivePerOwner(2)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A))).toBe(0)
⇥⇥⇥ProjectileService:_StepForSpec(Workspace:GetServerTimeNow() + 1) -- past their 0.05 s lifetime
⇥⇥⇥t.expect(ProjectileService:GetActiveCountFor(OWNER_A)).toBe(0)
⇥⇥⇥t.expect(ProjectileService:Spawn(spec(OWNER_A)) > 0).toBe(true)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "ProjectileCap.spec", SPEC),
]
