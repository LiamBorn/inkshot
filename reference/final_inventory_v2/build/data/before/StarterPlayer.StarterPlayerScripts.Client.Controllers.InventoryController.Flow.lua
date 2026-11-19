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
	Owner: InkShot Inventory build, helper C2, 2026-10-13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)

export type Counts = { [string]: number }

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
}

export type BuildOptions = {
	Hold: Hold?,
	New: { [string]: boolean }?,
	Busy: boolean?,
	Now: number,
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
	return synced
end

-- Studio DevBridge "FakeData" { Crates?, Consumables?, Boosts? } laid over the synced view (each given field replaces).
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

return Flow
