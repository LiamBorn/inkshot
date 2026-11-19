#!/usr/bin/env python3
"""Draft D3 (overnight decision 8, 2026-11-13): server_match #19 #22 #23, each behind its own switch, all ON.

#19 MovementValidator: a spawn's Reset (untilGrounded: players) keeps the spawn point (SpawnAnchor + time). In a grace
    window a move past the teleport budget measured from that point over the WHOLE time since the spawn (uncapped:
    _teleportRatio's new `since` argument) is a Medium Movement.Teleport, pulled back to the point (silently again while
    the pull-back is pending, like M1). Locked states and exemptions move the point along (a super jump right after
    spawning); a jump-pad launch sample is judged first and moves it only when it fits (a teleport into a pad column,
    which notePads sanctions, is still caught); GrantGrace (server moves) and non-spawn Resets drop it (today's grace
    then). Bots have no point. Switch ValidationConfig.Movement.GracePullBack.
#22 MovementValidator: FlightStrikes (reset by a grounded sample and by Reset) + LastGroundedPosition (grounded samples
    that passed the checks; seeded with the spawn point, cleared by a non-spawn Reset). The second Movement.Flight
    report pulls the root back there; never a ServerDriven track (bots). Switch ValidationConfig.Movement.FlightPullBack.
    Both pull-backs share pullBackTo (the target becomes the history, pending CorrectionHold, distrusted).
#23 RespawnModel: an abandoned flight (eliminated while Awaiting, or back with Life ~= FlightLife and no character seen)
    calls the optional env.CancelSpawn; the Adapter wires it to the new CharacterService:CancelSpawn (clears
    pendingSpawns, marks the player; its late character is removed on arrival unless a newer SpawnCharacter came).
    Switch RespawnModel CANCEL_ABANDONED_SPAWNS (copied to the model as _cancelAbandoned).
The validator / model keep a copy of their switch per instance (the configs are deep-frozen), so the new spec checks
each fix ON and OFF without touching shared state.
+ new spec Audit/Server/MovementPullBacks.spec
Bases: after/ (MovementValidator 4141288668, ValidationConfig 4233862557); pull/ (RespawnModel, RespawnService.Adapter,
CharacterService: no newer copy anywhere).
"""

NAME = "D3"
S = "ServerScriptService.Server.Services."

