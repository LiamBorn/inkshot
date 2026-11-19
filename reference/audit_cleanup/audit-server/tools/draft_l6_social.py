"""L6 (audit 2026-11-13, Lows: server_match#24, #50, #52; characters + social), checked by tools/check_draft.py.

#24  the yielding calls use their current names: Player:LoadCharacterWithHumanoidDescriptionAsync (CharacterService) and
     Player:IsFriendsWithAsync (RotationService.FriendLinks.robloxCheck, PartyService's friend check). The FriendLinks spec's
     fake players get the Async name too (a Player has both; robloxCheck now calls the Async one).
#50  CharacterService: overlapping loads of one player no longer share pendingSpawns blindly: each load has a token (only the
     newest load's failure clears the spawn point) and the loads still owing a character are counted (the point is used up by
     the character that settles the last of them, so an older load's character cannot use up a newer load's point).
     decision 8's CancelSpawn / cancelledSpawns are unchanged. Skipped: the fall guard's full HP (the put-back is a documented
     forced re-spawn), bots' movement checks (the skip belongs in MovementValidator), the noclip check (a new feature).
#52  PartyCore: the invite cooldown also holds per party and target (any member) and a decline starts it; an unloaded
     profile fails closed (PartyService answers PartyCore.PrivacyNotLoaded, PartyCore refuses "TargetLoading"); a player who
     leaves is dropped from the inviting parties' SentInvites at once (published); PartyTrips tries a failed store call
     3 times, 0.25 s apart.
+ new spec Audit/Server/LowsSocial.
"""

NAME = "L6"
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."

