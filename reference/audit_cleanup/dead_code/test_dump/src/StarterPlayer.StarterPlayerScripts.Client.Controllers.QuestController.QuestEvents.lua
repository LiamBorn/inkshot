--!strict
--[[
	QuestEvents — the local player's weekly-quest moments on the client, shared by the parts that show them without
	any of them depending on another (reference/quests/PLAN.md §5, CONTRACT.md §6):
	  * FXController.QuestBurst plays the eruption and fires Started / Counted / Finished for the owner's own quests;
	  * MatchHud's HudCallouts listens for the "QUEST COMPLETE!" call-out and its "+500 Coins" counting up;
	  * LobbyController.ProfileAdapter holds a paid quest's coins off the lobby's coin counter until its eruption lands
	    (or HoldSeconds at most): QuestBurst holds on the server's Notify and releases when the coins have landed.
	No controller requires; nothing yields. One copy per client (module state).

	  QuestEvents.Started: Signal<(Showing)>             the owner's eruption starts
	  QuestEvents.Counted: Signal<(key, counted, amount)> its coins land (counted: coins so far, the last = amount)
	  QuestEvents.Finished: Signal<(key)>                 its coins have all landed (or it was cut short)
	  QuestEvents.HoldChanged: Signal<()>                 the coins held off the counter changed

	  QuestEvents.noteCoins(raw)                          the coins the latest profile view showed (ProfileAdapter)
	  QuestEvents.hold(key, amount, seconds, now?)        hold `amount` back for `seconds` at most
  QuestEvents.extend(key, seconds, now?) -> boolean   (lead, playtest 2026-10-10) a running hold now ends `seconds`
                                                       from now (QuestBurst: when a queued eruption finally starts)
	  QuestEvents.release(key) -> boolean
	  QuestEvents.shownCoins(raw, now?) -> number          what the counter shows for `raw`: raw minus the held coins,
	                                                       never below what it showed before the payment (a hold made
	                                                       after its profile view arrived holds nothing back)
	  QuestEvents.held(now?) -> number                    the coins held back now (sum)
	  QuestEvents.reset()                                 specs: no holds, no coins seen, no banner
	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) QuestController's QuestToast shows the owner's
	completions on their own screen (QuestCompletedScreen); while it is bound the HUD's call-out stands down:
	  QuestEvents.setBanner(bound)                        QuestController: the banner is bound (true) / gone (false)
	  QuestEvents.hasBanner() -> boolean                  HudCallouts: skip its own QUEST COMPLETE! call-out

	Owner: weekly quests build, client helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

export type Showing = {
	Key: string,
	Text: string, -- the quest's text
	Amount: number, -- the reward's real amount ("+500")
	Kind: string, -- the reward's kind ("Coins")
	Lobby: boolean, -- played from the lobby's display puppet (no HUD then)
}

type Hold = { Amount: number, Until: number, Base: number? }

local QuestEvents = {
	Started = Signal.new() :: Signal.Signal<Showing>,
	Counted = Signal.new() :: Signal.Signal<string, number, number>,
	Finished = Signal.new() :: Signal.Signal<string>,
	HoldChanged = Signal.new() :: Signal.Signal<()>,
}

local holds: { [string]: Hold } = {}
local lastCoins: number? = nil
local bannerBound = false -- (2026-10-11, quest banner) QuestController's QuestToast is bound

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

local function prune(now: number): boolean
	local removed = false
	for key, entry in holds do
		if entry.Until <= now then
			holds[key] = nil
			removed = true
		end
	end
	return removed
end

function QuestEvents.noteCoins(raw: number)
	if finite(raw) then
		lastCoins = raw
	end
end

function QuestEvents.hold(key: string, amount: number, seconds: number, now: number?)
	if type(key) ~= "string" or not finite(amount) or amount <= 0 or not finite(seconds) or seconds <= 0 then
		return
	end
	local at = if now ~= nil then now else os.clock()
	holds[key] = { Amount = amount, Until = at + seconds, Base = lastCoins }
	QuestEvents.HoldChanged:Fire()
	if now == nil then
		-- the hold runs out by itself: the counter shows everything again
		task.delay(seconds + 0.05, function()
			if prune(os.clock()) then
				QuestEvents.HoldChanged:Fire()
			end
		end)
	end
end

function QuestEvents.extend(key: string, seconds: number, now: number?): boolean
	local entry = holds[key]
	if entry == nil or not finite(seconds) or seconds <= 0 then
		return false
	end
	local at = if now ~= nil then now else os.clock()
	entry.Until = at + seconds
	QuestEvents.HoldChanged:Fire()
	if now == nil then
		task.delay(seconds + 0.05, function()
			if prune(os.clock()) then
				QuestEvents.HoldChanged:Fire()
			end
		end)
	end
	return true
end

function QuestEvents.release(key: string): boolean
	if holds[key] == nil then
		return false
	end
	holds[key] = nil
	QuestEvents.HoldChanged:Fire()
	return true
end

function QuestEvents.held(now: number?): number
	local at = if now ~= nil then now else os.clock()
	local total = 0
	for _, entry in holds do
		if entry.Until > at then
			total += entry.Amount
		end
	end
	return total
end

function QuestEvents.shownCoins(raw: number, now: number?): number
	if not finite(raw) then
		return 0
	end
	local at = if now ~= nil then now else os.clock()
	local total = 0
	local floor = math.huge
	for _, entry in holds do
		if entry.Until > at then
			total += entry.Amount
			if entry.Base ~= nil then
				floor = math.min(floor, entry.Base :: number)
			end
		end
	end
	if total <= 0 then
		return raw
	end
	if floor == math.huge then
		return math.max(0, raw - total) -- no view seen before the payment: hold the whole amount
	end
	return math.max(0, math.max(math.min(raw, floor), raw - total))
end

-- (2026-10-11, quest banner) the "Quest Completed" banner shows the owner's completions (QuestController)
function QuestEvents.setBanner(bound: boolean)
	bannerBound = bound == true
end

function QuestEvents.hasBanner(): boolean
	return bannerBound
end

function QuestEvents.reset()
	table.clear(holds)
	lastCoins = nil
	bannerBound = false
end

return QuestEvents