MOVEMENT_VALIDATOR = [
    # header
    ("⇥  M3  KidHeadroomNear: room for the kid body above a squid that asks to become a kid.\n",
     """⇥  M3  KidHeadroomNear: room for the kid body above a squid that asks to become a kid.
⇥  (audit 2026-11-13, decision 8; switches ValidationConfig.Movement.GracePullBack / FlightPullBack, ON in WIP)
⇥  #19 a spawn's grace is judged from the spawn point: a move past the budget for the whole time since the spawn is a
⇥      teleport, pulled back there (a scripted state or an exemption moves the point along; a jump-pad arc that fits too).
⇥  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.
"""),
    # Track type
    ("⇥HoldPosition: Vector3,\n}\n",
     """⇥HoldPosition: Vector3,
⇥-- (audit 2026-11-13, decision 8)
⇥SpawnAnchor: Vector3?, -- server_match#19: a spawn's point, its grace is judged from it (nil: none)
⇥SpawnAnchorTime: number, -- ... the time it holds from
⇥FlightStrikes: number, -- server_match#22: flight reports since the server last saw the character grounded
⇥LastGroundedPosition: Vector3?, -- ... the root at the latest grounded sample that passed the checks (or the spawn point)
}
"""),
    # ValidatorData type
    ("⇥_fenceReports: { [CombatantId]: number }, -- last Movement.BaseField report per combatant\n}\n",
     """⇥_fenceReports: { [CombatantId]: number }, -- last Movement.BaseField report per combatant
⇥-- (audit 2026-11-13, decision 8) this validator's copy of the ValidationConfig.Movement switches (a spec turns one off)
⇥_gracePullBack: boolean, -- server_match#19 GracePullBack
⇥_flightPullBack: boolean, -- server_match#22 FlightPullBack
}
"""),
    # new()
    ("⇥return setmetatable({ _report = report, _tracks = {}, _fence = nil, _fenceReports = {} } :: ValidatorData, MovementValidator)\n",
     """⇥return setmetatable({
⇥⇥_report = report,
⇥⇥_tracks = {},
⇥⇥_fence = nil,
⇥⇥_fenceReports = {},
⇥⇥_gracePullBack = V.GracePullBack, -- (audit 2026-11-13, decision 8)
⇥⇥_flightPullBack = V.FlightPullBack,
⇥} :: ValidatorData, MovementValidator)
"""),
    # _track
    ("⇥⇥⇥HoldPosition = Vector3.zero,\n⇥⇥}\n",
     """⇥⇥⇥HoldPosition = Vector3.zero,
⇥⇥⇥SpawnAnchor = nil, -- (audit 2026-11-13, decision 8)
⇥⇥⇥SpawnAnchorTime = now,
⇥⇥⇥FlightStrikes = 0,
⇥⇥⇥LastGroundedPosition = nil,
⇥⇥}
"""),
    # Reset
    ("⇥track.HostileSince = nil\n⇥if grace ~= nil and grace > 0 then\n",
     """⇥track.HostileSince = nil
⇥-- (audit 2026-11-13, decision 8, server_match#19 #22) a spawn's point: its grace is judged from it, and it is the first
⇥-- flight pull-back target; a server move or a hand-back has none
⇥track.SpawnAnchor = if untilGrounded == true then position else nil
⇥track.SpawnAnchorTime = now
⇥track.LastGroundedPosition = track.SpawnAnchor
⇥track.FlightStrikes = 0
⇥if grace ~= nil and grace > 0 then
"""),
    # GrantGrace
    ("⇥local track = self:_track(id, now)\n⇥track.GraceUntil = math.max(track.GraceUntil, now + seconds)\nend\n",
     """⇥local track = self:_track(id, now)
⇥track.GraceUntil = math.max(track.GraceUntil, now + seconds)
⇥track.SpawnAnchor = nil -- (audit 2026-11-13, decision 8, server_match#19) a server move: this grace is not judged
end
"""),
    # _teleportRatio: the elapsed time can be given (uncapped)
    ("⇥to: Vector3,\n⇥stallCap: number?\n): (number, string)\n⇥local elapsed = math.min(math.max(now - track.LastMoveTime, 0), stallCap or V.MaxStall)\n",
     """⇥to: Vector3,
⇥stallCap: number?,
⇥since: number? -- (audit 2026-11-13, decision 8, server_match#19) the elapsed time itself (uncapped), else the rule above
): (number, string)
⇥local elapsed = if since ~= nil then math.max(since, 0) else math.min(math.max(now - track.LastMoveTime, 0), stallCap or V.MaxStall)
"""),
    # pullBackTo (after distrust)
    ("⇥track.DropUntil = math.max(track.DropUntil, now + SECURITY.DistrustSeconds)\nend\n",
     """⇥track.DropUntil = math.max(track.DropUntil, now + SECURITY.DistrustSeconds)
end

-- (audit 2026-11-13, decision 8, server_match#19 #22) pulls back to `target`: it becomes the history (the last validated
-- position) and stays pending for CorrectionHold; distrusted (a carried flag drops)
local function pullBackTo(track: Track, now: number, target: Vector3)
⇥track.Correction = target
⇥track.CorrectionUntil = now + SECURITY.CorrectionHold
⇥table.clear(track.Points)
⇥table.insert(track.Points, { Time = now, Position = target })
⇥track.LastMoveTime = now
⇥track.SpeedStrikes = 0
⇥track.AirSince = nil
⇥track.MoveSpeed = 0
⇥track.HoldEnd = -math.huge
⇥distrust(track, now)
end
"""),
    # Observe: the ground ends a flight streak
    ("⇥⇥track.GroundedSince = track.GroundedSince or now\n",
     "⇥⇥track.GroundedSince = track.GroundedSince or now\n"
     "⇥⇥track.FlightStrikes = 0 -- (audit 2026-11-13, decision 8, server_match#22) the ground ends a flight streak\n"),
    # Observe: #19 in the grace branch
    ("⇥if exempt(track, now) or last == nil then\n",
     """⇥if exempt(track, now) or last == nil then
⇥⇥-- (audit 2026-11-13, decision 8, server_match#19) a spawn's grace is still judged from the spawn point: a move past
⇥⇥-- the budget for the whole time since then (uncapped: a join-time hang catches up) is a teleport, pulled back to
⇥⇥-- it. A scripted state or an exemption moves the body itself: the point follows it (a jump-pad arc that fits too).
⇥⇥local anchor = track.SpawnAnchor
⇥⇥if anchor ~= nil and self._gracePullBack then
⇥⇥⇥if next(track.Exempt) ~= nil or MovementValidator.CapFor(track.State) == nil then
⇥⇥⇥⇥track.SpawnAnchor = position
⇥⇥⇥⇥track.SpawnAnchorTime = now
⇥⇥⇥elseif now < track.GraceUntil then
⇥⇥⇥⇥local ratio, detail = self:_teleportRatio(track, id, now, anchor, position, nil, now - track.SpawnAnchorTime)
⇥⇥⇥⇥if ratio > 1 then
⇥⇥⇥⇥⇥local pending = track.Correction
⇥⇥⇥⇥⇥if pending ~= nil and now < track.CorrectionUntil then
⇥⇥⇥⇥⇥⇥return demote, pending -- M1: the client has not received it yet: pulled back again, silently
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥self._report(id, "Movement.Teleport", "Medium", detail .. " from the spawn point: pulled back")
⇥⇥⇥⇥⇥pullBackTo(track, now, anchor)
⇥⇥⇥⇥⇥track.SpawnAnchorTime = now -- the client moves on from the spawn point once it has it
⇥⇥⇥⇥⇥return demote, anchor
⇥⇥⇥⇥elseif now < track.LaunchUntil then
⇥⇥⇥⇥⇥track.SpawnAnchor = position -- (jump pads) the launch budget is spent along the arc, not after it
⇥⇥⇥⇥⇥track.SpawnAnchorTime = now
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
"""),
    # Observe: the last grounded position (a sample that passed every check above)
    ("⇥-- Flight: hovering well above the ground without falling.\n⇥local profile = CharacterState.GetInfo(state).Speed\n",
     """⇥if sample.Grounded then
⇥⇥track.LastGroundedPosition = position -- (audit 2026-11-13, decision 8, server_match#22) the flight pull-back target
⇥end
⇥-- Flight: hovering well above the ground without falling.
⇥local profile = CharacterState.GetInfo(state).Speed
"""),
    # Observe: #22 the second flight report pulls back
    ("⇥⇥⇥⇥distrust(track, now) -- M1\n⇥⇥⇥end\n⇥⇥⇥track.AirSince = now\n",
     """⇥⇥⇥⇥distrust(track, now) -- M1
⇥⇥⇥⇥-- (audit 2026-11-13, decision 8, server_match#22) the second report without touching the ground pulls the root
⇥⇥⇥⇥-- back to its last grounded position (bots: never)
⇥⇥⇥⇥track.FlightStrikes += 1
⇥⇥⇥⇥local grounded = track.LastGroundedPosition
⇥⇥⇥⇥if self._flightPullBack and track.FlightStrikes >= 2 and grounded ~= nil and not track.ServerDriven then
⇥⇥⇥⇥⇥pullBackTo(track, now, grounded)
⇥⇥⇥⇥⇥return demote, grounded
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥track.AirSince = now
"""),
]

