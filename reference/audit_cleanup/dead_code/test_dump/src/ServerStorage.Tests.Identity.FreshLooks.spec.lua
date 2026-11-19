--!strict
-- Identity/FreshLooks (Chat 44, user request 2026-10-04: every round new bots — new names and new avatars):
-- the prebuilt bot looks (AvatarService/LookStage), Wardrobe Draw / Adopt / Discard, FriendSource's order
-- (friends no bot wore first, then the one released longest ago) and the freshness rule end to end: a round's
-- new bots never wear a look of the round before while the pools allow, never two alike, the friends' share
-- kept. Deterministic: fake friends API and avatar fetchers, injected Random / clock (no web calls).

local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AvatarFolder = ServerScriptService.Server.Services.AvatarService
local AvatarPool = require(AvatarFolder.AvatarPool)
local FriendSource = require(AvatarFolder.FriendSource)
local LookStage = require(AvatarFolder.LookStage)
local Wardrobe = require(AvatarFolder.Wardrobe)

local HUMAN = 100

type Entry = { Id: number, Username: string, DisplayName: string }

local function entry(id: number): Entry
	return { Id = id, Username = "FriendUser" .. id, DisplayName = "Friendly" .. id }
end

local function friendsOf(first: number, count: number): { Entry }
	local list: { Entry } = {}
	for index = 0, count - 1 do
		table.insert(list, entry(first + index))
	end
	return list
end

-- A FriendPages-like object over one page.
local function fakePages(items: { Entry }): any
	local object = {} :: any
	object.IsFinished = true
	function object.GetCurrentPage(_self: any): { Entry }
		return items
	end
	function object.AdvanceToNextPageAsync(_self: any) end
	return object
end

-- Friends API: one page of friends per human; nil = the request fails.
local function friendsApi(lists: { [number]: { Entry } }): FriendSource.FriendsFetcher
	return function(userId: number): { number }?
		local items = lists[userId]
		if items == nil then
			return nil
		end
		return FriendSource.readPages(fakePages(items), 2, 0, function() end)
	end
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

local function sourceOptions(api: FriendSource.FriendsFetcher, clock: { Value: number }?): FriendSource.Options
	return {
		GetFriends = api,
		Random = Random.new(44),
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
	Clock: { Value: number },
	Fill: () -> (),
}

-- AvatarService's wiring with fakes: the friends' pool fed by the source, the random pool, one registry.
local function world(lists: { [number]: { Entry } }, share: number): World
	local registry = AvatarPool.newRegistry()
	local clock = { Value = 0 }
	local source = FriendSource.new(sourceOptions(friendsApi(lists), clock))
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
		Target = 8,
		Interval = 0.75,
		OfflineAfter = 8,
		OfflineInterval = 15,
		Registry = registry,
		Accept = function(userId: number): boolean
			return not source:IsPresent(userId)
		end,
	})
	return {
		Source = source,
		Friends = friends,
		Random = random,
		Wardrobe = Wardrobe.new({ Random = random, Friends = friends, Source = source, Registry = registry, Share = share }),
		Registry = registry,
		Clock = clock,
		Fill = function()
			for _ = 1, 4 do
				source:Step()
			end
			for _ = 1, 40 do
				friends:Step()
				random:Step()
			end
		end,
	}
end

-- AvatarService's choice for one bot built on demand: a friend's look while the share wants one, else random.
local function dress(w: World, botId: number, botCount: number): Wardrobe.Pick
	w.Fill()
	local pick: Wardrobe.Pick? = nil
	if w.Wardrobe:WantsFriend(botCount) then
		pick = w.Wardrobe:TakeFriend(botId)
	end
	if pick == nil then
		pick = w.Wardrobe:TakeRandom(botId, 0)
	end
	assert(pick ~= nil, "no look for bot " .. botId)
	w.Wardrobe:Confirm(botId, pick, "Generated")
	pick.Description:Destroy()
	return pick
end

