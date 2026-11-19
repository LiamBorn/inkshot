"""L2 (audit clean-up, Lows: server_meta#17, #18, #40; 2026-11-13, audit-server), checked by tools/check_draft.py.

#17 ProfileManager.SaveAsync (Saving), ItemExists._writeAsync (_writing) and ItemExists.RefreshAsync (_reading): the flag is set
    right before the request and the request runs in pcall, so the flag always clears; a throw (a budget read outside the
    request's own pcall, say) is a failed save / write / read. RefreshAsync is the same defect on the same file's other flag.
#18 DataService/Util: NON_RETRYABLE gains 107, 403, 509, 511-513 (Roblox's "Saving correctly" list); Util.retryDelay = the old
    backoff with an optional jitter (shortens each delay by a random part of up to DataConfig.RetryJitter = 0.5 of it, so
    never above the cap). ProfileManager._call and ItemExists._call use it with deps.Random; by default that source exists
    only when the caller did not inject Wait, so every spec on Data.Support's fake clock keeps its exact delays.
#40 QuestTracker._write and MissionsRules.prepare: a stored week / day newer than this server's is kept (only roll forward).
    The other half (auto-pay finished dailies at rollover) is a product choice: not done.
"""

NAME = "L2"
S = "ServerScriptService.Server.Services."
D = S + "DataService."
TAG = "(audit 2026-11-13, Lows: server_meta#"


def L(*lines: str) -> str:
    """Lines joined, each ending in a newline."""
    return "".join(line + "\n" for line in lines)