VALIDATION_CONFIG = [
    ("⇥⇥SpawnGraceTail = 0.3,\n",
     """⇥⇥SpawnGraceTail = 0.3,
⇥⇥-- (audit 2026-11-13, decision 8) switches, ON (false = before; bots are never pulled back):
⇥⇥-- server_match#19: a move inside a spawn's grace past the budget measured from the spawn point (over the whole time
⇥⇥-- since the spawn) is a teleport, pulled back to the spawn point (it was only distrusted: one free teleport per life)
⇥⇥GracePullBack = true,
⇥⇥-- server_match#22: a second flight report without touching the ground pulls back to the last grounded position
⇥⇥-- (flight was only reported and distrusted)
⇥⇥FlightPullBack = true,
"""),
]

RESPAWN_MODEL = [
    # header
    ("⇥Owner: Chat 08 (safe spawns: Chat 46).\n",
     """⇥  * (audit 2026-11-13, decision 8, server_match#23; switch CANCEL_ABANDONED_SPAWNS) A flight abandoned by a death
⇥    (awaiting its character, or back without one after the life ended) cancels its spawn through the optional
⇥    CancelSpawn: a player's late character never attaches (it stays Dead until the respawn already scheduled).
⇥Owner: Chat 08 (safe spawns: Chat 46).
"""),
    # Environment
    ("⇥FastRespawn: ((id: CombatantId) -> number?)?,\n\n⇥-- DamageService\n",
     """⇥FastRespawn: ((id: CombatantId) -> number?)?,
⇥-- (audit 2026-11-13, decision 8, server_match#23) Optional: the flight was abandoned (its life ended while the
⇥-- character loaded): a player's late character must not attach (CharacterService:CancelSpawn). nil = no cancel.
⇥CancelSpawn: ((id: CombatantId) -> ())?,

⇥-- DamageService
"""),
    # ModelData
    ("⇥_destroyed: boolean,\n}\n",
     """⇥_destroyed: boolean,
⇥_cancelAbandoned: boolean, -- (audit 2026-11-13, decision 8, server_match#23) CANCEL_ABANDONED_SPAWNS (a spec turns it off)
}
"""),
    # the switch
    ("local ATTRIBUTES = Keys.CombatantAttributes\n",
     """local ATTRIBUTES = Keys.CombatantAttributes
-- (audit 2026-11-13, decision 8, server_match#23) switch: an abandoned spawn flight cancels its character (false = before:
-- a player's late character still attached and made the dead player alive, without spawn protection)
local CANCEL_ABANDONED_SPAWNS = true
"""),
    # new()
    ("⇥⇥_destroyed = false,\n⇥} :: ModelData, RespawnModel)\n",
     "⇥⇥_destroyed = false,\n⇥⇥_cancelAbandoned = CANCEL_ABANDONED_SPAWNS,\n⇥} :: ModelData, RespawnModel)\n"),
    # _cancelSpawn
    ("function RespawnModel._onEliminated(self: RespawnModel, id: CombatantId)\n",
     """-- (audit 2026-11-13, decision 8, server_match#23) The abandoned flight's character must not attach when it arrives (a
-- player's loads asynchronously): the environment's optional CancelSpawn. Errors are logged.
function RespawnModel._cancelSpawn(self: RespawnModel, entry: Entry)
⇥local cancel = self._env.CancelSpawn
⇥if cancel == nil or not self._cancelAbandoned then
⇥⇥return
⇥end
⇥local ok, problem = pcall(cancel, entry.Id)
⇥if not ok then
⇥⇥self._log:Warn("cancelling the spawn of combatant %d failed (%s)", entry.Id, tostring(problem))
⇥end
end

function RespawnModel._onEliminated(self: RespawnModel, id: CombatantId)
"""),
    # _onEliminated while Awaiting
    ("⇥⇥entry.Phase = \"Idle\" -- the character we were waiting for no longer starts a life\n⇥end\n",
     """⇥⇥entry.Phase = "Idle" -- the character we were waiting for no longer starts a life
⇥⇥self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) nor attaches when it arrives
⇥end
"""),
    # _onReturned after the life ended
    ("⇥⇥entry.PutBack = false\n⇥⇥self:_publish(entry)\n⇥⇥self:_afterFlight(entry)\n",
     """⇥⇥entry.PutBack = false
⇥⇥if not entry.SawCharacter then
⇥⇥⇥self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) a character still loading never attaches
⇥⇥end
⇥⇥self:_publish(entry)
⇥⇥self:_afterFlight(entry)
"""),
]

