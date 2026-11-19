-- audit-server rollback part 9 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part9") or Instance.new("StringValue")
part.Name = "Part9"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.PartyService.PartyCore", 1181115556, 1268223734, {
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
	{ [==[⇥for _, toUserId in affected do
⇥⇥self:_publishTo(toUserId, nil)
⇥end
⇥for _, invitingId in inviting do -- (audit 2026-11-13, Lows: server_match#52) told at once
⇥⇥local invitingParty = self._parties[invitingId]
⇥⇥if invitingParty ~= nil then
⇥⇥⇥self:_publishParty(invitingParty)
⇥⇥end
⇥end
end
]==], [==[⇥for _, toUserId in affected do
⇥⇥self:_publishTo(toUserId, nil)
⇥end
end
]==] },
	{ [==[⇥-- Invites addressed to the leaver.
⇥local inviting: { string } = {} -- (audit 2026-11-13, Lows: server_match#52) their parties, told below
⇥local incoming = self._invitesTo[userId]
⇥if incoming then
⇥⇥for _, invite in incoming do
⇥⇥⇥self:_removeInvite(invite)
⇥⇥⇥table.insert(inviting, invite.PartyId)
⇥⇥end
⇥end
]==], [==[⇥-- Invites addressed to the leaver.
⇥local incoming = self._invitesTo[userId]
⇥if incoming then
⇥⇥for _, invite in incoming do
⇥⇥⇥self:_removeInvite(invite)
⇥⇥end
⇥end
]==] },
	{ [==[⇥  LaunchData { PartyFrom } -> JoinFromGameInvite, once their profile is in (one still not loaded is refused,
⇥  TargetLoading: audit 2026-11-13, Lows: server_match#52; it counted as Everyone). A refusal
]==], [==[⇥  LaunchData { PartyFrom } -> JoinFromGameInvite, once their profile is in (an unloaded profile counts as Everyone). A refusal
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_match#52) a decline starts that party's cooldown on this player
⇥-- (InviteCooldown): no new card from any of its members until it ends
⇥self._lastInviteAt[partyCooldownKey(invite.PartyId, player.UserId)] = self._now()
⇥-- (2026-11-08, party UI) the inviting party sees the answer: its SentInvites drop the invite (DECLINED on the card)
]==], [==[⇥-- (2026-11-08, party UI) the inviting party sees the answer: its SentInvites drop the invite (DECLINED on the card)
]==] },
	{ [==[⇥self._lastInviteAt[pairKey] = now
⇥self._lastInviteAt[partyCooldownKey(current.Id, targetUserId)] = now -- (audit 2026-11-13, Lows: server_match#52)
]==], [==[⇥self._lastInviteAt[pairKey] = now
]==] },
	{ [==[⇥local last = self._lastInviteAt[pairKey]
⇥if last ~= nil and now - last < self._config.InviteCooldown then
⇥⇥return false, "InviteCooldown"
⇥end
⇥-- (audit 2026-11-13, Lows: server_match#52) the cooldown also holds per party and target, whichever member
⇥-- invites, and a decline starts it (members taking turns sent a new card about every 1.25 s)
⇥local partyLast = if party ~= nil then self._lastInviteAt[partyCooldownKey(party.Id, targetUserId)] else nil
⇥if partyLast ~= nil and now - partyLast < self._config.InviteCooldown then
⇥⇥return false, "InviteCooldown"
⇥end
]==], [==[⇥local last = self._lastInviteAt[pairKey]
⇥if last ~= nil and now - last < self._config.InviteCooldown then
⇥⇥return false, "InviteCooldown"
⇥end
]==] },
	{ [==[⇥if privacy == "Nobody" then
⇥⇥return "TargetPrivate"
⇥elseif privacy == PartyCore.PrivacyNotLoaded then
⇥⇥return "TargetLoading" -- (audit 2026-11-13, Lows: server_match#52) fail closed: it counted as Everyone
⇥elseif privacy ~= "Friends" then
]==], [==[⇥if privacy == "Nobody" then
⇥⇥return "TargetPrivate"
⇥elseif privacy ~= "Friends" then
]==] },
	{ [==[local function findMember(party: Party, userId: number): (Member?, number?)
⇥for index, member in party.Members do
⇥⇥if member.UserId == userId then
⇥⇥⇥return member, index
⇥⇥end
⇥end
⇥return nil, nil
end

-- (audit 2026-11-13, Lows: server_match#52) the _lastInviteAt key of a party's cooldown on a target (never "<userId>:")
local function partyCooldownKey(partyId: string, targetUserId: number): string
⇥return "party:" .. partyId .. ":" .. tostring(targetUserId)
end
]==], [==[local function findMember(party: Party, userId: number): (Member?, number?)
⇥for index, member in party.Members do
⇥⇥if member.UserId == userId then
⇥⇥⇥return member, index
⇥⇥end
⇥end
⇥return nil, nil
end
]==] },
	{ [==[PartyCore.__index = PartyCore
-- (audit 2026-11-13, Lows: server_match#52) what Deps.InvitePrivacy answers for a player whose profile (so their
-- Settings.PartyInvites) is not loaded yet: fail closed, an invite to them is refused (TargetLoading) until it is in
PartyCore.PrivacyNotLoaded = "NotLoaded"
]==], [==[PartyCore.__index = PartyCore
]==] },
	{ [==[⇥-- (2026-11-08, PartyUI D18) both optional. InvitePrivacy: a player's Settings.PartyInvites (nil = "Everyone"; (audit
⇥-- 2026-11-13, Lows: server_match#52) PartyCore.PrivacyNotLoaded = their profile is not loaded yet: refused).
⇥-- AreFriends may yield.
]==], [==[⇥-- (2026-11-08, PartyUI D18) both optional. InvitePrivacy: a player's Settings.PartyInvites (nil = "Everyone"). AreFriends
⇥-- may yield.
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.SecurityService", 565121721, 1759997662, {
	{ [==[⇥⇥log:Warn("refused to kick %s in Studio", player.Name)
⇥⇥return
⇥end
⇥RobloxEvents.kick(player, "Security") -- (audit 2026-11-13, rules + scale)
⇥player:Kick(message)
end
]==], [==[⇥⇥log:Warn("refused to kick %s in Studio", player.Name)
⇥⇥return
⇥end
⇥player:Kick(message)
end
]==] },
	{ [==[local SuspicionModel = require(script.SuspicionModel)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local SuspicionModel = require(script.SuspicionModel)
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.SpecialService.InkTempest", 3133651293, 2334826899, {
	{ [==[local MAX_RISE_SPEED = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement.MaxRiseSpeed -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local MAX_RISE_SPEED = PlayerConfig.Movement.Validation.MaxRiseSpeed
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.SpecialService.TidalSlam", 70641067, 299418163, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Admin.Actions.spec", 2931942345, 3697438395, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Admin.FrozenState.spec", 1173638779, 1311448547, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Admin.MovementExempt.spec", 4280534684, 3563343306, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Data.KeyBindsStorage.spec", 4016963680, 3444134044, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Movement.LagStalls.spec", 1212669970, 1481246864, {
	{ [==[local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
]==], [==[local V = PlayerConfig.Movement.Validation
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Movement.MovementValidator.spec", 1095685937, 1403967436, {
	{ [==[t.expect(time).toBeGreaterThan(ValidationConfig.Squid.StateTimeout)]==], [==[t.expect(time).toBeGreaterThan(PlayerConfig.Squid.Validation.StateTimeout)]==] },
	{ [==[local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
]==], [==[local V = PlayerConfig.Movement.Validation
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Security.InviteFlood.spec", 3629997228, 2497148660, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Security.MatchSource.spec", 1009199771, 550944032, {
	{ [==[⇥⇥⇥t.expect(RewardPolicy.isUnrewardedSource(nil)).toBe(true)
]==], [==[⇥⇥⇥t.expect(RewardPolicy.isUnrewardedSource(nil)).toBe(false)
]==] },
	{ [==[⇥⇥⇥-- results without a Source: the running match's source when the ids match, else unknown, which is never rewarded
⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#35: it was paid as Queue)
]==], [==[⇥⇥⇥-- results without a Source: the running match's source when the ids match, else unknown (Queue)
]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Security.SuspicionModel.spec", 3435156350, 2435324020, {
	{ [==[⇥⇥t.it("a sustained remote flood ends up ignored, never kicked on its own (audit D4); a one-off stall never counts", function()
⇥⇥⇥local model, entry, _ = run(function() end)
⇥⇥⇥local highest = feed(model, entry, "Net.RateLimit", "Low", 30, 150, 0.01)
⇥⇥⇥t.expect(highest).toBe(3)]==], [==[⇥⇥t.it("a sustained remote flood ends up kicked, a one-off stall never does", function()
⇥⇥⇥local model, entry, _ = run(function() end)
⇥⇥⇥local highest = feed(model, entry, "Net.RateLimit", "Low", 30, 150, 0.01)
⇥⇥⇥t.expect(highest).toBe(4)]==] },
	{ [==[⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 40)
⇥⇥⇥⇥highest = math.max(highest, level)
⇥⇥⇥⇥local _, teleport = model:Record(entry, "Movement.Teleport", "Medium", now, 40) -- (audit D4) a second kind
⇥⇥⇥⇥highest = math.max(highest, teleport)
⇥⇥⇥⇥now += 0.5]==], [==[⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 40)
⇥⇥⇥⇥highest = math.max(highest, level)
⇥⇥⇥⇥now += 0.5]==] },
	{ [==[⇥⇥t.it("two kinds of evidence on top of maxed-out lag noise still kick (the noise cannot hide a cheat)", function()]==], [==[⇥⇥t.it("evidence on top of maxed-out lag noise still kicks (the noise cannot hide a cheat)", function()]==] },
	{ [==[⇥⇥⇥t.expect(reached[2]).never.toBeNil()
⇥⇥⇥t.expect(reached[3]).never.toBeNil()
⇥⇥⇥t.expect(reached[3] :: number).toBeLessThan(30)
⇥⇥⇥-- (audit 2026-11-12, D4 / server_meta#7) one rule's reports alone stop at Ignore, however long they go on
⇥⇥⇥t.expect(reached[4]).toBeNil()
⇥⇥⇥t.expect(entry.Hard).toBeGreaterThanOrEqual(SecurityConfig.Levels[4].MinHard :: number)
⇥⇥⇥-- a second kind of evidence (flight) on top: kicked within seconds
⇥⇥⇥local kickedAt: number? = nil
⇥⇥⇥local stop = now + 30
⇥⇥⇥while now < stop and kickedAt == nil do
⇥⇥⇥⇥model:Record(entry, "Movement.Teleport", "Medium", now, 120)
⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 120)
⇥⇥⇥⇥if level == 4 then
⇥⇥⇥⇥⇥kickedAt = now
⇥⇥⇥⇥end
⇥⇥⇥⇥now += 0.5
⇥⇥⇥end
⇥⇥⇥t.expect(kickedAt).never.toBeNil()]==], [==[⇥⇥⇥t.expect(reached[2]).never.toBeNil()
⇥⇥⇥t.expect(reached[3]).never.toBeNil()
⇥⇥⇥t.expect(reached[4]).never.toBeNil()
⇥⇥⇥t.expect(reached[4] :: number).toBeLessThan(30)
⇥⇥⇥t.expect(entry.Hard).toBeGreaterThanOrEqual(SecurityConfig.Levels[4].MinHard :: number)]==] },
	{ [==[⇥⇥t.it("a teleport hack goes Throttle and Ignore within 30 s; Kick once a second kind of evidence joins (audit D4)", function()]==], [==[⇥⇥t.it("a teleport hack (Plausibility evidence) still goes Throttle, Ignore and Kick within 30 s", function()]==] },
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Social.CustomLobbyCore.spec", 2181520389, 2018093947, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(game:GetService("ReplicatedStorage").Shared.Config.SecurityConfig)]==] },
} },
{ "ServerStorage.Tests.Weapons.InspectServer.spec", 35413256, 3639605736, {
	{ [==[local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only]==], [==[local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)]==] },
} },
{ "ServerScriptService.Server.Services.MatchService.MatchMachine", 3537311669, 2639422485, {
	{ [==[⇥-- (audit 2026-11-13, round 4: client_ui_hud#13) what this splat pays, to each earner's own client (SplatPayout);
⇥-- protected, so the mode still hears of the splat
⇥local sent, problem = protect(self._sendSplatPayouts, self, match, event, killerStreak, firstSplat, paidAssists)
⇥if not sent then
⇥⇥self._log:Error("match %s: SplatPayout failed: %s", match.Id, tostring(problem))
⇥end
⇥if not involved then
⇥⇥return
⇥end
⇥-- The mode gets its own copy: other listeners share the original event.
]==], [==[⇥if not involved then
⇥⇥return
⇥end
⇥-- The mode gets its own copy: other listeners share the original event.
]==] },
	{ [==[⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)
⇥⇥⇥⇥⇥table.insert(paidAssists, assistId) -- (audit 2026-11-13, round 4: client_ui_hud#13)
]==], [==[⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)
]==] },
	{ [==[⇥local assists: { CombatantId } = {}
⇥local paidAssists: { CombatantId } = {} -- (audit 2026-11-13, round 4: client_ui_hud#13) the counted ones
]==], [==[⇥local assists: { CombatantId } = {}
]==] },
	{ [==[⇥⇥if KillRewards.isDominating(entry.Streak) then
⇥⇥⇥entry.Dominations += 1
⇥⇥end
⇥⇥killerStreak = entry.Streak -- (audit 2026-11-13, round 4: client_ui_hud#13)
⇥end
]==], [==[⇥⇥if KillRewards.isDominating(entry.Streak) then
⇥⇥⇥entry.Dominations += 1
⇥⇥end
⇥end
]==] },
	{ [==[⇥⇥if bonus == nil then
⇥⇥⇥-- (audit 2026-11-13, round 4: client_ui_hud#13) entries are made only here, one per credited killer,
⇥⇥⇥-- and kept all match: none yet means this is the match's first credited splat
⇥⇥⇥firstSplat = next(match.KillBonus) == nil
⇥⇥⇥bonus = { Headshots = 0, Dominations = 0, Streak = 0, Best = 0 }
]==], [==[⇥⇥if bonus == nil then
⇥⇥⇥bonus = { Headshots = 0, Dominations = 0, Streak = 0, Best = 0 }
]==] },
	{ [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
⇥-- (audit 2026-11-13, round 4: client_ui_hud#13) for SplatPayout: the credited killer's streak after this splat
⇥-- (nil: nobody is credited) and whether this is the match's first credited splat
⇥local killerStreak: number? = nil
⇥local firstSplat = false
]==], [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
]==] },
	{ [==[--[[
⇥(audit 2026-11-13, round 4: client_ui_hud#13) SplatPayout: what a splat adds to the match-end payout, told to each
⇥earner's own client right after HandleElimination counts it (the killer's HUD guessed it before, with its own
⇥streak count; CombatantEliminated, which DamageService builds before this count, stays as it is). The killer gets
⇥KillRewards.forSplat(the head hit, its streak after this splat, the mode) with KillerStreak and FirstSplat (the
⇥match's first credited splat); then each assister counted for the splat gets KillRewards.forAssist(the mode).
⇥Those are the payout's rates, mode overrides and streak rule: ProgressionService/Rewards pays the results rows'
⇥Kills, Headshots, Dominations and Assists (counted here) at Rewards.resolveRates(ModeId). Nothing is sent in a
⇥round the payout skips (NoRewards, a source RewardPolicy does not reward, a failed match), to bots, to a player
⇥the grant skips (env.RewardsWithheld: admin powers this round) or when it pays nothing (Total 0). ServerTime is
⇥the elimination's own (CombatantEliminated carries the same), so a client can pair the two.
]]
function MatchMachine._sendSplatPayouts(
⇥self: MatchMachine,
⇥match: ActiveMatch,
⇥event: EliminationEvent,
⇥killerStreak: number?,
⇥firstSplat: boolean,
⇥assisters: { CombatantId }
)
⇥if
⇥⇥match.Settings.NoRewards == true
⇥⇥or RewardPolicy.isUnrewardedSource(match.Source)
⇥⇥or (match.Failed == true and RewardPolicy.PayFailedMatches ~= true)
⇥then
⇥⇥return
⇥end
⇥local env = self._env
⇥local modeId = match.Mode.Id
⇥local function send(
⇥⇥id: CombatantId,
⇥⇥role: "Killer" | "Assist",
⇥⇥lines: { KillRewards.Line },
⇥⇥total: number,
⇥⇥streak: number?,
⇥⇥first: boolean?
⇥)
⇥⇥local combatant = match.Roster[id]
⇥⇥local player: any = if combatant ~= nil and combatant.Kind == "Player" then combatant.Player else nil
⇥⇥if player == nil or total <= 0 then
⇥⇥⇥return
⇥⇥end
⇥⇥local withheld = env.RewardsWithheld
⇥⇥if withheld ~= nil then
⇥⇥⇥local checked, skipped = pcall(withheld, id)
⇥⇥⇥if checked and skipped == true then
⇥⇥⇥⇥return -- the grant skips this player (read as lifetimeOf reads it)
⇥⇥⇥end
⇥⇥end
⇥⇥env.FireTo(player, "SplatPayout", {
⇥⇥⇥VictimId = event.VictimId,
⇥⇥⇥ServerTime = event.ServerTime,
⇥⇥⇥Role = role,
⇥⇥⇥Lines = lines,
⇥⇥⇥Total = total,
⇥⇥⇥KillerStreak = streak,
⇥⇥⇥FirstSplat = first,
⇥⇥⇥MatchId = match.Id,
⇥⇥})
⇥end
⇥local killerId = event.KillerId
⇥if killerStreak ~= nil and killerId ~= nil then
⇥⇥local reward = KillRewards.forSplat(event.Headshot == true, killerStreak, modeId)
⇥⇥send(killerId, "Killer", reward.Lines, reward.Total, killerStreak, firstSplat)
⇥end
⇥for _, id in assisters do
⇥⇥local reward = KillRewards.forAssist(modeId)
⇥⇥send(id, "Assist", reward.Lines, reward.Total, nil, nil)
⇥end
end

-- DamageService.Eliminated: stats (K/D/A), then the mode's OnPlayerKilled. Ignored after the end.
-- (audit 2026-11-13, round 4: client_ui_hud#13) In between: SplatPayout to the earners (_sendSplatPayouts).
function MatchMachine.HandleElimination(self: MatchMachine, event: EliminationEvent)
]==], [==[-- DamageService.Eliminated: stats (K/D/A), then the mode's OnPlayerKilled. Ignored after the end.
function MatchMachine.HandleElimination(self: MatchMachine, event: EliminationEvent)
]==] },
	{ [==[⇥self._busy += 1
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
]==], [==[⇥self._busy += 1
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
]==] },
	{ [==[-- Internal error outside mode code: abandon the match and clean up as far as possible.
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
]==], [==[-- Internal error outside mode code: abandon the match and clean up as far as possible.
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
]==] },
	{ [==[--[[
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
]==], [==[function MatchMachine._enterResetting(self: MatchMachine, match: ActiveMatch)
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
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 2) a failed match pays nothing either (RewardPolicy.PayFailedMatches)
⇥if match.Settings.NoRewards == true or UNREWARDED_SOURCES[source] == true or (match.Failed == true and RewardPolicy.PayFailedMatches ~= true) then
]==], [==[⇥if match.Settings.NoRewards == true or UNREWARDED_SOURCES[source] == true then
]==] },
	{ [==[local RewardPolicy = require(game:GetService("ServerScriptService").Server.Services.ProgressionService.RewardPolicy) -- (audit 2026-11-13, decision 2)
local UNREWARDED_SOURCES: { [string]: boolean } = RewardPolicy.UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list
]==], [==[local UNREWARDED_SOURCES: { [string]: boolean } = require(game:GetService("ServerScriptService").Server.Services.ProgressionService.RewardPolicy).UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list
]==] },
	{ [==[local UNREWARDED_SOURCES: { [string]: boolean } = require(game:GetService("ServerScriptService").Server.Services.ProgressionService.RewardPolicy).UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list
]==], [==[local UNREWARDED_SOURCES: { [string]: boolean } = { Custom = true, Test = true } -- RewardPolicy.UnrewardedSources
]==] },
	{ [==[-- source. Applied here too so a plate shows what the profile holds a moment later (MatchEndShowcase.spec checks it
]==], [==[-- source. Mirrored here so a plate shows what the profile holds a moment later (MatchEndShowcase.spec checks it
]==] },
	{ [==[⇥⇥⇥⇥if victimListed and match.Roster[assistId] ~= nil then
⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)]==], [==[⇥⇥⇥⇥if match.Roster[assistId] ~= nil then
⇥⇥⇥⇥⇥self:_addStat(match, assistId, "Assists", 1)]==] },
	{ [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
⇥if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then]==], [==[⇥self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
⇥if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then]==] },
	{ [==[⇥local involved = match.Roster[victimId] ~= nil
⇥-- (audit 2026-11-12, server_match#12) a splat counts for the killer (stats, weapon kills, streak, assists, the mode)
⇥-- only when the victim is on the roster: never for someone outside the match (a stray bot)
⇥local victimListed = involved
⇥if match.Roster[victimId] ~= nil then
⇥⇥self:_addStat(match, victimId, "Deaths", 1)
⇥end
⇥if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
⇥⇥involved = true]==], [==[⇥local involved = match.Roster[victimId] ~= nil
⇥if match.Roster[victimId] ~= nil then
⇥⇥self:_addStat(match, victimId, "Deaths", 1)
⇥end
⇥if isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
⇥⇥involved = true]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 9 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
