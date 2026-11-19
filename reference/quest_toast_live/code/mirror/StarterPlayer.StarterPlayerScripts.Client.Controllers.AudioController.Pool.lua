--!strict
--[[
	Pool — a bounded object pool (voices, emitters): Acquire reuses a free object or creates one,
	Release resets it and keeps it while fewer than `maxFree` are free (otherwise it is destroyed).
	Releasing an object the pool does not consider active is ignored, so double releases are safe.
	Pure bookkeeping around caller-supplied create / reset / destroy functions (specs use tables).
	Owner: Chat 19.
]]

export type Stats = {
	Created: number, -- objects ever created
	Reused: number, -- acquisitions served from the free list
	Active: number, -- acquired and not yet released
	Free: number, -- waiting in the free list
	Destroyed: number, -- released beyond maxFree, or cleared
}

export type Pool<T> = {
	Acquire: (self: Pool<T>) -> T,
	Release: (self: Pool<T>, object: T) -> boolean,
	IsActive: (self: Pool<T>, object: T) -> boolean,
	ForEachActive: (self: Pool<T>, visit: (T) -> ()) -> (),
	GetStats: (self: Pool<T>) -> Stats,
	Clear: (self: Pool<T>) -> (),
	_create: () -> T,
	_reset: ((T) -> ())?,
	_destroy: ((T) -> ())?,
	_maxFree: number,
	_free: { T },
	_active: { [T]: boolean },
	_stats: Stats,
}

local Pool = {}
Pool.__index = Pool

function Pool.new<T>(create: () -> T, reset: ((T) -> ())?, destroy: ((T) -> ())?, maxFree: number): Pool<T>
	if type(create) ~= "function" then
		error("Pool.new: create must be a function", 2)
	end
	if type(maxFree) ~= "number" or maxFree ~= maxFree or maxFree < 0 then
		error("Pool.new: maxFree must be a number >= 0", 2)
	end
	local self = setmetatable({}, Pool) :: any
	self._create = create
	self._reset = reset
	self._destroy = destroy
	self._maxFree = math.floor(maxFree)
	self._free = {}
	self._active = {}
	self._stats = { Created = 0, Reused = 0, Active = 0, Free = 0, Destroyed = 0 }
	return self
end

function Pool.Acquire<T>(self: Pool<T>): T
	local object: T
	local count = #self._free
	if count > 0 then
		object = self._free[count]
		self._free[count] = nil
		self._stats.Reused += 1
	else
		object = self._create()
		self._stats.Created += 1
	end
	self._active[object] = true
	self._stats.Active += 1
	self._stats.Free = #self._free
	return object
end

function Pool.Release<T>(self: Pool<T>, object: T): boolean
	if not self._active[object] then
		return false
	end
	self._active[object] = nil
	self._stats.Active -= 1
	local reset = self._reset
	if reset then
		reset(object)
	end
	if #self._free < self._maxFree then
		table.insert(self._free, object)
	else
		local destroy = self._destroy
		if destroy then
			destroy(object)
		end
		self._stats.Destroyed += 1
	end
	self._stats.Free = #self._free
	return true
end

function Pool.IsActive<T>(self: Pool<T>, object: T): boolean
	return self._active[object] == true
end

function Pool.ForEachActive<T>(self: Pool<T>, visit: (T) -> ())
	local list: { T } = {}
	for object in self._active do
		table.insert(list, object)
	end
	for _, object in list do
		visit(object)
	end
end

function Pool.GetStats<T>(self: Pool<T>): Stats
	local stats = self._stats
	return {
		Created = stats.Created,
		Reused = stats.Reused,
		Active = stats.Active,
		Free = #self._free,
		Destroyed = stats.Destroyed,
	}
end

-- Destroys the free objects. Active objects stay tracked until they are released.
function Pool.Clear<T>(self: Pool<T>)
	local destroy = self._destroy
	for _, object in self._free do
		if destroy then
			destroy(object)
		end
		self._stats.Destroyed += 1
	end
	table.clear(self._free)
	self._stats.Free = 0
end

return Pool
