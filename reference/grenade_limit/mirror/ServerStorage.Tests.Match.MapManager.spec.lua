--!strict
-- MapService core: map metadata, loading into "ActiveMap", unloading, strays and the template stash.
-- Everything is built from unparented scratch instances: the place is never touched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SurfaceMapping = require(ReplicatedStorage.Shared.Paint.SurfaceMapping)
local MapManager = require(ServerScriptService.Server.Services.MapService.MapManager)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MAP = Keys.MapAttributes

type Scratch = {
	Maps: Folder,
	Target: Folder,
	Container: Folder,
	Stash: Folder,
	Loaded: { string },
	Unloading: { { Id: string, Parented: boolean } },
}

local function makeMap(parent: Instance, name: string, attributes: { [string]: any }?, parts: number?): Model
	local model = Instance.new("Model")
	model.Name = name
	local attributeMap: { [string]: any } = attributes or {}
	for key, value in attributeMap do
		model:SetAttribute(key, value)
	end
	for index = 1, parts or 3 do
		local part = Instance.new("Part")
		part.Name = "Piece" .. index
		part.Anchored = true
		part.Parent = model
	end
	model.Parent = parent
	return model
end

local function scratch(): Scratch
	local maps = Instance.new("Folder")
	maps.Name = "Maps"
	local arenaAttributes: { [string]: any } = {}
	arenaAttributes[MAP.DisplayName] = "The Arena"
	arenaAttributes[MAP.SupportedModes] = " TurfWar, Dummy ,"
	arenaAttributes[MAP.MaxPlayers] = 8
	arenaAttributes[MAP.IsTestMap] = true
	makeMap(maps, "Arena", arenaAttributes, 4)
	makeMap(maps, "Bare", nil, 2)
	local notAMap = Instance.new("Folder")
	notAMap.Name = "Notes"
	notAMap.Parent = maps
	local target = Instance.new("Folder")
	target.Name = "FakeWorkspace"
	local container = Instance.new("Folder")
	container.Name = "FakeTemplate"
	local baseplate = Instance.new("Part")
	baseplate.Name = "Baseplate"
	baseplate.Parent = container
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "SpawnLocation"
	spawnLocation.Parent = container
	local stash = Instance.new("Folder")
	stash.Name = "FakeServerStorage"
	return { Maps = maps, Target = target, Container = container, Stash = stash, Loaded = {}, Unloading = {} }
end

local function manager(s: Scratch, stashTemplates: boolean?): MapManager.MapManager
	local stash: MapManager.TemplateStash? = nil
	if stashTemplates then
		stash = {
			Container = s.Container :: Instance,
			Parent = s.Stash :: Instance,
			Names = { "Baseplate", "SpawnLocation" },
		}
	end
	return MapManager.new({
		GetMapsFolder = function(): Instance?
			return s.Maps
		end,
		TargetParent = s.Target :: Instance,
		TemplateStash = stash,
		DefaultMaxPlayers = 6,
		OnLoaded = function(mapId: string, _map: Model)
			table.insert(s.Loaded, mapId)
		end,
		OnUnloading = function(mapId: string, map: Model)
			table.insert(s.Unloading, { Id = mapId, Parented = map.Parent ~= nil })
		end,
	})
end

