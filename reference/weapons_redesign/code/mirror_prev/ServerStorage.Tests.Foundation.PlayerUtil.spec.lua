--!strict
-- Tests for Shared/Utilities/PlayerUtil (Chat 01). Uses a stand-in Players service (Edit mode has no
-- players); one smoke test runs against the real service.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type FakePlayer = { Name: string }

local function fakePlayers(initial: { FakePlayer })
	local present = table.clone(initial)
	local service = {
		PlayerAdded = Signal.new(),
		PlayerRemoving = Signal.new(),
	} :: any
	function service.GetPlayers(_self: any): { FakePlayer }
		return table.clone(present)
	end
	return service
end

return function(t: TestKit.Context)
	t.describe("onPlayerAdded", function()
		t.it("calls fn for players already present and for players who join later", function()
			local alice, bob, carol = { Name = "Alice" }, { Name = "Bob" }, { Name = "Carol" }
			local service = fakePlayers({ alice, bob })
			local seen: { string } = {}
			local connection = PlayerUtil._withService(service).onPlayerAdded(function(player: any)
				table.insert(seen, player.Name)
			end)
			t.expect(seen).toEqual({ "Alice", "Bob" })
			service.PlayerAdded:Fire(carol)
			t.expect(seen).toEqual({ "Alice", "Bob", "Carol" })
			connection:Disconnect()
			service.PlayerAdded:Fire({ Name = "Dave" })
			t.expect(seen).toEqual({ "Alice", "Bob", "Carol" })
		end)

		t.it("never calls fn twice for the same player", function()
			local alice = { Name = "Alice" }
			local service = fakePlayers({ alice })
			local calls = 0
			PlayerUtil._withService(service).onPlayerAdded(function()
				calls += 1
			end)
			-- A PlayerAdded still queued for someone already present (deferred events).
			service.PlayerAdded:Fire(alice)
			t.expect(calls).toBe(1)
		end)

		t.it("does not let a yielding fn block the other players", function()
			local service = fakePlayers({ { Name = "Slow" }, { Name = "Fast" } })
			local gate = Signal.new()
			local log: { string } = {}
			PlayerUtil._withService(service).onPlayerAdded(function(player: any)
				if player.Name == "Slow" then
					gate:Wait()
				end
				table.insert(log, player.Name)
			end)
			t.expect(log).toEqual({ "Fast" })
			gate:Fire()
			t.expect(log).toEqual({ "Fast", "Slow" })
		end)

		t.it("validates fn", function()
			t.expect(function()
				PlayerUtil.onPlayerAdded(nil :: any)
			end).toThrow("PlayerUtil.onPlayerAdded: fn must be a function")
		end)

		t.it("returns a real connection on the Players service", function()
			local calls = 0
			local connection = PlayerUtil.onPlayerAdded(function()
				calls += 1
			end)
			t.expect(typeof(connection)).toBe("RBXScriptConnection")
			t.expect(connection.Connected).toBe(true)
			connection:Disconnect()
			-- Edit mode has no players; in a playtest every present player is called exactly once.
			t.expect(calls).toBe(#game:GetService("Players"):GetPlayers())
		end)
	end)

	t.describe("onPlayerRemoving", function()
		t.it("forwards leaving players", function()
			local service = fakePlayers({})
			local left: { string } = {}
			local connection = PlayerUtil._withService(service).onPlayerRemoving(function(player: any)
				table.insert(left, player.Name)
			end)
			service.PlayerRemoving:Fire({ Name = "Alice" })
			connection:Disconnect()
			service.PlayerRemoving:Fire({ Name = "Bob" })
			t.expect(left).toEqual({ "Alice" })
		end)

		t.it("returns a real connection on the Players service and validates fn", function()
			local connection = PlayerUtil.onPlayerRemoving(function() end)
			t.expect(typeof(connection)).toBe("RBXScriptConnection")
			connection:Disconnect()
			t.expect(function()
				PlayerUtil.onPlayerRemoving(5 :: any)
			end).toThrow("fn must be a function")
		end)
	end)
end
