--!strict
--[[
	PuppetPool — reuses built puppets so spawning/despawning combatants never rebuilds rigs.

	Owner: Chat 18. Generic over the item type so tests can pool cheap fakes. Released items are
	kept up to `maxPooled`; extra ones are destroyed. Stats: Active (acquired and not released),
	Pooled (idle), Built (total ever created by the factory).
]]

export type Stats = { Active: number, Pooled: number, Built: number }

export type Pool<T> = {
	Acquire: (self: Pool<T>) -> T,
	Release: (self: Pool<T>, item: T) -> (),
	Prewarm: (self: Pool<T>, count: number) -> (),
	GetStats: (self: Pool<T>) -> Stats,
	Destroy: (self: Pool<T>) -> (),
}

local PuppetPool = {}

--[[
	factory() builds an item; reset(item) prepares it for the idle list (hide, unparent);
	destroy(item) frees it.
]]
function PuppetPool.new<T>(factory: () -> T, reset: (T) -> (), destroy: (T) -> (), maxPooled: number): Pool<T>
	assert(type(factory) == "function", "PuppetPool.new: factory must be a function")
	assert(type(maxPooled) == "number" and maxPooled >= 0, "PuppetPool.new: maxPooled must be >= 0")
	local idle: { T } = {}
	local active: { [T]: boolean } = {}
	local activeCount = 0
	local built = 0

	local pool = {} :: Pool<T>

	function pool.Acquire(_self: Pool<T>): T
		local item = table.remove(idle)
		if item == nil then
			item = factory()
			built += 1
		end
		active[item :: T] = true
		activeCount += 1
		return item :: T
	end

	function pool.Release(_self: Pool<T>, item: T)
		if not active[item] then
			return -- double release is a no-op
		end
		active[item] = nil
		activeCount -= 1
		reset(item)
		if #idle < maxPooled then
			table.insert(idle, item)
		else
			destroy(item)
		end
	end

	function pool.Prewarm(_self: Pool<T>, count: number)
		while #idle < math.min(count, maxPooled) do
			local item = factory()
			built += 1
			reset(item)
			table.insert(idle, item)
		end
	end

	function pool.GetStats(_self: Pool<T>): Stats
		return { Active = activeCount, Pooled = #idle, Built = built }
	end

	function pool.Destroy(_self: Pool<T>)
		for _, item in idle do
			destroy(item)
		end
		table.clear(idle)
		for item in active do
			destroy(item)
		end
		table.clear(active)
		activeCount = 0
	end

	return pool
end

return PuppetPool
