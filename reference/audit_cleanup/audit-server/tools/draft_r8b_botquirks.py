#!/usr/bin/env python3
"""Draft R8B (round 6, ROUND6.md "audit-server" item 2): server_match #46, the bot quirks, behind one switch whose default
keeps today's bots exactly.

findings/server_match.md #46: bots don't read the grenade cooldown and re-solve the throw each update; `Deployment` is
required late inside a pcall; in Turf War bots target spawn-protected enemies; a bot inside the blocked enemy zone may not
path out in Turf War. Fix: gate on GetGrenadeLockedUntil; require at the top; filter protected; always allow pathing out.

Switch: BotConfig.QuirkFixes = false (Shared.Config.BotConfig, the bots' own tuning config: BotService and every
Server/Bots module already read it). BotService copies it into WorldView.QuirkFixes every tick, so BotBrain stays pure
(specs drive it with fakes). With it on:
  (a) BotService.refreshSelf takes the throw rules away (SelfView.BombRules = nil) while BotActions.BombLocked says the
      server's throw cooldown still runs (BombService:GetGrenadeLockedUntil vs ServerNow, the same source and clock
      BombService refuses with "Cooldown"), so the brain neither plans a throw nor BotActions solves one (BombAim) that
      the server would refuse;
  (b) Turf War (no tactic): Perception never gets spawn-protected enemies (the mode tactics already filter them);
  (c) Turf War: a bot standing inside the zone its paths may not enter may path out of it (pathOptions already allowed it
      for the tactic modes only, Chat 45).
Not done: the late `Deployment` require in BotService.isMatchServer stays lazy. It sits in a pcall on purpose: moving it
to the top makes every BotService load (spec fakes, Edit-mode requires) depend on PartyService.SocialKit loading, and a
failure there would break BotService instead of turning off one boot-time check. Behaviour-neutral only if Deployment
always loads first, which can't be proven offline; it runs once at boot, so nothing is gained.
Bases: BotConfig = audit-hud-ui's autosave10 copy (the only local one; re-check live), BotActions / BotBrain = pull/,
BotService = after/ (its live text since window M). Spec Audit/Server/BotQuirks.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r8b_botquirks.py
"""

