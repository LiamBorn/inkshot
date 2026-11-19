#!/usr/bin/env python3
"""Draft R5D (round 4, handed over: shared#33): the join-code and invite limiters reset when a player leaves.

findings/shared.md #33: CustomLobbyCore.RemovePlayer and PartyCore.RemovePlayer Reset the leaver's RateLimiter bucket, so
rejoining refills it (the limit costs one rejoin per burst). The audit's fix: do not reset on leave; let buckets refill by
time and clear old keys. Built in the two cores (mine; Utilities.RateLimiter is audit-gameplay's and stays as it is):
  * QueueConfig.Custom.KeepJoinAttemptsOnLeave / QueueConfig.Party.KeepInviteBudgetOnLeave = true (false = the old reset).
  * on a leave the bucket stays; the buckets of players who left are dropped once they are full again (a full bucket and a
    forgotten one answer the same), checked at every leave, so nothing grows without bound.
  * nobody playing normally can tell: the buckets are 5 failed code joins / 5 invites, refilling 0.2 a second.
  * new spec Audit/Server/LimitsOnRejoin (both cores over fakes, both switch positions, the clean-up).
QueueConfig's base is R5A's staged copy (R5A changes it first, in the same window).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5d_limits.py
"""

NAME = "R5D"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 4: shared#33)"

HELPER = (
    f"-- {NOTE} a leave no longer refills the player's bucket (a rejoin used to reset it): it refills by time;\n"
    "-- the buckets of players who left are dropped once full again (a full bucket and a forgotten one answer the same),\n"
    "-- checked at every leave\n"
    "local function keepBucketAfterLeave(limiter: RateLimiter.RateLimiter, left: { [number]: boolean }, userId: number)\n"
    "⇥left[userId] = true\n"
    "⇥for id in left do\n"
    "⇥⇥if limiter:GetTokens(id) >= limiter.Burst then\n"
    "⇥⇥⇥limiter:Reset(id)\n"
    "⇥⇥⇥left[id] = nil\n"
    "⇥⇥end\n"
    "⇥end\n"
    "end\n\n"
)

