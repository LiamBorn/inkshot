--!strict
--[[
	InventoryController.Flow — the Inventory controller's pure rules (InkShot Inventory build, helper C2, 2026-10-13;
	reference/inventory/build/CONTRACT.md "C2", PLAN.md §3, §6). No Instances, no clocks of its own: the controller
	passes the times in, so the spec (Tests/Inventory/InventoryController.spec) checks every rule without Studio state.

	  Flow.readView(view) -> Synced          the profile view (PlayerDataSync) as the Inventory needs it; missing fields
	                                         are tolerated (Crates / Consumables nil = "the view has none yet")
	  Flow.merge(synced, fake?) -> Synced    the Studio DevBridge "FakeData" laid over the synced view
	  Flow.newTracker() -> Tracker           NEW = items whose count rose since the join (a session baseline)
	  Flow.observe(tracker, kind, counts?) -> boolean   a view's counts ("Crate" | "Consumable"): the first one is the
	                                         baseline; a rise marks NEW; a drop lowers the baseline (a later rise shows)
	  Flow.markSeen(tracker, id, count) -> boolean      the card was opened / the item used: not NEW, baseline = count
	  Flow.buildState(synced, options) -> State          the binder's State (CONTRACT "C1"), the held count applied
	  Flow.badge(state) -> number            unopened crates (every crate held) + NEW consumables
	  Flow.bestOf(data) -> number            a CrateShow's best tier order (as CrateController)
	  Flow.tail(count) -> number             seconds after the show's End until it has had its moment: the results strip
	                                         (2+ crates) leaves End + 2 s, a single crate End + 0.5 s
	  Flow.showEnd(data) -> number?          a CrateShow payload: StartAt + CrateMath.times(#Items, best, CrateId).End + tail
	  Flow.endFromResult(result) -> number?  a CrateResult: End + tail(Count) (when no CrateShow was seen)
	  Flow.matchShow(shows, sessionId?, crateId, count, now) -> number?   the end of the own show that belongs to an opening
	  Flow.wipeDelay(startAt?, now, coverTime) -> number   seconds from CrateResult to the wipe-away, so the cover lands
	                                         as the crates start (StartAt), clamped to [WipeDelayMin, WipeDelayMax]
	  Flow.returnAt(showEnd, coverTime) -> number   the return wipe starts here: covered right at showEnd
	  Flow.rerollSlot(quests) -> (slot?, reason?)   v1: the first unfinished quest of the week
	  Flow.notice(kind, reason?, serverText?) -> string   a refusal code as the card's notice line
	  Flow.consumableItems() -> { [id]: item }   ConsumableConfig.Items, or the contract's copy before it exists
	  Flow.payloadData(payload) -> table?    a Notify payload's Data (or the payload itself when flat)
	(2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/CONTRACT.md §4.2) readView also
	returns everything the pages list besides the stacks: Skins = { [SkinId] = { SkinId, ItemId, AcquiredAt?, Serial?,
	Instance? } } (the Inventory.Items copies with a SkinId; Instance = the copy's instance number "i<N>", handed out in
	order, so it is the acquisition order: the view carries no AcquiredAt today), SkinByGun = { [ItemId] = SkinId } (the
	skin worn per gun, "Default" left out), Titles = { [TitleId] = true } (the OwnedCosmetics entries that are TitleConfig
	titles: Developer only when owned), EquippedTitle (nil = none) and Seen = { [key] = true } (the NEW-badge keys seen:
	"Skin:<SkinId>", "Title:<Id>", ...). Missing or broken fields = empty tables, never an error. buildState copies them
	into State (same names); merge (FakeData) also takes Skins (a list of SkinIds, acquired in that order so the last is
	the newest, or the map), SkinByGun, Titles (a list or a set), EquippedTitle ("" = none) and Seen (a list or a set).
	Owner: InkShot Inventory build, helper C2, 2026-10-13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) -- (pages build) a skin's gun, "Default"
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) -- (pages build) which cosmetics are titles

export type Counts = { [string]: number }

