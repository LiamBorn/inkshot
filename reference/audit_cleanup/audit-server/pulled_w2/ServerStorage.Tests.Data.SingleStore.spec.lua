--!strict
--[[
	The ONE DataStore rule (wave H, Chat 35; Documentation/WAVE_H.md §4.5): in rotation / live play only
	the profile store (DataConfig.StoreName, Studio StudioStoreName) is opened. Audits every game module's
	source (Edit mode: ModuleScript.Source is readable from the test runner; skipped where it is not) for
	GetDataStore / GetOrderedDataStore / GetGlobalDataStore: only DataService/RobloxDataStore (the profile
	store) and RankedService (behind RankedConfig.Storage.UseDataStores, false) may call them. The global
	item exists record is a key of that same store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CALLS = { "GetDataStore", "GetOrderedDataStore", "GetGlobalDataStore" }

-- Module path (below its root) -> the calls it may make.
local ALLOWED: { [string]: { [string]: boolean } } = {
	["ServerScriptService.Server.Services.DataService.RobloxDataStore"] = { GetDataStore = true },
	["ServerScriptService.Server.Services.RankedService"] = { GetDataStore = true, GetOrderedDataStore = true },
}

local function roots(): { Instance }
	local list: { Instance } = {
		ServerScriptService:FindFirstChild("Server") :: Instance,
		ReplicatedStorage:FindFirstChild("Shared") :: Instance,
		ServerStorage:FindFirstChild("DevTools") :: Instance,
	}
	local playerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local client = if playerScripts ~= nil then playerScripts:FindFirstChild("Client") else nil
	if client ~= nil then
		table.insert(list, client)
	end
	return list
end

local function readSource(script: LuaSourceContainer): string?
	local ok, source = pcall(function(): string
		return (script :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- Calls of `name(` outside comments (line comments only; block comments are stripped too).
local function callsIn(source: string, name: string): number
	local code = string.gsub(source, "%-%-%[(=*)%[.-%]%1%]", "")
	local count = 0
	for line in string.gmatch(code .. "\n", "([^\n]*)\n") do
		local text = string.gsub(line, "%-%-.*$", "")
		for _ in string.gmatch(text, ":" .. name .. "%(") do
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	local sample = ServerScriptService.Server.Services.DataService.RobloxDataStore :: ModuleScript
	if readSource(sample) == nil then
		t.skip("single DataStore audit (needs ModuleScript.Source: run in Edit mode)", function() end)
		return
	end

	t.describe("one DataStore", function()
		t.it("opens DataStores only in the profile store adapter and the switched-off ranked store", function()
			local offenders: { string } = {}
			local seen: { [string]: { [string]: number } } = {}
			for _, root in roots() do
				local items = root:GetDescendants()
				table.insert(items, root)
				for _, item in items do
					if item:IsA("ModuleScript") or item:IsA("Script") or item:IsA("LocalScript") then
						local source = readSource(item :: LuaSourceContainer)
						if source ~= nil then
							local path = item:GetFullName()
							for _, name in CALLS do
								local count = callsIn(source, name)
								if count > 0 then
									local allowed = ALLOWED[path]
									if allowed == nil or not allowed[name] then
										table.insert(offenders, string.format("%s: %s x%d", path, name, count))
									end
									local entry = seen[path] or {}
									entry[name] = count
									seen[path] = entry
								end
							end
						end
					end
				end
			end
			t.expect(offenders).toEqual({})
			-- the profile store adapter really is the one store
			t.expect(seen["ServerScriptService.Server.Services.DataService.RobloxDataStore"]).toEqual({ GetDataStore = 1 })
		end)

		t.it("keeps ranked off its own stores by default", function()
			t.expect(RankedConfig.Storage.UseDataStores).toBe(false)
			local ranked = readSource(ServerScriptService.Server.Services.RankedService :: ModuleScript) :: string
			t.expect(string.find(ranked, "UseDataStores", 1, true) ~= nil).toBe(true)
		end)

		t.it("keeps the global exists record in the profile store, under one key that no profile can take", function()
			t.expect(DataConfig.GlobalKey).toBe("Global_ItemExists")
			t.expect(string.sub(DataConfig.GlobalKey, 1, #DataConfig.KeyPrefix) ~= DataConfig.KeyPrefix).toBe(true)
			local data = readSource(ServerScriptService.Server.Services.DataService :: ModuleScript) :: string
			t.expect(string.find(data, "counter:SetStore(", 1, true) ~= nil).toBe(true)
		end)
	end)
end
