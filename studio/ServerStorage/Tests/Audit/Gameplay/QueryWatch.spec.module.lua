--!strict
--[[
	Audit/Gameplay/QueryWatch (audit 2026-11-14, Round 6, client_gameplay#63; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 6"): WorldQuery.Watch keeps a query's exclusion list current from signals (WeaponController's muzzle
	line of sight refreshed it once a second before). The bot folder coming and going updates the list at once (the
	events run deferred here: one task.wait), the list is the one Refresh builds, and the stop disconnects it. Players
	cannot be added in Edit mode; their path (a Character set or cleared, a player joining) uses the same refresh.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys) :: any
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery) :: any

local function excluded(query: any, instance: Instance): boolean
	return table.find(query._params.FilterDescendantsInstances, instance) ~= nil
end

return function(t: TestKit.Context)
	t.describe("WorldQuery.Watch (client_gameplay#63)", function()
		t.it("the bot folder joins and leaves the list as it comes and goes; the stop disconnects", function()
			local name = Keys.Instances.BotCharacters
			if Workspace:FindFirstChild(name) ~= nil then
				return -- a bot folder is here already (a playtest left one): Refresh lists it, nothing to add
			end
			local query = WorldQuery.new()
			local stop = query:Watch()
			local folder = Instance.new("Folder")
			folder.Name = name
			folder.Archivable = false
			local ok, problem = pcall(function()
				folder.Parent = Workspace
				task.wait()
				t.expect(excluded(query, folder)).toBe(true)
				folder.Parent = nil
				task.wait()
				t.expect(excluded(query, folder)).toBe(false)
				stop()
				folder.Parent = Workspace
				task.wait()
				t.expect(excluded(query, folder)).toBe(false) -- stopped: no refresh
			end)
			folder:Destroy()
			stop()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("keeps the list Refresh builds", function()
			local query = WorldQuery.new()
			local stop = query:Watch()
			local watched = table.clone(query._params.FilterDescendantsInstances)
			query:Refresh()
			t.expect(#query._params.FilterDescendantsInstances).toBe(#watched)
			for _, item in watched do
				t.expect(excluded(query, item)).toBe(true)
			end
			stop()
		end)
	end)
end
