--!strict
--[[
	ConsumableService/ConsumableCore — the consumable rules on the server, over injected dependencies so specs run them on
	fakes (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md "Consumables"). The unit
	(ConsumableService) wires it to DataService, QuestService, Net and SecurityService. Nothing here yields.

	  core:Count(player, itemId) -> number
	  core:Give(player, itemId, count) -> (true, newCount, added) | (false, message)   clamped to ConsumableConfig.MaxOwned
	  core:Use(player, itemId, slot?) -> (ok, UseResult)
	  core:BoostActive(player, kind) -> boolean           kind "Xp" | "Coins"
	  core:Multiplier(player, kind) -> number              ConsumableConfig.Multiplier while active, else 1
	  core:HandleUseRequest(player, payload) -> UseResult  RequestUseItem: Use, then Notify UseItemResult to the player
	  ConsumableCore.messageOf(reason, itemId?) -> string  the user-facing line of a refusal (the Notify Text)

	UseResult = the Notify UseItemResult Data: { Ok, Reason?, ItemId, Until?, Slot? }
	  * Boost (XpBoost, CoinBoost): ONE Data.Update re-checks the count, sets Boosts[kind] = ConsumableConfig.extend(
	    Boosts[kind], now, Minutes) (= max(now, until) + Minutes * 60, capped at now + MaxBoostMinutes * 60) and takes one.
	    Until = the new unix time. Refused "Capped" when the cap leaves nothing to add (nothing is spent).
	  * QuestReroll: Slot must be 1..SlotCount (else "NoSlot"); deps.Quests.RerollWith(player, slot, pay) draws a
	    different quest for that slot (progress 0) and runs pay(profile) (take one) in the SAME write. QuestService
	    reasons map to: NoQuest / BadArgs -> "NoSlot", AlreadyDone -> "QuestDone", Disabled / NoReplacement -> "NoQuests".
	  * Reasons: Unknown (not a consumable id) | NotLoaded | NotEnough | Capped | NoSlot | QuestDone | NoQuests | Error
	    (a failed write, no consumable data yet (profile < v10), no QuestService). A refusal spends nothing.
	Every successful change asks for a save (Data.RequestSave); the PlayerDataSync that follows every DataService write
	carries the new Consumables / Boosts. An unknown item id in a request is reported to SecurityService (Low).
	Owner: InkShot Inventory build, helper S, 2026-10-13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)

export type UseResult = {
	Ok: boolean,
	Reason: string?,
	ItemId: string?,
	Until: number?,
	Slot: number?,
}

export type Logger = {
	Info: (self: any, format: string, ...any) -> (),
	Warn: (self: any, format: string, ...any) -> (),
}

export type QuestsLike = {
	-- (QuestService:RerollWith) a different quest in `index` (progress 0) and pay(profile) in the same write; pay
	-- returns a refusal reason (nothing changes) or nil. Returns (ok, why?).
	RerollWith: (player: any, index: number, pay: (profile: any) -> string?) -> (boolean, string?),
}

export type Deps = {
	Data: {
		GetData: (player: any) -> any,
		Update: (player: any, mutator: (profile: any) -> ()) -> (boolean, string?),
		RequestSave: (player: any) -> (),
	},
	Now: (() -> number)?, -- unix seconds (default os.time)
	Quests: (() -> QuestsLike?)?, -- QuestService, looked up when a reroll is used
	Fire: ((player: any, payload: any) -> ())?, -- Notify to one player
	Report: ((player: any, category: string, severity: string, detail: string?) -> ())?,
	SlotCount: number?, -- quest slots (default QuestConfig.SlotsPerWeek)
	Log: Logger?,
}

local ConsumableCore = {}
ConsumableCore.__index = ConsumableCore

ConsumableCore.ResultKind = "UseItemResult"
ConsumableCore.Category = "Inventory.UseItem" -- SecurityService category of an unknown item id

ConsumableCore.Reasons = table.freeze({
	Unknown = "Unknown",
	NotLoaded = "NotLoaded",
	NotEnough = "NotEnough",
	Capped = "Capped",
	NoSlot = "NoSlot",
	QuestDone = "QuestDone",
	NoQuests = "NoQuests",
	Error = "Error",
})

local R = ConsumableCore.Reasons

-- User-facing lines (admin commands and the Notify Text show them as they are).
ConsumableCore.Messages = table.freeze({
	Unknown = "Unknown item",
	NotLoaded = "Your profile isn't loaded yet",
	NotReady = "Items aren't ready yet (the profile has no item data)",
	Error = "Couldn't use it (nothing was spent)",
	Capped = string.format("That boost is already at its %d hour limit", ConsumableConfig.MaxBoostMinutes // 60),
	NoSlot = "Pick one of your quests",
	QuestDone = "That quest is already done",
	NoQuests = "There's no new quest to swap in right now",
	GiveCount = string.format("Give 1 to %d", ConsumableConfig.MaxGive),
})

local M = ConsumableCore.Messages

type CoreFields = {
	_deps: Deps,
	_used: number,
}

export type ConsumableCore = typeof(setmetatable({} :: CoreFields, ConsumableCore))

function ConsumableCore.new(deps: Deps): ConsumableCore
	assert(type(deps) == "table" and type(deps.Data) == "table", "ConsumableCore.new: deps.Data is required")
	return setmetatable({ _deps = deps, _used = 0 } :: CoreFields, ConsumableCore)
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isWhole(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value == math.floor(value) and value >= low and value <= high
end

local function countIn(profile: any, itemId: string): number
	local owned = if type(profile) == "table" then profile.Consumables else nil
	local value = if type(owned) == "table" then owned[itemId] else nil
	return if type(value) == "number" and value == value then math.max(math.floor(value), 0) else 0
end
ConsumableCore.countIn = countIn

local function nameOf(itemId: string?): string
	local item = if itemId ~= nil then ConsumableConfig.Items[itemId] else nil
	return if item ~= nil then item.Name else "item"
end

-- The user-facing line of a refusal (reason codes above); "" for nil.
function ConsumableCore.messageOf(reason: string?, itemId: string?): string
	if reason == nil then
		return ""
	elseif reason == R.NotEnough then
		return string.format("You don't have any %s", nameOf(itemId))
	end
	return (M :: any)[reason] or M.Error
end

-- Takes one `itemId` from profile.Consumables inside a write; returns a refusal reason or nil.
function ConsumableCore.take(profile: any, itemId: string): string?
	if type(profile) ~= "table" or type(profile.Consumables) ~= "table" then
		return R.Error
	end
	local have = countIn(profile, itemId)
	if have < 1 then
		return R.NotEnough
	end
	profile.Consumables[itemId] = have - 1
	return nil
end

function ConsumableCore._now(self: ConsumableCore): number
	local now = self._deps.Now
	return if now ~= nil then now() else os.time()
end

function ConsumableCore._log(self: ConsumableCore, warnLevel: boolean, format: string, ...: any)
	local log = self._deps.Log
	if log == nil then
		return
	end
	if warnLevel then
		log:Warn(format, ...)
	else
		log:Info(format, ...)
	end
end

------------------------------------------------------------------------------------------------
-- Counts and gifts
------------------------------------------------------------------------------------------------

function ConsumableCore.Count(self: ConsumableCore, player: any, itemId: string): number
	return countIn(self._deps.Data.GetData(player), itemId)
end

function ConsumableCore.Give(self: ConsumableCore, player: any, itemId: any, count: any): (boolean, any, number?)
	if not ConsumableConfig.IsItem(itemId) then
		return false, M.Unknown
	end
	-- (audit 2026-11-13, Lows: server_meta#32) 1..ConsumableConfig.MaxGive per call, as M.GiveCount says (any count was taken)
	if not isWhole(count, 1, ConsumableConfig.MaxGive) then
		return false, M.GiveCount
	end
	if self._deps.Data.GetData(player) == nil then
		return false, M.NotLoaded
	end
	local newCount, added, missing = 0, 0, false
	local ok, why = self._deps.Data.Update(player, function(profile: any)
		newCount, added, missing = 0, 0, false
		local owned = profile.Consumables
		if type(owned) ~= "table" then
			missing = true
			return
		end
		local have = countIn(profile, itemId)
		newCount = math.min(have + math.min(count, ConsumableConfig.MaxOwned), ConsumableConfig.MaxOwned)
		added = math.max(newCount - have, 0)
		owned[itemId] = newCount
	end)
	if not ok then
		return false, if why == "NotLoaded" then M.NotLoaded else string.format("Couldn't save (%s)", tostring(why))
	end
	if missing then
		return false, M.NotReady
	end
	if added > 0 then
		self._deps.Data.RequestSave(player)
	end
	return true, newCount, added
end

------------------------------------------------------------------------------------------------
-- Boosts
------------------------------------------------------------------------------------------------

function ConsumableCore.BoostActive(self: ConsumableCore, player: any, kind: string): boolean
	local data = self._deps.Data.GetData(player)
	return ConsumableConfig.isActive(if type(data) == "table" then data.Boosts else nil, kind, self:_now())
end

function ConsumableCore.Multiplier(self: ConsumableCore, player: any, kind: string): number
	local data = self._deps.Data.GetData(player)
	return ConsumableConfig.multiplierOf(if type(data) == "table" then data.Boosts else nil, kind, self:_now())
end

------------------------------------------------------------------------------------------------
-- Use
------------------------------------------------------------------------------------------------

function ConsumableCore._useBoost(self: ConsumableCore, player: any, item: ConsumableConfig.Item): (boolean, UseResult)
	local kind = item.Boost :: string
	local now = self:_now()
	local declined: string? = nil
	local untilValue = 0
	local ok = self._deps.Data.Update(player, function(profile: any)
		declined, untilValue = nil, 0
		if type(profile.Consumables) ~= "table" or type(profile.Boosts) ~= "table" then
			declined = R.Error
			return
		end
		if countIn(profile, item.Id) < 1 then
			declined = R.NotEnough
			return
		end
		local before = ConsumableConfig.untilOf(profile.Boosts, kind)
		local after = ConsumableConfig.extend(before, now, item.Minutes or 0)
		if after <= math.max(before, math.floor(now)) then
			declined = R.Capped
			return
		end
		ConsumableCore.take(profile, item.Id)
		profile.Boosts[kind] = after
		untilValue = after
	end)
	if not ok then
		return false, { Ok = false, Reason = R.Error, ItemId = item.Id }
	end
	if declined ~= nil then
		return false, { Ok = false, Reason = declined, ItemId = item.Id }
	end
	self._deps.Data.RequestSave(player)
	return true, { Ok = true, ItemId = item.Id, Until = untilValue }
end

local QUEST_REASONS: { [string]: string } = {
	NoQuest = R.NoSlot,
	BadArgs = R.NoSlot,
	AlreadyDone = R.QuestDone,
	Disabled = R.NoQuests,
	NoReplacement = R.NoQuests,
	NotLoaded = R.NotLoaded,
	NotEnough = R.NotEnough,
}

function ConsumableCore._useReroll(self: ConsumableCore, player: any, item: ConsumableConfig.Item, slot: any): (boolean, UseResult)
	local slots = self._deps.SlotCount or QuestConfig.SlotsPerWeek
	if not isWhole(slot, 1, slots) then
		return false, { Ok = false, Reason = R.NoSlot, ItemId = item.Id }
	end
	local lookup = self._deps.Quests
	local quests = if lookup ~= nil then lookup() else nil
	if quests == nil or type(quests.RerollWith) ~= "function" then
		return false, { Ok = false, Reason = R.Error, ItemId = item.Id, Slot = slot }
	end
	local paid = false
	local ok, why = quests.RerollWith(player, slot, function(profile: any): string?
		paid = false
		local refusal = ConsumableCore.take(profile, item.Id)
		paid = refusal == nil
		return refusal
	end)
	if not ok or not paid then
		local reason = if why ~= nil then (QUEST_REASONS[why] or (if (R :: any)[why] ~= nil then why else R.Error)) else R.Error
		return false, { Ok = false, Reason = reason, ItemId = item.Id, Slot = slot }
	end
	self._deps.Data.RequestSave(player)
	return true, { Ok = true, ItemId = item.Id, Slot = slot }
end

function ConsumableCore.Use(self: ConsumableCore, player: any, itemId: any, slot: any): (boolean, UseResult)
	local item = if ConsumableConfig.IsItem(itemId) then ConsumableConfig.Items[itemId] else nil
	if item == nil then
		return false, { Ok = false, Reason = R.Unknown, ItemId = if type(itemId) == "string" then itemId else nil }
	end
	local data = self._deps.Data.GetData(player)
	if data == nil then
		return false, { Ok = false, Reason = R.NotLoaded, ItemId = item.Id }
	end
	if type(data.Consumables) ~= "table" then
		return false, { Ok = false, Reason = R.Error, ItemId = item.Id }
	end
	if countIn(data, item.Id) < 1 then
		return false, { Ok = false, Reason = R.NotEnough, ItemId = item.Id }
	end
	local ok, result
	if item.Kind == "Boost" then
		ok, result = self:_useBoost(player, item)
	else
		ok, result = self:_useReroll(player, item, slot)
	end
	if ok then
		self._used += 1
		self:_log(
			false,
			"%s (%d) used %s%s",
			tostring(player.Name),
			player.UserId,
			item.Id,
			if result.Until ~= nil
				then string.format(" (until %d, %d min left)", result.Until, math.floor((result.Until - self:_now()) / 60))
				elseif result.Slot ~= nil then string.format(" on quest %d", result.Slot)
				else ""
		)
	end
	return ok, result
end

-- RequestUseItem (validated by RequestSchemas): Use, report an unknown id, answer with Notify UseItemResult.
function ConsumableCore.HandleUseRequest(self: ConsumableCore, player: any, payload: any): UseResult
	local itemId = if type(payload) == "table" then payload.ItemId else nil
	local slot = if type(payload) == "table" then payload.Slot else nil
	local ran, ok, result = pcall(self.Use, self, player, itemId, slot)
	if not ran then
		self:_log(true, "[Items] use failed for %s: %s", tostring(player and player.Name), tostring(ok))
		result = { Ok = false, Reason = R.Error, ItemId = if type(itemId) == "string" then itemId else nil }
	end
	local answer: UseResult = result
	if answer.Reason == R.Unknown then
		local report = self._deps.Report
		if report ~= nil then
			pcall(report, player, ConsumableCore.Category, "Low", "Unknown: " .. tostring(itemId))
		end
	end
	local fire = self._deps.Fire
	if fire ~= nil then
		local sent, problem = pcall(fire, player, {
			Kind = ConsumableCore.ResultKind,
			Text = ConsumableCore.messageOf(answer.Reason, answer.ItemId),
			Data = answer,
		})
		if not sent then
			self:_log(true, "[Items] UseItemResult to %s failed: %s", tostring(player and player.Name), tostring(problem))
		end
	end
	return answer
end

function ConsumableCore.State(self: ConsumableCore): { [string]: any }
	return { Used = self._used }
end

return ConsumableCore
