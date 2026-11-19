--!strict
-- Tests for AvatarService/AvatarPool (Chat 18B, user request): bots wear random REAL Roblox avatars
-- from a paced, prefetched pool of descriptions; blank looks, failed ids, duplicate looks and common
-- starter outfits are skipped; every bot gets a different look; an unreachable web means "offline"
-- (generated fallback). Deterministic: injected fetcher, random source and wait (no web calls).

local ServerScriptService = game:GetService("ServerScriptService")

local AvatarPool = require(ServerScriptService.Server.Services.AvatarService.AvatarPool)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Fake = { Requested: { number }, Fetch: AvatarPool.Fetcher }

local function dressed(hatId: number, shirt: number?): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HatAccessory = tostring(hatId)
	description.Shirt = shirt or 0
	return description
end

local function bacon(): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HairAccessory = "63690008"
	description.Shirt = 144076358
	description.Pants = 144076760
	return description
end

-- Last digit of the id: 0/1 missing users, 2 blank (clothes, no accessories), 3 the bacon starter
-- outfit, anything else a unique dressed avatar (a hat whose id is the user id).
local function fakeRoblox(): Fake
	local fake = { Requested = {} } :: any
	fake.Fetch = function(userId: number): HumanoidDescription?
		table.insert(fake.Requested, userId)
		local digit = userId % 10
		if digit <= 1 then
			return nil
		elseif digit == 2 then
			local blank = Instance.new("HumanoidDescription")
			blank.Shirt = 555
			return blank
		elseif digit == 3 then
			return bacon()
		end
		return dressed(userId)
	end
	return fake :: Fake
end

local function options(fetch: AvatarPool.Fetcher, seed: number, target: number?): AvatarPool.Options
	return {
		Fetch = fetch,
		Random = Random.new(seed),
		Wait = function() end,
		MinUserId = 1000000,
		MaxUserId = 4000000000,
		Target = target or 4,
		Interval = 0.75,
		OfflineAfter = 5,
		OfflineInterval = 10,
	}
end

-- A fetcher that answers from a fixed script of looks (one per request).
local function scripted(list: { () -> HumanoidDescription? }): AvatarPool.Fetcher
	local index = 0
	return function(_userId: number): HumanoidDescription?
		index += 1
		local make = list[index]
		return if make then make() else nil
	end
end

