#!/usr/bin/env python3
"""Draft R5A (round 4, "Added 13:5xZ": Remove Ranked; the user: "Remove Ranked").

One switch, RankedConfig.Enabled = false, that every server-side ranked surface obeys; the code stays (dormant):
  * QueueConfig: the ranked playlists' Queueable follows the switch at require time (RankedTurfWar, RankedTeamDeathmatch
    through rankedPlaylist(), and Studio's DevRanked), so QueueCore refuses a ranked search ("NotQueueable"), MatchFormer
    never forms one (so OpenMatches never lists one) and every list built from the shared config drops them.
  * QueueRules.availability: no ranked playlist anywhere while removed, Studio included ("PlaylistUnavailable";
    Context.RankedEnabled overrides the switch for specs). Placed after the F8 rule so the rotation answers stay first.
  * RankedService: dormant: Init opens no store and hooks nothing (no join filter, match / player / profile events), Start
    runs no loops, Stop returns at once; CanQueue / GetStatus answer RankedUnavailable, LoadRecordAsync nil, ResetSandbox
    says why. No RankedStatus / RankedLeaderboard is ever sent. Saved records are not touched (no migration).
  * Specs: Ranked.Structure + Social.Structure (Queueable follows the switch), Audit/Server/RankedQueue (RankedEnabled = true
    where it pins the storage rule), Ranked/Integration/RankedFlow (skips while removed), new Audit/Server/RemoveRanked.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5a_ranked.py
"""

NAME = "R5A"
R = "ReplicatedStorage.Shared.Config."
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
NOTE = "(audit 2026-11-13, round 4: Remove Ranked)"