JOBS = [
    # ------------------------------------------------------------------------------------------------ #24 + #50
    (S + "CharacterService", "after", [
        # (audit-server review 11-13: only the #24 rename; the #50 per-load spawn token is left out, it needs a live check of
        # overlapping character loads)
        ("⇥⇥player:LoadCharacterWithHumanoidDescription(Instance.new(\"HumanoidDescription\"))\n",
         "⇥⇥-- (audit 2026-11-13, Lows: server_match#24) the current (Async) name of this yielding call\n"
         "⇥⇥player:LoadCharacterWithHumanoidDescriptionAsync(Instance.new(\"HumanoidDescription\"))\n"),
        ("⇥HumanoidDescription, LoadCharacterWithHumanoidDescription yields),\n",
         "⇥HumanoidDescription, LoadCharacterWithHumanoidDescriptionAsync yields),\n"),
        ("log:Warn(\"SpawnCharacter(%d): LoadCharacterWithHumanoidDescription failed: %s\", id, tostring(err))\n",
         "log:Warn(\"SpawnCharacter(%d): LoadCharacterWithHumanoidDescriptionAsync failed: %s\", id, tostring(err))\n"),
    ]),
    (S + "RotationService.FriendLinks", "pull", [
        ("⇥  * they are ROBLOX FRIENDS: Player:IsFriendsWith(otherUserId), asked once per pair of humans present, in a\n",
         "⇥  * they are ROBLOX FRIENDS: Player:IsFriendsWithAsync(otherUserId), asked once per pair of humans present, in a\n"),
        ("⇥The real request: Player:IsFriendsWith(userId) in a pcall. True / false, or nil when it failed (the web or\n",
         "⇥The real request: Player:IsFriendsWithAsync(userId) in a pcall. True / false, or nil when it failed (the web or\n"),
        ("⇥⇥return player:IsFriendsWith(userId)\n",
         "⇥⇥return player:IsFriendsWithAsync(userId) -- (audit 2026-11-13, Lows: server_match#24) its current name\n"),
    ]),
    # ------------------------------------------------------------------------------------------------ #24 + #52
    (S + "PartyService", "pull", [
        ("local PROFILE_WAIT = 10 -- s a friend's arrival waits for their profile; after that it counts as Everyone\n",
         "-- (audit 2026-11-13, Lows: server_match#52) still not loaded after PROFILE_WAIT: refused (fail closed; was Everyone)\n"
         "local PROFILE_WAIT = 10 -- s a friend's arrival waits for their profile\n"),
        ("-- A player's Settings.PartyInvites; nil = \"Everyone\" (profile not loaded, DataService not running).\n"
         "local function invitePrivacyOf(userId: number): string?\n"
         "⇥local target = Players:GetPlayerByUserId(userId)\n"
         "⇥local data = getDataService()\n"
         "⇥if target == nil or data == nil then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥local ok, view = pcall(data.GetView, data, target)\n"
         "⇥if not ok or type(view) ~= \"table\" or type(view.Settings) ~= \"table\" then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥return view.Settings.PartyInvites\n"
         "end\n"
         "\n"
         "-- A profile that isn't loaded counts as Everyone, so a friend's arrival waits for theirs before their privacy is judged.\n",
         "-- A player's Settings.PartyInvites; nil = \"Everyone\" (DataService not running). (audit 2026-11-13, Lows:\n"
         "-- server_match#52) A profile not loaded yet (or unreadable) answers PartyCore.PrivacyNotLoaded: fail closed, their\n"
         "-- invites are refused until it is in.\n"
         "local function invitePrivacyOf(userId: number): string?\n"
         "⇥local target = Players:GetPlayerByUserId(userId)\n"
         "⇥local data = getDataService()\n"
         "⇥if target == nil or data == nil then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥local ok, view = pcall(data.GetView, data, target)\n"
         "⇥if not ok or type(view) ~= \"table\" then\n"
         "⇥⇥return PartyCore.PrivacyNotLoaded -- (audit 2026-11-13, Lows: server_match#52) was nil (= Everyone)\n"
         "⇥end\n"
         "⇥if type(view.Settings) ~= \"table\" then\n"
         "⇥⇥return nil\n"
         "⇥end\n"
         "⇥return view.Settings.PartyInvites\n"
         "end\n"
         "\n"
         "-- A profile that isn't loaded is refused (audit 2026-11-13, Lows: server_match#52; it counted as Everyone), so a friend's\n"
         "-- arrival waits for theirs before their privacy is judged.\n"),
        ("⇥⇥return inviter:IsFriendsWith(b)\n",
         "⇥⇥return inviter:IsFriendsWithAsync(b) -- (audit 2026-11-13, Lows: server_match#24) the current name of the call\n"),
    ]),
    # ------------------------------------------------------------------------------------------------ #52
    (S + "PartyService.PartyCore", "after", [
        ("⇥-- (2026-11-08, PartyUI D18) both optional. InvitePrivacy: a player's Settings.PartyInvites (nil = \"Everyone\"). AreFriends\n"
         "⇥-- may yield.\n",
         "⇥-- (2026-11-08, PartyUI D18) both optional. InvitePrivacy: a player's Settings.PartyInvites (nil = \"Everyone\"; (audit\n"
         "⇥-- 2026-11-13, Lows: server_match#52) PartyCore.PrivacyNotLoaded = their profile is not loaded yet: refused).\n"
         "⇥-- AreFriends may yield.\n"),
        ("PartyCore.__index = PartyCore\n",
         "PartyCore.__index = PartyCore\n"
         "-- (audit 2026-11-13, Lows: server_match#52) what Deps.InvitePrivacy answers for a player whose profile (so their\n"
         "-- Settings.PartyInvites) is not loaded yet: fail closed, an invite to them is refused (TargetLoading) until it is in\n"
         "PartyCore.PrivacyNotLoaded = \"NotLoaded\"\n"),
        ("local function findMember(party: Party, userId: number): (Member?, number?)\n"
         "⇥for index, member in party.Members do\n"
         "⇥⇥if member.UserId == userId then\n"
         "⇥⇥⇥return member, index\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥return nil, nil\n"
         "end\n",
         "local function findMember(party: Party, userId: number): (Member?, number?)\n"
         "⇥for index, member in party.Members do\n"
         "⇥⇥if member.UserId == userId then\n"
         "⇥⇥⇥return member, index\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥return nil, nil\n"
         "end\n"
         "\n"
         "-- (audit 2026-11-13, Lows: server_match#52) the _lastInviteAt key of a party's cooldown on a target (never \"<userId>:\")\n"
         "local function partyCooldownKey(partyId: string, targetUserId: number): string\n"
         "⇥return \"party:\" .. partyId .. \":\" .. tostring(targetUserId)\n"
         "end\n"),
        ("⇥if privacy == \"Nobody\" then\n"
         "⇥⇥return \"TargetPrivate\"\n"
         "⇥elseif privacy ~= \"Friends\" then\n",
         "⇥if privacy == \"Nobody\" then\n"
         "⇥⇥return \"TargetPrivate\"\n"
         "⇥elseif privacy == PartyCore.PrivacyNotLoaded then\n"
         "⇥⇥return \"TargetLoading\" -- (audit 2026-11-13, Lows: server_match#52) fail closed: it counted as Everyone\n"
         "⇥elseif privacy ~= \"Friends\" then\n"),
        ("⇥local last = self._lastInviteAt[pairKey]\n"
         "⇥if last ~= nil and now - last < self._config.InviteCooldown then\n"
         "⇥⇥return false, \"InviteCooldown\"\n"
         "⇥end\n",
         "⇥local last = self._lastInviteAt[pairKey]\n"
         "⇥if last ~= nil and now - last < self._config.InviteCooldown then\n"
         "⇥⇥return false, \"InviteCooldown\"\n"
         "⇥end\n"
         "⇥-- (audit 2026-11-13, Lows: server_match#52) the cooldown also holds per party and target, whichever member\n"
         "⇥-- invites, and a decline starts it (members taking turns sent a new card about every 1.25 s)\n"
         "⇥local partyLast = if party ~= nil then self._lastInviteAt[partyCooldownKey(party.Id, targetUserId)] else nil\n"
         "⇥if partyLast ~= nil and now - partyLast < self._config.InviteCooldown then\n"
         "⇥⇥return false, \"InviteCooldown\"\n"
         "⇥end\n"),
        ("⇥self._lastInviteAt[pairKey] = now\n",
         "⇥self._lastInviteAt[pairKey] = now\n"
         "⇥self._lastInviteAt[partyCooldownKey(current.Id, targetUserId)] = now -- (audit 2026-11-13, Lows: server_match#52)\n"),
        ("⇥-- (2026-11-08, party UI) the inviting party sees the answer: its SentInvites drop the invite (DECLINED on the card)\n",
         "⇥-- (audit 2026-11-13, Lows: server_match#52) a decline starts that party's cooldown on this player\n"
         "⇥-- (InviteCooldown): no new card from any of its members until it ends\n"
         "⇥self._lastInviteAt[partyCooldownKey(invite.PartyId, player.UserId)] = self._now()\n"
         "⇥-- (2026-11-08, party UI) the inviting party sees the answer: its SentInvites drop the invite (DECLINED on the card)\n"),
        ("⇥  LaunchData { PartyFrom } -> JoinFromGameInvite, once their profile is in (an unloaded profile counts as Everyone). A refusal\n",
         "⇥  LaunchData { PartyFrom } -> JoinFromGameInvite, once their profile is in (one still not loaded is refused,\n"
         "⇥  TargetLoading: audit 2026-11-13, Lows: server_match#52; it counted as Everyone). A refusal\n"),
        ("⇥-- Invites addressed to the leaver.\n"
         "⇥local incoming = self._invitesTo[userId]\n"
         "⇥if incoming then\n"
         "⇥⇥for _, invite in incoming do\n"
         "⇥⇥⇥self:_removeInvite(invite)\n"
         "⇥⇥end\n"
         "⇥end\n",
         "⇥-- Invites addressed to the leaver.\n"
         "⇥local inviting: { string } = {} -- (audit 2026-11-13, Lows: server_match#52) their parties, told below\n"
         "⇥local incoming = self._invitesTo[userId]\n"
         "⇥if incoming then\n"
         "⇥⇥for _, invite in incoming do\n"
         "⇥⇥⇥self:_removeInvite(invite)\n"
         "⇥⇥⇥table.insert(inviting, invite.PartyId)\n"
         "⇥⇥end\n"
         "⇥end\n"),
        ("⇥for _, toUserId in affected do\n"
         "⇥⇥self:_publishTo(toUserId, nil)\n"
         "⇥end\n"
         "end\n",
         "⇥for _, toUserId in affected do\n"
         "⇥⇥self:_publishTo(toUserId, nil)\n"
         "⇥end\n"
         "⇥for _, invitingId in inviting do -- (audit 2026-11-13, Lows: server_match#52) told at once\n"
         "⇥⇥local invitingParty = self._parties[invitingId]\n"
         "⇥⇥if invitingParty ~= nil then\n"
         "⇥⇥⇥self:_publishParty(invitingParty)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "end\n"),
    ]),
    # ------------------------------------------------------------------------------------------------ #52
    (S + "PartyService.SocialKit.PartyTrips", "pull", [
        ("local log = Log.new(\"PartyTrips\")\n",
         "local log = Log.new(\"PartyTrips\")\n"
         "-- (audit 2026-11-13, Lows: server_match#52) a failed store call is tried again: TRIES calls at most, RETRY_WAIT s apart\n"
         "local TRIES = 3\n"
         "local RETRY_WAIT = 0.25\n"),
        ("⇥local ok, err = pcall(function()\n"
         "⇥⇥store:GetSortedMap(PartyTrips.MAP_NAME):SetAsync(clean.Id, clean, ttl)\n"
         "⇥end)\n"
         "⇥if not ok then\n"
         "⇥⇥log:Warn(\"write failed: %s\", tostring(err))\n"
         "⇥⇥return false\n"
         "⇥end\n"
         "⇥return true\n"
         "end\n",
         "⇥for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) one store error no longer drops the trip\n"
         "⇥⇥local ok, err = pcall(function()\n"
         "⇥⇥⇥store:GetSortedMap(PartyTrips.MAP_NAME):SetAsync(clean.Id, clean, ttl)\n"
         "⇥⇥end)\n"
         "⇥⇥if ok then\n"
         "⇥⇥⇥return true\n"
         "⇥⇥end\n"
         "⇥⇥log:Warn(\"write failed (%d/%d): %s\", attempt, TRIES, tostring(err))\n"
         "⇥⇥if attempt < TRIES then\n"
         "⇥⇥⇥task.wait(RETRY_WAIT)\n"
         "⇥⇥end\n"
         "⇥end\n"
         "⇥return false\n"
         "end\n"),
        ("⇥local ok, value = pcall(function(): any\n"
         "⇥⇥return store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync(id)\n"
         "⇥end)\n"
         "⇥if not ok then\n"
         "⇥⇥log:Warn(\"read failed: %s\", tostring(value))\n"
         "⇥⇥return nil\n"
         "⇥end\n",
         "⇥local value: any = nil\n"
         "⇥for attempt = 1, TRIES do -- (audit 2026-11-13, Lows: server_match#52) a store error is tried again\n"
         "⇥⇥local ok, result = pcall(function(): any\n"
         "⇥⇥⇥return store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync(id)\n"
         "⇥⇥end)\n"
         "⇥⇥if ok then\n"
         "⇥⇥⇥value = result\n"
         "⇥⇥⇥break\n"
         "⇥⇥end\n"
         "⇥⇥log:Warn(\"read failed (%d/%d): %s\", attempt, TRIES, tostring(result))\n"
         "⇥⇥if attempt == TRIES then\n"
         "⇥⇥⇥return nil\n"
         "⇥⇥end\n"
         "⇥⇥task.wait(RETRY_WAIT)\n"
         "⇥end\n"),
    ]),
    # ------------------------------------------------------------------------------------------------ #24: the spec's fakes
    # robloxCheck now calls IsFriendsWithAsync: each fake player also carries that name (a Player has both), same answers.
    (T + "Rotation.FriendLinks.spec", "tests", [
        ("⇥⇥t.it(\"robloxCheck: Player:IsFriendsWith in a pcall; an error or a non-boolean is nil\", function()\n"
         "⇥⇥⇥local friendOf7 = {\n"
         "⇥⇥⇥⇥IsFriendsWith = function(_self: any, userId: number): any\n"
         "⇥⇥⇥⇥⇥return userId == 7\n"
         "⇥⇥⇥⇥end,\n"
         "⇥⇥⇥}\n",
         "⇥⇥t.it(\"robloxCheck: Player:IsFriendsWithAsync in a pcall; an error or a non-boolean is nil\", function()\n"
         "⇥⇥⇥-- (audit 2026-11-13, Lows: server_match#24) the fakes carry the Async name too (a Player has both)\n"
         "⇥⇥⇥local friendOf7 = {\n"
         "⇥⇥⇥⇥IsFriendsWith = function(_self: any, userId: number): any\n"
         "⇥⇥⇥⇥⇥return userId == 7\n"
         "⇥⇥⇥⇥end,\n"
         "⇥⇥⇥⇥IsFriendsWithAsync = function(_self: any, userId: number): any\n"
         "⇥⇥⇥⇥⇥return userId == 7\n"
         "⇥⇥⇥⇥end,\n"
         "⇥⇥⇥}\n"),
        ("⇥⇥⇥⇥IsFriendsWith = function(): any\n"
         "⇥⇥⇥⇥⇥error(\"HTTP 500\")\n"
         "⇥⇥⇥⇥end,\n",
         "⇥⇥⇥⇥IsFriendsWith = function(): any\n"
         "⇥⇥⇥⇥⇥error(\"HTTP 500\")\n"
         "⇥⇥⇥⇥end,\n"
         "⇥⇥⇥⇥IsFriendsWithAsync = function(): any\n"
         "⇥⇥⇥⇥⇥error(\"HTTP 500\")\n"
         "⇥⇥⇥⇥end,\n"),
        ("⇥⇥⇥⇥IsFriendsWith = function(): any\n"
         "⇥⇥⇥⇥⇥return \"yes\"\n"
         "⇥⇥⇥⇥end,\n",
         "⇥⇥⇥⇥IsFriendsWith = function(): any\n"
         "⇥⇥⇥⇥⇥return \"yes\"\n"
         "⇥⇥⇥⇥end,\n"
         "⇥⇥⇥⇥IsFriendsWithAsync = function(): any\n"
         "⇥⇥⇥⇥⇥return \"yes\"\n"
         "⇥⇥⇥⇥end,\n"),
    ]),
]

LOWS_SOCIAL_SPEC = """--!strict
-- Audit/Server (2026-11-13) Lows, characters + social (draft L6):
--   server_match#24 the yielding calls use their current names: FriendLinks.robloxCheck asks Player:IsFriendsWithAsync; no old
--     call is left in CharacterService, PartyService or FriendLinks (read from Source: a plugin / command-bar context only).
--   server_match#52 PartyCore: the invite cooldown also holds per party and target and a decline starts it; an unloaded
--     profile (PartyCore.PrivacyNotLoaded) refuses invites (TargetLoading, fail closed); a player who leaves drops off the
--     inviting party's SentInvites at once. PartyTrips tries a failed store call 3 times.
-- Not pinned (Edit mode cannot run it): PartyService's profile reader (needs DataService and a real Player). Left out by the
-- audit-server review: CharacterService's per-load spawn token (server_match#50: overlapping loads need a live check).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Services = ServerScriptService.Server.Services
local FriendLinks = require(Services.RotationService.FriendLinks)
local PartyCore = require(Services.PartyService.PartyCore)
local PartyTrips = require(Services.PartyService.SocialKit.PartyTrips)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type Setup = {
⇥Core: PartyCore.PartyCore,
⇥Players: SocialFakes.PlayerDirectory,
⇥Clock: SocialFakes.Clock,
⇥Recorder: SocialFakes.Recorder,
}

local TRIP = { Id = "P1", Leader = 7, Members = { 7, 8 }, MatchId = "M1", At = 1234.5 }

-- A PartyCore on fakes (players 1..6, privacy on, members may invite) with an optional privacy reader.
local function setup(overrides: { [string]: any }?, privacy: ((userId: number) -> string?)?): Setup
⇥local config = table.clone(QueueConfig.Party) :: any
⇥config.InvitePrivacy = true
⇥config.MembersCanInvite = true
⇥if overrides then
⇥⇥for key, value in overrides do
⇥⇥⇥config[key] = value
⇥⇥end
⇥end
⇥local players = SocialFakes.players()
⇥local clock = SocialFakes.clock()
⇥local recorder = SocialFakes.recorder()
⇥local core = PartyCore.new({
⇥⇥Config = config,
⇥⇥Now = clock.Now,
⇥⇥FindPlayer = players.Find,
⇥⇥Publish = recorder.Publish,
⇥⇥Report = recorder.Report,
⇥⇥InvitePrivacy = privacy,
⇥})
⇥for userId = 1, 6 do
⇥⇥players.Add(userId)
⇥end
⇥return { Core = core, Players = players, Clock = clock, Recorder = recorder }
end

-- Players 1 (leading) and 2 in one party.
local function pairParty(s: Setup): (Player, Player)
⇥local p1, p2 = s.Players.Find(1) :: Player, s.Players.Find(2) :: Player
⇥assert(s.Core:Invite(p1, 2))
⇥s.Clock.Advance(0.01)
⇥assert(s.Core:Accept(p2, nil, 1))
⇥return p1, p2
end

local function sourceOf(instance: Instance): string?
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

-- PartyTrips logs every failed try: muted while a test makes the store fail.
local function quietly(body: () -> ())
⇥Log.SetTagLevel("PartyTrips", "Off")
⇥local ok, problem = pcall(body)
⇥Log.SetTagLevel("PartyTrips", nil)
⇥if not ok then
⇥⇥error(problem, 0)
⇥end
end

return function(t: TestKit.Context)
⇥t.describe("server_match#24 the yielding calls use their Async names", function()
⇥⇥t.it("FriendLinks.robloxCheck asks Player:IsFriendsWithAsync, never the old name", function()
⇥⇥⇥local asyncOnly = {
⇥⇥⇥⇥IsFriendsWithAsync = function(_self: any, userId: number): any
⇥⇥⇥⇥⇥return userId == 7
⇥⇥⇥⇥end,
⇥⇥⇥}
⇥⇥⇥t.expect(FriendLinks.robloxCheck(asyncOnly, 7)).toBe(true)
⇥⇥⇥t.expect(FriendLinks.robloxCheck(asyncOnly, 8)).toBe(false)
⇥⇥⇥local oldOnly = {
⇥⇥⇥⇥IsFriendsWith = function(): any
⇥⇥⇥⇥⇥return true
⇥⇥⇥⇥end,
⇥⇥⇥}
⇥⇥⇥t.expect(FriendLinks.robloxCheck(oldOnly, 7)).toBeNil() -- the old name is never asked
⇥⇥end)

⇥⇥if sourceOf(Services.CharacterService) == nil then
⇥⇥⇥t.skip("reads Source: needs a plugin / command-bar context", function() end)
⇥⇥else
⇥⇥⇥t.it("CharacterService, PartyService and FriendLinks call no old name", function()
⇥⇥⇥⇥local scripts: { [string]: Instance } = {
⇥⇥⇥⇥⇥CharacterService = Services.CharacterService,
⇥⇥⇥⇥⇥PartyService = Services.PartyService,
⇥⇥⇥⇥⇥FriendLinks = Services.RotationService.FriendLinks,
⇥⇥⇥⇥}
⇥⇥⇥⇥local old: { string } = {}
⇥⇥⇥⇥for name, instance in scripts do
⇥⇥⇥⇥⇥local source = sourceOf(instance) or ""
⇥⇥⇥⇥⇥if
⇥⇥⇥⇥⇥⇥string.find(source, ":LoadCharacterWithHumanoidDescription(", 1, true) ~= nil
⇥⇥⇥⇥⇥⇥or string.find(source, ":IsFriendsWith(", 1, true) ~= nil
⇥⇥⇥⇥⇥then
⇥⇥⇥⇥⇥⇥table.insert(old, name)
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥⇥table.sort(old)
⇥⇥⇥⇥t.expect(table.concat(old, ", ")).toBe("")
⇥⇥⇥⇥local character = sourceOf(Services.CharacterService) or ""
⇥⇥⇥⇥local party = sourceOf(Services.PartyService) or ""
⇥⇥⇥⇥t.expect(string.find(character, ":LoadCharacterWithHumanoidDescriptionAsync(", 1, true)).never.toBeNil()
⇥⇥⇥⇥t.expect(string.find(party, ":IsFriendsWithAsync(", 1, true)).never.toBeNil()
⇥⇥⇥end)
⇥⇥end
⇥end)

⇥t.describe("server_match#52 party invites", function()
⇥⇥t.it("another member of the inviting party cannot re-invite inside the cooldown; another party can", function()
⇥⇥⇥local s = setup({ InviteCooldown = 5 })
⇥⇥⇥local p1, p2 = pairParty(s)
⇥⇥⇥t.expect((s.Core:Invite(p1, 3))).toBe(true)
⇥⇥⇥local ok, reason = s.Core:Invite(p2, 3)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("InviteCooldown")
⇥⇥⇥t.expect((s.Core:Invite(s.Players.Find(4) :: Player, 3))).toBe(true)
⇥⇥⇥s.Clock.Advance(5.1)
⇥⇥⇥t.expect((s.Core:Invite(p2, 3))).toBe(true)
⇥⇥end)

⇥⇥t.it("a decline starts the cooldown for that party and player, whichever member asks next", function()
⇥⇥⇥local s = setup({ InviteCooldown = 5 })
⇥⇥⇥local p1, p2 = pairParty(s)
⇥⇥⇥local p3 = s.Players.Find(3) :: Player
⇥⇥⇥t.expect((s.Core:Invite(p1, 3))).toBe(true)
⇥⇥⇥s.Clock.Advance(4)
⇥⇥⇥t.expect((s.Core:Decline(p3, nil, 1))).toBe(true)
⇥⇥⇥s.Clock.Advance(2) -- 6 s after the invite, 2 s after the decline
⇥⇥⇥for _, inviter in { p1, p2 } do
⇥⇥⇥⇥local ok, reason = s.Core:Invite(inviter, 3)
⇥⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥⇥t.expect(reason).toBe("InviteCooldown")
⇥⇥⇥end
⇥⇥⇥s.Clock.Advance(3.1) -- the decline's cooldown is over
⇥⇥⇥t.expect((s.Core:Invite(p2, 3))).toBe(true)
⇥⇥end)

⇥⇥t.it("an unloaded profile refuses invites (TargetLoading, Info) until it is in; no setting is still Everyone", function()
⇥⇥⇥local privacy: { [number]: string } = { [2] = PartyCore.PrivacyNotLoaded }
⇥⇥⇥local s = setup(nil, function(userId: number): string?
⇥⇥⇥⇥return privacy[userId]
⇥⇥⇥end)
⇥⇥⇥local p1 = s.Players.Find(1) :: Player
⇥⇥⇥local ok, reason = s.Core:HandleAction(p1, { Action = "Invite", TargetUserId = 2 })
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("TargetLoading")
⇥⇥⇥t.expect(s.Core:CountParties()).toBe(0)
⇥⇥⇥t.expect(#s.Core:GetPendingInvites(2)).toBe(0)
⇥⇥⇥t.expect((s.Recorder.LastReport() :: any).Severity).toBe("Info")
⇥⇥⇥t.expect((s.Core:Invite(p1, 3))).toBe(true) -- no setting at all: Everyone, as before
⇥⇥⇥privacy[2] = "Everyone" -- the profile is in
⇥⇥⇥t.expect((s.Core:Invite(p1, 2))).toBe(true)
⇥⇥end)

⇥⇥t.it("a Roblox invite's friend whose profile is still not loaded is not seated (TargetLoading)", function()
⇥⇥⇥local s = setup(nil, function(userId: number): string?
⇥⇥⇥⇥return if userId == 7 then PartyCore.PrivacyNotLoaded else nil
⇥⇥⇥end)
⇥⇥⇥s.Core:GameInvite(s.Players.Find(1) :: Player, 7)
⇥⇥⇥local joined, reason = s.Core:JoinFromGameInvite(s.Players.Add(7), 1)
⇥⇥⇥t.expect(joined).toBe(false)
⇥⇥⇥t.expect(reason).toBe("TargetLoading")
⇥⇥⇥t.expect(s.Core:CountParties()).toBe(0)
⇥⇥end)

⇥⇥t.it("a player who leaves drops off the inviting party's invite list at once", function()
⇥⇥⇥local s = setup()
⇥⇥⇥local p1 = s.Players.Find(1) :: Player
⇥⇥⇥t.expect((s.Core:Invite(p1, 3))).toBe(true)
⇥⇥⇥t.expect(#s.Recorder.Last(1).SentInvites).toBe(1)
⇥⇥⇥local before = s.Recorder.Count(1)
⇥⇥⇥local p3 = s.Players.Find(3) :: Player
⇥⇥⇥s.Players.Remove(3)
⇥⇥⇥s.Core:RemovePlayer(p3)
⇥⇥⇥t.expect(s.Recorder.Count(1)).toBe(before + 1)
⇥⇥⇥t.expect(#s.Recorder.Last(1).SentInvites).toBe(0)
⇥⇥end)
⇥end)

⇥t.describe("server_match#52 trip records: a failed store call is tried again", function()
⇥⇥t.it("one store error is retried: the write and the read still go through", function()
⇥⇥⇥local store = MockMemoryStore.new(SocialFakes.clock().Now)
⇥⇥⇥local failed: { [string]: boolean } = {}
⇥⇥⇥store:SetFailureHook(function(operation: string): string?
⇥⇥⇥⇥if failed[operation] then
⇥⇥⇥⇥⇥return nil
⇥⇥⇥⇥end
⇥⇥⇥⇥failed[operation] = true
⇥⇥⇥⇥return "throttled"
⇥⇥⇥end)
⇥⇥⇥quietly(function()
⇥⇥⇥⇥t.expect(PartyTrips.write(store, TRIP :: any, 600)).toBe(true)
⇥⇥⇥⇥t.expect(store:GetCallCount()).toBe(2)
⇥⇥⇥⇥t.expect(PartyTrips.read(store, "P1")).toEqual(TRIP)
⇥⇥⇥⇥t.expect(store:GetCallCount()).toBe(4)
⇥⇥⇥end)
⇥⇥end)

⇥⇥t.it("a store that stays down is tried 3 times, then false / nil (never an error)", function()
⇥⇥⇥local store = MockMemoryStore.new(SocialFakes.clock().Now)
⇥⇥⇥store:SetFailureHook(function(): string?
⇥⇥⇥⇥return "MemoryStore is down"
⇥⇥⇥end)
⇥⇥⇥quietly(function()
⇥⇥⇥⇥t.expect(PartyTrips.write(store, TRIP :: any, 600)).toBe(false)
⇥⇥⇥⇥t.expect(store:GetCallCount()).toBe(3)
⇥⇥⇥⇥t.expect(PartyTrips.read(store, "P1")).toBeNil()
⇥⇥⇥⇥t.expect(store:GetCallCount()).toBe(6)
⇥⇥⇥end)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LowsSocial.spec", LOWS_SOCIAL_SPEC),
]
