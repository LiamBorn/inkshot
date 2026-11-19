--!strict
-- The Duels starter arenas (2026-10-20, matchmaking build; reference/matchmaking/build/maps). Each builder
-- (DevTools/MapBuilders/Starter1v1 .. Starter4v4 on the StarterArena kit) makes an arena that validates strict with no
-- errors, no warnings and every walkable spot reachable from a pad, and keeps the kit: Duel-only metadata, the
-- baseplate floor under its grid, a NoPaint boundary with no walkable top, WedgePart ramps within 24 degrees with
-- safety edges, one pad per team on its deck facing the other, the kill plane at the sea-death height, mirrored bot
-- nodes, no base forcefields; the arenas grow with the team size. The installed ServerStorage.Maps copies match their
-- builders, MapService's manager lists them as Duel-only maps, and a Duel StartMatch on each is accepted by the real
-- MatchMachine (MatchFakes environment, the real DuelMode) and plays n v n, while another mode is refused. The UI
-- names them (Catalog) and the private room's STAGE button skips them outside Duel (Room.nextMap).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)

local MapBuilders = script.Parent.Parent.Parent.DevTools.MapBuilders
local StarterArena = require(MapBuilders.StarterArena)
local Services = ServerScriptService.Server.Services
local MapManager = require(Services.MapService.MapManager)
local MapSupport = require(Services.RotationService.MapSupport)
local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes

local TEAM_SIZES: { [string]: number } = { Starter1v1 = 1, Starter2v2 = 2, Starter3v3 = 3, Starter4v4 = 4 }
local OTHER_MODES = { "TurfWar", "TeamDeathmatch", "CaptureTheFlag", "FreeForAll", "GunGame" }
local BOUNDARY = { EndWall = true, EndCoping = true, SideWallWest = true, SideCopingWest = true, SideWallEast = true, SideCopingEast = true }

local function builder(mapId: string): any
	return require(MapBuilders:FindFirstChild(mapId) :: ModuleScript)
end

local function mapsFolder(): Instance?
	return ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
end

local function topAngle(part: BasePart): number
	for _, face in MapGeometry.getFaces(MapGeometry.fromPart(part)) do
		if face.Name == "Top" then
			return MapGeometry.slopeAngle(face.Normal)
		end
	end
	error("no top face on " .. part.Name)
end

-- Every BasePart of a map as "class name size position" (2 decimals), sorted: equal lists = the same arena.
local function fingerprint(model: Instance): { string }
	local list: { string } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local p, s = part.Position, part.Size
			table.insert(list, string.format("%s %s %.2f,%.2f,%.2f @ %.2f,%.2f,%.2f", part.ClassName, part.Name, s.X, s.Y, s.Z, p.X, p.Y, p.Z))
		end
	end
	table.sort(list)
	return list
end

-- MapService's map manager over ServerStorage.Maps (the TargetParent folder is never used: nothing is loaded).
local function manager(): (any, Folder)
	local target = Instance.new("Folder")
	return MapManager.new({ GetMapsFolder = mapsFolder, TargetParent = target, DefaultMaxPlayers = 8 }), target
end