local function activeMaps(s: Scratch): number
	local count = 0
	for _, child in s.Target:GetChildren() do
		if child.Name == Keys.Instances.ActiveMap then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	local s: Scratch
	t.beforeEach(function()
		s = scratch()
	end)
	t.afterEach(function()
		for _, folder in { s.Maps, s.Target, s.Container, s.Stash } do
			folder:Destroy()
		end
	end)

	t.describe("metadata", function()
		t.it("lists map Models sorted by id", function()
			t.expect(manager(s):GetMapIds()).toEqual({ "Arena", "Bare" })
		end)

		t.it("reads map attributes with defaults", function()
			local maps = manager(s)
			t.expect(maps:GetMapInfo("Arena")).toEqual({
				Id = "Arena",
				DisplayName = "The Arena",
				SupportedModes = { "TurfWar", "Dummy" },
				MaxPlayers = 8,
				IsTestMap = true,
			})
			t.expect(maps:GetMapInfo("Bare")).toEqual({
				Id = "Bare",
				DisplayName = "Bare",
				SupportedModes = { "*" },
				MaxPlayers = 6,
				IsTestMap = false,
			})
			t.expect(maps:GetMapInfo("Notes")).toBeNil()
			t.expect(maps:GetMapInfo("Missing")).toBeNil()
			t.expect(function()
				maps:GetMapInfo("")
			end).toThrow("mapId must be a non-empty string")
		end)

		t.it("answers HasMap and SupportsMode", function()
			local maps = manager(s)
			t.expect(maps:HasMap("Arena")).toBe(true)
			t.expect(maps:HasMap("Notes")).toBe(false)
			t.expect(maps:SupportsMode("Arena", "Dummy")).toBe(true)
			t.expect(maps:SupportsMode("Arena", "GunGame")).toBe(false)
			t.expect(maps:SupportsMode("Bare", "GunGame")).toBe(true)
			t.expect(maps:SupportsMode("Missing", "Dummy")).toBe(false)
		end)

		t.it("returns no maps when the maps folder is missing", function()
			local maps = MapManager.new({
				GetMapsFolder = function(): Instance?
					return nil
				end,
				TargetParent = s.Target,
				DefaultMaxPlayers = 8,
			})
			t.expect(maps:GetMapIds()).toEqual({})
			t.expect(maps:HasMap("Arena")).toBe(false)
		end)
	end)

	t.describe("loading", function()
		t.it("clones the map into the target as ActiveMap and leaves the template alone", function()
			local maps = manager(s)
			local map = maps:LoadMap("Arena")
			t.expect(map.Name).toBe(Keys.Instances.ActiveMap)
			t.expect(map.Parent).toBe(s.Target)
			t.expect(#map:GetChildren()).toBe(4)
			t.expect(maps:GetActiveMap()).toBe(map)
			t.expect(maps:GetActiveMapId()).toBe("Arena")
			t.expect(s.Loaded).toEqual({ "Arena" })
			local template = s.Maps:FindFirstChild("Arena") :: Model
			t.expect(template.Parent).toBe(s.Maps)
			t.expect(#template:GetChildren()).toBe(4)
		end)

		-- Chat 28 (QA-03): the exact part frames must travel WITH the map (clients build paint grids from them)
		-- (MapManager stamps the clone before `clone.Parent = target`; signals are deferred in Studio, so
		-- the order itself is not observable here: the stamps and the untouched template are.)
		t.it("stamps every part's canonical frame on the loaded map (never on the template)", function()
			local map = manager(s):LoadMap("Arena")
			for _, descendant in map:GetDescendants() do
				if descendant:IsA("BasePart") then
					t.expect(type(descendant:GetAttribute(Keys.PaintAttributes.CanonicalFrame))).toBe("string")
				end
			end
			local piece = map:FindFirstChild("Piece1") :: BasePart
			t.expect(piece:GetAttribute(Keys.PaintAttributes.CanonicalFrame)).toBe(SurfaceMapping.EncodeFrame(piece.CFrame))
			local template = s.Maps:FindFirstChild("Arena") :: Model
			local templatePiece = template:FindFirstChild("Piece1") :: BasePart
			t.expect(templatePiece:GetAttribute(Keys.PaintAttributes.CanonicalFrame)).toBeNil()
		end)

		t.it("replaces the active map (unloading it first) so exactly one ActiveMap exists", function()
			local maps = manager(s)
			local first = maps:LoadMap("Arena")
			local second = maps:LoadMap("Bare")
			t.expect(first.Parent).toBeNil()
			t.expect(second.Parent).toBe(s.Target)
			t.expect(activeMaps(s)).toBe(1)
			t.expect(maps:GetActiveMapId()).toBe("Bare")
			t.expect(s.Unloading).toEqual({ { Id = "Arena", Parented = true } })
		end)

		t.it("unloads cleanly: MapUnloading fires while the map is still in place, then nothing is left", function()
			local maps = manager(s)
			maps:LoadMap("Arena")
			maps:UnloadMap()
			t.expect(s.Unloading).toEqual({ { Id = "Arena", Parented = true } })
			t.expect(activeMaps(s)).toBe(0)
			t.expect(#s.Target:GetChildren()).toBe(0)
			t.expect(maps:GetActiveMap()).toBeNil()
			t.expect(maps:GetActiveMapId()).toBeNil()
			maps:UnloadMap() -- idempotent
			t.expect(#s.Unloading).toBe(1)
		end)

		t.it("removes stray ActiveMap leftovers on load", function()
			local stray = Instance.new("Model")
			stray.Name = Keys.Instances.ActiveMap
			stray.Parent = s.Target
			local maps = manager(s)
			local map = maps:LoadMap("Bare")
			t.expect(stray.Parent).toBeNil()
			t.expect(activeMaps(s)).toBe(1)
			t.expect(maps:GetActiveMap()).toBe(map)
		end)

		t.it("forgets a map destroyed behind its back", function()
			local maps = manager(s)
			maps:LoadMap("Arena"):Destroy()
			t.expect(maps:GetActiveMap()).toBeNil()
			t.expect(maps:GetActiveMapId()).toBeNil()
		end)

		t.it("rejects unknown maps and bad ids without touching the active map", function()
			local maps = manager(s)
			local map = maps:LoadMap("Arena")
			t.expect(function()
				maps:LoadMap("Nowhere")
			end).toThrow('unknown map "Nowhere"')
			t.expect(function()
				maps:LoadMap("Notes")
			end).toThrow('unknown map "Notes"')
			t.expect(function()
				maps:LoadMap(5 :: any)
			end).toThrow("mapId must be a non-empty string")
			t.expect(maps:GetActiveMap()).toBe(map)
		end)

		t.it("refuses templates that cannot be cloned", function()
			local template = s.Maps:FindFirstChild("Bare") :: Model
			template.Archivable = false
			local maps = manager(s)
			t.expect(function()
				maps:LoadMap("Bare")
			end).toThrow("cannot be cloned")
		end)
	end)

	t.describe("template stash", function()
		t.it("moves the template Baseplate and SpawnLocation out of the world on the first load only", function()
			local maps = manager(s, true)
			maps:LoadMap("Arena")
			local stash = s.Stash:FindFirstChild("TemplateStash")
			assert(stash, "stash folder expected")
			t.expect(stash:FindFirstChild("Baseplate")).never.toBeNil()
			t.expect(stash:FindFirstChild("SpawnLocation")).never.toBeNil()
			t.expect(#s.Container:GetChildren()).toBe(0)
			-- A later load leaves anything new in the container alone.
			local newPart = Instance.new("Part")
			newPart.Name = "Baseplate"
			newPart.Parent = s.Container
			maps:LoadMap("Bare")
			t.expect(newPart.Parent).toBe(s.Container)
		end)

		t.it("never stashes when not configured (edit mode, tests)", function()
			local maps = manager(s, false)
			maps:LoadMap("Arena")
			t.expect(#s.Container:GetChildren()).toBe(2)
			t.expect(s.Stash:FindFirstChild("TemplateStash")).toBeNil()
		end)
	end)
end
