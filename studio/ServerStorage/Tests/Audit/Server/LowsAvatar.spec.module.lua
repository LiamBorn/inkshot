--!strict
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
	return {
		GetFriends = function(userId: number): { number }?
			calls.Value += 1
			local ids = lists[userId]
			return if ids ~= nil then table.clone(ids) else nil
		end,
		Random = Random.new(51),
		Wait = function() end,
		Clock = function(): number
			return clock.Value
		end,
		MaxPages = 2,
		PageWait = 0,
		Interval = 2,
		RetryAfter = 20,
		MaxAttempts = 3,
		CacheSeconds = 600,
		FailedRetryAfter = failedRetryAfter,
	}
end

local function sourceOf(): string?
	local ok, source = pcall(function()
		return (AvatarFolder :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("server_meta#51 FriendSource: friend lists and failed friends", function()
		t.it("drops the list of a human who left once it is older than CacheSeconds; a rejoin within it stays free", function()
			local clock: Counter = { Value = 0 }
			local calls: Counter = { Value = 0 }
			local source = FriendSource.new(sourceOptions({ [100] = { 201, 202 }, [101] = { 301 }, [102] = { 401 } }, calls, clock, nil))
			source:AddHuman(100)
			source:AddHuman(101)
			t.expect(source:Step()).toBe(true)
			t.expect(source:Step()).toBe(true)
			t.expect(source:GetStats().Held).toBe(2)
			-- 100 leaves and comes back within CacheSeconds: the list stays, no new request
			clock.Value = 100
			source:RemoveHuman(100)
			t.expect(source:GetStats().Held).toBe(2)
			source:AddHuman(100)
			t.expect(source:Step()).toBe(false)
			t.expect(calls.Value).toBe(2)
			-- 100 leaves for good; 102 joins at 650 and leaves: 100's list (650 s old) goes, 102's (new) and 101's (present) stay
			source:RemoveHuman(100)
			clock.Value = 650
			source:AddHuman(102)
			t.expect(source:Step()).toBe(true)
			source:RemoveHuman(102)
			t.expect(source:GetStats().Held).toBe(2)
			-- 101 leaves at 700 with a 700 s old list: it goes at once, and a rejoin asks again
			clock.Value = 700
			source:RemoveHuman(101)
			t.expect(source:GetStats().Held).toBe(1)
			source:AddHuman(101)
			t.expect(source:Step()).toBe(true)
			t.expect(calls.Value).toBe(4)
			t.expect(source:GetStats().Held).toBe(2)
		end)

		t.it("Fail: a friend whose avatar could not be fetched comes back after FailedRetryAfter, behind unworn friends", function()
			local clock: Counter = { Value = 0 }
			local calls: Counter = { Value = 0 }
			local source = FriendSource.new(sourceOptions({ [100] = { 201, 202, 203 }, [101] = { 204 } }, calls, clock, 120))
			source:AddHuman(100)
			source:Step()
			local failed = source:NextCandidate()
			t.expect(failed).never.toBeNil()
			source:Fail(failed :: number)
			t.expect(source:GetStats().Handed).toBe(0)
			-- the other two first; the failed one not before FailedRetryAfter
			local second = source:NextCandidate()
			local third = source:NextCandidate()
			t.expect(second).never.toBeNil()
			t.expect(third).never.toBeNil()
			t.expect(second == failed or third == failed).toBe(false)
			t.expect(source:NextCandidate()).toBeNil()
			clock.Value = 119
			t.expect(source:NextCandidate()).toBeNil()
			-- due again: a friend no bot was handed yet (a second human's) still comes first
			clock.Value = 120
			source:AddHuman(101)
			source:Step()
			t.expect(source:NextCandidate()).toBe(204)
			t.expect(source:NextCandidate()).toBe(failed)
			t.expect(source:NextCandidate()).toBeNil()
			-- Fail of a friend that is not handed out changes nothing
			source:Fail(999)
			t.expect(source:GetStats().Handed).toBe(4)
			t.expect(source:NextCandidate()).toBeNil()
		end)

		t.it("Fail without FailedRetryAfter waits RetryAfter", function()
			local clock: Counter = { Value = 0 }
			local calls: Counter = { Value = 0 }
			local source = FriendSource.new(sourceOptions({ [100] = { 201 } }, calls, clock, nil))
			source:AddHuman(100)
			source:Step()
			t.expect(source:NextCandidate()).toBe(201)
			source:Fail(201)
			t.expect(source:NextCandidate()).toBeNil()
			clock.Value = 19
			t.expect(source:NextCandidate()).toBeNil()
			clock.Value = 20
			t.expect(source:NextCandidate()).toBe(201)
		end)

		t.it("AvatarConfig.Friends.FailedRetryAfter is a positive wait", function()
			local retryAfter = AvatarConfig.Friends.FailedRetryAfter
			t.expect(type(retryAfter)).toBe("number")
			t.expect(retryAfter).toBeGreaterThan(0)
		end)
	end)

	t.describe("server_meta#52 a Missing answer expires (AssetVetting); build attempts wait", function()
		t.it("asks for an id again once its Missing answer is MissingSeconds old", function()
			local now = 0
			local missing = true
			local calls = 0
			local checker = AssetVetting.new({
				DenyIds = {},
				MaxPerMinute = 60,
				MaxPerLook = 16,
				Timeout = 1,
				LegacyOnly = true,
				MissingSeconds = 600,
				Lookup = function(_id: number): (number?, AssetVetting.Failure?)
					calls += 1
					if missing then
						return nil, "Missing"
					end
					return 1, nil -- an Image: a fine texture
				end,
				Clock = function(): number
					return now
				end,
			})
			local entries: { AssetVetting.Entry } = { { Id = 700, Slot = "Texture", Legacy = true } }
			local key = AssetVetting.key(700, "Texture")
			t.expect(checker:Check(entries, true)[key]).toBe(true)
			t.expect(calls).toBe(1)
			now = 599 -- still trusted: no new lookup
			t.expect(checker:Verdict(700, "Texture")).toBe(true)
			t.expect(checker:Check(entries, true)[key]).toBe(true)
			t.expect(calls).toBe(1)
			now = 600 -- expired: asked again, still missing, still dropped
			t.expect(checker:Check(entries, true)[key]).toBe(true)
			t.expect(calls).toBe(2)
			now = 1200 -- expired again; the asset answers now and is kept
			missing = false
			t.expect(checker:Verdict(700, "Texture")).toBeNil()
			t.expect(checker:Check(entries, true)[key]).toBeNil()
			t.expect(calls).toBe(3)
			t.expect(checker:Verdict(700, "Texture")).toBe(false)
			local stats = checker:GetStats()
			t.expect(stats.Missing).toBe(2)
			t.expect(stats.Lookups).toBe(3)
			t.expect(stats.Cached).toBe(1) -- one id, one cached answer
		end)

		t.it("keeps a Missing answer for the server's life without MissingSeconds (the old behaviour)", function()
			local now = 0
			local calls = 0
			local checker = AssetVetting.new({
				DenyIds = {},
				MaxPerMinute = 60,
				MaxPerLook = 16,
				Timeout = 1,
				LegacyOnly = true,
				Lookup = function(_id: number): (number?, AssetVetting.Failure?)
					calls += 1
					return nil, "Missing"
				end,
				Clock = function(): number
					return now
				end,
			})
			local entries: { AssetVetting.Entry } = { { Id = 700, Slot = "Texture", Legacy = true } }
			checker:Check(entries, true)
			now = 1000000
			t.expect(checker:Verdict(700, "Texture")).toBe(true)
			checker:Check(entries, true)
			t.expect(calls).toBe(1)
		end)

		t.it("AvatarConfig.AssetVetting.MissingSeconds is a positive time", function()
			local seconds = AvatarConfig.AssetVetting.MissingSeconds
			t.expect(type(seconds)).toBe("number")
			t.expect(seconds).toBeGreaterThan(0)
		end)

		t.it("AvatarConfig.BuildRetryWait is a short positive wait between two build attempts", function()
			local buildWait = AvatarConfig.BuildRetryWait
			t.expect(type(buildWait)).toBe("number")
			t.expect(buildWait).toBeGreaterThan(0)
			t.expect(buildWait).toBeLessThanOrEqual(5)
		end)
	end)

	t.describe("AvatarService (reads its Source)", function()
		local avatarSource = sourceOf()
		if avatarSource == nil then
			t.skip("reads Source: needs a plugin / command-bar context", function() end)
			return
		end
		local text: string = avatarSource

		t.it("server_meta#52 publish runs inside a pcall in work (an error cannot leak the build slot)", function()
			t.expect(string.find(text, "local published, problem = pcall(publish, job, result :: Model)", 1, true)).never.toBeNil()
		end)

		t.it("server_meta#52 a failed build waits AvatarConfig.BuildRetryWait before its next attempt", function()
			t.expect(string.find(text, "task.wait(AvatarConfig.BuildRetryWait)", 1, true)).never.toBeNil()
		end)

		t.it("server_meta#51 a leaving player's description goes; only players in the server are cached", function()
			t.expect(string.find(text, "descriptions[player.UserId] = nil", 1, true)).never.toBeNil()
			t.expect(string.find(text, "if Players:GetPlayerByUserId(userId) ~= nil then", 1, true)).never.toBeNil()
		end)

		t.it("server_meta#51 / #52 the friends' pool reports failed fetches; the new config values are passed on", function()
			t.expect(string.find(text, "source:Fail(userId)", 1, true)).never.toBeNil()
			t.expect(string.find(text, "FailedRetryAfter = FRIENDS.FailedRetryAfter", 1, true)).never.toBeNil()
			t.expect(string.find(text, "MissingSeconds = VETTING.MissingSeconds", 1, true)).never.toBeNil()
		end)
	end)
end
