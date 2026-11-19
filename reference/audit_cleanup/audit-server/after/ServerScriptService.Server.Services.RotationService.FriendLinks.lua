--!strict
--[[
	FriendLinks — which humans in the server count as friends for the deploy's team pick (Chat 47; owner request
	2026-10-05: "Friends who join together should be kept on the same team"). Private helper of RotationService.

	Two humans present in the server are friends when
	  * they CAME TOGETHER — known at the join, no web call: one followed the other into the server
	    (Player.FollowUserId), both are in the same Roblox party (Player.PartyId), or they were teleported in
	    together (Player:GetJoinData().Members). A group that came together is one group (C followed B who
	    followed A: A and C are together too; B and C who both followed A stay together after A left: a claim
	    lives as long as the one who made it is present); or
	  * they are ROBLOX FRIENDS: Player:IsFriendsWithAsync(otherUserId), asked once per pair of humans present, in a
	    paced background queue that starts when the second of the two joins (pcall; a failed request is tried
	    again RETRY_AFTER s later, at most MAX_ATTEMPTS times; then "not friends" for this session). Friendship
	    is not transitive (a friend's friend is not a friend).
	AreFriends answers from what is known at that moment and never yields: a request still pending, or one that
	failed, counts as "not friends" (a deploy never waits for the web).
	Test players (UserId <= 0, Studio "Clients and Servers") are never asked about; they can still come together.
	Only the numeric ids are read (never a name). The friendship request, the clock and the wait are injectable
	(deterministic specs).
	Owner: Chat 47.
]]

export type FriendCheck = (player: any, userId: number) -> boolean? -- yields; nil = the request failed
export type Waiter = (seconds: number) -> ()

export type Options = {
	IsFriendsWith: FriendCheck?, -- default: FriendLinks.robloxCheck
	Wait: Waiter?,
	Clock: (() -> number)?,
	Interval: number?, -- seconds between two friendship requests (INTERVAL)
	IdleInterval: number?, -- seconds the loop sleeps when no request is due (IDLE_INTERVAL)
	RetryAfter: number?, -- RETRY_AFTER
	MaxAttempts: number?, -- MAX_ATTEMPTS
}

export type Stats = {
	Players: number, -- humans present
	Pending: number, -- friendship requests still to make
	Asked: number, -- requests made (answered or failed)
	Failed: number, -- requests that failed
	GaveUp: number, -- pairs left "not friends" after MaxAttempts failed requests
	FriendPairs: number, -- pairs of present humans who are Roblox friends
	CameWith: number, -- came-together claims of present humans (followed / teleported with)
	InParty: number, -- present humans in a Roblox party
}

export type Links = {
	AddPlayer: (self: Links, player: any) -> (),
	RemovePlayer: (self: Links, player: any) -> (),
	AreFriends: (self: Links, a: number, b: number) -> boolean,
	CameTogether: (self: Links, a: number, b: number) -> boolean,
	Step: (self: Links) -> boolean,
	Start: (self: Links) -> (),
	Stop: (self: Links) -> (),
	GetStats: (self: Links) -> Stats,
	Describe: (self: Links) -> { [string]: any },
}

local FriendLinks = {}

-- Seconds between two friendship requests: a joiner's pairs are all asked within a second or two of its join.
local INTERVAL = 0.1
-- Seconds the background loop sleeps while no request is due.
local IDLE_INTERVAL = 0.25
-- Seconds before a failed request is tried again, and the requests per pair before it stays "not friends".
local RETRY_AFTER = 5
local MAX_ATTEMPTS = 3

