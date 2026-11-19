--!strict
-- DataService/ProfileManager: the server-only mutation path (transactional Update) and views
-- (Chat 20).

local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("Update", function()
		t.it("applies a valid mutation, bumps the revision and requests a sync", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 1)
			local revision = profile.Revision
			local ok, why = server.Manager:Update(player, function(data)
				data.Currency += 100
				data.Stats.Wins += 1
			end)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(profile.Data.Currency).toBe(100)
			t.expect(profile.Data.Stats.Wins).toBe(1)
			t.expect(profile.Revision).toBe(revision + 1)
			t.expect(server.Changed).toEqual({ player })
		end)

		t.it("discards everything when the mutator errors", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 2)
			local ok, why = server.Manager:Update(player, function(data)
				data.Currency = 500
				error("boom")
			end)
			t.expect(ok).toBe(false)
			t.expect((string.find(why :: string, "MutatorError", 1, true))).never.toBeNil()
			t.expect(profile.Data.Currency).toBe(0)
			t.expect(#server.Changed).toBe(0)
		end)

		t.it("discards mutations that yield", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 3)
			local ok, why = server.Manager:Update(player, function(data)
				data.Currency = 5
				coroutine.yield()
				data.Currency = 6
			end)
			t.expect(ok).toBe(false)
			t.expect((string.find(why :: string, "yield", 1, true))).never.toBeNil()
			t.expect(profile.Data.Currency).toBe(0)
		end)

		t.it("rejects mutations that produce an invalid profile", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 4)
			local cases: { (any) -> () } = {
				function(data)
					data.Level = -1
				end,
				function(data)
					data.Currency = 0 / 0
				end,
				function(data)
					data.OwnedWeapons = "InkAK" -- (v4) not a profile field any more
				end,
				function(data)
					data.Settings.FieldOfView = 1000
				end,
				function(data)
					data.Loadouts = nil
				end,
				function(data)
					data.Inventory.Items.i1.Serial = "one"
				end,
				function(data)
					data.Stats.Kills = 1.5
				end,
				function(data)
					data.Medals.Oops = function() end
				end,
			}
			for index, mutate in cases do
				local ok, why = server.Manager:Update(player, mutate)
				if ok then
					t.fail("invalid mutation " .. index .. " was accepted")
				end
				t.expect((string.find(why :: string, "Invalid", 1, true))).never.toBeNil()
			end
			t.expect(profile.Data.Level).toBe(1)
			t.expect(profile.Data.Settings.FieldOfView).toBe(82)
			t.expect(profile.Revision).toBe(0)
		end)

		t.it("refuses players whose profile is not loaded", function()
			local server = Support.harness()
			local ok, why = server.Manager:Update(Support.fakePlayer(99) :: any, function(data)
				data.Currency = 1
			end)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotLoaded")
		end)

		t.it("errors on a non-function mutator", function()
			local server = Support.harness()
			local player = Support.load(server, 5)
			t.expect(function()
				server.Manager:Update(player, "nope" :: any)
			end).toThrow("mutator must be a function")
		end)

		t.it("never lets a mutator keep a reference to live data", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 6)
			local kept: any = nil
			server.Manager:Update(player, function(data)
				kept = data
				t.expect(data == profile.Data).toBe(false)
				data.Currency = 10
			end)
			t.expect(profile.Data.Currency).toBe(10)
			t.expect(kept == profile.Data).toBe(false)
			kept.Currency = 999999 -- a late write through the kept table bypasses nothing
			t.expect(profile.Data.Currency).toBe(10)
		end)
	end)

	t.describe("views and logins", function()
		t.it("returns fresh views and nil for unknown players", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 7)
			local view = server.Manager:GetView(player) :: any
			t.expect(view.Level).toBe(1)
			view.Currency = 1000000
			view.Loadout.WeaponId = "InkSniper"
			view.Inventory.Loadouts[1].Primary = "InkSniper"
			t.expect(profile.Data.Currency).toBe(0)
			t.expect(profile.Data.Loadouts[1].Primary).toBe("InkAK")
			t.expect(server.Manager:GetView(Support.fakePlayer(8) :: any)).toBeNil()
		end)

		t.it("counts logins and stamps the login time", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 9)
			t.expect(profile.Data.Logins).toBe(1)
			t.expect(profile.Data.LastLoginAt).toBe(server.Clock.Now())
			server.Manager:ReleaseAsync(player, "Leave")
			server.Clock.Time += 3600
			local _, again = Support.load(server, 9)
			t.expect(again.Data.Logins).toBe(2)
			t.expect(again.Data.LastLoginAt).toBe(server.Clock.Now())
		end)
	end)
end