JOBS = [
    (R + "RankedConfig", "after", [
        ("return Immutable.deepFreeze({\n⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).\n",
         "return Immutable.deepFreeze({\n"
         f"⇥-- {NOTE[:-1]}; the user: \"Remove Ranked\") false = ranked is removed for players, reversibly:\n"
         "⇥-- QueueConfig's ranked playlists are not queueable (read at require time), MatchmakingService/QueueRules offers none\n"
         "⇥-- (Studio included), RankedService opens no store and no session and sends no ranked message, and the menus hide every\n"
         "⇥-- ranked section (the client gates read this). Players' saved ranked records stay untouched (no migration, nothing\n"
         "⇥-- deleted). true = ranked as before (still closed on live servers while Storage.UseDataStores is off).\n"
         "⇥Enabled = false,\n"
         "⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).\n"),
    ]),
    (R + "QueueConfig", "after", [
        ("⇥TripTtl / RejoinWait (D9); Matchmaking.PartyDropInTogether (D10).\n]]\n",
         "⇥TripTtl / RejoinWait (D9); Matchmaking.PartyDropInTogether (D10).\n"
         f"⇥{NOTE} the ranked playlists (RankedTurfWar, RankedTeamDeathmatch, Studio's DevRanked) are\n"
         "⇥queueable only while RankedConfig.Enabled is on (false today: ranked is removed for players).\n]]\n"),
        ("local BotConfig = require(script.Parent.BotConfig)\n",
         "local BotConfig = require(script.Parent.BotConfig)\n"
         f"local RankedConfig = require(script.Parent.RankedConfig) -- {NOTE} RankedConfig.Enabled\n"),
        ("⇥⇥Kind = \"Ranked\",\n⇥⇥Queueable = true,\n⇥⇥ModeId = modeId,\n",
         f"⇥⇥Kind = \"Ranked\",\n⇥⇥Queueable = RankedConfig.Enabled ~= false, -- {NOTE}\n⇥⇥ModeId = modeId,\n"),
        ("⇥⇥Kind = \"Ranked\",\n⇥⇥Queueable = true,\n⇥⇥ModeId = \"TurfWar\",\n",
         f"⇥⇥Kind = \"Ranked\",\n⇥⇥Queueable = RankedConfig.Enabled ~= false, -- {NOTE}\n⇥⇥ModeId = \"TurfWar\",\n"),
    ]),
    (S + "MatchmakingService.QueueRules", "after", [
        ("⇥      switch for specs): \"PlaylistUnavailable\". Studio keeps ranked on its sandbox store, as before;\n",
         "⇥      switch for specs): \"PlaylistUnavailable\". Studio keeps ranked on its sandbox store, as before;\n"
         f"⇥    * {NOTE} no ranked playlist while ranked is removed (RankedConfig.Enabled\n"
         "⇥      false; Context.RankedEnabled overrides it for specs), Studio included: \"PlaylistUnavailable\";\n"),
        ("⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)\n",
         "⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)\n"
         f"⇥RankedEnabled: boolean?, -- {NOTE} ranked is on (default RankedConfig.Enabled ~= false)\n"),
        ("⇥⇥return false, if rotation then \"RotationRunning\" else \"PlaylistUnavailable\"\n⇥end\n",
         "⇥⇥return false, if rotation then \"RotationRunning\" else \"PlaylistUnavailable\"\n⇥end\n"
         f"⇥-- {NOTE} ranked is removed: no ranked playlist is offered anywhere, Studio included\n"
         "⇥local rankedOn = if context.RankedEnabled ~= nil then context.RankedEnabled else RankedConfig.Enabled ~= false\n"
         "⇥if playlist.Ranked == true and not rankedOn then\n"
         "⇥⇥return false, \"PlaylistUnavailable\"\n"
         "⇥end\n"),
    ]),
    (S + "RankedService", "after", [
        ("⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.\n]]\n",
         "⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.\n"
         f"⇥{NOTE[:-1]}; the user: \"Remove Ranked\") RankedConfig.Enabled = false: dormant. Init opens no\n"
         "⇥store (no sandbox, no DataStore, no profile reads) and hooks nothing (no queue join filter, no match, player or profile\n"
         "⇥events), Start runs no loops and Stop has nothing to do, so no ranked session, RankedStatus or RankedLeaderboard exists;\n"
         "⇥:CanQueue / :GetStatus answer RankedUnavailable, :LoadRecordAsync nil. Players' saved ranked records are not touched.\n]]\n"),
        ("local running = false\n",
         "local running = false\n"
         f"local enabled = RankedConfig.Enabled ~= false -- {NOTE} false: dormant (see the header)\n"),
        ("local function playerBlock(player: Player): string?\n⇥local userId = player.UserId\n",
         "local function playerBlock(player: Player): string?\n"
         "⇥if not enabled then\n"
         f"⇥⇥return REASONS.Unavailable -- {NOTE}\n"
         "⇥end\n"
         "⇥local userId = player.UserId\n"),
        ("function RankedService:Init()\n⇥store, sandbox = createStore()\n",
         "function RankedService:Init()\n"
         f"⇥-- {NOTE} removed: no store and no hooks (see the header)\n"
         "⇥if not enabled then\n"
         "⇥⇥log:Info(\"ranked is removed (RankedConfig.Enabled = false): no ranked store, queue, match or messages\")\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥store, sandbox = createStore()\n"),
        ("function RankedService:Start()\n⇥running = true\n",
         "function RankedService:Start()\n"
         "⇥if not enabled then\n"
         f"⇥⇥return -- {NOTE} dormant: no loops\n"
         "⇥end\n"
         "⇥running = true\n"),
        ("function RankedService:Stop()\n⇥running = false\n⇥local tracker = active\n",
         "function RankedService:Stop()\n"
         "⇥running = false\n"
         "⇥if not enabled then\n"
         f"⇥⇥return -- {NOTE} dormant: nothing ran, nothing to write\n"
         "⇥end\n"
         "⇥local tracker = active\n"),
        ("function RankedService:LoadRecordAsync(userId: number): Record?\n⇥local ok, data = getStore():LoadAsync(userId)\n",
         "function RankedService:LoadRecordAsync(userId: number): Record?\n"
         "⇥if store == nil then\n"
         f"⇥⇥return nil -- {NOTE} dormant: no store is opened\n"
         "⇥end\n"
         "⇥local ok, data = getStore():LoadAsync(userId)\n"),
        ("function RankedService:RunFormationPass(): number\n⇥processQueue()\n",
         "function RankedService:RunFormationPass(): number\n"
         "⇥if not enabled then\n"
         f"⇥⇥return 0 -- {NOTE}\n"
         "⇥end\n"
         "⇥processQueue()\n"),
        ("⇥assertStudio(\"ResetSandbox\")\n⇥if not sandbox then\n",
         "⇥assertStudio(\"ResetSandbox\")\n"
         "⇥if not enabled then\n"
         f"⇥⇥error(\"RankedService:ResetSandbox: ranked is removed (RankedConfig.Enabled = false)\", 2) -- {NOTE}\n"
         "⇥end\n"
         "⇥if not sandbox then\n"),
    ]),
    (T + "Ranked.Structure.spec", "r5/pulled", [
        ("⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(true)\n",
         f"⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(RankedConfig.Enabled ~= false) -- {NOTE} follows the switch\n"),
    ]),
    (T + "Social.Structure.spec", "r5/pulled", [
        ("local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)\n",
         "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)\n"
         f"local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- {NOTE}\n"),
        ("⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(true) -- dev playlists are for exercising the queue\n",
         "⇥⇥⇥⇥⇥-- dev playlists are for exercising the queue; " + NOTE + " DevRanked follows RankedConfig.Enabled\n"
         "⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(playlist.Ranked ~= true or RankedConfig.Enabled ~= false)\n"),
    ]),
    (T + "Audit.Server.RankedQueue.spec", "r5/pulled", [
        ("⇥⇥t.it(\"a live server never offers a ranked queue; with storage on it would\", function()\n",
         "⇥⇥t.it(\"a live server never offers a ranked queue; with storage on it would (while ranked is on)\", function()\n"),
        ("⇥⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, context())\n",
         f"⇥⇥⇥⇥⇥-- {NOTE} RankedEnabled = true: the storage rule alone (Audit/Server/RemoveRanked pins the rest)\n"
         "⇥⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, context({ RankedEnabled = true }))\n"),
        ("context({ RankedSaves = true })", "context({ RankedSaves = true, RankedEnabled = true })"),
        ("⇥⇥t.it(\"Studio keeps ranked on its sandbox store; other playlists are untouched\", function()\n"
         "⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.RankedTurfWar, context({ IsStudio = true })))).toBe(true)\n"
         "⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.DevRanked, context({ IsStudio = true })))).toBe(true)\n",
         "⇥⇥t.it(\"Studio keeps ranked on its sandbox store (while ranked is on); other playlists are untouched\", function()\n"
         "⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.RankedTurfWar, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)\n"
         "⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.DevRanked, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)\n"),
    ]),
    (T + "Ranked.Integration.RankedFlow.spec", "r5/pulled", [
        ("return function(t: TestKit.Context)\n⇥if\n⇥⇥not RunService:IsRunning()\n",
         "return function(t: TestKit.Context)\n"
         f"⇥-- {NOTE} no ranked queue while ranked is removed\n"
         "⇥if RankedConfig.Enabled == false then\n"
         "⇥⇥t.skip(\"Ranked integration (ranked is removed: RankedConfig.Enabled = false)\", function() end)\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥if\n⇥⇥not RunService:IsRunning()\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked"): with RankedConfig.Enabled = false ranked is
-- removed for players, reversibly. QueueConfig's ranked playlists are not queueable (they follow the switch at require
-- time), QueueRules offers no ranked playlist anywhere (Studio included), QueueCore refuses a ranked search, matchmaking
-- never forms one (so OpenMatches, which only serves what MatchFormer.Forms offers, never lists one), and the playlist
-- lists the menus build from the shared config hold no ranked entry. RankedService stays in the place, dormant: its Init
-- opens no store and hooks nothing, so it sends no RankedStatus / RankedLeaderboard (checked live in the lead's pass).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Services = ServerScriptService.Server.Services
local LocalQueuePool = require(Services.QueueService.LocalQueuePool)
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local QueueCore = require(Services.QueueService.QueueCore)
local QueueRules = require(Services.MatchmakingService.QueueRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)
local PlaylistModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.PlaylistModel)

local function rankedIds(): { string }
⇥local ids: { string } = {}
⇥for id, playlist in QueueConfig.Playlists do
⇥⇥if playlist.Ranked == true then
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥end
⇥table.sort(ids)
⇥return ids
end

-- A Studio lobby with no rotation and a catalog that offers everything: only the ranked rules can refuse.
local function context(changes: { [string]: any }?): QueueRules.Context
⇥local base: any = {
⇥⇥IsMatchServer = false,
⇥⇥RotationRuns = false,
⇥⇥LauncherKind = "InServer",
⇥⇥IsStudio = true,
⇥⇥PortAvailable = true,
⇥⇥Catalog = {
⇥⇥⇥IsPlaylistAvailable = function(_playlist: any): (boolean, string?)
⇥⇥⇥⇥return true, nil
⇥⇥⇥end,
⇥⇥},
⇥}
⇥for key, value in changes or {} do
⇥⇥base[key] = value
⇥end
⇥return base
end

-- The real QueueCore over the real playlists (solo players, a local pool).
local function queueCore(): (QueueCore.QueueCore, SocialFakes.PlayerDirectory)
⇥local players = SocialFakes.players()
⇥players.Add(1)
⇥local clock = SocialFakes.clock()
⇥local statuses = SocialFakes.recorder()
⇥local core = QueueCore.new({
⇥⇥Now = clock.Now,
⇥⇥FindPlayer = players.Find,
⇥⇥Publish = statuses.Publish,
⇥⇥Parties = {
⇥⇥⇥GetPartyIdOf = function(_userId: number): string?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥GetLeaderUserId = function(_partyId: string): number?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥GetMemberUserIds = function(_partyId: string): { number }?
⇥⇥⇥⇥return nil
⇥⇥⇥end,
⇥⇥⇥AreAllReady = function(_partyId: string): boolean
⇥⇥⇥⇥return true
⇥⇥⇥end,
⇥⇥},
⇥⇥Pool = LocalQueuePool.new(),
⇥⇥Settings = { MaxSearchTime = 100, StatusRefreshInterval = 5, EntryTtl = 1200 } :: any,
⇥⇥RequireReadyToQueue = true,
⇥⇥FoundHold = 3,
⇥⇥Report = statuses.Report,
⇥⇥Changed = function(_queueId: string) end,
⇥⇥Log = SocialFakes.silentLog(),
⇥})
⇥return core, players
end

return function(t: TestKit.Context)
⇥t.describe("Remove Ranked (RankedConfig.Enabled)", function()
⇥⇥t.it("the switch is off", function()
⇥⇥⇥t.expect(RankedConfig.Enabled).toBe(false)
⇥⇥end)

⇥⇥t.it("every ranked playlist follows it (not queueable); the other playlists are untouched", function()
⇥⇥⇥t.expect(rankedIds()).toEqual({ "DevRanked", "RankedTeamDeathmatch", "RankedTurfWar" })
⇥⇥⇥for _, id in rankedIds() do
⇥⇥⇥⇥t.expect(QueueConfig.Playlists[id].Queueable).toBe(false)
⇥⇥⇥end
⇥⇥⇥for _, id in { "QuickTurfWar", "QuickTeamDeathmatch", "QuickCaptureTheFlag", "QuickFreeForAll", "Duels1v1", "Duels4v4", "DevTurfWar", "DevSolo" } do
⇥⇥⇥⇥t.expect(QueueConfig.Playlists[id].Queueable).toBe(true)
⇥⇥⇥end
⇥⇥⇥t.expect(QueueConfig.Playlists.Custom.Queueable).toBe(false)
⇥⇥end)

⇥⇥t.it("a ranked search is refused, Studio's DevRanked included; a quick-play search still starts", function()
⇥⇥⇥local core, players = queueCore()
⇥⇥⇥local player = players.Find(1) :: Player
⇥⇥⇥for _, id in rankedIds() do
⇥⇥⇥⇥local ok, reason = core:Join(player, id)
⇥⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥⇥t.expect(reason).toBe("NotQueueable")
⇥⇥⇥end
⇥⇥⇥t.expect((core:Join(player, "QuickTurfWar"))).toBe(true)
⇥⇥end)

⇥⇥t.it("QueueRules offers no ranked playlist anywhere while ranked is removed; RankedEnabled = true gives the old answers", function()
⇥⇥⇥for _, id in rankedIds() do
⇥⇥⇥⇥local playlist = QueueConfig.Playlists[id]
⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, context())
⇥⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥⇥t.expect(reason).toBe("PlaylistUnavailable")
⇥⇥⇥⇥-- ranked on: Studio offers it on the sandbox store; a live server still refuses it (storage off / Studio-only)
⇥⇥⇥⇥t.expect((QueueRules.availability(playlist, context({ RankedEnabled = true })))).toBe(true)
⇥⇥⇥⇥ok, reason = QueueRules.availability(playlist, context({ RankedEnabled = true, IsStudio = false }))
⇥⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥⇥t.expect(reason).toBe("PlaylistUnavailable")
⇥⇥⇥end
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.QuickTurfWar, context()))).toBe(true)
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.DevTurfWar, context()))).toBe(true)
⇥⇥end)

⇥⇥t.it("matchmaking never forms a ranked match, so OpenMatches never lists one", function()
⇥⇥⇥for _, id in rankedIds() do
⇥⇥⇥⇥t.expect(MatchFormer.Forms(QueueConfig.Playlists[id], true)).toBe(false)
⇥⇥⇥⇥t.expect(MatchFormer.Forms(QueueConfig.Playlists[id], false)).toBe(false)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("the playlist lists built from the shared config hold no ranked entry, in Studio or live", function()
⇥⇥⇥for _, studio in { false, true } do
⇥⇥⇥⇥local listed = 0
⇥⇥⇥⇥for _, view in PlaylistModel.list(studio, nil) do
⇥⇥⇥⇥⇥listed += 1
⇥⇥⇥⇥⇥t.expect(QueueConfig.Playlists[view.Id].Ranked).never.toBe(true)
⇥⇥⇥⇥end
⇥⇥⇥⇥t.expect(listed > 0).toBe(true)
⇥⇥⇥⇥for _, id in rankedIds() do
⇥⇥⇥⇥⇥t.expect(PlaylistModel.get(id, studio)).toBeNil()
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "RemoveRanked.spec", SPEC),
]