return function(t: TestKit.Context)
	t.describe("AvatarPool looks", function()
		t.it("calls a look without any accessory blank (default and starter avatars)", function()
			local blank = Instance.new("HumanoidDescription")
			t.expect(AvatarPool.isBlank(blank)).toBe(true)
			local clothesOnly = Instance.new("HumanoidDescription")
			clothesOnly.Shirt = 123
			clothesOnly.Pants = 456
			t.expect(AvatarPool.isBlank(clothesOnly)).toBe(true)
			local hat = dressed(4819740796)
			t.expect(AvatarPool.isBlank(hat)).toBe(false)
			t.expect(AvatarPool.accessoryIds(hat)).toEqual({ 4819740796 })
			blank:Destroy()
			clothesOnly:Destroy()
			hat:Destroy()
		end)

		t.it("signatures describe the look: accessory order does not matter, colours and clothes do", function()
			local a = Instance.new("HumanoidDescription")
			a.HatAccessory = "11,22"
			a.Shirt = 7
			local b = Instance.new("HumanoidDescription")
			b.HatAccessory = "22"
			b.HairAccessory = "11"
			b.Shirt = 7
			t.expect(AvatarPool.signature(a)).toBe(AvatarPool.signature(b))
			t.expect(AvatarPool.outfit(a)).toBe("11,22|7|0|0")
			b.TorsoColor = Color3.fromRGB(10, 200, 30)
			t.expect(AvatarPool.signature(a)).never.toBe(AvatarPool.signature(b))
			t.expect(AvatarPool.outfit(a)).toBe(AvatarPool.outfit(b)) -- same outfit, different look
			b.Pants = 9
			t.expect(AvatarPool.outfit(a)).never.toBe(AvatarPool.outfit(b))
			local starter = bacon()
			t.expect(table.find(AvatarPool.KnownStarterOutfits, AvatarPool.outfit(starter))).never.toBeNil()
			a:Destroy()
			b:Destroy()
			starter:Destroy()
		end)
	end)

	t.describe("AvatarPool", function()
		t.it("fills up with dressed looks of random ids, skipping failures, blanks and starter outfits", function()
			local fake = fakeRoblox()
			local pool = AvatarPool.new(options(fake.Fetch, 42, 4))
			local steps = 0
			while pool:Size() < 4 and steps < 200 do
				pool:Step()
				steps += 1
			end
			t.expect(pool:Size()).toBe(4)
			t.expect(pool:Step()).toBe(false) -- full: no request
			t.expect(#fake.Requested).toBe(steps)
			local stats = pool:GetStats()
			t.expect(stats.Fetched).toBe(4)
			t.expect(stats.Failed + stats.Blank + stats.Common + stats.Duplicate + stats.Fetched).toBe(steps)
			local seen: { [number]: boolean } = {}
			for _, id in fake.Requested do
				t.expect(id >= 1000000 and id <= 4000000000).toBe(true)
				t.expect(seen[id]).toBeNil() -- never the same user twice
				seen[id] = true
			end
		end)

		t.it("never pools two identical looks, even from two different users", function()
			local pool = AvatarPool.new(options(scripted({
				function()
					return dressed(1, 10)
				end,
				function()
					return dressed(1, 10) -- another user, same look
				end,
				function()
					return dressed(2, 10)
				end,
			}), 3, 5))
			t.expect(pool:Step()).toBe(true)
			t.expect(pool:Step()).toBe(false)
			t.expect(pool:GetStats().Duplicate).toBe(0) -- the second sighting made the outfit common
			t.expect(pool:GetStats().Common).toBe(1)
			t.expect(pool:Size()).toBe(0) -- the common outfit's pooled copy was evicted
			t.expect(pool:Step()).toBe(true)
			t.expect(pool:Size()).toBe(1)
		end)

		t.it("a second avatar in the same outfit (only colours differ) makes the outfit common", function()
			local function colored(color: Color3): () -> HumanoidDescription
				return function()
					local description = dressed(5, 20)
					description.TorsoColor = color
					return description
				end
			end
			local red = colored(Color3.fromRGB(200, 0, 0))
			local pool = AvatarPool.new(options(scripted({ red, colored(Color3.fromRGB(0, 0, 200)) }), 4, 5))
			t.expect(pool:Step()).toBe(true)
			-- same outfit twice (only the colour differs): a popular outfit, not a random character
			t.expect(pool:Step()).toBe(false)
			t.expect(pool:GetStats().Common).toBe(1)
		end)

		t.it("treats the known starter outfit as common from the first sighting", function()
			local pool = AvatarPool.new(options(scripted({ bacon, bacon }), 5, 5))
			t.expect(pool:Step()).toBe(false)
			t.expect(pool:Step()).toBe(false)
			t.expect(pool:GetStats().Common).toBe(2)
			t.expect(pool:Size()).toBe(0)
		end)

		t.it("hands out every look once (each bot a different one), oldest first", function()
			local fake = fakeRoblox()
			local pool = AvatarPool.new(options(fake.Fetch, 7, 3))
			while pool:Size() < 3 do
				pool:Step()
			end
			local signatures: { [string]: boolean } = {}
			for _ = 1, 3 do
				local taken, userId = pool:Take()
				local description = taken :: HumanoidDescription
				t.expect(description).never.toBeNil()
				local signature = AvatarPool.signature(description)
				t.expect(signatures[signature]).toBeNil()
				signatures[signature] = true
				t.expect(AvatarPool.isBlank(description)).toBe(false)
				-- (Chat 36) the user the look came from (AvatarUserId thumbnails): the hat id is the user id here
				t.expect(table.find(fake.Requested, userId :: number)).never.toBeNil()
				t.expect(AvatarPool.accessoryIds(description)).toEqual({ userId :: number })
			end
			t.expect((pool:Take())).toBeNil()
			t.expect(pool:GetStats().Handed).toBe(3)
		end)

		t.it("is deterministic for a given random source", function()
			local a, b = fakeRoblox(), fakeRoblox()
			local poolA, poolB = AvatarPool.new(options(a.Fetch, 99)), AvatarPool.new(options(b.Fetch, 99))
			for _ = 1, 12 do
				poolA:Step()
				poolB:Step()
			end
			t.expect(a.Requested).toEqual(b.Requested)
		end)

		t.it("goes offline after consecutive failures and recovers on the next success", function()
			local failing = true
			local calls = 0
			local pool = AvatarPool.new(options(function(_userId: number): HumanoidDescription?
				calls += 1
				if failing then
					return nil
				end
				return dressed(calls)
			end, 1, 2))
			for _ = 1, 5 do
				pool:Step()
			end
			t.expect(pool:IsOffline()).toBe(true)
			t.expect((pool:TakeAsync(5))).toBeNil() -- offline: callers fall back immediately
			failing = false
			t.expect(pool:Step()).toBe(true)
			t.expect(pool:IsOffline()).toBe(false)
			t.expect(calls).toBe(6)
		end)

		t.it("paces its background requests with the injected wait", function()
			local fake = fakeRoblox()
			local waits: { number } = {}
			local opts = options(fake.Fetch, 5, 2)
			opts.Wait = function(seconds: number)
				table.insert(waits, seconds)
				task.wait() -- let the test observe the loop between requests
			end
			local pool = AvatarPool.new(opts)
			pool:Start()
			for _ = 1, 60 do
				if pool:Size() >= 2 then
					break
				end
				task.wait()
			end
			pool:Stop()
			t.expect(pool:Size()).toBe(2)
			t.expect(#waits).toBeGreaterThanOrEqual(#fake.Requested - 1)
			for _, seconds in waits do
				t.expect(seconds).toBe(0.75)
			end
		end)
	end)
end
