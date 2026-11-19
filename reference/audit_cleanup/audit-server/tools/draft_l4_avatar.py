"""L4 (Lows: server_meta#51, server_meta#52; 2026-11-13, audit-server), checked by tools/check_draft.py.

server_meta#51
  * AvatarService: a player's cached HumanoidDescription goes when they leave (onPlayerRemoving), and a fetch is cached only
    while the player is in the server (a fetch that finishes after they left cannot bring the old look back for a rejoin).
  * FriendSource: when a human leaves, the friend lists of humans who are gone and older than CacheSeconds are dropped (a
    rejoin within CacheSeconds stays free, as before); their retry counters go too. GetStats().Held counts the lists held.
  * FriendSource:Fail(id) + AvatarService's friends' pool Fetch: a friend whose avatar could not be fetched is handed out
    again after AvatarConfig.Friends.FailedRetryAfter (120 s), behind the friends never handed out (before: never again).
server_meta#52
  * AvatarService.work: publish runs in its own pcall (an error there no longer skips the lane release = a leaked slot).
  * AvatarService.buildWithAttempts: AvatarConfig.BuildRetryWait (1 s) between two attempts of one build.
  * AssetVetting: a "Missing" answer (HTTP 400 / 404 / invalid) expires after AvatarConfig.AssetVetting.MissingSeconds
    (600 s); the id is then unknown again and looked up again. nil MissingSeconds = the old behaviour (server's life).
  * SKIPPED: counting staged / swap builds in the build lanes (see the report: priority inversion against the Chat 44 rule
    "never ahead of a registered bot's own build", and a missed decrement would wedge the bot lane).
New spec: ServerStorage.Tests.Audit.Server.LowsAvatar.spec (Edit mode: fakes, injected clocks; the AvatarService checks read
its Source and are skipped where Source is unreadable).
"""

NAME = "L4"
S = "ServerScriptService.Server.Services."
TAG51 = "(audit 2026-11-13, Lows: server_meta#51)"
TAG52 = "(audit 2026-11-13, Lows: server_meta#52)"

