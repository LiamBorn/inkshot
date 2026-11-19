local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 82580827, 2184587333, {
	{ [==[⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face
⇥⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) switch, OFF (false = today). true: a bot's (server-driven)
⇥⇥-- sample stops after the base fence: the speed, teleport, stall, flight and spawn-grace checks judge client-owned
⇥⇥-- motion only (a bot's reports go nowhere, the service never pulls a bot back). Kept for bots: the ground sample
⇥⇥-- (enemy-ink damage, ink refill), the ink support and its demotions, the base fence, the position history.
⇥⇥-- MovementValidationService:SetBotFastPath (dev / A-B) overrides it at runtime.
⇥⇥BotFastPath = false,
]==], [==[⇥⇥NoclipMinDepth = 0.1, -- studs: a path ending inside solid geometry at least this far behind the entry face
]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService.MovementValidator", 781887539, 1500353453, {
	{ [==[⇥⇥return demote, last.Position, "BaseField"
⇥end
⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) ValidationConfig.Movement.BotFastPath: a bot (server-driven) stops
⇥-- here. Everything below judges client-owned motion: a bot's reports go nowhere, the service never pulls a bot back
⇥-- (pullBack) and answers IsTrusted / ShouldDropCarried / GetTrustedPosition / GetSpeedEnvelope for bots without this
⇥-- track. Kept above, as for everyone: the state bookkeeping, the grounded and spawn windows, the ink support and its
⇥-- demotions, the base fence. Kept here: the position history as the full path records it (GetObservedVelocity: the
⇥-- squid look-ahead, the fall timing of a state request) and a pending correction's expiry; not the speed bookkeeping.
⇥if self._botFastPath and track.ServerDriven then
⇥⇥if exempt(track, now) or last == nil then
⇥⇥⇥track.Correction = nil
⇥⇥⇥table.clear(points)
⇥⇥⇥table.insert(points, { Time = now, Position = position })
⇥⇥⇥return demote, nil
⇥⇥end
⇥⇥if track.Correction ~= nil and now >= track.CorrectionUntil then
⇥⇥⇥track.Correction = nil
⇥⇥end
⇥⇥table.insert(points, { Time = now, Position = position })
⇥⇥while #points > 2 and now - points[1].Time > V.HistorySeconds do
⇥⇥⇥table.remove(points, 1)
⇥⇥end
⇥⇥return demote, nil
⇥end
⇥if exempt(track, now) or last == nil then
]==], [==[⇥⇥return demote, last.Position, "BaseField"
⇥end
⇥if exempt(track, now) or last == nil then
]==] },
	{ [==[function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)
⇥self._noclipProbe = probe
end

-- (audit 2026-11-14, round 8b: the bot validation fast path) turns the bot fast path on or off for this validator (see the
-- header); nil = ValidationConfig.Movement.BotFastPath.
function MovementValidator.SetBotFastPath(self: Validator, on: boolean?)
⇥self._botFastPath = if on == nil then V.BotFastPath == true else on
end
]==], [==[function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)
⇥self._noclipProbe = probe
end
]==] },
	{ [==[⇥⇥_noclipProbe = nil,
⇥⇥_botFastPath = V.BotFastPath == true, -- (audit 2026-11-14, round 8b: the bot validation fast path)
⇥} :: ValidatorData, MovementValidator)
]==], [==[⇥⇥_noclipProbe = nil,
⇥} :: ValidatorData, MovementValidator)
]==] },
	{ [==[⇥_noclipCheck: boolean,
⇥_noclipProbe: NoclipProbe?,
⇥_botFastPath: boolean, -- (audit 2026-11-14, round 8b: the bot validation fast path) BotFastPath's copy (SetBotFastPath)
}
]==], [==[⇥_noclipCheck: boolean,
⇥_noclipProbe: NoclipProbe?,
}
]==] },
	{ [==[⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.
⇥  (audit 2026-11-14, round 8b: the bot validation fast path) switch ValidationConfig.Movement.BotFastPath, OFF:
⇥      a bot's (ServerDriven) sample stops after the base fence. The state bookkeeping, the grounded and spawn windows,
⇥      the ink support and its demotions, the fence and the position history run as before; the speed, teleport,
⇥      stall, flight and spawn-grace checks (client-owned motion: a bot's reports go nowhere, the service never pulls
⇥      it back) do not. SetBotFastPath(on?) sets this validator's copy (nil = the config's).
]==], [==[⇥      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.
]==] },
} },
{ "ServerScriptService.Server.Services.MovementValidationService", 3976943804, 3512266855, {
	{ [==[⇥return validator ~= nil and validator:IsSliding(id, now())
end

--[[
⇥(audit 2026-11-14, round 8b: the bot validation fast path) Dev / A-B measurements only (a playtest probe): turns the bot
⇥fast path (ValidationConfig.Movement.BotFastPath) on or off for this server's validator; nil = the config's value.
]]
function MovementValidationService:SetBotFastPath(on: boolean?)
⇥if on ~= nil and type(on) ~= "boolean" then
⇥⇥error("MovementValidationService:SetBotFastPath: on must be a boolean or nil", 2)
⇥end
⇥botFastPathOverride = on
⇥if validator ~= nil then
⇥⇥validator:SetBotFastPath(on)
⇥end
end

return MovementValidationService
]==], [==[⇥return validator ~= nil and validator:IsSliding(id, now())
end

return MovementValidationService
]==] },
	{ [==[⇥validator:SetNoclipProbe(noclipProbe)
⇥-- (audit 2026-11-14, round 8b: the bot validation fast path) an override set before Init (SetBotFastPath)
⇥if botFastPathOverride ~= nil then
⇥⇥validator:SetBotFastPath(botFastPathOverride)
⇥end
]==], [==[⇥validator:SetNoclipProbe(noclipProbe)
]==] },
	{ [==[local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any
local botFastPathOverride: boolean? = nil -- (audit 2026-11-14, round 8b: the bot validation fast path) SetBotFastPath; nil = the config's
]==], [==[local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any
]==] },
	{ [==[⇥geometry is pulled back as a teleport.
⇥(audit 2026-11-14, round 8b: the bot validation fast path) ValidationConfig.Movement.BotFastPath (OFF): a bot's sample stops after
⇥the validator's base fence (MovementValidator's header: the checks that judge client-owned motion are skipped; the
⇥ground sample, the ink support and demotions, the fence and the history stay). SetBotFastPath(on?) (dev / A-B) sets it
⇥at runtime; nil = the config's value.
⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).
]==], [==[⇥geometry is pulled back as a teleport.
⇥Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "BotValidationFastPath.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("BotValidationFastPath.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
