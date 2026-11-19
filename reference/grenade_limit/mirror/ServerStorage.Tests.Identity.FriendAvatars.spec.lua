--!strict
-- Tests for AvatarService/FriendSource + Wardrobe (+ the shared AvatarPool registry) and the players'
-- AvatarUserId record attribute (Chat 36, WAVE_H §4.6): while humans are in the server about Share of
-- the bots wear the avatars of those humans' FRIENDS (friend lists read for ids only — never a name),
-- the rest random real avatars; failures fall back to random looks; no two bots look alike; a player
-- in the server is never worn. Deterministic: fake friends API (FriendPages-like objects), fake avatar
-- fetchers, injected Random / clock / wait (no web calls).

local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(game:GetService("ReplicatedStorage").Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AvatarFolder = ServerScriptService.Server.Services.AvatarService
local AvatarPool = require(AvatarFolder.AvatarPool)
local FriendSource = require(AvatarFolder.FriendSource)
local Wardrobe = require(AvatarFolder.Wardrobe)
local CombatantStore = require(ServerScriptService.Server.Services.CharacterService.CombatantStore)

type Entry = { Id: number, Username: string, DisplayName: string }

local HUMAN = 100

-- A FriendPages-like object over `pages` (lists of entries WITH names, like Roblox returns).
local function fakePages(pages: { { Entry } }): any
	local index = 1
	local object = {} :: any
	object.IsFinished = #pages <= 1
	function object.GetCurrentPage(_self: any): { Entry }
		return pages[index]
	end
	function object.AdvanceToNextPageAsync(_self: any)
		index += 1
		object.IsFinished = index >= #pages
	end
	return object
end

local function entry(id: number): Entry
	return { Id = id, Username = "FriendUser" .. id, DisplayName = "Friendly" .. id }
end

-- Friends API: friend lists per human (through the real page reader); nil = the request fails.
type Api = { Calls: number, Lists: { [number]: { { Entry } }? }, GetFriends: FriendSource.FriendsFetcher }
local function fakeApi(lists: { [number]: { { Entry } }? }): Api
	local api = { Calls = 0, Lists = lists } :: any
	api.GetFriends = function(userId: number): { number }?
		api.Calls += 1
		local pages = api.Lists[userId]
		if pages == nil then
			return nil
		end
		return FriendSource.readPages(fakePages(pages), 2, 0, function() end)
	end
	return api :: Api
end

local function friendsOf(first: number, count: number): { Entry }
	local list: { Entry } = {}
	for index = 0, count - 1 do
		table.insert(list, entry(first + index))
	end
	return list
end

-- A dressed avatar unique to the user (hat id = user id); ids ending in 7 are blank (no accessory).
local function fakeAvatar(userId: number): HumanoidDescription?
	local description = Instance.new("HumanoidDescription")
	if userId % 10 ~= 7 then
		description.HatAccessory = tostring(userId)
	end
	description.Shirt = 1
	return description
end

local function sourceOptions(api: Api, clock: { Value: number }?): FriendSource.Options
	return {
		GetFriends = api.GetFriends,
		Random = Random.new(36),
		Wait = function() end,
		Clock = if clock then function(): number
			return clock.Value
		end else nil,
		MaxPages = 2,
		PageWait = 0,
		Interval = 2,
		RetryAfter = 20,
		MaxAttempts = 3,
		CacheSeconds = 600,
	}
end

type World = {
	Source: FriendSource.Source,
	Friends: AvatarPool.Pool,
	Random: AvatarPool.Pool,
	Wardrobe: Wardrobe.Wardrobe,
	Registry: AvatarPool.Registry,
	Fill: () -> (),
}

-- The AvatarService wiring with fakes: friends' pool fed by the source, random pool, one registry.
local function world(api: Api, share: number): World
	local registry = AvatarPool.newRegistry()
	local source = FriendSource.new(sourceOptions(api))
	local friends = AvatarPool.new({
		Fetch = fakeAvatar,
		Random = Random.new(1),
		Wait = function() end,
		MinUserId = 1,
		MaxUserId = 1000000,
		Target = 4,
		Interval = 0.75,
		OfflineAfter = 8,
		OfflineInterval = 15,
		Registry = registry,
		NextId = function(): number?
			return source:NextCandidate()
		end,
		Accept = function(userId: number): boolean
			return source:IsEligible(userId)
		end,
	})
	local random = AvatarPool.new({
		Fetch = fakeAvatar,
		Random = Random.new(2),
		Wait = function() end,
		MinUserId = 5000000,
		MaxUserId = 9000000,
		Target = 4,
		Interval = 0.75,
		OfflineAfter = 8,
		OfflineInterval = 15,
		Registry = registry,
		Accept = function(userId: number): boolean
			return not source:IsPresent(userId)
		end,
	})
	local closet = Wardrobe.new({ Random = random, Friends = friends, Source = source, Registry = registry, Share = share })
	local self: World = {
		Source = source,
		Friends = friends,
		Random = random,
		Wardrobe = closet,
		Registry = registry,
		Fill = function()
			-- the background loops: friend lists, then both pools up to their targets
			for _ = 1, 10 do
				source:Step()
			end
			for _ = 1, 40 do
				friends:Step()
				random:Step()
			end
		end,
	}
	return self
end

-- AvatarService's choice for one new bot: a friend's look while the share wants one, else random.
local function dress(w: World, botId: number, botCount: number): Wardrobe.Pick?
	w.Fill()
	local pick: Wardrobe.Pick? = nil
	if w.Wardrobe:WantsFriend(botCount) then
		pick = w.Wardrobe:TakeFriend(botId)
	end
	if pick == nil then
		pick = w.Wardrobe:TakeRandom(botId, 0)
	end
	w.Wardrobe:Confirm(botId, pick, "Generated")
	return pick
end

return function(t: TestKit.Context)
	t.describe("FriendSource", function()
		t.it("reads friend lists for ids only (names never leave the page reader), up to MaxPages", function()
			local pages = fakePages({ { entry(201), entry(202) }, { entry(203) }, { entry(204) } })
			local ids = FriendSource.readPages(pages, 2, 0, function() end) :: { number }
			t.expect(ids).toEqual({ 201, 202, 203 }) -- the third page is beyond MaxPages
			for _, id in ids do
				t.expect(type(id)).toBe("number")
			end
			local broken = {} :: any
			function broken.GetCurrentPage(): any
				error("web error")
			end
			t.expect(FriendSource.readPages(broken, 2, 0, function() end)).toBeNil()
		end)

		t.it("collects the present humans' friends, skips humans in the server, hands each friend out once", function()
			local api = fakeApi({
				[100] = { { entry(201), entry(202) }, { entry(203) } },
				[101] = { { entry(202), entry(100) } },
			})
			local source = FriendSource.new(sourceOptions(api))
			t.expect(source:HasHumans()).toBe(false)
			source:AddHuman(100)
			source:AddHuman(101)
			source:AddHuman(-1) -- a local test player: ignored
			t.expect(source:Step()).toBe(true) -- one human per step (paced)
			t.expect(api.Calls).toBe(1)
			t.expect(source:Step()).toBe(true)
			t.expect(source:Step()).toBe(false)
			local handed: { number } = {}
			while true do
				local id = source:NextCandidate()
				if id == nil then
					break
				end
				table.insert(handed, id)
			end
			table.sort(handed)
			t.expect(handed).toEqual({ 201, 202, 203 }) -- 100 is in the server: never a candidate
			t.expect(source:IsEligible(100)).toBe(false)
			t.expect(source:IsEligible(203)).toBe(true)
			-- 100 leaves: only 101's friends remain (100 itself is one of them now)
			source:RemoveHuman(100)
			t.expect(source:IsEligible(203)).toBe(false)
			t.expect(source:IsEligible(100)).toBe(true)
			t.expect(source:IsEligible(202)).toBe(true)
			local stats = source:GetStats()
			t.expect(stats.Humans).toBe(1)
			t.expect(stats.Lists).toBe(2)
		end)

		t.it("Release makes a friend available again; a rejoin within CacheSeconds needs no new request", function()
			local api = fakeApi({ [HUMAN] = { { entry(201) } } })
			local source = FriendSource.new(sourceOptions(api))
			source:AddHuman(HUMAN)
			source:Step()
			t.expect(source:NextCandidate()).toBe(201)
			t.expect(source:NextCandidate()).toBeNil()
			source:Release(201)
			t.expect(source:NextCandidate()).toBe(201)
			source:RemoveHuman(HUMAN)
			source:AddHuman(HUMAN)
			t.expect(source:Step()).toBe(false)
			t.expect(api.Calls).toBe(1)
		end)

		t.it("retries a failed friend list after RetryAfter and gives up after MaxAttempts", function()
			local clock = { Value = 0 }
			local api = fakeApi({})
			local source = FriendSource.new(sourceOptions(api, clock))
			source:AddHuman(HUMAN)
			t.expect(source:Step()).toBe(true) -- attempt 1 fails
			t.expect(source:Step()).toBe(false) -- not before RetryAfter
			clock.Value = 21
			t.expect(source:Step()).toBe(true) -- attempt 2
			clock.Value = 42
			t.expect(source:Step()).toBe(true) -- attempt 3: the last
			clock.Value = 100
			t.expect(source:Step()).toBe(false)
			t.expect(api.Calls).toBe(3)
			t.expect(source:GetStats().Failed).toBe(3)
			t.expect(source:NextCandidate()).toBeNil()
		end)
	end)

	t.describe("Wardrobe", function()
		t.it("target = round(share x bots); pickRedress prefers made-up looks, then dead bots, then the lowest id", function()
			t.expect(Wardrobe.target(15, 0.4)).toBe(6)
			t.expect(Wardrobe.target(10, 0.4)).toBe(4)
			t.expect(Wardrobe.target(2, 0.4)).toBe(1)
			t.expect(Wardrobe.target(1, 0.4)).toBe(0)
			t.expect(Wardrobe.target(0, 0.4)).toBe(0)
			t.expect(Wardrobe.target(4, 2)).toBe(4)
			t.expect(Wardrobe.pickRedress({
				{ Id = 3, Source = "Random", Alive = false },
				{ Id = 9, Source = "Generated", Alive = true },
				{ Id = 1, Source = "Friend", Alive = false },
			})).toBe(9)
			t.expect(Wardrobe.pickRedress({
				{ Id = 2, Source = "Random", Alive = true },
				{ Id = 5, Source = "Random", Alive = false },
				{ Id = 4, Source = "Random", Alive = false },
			})).toBe(4)
			t.expect(Wardrobe.pickRedress({ { Id = 1, Source = "Friend", Alive = false } })).toBeNil()
		end)

		t.it("dresses about Share of the bots in friends' avatars while a human is present, the rest random, all different", function()
			local api = fakeApi({ [HUMAN] = { friendsOf(1001, 50) } })
			local w = world(api, 0.4)
			w.Source:AddHuman(HUMAN)
			local friendIds: { [number]: boolean } = {}
			for _, item in friendsOf(1001, 50) do
				friendIds[item.Id] = true
			end
			local signatures: { [string]: boolean } = {}
			local friendsWorn, randomWorn = 0, 0
			for botId = 1, 10 do
				local pick = dress(w, botId, botId)
				t.expect(pick).never.toBeNil()
				local chosen = pick :: Wardrobe.Pick
				t.expect(signatures[chosen.Signature]).toBeNil() -- no two bots look alike
				signatures[chosen.Signature] = true
				t.expect(chosen.UserId).never.toBe(HUMAN) -- never a player in the server
				if chosen.Source == "Friend" then
					friendsWorn += 1
					t.expect(friendIds[chosen.UserId]).toBe(true)
				else
					randomWorn += 1
					t.expect(friendIds[chosen.UserId]).toBeNil()
				end
				local worn = w.Wardrobe:GetWear(botId) :: Wardrobe.Wear
				t.expect(worn.Source).toBe(chosen.Source)
				t.expect(worn.UserId).toBe(chosen.UserId) -- the AvatarUserId of the bot
			end
			t.expect(friendsWorn).toBe(Wardrobe.target(10, 0.4))
			t.expect(randomWorn).toBe(10 - friendsWorn)
			t.expect(w.Wardrobe:FriendSlots()).toBe(friendsWorn)
			t.expect(w.Wardrobe:WantsFriend(10)).toBe(false)
			t.expect(w.Wardrobe:WantsFriend(15)).toBe(true) -- more bots: more friends wanted
		end)

		t.it("falls back to random avatars: no human, a failed friend list, friends without a usable look", function()
			-- nobody in the server
			local alone = world(fakeApi({}), 0.4)
			for botId = 1, 4 do
				t.expect((dress(alone, botId, botId) :: Wardrobe.Pick).Source).toBe("Random")
			end
			t.expect(alone.Wardrobe:WantsFriend(4)).toBe(false)
			-- the friend list request fails every time
			local failing = world(fakeApi({}), 0.4)
			failing.Source:AddHuman(HUMAN)
			for botId = 1, 4 do
				t.expect((dress(failing, botId, botId) :: Wardrobe.Pick).Source).toBe("Random")
			end
			t.expect(failing.Wardrobe:WantsFriend(4)).toBe(true) -- wanted, but none is ready
			t.expect(failing.Wardrobe:HasFriendLook()).toBe(false)
			-- every friend has a blank (default) avatar: skipped like random blanks
			local blank = world(fakeApi({ [HUMAN] = { { entry(1007), entry(1017), entry(1027) } } }), 0.4)
			blank.Source:AddHuman(HUMAN)
			for botId = 1, 4 do
				t.expect((dress(blank, botId, botId) :: Wardrobe.Pick).Source).toBe("Random")
			end
			t.expect(blank.Friends:GetStats().Blank).toBe(3)
		end)

		t.it("never dresses a bot as a player in the server, even a friend who joins after being pooled", function()
			local api = fakeApi({ [HUMAN] = { { entry(1001), entry(1002) } } })
			local w = world(api, 1)
			w.Source:AddHuman(HUMAN)
			w.Source:AddHuman(1002) -- a friend who is here too
			w.Fill()
			t.expect(w.Friends:GetStats().Ready).toBe(1) -- only 1001
			w.Source:AddHuman(1001) -- ...who joins now
			t.expect(w.Wardrobe:TakeFriend(1)).toBeNil()
			t.expect(w.Friends:GetStats().Dropped).toBe(1)
		end)

		t.it("a friend's look is free again when its bot leaves (worn by a later bot)", function()
			local api = fakeApi({ [HUMAN] = { { entry(1001) } } })
			local w = world(api, 1)
			w.Source:AddHuman(HUMAN)
			local first = dress(w, 1, 1) :: Wardrobe.Pick
			t.expect(first.Source).toBe("Friend")
			t.expect(first.UserId).toBe(1001)
			t.expect(w.Wardrobe:WearersOf(1001)).toEqual({ 1 })
			-- a second bot cannot wear 1001 while bot 1 does
			t.expect((dress(w, 2, 2) :: Wardrobe.Pick).Source).toBe("Random")
			w.Wardrobe:Remove(1)
			w.Wardrobe:Remove(2)
			t.expect(w.Wardrobe:WearersOf(1001)).toEqual({})
			local again = dress(w, 3, 1) :: Wardrobe.Pick
			t.expect(again.Source).toBe("Friend")
			t.expect(again.UserId).toBe(1001) -- fetched again: the same user is not a "common outfit"
		end)

		t.it("claims count toward the share until confirmed or abandoned", function()
			local api = fakeApi({ [HUMAN] = { friendsOf(1001, 6) } })
			local w = world(api, 0.5)
			w.Source:AddHuman(HUMAN)
			w.Fill()
			local pick = w.Wardrobe:TakeFriend(1) :: Wardrobe.Pick
			t.expect(pick).never.toBeNil()
			t.expect(w.Wardrobe:FriendSlots()).toBe(1)
			w.Wardrobe:Abandon(1, pick) -- the build failed: the look is free again
			t.expect(w.Wardrobe:FriendSlots()).toBe(0)
			t.expect(w.Registry.Looks[pick.Signature]).toBeNil()
			-- a bot switching from a friend's look to a random one stops counting
			local worn = w.Wardrobe:TakeFriend(2) :: Wardrobe.Pick
			w.Wardrobe:Confirm(2, worn)
			t.expect(w.Wardrobe:FriendSlots()).toBe(1)
			local replacement = w.Wardrobe:TakeRandom(2, 0) :: Wardrobe.Pick
			t.expect(w.Wardrobe:FriendSlots()).toBe(0)
			w.Wardrobe:Confirm(2, replacement)
			t.expect((w.Wardrobe:GetWear(2) :: Wardrobe.Wear).Source).toBe("Random")
			t.expect(w.Registry.Looks[worn.Signature]).toBeNil() -- the old friend's look was freed
		end)

		t.it("never names: nothing a bot keeps holds a friend's username or display name", function()
			local api = fakeApi({ [HUMAN] = { friendsOf(1001, 20) } })
			local w = world(api, 0.5)
			w.Source:AddHuman(HUMAN)
			for botId = 1, 8 do
				dress(w, botId, botId)
			end
			local function check(value: any)
				if type(value) == "string" then
					t.expect((string.find(value, "FriendUser", 1, true))).toBeNil()
					t.expect((string.find(value, "Friendly", 1, true))).toBeNil()
				elseif type(value) == "table" then
					for key, item in value do
						check(key)
						check(item)
					end
				end
			end
			for botId = 1, 8 do
				check(w.Wardrobe:GetWear(botId))
			end
			check(w.Source:GetStats())
			check(w.Friends:GetStats())
		end)
	end)

	t.describe("AvatarUserId on combatant records", function()
		t.it("players wear their own avatar (test ids <= 0: none); bots get theirs from AvatarService", function()
			local store = CombatantStore.new({ RecordsFolder = Instance.new("Folder") })
			local function fakePlayer(userId: number): any
				return {
					Name = "P" .. tostring(userId),
					DisplayName = "P",
					UserId = userId,
					SetAttribute = function() end,
					GetAttribute = function(): any
						return nil
					end,
				}
			end
			local player = store:RegisterPlayer(fakePlayer(2353469988))
			t.expect(player.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)).toBe(2353469988)
			local local1 = store:RegisterPlayer(fakePlayer(-1))
			t.expect(local1.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)).toBeNil()
			local bot = store:RegisterBot("carlos")
			t.expect(bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)).toBeNil()
		end)
	end)
end
