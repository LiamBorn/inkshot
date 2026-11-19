local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 1439841537, 2555863884, {
	{ [==[⇥⇥IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)
⇥⇥-- (audit 2026-11-13, round 5: server_match#43) live projectiles one owner may have at once (ProjectileService): far above normal play
⇥⇥-- (the busiest weapon, the roller's 9-drop flicks, keeps about 30 in the air); a spawn past it is refused
⇥⇥MaxActiveProjectilesPerOwner = 128,
]==], [==[⇥⇥IntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)
]==] },
} },
{ "ServerScriptService.Server.Services.ProjectileService", 2161329783, 865124768, {
	{ [==[function ProjectileService:GetActiveCount(): number
⇥return #active
end

-- (audit 2026-11-13, round 5: server_match#43) live projectiles of one owner (the cap counts these)
function ProjectileService:GetActiveCountFor(ownerId: CombatantId): number
⇥return activeByOwner[ownerId] or 0
end

-- (audit 2026-11-13, round 5: server_match#43) Specs only: the per-owner cap instead of the config (nil restores it).
function ProjectileService:_SetMaxActivePerOwner(cap: number?)
⇥assert(RunService:IsStudio(), "ProjectileService:_SetMaxActivePerOwner is a spec hook (Studio only)")
⇥capOverride = cap
end

-- (audit 2026-11-13, round 5: server_match#43) Specs only: one step of every live projectile up to `time` (Edit mode has no Heartbeat).
function ProjectileService:_StepForSpec(time: number)
⇥assert(RunService:IsStudio(), "ProjectileService:_StepForSpec is a spec hook (Studio only)")
⇥stepAll(time)
end
]==], [==[function ProjectileService:GetActiveCount(): number
⇥return #active
end
]==] },
	{ [==[⇥table.insert(active, projectile)
⇥byId[nextId] = projectile
⇥activeByOwner[spec.OwnerId] = (activeByOwner[spec.OwnerId] or 0) + 1 -- (audit 2026-11-13, round 5: server_match#43)
]==], [==[⇥table.insert(active, projectile)
⇥byId[nextId] = projectile
]==] },
	{ [==[⇥-- (audit 2026-11-13, round 5: server_match#43) the per-owner cap: past it nothing spawns (0)
⇥local cap = if capOverride ~= nil then capOverride else VALIDATION_WEAPON.MaxActiveProjectilesPerOwner
⇥if (activeByOwner[spec.OwnerId] or 0) >= cap then
⇥⇥stats.Capped += 1
⇥⇥local clock = os.clock()
⇥⇥if clock - (cappedWarnAt[spec.OwnerId] or -math.huge) >= 1 then
⇥⇥⇥cappedWarnAt[spec.OwnerId] = clock
⇥⇥⇥log:Warn("combatant %d is at the cap of %d live projectiles: a spawn was refused", spec.OwnerId, cap)
⇥⇥end
⇥⇥return 0
⇥end
⇥local time = now()
⇥local spawnTime = math.clamp(if type(spec.SpawnTime) == "number" then spec.SpawnTime else time, time - MAX_LAG, time)
]==], [==[⇥local time = now()
⇥local spawnTime = math.clamp(if type(spec.SpawnTime) == "number" then spec.SpawnTime else time, time - MAX_LAG, time)
]==] },
	{ [==[local function removeAt(index: number)
⇥local projectile = active[index]
⇥-- (audit 2026-11-13, round 5: server_match#43) the owner's live count
⇥local owner = projectile.Sim.OwnerId
⇥local left = (activeByOwner[owner] or 1) - 1
⇥activeByOwner[owner] = if left > 0 then left else nil
]==], [==[local function removeAt(index: number)
⇥local projectile = active[index]
]==] },
	{ [==[local nextId = 0
-- (audit 2026-11-13, round 5: server_match#43) live projectiles per owner (kept with `active`), the cap's spec override, and when each
-- owner was last warned about the cap
local VALIDATION_WEAPON = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon
local activeByOwner: { [CombatantId]: number } = {}
local capOverride: number? = nil
local cappedWarnAt: { [CombatantId]: number } = {}
]==], [==[local nextId = 0
]==] },
	{ [==[⇥⇥CancelledAtReset = 0,
⇥⇥Capped = 0,
⇥}
end
stats = freshStats()
]==], [==[⇥⇥CancelledAtReset = 0,
⇥}
end
stats = freshStats()
]==] },
	{ [==[⇥CancelledAtReset: number, -- (Chat 41) in flight when the paint session changed: dropped unpainted
⇥Capped: number, -- (audit 2026-11-13, round 5: server_match#43) spawns refused at the per-owner cap
}
]==], [==[⇥CancelledAtReset: number, -- (Chat 41) in flight when the paint session changed: dropped unpainted
}
]==] },
	{ [==[⇥what the signal calls (specs).
⇥(audit 2026-11-13, round 5: server_match#43) At most Validation.Weapon.MaxActiveProjectilesPerOwner (128) live projectiles per
⇥owner, far above normal play: a Spawn past it returns 0 and spawns nothing (GetStats().Capped; a warning at most once a
⇥second per owner). Pierce: no hook asks for it today; one that does must re-test the rest of the step's segment against
⇥the world first (a pierced combatant's step could pass a wall).
⇥Owner: Chat 07.
]==], [==[⇥what the signal calls (specs).
⇥Owner: Chat 07.
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ProjectileCap.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("ProjectileCap.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
