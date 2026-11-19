#!/usr/bin/env python3
"""Draft R9F (round 8b, the lead's item 2): the bot validation fast path, behind ValidationConfig.Movement.BotFastPath
(default false = today exactly).

The 10v10 run (R8-3): MovementValidationService cost 1.36 ms/frame, all of it bots (no human was in the round). A bot is
server-driven: MovementValidator's speed, teleport, stall, flight and spawn-grace checks judge client-owned motion, so for a
bot their reports go nowhere (the reporter passes player nil) and their pull-backs are ignored (the service's pullBack
returns for Player == nil); IsTrusted / ShouldDropCarried / GetTrustedPosition / GetSpeedEnvelope answer bots without the
validator. With the switch on, Observe stops for a ServerDriven track right after the base fence:
  kept (as today, for everyone): the non-finite guard, _noteState (State / StateSince / RecentCaps / AirCarry), the
    grounded bookkeeping (LastGroundedTime, GroundedSince, FlightStrikes), the spawn-pending window (GraceUntil), noteSupport
    (LastFriendlyGround / Wall, HostileSince), _checkInkState (the ink demotions), the base fence (correction + BaseField);
  kept (the fast path itself): the position history exactly as the full path records it (cleared in a grace / exempt /
    scripted state, else appended and pruned at HistorySeconds; Allowed left nil: only the sustained check, never run for
    a bot, reads it) and the expiry of a pending correction. GetObservedVelocity (the squid support look-ahead,
    _timeToGround in a bot's state requests) and GetValidatedPosition read it.
  skipped: the spawn-grace anchor (a bot's Reset gives it none) and the grace-window distrust, AllowedSpeed / sustainCap,
    the teleport ratio (a string.format per sample) and its pull-back, the noclip probe (never for bots), the stall / Hold
    bookkeeping, MoveSpeed (GetObservedVelocity), the speed and rise window, the sustained check (never for bots), the
    flight check and its pull-back (never for bots). Only reports a bot cannot act on and bookkeeping only those read.
MovementValidationService:SetBotFastPath(on?) (dev / A-B: a playtest probe) sets the validator's copy (nil = the config's).
Bases: r8/after9 (live since R9D): ValidationConfig 2184587333, MovementValidator 1500353453, MovementValidationService
3512266855. Spec Audit/Server/BotValidationFastPath (new, fakes).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9f_botfastpath.py
"""

NAME = "R9F"
NOTE = "(audit 2026-11-14, round 8b: the bot validation fast path)"
S = "ServerScriptService.Server.Services."
B = "r8/after9"

