--!strict
--[[
	LaunchCheck (2026-11-13, the audit plan's "Team rules"; reference/audit_cleanup/RULES_AND_SCALE.md,
	reference/audit_cleanup/audit-lobby-ui/CHANGES.md "Rules + scale"): the things that must be true before a publish,
	checked in one read-only pass. Studio only; it changes nothing.

	BEFORE A PUBLISH, in the Studio command bar (Edit):
	    print(require(game.ServerStorage.DevTools.LaunchCheck).Report())
	Ok must be true (no errors). Warnings are things to look at, not blockers.

	  LaunchCheck.Run(opts?) -> { Ok: boolean, Errors: { string }, Warnings: { string } }
	  LaunchCheck.Report(opts?) -> string      Run() as lines for the output
	opts (all optional, for specs: the live place is the default): ShopCatalog, BundleCatalog, ItemCatalog, RankedConfig,
	QueueConfig, RotationConfig (tables), Maps, ServerStorage, Drafts (Instances), ScanRoots ({ Instance }),
	IsStudio (boolean), SkipAssetScan (boolean).

	Errors
	  ProductId / GiftProductId / *PassId of 0 (and 0 in a *Product* id table) in ShopCatalog / BundleCatalog: the
	  product isn't created yet, so the button can't sell live
	  a player-facing name (DisplayName, Name, PageName, Title) with the word "test" in ShopCatalog / BundleCatalog /
	  ItemCatalog (e.g. "TEST BUNDLE")
	  RankedConfig.Storage.UseDataStores false while a ranked playlist is queueable outside Studio
	  RankedConfig.Enabled false (ranked removed) while a ranked playlist is still queueable (Studio-only ones too; the
	  storage rule passes then)
	  ServerStorage.Maps: SpecArena, or a map with IsTestMap that no rotation / playlist map list uses
	Warnings
	  rollback folders in ServerStorage (a name with "Rollback"), the size of StarterGui.UI.Drafts, and the known
	  failing asset ids if anything still references them (KnownBadAssets)
]]

local RunService = game:GetService("RunService")

local LaunchCheck = {}

export type Result = { Ok: boolean, Errors: { string }, Warnings: { string } }

