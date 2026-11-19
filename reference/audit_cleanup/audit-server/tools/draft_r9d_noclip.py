#!/usr/bin/env python3
"""Draft R9D (round 8, ROUND8.md "audit-server" item A4): server_match #50, the noclip part: a server check for movement
through solid walls, behind ValidationConfig.Movement.NoclipCheck (default false = today exactly).

findings/server_match.md #50: "... there is no noclip check" (Library page: Detecting Movement Exploits - Speed Fly Noclip
Teleport). The fall guard (designed) and the spawn token (live check) stay as they are.

With the switch on, MovementValidator.Observe judges continuous client motion (a moving sample at most NoclipMaxGap after
the previous movement; a stall catch-up's straight line is not its path) with a noclip probe the service installs
(SetNoclipProbe): when the straight path from the last validated root position to the new one passes THROUGH solid
geometry, the move is handled exactly like the teleport above it (Movement.Teleport, Medium; pulled back to the last
validated position; a pull-back still travelling is repeated silently; distrusted). Everything the server moves itself is
never judged, through the validator's existing exemptions: grace windows (spawns, server teleports, GrantGrace: knockback,
launches, admin teleports), SetExempt (admin fly), scripted states (CapFor nil: Super Jump, specials) and bots
(ServerDriven). The base-field fence and the teleport check run first, as before.

The geometry rule is pure and testable: MovementValidator.ThroughWall(raycast, origin, target, oppositeDot, minDepth): the
forward cast hits, then either the backward cast from the target hits a face roughly opposite the entry face (through a
wall; a corner or an edge a long chord clipped has adjacent or same-side faces) or finds nothing because the target is
inside the solid, at least minDepth behind the entry face. One cast per judged sample, a second only after a hit.
The service's probe (noclipProbe) runs it on its own MovementEnvironment in the squid form (the squid collider's collision
group: grates and rails never count, nor characters or non-colliding parts; RespectCanCollide, water ignored), at the squid
ball's centre above the feet (every gap a squid fits through is open there; a kid's collider keeps that line clear too).
No allocations per sample (Vector3 values; the hit part's name only on a hit).

Bases: r8/pull (live 02:27Z): MovementValidationService 3271643116, MovementValidator 2660607478, ValidationConfig
1439841537. Spec Audit/Server/NoclipCheck (new, fakes).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9d_noclip.py
"""

NAME = "R9D"
NOTE = "(audit 2026-11-14, round 8: server_match#50 noclip)"
S = "ServerScriptService.Server.Services."

