--!strict
-- Rotation/FriendLinks (Chat 47, owner request 2026-10-05: friends who join together play on the same team): who
-- counts as friends for the deploy's team pick. Came together (FollowUserId, PartyId, teleport members; one group,
-- also through someone who left) or Roblox friends (IsFriendsWith per pair, asked in the background, cached,
-- retried; never transitive; never asked by AreFriends). Fake players, an injected request, clock and wait.

local ServerScriptService = game:GetService("ServerScriptService")

local FriendLinks = require(ServerScriptService.Server.Services.RotationService.FriendLinks)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- A fake Player: UserId, FollowUserId (0 = none), PartyId ("" = none), GetJoinData().Members.
local function fakePlayer(userId: number, fields: { [string]: any }?): any
	local player: { [string]: any } = { UserId = userId, FollowUserId = 0, PartyId = "" }
	local members: any = nil
	if fields ~= nil then
		for key, value in fields do
			if key == "Members" then
				members = value
			else
				player[key] = value
			end
		end
	end
	player.GetJoinData = function(_self: any): any
		return { Members = members }
	end
	return player
end

type Requests = {
	Check: FriendLinks.FriendCheck,
	Calls: { { number } }, -- { asker UserId, other UserId } per request
	Down: boolean, -- every request fails (nil)
}

-- The friendship request double: answers from `friendships` (UserId pairs, both directions).
local function requests(friendships: { { number } }): Requests
	local double: Requests = { Check = nil :: any, Calls = {}, Down = false }
	double.Check = function(asker: any, userId: number): boolean?
		table.insert(double.Calls, { asker.UserId, userId })
		if double.Down then
			return nil
		end
		for _, pair in friendships do
			if (pair[1] == asker.UserId and pair[2] == userId) or (pair[2] == asker.UserId and pair[1] == userId) then
				return true
			end
		end
		return false
	end
	return double
end