-- (2026-11-11, FinalInventory pages build, inv2-data) a skin the player owns (one copy each)
export type SkinCopy = {
	SkinId: string,
	ItemId: string?, -- the gun (the copy's ItemId, else the catalog's)
	AcquiredAt: number?, -- unix seconds, when the source carries it (the profile view doesn't today)
	Serial: number?,
	Instance: number?, -- the copy's instance number ("i12" -> 12): a higher one was acquired later
}

export type Boosts = { Xp: number?, Coins: number? }

export type Synced = {
	Known: boolean, -- a profile view arrived
	Crates: Counts?, -- nil: the view has no Crates yet
	Consumables: Counts?, -- nil: the view has no Consumables yet (schema < 10)
	Boosts: Boosts,
	Coins: number,
	Gems: number,
	OwnedSkins: { [string]: boolean },
	Quests: any, -- the view's Quests (QuestsView) or nil
	-- (2026-11-11, FinalInventory pages build) the skins, the skin worn per gun, the titles owned and worn, the NEW-badge
	-- keys seen (header)
	Skins: { [string]: SkinCopy },
	SkinByGun: { [string]: string },
	Titles: { [string]: boolean },
	EquippedTitle: string?,
	Seen: { [string]: boolean },
}

export type Hold = {
	CrateId: string,
	Count: number, -- the crate count shown when OPEN was pressed
	Coins: number, -- the coins shown then (refunds tick in on the return)
}

export type Tracker = {
	Baseline: { [string]: number },
	Known: { [string]: boolean }, -- kind -> its baseline is set
	New: { [string]: boolean },
}

export type State = {
	Crates: Counts,
	Consumables: Counts,
	Boosts: Boosts,
	Now: number,
	Coins: number,
	Gems: number,
	OwnedSkins: { [string]: boolean },
	New: { [string]: boolean },
	Busy: boolean,
	-- (Lobby Minimal, lm-inventory's line, written by lm-crates 2026-10-29) the view's QuestsView: the Min binder's
	-- Quest Reroll picker reads it (V1 / V2 ignore it); nil before the profile has quests
	Quests: any?,
	-- (2026-11-11, FinalInventory pages build, inv2-data) the Pages binder's skins and titles (the other looks ignore them)
	Skins: { [string]: SkinCopy },
	SkinByGun: { [string]: string },
	Titles: { [string]: boolean },
	EquippedTitle: string?, -- nil = none
	Seen: { [string]: boolean },
}

export type BuildOptions = {
	Hold: Hold?,
	New: { [string]: boolean }?,
	Busy: boolean?,
	Now: number,
	-- (2026-11-11, FinalInventory pages build) Seen keys the controller already sent (RequestMarkSeen) that the synced
	-- view may not carry yet: State.Seen has them at once, so a card shines only once
	Seen: { [string]: boolean }?,
}

export type ShowRecord = { SessionId: string, CrateId: string?, Count: number, End: number, At: number }

local Flow = {}

Flow.StripTail = 2 -- s after End: the results strip leaves (CrateOverlay.StripLinger), 2+ crates
Flow.SingleTail = 0.5 -- s after End: a single crate
Flow.CoverTime = 1.2 -- s: SplatWipe.coverTime() at InkSplat.TimeScale 4 (the fallback when it can't be read)
Flow.WipeDelayMin = 0.15 -- s after CrateResult: the crate's leap shows before the ink lands
Flow.WipeDelayMax = 0.6
Flow.MatchWindow = 6 -- s: a CrateShow without a session id matches an opening this close in time
Flow.MaxOwned = 999

-- The contract's consumables (CONTRACT.md "Consumables"): used until ReplicatedStorage.Shared.Config.ConsumableConfig
-- exists (helper S). Kind decides what USE needs (QuestReroll: a quest slot).
-- stylua: ignore
local FALLBACK_ITEMS: { [string]: any } = table.freeze({
	XpBoost     = table.freeze({ Id = "XpBoost",     Name = "2× XP Boost",   Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1 }),
	CoinBoost   = table.freeze({ Id = "CoinBoost",   Name = "2× Coin Boost", Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2 }),
	QuestReroll = table.freeze({ Id = "QuestReroll", Name = "Quest Reroll",  Kind = "QuestReroll",                         Order = 3 }),
})

local consumableConfig: any = nil
local consumableLooked = false

local function config(): any
	if consumableLooked then
		return consumableConfig
	end
	local folder = ReplicatedStorage.Shared:FindFirstChild("Config")
	local module = if folder ~= nil then folder:FindFirstChild("ConsumableConfig") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil -- not there yet: look again next time (it may arrive with a sync)
	end
	consumableLooked = true
	local ok, result = pcall(require, module)
	consumableConfig = if ok and type(result) == "table" and type((result :: any).Items) == "table" then result else nil
	return consumableConfig
end

function Flow.consumableItems(): { [string]: any }
	local found = config()
	return if found ~= nil then found.Items else FALLBACK_ITEMS
end

function Flow.maxBoostHours(): number
	local found = config()
	local minutes = if found ~= nil and type(found.MaxBoostMinutes) == "number" then found.MaxBoostMinutes else 600
	return minutes // 60
end

local function num(value: any): number?
	if type(value) == "number" and value == value and math.abs(value) ~= math.huge then
		return value
	end
	return nil
end

local function count(value: any): number
	local n = num(value)
	return if n ~= nil then math.clamp(math.floor(n), 0, Flow.MaxOwned) else 0
end

-- { [id] = n } keeping ids `keep` accepts with a count above 0; nil when the field is not a table.
local function counts(field: any, keep: (string) -> boolean): Counts?
	if type(field) ~= "table" then
		return nil
	end
	local out: Counts = {}
	for id, value in field do
		if type(id) == "string" and keep(id) then
			local n = count(value)
			if n > 0 then
				out[id] = n
			end
		end
	end
	return out
end

local function isCrate(id: string): boolean
	return CrateConfig.IsCrate(id)
end

local function isConsumable(id: string): boolean
	return Flow.consumableItems()[id] ~= nil
end

function Flow.isCrate(id: any): boolean
	return type(id) == "string" and isCrate(id)
end

function Flow.isConsumable(id: any): boolean
	return type(id) == "string" and isConsumable(id)
end

------------------------------------------------------------------------------------------------
-- (2026-11-11, FinalInventory pages build, inv2-data) skins, titles and the NEW-badge keys seen
------------------------------------------------------------------------------------------------

Flow.MaxKeyLength = ItemCatalog.MaxIdLength -- ids and Seen keys (64; ProfileSchema.SeenKeyLength); (2026-11-13, audit Modular client_ui_meta#35) read, not copied

local function shortString(value: any): boolean
	return type(value) == "string" and value ~= "" and #value <= Flow.MaxKeyLength
end

-- "i12" -> 12 (an instance id's number: the profile hands them out in order), nil without digits.
local function instanceNumber(id: any): number?
	if type(id) == "number" then
		return num(id)
	end
	if type(id) ~= "string" then
		return nil
	end
	local digits = string.match(id, "(%d+)$")
	return if digits ~= nil then tonumber(digits) else nil
end

-- One copy of Inventory.Items as a skin (a list entry { Id, ItemId, SkinId, Serial } or a map entry keyed by its
-- instance id), nil when it is no skin (a weapon, "Default", broken).
local function skinCopy(key: any, copy: any): SkinCopy?
	if type(copy) ~= "table" or not shortString(copy.SkinId) or copy.SkinId == ItemCatalog.DefaultSkinId then
		return nil
	end
	local skinId = copy.SkinId :: string
	local catalog = (ItemCatalog.Skins :: any)[skinId]
	local gun: string? = if shortString(copy.ItemId) then copy.ItemId elseif catalog ~= nil then catalog.ItemId else nil
	return {
		SkinId = skinId,
		ItemId = gun,
		AcquiredAt = num(copy.AcquiredAt),
		Serial = num(copy.Serial),
		Instance = instanceNumber(copy.Id) or (if type(key) == "string" then instanceNumber(key) else nil),
	}
end

-- Every skin copy of Inventory.Items by SkinId (a skin is owned once; odd data with two copies keeps the newer).
local function skinsOf(items: any): { [string]: SkinCopy }
	local out: { [string]: SkinCopy } = {}
	if type(items) ~= "table" then
		return out
	end
	for key, copy in items do
		local skin = skinCopy(key, copy)
		if skin ~= nil then
			local had = out[skin.SkinId]
			if had == nil or (skin.Instance or 0) > (had.Instance or 0) then
				out[skin.SkinId] = skin
			end
		end
	end
	return out
end

-- FakeData's Skins: a list of SkinIds (acquired in that order: the last one is the newest) or the map
-- { [SkinId] = true | { ItemId?, AcquiredAt?, Serial?, Instance? } }; catalog skins only.
local function fakeSkins(field: any): { [string]: SkinCopy }
	local out: { [string]: SkinCopy } = {}
	if type(field) ~= "table" then
		return out
	end
	for key, value in field do
		local skinId: any = if type(key) == "number" then value else key
		local entry: any = if type(value) == "table" then value else {}
		local catalog = if type(skinId) == "string" then (ItemCatalog.Skins :: any)[skinId] else nil
		if catalog ~= nil then
			out[skinId] = {
				SkinId = skinId,
				ItemId = if shortString(entry.ItemId) then entry.ItemId else catalog.ItemId,
				AcquiredAt = num(entry.AcquiredAt),
				Serial = num(entry.Serial),
				Instance = num(entry.Instance) or (if type(key) == "number" then key else nil),
			}
		end
	end
	return out
end

-- { [ItemId] = SkinId }: short strings only; "Default" left out (absent = the gun's own look).
local function wornSkins(field: any): { [string]: string }
	local out: { [string]: string } = {}
	if type(field) == "table" then
		for gun, skinId in field do
			if shortString(gun) and shortString(skinId) and skinId ~= ItemCatalog.DefaultSkinId then
				out[gun] = skinId
			end
		end
	end
	return out
end

-- A list ({ "a", "b" }) or a set ({ a = true }) of the strings `accept` takes, as a set.
local function setOf(field: any, accept: (any) -> boolean): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(field) ~= "table" then
		return out
	end
	for key, value in field do
		local item: any = if type(key) == "number" then value elseif value == true then key else nil
		if item ~= nil and accept(item) then
			out[item] = true
		end
	end
	return out
end

local function isTitle(id: any): boolean
	return TitleConfig.IsTitle(id)
end

-- The worn title: a TitleConfig id, nil for none ("" or unknown).
local function titleOf(value: any): string?
	return if TitleConfig.IsTitle(value) then value :: string else nil
end

local function copySkins(skins: any): { [string]: SkinCopy }
	local out: { [string]: SkinCopy } = {}
	if type(skins) == "table" then
		for skinId, copy in skins do
			if type(skinId) == "string" and type(copy) == "table" then
				out[skinId] = table.clone(copy)
			end
		end
	end
	return out
end

local function cloneOr(value: any): any
	return if type(value) == "table" then table.clone(value) else {}
end

-- The profile view (PlayerDataSync, Types/Player ProfileView + schema v10's Consumables / Boosts) as the Inventory
-- needs it. Every field is optional; Inventory.Items may be a list or a map (ProfileAdapter accepts both).
function Flow.readView(view: any): Synced
	local synced: Synced = {
		Known = false,
		Crates = nil,
		Consumables = nil,
		Boosts = {},
		Coins = 0,
		Gems = 0,
		OwnedSkins = {},
		Quests = nil,
		Skins = {}, -- (2026-11-11, pages build)
		SkinByGun = {},
		Titles = {},
		EquippedTitle = nil,
		Seen = {},
	}
	if type(view) ~= "table" then
		return synced
	end
	synced.Known = true
	synced.Crates = counts(view.Crates, isCrate)
	synced.Consumables = counts(view.Consumables, isConsumable)
	local boosts = view.Boosts
	if type(boosts) == "table" then
		local xp = num(boosts.Xp) or num(boosts.XpUntil)
		local coins = num(boosts.Coins) or num(boosts.CoinsUntil)
		synced.Boosts = { Xp = if xp ~= nil and xp > 0 then xp else nil, Coins = if coins ~= nil and coins > 0 then coins else nil }
	end
	local inventory = if type(view.Inventory) == "table" then view.Inventory else nil
	local coins = (if inventory ~= nil then num(inventory.Coins) else nil) or num(view.Currency) or 0
	synced.Coins = math.max(0, math.floor(coins))
	synced.Gems = math.max(0, math.floor(num(view.Gems) or 0)) -- the game has no gems yet: 0
	local items = if inventory ~= nil then inventory.Items else view.Items
	if type(items) == "table" then
		for _, copy in items do
			if type(copy) == "table" and type(copy.SkinId) == "string" and copy.SkinId ~= "" then
				synced.OwnedSkins[copy.SkinId] = true
			end
		end
	end
	synced.Quests = if type(view.Quests) == "table" then view.Quests else nil
	-- (2026-11-11, FinalInventory pages build) the skins, the skin worn per gun, the titles, the NEW-badge keys seen
	synced.Skins = skinsOf(items)
	synced.SkinByGun = wornSkins(view.SkinByGun)
	synced.Titles = setOf(view.OwnedCosmetics, isTitle)
	synced.EquippedTitle = titleOf(view.EquippedTitle)
	synced.Seen = setOf(view.Seen, shortString)
	return synced
end

-- Studio DevBridge "FakeData" { Crates?, Consumables?, Boosts? } laid over the synced view (each given field replaces).
-- (2026-11-11, FinalInventory pages build) ... and { Skins?, SkinByGun?, Titles?, EquippedTitle?, Seen? } (header).
function Flow.merge(synced: Synced, fake: any): Synced
	if type(fake) ~= "table" then
		return synced
	end
	local merged = table.clone(synced)
	merged.Known = true
	if type(fake.Crates) == "table" then
		merged.Crates = counts(fake.Crates, isCrate)
	end
	if type(fake.Consumables) == "table" then
		merged.Consumables = counts(fake.Consumables, isConsumable)
	end
	if type(fake.Boosts) == "table" then
		merged.Boosts = { Xp = num(fake.Boosts.Xp), Coins = num(fake.Boosts.Coins) }
	end
	-- (2026-11-11, FinalInventory pages build) the pages' own things
	if type(fake.Skins) == "table" then
		merged.Skins = fakeSkins(fake.Skins)
	end
	if type(fake.SkinByGun) == "table" then
		merged.SkinByGun = wornSkins(fake.SkinByGun)
	end
	if type(fake.Titles) == "table" then
		merged.Titles = setOf(fake.Titles, isTitle)
	end
	if type(fake.EquippedTitle) == "string" then
		merged.EquippedTitle = titleOf(fake.EquippedTitle)
	end
	if type(fake.Seen) == "table" then
		merged.Seen = setOf(fake.Seen, shortString)
	end
	return merged
end

------------------------------------------------------------------------------------------------
-- NEW (session baseline)
------------------------------------------------------------------------------------------------

function Flow.newTracker(): Tracker
	return { Baseline = {}, Known = {}, New = {} }
end

-- A view's counts of one kind. The first view that has the field sets the baseline (nothing is NEW at the join);
-- after that a count above its baseline is NEW, and a count below it lowers the baseline (spent: the next rise shows).
function Flow.observe(tracker: Tracker, kind: string, current: Counts?): boolean
	if current == nil then
		return false
	end
	local now = current :: Counts
	local isKind = if kind == "Crate" then isCrate else isConsumable
	local changed = false
	if not tracker.Known[kind] then
		tracker.Known[kind] = true
		for id, n in now do
			tracker.Baseline[id] = n
		end
		return false
	end
	-- ids of this kind: in the baseline or in the view
	local ids: { [string]: boolean } = {}
	for id in tracker.Baseline do
		if isKind(id) then
			ids[id] = true
		end
	end
	for id in tracker.New do
		if isKind(id) then
			ids[id] = true
		end
	end
	for id in now do
		ids[id] = true
	end
	for id in ids do
		local n = now[id] or 0
		local base = tracker.Baseline[id] or 0
		if n <= 0 then
			tracker.Baseline[id] = 0
			if tracker.New[id] then
				tracker.New[id] = nil -- all spent: nothing left to be new
				changed = true
			end
		elseif n > base then
			if not tracker.New[id] then
				tracker.New[id] = true
				changed = true
			end
		elseif n < base then
			tracker.Baseline[id] = n -- spent some: the next rise shows again
		end
	end
	return changed
end

-- The card was opened (actions.Seen), OPEN / USE pressed: not NEW any more; the baseline is what is owned now.
function Flow.markSeen(tracker: Tracker, id: string, current: number?): boolean
	local was = tracker.New[id] == true
	tracker.New[id] = nil
	if current ~= nil then
		tracker.Baseline[id] = current
	end
	return was
end

------------------------------------------------------------------------------------------------
-- State and badge
------------------------------------------------------------------------------------------------

-- The binder's State. The held crate count (and coins) stay on what was shown when OPEN was pressed: the
-- PlayerDataSync after the opening's save arrives before the show, and the count only drops on the return.
function Flow.buildState(synced: Synced, options: BuildOptions): State
	local crates: Counts = if synced.Crates ~= nil then table.clone(synced.Crates :: Counts) else {}
	local consumables: Counts = if synced.Consumables ~= nil then table.clone(synced.Consumables :: Counts) else {}
	local coins = synced.Coins
	local hold = options.Hold
	if hold ~= nil then
		crates[hold.CrateId] = if hold.Count > 0 then hold.Count else nil
		coins = hold.Coins
	end
	local new: { [string]: boolean } = {}
	if options.New ~= nil then
		for id in options.New :: { [string]: boolean } do
			if (crates[id] or consumables[id] or 0) > 0 then
				new[id] = true
			end
		end
	end
	-- (2026-11-11, FinalInventory pages build) the keys seen: the view's, plus the controller's own marks
	local seen: { [string]: boolean } = cloneOr((synced :: any).Seen)
	if type(options.Seen) == "table" then
		for key in options.Seen :: { [string]: boolean } do
			seen[key] = true
		end
	end
	return {
		Crates = crates,
		Consumables = consumables,
		Boosts = table.clone(synced.Boosts),
		Now = options.Now,
		Coins = coins,
		Gems = synced.Gems,
		OwnedSkins = table.clone(synced.OwnedSkins),
		Quests = synced.Quests, -- (Lobby Minimal, lm-inventory) the Min binder's Quest Reroll picker
		New = new,
		Busy = options.Busy == true,
		-- (2026-11-11, FinalInventory pages build) copies (a hand-made Synced without them = empty)
		Skins = copySkins((synced :: any).Skins),
		SkinByGun = cloneOr((synced :: any).SkinByGun),
		Titles = cloneOr((synced :: any).Titles),
		EquippedTitle = titleOf((synced :: any).EquippedTitle),
		Seen = seen,
	}
end

-- The lobby HUD's Inventory badge: every unopened crate plus the consumables marked NEW.
function Flow.badge(state: State): number
	local total = 0
	for _, n in state.Crates do
		total += n
	end
	for id in state.New do
		if (state.Consumables[id] or 0) > 0 then
			total += 1
		end
	end
	return total
end

------------------------------------------------------------------------------------------------
-- The opening's times (server clock: workspace:GetServerTimeNow())
------------------------------------------------------------------------------------------------

function Flow.bestOf(data: any): number
	local best = if type(data) == "table" and type(data.Best) == "number" then data.Best else 1
	if type(data) == "table" and type(data.Items) == "table" then
		for _, item in data.Items do
			if type(item) == "table" then
				best = math.max(best, CrateConfig.tierOrder(item.Rarity))
			end
		end
	end
	return math.clamp(math.floor(best), 1, #CrateConfig.Tiers)
end

function Flow.tail(itemCount: number): number
	return if itemCount >= 2 then Flow.StripTail else Flow.SingleTail
end

-- A CrateShow payload's end: StartAt + the show's End (CrateMath.times, per crate style) + its tail.
function Flow.showEnd(data: any): number?
	if type(data) ~= "table" or num(data.StartAt) == nil or type(data.Items) ~= "table" or #data.Items < 1 then
		return nil
	end
	local n = #data.Items
	local crateId = if type(data.CrateId) == "string" then data.CrateId else nil
	local times = CrateMath.times(n, Flow.bestOf(data), crateId)
	return data.StartAt + times.End + Flow.tail(n)
end

-- A CrateResult (Ok) when its CrateShow was not seen: the server's End + the tail.
function Flow.endFromResult(result: any): number?
	if type(result) ~= "table" or num(result.End) == nil then
		return nil
	end
	local n = num(result.Count) or 1
	return result.End + Flow.tail(n)
end

-- The end of the own CrateShow that belongs to an opening: by session id, else the latest one of that crate and
-- count seen within MatchWindow s.
function Flow.matchShow(shows: { ShowRecord }, sessionId: string?, crateId: string, n: number, now: number): number?
	if sessionId ~= nil then
		for _, record in shows do
			if record.SessionId == sessionId then
				return record.End
			end
		end
		return nil
	end
	for i = #shows, 1, -1 do
		local record = shows[i]
		if record.CrateId == crateId and record.Count == n and now - record.At <= Flow.MatchWindow then
			return record.End
		end
	end
	return nil
end

-- Seconds from the CrateResult to the wipe-away: covered (coverTime later) as the crates start falling (StartAt),
-- never sooner than WipeDelayMin (the crate's leap shows) nor later than WipeDelayMax.
function Flow.wipeDelay(startAt: number?, now: number, coverTime: number): number
	if startAt == nil then
		return Flow.WipeDelayMin
	end
	return math.clamp((startAt :: number) - coverTime - now, Flow.WipeDelayMin, Flow.WipeDelayMax)
end

-- The return wipe starts coverTime before the show has had its moment, so it is covered right at showEnd (PLAN §6:
-- "the return wipe starts at results-gone − 1.2 s").
function Flow.returnAt(showEnd: number, coverTime: number): number
	return showEnd - coverTime
end

------------------------------------------------------------------------------------------------
-- Use
------------------------------------------------------------------------------------------------

-- Quest Reroll v1 (CONTRACT "C1"): the first unfinished quest of the week. (nil, "NoQuests") without quests,
-- (nil, "AllDone") when every quest is done.
function Flow.rerollSlot(quests: any): (number?, string?)
	if type(quests) ~= "table" or quests.Enabled == false or type(quests.Slots) ~= "table" or #quests.Slots == 0 then
		return nil, "NoQuests"
	end
	for index, slot in quests.Slots do
		if type(slot) == "table" and slot.Done ~= true then
			return index, nil
		end
	end
	return nil, "AllDone"
end

------------------------------------------------------------------------------------------------
-- Notices
------------------------------------------------------------------------------------------------

-- stylua: ignore
local OPEN_TEXT: { [string]: string } = {
	NotInLobby  = "Crates open only in the lobby",
	NotEnough   = "Not enough crates for that",
	Busy        = "Your crates are still opening",
	BadCount    = "Open 1 to 10 crates at a time",
	Unknown     = "That crate can't be opened",
	Error       = "Couldn't open it. Nothing was spent",
	Unavailable = "Opening crates isn't ready yet",
	Timeout     = "No answer from the server. Try again",
}

-- stylua: ignore
local USE_TEXT: { [string]: string } = {
	NotEnough   = "You don't have any left",
	NoSlot      = "Pick one of your quests",
	QuestDone   = "That quest is already done",
	AllDone     = "All of this week's quests are done",
	NoQuests    = "No new quest to swap in right now",
	NotLoaded   = "Your profile isn't loaded yet",
	Unknown     = "That item can't be used",
	Error       = "Couldn't use it. Nothing was spent",
	Unavailable = "Items aren't ready yet",
	Timeout     = "No answer from the server. Try again",
}

-- A refusal code as the card's notice line: known codes read the same everywhere; an unknown code shows the
-- server's own text (Notify Text) when it sent one.
function Flow.notice(kind: string, reason: any, serverText: any): string
	local code = if type(reason) == "string" then reason else "Error"
	if kind == "Use" and code == "Capped" then
		return string.format("That boost is at its %d hour limit", Flow.maxBoostHours())
	end
	local texts = if kind == "Use" then USE_TEXT else OPEN_TEXT
	local text = texts[code]
	if text ~= nil then
		return text
	end
	if type(serverText) == "string" and serverText ~= "" then
		return serverText
	end
	return texts.Error
end

-- A Notify payload's Data ({ Kind, Text, Data }), or the payload itself when it is flat.
function Flow.payloadData(payload: any): any
	if type(payload) ~= "table" then
		return nil
	end
	return if type(payload.Data) == "table" then payload.Data else payload
end

------------------------------------------------------------------------------------------------
-- (2026-11-11, FinalInventory pages build, inv2-data; CONTRACT §4.2) the Pages binder's actions: EQUIP, INSPECT, the
-- one-time shine's marks
--   Flow.cardKey(kind, id) -> string        "Crate:<id>" | "Use:<id>" | "Skin:<SkinId>" | "Title:<id>" (the card keys
--                                           of InventoryModel.pagesKey; Feedback("Equipped" | "EquipRefused") uses them)
--   Flow.notUsable(id) -> boolean           a skin / title (or its card key): never sent as RequestUseItem
--   Flow.equipPlan(state, kind, id) -> (EquipPlan?, reason?)   EQUIP's request: RequestWearSkin { ItemId = the skin's
--                                           gun, SkinId } / RequestEquipTitle { TitleId }; refused Unknown | UnknownTitle |
--                                           SkinNotOwned | NotOwned, or "Worn" (already worn: nothing to send)
--   Flow.equipNotice(kind, reason?, serverText?) -> string   an EQUIP refusal as the pop-up's notice line
--   Flow.inspectNotice(reason?) -> string   an INSPECT refusal
--   Flow.freshSeen(keys, seen?, marked?) -> { string }   the "Skin:" / "Title:" keys of `keys` not seen or sent yet
--                                           (unique, in order, short)
--   Flow.SeenPerRequest                     keys per RequestMarkSeen (PassiveConfig.MaxSeenPerRequest)
------------------------------------------------------------------------------------------------

export type EquipPlan = {
	Kind: string, -- "Skin" | "Title"
	Id: string,
	Key: string, -- the card key
	Gun: string?, -- skins: the gun it is worn on
	Remote: string, -- "RequestWearSkin" | "RequestEquipTitle"
	Payload: { [string]: any },
}

-- (2026-11-13, audit Modular client_ui_meta#35) read, not copied: 32 today (RequestSchemas refuses more)
Flow.SeenPerRequest = (require(ReplicatedStorage.Shared.Config.PassiveConfig) :: any).MaxSeenPerRequest

local CARD_PREFIX: { [string]: string } = { Crate = "Crate:", Use = "Use:", Skin = "Skin:", Title = "Title:" }
local SEEN_PREFIXES = { "Skin:", "Title:" }

function Flow.cardKey(kind: string, id: string): string
	return (CARD_PREFIX[kind] or (tostring(kind) .. ":")) .. tostring(id)
end

-- The catalog skin (ItemCatalog.Skins: ItemId = its gun, DisplayName, Rarity), nil for an unknown id.
function Flow.skinCatalog(skinId: any): any
	return if type(skinId) == "string" then (ItemCatalog.Skins :: any)[skinId] else nil
end

local function seenPrefixed(key: any): boolean
	if not shortString(key) then
		return false
	end
	for _, prefix in SEEN_PREFIXES do
		if #key > #prefix and string.sub(key, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

function Flow.notUsable(id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	return seenPrefixed(id) or (ItemCatalog.Skins :: any)[id] ~= nil or TitleConfig.IsTitle(id)
end

function Flow.equipPlan(state: any, kind: any, id: any): (EquipPlan?, string?)
	local current: any = if type(state) == "table" then state else {}
	if type(id) ~= "string" or id == "" then
		return nil, "Unknown"
	end
	if kind == "Skin" then
		local catalog = (ItemCatalog.Skins :: any)[id]
		if catalog == nil then
			return nil, "Unknown"
		end
		local owned = if type(current.Skins) == "table" then current.Skins[id] ~= nil else false
		if not owned then
			return nil, "SkinNotOwned"
		end
		local gun: string = catalog.ItemId
		local worn = if type(current.SkinByGun) == "table" then current.SkinByGun[gun] else nil
		if worn == id then
			return nil, "Worn"
		end
		return {
			Kind = "Skin",
			Id = id,
			Key = Flow.cardKey("Skin", id),
			Gun = gun,
			Remote = "RequestWearSkin",
			Payload = { ItemId = gun, SkinId = id },
		},
			nil
	elseif kind == "Title" then
		if not TitleConfig.IsTitle(id) then
			return nil, "UnknownTitle"
		end
		local owned = if type(current.Titles) == "table" then current.Titles[id] == true else false
		if not owned then
			return nil, "NotOwned"
		end
		if current.EquippedTitle == id then
			return nil, "Worn"
		end
		return {
			Kind = "Title",
			Id = id,
			Key = Flow.cardKey("Title", id),
			Gun = nil,
			Remote = "RequestEquipTitle",
			Payload = { TitleId = id },
		},
			nil
	end
	return nil, "Unknown"
end

-- (2026-11-17, INVENTORY tabs build) UNEQUIP: the servers take a worn title off with TitleId = "" and put a skin's gun back
-- on its default look with SkinId = "Default" (both always accepted: TitleCore / SkinWear). Key = the worn card's key (the
-- binder's Feedback answers it); PendingKey = where the controller waits for the answer ("Unequip:Title" /
-- "Unequip:Skin:<gun>": the answer carries TitleId "" / the gun + SkinId "Default"). "NotWorn" = already off.
function Flow.unequipPlan(state: any, kind: any, id: any): (any?, string?)
	local current: any = if type(state) == "table" then state else {}
	if type(id) ~= "string" or id == "" then
		return nil, "Unknown"
	end
	if kind == "Skin" then
		local catalog = (ItemCatalog.Skins :: any)[id]
		if catalog == nil then
			return nil, "Unknown"
		end
		local gun: string = catalog.ItemId
		local worn = if type(current.SkinByGun) == "table" then current.SkinByGun[gun] else nil
		if worn ~= id then
			return nil, "NotWorn"
		end
		return {
			Kind = "Skin",
			Id = "Default",
			Key = Flow.cardKey("Skin", id),
			PendingKey = "Unequip:Skin:" .. gun,
			Gun = gun,
			Remote = "RequestWearSkin",
			Payload = { ItemId = gun, SkinId = "Default" },
			Unequip = true,
		},
			nil
	elseif kind == "Title" then
		if current.EquippedTitle ~= id then
			return nil, "NotWorn"
		end
		return {
			Kind = "Title",
			Id = "",
			Key = Flow.cardKey("Title", id),
			PendingKey = "Unequip:Title",
			Gun = nil,
			Remote = "RequestEquipTitle",
			Payload = { TitleId = "" },
			Unequip = true,
		},
			nil
	end
	return nil, "Unknown"
end

-- stylua: ignore
local EQUIP_TEXT: { [string]: string } = {
	SkinNotOwned   = "You don't own that skin",
	UnknownSkin    = "That skin can't be worn",
	WrongSkin      = "That skin is for another gun",
	UnknownItem    = "That skin can't be worn",
	UnknownTitle   = "That title can't be worn",
	DevelopersOnly = "Only developers can wear that title",
	NotLoaded      = "Your profile isn't loaded yet",
	UpdateFailed   = "Not saved. Try again",
	Malformed      = "That can't be equipped",
	Unknown        = "That can't be equipped",
	Error          = "Couldn't equip it. Try again",
	Unavailable    = "Equipping isn't ready yet",
	Timeout        = "No answer from the server. Try again",
}

-- NotOwned means the gun for a skin (RequestWearSkin needs the gun) and the title itself for a title.
function Flow.equipNotice(kind: string, reason: any, serverText: any): string
	local code = if type(reason) == "string" then reason else "Error"
	if code == "NotOwned" then
		return if kind == "Skin" then "Buy the gun first" else "You don't own that title"
	end
	local text = EQUIP_TEXT[code]
	if text ~= nil then
		return text
	end
	if type(serverText) == "string" and serverText ~= "" then
		return serverText
	end
	return EQUIP_TEXT.Error
end

-- stylua: ignore
local INSPECT_TEXT: { [string]: string } = {
	Unknown     = "That can't be previewed",
	Unavailable = "The preview room isn't ready yet",
	Refused     = "The preview room isn't ready yet",
}

function Flow.inspectNotice(reason: any): string
	return INSPECT_TEXT[if type(reason) == "string" then reason else "Refused"] or INSPECT_TEXT.Refused
end

function Flow.freshSeen(keys: any, seen: { [string]: boolean }?, marked: { [string]: boolean }?): { string }
	local fresh: { string } = {}
	if type(keys) ~= "table" then
		return fresh
	end
	local taken: { [string]: boolean } = {}
	for _, key in ipairs(keys) do
		if
			seenPrefixed(key)
			and not taken[key]
			and not (seen ~= nil and (seen :: any)[key] == true)
			and not (marked ~= nil and (marked :: any)[key] == true)
		then
			taken[key] = true
			table.insert(fresh, key)
		end
	end
	return fresh
end

return Flow