JOBS = [
    (S + "SecurityService.ValidationConfig", "r8/pull", [
        ("⇥⇥FlightPullBack = true,\n",
         "⇥⇥FlightPullBack = true,\n"
         f"⇥⇥-- {NOTE} switch, OFF (false = today: no wall check). true: continuous client\n"
         "⇥⇥-- motion (a moving sample at most NoclipMaxGap after the previous movement: a stall catch-up's straight line is not\n"
         "⇥⇥-- its path) whose straight path passes THROUGH solid geometry is a teleport: reported (Movement.Teleport, Medium) and\n"
         "⇥⇥-- pulled back to the last validated position. Solid = what the squid collider collides with, at the squid ball's\n"
         "⇥⇥-- centre height (grates, rails, characters and non-colliding parts never count); through = the exit face roughly\n"
         "⇥⇥-- opposite the entry face (NoclipOppositeDot: not a corner or an edge a chord clipped), or the path ending at least\n"
         "⇥⇥-- NoclipMinDepth inside the solid. One raycast per judged sample, a second only after a hit. Bots, grace windows,\n"
         "⇥⇥-- exemptions and scripted states: never. A walk-through whose first sample inside lands shallower than\n"
         "⇥⇥-- NoclipMinDepth is missed (the next samples start inside the part, which a raycast does not see).\n"
         "⇥⇥NoclipCheck = false,\n"
         "⇥⇥NoclipMaxGap = 0.25, -- s: a sample at most this long after the previous movement is judged (continuous motion)\n"
         "⇥⇥NoclipOppositeDot = -0.7, -- the entry and exit normals' dot at most this: through a wall\n"
         "⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face\n"),
    ]),
    (S + "MovementValidationService.MovementValidator", "r8/pull", [
        ("⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.\n",
         "⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.\n"
         f"⇥  {NOTE} switch ValidationConfig.Movement.NoclipCheck, OFF:\n"
         "⇥  #50 continuous motion whose straight path passes through solid geometry (SetNoclipProbe; the service's probe is\n"
         "⇥      ThroughWall) is a teleport: reported (Movement.Teleport, Medium) and pulled back. Bots, grace windows,\n"
         "⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.\n"),
        ("export type Fence = (combatantId: CombatantId, position: Vector3) -> boolean\n",
         "export type Fence = (combatantId: CombatantId, position: Vector3) -> boolean\n"
         f"-- {NOTE} true = the straight path between two root positions passes through solid\n"
         "-- geometry (the service: ThroughWall over its squid-collider raycast), with what it hit\n"
         "export type NoclipProbe = (combatantId: CombatantId, from: Vector3, to: Vector3) -> (boolean, string?)\n"
         f"-- {NOTE} a raycast as MovementTypes.Environment has it\n"
         "export type Raycast = (origin: Vector3, direction: Vector3) -> (Vector3?, Vector3?, Instance?)\n"),
        ("⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack\n}\n",
         "⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack\n"
         f"⇥-- {NOTE} NoclipCheck's copy (a spec turns it on) and the probe (SetNoclipProbe)\n"
         "⇥_noclipCheck: boolean,\n"
         "⇥_noclipProbe: NoclipProbe?,\n"
         "}\n"),
        ("⇥⇥_flightPullBack = V.FlightPullBack,\n⇥} :: ValidatorData, MovementValidator)\n",
         "⇥⇥_flightPullBack = V.FlightPullBack,\n"
         f"⇥⇥_noclipCheck = V.NoclipCheck, -- {NOTE}\n"
         "⇥⇥_noclipProbe = nil,\n"
         "⇥} :: ValidatorData, MovementValidator)\n"),
        ("function MovementValidator.SetFence(self: Validator, fence: Fence?)\n⇥self._fence = fence\nend\n",
         "function MovementValidator.SetFence(self: Validator, fence: Fence?)\n⇥self._fence = fence\nend\n"
         "\n"
         f"-- {NOTE} installs (or with nil removes) the probe Observe asks while\n"
         "-- NoclipCheck is on (see the header).\n"
         "function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)\n"
         "⇥self._noclipProbe = probe\n"
         "end\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} Whether the straight path from `origin` to `target` passes\n"
         "⇥THROUGH solid geometry as `raycast` sees it: the forward cast hits, and then either the backward cast from `target`\n"
         "⇥hits a face roughly opposite the entry face (the normals' dot at most `oppositeDot`: through a wall, not a corner or\n"
         "⇥an edge a long chord clipped), or finds nothing because `target` is inside the solid, at least `minDepth` behind the\n"
         "⇥entry face. Returns (true, the hit part's name) or (false, nil). One cast, a second only after a hit.\n"
         "]]\n"
         "function MovementValidator.ThroughWall(\n"
         "⇥raycast: Raycast,\n"
         "⇥origin: Vector3,\n"
         "⇥target: Vector3,\n"
         "⇥oppositeDot: number,\n"
         "⇥minDepth: number\n"
         "): (boolean, string?)\n"
         "⇥local path = target - origin\n"
         "⇥local entry, entryNormal, entryPart = raycast(origin, path)\n"
         "⇥if entry == nil or entryNormal == nil then\n"
         "⇥⇥return false, nil\n"
         "⇥end\n"
         "⇥local exit, exitNormal = raycast(target, -path)\n"
         "⇥local through = false\n"
         "⇥if exit ~= nil and exitNormal ~= nil then\n"
         "⇥⇥through = entryNormal:Dot(exitNormal) <= oppositeDot\n"
         "⇥else\n"
         "⇥⇥through = (target - entry):Dot(-entryNormal) >= minDepth\n"
         "⇥end\n"
         "⇥if not through then\n"
         "⇥⇥return false, nil\n"
         "⇥end\n"
         "⇥local name = if entryPart ~= nil then (entryPart :: any).Name else nil\n"
         "⇥return true, if type(name) == \"string\" then name else \"solid geometry\"\n"
         "end\n"),
        ("⇥⇥-- (2026-10-12) the catch-up after a stall (or a stand): it anchors the speed windows below (Hold: the average\n",
         f"⇥⇥-- {NOTE} ValidationConfig.Movement.NoclipCheck: continuous motion (at most\n"
         "⇥⇥-- NoclipMaxGap after the previous movement; a stall catch-up's straight line is not its path) through solid geometry\n"
         "⇥⇥-- (the probe) is a teleport: reported and pulled back like the one above. Bots: never.\n"
         "⇥⇥local noclipProbe = self._noclipProbe\n"
         "⇥⇥if self._noclipCheck and noclipProbe ~= nil and not track.ServerDriven and still <= V.NoclipMaxGap then\n"
         "⇥⇥⇥local blocked, wall = noclipProbe(id, last.Position, position)\n"
         "⇥⇥⇥if blocked then\n"
         "⇥⇥⇥⇥if pending ~= nil and now < track.CorrectionUntil then\n"
         "⇥⇥⇥⇥⇥return demote, pending -- M1: the client has not received the pull-back yet: pull back again, silently\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥self._report(\n"
         "⇥⇥⇥⇥⇥id,\n"
         "⇥⇥⇥⇥⇥\"Movement.Teleport\",\n"
         "⇥⇥⇥⇥⇥\"Medium\",\n"
         "⇥⇥⇥⇥⇥string.format(\"moved %.1f studs through solid geometry (%s)\", displacement, wall or \"solid geometry\")\n"
         "⇥⇥⇥⇥)\n"
         "⇥⇥⇥⇥track.Correction = last.Position\n"
         "⇥⇥⇥⇥track.CorrectionUntil = now + SECURITY.CorrectionHold\n"
         "⇥⇥⇥⇥track.LastMoveTime = now -- the client moves on from the pull-back target once it has it\n"
         "⇥⇥⇥⇥track.SpeedStrikes = 0\n"
         "⇥⇥⇥⇥track.AirSince = nil\n"
         "⇥⇥⇥⇥track.MoveSpeed = 0\n"
         "⇥⇥⇥⇥track.HoldEnd = -math.huge\n"
         "⇥⇥⇥⇥distrust(track, now)\n"
         "⇥⇥⇥⇥return demote, last.Position\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥⇥-- (2026-10-12) the catch-up after a stall (or a stand): it anchors the speed windows below (Hold: the average\n"),
    ]),
    (S + "MovementValidationService", "r8/pull", [
        ("⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).\n",
         f"⇥{NOTE} ValidationConfig.Movement.NoclipCheck (OFF): the validator's noclip\n"
         "⇥probe (noclipProbe, MovementValidator.ThroughWall): with the switch on, a client move whose path passes through solid\n"
         "⇥geometry is pulled back as a teleport.\n"
         "⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).\n"),
        ("local environment: MovementEnvironment.RobloxEnvironment = nil :: any\n",
         "local environment: MovementEnvironment.RobloxEnvironment = nil :: any\n"
         f"-- {NOTE} the noclip probe's own environment (the squid form)\n"
         "local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any\n"),
        ("local feetOffset = CharacterRig.GetFeetOffset()\n",
         "local feetOffset = CharacterRig.GetFeetOffset()\n"
         f"-- {NOTE} the probe runs at the squid ball's centre above the feet (every gap\n"
         "-- a squid fits through is open at that height): this far from the root (feetOffset above the feet)\n"
         "local SQUID_FORM = CharacterRig.GetFormExtents(\"Squid\")\n"
         "local NOCLIP_LIFT = Vector3.new(0, SQUID_FORM.Bottom + SQUID_FORM.Radius - feetOffset, 0)\n"),
        ("⇥root.AssemblyLinearVelocity = Vector3.zero\n⇥root.CFrame = root.CFrame.Rotation + target\nend\n",
         "⇥root.AssemblyLinearVelocity = Vector3.zero\n⇥root.CFrame = root.CFrame.Rotation + target\nend\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} MovementValidator's noclip probe, asked only while\n"
         "⇥ValidationConfig.Movement.NoclipCheck is on: the straight path between two root positions, at the squid ball's height\n"
         "⇥and with the squid collider's collision group (grates and rails never count, nor characters or non-colliding parts),\n"
         "⇥passes through solid geometry (MovementValidator.ThroughWall). Its own environment: the shared one keeps each\n"
         "⇥sample's form.\n"
         "]]\n"
         "local function noclipProbe(_id: CombatantId, from: Vector3, to: Vector3): (boolean, string?)\n"
         "⇥noclipEnvironment.ApplyForm(\"Squid\") -- a no-op once the squid group is applied\n"
         "⇥return MovementValidator.ThroughWall(\n"
         "⇥⇥noclipEnvironment.Raycast,\n"
         "⇥⇥from + NOCLIP_LIFT,\n"
         "⇥⇥to + NOCLIP_LIFT,\n"
         "⇥⇥V.NoclipOppositeDot,\n"
         "⇥⇥V.NoclipMinDepth\n"
         "⇥)\n"
         "end\n"),
        ("⇥environment = MovementEnvironment.new({})\n",
         "⇥environment = MovementEnvironment.new({})\n"
         f"⇥-- {NOTE} the probe (the validator asks it only while NoclipCheck is on)\n"
         "⇥noclipEnvironment = MovementEnvironment.new({})\n"
         "⇥validator:SetNoclipProbe(noclipProbe)\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (audit 2026-11-14, round 8: server_match#50, the noclip part): a server check for movement through solid
-- walls, behind ValidationConfig.Movement.NoclipCheck (default false = today: no wall check). On: continuous client motion
-- (at most NoclipMaxGap after the previous movement) whose straight path passes through solid geometry (the validator's
-- noclip probe; the service: MovementValidator.ThroughWall over a squid-collider raycast) is a teleport: reported
-- (Movement.Teleport, Medium) and pulled back to the last validated position. Grace windows, exemptions, scripted states
-- and bots are never judged; a stall catch-up's straight line is not its path. The validator runs on fakes (its own copy
-- of the switch: the config is frozen); ThroughWall on a fake box world (axis-aligned boxes; an Excluded box stands for
-- what the squid collider passes: grates, characters, non-colliding parts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local TICK = 1 / 30
local ID = 7
local Y = 3
local WALL_X = 10.25 -- the probe fake's wall: a move crossing x = WALL_X goes through it (off the 0.5-stud sample grid)

type Report = { Category: string, Severity: MovementValidator.Severity, Detail: string }
type Box = { Min: Vector3, Max: Vector3, Name: string, Excluded: boolean? }

local function groundSample(time: number): MovementValidator.Sample
⇥return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

-- This validator's own copy of the frozen config's switch.
local function setSwitch(object: any, on: boolean)
⇥object._noclipCheck = on
end

local function newValidator(): (MovementValidator.Validator, { Report })
⇥local reports: { Report } = {}
⇥local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, detail: string)
⇥⇥table.insert(reports, { Category = category, Severity = severity, Detail = detail })
⇥end)
⇥return validator, reports
end

-- A validator with the switch `on` and a probe that blocks every move crossing x = WALL_X; probes[1] counts its calls.
local function setup(on: boolean): (MovementValidator.Validator, { Report }, { number })
⇥local validator, reports = newValidator()
⇥local probes = { 0 }
⇥validator:SetNoclipProbe(function(_id: number, from: Vector3, to: Vector3): (boolean, string?)
⇥⇥probes[1] += 1
⇥⇥if (from.X - WALL_X) * (to.X - WALL_X) < 0 then
⇥⇥⇥return true, "FakeWall"
⇥⇥end
⇥⇥return false, nil
⇥end)
⇥setSwitch(validator, on)
⇥return validator, reports, probes
end

local function count(reports: { Report }, category: string): number
⇥local n = 0
⇥for _, report in reports do
⇥⇥if report.Category == category then
⇥⇥⇥n += 1
⇥⇥end
⇥end
⇥return n
end

-- Moves along +X at `speed` (studs/s; negative: -X) for `seconds` in `state` from `start` at `time`, grounded samples, and
-- stops at the first pull-back. Returns (the last position, the time, the pull-back target or nil).
local function run(
⇥validator: MovementValidator.Validator,
⇥state: number,
⇥speed: number,
⇥seconds: number,
⇥start: Vector3,
⇥time: number
): (Vector3, number, Vector3?)
⇥local position = start
⇥for _ = 1, math.floor(seconds / TICK + 0.5) do
⇥⇥time += TICK
⇥⇥position += Vector3.new(speed * TICK, 0, 0)
⇥⇥local _, back = validator:Observe(ID, time, position, groundSample(time), state)
⇥⇥if back ~= nil then
⇥⇥⇥return position, time, back
⇥⇥end
⇥end
⇥return position, time, nil
end

local function component(v: Vector3, axis: number): number
⇥return if axis == 1 then v.X elseif axis == 2 then v.Y else v.Z
end

local function axisVector(axis: number, sign: number): Vector3
⇥return if axis == 1 then Vector3.new(sign, 0, 0) elseif axis == 2 then Vector3.new(0, sign, 0) else Vector3.new(0, 0, sign)
end

local function inside(box: Box, p: Vector3): boolean
⇥for axis = 1, 3 do
⇥⇥local value = component(p, axis)
⇥⇥if not (value > component(box.Min, axis) and value < component(box.Max, axis)) then
⇥⇥⇥return false
⇥⇥end
⇥end
⇥return true
end

-- A raycast over axis-aligned boxes like Workspace:Raycast: the nearest face the ray ENTERS within its length; a box the
-- origin is inside is not seen (nor an Excluded one).
local function boxRaycast(boxes: { Box }): MovementValidator.Raycast
⇥return function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
⇥⇥local bestT, bestNormal, bestBox = math.huge, nil :: Vector3?, nil :: Box?
⇥⇥for _, box in boxes do
⇥⇥⇥if box.Excluded == true or inside(box, origin) then
⇥⇥⇥⇥continue
⇥⇥⇥end
⇥⇥⇥local tNear, tFar = 0, 1
⇥⇥⇥local normal: Vector3? = nil
⇥⇥⇥local hit = true
⇥⇥⇥for axis = 1, 3 do
⇥⇥⇥⇥local o, d = component(origin, axis), component(direction, axis)
⇥⇥⇥⇥local lo, hi = component(box.Min, axis), component(box.Max, axis)
⇥⇥⇥⇥if math.abs(d) < 1e-9 then
⇥⇥⇥⇥⇥if o < lo or o > hi then
⇥⇥⇥⇥⇥⇥hit = false
⇥⇥⇥⇥⇥⇥break
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥local t1, t2 = (lo - o) / d, (hi - o) / d
⇥⇥⇥⇥⇥local sign = -1 -- entering through the low face: the normal points down the axis
⇥⇥⇥⇥⇥if t1 > t2 then
⇥⇥⇥⇥⇥⇥t1, t2 = t2, t1
⇥⇥⇥⇥⇥⇥sign = 1
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥if t1 > tNear then
⇥⇥⇥⇥⇥⇥tNear = t1
⇥⇥⇥⇥⇥⇥normal = axisVector(axis, sign)
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥tFar = math.min(tFar, t2)
⇥⇥⇥⇥⇥if tNear > tFar then
⇥⇥⇥⇥⇥⇥hit = false
⇥⇥⇥⇥⇥⇥break
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if hit and normal ~= nil and tNear < bestT then
⇥⇥⇥⇥bestT, bestNormal, bestBox = tNear, normal, box
⇥⇥⇥end
⇥⇥end
⇥⇥if bestBox == nil then
⇥⇥⇥return nil, nil, nil
⇥⇥end
⇥⇥return origin + direction * bestT, bestNormal, (bestBox :: any) :: Instance
⇥end
end

local function through(raycast: MovementValidator.Raycast, from: Vector3, to: Vector3): (boolean, string?)
⇥return MovementValidator.ThroughWall(raycast, from, to, V.NoclipOppositeDot, V.NoclipMinDepth)
end

local function sourceOf(instance: Instance): string?
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("the noclip check (server_match#50)", function()
⇥⇥t.it("is off today; a validator copies the switch; the service installs its probe", function()
⇥⇥⇥t.expect(V.NoclipCheck).toBe(false)
⇥⇥⇥local validator: any = (newValidator())
⇥⇥⇥t.expect(validator._noclipCheck).toBe(false)
⇥⇥⇥t.expect(validator._noclipProbe).toBeNil()
⇥⇥⇥t.expect(V.NoclipMaxGap > TICK).toBe(true)
⇥⇥⇥local service = Services:FindFirstChild("MovementValidationService")
⇥⇥⇥local source = if service ~= nil then sourceOf(service) else nil
⇥⇥⇥if source ~= nil then -- readable from Edit-mode runs only
⇥⇥⇥⇥t.expect(string.find(source, "validator:SetNoclipProbe(noclipProbe)", 1, true) ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(string.find(source, "MovementValidator.ThroughWall(", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("OFF (today): a move through a wall is accepted as before; the probe is never asked", function()
⇥⇥⇥local validator, reports, probes = setup(false)
⇥⇥⇥local position, _, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0) -- 15 studs: crosses x = WALL_X
⇥⇥⇥t.expect(back).toBeNil()
⇥⇥⇥t.expect(position.X > WALL_X).toBe(true)
⇥⇥⇥t.expect(#reports).toBe(0)
⇥⇥⇥t.expect(probes[1]).toBe(0)
⇥⇥end)

⇥⇥t.it("ON: a move through a wall is reported (Movement.Teleport, Medium) and pulled back; still beyond it: again, silently", function()
⇥⇥⇥local validator, reports = setup(true)
⇥⇥⇥local position, time, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0)
⇥⇥⇥t.expect(back).never.toBeNil()
⇥⇥⇥local target = back :: Vector3
⇥⇥⇥t.expect(target.X < WALL_X).toBe(true) -- the last validated position, on its own side
⇥⇥⇥t.expect(position.X > WALL_X).toBe(true)
⇥⇥⇥t.expect(#reports).toBe(1)
⇥⇥⇥t.expect(reports[1].Category).toBe("Movement.Teleport")
⇥⇥⇥t.expect(reports[1].Severity).toBe("Medium")
⇥⇥⇥t.expect(string.find(reports[1].Detail, "FakeWall", 1, true) ~= nil).toBe(true)
⇥⇥⇥t.expect(validator:GetValidatedPosition(ID)).toBe(target)
⇥⇥⇥t.expect(validator:IsTrusted(ID, time)).toBe(false)
⇥⇥⇥-- the client has not received it yet: still beyond the wall, pulled back again without a new report
⇥⇥⇥time += TICK
⇥⇥⇥local _, again = validator:Observe(ID, time, position, groundSample(time), Id.KidGround)
⇥⇥⇥t.expect(again).toBe(target)
⇥⇥⇥t.expect(#reports).toBe(1)
⇥⇥⇥-- it has it: walking away from the wall on its own side, nothing more
⇥⇥⇥local _, _, later = run(validator, Id.KidGround, -10, 1, target, time)
⇥⇥⇥t.expect(later).toBeNil()
⇥⇥⇥t.expect(#reports).toBe(1)
⇥⇥end)

⇥⇥t.it("ON: open ground passes; a stall catch-up and a bot are never judged", function()
⇥⇥⇥local open, openReports, openProbes = setup(true)
⇥⇥⇥local _, _, openBack = run(open, Id.KidGround, 15, 0.6, Vector3.new(0, Y, 0), 0) -- 9 studs: short of x = WALL_X
⇥⇥⇥t.expect(openBack).toBeNil()
⇥⇥⇥t.expect(#openReports).toBe(0)
⇥⇥⇥t.expect(openProbes[1] > 0).toBe(true) -- every moving sample was asked
⇥⇥⇥-- a replication stall: frozen while moving for 0.5 s (more than NoclipMaxGap), then the whole stall's motion at once
⇥⇥⇥local stall, stallReports, stallProbes = setup(true)
⇥⇥⇥local at, time = run(stall, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0) -- at x = 7.5, moving
⇥⇥⇥for _ = 1, 15 do
⇥⇥⇥⇥time += TICK
⇥⇥⇥⇥stall:Observe(ID, time, at, groundSample(time), Id.KidGround)
⇥⇥⇥end
⇥⇥⇥local asked = stallProbes[1]
⇥⇥⇥time += TICK
⇥⇥⇥local _, caught = stall:Observe(ID, time, at + Vector3.new(7.5, 0, 0), groundSample(time), Id.KidGround) -- to x = 15
⇥⇥⇥t.expect(caught).toBeNil()
⇥⇥⇥t.expect(count(stallReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(stallProbes[1]).toBe(asked) -- not asked: its straight line is not its path
⇥⇥⇥-- a bot (server-driven): never asked, never pulled back
⇥⇥⇥local bot, botReports, botProbes = setup(true)
⇥⇥⇥bot:SetServerDriven(ID, true, 0)
⇥⇥⇥local _, _, botBack = run(bot, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0)
⇥⇥⇥t.expect(botBack).toBeNil()
⇥⇥⇥t.expect(count(botReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(botProbes[1]).toBe(0)
⇥⇥end)

⇥⇥t.it("ON: what the server moves is never judged: a grace window, an admin exemption, a scripted state", function()
⇥⇥⇥-- GrantGrace (a server teleport, knockback, a launch): through the wall inside the grace
⇥⇥⇥local graced, gracedReports, gracedProbes = setup(true)
⇥⇥⇥local at, time = run(graced, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0) -- x = 7.5
⇥⇥⇥local asked = gracedProbes[1]
⇥⇥⇥graced:GrantGrace(ID, 1, time)
⇥⇥⇥local _, _, back = run(graced, Id.KidGround, 15, 0.5, at, time)
⇥⇥⇥t.expect(back).toBeNil()
⇥⇥⇥t.expect(count(gracedReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(gracedProbes[1]).toBe(asked)
⇥⇥⇥-- an admin exemption (fly)
⇥⇥⇥local exempt, exemptReports, exemptProbes = setup(true)
⇥⇥⇥local eAt, eTime = run(exempt, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0)
⇥⇥⇥local eAsked = exemptProbes[1]
⇥⇥⇥exempt:SetExempt(ID, true, "AdminFly", eTime)
⇥⇥⇥local _, _, eBack = run(exempt, Id.KidGround, 15, 0.5, eAt, eTime)
⇥⇥⇥t.expect(eBack).toBeNil()
⇥⇥⇥t.expect(count(exemptReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(exemptProbes[1]).toBe(eAsked)
⇥⇥⇥-- a scripted state (a super jump flight)
⇥⇥⇥local scripted, scriptedReports, scriptedProbes = setup(true)
⇥⇥⇥local sAt, sTime = run(scripted, Id.KidGround, 15, 0.5, Vector3.new(0, Y, 0), 0)
⇥⇥⇥local sAsked = scriptedProbes[1]
⇥⇥⇥local _, _, sBack = run(scripted, Id.SuperJumpTravel, 15, 0.5, sAt, sTime)
⇥⇥⇥t.expect(sBack).toBeNil()
⇥⇥⇥t.expect(count(scriptedReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(scriptedProbes[1]).toBe(sAsked)
⇥⇥end)
⇥end)

⇥t.describe("MovementValidator.ThroughWall (the service's probe rule)", function()
⇥⇥local wall = boxRaycast({ { Min = Vector3.new(10, -50, -50), Max = Vector3.new(11, 50, 50), Name = "Wall" } })

⇥⇥t.it("through a wall, obliquely, through two overlapping parts, or ending inside the solid: a wall", function()
⇥⇥⇥local hit, name = through(wall, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0))
⇥⇥⇥t.expect(hit).toBe(true)
⇥⇥⇥t.expect(name).toBe("Wall")
⇥⇥⇥t.expect((through(wall, Vector3.new(9, Y, -1), Vector3.new(12, Y, 1.5)))).toBe(true)
⇥⇥⇥local double = boxRaycast({
⇥⇥⇥⇥{ Min = Vector3.new(10, -50, -50), Max = Vector3.new(10.6, 50, 50), Name = "A" },
⇥⇥⇥⇥{ Min = Vector3.new(10.4, -50, -50), Max = Vector3.new(11, 50, 50), Name = "B" },
⇥⇥⇥})
⇥⇥⇥t.expect((through(double, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0)))).toBe(true)
⇥⇥⇥-- ending inside: at least NoclipMinDepth behind the entry face counts, a shallower graze does not
⇥⇥⇥t.expect((through(wall, Vector3.new(9, Y, 0), Vector3.new(10 + V.NoclipMinDepth + 0.1, Y, 0)))).toBe(true)
⇥⇥⇥t.expect((through(wall, Vector3.new(9, Y, 0), Vector3.new(10 + V.NoclipMinDepth * 0.5, Y, 0)))).toBe(false)
⇥⇥end)

⇥⇥t.it("open ground, a corner a chord clipped, a path along a wall and excluded geometry: not a wall", function()
⇥⇥⇥t.expect((through(boxRaycast({}), Vector3.new(0, Y, 0), Vector3.new(5, Y, 0)))).toBe(false)
⇥⇥⇥-- a pillar's corner at the origin (x >= 0, z >= 0 solid): the chord around it enters one face, leaves an adjacent one
⇥⇥⇥local pillar = boxRaycast({ { Min = Vector3.new(0, -50, 0), Max = Vector3.new(20, 50, 20), Name = "Pillar" } })
⇥⇥⇥t.expect((through(pillar, Vector3.new(1.5, Y, -0.5), Vector3.new(-0.5, Y, 1.5)))).toBe(false)
⇥⇥⇥t.expect((through(wall, Vector3.new(9, Y, -5), Vector3.new(9, Y, 5)))).toBe(false)
⇥⇥⇥-- what the squid collider passes (a grate, another character, a non-colliding part): its raycast never sees it
⇥⇥⇥local grate = boxRaycast({ { Min = Vector3.new(10, -50, -50), Max = Vector3.new(11, 50, 50), Name = "Grate", Excluded = true } })
⇥⇥⇥t.expect((through(grate, Vector3.new(9, Y, 0), Vector3.new(12, Y, 0)))).toBe(false)
⇥⇥end)

⇥⇥t.it("ON with ThroughWall as the probe: walking into a wall is pulled back; walking along it is not", function()
⇥⇥⇥local world = boxRaycast({ { Min = Vector3.new(WALL_X, -50, -50), Max = Vector3.new(WALL_X + 1, 50, 50), Name = "Wall" } })
⇥⇥⇥local function probe(_id: number, from: Vector3, to: Vector3): (boolean, string?)
⇥⇥⇥⇥return through(world, from, to)
⇥⇥⇥end
⇥⇥⇥local validator, reports = newValidator()
⇥⇥⇥validator:SetNoclipProbe(probe)
⇥⇥⇥setSwitch(validator, true)
⇥⇥⇥local _, _, back = run(validator, Id.KidGround, 15, 1, Vector3.new(0, Y, 0), 0) -- 0.5 studs a sample: the first one inside
⇥⇥⇥t.expect(back).never.toBeNil()
⇥⇥⇥t.expect(((back :: Vector3).X < WALL_X)).toBe(true)
⇥⇥⇥t.expect(count(reports, "Movement.Teleport")).toBe(1)
⇥⇥⇥local along, alongReports = newValidator()
⇥⇥⇥along:SetNoclipProbe(probe)
⇥⇥⇥setSwitch(along, true)
⇥⇥⇥local position = Vector3.new(WALL_X - 2, Y, -10)
⇥⇥⇥local time = 0
⇥⇥⇥for _ = 1, 45 do -- 1.5 s along +Z beside the wall
⇥⇥⇥⇥time += TICK
⇥⇥⇥⇥position += Vector3.new(0, 0, 0.5)
⇥⇥⇥⇥local _, alongBack = along:Observe(ID, time, position, groundSample(time), Id.KidGround)
⇥⇥⇥⇥t.expect(alongBack).toBeNil()
⇥⇥⇥end
⇥⇥⇥t.expect(#alongReports).toBe(0)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "NoclipCheck.spec", SPEC),
]
