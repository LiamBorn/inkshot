--!strict
-- Chat 25: Shared/Networking/LateJoinReplay — the keyed event log behind the late-join replay of
-- bombs, specials / clouds and super jumps (Edit mode, pure).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LateJoinReplay = require(ReplicatedStorage.Shared.Networking.LateJoinReplay)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("LateJoinReplay", function()
		t.it("keeps each live entity's events in order, entities in start order", function()
			local log = LateJoinReplay.new()
			log:Start(7, "bomb7 thrown")
			log:Start("Storm1", "storm1 throw")
			log:Add(7, "bomb7 bounce")
			log:Add(99, "never started") -- ignored
			t.expect(log:Entries()).toEqual({ "bomb7 thrown", "bomb7 bounce", "storm1 throw" })
			t.expect(log:Count()).toBe(2)
		end)

		t.it("restarting an entity replaces its log and moves it last", function()
			local log = LateJoinReplay.new()
			log:Start("Storm1", "throw")
			log:Start(3, "activate")
			log:Start("Storm1", "cloud") -- the cloud replaces the canister
			t.expect(log:Entries()).toEqual({ "activate", "cloud" })
			t.expect(log:Count()).toBe(2)
		end)

		t.it("forgets finished entities and caps each log", function()
			local log = LateJoinReplay.new(3)
			log:Start(1, "a")
			for i = 1, 10 do
				log:Add(1, "b" .. i)
			end
			t.expect(log:Entries()).toEqual({ "a", "b1", "b2" })
			log:Finish(1)
			log:Finish(1) -- twice is harmless
			log:Finish(nil)
			t.expect(log:Count()).toBe(0)
			t.expect(#log:Entries()).toBe(0)
			log:Start(2, "x")
			log:Clear()
			t.expect(log:Count()).toBe(0)
		end)

		t.it("drops entities the owner reports as ended (no closing event seen)", function()
			local log = LateJoinReplay.new()
			log:Start(1, "one")
			log:Start(2, "two")
			log:Start(3, "three")
			local entries = log:Entries(function(key: any): boolean
				return key ~= 2
			end)
			t.expect(entries).toEqual({ "one", "three" })
			t.expect(log:Count()).toBe(2) -- 2 was forgotten
			t.expect(log:Entries()).toEqual({ "one", "three" })
		end)

		t.it("rejects bad arguments", function()
			t.expect(function()
				LateJoinReplay.new(0)
			end).toThrow("maxPerKey")
			local log = LateJoinReplay.new()
			t.expect(function()
				log:Start(nil, "x")
			end).toThrow("key")
		end)
	end)
end
