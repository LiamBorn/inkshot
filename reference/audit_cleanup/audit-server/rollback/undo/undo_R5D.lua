local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.QueueConfig", 2503762813, 2152188868, {
	{ [==[⇥⇥JoinAttemptRefillPerSecond = 0.2,
⇥⇥-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the failed-join bucket (a rejoin used to reset it): it
⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
⇥⇥KeepJoinAttemptsOnLeave = true,
]==], [==[⇥⇥JoinAttemptRefillPerSecond = 0.2,
]==] },
	{ [==[⇥⇥InviteRefillPerSecond = 0.2,
⇥⇥-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the inviter's bucket (a rejoin used to reset it): it
⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
⇥⇥KeepInviteBudgetOnLeave = true,
]==], [==[⇥⇥InviteRefillPerSecond = 0.2,
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.CustomLobbyCore", 813239223, 1243559097, {
	{ [==[⇥-- (audit 2026-11-13, round 4: shared#33) QueueConfig.Custom.KeepJoinAttemptsOnLeave (false = the old reset on leave)
⇥if self._config.KeepJoinAttemptsOnLeave == true then
⇥⇥keepBucketAfterLeave(self._attempts, self._attemptsLeft, userId)
⇥else
⇥⇥self._attempts:Reset(userId)
⇥end
]==], [==[⇥self._attempts:Reset(userId)
]==] },
	{ [==[-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;
-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),
-- checked at every leave
local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)
⇥left[userId] = true
⇥for id in left do
⇥⇥if limiter:GetTokens(id) >= limiter.Burst then
⇥⇥⇥limiter:Reset(id)
⇥⇥⇥left[id] = nil
⇥⇥end
⇥end
end

function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)
]==], [==[function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)
]==] },
	{ [==[⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),
⇥⇥_attemptsLeft = {}, -- (audit 2026-11-13, round 4: shared#33)
]==], [==[⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),
]==] },
	{ [==[⇥_attempts: RateLimiter.RateLimiter,
⇥_attemptsLeft: { [number]: boolean }, -- (audit 2026-11-13, round 4: shared#33) players who left with a bucket not yet full
]==], [==[⇥_attempts: RateLimiter.RateLimiter,
]==] },
} },
{ "ServerScriptService.Server.Services.PartyService.PartyCore", 1181115556, 3759084752, {
	{ [==[⇥-- (audit 2026-11-13, round 4: shared#33) QueueConfig.Party.KeepInviteBudgetOnLeave (false = the old reset on leave)
⇥if self._config.KeepInviteBudgetOnLeave == true then
⇥⇥keepBucketAfterLeave(self._inviteBudget, self._inviteLeft, userId)
⇥else
⇥⇥self._inviteBudget:Reset(userId)
⇥end
]==], [==[⇥self._inviteBudget:Reset(userId)
]==] },
	{ [==[-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;
-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),
-- checked at every leave
local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)
⇥left[userId] = true
⇥for id in left do
⇥⇥if limiter:GetTokens(id) >= limiter.Burst then
⇥⇥⇥limiter:Reset(id)
⇥⇥⇥left[id] = nil
⇥⇥end
⇥end
end

function PartyCore.RemovePlayer(self: PartyCore, player: Player)
]==], [==[function PartyCore.RemovePlayer(self: PartyCore, player: Player)
]==] },
	{ [==[⇥⇥_inviteBudget = RateLimiter.new(config.InviteBurst, config.InviteRefillPerSecond, deps.Now),
⇥⇥_inviteLeft = {}, -- (audit 2026-11-13, round 4: shared#33)
]==], [==[⇥⇥_inviteBudget = RateLimiter.new(config.InviteBurst, config.InviteRefillPerSecond, deps.Now),
]==] },
	{ [==[⇥_inviteBudget: RateLimiter.RateLimiter,
⇥_inviteLeft: { [number]: boolean }, -- (audit 2026-11-13, round 4: shared#33) inviters who left with a bucket not yet full
]==], [==[⇥_inviteBudget: RateLimiter.RateLimiter,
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "LimitsOnRejoin.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("LimitsOnRejoin.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
