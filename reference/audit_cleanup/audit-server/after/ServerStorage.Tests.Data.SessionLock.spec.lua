--!strict
-- DataService/ProfileManager session locking: acquire, wait, steal, release, lost locks, leaving
-- during a load, shutdown, future/corrupt records. Two ProfileManagers sharing one MockDataStore
-- play two servers (Chat 20). (matchmaking 2026-10-20, DC1) + the fast retries of the first seconds of a wait (a
-- player arriving from another server of the place); the older timing cases opt out with LockRetryFastFor = 0.

local ServerScriptService = game:GetService("ServerScriptService")

local MockDataStore = require(ServerScriptService.Server.Services.DataService.MockDataStore)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local START = 1700000000

local function hasLine(lines: { string }, fragment: string): boolean
	for _, line in lines do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("acquire", function()
		t.it("creates a new locked record for a first-time player", function()
			local server = Support.harness({ JobId = "job-A" })
			local player, profile = Support.load(server, 1)
			t.expect(profile.LoadOutcome).toBe("New")
			local record = server.Store:Peek("Player_1")
			t.expect(record.Format).toBe(1)
			t.expect(record.Session.SessionId).toBe(profile.SessionId)
			t.expect(record.Session.JobId).toBe("job-A")
			t.expect(record.Session.Heartbeat).toBe(server.Clock.Now())
			t.expect(record.LoadCount).toBe(1)
			t.expect(record.Profile.Level).toBe(1)
			t.expect(server.Loaded).toEqual({ player })
			t.expect(server.Clock.Waits).toEqual({})
			t.expect(server.Store:GetUserIds("Player_1")).toEqual({ 1 }) -- GDPR association
		end)

		t.it("returns the same profile for concurrent/duplicate loads", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 2)
			local again = server.Manager:LoadAsync(player)
			t.expect(again).toBe(profile)
			t.expect(#server.Loaded).toBe(1)
		end)
	end)

	t.describe("release", function()
		t.it("clears the lock on leave so the next server loads without waiting", function()
			local store = MockDataStore.new("Shared")
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START) })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START + 5) })
			local playerA = Support.load(serverA, 10)
			Support.set(serverA, playerA, { Currency = 250 })
			t.expect(serverA.Manager:ReleaseAsync(playerA, "Leave")).toBe(true)
			t.expect(store:Peek("Player_10").Session).toBeNil()
			t.expect(store:Peek("Player_10").Profile.Currency).toBe(250)
			t.expect(serverA.Manager:IsLoaded(playerA)).toBe(false)
			t.expect(serverA.Released).toEqual({ playerA })

			local _, profileB = Support.load(serverB, 10)
			t.expect(serverB.Clock.Waits).toEqual({})
			t.expect(profileB.LoadOutcome).toBe("Existing")
			t.expect(profileB.Data.Currency).toBe(250)
			t.expect(store:Peek("Player_10").Session.SessionId).toBe(profileB.SessionId)
		end)

		t.it("is safe to call twice", function()
			local server = Support.harness()
			local player = Support.load(server, 11)
			t.expect(server.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			t.expect(server.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			t.expect(#server.Released).toBe(1)
		end)
	end)

	t.describe("steal", function()
		t.it("waits on a live lock, then steals it after LockWaitMax", function()
			local store = MockDataStore.new("Shared")
			-- (audit 2026-11-12, server_meta#3) LockStealAge 0: these timing cases keep "steal after LockWaitMax" (a healthy
			-- lock is never stolen on live settings: Audit/Server/ProfileLoad)
			local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0, LockStealAge = 0 }
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START), Config = config })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START), Config = config })
			local playerOnA, profileA = Support.load(serverA, 20)
			local _, profileB = Support.load(serverB, 20)
			t.expect(serverB.Clock.Waits).toEqual({ 5, 5 })
			t.expect(hasLine(serverB.Logs, "stealing the lock")).toBe(true)
			t.expect(store:Peek("Player_20").Session.SessionId).toBe(profileB.SessionId)
			t.expect(store:Peek("Player_20").Session.JobId).toBe("job-B")

			-- Server A no longer owns the record: its save is refused and the player is removed.
			Support.set(serverB, profileB.Player, { Currency = 5 })
			serverB.Manager:SaveAsync(profileB, "Manual", false)
			Support.set(serverA, playerOnA, { Currency = 999 })
			local ok, why = serverA.Manager:SaveAsync(profileA, "Autosave", false)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("LockLost")
			t.expect(profileA.LockLost).toBe(true)
			t.expect(#serverA.Kicks).toBe(1)
			t.expect(serverA.Kicks[1].Player).toBe(playerOnA)
			t.expect(store:Peek("Player_20").Profile.Currency).toBe(5)

			-- ...and never writes again, not even when the player leaves.
			local writes = store:GetStats().Writes
			serverA.Manager:ReleaseAsync(playerOnA, "Leave")
			t.expect(store:GetStats().Writes).toBe(writes)
			t.expect(store:Peek("Player_20").Session.SessionId).toBe(profileB.SessionId)
			local denied = serverA.Manager:Update(playerOnA, function(profile)
				profile.Currency = 1
			end)
			t.expect(denied).toBe(false)
		end)

		-- (matchmaking 2026-10-20, DC1)
		t.it("retries a live lock every LockRetryFast s at first, then every LockRetryInterval", function()
			local store = MockDataStore.new("Shared")
			local config = {
				LockWaitMax = 12,
				LockRetryInterval = 5,
				LockRetryFast = 1,
				LockRetryFastFor = 3,
				SessionLockTimeout = 180,
				LockStealAge = 0, -- (audit 2026-11-12, server_meta#3) this timing case keeps "steal after LockWaitMax"
			}
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START), Config = config })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START), Config = config })
			Support.load(serverA, 24)
			Support.load(serverB, 24)
			t.expect(serverB.Clock.Waits).toEqual({ 1, 1, 1, 5, 5 })
			t.expect(hasLine(serverB.Logs, "stealing the lock")).toBe(true)
			t.expect(Support.config(nil).LockRetryFast).toBe(1) -- the live values
			t.expect(Support.config(nil).LockRetryFastFor).toBe(10)
		end)

		t.it("steals a stale lock (dead server) immediately", function()
			local store = MockDataStore.new("Shared")
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START) })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START + 181) })
			Support.load(serverA, 21) -- server A then "crashes": no release, no heartbeat
			local _, profileB = Support.load(serverB, 21)
			t.expect(serverB.Clock.Waits).toEqual({})
			t.expect(profileB.StolenFrom).never.toBeNil()
			t.expect(hasLine(serverB.Logs, "took over the session lock")).toBe(true)
		end)

		t.it("treats a lock kept alive by autosave heartbeats as live", function()
			local store = MockDataStore.new("Shared")
			local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0, LockStealAge = 0 } -- (audit 2026-11-12) see above
			local clockA = Support.fakeClock(START)
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = clockA, Config = config })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START + 200), Config = config })
			local _, profileA = Support.load(serverA, 22)
			clockA.Time = START + 170
			t.expect((serverA.Manager:SaveAsync(profileA, "Autosave", false))).toBe(true)
			t.expect(store:Peek("Player_22").Session.Heartbeat).toBe(START + 170)
			Support.load(serverB, 22)
			-- Heartbeat 30 s old at B's clock: B had to wait before taking the lock.
			t.expect(serverB.Clock.Waits).toEqual({ 5 })
		end)
	end)

	t.describe("leaving and shutdown", function()
		t.it("releases the lock when the player leaves during the load", function()
			local store = MockDataStore.new("Shared")
			local server: Support.Harness
			local leavingPlayer = Support.fakePlayer(30)
			-- A store that fires "PlayerRemoving" while the load request is in flight.
			local interrupting = {
				Name = "Interrupting",
				Kind = "Mock",
				GetAsync = function(_self: any, key: string)
					return store:GetAsync(key)
				end,
				UpdateAsync = function(_self: any, key: string, transform: (any) -> any)
					if server.Manager:IsLoaded(leavingPlayer) == false and (server :: any).Interrupted == nil then
						(server :: any).Interrupted = true
						server.Manager:ReleaseAsync(leavingPlayer, "Leave")
					end
					return store:UpdateAsync(key, transform)
				end,
				GetRequestBudget = function(_self: any, kind: any)
					return store:GetRequestBudget(kind)
				end,
			}
			server = Support.harness({ Store = interrupting :: any })
			local profile, reason = server.Manager:LoadAsync(leavingPlayer)
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("Left")
			t.expect(server.Manager:IsLoaded(leavingPlayer)).toBe(false)
			t.expect(store:Peek("Player_30").Session).toBeNil()
			t.expect(#server.Loaded).toBe(0)
		end)

		t.it("saves and releases every profile on shutdown and refuses new loads", function()
			local server = Support.harness()
			local playerA = Support.load(server, 40)
			local playerB = Support.load(server, 41)
			Support.set(server, playerA, { Currency = 40 })
			Support.set(server, playerB, { Currency = 41 })
			local released, failed, pending = server.Manager:ShutdownAsync(25)
			t.expect(released).toBe(2)
			t.expect(failed).toBe(0)
			t.expect(pending).toBe(0)
			t.expect(server.Store:Peek("Player_40").Session).toBeNil()
			t.expect(server.Store:Peek("Player_40").Profile.Currency).toBe(40)
			t.expect(server.Store:Peek("Player_41").Profile.Currency).toBe(41)
			local profile, reason = server.Manager:LoadAsync(Support.fakePlayer(42))
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("ShuttingDown")
		end)
	end)

	t.describe("records this server must not overwrite", function()
		local function futureRecord(): any
			return {
				Format = 1,
				Profile = { SchemaVersion = 99, Level = 7, Xp = 5, NewField = "keep me" },
				CreatedAt = START,
				SavedAt = START,
				SaveCount = 3,
				LoadCount = 3,
			}
		end

		t.it("kicks on a newer schema in live servers and releases the lock", function()
			local server = Support.harness({ IsStudio = false })
			server.Store:Seed("Player_50", futureRecord())
			local player = Support.fakePlayer(50)
			local profile, reason = server.Manager:LoadAsync(player)
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("FutureVersion")
			t.expect(#server.Kicks).toBe(1)
			local record = server.Store:Peek("Player_50")
			t.expect(record.Session).toBeNil()
			t.expect(record.Profile).toEqual(futureRecord().Profile)
		end)

		t.it("plays a newer schema read-only in Studio and never writes the profile", function()
			local server = Support.harness({ IsStudio = true })
			server.Store:Seed("Player_51", futureRecord())
			local player, profile = Support.load(server, 51)
			t.expect(profile.ReadOnly).toBe(true)
			t.expect(profile.LoadOutcome).toBe("Future")
			t.expect(profile.Data.Level).toBe(7)
			Support.set(server, player, { Currency = 77 })
			t.expect((server.Manager:SaveAsync(profile, "Manual", false))).toBe(true)
			local record = server.Store:Peek("Player_51")
			t.expect(record.Profile).toEqual(futureRecord().Profile)
			t.expect(record.Session.SessionId).toBe(profile.SessionId)
			server.Manager:ReleaseAsync(player, "Leave")
			t.expect(server.Store:Peek("Player_51").Session).toBeNil()
		end)

		t.it("refuses a corrupt record without touching it", function()
			local live = Support.harness({ IsStudio = false })
			live.Store:Seed("Player_52", "not a profile")
			local profile, reason = live.Manager:LoadAsync(Support.fakePlayer(52))
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("Corrupt")
			t.expect(#live.Kicks).toBe(1)
			t.expect(live.Store:Peek("Player_52")).toBe("not a profile")

			local studio = Support.harness({ IsStudio = true })
			studio.Store:Seed("Player_53", "not a profile")
			local fallbackPlayer, fallback = Support.load(studio, 53)
			t.expect(fallback.Temporary).toBe(true)
			t.expect(fallback.ReadOnly).toBe(true)
			t.expect(studio.Manager:ReleaseAsync(fallbackPlayer, "Leave")).toBe(true)
			t.expect(studio.Store:Peek("Player_53")).toBe("not a profile")
		end)
	end)
end
