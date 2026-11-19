--!strict
--[[
	AvatarPool — random REAL Roblox avatars for bots (private helper of AvatarService, Chat 18B; user
	request 2026-09-30: bots must look like random Roblox characters, not default avatars). Chat 36
	(wave H) reuses it for the avatars of the human players' friends (a second pool fed by
	FriendSource through `NextId`).

	A background loop keeps up to `Target` HumanoidDescriptions prefetched
	(Players:GetHumanoidDescriptionFromUserIdAsync(id)), paced at one request every `Interval` seconds. The
	ids are random existing-user ids, or the ones `NextId` supplies (nil = nothing to fetch right now,
	not a failure). Skipped (and simply retried with another id):
	  * failed ids (missing / terminated users);
	  * blank looks: no accessories at all (rigid or layered) — the default and starter avatars;
	  * duplicate looks: the same APPEARANCE signature (accessory + layered clothing + classic clothing +
	    body part + face asset ids + body colours) as any look already pooled or handed out — two
	    users wearing the same outfit must never give two identical bots;
	  * common outfits: an OUTFIT (accessory + clothing asset ids, ignoring colours) worn by a second
	    user is a popular starter / free outfit (e.g. the "bacon hair" default); it is skipped from then
	    on and pooled copies are evicted. Known starter outfits are common from the start.
	Pools may share one `Registry` (looks, outfits, common outfits), so the random and the friends'
	pools never hand out the same look either. A look is free again only through Registry release
	(AvatarService releases a friend's look when the bot wearing it leaves).
	After `OfflineAfter` consecutive failures the pool is "offline" (e.g. no web access) and retries only
	every `OfflineInterval` seconds; callers then fall back to generated avatars.
	Every description is handed out once (Take / TakeAsync, with the id of the user it came from: for
	AvatarUserId thumbnails, never for names). `Accept(userId)` is asked before a request and again at
	hand-out time (a user who joined the server, a friend whose human left): refused entries are dropped.
	(2026-11-06, live audit) `Vet`, when given, runs on every fetched look that isn't blank, before it is
	compared or pooled. AvatarService's AssetVetting uses it to remove broken catalog items. It runs in
	this background loop, never on a bot's spawn path. A look it leaves blank is skipped.
	The fetcher, random source and wait function are injectable (deterministic specs).
]]

local Players = game:GetService("Players")

export type Fetcher = (userId: number) -> HumanoidDescription? -- yields; nil = no usable answer
export type Waiter = (seconds: number) -> ()

-- Shared bookkeeping of looks (AvatarPool.newRegistry): appearance signatures pooled or worn,
-- the distinct users seen wearing each outfit, and the outfits known to be common.
export type Registry = {
	Looks: { [string]: boolean },
	OutfitUsers: { [string]: { [number]: boolean } },
	Common: { [string]: boolean },
}

export type Options = {
	Fetch: Fetcher?,
	Random: Random?,
	Wait: Waiter?,
	MinUserId: number,
	MaxUserId: number,
	Target: number, -- descriptions kept ready
	Interval: number, -- seconds between requests
	OfflineAfter: number, -- consecutive failures before the pool counts as offline
	OfflineInterval: number, -- seconds between requests while offline
	NextId: (() -> number?)?, -- (Chat 36) candidate ids instead of random ones; nil = none right now
	Accept: ((userId: number) -> boolean)?, -- (Chat 36) may this user's look be fetched / handed out?
	Registry: Registry?, -- (Chat 36) shared with other pools (default: a private one)
	Vet: ((description: HumanoidDescription) -> ())?, -- (2026-11-06) removes broken items in place (may yield)
}

export type Stats = {
	Fetched: number,
	Failed: number,
	Blank: number,
	Duplicate: number,
	Common: number,
	Handed: number,
	Dropped: number, -- (Chat 36) pooled looks discarded at hand-out (common by then, or not accepted)
	Ready: number,
	Offline: boolean,
}

export type Pool = {
	Step: (self: Pool) -> boolean,
	Start: (self: Pool) -> (),
	Stop: (self: Pool) -> (),
	Take: (self: Pool) -> (HumanoidDescription?, number?),
	TakeAsync: (self: Pool, timeout: number) -> (HumanoidDescription?, number?),
	Size: (self: Pool) -> number,
	IsOffline: (self: Pool) -> boolean,
	GetStats: (self: Pool) -> Stats,
}

local AvatarPool = {}

local LEGACY_ACCESSORY_PROPERTIES = require(script.Parent.AssetVetting).LegacyAccessoryProperties -- (audit 2026-11-12, modular) the one list: AssetVetting
local CLOTHING_PROPERTIES = { "Shirt", "Pants", "GraphicTShirt" }
local BODY_PROPERTIES = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face" }
local COLOR_PROPERTIES = { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }

