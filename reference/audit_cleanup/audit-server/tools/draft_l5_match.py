"""L5 (audit 2026-11-13, Lows: server_match#33, #44, #31; audit-server), checked by tools/check_draft.py.

#33 MatchMachine: one teardown helper (_teardownMatch: events, loadouts, respawns off, objectives, paint, friendly fire,
    teams, the lobby map; each part protected) for the normal end (_enterResetting) and recovery after a step error
    (_recover, which skipped the paint reset, friendly fire off and the lobby map; it now also runs _finishReset's
    respawns and idle at once, like AbortMatch). LeaveMatch runs its _busy section in xpcall: _busy always comes back
    down, the error still reaches the caller (MatchService:HandleLeaveRequest pcalls it: "Failed", as before).
#44 BombService: stepAll steps a snapshot of the bombs and removes the dead ones (State.Alive false) after the loop.
    SpecialService: a Start that throws runs the cancel guard (the behaviour's Cancel, then never a living combatant
    left SpecialLocked); the gauge refund stays and no use lock follows. SpecialService.Motion: Move rebuilds the
    sweep's RaycastParams per cast (player characters live in the Workspace itself: no container to exclude).
#31 RotationMachine: Deploy pcalls AddParticipant and clears the deployed flag on an error ("Failed", AddParticipant's
    own word); Enable sets _wantStart right after _enabled and runs the setup protected, rolling back (Disable) and
    re-raising on a failure.
New spec Audit/Server/LowsMatch.spec pins #33, #31 and the Motion part of #44 in Edit mode.
"""

NAME = "L5"
S = "ServerScriptService.Server.Services."

TEARDOWN_OLD = """function MatchMachine._enterResetting(self: MatchMachine, match: ActiveMatch)
⇥local env = self._env
⇥self:_setPhase("Resetting", self:_duration("Resetting"))
⇥self:_disconnectMatch(match)
⇥self:_restoreLoadouts(match)
⇥env.SetRespawnEnabled(false)
⇥env.ClearObjectives()
⇥env.ResetPaint()
⇥env.SetFriendlyFire(false)
⇥env.ResetTeams()
⇥self:_returnToLobbyMap(true) -- (Chat 31) unless the roster policy keeps the map
⇥self._match = nil
end
"""

TEARDOWN_NEW = """--[[
⇥(audit 2026-11-13, Lows: server_match#33) The world teardown of a match end: one helper for the normal end
⇥(_enterResetting) and recovery after a step error (_recover, which skipped the paint reset, friendly fire off and the
⇥lobby map). Match events off, loadouts back, respawns off, objectives, paint, friendly fire and teams reset, the lobby
⇥map (unless the roster policy keeps the map). Each part runs protected: a failure is logged and the rest still runs.
]]
function MatchMachine._teardownMatch(self: MatchMachine, match: ActiveMatch)
⇥local env = self._env
⇥local function part(label: string, fn: any, ...: any)
⇥⇥local ok, problem = xpcall(fn, debug.traceback, ...)
⇥⇥if not ok then
⇥⇥⇥self._log:Error("match %s teardown: %s failed: %s", match.Id, label, tostring(problem))
⇥⇥end
⇥end
⇥part("events", self._disconnectMatch, self, match)
⇥part("loadouts", self._restoreLoadouts, self, match)
⇥part("SetRespawnEnabled", env.SetRespawnEnabled, false)
⇥part("ClearObjectives", env.ClearObjectives)
⇥part("ResetPaint", env.ResetPaint)
⇥part("SetFriendlyFire", env.SetFriendlyFire, false)
⇥part("ResetTeams", env.ResetTeams)
⇥part("lobby map", self._returnToLobbyMap, self, true) -- (Chat 31) unless the roster policy keeps the map
end

function MatchMachine._enterResetting(self: MatchMachine, match: ActiveMatch)
⇥self:_setPhase("Resetting", self:_duration("Resetting"))
⇥self:_teardownMatch(match) -- (audit 2026-11-13, Lows: server_match#33) shared with _recover, each part protected
⇥self._match = nil
end
"""