JOBS = [
    (S + "AvatarService", "after", [
        # #51: cache only while the player is here
        ("⇥⇥⇥local description = result :: HumanoidDescription\n⇥⇥⇥descriptions[userId] = description\n⇥⇥⇥return description\n",
         "⇥⇥⇥local description = result :: HumanoidDescription\n"
         f"⇥⇥⇥-- {TAG51} cached only while the player is in the server: their entry goes when they leave\n"
         "⇥⇥⇥-- (onPlayerRemoving), and a fetch that finishes after that must not bring the old look back for a rejoin\n"
         "⇥⇥⇥if Players:GetPlayerByUserId(userId) ~= nil then\n"
         "⇥⇥⇥⇥descriptions[userId] = description\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥return description\n"),
        # #52: a short backoff between two build attempts
        ('⇥⇥log:Warn("avatar template for combatant %d (%s) attempt %d failed: %s", job.Id, info.Source, attempt, tostring(why))\n'
         "⇥end\n⇥return nil\nend\n",
         '⇥⇥log:Warn("avatar template for combatant %d (%s) attempt %d failed: %s", job.Id, info.Source, attempt, tostring(why))\n'
         f"⇥⇥-- {TAG52} a short backoff before the next attempt (transient asset failures)\n"
         "⇥⇥if attempt < AvatarConfig.BuildAttempts and not stopping then\n"
         "⇥⇥⇥task.wait(AvatarConfig.BuildRetryWait)\n"
         "⇥⇥end\n"
         "⇥end\n⇥return nil\nend\n"),
        # #52: publish inside the protected block
        ("⇥elseif result ~= nil then\n⇥⇥publish(job, result :: Model)\n⇥end\n",
         "⇥elseif result ~= nil then\n"
         f"⇥⇥-- {TAG52} publish runs protected too: an error there must not skip the lane release below\n"
         "⇥⇥-- (a leaked build slot)\n"
         "⇥⇥local published, problem = pcall(publish, job, result :: Model)\n"
         "⇥⇥if not published then\n"
         '⇥⇥⇥log:Error("avatar template for combatant %d could not be published: %s", job.Id, tostring(problem))\n'
         "⇥⇥end\n"
         "⇥end\n"),
        # #51: the description cache entry goes when the player leaves
        ("local function onPlayerRemoving(player: Player)\n⇥local source = friendSource\n",
         "local function onPlayerRemoving(player: Player)\n"
         f"⇥descriptions[player.UserId] = nil -- {TAG51} a rejoin fetches their current avatar; memory stays bounded\n"
         "⇥local source = friendSource\n"),
        # #51: FriendSource's retry wait for failed friends
        ("⇥⇥CacheSeconds = FRIENDS.CacheSeconds,\n⇥})\n",
         "⇥⇥CacheSeconds = FRIENDS.CacheSeconds,\n"
         f"⇥⇥FailedRetryAfter = FRIENDS.FailedRetryAfter, -- {TAG51} a friend whose avatar failed is tried again\n"
         "⇥})\n"),
        # #52: a "Missing" answer expires
        ("⇥⇥⇥CheckContent = VETTING.CheckContent,\n⇥⇥})\n",
         "⇥⇥⇥CheckContent = VETTING.CheckContent,\n"
         f'⇥⇥⇥MissingSeconds = VETTING.MissingSeconds, -- {TAG52} a "Missing" answer expires\n'
         "⇥⇥})\n"),
        # #51: the friends' pool reports failed fetches to FriendSource
        ("⇥⇥NextId = function(): number?\n⇥⇥⇥return source:NextCandidate()\n⇥⇥end,\n",
         f"⇥⇥-- {TAG51} a friend whose avatar could not be fetched goes back to FriendSource (Fail):\n"
         "⇥⇥-- handed out again after Friends.FailedRetryAfter instead of never again on this server\n"
         "⇥⇥Fetch = function(userId: number): HumanoidDescription?\n"
         "⇥⇥⇥local description = AvatarPool.fetchFromRoblox(userId)\n"
         "⇥⇥⇥if description == nil then\n"
         "⇥⇥⇥⇥source:Fail(userId)\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥return description\n"
         "⇥⇥end,\n"
         "⇥⇥NextId = function(): number?\n⇥⇥⇥return source:NextCandidate()\n⇥⇥end,\n"),
    ]),
    (S + "AvatarService.FriendSource", "pull", [
        # header
        ("⇥  * IsEligible(id): still a friend of a present human and not in the server (AvatarPool asks it\n"
         "⇥    again when it hands a pooled look out).\n",
         "⇥  * IsEligible(id): still a friend of a present human and not in the server (AvatarPool asks it\n"
         "⇥    again when it hands a pooled look out).\n"
         f"⇥  * {TAG51} Fail(id): the friend's avatar could not be fetched; they are handed\n"
         "⇥    out again after FailedRetryAfter, behind the friends never handed out. When a human leaves, the lists of\n"
         "⇥    humans who are gone and older than CacheSeconds are dropped (GetStats().Held counts the lists held).\n"),
        # Options
        ("⇥CacheSeconds: number,\n}\n",
         "⇥CacheSeconds: number,\n"
         f"⇥FailedRetryAfter: number?, -- {TAG51} seconds before a friend Fail reported is handed out again (nil = RetryAfter)\n"
         "}\n"),
        # Stats
        ("⇥Handed: number, -- friends handed out and not released\n}\n",
         "⇥Handed: number, -- friends handed out and not released\n"
         f"⇥Held: number, -- {TAG51} friend lists in memory: present humans' and those of humans who left less than CacheSeconds ago\n"
         "}\n"),
        # Source type
        ("⇥Release: (self: Source, userId: number) -> (),\n",
         "⇥Release: (self: Source, userId: number) -> (),\n"
         f"⇥Fail: (self: Source, userId: number) -> (), -- {TAG51}\n"),
        # state
        ("⇥local releasedAt: { [number]: number } = {} -- (Chat 44) clock() of each friend's latest release\n",
         "⇥local releasedAt: { [number]: number } = {} -- (Chat 44) clock() of each friend's latest release\n"
         f"⇥-- {TAG51} friends whose avatar could not be fetched (Fail) -> clock() from which they may be\n"
         "⇥-- handed out again, and the earliest of those times (NextCandidate rebuilds the order then)\n"
         "⇥local failedUntil: { [number]: number } = {}\n"
         "⇥local retryDue: number? = nil\n"),
        # rebuild: failed friends wait
        ("⇥local function rebuild()\n⇥⇥dirty = false\n⇥⇥table.clear(order)\n",
         "⇥local function rebuild()\n⇥⇥dirty = false\n⇥⇥table.clear(order)\n"
         f"⇥⇥-- {TAG51} a failed friend stays out of the order until its failedUntil\n"
         "⇥⇥local now = clock()\n"
         "⇥⇥retryDue = nil\n"
         "⇥⇥for id, due in failedUntil do\n"
         "⇥⇥⇥if due <= now then\n"
         "⇥⇥⇥⇥failedUntil[id] = nil\n"
         "⇥⇥⇥elseif retryDue == nil or due < (retryDue :: number) then\n"
         "⇥⇥⇥⇥retryDue = due\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"),
        ("⇥⇥⇥⇥⇥if not seen[id] and not handed[id] and not humans[id] then\n",
         f"⇥⇥⇥⇥⇥if not seen[id] and not handed[id] and not humans[id] and failedUntil[id] == nil then -- {TAG51}\n"),
        # RemoveHuman: drop stale lists of humans who are gone
        ("⇥⇥local index = table.find(pending, userId)\n⇥⇥if index ~= nil then\n⇥⇥⇥table.remove(pending, index)\n⇥⇥end\n⇥end\n",
         "⇥⇥local index = table.find(pending, userId)\n⇥⇥if index ~= nil then\n⇥⇥⇥table.remove(pending, index)\n⇥⇥end\n"
         f"⇥⇥-- {TAG51} nothing of a human who left stays but a list younger than CacheSeconds (a rejoin\n"
         "⇥⇥-- within that time is still free): older lists of humans who are gone go, so memory stays bounded on long servers\n"
         "⇥⇥if type(userId) == \"number\" then\n"
         "⇥⇥⇥attempts[userId] = nil\n"
         "⇥⇥⇥retryAt[userId] = nil\n"
         "⇥⇥end\n"
         "⇥⇥local now = clock()\n"
         "⇥⇥for human, list in lists do\n"
         "⇥⇥⇥if not humans[human] and now - list.FetchedAt >= options.CacheSeconds then\n"
         "⇥⇥⇥⇥lists[human] = nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"),
        # NextCandidate: rebuild once a failed friend is due again
        ("⇥function source.NextCandidate(_self: Source): number?\n⇥⇥if dirty then\n",
         "⇥function source.NextCandidate(_self: Source): number?\n"
         f"⇥⇥if dirty or (retryDue ~= nil and clock() >= (retryDue :: number)) then -- {TAG51} a failed friend is due\n"),
        # Fail
        ("⇥function source.IsEligible(_self: Source, userId: number): boolean\n",
         f"⇥-- {TAG51} The friend handed out could not be fetched (missing, terminated or a failed\n"
         "⇥-- request): free again after FailedRetryAfter, then behind the friends never handed out (like a release).\n"
         "⇥function source.Fail(_self: Source, userId: number)\n"
         "⇥⇥if handed[userId] then\n"
         "⇥⇥⇥handed[userId] = nil\n"
         "⇥⇥⇥local now = clock()\n"
         "⇥⇥⇥releasedAt[userId] = now\n"
         "⇥⇥⇥failedUntil[userId] = now + (options.FailedRetryAfter or options.RetryAfter)\n"
         "⇥⇥⇥dirty = true\n"
         "⇥⇥end\n"
         "⇥end\n\n"
         "⇥function source.IsEligible(_self: Source, userId: number): boolean\n"),
        # GetStats: Held
        ("⇥⇥local handedCount = 0\n⇥⇥for _ in handed do\n⇥⇥⇥handedCount += 1\n⇥⇥end\n",
         "⇥⇥local handedCount = 0\n⇥⇥for _ in handed do\n⇥⇥⇥handedCount += 1\n⇥⇥end\n"
         f"⇥⇥local held = 0 -- {TAG51}\n"
         "⇥⇥for _ in lists do\n"
         "⇥⇥⇥held += 1\n"
         "⇥⇥end\n"),
        ("⇥⇥⇥Handed = handedCount,\n⇥⇥}\n",
         "⇥⇥⇥Handed = handedCount,\n⇥⇥⇥Held = held,\n⇥⇥}\n"),
    ]),
    (S + "AvatarService.AssetVetting", "after", [
        # header
        ("⇥  * Each id is looked up once per server (cached).\n",
         f'⇥  * Each id is looked up once per server (cached). {TAG52} A "Missing" answer is\n'
         "⇥    kept for MissingSeconds only, then the id is asked again (a 400 / invalid answer is not always final).\n"),
        # Options
        ("⇥Lookup: Lookup?,\n⇥Clock: (() -> number)?,\n}\n",
         "⇥Lookup: Lookup?,\n⇥Clock: (() -> number)?,\n"
         f'⇥MissingSeconds: number?, -- {TAG52} a "Missing" answer expires after this long (nil = never)\n'
         "}\n"),
        # state
        ("⇥local cache: { [number]: number | false } = {} -- id -> AssetTypeId, false = missing\n",
         "⇥local cache: { [number]: number | false } = {} -- id -> AssetTypeId, false = missing\n"
         f'⇥local missingAt: {{ [number]: number }} = {{}} -- {TAG52} id -> clock() of its "Missing" answer\n'),
        # Verdict: an expired "Missing" is unknown again
        ("⇥⇥elseif known == false then\n⇥⇥⇥return true\n⇥⇥end\n",
         "⇥⇥elseif known == false then\n"
         f'⇥⇥⇥-- {TAG52} a "Missing" answer (HTTP 400 / invalid included) expires after\n'
         "⇥⇥⇥-- MissingSeconds: the id is unknown again, so Check asks for it again\n"
         "⇥⇥⇥local expiry = options.MissingSeconds\n"
         "⇥⇥⇥if expiry ~= nil and clock() - (missingAt[id] or 0) >= expiry then\n"
         "⇥⇥⇥⇥cache[id] = nil\n"
         "⇥⇥⇥⇥missingAt[id] = nil\n"
         "⇥⇥⇥⇥stats.Cached -= 1\n"
         "⇥⇥⇥⇥return nil\n"
         "⇥⇥⇥end\n"
         "⇥⇥⇥return true\n"
         "⇥⇥end\n"),
        # Check: remember when "Missing" was answered
        ('⇥⇥⇥⇥elseif ok and failure == "Missing" then\n⇥⇥⇥⇥⇥cache[id] = false\n',
         '⇥⇥⇥⇥elseif ok and failure == "Missing" then\n⇥⇥⇥⇥⇥cache[id] = false\n'
         f"⇥⇥⇥⇥⇥missingAt[id] = clock() -- {TAG52} expires after MissingSeconds\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.AvatarConfig", "after", [
        ("⇥BuildAttempts = 2,\n",
         "⇥BuildAttempts = 2,\n"
         f"⇥BuildRetryWait = 1, -- {TAG52} seconds between two attempts of one build (a short backoff)\n"),
        ("⇥⇥CacheSeconds = 600, -- a human's friend list is reused for this long (rejoins)\n",
         "⇥⇥CacheSeconds = 600, -- a human's friend list is reused for this long (rejoins)\n"
         f"⇥⇥-- {TAG51} a friend whose avatar could not be fetched is handed out again after this\n"
         "⇥⇥-- long (behind the friends no bot wore yet); before, never again on that server\n"
         "⇥⇥FailedRetryAfter = 120,\n"),
        ("⇥⇥MaxPerLook = 16,\n⇥⇥Timeout = 2,\n",
         "⇥⇥MaxPerLook = 16,\n⇥⇥Timeout = 2,\n"
         f'⇥⇥-- {TAG52} a "Missing" answer (HTTP 400 / 404 / invalid) is trusted this long, then the\n'
         "⇥⇥-- id is looked up again when a look has it; before, for the server's whole life\n"
         "⇥⇥MissingSeconds = 600,\n"),
    ]),
]

LOWS_AVATAR_SPEC = """--!strict
-- Audit/Server (2026-11-13) Lows: avatars (audit-server draft L4).
--   server_meta#51 FriendSource: when a human leaves, the friend lists of humans who are gone and older than CacheSeconds
--       are dropped (a rejoin within CacheSeconds stays free); Fail(id) hands a friend whose avatar could not be fetched
--       out again after FailedRetryAfter, behind the friends never handed out (before: never again on that server).
--       AvatarService: a player's cached description goes when they leave, and only present players are cached; the
--       friends' pool reports failed fetches to FriendSource.Fail.
--   server_meta#52 AssetVetting: a "Missing" answer expires after MissingSeconds and the id is asked again. AvatarService:
--       publish runs inside a pcall (no leaked build slot); a failed build waits BuildRetryWait before its next attempt.
--   Not changed: prebuilt / swap builds still run beside the build lanes (a design pick, see the L4 report).
-- Deterministic: injected clocks, a fake friends API and fake lookups (no web calls). The AvatarService checks read its
-- Source (a plugin / command-bar context: the suite's Edit-mode runs) and are skipped elsewhere.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AvatarFolder = ServerScriptService.Server.Services.AvatarService
local AssetVetting = require(AvatarFolder.AssetVetting)
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local FriendSource = require(AvatarFolder.FriendSource)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Counter = { Value: number }

-- FriendSource options with a fake friends API (ids per human; nil = the request fails) and an injected clock.
local function sourceOptions(lists: { [number]: { number } }, calls: Counter, clock: Counter, failedRetryAfter: number?): FriendSource.Options
⇥return {
⇥⇥GetFriends = function(userId: number): { number }?
⇥⇥⇥calls.Value += 1
⇥⇥⇥local ids = lists[userId]
⇥⇥⇥return if ids ~= nil then table.clone(ids) else nil
⇥⇥end,
⇥⇥Random = Random.new(51),
⇥⇥Wait = function() end,
⇥⇥Clock = function(): number
⇥⇥⇥return clock.Value
⇥⇥end,
⇥⇥MaxPages = 2,
⇥⇥PageWait = 0,
⇥⇥Interval = 2,
⇥⇥RetryAfter = 20,
⇥⇥MaxAttempts = 3,
⇥⇥CacheSeconds = 600,
⇥⇥FailedRetryAfter = failedRetryAfter,
⇥}
end

local function sourceOf(): string?
⇥local ok, source = pcall(function()
⇥⇥return (AvatarFolder :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("server_meta#51 FriendSource: friend lists and failed friends", function()
⇥⇥t.it("drops the list of a human who left once it is older than CacheSeconds; a rejoin within it stays free", function()
⇥⇥⇥local clock: Counter = { Value = 0 }
⇥⇥⇥local calls: Counter = { Value = 0 }
⇥⇥⇥local source = FriendSource.new(sourceOptions({ [100] = { 201, 202 }, [101] = { 301 }, [102] = { 401 } }, calls, clock, nil))
⇥⇥⇥source:AddHuman(100)
⇥⇥⇥source:AddHuman(101)
⇥⇥⇥t.expect(source:Step()).toBe(true)
⇥⇥⇥t.expect(source:Step()).toBe(true)
⇥⇥⇥t.expect(source:GetStats().Held).toBe(2)
⇥⇥⇥-- 100 leaves and comes back within CacheSeconds: the list stays, no new request
⇥⇥⇥clock.Value = 100
⇥⇥⇥source:RemoveHuman(100)
⇥⇥⇥t.expect(source:GetStats().Held).toBe(2)
⇥⇥⇥source:AddHuman(100)
⇥⇥⇥t.expect(source:Step()).toBe(false)
⇥⇥⇥t.expect(calls.Value).toBe(2)
⇥⇥⇥-- 100 leaves for good; 102 joins at 650 and leaves: 100's list (650 s old) goes, 102's (new) and 101's (present) stay
⇥⇥⇥source:RemoveHuman(100)
⇥⇥⇥clock.Value = 650
⇥⇥⇥source:AddHuman(102)
⇥⇥⇥t.expect(source:Step()).toBe(true)
⇥⇥⇥source:RemoveHuman(102)
⇥⇥⇥t.expect(source:GetStats().Held).toBe(2)
⇥⇥⇥-- 101 leaves at 700 with a 700 s old list: it goes at once, and a rejoin asks again
⇥⇥⇥clock.Value = 700
⇥⇥⇥source:RemoveHuman(101)
⇥⇥⇥t.expect(source:GetStats().Held).toBe(1)
⇥⇥⇥source:AddHuman(101)
⇥⇥⇥t.expect(source:Step()).toBe(true)
⇥⇥⇥t.expect(calls.Value).toBe(4)
⇥⇥⇥t.expect(source:GetStats().Held).toBe(2)
⇥⇥end)

⇥⇥t.it("Fail: a friend whose avatar could not be fetched comes back after FailedRetryAfter, behind unworn friends", function()
⇥⇥⇥local clock: Counter = { Value = 0 }
⇥⇥⇥local calls: Counter = { Value = 0 }
⇥⇥⇥local source = FriendSource.new(sourceOptions({ [100] = { 201, 202, 203 }, [101] = { 204 } }, calls, clock, 120))
⇥⇥⇥source:AddHuman(100)
⇥⇥⇥source:Step()
⇥⇥⇥local failed = source:NextCandidate()
⇥⇥⇥t.expect(failed).never.toBeNil()
⇥⇥⇥source:Fail(failed :: number)
⇥⇥⇥t.expect(source:GetStats().Handed).toBe(0)
⇥⇥⇥-- the other two first; the failed one not before FailedRetryAfter
⇥⇥⇥local second = source:NextCandidate()
⇥⇥⇥local third = source:NextCandidate()
⇥⇥⇥t.expect(second).never.toBeNil()
⇥⇥⇥t.expect(third).never.toBeNil()
⇥⇥⇥t.expect(second == failed or third == failed).toBe(false)
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥⇥clock.Value = 119
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥⇥-- due again: a friend no bot was handed yet (a second human's) still comes first
⇥⇥⇥clock.Value = 120
⇥⇥⇥source:AddHuman(101)
⇥⇥⇥source:Step()
⇥⇥⇥t.expect(source:NextCandidate()).toBe(204)
⇥⇥⇥t.expect(source:NextCandidate()).toBe(failed)
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥⇥-- Fail of a friend that is not handed out changes nothing
⇥⇥⇥source:Fail(999)
⇥⇥⇥t.expect(source:GetStats().Handed).toBe(4)
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥end)

⇥⇥t.it("Fail without FailedRetryAfter waits RetryAfter", function()
⇥⇥⇥local clock: Counter = { Value = 0 }
⇥⇥⇥local calls: Counter = { Value = 0 }
⇥⇥⇥local source = FriendSource.new(sourceOptions({ [100] = { 201 } }, calls, clock, nil))
⇥⇥⇥source:AddHuman(100)
⇥⇥⇥source:Step()
⇥⇥⇥t.expect(source:NextCandidate()).toBe(201)
⇥⇥⇥source:Fail(201)
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥⇥clock.Value = 19
⇥⇥⇥t.expect(source:NextCandidate()).toBeNil()
⇥⇥⇥clock.Value = 20
⇥⇥⇥t.expect(source:NextCandidate()).toBe(201)
⇥⇥end)

⇥⇥t.it("AvatarConfig.Friends.FailedRetryAfter is a positive wait", function()
⇥⇥⇥local retryAfter = AvatarConfig.Friends.FailedRetryAfter
⇥⇥⇥t.expect(type(retryAfter)).toBe("number")
⇥⇥⇥t.expect(retryAfter).toBeGreaterThan(0)
⇥⇥end)
⇥end)

⇥t.describe("server_meta#52 a Missing answer expires (AssetVetting); build attempts wait", function()
⇥⇥t.it("asks for an id again once its Missing answer is MissingSeconds old", function()
⇥⇥⇥local now = 0
⇥⇥⇥local missing = true
⇥⇥⇥local calls = 0
⇥⇥⇥local checker = AssetVetting.new({
⇥⇥⇥⇥DenyIds = {},
⇥⇥⇥⇥MaxPerMinute = 60,
⇥⇥⇥⇥MaxPerLook = 16,
⇥⇥⇥⇥Timeout = 1,
⇥⇥⇥⇥LegacyOnly = true,
⇥⇥⇥⇥MissingSeconds = 600,
⇥⇥⇥⇥Lookup = function(_id: number): (number?, AssetVetting.Failure?)
⇥⇥⇥⇥⇥calls += 1
⇥⇥⇥⇥⇥if missing then
⇥⇥⇥⇥⇥⇥return nil, "Missing"
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥return 1, nil -- an Image: a fine texture
⇥⇥⇥⇥end,
⇥⇥⇥⇥Clock = function(): number
⇥⇥⇥⇥⇥return now
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥local entries: { AssetVetting.Entry } = { { Id = 700, Slot = "Texture", Legacy = true } }
⇥⇥⇥local key = AssetVetting.key(700, "Texture")
⇥⇥⇥t.expect(checker:Check(entries, true)[key]).toBe(true)
⇥⇥⇥t.expect(calls).toBe(1)
⇥⇥⇥now = 599 -- still trusted: no new lookup
⇥⇥⇥t.expect(checker:Verdict(700, "Texture")).toBe(true)
⇥⇥⇥t.expect(checker:Check(entries, true)[key]).toBe(true)
⇥⇥⇥t.expect(calls).toBe(1)
⇥⇥⇥now = 600 -- expired: asked again, still missing, still dropped
⇥⇥⇥t.expect(checker:Check(entries, true)[key]).toBe(true)
⇥⇥⇥t.expect(calls).toBe(2)
⇥⇥⇥now = 1200 -- expired again; the asset answers now and is kept
⇥⇥⇥missing = false
⇥⇥⇥t.expect(checker:Verdict(700, "Texture")).toBeNil()
⇥⇥⇥t.expect(checker:Check(entries, true)[key]).toBeNil()
⇥⇥⇥t.expect(calls).toBe(3)
⇥⇥⇥t.expect(checker:Verdict(700, "Texture")).toBe(false)
⇥⇥⇥local stats = checker:GetStats()
⇥⇥⇥t.expect(stats.Missing).toBe(2)
⇥⇥⇥t.expect(stats.Lookups).toBe(3)
⇥⇥⇥t.expect(stats.Cached).toBe(1) -- one id, one cached answer
⇥⇥end)

⇥⇥t.it("keeps a Missing answer for the server's life without MissingSeconds (the old behaviour)", function()
⇥⇥⇥local now = 0
⇥⇥⇥local calls = 0
⇥⇥⇥local checker = AssetVetting.new({
⇥⇥⇥⇥DenyIds = {},
⇥⇥⇥⇥MaxPerMinute = 60,
⇥⇥⇥⇥MaxPerLook = 16,
⇥⇥⇥⇥Timeout = 1,
⇥⇥⇥⇥LegacyOnly = true,
⇥⇥⇥⇥Lookup = function(_id: number): (number?, AssetVetting.Failure?)
⇥⇥⇥⇥⇥calls += 1
⇥⇥⇥⇥⇥return nil, "Missing"
⇥⇥⇥⇥end,
⇥⇥⇥⇥Clock = function(): number
⇥⇥⇥⇥⇥return now
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥local entries: { AssetVetting.Entry } = { { Id = 700, Slot = "Texture", Legacy = true } }
⇥⇥⇥checker:Check(entries, true)
⇥⇥⇥now = 1000000
⇥⇥⇥t.expect(checker:Verdict(700, "Texture")).toBe(true)
⇥⇥⇥checker:Check(entries, true)
⇥⇥⇥t.expect(calls).toBe(1)
⇥⇥end)

⇥⇥t.it("AvatarConfig.AssetVetting.MissingSeconds is a positive time", function()
⇥⇥⇥local seconds = AvatarConfig.AssetVetting.MissingSeconds
⇥⇥⇥t.expect(type(seconds)).toBe("number")
⇥⇥⇥t.expect(seconds).toBeGreaterThan(0)
⇥⇥end)

⇥⇥t.it("AvatarConfig.BuildRetryWait is a short positive wait between two build attempts", function()
⇥⇥⇥local buildWait = AvatarConfig.BuildRetryWait
⇥⇥⇥t.expect(type(buildWait)).toBe("number")
⇥⇥⇥t.expect(buildWait).toBeGreaterThan(0)
⇥⇥⇥t.expect(buildWait).toBeLessThanOrEqual(5)
⇥⇥end)
⇥end)

⇥t.describe("AvatarService (reads its Source)", function()
⇥⇥local avatarSource = sourceOf()
⇥⇥if avatarSource == nil then
⇥⇥⇥t.skip("reads Source: needs a plugin / command-bar context", function() end)
⇥⇥⇥return
⇥⇥end
⇥⇥local text: string = avatarSource

⇥⇥t.it("server_meta#52 publish runs inside a pcall in work (an error cannot leak the build slot)", function()
⇥⇥⇥t.expect(string.find(text, "local published, problem = pcall(publish, job, result :: Model)", 1, true)).never.toBeNil()
⇥⇥end)

⇥⇥t.it("server_meta#52 a failed build waits AvatarConfig.BuildRetryWait before its next attempt", function()
⇥⇥⇥t.expect(string.find(text, "task.wait(AvatarConfig.BuildRetryWait)", 1, true)).never.toBeNil()
⇥⇥end)

⇥⇥t.it("server_meta#51 a leaving player's description goes; only players in the server are cached", function()
⇥⇥⇥t.expect(string.find(text, "descriptions[player.UserId] = nil", 1, true)).never.toBeNil()
⇥⇥⇥t.expect(string.find(text, "if Players:GetPlayerByUserId(userId) ~= nil then", 1, true)).never.toBeNil()
⇥⇥end)

⇥⇥t.it("server_meta#51 / #52 the friends' pool reports failed fetches; the new config values are passed on", function()
⇥⇥⇥t.expect(string.find(text, "source:Fail(userId)", 1, true)).never.toBeNil()
⇥⇥⇥t.expect(string.find(text, "FailedRetryAfter = FRIENDS.FailedRetryAfter", 1, true)).never.toBeNil()
⇥⇥⇥t.expect(string.find(text, "MissingSeconds = VETTING.MissingSeconds", 1, true)).never.toBeNil()
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "LowsAvatar.spec", LOWS_AVATAR_SPEC),
]
