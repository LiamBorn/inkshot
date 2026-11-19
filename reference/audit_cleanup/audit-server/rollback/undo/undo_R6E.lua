local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.DamageService.DamageModel", 851573451, 637474744, {
	{ [==[-- (audit 2026-11-13, round 5: server_match#20) Specs: LEAVE_KILL_CREDIT for this model (nil restores the constant).
function DamageModel.SetLeaveKillCredit(self: DamageModel, enabled: boolean?)
⇥self._leaveCredit = enabled
end

function DamageModel.SetCombatTracking(self: DamageModel, enabled: boolean)
]==], [==[function DamageModel.SetCombatTracking(self: DamageModel, enabled: boolean)
]==] },
	{ [==[-- (audit 2026-11-13, round 5: server_match#20) The Environment elimination of a combatant that left the fight: no state change (it is
-- already out), no victim burst (there is no body); the same fields as _markEliminated's event.
function DamageModel._leaveEvent(self: DamageModel, record: HealthRecord, killerId: CombatantId, now: number): EliminationEvent
⇥local env = self._env
⇥local victimId = record.Id
⇥local assists = self:_collectAssists(record, killerId, now)
⇥table.freeze(assists)
⇥local event: EliminationEvent = {
⇥⇥VictimId = victimId,
⇥⇥KillerId = killerId,
⇥⇥AssistIds = assists,
⇥⇥SourceKind = "Environment",
⇥⇥WeaponId = nil,
⇥⇥SubWeaponId = nil,
⇥⇥SpecialId = nil,
⇥⇥Position = env.GetFeetPosition(victimId) or Vector3.zero,
⇥⇥ServerTime = env.ServerNow(),
⇥⇥Headshot = nil,
⇥⇥KillerName = self:_displayName(killerId),
⇥⇥VictimName = self:_displayName(victimId),
⇥}
⇥table.freeze(event)
⇥return event
end

function DamageModel._clearHistory(self: DamageModel, record: HealthRecord)
]==], [==[function DamageModel._clearHistory(self: DamageModel, record: HealthRecord)
]==] },
	{ [==[⇥⇥-- Left the fight without an elimination (despawned or reset elsewhere): no event, no credit.
⇥⇥-- (audit 2026-11-13, round 5: server_match#20) unless LEAVE_KILL_CREDIT: while combat counts (never a match's reset) and a recent
⇥⇥-- attacker could still damage it, the leave is an Environment elimination credited to that attacker
⇥⇥local credit: EliminationEvent? = nil
⇥⇥local creditOn = if self._leaveCredit ~= nil then self._leaveCredit else LEAVE_KILL_CREDIT
⇥⇥if creditOn and not self._combatOff then
⇥⇥⇥local now = self._env.Clock()
⇥⇥⇥local killerId = self:_creditedAttacker(record, now)
⇥⇥⇥if killerId ~= nil then
⇥⇥⇥⇥credit = self:_leaveEvent(record, killerId, now) -- before the history is cleared (assists)
⇥⇥⇥end
⇥⇥end
⇥⇥record.Alive = false
⇥⇥record.Health = 0
⇥⇥self:_clearHistory(record)
⇥⇥self:_publish(record, true)
⇥⇥if credit ~= nil then
⇥⇥⇥self._signals.Eliminated:Fire(credit)
⇥⇥⇥self._env.FireAll("CombatantEliminated", credit)
⇥⇥end
⇥end
]==], [==[⇥⇥-- Left the fight without an elimination (despawned or reset elsewhere): no event, no credit.
⇥⇥record.Alive = false
⇥⇥record.Health = 0
⇥⇥self:_clearHistory(record)
⇥⇥self:_publish(record, true)
⇥end
]==] },
	{ [==[⇥⇥_combatOff = false,
⇥⇥_leaveCredit = nil,
]==], [==[⇥⇥_combatOff = false,
]==] },
	{ [==[local SEA = PlayerConfig.SeaDeath
-- (audit 2026-11-13, round 5: server_match#20) a combatant that leaves the fight without an elimination (its character lost
-- below the destroy height, the player gone) while a recent attacker could still damage it is an Environment
-- elimination credited to that attacker (SeaDeath.KillCreditWindow, as a sea death), so a losing client can't deny
-- the kill. false = no event, no credit (today). Turn on only after a live check of a leave mid-fight.
local LEAVE_KILL_CREDIT = false
]==], [==[local SEA = PlayerConfig.SeaDeath
]==] },
	{ [==[⇥_combatOff: boolean, -- (2026-10-16) SetCombatTracking(false): hits start no in-combat window
⇥_leaveCredit: boolean?, -- (audit 2026-11-13, round 5: server_match#20) SetLeaveKillCredit's override of LEAVE_KILL_CREDIT
]==], [==[⇥_combatOff: boolean, -- (2026-10-16) SetCombatTracking(false): hits start no in-combat window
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "LeaveKillCredit.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("LeaveKillCredit.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
