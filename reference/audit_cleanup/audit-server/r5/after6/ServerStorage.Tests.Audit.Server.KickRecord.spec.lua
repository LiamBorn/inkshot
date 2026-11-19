--!strict
-- Audit/Server (2026-11-13, round 5: server_meta#41): a capped kick record, a rule option whose default keeps today's
-- behaviour (SecurityConfig.Actions.Kick.Record = false: no record). On: each REAL kick (a live server, kicks enabled)
-- also writes one record through the RecordKick effect (its own DataStore, apart from the profile; no ban); a simulated
-- kick (Studio, kicks disabled) never does. SecurityService.appendKick keeps a total and the newest RecordCap kicks.
-- The kick specs are Edit mode only (a playtest's require returns the LIVE service); the effects are spies.

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local SecurityConfig = require(ServerScriptService.Server.Services.SecurityService.SecurityConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Record = { UserId: number, Entry: any, Store: string, Cap: number }

return function(t: TestKit.Context)
	t.describe("the kick record (server_meta#41)", function()
		t.it("is off today; its store and cap", function()
			local kick = SecurityConfig.Actions.Kick :: any
			t.expect(kick.Record).toBe(false)
			t.expect(kick.RecordStore).toBe("InkwaveKicks")
			t.expect(kick.RecordCap >= 1).toBe(true)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("the kick record with a fake live server (Edit mode only)", function() end)
		return
	end

	local SecurityService = require(ServerScriptService.Server.Services.SecurityService) :: any

	local clock = 1000
	local nextUserId = -2000
	local kicks: { any } = {}
	local records: { Record } = {}
	local studio = false

	local function fakePlayer(): Player
		nextUserId -= 1
		return ({ Name = "Fake" .. -nextUserId, UserId = nextUserId } :: any) :: Player
	end

	-- Six Net.Direction reports two seconds apart: Kick (the SecurityService spec's path).
	local function driveToKick(player: Player)
		for _ = 1, 3 do
			SecurityService:ReportViolation(player, "Net.Direction", "High", "spec")
		end
		clock += 2
		for _ = 1, 3 do
			SecurityService:ReportViolation(player, "Net.Direction", "High", "spec")
		end
	end

	t.beforeEach(function()
		clock = 1000
		studio = false
		table.clear(kicks)
		table.clear(records)
		SecurityService:SetPolicyOverrides(nil)
		SecurityService:SetEffects({
			Now = function(): number
				return clock
			end,
			IsStudio = function(): boolean
				return studio
			end,
			GetPingMs = function(): number?
				return 40
			end,
			Kick = function(player: Player, _message: string)
				table.insert(kicks, player)
			end,
			RecordKick = function(userId: number, entry: any, store: string, cap: number)
				table.insert(records, { UserId = userId, Entry = entry, Store = store, Cap = cap })
			end,
		})
	end)

	t.afterEach(function()
		SecurityService:SetPolicyOverrides(nil)
		SecurityService:SetEffects(nil)
	end)

	t.describe("SecurityService and the record", function()
		t.it("off: a real kick leaves no record (today)", function()
			local player = fakePlayer()
			driveToKick(player)
			t.expect(#kicks).toBe(1)
			t.expect(#records).toBe(0)
		end)

		t.it("on: a real kick leaves one record (time, top category) in its store; a simulated kick none", function()
			SecurityService:SetPolicyOverrides({ Actions = { Kick = { Record = true } } })
			local player = fakePlayer()
			driveToKick(player)
			t.expect(#kicks).toBe(1)
			t.expect(#records).toBe(1)
			local record = records[1]
			t.expect(record.UserId).toBe((player :: any).UserId)
			t.expect(record.Entry.Category).toBe("Net.Direction")
			t.expect(record.Entry.At >= 1700000000).toBe(true) -- unix time, not the service clock
			t.expect(record.Store).toBe("InkwaveKicks")
			t.expect(record.Cap).toBe((SecurityConfig.Actions.Kick :: any).RecordCap)
			-- Studio never kicks, so it never records
			studio = true
			driveToKick(fakePlayer())
			t.expect(#kicks).toBe(1)
			t.expect(#records).toBe(1)
			-- kicks disabled: simulated, no record
			studio = false
			SecurityService:SetPolicyOverrides({ Actions = { Kick = { Enabled = false, Record = true } } })
			driveToKick(fakePlayer())
			t.expect(#kicks).toBe(1)
			t.expect(#records).toBe(1)
		end)

		t.it("a failing record never touches the kick", function()
			SecurityService:SetPolicyOverrides({ Actions = { Kick = { Record = true } } })
			SecurityService:SetEffects({
				Now = function(): number
					return clock
				end,
				IsStudio = function(): boolean
					return false
				end,
				Kick = function(player: Player, _message: string)
					table.insert(kicks, player)
				end,
				RecordKick = function()
					error("the store is down")
				end,
			})
			local player = fakePlayer()
			driveToKick(player)
			t.expect(#kicks).toBe(1)
			t.expect(kicks[1]).toBe(player)
		end)

		t.it("appendKick keeps a total and the newest `cap` kicks, oldest first; it reads what it can", function()
			local function entry(at: number, category: string?): any
				return { At = at, Category = category or "Net.Direction" }
			end
			local record = SecurityService.appendKick(nil, entry(1), 3)
			t.expect(record).toEqual({ Total = 1, Kicks = { entry(1) } })
			for at = 2, 5 do
				record = SecurityService.appendKick(record, entry(at), 3)
			end
			t.expect(record.Total).toBe(5)
			t.expect(record.Kicks).toEqual({ entry(3), entry(4), entry(5) })
			t.expect(SecurityService.appendKick("not a record", entry(9), 3)).toEqual({ Total = 1, Kicks = { entry(9) } })
			local mixed = { Total = 7, Kicks = { { At = "x" }, entry(6, "Weapon.FireRate"), 42 } }
			t.expect(SecurityService.appendKick(mixed, entry(8), 3)).toEqual({
				Total = 8,
				Kicks = { entry(6, "Weapon.FireRate"), entry(8) },
			})
			local long = SecurityService.appendKick(nil, entry(1, string.rep("x", 500)), 3)
			t.expect(#long.Kicks[1].Category).toBe(64)
		end)
	end)
end
