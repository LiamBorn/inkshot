-- Rollback for part 2 of "Remove the map Test Arena" (2026-10-18): brings back ServerStorage.Maps.TestArena, its
-- builder and every script as it was before the deletion, then removes SpecArena and the new spec.
-- Part 1 (out of the rotation / vote / defaults) stays rolled forward; run ../rollback.lua after this to undo it too.
--
-- 1. In a terminal:  cd "reference/remove_test_arena/delete" && python3 -m http.server 8876 --bind 127.0.0.1
-- 2. Paste this into Studio's command bar (Edit mode).
-- A script is only restored when it still matches the after/ copy (nobody edited it since); others are listed.

local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")

local BASE = "http://127.0.0.1:8876/"

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function readManifest(name: string): { [string]: number }
	local list = {}
	for line in HttpService:GetAsync(BASE .. name):gmatch("[^\n]+") do
		local path, sum = line:match("^(.-)\t(%d+)\t")
		list[path] = tonumber(sum)
	end
	return list
end

local function find(path: string): Instance?
	for _, root in { game:GetService("ServerStorage"), game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer") } do
		if path == root:GetFullName() then
			return root
		end
		for _, item in root:GetDescendants() do
			if item:GetFullName() == path then
				return item
			end
		end
	end
	return nil
end

local before = readManifest("before/MANIFEST.tsv")
local after = readManifest("after/MANIFEST.tsv")
local restored, skipped = 0, {}

-- The renamed spec goes back to its old name first, so its before/ path resolves.
local paint = ServerStorage.Tests:FindFirstChild("Paint")
local renamed = paint and paint:FindFirstChild("SpecArena.spec")
if renamed then
	renamed.Name = "TestArena.spec"
end

for path in before do
	local current: Instance? = find(path)
	local source = HttpService:GetAsync(BASE .. "before/" .. HttpService:UrlEncode(path .. ".lua"))
	if current == nil and path == "ServerStorage.DevTools.MapBuilders.TestArena" then
		local module = Instance.new("ModuleScript")
		module.Name = "TestArena"
		module.Parent = ServerStorage.DevTools.MapBuilders
		current = module
	end
	if current == nil or not current:IsA("LuaSourceContainer") then
		table.insert(skipped, path .. " (missing)")
		continue
	end
	local script = current :: LuaSourceContainer
	local afterPath = if path == "ServerStorage.Tests.Paint.TestArena.spec" then "ServerStorage.Tests.Paint.SpecArena.spec" else path
	local expected = after[afterPath]
	if expected ~= nil and checksum(script.Source) ~= expected and path ~= "ServerStorage.DevTools.MapBuilders.TestArena" then
		table.insert(skipped, path .. " (edited since)")
		continue
	end
	ScriptEditorService:UpdateSourceAsync(script, function()
		return source
	end)
	restored += 1
end

-- The new pieces go.
for _, item in { ServerStorage.DevTools.MapBuilders:FindFirstChild("SpecArena"), ServerStorage.Tests.Maps:FindFirstChild("SpecFixture.spec") } do
	if item then
		item:Destroy()
	end
end
local leftover = ServerStorage.Maps:FindFirstChild("SpecArena")
if leftover then
	leftover:Destroy()
end

-- The model, rebuilt by its own builder plus the base forcefields (checked identical on 2026-10-18).
local FreshRequire = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
local requirer = FreshRequire.new()
print(requirer:Require(ServerStorage.DevTools.MapBuilders.TestArena).Build())
requirer:Require(ServerStorage.DevTools.MapBuilders.BaseForcefields).Run("TestArena", { Replace = true })

print(string.format("rollback: %d scripts restored; skipped %d", restored, #skipped))
for _, line in skipped do
	print("  skipped " .. line)
end
