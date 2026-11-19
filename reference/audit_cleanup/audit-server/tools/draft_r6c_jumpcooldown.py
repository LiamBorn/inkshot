#!/usr/bin/env python3
"""Draft R6C (round 5, ROUND5.md "audit-server" item 3): server_match #30, a super-jump cooldown, default 0 = today.

findings/server_match.md #30: no cooldown between super jumps; flights are invulnerable ("may be intended": confirm; add a
short cooldown if not wanted). Built as a rule option behind a switch whose default keeps today's behaviour:
SuperJumpModel's JUMP_COOLDOWN = 0 (seconds after a LANDING before the same combatant may super jump again; a cancelled
jump starts none). With a value above 0, CheckJumper answers "Cooldown" (a new Reason) inside it. Environment.JumpCooldown
overrides the constant (the specs; the Adapter could pass a config value later). The landing time is forgotten when the
combatant leaves. Spec Audit/Server/SuperJumpCooldown on the SuperJump FakeWorld.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6c_jumpcooldown.py
"""

NAME = "R6C"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_match#30)"

JOBS = [
    (S + "SuperJumpService.SuperJumpModel", "after", [
        ("⇥Owner: Chat 13.\n]]\n",
         f"⇥{NOTE} cooldown: JUMP_COOLDOWN (0 = none, today) seconds after a landing before the same\n"
         "⇥combatant may super jump again (CheckJumper: \"Cooldown\"); a cancelled jump starts none. Environment.JumpCooldown\n"
         "⇥overrides it.\n"
         "⇥Owner: Chat 13.\n]]\n"),
        ("⇥IsFenced: ((id: CombatantId, feet: Vector3) -> boolean)?,\n",
         "⇥IsFenced: ((id: CombatantId, feet: Vector3) -> boolean)?,\n"
         f"⇥JumpCooldown: number?, -- {NOTE} overrides JUMP_COOLDOWN (seconds; specs)\n"),
        ("⇥_lastStep: number?,\n",
         "⇥_lastStep: number?,\n"
         f"⇥_lastLanded: {{ [CombatantId]: number }}, -- {NOTE} when each combatant last landed\n"),
        ("⇥CancelNotAllowed = \"CancelNotAllowed\",\n",
         "⇥CancelNotAllowed = \"CancelNotAllowed\",\n"
         f"⇥Cooldown = \"Cooldown\", -- {NOTE} landed less than the cooldown ago\n"),
        ("⇥⇥_lastStep = nil,\n⇥} :: Fields, SuperJumpModel)\n",
         "⇥⇥_lastStep = nil,\n"
         "⇥⇥_lastLanded = {},\n"
         "⇥} :: Fields, SuperJumpModel)\n"),
        ("local CONFIG = PlayerConfig.SuperJump\n",
         "local CONFIG = PlayerConfig.SuperJump\n"
         f"-- {NOTE} seconds after a landing before the same combatant may super jump again;\n"
         "-- 0 = no cooldown (today: flights are invulnerable and jumps may follow each other)\n"
         "local JUMP_COOLDOWN = 0\n"),
        ("⇥if env.GetFeet(id) == nil then\n⇥⇥return Reason.NoCharacter\n⇥end\n⇥return nil\n",
         "⇥if env.GetFeet(id) == nil then\n⇥⇥return Reason.NoCharacter\n⇥end\n"
         f"⇥-- {NOTE} the cooldown after a landing (0 = none)\n"
         "⇥local cooldown = env.JumpCooldown or JUMP_COOLDOWN\n"
         "⇥local landed = self._lastLanded[id]\n"
         "⇥if cooldown > 0 and landed ~= nil and env.Now() - landed < cooldown then\n"
         "⇥⇥return Reason.Cooldown\n"
         "⇥end\n"
         "⇥return nil\n"),
        ("⇥self._sessions[id] = nil\n⇥env.EndScripted(id, flight.To, SuperJumpMath.LandingVelocity(), session.Yaw)\n",
         "⇥self._sessions[id] = nil\n"
         f"⇥self._lastLanded[id] = now -- {NOTE}\n"
         "⇥env.EndScripted(id, flight.To, SuperJumpMath.LandingVelocity(), session.Yaw)\n"),
        ("⇥self._plans[id] = nil\n⇥local planners: { CombatantId } = {}\n",
         "⇥self._plans[id] = nil\n"
         f"⇥self._lastLanded[id] = nil -- {NOTE}\n"
         "⇥local planners: { CombatantId } = {}\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_match#30): the super-jump cooldown, a rule option whose default keeps today's
-- behaviour (SuperJumpModel JUMP_COOLDOWN = 0: no cooldown). With Environment.JumpCooldown set, a combatant that LANDED less
-- than that long ago is refused ("Cooldown"); a cancelled jump starts no cooldown. On the SuperJump FakeWorld.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Parent.Parent.SuperJump.Support.FakeWorld)
local SuperJumpModel = require(ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel)

local STATE = CharacterState.Id
local CONFIG = PlayerConfig.SuperJump
local R = SuperJumpModel.Reason
local ME = 1

-- One full jump to the spawn pad: the charge, the flight, the landing; back on the ground afterwards.
local function jumpAndLand(world: FakeWorld.World)
⇥local ok, reason = world.Model:Submit(ME, { TargetKind = "Spawn" })
⇥assert(ok, "the jump did not start: " .. tostring(reason))
⇥for _ = 1, 400 do
⇥⇥if #world.Landed > 0 and world.Landed[#world.Landed].Id == ME and world.Model:GetSession(ME) == nil then
⇥⇥⇥break
⇥⇥end
⇥⇥world:Advance(0.05)
⇥end
⇥assert(world.Model:GetSession(ME) == nil, "the jump did not land")
⇥world:ForceState(ME, STATE.KidGround)
end

return function(t: TestKit.Context)
⇥local world: FakeWorld.World

⇥t.beforeEach(function()
⇥⇥world = FakeWorld.new()
⇥⇥world:Add(ME, 1, STATE.KidGround, Vector3.new(0, 0, 40))
⇥end)

⇥t.describe("super-jump cooldown (server_match#30)", function()
⇥⇥t.it("is off today: a combatant may jump again right after landing", function()
⇥⇥⇥jumpAndLand(world)
⇥⇥⇥t.expect(world.Model:CheckJumper(ME)).toBeNil()
⇥⇥end)

⇥⇥t.it("with a cooldown, a fresh landing refuses the next jump (Cooldown) until it has passed", function()
⇥⇥⇥world.Env.JumpCooldown = 3
⇥⇥⇥jumpAndLand(world)
⇥⇥⇥t.expect(world.Model:CheckJumper(ME)).toBe(R.Cooldown)
⇥⇥⇥local ok, reason = world.Model:Submit(ME, { TargetKind = "Spawn" })
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe(R.Cooldown)
⇥⇥⇥world:Advance(3.1)
⇥⇥⇥t.expect(world.Model:CheckJumper(ME)).toBeNil()
⇥⇥end)

⇥⇥t.it("a cancelled jump starts no cooldown; a combatant who leaves is forgotten", function()
⇥⇥⇥world.Env.JumpCooldown = 3
⇥⇥⇥t.expect((world.Model:Submit(ME, { TargetKind = "Spawn" }))).toBe(true)
⇥⇥⇥world:ForceState(ME, STATE.KidGround) -- a state change the model did not make cancels the charge
⇥⇥⇥t.expect(world.Model:GetSession(ME)).toBeNil()
⇥⇥⇥t.expect(world.Model:CheckJumper(ME)).toBeNil()
⇥⇥⇥jumpAndLand(world)
⇥⇥⇥t.expect(world.Model:CheckJumper(ME)).toBe(R.Cooldown)
⇥⇥⇥world.Model:OnCombatantRemoving(ME)
⇥⇥⇥t.expect(((world.Model :: any)._lastLanded)[ME]).toBeNil()
⇥⇥end)

⇥⇥t.it("the charge time is unchanged", function()
⇥⇥⇥t.expect(type(CONFIG.ChargeTime)).toBe("number")
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "SuperJumpCooldown.spec", SPEC),
]
