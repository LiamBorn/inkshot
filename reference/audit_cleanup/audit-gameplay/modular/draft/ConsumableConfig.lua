--!strict
--[[
	ConsumableConfig — the Inventory's consumables (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/
	PLAN.md §3, build/CONTRACT.md "Consumables"; user decisions D1/D2: 2× XP, 2× Coins and Quest Reroll, earned from the
	weekly quests first). Pure data and pure helpers, deep-frozen: the server (ConsumableService, ProgressionService
	Progression, QuestService QuestTracker) and the client (the Inventory screen) read the same numbers.

	  ConsumableConfig.Items[id]        { Id, Name, Kind ("Boost" | "QuestReroll"), Boost? ("Xp" | "Coins"), Minutes?,
	                                      Order, Icon (rbxassetid, the tile picture), Desc }
	  ConsumableConfig.List             the items in Order
	  ConsumableConfig.IsItem(id) -> boolean
	  ConsumableConfig.BoostKinds       { "Xp", "Coins" }: the keys of the profile's Boosts (schema v10)
	  ConsumableConfig.MaxOwned         999 of one item (profile Consumables counts are 0..MaxOwned)
	  ConsumableConfig.MaxGive          100 (admin `item` per call)
	  ConsumableConfig.MaxBoostMinutes  600: a boost never runs further ahead than this (stacking cap)
	  ConsumableConfig.Multiplier       2 (XP or coins while the boost runs)
	  ConsumableConfig.QuestRewards     { [quest slot index] = item id }: the consumable each weekly quest slot pays on top
	                                    of its coins (QuestTracker, in the completion's own write)
	  ConsumableConfig.XpBoostLabel / CoinBoostLabel   the RewardGranted line labels of the boosts' extra XP / coins
	Boost times are UNIX SECONDS (the server's os.time()); a boost is active while now < until. The client compares
	them with workspace:GetServerTimeNow() (also unix seconds, server-synced).
	  ConsumableConfig.untilOf(boosts, kind) -> number              0 = never used
	  ConsumableConfig.isActive(boosts, kind, now) -> boolean
	  ConsumableConfig.multiplierOf(boosts, kind, now) -> number     Multiplier while active, else 1
	  ConsumableConfig.remaining(boosts, kind, now) -> number        whole seconds left (0 when off)
	  ConsumableConfig.extend(until, now, minutes) -> number         max(now, until) + minutes * 60, capped at
	                                                                 now + MaxBoostMinutes * 60 (whole seconds; never
	                                                                 less than `until`)
	  ConsumableConfig.boostOf(itemId) -> "Xp" | "Coins" | nil
	Owner: InkShot Inventory build, helper S, 2026-10-13.
]]

export type BoostKind = "Xp" | "Coins"
export type Item = {
	Id: string,
	Name: string,
	Kind: string, -- "Boost" | "QuestReroll"
	Boost: BoostKind?, -- Kind "Boost": which reward it doubles
	Minutes: number?, -- Kind "Boost": minutes one use adds
	Order: number, -- the Inventory's order
	Icon: string, -- the Inventory tile's picture (rbxassetid)
	Desc: string,
	Rarity: string, -- (audit 2026-11-12, Modular) the card's rarity (ItemCatalog rarity names): all "Rare" today
}

local ConsumableConfig = {}

ConsumableConfig.MaxOwned = 999
ConsumableConfig.MaxGive = 100
ConsumableConfig.MaxBoostMinutes = 600
ConsumableConfig.Multiplier = 2
ConsumableConfig.BoostKinds = table.freeze({ "Xp", "Coins" } :: { BoostKind })
ConsumableConfig.XpBoostLabel = "XP Boost"
ConsumableConfig.CoinBoostLabel = "Coin Boost"

-- stylua: ignore
local DEFS: { [string]: any } = {
	XpBoost     = { Name = "2× XP Boost",   Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, Rarity = "Rare", Icon = "rbxassetid://101572024976062", Desc = "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." },
	CoinBoost   = { Name = "2× Coin Boost", Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, Rarity = "Rare", Icon = "rbxassetid://76431255525009",  Desc = "Double coins from every match (and every splat bonus) for 30 minutes." },
	QuestReroll = { Name = "Quest Reroll",  Kind = "QuestReroll",                         Order = 3, Rarity = "Rare", Icon = "rbxassetid://135136708363230", Desc = "Swap one of this week's quests for a brand new one. Your progress on it resets." },
}

local items: { [string]: Item } = {}
local list: { Item } = {}
for id, def in DEFS do
	assert(def.Kind == "Boost" or def.Kind == "QuestReroll", "ConsumableConfig: unknown kind " .. tostring(def.Kind))
	assert(type(def.Icon) == "string" and string.sub(def.Icon, 1, 13) == "rbxassetid://", "ConsumableConfig: " .. id .. " needs an Icon")
	if def.Kind == "Boost" then
		assert(table.find(ConsumableConfig.BoostKinds, def.Boost) ~= nil, "ConsumableConfig: unknown boost " .. tostring(def.Boost))
		assert(type(def.Minutes) == "number" and def.Minutes > 0, "ConsumableConfig: " .. id .. " needs Minutes")
	end
	local item: Item = table.freeze({
		Id = id,
		Name = def.Name,
		Kind = def.Kind,
		Boost = def.Boost,
		Minutes = def.Minutes,
		Order = def.Order,
		Icon = def.Icon,
		Desc = def.Desc,
		Rarity = def.Rarity,
	})
	items[id] = item
	table.insert(list, item)
end
table.sort(list, function(a: Item, b: Item): boolean
	return a.Order < b.Order
end)

ConsumableConfig.Items = table.freeze(items)
ConsumableConfig.List = table.freeze(list)

-- The consumable each weekly quest slot (QuestConfig tier order: Easy, Medium, Hard) pays when it completes.
ConsumableConfig.QuestRewards = table.freeze({ [1] = "XpBoost", [2] = "CoinBoost", [3] = "QuestReroll" } :: { [number]: string })
for _, id in ConsumableConfig.QuestRewards do
	assert(items[id] ~= nil, "ConsumableConfig: QuestRewards names an unknown item " .. id)
end

function ConsumableConfig.IsItem(id: any): boolean
	return type(id) == "string" and items[id] ~= nil
end

function ConsumableConfig.boostOf(itemId: any): BoostKind?
	local item = if type(itemId) == "string" then items[itemId] else nil
	return if item ~= nil and item.Kind == "Boost" then item.Boost else nil
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Unix seconds the `kind` boost runs until in a profile's (or view's) Boosts table; 0 when never used or unreadable.
function ConsumableConfig.untilOf(boosts: any, kind: string): number
	local value = if type(boosts) == "table" then boosts[kind] else nil
	return if finite(value) and value > 0 then value else 0
end

function ConsumableConfig.isActive(boosts: any, kind: string, now: number): boolean
	return ConsumableConfig.untilOf(boosts, kind) > now
end

function ConsumableConfig.multiplierOf(boosts: any, kind: string, now: number): number
	return if ConsumableConfig.isActive(boosts, kind, now) then ConsumableConfig.Multiplier else 1
end

function ConsumableConfig.remaining(boosts: any, kind: string, now: number): number
	return math.max(0, math.floor(ConsumableConfig.untilOf(boosts, kind) - now))
end

-- The new `until` after one use of `minutes`: max(now, until) + minutes * 60, never past now + MaxBoostMinutes * 60.
function ConsumableConfig.extend(untilValue: number?, now: number, minutes: number): number
	local base = math.floor(now)
	local current = if finite(untilValue) then math.floor(untilValue :: number) else 0
	local start = math.max(base, current)
	local cap = base + ConsumableConfig.MaxBoostMinutes * 60
	return math.max(math.min(start + math.floor(minutes * 60), cap), current) -- never shortens a running boost
end

return table.freeze(ConsumableConfig)
