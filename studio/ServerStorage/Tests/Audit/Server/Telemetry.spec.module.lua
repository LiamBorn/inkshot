--!strict
-- Audit/Server (2026-11-13) rules + scale "Knowing what happens" and "Budgets": RobloxEvents counts the matchmaking-prep
-- events (Studio sends nothing to Roblox), one QueueTime per search; RequestMeter counts DataStore / MemoryStore requests
-- per minute (Deployment's MemoryStore and RobloxDataStore go through it); the read-only admin command `budgets`.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local RequestMeter = require(Services.AnalyticsService.RequestMeter)
local RobloxEvents = require(Services.AnalyticsService.RobloxEvents)
local Deployment = require(Services.PartyService.SocialKit.Deployment)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local RobloxDataStore = require(Services.DataService.RobloxDataStore)
local Registry = require(Services.AdminService.Registry)
local budgets = require(Services.AdminService.Commands.budgets) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("telemetry and budgets (rules + scale)", function()
		t.it("RequestMeter counts per minute and in total; the limits follow Roblox's formulas", function()
			local before = RequestMeter.total("Spec.Kind")
			RequestMeter.count("Spec.Kind")
			RequestMeter.count("Spec.Kind", 2)
			t.expect(RequestMeter.total("Spec.Kind") - before).toBe(3)
			t.expect(RequestMeter.perMinute("Spec.Kind") >= 3).toBe(true)
			local limits = RequestMeter.limits(10)
			t.expect(limits["DataStore.Read"]).toBe(460)
			t.expect(limits["DataStore.Write"]).toBe(460)
			t.expect(limits.MemoryStore).toBe(2200)
			local lines = RequestMeter.report(10)
			t.expect(#lines <= 8).toBe(true)
			for _, line in lines do
				t.expect(#line <= 120).toBe(true)
			end
		end)

		t.it("a wrapped MemoryStore counts every map call and still works", function()
			local store = RequestMeter.wrapMemoryStore(MockMemoryStore.new())
			local map = store:GetSortedMap("AuditTelemetrySpec")
			local before = RequestMeter.total("MemoryStore")
			map:SetAsync("k", 7, 60)
			t.expect((map:GetAsync("k"))).toBe(7)
			t.expect(RequestMeter.total("MemoryStore") - before).toBe(2)
		end)

		t.it("Deployment's MemoryStore is the counted one", function()
			local map = Deployment.GetMemoryStore():GetSortedMap("AuditTelemetrySpec")
			local before = RequestMeter.total("MemoryStore")
			map:GetAsync("nothing-here")
			t.expect(RequestMeter.total("MemoryStore") - before).toBe(1)
		end)

		t.it("RobloxDataStore counts a read per GetAsync and a read + a write per UpdateAsync", function()
			local fake = {
				GetAsync = function(_self: any, _key: string): any
					return 1
				end,
				UpdateAsync = function(_self: any, _key: string, fn: (any) -> ...any): any
					return (fn(nil))
				end,
			}
			local adapter = setmetatable({ Name = "Spec", Kind = "DataStore", _store = fake }, RobloxDataStore) :: any
			local reads, writes = RequestMeter.total("DataStore.Read"), RequestMeter.total("DataStore.Write")
			adapter:GetAsync("k")
			adapter:UpdateAsync("k", function(_current: any): any
				return { V = 1 }
			end)
			t.expect(RequestMeter.total("DataStore.Read") - reads).toBe(2)
			t.expect(RequestMeter.total("DataStore.Write") - writes).toBe(1)
		end)

		t.it("RobloxEvents counts each event, one QueueTime per search; Studio sends nothing", function()
			t.expect(RobloxEvents.Enabled).toBe(false)
			local before = RobloxEvents.counts()
			local entry = { QueueId = "SpecQueue", EnqueuedAt = 100, UserIds = { -424242 } }
			RobloxEvents.queueFound({ entry }, 130)
			RobloxEvents.queueFound({ entry }, 160) -- a requeue keeps EnqueuedAt: not counted twice
			RobloxEvents.kick(nil, "Spec")
			RobloxEvents.saveFailed(nil, "Autosave", "Failed")
			RobloxEvents.teleportFailed(nil, "Failure", "SpecQueue", false)
			RobloxEvents.matchFill("SpecQueue", 3, 5)
			local after = RobloxEvents.counts()
			local function delta(name: string): number
				return (after[name] or 0) - (before[name] or 0)
			end
			t.expect(delta("QueueTime")).toBe(1)
			t.expect(delta("Kick")).toBe(1)
			t.expect(delta("SaveFailed")).toBe(1)
			t.expect(delta("TeleportFailed")).toBe(1)
			t.expect(delta("MatchFill")).toBe(1)
		end)

		t.it("the admin budgets command is valid and read-only", function()
			local ok, problem = Registry.validate(budgets)
			t.expect(problem).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(budgets.Group).toBe("Tools")
			t.expect(#budgets.Args).toBe(0)
			t.expect(budgets.Confirm == true).toBe(false)
		end)
	end)
end
