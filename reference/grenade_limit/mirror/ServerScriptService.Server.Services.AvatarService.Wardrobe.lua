--!strict
--[[
	Wardrobe — which real Roblox avatar each bot wears (private helper of AvatarService, Chat 36;
	Documentation/WAVE_H.md §4.6, user request 2026-10-03).

	Two AvatarPools share one look registry, so no two bots ever look the same:
	  * Random: avatars of random existing users (Chat 18B);
	  * Friends: avatars of the present humans' friends (FriendSource feeds the pool's NextId).
	While humans are in the server about Share of the bots (target = round(Share x bots)) wear
	friends' avatars; the others, and every bot whenever no friend's look is ready (no humans, no
	friends, failed requests), wear random ones. Neither pool ever hands out the avatar of a player
	who is in the server. A bot's NAME never comes from its avatar (BotIdentity makes names up); the
	wardrobe keeps only the source user's id, for the AvatarUserId record attribute (thumbnails).

	Bookkeeping per bot: TakeFriend / TakeRandom claim a look for a build in progress, Confirm (the
	template is published: the bot wears it, a previous look is freed), Abandon (the build failed or
	was cancelled: the look is freed), Remove (the bot left: what it wore or claimed is freed, so a
	friend's look can be worn by a later bot).
	(Chat 44) Prebuilt looks for the bots that register next (AvatarService LookStage): Draw takes a
	look from a pool that no bot claims yet (it stays out of the share and WearersOf until a bot wears
	it), Adopt (a registering bot wears a prebuilt look: published at once), Discard (a drawn look no
	bot wears: free again).
	Pure apart from the pools / source it is given (specs inject fakes).
]]

local AvatarPool = require(script.Parent.AvatarPool)
local FriendSource = require(script.Parent.FriendSource)

export type LookSource = "Friend" | "Random"

-- A look taken from a pool: the description to build (the builder destroys it), the user it came
-- from, and its appearance signature (to free the look later).
export type Pick = {
	Description: HumanoidDescription,
	UserId: number,
	Source: LookSource,
	Signature: string,
}

-- What a bot wears: Source "Friend" | "Random" | "Generated" | "Mannequin"; UserId for real avatars.
export type Wear = { Source: string, UserId: number?, Signature: string? }

-- A bot that could change into a friend's look (pickRedress).
export type Candidate = { Id: number, Source: string, Alive: boolean }

export type Options = {
	Random: AvatarPool.Pool?,
	Friends: AvatarPool.Pool?,
	Source: FriendSource.Source?,
	Registry: AvatarPool.Registry,
	Share: number,
}

export type Wardrobe = {
	TakeFriend: (self: Wardrobe, botId: number) -> Pick?,
	TakeRandom: (self: Wardrobe, botId: number, timeout: number) -> Pick?,
	Confirm: (self: Wardrobe, botId: number, pick: Pick?, fallbackSource: string?) -> (),
	Abandon: (self: Wardrobe, botId: number, pick: Pick) -> (),
	Remove: (self: Wardrobe, botId: number) -> (),
	GetWear: (self: Wardrobe, botId: number) -> Wear?,
	WearersOf: (self: Wardrobe, userId: number) -> { number },
	FriendSlots: (self: Wardrobe) -> number,
	WantsFriend: (self: Wardrobe, botCount: number) -> boolean,
	HasFriendLook: (self: Wardrobe) -> boolean,
	SetShare: (self: Wardrobe, share: number) -> (),
	GetShare: (self: Wardrobe) -> number,
	-- (Chat 44) prebuilt looks
	Draw: (self: Wardrobe, source: LookSource, timeout: number) -> Pick?,
	Adopt: (self: Wardrobe, botId: number, pick: Pick) -> (),
	Discard: (self: Wardrobe, pick: Pick) -> (),
}

local Wardrobe = {}

-- Bots that should wear friends' avatars: round(share x bots), within 0..bots.
function Wardrobe.target(botCount: number, share: number): number
	if botCount <= 0 or share <= 0 then
		return 0
	end
	return math.clamp(math.floor(botCount * math.min(share, 1) + 0.5), 0, botCount)