return function(t: TestKit.Context)
	t.describe("came together (no web call)", function()
		t.it("a follower and the one it followed are friends at once, both ways; no request is ever made for them", function()
			local web = requests({})
			local links = FriendLinks.new({ IsFriendsWith = web.Check })
			local host = fakePlayer(10)
			local follower = fakePlayer(11, { FollowUserId = 10 })
			local other = fakePlayer(12)
			links:AddPlayer(host)
			links:AddPlayer(follower)
			links:AddPlayer(other)
			t.expect(links:AreFriends(10, 11)).toBe(true)
			t.expect(links:AreFriends(11, 10)).toBe(true)
			t.expect(links:CameTogether(10, 11)).toBe(true)
			t.expect(links:AreFriends(10, 12)).toBe(false)
			t.expect(links:AreFriends(10, 10)).toBe(false)
			t.expect(#web.Calls).toBe(0) -- AreFriends never asks the web
			-- the background requests: the follower's pair is dropped (they came together), the others are asked
			while links:Step() do
			end
			t.expect(web.Calls).toEqual({ { 12, 10 }, { 12, 11 } })
			t.expect(links:AreFriends(10, 11)).toBe(true)
		end)

		t.it("the same Roblox party, or teleported in together (GetJoinData().Members); an empty party is none", function()
			local links = FriendLinks.new({ IsFriendsWith = requests({}).Check })
			links:AddPlayer(fakePlayer(1, { PartyId = "party-a" }))
			links:AddPlayer(fakePlayer(2, { PartyId = "party-a" }))
			links:AddPlayer(fakePlayer(3, { PartyId = "party-b" }))
			links:AddPlayer(fakePlayer(4))
			links:AddPlayer(fakePlayer(5))
			links:AddPlayer(fakePlayer(6, { Members = { 4, 6 } }))
			t.expect(links:AreFriends(1, 2)).toBe(true)
			t.expect(links:AreFriends(1, 3)).toBe(false)
			t.expect(links:AreFriends(4, 5)).toBe(false) -- both without a party
			t.expect(links:AreFriends(6, 4)).toBe(true) -- teleported together
			t.expect(links:AreFriends(4, 6)).toBe(true)
			t.expect(links:AreFriends(6, 5)).toBe(false)
			local stats = links:GetStats()
			t.expect(stats.InParty).toBe(3)
			t.expect(stats.CameWith).toBe(1) -- 6 came with 4 (its own id is no claim)
		end)

		t.it("a group that came together is one group: C followed B who followed A; B and C who followed A stay together after A left", function()
			local links = FriendLinks.new({ IsFriendsWith = requests({}).Check })
			links:AddPlayer(fakePlayer(1))
			links:AddPlayer(fakePlayer(2, { FollowUserId = 1 }))
			links:AddPlayer(fakePlayer(3, { FollowUserId = 2 }))
			t.expect(links:AreFriends(1, 3)).toBe(true)
			t.expect(links:AreFriends(3, 1)).toBe(true)
			-- a party joins the group too: 4 is in 3's party
			local star = FriendLinks.new({ IsFriendsWith = requests({}).Check })
			local hub = fakePlayer(20)
			star:AddPlayer(hub)
			star:AddPlayer(fakePlayer(21, { FollowUserId = 20 }))
			star:AddPlayer(fakePlayer(22, { FollowUserId = 20, PartyId = "p" }))
			star:AddPlayer(fakePlayer(23, { PartyId = "p" }))
			t.expect(star:AreFriends(21, 23)).toBe(true)
			star:RemovePlayer(hub) -- the one they followed left: 21 and 22 still came together
			t.expect(star:AreFriends(21, 22)).toBe(true)
			t.expect(star:AreFriends(21, 23)).toBe(true)
			t.expect(star:AreFriends(20, 21)).toBe(false) -- only present humans are friends
			-- the middle of a chain leaves: its own claim goes with it
			links:RemovePlayer(fakePlayer(2))
			t.expect(links:AreFriends(1, 3)).toBe(false)
		end)

		t.it("test players (UserId <= 0) are never asked about; they can still come together", function()
			local web = requests({})
			local links = FriendLinks.new({ IsFriendsWith = web.Check })
			links:AddPlayer(fakePlayer(-1, { PartyId = "local" }))
			links:AddPlayer(fakePlayer(-2, { PartyId = "local" }))
			links:AddPlayer(fakePlayer(-3))
			t.expect(links:GetStats().Pending).toBe(0)
			t.expect(links:Step()).toBe(false)
			t.expect(#web.Calls).toBe(0)
			t.expect(links:AreFriends(-1, -2)).toBe(true)
			t.expect(links:AreFriends(-1, -3)).toBe(false)
		end)
	end)

	t.describe("Roblox friends (IsFriendsWith, background, cached)", function()
		t.it("unknown until its request ran; one request per pair, by the newer player; not transitive", function()
			local web = requests({ { 1, 2 }, { 2, 3 } })
			local links = FriendLinks.new({ IsFriendsWith = web.Check })
			links:AddPlayer(fakePlayer(1))
			t.expect(links:GetStats().Pending).toBe(0) -- alone
			links:AddPlayer(fakePlayer(2))
			links:AddPlayer(fakePlayer(3))
			links:AddPlayer(fakePlayer(3)) -- twice: ignored
			t.expect(links:GetStats().Pending).toBe(3)
			t.expect(links:AreFriends(1, 2)).toBe(false) -- not asked yet: "not friends", and nothing asked now
			t.expect(#web.Calls).toBe(0)
			t.expect(links:Step()).toBe(true)
			t.expect(web.Calls).toEqual({ { 2, 1 } })
			t.expect(links:AreFriends(1, 2)).toBe(true)
			t.expect(links:AreFriends(2, 1)).toBe(true)
			t.expect(links:Step()).toBe(true)
			t.expect(links:Step()).toBe(true)
			t.expect(links:Step()).toBe(false) -- nothing left
			t.expect(web.Calls).toEqual({ { 2, 1 }, { 3, 1 }, { 3, 2 } })
			t.expect(links:AreFriends(2, 3)).toBe(true)
			t.expect(links:AreFriends(1, 3)).toBe(false) -- a friend's friend is no friend
			local stats = links:GetStats()
			t.expect(stats.Players).toBe(3)
			t.expect(stats.Asked).toBe(3)
			t.expect(stats.FriendPairs).toBe(2)
			t.expect(stats.Pending).toBe(0)
			-- a third request for an answered pair never happens (a re-add is ignored, answers are kept)
			links:AddPlayer(fakePlayer(2))
			t.expect(links:Step()).toBe(false)
		end)

		t.it("a failed request is tried again RetryAfter s later, MaxAttempts times, then 'not friends'; a rejoin asks again", function()
			local now = 0
			local web = requests({ { 1, 2 } })
			local links = FriendLinks.new({
				IsFriendsWith = web.Check,
				Clock = function(): number
					return now
				end,
				RetryAfter = 5,
				MaxAttempts = 3,
			})
			local two = fakePlayer(2)
			links:AddPlayer(fakePlayer(1))
			links:AddPlayer(two)
			web.Down = true
			t.expect(links:Step()).toBe(true) -- 1st attempt fails
			t.expect(links:AreFriends(1, 2)).toBe(false)
			t.expect(links:Step()).toBe(false) -- not due yet
			now = 4.9
			t.expect(links:Step()).toBe(false)
			now = 5
			t.expect(links:Step()).toBe(true) -- 2nd
			now = 10
			t.expect(links:Step()).toBe(true) -- 3rd: gives up
			now = 100
			t.expect(links:Step()).toBe(false)
			local stats = links:GetStats()
			t.expect(stats.Failed).toBe(3)
			t.expect(stats.GaveUp).toBe(1)
			t.expect(stats.Pending).toBe(0)
			web.Down = false
			t.expect(links:AreFriends(1, 2)).toBe(false) -- for this session
			links:RemovePlayer(two)
			links:AddPlayer(two)
			t.expect(links:Step()).toBe(true)
			t.expect(links:AreFriends(1, 2)).toBe(true)
			-- a request that throws counts as failed (and is retried)
			local throws = FriendLinks.new({
				IsFriendsWith = function(_player: any, _userId: number): boolean?
					error("web down")
				end,
				Clock = function(): number
					return now
				end,
			})
			throws:AddPlayer(fakePlayer(1))
			throws:AddPlayer(fakePlayer(2))
			t.expect(throws:Step()).toBe(true)
			t.expect(throws:GetStats().Failed).toBe(1)
			t.expect(throws:GetStats().Pending).toBe(1)
		end)

		t.it("a leaver's requests and answers go; an answer that comes after one of the pair left is dropped", function()
			local web = requests({ { 1, 2 }, { 1, 3 } })
			local links = FriendLinks.new({ IsFriendsWith = web.Check })
			local two = fakePlayer(2)
			links:AddPlayer(fakePlayer(1))
			links:AddPlayer(two)
			t.expect(links:Step()).toBe(true)
			t.expect(links:AreFriends(1, 2)).toBe(true)
			links:RemovePlayer(two)
			t.expect(links:AreFriends(1, 2)).toBe(false)
			t.expect(links:GetStats().FriendPairs).toBe(0)
			local three = fakePlayer(3)
			links:AddPlayer(three)
			t.expect(links:GetStats().Pending).toBe(1)
			links:RemovePlayer(three)
			t.expect(links:GetStats().Pending).toBe(0)
			t.expect(links:Step()).toBe(false)
			-- the pair's request is running when one of them leaves
			local racing: FriendLinks.Links? = nil
			local four = fakePlayer(4)
			local slow = FriendLinks.new({
				IsFriendsWith = function(_player: any, _userId: number): boolean?
					(racing :: FriendLinks.Links):RemovePlayer(four)
					return true
				end,
			})
			racing = slow
			slow:AddPlayer(fakePlayer(1))
			slow:AddPlayer(four)
			t.expect(slow:Step()).toBe(true)
			t.expect(slow:AreFriends(1, 4)).toBe(false)
			t.expect(slow:GetStats().FriendPairs).toBe(0)
		end)

		t.it("the background loop asks one pair per Interval and sleeps IdleInterval when nothing is due; Stop ends it", function()
			local web = requests({ { 1, 2 } })
			local waits: { number } = {}
			local links: FriendLinks.Links? = nil
			local loop = FriendLinks.new({
				IsFriendsWith = web.Check,
				Interval = 0.1,
				IdleInterval = 0.25,
				Wait = function(seconds: number)
					table.insert(waits, seconds)
					if #waits >= 5 then
						(links :: FriendLinks.Links):Stop()
					end
				end,
			})
			links = loop
			loop:AddPlayer(fakePlayer(1))
			loop:AddPlayer(fakePlayer(2))
			loop:AddPlayer(fakePlayer(3))
			loop:Start() -- the injected Wait does not yield: the loop runs here until it stops itself
			t.expect(waits).toEqual({ 0.1, 0.1, 0.1, 0.25, 0.25 }) -- three pairs asked, then idle
			t.expect(#web.Calls).toBe(3)
			t.expect(loop:AreFriends(1, 2)).toBe(true)
			loop:Start() -- a stopped loop can start again (and stops itself at once here)
			t.expect(#waits).toBe(6)
		end)

		t.it("robloxCheck: Player:IsFriendsWithAsync in a pcall; an error or a non-boolean is nil", function()
			-- (audit 2026-11-13, Lows: server_match#24) the fakes carry the Async name too (a Player has both)
			local friendOf7 = {
				IsFriendsWith = function(_self: any, userId: number): any
					return userId == 7
				end,
				IsFriendsWithAsync = function(_self: any, userId: number): any
					return userId == 7
				end,
			}
			t.expect(FriendLinks.robloxCheck(friendOf7, 7)).toBe(true)
			t.expect(FriendLinks.robloxCheck(friendOf7, 8)).toBe(false)
			t.expect(FriendLinks.robloxCheck({
				IsFriendsWith = function(): any
					error("HTTP 500")
				end,
				IsFriendsWithAsync = function(): any
					error("HTTP 500")
				end,
			}, 7)).toBeNil()
			t.expect(FriendLinks.robloxCheck({
				IsFriendsWith = function(): any
					return "yes"
				end,
				IsFriendsWithAsync = function(): any
					return "yes"
				end,
			}, 7)).toBeNil()
			t.expect(FriendLinks.robloxCheck({}, 7)).toBeNil()
		end)
	end)

	t.it("Describe: per present human (by UserId) what links it, ids only", function()
		local links = FriendLinks.new({ IsFriendsWith = requests({ { 1, 3 } }).Check })
		links:AddPlayer(fakePlayer(1, { Name = "Alice", DisplayName = "Al" }))
		links:AddPlayer(fakePlayer(2, { FollowUserId = 1 }))
		links:AddPlayer(fakePlayer(3, { PartyId = "x" }))
		while links:Step() do
		end
		local described = links:Describe()
		t.expect(described.Players["1"]).toEqual({ CameWith = {}, InParty = false, Friends = { 3 }, Together = { 2 } })
		t.expect(described.Players["2"]).toEqual({ CameWith = { 1 }, InParty = false, Friends = {}, Together = { 1 } })
		t.expect(described.Players["3"]).toEqual({ CameWith = {}, InParty = true, Friends = { 1 }, Together = {} })
		t.expect(described.Stats.FriendPairs).toBe(1)
	end)
end
