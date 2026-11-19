--!strict
--[[
	EquipSender — the Equip frame's requests (reference/equip_frame/PLAN.md §7): the lobby's own remotes, no new ones.
	  RequestSaveLoadout   (Remotes: burst 4, 1 per s)  LoadoutRules.payload(index, loadout)
	  RequestSelectLoadout (Remotes: burst 5, 2 per s)  { Index }
	Saves wait Debounce seconds after the last change (quick picks merge into one save) and both mirror the server's
	rate limits with token buckets, so nothing is refused for flooding. Flush(now) sends everything due at once (the
	lock, RESPAWN NOW, SPAWN): order is select, then saves.

	  EquipSender.new(fire, clock?) -> Sender         fire(name, payload) -> boolean
	  :Save(index, payload, now)   :Select(index, now)   :Step(now)   :Flush(now)   :Pending() -> number
	  :Inspect() -> { Sent = { names }, Pending, ... }
]]

local EquipSender = {}
EquipSender.__index = EquipSender

EquipSender.Debounce = 0.35
EquipSender.Limits = table.freeze({
	RequestSaveLoadout = table.freeze({ Burst = 4, PerSecond = 1 }),
	RequestSelectLoadout = table.freeze({ Burst = 5, PerSecond = 2 }),
})

type Bucket = { Tokens: number, At: number }

export type Sender = typeof(setmetatable(
	{} :: {
		_fire: (name: string, payload: any) -> boolean,
		_saves: { [number]: { Payload: any, Due: number } },
		_select: number?,
		_buckets: { [string]: Bucket },
		_sent: { string },
	},
	EquipSender
))

function EquipSender.new(fire: (name: string, payload: any) -> boolean): Sender
	local buckets: { [string]: Bucket } = {}
	for name, limit in EquipSender.Limits do
		buckets[name] = { Tokens = limit.Burst, At = -math.huge }
	end
	return setmetatable({
		_fire = fire,
		_saves = {},
		_select = nil,
		_buckets = buckets,
		_sent = {},
	}, EquipSender)
end

local function refill(self: Sender, name: string, now: number): Bucket
	local bucket = self._buckets[name]
	local limit = EquipSender.Limits[name]
	if bucket.At == -math.huge then
		bucket.At = now
	end
	bucket.Tokens = math.min(limit.Burst, bucket.Tokens + math.max(0, now - bucket.At) * limit.PerSecond)
	bucket.At = now
	return bucket
end

local function take(self: Sender, name: string, now: number): boolean
	local bucket = refill(self, name, now)
	if bucket.Tokens >= 1 then
		bucket.Tokens -= 1
		return true
	end
	return false
end

local function send(self: Sender, name: string, payload: any): boolean
	local ok = self._fire(name, payload)
	table.insert(self._sent, name)
	if #self._sent > 32 then
		table.remove(self._sent, 1)
	end
	return ok
end

-- The latest loadout for `index` replaces any save still waiting for it.
function EquipSender.Save(self: Sender, index: number, payload: any, now: number)
	self._saves[index] = { Payload = payload, Due = now + EquipSender.Debounce }
end

function EquipSender.Select(self: Sender, index: number, now: number)
	self._select = index
	self:Step(now)
end

local function sendDue(self: Sender, now: number, force: boolean)
	local selection = self._select
	if selection ~= nil and take(self, "RequestSelectLoadout", now) then
		self._select = nil
		send(self, "RequestSelectLoadout", { Index = selection })
	end
	if self._select ~= nil then
		return -- a select still waiting: saves go after it (the server applies them in order)
	end
	local indices: { number } = {}
	for index in self._saves do
		table.insert(indices, index)
	end
	table.sort(indices)
	for _, index in indices do
		local item = self._saves[index]
		if (force or now >= item.Due) and take(self, "RequestSaveLoadout", now) then
			self._saves[index] = nil
			send(self, "RequestSaveLoadout", item.Payload)
		end
	end
end

function EquipSender.Step(self: Sender, now: number)
	sendDue(self, now, false)
end

-- Everything due now (ignores the debounce, still respects the rate limits).
function EquipSender.Flush(self: Sender, now: number)
	sendDue(self, now, true)
end

function EquipSender.Pending(self: Sender): number
	local count = if self._select ~= nil then 1 else 0
	for _ in self._saves do
		count += 1
	end
	return count
end

function EquipSender.Inspect(self: Sender): { [string]: any }
	return { Sent = table.clone(self._sent), Pending = self:Pending(), Select = self._select }
end

return EquipSender
