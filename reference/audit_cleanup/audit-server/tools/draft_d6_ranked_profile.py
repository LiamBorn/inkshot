#!/usr/bin/env python3
"""Draft D6 (DECISIONS_OVERNIGHT.md row 6; findings server_match#2 + shared#38, PLAN.txt "Ranked progress is not saved":
the proper fix): the profile-backed ranked record. Ranked STAYS CLOSED: RankedConfig.Storage.UseDataStores stays false,
so every server keeps the in-memory sandbox and live servers refuse ranked (QueueRules + the join filter), as today.

Schema: v15 = a VERSION-ONLY step (Migrations v14ToV15, like v13ToV14). New top-level `Ranked` (the RankedService/RankedRecord
record), ABSENT until the player's first ranked match: reconcile keeps it absent WITHOUT a repair, normalises a stored table
with RankedRecord.reconcile and drops anything else; validate accepts it absent or as a record reconcile keeps as it is;
toView never carries it. resetdata KEEPs it (earned). Audit/Server/ResetData lists it with ACCOUNT (kept; PAID's comment
says "paid with Robux") and its played profile now holds a record. Every spec pinning 14 moves to 15.

Store: new module RankedService/RankedProfile: storeKind (the one choice: Mock / Profile / DataStore), the RankedStore
backend of Kind "Profile" over DataService (the loaded, saveable profile's Ranked through GetProfileData / Update; it ERRORS
when that profile is not loaded here) and the ranked inbox (key RankedStoreNames.ProfileInboxPrefix .. UserId in the
PROFILE store, GiftInbox pattern: one entry per MatchId, claimed with RankedRecord.applyMatch = MatchId check kept, saved
before removal). RankedConfig.Storage.UseProfile = true picks it when UseDataStores is on. RankedService: createStore asks
storeKind; writeSummary sends a result for a player not loaded here to the inbox; loadRecord claims the inbox first;
DataService.ProfileLoaded loads the record; the ladder stays in memory (no OrderedDataStore). All of it is dormant while
UseDataStores is false.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_d6_ranked_profile.py
Text uses "⇥" for every tab.
"""

NAME = "D6"

S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
NOTE = "(audit 2026-11-13, decision 6)"


def B(text: str) -> str:
    """A block written as r\"\"\"<newline>...\"\"\": drops that first newline."""
    assert text.startswith("\n")
    return text[1:]


# ---------------------------------------------------------------------------------------------------------------------
# DataService/Migrations (after/): v14 -> v15, version only
# ---------------------------------------------------------------------------------------------------------------------
V14_TO_V15 = B(r"""

--[[
⇥v14 -> v15 (audit 2026-11-13, decision 6; reference/audit_cleanup/findings/server_match.md #2). The profile-backed ranked
⇥record (Ranked) is new. Nothing to back-fill (ranked records lived only in server memory): only the version moves, like
⇥v13ToV14; ProfileSchema.reconcile leaves a profile without one as it is (no repair). Servers before v15 refuse v15 profiles
⇥as FutureVersion instead of dropping the record on their first save. `data` is run()'s private copy.
]]
local function v14ToV15(data: { [string]: any }, _context: MigrationContext): { [string]: any }
⇥data.SchemaVersion = 15
⇥return data
end
""")

