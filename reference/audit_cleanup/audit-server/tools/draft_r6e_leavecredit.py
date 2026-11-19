#!/usr/bin/env python3
"""Draft R6E (round 5, ROUND5.md "audit-server" item 3): server_match #20, environment-kill credit for a combatant lost
without an elimination, behind a switch, default OFF (today).

findings/server_match.md #20 (DamageModel 455-461): a living combatant that loses its character without an elimination
(the root below the destroy height, the player leaving) leaves with "no event, no credit": the losing client can deny a
kill. The audit's fix: credit the last attacker as an Environment kill first. Built behind DamageModel's
LEAVE_KILL_CREDIT = false (today). On: while combat counts (DamageModel's existing tracking flag, off during the match
phases that lock controls, so a round's reset never credits anyone) and a recent attacker could still damage the victim
(the same rule as a sea death: SeaDeath.KillCreditWindow, CanDamage), the leave is an Environment elimination credited to
that attacker (the Eliminated signal and the kill feed remote, with assists), built before the history is cleared, with no
state change (the combatant is already out) and no victim burst (there is no body). Spec hook :SetLeaveKillCredit.
Turn it on only after a live check (a leave mid-fight; a fall below the destroy height): MatchService / RespawnService
then see an elimination for a combatant that is gone. Spec Audit/Server/LeaveKillCredit on DamageFakes.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6e_leavecredit.py
"""

NAME = "R6E"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 5: server_match#20)"