RESPAWN_ADAPTER = [
    ("⇥⇥DespawnCharacter = function(id: CombatantId)\n⇥⇥⇥characters:DespawnCharacter(id)\n⇥⇥end,\n",
     """⇥⇥DespawnCharacter = function(id: CombatantId)
⇥⇥⇥characters:DespawnCharacter(id)
⇥⇥end,
⇥⇥-- (audit 2026-11-13, decision 8, server_match#23) an abandoned flight's late character never attaches
⇥⇥CancelSpawn = function(id: CombatantId)
⇥⇥⇥characters:CancelSpawn(id)
⇥⇥end,
"""),
    ("⇥DespawnCharacter = true,\n",
     "⇥DespawnCharacter = true,\n⇥CancelSpawn = true, -- (audit 2026-11-13, decision 8, server_match#23)\n"),
]

CHARACTER_SERVICE = [
    ("local pendingSpawns: { [CombatantId]: CFrame } = {}\n",
     """local pendingSpawns: { [CombatantId]: CFrame } = {}
-- (audit 2026-11-13, decision 8, server_match#23) players whose loading character belongs to a spawn RespawnService
-- abandoned (CancelSpawn): it is removed when it arrives instead of attaching; a newer SpawnCharacter clears the mark
local cancelledSpawns: { [CombatantId]: boolean } = {}
"""),
    ("local function onCharacterAdded(player: Player, model: Model)\n⇥local combatant = store:GetCombatantByPlayer(player)\n⇥if combatant == nil then\n⇥⇥return\n⇥end\n",
     """local function onCharacterAdded(player: Player, model: Model)
⇥local combatant = store:GetCombatantByPlayer(player)
⇥if combatant == nil then
⇥⇥return
⇥end
⇥if cancelledSpawns[combatant.Id] then
⇥⇥-- (audit 2026-11-13, decision 8, server_match#23) the late character of a cancelled spawn: removed, never attached
⇥⇥-- (the player stays Dead until the respawn RespawnService scheduled)
⇥⇥cancelledSpawns[combatant.Id] = nil
⇥⇥log:Info("combatant %d: the character of a cancelled spawn arrived; removed", combatant.Id)
⇥⇥task.defer(function()
⇥⇥⇥if player.Character == model then
⇥⇥⇥⇥player.Character = nil
⇥⇥⇥end
⇥⇥⇥model:Destroy()
⇥⇥end)
⇥⇥return
⇥end
"""),
    ("⇥if combatant ~= nil then\n⇥⇥pendingSpawns[combatant.Id] = nil\n⇥⇥local character = combatant.Character\n",
     "⇥if combatant ~= nil then\n⇥⇥pendingSpawns[combatant.Id] = nil\n"
     "⇥⇥cancelledSpawns[combatant.Id] = nil -- (audit 2026-11-13, decision 8, server_match#23)\n"
     "⇥⇥local character = combatant.Character\n"),
    ("⇥⇥pendingSpawns[id] = cframe\n",
     "⇥⇥pendingSpawns[id] = cframe\n"
     "⇥⇥cancelledSpawns[id] = nil -- (audit 2026-11-13, decision 8, server_match#23) this newer spawn is wanted\n"),
    ("function CharacterService:DespawnCharacter(id: CombatantId)\n",
     """--[[
⇥(audit 2026-11-13, decision 8, server_match#23) RespawnService only: the spawn flight of `id` was abandoned (the life
⇥it was for ended while its character loaded). A player's character still loading is removed when it arrives instead
⇥of attaching (a newer SpawnCharacter wins); nothing pending (a bot's rig, an attached character): no effect.
]]
function CharacterService:CancelSpawn(id: CombatantId)
⇥if pendingSpawns[id] ~= nil then
⇥⇥pendingSpawns[id] = nil
⇥⇥cancelledSpawns[id] = true
⇥end
end

function CharacterService:DespawnCharacter(id: CombatantId)
"""),
]

