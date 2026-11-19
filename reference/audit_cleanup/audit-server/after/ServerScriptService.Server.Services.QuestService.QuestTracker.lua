--!strict
--[[
	QuestService/QuestTracker — the weekly quests over the stored profiles (reference/quests/PLAN.md §4.3-4.5,
	CONTRACT.md §2-§4): the weekly draw, counting, Round scope, damage batching, the round-end rules and the
	payout. No services and no Instances: QuestService wires it to the live game, the specs to Data.Support's
	ProfileManager (MockDataStore, fake clock).

	QuestTracker.new(deps) -> Tracker
	  deps.Data         { GetData(player) -> profile copy?, Update(player, mutator) -> (ok, why?), RequestSave(player) }
	                    (DataService, or Data.Support.dataAdapter in specs)
	  deps.Now?         () -> unix seconds (default os.time; QuestService:SetClock)
	  deps.Rotation?    () -> { Modes: { [modeId]: true }, JumpPads: boolean } (what the rotation can host)
	  deps.OnCompleted? (player, index, slot copy, week) -> ()   once per paid completion (QuestService: Completed +
	                    the QuestComplete Notify); errors are logged, never break the write
	  deps.Config?      QuestConfig (specs pass a copy)
	  deps.Log?         a Log logger
	Every write is ONE deps.Data.Update that first "prepares" the quests: a new week (Quests.Week < this week; a newer
	stored week is kept: audit 2026-11-13, Lows: server_meta#40) draws
	3 fresh slots (QuestDraw.draw, LastWeek = the old slots' templates); otherwise unpaid slots that became impossible
	(QuestDraw.possible) are swapped (QuestDraw.replace) and missing tiers are drawn again; a slot that reached its
	target unpaid is paid. A completion sets Progress = Target, DoneAt = now, Paid = true and adds the coins
	(Currency floored and clamped to ProgressionConfig.CurrencyMax) in that same Update, then RequestSave and
	OnCompleted. A Paid slot never pays again, so two finishing events in one frame pay once.

	  Tracker:Week() -> number / Tracker:ResetsAt() -> number
	  Tracker:Ensure(player) -> (ok, why?)              draw / swap / top up / settle now when needed
	  Tracker:Feed(player, events) -> { Completion }    count events (QuestMatch.advance), pay completions
	  Tracker:AddDamage(player, hp) / :FlushDamage(player?)   summed in memory, written as one Damage event
	  Tracker:RoundStarted()                            Round-scope values start again
	  Tracker:RoundEnd(player, info) -> { Completion }  the round-end sources (rules below)
	  Tracker:RoundCoins(player, coins, playedSeconds?, left?) -> { Completion }
	  Tracker:SetProgress(player, index, progress) / :Complete(player, index) / :Reroll(player, index) /
	  :Redraw(player) -> (ok, why?)                     admin / dev tools ("Disabled", "NotLoaded", "NoQuest",
	                                                    "AlreadyDone", "NoReplacement" or DataService's reason)
	  Tracker:Get(player) -> { Week, ResetsAt, Slots, LastWeek }?   a copy of the stored quests
	  Tracker:Forget(player)
	  QuestTracker.contextOf(profile, rotation) -> QuestDraw.Context
	  QuestTracker.notifyPayload(userId, combatantId?, index, slot, week) -> the CONTRACT.md §4 Notify payload
	(2026-11-04, Missions build, ms-systems; reference/missions/build/CONTRACT.md §6) deps.OnEvents? (player, events) -> ()
	  sees every batch Feed counts (live events, FlushDamage, RoundEnd, RoundCoins: all after the caller's round / player /
	  admin checks and MinRoundSeconds), before the weekly slots and whatever they need: QuestService fires it as
	  QuestService.Events and MissionsService counts the daily missions from it. Errors are logged, never break the count.
	Round end (PLAN.md §4.4): nothing under Config.MinRoundSeconds of play; a row still in the round at the end adds
	RoundPlayed, Win (with ModeId), PositiveRound (Kills > Deaths), TopFive, Mvp, Turf (TurfPoints) and Score; a
	leaver (Left) adds only Turf and Score (its work so far). Coins come from the round's payout the same way.
	(InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md "Consumables", decision D2)
	  * A paid completion also gives slot i's consumable (ConsumableConfig.QuestRewards[i]: 1 XpBoost, 2 CoinBoost,
	    3 QuestReroll; deps.ItemRewards overrides) in the SAME write: profile.Consumables[id] + 1 (at most
	    ConsumableConfig.MaxOwned), only once the profile has Consumables (schema v10; before that nothing is given).
	    The Completion, deps.OnCompleted's 5th argument and notifyPayload's optional 6th carry it as Item (the
	    QuestComplete Notify's Data.Item; absent when nothing was given).
	  * Tracker:RerollWith(player, index, pay) -> (ok, why?)   the Quest Reroll consumable: a different quest of the
	    slot's tier in an UNFINISHED slot (not Paid, Progress < Target), progress 0, and pay(profile) (takes the
	    consumable; returns a refusal reason that cancels the reroll, or nil) in the same write. Its draw is salted
	    with the clock, so rerolling the same slot again in a week doesn't walk the same stream. Reasons: Disabled,
	    BadArgs, NoQuest, AlreadyDone, NoReplacement, pay's reason, or DataService's.
	Owner: weekly quests build, server helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestMatch = require(ReplicatedStorage.Shared.Quests.QuestMatch)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)

type QuestEvent = QuestMatch.QuestEvent
type Slot = QuestDraw.Slot

export type Rotation = { Modes: { [string]: boolean }, JumpPads: boolean }

export type DataLike = {
	GetData: (player: any) -> any,
	Update: (player: any, mutator: (profile: any) -> ()) -> (boolean, string?),
	RequestSave: (player: any) -> (),
}

export type Deps = {
	Data: DataLike,
	Now: (() -> number)?,
	Rotation: (() -> Rotation)?,
	-- (Inventory build) the 5th argument: the consumable item id the completion gave (nil when none)
	OnCompleted: ((player: any, index: number, slot: Slot, week: number, item: string?) -> ())?,
	OnEvents: ((player: any, events: { QuestEvent }) -> ())?, -- (2026-11-04, Missions build) every counted batch
	Config: any?,
	Log: any?,
	ItemRewards: { [number]: string }?, -- (Inventory build) default ConsumableConfig.QuestRewards
}

export type Completion = { Index: number, Slot: Slot, Week: number, Item: string? }

export type RoundInfo = {
	PlayedSeconds: number?,
	Left: boolean?, -- left the round early (only Turf and Score count)
	Win: boolean?,
	ModeId: string?,
	Kills: number?,
	Deaths: number?,
	TurfPoints: number?,
	Score: number?, -- the round's match score (Shared/Modes/MatchScore)
	TopFive: boolean?,
	Mvp: boolean?,
}

export type QuestsCopy = { Week: number, ResetsAt: number, Slots: { Slot }, LastWeek: { string } }

type RoundValue = { Key: string, Value: number }

type TrackerData = {
	_data: DataLike,
	_now: () -> number,
	_rotation: () -> Rotation,
	_onCompleted: ((player: any, index: number, slot: Slot, week: number, item: string?) -> ())?,
	_onEvents: ((player: any, events: { QuestEvent }) -> ())?, -- (2026-11-04, Missions build)
	_config: any,
	_itemRewards: { [number]: string }, -- (Inventory build) slot index -> consumable item id
	_log: any?,
	_cache: { [any]: any }, -- player -> the stored quests after the last write / read (skips Updates no slot needs)
	_rounds: { [any]: { [number]: RoundValue } }, -- player -> slot index -> this round's value (Round scope)
	_damage: { [any]: number }, -- player -> HP not written yet
}

local QuestTracker = {}

-- (audit 2026-11-12, shared#17) unseeded: the paid reroll's salt, which no client can predict
local rerollRandom = Random.new()
QuestTracker.__index = QuestTracker

export type Tracker = typeof(setmetatable({} :: TrackerData, QuestTracker))

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function whole(value: any): number
	if type(value) == "number" and value == value and value > 0 and value ~= math.huge then
		return math.floor(value)
	end
	return 0
end

local function isIndex(value: any): boolean
	return type(value) == "number" and value == value and value >= 1 and math.floor(value) == value
end

-- The template ids of `slots`, unique, in order, at most `limit`.
local function templatesOf(slots: any, limit: number): { string }
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	if type(slots) ~= "table" then
		return list
	end
	for _, slot in slots do
		local id = if type(slot) == "table" then slot.Template else nil
		if type(id) == "string" and id ~= "" and not seen[id] and #list < limit then
			seen[id] = true
			table.insert(list, id)
		end
	end
	return list
end

-- A Round-scope value belongs to one slot of one week (a reroll or a reset starts it again).
local function roundKey(week: number, slot: any): string
	return string.format("%d:%s:%s:%s", week, tostring(slot.Template), tostring(slot.Tier), tostring(slot.Variant and slot.Variant.Weapon))
end

-- The draw's context from a stored profile: owned item ids (every copy's ItemId) and what the rotation hosts.
function QuestTracker.contextOf(profile: any, rotation: Rotation?): QuestDraw.Context
	local owned: { [string]: boolean } = {}
	local inventory = if type(profile) == "table" then profile.Inventory else nil
	if type(inventory) == "table" and type(inventory.Items) == "table" then
		for _, copy in inventory.Items do
			if type(copy) == "table" and type(copy.ItemId) == "string" then
				owned[copy.ItemId] = true
			end
		end
	end
	local modes: { [string]: boolean } = {}
	if rotation ~= nil and type(rotation.Modes) == "table" then
		for modeId, on in rotation.Modes do
			if on == true then
				modes[modeId] = true
			end
		end
	end
	return { Owned = owned, Modes = modes, JumpPads = rotation ~= nil and rotation.JumpPads == true }
end

-- The CONTRACT.md §4 message every client gets for a paid completion (Net.Server.FireAll("Notify", ...)).
-- (Inventory build) item: the consumable the completion gave (Data.Item; left out when nil).
function QuestTracker.notifyPayload(userId: number, combatantId: number?, index: number, slot: Slot, week: number, item: string?): { [string]: any }
	local data: { [string]: any } = {
		UserId = userId,
		CombatantId = combatantId,
		Slot = index,
		Tier = slot.Tier,
		Week = week,
		Reward = { Kind = slot.Reward.Kind, Amount = slot.Reward.Amount },
	}
	if item ~= nil then
		data.Item = item
	end
	return {
		Kind = "QuestComplete",
		Text = slot.Text,
		Data = data,
	}
end

function QuestTracker.new(deps: Deps): Tracker
	assert(type(deps) == "table" and type(deps.Data) == "table", "QuestTracker.new: deps.Data is required")
	local self: TrackerData = {
		_data = deps.Data,
		_now = deps.Now or os.time,
		_rotation = deps.Rotation or function(): Rotation
			return { Modes = {}, JumpPads = false }
		end,
		_onCompleted = deps.OnCompleted,
		_onEvents = deps.OnEvents, -- (2026-11-04, Missions build)
		_config = deps.Config or QuestConfig,
		_itemRewards = deps.ItemRewards or ConsumableConfig.QuestRewards,
		_log = deps.Log,
		_cache = {},
		_rounds = {},
		_damage = {},
	}
	return setmetatable(self, QuestTracker)
end

function QuestTracker.Week(self: Tracker): number
	return QuestWeek.weekOf(self._now(), self._config)
end

function QuestTracker.ResetsAt(self: Tracker): number
	return QuestWeek.resetsAt(self:Week(), self._config)
end

function QuestTracker._slots(self: Tracker): number
	return math.max(0, math.floor(self._config.SlotsPerWeek))
end

function QuestTracker._contextFor(self: Tracker, profile: any): QuestDraw.Context
	local ok, rotation = pcall(self._rotation)
	return QuestTracker.contextOf(profile, if ok then rotation else nil)
end

function QuestTracker._warn(self: Tracker, format: string, ...: any)
	local log = self._log
	if log ~= nil then
		log:Warn(format, ...)
	end
end

-- Pays `slot` inside the current Update (no-op when Paid or its reward kind can't be paid yet).
function QuestTracker._pay(self: Tracker, profile: any, index: number, slot: any, week: number, done: { Completion })
	if slot.Paid == true then
		return
	end
	local reward = slot.Reward
	if type(reward) ~= "table" or self._config.RewardKinds[reward.Kind] ~= true then
		return -- stays done and unpaid until a server that can pay it (settled on a later write)
	end
	slot.Progress = slot.Target
	slot.DoneAt = math.floor(self._now())
	slot.Paid = true
	if reward.Kind == "Coins" then
		profile.Currency = math.clamp(math.floor(profile.Currency + reward.Amount), 0, ProgressionConfig.CurrencyMax)
	end
	-- (Inventory build) the slot's consumable, once the profile has Consumables (schema v10)
	local itemId = self._itemRewards[index]
	local owned = profile.Consumables
	local given: string? = nil
	if type(itemId) == "string" and ConsumableConfig.IsItem(itemId) and type(owned) == "table" then
		local have = owned[itemId]
		have = if type(have) == "number" and have == have then math.max(math.floor(have), 0) else 0
		if have < ConsumableConfig.MaxOwned then
			owned[itemId] = have + 1
			given = itemId
		end
	end
	table.insert(done, { Index = index, Slot = deepCopy(slot), Week = week, Item = given })
end

-- Draws again the tiers missing from this week's slots (a broken slot was dropped on load), tier order kept.
function QuestTracker._fill(self: Tracker, player: any, quests: any, week: number, context: QuestDraw.Context)
	local cfg = self._config
	local count = self:_slots()
	local tiers: { string } = {}
	for i = 1, count do
		tiers[i] = cfg.Tiers[i] or cfg.Tiers[#cfg.Tiers]
	end
	local present: { [string]: number } = {}
	for _, slot in quests.Slots do
		present[slot.Tier] = (present[slot.Tier] or 0) + 1
	end
	for _, tier in tiers do
		if #quests.Slots >= count then
			break
		end
		if (present[tier] or 0) > 0 then
			present[tier] -= 1
			continue
		end
		table.insert(quests.Slots, {
			Template = "",
			Tier = tier,
			Variant = {},
			Text = "",
			Target = 1,
			Progress = 0,
			Reward = { Kind = "Coins", Amount = 0 },
			DoneAt = 0,
			Paid = false,
		})
		local index = #quests.Slots
		local fresh = QuestDraw.replace(quests.Slots, index, player.UserId, week, context, cfg)
		if fresh ~= nil then
			quests.Slots[index] = fresh
		else
			table.remove(quests.Slots, index)
		end
	end
	local order: { [string]: number } = {}
	for i, tier in tiers do
		order[tier] = order[tier] or i
	end
	local ranked: { { Slot: any, Rank: number, At: number } } = {}
	for at, slot in quests.Slots do
		table.insert(ranked, { Slot = slot, Rank = order[slot.Tier] or (count + 1), At = at })
	end
	table.sort(ranked, function(a, b)
		if a.Rank ~= b.Rank then
			return a.Rank < b.Rank
		end
		return a.At < b.At
	end)
	for i, entry in ranked do
		quests.Slots[i] = entry.Slot
	end
end

-- Brings `profile.Quests` up to this week (inside an Update): see the header.
function QuestTracker._prepare(self: Tracker, player: any, profile: any, week: number, done: { Completion })
	local quests = profile.Quests
	if type(quests) ~= "table" then
		quests = { Week = 0, Slots = {}, LastWeek = {} }
		profile.Quests = quests
	end
	local cfg = self._config
	local context = self:_contextFor(profile)
	if quests.Week ~= week then
		local last = templatesOf(quests.Slots, self:_slots())
		context.LastWeek = last
		quests.Week = week
		quests.Slots = QuestDraw.draw(player.UserId, week, context, cfg)
		quests.LastWeek = last
		self._rounds[player] = nil
	else
		context.LastWeek = quests.LastWeek
		for index, slot in quests.Slots do
			if slot.Paid ~= true and not QuestDraw.possible(slot, context) then
				local fresh = QuestDraw.replace(quests.Slots, index, player.UserId, week, context, cfg)
				if fresh ~= nil then
					quests.Slots[index] = fresh
				end
			end
		end
		if #quests.Slots < self:_slots() then
			self:_fill(player, quests, week, context)
		end
	end
	for index, slot in quests.Slots do
		if slot.Paid ~= true and slot.Progress >= slot.Target then
			self:_pay(profile, index, slot, week, done)
		end
	end
end

-- Whether a read profile needs a prepare write (keeps Ensure from writing when nothing changes).
function QuestTracker._needsPrepare(self: Tracker, profile: any, week: number): boolean
	local quests = profile.Quests
	if type(quests) ~= "table" or quests.Week ~= week or type(quests.Slots) ~= "table" then
		return true
	end
	if #quests.Slots < self:_slots() then
		return true
	end
	local context = self:_contextFor(profile)
	context.LastWeek = quests.LastWeek
	for _, slot in quests.Slots do
		if slot.Paid ~= true then
			if slot.Progress >= slot.Target and type(slot.Reward) == "table" and self._config.RewardKinds[slot.Reward.Kind] == true then
				return true
			end
			if not QuestDraw.possible(slot, context) then
				return true
			end
		end
	end
	return false
end

--[[
	One write: prepare, then body(profile, done). After a successful Update the quests are cached and every
	completion is saved (RequestSave) and announced (OnCompleted). Returns (ok, why?, completions).
]]
function QuestTracker._write(
	self: Tracker,
	player: any,
	body: ((profile: any, done: { Completion }, week: number) -> ())?
): (boolean, string?, { Completion })
	local week = self:Week()
	local done: { Completion } = {}
	local snapshot: any = nil
	local ok, why = self._data.Update(player, function(profile: any)
		table.clear(done)
		-- (audit 2026-11-13, Lows: server_meta#40) only roll forward: a stored week newer than this server's (its clock a few
		-- seconds behind at the weekly reset, the player just came from a server that rolled over) is the current week: never
		-- redrawn as the old one, and the body works in it too
		local stored = if type(profile.Quests) == "table" then profile.Quests.Week else nil
		local current = if type(stored) == "number" and stored > week and stored <= week + 1 then stored else week -- at most one week ahead (skew)
		self:_prepare(player, profile, current, done)
		if body ~= nil then
			body(profile, done, current)
		end
		snapshot = deepCopy(profile.Quests)
	end)
	if not ok then
		return false, why, {}
	end
	self._cache[player] = snapshot
	if #done > 0 then
		self._data.RequestSave(player)
		local announce = self._onCompleted
		if announce ~= nil then
			for _, completion in done do
				local fine, problem = pcall(announce, player, completion.Index, completion.Slot, completion.Week, completion.Item)
				if not fine then
					self:_warn("quest completion handler failed: %s", tostring(problem))
				end
			end
		end
	end
	return true, nil, done
end

function QuestTracker.Ensure(self: Tracker, player: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	local profile = self._data.GetData(player)
	if type(profile) ~= "table" then
		return false, "NotLoaded"
	end
	local week = self:Week()
	if not self:_needsPrepare(profile, week) then
		self._cache[player] = deepCopy(profile.Quests)
		return true, nil
	end
	local ok, why = self:_write(player, nil)
	return ok, why
end

-- Whether any unpaid cached slot counts one of `events` (an Update is skipped when none does).
local function anyCounts(quests: any, events: { QuestEvent }): boolean
	for _, slot in quests.Slots do
		if slot.Paid ~= true then
			for _, event in events do
				if QuestMatch.amount(slot, event) > 0 then
					return true
				end
			end
		end
	end
	return false
end

function QuestTracker.Feed(self: Tracker, player: any, events: { QuestEvent }): { Completion }
	-- (2026-11-04, Missions build) the daily missions count the same batch, whatever the weekly slots need (deps.OnEvents)
	local onEvents = self._onEvents
	if onEvents ~= nil and type(events) == "table" and #events > 0 then
		local fine, problem = pcall(onEvents, player, events)
		if not fine then
			self:_warn("quest events handler failed: %s", tostring(problem))
		end
	end
	if self._config.Enabled ~= true or type(events) ~= "table" or #events == 0 then
		return {}
	end
	local cached = self._cache[player]
	if cached ~= nil and cached.Week == self:Week() and not anyCounts(cached, events) then
		return {}
	end
	local rounds: { [number]: RoundValue } = {}
	local ok, _, done = self:_write(player, function(profile: any, out: { Completion }, week: number)
		table.clear(rounds)
		local stored = self._rounds[player]
		for index, slot in profile.Quests.Slots do
			if slot.Paid == true then
				continue
			end
			local scoped = QuestMatch.scope(slot) == "Round"
			local key = roundKey(week, slot)
			local entry = if stored ~= nil then stored[index] else nil
			local round = if scoped and entry ~= nil and entry.Key == key then entry.Value else 0
			for _, event in events do
				slot.Progress, round = QuestMatch.advance(slot, event, round)
			end
			if scoped then
				rounds[index] = { Key = key, Value = round }
			end
			if slot.Progress >= slot.Target then
				self:_pay(profile, index, slot, week, out)
			end
		end
	end)
	if ok then
		local stored = self._rounds[player] or {}
		for index, entry in rounds do
			stored[index] = entry
		end
		self._rounds[player] = stored
	end
	return done
end

function QuestTracker.AddDamage(self: Tracker, player: any, hp: number)
	if type(hp) ~= "number" or hp ~= hp or hp <= 0 or hp == math.huge then
		return
	end
	self._damage[player] = (self._damage[player] or 0) + hp
end

-- Writes the summed damage as one Damage event (whole HP; the fraction waits for the next flush).
function QuestTracker.FlushDamage(self: Tracker, player: any?)
	local players: { any } = {}
	if player ~= nil then
		table.insert(players, player)
	else
		for who in self._damage do
			table.insert(players, who)
		end
	end
	for _, who in players do
		local pending = self._damage[who]
		if pending ~= nil then
			local amount = math.floor(pending)
			if amount >= 1 then
				self._damage[who] = pending - amount
				self:Feed(who, { { Source = "Damage", Amount = amount } })
			end
		end
	end
end

function QuestTracker.PendingDamage(self: Tracker, player: any): number
	return self._damage[player] or 0
end

function QuestTracker.RoundStarted(self: Tracker)
	table.clear(self._rounds)
end

function QuestTracker.RoundEnd(self: Tracker, player: any, info: RoundInfo): { Completion }
	if type(info) ~= "table" then
		return {}
	end
	local played = if type(info.PlayedSeconds) == "number" and info.PlayedSeconds == info.PlayedSeconds then info.PlayedSeconds else 0
	if played < self._config.MinRoundSeconds then
		return {}
	end
	local events: { QuestEvent } = {}
	local turf = whole(info.TurfPoints)
	if turf > 0 then
		table.insert(events, { Source = "Turf", Amount = turf })
	end
	local score = whole(info.Score)
	if score > 0 then
		table.insert(events, { Source = "Score", Amount = score })
	end
	if info.Left ~= true then
		table.insert(events, { Source = "RoundPlayed" })
		if info.Win == true then
			table.insert(events, { Source = "Win", ModeId = info.ModeId })
		end
		if whole(info.Kills) > whole(info.Deaths) then
			table.insert(events, { Source = "PositiveRound" })
		end
		if info.TopFive == true then
			table.insert(events, { Source = "TopFive" })
		end
		if info.Mvp == true then
			table.insert(events, { Source = "Mvp" })
		end
	end
	return self:Feed(player, events)
end

function QuestTracker.RoundCoins(self: Tracker, player: any, coins: number, playedSeconds: number?, left: boolean?): { Completion }
	local played = if type(playedSeconds) == "number" and playedSeconds == playedSeconds then playedSeconds else 0
	if left == true or played < self._config.MinRoundSeconds or whole(coins) <= 0 then
		return {}
	end
	return self:Feed(player, { { Source = "Coins", Amount = whole(coins) } })
end

-- Admin / dev: one slot's progress (clamped to 0..Target; reaching the target completes and pays).
function QuestTracker.SetProgress(self: Tracker, player: any, index: number, progress: number): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	if not isIndex(index) or type(progress) ~= "number" or progress ~= progress then
		return false, "BadArgs"
	end
	local result: string? = nil
	local ok, why = self:_write(player, function(profile: any, out: { Completion }, week: number)
		result = nil
		local slot = profile.Quests.Slots[index]
		if slot == nil then
			result = "NoQuest"
			return
		end
		if slot.Paid == true then
			result = "AlreadyDone"
			return
		end
		slot.Progress = math.clamp(math.floor(progress), 0, slot.Target)
		if slot.Progress >= slot.Target then
			self:_pay(profile, index, slot, week, out)
		end
	end)
	if not ok then
		return false, why
	end
	if result ~= nil then
		return false, result
	end
	return true, nil
end

function QuestTracker.Complete(self: Tracker, player: any, index: number): (boolean, string?)
	return self:SetProgress(player, index, math.huge)
end

-- Admin / dev: a fresh quest of the slot's tier (QuestDraw.replace), progress 0.
function QuestTracker.Reroll(self: Tracker, player: any, index: number): (boolean, string?)
	return self:_reroll(player, index, nil)
end

-- (Inventory build) The Quest Reroll consumable (see the header): unfinished slots only, pay(profile) in the same write.
function QuestTracker.RerollWith(self: Tracker, player: any, index: number, pay: (profile: any) -> string?): (boolean, string?)
	if type(pay) ~= "function" then
		return false, "BadArgs"
	end
	return self:_reroll(player, index, pay)
end

-- Reroll (pay nil: any slot, the weekly stream) and RerollWith (pay: unfinished slots, a clock-salted stream).
function QuestTracker._reroll(self: Tracker, player: any, index: number, pay: ((profile: any) -> string?)?): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	if not isIndex(index) then
		return false, "BadArgs"
	end
	local result: string? = nil
	local ok, why = self:_write(player, function(profile: any, _out: { Completion }, week: number)
		result = nil
		local quests = profile.Quests
		local current = quests.Slots[index]
		if current == nil then
			result = "NoQuest"
			return
		end
		-- (audit 2026-11-12, server_meta#13) a paid quest is never rerolled, by an admin either (complete then reroll paid
		-- the slot again and again); the Quest Reroll consumable also skips a finished one
		if current.Paid == true or (pay ~= nil and current.Progress >= current.Target) then
			result = "AlreadyDone"
			return
		end
		local context = self:_contextFor(profile)
		context.LastWeek = quests.LastWeek
		local config = self._config
		if pay ~= nil then
			config = table.clone(config)
			-- (audit 2026-11-12, shared#17) a server-side random salt (was the unix second, which a client could time)
			config.Salt = (tonumber(config.Salt) or 0) + rerollRandom:NextInteger(1, 1000000)
		end
		local fresh = QuestDraw.replace(quests.Slots, index, player.UserId, week, context, config)
		if fresh == nil then
			result = "NoReplacement"
			return
		end
		if pay ~= nil then
			local refusal = pay(profile)
			if refusal ~= nil then
				result = refusal
				return
			end
		end
		quests.Slots[index] = fresh
	end)
	if not ok then
		return false, why
	end
	if result ~= nil then
		return false, result
	end
	local stored = self._rounds[player]
	if stored ~= nil then
		stored[index] = nil
	end
	return true, nil
end

-- Admin / dev: a fresh draw for this week, as a reset would make it (LastWeek = the current slots' templates).
function QuestTracker.Redraw(self: Tracker, player: any): (boolean, string?)
	if self._config.Enabled ~= true then
		return false, "Disabled"
	end
	local ok, why = self:_write(player, function(profile: any, _out: { Completion }, week: number)
		local quests = profile.Quests
		local context = self:_contextFor(profile)
		local last = templatesOf(quests.Slots, self:_slots())
		context.LastWeek = last
		quests.Slots = QuestDraw.draw(player.UserId, week, context, self._config)
		quests.LastWeek = last
		quests.Week = week
	end)
	if ok then
		self._rounds[player] = nil
	end
	return ok, why
end

function QuestTracker.Get(self: Tracker, player: any): QuestsCopy?
	local profile = self._data.GetData(player)
	if type(profile) ~= "table" or type(profile.Quests) ~= "table" then
		return nil
	end
	local quests = profile.Quests
	local week = if type(quests.Week) == "number" then quests.Week else 0
	return {
		Week = week,
		ResetsAt = if week > 0 then QuestWeek.resetsAt(week, self._config) else 0,
		Slots = deepCopy(quests.Slots or {}),
		LastWeek = deepCopy(quests.LastWeek or {}),
	}
end

-- This round's value of a Round-scope slot (diagnostics, specs).
function QuestTracker.RoundValue(self: Tracker, player: any, index: number): number
	local stored = self._rounds[player]
	local entry = if stored ~= nil then stored[index] else nil
	return if entry ~= nil then entry.Value else 0
end

function QuestTracker.Forget(self: Tracker, player: any)
	self._cache[player] = nil
	self._rounds[player] = nil
	self._damage[player] = nil
end

return QuestTracker
