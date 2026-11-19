--!strict
--[[
	FriendSource — the friends of the humans in the server, as candidate avatars for bots (private
	helper of AvatarService, Chat 36; Documentation/WAVE_H.md §4.6, user request 2026-10-03: some bots
	wear the avatars of the human players' friends — never their names).

	  * Humans (UserId > 0) come and go with AddHuman / RemoveHuman.
	  * A paced background loop fetches each new human's friend list, one human per Interval
	    (GetFriends: Players:GetFriendsAsync, at most MaxPages pages; ONLY the numeric ids are read,
	    never a friend's username or display name). A failed request is retried after RetryAfter, at
	    most MaxAttempts times; then the human's friends are simply not used (bots keep random
	    avatars). Lists are cached per human for CacheSeconds (a rejoin within that time is free).
	  * NextCandidate(): a friend of a present human who is not in the server and not handed out yet,
	    in a shuffled order (injected Random). Release(id) makes a friend available again (the bot
	    wearing them left). (Chat 44, fresh bots every round) Friends never handed out come first; a
	    released friend comes after them, the one released longest ago first, so a round's new bots
	    avoid the looks of the previous rounds' bots while the friend lists allow.
	  * IsEligible(id): still a friend of a present human and not in the server (AvatarPool asks it
	    again when it hands a pooled look out).
	  * (audit 2026-11-13, Lows: server_meta#51) Fail(id): the friend's avatar could not be fetched; they are handed
	    out again after FailedRetryAfter, behind the friends never handed out. When a human leaves, the lists of
	    humans who are gone and older than CacheSeconds are dropped (GetStats().Held counts the lists held).
	The fetcher, random source, clock and wait are injectable (deterministic specs).
]]

local Players = game:GetService("Players")

export type FriendsFetcher = (userId: number) -> { number }? -- yields; nil = the request failed
export type Waiter = (seconds: number) -> ()

export type Options = {
	GetFriends: FriendsFetcher?, -- default: FriendSource.robloxFetcher(MaxPages, PageWait)
	Random: Random?,
	Wait: Waiter?,
	Clock: (() -> number)?,
	MaxPages: number,
	PageWait: number,
	Interval: number,
	RetryAfter: number,
	MaxAttempts: number,
	CacheSeconds: number,
	FailedRetryAfter: number?, -- (audit 2026-11-13, Lows: server_meta#51) seconds before a friend Fail reported is handed out again (nil = RetryAfter)
}

export type Stats = {
	Humans: number, -- present humans
	Lists: number, -- friend lists fetched (successful requests)
	Failed: number, -- failed friend-list requests
	Pending: number, -- humans waiting for their list
	Friends: number, -- distinct eligible friends of the present humans
	Handed: number, -- friends handed out and not released
	Held: number, -- (audit 2026-11-13, Lows: server_meta#51) friend lists in memory: present humans' and those of humans who left less than CacheSeconds ago
}

export type Source = {
	AddHuman: (self: Source, userId: number) -> (),
	RemoveHuman: (self: Source, userId: number) -> (),
	HasHumans: (self: Source) -> boolean,
	IsPresent: (self: Source, userId: number) -> boolean,
	Step: (self: Source) -> boolean,
	Start: (self: Source) -> (),
	Stop: (self: Source) -> (),
	NextCandidate: (self: Source) -> number?,
	Release: (self: Source, userId: number) -> (),
	Fail: (self: Source, userId: number) -> (), -- (audit 2026-11-13, Lows: server_meta#51)
	IsEligible: (self: Source, userId: number) -> boolean,
	GetStats: (self: Source) -> Stats,
}

local FriendSource = {}

--[[
	Reads up to `maxPages` pages of a FriendPages-like object (GetCurrentPage, IsFinished,
	AdvanceToNextPageAsync) and returns the friends' user ids. ONLY the numeric `Id` of each entry is
	read: a friend's Username / DisplayName never leave this function. Nil when the first page fails.
]]
function FriendSource.readPages(pages: any, maxPages: number, pageWait: number, pause: Waiter): { number }?
	local ids: { number } = {}
	for page = 1, math.max(maxPages, 1) do
		local okPage, items = pcall(function(): any
			return pages:GetCurrentPage()
		end)
		if not okPage or type(items) ~= "table" then
			return if page == 1 then nil else ids
		end
		for _, item in items do
			local id = if type(item) == "table" then item.Id else nil
			if type(id) == "number" and id > 0 and id == math.floor(id) then
				table.insert(ids, id)
			end
		end
		if pages.IsFinished == true or page >= maxPages then
			break
		end
		pause(pageWait)
		local okNext = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		if not okNext then
			break
		end
	end
	return ids
end

-- The real fetcher: Players:GetFriendsAsync, up to `maxPages` pages, ids only.
function FriendSource.robloxFetcher(maxPages: number, pageWait: number, wait: Waiter?): FriendsFetcher
	local pause: Waiter = wait or function(seconds: number)
		task.wait(seconds)
	end
	return function(userId: number): { number }?
		local ok, result = pcall(Players.GetFriendsAsync, Players, userId)
		if not ok or typeof(result) ~= "Instance" then
			return nil
		end
		return FriendSource.readPages(result, maxPages, pageWait, pause)
	end
end

function FriendSource.new(options: Options): Source
	assert(type(options) == "table", "FriendSource.new: options required")
	local getFriends: FriendsFetcher = options.GetFriends or FriendSource.robloxFetcher(options.MaxPages, options.PageWait, options.Wait)
	local rng = options.Random or Random.new()
	local wait: Waiter = options.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local clock = options.Clock or os.clock

	type List = { Set: { [number]: boolean }, Ids: { number }, FetchedAt: number }
	local humans: { [number]: boolean } = {}
	local lists: { [number]: List } = {}
	local pending: { number } = {}
	local attempts: { [number]: number } = {}
	local retryAt: { [number]: number } = {}
	local handed: { [number]: boolean } = {}
	local releasedAt: { [number]: number } = {} -- (Chat 44) clock() of each friend's latest release
	-- (audit 2026-11-13, Lows: server_meta#51) friends whose avatar could not be fetched (Fail) -> clock() from which they may be
	-- handed out again, and the earliest of those times (NextCandidate rebuilds the order then)
	local failedUntil: { [number]: number } = {}
	local retryDue: number? = nil
	local order: { number } = {}
	local dirty = true
	local running = false
	local generation = 0
	local stats = { Lists = 0, Failed = 0 }

	local source = {} :: Source

	local function fresh(userId: number): boolean
		local list = lists[userId]
		return list ~= nil and clock() - list.FetchedAt < options.CacheSeconds
	end

	local function eligible(userId: number): boolean
		if humans[userId] then
			return false -- in the server: a bot must never look like a present player
		end
		for human in humans do
			local list = lists[human]
			if list ~= nil and list.Set[userId] then
				return true
			end
		end
		return false
	end

	--[[
		Every eligible friend not handed out yet. NextCandidate pops from the END: (Chat 44) the friends
		never handed out sit there, shuffled (Fisher-Yates with the injected Random); before them the
		released ones, the most recently released first, so the one released longest ago is popped next.
	]]
	local function rebuild()
		dirty = false
		table.clear(order)
		-- (audit 2026-11-13, Lows: server_meta#51) a failed friend stays out of the order until its failedUntil
		local now = clock()
		retryDue = nil
		for id, due in failedUntil do
			if due <= now then
				failedUntil[id] = nil
			elseif retryDue == nil or due < (retryDue :: number) then
				retryDue = due
			end
		end
		local seen: { [number]: boolean } = {}
		local unworn: { number } = {}
		local released: { number } = {}
		local humanIds: { number } = {}
		for human in humans do
			table.insert(humanIds, human)
		end
		table.sort(humanIds) -- deterministic order before the shuffle
		for _, human in humanIds do
			local list = lists[human]
			if list ~= nil then
				for _, id in list.Ids do
					if not seen[id] and not handed[id] and not humans[id] and failedUntil[id] == nil then -- (audit 2026-11-13, Lows: server_meta#51)
						seen[id] = true
						table.insert(if releasedAt[id] ~= nil then released else unworn, id)
					end
				end
			end
		end
		for index = #unworn, 2, -1 do
			local other = rng:NextInteger(1, index)
			unworn[index], unworn[other] = unworn[other], unworn[index]
		end
		table.sort(released, function(a: number, b: number): boolean
			local atA, atB = releasedAt[a] :: number, releasedAt[b] :: number
			if atA ~= atB then
				return atA > atB
			end
			return a > b
		end)
		table.move(released, 1, #released, 1, order)
		table.move(unworn, 1, #unworn, #order + 1, order)
	end

	local function queue(userId: number)
		if table.find(pending, userId) == nil then
			table.insert(pending, userId)
		end
	end

	function source.AddHuman(_self: Source, userId: number)
		if type(userId) ~= "number" or userId <= 0 then
			return -- local test players (negative ids) have no friends
		end
		humans[userId] = true
		dirty = true
		if not fresh(userId) then
			attempts[userId] = 0
			retryAt[userId] = nil
			queue(userId)
		end
	end

	function source.RemoveHuman(_self: Source, userId: number)
		if humans[userId] then
			humans[userId] = nil
			dirty = true
		end
		local index = table.find(pending, userId)
		if index ~= nil then
			table.remove(pending, index)
		end
		-- (audit 2026-11-13, Lows: server_meta#51) nothing of a human who left stays but a list younger than CacheSeconds (a rejoin
		-- within that time is still free): older lists of humans who are gone go, so memory stays bounded on long servers
		if type(userId) == "number" then
			attempts[userId] = nil
			retryAt[userId] = nil
		end
		local now = clock()
		for human, list in lists do
			if not humans[human] and now - list.FetchedAt >= options.CacheSeconds then
				lists[human] = nil
			end
		end
	end

	function source.HasHumans(_self: Source): boolean
		return next(humans) ~= nil
	end

	function source.IsPresent(_self: Source, userId: number): boolean
		return humans[userId] == true
	end

	-- (yields in the fetcher) Fetches the first due human's friend list; true when a request was made.
	function source.Step(_self: Source): boolean
		local now = clock()
		local index = 1
		while index <= #pending do
			local userId = pending[index]
			if not humans[userId] then
				table.remove(pending, index)
			elseif (retryAt[userId] or 0) <= now then
				table.remove(pending, index)
				local ids = getFriends(userId)
				if ids ~= nil then
					local set: { [number]: boolean } = {}
					local unique: { number } = {}
					for _, id in ids do
						if not set[id] and id ~= userId then
							set[id] = true
							table.insert(unique, id)
						end
					end
					lists[userId] = { Set = set, Ids = unique, FetchedAt = clock() }
					stats.Lists += 1
					dirty = true
				else
					stats.Failed += 1
					local tries = (attempts[userId] or 0) + 1
					attempts[userId] = tries
					if tries < options.MaxAttempts and humans[userId] then
						retryAt[userId] = clock() + options.RetryAfter
						table.insert(pending, userId)
					end
				end
				return true
			else
				index += 1
			end
		end
		return false
	end

	function source.Start(self: Source)
		if running then
			return
		end
		running = true
		generation += 1
		local mine = generation
		task.spawn(function()
			while running and generation == mine do
				self:Step()
				wait(options.Interval)
			end
		end)
	end

	function source.Stop(_self: Source)
		running = false
		generation += 1
	end

	-- The next friend to dress a bot as (handed out until Release), nil when none is available.
	function source.NextCandidate(_self: Source): number?
		if dirty or (retryDue ~= nil and clock() >= (retryDue :: number)) then -- (audit 2026-11-13, Lows: server_meta#51) a failed friend is due
			rebuild()
		end
		while #order > 0 do
			local id = table.remove(order) :: number
			if not handed[id] and eligible(id) then
				handed[id] = true
				return id
			end
		end
		return nil
	end

	function source.Release(_self: Source, userId: number)
		if handed[userId] then
			handed[userId] = nil
			releasedAt[userId] = clock() -- (Chat 44) handed out again only after the friends not worn yet
			dirty = true
		end
	end

	-- (audit 2026-11-13, Lows: server_meta#51) The friend handed out could not be fetched (missing, terminated or a failed
	-- request): free again after FailedRetryAfter, then behind the friends never handed out (like a release).
	function source.Fail(_self: Source, userId: number)
		if handed[userId] then
			handed[userId] = nil
			local now = clock()
			releasedAt[userId] = now
			failedUntil[userId] = now + (options.FailedRetryAfter or options.RetryAfter)
			dirty = true
		end
	end

	function source.IsEligible(_self: Source, userId: number): boolean
		return eligible(userId)
	end

	function source.GetStats(_self: Source): Stats
		local humanCount = 0
		for _ in humans do
			humanCount += 1
		end
		local friends: { [number]: boolean } = {}
		local friendCount = 0
		for human in humans do
			local list = lists[human]
			if list ~= nil then
				for _, id in list.Ids do
					if not friends[id] and not humans[id] then
						friends[id] = true
						friendCount += 1
					end
				end
			end
		end
		local handedCount = 0
		for _ in handed do
			handedCount += 1
		end
		local held = 0 -- (audit 2026-11-13, Lows: server_meta#51)
		for _ in lists do
			held += 1
		end
		return {
			Humans = humanCount,
			Lists = stats.Lists,
			Failed = stats.Failed,
			Pending = #pending,
			Friends = friendCount,
			Handed = handedCount,
			Held = held,
		}
	end

	return source
end

return table.freeze(FriendSource)