NAME = "R8B"
NOTE = "(audit 2026-11-14, round 6: server_match#46)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.BotConfig", "../audit-hud-ui/dead_specs/autosave10", [
        ("⇥DefaultDifficulty = \"Fresh\", -- INKWAVE default \"normal\"\n",
         "⇥DefaultDifficulty = \"Fresh\", -- INKWAVE default \"normal\"\n"
         f"⇥-- {NOTE} true: bots read the server's grenade throw cooldown (no throw is\n"
         "⇥-- planned or solved while BombService would refuse it), Turf War bots skip spawn-protected enemies (the mode\n"
         "⇥-- tactics already do), and a Turf War bot standing inside a zone its paths may not enter can path out of it (the\n"
         "⇥-- tactic modes already could). false (the default, today) = the bots as before. It changes how bots play.\n"
         "⇥QuirkFixes = false,\n"),
    ]),
    ("ServerScriptService.Server.Bots.BotActions", "pull", [
        ("-- Throws the sub weapon so it lands on `target`. `velocity` is the thrower's (inherited like the server).\n",
         f"-- {NOTE} The server's throw cooldown still runs for `id` (BombService:GetGrenadeLockedUntil,\n"
         "-- ServerTime, against ServerNow: BombService's own test), so a throw now would be refused (\"Cooldown\"). False when\n"
         "-- the service has no such getter (spec fakes).\n"
         "function BotActionsModule.BombLocked(actions: BotActions, id: number): boolean\n"
         "⇥local services = actions._services\n"
         "⇥local bombs = services.BombService\n"
         "⇥if bombs == nil or type(bombs.GetGrenadeLockedUntil) ~= \"function\" then\n"
         "⇥⇥return false\n"
         "⇥end\n"
         "⇥local lockedUntil = bombs:GetGrenadeLockedUntil(id)\n"
         "⇥return type(lockedUntil) == \"number\" and services.ServerNow() < lockedUntil\n"
         "end\n"
         "\n"
         "-- Throws the sub weapon so it lands on `target`. `velocity` is the thrower's (inherited like the server).\n"),
    ]),
    ("ServerScriptService.Server.Bots.BotBrain", "pull", [
        ("⇥the action. Turf War (no tactic) keeps every INKWAVE path below unchanged.\n",
         "⇥the action. Turf War (no tactic) keeps every INKWAVE path below unchanged.\n"
         f"⇥{NOTE} With BotConfig.QuirkFixes (WorldView.QuirkFixes; default off) Turf War also\n"
         "⇥skips spawn-protected enemies, and a bot inside the zone its paths may not enter may path out of it.\n"),
        ("⇥-- (Chat 45) the running mode's tactic (Tactics.ForMode: \"Deathmatch\", \"Flag\"); nil / \"Turf\" = INKWAVE's Turf War\n"
         "⇥Tactic: string?,\n"
         "}\n",
         "⇥-- (Chat 45) the running mode's tactic (Tactics.ForMode: \"Deathmatch\", \"Flag\"); nil / \"Turf\" = INKWAVE's Turf War\n"
         "⇥Tactic: string?,\n"
         f"⇥QuirkFixes: boolean?, -- {NOTE} BotConfig.QuirkFixes (BotService copies it every tick)\n"
         "}\n"),
        ("-- Path options: the enemy's spawn zone is blocked, ink-aware costs, climb edges only when allowed.\n",
         f"-- {NOTE} BotConfig.QuirkFixes in Turf War (no tactic): the enemies without the\n"
         "-- spawn-protected ones (shots would do nothing), written into `out` (cleared first; the caller reuses it).\n"
         "local function withoutProtected(out: { Candidate }, candidates: { Candidate }): { Candidate }\n"
         "⇥table.clear(out)\n"
         "⇥for _, candidate in candidates do\n"
         "⇥⇥if candidate.Protected ~= true then\n"
         "⇥⇥⇥table.insert(out, candidate)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥return out\n"
         "end\n"
         "\n"
         "-- Path options: the enemy's spawn zone is blocked, ink-aware costs, climb edges only when allowed.\n"),
        ("⇥if blocked ~= 0 and graph ~= nil and Tactics.Profile(world.Tactic) ~= nil then\n",
         f"⇥-- {NOTE} with BotConfig.QuirkFixes (world.QuirkFixes) a Turf War bot may path out too\n"
         "⇥if blocked ~= 0 and graph ~= nil and (Tactics.Profile(world.Tactic) ~= nil or world.QuirkFixes == true) then\n"),
        ("⇥⇥AllowClimb = allowClimb == true,\n⇥}\nend\n",
         "⇥⇥AllowClimb = allowClimb == true,\n⇥}\nend\n"
         "\n"
         f"-- {NOTE} Specs: the options a bot's path searches use (blocked zone, ink costs, climbs).\n"
         "BotBrain.PathOptions = pathOptions\n"),
        ("⇥⇥⇥⇥Tactics.Leaving(brain.Zone, now)\n"
         "⇥⇥⇥)\n"
         "⇥⇥end\n"
         "⇥⇥if Perception.Think(perception, profile, me.Feet, candidates, world.LineOfSight, world.Lookup, now, rng) then\n",
         "⇥⇥⇥⇥Tactics.Leaving(brain.Zone, now)\n"
         "⇥⇥⇥)\n"
         "⇥⇥elseif world.QuirkFixes == true then\n"
         f"⇥⇥⇥-- {NOTE} Turf War too: never a spawn-protected enemy (shots would do nothing)\n"
         "⇥⇥⇥candidates = withoutProtected(brain.Engageable, world.Enemies)\n"
         "⇥⇥end\n"
         "⇥⇥if Perception.Think(perception, profile, me.Feet, candidates, world.LineOfSight, world.Lookup, now, rng) then\n"),
    ]),
    ("ServerScriptService.Server.Services.BotService", "after", [
        ("⇥me.BombRules = if me.SubWeaponId ~= \"\" then BotActions.BombRules(me.SubWeaponId) else nil\n",
         "⇥me.BombRules = if me.SubWeaponId ~= \"\" then BotActions.BombRules(me.SubWeaponId) else nil\n"
         f"⇥-- {NOTE} BotConfig.QuirkFixes: no throw rules while the server's throw cooldown runs\n"
         "⇥-- (BombService:GetGrenadeLockedUntil), so the brain neither plans nor solves a throw BombService would refuse\n"
         "⇥if me.BombRules ~= nil and BotConfig.QuirkFixes == true and BotActions.BombLocked(actions, id) then\n"
         "⇥⇥me.BombRules = nil\n"
         "⇥end\n"),
        ("⇥world.Tactic = context.Tactic\nend\n",
         "⇥world.Tactic = context.Tactic\n"
         f"⇥world.QuirkFixes = BotConfig.QuirkFixes == true -- {NOTE} the brain's Turf War fixes\n"
         "end\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-14, round 6: server_match#46): the bot quirks, behind BotConfig.QuirkFixes (default false = today's
-- bots). On: (a) no throw is planned while the server's grenade cooldown runs (BotService takes the throw rules away while
-- BotActions.BombLocked says BombService would refuse it), (b) Turf War skips spawn-protected enemies too, (c) a Turf War
-- bot standing inside the zone its paths may not enter can path out of it. BotBrain against a fake world (the
-- BotBrainTactics harness: an open-floor nav grid, pads at z = -70 / +70); BotActions with fake services.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local BotActions = (require :: any)(Bots:WaitForChild("BotActions"))
local BotBrain = (require :: any)(Bots:WaitForChild("BotBrain"))
local Navigator = (require :: any)(Bots:WaitForChild("Navigator"))
local NavGrid = (require :: any)(Bots:WaitForChild("NavGrid"))

local DT = 1 / 30
local RUN_SPEED = 20 -- studs/s the fake body moves at full input
local FRESH = BotConfig.Difficulties.Fresh
local OWN_PAD = Vector3.new(0, 0, -70)
local ENEMY_PAD = Vector3.new(0, 0, 70)
local START_MAX_UP = 4.8 -- BotBrain's: the nav node under the feet is at most this far above them

local graph = NavGrid.Build({
⇥Shapes = { MapGeometry.fromBox(CFrame.new(0, -2, 0), Vector3.new(160, 4, 160), "Block", true) },
⇥Bounds = { MinX = -80, MaxX = 80, MinY = -10, MaxY = 40, MinZ = -80, MaxZ = 80 },
⇥Pads = { { TeamId = 1, Top = OWN_PAD }, { TeamId = 2, Top = ENEMY_PAD } },
})

local function makeSelf(overrides: { [string]: any }?): any
⇥local me: { [string]: any } = {
⇥⇥Id = 1,
⇥⇥TeamId = 1,
⇥⇥OwnerId = 1,
⇥⇥Feet = Vector3.new(0, 0, -30),
⇥⇥Velocity = Vector3.zero,
⇥⇥Grounded = true,
⇥⇥OnOwnInk = false,
⇥⇥OnGrate = false,
⇥⇥ClimbCapped = false,
⇥⇥Ink = 1,
⇥⇥InkAmount = 100,
⇥⇥Health = 1,
⇥⇥LastDamageAt = -math.huge,
⇥⇥Alive = true,
⇥⇥Active = true,
⇥⇥Scripted = false,
⇥⇥BodyYaw = 0,
⇥⇥Archetype = "Shooter",
⇥⇥Range = 50,
⇥⇥PreferredRange = 35,
⇥⇥DodgeDistance = nil,
⇥⇥ProjectileSpeed = 136,
⇥⇥WeaponBusy = false,
⇥⇥Held = false,
⇥⇥Rolling = false,
⇥⇥Streaming = false,
⇥⇥SpecialId = "",
⇥⇥SpecialReady = false,
⇥⇥SpecialRange = 0,
⇥⇥ActiveSpecial = nil,
⇥⇥SubWeaponId = "",
⇥⇥BombRules = nil,
⇥⇥CanSuperJump = false,
⇥}
⇥local fields: { [string]: any } = overrides or {}
⇥for key, value in fields do
⇥⇥me[key] = value
⇥end
⇥return me
end

local function makeWorld(tactic: string?, enemies: { any }?): any
⇥local list: { any } = enemies or {}
⇥return {
⇥⇥Graph = graph,
⇥⇥Ink = nil,
⇥⇥LineOfSight = function(_from: Vector3, _to: Vector3): boolean
⇥⇥⇥return true
⇥⇥end,
⇥⇥RegionStats = function(_position: Vector3, _radius: number, _owner: number): any
⇥⇥⇥return { Own = 0, Enemy = 0, Empty = 1, Samples = 20 }
⇥⇥end,
⇥⇥Enemies = list,
⇥⇥Lookup = function(id: number): any
⇥⇥⇥for _, candidate in list do
⇥⇥⇥⇥if candidate.Id == id then
⇥⇥⇥⇥⇥return candidate
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥return nil
⇥⇥end,
⇥⇥Others = {},
⇥⇥Teammates = {},
⇥⇥TeammateGoals = {},
⇥⇥OwnPad = OWN_PAD,
⇥⇥EnemyPad = ENEMY_PAD,
⇥⇥EnemyZone = 2,
⇥⇥CanAffordOptional = function(): boolean
⇥⇥⇥return true
⇥⇥end,
⇥⇥OwnerAt = function(_position: Vector3, _normal: Vector3): number
⇥⇥⇥return 0
⇥⇥end,
⇥⇥Objectives = {},
⇥⇥Tactic = tactic,
⇥}
end

local function enemyAt(id: number, feet: Vector3, protected: boolean?): any
⇥return { Id = id, Feet = feet, Velocity = Vector3.zero, Squid = false, Submerged = false, Alive = true, Protected = protected }
end

-- Runs the brain `seconds` with a fake body that follows the move intent; `each` may change the world per tick.
local function simulate(brain: any, me: any, world: any, from: number, seconds: number, each: ((intent: any, now: number) -> ())?)
⇥local steps = math.floor(seconds / DT + 0.5)
⇥for step = 1, steps do
⇥⇥local now = from + step * DT
⇥⇥local intent = BotBrain.Update(brain, DT, me, world, now)
⇥⇥Navigator.Advance(brain.Nav, 10000)
⇥⇥me.Feet += Vector3.new(intent.Move.X, 0, intent.Move.Z) * RUN_SPEED * DT
⇥⇥if each then
⇥⇥⇥each(intent, now)
⇥⇥end
⇥end
end

local function sourceOf(instance: Instance): string?
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("bot quirks (server_match#46)", function()
⇥⇥t.it("are off today; BotService wires the switch (the throw gate, the brain's world flag)", function()
⇥⇥⇥t.expect(BotConfig.QuirkFixes).toBe(false)
⇥⇥⇥local service = ServerScriptService.Server.Services:FindFirstChild("BotService")
⇥⇥⇥local source = if service ~= nil then sourceOf(service) else nil
⇥⇥⇥if source ~= nil then -- readable from Edit-mode runs only
⇥⇥⇥⇥local gate = "BotConfig.QuirkFixes == true and BotActions.BombLocked(actions, id)"
⇥⇥⇥⇥t.expect(string.find(source, gate, 1, true) ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(string.find(source, "world.QuirkFixes = BotConfig.QuirkFixes == true", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("(a) BotActions.BombLocked follows BombService's throw cooldown (ServerTime)", function()
⇥⇥⇥local state: { Now: number, Until: number? } = { Now = 100, Until = nil }
⇥⇥⇥local actions = BotActions.new({
⇥⇥⇥⇥BombService = {
⇥⇥⇥⇥⇥GetGrenadeLockedUntil = function(_self: any, _id: number): number?
⇥⇥⇥⇥⇥⇥return state.Until
⇥⇥⇥⇥⇥end,
⇥⇥⇥⇥},
⇥⇥⇥⇥SpecialService = {},
⇥⇥⇥⇥SuperJumpService = {},
⇥⇥⇥⇥ServerNow = function(): number
⇥⇥⇥⇥⇥return state.Now
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect(BotActions.BombLocked(actions, 7)).toBe(false) -- nothing thrown yet
⇥⇥⇥state.Until = 105
⇥⇥⇥t.expect(BotActions.BombLocked(actions, 7)).toBe(true) -- 5 s of cooldown left
⇥⇥⇥state.Now = 105
⇥⇥⇥t.expect(BotActions.BombLocked(actions, 7)).toBe(false) -- over
⇥⇥⇥local bare = BotActions.new({
⇥⇥⇥⇥BombService = {},
⇥⇥⇥⇥SpecialService = {},
⇥⇥⇥⇥SuperJumpService = {},
⇥⇥⇥⇥ServerNow = function(): number
⇥⇥⇥⇥⇥return 0
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥t.expect(BotActions.BombLocked(bare, 7)).toBe(false) -- no getter: never locked
⇥⇥end)

⇥⇥t.it("(a) without throw rules (what BotService passes while locked) the brain plans no bomb; with them it does", function()
⇥⇥⇥local rules = { MinRange = 20, MaxRange = 56, MinInk = 78, InkCost = 70 }
⇥⇥⇥local cases: { { Rules: any, Expect: boolean } } = { { Rules = rules, Expect = true }, { Rules = nil, Expect = false } }
⇥⇥⇥for _, case in cases do
⇥⇥⇥⇥local brain = BotBrain.new(FRESH, 24, 0)
⇥⇥⇥⇥local me = makeSelf({ Feet = Vector3.new(0, 0, 0), BombRules = case.Rules })
⇥⇥⇥⇥local enemy = enemyAt(2, Vector3.new(0, 0, -34))
⇥⇥⇥⇥local planned = false
⇥⇥⇥⇥simulate(brain, me, makeWorld(nil, { enemy }), 0, 40, function(intent: any)
⇥⇥⇥⇥⇥me.Feet = Vector3.new(0, 0, 0) -- held in place: the target stays in the throw window
⇥⇥⇥⇥⇥if intent.Bomb ~= nil then
⇥⇥⇥⇥⇥⇥planned = true
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end)
⇥⇥⇥⇥t.expect(planned).toBe(case.Expect)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("(b) Turf War: a spawn-protected enemy is engaged today, not with QuirkFixes", function()
⇥⇥⇥local cases: { { Quirks: boolean, Expect: boolean } } = { { Quirks = false, Expect = true }, { Quirks = true, Expect = false } }
⇥⇥⇥for _, case in cases do
⇥⇥⇥⇥local brain = BotBrain.new(FRESH, 51, 0)
⇥⇥⇥⇥local world = makeWorld(nil, { enemyAt(2, Vector3.new(0, 0, 0), true) })
⇥⇥⇥⇥world.QuirkFixes = case.Quirks
⇥⇥⇥⇥simulate(brain, makeSelf({ Feet = Vector3.new(0, 0, -20) }), world, 0, 1.5)
⇥⇥⇥⇥t.expect(brain.Perception.TargetId ~= nil).toBe(case.Expect)
⇥⇥⇥end
⇥⇥⇥-- an enemy without protection is still engaged with QuirkFixes on
⇥⇥⇥local brain = BotBrain.new(FRESH, 51, 0)
⇥⇥⇥local world = makeWorld(nil, { enemyAt(2, Vector3.new(0, 0, 0), false) })
⇥⇥⇥world.QuirkFixes = true
⇥⇥⇥simulate(brain, makeSelf({ Feet = Vector3.new(0, 0, -20) }), world, 0, 1.5)
⇥⇥⇥t.expect(brain.Perception.TargetId).toBe(2)
⇥⇥end)

⇥⇥t.it("(c) Turf War: a bot inside the blocked zone may path out only with QuirkFixes (the tactic modes always could)", function()
⇥⇥⇥local inside = Vector3.new(0, 0, 68) -- next to the enemy pad
⇥⇥⇥t.expect(graph.Zone[NavGrid.Nearest(graph, inside, START_MAX_UP)]).toBe(2)
⇥⇥⇥local me = makeSelf({ Feet = inside })
⇥⇥⇥local world = makeWorld(nil)
⇥⇥⇥t.expect(BotBrain.PathOptions(me, world).BlockedZone).toBe(2) -- today: its searches can never leave
⇥⇥⇥world.QuirkFixes = true
⇥⇥⇥t.expect(BotBrain.PathOptions(me, world).BlockedZone).toBe(0)
⇥⇥⇥-- outside the zone the zone stays blocked either way
⇥⇥⇥local outside = makeSelf({ Feet = Vector3.new(0, 0, 0) })
⇥⇥⇥t.expect(BotBrain.PathOptions(outside, world).BlockedZone).toBe(2)
⇥⇥⇥world.QuirkFixes = false
⇥⇥⇥t.expect(BotBrain.PathOptions(outside, world).BlockedZone).toBe(2)
⇥⇥⇥-- a tactic mode: unchanged (already allowed, Chat 45)
⇥⇥⇥t.expect(BotBrain.PathOptions(me, makeWorld("Deathmatch")).BlockedZone).toBe(0)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "BotQuirks.spec", SPEC),
]
