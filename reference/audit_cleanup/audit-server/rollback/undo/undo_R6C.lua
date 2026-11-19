local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel", 2452920460, 2107395774, {
	{ [==[⇥self._plans[id] = nil
⇥self._lastLanded[id] = nil -- (audit 2026-11-13, round 5: server_match#30)
⇥local planners: { CombatantId } = {}
]==], [==[⇥self._plans[id] = nil
⇥local planners: { CombatantId } = {}
]==] },
	{ [==[⇥self._sessions[id] = nil
⇥self._lastLanded[id] = now -- (audit 2026-11-13, round 5: server_match#30)
⇥env.EndScripted(id, flight.To, SuperJumpMath.LandingVelocity(), session.Yaw)
]==], [==[⇥self._sessions[id] = nil
⇥env.EndScripted(id, flight.To, SuperJumpMath.LandingVelocity(), session.Yaw)
]==] },
	{ [==[⇥if env.GetFeet(id) == nil then
⇥⇥return Reason.NoCharacter
⇥end
⇥-- (audit 2026-11-13, round 5: server_match#30) the cooldown after a landing (0 = none)
⇥local cooldown = env.JumpCooldown or JUMP_COOLDOWN
⇥local landed = self._lastLanded[id]
⇥if cooldown > 0 and landed ~= nil and env.Now() - landed < cooldown then
⇥⇥return Reason.Cooldown
⇥end
⇥return nil
]==], [==[⇥if env.GetFeet(id) == nil then
⇥⇥return Reason.NoCharacter
⇥end
⇥return nil
]==] },
	{ [==[local CONFIG = PlayerConfig.SuperJump
-- (audit 2026-11-13, round 5: server_match#30) seconds after a landing before the same combatant may super jump again;
-- 0 = no cooldown (today: flights are invulnerable and jumps may follow each other)
local JUMP_COOLDOWN = 0
]==], [==[local CONFIG = PlayerConfig.SuperJump
]==] },
	{ [==[⇥⇥_lastStep = nil,
⇥⇥_lastLanded = {},
⇥} :: Fields, SuperJumpModel)
]==], [==[⇥⇥_lastStep = nil,
⇥} :: Fields, SuperJumpModel)
]==] },
	{ [==[⇥CancelNotAllowed = "CancelNotAllowed",
⇥Cooldown = "Cooldown", -- (audit 2026-11-13, round 5: server_match#30) landed less than the cooldown ago
]==], [==[⇥CancelNotAllowed = "CancelNotAllowed",
]==] },
	{ [==[⇥_lastStep: number?,
⇥_lastLanded: { [CombatantId]: number }, -- (audit 2026-11-13, round 5: server_match#30) when each combatant last landed
]==], [==[⇥_lastStep: number?,
]==] },
	{ [==[⇥IsFenced: ((id: CombatantId, feet: Vector3) -> boolean)?,
⇥JumpCooldown: number?, -- (audit 2026-11-13, round 5: server_match#30) overrides JUMP_COOLDOWN (seconds; specs)
]==], [==[⇥IsFenced: ((id: CombatantId, feet: Vector3) -> boolean)?,
]==] },
	{ [==[⇥(audit 2026-11-13, round 5: server_match#30) cooldown: JUMP_COOLDOWN (0 = none, today) seconds after a landing before the same
⇥combatant may super jump again (CheckJumper: "Cooldown"); a cancelled jump starts none. Environment.JumpCooldown
⇥overrides it.
⇥Owner: Chat 13.
]]
]==], [==[⇥Owner: Chat 13.
]]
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "SuperJumpCooldown.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("SuperJumpCooldown.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
