--!strict
-- Audit/Server (2026-11-13) overnight decisions 3 and 8 (DECISIONS_OVERNIGHT.md): shutdown saves use a short retry policy
-- (server_meta#19); an old pre-migration backup is dropped on save (server_meta#22); bots keep a friend's look without
-- replicating the friend's UserId (server_meta#14, AvatarConfig.HideFriendIds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) :: any
local DataConfig = require(Services.DataService.DataConfig) :: any
local ProfileManager = require(Services.DataService.ProfileManager) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function quiet() end
local QUIET_LOG = { Debug = quiet, Info = quiet, Warn = quiet, Error = quiet }

-- A ProfileManager-shaped object for _call: a fake store with budget, waits recorded, no real yields.
local function caller(waits: { number }): any
	return setmetatable({
		_config = DataConfig,
		_log = QUIET_LOG,
		_profiles = {},
		_wait = function(seconds: number)
			table.insert(waits, seconds)
		end,
	}, { __index = ProfileManager })
end

local STORE = {
	GetRequestBudget = function(_self: any, _kind: string): number
		return 100
	end,
}

return function(t: TestKit.Context)
	t.describe("overnight decisions 3 and 8 (data safety)", function()
		t.it("a shutdown policy limits the tries and the waits; without one the normal policy runs", function()
			local policy = DataConfig.ShutdownRetry
			t.expect(policy.Attempts).toBe(2)
			t.expect(policy.BudgetWait <= 2).toBe(true)
			local tries = 0
			local function failing(): any
				tries += 1
				error("502: busy")
			end
			local waits: { number } = {}
			local ok = caller(waits):_call(STORE, "Update", "spec", true, failing, policy)
			t.expect(ok).toBe(false)
			t.expect(tries).toBe(2)
			t.expect(#waits).toBe(1)
			t.expect(waits[1] <= policy.MaxDelay).toBe(true)
			tries = 0
			local normal = caller({}):_call(STORE, "Update", "spec", true, failing)
			t.expect(normal).toBe(false)
			t.expect(tries).toBe(DataConfig.RetryAttempts)
		end)

		t.it("an old MigrationBackup goes, a recent one stays, one without a time is stamped, 0 keeps it", function()
			local now = 1_800_000_000
			local day = 86400
			local old = { MigrationBackup = { At = now - 31 * day } }
			ProfileManager.expireBackup(old, now, 30)
			t.expect(old.MigrationBackup).toBeNil()
			local recent = { MigrationBackup = { At = now - 29 * day } }
			ProfileManager.expireBackup(recent, now, 30)
			t.expect(recent.MigrationBackup).never.toBeNil()
			local undated = { MigrationBackup = { FromVersion = 3 } } :: any
			ProfileManager.expireBackup(undated, now, 30)
			t.expect(undated.MigrationBackup.At).toBe(now)
			local kept = { MigrationBackup = { At = now - 400 * day } }
			ProfileManager.expireBackup(kept, now, 0)
			t.expect(kept.MigrationBackup).never.toBeNil()
			t.expect(DataConfig.MigrationBackupKeepDays).toBe(30)
		end)

		t.it("friend looks hide the friend's UserId (switch on)", function()
			t.expect(AvatarConfig.HideFriendIds).toBe(true)
		end)
	end)
end
