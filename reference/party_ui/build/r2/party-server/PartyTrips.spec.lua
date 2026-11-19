--!strict
-- PartyTrips (2026-11-08, PartyUI D9; reference/party_ui/build/r2/CONTRACT.md): the MemoryStore record of a party's trip back
-- from a match. Stored data is never trusted; write and read never throw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local PartyTrips = require(ServerScriptService.Server.Services.PartyService.SocialKit.PartyTrips)
local MockMemoryStore = require(ServerScriptService.Server.Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

local function trip(overrides: { [string]: any }?): any
	local value: { [string]: any } = { Id = "P1", Leader = 7, Members = { 7, 8 }, MatchId = "M1", At = 1234.5 }
	if overrides then
		for key, override in overrides do
			value[key] = override
		end
	end
	return value
end

local function quietly(body: () -> ())
	Log.SetTagLevel("PartyTrips", "Off")
	body()
	Log.SetTagLevel("PartyTrips", nil)
end

return function(t: TestKit.Context)
	t.describe("parse", function()
		t.it("keeps a good trip and drops unknown fields", function()
			t.expect(PartyTrips.parse(trip({ Extra = true }))).toEqual(trip())
			t.expect((PartyTrips.parse(trip()) :: any).MatchId).toBe("M1")
			t.expect((PartyTrips.parse(trip({ Extra = true })) :: any).Extra).toBeNil()
		end)

		t.it("MatchId is optional and Studio's negative UserIds are fine", function()
			local parsed = PartyTrips.parse({ Id = "P-1_a", Leader = -1, Members = { -1, -2 }, At = 5 }) :: any
			t.expect(parsed).never.toBeNil()
			t.expect(parsed.MatchId).toBeNil()
			t.expect(parsed.Members).toEqual({ -1, -2 })
		end)

		t.it("returns a copy, members in their stored order", function()
			local source = trip({ Members = { 8, 7 } })
			local parsed = PartyTrips.parse(source) :: any
			t.expect(parsed.Members).toEqual({ 8, 7 })
			t.expect(parsed.Members == source.Members).toBe(false)
		end)

		t.it("takes 64 character ids, 8 members and 128 character match ids", function()
			t.expect(PartyTrips.parse(trip({ Id = string.rep("x", 64) }))).never.toBeNil()
			t.expect(PartyTrips.parse(trip({ Members = { 7, 1, 2, 3, 4, 5, 6, 8 } }))).never.toBeNil()
			t.expect(PartyTrips.parse(trip({ MatchId = string.rep("m", 128) }))).never.toBeNil()
		end)

		t.it("rejects bad data", function()
			for _, bad in
				{
					"text",
					5,
					true,
					{},
					trip({ Id = 5 }),
					trip({ Id = "" }),
					trip({ Id = string.rep("x", 65) }),
					trip({ Id = "bad id!" }),
					trip({ Leader = "7" }),
					trip({ Leader = 0 }),
					trip({ Leader = 1.5 }),
					trip({ Leader = 0 / 0 }),
					trip({ Leader = 9 }),
					trip({ Members = "7" }),
					trip({ Members = {} }),
					trip({ Members = { 7, 8, 7 } }),
					trip({ Members = { 7, "8" } }),
					trip({ Members = { 7, 1.5 } }),
					trip({ Members = { 7, 0 } }),
					trip({ Members = { [1] = 7, [3] = 8 } }),
					trip({ Members = { 7, 1, 2, 3, 4, 5, 6, 8, 9 } }),
					trip({ MatchId = 5 }),
					trip({ MatchId = "" }),
					trip({ MatchId = string.rep("m", 129) }),
					trip({ At = "now" }),
					trip({ At = 0 / 0 }),
					trip({ At = math.huge }),
					{ Leader = 7, Members = { 7 }, At = 1 },
					{ Id = "P1", Members = { 7 }, At = 1 },
					{ Id = "P1", Leader = 7, At = 1 },
					{ Id = "P1", Leader = 7, Members = { 7 } },
				} :: { any }
			do
				t.expect(PartyTrips.parse(bad)).toBeNil()
			end
			t.expect(PartyTrips.parse(nil)).toBeNil()
		end)
	end)

	t.describe("store round trip", function()
		t.it("writes and reads back", function()
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			t.expect(PartyTrips.write(store, trip(), 600)).toBe(true)
			t.expect(PartyTrips.read(store, "P1")).toEqual(trip())
		end)

		t.it("keeps the record in MAP_NAME under the trip's id", function()
			t.expect(PartyTrips.MAP_NAME).toBe("Inkwave_PartyTrips")
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			PartyTrips.write(store, trip(), 600)
			local value = store:GetSortedMap("Inkwave_PartyTrips"):GetAsync("P1")
			t.expect(value.Leader).toBe(7)
		end)

		t.it("stores a clean copy", function()
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			PartyTrips.write(store, trip({ Extra = true }), 600)
			t.expect(store:GetSortedMap(PartyTrips.MAP_NAME):GetAsync("P1").Extra).toBeNil()
		end)

		t.it("expires with the ttl", function()
			local clock = SocialFakes.clock()
			local store = MockMemoryStore.new(clock.Now)
			PartyTrips.write(store, trip(), 600)
			clock.Advance(599)
			t.expect(PartyTrips.read(store, "P1")).never.toBeNil()
			clock.Advance(1)
			t.expect(PartyTrips.read(store, "P1")).toBeNil()
		end)

		t.it("a failing store is false / nil, never an error", function()
			quietly(function()
				local store = MockMemoryStore.new(SocialFakes.clock().Now)
				store:SetFailureHook(function(): string?
					return "MemoryStore is down"
				end)
				t.expect(PartyTrips.write(store, trip(), 600)).toBe(false)
				t.expect(PartyTrips.read(store, "P1")).toBeNil()
			end)
		end)

		t.it("refuses to store a malformed trip or a bad ttl", function()
			quietly(function()
				local store = MockMemoryStore.new(SocialFakes.clock().Now)
				t.expect(PartyTrips.write(store, trip({ Leader = 9 }), 600)).toBe(false)
				t.expect(store:GetCallCount()).toBe(0)
				t.expect(PartyTrips.write(store, trip(), 0)).toBe(false)
				t.expect(PartyTrips.read(store, "P1")).toBeNil()
			end)
		end)

		t.it("read refuses bad ids, junk and a record stored under another id", function()
			local store = MockMemoryStore.new(SocialFakes.clock().Now)
			t.expect(PartyTrips.read(store, "bad id!")).toBeNil()
			t.expect(PartyTrips.read(store, "")).toBeNil()
			t.expect(PartyTrips.read(store, 5 :: any)).toBeNil()
			t.expect(store:GetCallCount()).toBe(0)
			local map = store:GetSortedMap(PartyTrips.MAP_NAME)
			map:SetAsync("P2", trip(), 60)
			map:SetAsync("P3", { Junk = true }, 60)
			t.expect(PartyTrips.read(store, "P2")).toBeNil()
			t.expect(PartyTrips.read(store, "P3")).toBeNil()
			t.expect(PartyTrips.read(store, "P4")).toBeNil()
		end)
	end)

	t.describe("partyIdOf", function()
		t.it("reads the party id of a trip back from a match", function()
			t.expect(PartyTrips.partyIdOf({ Kind = "Return", Reason = "MatchEnded", Party = { Id = "P1" } })).toBe("P1")
		end)

		t.it("anything else is nil", function()
			for _, data in
				{
					"Return",
					5,
					{},
					{ Kind = "Return" },
					{ Kind = "Return", Party = "P1" },
					{ Kind = "Return", Party = {} },
					{ Kind = "Return", Party = { Id = 5 } },
					{ Kind = "Return", Party = { Id = "bad id!" } },
					{ Kind = "Match", Party = { Id = "P1" } },
				} :: { any }
			do
				t.expect(PartyTrips.partyIdOf(data)).toBeNil()
			end
			t.expect(PartyTrips.partyIdOf(nil)).toBeNil()
		end)
	end)
end