local function isWhole(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > -math.huge and value < math.huge
end

-- One key per unordered pair of users.
local function pairKey(a: number, b: number): string
	if a > b then
		a, b = b, a
	end
	return tostring(a) .. ":" .. tostring(b)
end

-- A field of a Player (or of a test double); nil when it is missing or cannot be read.
local function read(player: any, field: string): any
	local ok, value = pcall(function(): any
		return player[field]
	end)
	return if ok then value else nil
end

-- The users teleported in together with the player (Player:GetJoinData().Members); never nil.
local function joinMembers(player: any): { number }
	local ok, data = pcall(function(): any
		return player:GetJoinData()
	end)
	local list: { number } = {}
	if ok and type(data) == "table" and type(data.Members) == "table" then
		for _, id in data.Members do
			if isWhole(id) then
				table.insert(list, id)
			end
		end
	end
	return list
end

--[[
	The real request: Player:IsFriendsWithAsync(userId) in a pcall. True / false, or nil when it failed (the web or
	the call). Yields.
]]
function FriendLinks.robloxCheck(player: any, userId: number): boolean?
	local ok, result = pcall(function(): any
		return player:IsFriendsWithAsync(userId) -- (audit 2026-11-13, Lows: server_match#24) its current name
	end)
	return if ok and type(result) == "boolean" then result else nil
end

function FriendLinks.new(options: Options?): Links
	local opts: Options = options or {}
	local check: FriendCheck = opts.IsFriendsWith or FriendLinks.robloxCheck
	local wait: Waiter = opts.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local clock = opts.Clock or os.clock
	local interval = opts.Interval or INTERVAL
	local idleInterval = opts.IdleInterval or IDLE_INTERVAL
	local retryAfter = opts.RetryAfter or RETRY_AFTER
	local maxAttempts = math.max(1, opts.MaxAttempts or MAX_ATTEMPTS)

	type Member = {
		Player: any,
		Party: string?, -- the Roblox party it is in (nil: none)
		CameWith: { [number]: boolean }, -- users it followed / was teleported in with
	}
	type Request = { Asker: number, Other: number, Attempts: number, RetryAt: number }

	local members: { [number]: Member } = {}
	local requests: { [string]: Request } = {}
	local order: { string } = {} -- request keys, oldest first
	local friends: { [number]: { [number]: boolean } } = {} -- answered pairs, both directions (true: friends)
	local stats = { Asked = 0, Failed = 0, GaveUp = 0 }
	local running = false
	local generation = 0

	local links = {} :: Links

	-- Users linked to `userId` by coming together: its own claims, those who claim it, its party.
	local function neighbours(userId: number, visit: (number) -> ())
		local member = members[userId]
		if member ~= nil then
			for id in member.CameWith do
				visit(id)
			end
			local party = member.Party
			if party ~= nil then
				for otherId, other in members do
					if otherId ~= userId and other.Party == party then
						visit(otherId)
					end
				end
			end
		end
		for otherId, other in members do
			if other.CameWith[userId] then
				visit(otherId)
			end
		end
	end

	-- Whether `a` and `b` belong to one group that came together (through absent members too).
	local function together(a: number, b: number): boolean
		local seen: { [number]: boolean } = { [a] = true }
		local frontier: { number } = { a }
		local found = false
		local function visit(id: number)
			if id == b then
				found = true
			elseif not seen[id] then
				seen[id] = true
				table.insert(frontier, id)
			end
		end
		while #frontier > 0 and not found do
			neighbours(table.remove(frontier) :: number, visit)
		end
		return found
	end

	local function remember(a: number, b: number, result: boolean)
		local ofA = friends[a] or {}
		friends[a] = ofA
		ofA[b] = result
		local ofB = friends[b] or {}
		friends[b] = ofB
		ofB[a] = result
	end

	local function request(asker: number, other: number)
		local key = pairKey(asker, other)
		local known = friends[asker]
		if requests[key] ~= nil or (known ~= nil and known[other] ~= nil) then
			return
		end
		requests[key] = { Asker = asker, Other = other, Attempts = 0, RetryAt = -math.huge }
		table.insert(order, key)
	end

	-- A user left: its requests and answers go (a rejoin asks again); claims of others that name it stay.
	local function forget(userId: number)
		members[userId] = nil
		local index = 1
		while index <= #order do
			local key = order[index]
			local pending = requests[key]
			if pending == nil or pending.Asker == userId or pending.Other == userId then
				requests[key] = nil
				table.remove(order, index)
			else
				index += 1
			end
		end
		local known = friends[userId]
		if known ~= nil then
			for otherId in known do
				local ofOther = friends[otherId]
				if ofOther ~= nil then
					ofOther[userId] = nil
				end
			end
			friends[userId] = nil
		end
	end

	--[[
		A human joined: what it came with is read at once (FollowUserId, PartyId, GetJoinData().Members; each in a
		pcall); a friendship request is queued for every pair it forms with the humans present (real accounts
		only). A player added twice is ignored.
	]]
	function links.AddPlayer(_self: Links, player: any)
		local userId = read(player, "UserId")
		if not isWhole(userId) or members[userId] ~= nil then
			return
		end
		local cameWith: { [number]: boolean } = {}
		local follow = read(player, "FollowUserId")
		if isWhole(follow) and follow ~= 0 and follow ~= userId then
			cameWith[follow] = true
		end
		for _, id in joinMembers(player) do
			if id ~= userId and id ~= 0 then
				cameWith[id] = true
			end
		end
		local party = read(player, "PartyId")
		members[userId] = {
			Player = player,
			Party = if type(party) == "string" and party ~= "" then party else nil,
			CameWith = cameWith,
		}
		if userId > 0 then
			local others: { number } = {}
			for otherId in members do
				if otherId ~= userId and otherId > 0 then
					table.insert(others, otherId)
				end
			end
			table.sort(others) -- a stable request order
			for _, otherId in others do
				request(userId, otherId)
			end
		end
	end

	function links.RemovePlayer(_self: Links, player: any)
		local userId = read(player, "UserId")
		if isWhole(userId) then
			forget(userId)
		end
	end

	-- Friends for the team pick: both present and came together, or Roblox friends (answered). Never yields.
	function links.AreFriends(_self: Links, a: number, b: number): boolean
		if a == b or members[a] == nil or members[b] == nil then
			return false
		end
		local known = friends[a]
		if known ~= nil and known[b] == true then
			return true
		end
		return together(a, b)
	end

	-- Both present and in one group that came together (follow / party / teleport). Never yields.
	function links.CameTogether(_self: Links, a: number, b: number): boolean
		if a == b or members[a] == nil or members[b] == nil then
			return false
		end
		return together(a, b)
	end

	--[[
		Makes the oldest due friendship request (yields in it); true when a request was made. Pairs that came
		together, or of which one left, are dropped without a request.
	]]
	function links.Step(_self: Links): boolean
		local now = clock()
		local index = 1
		while index <= #order do
			local key = order[index]
			local pending = requests[key]
			if pending == nil then
				table.remove(order, index)
			elseif pending.RetryAt > now then
				index += 1
			else
				table.remove(order, index)
				requests[key] = nil
				local asker = members[pending.Asker]
				if asker ~= nil and members[pending.Other] ~= nil and not together(pending.Asker, pending.Other) then
					stats.Asked += 1
					local called, result = pcall(check, asker.Player, pending.Other)
					local answer: boolean? = if called and type(result) == "boolean" then result else nil
					if members[pending.Asker] == nil or members[pending.Other] == nil then
						return true -- one of them left while it was asked
					end
					if answer == nil then
						stats.Failed += 1
						pending.Attempts += 1
						if pending.Attempts < maxAttempts then
							pending.RetryAt = clock() + retryAfter
							requests[key] = pending
							table.insert(order, key)
						else
							stats.GaveUp += 1
						end
					else
						remember(pending.Asker, pending.Other, answer)
					end
					return true
				end
			end
		end
		return false
	end

	-- The paced background loop (a request every Interval s while some are due).
	function links.Start(self: Links)
		if running then
			return
		end
		running = true
		generation += 1
		local mine = generation
		task.spawn(function()
			while running and generation == mine do
				local asked = self:Step()
				wait(if asked then interval else idleInterval)
			end
		end)
	end

	function links.Stop(_self: Links)
		running = false
		generation += 1
	end

	function links.GetStats(_self: Links): Stats
		local present, claims, inParty, friendPairs = 0, 0, 0, 0
		for userId, member in members do
			present += 1
			for _ in member.CameWith do
				claims += 1
			end
			if member.Party ~= nil then
				inParty += 1
			end
			local known: { [number]: boolean } = friends[userId] or {}
			for otherId, yes in known do
				if yes and otherId > userId and members[otherId] ~= nil then
					friendPairs += 1
				end
			end
		end
		local pending = 0
		for _ in requests do
			pending += 1
		end
		return {
			Players = present,
			Pending = pending,
			Asked = stats.Asked,
			Failed = stats.Failed,
			GaveUp = stats.GaveUp,
			FriendPairs = friendPairs,
			CameWith = claims,
			InParty = inParty,
		}
	end

	-- Diagnostics (Studio DevBridge "Friends"): per present human (by UserId) what links it.
	function links.Describe(self: Links): { [string]: any }
		local players: { [string]: any } = {}
		for userId, member in members do
			local claims: { number } = {}
			for id in member.CameWith do
				table.insert(claims, id)
			end
			table.sort(claims)
			local friendIds: { number } = {}
			local known: { [number]: boolean } = friends[userId] or {}
			for id, yes in known do
				if yes then
					table.insert(friendIds, id)
				end
			end
			table.sort(friendIds)
			local group: { number } = {}
			for otherId in members do
				if otherId ~= userId and together(userId, otherId) then
					table.insert(group, otherId)
				end
			end
			table.sort(group)
			players[tostring(userId)] = {
				CameWith = claims,
				InParty = member.Party ~= nil,
				Friends = friendIds,
				Together = group,
			}
		end
		return { Players = players, Stats = self:GetStats() }
	end

	return links
end

return table.freeze(FriendLinks)
