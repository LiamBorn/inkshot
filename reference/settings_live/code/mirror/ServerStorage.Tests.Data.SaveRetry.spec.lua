--!strict
-- DataService/ProfileManager saving: retries with exponential backoff, non-retryable errors,
-- request budget handling, autosave scheduling and heartbeats (Chat 20).

local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function sum(list: { number }): number
	local total = 0
	for _, value in list do
		total += value
	end
	return total
end

return function(t: TestKit.Context)
	t.describe("retries", function()
		t.it("retries a failed save with exponential backoff", function()
			local server = Support.harness()
			local _, profile = Support.load(server, 1)
			table.clear(server.Clock.Waits)
			server.Store:FailNext(2)
			local ok = server.Manager:SaveAsync(profile, "Manual", false)
			t.expect(ok).toBe(true)
			t.expect(server.Clock.Waits).toEqual({ 1, 2 })
			t.expect(server.Store:Peek("Player_1").SaveCount).toBe(1)
		end)

		t.it("gives up after RetryAttempts with capped delays", function()
			local server = Support.harness()
			local _, profile = Support.load(server, 2)
			table.clear(server.Clock.Waits)
			server.Store:FailNext(5)
			local ok, why = server.Manager:SaveAsync(profile, "Manual", false)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Failed")
			t.expect(server.Clock.Waits).toEqual({ 1, 2, 4, 8 })
			t.expect(server.Store:Peek("Player_2").SaveCount).toBe(0)
			t.expect(profile.Saving).toBe(false)
		end)

		t.it("does not retry errors that retrying cannot fix", function()
			local server = Support.harness()
			local _, profile = Support.load(server, 3)
			table.clear(server.Clock.Waits)
			server.Store:FailNext(1, "104: Cannot store Dictionary in data store")
			local ok = server.Manager:SaveAsync(profile, "Manual", false)
			t.expect(ok).toBe(false)
			t.expect(server.Clock.Waits).toEqual({})
		end)

		t.it("retries loads too", function()
			local server = Support.harness()
			server.Store:FailNext(2)
			local _, profile = Support.load(server, 4)
			t.expect(profile.LoadOutcome).toBe("New")
			t.expect(server.Clock.Waits).toEqual({ 1, 2 })
		end)

		t.it("kicks (live) when a load keeps failing and never writes", function()
			local server = Support.harness({ IsStudio = false })
			server.Store:FailNext(5)
			local profile, reason = server.Manager:LoadAsync(Support.fakePlayer(5))
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("Failed")
			t.expect(#server.Kicks).toBe(1)
			t.expect(server.Store:Peek("Player_5")).toBeNil()
		end)

		t.it("keeps the player on a temporary profile that is never saved when kicking is disabled", function()
			local server = Support.harness({ IsStudio = false, Config = { KickOnLoadFailure = false } })
			server.Store:FailNext(5)
			local player, profile = Support.load(server, 55)
			t.expect(profile.Temporary).toBe(true)
			t.expect(profile.ReadOnly).toBe(true)
			t.expect(#server.Kicks).toBe(0)
			Support.set(server, player, { Currency = 10 })
			t.expect(server.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			t.expect(server.Store:Peek("Player_55")).toBeNil()
		end)
	end)

	t.describe("budget", function()
		t.it("postpones autosaves when the budget is below the reserve", function()
			local server = Support.harness()
			local _, profile = Support.load(server, 6)
			local writes = server.Store:GetStats().Writes
			server.Store:SetBudget(3) -- reserve = AutosaveBudgetReserve (2) + 1 loaded profile
			server.Clock.Time += 200
			server.Manager:AutosaveStep()
			t.expect(server.Store:GetStats().Writes).toBe(writes)
			t.expect(profile.NextAutosaveAt).toBe(server.Clock.Clock() + 10)
			local postponed = false
			for _, line in server.Logs do
				if string.find(line, "autosave postponed", 1, true) then
					postponed = true
				end
			end
			t.expect(postponed).toBe(true)

			server.Store:SetBudget(100)
			server.Clock.Time += 10
			server.Manager:AutosaveStep()
			t.expect(server.Store:GetStats().Writes).toBe(writes + 1)
		end)

		t.it("makes critical saves wait for budget, then try anyway", function()
			local server = Support.harness()
			local player = Support.load(server, 7)
			table.clear(server.Clock.Waits)
			server.Store:SetBudget(0)
			t.expect(server.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			t.expect(sum(server.Clock.Waits)).toBeCloseTo(10)
			t.expect(server.Store:Peek("Player_7").Session).toBeNil()
		end)
	end)

	t.describe("autosave", function()
		t.it("writes due profiles and refreshes the lock heartbeat", function()
			local server = Support.harness()
			local _, profile = Support.load(server, 8)
			local writes = server.Store:GetStats().Writes
			server.Manager:AutosaveStep()
			t.expect(server.Store:GetStats().Writes).toBe(writes) -- not due yet
			server.Clock.Time += 91 -- AutosaveInterval (60) + the per-player offset (< 30)
			server.Manager:AutosaveStep()
			t.expect(server.Store:GetStats().Writes).toBe(writes + 1)
			t.expect(server.Store:Peek("Player_8").Session.Heartbeat).toBe(server.Clock.Now())
			t.expect(profile.NextAutosaveAt).toBe(server.Clock.Clock() + 60)
		end)

		t.it("saves at the next tick after RequestSave", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 9)
			Support.set(server, player, { Currency = 9 })
			server.Manager:RequestSave(player)
			server.Manager:AutosaveStep()
			t.expect(server.Store:Peek("Player_9").Profile.Currency).toBe(9)
			t.expect(profile.SavedRevision).toBe(profile.Revision)
		end)
	end)
end