end

local SOURCE_RANK: { [string]: number } = { Mannequin = 0, Generated = 0, Random = 1 }

--[[
	The bot whose look changes next to reach the friends' share: generated / mannequin looks before
	random ones, dead bots first (the change is unseen), then the lowest id. Bots already wearing a
	friend's look are never picked.
]]
function Wardrobe.pickRedress(candidates: { Candidate }): number?
	local best: Candidate? = nil
	for _, candidate in candidates do
		local rank = SOURCE_RANK[candidate.Source]
		if rank == nil then
			continue -- "Friend" (or unknown): never re-dressed for the share
		end
		local current = best
		if current == nil then
			best = candidate
			continue
		end
		local currentRank = SOURCE_RANK[current.Source] :: number
		if rank ~= currentRank then
			if rank < currentRank then
				best = candidate
			end
		elseif candidate.Alive ~= current.Alive then
			if not candidate.Alive then
				best = candidate
			end
		elseif candidate.Id < current.Id then
			best = candidate
		end
	end
	return if best then best.Id else nil
end

function Wardrobe.new(options: Options): Wardrobe
	assert(type(options) == "table" and type(options.Registry) == "table", "Wardrobe.new: options.Registry required")
	local registry = options.Registry
	local share = options.Share
	local wear: { [number]: Wear } = {}
	local claims: { [number]: Pick } = {}

	local self = {} :: Wardrobe

	-- Frees a look: the signature for every pool, the friend for FriendSource.
	local function free(source: string, userId: number?, signature: string?)
		if signature ~= nil then
			AvatarPool.releaseLook(registry, signature)
		end
		if source == "Friend" and userId ~= nil and options.Source ~= nil then
			(options.Source :: FriendSource.Source):Release(userId)
		end
	end

	local function claim(botId: number, description: HumanoidDescription?, userId: number?, source: LookSource): Pick?
		if description == nil or userId == nil then
			return nil
		end
		local previous = claims[botId]
		if previous ~= nil then
			free(previous.Source, previous.UserId, previous.Signature)
		end
		local pick: Pick = {
			Description = description,
			UserId = userId,
			Source = source,
			Signature = AvatarPool.signature(description),
		}
		claims[botId] = pick
		return pick
	end

	-- A friend's look ready right now (never yields); nil when none is pooled.
	function self.TakeFriend(_self: Wardrobe, botId: number): Pick?
		local pool = options.Friends
		if pool == nil then
			return nil
		end
		local description, userId = pool:Take()
		return claim(botId, description, userId, "Friend")
	end

	-- (yields) A random real avatar, waiting up to `timeout` seconds; nil when the pool has none.
	function self.TakeRandom(_self: Wardrobe, botId: number, timeout: number): Pick?
		local pool = options.Random
		if pool == nil then
			return nil
		end
		local description, userId = pool:TakeAsync(timeout)
		return claim(botId, description, userId, "Random")
	end

	-- The bot's template is published: it wears `pick` (nil: a generated / mannequin look).
	function self.Confirm(_self: Wardrobe, botId: number, pick: Pick?, fallbackSource: string?)
		local previous = wear[botId]
		if previous ~= nil and (pick == nil or previous.Signature ~= pick.Signature) then
			free(previous.Source, previous.UserId, previous.Signature)
		end
		if pick ~= nil and claims[botId] == pick then
			claims[botId] = nil
		end
		if pick ~= nil then
			wear[botId] = { Source = pick.Source, UserId = pick.UserId, Signature = pick.Signature }
		else
			wear[botId] = { Source = fallbackSource or "Generated", UserId = nil, Signature = nil }
		end
	end

	-- The build from `pick` failed or was cancelled: the look is free again. Only a pick the bot still
	-- claims is freed (a confirmed one is worn; Remove already freed the claims of a bot that left,
	-- and the look may have been handed to another bot since).
	function self.Abandon(_self: Wardrobe, botId: number, pick: Pick)
		if claims[botId] ~= pick then
			return
		end
		claims[botId] = nil
		free(pick.Source, pick.UserId, pick.Signature)
	end

	-- The bot left: everything it wore or claimed is free again.
	function self.Remove(_self: Wardrobe, botId: number)
		local claimed = claims[botId]
		if claimed ~= nil then
			claims[botId] = nil
			free(claimed.Source, claimed.UserId, claimed.Signature)
		end
		local worn = wear[botId]
		if worn ~= nil then
			wear[botId] = nil
			free(worn.Source, worn.UserId, worn.Signature)
		end
	end

	function self.GetWear(_self: Wardrobe, botId: number): Wear?
		local worn = wear[botId]
		return if worn then table.clone(worn) else nil
	end

	-- Bots wearing (or about to wear) the avatar of `userId`.
	function self.WearersOf(_self: Wardrobe, userId: number): { number }
		local ids: { number } = {}
		for botId, worn in wear do
			if worn.UserId == userId then
				table.insert(ids, botId)
			end
		end
		for botId, claimed in claims do
			if claimed.UserId == userId and table.find(ids, botId) == nil then
				table.insert(ids, botId)
			end
		end
		table.sort(ids)
		return ids
	end

	-- Bots wearing a friend's look or with one claimed (a bot switching away from a friend's look to
	-- a random one no longer counts).
	function self.FriendSlots(_self: Wardrobe): number
		local count = 0
		for botId, worn in wear do
			local claimed = claims[botId]
			if worn.Source == "Friend" and (claimed == nil or claimed.Source == "Friend") then
				count += 1
			end
		end
		for botId, claimed in claims do
			local worn = wear[botId]
			if claimed.Source == "Friend" and (worn == nil or worn.Source ~= "Friend") then
				count += 1
			end
		end
		return count
	end

	-- True while humans are present and fewer bots than the share wear friends' looks.
	function self.WantsFriend(this: Wardrobe, botCount: number): boolean
		local source = options.Source
		if source == nil or options.Friends == nil or not source:HasHumans() then
			return false
		end
		return this:FriendSlots() < Wardrobe.target(botCount, share)
	end

	function self.HasFriendLook(_self: Wardrobe): boolean
		local pool = options.Friends
		return pool ~= nil and pool:Size() > 0
	end

	function self.SetShare(_self: Wardrobe, value: number)
		assert(type(value) == "number" and value >= 0 and value <= 1, "Wardrobe:SetShare: share must be 0..1")
		share = value
	end

	function self.GetShare(_self: Wardrobe): number
		return share
	end

	--[[
		(Chat 44, yields for Random) A look for a prebuilt template that no bot wears yet: a friend's
		ready right now, or a random one (waiting up to `timeout` seconds). Nil when the pool has none.
		Its signature is taken (no other look can match it) until Adopt or Discard.
	]]
	function self.Draw(_self: Wardrobe, source: LookSource, timeout: number): Pick?
		local pool = if source == "Friend" then options.Friends else options.Random
		if pool == nil then
			return nil
		end
		local description: HumanoidDescription?, userId: number?
		if source == "Friend" then
			description, userId = pool:Take()
		else
			description, userId = pool:TakeAsync(timeout)
		end
		if description == nil or userId == nil then
			return nil
		end
		return {
			Description = description,
			UserId = userId,
			Source = source,
			Signature = AvatarPool.signature(description),
		}
	end

	-- (Chat 44) A registering bot wears the prebuilt look `pick` (its template is published at once).
	function self.Adopt(_self: Wardrobe, botId: number, pick: Pick)
		local previous = wear[botId]
		if previous ~= nil and previous.Signature ~= pick.Signature then
			free(previous.Source, previous.UserId, previous.Signature)
		end
		wear[botId] = { Source = pick.Source, UserId = pick.UserId, Signature = pick.Signature }
	end

	-- (Chat 44) A drawn look no bot wears (its build failed, or the prebuilt look was dropped): free again.
	function self.Discard(_self: Wardrobe, pick: Pick)
		free(pick.Source, pick.UserId, pick.Signature)
	end

	return self
end

return table.freeze(Wardrobe)
