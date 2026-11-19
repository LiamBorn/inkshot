--!strict
-- Pooling: reuse, bounded free list, safe double release, stats (AudioController voices use it).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Pool = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AudioController.Pool)

type Thing = { Id: number, Resets: number, Destroyed: boolean }

local function newPool(maxFree: number)
	local created = 0
	local pool = Pool.new(function(): Thing
		created += 1
		return { Id = created, Resets = 0, Destroyed = false }
	end, function(thing: Thing)
		thing.Resets += 1
	end, function(thing: Thing)
		thing.Destroyed = true
	end, maxFree)
	return pool
end

return function(t: TestKit.Context)
	t.it("creates on demand and reuses released objects", function()
		local pool = newPool(4)
		local a = pool:Acquire()
		local b = pool:Acquire()
		t.expect(a).never.toBe(b)
		pool:Release(a)
		t.expect(a.Resets).toBe(1)
		local c = pool:Acquire()
		t.expect(c).toBe(a)
		local stats = pool:GetStats()
		t.expect(stats.Created).toBe(2)
		t.expect(stats.Reused).toBe(1)
		t.expect(stats.Active).toBe(2)
		t.expect(stats.Free).toBe(0)
	end)

	t.it("steady state: repeated acquire/release cycles create nothing new", function()
		local pool = newPool(3)
		local held = {}
		for _ = 1, 3 do
			table.insert(held, pool:Acquire())
		end
		for _, thing in held do
			pool:Release(thing)
		end
		for _ = 1, 50 do
			local batch = { pool:Acquire(), pool:Acquire(), pool:Acquire() }
			for _, thing in batch do
				pool:Release(thing)
			end
		end
		local stats = pool:GetStats()
		t.expect(stats.Created).toBe(3)
		t.expect(stats.Active).toBe(0)
		t.expect(stats.Free).toBe(3)
	end)

	t.it("destroys objects released beyond maxFree", function()
		local pool = newPool(1)
		local a = pool:Acquire()
		local b = pool:Acquire()
		pool:Release(a)
		pool:Release(b)
		t.expect(a.Destroyed).toBe(false)
		t.expect(b.Destroyed).toBe(true)
		t.expect(pool:GetStats().Destroyed).toBe(1)
		t.expect(pool:GetStats().Free).toBe(1)
	end)

	t.it("ignores double releases and foreign objects", function()
		local pool = newPool(4)
		local a = pool:Acquire()
		t.expect(pool:Release(a)).toBe(true)
		t.expect(pool:Release(a)).toBe(false)
		t.expect(pool:Release({ Id = 99, Resets = 0, Destroyed = false })).toBe(false)
		t.expect(a.Resets).toBe(1)
		t.expect(pool:GetStats().Free).toBe(1)
	end)

	t.it("tracks active objects and clears the free list", function()
		local pool = newPool(4)
		local a = pool:Acquire()
		local b = pool:Acquire()
		t.expect(pool:IsActive(a)).toBe(true)
		local seen = 0
		pool:ForEachActive(function()
			seen += 1
		end)
		t.expect(seen).toBe(2)
		pool:Release(b)
		pool:Clear()
		t.expect(b.Destroyed).toBe(true)
		t.expect(pool:GetStats().Free).toBe(0)
		t.expect(pool:IsActive(a)).toBe(true)
	end)

	t.it("validates its arguments", function()
		t.expect(function()
			Pool.new(nil :: any, nil, nil, 1)
		end).toThrow("create")
		t.expect(function()
			Pool.new(function()
				return {}
			end, nil, nil, -1)
		end).toThrow("maxFree")
	end)
end