JOBS = [
    (D + "Util", "after", [
        (L('local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:" }'),
         L(f'-- {TAG}18) + 107, 403, 509 and 511-513: the rest of the codes Roblox\'s "Saving correctly"',
           "-- guidance lists as permanent (a retry only spends budget and time; 403 = Studio API access is off).",
           'local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:", "107:", "403:", "509:", "511:", "512:", "513:" }')),
        ("⇥return true\nend\n\nreturn Util",
         L("⇥return true",
           "end",
           "",
           f"-- {TAG}18) The wait after failed attempt `attempt` (1, 2, ...): baseDelay * 2^(attempt - 1),",
           "-- capped at maxDelay, then shortened by a random part of up to `jitter` of it (`random` returns [0, 1)), so servers that",
           "-- failed together (an outage) do not all retry at the same moments. Never above maxDelay (nor below 0); no jitter or no",
           "-- `random` = the exact delay. ProfileManager._call and ItemExists._call use it.",
           "function Util.retryDelay(baseDelay: number, maxDelay: number, attempt: number, jitter: number?, random: (() -> number)?): number",
           "⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)",
           "⇥if jitter ~= nil and jitter > 0 and random ~= nil then",
           "⇥⇥delay *= 1 - math.clamp(jitter * random(), 0, 1)",
           "⇥end",
           "⇥return delay",
           "end",
           "") + "return Util"),
    ]),
    (D + "DataConfig", "after", [
        (L("⇥RetryMaxDelay: number,", "⇥BudgetPollInterval: number,"),
         L("⇥RetryMaxDelay: number,",
           f"⇥RetryJitter: number?, -- {TAG}18) see the config below",
           "⇥BudgetPollInterval: number,")),
        (L("⇥RetryMaxDelay = 8,"),
         L("⇥RetryMaxDelay = 8,",
           f"⇥-- {TAG}18) jitter: each retry delay (ShutdownRetry's too) is shortened by a random part",
           "⇥-- of up to RetryJitter of it (0.5: 4 s becomes 2-4 s), so servers that failed together (an outage) do not all retry at",
           "⇥-- the same moments; never longer than without it. 0 = the exact delays. ProfileManager and ItemExists draw it from",
           "⇥-- deps.Random, by default only with the real wait (a caller with its own Wait, the specs' fake clock, gets exact delays).",
           "⇥RetryJitter = 0.5,")),
    ]),
    (D + "ProfileManager", "after", [
        (L("⇥Wait: ((seconds: number) -> ())?, -- yields (task.wait)"),
         L("⇥Wait: ((seconds: number) -> ())?, -- yields (task.wait)",
           f"⇥Random: (() -> number)?, -- {TAG}18) [0, 1), the retry jitter's source (default: see new)")),
        (L("⇥_wait: (number) -> (),", "⇥_spawn: (() -> ()) -> (),"),
         L("⇥_wait: (number) -> (),",
           f"⇥_random: (() -> number)?, -- {TAG}18) the retry jitter's source; nil = exact delays",
           "⇥_spawn: (() -> ()) -> (),")),
        (L("local isRetryable = Util.isRetryable"),
         L("local isRetryable = Util.isRetryable",
           "",
           f"-- {TAG}18) the retry jitter's default random source: [0, 1), unseeded (differs per server)",
           "local jitterRandom = Random.new()",
           "local function defaultRandom(): number",
           "⇥return jitterRandom:NextNumber()",
           "end")),
        (L("⇥⇥_wait = deps.Wait or function(seconds: number)", "⇥⇥⇥task.wait(seconds)", "⇥⇥end,"),
         L("⇥⇥_wait = deps.Wait or function(seconds: number)",
           "⇥⇥⇥task.wait(seconds)",
           "⇥⇥end,",
           f"⇥⇥-- {TAG}18) the retry jitter's source: deps.Random, else a per-server stream, but only",
           "⇥⇥-- with the real wait: a caller with its own Wait (the specs' fake clock) keeps exact delays unless it passes Random too",
           "⇥⇥_random = deps.Random or (if deps.Wait == nil then defaultRandom else nil),")),
        (L("⇥⇥⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)"),
         L(f"⇥⇥⇥-- {TAG}18) jittered (DataConfig.RetryJitter, self._random); never above maxDelay",
           "⇥⇥⇥local delay = Util.retryDelay(baseDelay, maxDelay, attempt, config.RetryJitter, self._random)")),
        (L('⇥local critical = reason ~= "Autosave"', "⇥profile.Saving = true"),
         L('⇥local critical = reason ~= "Autosave"')),
        (L('⇥local ok, err = self:_call(store, "Update", label, critical, function()'),
         L(f"⇥-- {TAG}17) Saving is set right before the request (nothing above yields) and the request",
           "⇥-- runs protected, so the flag always clears below: if anything in it threw (a budget read, say), every later save of",
           "⇥-- this profile would wait for it forever. A throw is a failed save.",
           "⇥profile.Saving = true",
           '⇥local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, label, critical, function()')),
        (L('⇥end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)',
           "⇥profile.Saving = false"),
         L('⇥end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)',
           "⇥profile.Saving = false",
           "⇥if not called then",
           f'⇥⇥err = "save crashed: " .. tostring(ok) -- {TAG}17) pcall\'s error',
           "⇥⇥ok = false",
           "⇥end")),
    ]),
    (D + "ItemExists", "after", [
        (L("⇥RetryMaxDelay: number,", "}"),
         L("⇥RetryMaxDelay: number,",
           f"⇥RetryJitter: number?, -- {TAG}18) DataConfig.RetryJitter (nil / 0 = exact delays)",
           "}")),
        (L("⇥Wait: ((seconds: number) -> ())?,", "⇥Spawn: ((fn: () -> ()) -> ())?,"),
         L("⇥Wait: ((seconds: number) -> ())?,",
           f"⇥Random: (() -> number)?, -- {TAG}18) [0, 1), the retry jitter's source (default: see new)",
           "⇥Spawn: ((fn: () -> ()) -> ())?,")),
        (L("⇥_wait: (number) -> (),", "⇥_spawn: (() -> ()) -> (),"),
         L("⇥_wait: (number) -> (),",
           f"⇥_random: (() -> number)?, -- {TAG}18) the retry jitter's source; nil = exact delays",
           "⇥_spawn: (() -> ()) -> (),")),
        (L("⇥merged.RetryMaxDelay = DataConfig.RetryMaxDelay"),
         L("⇥merged.RetryMaxDelay = DataConfig.RetryMaxDelay",
           f"⇥merged.RetryJitter = DataConfig.RetryJitter -- {TAG}18)")),
        (L("function ItemExists.new(deps: Deps): ItemExists"),
         L(f"-- {TAG}18) the retry jitter's default random source: [0, 1), unseeded (differs per server)",
           "local jitterRandom = Random.new()",
           "local function defaultRandom(): number",
           "⇥return jitterRandom:NextNumber()",
           "end",
           "",
           "function ItemExists.new(deps: Deps): ItemExists")),
        (L("⇥⇥_wait = given.Wait or function(seconds: number)", "⇥⇥⇥task.wait(seconds)", "⇥⇥end,"),
         L("⇥⇥_wait = given.Wait or function(seconds: number)",
           "⇥⇥⇥task.wait(seconds)",
           "⇥⇥end,",
           f"⇥⇥-- {TAG}18) as in ProfileManager: deps.Random, else a per-server stream, but only with",
           "⇥⇥-- the real wait (a caller with its own Wait keeps exact delays unless it passes Random too)",
           "⇥⇥_random = given.Random or (if given.Wait == nil then defaultRandom else nil),")),
        (L("⇥⇥⇥self._wait(math.min(config.RetryBaseDelay * 2 ^ (attempt - 1), config.RetryMaxDelay))"),
         L(f"⇥⇥⇥-- {TAG}18) jittered as in ProfileManager._call; never above RetryMaxDelay",
           "⇥⇥⇥self._wait(Util.retryDelay(config.RetryBaseDelay, config.RetryMaxDelay, attempt, config.RetryJitter, self._random))")),
        ("⇥self._writing = true\n⇥-- Closing: nothing new is reserved",
         "⇥-- Closing: nothing new is reserved"),
        (L('⇥local ok, err = self:_call(store, "Update", critical, function()'),
         L(f"⇥-- {TAG}17) _writing is set right before the request (nothing above yields, so the check",
           "⇥-- at the top still holds) and the request runs protected, so the flag always clears below: if anything in it threw (a",
           "⇥-- budget read, say), no later write of the key could start. A throw is a failed write (everything kept for the next one).",
           "⇥self._writing = true",
           '⇥local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, critical, function()')),
        (L("⇥end)", "⇥self._writing = false"),
         L("⇥end)",
           "⇥self._writing = false",
           "⇥if not called then",
           f'⇥⇥err = "crashed: " .. tostring(ok) -- {TAG}17) pcall\'s error',
           "⇥⇥ok = false",
           "⇥end")),
        (L("⇥self._reading = true",
           '⇥local ok, value = self:_call(store, "Get", false, function()',
           "⇥⇥return store:GetAsync(self._key)",
           "⇥end)",
           "⇥self._reading = false",
           "⇥self._lastReadAt = self._clock()",
           "⇥if not ok then"),
         L("⇥self._reading = true",
           f"⇥-- {TAG}17) protected like _writeAsync, so _reading always clears (Step starts no flush",
           "⇥-- or refresh while it is set); a throw is a failed read",
           '⇥local called, ok, value = pcall(self._call, self, store, "Get" :: RequestKind, false, function()',
           "⇥⇥return store:GetAsync(self._key)",
           "⇥end)",
           "⇥self._reading = false",
           "⇥self._lastReadAt = self._clock()",
           "⇥if not called then",
           '⇥⇥self:_logf("Warn", "item exists read failed: %s", tostring(ok))',
           "⇥⇥return false",
           "⇥end",
           "⇥if not ok then")),
    ]),
    (S + "QuestService.QuestTracker", "after", [
        (L('⇥Every write is ONE deps.Data.Update that first "prepares" the quests: a new week (Quests.Week ~= this week) draws'),
         L('⇥Every write is ONE deps.Data.Update that first "prepares" the quests: a new week (Quests.Week < this week; a newer',
           f"⇥stored week is kept: {TAG[1:]}40) draws")),
        (L("⇥⇥table.clear(done)",
           "⇥⇥self:_prepare(player, profile, week, done)",
           "⇥⇥if body ~= nil then",
           "⇥⇥⇥body(profile, done, week)",
           "⇥⇥end"),
         L("⇥⇥table.clear(done)",
           f"⇥⇥-- {TAG}40) only roll forward: a stored week newer than this server's (its clock a few",
           "⇥⇥-- seconds behind at the weekly reset, the player just came from a server that rolled over) is the current week: never",
           "⇥⇥-- redrawn as the old one, and the body works in it too",
           '⇥⇥local stored = if type(profile.Quests) == "table" then profile.Quests.Week else nil',
           '⇥⇥local current = if type(stored) == "number" and stored > week and stored <= week + 1 then stored else week -- at most one week ahead (skew)',
           "⇥⇥self:_prepare(player, profile, current, done)",
           "⇥⇥if body ~= nil then",
           "⇥⇥⇥body(profile, done, current)",
           "⇥⇥end")),
    ]),
    ("ReplicatedStorage.Shared.Missions.MissionsRules", "pull", [
        (L("⇥if missions.Day ~= today then",
           "⇥⇥local last = if whole(missions.Day) > 0 then templatesOf(missions.Daily) else {}"),
         L(f"⇥-- {TAG}40) only roll forward: a stored day newer than this server's today (its clock a",
           "⇥-- few seconds behind at 00:00 UTC, the player just came from a server that rolled over) is today: never redrawn as the",
           "⇥-- old day (the swaps and top-ups below use it too)",
           '⇥if type(missions.Day) == "number" and missions.Day > today and missions.Day <= today + 1 then -- at most one day ahead (skew)',
           "⇥⇥today = missions.Day",
           "⇥end",
           "⇥if missions.Day ~= today then",
           "⇥⇥local last = if whole(missions.Day) > 0 then templatesOf(missions.Daily) else {}")),
    ]),
]

