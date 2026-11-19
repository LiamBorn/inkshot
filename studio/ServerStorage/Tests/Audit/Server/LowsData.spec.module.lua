--!strict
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
local MissionsRules = require(ServerScriptService.Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC: quest week 2961 starts (as in Quests/QuestService.spec)
local WEEK = 2961
local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC (as in Missions/MissionsRules.spec)
local DAY = 20761
local ALL = {
	Owned = { InkAK = true, InkPistol = true, InkGrenade = true },
	Modes = { TeamDeathmatch = true, CaptureTheFlag = true },
	JumpPads = true,
}

local function quiet() end
local QUIET_LOG = { Debug = quiet, Info = quiet, Warn = quiet, Error = quiet }

local STORE = {
	GetRequestBudget = function(_self: any, _kind: string): number
		return 100
	end,
}

local function failing(): any
	error("503: busy (spec)")
end

-- A ProfileManager-shaped object for _call (as in DataSafety.spec): waits recorded, an optional random source.
local function caller(waits: { number }, random: (() -> number)?): any
	return setmetatable({
		_config = DataConfig,
		_log = QUIET_LOG,
		_profiles = {},
		_random = random,
		_wait = function(seconds: number)
			table.insert(waits, seconds)
		end,
	}, { __index = ProfileManager })
end

-- The first budget read of `store` throws (outside the request's own pcall), later ones report plenty.
local function throwOnce(store: any)
	local thrown = false
	store.GetRequestBudget = function(_self: any, _kind: string): number
		if not thrown then
			thrown = true
			error("budget read failed (spec)")
		end
		return math.huge
	end
end

local function hasLine(lines: { string }, fragment: string): boolean
	for _, line in lines do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

local function fixed(value: number): () -> number
	return function(): number
		return value
	end
end

local function slot(template: string, tier: string, target: number, progress: number, amount: number, weapon: string?): { [string]: any }
	local text = QuestDraw.render(template, tier, { Weapon = weapon })
	return {
		Template = template,
		Tier = tier,
		Variant = { Weapon = weapon },
		Text = text or template,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = amount },
		DoneAt = 0,
		Paid = false,
	}
end

local function templates(slots: { any }): { string }
	local list: { string } = {}
	for _, entry in slots do
		table.insert(list, entry.Template)
	end
	return list
end

local function questsOf(server: any, player: any): any
	return server.Manager:GetData(player).Quests
end

return function(t: TestKit.Context)
	t.describe("server_meta#17: the in-flight flags always clear", function()
		t.it("a save whose budget read throws fails, clears Saving, and the next save goes through", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 1701)
			Support.set(server, player, { Currency = 17 })
			throwOnce(server.Store)
			local ok, why = server.Manager:SaveAsync(profile, "Manual", false)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Failed")
			t.expect(profile.Saving).toBe(false)
			t.expect(hasLine(server.Logs, "budget read failed (spec)")).toBe(true)
			t.expect((server.Manager:SaveAsync(profile, "Manual", false))).toBe(true)
			t.expect(server.Store:Peek("Player_1701").Profile.Currency).toBe(17)
		end)

		t.it("an exists write whose budget read throws keeps its copies, and the next write goes through", function()
			local store = MockDataStore.new("LowsData")
			local exists = Support.exists(store, Support.fakeClock())
			exists:Commit("InkAK", 2)
			throwOnce(store)
			t.expect(exists:FlushAsync(true)).toBe(false)
			t.expect(exists:HasPending()).toBe(true)
			t.expect(exists:GetCount("InkAK")).toBe(2)
			t.expect(exists:GetStats().Failures).toBe(1)
			t.expect(string.find(tostring(exists:GetStats().LastError), "budget read failed (spec)", 1, true) ~= nil).toBe(true)
			t.expect(exists:FlushAsync(true)).toBe(true)
			t.expect(exists:HasPending()).toBe(false)
			t.expect(store:Peek(DataConfig.GlobalKey).Items.InkAK.Exists).toBe(2)
		end)

		t.it("an exists read whose budget read throws fails and clears its flag: the next read goes through", function()
			local store = MockDataStore.new("LowsDataRead")
			local exists = Support.exists(store, Support.fakeClock())
			throwOnce(store)
			t.expect(exists:RefreshAsync()).toBe(false)
			t.expect(exists:RefreshAsync()).toBe(true)
			t.expect(exists:GetStats().Reads).toBe(1)
		end)
	end)

	t.describe("server_meta#18: permanent error codes and retry jitter", function()
		t.it("never retries the codes Roblox lists as permanent; still retries the others", function()
			for _, code in { 101, 102, 103, 104, 105, 106, 107, 403, 509, 511, 512, 513 } do
				t.expect(Util.isRetryable(tostring(code) .. ": rejected")).toBe(false)
			end
			for _, code in { 301, 304, 500, 502, 503, 504, 505 } do
				t.expect(Util.isRetryable(tostring(code) .. ": try again")).toBe(true)
			end
			local server = Support.harness()
			local _, profile = Support.load(server, 1801)
			table.clear(server.Clock.Waits)
			server.Store:FailNext(1, "403: Cannot write to DataStore from studio if API access is not enabled.")
			t.expect((server.Manager:SaveAsync(profile, "Manual", false))).toBe(false)
			t.expect(server.Clock.Waits).toEqual({}) -- failed at once, no retry
		end)

		t.it("Util.retryDelay: exact without jitter or a source; jittered within [1 - jitter, 1] of it, never above the cap", function()
			t.expect(DataConfig.RetryJitter).toBe(0.5)
			local exact: { number } = {}
			for attempt = 1, 5 do
				table.insert(exact, Util.retryDelay(1, 8, attempt))
			end
			t.expect(exact).toEqual({ 1, 2, 4, 8, 8 })
			t.expect(Util.retryDelay(1, 8, 3, 0.5, nil)).toBe(4)
			t.expect(Util.retryDelay(1, 8, 3, 0, fixed(0.9))).toBe(4)
			t.expect(Util.retryDelay(1, 8, 3, 0.5, fixed(0.5))).toBe(3)
			for _, value in { 0, 0.25, 0.5, 0.999 } do
				for attempt = 1, 6 do
					local plain = math.min(2 ^ (attempt - 1), 8)
					local delay = Util.retryDelay(1, 8, attempt, 0.5, fixed(value))
					t.expect(delay <= plain and delay >= plain * 0.5).toBe(true)
				end
			end
			for _, value in { 1, 7, -3 } do -- a source out of range still stays within [0, the cap]
				local delay = Util.retryDelay(1, 8, 6, 0.5, fixed(value))
				t.expect(delay >= 0 and delay <= 8).toBe(true)
			end
		end)

		t.it("ProfileManager._call jitters with its source, not without one; the shutdown policy stays bounded", function()
			local waits: { number } = {}
			t.expect((caller(waits, fixed(0.5)):_call(STORE, "Update", "spec", true, failing))).toBe(false)
			t.expect(waits).toEqual({ 0.75, 1.5, 3, 6 }) -- 1, 2, 4, 8 less a quarter (RetryJitter 0.5 x 0.5)
			local plain: { number } = {}
			caller(plain, nil):_call(STORE, "Update", "spec", true, failing)
			t.expect(plain).toEqual({ 1, 2, 4, 8 })
			local policy = DataConfig.ShutdownRetry
			local shutdown: { number } = {}
			caller(shutdown, fixed(0.999)):_call(STORE, "Update", "spec", true, failing, policy)
			t.expect(#shutdown).toBe(policy.Attempts - 1)
			for _, seconds in shutdown do
				t.expect(seconds <= policy.MaxDelay and seconds >= policy.MaxDelay * 0.5).toBe(true)
			end
		end)

		t.it("ItemExists._call jitters the same way (RetryJitter from DataConfig)", function()
			local waits: { number } = {}
			local exists = ItemExists.new({
				Store = STORE,
				Wait = function(seconds: number)
					table.insert(waits, seconds)
				end,
				Random = fixed(0.5),
			})
			t.expect((exists:_call(STORE, "Update", true, failing))).toBe(false)
			t.expect(waits).toEqual({ 0.75, 1.5, 3, 6 })
		end)

		t.it("the default random source exists only with the real wait (fake-clock callers keep exact delays)", function()
			local function noWait(_seconds: number) end
			local source = fixed(0.5)
			t.expect(ProfileManager.new({ Wait = noWait })._random).toBeNil()
			t.expect(ProfileManager.new({ Wait = noWait, Random = source })._random).toBe(source)
			local default = ProfileManager.new({})._random
			t.expect(type(default)).toBe("function")
			local value = default()
			t.expect(value >= 0 and value < 1).toBe(true)
			t.expect(ItemExists.new({ Wait = noWait })._random).toBeNil()
			t.expect(type(ItemExists.new({})._random)).toBe("function")
		end)
	end)

	t.describe("server_meta#40: the quest week and the mission day only roll forward", function()
		t.it("a stored quest week newer than this server's is kept (no redraw); the next week still rolls over", function()
			local clock = Support.fakeClock(MONDAY + 7 * 86400 - 3) -- this server: 3 s before week WEEK + 1 starts
			local server = Support.harness({ Clock = clock })
			local config = table.clone(QuestConfig) :: any
			config.Enabled = true
			local weeks: { number } = {}
			local tracker = QuestTracker.new({
				Data = Support.dataAdapter(server.Manager),
				Now = clock.Now,
				Rotation = function(): QuestTracker.Rotation
					return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
				end,
				OnCompleted = function(_player: any, _index: number, _slot: any, week: number)
					table.insert(weeks, week)
				end,
				Config = config,
			})
			local player = Support.load(server, 4040)
			-- a server whose clock is right already rolled this player over to week WEEK + 1 (some progress made there)
			Support.set(server, player, {
				Quests = {
					Week = WEEK + 1,
					Slots = {
						slot("Splats", "Easy", 15, 5, 250),
						slot("SplatsWith", "Medium", 25, 0, 500, "InkPistol"),
						slot("Turf", "Hard", 6000, 0, 1000),
					},
					LastWeek = {},
				},
			})
			t.expect(tracker:Week()).toBe(WEEK)
			t.expect((tracker:Ensure(player))).toBe(true)
			local quests = questsOf(server, player)
			t.expect(quests.Week).toBe(WEEK + 1)
			t.expect(templates(quests.Slots)).toEqual({ "Splats", "SplatsWith", "Turf" })
			t.expect(quests.Slots[1].Progress).toBe(5)
			t.expect(quests.LastWeek).toEqual({})
			-- a write in that window works in the stored week: the completion is week WEEK + 1's
			t.expect((tracker:Complete(player, 1))).toBe(true)
			t.expect(weeks).toEqual({ WEEK + 1 })
			t.expect(questsOf(server, player).Week).toBe(WEEK + 1)
			-- the clock moving on still rolls the quests over
			clock.Time = MONDAY + 14 * 86400 + 5
			t.expect((tracker:Ensure(player))).toBe(true)
			quests = questsOf(server, player)
			t.expect(quests.Week).toBe(WEEK + 2)
			t.expect(quests.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
		end)

		t.it("a stored mission day newer than this server's is kept (no redraw); the next day still rolls over", function()
			local profile: any = {}
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86400 + 2, ALL)).toBe(true) -- drawn for DAY + 1 on time
			t.expect(profile.Missions.Day).toBe(DAY + 1)
			local drawn = templates(profile.Missions.Daily)
			profile.Missions.Daily[1].Progress = 1
			-- this server's clock is 3 s behind: still DAY by its clock
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86400 - 3, ALL)).toBe(false)
			t.expect(profile.Missions.Day).toBe(DAY + 1)
			t.expect(templates(profile.Missions.Daily)).toEqual(drawn)
			t.expect(profile.Missions.Daily[1].Progress).toBe(1)
			-- the next day still rolls over
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 2 * 86400 + 1, ALL)).toBe(true)
			t.expect(profile.Missions.Day).toBe(DAY + 2)
			t.expect(profile.Missions.LastDay).toEqual(drawn)
		end)
	end)
end
