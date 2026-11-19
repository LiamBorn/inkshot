--!strict
-- Audit/Server (2026-11-12) server_meta#3 + #4, DataService/ProfileManager loads on two "servers" sharing one
-- MockDataStore and one clock: a healthy lock (a fresh heartbeat) is never stolen after LockWaitMax; the player is kicked
-- with Messages.StillSaving (Studio: a temporary profile) and, once that server releases, loads its last save. A lock
-- LockStealAge old is still taken. A load that throws releases its lock and fails like every other failed load.

local ServerScriptService = game:GetService("ServerScriptService")

local DataFolder = ServerScriptService.Server.Services.DataService
local MockDataStore = require(DataFolder.MockDataStore)
local ProfileSchema = require(DataFolder.ProfileSchema)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local START = 1700000000
-- LockWaitMax 10 s of retries every 5 s (no fast retries), LockStealAge and SessionLockTimeout as on live servers
local CONFIG = { LockWaitMax = 10, LockRetryInterval = 5, LockRetryFastFor = 0, LockStealAge = 120, SessionLockTimeout = 180 }

local function hasLine(lines: { string }, fragment: string): boolean
	for _, line in lines do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("a healthy lock (server_meta#3)", function()
		t.it("is never stolen: the player is asked to rejoin, then loads that server's last save", function()
			local store = MockDataStore.new("Shared")
			local clock = Support.fakeClock(START)
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = clock, Config = CONFIG })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = clock, Config = CONFIG })
			local playerA, profileA = Support.load(serverA, 40)
			Support.set(serverA, playerA, { Currency = 321 })
			local loaded, reason = serverB.Manager:LoadAsync(Support.fakePlayer(40))
			t.expect(loaded).toBeNil()
			t.expect(reason).toBe("Locked")
			t.expect(clock.Waits).toEqual({ 5, 5 })
			t.expect(#serverB.Kicks).toBe(1)
			t.expect(serverB.Kicks[1].Message).toBe(Support.config(nil).Messages.StillSaving)
			t.expect(store:Peek("Player_40").Session.SessionId).toBe(profileA.SessionId) -- server A still holds it
			t.expect(serverA.Manager:ReleaseAsync(playerA, "Leave")).toBe(true)
			local _, profileB = Support.load(serverB, 40)
			t.expect(profileB.Data.Currency).toBe(321) -- A's last save, not an older copy
			t.expect(profileB.StolenFrom).toBeNil()
		end)

		t.it("in Studio the player gets a temporary profile instead and the lock stays", function()
			local store = MockDataStore.new("Shared")
			local clock = Support.fakeClock(START)
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = clock, Config = CONFIG })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = clock, Config = CONFIG, IsStudio = true })
			local _, profileA = Support.load(serverA, 41)
			local _, profileB = Support.load(serverB, 41)
			t.expect(profileB.Temporary).toBe(true)
			t.expect(profileB.ReadOnly).toBe(true)
			t.expect(#serverB.Kicks).toBe(0)
			t.expect(store:Peek("Player_41").Session.SessionId).toBe(profileA.SessionId)
		end)

		t.it("a lock LockStealAge old (that server stopped saving) is still taken after LockWaitMax", function()
			local store = MockDataStore.new("Shared")
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START), Config = CONFIG })
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START + 115), Config = CONFIG })
			Support.load(serverA, 42) -- then server A stops saving: its heartbeat stays at START
			local _, profileB = Support.load(serverB, 42)
			t.expect(serverB.Clock.Waits).toEqual({ 5, 5 })
			t.expect(profileB.StolenFrom).never.toBeNil()
			t.expect(hasLine(serverB.Logs, "stealing the lock")).toBe(true)
			t.expect(#serverB.Kicks).toBe(0)
		end)
	end)

	t.describe("a load that throws (server_meta#4)", function()
		local original = ProfileSchema.load
		t.afterEach(function()
			(ProfileSchema :: any).load = original
		end)

		local function throwingLoad()
			(ProfileSchema :: any).load = function()
				error("a stored profile this build can't read")
			end
		end

		t.it("releases the lock and kicks on a live server", function()
			local store = MockDataStore.new("Shared")
			local server = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START) })
			local player = Support.fakePlayer(43)
			throwingLoad()
			local ok, profile, reason = pcall(server.Manager.LoadAsync, server.Manager, player)
			;(ProfileSchema :: any).load = original
			t.expect(ok).toBe(true)
			t.expect(profile).toBeNil()
			t.expect(reason).toBe("LoadCrashed")
			t.expect(#server.Kicks).toBe(1)
			t.expect(server.Kicks[1].Message).toBe(Support.config(nil).Messages.LoadFailed)
			t.expect(store:Peek("Player_43").Session).toBeNil() -- released: the next server loads at once
			t.expect(server.Manager:IsLoaded(player)).toBe(false)
		end)

		t.it("gives a temporary profile in Studio and still releases the lock", function()
			local store = MockDataStore.new("Shared")
			local server = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START), IsStudio = true })
			local player = Support.fakePlayer(44)
			throwingLoad()
			local ok, profile = pcall(server.Manager.LoadAsync, server.Manager, player)
			;(ProfileSchema :: any).load = original
			t.expect(ok).toBe(true)
			t.expect(profile ~= nil and profile.Temporary).toBe(true)
			t.expect(store:Peek("Player_44").Session).toBeNil()
		end)
	end)
end