JOBS = [
    ("ReplicatedStorage.Shared.Config.QueueConfig", "staged_r5a", [
        ("⇥⇥InviteRefillPerSecond = 0.2,\n",
         "⇥⇥InviteRefillPerSecond = 0.2,\n"
         f"⇥⇥-- {NOTE} a leave no longer refills the inviter's bucket (a rejoin used to reset it): it\n"
         "⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave\n"
         "⇥⇥KeepInviteBudgetOnLeave = true,\n"),
        ("⇥⇥JoinAttemptRefillPerSecond = 0.2,\n",
         "⇥⇥JoinAttemptRefillPerSecond = 0.2,\n"
         f"⇥⇥-- {NOTE} a leave no longer refills the failed-join bucket (a rejoin used to reset it): it\n"
         "⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave\n"
         "⇥⇥KeepJoinAttemptsOnLeave = true,\n"),
    ]),
    (S + "MatchmakingService.CustomLobbyCore", "after", [
        ("⇥_attempts: RateLimiter.RateLimiter,\n",
         "⇥_attempts: RateLimiter.RateLimiter,\n"
         f"⇥_attemptsLeft: {{ [number]: boolean }}, -- {NOTE} players who left with a bucket not yet full\n"),
        ("⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),\n",
         "⇥⇥_attempts = RateLimiter.new(config.JoinAttemptBurst, config.JoinAttemptRefillPerSecond, deps.Now),\n"
         f"⇥⇥_attemptsLeft = {{}}, -- {NOTE}\n"),
        ("function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)\n",
         HELPER + "function CustomLobbyCore.RemovePlayer(self: CustomLobbyCore, player: Player)\n"),
        ("⇥self._attempts:Reset(userId)\n",
         f"⇥-- {NOTE} QueueConfig.Custom.KeepJoinAttemptsOnLeave (false = the old reset on leave)\n"
         "⇥if self._config.KeepJoinAttemptsOnLeave == true then\n"
         "⇥⇥keepBucketAfterLeave(self._attempts, self._attemptsLeft, userId)\n"
         "⇥else\n"
         "⇥⇥self._attempts:Reset(userId)\n"
         "⇥end\n"),
    ]),
    (S + "PartyService.PartyCore", "after", [
        ("⇥_inviteBudget: RateLimiter.RateLimiter,\n",
         "⇥_inviteBudget: RateLimiter.RateLimiter,\n"
         f"⇥_inviteLeft: {{ [number]: boolean }}, -- {NOTE} inviters who left with a bucket not yet full\n"),
        ("⇥⇥_inviteBudget = RateLimiter.new(config.InviteBurst, config.InviteRefillPerSecond, deps.Now),\n",
         "⇥⇥_inviteBudget = RateLimiter.new(config.InviteBurst, config.InviteRefillPerSecond, deps.Now),\n"
         f"⇥⇥_inviteLeft = {{}}, -- {NOTE}\n"),
        ("function PartyCore.RemovePlayer(self: PartyCore, player: Player)\n",
         HELPER + "function PartyCore.RemovePlayer(self: PartyCore, player: Player)\n"),
        ("⇥self._inviteBudget:Reset(userId)\n",
         f"⇥-- {NOTE} QueueConfig.Party.KeepInviteBudgetOnLeave (false = the old reset on leave)\n"
         "⇥if self._config.KeepInviteBudgetOnLeave == true then\n"
         "⇥⇥keepBucketAfterLeave(self._inviteBudget, self._inviteLeft, userId)\n"
         "⇥else\n"
         "⇥⇥self._inviteBudget:Reset(userId)\n"
         "⇥end\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 4: shared#33): the join-code and invite limiters survive a leave. CustomLobbyCore and
-- PartyCore used to reset the leaver's bucket, so a rejoin refilled it (the limit cost one rejoin per burst). Now the
-- bucket refills by time only (QueueConfig.Custom.KeepJoinAttemptsOnLeave, QueueConfig.Party.KeepInviteBudgetOnLeave;
-- false = the old reset), and the buckets of players who left are dropped once full again (checked at every leave).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local CodeRegistry = require(Services.MatchmakingService.CodeRegistry)
local CustomLobbyCore = require(Services.MatchmakingService.CustomLobbyCore)
local PartyCore = require(Services.PartyService.PartyCore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

local WRONG = "BBBBB" -- no room has this code

local function lobbies(keep: boolean?): (any, SocialFakes.PlayerDirectory, SocialFakes.Clock)
⇥local config = table.clone(QueueConfig.Custom) :: any
⇥if keep ~= nil then
⇥⇥config.KeepJoinAttemptsOnLeave = keep
⇥end
⇥local players = SocialFakes.players()
⇥for userId = 1, 3 do
⇥⇥players.Add(userId)
⇥end
⇥local clock = SocialFakes.clock()
⇥local core = CustomLobbyCore.new({
⇥⇥Config = config,
⇥⇥Now = clock.Now,
⇥⇥Rng = Random.new(7),
⇥⇥Catalog = {} :: any,
⇥⇥Codes = CodeRegistry.newLocal(),
⇥⇥Publish = function(_player: any, _payload: any) end,
⇥⇥Launch = function(_lobby: any, _settings: any, _players: any): (boolean, string?, boolean?)
⇥⇥⇥return false, "NotUsed", nil
⇥⇥end,
⇥⇥Log = SocialFakes.silentLog(),
⇥} :: any)
⇥return core, players, clock
end

local function parties(keep: boolean?): (any, SocialFakes.PlayerDirectory, SocialFakes.Clock)
⇥local config = table.clone(QueueConfig.Party) :: any
⇥config.InviteBurst = 3
⇥config.InviteRefillPerSecond = 0.1
⇥config.MaxPendingInvites = 99
⇥if keep ~= nil then
⇥⇥config.KeepInviteBudgetOnLeave = keep
⇥end
⇥local players = SocialFakes.players()
⇥for userId = 1, 8 do
⇥⇥players.Add(userId)
⇥end
⇥local clock = SocialFakes.clock()
⇥local recorder = SocialFakes.recorder()
⇥local core = PartyCore.new({
⇥⇥Config = config,
⇥⇥Now = clock.Now,
⇥⇥FindPlayer = players.Find,
⇥⇥Publish = recorder.Publish,
⇥⇥Report = recorder.Report,
⇥⇥Changed = function(_partyId: string) end,
⇥} :: any)
⇥return core, players, clock
end

return function(t: TestKit.Context)
⇥t.describe("the switches", function()
⇥⇥t.it("both limiters keep their bucket over a leave", function()
⇥⇥⇥t.expect((QueueConfig.Custom :: any).KeepJoinAttemptsOnLeave).toBe(true)
⇥⇥⇥t.expect((QueueConfig.Party :: any).KeepInviteBudgetOnLeave).toBe(true)
⇥⇥end)
⇥end)

⇥t.describe("wrong room codes (CustomLobbyCore)", function()
⇥⇥t.it("a rejoin no longer refills the bucket; time does", function()
⇥⇥⇥local core, players, clock = lobbies()
⇥⇥⇥local guesser = players.Find(2) :: Player
⇥⇥⇥for _ = 1, QueueConfig.Custom.JoinAttemptBurst do
⇥⇥⇥⇥t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
⇥⇥⇥end
⇥⇥⇥t.expect((select(2, core:Join(guesser, WRONG)))).toBe("TooManyAttempts")
⇥⇥⇥core:RemovePlayer(guesser) -- leaves (and comes back: the same UserId)
⇥⇥⇥t.expect((select(2, core:Join(guesser, WRONG)))).toBe("TooManyAttempts")
⇥⇥⇥clock.Advance(1 / QueueConfig.Custom.JoinAttemptRefillPerSecond) -- one token back
⇥⇥⇥t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
⇥⇥end)

⇥⇥t.it("with the switch off a leave resets it, as before", function()
⇥⇥⇥local core, players = lobbies(false)
⇥⇥⇥local guesser = players.Find(2) :: Player
⇥⇥⇥for _ = 1, QueueConfig.Custom.JoinAttemptBurst + 1 do
⇥⇥⇥⇥core:Join(guesser, WRONG)
⇥⇥⇥end
⇥⇥⇥core:RemovePlayer(guesser)
⇥⇥⇥t.expect((select(2, core:Join(guesser, WRONG)))).toBe("RoomNotFound")
⇥⇥end)

⇥⇥t.it("a leaver's bucket is dropped once full again (at a later leave); an unlimited leaver keeps nothing", function()
⇥⇥⇥local core, players, clock = lobbies()
⇥⇥⇥core:Join(players.Find(2) :: Player, WRONG)
⇥⇥⇥core:RemovePlayer(players.Find(2) :: Player)
⇥⇥⇥local left = core._attemptsLeft
⇥⇥⇥t.expect(left[2]).toBe(true)
⇥⇥⇥clock.Advance(QueueConfig.Custom.JoinAttemptBurst / QueueConfig.Custom.JoinAttemptRefillPerSecond)
⇥⇥⇥core:RemovePlayer(players.Find(3) :: Player)
⇥⇥⇥t.expect(left[2]).toBeNil()
⇥⇥⇥t.expect(left[3]).toBeNil()
⇥⇥end)
⇥end)

⇥t.describe("invites (PartyCore)", function()
⇥⇥t.it("a rejoin no longer refills the inviter's bucket; time does", function()
⇥⇥⇥local core, players, clock = parties()
⇥⇥⇥local inviter = players.Find(1) :: Player
⇥⇥⇥for userId = 2, 4 do
⇥⇥⇥⇥t.expect((core:Invite(inviter, userId))).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect((select(2, core:Invite(inviter, 5)))).toBe("InviteRateLimited")
⇥⇥⇥core:RemovePlayer(inviter)
⇥⇥⇥t.expect((select(2, core:Invite(inviter, 6)))).toBe("InviteRateLimited")
⇥⇥⇥clock.Advance(10) -- one token back (0.1 a second)
⇥⇥⇥t.expect((core:Invite(inviter, 6))).toBe(true)
⇥⇥end)

⇥⇥t.it("with the switch off a leave resets it, as before", function()
⇥⇥⇥local core, players = parties(false)
⇥⇥⇥local inviter = players.Find(1) :: Player
⇥⇥⇥for userId = 2, 4 do
⇥⇥⇥⇥core:Invite(inviter, userId)
⇥⇥⇥end
⇥⇥⇥core:RemovePlayer(inviter)
⇥⇥⇥t.expect((core:Invite(inviter, 6))).toBe(true)
⇥⇥end)

⇥⇥t.it("an inviter's bucket is dropped once full again (at a later leave)", function()
⇥⇥⇥local core, players, clock = parties()
⇥⇥⇥t.expect((core:Invite(players.Find(1) :: Player, 2))).toBe(true)
⇥⇥⇥core:RemovePlayer(players.Find(1) :: Player)
⇥⇥⇥local left = core._inviteLeft
⇥⇥⇥t.expect(left[1]).toBe(true)
⇥⇥⇥clock.Advance(30)
⇥⇥⇥core:RemovePlayer(players.Find(7) :: Player)
⇥⇥⇥t.expect(left[1]).toBeNil()
⇥⇥⇥t.expect(left[7]).toBeNil()
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LimitsOnRejoin.spec", SPEC),
]