JOBS = [
    (S + "DamageService.DamageModel", "pull", [
        ("⇥_combatOff: boolean, -- (2026-10-16) SetCombatTracking(false): hits start no in-combat window\n",
         "⇥_combatOff: boolean, -- (2026-10-16) SetCombatTracking(false): hits start no in-combat window\n"
         f"⇥_leaveCredit: boolean?, -- {NOTE} SetLeaveKillCredit's override of LEAVE_KILL_CREDIT\n"),
        ("local SEA = PlayerConfig.SeaDeath\n",
         "local SEA = PlayerConfig.SeaDeath\n"
         f"-- {NOTE} a combatant that leaves the fight without an elimination (its character lost\n"
         "-- below the destroy height, the player gone) while a recent attacker could still damage it is an Environment\n"
         "-- elimination credited to that attacker (SeaDeath.KillCreditWindow, as a sea death), so a losing client can't deny\n"
         "-- the kill. false = no event, no credit (today). Turn on only after a live check of a leave mid-fight.\n"
         "local LEAVE_KILL_CREDIT = false\n"),
        ("⇥⇥_combatOff = false,\n",
         "⇥⇥_combatOff = false,\n"
         "⇥⇥_leaveCredit = nil,\n"),
        ("⇥⇥-- Left the fight without an elimination (despawned or reset elsewhere): no event, no credit.\n"
         "⇥⇥record.Alive = false\n"
         "⇥⇥record.Health = 0\n"
         "⇥⇥self:_clearHistory(record)\n"
         "⇥⇥self:_publish(record, true)\n"
         "⇥end\n",
         "⇥⇥-- Left the fight without an elimination (despawned or reset elsewhere): no event, no credit.\n"
         f"⇥⇥-- {NOTE} unless LEAVE_KILL_CREDIT: while combat counts (never a match's reset) and a recent\n"
         "⇥⇥-- attacker could still damage it, the leave is an Environment elimination credited to that attacker\n"
         "⇥⇥local credit: EliminationEvent? = nil\n"
         "⇥⇥local creditOn = if self._leaveCredit ~= nil then self._leaveCredit else LEAVE_KILL_CREDIT\n"
         "⇥⇥if creditOn and not self._combatOff then\n"
         "⇥⇥⇥local now = self._env.Clock()\n"
         "⇥⇥⇥local killerId = self:_creditedAttacker(record, now)\n"
         "⇥⇥⇥if killerId ~= nil then\n"
         "⇥⇥⇥⇥credit = self:_leaveEvent(record, killerId, now) -- before the history is cleared (assists)\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥⇥record.Alive = false\n"
         "⇥⇥record.Health = 0\n"
         "⇥⇥self:_clearHistory(record)\n"
         "⇥⇥self:_publish(record, true)\n"
         "⇥⇥if credit ~= nil then\n"
         "⇥⇥⇥self._signals.Eliminated:Fire(credit)\n"
         "⇥⇥⇥self._env.FireAll(\"CombatantEliminated\", credit)\n"
         "⇥⇥end\n"
         "⇥end\n"),
        ("function DamageModel._clearHistory(self: DamageModel, record: HealthRecord)\n",
         f"-- {NOTE} The Environment elimination of a combatant that left the fight: no state change (it is\n"
         "-- already out), no victim burst (there is no body); the same fields as _markEliminated's event.\n"
         "function DamageModel._leaveEvent(self: DamageModel, record: HealthRecord, killerId: CombatantId, now: number): EliminationEvent\n"
         "⇥local env = self._env\n"
         "⇥local victimId = record.Id\n"
         "⇥local assists = self:_collectAssists(record, killerId, now)\n"
         "⇥table.freeze(assists)\n"
         "⇥local event: EliminationEvent = {\n"
         "⇥⇥VictimId = victimId,\n"
         "⇥⇥KillerId = killerId,\n"
         "⇥⇥AssistIds = assists,\n"
         "⇥⇥SourceKind = \"Environment\",\n"
         "⇥⇥WeaponId = nil,\n"
         "⇥⇥SubWeaponId = nil,\n"
         "⇥⇥SpecialId = nil,\n"
         "⇥⇥Position = env.GetFeetPosition(victimId) or Vector3.zero,\n"
         "⇥⇥ServerTime = env.ServerNow(),\n"
         "⇥⇥Headshot = nil,\n"
         "⇥⇥KillerName = self:_displayName(killerId),\n"
         "⇥⇥VictimName = self:_displayName(victimId),\n"
         "⇥}\n"
         "⇥table.freeze(event)\n"
         "⇥return event\n"
         "end\n\n"
         "function DamageModel._clearHistory(self: DamageModel, record: HealthRecord)\n"),
        ("function DamageModel.SetCombatTracking(self: DamageModel, enabled: boolean)\n",
         f"-- {NOTE} Specs: LEAVE_KILL_CREDIT for this model (nil restores the constant).\n"
         "function DamageModel.SetLeaveKillCredit(self: DamageModel, enabled: boolean?)\n"
         "⇥self._leaveCredit = enabled\n"
         "end\n\n"
         "function DamageModel.SetCombatTracking(self: DamageModel, enabled: boolean)\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 5: server_match#20): a combatant that leaves the fight without an elimination, a rule
-- option whose default keeps today's behaviour (DamageModel LEAVE_KILL_CREDIT = false: no event, no credit). On: while
-- combat counts and a recent attacker could still damage it, the leave is an Environment elimination credited to that
-- attacker. On DamageFakes (no services).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Parent.Parent.Damage.Support.DamageFakes)

local STATE = CharacterState.Id
local SHOOTER, VICTIM = 1, 2

local function hit(): any
⇥return { VictimId = VICTIM, AttackerId = SHOOTER, Amount = 30, SourceKind = "Weapon", WeaponId = "InkAK" }
end

return function(t: TestKit.Context)
⇥local world: any
⇥local model: any
⇥local eliminations: { any }

⇥t.beforeEach(function()
⇥⇥world = DamageFakes.world()
⇥⇥world.AddCombatant(SHOOTER, { Team = 1 })
⇥⇥world.AddCombatant(VICTIM, { Team = 2 })
⇥⇥local _signals
⇥⇥model, _signals, eliminations = DamageFakes.damage(world)
⇥end)

⇥t.describe("leaving the fight without an elimination (server_match#20)", function()
⇥⇥t.it("off (today): no event, no credit", function()
⇥⇥⇥model:ApplyDamage(hit())
⇥⇥⇥world.ForceState(VICTIM, STATE.None) -- the character is lost (below the destroy height / the player left)
⇥⇥⇥t.expect(#eliminations).toBe(0)
⇥⇥end)

⇥⇥t.it("on: the last attacker within the window gets an Environment splat", function()
⇥⇥⇥model:SetLeaveKillCredit(true)
⇥⇥⇥model:ApplyDamage(hit())
⇥⇥⇥world.ForceState(VICTIM, STATE.None)
⇥⇥⇥t.expect(#eliminations).toBe(1)
⇥⇥⇥local event = eliminations[1]
⇥⇥⇥t.expect(event.VictimId).toBe(VICTIM)
⇥⇥⇥t.expect(event.KillerId).toBe(SHOOTER)
⇥⇥⇥t.expect(event.SourceKind).toBe("Environment")
⇥⇥end)

⇥⇥t.it("on: no credit once the window has passed, without an attacker, or while combat does not count (a reset)", function()
⇥⇥⇥model:SetLeaveKillCredit(true)
⇥⇥⇥model:ApplyDamage(hit())
⇥⇥⇥world.Advance(PlayerConfig.SeaDeath.KillCreditWindow + 1)
⇥⇥⇥world.ForceState(VICTIM, STATE.None)
⇥⇥⇥t.expect(#eliminations).toBe(0)
⇥⇥⇥world.ForceState(VICTIM, STATE.KidGround) -- a new life
⇥⇥⇥world.ForceState(VICTIM, STATE.None) -- left with no attacker at all
⇥⇥⇥t.expect(#eliminations).toBe(0)
⇥⇥⇥world.ForceState(VICTIM, STATE.KidGround)
⇥⇥⇥model:ApplyDamage(hit())
⇥⇥⇥model:SetCombatTracking(false) -- the match phases that lock controls (a reset)
⇥⇥⇥world.ForceState(VICTIM, STATE.None)
⇥⇥⇥t.expect(#eliminations).toBe(0)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LeaveKillCredit.spec", SPEC),
]