RECOVER_OLD = """-- Internal error outside mode code: abandon the match and clean up as far as possible.
function MatchMachine._recover(self: MatchMachine)
⇥local match = self._match
⇥self._match = nil
⇥self._busy += 1
⇥local ok, problem = xpcall(function()
⇥⇥if match ~= nil then
⇥⇥⇥self:_disconnectMatch(match)
⇥⇥⇥self:_restoreLoadouts(match)
⇥⇥⇥self._env.SetRespawnEnabled(true)
⇥⇥⇥self._env.ClearObjectives()
⇥⇥⇥self._env.ResetTeams()
⇥⇥⇥-- (Chat 28) quitters are held out of the world until a reset: bring them back now
⇥⇥⇥for id in match.Benched do
⇥⇥⇥⇥self._env.SpawnNow(id)
⇥⇥⇥end
⇥⇥end
⇥⇥self:_setPhase("Waiting", nil)
⇥end, debug.traceback)
"""

RECOVER_NEW = """-- Internal error outside mode code: abandon the match and clean up as far as possible.
-- (audit 2026-11-13, Lows: server_match#33) That is everything a normal end does: its teardown (_teardownMatch; the
-- paint reset, friendly fire off and the lobby map were skipped here), then its respawns and idle (_finishReset), at
-- once like AbortMatch (no Resetting phase).
function MatchMachine._recover(self: MatchMachine)
⇥local match = self._match
⇥self._match = nil
⇥self._busy += 1
⇥local ok, problem = xpcall(function()
⇥⇥if match ~= nil then
⇥⇥⇥self:_teardownMatch(match)
⇥⇥⇥self:_finishReset()
⇥⇥⇥-- (Chat 28) quitters are held out of the world until a reset: bring back now those _finishReset did not (the
⇥⇥⇥-- roster policy's SpawnOnReset)
⇥⇥⇥for id in match.Benched do
⇥⇥⇥⇥local quitter = match.Departed[id]
⇥⇥⇥⇥if quitter == nil or not self:_allows("SpawnOnReset", quitter) then
⇥⇥⇥⇥⇥self._env.SpawnNow(id)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥else
⇥⇥⇥self:_setPhase("Waiting", nil)
⇥⇥end
⇥end, debug.traceback)
"""

LEAVE_OLD = """⇥self._busy += 1
⇥self:_callMode(active, "OnPlayerLeft", combatant)
⇥self:_presenceLeave(active, id) -- (Chat 49) a deploy back into this match adds a new stint
⇥active.Roster[id] = nil
⇥active.Departed[id] = combatant
⇥active.Benched[id] = true
⇥active.ScoresDirty = true
⇥self:_restoreLoadout(active, id)
⇥active.Loadouts[id] = nil
⇥local bench = self._env.Bench
⇥if bench ~= nil then
⇥⇥local ok, problem = protect(bench, id)
⇥⇥if not ok then
⇥⇥⇥self._log:Error("Bench(%d) failed: %s", id, tostring(problem))
⇥⇥end
⇥end
⇥self._busy -= 1
"""

LEAVE_NEW = """⇥self._busy += 1
⇥-- (audit 2026-11-13, Lows: server_match#33) protected, so an error cannot leave _busy raised (every later entry point
⇥-- would refuse or defer for good); the error still reaches the caller, as before
⇥local quit, failure = xpcall(function()
⇥⇥self:_callMode(active, "OnPlayerLeft", combatant)
⇥⇥self:_presenceLeave(active, id) -- (Chat 49) a deploy back into this match adds a new stint
⇥⇥active.Roster[id] = nil
⇥⇥active.Departed[id] = combatant
⇥⇥active.Benched[id] = true
⇥⇥active.ScoresDirty = true
⇥⇥self:_restoreLoadout(active, id)
⇥⇥active.Loadouts[id] = nil
⇥⇥local bench = self._env.Bench
⇥⇥if bench ~= nil then
⇥⇥⇥local ok, problem = protect(bench, id)
⇥⇥⇥if not ok then
⇥⇥⇥⇥self._log:Error("Bench(%d) failed: %s", id, tostring(problem))
⇥⇥⇥end
⇥⇥end
⇥end, debug.traceback)
⇥self._busy -= 1
⇥if not quit then
⇥⇥error("MatchService:LeaveMatch: " .. tostring(failure), 2)
⇥end
"""