-- Outfits so common among new accounts that they never count as a random character's look: the
-- classic default ("bacon hair": Pal Hair + Blue and Black Motorcycle Shirt + Dark Green Jeans).
AvatarPool.KnownStarterOutfits = table.freeze({
	"63690008|144076358|144076760|0",
})

-- The real fetcher: pcall'd, only HumanoidDescriptions count.
function AvatarPool.fetchFromRoblox(userId: number): HumanoidDescription?
	local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- (audit 2026-11-13, round 5: server_meta#53)
	if ok and typeof(result) == "Instance" and (result :: Instance):IsA("HumanoidDescription") then
		return result :: HumanoidDescription
	end
	return nil
end

-- Every accessory asset id (rigid and layered, modern list and legacy properties), sorted, unique.
function AvatarPool.accessoryIds(description: HumanoidDescription): { number }
	local set: { [number]: boolean } = {}
	local ok, list = pcall(function()
		return description:GetAccessories(true)
	end)
	if ok and type(list) == "table" then
		for _, entry in list do
			local id = if type(entry) == "table" then entry.AssetId else nil
			if type(id) == "number" and id > 0 then
				set[id] = true
			end
		end
	end
	for _, property in LEGACY_ACCESSORY_PROPERTIES do
		local value = (description :: any)[property]
		if type(value) == "string" then
			for token in string.gmatch(value, "%d+") do
				local id = tonumber(token)
				if id ~= nil and id > 0 then
					set[id] = true
				end
			end
		end
	end
	local ids: { number } = {}
	for id in set do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- A default / starter look: no accessories at all (rigid or layered clothing).
function AvatarPool.isBlank(description: HumanoidDescription): boolean
	return #AvatarPool.accessoryIds(description) == 0
end

local function joinIds(ids: { number }): string
	local parts: { string } = {}
	for _, id in ids do
		table.insert(parts, tostring(id))
	end
	return table.concat(parts, ",")
end

-- What the character WEARS: accessory and classic clothing asset ids (colours and body ignored).
function AvatarPool.outfit(description: HumanoidDescription): string
	local target = description :: any
	local parts = { joinIds(AvatarPool.accessoryIds(description)) }
	for _, property in CLOTHING_PROPERTIES do
		table.insert(parts, tostring(target[property] or 0))
	end
	return table.concat(parts, "|")
end

-- How the character LOOKS: the outfit plus body part / face asset ids and body colours.
function AvatarPool.signature(description: HumanoidDescription): string
	local target = description :: any
	local parts = { AvatarPool.outfit(description) }
	for _, property in BODY_PROPERTIES do
		table.insert(parts, tostring(target[property] or 0))
	end
	for _, property in COLOR_PROPERTIES do
		local color = target[property]
		table.insert(parts, if typeof(color) == "Color3" then (color :: Color3):ToHex() else "-")
	end
	return table.concat(parts, "|")
end

-- (Chat 36) A look registry several pools can share; known starter outfits are common from the start.
function AvatarPool.newRegistry(): Registry
	local registry: Registry = { Looks = {}, OutfitUsers = {}, Common = {} }
	for _, outfit in AvatarPool.KnownStarterOutfits do
		registry.Common[outfit] = true
	end
	return registry
end

-- (Chat 36) Frees a look handed out earlier (its wearer left): the same look may be handed out again.
function AvatarPool.releaseLook(registry: Registry, signature: string)
	registry.Looks[signature] = nil
end

function AvatarPool.new(options: Options): Pool
	assert(type(options) == "table", "AvatarPool.new: options required")
	assert(options.MinUserId >= 1 and options.MaxUserId > options.MinUserId, "AvatarPool.new: bad user id range")
	local fetch: Fetcher = options.Fetch or AvatarPool.fetchFromRoblox
	local rng = options.Random or Random.new()
	local wait: Waiter = options.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local nextId = options.NextId
	local accept = options.Accept
	local registry: Registry = options.Registry or AvatarPool.newRegistry()
	type Entry = { Description: HumanoidDescription, Outfit: string, UserId: number }
	local ready: { Entry } = {}
	local seenIds: { [number]: boolean } = {}
	local looks = registry.Looks
	local common = registry.Common
	local running = false
	local generation = 0
	local failures = 0
	local stats = { Fetched = 0, Failed = 0, Blank = 0, Duplicate = 0, Common = 0, Handed = 0, Dropped = 0 }

	local pool = {} :: Pool

	local function randomUnseenId(): number
		for _ = 1, 8 do
			local id = rng:NextInteger(options.MinUserId, options.MaxUserId)
			if not seenIds[id] then
				return id
			end
		end
		return rng:NextInteger(options.MinUserId, options.MaxUserId)
	end

	-- An outfit worn by a second user is common: skip it from now on and evict pooled copies.
	local function markCommon(outfit: string)
		common[outfit] = true
		for index = #ready, 1, -1 do
			if ready[index].Outfit == outfit then
				looks[AvatarPool.signature(ready[index].Description)] = nil
				ready[index].Description:Destroy()
				table.remove(ready, index)
			end
		end
	end

	-- Distinct users seen wearing `outfit` (the same user fetched again does not make it common).
	local function countWearer(outfit: string, userId: number): number
		local users = registry.OutfitUsers[outfit]
		if users == nil then
			users = {}
			registry.OutfitUsers[outfit] = users
		end
		(users :: { [number]: boolean })[userId] = true
		local count = 0
		for _ in users :: { [number]: boolean } do
			count += 1
		end
		return count
	end

	-- (yields in the fetcher) One request if the pool is below Target; true when a look was added.
	function pool.Step(_self: Pool): boolean
		if #ready >= options.Target then
			return false
		end
		local id: number
		if nextId ~= nil then
			local candidate = nextId()
			if candidate == nil then
				return false -- nothing to fetch right now (not a failure)
			end
			id = candidate
		else
			id = randomUnseenId()
		end
		seenIds[id] = true
		if accept ~= nil and not accept(id) then
			return false
		end
		local description = fetch(id)
		if description == nil then
			stats.Failed += 1
			failures += 1
			return false
		end
		failures = 0
		if AvatarPool.isBlank(description) then
			stats.Blank += 1
			description:Destroy()
			return false
		end
		-- (2026-11-06, live audit) broken items leave the look before it is compared or pooled
		local vet = options.Vet
		if vet ~= nil then
			vet(description)
			if AvatarPool.isBlank(description) then
				stats.Blank += 1
				description:Destroy()
				return false
			end
		end
		local outfit = AvatarPool.outfit(description)
		if countWearer(outfit, id) >= 2 and not common[outfit] then
			markCommon(outfit)
		end
		if common[outfit] then
			stats.Common += 1
			description:Destroy()
			return false
		end
		local signature = AvatarPool.signature(description)
		if looks[signature] then
			stats.Duplicate += 1
			description:Destroy()
			return false
		end
		looks[signature] = true
		stats.Fetched += 1
		table.insert(ready, { Description = description, Outfit = outfit, UserId = id })
		return true
	end

	function pool.Start(self: Pool)
		if running then
			return
		end
		running = true
		generation += 1
		local mine = generation
		task.spawn(function()
			while running and generation == mine do
				if #ready < options.Target then
					self:Step()
				end
				wait(if failures >= options.OfflineAfter then options.OfflineInterval else options.Interval)
			end
		end)
	end

	function pool.Stop(_self: Pool)
		running = false
		generation += 1
	end

	-- Hands out a pooled description (oldest first) and the id of the user it came from; nil when
	-- none is ready. Entries that became common or are no longer accepted are dropped on the way.
	function pool.Take(_self: Pool): (HumanoidDescription?, number?)
		while #ready > 0 do
			local entry = table.remove(ready, 1) :: Entry
			if common[entry.Outfit] or (accept ~= nil and not accept(entry.UserId)) then
				looks[AvatarPool.signature(entry.Description)] = nil
				entry.Description:Destroy()
				stats.Dropped += 1
				continue
			end
			stats.Handed += 1
			return entry.Description, entry.UserId
		end
		return nil, nil
	end

	-- (yields) Waits up to `timeout` seconds for a description; gives up early while offline.
	function pool.TakeAsync(self: Pool, timeout: number): (HumanoidDescription?, number?)
		local deadline = os.clock() + timeout
		while true do
			local description, userId = self:Take()
			if description ~= nil then
				return description, userId
			end
			if os.clock() >= deadline or failures >= options.OfflineAfter or not running then
				return nil, nil
			end
			task.wait(0.2)
		end
	end

	function pool.Size(_self: Pool): number
		return #ready
	end

	function pool.IsOffline(_self: Pool): boolean
		return failures >= options.OfflineAfter
	end

	function pool.GetStats(_self: Pool): Stats
		return {
			Fetched = stats.Fetched,
			Failed = stats.Failed,
			Blank = stats.Blank,
			Duplicate = stats.Duplicate,
			Common = stats.Common,
			Handed = stats.Handed,
			Dropped = stats.Dropped,
			Ready = #ready,
			Offline = failures >= options.OfflineAfter,
		}
	end

	return pool
end

return table.freeze(AvatarPool)
