--!strict
-- Audit/Server (2026-11-13) update day (RULES_AND_SCALE.md, decision 11): on a developer update or shutdown the closing
-- server tells every player through the admin banner before its services stop; other close reasons say nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol)
local ShutdownNotice = require(ServerScriptService.Server.Services.AdminService.ShutdownNotice)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TOLD = { DeveloperUpdate = true, DeveloperShutdown = true }

return function(t: TestKit.Context)
	t.describe("update day notice (rules + scale)", function()
		t.it("Roblox's close reasons include the two this reacts to", function()
			local names = {}
			for _, item in (Enum :: any).CloseReason:GetEnumItems() do
				names[item.Name] = item
			end
			t.expect(names.DeveloperUpdate ~= nil).toBe(true)
			t.expect(names.DeveloperShutdown ~= nil).toBe(true)
		end)

		t.it("a developer update or shutdown gives the banner payload; every other reason gives nothing", function()
			for _, item in (Enum :: any).CloseReason:GetEnumItems() do
				local notice = ShutdownNotice.payload(item)
				if TOLD[item.Name] then
					t.expect(notice ~= nil).toBe(true)
					local payload = notice :: any
					t.expect(payload.Kind).toBe(AdminProtocol.Notify.Announcement)
					t.expect(payload.Text).toBe(ShutdownNotice.Texts[item.Name])
					t.expect(payload.Data.From).toBe(ShutdownNotice.From)
					t.expect(payload.Data.Shutdown).toBe(true)
					t.expect(payload.Data.Reason).toBe(item.Name)
				else
					t.expect(notice).toBeNil()
				end
			end
			t.expect(ShutdownNotice.payload(nil)).toBeNil()
			t.expect(ShutdownNotice.reasonName(nil)).toBe("Unknown")
		end)

		t.it("Bootstrap's BindToClose sends it before the services stop", function()
			local ok, source = pcall(function()
				return (ServerScriptService.Server.Bootstrap :: any).Source
			end)
			if not ok or type(source) ~= "string" then
				return -- Source is readable only from a plugin / command-bar context
			end
			local notice = string.find(source, "AdminService.ShutdownNotice).payload(reason)", 1, true)
			local stop = string.find(source, "Loader.Stop(report, loaderLogger)", 1, true)
			t.expect(notice ~= nil and stop ~= nil and notice < stop).toBe(true)
		end)
	end)
end