STEP_OLD = """local function stepAll(time: number)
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
"""

STEP_NEW = """-- (audit 2026-11-13, Lows: server_match#44) Steps a snapshot of the list, and the dead bombs (State.Alive false: the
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
"""

START_OLD = """⇥⇥if not ok then
⇥⇥⇥log:Error("%s start failed: %s", use.SpecialId, tostring(started))
⇥⇥end
"""

START_NEW = """⇥⇥if not ok then
⇥⇥⇥log:Error("%s start failed: %s", use.SpecialId, tostring(started))
⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#44) a Start that threw part way may hold the body (SpecialLocked, the root
⇥⇥⇥-- anchored): the cancel guard gives it back as cancelActive does (the behaviour's Cancel, then never a living
⇥⇥⇥-- combatant left SpecialLocked); unlike a cancel, the gauge is still refunded and no use lock follows
⇥⇥⇥protect(use.SpecialId .. " cancel", function()
⇥⇥⇥⇥behaviour.Cancel(context, active, "StartFailed")
⇥⇥⇥end)
⇥⇥⇥if CharacterService:GetState(combatantId) == CharacterState.Id.SpecialLocked and DamageService:IsAlive(combatantId) then
⇥⇥⇥⇥CharacterService:SetState(combatantId, CharacterState.Id.KidAir, "SpecialCancel")
⇥⇥⇥end
⇥⇥end
"""

MOVE_OLD = """function Motion.Move(handle: Handle, displacement: Vector3): TidalSlamSim.MoveResult
⇥local center = handle.Feet + Vector3.new(0, FEET_OFFSET, 0)
"""

MOVE_NEW = """function Motion.Move(handle: Handle, displacement: Vector3): TidalSlamSim.MoveResult
⇥-- (audit 2026-11-13, Lows: server_match#44) the exclude list is built per cast: player characters sit in the Workspace
⇥-- itself (no container to exclude; the bots' Workspace.BotCharacters is one), so the list taken at Begin missed a
⇥-- character spawned since (a respawn during the special) and the sweep counted it as world
⇥handle.Params = buildParams()
⇥local center = handle.Feet + Vector3.new(0, FEET_OFFSET, 0)
"""

ENABLE_OLD = """⇥self._enabled = true
⇥env.SetRotationPolicy(true)
⇥for _, player in env.GetPlayers() do
⇥⇥self._deployed[player] = nil
⇥⇥env.Hold(player)
⇥⇥env.SetDeployed(player, false)
⇥end
"""

ENABLE_NEW = """⇥self._enabled = true
⇥-- (audit 2026-11-13, Lows: server_match#31) the first round is owed from here on: an error past the setup below still
⇥-- leaves it to Step (the rotation used to stay on with no round, ever)
⇥self._wantStart = true
⇥-- (audit 2026-11-13, Lows: server_match#31) the setup runs protected: a failure rolls the rotation back off (Disable:
⇥-- MatchService's default policy, every human back in the classic flow) and raises, as before
⇥local set, problem = protect(function()
⇥⇥env.SetRotationPolicy(true)
⇥⇥for _, player in env.GetPlayers() do
⇥⇥⇥self._deployed[player] = nil
⇥⇥⇥env.Hold(player)
⇥⇥⇥env.SetDeployed(player, false)
⇥⇥end
⇥end)
⇥if not set then
⇥⇥local undone, why = protect(self.Disable, self, "Rotation failed to start")
⇥⇥if not undone then
⇥⇥⇥self._log:Error("rotation roll back failed: %s", tostring(why))
⇥⇥end
⇥⇥error(problem, 0)
⇥end
"""

DEPLOY_OLD = """⇥local ok, reason = env.AddParticipant(combatantId, teamId)
"""