MIGRATIONS = (S + "DataService.Migrations", "after", [
    ("⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.\n",
     "⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.\n"
     "⇥  15 (audit 2026-11-13, decision 6, server_match#2) only the version moves: + Ranked (the profile-backed ranked record,\n"
     "⇥     RankedService/RankedRecord, written by RankedService through DataService:Update while RankedConfig.Storage\n"
     "⇥     UseDataStores and UseProfile are on; absent until the first ranked match); a server before v15 refuses v15\n"
     "⇥     profiles as FutureVersion instead of dropping the record.\n"),
    ("⇥2026-11-06; step 13 -> 14: audit-server, 2026-11-13).\n",
     "⇥2026-11-06; steps 13 -> 14 and 14 -> 15: audit-server, 2026-11-13).\n"),
    ("Migrations.CurrentVersion = 14 -- (audit 2026-11-13, decision 1) v13 -> v14: the PurchaseLog (version only)\n",
     "Migrations.CurrentVersion = 15 -- (audit 2026-11-13) v13 -> v14: the PurchaseLog (decision 1); v14 -> v15: the ranked record"
     " (decision 6); both version only\n"),
    ("⇥data.SchemaVersion = 14\n⇥return data\nend\n",
     "⇥data.SchemaVersion = 14\n⇥return data\nend\n" + V14_TO_V15),
    ("⇥[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog\n",
     "⇥[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog\n"
     f"⇥[14] = v14ToV15, -- {NOTE} version-only bump that protects the ranked record\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# DataService/ProfileSchema (after/): the field, reconcile (absent stays absent, no repair), validate; toView untouched
# ---------------------------------------------------------------------------------------------------------------------
PROFILE_SCHEMA = (S + "DataService.ProfileSchema", "after", [
    ("⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).\n",
     "⇥    Server-only: the owner view never carries it (support requests and refund notices are matched against it).\n"
     + B(r"""
(audit 2026-11-13, decision 6, server_match#2: v15, a version-only bump, Migrations v14ToV15; RankedService is its only writer,
through DataService:Update (RankedService/RankedProfile), while RankedConfig.Storage.UseDataStores and UseProfile are on)
⇥  Ranked = the ranked record (RankedService/RankedRecord: rating, visible rank, placements, season and career stats, the
⇥    abandon penalty, RecentMatchIds so a match counts once, history, pending season rewards). Absent until the player's
⇥    first ranked match: reconcile keeps it absent WITHOUT a repair, normalises a stored table with RankedRecord.reconcile
⇥    and drops anything else; validate accepts it absent or as a record RankedRecord.reconcile keeps as it is. Server-only:
⇥    the owner view never carries it (RankedStatus does).
""")),
    ("local SettingsSchema = require(script.Parent.SettingsSchema)\nlocal Util = require(script.Parent.Util)\n",
     "local SettingsSchema = require(script.Parent.SettingsSchema)\nlocal Util = require(script.Parent.Util)\n"
     f"local RankedRecord = require(script.Parent.Parent.RankedService.RankedRecord) -- (v15, {NOTE[1:]} the record's one shape\n"),
    ("⇥PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)\n",
     "⇥PurchaseLog: { PurchaseLogEntry }?, -- (v14, audit 2026-11-13, decision 1) the Robux purchases, oldest first (server-only)\n"
     f"⇥Ranked: RankedRecord.Record?, -- (v15, {NOTE[1:]} the ranked record, absent until the first ranked match (server-only)\n"),
    ("⇥PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)\n",
     "⇥PurchaseLog = true, -- (v14, audit 2026-11-13, decision 1)\n"
     f"⇥Ranked = true, -- (v15, {NOTE[1:]}\n"),
    ("⇥⇥PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet\n",
     "⇥⇥PurchaseLog = {}, -- (v14, audit 2026-11-13, decision 1) no Robux purchase yet\n"
     f"⇥⇥-- (v15, {NOTE[1:]} no Ranked: it stays absent until the first ranked match\n"),
    ("⇥note(\"PurchaseLog\", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))\n",
     "⇥note(\"PurchaseLog\", data.PurchaseLog ~= nil and not Util.deepEqual(purchaseLog, data.PurchaseLog))\n"
     + B(r"""
⇥-- (v15, audit 2026-11-13, decision 6) the ranked record: absent (never played ranked, or saved before v15) stays absent
⇥-- without a repair; a table is normalised by RankedRecord.reconcile; anything else is dropped
⇥local ranked: RankedRecord.Record? = if type(data.Ranked) == "table" then (RankedRecord.reconcile(data.Ranked, 0, now)) else nil
⇥note("Ranked", data.Ranked ~= nil and not Util.deepEqual(ranked, data.Ranked))
""")),
    ("⇥⇥PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)\n",
     "⇥⇥PurchaseLog = purchaseLog, -- (v14, audit 2026-11-13, decision 1)\n"
     f"⇥⇥Ranked = ranked, -- (v15, {NOTE[1:]}\n"),
    ("⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)\n"
     "⇥if not purchaseLogOk then\n⇥⇥return false, purchaseLogReason\n⇥end\n",
     "⇥local purchaseLogOk, purchaseLogReason = validatePurchaseLog(data) -- (v14, audit 2026-11-13, decision 1)\n"
     "⇥if not purchaseLogOk then\n⇥⇥return false, purchaseLogReason\n⇥end\n"
     + B(r"""
⇥-- (v15, audit 2026-11-13, decision 6) Ranked: absent (never played ranked) or a record RankedRecord.reconcile keeps as it is
⇥if data.Ranked ~= nil and not (type(data.Ranked) == "table" and Util.deepEqual((RankedRecord.reconcile(data.Ranked, 0, 0)), data.Ranked)) then
⇥⇥return false, "Ranked must be a ranked record (RankedService/RankedRecord)"
⇥end
""")),
])

# ---------------------------------------------------------------------------------------------------------------------
# AdminService/Commands/resetdata (after/): the record is earned, kept (behaviour unchanged: unlisted fields are kept)
# ---------------------------------------------------------------------------------------------------------------------
RESETDATA = (S + "AdminService.Commands.resetdata", "after", [
    ("⇥PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)\n",
     "⇥PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)\n"
     f"⇥Ranked = true, -- {NOTE} the ranked record: earned rank and rating, abandon lockouts\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# Shared/Config/RankedConfig (after/): the UseProfile switch (UseDataStores stays false: ranked stays closed)
# ---------------------------------------------------------------------------------------------------------------------
RANKED_CONFIG = ("ReplicatedStorage.Shared.Config.RankedConfig", "after", [
    ("⇥⇥UseDataStores = false,\n",
     "⇥⇥UseDataStores = false,\n" + B(r"""
⇥⇥-- (audit 2026-11-13, decision 6, server_match#2) with UseDataStores on: true keeps every ranked record in the player's
⇥⇥-- profile (DataService:Update, profile schema v15 `Ranked`; a result for a player not loaded on that server waits in their
⇥⇥-- ranked inbox, a key of the profile store) and opens no ranked DataStore or OrderedDataStore (the ladder stays in server
⇥⇥-- memory); false = RankedService's own stores (RankedStoreNames). Ranked stays closed while UseDataStores is off.
⇥⇥UseProfile = true,
""")),
])

# ---------------------------------------------------------------------------------------------------------------------
# RankedService/RankedStoreNames (after/): the inbox key prefix (a key of the PROFILE store)
# ---------------------------------------------------------------------------------------------------------------------
RANKED_STORE_NAMES = (S + "RankedService.RankedStoreNames", "after", [
    ("⇥StudioLadderPrefix = \"InkwaveRankedLadder_Studio_S\",\n",
     "⇥StudioLadderPrefix = \"InkwaveRankedLadder_Studio_S\",\n" + B(r"""
⇥-- (audit 2026-11-13, decision 6) RankedConfig.Storage.UseProfile: one key per player in the PROFILE store (DataService's): the
⇥-- ranked results waiting for a player whose profile was not loaded on the server that wrote them (RankedService/RankedProfile)
⇥ProfileInboxPrefix = "RankedInbox_",
""")),
])

# ---------------------------------------------------------------------------------------------------------------------
# RankedService/RankedStore (pull/ = its only copy): Kind "Profile"
# ---------------------------------------------------------------------------------------------------------------------
RANKED_STORE = (S + "RankedService.RankedStore", "pull", [
    ("⇥All dependencies are injected so specs run on the mock. Owner: Chat 22.\n",
     "⇥All dependencies are injected so specs run on the mock. Owner: Chat 22.\n"
     "⇥(audit 2026-11-13, decision 6) Kind \"Profile\" (RankedConfig.Storage.UseProfile): the backend is RankedService/RankedProfile's\n"
     "⇥over the loaded profiles (DataService:Update; key = the UserId, KeyPrefix \"\"); no DataStore of its own.\n"),
    ("export type Kind = \"Mock\" | \"DataStore\"\n",
     f"export type Kind = \"Mock\" | \"DataStore\" | \"Profile\" -- {NOTE} \"Profile\": RankedService/RankedProfile.newBackend\n"),
])

# ---------------------------------------------------------------------------------------------------------------------
# RankedService (after/): the wiring (all of it dormant while UseDataStores is false: the store is the sandbox)
# ---------------------------------------------------------------------------------------------------------------------
RS_CREATE_OLD = B(r"""
⇥if not storage.UseDataStores then
⇥⇥-- (wave H, Chat 35) one DataStore (the profile store): ranked never opens its own stores.
⇥⇥return mock("RankedConfig.Storage.UseDataStores is off")
⇥end
⇥if isStudio() and storage.StudioMode == "Mock" then
⇥⇥return mock("Studio: RankedConfig.Storage.StudioMode = Mock")
⇥end
""")

RS_CREATE_NEW = B(r"""
⇥-- (audit 2026-11-13, decision 6) the one choice: RankedProfile.storeKind (Audit/Server/RankedProfile pins it)
⇥local kind = RankedProfile.storeKind(storage, isStudio())
⇥if kind == "Mock" then
⇥⇥-- (wave H, Chat 35) one DataStore (the profile store): ranked never opens its own stores.
⇥⇥return mock(if not storage.UseDataStores then "RankedConfig.Storage.UseDataStores is off" else "Studio: RankedConfig.Storage.StudioMode = Mock")
⇥end
⇥if kind == "Profile" then
⇥⇥-- (audit 2026-11-13, decision 6) the records live in the player profiles (profile schema v15 `Ranked`, written through
⇥⇥-- DataService:Update); no ranked DataStore is opened. One attempt per request: a profile that is not loaded here does
⇥⇥-- not load by waiting (writeSummary sends those results to the player's ranked inbox instead).
⇥⇥local access: RankedProfile.Access = {
⇥⇥⇥GetPlayer = function(userId: number): Player?
⇥⇥⇥⇥return Players:GetPlayerByUserId(userId)
⇥⇥⇥end,
⇥⇥⇥Data = DataService,
⇥⇥⇥-- the profile store DataService resolved (its global exists record and StoreService's gift inboxes live there too)
⇥⇥⇥GetStore = function(): any
⇥⇥⇥⇥local exists = DataService:GetItemExists()
⇥⇥⇥⇥return if exists ~= nil then (exists :: any):GetStore() else nil
⇥⇥⇥end,
⇥⇥⇥InboxPrefix = RankedStoreNames.ProfileInboxPrefix,
⇥⇥}
⇥⇥profileAccess = access
⇥⇥log:Info("ranked records live in the player profiles (DataService); no ranked DataStore is opened")
⇥⇥return RankedStore.new({
⇥⇥⇥Kind = "Profile",
⇥⇥⇥Backend = RankedProfile.newBackend(access),
⇥⇥⇥KeyPrefix = "", -- the key is the UserId (RankedProfile.newBackend)
⇥⇥⇥Attempts = 1,
⇥⇥⇥Log = log,
⇥⇥}),
⇥⇥⇥isStudio()
⇥end
""")

RANKED_SERVICE = (S + "RankedService", "after", [
    ("⇥Owner: Chat 22 (store access behind RankedConfig.Storage.UseDataStores: Chat 35).\n]]\n",
     "⇥Owner: Chat 22 (store access behind RankedConfig.Storage.UseDataStores: Chat 35).\n" + B(r"""
⇥(audit 2026-11-13, decision 6, server_match#2: the proper fix) RankedConfig.Storage.UseProfile: with UseDataStores on, the
⇥records live in the player profiles (RankedService/RankedProfile: RankedStore Kind "Profile" over DataService:Update,
⇥profile schema v15 `Ranked`; no ranked DataStore, and the ladder stays in server memory). A result for a player whose
⇥profile is not loaded and saveable here (they left, or play on another server) waits in their ranked inbox (a key of the
⇥profile store, one entry per MatchId) and is applied with RankedRecord.applyMatch (MatchId check) the next time their
⇥record is loaded on any server (DataService.ProfileLoaded, the stale re-read before a ranked search). :LoadRecordAsync
⇥answers nil for a profile not loaded here. UseDataStores stays off: every server keeps the in-memory sandbox and live
⇥servers refuse ranked, exactly as before.
]]
""")),
    ("local RankedFormer = require(script.RankedFormer)\n",
     "local RankedFormer = require(script.RankedFormer)\n"
     f"local RankedProfile = require(script.RankedProfile) -- {NOTE} the profile-backed store and ranked inbox\n"),
    ("local store: RankedStore.RankedStore? = nil\nlocal sandbox = false\n",
     "local store: RankedStore.RankedStore? = nil\nlocal sandbox = false\n"
     f"local profileAccess: RankedProfile.Access? = nil -- {NOTE} set when the store is the profile-backed one\n"),
    ("local function getStore(): RankedStore.RankedStore\n⇥return store :: RankedStore.RankedStore\nend\n",
     "local function getStore(): RankedStore.RankedStore\n⇥return store :: RankedStore.RankedStore\nend\n" + B(r"""

-- (audit 2026-11-13, decision 6) The profile access while the store is the profile-backed one; nil for the sandbox or the
-- ranked DataStore (also after :ResetSandbox).
local function profileBacked(): RankedProfile.Access?
⇥local current = store
⇥return if current ~= nil and current.Kind == "Profile" then profileAccess else nil
end
""")),
    ("⇥task.spawn(function()\n⇥⇥local season = currentSeason()\n⇥⇥local generation = writeGeneration[userId] or 0\n",
     B(r"""
⇥task.spawn(function()
⇥⇥local season = currentSeason()
⇥⇥-- (audit 2026-11-13, decision 6) profile-backed: results that waited in the player's ranked inbox are applied first,
⇥⇥-- each once (RankedRecord.applyMatch's MatchId check); then the record is read
⇥⇥local backed = profileBacked()
⇥⇥if backed ~= nil then
⇥⇥⇥local claimed, problem = pcall(RankedProfile.claimAsync, backed, userId, season.Id)
⇥⇥⇥if not claimed then
⇥⇥⇥⇥log:Warn("ranked inbox of %d not claimed: %s", userId, tostring(problem))
⇥⇥⇥end
⇥⇥end
⇥⇥local generation = writeGeneration[userId] or 0
""")),
    ("local function ladderBudget(kind: Leaderboard.RequestKind): number\n⇥if sandbox then\n",
     "local function ladderBudget(kind: Leaderboard.RequestKind): number\n"
     f"⇥if sandbox or RankedConfig.Storage.UseProfile then -- {NOTE} UseProfile: the ladder is in memory\n"),
    ("⇥if sandbox or not RankedConfig.Storage.UseDataStores then\n",
     f"⇥-- {NOTE} UseProfile opens no OrderedDataStore either (one DataStore): the ladder stays in this\n"
     "⇥-- server's memory\n"
     "⇥if sandbox or not RankedConfig.Storage.UseDataStores or RankedConfig.Storage.UseProfile then\n"),
    ("⇥local userId, summary, info = write.UserId, write.Summary, write.Info\n⇥local seasonId = currentSeason().Id\n⇥local now = unixNow()\n",
     "⇥local userId, summary, info = write.UserId, write.Summary, write.Info\n⇥local seasonId = currentSeason().Id\n⇥local now = unixNow()\n"
     + B(r"""
⇥-- (audit 2026-11-13, decision 6) profile-backed: a player whose profile is not loaded and saveable on this server (they
⇥-- left, or play on another server) gets the summary in their ranked inbox, applied when their record is next loaded
⇥local backed = profileBacked()
⇥if backed ~= nil and RankedProfile.loadedPlayer(backed, userId) == nil then
⇥⇥local added, outcome = RankedProfile.addAsync(backed, userId, { At = now, Summary = summary })
⇥⇥if added then
⇥⇥⇥log:Info("ranked result of %d for match %s waits in their ranked inbox (%s)", userId, info.MatchId, outcome)
⇥⇥else
⇥⇥⇥log:Warn("ranked result of %d for match %s not put in their ranked inbox: %s (retried)", userId, info.MatchId, outcome)
⇥⇥end
⇥⇥return added
⇥end
""")),
    ("local function onPlayerAdded(player: Player)\n⇥loadRecord(player)\n",
     "local function onPlayerAdded(player: Player)\n"
     f"⇥-- {NOTE} profile-backed: a profile still loading is read on DataService.ProfileLoaded instead\n"
     "⇥if profileBacked() == nil or DataService:IsLoaded(player) then\n"
     "⇥⇥loadRecord(player)\n"
     "⇥end\n"),
    (RS_CREATE_OLD, RS_CREATE_NEW),
    ("⇥maid:Add(PlayerUtil.onPlayerAdded(onPlayerAdded))\n⇥maid:Add(PlayerUtil.onPlayerRemoving(onPlayerRemoving))\nend\n",
     B(r"""
⇥-- (audit 2026-11-13, decision 6) profile-backed: the record is read (and the ranked inbox claimed) once the profile loads
⇥maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
⇥⇥if profileBacked() ~= nil then
⇥⇥⇥loadRecord(player)
⇥⇥end
⇥end))
⇥maid:Add(PlayerUtil.onPlayerAdded(onPlayerAdded))
⇥maid:Add(PlayerUtil.onPlayerRemoving(onPlayerRemoving))
end
""")),
])

# ---------------------------------------------------------------------------------------------------------------------
# Specs that pin v14 or classify every profile field
# ---------------------------------------------------------------------------------------------------------------------
V15_BLOCK = B(r"""
⇥-- (audit 2026-11-13, decision 6, server_match#2) the profile-backed ranked record arrives at v15, a version-only bump like
⇥-- v13 -> v14: a profile holds no Ranked until its first ranked match (no repair), and servers before v15 refuse v15
⇥-- profiles as FutureVersion instead of dropping the record on their first save. Audit/Server/RankedProfile checks the
⇥-- record itself.
⇥t.describe("v14 -> v15 (audit 2026-11-13: the ranked record, version only)", function()
⇥⇥t.it("only moves the version: every field of a v14 profile is kept and no record is made up", function()
⇥⇥⇥local before = ProfileV12()
⇥⇥⇥before.SchemaVersion = 14
⇥⇥⇥before.Gems = 1200
⇥⇥⇥before.PurchaseLog = {}
⇥⇥⇥local data = step(14, before)
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.Gems = 1200
⇥⇥⇥expected.PurchaseLog = {}
⇥⇥⇥expected.SchemaVersion = 15
⇥⇥⇥t.expect(data).toEqual(expected)
⇥⇥⇥t.expect(data.Ranked).toBeNil()
⇥⇥end)

⇥⇥t.it("loads a stored v14 profile without a ranked record and without repairs", function()
⇥⇥⇥local stored = ProfileV12()
⇥⇥⇥stored.SchemaVersion = 14
⇥⇥⇥local loaded = ProfileSchema.load(stored, NOW)
⇥⇥⇥t.expect(loaded.Error).toBeNil()
⇥⇥⇥t.expect(loaded.Migrated).toBe(true)
⇥⇥⇥t.expect(loaded.FromVersion).toBe(14)
⇥⇥⇥t.expect(loaded.Repairs).toEqual({})
⇥⇥⇥local data = loaded.Data :: any
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
⇥⇥⇥t.expect(data.Ranked).toBeNil()
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)
⇥⇥end)
⇥end)

""")


def _chain(comment: str, fixture: str) -> tuple:
    """A golden fixture's chain run: ToVersion and the expected SchemaVersion 14 -> 15 (nothing else: version only)."""
    old = f"toBe(14){comment}\n⇥⇥⇥local expected = {fixture}()\n⇥⇥⇥expected.SchemaVersion = 14\n"
    return (old, old.replace("toBe(14)", "toBe(15)").replace("SchemaVersion = 14", "SchemaVersion = 15"))


MIGRATIONS_SPEC = (T + "Data.Migrations.spec", "after", [
    ("t.expect(Migrations.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13,"
     " decision 1) so does v13 -> v14\n",
     "t.expect(Migrations.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13,"
     " decisions 1 and 6) so do v13 -> v14 and v14 -> v15\n"),
    ("t.expect(data.SchemaVersion).toBe(14)\n⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5\n",
     "t.expect(data.SchemaVersion).toBe(15)\n⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5\n"),
    ("t.expect(result.ToVersion).toBe(14)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n",
     "t.expect(result.ToVersion).toBe(15)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)\n"),
    ("}).Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n",
     "}).Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)\n"),
    _chain(" -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV5"),
    _chain(" -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12", "ProfileV6"),
    _chain(" -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2)"
           " v10 -> v11; (key rebinding) v11 -> v12", "ProfileV7"),
    _chain(" -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key"
           " rebinding) v11 -> v12", "ProfileV8"),
    _chain(" -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12",
           "ProfileV9"),
    _chain(" -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12", "ProfileV10"),
    _chain(" -- (key rebinding) v11 -> v12 adds KeyBinds", "ProfileV11"),
    ("t.expect(result.ToVersion).toBe(14)\n"
     "⇥⇥⇥local expected = ProfileV12()\n"
     "⇥⇥⇥expected.SchemaVersion = 14 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decision 1)"
     " so does v13 -> v14\n",
     "t.expect(result.ToVersion).toBe(15)\n"
     "⇥⇥⇥local expected = ProfileV12()\n"
     "⇥⇥⇥expected.SchemaVersion = 15 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decisions 1"
     " and 6) so do v13 -> v14 and v14 -> v15\n"),
    # the v13 -> v14 block: its STEP still gives 14; a LOAD now ends at the current version
    ("local data = loaded.Data :: any\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})\n",
     f"local data = loaded.Data :: any\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(15) -- {NOTE} a load ends at v15\n"
     "⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})\n"),
    ("t.expect(record.Profile.SchemaVersion).toBe(14)\n",
     "t.expect(record.Profile.SchemaVersion).toBe(15)\n"),
    ("⇥t.describe(\"other versions\", function()\n",
     V15_BLOCK + "⇥t.describe(\"other versions\", function()\n"),
])

PROFILE_SCHEMA_SPEC = (T + "Data.ProfileSchema.spec", "after", [
    ("⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged\n"
     "⇥⇥⇥-- (audit 2026-11-13, decision 1)\n"
     "⇥⇥⇥t.expect(profile.SchemaVersion).toBe(14)\n",
     "⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged\n"
     "⇥⇥⇥-- (audit 2026-11-13, decision 1); v15: no ranked record before the first ranked match (audit 2026-11-13, decision 6)\n"
     "⇥⇥⇥t.expect(profile.SchemaVersion).toBe(15)\n"
     "⇥⇥⇥t.expect(profile.Ranked).toBeNil()\n"),
])

RECENT_MATCHES_SPEC = (T + "Data.RecentMatches.spec", "after", [
    ("⇥⇥⇥-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)\n"
     "⇥⇥⇥t.expect(result.ToVersion).toBe(14)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)\n",
     "⇥⇥⇥-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)\n"
     f"⇥⇥⇥-- -> v15 (version only: the ranked record, {NOTE[1:-1]})\n"
     "⇥⇥⇥t.expect(result.ToVersion).toBe(15)\n⇥⇥⇥local data = result.Data\n⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)\n"),
    ("t.expect(record.Profile.SchemaVersion).toBe(14) -- (audit 2026-11-13, decision 1) the chain ends at v14\n",
     f"t.expect(record.Profile.SchemaVersion).toBe(15) -- {NOTE} the chain ends at v15\n"),
])

WEAR_SKIN_SPEC = (T + "Data.WearSkin.spec", "after", [
    ("t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse"
     " instead of dropping it; (audit 2026-11-13, decision 1) v14 likewise\n",
     "t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse"
     " instead of dropping it; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise\n"),
])

STORE_PACKS_SPEC = (T + "Shop.StorePacks.spec", "after", [
    ("t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse"
     " instead of dropping Gems; (audit 2026-11-13, decision 1) v14 likewise\n",
     "t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse"
     " instead of dropping Gems; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise\n"),
])

PURCHASE_LOG_SPEC = (T + "Audit.Server.PurchaseLog.spec", "after", [
    ("⇥⇥t.it(\"is profile schema v14: a known field, empty on a new profile, as long as the receipts\", function()\n"
     "⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(14)\n"
     "⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(14)\n",
     "⇥⇥t.it(\"is profile schema v14 (now v15): a known field, empty on a new profile, as long as the receipts\", function()\n"
     f"⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(15) -- {NOTE} v15 adds the ranked record\n"
     "⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(15)\n"),
])

RESET_DATA_SPEC = (T + "Audit.Server.ResetData.spec", "after", [
    ("local Rewards = require(Services.ProgressionService.Rewards) :: any\n",
     "local Rewards = require(Services.ProgressionService.Rewards) :: any\n"
     f"local RankedRecord = require(Services.RankedService.RankedRecord) :: any -- {NOTE}\n"),
    ("-- Account history, reward idempotency and the player's own settings: kept.\n"
     "local ACCOUNT = { \"CreatedAt\", \"LastLoginAt\", \"Logins\", \"RecentMatchIds\", \"SchemaVersion\", \"Settings\" }\n",
     "-- Account history, reward idempotency and the player's own settings: kept.\n"
     f"-- {NOTE} + Ranked, the ranked record (earned rank and rating, abandon lockouts)\n"
     "local ACCOUNT = { \"CreatedAt\", \"LastLoginAt\", \"Logins\", \"Ranked\", \"RecentMatchIds\", \"SchemaVersion\", \"Settings\" }\n"),
    ("⇥⇥{ At = NOW - 60, PurchaseId = \"r1\", ProductId = 1001, Robux = 99, Kind = \"Buy\", Id = \"TestBundle\", Grant = \"TestBundle\" },\n⇥}\n",
     "⇥⇥{ At = NOW - 60, PurchaseId = \"r1\", ProductId = 1001, Robux = 99, Kind = \"Buy\", Id = \"TestBundle\", Grant = \"TestBundle\" },\n⇥}\n"
     f"⇥profile.Ranked = RankedRecord.new(1, NOW - 30) -- {NOTE} a ranked record (kept)\n"
     "⇥profile.Ranked.Career.Matches = 4\n"),
])

JOBS = [
    MIGRATIONS,
    PROFILE_SCHEMA,
    RESETDATA,
    RANKED_CONFIG,
    RANKED_STORE_NAMES,
    RANKED_STORE,
    RANKED_SERVICE,
    MIGRATIONS_SPEC,
    PROFILE_SCHEMA_SPEC,
    RECENT_MATCHES_SPEC,
    WEAR_SKIN_SPEC,
    STORE_PACKS_SPEC,
    PURCHASE_LOG_SPEC,
    RESET_DATA_SPEC,
]

# ---------------------------------------------------------------------------------------------------------------------
# New module: RankedService/RankedProfile
# ---------------------------------------------------------------------------------------------------------------------
RANKED_PROFILE = B(r"""
--!strict
--[[
⇥RankedService/RankedProfile — (audit 2026-11-13, decision 6; findings server_match#2 + shared#38, PLAN.txt "Ranked progress
⇥is not saved": the proper fix) the profile-backed ranked record. RankedService uses it only when
⇥RankedConfig.Storage.UseDataStores AND UseProfile are on (storeKind). While UseDataStores is off (today) every server keeps
⇥the in-memory sandbox and live servers refuse ranked, exactly as before.
⇥  * storeKind(storage, studio): the store RankedService opens: "Mock" (the sandbox: UseDataStores off, or Studio with
⇥    StudioMode "Mock"), "Profile" (UseProfile on) or "DataStore" (its own ranked store, RankedStoreNames).
⇥  * newBackend(access): the RankedStore backend of Kind "Profile" (KeyPrefix "": the key is the UserId) over the loaded
⇥    profiles. GetAsync = profile.Ranked (nil: never played ranked); UpdateAsync runs the transform inside
⇥    DataService:Update, stores normalize(result) (ProfileSchema v15 validates `Ranked`) and asks for a save. Both ERROR
⇥    when that player's profile is not loaded and saveable on this server (loadedPlayer): never a silent nil. It opens no
⇥    DataStore (the ONE DataStore rule).
⇥  * The ranked inbox: one key per player in the PROFILE store (access.InboxPrefix .. UserId, written only with
⇥    UpdateAsync, like StoreService/GiftInbox): { Format = 1, Entries = { { At, Summary } }, UpdatedAt }, one entry per
⇥    Summary.MatchId, oldest first, at most MaxInbox. RankedService puts a result there when the player's profile is not
⇥    loaded here (they left, or play on another server); claimAsync (whenever their record is loaded here: on
⇥    DataService.ProfileLoaded and the stale re-read) applies each entry with applyEntry (RankedRecord.applyMatch at the
⇥    entry's time; a MatchId already applied changes nothing), saves the profile and only then removes the entries. A
⇥    stored value that is not this record (garbage, a newer Format) is never overwritten.
⇥The record helpers are pure; the async helpers retry (InboxAttempts, doubling from InboxRetryDelay) and take the store,
⇥the waits and the clock from `access`. Owner: audit-server (RankedService: Chat 22).
]]

local RankedRecord = require(script.Parent.RankedRecord)
local RankedStore = require(script.Parent.RankedStore)

type Record = RankedRecord.Record
type MatchSummary = RankedRecord.MatchSummary

-- What the profile-backed store reads and writes: DataService (or a spec's fake) and the profile store it resolved.
export type Access = {
⇥GetPlayer: (userId: number) -> Player?, -- the player in this server, if any
⇥Data: any, -- DataService: :IsLoaded, :GetProfileInfo, :GetProfileData, :Update, :RequestSave, :SaveAsync
⇥GetStore: () -> any, -- the profile store (GetAsync / UpdateAsync(key, transform, userIds)); nil until it is chosen
⇥InboxPrefix: string, -- RankedStoreNames.ProfileInboxPrefix
⇥Wait: ((seconds: number) -> ())?, -- default task.wait
⇥Now: (() -> number)?, -- default os.time
}

-- One result waiting in a ranked inbox.
export type InboxEntry = {
⇥At: number, -- unix seconds it was written (applyEntry applies it at this time)
⇥Summary: MatchSummary, -- ResultResolver's summary (its MatchId: the match counts once)
}

export type Inbox = {
⇥Format: number,
⇥Entries: { InboxEntry },
⇥UpdatedAt: number,
}

local FORMAT = 1
local ID_LENGTH = 64 -- RankedRecord.reconcile keeps match ids of at most 64 characters
local OUTCOMES: { [string]: boolean } = { Win = true, Loss = true, Draw = true }

local RankedProfile = {}

RankedProfile.InboxFormat = FORMAT
RankedProfile.MaxInbox = 50 -- a full inbox refuses (RankedService keeps the write and retries it)
RankedProfile.InboxAttempts = 3
RankedProfile.InboxRetryDelay = 1 -- seconds before the 2nd attempt, doubled after

local function finite(value: any): boolean
⇥return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function shortString(value: any, maxLength: number): boolean
⇥return type(value) == "string" and #value > 0 and #value <= maxLength
end

------------------------------------------------------------------------------------------------
-- The store choice and the profile backend
------------------------------------------------------------------------------------------------

-- The store RankedService opens for `storage` (RankedConfig.Storage) on a Studio (`studio`) or live server.
function RankedProfile.storeKind(storage: any, studio: boolean): RankedStore.Kind
⇥if storage.UseDataStores ~= true then
⇥⇥return "Mock" -- (wave H) the ONE DataStore rule: no ranked store; live servers refuse ranked
⇥end
⇥if studio and storage.StudioMode == "Mock" then
⇥⇥return "Mock"
⇥end
⇥if storage.UseProfile == true then
⇥⇥return "Profile"
⇥end
⇥return "DataStore"
end

-- A ranked record as the profile stores it: RankedRecord.reconcile's normal form (ProfileSchema.validate accepts exactly
-- the records reconcile keeps as they are).
function RankedProfile.normalize(record: any): Record
⇥return (RankedRecord.reconcile(record, 0, 0))
end

-- The player whose profile is loaded AND saveable on this server (not a read-only or temporary fallback), else nil.
function RankedProfile.loadedPlayer(access: Access, userId: number): Player?
⇥local player = access.GetPlayer(userId)
⇥if player == nil or not access.Data:IsLoaded(player) then
⇥⇥return nil
⇥end
⇥local info = access.Data:GetProfileInfo(player)
⇥if info == nil or info.ReadOnly or info.Temporary then
⇥⇥return nil
⇥end
⇥return player
end

local function notLoaded(key: string): string
⇥return "RankedProfile: the profile of " .. key .. " is not loaded (and saveable) on this server"
end

-- The RankedStore backend over the loaded profiles (see the header). `key` is the UserId (RankedStore KeyPrefix "").
function RankedProfile.newBackend(access: Access): RankedStore.Backend
⇥local function playerOf(key: string): Player
⇥⇥local userId = tonumber(key)
⇥⇥local player = if userId ~= nil then RankedProfile.loadedPlayer(access, userId) else nil
⇥⇥if player == nil then
⇥⇥⇥error(notLoaded(key), 0)
⇥⇥end
⇥⇥return player :: Player
⇥end
⇥local backend = {}
⇥function backend.GetAsync(_self: any, key: string): any
⇥⇥local profile = access.Data:GetProfileData(playerOf(key))
⇥⇥if profile == nil then
⇥⇥⇥error(notLoaded(key), 0)
⇥⇥end
⇥⇥return if profile.Ranked ~= nil then RankedRecord.copy(profile.Ranked) else nil -- nil: never played ranked
⇥end
⇥function backend.UpdateAsync(_self: any, key: string, transform: (any, any) -> (any, any)): any
⇥⇥local player = playerOf(key)
⇥⇥local stored: any = nil
⇥⇥local ok, why = access.Data:Update(player, function(profile: any)
⇥⇥⇥local new = transform(profile.Ranked, nil)
⇥⇥⇥if new ~= nil then
⇥⇥⇥⇥profile.Ranked = RankedProfile.normalize(new)
⇥⇥⇥end
⇥⇥⇥stored = profile.Ranked
⇥⇥end)
⇥⇥if not ok then
⇥⇥⇥error("RankedProfile: the ranked record of " .. key .. " was not written: " .. tostring(why), 0)
⇥⇥end
⇥⇥access.Data:RequestSave(player)
⇥⇥return if stored ~= nil then RankedRecord.copy(stored) else nil -- a copy: callers never alias the profile
⇥end
⇥return (backend :: any) :: RankedStore.Backend
end

------------------------------------------------------------------------------------------------
-- The ranked inbox (results for a player whose profile was not loaded on the server that wrote them)
------------------------------------------------------------------------------------------------

-- A storable match summary (ResultResolver's shape).
function RankedProfile.validSummary(summary: any): boolean
⇥return type(summary) == "table"
⇥⇥and shortString(summary.MatchId, ID_LENGTH)
⇥⇥and shortString(summary.ModeId, ID_LENGTH)
⇥⇥and type(summary.Outcome) == "string"
⇥⇥and OUTCOMES[summary.Outcome] == true
⇥⇥and finite(summary.OwnMean)
⇥⇥and finite(summary.OppMean)
⇥⇥and finite(summary.OppRd)
⇥⇥and finite(summary.MarginFactor)
⇥⇥and (summary.GainFactor == nil or finite(summary.GainFactor))
⇥⇥and (summary.LossFactor == nil or finite(summary.LossFactor))
⇥⇥and (summary.Abandon == nil or type(summary.Abandon) == "boolean")
end

-- A storable inbox entry: { At (unix seconds >= 0), Summary }.
function RankedProfile.validEntry(entry: any): boolean
⇥return type(entry) == "table" and finite(entry.At) and entry.At >= 0 and RankedProfile.validSummary(entry.Summary)
end

local function cleanEntry(entry: any): InboxEntry
⇥local summary = entry.Summary
⇥return {
⇥⇥At = entry.At,
⇥⇥Summary = {
⇥⇥⇥MatchId = summary.MatchId,
⇥⇥⇥ModeId = summary.ModeId,
⇥⇥⇥Outcome = summary.Outcome,
⇥⇥⇥OwnMean = summary.OwnMean,
⇥⇥⇥OppMean = summary.OppMean,
⇥⇥⇥OppRd = summary.OppRd,
⇥⇥⇥MarginFactor = summary.MarginFactor,
⇥⇥⇥GainFactor = summary.GainFactor,
⇥⇥⇥LossFactor = summary.LossFactor,
⇥⇥⇥Abandon = summary.Abandon,
⇥⇥},
⇥}
end

-- The stored value as a clean inbox: nil -> an empty one; a Format 1 record -> its valid entries, one per MatchId (the
-- first kept); anything else (garbage, a newer Format) -> nil + why (never overwritten).
function RankedProfile.normalizeInbox(value: any, now: number): (Inbox?, string?)
⇥if value == nil then
⇥⇥return { Format = FORMAT, Entries = {}, UpdatedAt = now }, nil
⇥end
⇥if type(value) ~= "table" or not finite(value.Format) then
⇥⇥return nil, "not a ranked inbox"
⇥end
⇥if value.Format > FORMAT then
⇥⇥return nil, string.format("ranked inbox Format %s is newer than this server", tostring(value.Format))
⇥end
⇥local inbox: Inbox = { Format = FORMAT, Entries = {}, UpdatedAt = if finite(value.UpdatedAt) then value.UpdatedAt else now }
⇥local seen: { [string]: boolean } = {}
⇥if type(value.Entries) == "table" then
⇥⇥for _, entry in ipairs(value.Entries) do
⇥⇥⇥if RankedProfile.validEntry(entry) and not seen[entry.Summary.MatchId] then
⇥⇥⇥⇥seen[entry.Summary.MatchId] = true
⇥⇥⇥⇥table.insert(inbox.Entries, cleanEntry(entry))
⇥⇥⇥end
⇥⇥end
⇥end
⇥return inbox, nil
end

-- One inbox entry applied to the stored record (nil = never played ranked): reconciled, rolled into `seasonId`, then
-- RankedRecord.applyMatch at the entry's time (a lockout counts from the abandon). A MatchId already applied changes
-- nothing: applyMatch's check, kept.
function RankedProfile.applyEntry(old: any, entry: InboxEntry, seasonId: number): Record
⇥local record = RankedRecord.reconcile(old, seasonId, entry.At)
⇥local prepared = RankedRecord.prepare(record, seasonId, entry.At)
⇥local applied = RankedRecord.applyMatch(prepared, entry.Summary, entry.At)
⇥return applied
end

local function nowOf(access: Access): number
⇥local clock = access.Now
⇥return if clock ~= nil then clock() else os.time()
end

local function keyOf(access: Access, userId: number): string
⇥return access.InboxPrefix .. tostring(userId)
end

-- The user ids a write associates with the inbox key: its owner (none for Studio's test players).
local function userIdsOf(userId: number): { number }?
⇥return if userId > 0 then { userId } else nil
end

-- Runs `request` up to InboxAttempts times with doubling waits. Returns (true, result) or (false, the last error).
local function retry(access: Access, request: () -> any): (boolean, any)
⇥local sleep = access.Wait or function(seconds: number)
⇥⇥task.wait(seconds)
⇥end
⇥local lastError: any = nil
⇥for attempt = 1, RankedProfile.InboxAttempts do
⇥⇥local ok, result = pcall(request)
⇥⇥if ok then
⇥⇥⇥return true, result
⇥⇥end
⇥⇥lastError = result
⇥⇥if attempt < RankedProfile.InboxAttempts then
⇥⇥⇥sleep(RankedProfile.InboxRetryDelay * 2 ^ (attempt - 1))
⇥⇥end
⇥end
⇥return false, lastError
end

-- Puts `entry` in the ranked inbox of `userId` (one per MatchId). Yields. Returns (true, "Added" | "Present") or
-- (false, "Unreadable" | "Full" | "NoStore" | "Failed"); RankedService keeps a refused write and retries it.
function RankedProfile.addAsync(access: Access, userId: number, entry: InboxEntry): (boolean, string)
⇥if not RankedProfile.validEntry(entry) then
⇥⇥return false, "Unreadable"
⇥end
⇥local store = access.GetStore()
⇥if store == nil then
⇥⇥return false, "NoStore"
⇥end
⇥local clean = cleanEntry(entry)
⇥local outcome = "Failed"
⇥local ok = retry(access, function(): any
⇥⇥return store:UpdateAsync(keyOf(access, userId), function(current: any): any
⇥⇥⇥local now = nowOf(access)
⇥⇥⇥local inbox = RankedProfile.normalizeInbox(current, now)
⇥⇥⇥if inbox == nil then
⇥⇥⇥⇥outcome = "Unreadable" -- garbage or a newer Format: never overwritten
⇥⇥⇥⇥return nil
⇥⇥⇥end
⇥⇥⇥for _, existing in inbox.Entries do
⇥⇥⇥⇥if existing.Summary.MatchId == clean.Summary.MatchId then
⇥⇥⇥⇥⇥outcome = "Present"
⇥⇥⇥⇥⇥return nil
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #inbox.Entries >= RankedProfile.MaxInbox then
⇥⇥⇥⇥outcome = "Full"
⇥⇥⇥⇥return nil
⇥⇥⇥end
⇥⇥⇥table.insert(inbox.Entries, clean)
⇥⇥⇥inbox.UpdatedAt = now
⇥⇥⇥outcome = "Added"
⇥⇥⇥return inbox
⇥⇥end, userIdsOf(userId))
⇥end)
⇥if not ok then
⇥⇥return false, "Failed"
⇥end
⇥return outcome == "Added" or outcome == "Present", outcome
end

-- Applies the ranked inbox of `userId` to their loaded, saveable profile: each entry in its own DataService:Update
-- (applyEntry, oldest first), then one profile save, then the applied entries leave the inbox (a crash in between applies
-- them again harmlessly: the MatchId check). Yields. Returns how many entries were settled: 0 when there were none, the
-- profile is not loaded and saveable here, the store is not chosen yet or the save failed (the inbox keeps them).
function RankedProfile.claimAsync(access: Access, userId: number, seasonId: number): number
⇥local player = RankedProfile.loadedPlayer(access, userId)
⇥local store = access.GetStore()
⇥if player == nil or store == nil then
⇥⇥return 0
⇥end
⇥local key = keyOf(access, userId)
⇥local read, value = retry(access, function(): any
⇥⇥return store:GetAsync(key)
⇥end)
⇥local inbox = if read then RankedProfile.normalizeInbox(value, nowOf(access)) else nil
⇥if inbox == nil or #inbox.Entries == 0 then
⇥⇥return 0
⇥end
⇥local settled: { string } = {}
⇥for _, entry in inbox.Entries do
⇥⇥local applied = access.Data:Update(player, function(profile: any)
⇥⇥⇥profile.Ranked = RankedProfile.normalize(RankedProfile.applyEntry(profile.Ranked, entry, seasonId))
⇥⇥end)
⇥⇥if applied then
⇥⇥⇥table.insert(settled, entry.Summary.MatchId)
⇥⇥end
⇥end
⇥if #settled == 0 or not access.Data:SaveAsync(player) then
⇥⇥return 0 -- the inbox keeps them: applying them again changes nothing
⇥end
⇥retry(access, function(): any
⇥⇥return store:UpdateAsync(key, function(current: any): any
⇥⇥⇥local now = nowOf(access)
⇥⇥⇥local stored = RankedProfile.normalizeInbox(current, now)
⇥⇥⇥if stored == nil then
⇥⇥⇥⇥return nil
⇥⇥⇥end
⇥⇥⇥local kept: { InboxEntry } = {}
⇥⇥⇥for _, entry in stored.Entries do
⇥⇥⇥⇥if table.find(settled, entry.Summary.MatchId) == nil then
⇥⇥⇥⇥⇥table.insert(kept, entry)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #kept == #stored.Entries then
⇥⇥⇥⇥return nil -- already gone: nothing to write
⇥⇥⇥end
⇥⇥⇥return { Format = FORMAT, Entries = kept, UpdatedAt = now }
⇥⇥end, userIdsOf(userId))
⇥end)
⇥return #settled
end

return table.freeze(RankedProfile)
""")

# ---------------------------------------------------------------------------------------------------------------------
# New spec: Audit/Server/RankedProfile
# ---------------------------------------------------------------------------------------------------------------------
RANKED_PROFILE_SPEC = B(r"""
--!strict
-- Audit/Server (2026-11-13) decision 6, server_match#2 + shared#38 (the proper fix): the profile-backed ranked record.
-- Profile schema v15 (Migrations v14ToV15, a version-only bump) adds Ranked (RankedService/RankedRecord), absent until the
-- first ranked match: reconcile keeps it absent without a repair, normalises a stored record and drops garbage; validate
-- accepts it absent or as a record RankedRecord.reconcile keeps; the owner view never carries it. RankedService/
-- RankedProfile: the store choice (with today's RankedConfig, UseDataStores off, it is the in-memory sandbox and live
-- servers refuse ranked), the "Profile" RankedStore backend over a fake DataService (the loaded profile's Ranked through
-- Update; it fails, never nil, when the profile is not loaded or not saveable here) and the ranked inbox in the profile
-- store (one entry per MatchId; claimed once with RankedRecord.applyMatch, whose MatchId check is kept; saved before the
-- entries are removed).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) :: any
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) :: any
local Services = ServerScriptService.Server.Services
local DataConfig = require(Services.DataService.DataConfig) :: any
local Migrations = require(Services.DataService.Migrations) :: any
local MockDataStore = require(Services.DataService.MockDataStore) :: any
local ProfileSchema = require(Services.DataService.ProfileSchema) :: any
local QueueRules = require(Services.MatchmakingService.QueueRules) :: any
local RankedProfile = require(Services.RankedService.RankedProfile) :: any
local RankedStore = require(Services.RankedService.RankedStore) :: any
local RankedStoreNames = require(Services.RankedService.RankedStoreNames) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1790000000
local SEASON = 1
local ALICE: any = { Name = "Alice", UserId = 2001 } -- in this server
local BOB: any = { Name = "Bob", UserId = 3001 } -- on another server
local PLAYERS: { [number]: any } = { [2001] = ALICE }

local function deepCopy(value: any): any
⇥if type(value) ~= "table" then
⇥⇥return value
⇥end
⇥local copy = {}
⇥for key, child in value do
⇥⇥copy[key] = deepCopy(child)
⇥end
⇥return copy
end

local function quietLog(): any
⇥local noop = function() end
⇥return { Debug = noop, Info = noop, Warn = noop, Error = noop }
end

-- ResultResolver's summary of one rated match (an abandon is a loss flagged Abandon).
local function summary(matchId: string, abandon: boolean?): any
⇥return {
⇥⇥MatchId = matchId,
⇥⇥ModeId = "TurfWar",
⇥⇥Outcome = if abandon then "Loss" else "Win",
⇥⇥OwnMean = 1500,
⇥⇥OppMean = 1500,
⇥⇥OppRd = 200,
⇥⇥MarginFactor = 1,
⇥⇥GainFactor = 1,
⇥⇥LossFactor = 1,
⇥⇥Abandon = abandon == true,
⇥}
end

local function entry(matchId: string, abandon: boolean?): any
⇥return { At = NOW, Summary = summary(matchId, abandon) }
end

-- A stored record after one won match.
local function played(matchId: string): any
⇥return RankedProfile.normalize(RankedProfile.applyEntry(nil, entry(matchId, false), SEASON))
end

-- The transform RankedService writes one won match with (reconcile, prepare, applyMatch at NOW).
local function applying(matchId: string): (any) -> any
⇥return function(old: any): any
⇥⇥return RankedProfile.applyEntry(old, entry(matchId, false), SEASON)
⇥end
end

-- A DataService-shaped fake: loaded profiles in memory; every Update runs on a copy that is kept only when
-- ProfileSchema.validate accepts it (as DataService:Update does); RequestSave / SaveAsync counted (SaveOk = false: fails).
local function newData(): any
⇥local data: any = { Profiles = {}, Info = {}, Released = {}, SaveRequests = 0, Saves = 0, SaveOk = true }
⇥function data.Load(self: any, player: any, profile: any)
⇥⇥self.Profiles[player] = deepCopy(profile)
⇥⇥self.Info[player] = { ReadOnly = false, Temporary = false }
⇥end
⇥function data.IsLoaded(self: any, player: any): boolean
⇥⇥return self.Profiles[player] ~= nil
⇥end
⇥function data.GetProfileInfo(self: any, player: any): any
⇥⇥return self.Info[player]
⇥end
⇥function data.GetProfileData(self: any, player: any): any
⇥⇥return deepCopy(self.Profiles[player])
⇥end
⇥function data.Update(self: any, player: any, mutator: (any) -> ()): (boolean, string?)
⇥⇥local profile = self.Profiles[player]
⇥⇥if profile == nil then
⇥⇥⇥return false, "NotLoaded"
⇥⇥end
⇥⇥if self.Released[player] then
⇥⇥⇥return false, "Released"
⇥⇥end
⇥⇥local working = deepCopy(profile)
⇥⇥local ok, err = pcall(mutator, working)
⇥⇥if not ok then
⇥⇥⇥return false, "MutatorError: " .. tostring(err)
⇥⇥end
⇥⇥local valid, why = ProfileSchema.validate(working)
⇥⇥if not valid then
⇥⇥⇥return false, "Invalid: " .. tostring(why)
⇥⇥end
⇥⇥self.Profiles[player] = working
⇥⇥return true, nil
⇥end
⇥function data.RequestSave(self: any, _player: any)
⇥⇥self.SaveRequests += 1
⇥end
⇥function data.SaveAsync(self: any, _player: any): boolean
⇥⇥self.Saves += 1
⇥⇥return self.SaveOk
⇥end
⇥return data
end

-- What RankedService hands RankedProfile: this server's players, the (fake) DataService and the profile store.
local function newAccess(data: any, store: any?): any
⇥return {
⇥⇥GetPlayer = function(userId: number): any
⇥⇥⇥return PLAYERS[userId]
⇥⇥end,
⇥⇥Data = data,
⇥⇥GetStore = function(): any
⇥⇥⇥return store
⇥⇥end,
⇥⇥InboxPrefix = RankedStoreNames.ProfileInboxPrefix,
⇥⇥Wait = function() end,
⇥⇥Now = function(): number
⇥⇥⇥return NOW
⇥⇥end,
⇥}
end

-- The RankedStore RankedService builds for Kind "Profile".
local function profileStore(data: any): any
⇥return RankedStore.new({
⇥⇥Kind = "Profile",
⇥⇥Backend = RankedProfile.newBackend(newAccess(data, nil)),
⇥⇥KeyPrefix = "",
⇥⇥Attempts = 1,
⇥⇥Sleep = function() end,
⇥⇥Log = quietLog(),
⇥})
end

-- A phase 1 lobby on a live server (Audit/Server/RankedQueue's context): only the storage rule can refuse.
local function liveLobby(): any
⇥return {
⇥⇥IsMatchServer = false,
⇥⇥RotationRuns = false,
⇥⇥LauncherKind = "InServer",
⇥⇥IsStudio = false,
⇥⇥PortAvailable = true,
⇥⇥Catalog = {
⇥⇥⇥IsPlaylistAvailable = function(_playlist: any): (boolean, string?)
⇥⇥⇥⇥return true, nil
⇥⇥⇥end,
⇥⇥},
⇥}
end

return function(t: TestKit.Context)
⇥t.describe("profile-backed ranked record (decision 6)", function()
⇥⇥t.it("is profile schema v15: Ranked is a known field, absent on a new profile, never in the owner view", function()
⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(15)
⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(15)
⇥⇥⇥t.expect(table.find(ProfileSchema.knownFields(), "Ranked") ~= nil).toBe(true)
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥t.expect(profile.Ranked).toBeNil()
⇥⇥⇥profile.Ranked = played("ranked-only-match")
⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(true)
⇥⇥⇥local view = ProfileSchema.toView(profile, { Exists = {} }) :: any
⇥⇥⇥t.expect(view.Ranked).toBeNil()
⇥⇥⇥t.expect((string.find(HttpService:JSONEncode(view), "ranked-only-match", 1, true))).toBeNil()
⇥⇥end)

⇥⇥t.it("v14 -> v15 only moves the version; a stored v14 profile loads without a record and without repairs", function()
⇥⇥⇥local before = ProfileSchema.new(NOW)
⇥⇥⇥before.SchemaVersion = 14
⇥⇥⇥local data = Migrations.Steps[14](deepCopy(before), { Now = NOW })
⇥⇥⇥local expected = deepCopy(before)
⇥⇥⇥expected.SchemaVersion = 15
⇥⇥⇥t.expect(data).toEqual(expected)
⇥⇥⇥local loaded = ProfileSchema.load(before, NOW)
⇥⇥⇥t.expect(loaded.Error).toBeNil()
⇥⇥⇥t.expect(loaded.Migrated).toBe(true)
⇥⇥⇥t.expect(loaded.FromVersion).toBe(14)
⇥⇥⇥t.expect(loaded.Repairs).toEqual({})
⇥⇥⇥t.expect(loaded.Data.SchemaVersion).toBe(15)
⇥⇥⇥t.expect(loaded.Data.Ranked).toBeNil()
⇥⇥⇥t.expect((ProfileSchema.validate(loaded.Data))).toBe(true)
⇥⇥end)

⇥⇥t.it("reconcile keeps a stored record, normalises a broken one and drops garbage; validate is strict", function()
⇥⇥⇥local record = played("m-1")
⇥⇥⇥local profile = ProfileSchema.new(NOW)
⇥⇥⇥profile.Ranked = record
⇥⇥⇥local kept, keptRepairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(kept.Ranked).toEqual(record)
⇥⇥⇥t.expect(keptRepairs).toEqual({})
⇥⇥⇥local broken = deepCopy(record)
⇥⇥⇥broken.Extra = true
⇥⇥⇥broken.Rating.Rating = 99999
⇥⇥⇥broken.RecentMatchIds = { "m-1", 42 }
⇥⇥⇥profile.Ranked = broken
⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(false)
⇥⇥⇥local fixed, fixes = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(fixes).toEqual({ "Ranked" })
⇥⇥⇥t.expect(fixed.Ranked.Extra).toBeNil()
⇥⇥⇥t.expect(fixed.Ranked.Rating.Rating).toBe(RankedConfig.Rating.MaxRating)
⇥⇥⇥t.expect(fixed.Ranked.RecentMatchIds).toEqual({ "m-1" })
⇥⇥⇥t.expect((ProfileSchema.validate(fixed))).toBe(true)
⇥⇥⇥for _, garbage in { 42, "ranked", true } :: { any } do
⇥⇥⇥⇥profile.Ranked = garbage
⇥⇥⇥⇥t.expect((ProfileSchema.validate(profile))).toBe(false)
⇥⇥⇥⇥local dropped, dropRepairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥⇥t.expect(dropped.Ranked).toBeNil()
⇥⇥⇥⇥t.expect(dropRepairs).toEqual({ "Ranked" })
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("today's RankedConfig keeps the in-memory sandbox (ranked closed on live servers); the profile store needs both switches", function()
⇥⇥⇥t.expect(RankedConfig.Storage.UseDataStores).toBe(false)
⇥⇥⇥t.expect(RankedConfig.Storage.UseProfile).toBe(true)
⇥⇥⇥t.expect(RankedProfile.storeKind(RankedConfig.Storage, false)).toBe("Mock")
⇥⇥⇥t.expect(RankedProfile.storeKind(RankedConfig.Storage, true)).toBe("Mock")
⇥⇥⇥local open = { UseDataStores = true, UseProfile = true, StudioMode = "Mock" }
⇥⇥⇥t.expect(RankedProfile.storeKind(open, false)).toBe("Profile")
⇥⇥⇥t.expect(RankedProfile.storeKind(open, true)).toBe("Mock") -- Studio keeps its sandbox (StudioMode)
⇥⇥⇥t.expect(RankedProfile.storeKind({ UseDataStores = true, UseProfile = true, StudioMode = "DataStore" }, true)).toBe("Profile")
⇥⇥⇥t.expect(RankedProfile.storeKind({ UseDataStores = true, UseProfile = false, StudioMode = "Mock" }, false)).toBe("DataStore")
⇥⇥⇥local ranked = 0
⇥⇥⇥for _, playlist in QueueConfig.Playlists do
⇥⇥⇥⇥if playlist.Ranked == true and playlist.StudioOnly ~= true then
⇥⇥⇥⇥⇥ranked += 1
⇥⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, liveLobby())
⇥⇥⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥⇥⇥t.expect(reason).toBe("PlaylistUnavailable")
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(ranked >= 1).toBe(true)
⇥⇥⇥t.expect(RankedStoreNames.ProfileInboxPrefix).toBe("RankedInbox_")
⇥⇥⇥t.expect(string.sub(RankedStoreNames.ProfileInboxPrefix, 1, #DataConfig.KeyPrefix) ~= DataConfig.KeyPrefix).toBe(true)
⇥⇥end)

⇥⇥t.it("the Profile backend reads and writes the loaded profile through Update; it fails, never nil, when that profile is not loaded or not saveable here", function()
⇥⇥⇥local data = newData()
⇥⇥⇥data:Load(ALICE, ProfileSchema.new(NOW))
⇥⇥⇥local store = profileStore(data)
⇥⇥⇥local read, value = store:LoadAsync(ALICE.UserId)
⇥⇥⇥t.expect(read).toBe(true)
⇥⇥⇥t.expect(value).toBeNil() -- loaded, never played ranked
⇥⇥⇥local wrote, record = store:UpdateAsync(ALICE.UserId, applying("m-1"))
⇥⇥⇥t.expect(wrote).toBe(true)
⇥⇥⇥t.expect(record.RecentMatchIds).toEqual({ "m-1" })
⇥⇥⇥t.expect(data.Profiles[ALICE].Ranked).toEqual(record)
⇥⇥⇥t.expect(data.SaveRequests).toBe(1)
⇥⇥⇥record.Career.Matches = 99 -- callers never alias the profile
⇥⇥⇥t.expect(data.Profiles[ALICE].Ranked.Career.Matches).toBe(1)
⇥⇥⇥local again, same = store:UpdateAsync(ALICE.UserId, applying("m-1"))
⇥⇥⇥t.expect(again).toBe(true)
⇥⇥⇥t.expect(same.Career.Matches).toBe(1) -- the MatchId check: a match counts once
⇥⇥⇥local reread, stored = store:LoadAsync(ALICE.UserId)
⇥⇥⇥t.expect(reread).toBe(true)
⇥⇥⇥t.expect(stored.RecentMatchIds).toEqual({ "m-1" })
⇥⇥⇥local missing, why = store:LoadAsync(BOB.UserId) -- Bob is not in this server
⇥⇥⇥t.expect(missing).toBe(false)
⇥⇥⇥t.expect(tostring(why)).toContain("not loaded")
⇥⇥⇥t.expect((store:UpdateAsync(BOB.UserId, applying("m-2")))).toBe(false)
⇥⇥⇥data.Info[ALICE] = { ReadOnly = false, Temporary = true } -- a fallback profile: never saved
⇥⇥⇥t.expect((store:LoadAsync(ALICE.UserId))).toBe(false)
⇥⇥⇥t.expect((store:UpdateAsync(ALICE.UserId, applying("m-2")))).toBe(false)
⇥⇥⇥data.Info[ALICE] = { ReadOnly = false, Temporary = false }
⇥⇥⇥data.Released[ALICE] = true -- leaving: DataService:Update refuses
⇥⇥⇥local refused, reason = store:UpdateAsync(ALICE.UserId, applying("m-2"))
⇥⇥⇥t.expect(refused).toBe(false)
⇥⇥⇥t.expect(tostring(reason)).toContain("Released")
⇥⇥⇥t.expect(data.Profiles[ALICE].Ranked.RecentMatchIds).toEqual({ "m-1" })
⇥⇥end)

⇥⇥t.it("the ranked inbox keeps one entry per MatchId and never overwrites what it cannot read", function()
⇥⇥⇥local inbox = MockDataStore.new("RankedProfileSpec")
⇥⇥⇥local access = newAccess(newData(), inbox)
⇥⇥⇥local key = RankedStoreNames.ProfileInboxPrefix .. tostring(BOB.UserId)
⇥⇥⇥local added, outcome = RankedProfile.addAsync(access, BOB.UserId, entry("m-1", true))
⇥⇥⇥t.expect(added).toBe(true)
⇥⇥⇥t.expect(outcome).toBe("Added")
⇥⇥⇥local again, present = RankedProfile.addAsync(access, BOB.UserId, entry("m-1", true))
⇥⇥⇥t.expect(again).toBe(true)
⇥⇥⇥t.expect(present).toBe("Present")
⇥⇥⇥t.expect((RankedProfile.addAsync(access, BOB.UserId, entry("m-2", false)))).toBe(true)
⇥⇥⇥local stored = inbox:Peek(key)
⇥⇥⇥t.expect(stored.Format).toBe(RankedProfile.InboxFormat)
⇥⇥⇥t.expect(#stored.Entries).toBe(2)
⇥⇥⇥t.expect(stored.Entries[1]).toEqual(entry("m-1", true))
⇥⇥⇥t.expect(inbox:GetUserIds(key)).toEqual({ BOB.UserId })
⇥⇥⇥for index = 3, RankedProfile.MaxInbox do
⇥⇥⇥⇥RankedProfile.addAsync(access, BOB.UserId, entry("m-" .. index, true))
⇥⇥⇥end
⇥⇥⇥local full, fullWhy = RankedProfile.addAsync(access, BOB.UserId, entry("m-overflow", true))
⇥⇥⇥t.expect(full).toBe(false)
⇥⇥⇥t.expect(fullWhy).toBe("Full")
⇥⇥⇥local bad = entry("m-bad", true)
⇥⇥⇥bad.Summary.OwnMean = 0 / 0
⇥⇥⇥local refused, refusedWhy = RankedProfile.addAsync(access, BOB.UserId, bad)
⇥⇥⇥t.expect(refused).toBe(false)
⇥⇥⇥t.expect(refusedWhy).toBe("Unreadable")
⇥⇥⇥local newer = { Format = RankedProfile.InboxFormat + 1, Entries = {} }
⇥⇥⇥inbox:Seed(RankedStoreNames.ProfileInboxPrefix .. "77", newer)
⇥⇥⇥local kept, keptWhy = RankedProfile.addAsync(access, 77, entry("m-1", true))
⇥⇥⇥t.expect(kept).toBe(false)
⇥⇥⇥t.expect(keptWhy).toBe("Unreadable")
⇥⇥⇥t.expect(inbox:Peek(RankedStoreNames.ProfileInboxPrefix .. "77")).toEqual(newer)
⇥⇥⇥local clean = RankedProfile.normalizeInbox({ Format = 1, Entries = { entry("m-1", true), "x", entry("m-1", false), { At = NOW } }, UpdatedAt = NOW }, NOW)
⇥⇥⇥t.expect(clean.Entries).toEqual({ entry("m-1", true) })
⇥⇥⇥t.expect((RankedProfile.normalizeInbox("garbage", NOW))).toBeNil()
⇥⇥end)

⇥⇥t.it("a claim applies each waiting result once (applyMatch's MatchId check), saves the profile, then empties the inbox", function()
⇥⇥⇥local data = newData()
⇥⇥⇥local inbox = MockDataStore.new("RankedProfileClaim")
⇥⇥⇥local access = newAccess(data, inbox)
⇥⇥⇥local key = RankedStoreNames.ProfileInboxPrefix .. tostring(ALICE.UserId)
⇥⇥⇥-- Alice abandoned two ranked matches on a server that did not have her profile loaded
⇥⇥⇥RankedProfile.addAsync(access, ALICE.UserId, entry("m-1", true))
⇥⇥⇥RankedProfile.addAsync(access, ALICE.UserId, entry("m-2", true))
⇥⇥⇥t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0) -- her profile is not loaded here yet
⇥⇥⇥data:Load(ALICE, ProfileSchema.new(NOW))
⇥⇥⇥data.SaveOk = false
⇥⇥⇥t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0) -- applied, not saved: the inbox keeps them
⇥⇥⇥t.expect(#inbox:Peek(key).Entries).toBe(2)
⇥⇥⇥data.SaveOk = true
⇥⇥⇥t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(2)
⇥⇥⇥local ranked = data.Profiles[ALICE].Ranked
⇥⇥⇥t.expect(ranked.RecentMatchIds).toEqual({ "m-1", "m-2" })
⇥⇥⇥t.expect(ranked.Career.Matches).toBe(2) -- not 4: the second claim found both MatchIds applied
⇥⇥⇥t.expect(ranked.Career.Abandons).toBe(2)
⇥⇥⇥t.expect(ranked.Penalty.Total).toBe(2)
⇥⇥⇥t.expect(ranked.Penalty.Until > NOW).toBe(true) -- the lockout counts from the abandon
⇥⇥⇥t.expect(#inbox:Peek(key).Entries).toBe(0)
⇥⇥⇥t.expect(data.Saves).toBe(2)
⇥⇥⇥t.expect(RankedProfile.claimAsync(access, ALICE.UserId, SEASON)).toBe(0)
⇥⇥⇥t.expect(data.Saves).toBe(2)
⇥⇥⇥t.expect((ProfileSchema.validate(data.Profiles[ALICE]))).toBe(true)
⇥⇥end)
⇥end)
end
""")

NEW_MODULES = [
    (S + "RankedService", "RankedProfile", RANKED_PROFILE),
    (T + "Audit.Server", "RankedProfile.spec", RANKED_PROFILE_SPEC),
]