LOWS_DATA_SPEC = """--!strict
-- Audit/Server (2026-11-13) Lows, DataService and the quest / mission periods (L2):
--   server_meta#17 a save (ProfileManager) or an exists write / read (ItemExists) whose request throws outside its own pcall
--     (a budget read) clears its in-flight flag and fails like any failed request; the next one goes through
--   server_meta#18 the never-retried DataStore codes are the full permanent list (101-107, 403, 509, 511-513); retry delays
--     get a random jitter (DataConfig.RetryJitter, deps.Random), never above the cap; exact without a random source
--   server_meta#40 a stored quest week / mission day newer than this server's (its clock a few seconds behind at the reset)
--     is kept, never redrawn as the old one; the next period still rolls over

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local DataConfig = require(Services.DataService.DataConfig) :: any
local ItemExists = require(Services.DataService.ItemExists) :: any
local MockDataStore = require(Services.DataService.MockDataStore)
local ProfileManager = require(Services.DataService.ProfileManager) :: any
local Util = require(Services.DataService.Util) :: any
local QuestTracker = require(Services.QuestService.QuestTracker)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local MissionsRules = require(ReplicatedStorage.Shared.Missions.MissionsRules)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC: quest week 2961 starts (as in Quests/QuestService.spec)
local WEEK = 2961
local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (as in Missions/MissionsRules.spec)
local DAY = 20761
local ALL = {
⇥Owned = { InkAK = true, InkPistol = true, InkGrenade = true },
⇥Modes = { TeamDeathmatch = true, CaptureTheFlag = true },
⇥JumpPads = true,
}

local function quiet() end
local QUIET_LOG = { Debug = quiet, Info = quiet, Warn = quiet, Error = quiet }

local STORE = {
⇥GetRequestBudget = function(_self: any, _kind: string): number
⇥⇥return 100
⇥end,
}

local function failing(): any
⇥error("503: busy (spec)")
end

-- A ProfileManager-shaped object for _call (as in DataSafety.spec): waits recorded, an optional random source.
local function caller(waits: { number }, random: (() -> number)?): any
⇥return setmetatable({
⇥⇥_config = DataConfig,
⇥⇥_log = QUIET_LOG,
⇥⇥_profiles = {},
⇥⇥_random = random,
⇥⇥_wait = function(seconds: number)
⇥⇥⇥table.insert(waits, seconds)
⇥⇥end,
⇥}, { __index = ProfileManager })
end

-- The first budget read of `store` throws (outside the request's own pcall), later ones report plenty.
local function throwOnce(store: any)
⇥local thrown = false
⇥store.GetRequestBudget = function(_self: any, _kind: string): number
⇥⇥if not thrown then
⇥⇥⇥thrown = true
⇥⇥⇥error("budget read failed (spec)")
⇥⇥end
⇥⇥return math.huge
⇥end
end

local function hasLine(lines: { string }, fragment: string): boolean
⇥for _, line in lines do
⇥⇥if string.find(line, fragment, 1, true) then
⇥⇥⇥return true
⇥⇥end
⇥end
⇥return false
end

local function fixed(value: number): () -> number
⇥return function(): number
⇥⇥return value
⇥end
end

local function slot(template: string, tier: string, target: number, progress: number, amount: number, weapon: string?): { [string]: any }
⇥local text = QuestDraw.render(template, tier, { Weapon = weapon })
⇥return {
⇥⇥Template = template,
⇥⇥Tier = tier,
⇥⇥Variant = { Weapon = weapon },
⇥⇥Text = text or template,
⇥⇥Target = target,
⇥⇥Progress = progress,
⇥⇥Reward = { Kind = "Coins", Amount = amount },
⇥⇥DoneAt = 0,
⇥⇥Paid = false,
⇥}
end

local function templates(slots: { any }): { string }
⇥local list: { string } = {}
⇥for _, entry in slots do
⇥⇥table.insert(list, entry.Template)
⇥end
⇥return list
end

local function questsOf(server: any, player: any): any
⇥return server.Manager:GetData(player).Quests
end

return function(t: TestKit.Context)
⇥t.describe("server_meta#17: the in-flight flags always clear", function()
⇥⇥t.it("a save whose budget read throws fails, clears Saving, and the next save goes through", function()
⇥⇥⇥local server = Support.harness()
⇥⇥⇥local player, profile = Support.load(server, 1701)
⇥⇥⇥Support.set(server, player, { Currency = 17 })
⇥⇥⇥throwOnce(server.Store)
⇥⇥⇥local ok, why = server.Manager:SaveAsync(profile, "Manual", false)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(why).toBe("Failed")
⇥⇥⇥t.expect(profile.Saving).toBe(false)
⇥⇥⇥t.expect(hasLine(server.Logs, "budget read failed (spec)")).toBe(true)
⇥⇥⇥t.expect((server.Manager:SaveAsync(profile, "Manual", false))).toBe(true)
⇥⇥⇥t.expect(server.Store:Peek("Player_1701").Profile.Currency).toBe(17)
⇥⇥end)

⇥⇥t.it("an exists write whose budget read throws keeps its copies, and the next write goes through", function()
⇥⇥⇥local store = MockDataStore.new("LowsData")
⇥⇥⇥local exists = Support.exists(store, Support.fakeClock())
⇥⇥⇥exists:Commit("InkAK", 2)
⇥⇥⇥throwOnce(store)
⇥⇥⇥t.expect(exists:FlushAsync(true)).toBe(false)
⇥⇥⇥t.expect(exists:HasPending()).toBe(true)
⇥⇥⇥t.expect(exists:GetCount("InkAK")).toBe(2)
⇥⇥⇥t.expect(exists:GetStats().Failures).toBe(1)
⇥⇥⇥t.expect(string.find(tostring(exists:GetStats().LastError), "budget read failed (spec)", 1, true) ~= nil).toBe(true)
⇥⇥⇥t.expect(exists:FlushAsync(true)).toBe(true)
⇥⇥⇥t.expect(exists:HasPending()).toBe(false)
⇥⇥⇥t.expect(store:Peek(DataConfig.GlobalKey).Items.InkAK.Exists).toBe(2)
⇥⇥end)

⇥⇥t.it("an exists read whose budget read throws fails and clears its flag: the next read goes through", function()
⇥⇥⇥local store = MockDataStore.new("LowsDataRead")
⇥⇥⇥local exists = Support.exists(store, Support.fakeClock())
⇥⇥⇥throwOnce(store)
⇥⇥⇥t.expect(exists:RefreshAsync()).toBe(false)
⇥⇥⇥t.expect(exists:RefreshAsync()).toBe(true)
⇥⇥⇥t.expect(exists:GetStats().Reads).toBe(1)
⇥⇥end)
⇥end)

⇥t.describe("server_meta#18: permanent error codes and retry jitter", function()
⇥⇥t.it("never retries the codes Roblox lists as permanent; still retries the others", function()
⇥⇥⇥for _, code in { 101, 102, 103, 104, 105, 106, 107, 403, 509, 511, 512, 513 } do
⇥⇥⇥⇥t.expect(Util.isRetryable(tostring(code) .. ": rejected")).toBe(false)
⇥⇥⇥end
⇥⇥⇥for _, code in { 301, 304, 500, 502, 503, 504, 505 } do
⇥⇥⇥⇥t.expect(Util.isRetryable(tostring(code) .. ": try again")).toBe(true)
⇥⇥⇥end
⇥⇥⇥local server = Support.harness()
⇥⇥⇥local _, profile = Support.load(server, 1801)
⇥⇥⇥table.clear(server.Clock.Waits)
⇥⇥⇥server.Store:FailNext(1, "403: Cannot write to DataStore from studio if API access is not enabled.")
⇥⇥⇥t.expect((server.Manager:SaveAsync(profile, "Manual", false))).toBe(false)
⇥⇥⇥t.expect(server.Clock.Waits).toEqual({}) -- failed at once, no retry
⇥⇥end)

⇥⇥t.it("Util.retryDelay: exact without jitter or a source; jittered within [1 - jitter, 1] of it, never above the cap", function()
⇥⇥⇥t.expect(DataConfig.RetryJitter).toBe(0.5)
⇥⇥⇥local exact: { number } = {}
⇥⇥⇥for attempt = 1, 5 do
⇥⇥⇥⇥table.insert(exact, Util.retryDelay(1, 8, attempt))
⇥⇥⇥end
⇥⇥⇥t.expect(exact).toEqual({ 1, 2, 4, 8, 8 })
⇥⇥⇥t.expect(Util.retryDelay(1, 8, 3, 0.5, nil)).toBe(4)
⇥⇥⇥t.expect(Util.retryDelay(1, 8, 3, 0, fixed(0.9))).toBe(4)
⇥⇥⇥t.expect(Util.retryDelay(1, 8, 3, 0.5, fixed(0.5))).toBe(3)
⇥⇥⇥for _, value in { 0, 0.25, 0.5, 0.999 } do
⇥⇥⇥⇥for attempt = 1, 6 do
⇥⇥⇥⇥⇥local plain = math.min(2 ^ (attempt - 1), 8)
⇥⇥⇥⇥⇥local delay = Util.retryDelay(1, 8, attempt, 0.5, fixed(value))
⇥⇥⇥⇥⇥t.expect(delay <= plain and delay >= plain * 0.5).toBe(true)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥for _, value in { 1, 7, -3 } do -- a source out of range still stays within [0, the cap]
⇥⇥⇥⇥local delay = Util.retryDelay(1, 8, 6, 0.5, fixed(value))
⇥⇥⇥⇥t.expect(delay >= 0 and delay <= 8).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("ProfileManager._call jitters with its source, not without one; the shutdown policy stays bounded", function()
⇥⇥⇥local waits: { number } = {}
⇥⇥⇥t.expect((caller(waits, fixed(0.5)):_call(STORE, "Update", "spec", true, failing))).toBe(false)
⇥⇥⇥t.expect(waits).toEqual({ 0.75, 1.5, 3, 6 }) -- 1, 2, 4, 8 less a quarter (RetryJitter 0.5 x 0.5)
⇥⇥⇥local plain: { number } = {}
⇥⇥⇥caller(plain, nil):_call(STORE, "Update", "spec", true, failing)
⇥⇥⇥t.expect(plain).toEqual({ 1, 2, 4, 8 })
⇥⇥⇥local policy = DataConfig.ShutdownRetry
⇥⇥⇥local shutdown: { number } = {}
⇥⇥⇥caller(shutdown, fixed(0.999)):_call(STORE, "Update", "spec", true, failing, policy)
⇥⇥⇥t.expect(#shutdown).toBe(policy.Attempts - 1)
⇥⇥⇥for _, seconds in shutdown do
⇥⇥⇥⇥t.expect(seconds <= policy.MaxDelay and seconds >= policy.MaxDelay * 0.5).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("ItemExists._call jitters the same way (RetryJitter from DataConfig)", function()
⇥⇥⇥local waits: { number } = {}
⇥⇥⇥local exists = ItemExists.new({
⇥⇥⇥⇥Store = STORE,
⇥⇥⇥⇥Wait = function(seconds: number)
⇥⇥⇥⇥⇥table.insert(waits, seconds)
⇥⇥⇥⇥end,
⇥⇥⇥⇥Random = fixed(0.5),
⇥⇥⇥})
⇥⇥⇥t.expect((exists:_call(STORE, "Update", true, failing))).toBe(false)
⇥⇥⇥t.expect(waits).toEqual({ 0.75, 1.5, 3, 6 })
⇥⇥end)

⇥⇥t.it("the default random source exists only with the real wait (fake-clock callers keep exact delays)", function()
⇥⇥⇥local function noWait(_seconds: number) end
⇥⇥⇥local source = fixed(0.5)
⇥⇥⇥t.expect(ProfileManager.new({ Wait = noWait })._random).toBeNil()
⇥⇥⇥t.expect(ProfileManager.new({ Wait = noWait, Random = source })._random).toBe(source)
⇥⇥⇥local default = ProfileManager.new({})._random
⇥⇥⇥t.expect(type(default)).toBe("function")
⇥⇥⇥local value = default()
⇥⇥⇥t.expect(value >= 0 and value < 1).toBe(true)
⇥⇥⇥t.expect(ItemExists.new({ Wait = noWait })._random).toBeNil()
⇥⇥⇥t.expect(type(ItemExists.new({})._random)).toBe("function")
⇥⇥end)
⇥end)

⇥t.describe("server_meta#40: the quest week and the mission day only roll forward", function()
⇥⇥t.it("a stored quest week newer than this server's is kept (no redraw); the next week still rolls over", function()
⇥⇥⇥local clock = Support.fakeClock(MONDAY + 7 * 86400 - 3) -- this server: 3 s before week WEEK + 1 starts
⇥⇥⇥local server = Support.harness({ Clock = clock })
⇥⇥⇥local config = table.clone(QuestConfig) :: any
⇥⇥⇥config.Enabled = true
⇥⇥⇥local weeks: { number } = {}
⇥⇥⇥local tracker = QuestTracker.new({
⇥⇥⇥⇥Data = Support.dataAdapter(server.Manager),
⇥⇥⇥⇥Now = clock.Now,
⇥⇥⇥⇥Rotation = function(): QuestTracker.Rotation
⇥⇥⇥⇥⇥return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
⇥⇥⇥⇥end,
⇥⇥⇥⇥OnCompleted = function(_player: any, _index: number, _slot: any, week: number)
⇥⇥⇥⇥⇥table.insert(weeks, week)
⇥⇥⇥⇥end,
⇥⇥⇥⇥Config = config,
⇥⇥⇥})
⇥⇥⇥local player = Support.load(server, 4040)
⇥⇥⇥-- a server whose clock is right already rolled this player over to week WEEK + 1 (some progress made there)
⇥⇥⇥Support.set(server, player, {
⇥⇥⇥⇥Quests = {
⇥⇥⇥⇥⇥Week = WEEK + 1,
⇥⇥⇥⇥⇥Slots = {
⇥⇥⇥⇥⇥⇥slot("Splats", "Easy", 15, 5, 250),
⇥⇥⇥⇥⇥⇥slot("SplatsWith", "Medium", 25, 0, 500, "InkPistol"),
⇥⇥⇥⇥⇥⇥slot("Turf", "Hard", 6000, 0, 1000),
⇥⇥⇥⇥⇥},
⇥⇥⇥⇥⇥LastWeek = {},
⇥⇥⇥⇥},
⇥⇥⇥})
⇥⇥⇥t.expect(tracker:Week()).toBe(WEEK)
⇥⇥⇥t.expect((tracker:Ensure(player))).toBe(true)
⇥⇥⇥local quests = questsOf(server, player)
⇥⇥⇥t.expect(quests.Week).toBe(WEEK + 1)
⇥⇥⇥t.expect(templates(quests.Slots)).toEqual({ "Splats", "SplatsWith", "Turf" })
⇥⇥⇥t.expect(quests.Slots[1].Progress).toBe(5)
⇥⇥⇥t.expect(quests.LastWeek).toEqual({})
⇥⇥⇥-- a write in that window works in the stored week: the completion is week WEEK + 1's
⇥⇥⇥t.expect((tracker:Complete(player, 1))).toBe(true)
⇥⇥⇥t.expect(weeks).toEqual({ WEEK + 1 })
⇥⇥⇥t.expect(questsOf(server, player).Week).toBe(WEEK + 1)
⇥⇥⇥-- the clock moving on still rolls the quests over
⇥⇥⇥clock.Time = MONDAY + 14 * 86400 + 5
⇥⇥⇥t.expect((tracker:Ensure(player))).toBe(true)
⇥⇥⇥quests = questsOf(server, player)
⇥⇥⇥t.expect(quests.Week).toBe(WEEK + 2)
⇥⇥⇥t.expect(quests.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
⇥⇥end)

⇥⇥t.it("a stored mission day newer than this server's is kept (no redraw); the next day still rolls over", function()
⇥⇥⇥local profile: any = {}
⇥⇥⇥t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86400 + 2, ALL)).toBe(true) -- drawn for DAY + 1 on time
⇥⇥⇥t.expect(profile.Missions.Day).toBe(DAY + 1)
⇥⇥⇥local drawn = templates(profile.Missions.Daily)
⇥⇥⇥profile.Missions.Daily[1].Progress = 1
⇥⇥⇥-- this server's clock is 3 s behind: still DAY by its clock
⇥⇥⇥t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86400 - 3, ALL)).toBe(false)
⇥⇥⇥t.expect(profile.Missions.Day).toBe(DAY + 1)
⇥⇥⇥t.expect(templates(profile.Missions.Daily)).toEqual(drawn)
⇥⇥⇥t.expect(profile.Missions.Daily[1].Progress).toBe(1)
⇥⇥⇥-- the next day still rolls over
⇥⇥⇥t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 2 * 86400 + 1, ALL)).toBe(true)
⇥⇥⇥t.expect(profile.Missions.Day).toBe(DAY + 2)
⇥⇥⇥t.expect(profile.Missions.LastDay).toEqual(drawn)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LowsData.spec", LOWS_DATA_SPEC),
]