JOBS = [
    (S + "SecurityService.ValidationConfig", B, [
        ("⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face\n",
         "⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face\n"
         f"⇥⇥-- {NOTE} switch, OFF (false = today). true: a bot's (server-driven)\n"
         "⇥⇥-- sample stops after the base fence: the speed, teleport, stall, flight and spawn-grace checks judge client-owned\n"
         "⇥⇥-- motion only (a bot's reports go nowhere, the service never pulls a bot back). Kept for bots: the ground sample\n"
         "⇥⇥-- (enemy-ink damage, ink refill), the ink support and its demotions, the base fence, the position history.\n"
         "⇥⇥-- MovementValidationService:SetBotFastPath (dev / A-B) overrides it at runtime.\n"
         "⇥⇥BotFastPath = false,\n"),
    ]),
    (S + "MovementValidationService.MovementValidator", B, [
        ("⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.\n",
         "⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.\n"
         f"⇥  {NOTE} switch ValidationConfig.Movement.BotFastPath, OFF:\n"
         "⇥      a bot's (ServerDriven) sample stops after the base fence. The state bookkeeping, the grounded and spawn windows,\n"
         "⇥      the ink support and its demotions, the fence and the position history run as before; the speed, teleport,\n"
         "⇥      stall, flight and spawn-grace checks (client-owned motion: a bot's reports go nowhere, the service never pulls\n"
         "⇥      it back) do not. SetBotFastPath(on?) sets this validator's copy (nil = the config's).\n"),
        ("⇥_noclipCheck: boolean,\n⇥_noclipProbe: NoclipProbe?,\n}\n",
         "⇥_noclipCheck: boolean,\n⇥_noclipProbe: NoclipProbe?,\n"
         f"⇥_botFastPath: boolean, -- {NOTE} BotFastPath's copy (SetBotFastPath)\n"
         "}\n"),
        ("⇥⇥_noclipProbe = nil,\n⇥} :: ValidatorData, MovementValidator)\n",
         "⇥⇥_noclipProbe = nil,\n"
         f"⇥⇥_botFastPath = V.BotFastPath == true, -- {NOTE}\n"
         "⇥} :: ValidatorData, MovementValidator)\n"),
        ("function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)\n⇥self._noclipProbe = probe\nend\n",
         "function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)\n⇥self._noclipProbe = probe\nend\n"
         "\n"
         f"-- {NOTE} turns the bot fast path on or off for this validator (see the\n"
         "-- header); nil = ValidationConfig.Movement.BotFastPath.\n"
         "function MovementValidator.SetBotFastPath(self: Validator, on: boolean?)\n"
         "⇥self._botFastPath = if on == nil then V.BotFastPath == true else on\n"
         "end\n"),
        ("⇥⇥return demote, last.Position, \"BaseField\"\n⇥end\n⇥if exempt(track, now) or last == nil then\n",
         "⇥⇥return demote, last.Position, \"BaseField\"\n⇥end\n"
         f"⇥-- {NOTE} ValidationConfig.Movement.BotFastPath: a bot (server-driven) stops\n"
         "⇥-- here. Everything below judges client-owned motion: a bot's reports go nowhere, the service never pulls a bot back\n"
         "⇥-- (pullBack) and answers IsTrusted / ShouldDropCarried / GetTrustedPosition / GetSpeedEnvelope for bots without this\n"
         "⇥-- track. Kept above, as for everyone: the state bookkeeping, the grounded and spawn windows, the ink support and its\n"
         "⇥-- demotions, the base fence. Kept here: the position history as the full path records it (GetObservedVelocity: the\n"
         "⇥-- squid look-ahead, the fall timing of a state request) and a pending correction's expiry; not the speed bookkeeping.\n"
         "⇥if self._botFastPath and track.ServerDriven then\n"
         "⇥⇥if exempt(track, now) or last == nil then\n"
         "⇥⇥⇥track.Correction = nil\n"
         "⇥⇥⇥table.clear(points)\n"
         "⇥⇥⇥table.insert(points, { Time = now, Position = position })\n"
         "⇥⇥⇥return demote, nil\n"
         "⇥⇥end\n"
         "⇥⇥if track.Correction ~= nil and now >= track.CorrectionUntil then\n"
         "⇥⇥⇥track.Correction = nil\n"
         "⇥⇥end\n"
         "⇥⇥table.insert(points, { Time = now, Position = position })\n"
         "⇥⇥while #points > 2 and now - points[1].Time > V.HistorySeconds do\n"
         "⇥⇥⇥table.remove(points, 1)\n"
         "⇥⇥end\n"
         "⇥⇥return demote, nil\n"
         "⇥end\n"
         "⇥if exempt(track, now) or last == nil then\n"),
    ]),
    (S + "MovementValidationService", B, [
        ("⇥geometry is pulled back as a teleport.\n⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).\n",
         "⇥geometry is pulled back as a teleport.\n"
         f"⇥{NOTE} ValidationConfig.Movement.BotFastPath (OFF): a bot's sample stops after\n"
         "⇥the validator's base fence (MovementValidator's header: the checks that judge client-owned motion are skipped; the\n"
         "⇥ground sample, the ink support and demotions, the fence and the history stay). SetBotFastPath(on?) (dev / A-B) sets it\n"
         "⇥at runtime; nil = the config's value.\n"
         "⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).\n"),
        ("local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any\n",
         "local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any\n"
         f"local botFastPathOverride: boolean? = nil -- {NOTE} SetBotFastPath; nil = the config's\n"),
        ("⇥validator:SetNoclipProbe(noclipProbe)\n",
         "⇥validator:SetNoclipProbe(noclipProbe)\n"
         f"⇥-- {NOTE} an override set before Init (SetBotFastPath)\n"
         "⇥if botFastPathOverride ~= nil then\n"
         "⇥⇥validator:SetBotFastPath(botFastPathOverride)\n"
         "⇥end\n"),
        ("⇥return validator ~= nil and validator:IsSliding(id, now())\nend\n\nreturn MovementValidationService\n",
         "⇥return validator ~= nil and validator:IsSliding(id, now())\nend\n"
         "\n"
         "--[[\n"
         f"⇥{NOTE} Dev / A-B measurements only (a playtest probe): turns the bot\n"
         "⇥fast path (ValidationConfig.Movement.BotFastPath) on or off for this server's validator; nil = the config's value.\n"
         "]]\n"
         "function MovementValidationService:SetBotFastPath(on: boolean?)\n"
         "⇥if on ~= nil and type(on) ~= \"boolean\" then\n"
         "⇥⇥error(\"MovementValidationService:SetBotFastPath: on must be a boolean or nil\", 2)\n"
         "⇥end\n"
         "⇥botFastPathOverride = on\n"
         "⇥if validator ~= nil then\n"
         "⇥⇥validator:SetBotFastPath(on)\n"
         "⇥end\n"
         "end\n"
         "\n"
         "return MovementValidationService\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (audit 2026-11-14, round 8b: the bot validation fast path): ValidationConfig.Movement.BotFastPath (default
-- false = today). On: a bot's (server-driven) sample stops after the base fence; the speed / teleport / stall / flight /
-- spawn-grace checks (client-owned motion only: a bot's reports go nowhere, the service never pulls a bot back) are
-- skipped. Kept for bots, the same as off: the ink support bookkeeping and its demotions, the base fence, the position
-- history (GetObservedVelocity), the windows a state request reads. Players: unchanged. The validator runs on fakes (its
-- own copy of the switch: the config is frozen; SetBotFastPath sets it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
local MOVEMENT = PlayerConfig.Movement
local TICK = 1 / 30
local ID = 9
local Y = 3

type Report = { Category: string, Severity: MovementValidator.Severity, Detail: string }
type Step = { Demote: number?, Correction: Vector3?, Reason: string? }
type SampleOptions = { Relation: string?, FriendlyNear: boolean? }

-- the speed limit a KidGround combatant is judged against, and one sample's teleport budget
local SPEED_LIMIT = MOVEMENT.Run.TopSpeed * V.SpeedTolerance + V.SpeedSlack
local FASTEST = math.max(MOVEMENT.Swim.TopSpeed, MOVEMENT.Run.TopSpeed, MOVEMENT.DrySquid.TopSpeed)
local TELEPORT_BUDGET = FASTEST * V.SpeedTolerance * TICK + V.TeleportSlack
local FAST = SPEED_LIMIT * 1.5 -- over the speed limit, inside one sample's teleport budget (checked below)
local WALK = MOVEMENT.Run.TopSpeed * 0.5

local function sample(time: number, options: SampleOptions?): MovementValidator.Sample
⇥local o: SampleOptions = options or {}
⇥return {
⇥⇥Grounded = true,
⇥⇥OwnerId = 0,
⇥⇥Relation = (o.Relation or "Neutral") :: any,
⇥⇥Normal = Vector3.yAxis,
⇥⇥Part = nil,
⇥⇥Height = 0,
⇥⇥Time = time,
⇥⇥FriendlyNear = o.FriendlyNear,
⇥}
end

-- A validator with the fast path `fast`; `bot`: ID is server-driven.
local function newValidator(fast: boolean, bot: boolean): (MovementValidator.Validator, { Report })
⇥local reports: { Report } = {}
⇥local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, detail: string)
⇥⇥table.insert(reports, { Category = category, Severity = severity, Detail = detail })
⇥end)
⇥validator:SetBotFastPath(fast)
⇥if bot then
⇥⇥validator:SetServerDriven(ID, true, 0)
⇥end
⇥return validator, reports
end

-- Moves along +X at `speed` (studs/s) for `seconds` in `state` from `start` at `time`, never applying a correction.
-- Returns every sample's result, the last position and the time.
local function run(
⇥validator: MovementValidator.Validator,
⇥state: number,
⇥speed: number,
⇥seconds: number,
⇥start: Vector3,
⇥time: number,
⇥options: SampleOptions?
): ({ Step }, Vector3, number)
⇥local steps: { Step } = {}
⇥local position = start
⇥for _ = 1, math.floor(seconds / TICK + 0.5) do
⇥⇥time += TICK
⇥⇥position += Vector3.new(speed * TICK, 0, 0)
⇥⇥local demote, correction, reason = validator:Observe(ID, time, position, sample(time, options), state)
⇥⇥table.insert(steps, { Demote = demote, Correction = correction, Reason = reason })
⇥end
⇥return steps, position, time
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

local function trackOf(validator: MovementValidator.Validator): any
⇥return (validator :: any)._tracks[ID]
end

local function sourceOf(instance: Instance): string?
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("the bot validation fast path (round 8b)", function()
⇥⇥t.it("is off today; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it", function()
⇥⇥⇥t.expect(V.BotFastPath).toBe(false)
⇥⇥⇥local validator: any = MovementValidator.new(function() end)
⇥⇥⇥t.expect(validator._botFastPath).toBe(false)
⇥⇥⇥validator:SetBotFastPath(true)
⇥⇥⇥t.expect(validator._botFastPath).toBe(true)
⇥⇥⇥validator:SetBotFastPath(nil)
⇥⇥⇥t.expect(validator._botFastPath).toBe(false)
⇥⇥⇥local service = Services:FindFirstChild("MovementValidationService")
⇥⇥⇥local source = if service ~= nil then sourceOf(service) else nil
⇥⇥⇥if source ~= nil then -- readable from Edit-mode runs only
⇥⇥⇥⇥t.expect(string.find(source, "function MovementValidationService:SetBotFastPath(on: boolean?)", 1, true) ~= nil).toBe(true)
⇥⇥⇥⇥t.expect(string.find(source, "validator:SetBotFastPath(on)", 1, true) ~= nil).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("a bot too fast for its envelope: judged off (Movement.Speed, as today), skipped on; the same history and velocity", function()
⇥⇥⇥t.expect(FAST * TICK < TELEPORT_BUDGET).toBe(true) -- the run is a speed case, never a teleport
⇥⇥⇥local off, offReports = newValidator(false, true)
⇥⇥⇥local on, onReports = newValidator(true, true)
⇥⇥⇥local offSteps = run(off, Id.KidGround, FAST, 2, Vector3.new(0, Y, 0), 0)
⇥⇥⇥local onSteps = run(on, Id.KidGround, FAST, 2, Vector3.new(0, Y, 0), 0)
⇥⇥⇥t.expect(count(offReports, "Movement.Speed") > 0).toBe(true)
⇥⇥⇥t.expect(count(offReports, "Movement.Teleport")).toBe(0)
⇥⇥⇥t.expect(#onReports).toBe(0)
⇥⇥⇥for index, step in offSteps do -- a bot is never pulled back for speed, either way
⇥⇥⇥⇥t.expect(step.Correction).toBeNil()
⇥⇥⇥⇥t.expect(onSteps[index].Correction).toBeNil()
⇥⇥⇥end
⇥⇥⇥t.expect(#trackOf(on).Points).toBe(#trackOf(off).Points)
⇥⇥⇥t.expect(on:GetObservedVelocity(ID)).toBe(off:GetObservedVelocity(ID))
⇥⇥⇥t.expect(on:GetValidatedPosition(ID)).toBe(off:GetValidatedPosition(ID))
⇥⇥⇥t.expect(trackOf(on).SpeedStrikes).toBe(0) -- the speed bookkeeping does not run
⇥⇥end)

⇥⇥t.it("the base fence puts a bot back out the same way on and off (the correction, its target, BaseField)", function()
⇥⇥⇥local results: { { Step } } = {}
⇥⇥⇥for _, fast in { false, true } do
⇥⇥⇥⇥local validator = newValidator(fast, true)
⇥⇥⇥⇥validator:SetFence(function(_id: number, position: Vector3): boolean
⇥⇥⇥⇥⇥return position.X > 10
⇥⇥⇥⇥end)
⇥⇥⇥⇥local steps = run(validator, Id.KidGround, WALK, 3, Vector3.new(0, Y, 0), 0)
⇥⇥⇥⇥table.insert(results, steps)
⇥⇥⇥end
⇥⇥⇥local offSteps, onSteps = results[1], results[2]
⇥⇥⇥local fenced = 0
⇥⇥⇥for index, step in offSteps do
⇥⇥⇥⇥local other = onSteps[index]
⇥⇥⇥⇥t.expect(other.Correction).toBe(step.Correction)
⇥⇥⇥⇥t.expect(other.Reason).toBe(step.Reason)
⇥⇥⇥⇥if step.Reason == "BaseField" then
⇥⇥⇥⇥⇥fenced += 1
⇥⇥⇥⇥⇥t.expect((step.Correction :: Vector3).X <= 10).toBe(true)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(fenced > 0).toBe(true)
⇥⇥end)

⇥⇥t.it("the ink demotions are the same on and off: a swimming squid with no friendly ink, a kid on enemy ink", function()
⇥⇥⇥local cases: { { State: number, Options: SampleOptions, Target: number } } = {
⇥⇥⇥⇥{ State = Id.SquidSwimming, Options = { Relation = "Neutral", FriendlyNear = false }, Target = Id.SquidDry },
⇥⇥⇥⇥{ State = Id.KidGround, Options = { Relation = "Hostile" }, Target = Id.KidEnemyInk },
⇥⇥⇥}
⇥⇥⇥for _, case in cases do
⇥⇥⇥⇥local off = newValidator(false, true)
⇥⇥⇥⇥local on = newValidator(true, true)
⇥⇥⇥⇥local seconds = SQUID_V.StateTimeout + 1
⇥⇥⇥⇥local offSteps = run(off, case.State, WALK * 0.5, seconds, Vector3.new(0, Y, 0), 0, case.Options)
⇥⇥⇥⇥local onSteps = run(on, case.State, WALK * 0.5, seconds, Vector3.new(0, Y, 0), 0, case.Options)
⇥⇥⇥⇥local demoted = 0
⇥⇥⇥⇥for index, step in offSteps do
⇥⇥⇥⇥⇥t.expect(onSteps[index].Demote).toBe(step.Demote)
⇥⇥⇥⇥⇥if step.Demote ~= nil then
⇥⇥⇥⇥⇥⇥demoted += 1
⇥⇥⇥⇥⇥⇥t.expect(step.Demote).toBe(case.Target)
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥⇥t.expect(demoted > 0).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("a player is judged exactly the same with the switch on (the same reports and corrections)", function()
⇥⇥⇥local off, offReports = newValidator(false, false)
⇥⇥⇥local on, onReports = newValidator(true, false)
⇥⇥⇥local offSteps = run(off, Id.KidGround, FAST, 3, Vector3.new(0, Y, 0), 0)
⇥⇥⇥local onSteps = run(on, Id.KidGround, FAST, 3, Vector3.new(0, Y, 0), 0)
⇥⇥⇥t.expect(count(offReports, "Movement.Speed") > 0).toBe(true)
⇥⇥⇥t.expect(#onReports).toBe(#offReports)
⇥⇥⇥for index, report in offReports do
⇥⇥⇥⇥t.expect(onReports[index].Category).toBe(report.Category)
⇥⇥⇥⇥t.expect(onReports[index].Detail).toBe(report.Detail)
⇥⇥⇥end
⇥⇥⇥for index, step in offSteps do
⇥⇥⇥⇥t.expect(onSteps[index].Correction).toBe(step.Correction)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("a bot's state requests get the same answers on and off (the support windows and the fall timing they read)", function()
⇥⇥⇥local results: { { any } } = {}
⇥⇥⇥for _, fast in { false, true } do
⇥⇥⇥⇥local validator = newValidator(fast, true)
⇥⇥⇥⇥local _, _, time = run(validator, Id.SquidSwimming, WALK, 1, Vector3.new(0, Y, 0), 0, { Relation = "Friendly" })
⇥⇥⇥⇥local answers: { any } = {}
⇥⇥⇥⇥for _, requested in { Id.SquidSwimming, Id.KidGround, Id.SquidWallSwimming } do
⇥⇥⇥⇥⇥local ok, why = validator:ValidateStateRequest(ID, requested, sample(time, { Relation = "Neutral" }), time + 0.1)
⇥⇥⇥⇥⇥table.insert(answers, { Ok = ok, Why = why or "" })
⇥⇥⇥⇥end
⇥⇥⇥⇥-- in the air: a grounded request reads the observed fall (GetObservedVelocity over the kept history)
⇥⇥⇥⇥local air = sample(time + 1)
⇥⇥⇥⇥air.Grounded = false
⇥⇥⇥⇥air.Height = 3
⇥⇥⇥⇥local okAir, whyAir = validator:ValidateStateRequest(ID, Id.KidGround, air, time + 1)
⇥⇥⇥⇥table.insert(answers, { Ok = okAir, Why = whyAir or "" })
⇥⇥⇥⇥table.insert(results, answers)
⇥⇥⇥end
⇥⇥⇥t.expect(results[2]).toEqual(results[1])
⇥⇥end)

⇥⇥t.it("a scripted state resets a bot's history the same way on and off", function()
⇥⇥⇥for _, fast in { false, true } do
⇥⇥⇥⇥local validator = newValidator(fast, true)
⇥⇥⇥⇥local _, position, time = run(validator, Id.KidGround, WALK, 1, Vector3.new(0, Y, 0), 0)
⇥⇥⇥⇥t.expect(#trackOf(validator).Points > 1).toBe(true)
⇥⇥⇥⇥run(validator, Id.SuperJumpTravel, WALK, 0.5, position, time)
⇥⇥⇥⇥t.expect(#trackOf(validator).Points).toBe(1)
⇥⇥⇥end
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "BotValidationFastPath.spec", SPEC),
]
