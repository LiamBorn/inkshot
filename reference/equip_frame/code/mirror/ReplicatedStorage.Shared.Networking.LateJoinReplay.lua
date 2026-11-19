--!strict
--[[
	LateJoinReplay — a keyed log of the reliable events that describe something still in progress
	(a bomb in flight, a special running, a cloud raining, a super jump marker), so a client that
	joins late (CharacterService.ClientReady) can be sent those events, in order, and draw what it
	missed (Chat 25). Pure and transport-free: the owning service chooses the keys, says when an
	entity starts / continues / ends, and fires the entries itself.

		local log = LateJoinReplay.new(maxPerKey?)   -- default 16 events per entity (oldest kept: the start)
		log:Start(key, payload)                      -- (re)starts an entity's log with this event
		log:Add(key, payload)                        -- appends when the entity is logged, else ignored
		log:Finish(key)                              -- the entity ended: forget it
		log:Entries(keep?) -> { any }                -- every live entity's events (entity start order);
		                                             -- keep(key) == false forgets a stale entity instead
		log:Count() -> number                        -- live entities
		log:Clear()
	Owner: Chat 25 (Documentation/PERFORMANCE.md, late-join replay).
]]

local DEFAULT_MAX_PER_KEY = 16

export type LateJoinReplay = {
	Start: (self: LateJoinReplay, key: any, payload: any) -> (),
	Add: (self: LateJoinReplay, key: any, payload: any) -> (),
	Finish: (self: LateJoinReplay, key: any) -> (),
	Entries: (self: LateJoinReplay, keep: ((key: any) -> boolean)?) -> { any },
	Count: (self: LateJoinReplay) -> number,
	Clear: (self: LateJoinReplay) -> (),
}

local LateJoinReplay = {}

function LateJoinReplay.new(maxPerKey: number?): LateJoinReplay
	local limit = maxPerKey or DEFAULT_MAX_PER_KEY
	if type(limit) ~= "number" or limit < 1 then
		error("LateJoinReplay.new: maxPerKey must be >= 1", 2)
	end
	local logs: { [any]: { any } } = {}
	local order: { any } = {}
	local live = 0

	local log = {} :: LateJoinReplay

	function log.Start(_self: LateJoinReplay, key: any, payload: any)
		if key == nil then
			error("LateJoinReplay:Start: key is required", 2)
		end
		if logs[key] == nil then
			live += 1
		else
			-- restarted: move it to the end of the start order
			local index = table.find(order, key)
			if index ~= nil then
				table.remove(order, index)
			end
		end
		logs[key] = { payload }
		table.insert(order, key)
	end

	function log.Add(_self: LateJoinReplay, key: any, payload: any)
		local entries = if key ~= nil then logs[key] else nil
		if entries ~= nil and #entries < limit then
			table.insert(entries, payload)
		end
	end

	function log.Finish(_self: LateJoinReplay, key: any)
		if key == nil or logs[key] == nil then
			return
		end
		logs[key] = nil
		live -= 1
		local index = table.find(order, key)
		if index ~= nil then
			table.remove(order, index)
		end
	end

	function log.Entries(self: LateJoinReplay, keep: ((key: any) -> boolean)?): { any }
		local result: { any } = {}
		local stale: { any } = {}
		for _, key in order do
			if keep ~= nil and not keep(key) then
				table.insert(stale, key) -- ended without its closing event (safety net)
			else
				for _, payload in logs[key] do
					table.insert(result, payload)
				end
			end
		end
		for _, key in stale do
			self:Finish(key)
		end
		return result
	end

	function log.Count(_self: LateJoinReplay): number
		return live
	end

	function log.Clear(_self: LateJoinReplay)
		table.clear(logs)
		table.clear(order)
		live = 0
	end

	return log
end

return LateJoinReplay