JOBS = [
    (S + "MovementValidationService.MovementValidator", "after", MOVEMENT_VALIDATOR),
    (S + "SecurityService.ValidationConfig", "after", VALIDATION_CONFIG),
    (S + "RespawnService.RespawnModel", "pull", RESPAWN_MODEL),
    (S + "RespawnService.Adapter", "pull", RESPAWN_ADAPTER),
    (S + "CharacterService", "pull", CHARACTER_SERVICE),
]

SPEC = """--!strict
-- Audit/Server (audit 2026-11-13, decision 8) movement pull-backs and abandoned spawns, each behind its own switch (ON):
--   server_match#19 a move inside a spawn's grace past the budget measured from the spawn point is a teleport: reported
--                   (Medium) and pulled back to the spawn point (ValidationConfig.Movement.GracePullBack);
--   server_match#22 a second flight report without touching the ground pulls back to the last grounded position
--                   (ValidationConfig.Movement.FlightPullBack); bots are never pulled back;
--   server_match#23 a spawn flight abandoned by a death cancels its character (RespawnModel CANCEL_ABANDONED_SPAWNS, the
--                   environment's CancelSpawn, CharacterService:CancelSpawn).
-- ON and OFF are checked on each validator's / model's own copy of its switch (the configs are frozen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local CharacterService = require(Services.CharacterService)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local RespawnAdapter = require(Services.RespawnService.Adapter)
local RespawnModel = require(Services.RespawnService.RespawnModel)
local DamageFakes = require(script.Parent.Parent.Parent.Damage.Support.DamageFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local TICK = 1 / 30
local ID = 7
local SPAWN = Vector3.new(0, 3, 0)

type Report = { Category: string, Severity: MovementValidator.Severity }

local function groundSample(time: number): MovementValidator.Sample
⇥return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function airSample(time: number, height: number): MovementValidator.Sample
⇥return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil, Height = height, Time = time }
end

local function setup(): (MovementValidator.Validator, { Report })
⇥local reports: { Report } = {}
⇥local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, _detail: string)
⇥⇥table.insert(reports, { Category = category, Severity = severity })
⇥end)
⇥return validator, reports
end

-- Turns one switch off on this validator / model only (its own copy of the frozen config's switch).
local function switchOff(object: any, field: string)
⇥object[field] = false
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

-- Moves along +X at `speed` for `seconds` in `state` from `start` at `time` (grounded samples).
local function run(validator: MovementValidator.Validator, state: number, speed: number, seconds: number, start: Vector3, time: number): (Vector3, number)
⇥local position = start
⇥for _ = 1, math.floor(seconds / TICK + 0.5) do
⇥⇥time += TICK
⇥⇥position += Vector3.new(speed * TICK, 0, 0)
⇥⇥validator:Observe(ID, time, position, groundSample(time), state)
⇥end
⇥return position, time
end

-- Rises at 30 studs/s to 20 studs above `from` and hovers there, drifting (a root that does not move at all is a frozen
-- client), until the validator pulls it back or `seconds` pass. Returns (the pull-back or nil, time, last position).
local function hover(validator: MovementValidator.Validator, from: Vector3, time: number, seconds: number): (Vector3?, number, Vector3)
⇥local stop = time + seconds
⇥local height = 0
⇥local position = from
⇥while time < stop do
⇥⇥time += TICK
⇥⇥height = math.min(height + 30 * TICK, 20)
⇥⇥position = Vector3.new(position.X + 0.05, from.Y + height, from.Z)
⇥⇥local _, back = validator:Observe(ID, time, position, airSample(time, height), Id.KidAir)
⇥⇥if back ~= nil then
⇥⇥⇥return back, time, position
⇥⇥end
⇥end
⇥return nil, time, position
end

-- A RespawnModel on a fake world (combatant 1 alive) whose environment records the CancelSpawn calls.
local function respawnHarness(): (any, any, any, { number })
⇥local world = DamageFakes.world()
⇥world.AddCombatant(1, { Team = 1 })
⇥local damage, signals = DamageFakes.damage(world)
⇥local env = world.RespawnEnv(signals.Eliminated)
⇥local cancelled: { number } = {}
⇥env.CancelSpawn = function(id: number)
⇥⇥table.insert(cancelled, id)
⇥end
⇥local model = RespawnModel.new(env, { Respawned = Signal.new() :: any })
⇥model:Connect()
⇥return world, damage, model, cancelled
end

return function(t: TestKit.Context)
⇥t.it("the switches are ON in WIP", function()
⇥⇥t.expect(V.GracePullBack).toBe(true)
⇥⇥t.expect(V.FlightPullBack).toBe(true)
⇥⇥local validator: any = (setup())
⇥⇥t.expect(validator._gracePullBack).toBe(true)
⇥⇥t.expect(validator._flightPullBack).toBe(true)
⇥⇥local _world, damage, model = respawnHarness()
⇥⇥t.expect(model._cancelAbandoned).toBe(true)
⇥⇥model:Destroy()
⇥⇥damage:Destroy()
⇥end)

⇥t.describe("server_match#19 a spawn's grace is judged from the spawn point", function()
⇥⇥t.it("ON: a teleport inside the grace is reported (Medium) and pulled back to the spawn point", function()
⇥⇥⇥local validator, reports = setup()
⇥⇥⇥validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
⇥⇥⇥local position, time = run(validator, Id.KidGround, 20, 0.2, SPAWN, 0) -- landed and running: inside the budget
⇥⇥⇥t.expect(#reports).toBe(0)
⇥⇥⇥local far = position + Vector3.new(300, 0, 0)
⇥⇥⇥time += TICK
⇥⇥⇥local _, back = validator:Observe(ID, time, far, groundSample(time), Id.KidGround)
⇥⇥⇥t.expect(back).toBe(SPAWN)
⇥⇥⇥t.expect(count(reports, "Movement.Teleport")).toBe(1)
⇥⇥⇥t.expect(reports[1].Severity).toBe("Medium")
⇥⇥⇥t.expect(validator:GetValidatedPosition(ID)).toBe(SPAWN)
⇥⇥⇥t.expect(validator:IsTrusted(ID, time)).toBe(false)
⇥⇥⇥-- still on the far side while the pull-back travels: pulled back again, silently
⇥⇥⇥time += TICK
⇥⇥⇥local _, again = validator:Observe(ID, time, far, groundSample(time), Id.KidGround)
⇥⇥⇥t.expect(again).toBe(SPAWN)
⇥⇥⇥-- the client has it and runs on from the spawn point: nothing more
⇥⇥⇥run(validator, Id.KidGround, 20, 1.5, SPAWN, time)
⇥⇥⇥t.expect(#reports).toBe(1)
⇥⇥end)

⇥⇥t.it("ON: a scripted state moves the point along (a super jump right after the spawn); a server move is not judged", function()
⇥⇥⇥local validator, reports = setup()
⇥⇥⇥validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
⇥⇥⇥local position, time = run(validator, Id.SuperJumpTravel, 200, 0.5, SPAWN, 0) -- 100 studs, server-driven
⇥⇥⇥time += TICK
⇥⇥⇥local _, back = validator:Observe(ID, time, position + Vector3.new(1, 0, 0), groundSample(time), Id.KidGround)
⇥⇥⇥t.expect(back).toBeNil()
⇥⇥⇥-- GrantGrace (an admin teleport, a special's hand-back): the rest of that grace is not judged from the spawn point
⇥⇥⇥local moved, movedReports = setup()
⇥⇥⇥moved:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
⇥⇥⇥moved:GrantGrace(ID, 1, 0.1)
⇥⇥⇥local _, after = moved:Observe(ID, 0.2, SPAWN + Vector3.new(300, 0, 0), groundSample(0.2), Id.KidGround)
⇥⇥⇥t.expect(after).toBeNil()
⇥⇥⇥t.expect(#reports + #movedReports).toBe(0)
⇥⇥end)

⇥⇥t.it("OFF: the same teleport is only distrusted (before)", function()
⇥⇥⇥local validator, reports = setup()
⇥⇥⇥switchOff(validator, "_gracePullBack")
⇥⇥⇥validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
⇥⇥⇥local position, time = run(validator, Id.KidGround, 20, 0.2, SPAWN, 0)
⇥⇥⇥time += TICK
⇥⇥⇥local _, back = validator:Observe(ID, time, position + Vector3.new(300, 0, 0), groundSample(time), Id.KidGround)
⇥⇥⇥t.expect(back).toBeNil()
⇥⇥⇥t.expect(#reports).toBe(0)
⇥⇥⇥t.expect(validator:IsTrusted(ID, time)).toBe(false)
⇥⇥end)
⇥end)

⇥t.describe("server_match#22 flight is corrected", function()
⇥⇥t.it("ON: the second report without touching the ground pulls back to the last grounded position", function()
⇥⇥⇥local validator, reports = setup()
⇥⇥⇥local grounded, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥local back, after = hover(validator, grounded, time, 5)
⇥⇥⇥t.expect(back).toBe(grounded)
⇥⇥⇥t.expect(count(reports, "Movement.Flight")).toBe(2)
⇥⇥⇥t.expect(count(reports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(validator:GetValidatedPosition(ID)).toBe(grounded)
⇥⇥⇥t.expect(validator:IsTrusted(ID, after)).toBe(false)
⇥⇥⇥-- the client has it: standing there, nothing more
⇥⇥⇥run(validator, Id.KidGround, 0, 1, grounded, after)
⇥⇥⇥t.expect(#reports).toBe(2)
⇥⇥end)

⇥⇥t.it("ON: the ground between two reports starts the count again; never grounded since the spawn: the spawn point", function()
⇥⇥⇥local validator, reports = setup()
⇥⇥⇥local at, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥local first, upTime, top = hover(validator, at, time, 1.8) -- one report
⇥⇥⇥t.expect(first).toBeNil()
⇥⇥⇥local landed, downTime = run(validator, Id.KidGround, 0, 0.2, Vector3.new(top.X, at.Y, at.Z), upTime) -- back down
⇥⇥⇥t.expect((hover(validator, landed, downTime, 1.8))).toBeNil() -- one more: the first since the ground
⇥⇥⇥t.expect(count(reports, "Movement.Flight")).toBe(2)
⇥⇥⇥t.expect(count(reports, "Movement.Teleport")).toBe(0)
⇥⇥⇥local spawned, spawnedReports = setup()
⇥⇥⇥spawned:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
⇥⇥⇥t.expect((hover(spawned, SPAWN, 0, 10))).toBe(SPAWN)
⇥⇥⇥t.expect(count(spawnedReports, "Movement.Flight")).toBe(2)
⇥⇥end)

⇥⇥t.it("OFF, and bots: the hover is reported and distrusted, never pulled back (before)", function()
⇥⇥⇥local off, offReports = setup()
⇥⇥⇥switchOff(off, "_flightPullBack")
⇥⇥⇥local at, time = run(off, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥t.expect((hover(off, at, time, 5))).toBeNil()
⇥⇥⇥t.expect(count(offReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
⇥⇥⇥local bot, botReports = setup()
⇥⇥⇥bot:SetServerDriven(ID, true, 0)
⇥⇥⇥local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)
⇥⇥⇥t.expect((hover(bot, botAt, botTime, 5))).toBeNil()
⇥⇥⇥t.expect(count(botReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
⇥⇥end)
⇥end)

⇥t.describe("server_match#23 abandoned spawn flights", function()
⇥⇥t.it("a death while the new character loads or its spawn area is sent cancels that spawn (ON); OFF: none", function()
⇥⇥⇥for _, on in { true, false } do
⇥⇥⇥⇥local world, damage, model, cancelled = respawnHarness()
⇥⇥⇥⇥if not on then
⇥⇥⇥⇥⇥switchOff(model, "_cancelAbandoned")
⇥⇥⇥⇥end
⇥⇥⇥⇥-- a living player re-spawned (match intro / reset): a player's character arrives later (CharacterSpawned)
⇥⇥⇥⇥world.SpawnMode = "Async"
⇥⇥⇥⇥model:SpawnNow(1)
⇥⇥⇥⇥t.expect(model:IsSpawning(1)).toBe(true)
⇥⇥⇥⇥damage:Kill(1, "System") -- the old character is splatted meanwhile
⇥⇥⇥⇥t.expect(model:IsSpawning(1)).toBe(false)
⇥⇥⇥⇥t.expect(#cancelled).toBe(if on then 1 else 0)
⇥⇥⇥⇥-- the scheduled respawn completes: nothing to cancel
⇥⇥⇥⇥world.SpawnMode = "Sync"
⇥⇥⇥⇥world.Advance(PlayerConfig.Respawn.Time + 0.5)
⇥⇥⇥⇥model:Step()
⇥⇥⇥⇥t.expect(model:IsSpawning(1)).toBe(false)
⇥⇥⇥⇥t.expect(#cancelled).toBe(if on then 1 else 0)
⇥⇥⇥⇥-- splatted while its spawn area is still being sent (PrepareSpawn yields): the flight comes back without one
⇥⇥⇥⇥world.PrepareMode = "Yield"
⇥⇥⇥⇥model:SpawnNow(1)
⇥⇥⇥⇥damage:Kill(1, "System")
⇥⇥⇥⇥t.expect(world.ReleasePrepare()).toBe(true)
⇥⇥⇥⇥t.expect(model:IsSpawning(1)).toBe(false)
⇥⇥⇥⇥local expected: { number } = if on then { 1, 1 } else {}
⇥⇥⇥⇥t.expect(cancelled).toEqual(expected)
⇥⇥⇥⇥model:Destroy()
⇥⇥⇥⇥damage:Destroy()
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("the live environment forwards CancelSpawn to CharacterService:CancelSpawn (an override entry too)", function()
⇥⇥⇥local cancelled: { number } = {}
⇥⇥⇥local env = RespawnAdapter.live({
⇥⇥⇥⇥CharacterService = {
⇥⇥⇥⇥⇥CombatantAdded = Signal.new(),
⇥⇥⇥⇥⇥CombatantRemoving = Signal.new(),
⇥⇥⇥⇥⇥CharacterSpawned = Signal.new(),
⇥⇥⇥⇥⇥StateChanged = Signal.new(),
⇥⇥⇥⇥⇥CancelSpawn = function(_self: any, id: number)
⇥⇥⇥⇥⇥⇥table.insert(cancelled, id)
⇥⇥⇥⇥⇥end,
⇥⇥⇥⇥},
⇥⇥⇥⇥SpawnService = {},
⇥⇥⇥⇥DamageService = { Eliminated = Signal.new() },
⇥⇥⇥⇥ModeService = {},
⇥⇥⇥}, { Logger = (DamageFakes.logger()) })
⇥⇥⇥t.expect(env.CancelSpawn).never.toBeNil()
⇥⇥⇥local cancel = env.CancelSpawn :: (number) -> ()
⇥⇥⇥cancel(4)
⇥⇥⇥t.expect(cancelled).toEqual({ 4 })
⇥⇥⇥t.expect(RespawnAdapter.EntryNames.CancelSpawn).toBe(true)
⇥⇥⇥t.expect(type((CharacterService :: any).CancelSpawn)).toBe("function")
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [("ServerStorage.Tests.Audit.Server", "MovementPullBacks.spec", SPEC)]