DEPLOY_NEW = """⇥-- (audit 2026-11-13, Lows: server_match#31) protected: an error used to leave the player marked deployed (every later
⇥-- SPAWN refused "AlreadyDeployed"); it is a failed deploy now, "Failed" (MatchService:AddParticipant's own word for it)
⇥local called, ok, reason = pcall(env.AddParticipant, combatantId, teamId)
⇥if not called then
⇥⇥self._log:Error("AddParticipant(%d) failed: %s", combatantId, tostring(ok))
⇥⇥ok, reason = false, "Failed"
⇥end
"""

JOBS = [
    (S + "MatchService.MatchMachine", "after", [
        (TEARDOWN_OLD, TEARDOWN_NEW),
        (RECOVER_OLD, RECOVER_NEW),
        (LEAVE_OLD, LEAVE_NEW),
    ]),
    (S + "BombService", "after", [
        (STEP_OLD, STEP_NEW),
    ]),
    (S + "SpecialService", "after", [
        (START_OLD, START_NEW),
    ]),
    (S + "SpecialService.Motion", "pull", [
        (MOVE_OLD, MOVE_NEW),
    ]),
    (S + "RotationService.RotationMachine", "after", [
        (ENABLE_OLD, ENABLE_NEW),
        (DEPLOY_OLD, DEPLOY_NEW),
    ]),
]