-- asset ids that fail to load (2026-11-12 lobby boot): the Party Remove icon, and an id of the wrong asset type
LaunchCheck.KnownBadAssets = table.freeze({
	["106704634675254"] = "the Party screen's Remove icon (fails to load)",
	["203785492"] = "\"Asset type does not match requested type\" at lobby boot",
})
LaunchCheck.NameKeys = table.freeze({ DisplayName = true, Name = true, PageName = true, Title = true })
LaunchCheck.ScanServices = table.freeze({ "Workspace", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPlayer", "StarterPack", "SoundService", "Lighting" })
-- the properties that hold an asset id, per class
local ASSET_PROPS: { [string]: { string } } = {
	ImageLabel = { "Image" },
	ImageButton = { "Image", "HoverImage", "PressedImage" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ParticleEmitter = { "Texture" },
	Beam = { "Texture" },
	Trail = { "Texture" },
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	Sound = { "SoundId" },
	Animation = { "AnimationId" },
	Sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" },
}

local function req(parent: Instance?, name: string): any
	local module = if parent ~= nil then parent:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local function liveSources(): any
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local ui = game:GetService("StarterGui"):FindFirstChild("UI")
	return {
		ShopCatalog = req(config, "ShopCatalog"),
		BundleCatalog = req(config, "BundleCatalog"),
		ItemCatalog = req(config, "ItemCatalog"),
		RankedConfig = req(config, "RankedConfig"),
		QueueConfig = req(config, "QueueConfig"),
		RotationConfig = req(config, "RotationConfig"),
		Maps = ServerStorage:FindFirstChild("Maps"),
		ServerStorage = ServerStorage,
		Drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil,
		ScanRoots = nil,
	}
end

-- every (path, key, value) under a table, once per table (cycles and shared tables are walked once)
local function walk(root: any, prefix: string, visit: (path: string, key: any, value: any) -> ())
	local seen: { [any]: boolean } = {}
	local function go(node: any, path: string)
		if type(node) ~= "table" or seen[node] then
			return
		end
		seen[node] = true
		for key, value in node do
			local here = path .. "." .. tostring(key)
			visit(here, key, value)
			go(value, here)
		end
	end
	go(root, prefix)
end

local function productIds(name: string, catalog: any, errors: { string })
	walk(catalog, name, function(path: string, key: any, value: any)
		if type(key) == "string" and (string.find(key, "ProductId", 1, true) or string.find(key, "PassId", 1, true)) and value == 0 then
			table.insert(errors, path .. " = 0 (the product isn't created yet: it can't sell live)")
		elseif type(key) == "string" and string.find(key, "Product", 1, true) and type(value) == "table" then
			for k, v in value do
				if v == 0 then
					table.insert(errors, path .. "." .. tostring(k) .. " = 0 (the product isn't created yet: it can't sell live)")
				end
			end
		end
	end)
end

local function testNames(name: string, catalog: any, errors: { string })
	walk(catalog, name, function(path: string, key: any, value: any)
		if type(key) == "string" and LaunchCheck.NameKeys[key] and type(value) == "string" then
			if string.find(string.lower(value), "%f[%a]test%f[%A]") then
				table.insert(errors, string.format("%s = %q: a player-facing name with \"test\"", path, value))
			end
		end
	end)
end

local function ranked(src: any, errors: { string })
	-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false removes ranked for players: the storage rule
	-- below has nothing to guard, and every ranked playlist must be closed (QueueConfig derives Queueable from the
	-- switch; Studio-only ones included). nil / true = today's rule.
	if type(src.RankedConfig) == "table" and src.RankedConfig.Enabled == false then
		local open = if type(src.QueueConfig) == "table" then src.QueueConfig.Playlists else nil
		for id, p in (if type(open) == "table" then open else {}) do
			if type(p) == "table" and p.Ranked == true and p.Queueable ~= false then
				table.insert(errors, string.format("RankedConfig.Enabled is false but ranked playlist %s is still queueable", tostring(id)))
			end
		end
		return
	end
	local storage = if type(src.RankedConfig) == "table" then src.RankedConfig.Storage else nil
	if type(storage) ~= "table" or storage.UseDataStores ~= false then
		return
	end
	local playlists = if type(src.QueueConfig) == "table" then src.QueueConfig.Playlists else nil
	for id, p in (if type(playlists) == "table" then playlists else {}) do
		if type(p) == "table" and p.Ranked == true and p.Queueable == true and p.StudioOnly ~= true then
			table.insert(errors, string.format("RankedConfig.Storage.UseDataStores is false while ranked playlist %s is queueable on live servers", tostring(id)))
		end
	end
end

local function maps(src: any, errors: { string })
	local folder = src.Maps
	if typeof(folder) ~= "Instance" then
		return
	end
	local used: { [string]: boolean } = {}
	local rotation = if type(src.RotationConfig) == "table" then src.RotationConfig.Maps else nil
	for _, entry in (if type(rotation) == "table" then rotation else {}) do
		if type(entry) == "table" and type(entry.MapId) == "string" then
			used[entry.MapId] = true
		end
	end
	local playlists = if type(src.QueueConfig) == "table" then src.QueueConfig.Playlists else nil
	for _, p in (if type(playlists) == "table" then playlists else {}) do
		if type(p) == "table" and type(p.MapPool) == "table" then
			for _, mapId in p.MapPool do
				used[tostring(mapId)] = true
			end
		end
	end
	for _, map in (folder :: Instance):GetChildren() do
		if map.Name == "SpecArena" then
			table.insert(errors, "ServerStorage.Maps.SpecArena: the test runner's arena is in the place")
		elseif map:GetAttribute("IsTestMap") == true and not used[map.Name] then
			table.insert(errors, string.format("ServerStorage.Maps.%s: a test map no rotation or playlist uses", map.Name))
		end
	end
end

local function rollbacks(src: any, warnings: { string })
	local storage = src.ServerStorage
	if typeof(storage) ~= "Instance" then
		return
	end
	local names = {}
	for _, child in (storage :: Instance):GetChildren() do
		if string.find(string.lower(child.Name), "rollback", 1, true) then
			table.insert(names, child.Name)
		end
	end
	table.sort(names)
	for _, name in names do
		table.insert(warnings, "ServerStorage." .. name .. ": a rollback folder (remove it once the build it guards is accepted)")
	end
end

local function drafts(src: any, warnings: { string })
	local folder = src.Drafts
	if typeof(folder) ~= "Instance" then
		return
	end
	local screens = #(folder :: Instance):GetChildren()
	local all = #(folder :: Instance):GetDescendants()
	if screens > 0 then
		table.insert(warnings, string.format("StarterGui.UI.Drafts holds %d parked screens (%d instances) that ship to every player", screens, all))
	end
end

local function assets(src: any, warnings: { string })
	local roots: { Instance } = {}
	if type(src.ScanRoots) == "table" then
		roots = src.ScanRoots
	else
		for _, name in LaunchCheck.ScanServices do
			local ok, service = pcall(function(): Instance
				return game:GetService(name)
			end)
			if ok and service ~= nil then
				table.insert(roots, service)
			end
		end
	end
	local hits: { [string]: { string } } = {}
	local function hit(id: string, where: string)
		local list = hits[id]
		if list == nil then
			list = {}
			hits[id] = list
		end
		table.insert(list, where)
	end
	local function check(inst: Instance)
		if inst:IsA("LuaSourceContainer") then
			local ok, source = pcall(function(): string
				return (inst :: any).Source
			end)
			if ok and type(source) == "string" then
				for id in LaunchCheck.KnownBadAssets do
					if string.find(source, id, 1, true) then
						hit(id, inst:GetFullName() .. " (code)")
					end
				end
			end
		end
		local props = ASSET_PROPS[inst.ClassName]
		if props ~= nil then
			for _, prop in props do
				local ok, value = pcall(function(): any
					return (inst :: any)[prop]
				end)
				if ok and type(value) == "string" and value ~= "" then
					for id in LaunchCheck.KnownBadAssets do
						if string.find(value, id, 1, true) then
							hit(id, inst:GetFullName() .. "." .. prop)
						end
					end
				end
			end
		end
		for _, value in inst:GetAttributes() do
			if type(value) == "string" then
				for id in LaunchCheck.KnownBadAssets do
					if string.find(value, id, 1, true) then
						hit(id, inst:GetFullName() .. " (attribute)")
					end
				end
			end
		end
	end
	-- dev-only code never ships (and this module and its spec name the ids): ServerStorage.DevTools / Tests are skipped
	local storage = game:GetService("ServerStorage")
	local skip = { storage:FindFirstChild("DevTools"), storage:FindFirstChild("Tests") }
	local function shipped(inst: Instance): boolean
		for _, folder in skip do
			if folder ~= nil and (inst == folder or inst:IsDescendantOf(folder)) then
				return false
			end
		end
		return true
	end
	for _, root in roots do
		if shipped(root) then
			check(root)
		end
		for _, inst in root:GetDescendants() do
			if shipped(inst) then
				check(inst)
			end
		end
	end
	local ids = {}
	for id in hits do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local list = hits[id]
		table.sort(list)
		local shown = table.concat(list, ", ", 1, math.min(#list, 3))
		table.insert(warnings, string.format("asset %s (%s) is still referenced %d times: %s%s", id, LaunchCheck.KnownBadAssets[id], #list, shown, if #list > 3 then ", ..." else ""))
	end
end

function LaunchCheck.Run(opts: any?): Result
	local o = if type(opts) == "table" then opts else {}
	local studio = if o.IsStudio ~= nil then o.IsStudio == true else RunService:IsStudio()
	if not studio then
		return { Ok = false, Errors = { "LaunchCheck runs in Studio only" }, Warnings = {} }
	end
	local src = liveSources()
	for key, value in o do
		src[key] = value
	end
	local errors: { string } = {}
	local warnings: { string } = {}
	productIds("ShopCatalog", src.ShopCatalog, errors)
	productIds("BundleCatalog", src.BundleCatalog, errors)
	testNames("ShopCatalog", src.ShopCatalog, errors)
	testNames("BundleCatalog", src.BundleCatalog, errors)
	testNames("ItemCatalog", src.ItemCatalog, errors)
	ranked(src, errors)
	maps(src, errors)
	rollbacks(src, warnings)
	drafts(src, warnings)
	if o.SkipAssetScan ~= true then
		assets(src, warnings)
	end
	return { Ok = #errors == 0, Errors = errors, Warnings = warnings }
end

function LaunchCheck.Report(opts: any?): string
	local r = LaunchCheck.Run(opts)
	local lines = { string.format("LaunchCheck: %s (%d errors, %d warnings)", if r.Ok then "OK" else "NOT READY", #r.Errors, #r.Warnings) }
	for _, e in r.Errors do
		table.insert(lines, "  ERROR   " .. e)
	end
	for _, w in r.Warnings do
		table.insert(lines, "  warning " .. w)
	end
	return table.concat(lines, "\n")
end

return LaunchCheck