return function(t: TestKit.Context)
	t.describe("builders", function()
		for _, mapId in StarterArena.Ids do
			t.it(mapId .. " validates strict: no errors, no warnings, every walkable spot reachable", function()
				local model = builder(mapId).Create()
				local report = MapValidator.Validate(model)
				if #report.Errors + #report.Warnings > 0 then
					t.fail(MapValidator.Format(report, 30))
				end
				t.expect(report.Ok).toBe(true)
				t.expect(report.Strict).toBe(true)
				t.expect(report.Stats.SpawnPads).toBe(2)
				t.expect(report.Stats.WalkableNodes).toBeGreaterThan(0)
				t.expect(report.Stats.ReachableNodes).toBe(report.Stats.WalkableNodes)
				model:Destroy()
			end)

			t.it(mapId .. " keeps the kit: Duel-only, baseplate floor, closed boundary, WedgePart ramps, pads, kill plane", function()
				local module = builder(mapId)
				local layout = module.Layout
				local model: Model = module.Create()

				local info, problems = MapInfo.read(model)
				t.expect(#problems).toBe(0)
				t.expect(model.Name).toBe(mapId)
				t.expect(info.DisplayName).toBe("Starter Arena " .. string.sub(mapId, #"Starter" + 1))
				t.expect(info.SupportedModes).toEqual({ "Duel" })
				t.expect(info.MaxPlayers).toBe(2 * TEAM_SIZES[mapId])
				t.expect(info.IsTestMap).toBe(false)
				t.expect(model:FindFirstChild(MapConventions.Folders.TeamForcefields)).toBeNil()

				local bounds = MapQuery.getBounds(model)
				t.expect(bounds).never.toBeNil()
				if bounds then
					t.expect(bounds.MaxX - bounds.MinX).toBeCloseTo(layout.Width, 1e-3)
					t.expect(bounds.MaxZ - bounds.MinZ).toBeCloseTo(layout.Length, 1e-3)
					t.expect((bounds.MinX + bounds.MaxX) / 2).toBeCloseTo(0, 1e-3)
					t.expect((bounds.MinZ + bounds.MaxZ) / 2).toBeCloseTo(0, 1e-3)
				end

				-- the baseplate: floor top at y = 0, ink on the top only, the grid under the ink
				local floor = model.PrimaryPart :: BasePart
				t.expect(floor.Name).toBe("Floor")
				t.expect(floor.Position.Y + floor.Size.Y / 2).toBeCloseTo(MapConventions.World.FloorY, 1e-4)
				t.expect(floor.Size.X).toBeCloseTo(layout.Width, 1e-3)
				t.expect(floor.Size.Z).toBeCloseTo(layout.Length, 1e-3)
				t.expect(floor:GetAttribute(PAINT.PaintFaces)).toBe("Top")
				local grid = floor:FindFirstChild("BaseplateGrid")
				t.expect(grid).never.toBeNil()
				if grid and grid:IsA("Texture") then
					t.expect(grid.Texture).toBe(StarterArena.Grid.Texture)
					t.expect(grid.Face).toBe(Enum.NormalId.Top)
					t.expect(grid.ZIndex).toBeLessThan(1) -- the paint renderer's InkPaint textures draw at ZIndex 1
				end

				local boundaryParts, ramps = 0, 0
				for _, child in (model:FindFirstChild("Geometry") :: Instance):GetChildren() do
					local part = child :: BasePart
					t.expect(part.Anchored).toBe(true)
					if child:IsA("Part") then
						t.expect(child.Shape).toBe(Enum.PartType.Block) -- ramps are WedgeParts, never Shape = Wedge
					end
					local base = string.match(part.Name, "^(.-)_%a+$") or part.Name
					if BOUNDARY[base] then
						-- never inked, climbed or stood on: NoPaint, and the coping's slope is a wall (> 60 degrees)
						boundaryParts += 1
						t.expect(part:HasTag(TAGS.NoPaint)).toBe(true)
						t.expect(part:HasTag(TAGS.PaintSurface)).toBe(false)
						if part:IsA("WedgePart") then
							t.expect(topAngle(part)).toBeGreaterThan(60)
							t.expect(part.Position.Y + part.Size.Y / 2).toBeCloseTo(StarterArena.Heights.Wall + StarterArena.Heights.Coping, 1e-3)
						end
					elseif part:IsA("WedgePart") then
						ramps += 1
						t.expect(part:HasTag(TAGS.PaintSurface)).toBe(true)
						t.expect(topAngle(part)).toBeLessThanOrEqual(MapConventions.Limits.MaxRampAngle)
						t.expect(part:FindFirstChild("SafetyEdges")).never.toBeNil()
					end
				end
				t.expect(boundaryParts).toBe(12)
				t.expect(ramps).toBeGreaterThanOrEqual(8) -- 2 deck ramps, the middle ramp and a side ramp per team

				-- one pad per team on its deck, facing the other
				local pad1 = MapQuery.getSpawnPad(model, 1) :: BasePart
				local pad2 = MapQuery.getSpawnPad(model, 2) :: BasePart
				local _, _, padPoint = StarterArena.deckFrame(layout.Length)
				local lift = Vector3.new(0, MapConventions.SpawnPad.Size.Y, 0)
				t.expect(MapQuery.getPadTop(pad1)).toBeCloseTo(padPoint + lift, 1e-3)
				t.expect(MapQuery.getPadTop(pad2)).toBeCloseTo(Vector3.new(-padPoint.X, padPoint.Y, -padPoint.Z) + lift, 1e-3)
				t.expect(pad1.CFrame.LookVector).toBeCloseTo(Vector3.zAxis, 1e-4)
				t.expect(pad2.CFrame.LookVector).toBeCloseTo(-Vector3.zAxis, 1e-4)
				t.expect(pad1:HasTag(TAGS.NoPaint)).toBe(true)
				t.expect((pad1.Position - pad2.Position).Magnitude).toBeGreaterThan(2 * PlayerConfig.SpawnBarrierRadius)

				local kill = MapQuery.getKillVolumes(model)
				t.expect(#kill).toBe(1)
				t.expect(kill[1].Position.Y + kill[1].Size.Y / 2).toBeCloseTo(PlayerConfig.SeaDeath.Height, 1e-4)

				-- mirrored bot hints; the ones in a spawn zone belong to that team
				local nodes = MapQuery.getBotNodes(model)
				t.expect(#nodes).toBeGreaterThanOrEqual(20)
				t.expect(#nodes % 2).toBe(0)
				local spawnZone = MapConventions.World.StudsPerMeter * 0.6 + PlayerConfig.SpawnBarrierRadius
				for _, node in nodes do
					local position = MapQuery.getMarkerPosition(node) :: Vector3
					for team, pad in { pad1, pad2 } do
						local flat = Vector3.new(position.X - pad.Position.X, 0, position.Z - pad.Position.Z)
						if flat.Magnitude < spawnZone then
							t.expect(MapQuery.getTeamId(node)).toBe(team)
						end
					end
				end
				model:Destroy()
			end)
		end

		t.it("grow with the team size: footprint, pad distance and seats", function()
			local lastArea, lastDistance, lastSeats = 0, 0, 0
			for _, mapId in StarterArena.Ids do
				local module = builder(mapId)
				local area = module.Layout.Width * module.Layout.Length
				local _, _, pad = StarterArena.deckFrame(module.Layout.Length)
				local distance = 2 * math.abs(pad.Z)
				t.expect(area).toBeGreaterThan(lastArea)
				t.expect(distance).toBeGreaterThan(lastDistance)
				t.expect(module.Metadata.MaxPlayers).toBeGreaterThan(lastSeats)
				lastArea, lastDistance, lastSeats = area, distance, module.Metadata.MaxPlayers
			end
		end)
	end)

	t.describe("installed maps (ServerStorage.Maps)", function()
		for _, mapId in StarterArena.Ids do
			t.it(mapId .. " is installed, validates and matches its builder", function()
				local folder = mapsFolder()
				local template = if folder then folder:FindFirstChild(mapId) else nil
				t.expect(template).never.toBeNil()
				if template == nil then
					return
				end
				t.expect(template:IsA("Model")).toBe(true)
				local report = MapValidator.Validate(template)
				if not report.Ok then
					t.fail(MapValidator.Format(report, 30))
				end
				local fresh = builder(mapId).Create()
				t.expect(fingerprint(template)).toEqual(fingerprint(fresh))
				for name, value in fresh:GetAttributes() do
					t.expect(template:GetAttribute(name)).toBe(value)
				end
				fresh:Destroy()
			end)
		end
	end)

	t.describe("MapService and Duel matches", function()
		t.it("MapService's manager lists the four as Duel-only maps that can host two teams", function()
			local maps, target = manager()
			local ids = maps:GetMapIds()
			for _, mapId in StarterArena.Ids do
				t.expect(ids).toContain(mapId)
				t.expect(maps:HasMap(mapId)).toBe(true)
				t.expect(maps:SupportsMode(mapId, "Duel")).toBe(true)
				for _, other in OTHER_MODES do
					t.expect(maps:SupportsMode(mapId, other)).toBe(false)
				end
				local info = maps:GetMapInfo(mapId)
				t.expect(info.DisplayName).toBe(builder(mapId).Metadata.DisplayName)
				t.expect(info.MaxPlayers).toBe(2 * TEAM_SIZES[mapId])
				t.expect(info.IsTestMap).toBe(false)
				-- the host check of the rotation and the admin commands: a pad for each of the mode's two teams
				local template = (mapsFolder() :: Instance):FindFirstChild(mapId) :: Model
				local hosts, reason = MapSupport.CanHost(MapSupport.Describe(template), DuelMode.TeamType, DuelMode.TeamCount)
				if not hosts then
					t.fail(mapId .. " cannot host a Duel: " .. tostring(reason))
				end
			end
			target:Destroy()
		end)

		for _, mapId in StarterArena.Ids do
			local size = TEAM_SIZES[mapId]
			t.it(string.format("a Duel %dv%d StartMatch on %s is accepted and plays %d v %d; another mode is refused", size, size, mapId, size, size), function()
				local maps, target = manager()
				local supported: { [string]: { string } } = { LobbyMap = { "*" } }
				for _, id in maps:GetMapIds() do
					supported[id] = maps:GetMapInfo(id).SupportedModes
				end
				target:Destroy()
				local combatants = {}
				for id = 1, 2 * size do
					table.insert(combatants, MatchFakes.combatant(id, "Bot"))
				end
				local h = MatchFakes.harness({ Modes = { DuelMode }, Maps = supported, Combatants = combatants })
				t.expect(function()
					h.Machine:StartMatch({ ModeId = DummyMode.Id, MapId = mapId })
				end).toThrow("does not support mode")
				local matchId = h.Machine:StartMatch({ ModeId = "Duel", MapId = mapId, TeamSize = size })
				t.expect(type(matchId)).toBe("string")
				t.expect(h:RunUntil(function(): boolean
					return h:Phase() == "Playing"
				end, 40, 0.1)).toBe(true)
				local loads: { string } = {}
				for _, args in h.Fake:CallsNamed("LoadMap") do
					table.insert(loads, args[1])
				end
				t.expect(loads[#loads]).toBe(mapId)
				local teams = { 0, 0 }
				for _, combatant in h.Fake.Combatants do
					if combatant.TeamId == 1 or combatant.TeamId == 2 then
						teams[combatant.TeamId] += 1
					end
				end
				t.expect(teams).toEqual({ size, size })
				t.expect(#h.Started).toBe(1)
				t.expect(h.Started[1].Settings.MapId).toBe(mapId)
				t.expect(h.Started[1].Settings.TeamSize).toBe(size)
				for _, line in h.Log do
					t.expect(string.sub(line, 1, 5)).never.toBe("ERROR")
				end
				h.Machine:Destroy()
			end)
		end
	end)

	t.describe("UI lists", function()
		t.it("Catalog names each arena by its DisplayName", function()
			local Catalog = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Catalog) :: any
			for _, mapId in StarterArena.Ids do
				t.expect(Catalog.mapName(mapId)).toBe(builder(mapId).Metadata.DisplayName)
			end
		end)

		t.it("the private room's STAGE button offers the arenas in Duel only", function()
			local Room = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.Room) :: any
			-- outside Duel the cycle never stops on a starter arena (the server would refuse it and STAGE would jam)
			local mapId = "TidewaterPlaza"
			for _ = 1, 8 do
				mapId = Room.nextMap(mapId, "TurfWar")
				t.expect(TEAM_SIZES[mapId]).toBeNil()
			end
			t.expect(Room.nextMap("Starter2v2", "TeamDeathmatch")).toBe("TidewaterPlaza")
			-- in Duel it visits all four, then wraps back to the generic maps
			local seen: { [string]: boolean } = {}
			mapId = "TidewaterPlaza"
			for _ = 1, 6 do
				mapId = Room.nextMap(mapId, "Duel")
				seen[mapId] = true
			end
			for _, id in StarterArena.Ids do
				t.expect(seen[id]).toBe(true)
			end
			t.expect(mapId).toBe("TidewaterPlaza")
		end)
	end)
end