LOWS_MATCH_SPEC = """--!strict
--[[
⇥Audit/Server (2026-11-13) Lows server_match#31 / #33 / #44, in Edit mode on fakes:
⇥  * #33 MatchMachine (Match/Support/MatchFakes): recovery after a step error tears the world down like a normal end
⇥    (paint, friendly fire off, the lobby map, everyone respawned) through the one helper both use; a failing part of
⇥    that teardown leaves the rest to run, at a normal end and in recovery; an error inside LeaveMatch still reaches
⇥    the caller but never leaves the machine inside a transition.
⇥  * #31 RotationMachine (Rotation/Support/RotationFakes): an AddParticipant that raises is a failed deploy ("Failed"),
⇥    never a player stuck as deployed; a failing Enable setup rolls the rotation back off and raises; an error after
⇥    the setup still leaves the first round to the next Step.
⇥  * #44 SpecialService.Motion: the special's sweep builds its exclude list per cast (a character container that
⇥    appears after Begin is not world; it stands in for a respawned player, whose character sits in the Workspace
⇥    itself). Not pinned here: BombService's step loop and SpecialService's failed Start (both need the running
⇥    services).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Motion = require(ServerScriptService.Server.Services.SpecialService.Motion)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local RotationFakes = require(script.Parent.Parent.Parent.Rotation.Support.RotationFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local BOTS = Keys.Instances.BotCharacters
local SPOT = Vector3.new(-4000, 360, 4000) -- far from every map

-- What a match end does to the world, in order (Match/MatchContext pins it for the Resetting phase).
local NORMAL_END = {
⇥"SetRespawnEnabled",
⇥"ClearObjectives",
⇥"ResetPaint",
⇥"SetFriendlyFire",
⇥"ResetTeams",
⇥"UnloadMap",
⇥"LoadMap",
⇥"PrepareMap",
⇥"SetRespawnEnabled",
⇥"SpawnNow",
⇥"SpawnNow",
}

local function without(list: { string }, name: string): { string }
⇥local out: { string } = {}
⇥for _, item in list do
⇥⇥if item ~= name then
⇥⇥⇥table.insert(out, item)
⇥⇥end
⇥end
⇥return out
end

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
⇥return function()
⇥⇥return h:Phase() == phase
⇥end
end

local function logContains(h: MatchFakes.Harness, fragment: string): boolean
⇥for _, line in h.Log do
⇥⇥if string.find(line, fragment, 1, true) then
⇥⇥⇥return true
⇥⇥end
⇥end
⇥return false
end

-- A live match (Playing) of a mode whose callbacks do nothing (no mode code reads stats), friendly fire on, with a
-- player and a bot.
local function liveMatch(): MatchFakes.Harness
⇥local quiet = MatchFakes.validMode({ Id = "LowsQuiet" })
⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") }, Modes = { quiet } })
⇥h.Machine:StartMatch({ ModeId = "LowsQuiet", MapId = "TestMap", FriendlyFire = true })
⇥assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match never reached Playing")
⇥assert(h.Fake.Teams:IsFriendlyFireEnabled(), "friendly fire is not on")
⇥return h
end

-- An error outside mode code on the next step: the live stats poll (env.GetTurfPoints) throws.
local function breakStep(h: MatchFakes.Harness)
⇥local env: any = h.Fake.Env
⇥env.GetTurfPoints = function(_id: number)
⇥⇥error("turf exploded")
⇥end
end

-- An enabled rotation whose first round is live (Playing), with `humans` players in the lobby (Rotation/RotationMachine).
local function playing(humans: number): (RotationFakes.Fake, { any })
⇥local fake = RotationFakes.new()
⇥local players: { any } = {}
⇥for index = 1, humans do
⇥⇥table.insert(players, fake:AddPlayer("P" .. index))
⇥end
⇥fake.Machine:Enable()
⇥fake:Run(0.45)
⇥fake:Advance("Intro")
⇥fake:Advance("Playing")
⇥return fake, players
end

return function(t: TestKit.Context)
⇥t.describe("MatchMachine: one teardown for a match end and recovery (server_match#33)", function()
⇥⇥t.it("recovery after a step error does what a match end does: paint, friendly fire off, lobby map, respawns", function()
⇥⇥⇥local h = liveMatch()
⇥⇥⇥h.Fake:ClearLogs()
⇥⇥⇥breakStep(h)
⇥⇥⇥h:Run(0.2)
⇥⇥⇥t.expect(logContains(h, "match step failed")).toBe(true)
⇥⇥⇥t.expect(logContains(h, "turf exploded")).toBe(true)
⇥⇥⇥t.expect(logContains(h, "recovery failed")).toBe(false)
⇥⇥⇥t.expect(h.Machine:GetMatchId()).toBeNil()
⇥⇥⇥t.expect(h:Phase() == "Lobby" or h:Phase() == "Waiting").toBe(true)
⇥⇥⇥t.expect(#h.Ended).toBe(0) -- abandoned: no results
⇥⇥⇥t.expect(h.Fake:CallNames()).toEqual(NORMAL_END)
⇥⇥⇥t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
⇥⇥⇥t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
⇥⇥⇥t.expect(h.Fake.RespawnEnabled).toBe(true)
⇥⇥⇥t.expect(h.Machine:IsTransitioning()).toBe(false)
⇥⇥end)

⇥⇥t.it("a failing part does not stop the rest of a match end: the reset still runs to the lobby", function()
⇥⇥⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
⇥⇥⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2, FriendlyFire = true })
⇥⇥⇥t.expect(h:RunUntil(phaseIs(h, "Results"), 15)).toBe(true)
⇥⇥⇥h.Fake:ClearLogs()
⇥⇥⇥local env: any = h.Fake.Env
⇥⇥⇥env.ClearObjectives = function()
⇥⇥⇥⇥error("objectives exploded")
⇥⇥⇥end
⇥⇥⇥t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
⇥⇥⇥t.expect(logContains(h, "objectives exploded")).toBe(true)
⇥⇥⇥t.expect(logContains(h, "match step failed")).toBe(false) -- no recovery: the reset itself went on
⇥⇥⇥t.expect(h.Fake:CallNames()).toEqual(without(NORMAL_END, "ClearObjectives"))
⇥⇥⇥t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
⇥⇥⇥t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
⇥⇥end)

⇥⇥t.it("a failing part does not stop the rest of a recovery either", function()
⇥⇥⇥local h = liveMatch()
⇥⇥⇥h.Fake:ClearLogs()
⇥⇥⇥local env: any = h.Fake.Env
⇥⇥⇥env.ResetPaint = function()
⇥⇥⇥⇥error("paint exploded")
⇥⇥⇥end
⇥⇥⇥breakStep(h)
⇥⇥⇥h:Run(0.2)
⇥⇥⇥t.expect(logContains(h, "paint exploded")).toBe(true)
⇥⇥⇥t.expect(logContains(h, "recovery failed")).toBe(false)
⇥⇥⇥t.expect(h.Fake:CallNames()).toEqual(without(NORMAL_END, "ResetPaint"))
⇥⇥⇥t.expect(h.Fake.Teams:IsFriendlyFireEnabled()).toBe(false)
⇥⇥⇥t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
⇥⇥⇥t.expect(h.Machine:GetMatchId()).toBeNil()
⇥⇥end)

⇥⇥t.it("an error inside LeaveMatch reaches the caller but never leaves the machine inside a transition", function()
⇥⇥⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
⇥⇥⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
⇥⇥⇥t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
⇥⇥⇥local matchId = h.Machine:GetMatchId()
⇥⇥⇥local env: any = h.Fake.Env
⇥⇥⇥local preferred = env.GetPreferredLoadout
⇥⇥⇥env.GetPreferredLoadout = function(_id: number)
⇥⇥⇥⇥error("loadout exploded")
⇥⇥⇥end
⇥⇥⇥t.expect(function()
⇥⇥⇥⇥h.Machine:LeaveMatch(1, matchId)
⇥⇥⇥end).toThrow("loadout exploded")
⇥⇥⇥env.GetPreferredLoadout = preferred
⇥⇥⇥t.expect(h.Machine:IsTransitioning()).toBe(false)
⇥⇥⇥-- an entry point that refuses inside a transition still works
⇥⇥⇥t.expect(h.Machine:AbortMatch("Tests")).toBe(true)
⇥⇥⇥t.expect(h.Machine:GetMatchId()).toBeNil()
⇥⇥end)
⇥end)

⇥t.describe("RotationMachine: no flag left behind by an error (server_match#31)", function()
⇥⇥t.it("Deploy: an AddParticipant that raises is a failed deploy ('Failed'); the player can deploy again", function()
⇥⇥⇥local fake, players = playing(1)
⇥⇥⇥local alice = players[1]
⇥⇥⇥local env: any = fake.Env
⇥⇥⇥local add = env.AddParticipant
⇥⇥⇥env.AddParticipant = function(_id: number, _teamId: number)
⇥⇥⇥⇥error("add exploded")
⇥⇥⇥end
⇥⇥⇥local ok, reason = fake.Machine:Deploy(alice)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("Failed")
⇥⇥⇥t.expect(fake.Machine:IsDeployed(alice)).toBe(false)
⇥⇥⇥t.expect(fake.DeployedAttribute[alice]).toBe(false)
⇥⇥⇥env.AddParticipant = add
⇥⇥⇥local again, why = fake.Machine:Deploy(alice)
⇥⇥⇥t.expect(why).toBeNil()
⇥⇥⇥t.expect(again).toBe(true)
⇥⇥⇥t.expect(fake.Machine:IsDeployed(alice)).toBe(true)
⇥⇥end)

⇥⇥t.it("Enable: a failing setup rolls the rotation back off and raises; it can be enabled again", function()
⇥⇥⇥local fake = RotationFakes.new()
⇥⇥⇥local alice = fake:AddPlayer("Alice")
⇥⇥⇥local env: any = fake.Env
⇥⇥⇥local hold = env.Hold
⇥⇥⇥env.Hold = function(_player: any)
⇥⇥⇥⇥error("hold exploded")
⇥⇥⇥end
⇥⇥⇥t.expect(function()
⇥⇥⇥⇥fake.Machine:Enable()
⇥⇥⇥end).toThrow("hold exploded")
⇥⇥⇥t.expect(fake.Machine:IsEnabled()).toBe(false)
⇥⇥⇥t.expect(fake.Policy).toBe(false) -- MatchService's default policy back
⇥⇥⇥t.expect(fake.Held[alice]).toBeNil()
⇥⇥⇥t.expect(fake.DeployedAttribute[alice]).toBe(true) -- the classic flow
⇥⇥⇥fake:Run(1)
⇥⇥⇥t.expect(#fake.Started).toBe(0)
⇥⇥⇥env.Hold = hold
⇥⇥⇥fake.Machine:Enable()
⇥⇥⇥t.expect(fake.Machine:IsEnabled()).toBe(true)
⇥⇥⇥t.expect(#fake.Started).toBe(1)
⇥⇥⇥t.expect(fake.Held[alice]).toBe(true)
⇥⇥end)

⇥⇥t.it("Enable: the first round is owed at once, so an error after the setup still starts it on the next Step", function()
⇥⇥⇥local fake = RotationFakes.new()
⇥⇥⇥local env: any = fake.Env
⇥⇥⇥local armed = true
⇥⇥⇥env.GetMatchPhase = function(): string
⇥⇥⇥⇥if armed and fake.Machine:IsEnabled() then
⇥⇥⇥⇥⇥armed = false
⇥⇥⇥⇥⇥error("phase exploded") -- the first read once the rotation is on: _startNext's
⇥⇥⇥⇥end
⇥⇥⇥⇥return fake.Phase
⇥⇥⇥end
⇥⇥⇥t.expect(function()
⇥⇥⇥⇥fake.Machine:Enable()
⇥⇥⇥end).toThrow("phase exploded")
⇥⇥⇥t.expect(fake.Machine:IsEnabled()).toBe(true)
⇥⇥⇥t.expect(#fake.Started).toBe(0)
⇥⇥⇥fake:Run(0.1)
⇥⇥⇥t.expect(#fake.Started).toBe(1)
⇥⇥end)
⇥end)

⇥t.describe("SpecialService.Motion: the sweep's exclude list per cast (server_match#44)", function()
⇥⇥if RunService:IsRunning() or Workspace:FindFirstChild(BOTS) ~= nil or #Players:GetPlayers() > 0 then
⇥⇥⇥t.skip("a character container that appears after Begin is not world (Edit mode, no " .. BOTS .. " yet)", function() end)
⇥⇥⇥return
⇥⇥end
⇥⇥t.it("a character container that appears after Begin is not world (the stand-in for a respawned character)", function()
⇥⇥⇥local fixture = Instance.new("Folder")
⇥⇥⇥fixture.Name = "LowsMatchSpec"
⇥⇥⇥fixture.Archivable = false
⇥⇥⇥local root = Instance.new("Part")
⇥⇥⇥root.Name = "Root"
⇥⇥⇥root.Anchored = true
⇥⇥⇥root.CanCollide = false
⇥⇥⇥root.CanQuery = false
⇥⇥⇥root.Size = Vector3.new(2, 2, 2)
⇥⇥⇥root.CFrame = CFrame.new(SPOT)
⇥⇥⇥root.Parent = fixture
⇥⇥⇥fixture.Parent = Workspace
⇥⇥⇥local bots: Folder? = nil
⇥⇥⇥local ok, problem = pcall(function()
⇥⇥⇥⇥local handle = Motion.Begin(root, nil)
⇥⇥⇥⇥local start = handle.Feet
⇥⇥⇥⇥-- the container only appears now, with a body across the way down
⇥⇥⇥⇥local folder = Instance.new("Folder")
⇥⇥⇥⇥folder.Name = BOTS
⇥⇥⇥⇥folder.Archivable = false
⇥⇥⇥⇥bots = folder
⇥⇥⇥⇥local body = Instance.new("Part")
⇥⇥⇥⇥body.Name = "Body"
⇥⇥⇥⇥body.Anchored = true
⇥⇥⇥⇥body.Size = Vector3.new(8, 1, 8)
⇥⇥⇥⇥body.CFrame = CFrame.new(start - Vector3.new(0, 3, 0))
⇥⇥⇥⇥body.Parent = folder
⇥⇥⇥⇥folder.Parent = Workspace
⇥⇥⇥⇥local result = Motion.Move(handle, Vector3.new(0, -6, 0))
⇥⇥⇥⇥Motion.End(handle, Vector3.zero)
⇥⇥⇥⇥t.expect(result.Grounded).toBe(false)
⇥⇥⇥⇥t.expect(result.Feet.Y).toBeCloseTo(start.Y - 6, 1e-3)
⇥⇥⇥end)
⇥⇥⇥local made = bots
⇥⇥⇥if made ~= nil then
⇥⇥⇥⇥made:Destroy()
⇥⇥⇥end
⇥⇥⇥fixture:Destroy()
⇥⇥⇥if not ok then
⇥⇥⇥⇥error(problem, 0)
⇥⇥⇥end
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LowsMatch.spec", LOWS_MATCH_SPEC),
]