-- AvatarService's prebuilt looks: builds started while CanStart (the source NextSource picks, a random look
-- when no friend's is ready), each finished into the stock. Returns the picks prebuilt.
local function prebuild(w: World, stage: LookStage.Stage, share: number): { Wardrobe.Pick }
	local built: { Wardrobe.Pick } = {}
	while stage:CanStart(2) do
		w.Fill()
		local wanted: LookStage.Source = stage:NextSource(share, w.Wardrobe:HasFriendLook() and w.Source:HasHumans())
		local serial = stage:Begin(wanted)
		local pick = w.Wardrobe:Draw(wanted, 0) or w.Wardrobe:Draw("Random", 0)
		stage:Finish(serial)
		assert(pick ~= nil, "nothing to prebuild")
		pick.Description:Destroy()
		stage:Add({ Serial = serial, Source = pick.Source, Item = pick })
		table.insert(built, pick)
	end
	return built
end

return function(t: TestKit.Context)
	t.describe("LookStage", function()
		t.it("keeps up to the target prebuilt (builds in flight count), hands the oldest out, trims the newest", function()
			local stage = LookStage.new()
			t.expect(stage:CanStart(2)).toBe(false) -- target 0: nothing to build
			stage:SetTarget(3)
			t.expect(stage:CanStart(2)).toBe(true)
			local a = stage:Begin("Friend")
			local b = stage:Begin("Random")
			t.expect(stage:CanStart(2)).toBe(false) -- two in flight
			t.expect(stage:Counts()).toEqual({ Target = 3, Ready = 0, Building = 2, Friends = 1 })
			stage:Finish(a)
			stage:Add({ Serial = a, Source = "Friend", Item = "A" })
			t.expect(stage:CanStart(2)).toBe(true) -- 1 ready + 1 building < 3
			local c = stage:Begin("Random")
			t.expect(stage:CanStart(5)).toBe(false) -- 1 ready + 2 building = the target
			stage:Finish(b)
			stage:Add({ Serial = b, Source = "Random", Item = "B" })
			stage:Finish(c)
			stage:Add({ Serial = c, Source = "Random", Item = "C" })
			stage:Finish(c) -- twice: no effect
			t.expect(stage:Counts()).toEqual({ Target = 3, Ready = 3, Building = 0, Friends = 1 })
			t.expect(stage:HasRoom()).toBe(false)
			t.expect((stage:Take() :: LookStage.Look).Item).toBe("A") -- the oldest first (longest on the clients)
			stage:SetTarget(1)
			local trimmed = stage:Trim()
			t.expect(#trimmed).toBe(1)
			t.expect(trimmed[1].Item).toBe("C") -- the newest beyond the target
			t.expect(stage:Counts().Ready).toBe(1)
			stage:SetTarget(4)
			t.expect(stage:HasRoom()).toBe(true)
			stage:Add({ Serial = 9, Source = "Random", Item = "X" })
			local removed = stage:Remove(function(look: LookStage.Look): boolean
				return look.Item == "B"
			end)
			t.expect(#removed).toBe(1)
			t.expect(removed[1].Item).toBe("B")
			t.expect((stage:Take() :: LookStage.Look).Item).toBe("X")
			t.expect(stage:Take()).toBeNil()
			t.expect(function()
				stage:SetTarget(-1)
			end).toThrow("integer")
			t.expect(function()
				stage:SetTarget(1.5)
			end).toThrow("integer")
		end)

		t.it("keeps about the friends' share of the target in friends' looks while one is ready", function()
			local stage = LookStage.new()
			stage:SetTarget(10)
			local friends, randoms = 0, 0
			for _ = 1, 10 do
				local source: LookStage.Source = stage:NextSource(0.4, true)
				stage:Begin(source)
				if source == "Friend" then
					friends += 1
				else
					randoms += 1
				end
			end
			t.expect(friends).toBe(Wardrobe.target(10, 0.4)) -- 4
			t.expect(randoms).toBe(6)
			local none = LookStage.new()
			none:SetTarget(10)
			t.expect(none:NextSource(0.4, false)).toBe("Random") -- no friend's look ready
			local spares = LookStage.new()
			spares:SetTarget(2)
			t.expect(spares:NextSource(0.4, true)).toBe("Friend") -- round(0.8) = 1
			spares:Begin("Friend")
			t.expect(spares:NextSource(0.4, true)).toBe("Random")
		end)
	end)

	t.describe("FriendSource order (Chat 44)", function()
		t.it("friends no bot wore come first, then the released ones, the one released longest ago first", function()
			local clock = { Value = 0 }
			local api = friendsApi({ [HUMAN] = { entry(201), entry(202), entry(203) }, [HUMAN + 1] = { entry(204) } })
			local source = FriendSource.new(sourceOptions(api, clock))
			source:AddHuman(HUMAN)
			source:Step()
			local handed: { number } = {}
			for _ = 1, 3 do
				table.insert(handed, source:NextCandidate() :: number)
			end
			table.sort(handed)
			t.expect(handed).toEqual({ 201, 202, 203 })
			t.expect(source:NextCandidate()).toBeNil()
			clock.Value = 1
			source:Release(202)
			clock.Value = 2
			source:Release(203)
			clock.Value = 3
			source:Release(201)
			source:Release(201) -- twice: no change
			-- a second human brings a friend no bot wore yet
			source:AddHuman(HUMAN + 1)
			source:Step()
			t.expect(source:NextCandidate()).toBe(204)
			t.expect(source:NextCandidate()).toBe(202)
			t.expect(source:NextCandidate()).toBe(203)
			t.expect(source:NextCandidate()).toBe(201)
			t.expect(source:NextCandidate()).toBeNil()
		end)
	end)

	t.describe("Wardrobe prebuilt looks (Chat 44)", function()
		t.it("Draw takes a look no bot claims; Adopt makes a bot wear it; Discard frees it", function()
			local w = world({ [HUMAN] = friendsOf(1001, 6) }, 0.5)
			w.Source:AddHuman(HUMAN)
			w.Fill()
			local friend = w.Wardrobe:Draw("Friend", 0) :: Wardrobe.Pick
			t.expect(friend).never.toBeNil()
			t.expect(friend.Source).toBe("Friend")
			t.expect(w.Wardrobe:FriendSlots()).toBe(0) -- a prebuilt look is no bot's yet: out of the share
			t.expect(w.Wardrobe:WearersOf(friend.UserId)).toEqual({})
			t.expect(w.Registry.Looks[friend.Signature]).toBe(true) -- taken: no other look may match it
			local random = w.Wardrobe:Draw("Random", 0) :: Wardrobe.Pick
			t.expect(random.Source).toBe("Random")
			w.Wardrobe:Adopt(7, friend)
			t.expect(w.Wardrobe:GetWear(7)).toEqual({ Source = "Friend", UserId = friend.UserId, Signature = friend.Signature })
			t.expect(w.Wardrobe:FriendSlots()).toBe(1)
			t.expect(w.Wardrobe:WearersOf(friend.UserId)).toEqual({ 7 })
			w.Wardrobe:Discard(random)
			t.expect(w.Registry.Looks[random.Signature]).toBeNil()
			w.Wardrobe:Remove(7) -- the bot left: the friend's look is free again
			t.expect(w.Registry.Looks[friend.Signature]).toBeNil()
			t.expect(w.Wardrobe:GetWear(7)).toBeNil()
			friend.Description:Destroy()
			random.Description:Destroy()
			-- nothing pooled: nil
			local empty = Wardrobe.new({ Registry = AvatarPool.newRegistry(), Share = 0.4 })
			t.expect(empty:Draw("Friend", 0)).toBeNil()
			t.expect(empty:Draw("Random", 0)).toBeNil()
		end)
	end)

	t.describe("the freshness rule", function()
		t.it("a new round's bots never wear the round before's looks while the pools allow; never two alike", function()
			-- 12 friends (1007 has a blank avatar: 11 usable)
			local w = world({ [HUMAN] = friendsOf(1001, 12) }, 0.4)
			w.Source:AddHuman(HUMAN)
			-- round 1: ten bots dressed on demand (the boot round): 4 friends' looks, 6 random
			local round1: { Wardrobe.Pick } = {}
			local round1Users: { [number]: boolean } = {}
			local round1Signatures: { [string]: boolean } = {}
			local round1Friends: { [number]: boolean } = {}
			for botId = 1, 10 do
				local pick = dress(w, botId, botId)
				table.insert(round1, pick)
				round1Users[pick.UserId] = true
				round1Signatures[pick.Signature] = true
				if pick.Source == "Friend" then
					round1Friends[pick.UserId] = true
				end
			end
			t.expect(w.Wardrobe:FriendSlots()).toBe(4)
			-- round 1 ends: round 2's ten looks are prebuilt while round 1's bots still wear theirs
			local stage = LookStage.new()
			stage:SetTarget(10)
			local staged = prebuild(w, stage, 0.4)
			t.expect(#staged).toBe(10)
			local stagedFriends = 0
			local seen: { [string]: boolean } = {}
			for _, pick in staged do
				t.expect(round1Users[pick.UserId]).toBeNil() -- nobody from the round before
				t.expect(round1Signatures[pick.Signature]).toBeNil()
				t.expect(seen[pick.Signature]).toBeNil() -- never two alike
				seen[pick.Signature] = true
				t.expect(pick.UserId).never.toBe(HUMAN)
				if pick.Source == "Friend" then
					stagedFriends += 1
				end
			end
			t.expect(stagedFriends).toBe(Wardrobe.target(10, 0.4)) -- the friends' share kept
			-- the reset: round 1's bots leave (their friends are free again) ...
			w.Clock.Value = 600
			for botId = 1, 10 do
				w.Wardrobe:Remove(botId)
			end
			-- ... and round 2's bots take the prebuilt looks as they register
			for botId = 11, 20 do
				local look = stage:Take() :: LookStage.Look
				w.Wardrobe:Adopt(botId, look.Item :: Wardrobe.Pick)
			end
			t.expect(stage:Counts().Ready).toBe(0)
			t.expect(w.Wardrobe:FriendSlots()).toBe(4)
			-- spares while round 2 plays: the friend's look is one no bot wore (3 of the 11 are left), not round 1's
			stage:SetTarget(2)
			local spares = prebuild(w, stage, 0.4)
			t.expect(#spares).toBe(2)
			for _, pick in spares do
				t.expect(seen[pick.Signature]).toBeNil()
				t.expect(round1Users[pick.UserId]).toBeNil()
				if pick.Source == "Friend" then
					t.expect(round1Friends[pick.UserId]).toBeNil()
				end
			end
			-- random users are never fetched twice in a server: every random look so far is a different user
			local randomUsers: { [number]: boolean } = {}
			local all: { Wardrobe.Pick } = table.clone(round1)
			table.move(staged, 1, #staged, #all + 1, all)
			table.move(spares, 1, #spares, #all + 1, all)
			for _, pick in all do
				if pick.Source == "Random" then
					t.expect(randomUsers[pick.UserId]).toBeNil()
					randomUsers[pick.UserId] = true
				end
			end
		end)

		t.it("when only the round before's friends are left, the friends' looks come back (the longest-released first)", function()
			-- 3 usable friends (1001, 1002, 1003): every friend's look is in use after round 1
			local w = world({ [HUMAN] = friendsOf(1001, 3) }, 1)
			w.Source:AddHuman(HUMAN)
			local worn: { number } = {}
			for botId = 1, 3 do
				local pick = dress(w, botId, botId)
				t.expect(pick.Source).toBe("Friend")
				table.insert(worn, pick.UserId)
			end
			-- the reset frees them one after the other (bot 2 first)
			w.Clock.Value = 10
			w.Wardrobe:Remove(2)
			w.Clock.Value = 11
			w.Wardrobe:Remove(3)
			w.Clock.Value = 12
			w.Wardrobe:Remove(1)
			local stage = LookStage.new()
			stage:SetTarget(1)
			local again = prebuild(w, stage, 1)
			t.expect(#again).toBe(1)
			t.expect(again[1].Source).toBe("Friend")
			t.expect(again[1].UserId).toBe(worn[2]) -- released longest ago
		end)
	end)
end
