--!strict
-- MapInfo (metadata attributes) and MapQuery (tagged pieces of one map).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local MapFixtures = require(script.Parent.MapFixtures)

local MAP = Keys.MapAttributes
local TAGS = Keys.Tags
local MARKER = Keys.MarkerAttributes

return function(t: TestKit.Context)
	t.describe("MapInfo", function()
		t.it("reads the GetMapInfo record from attributes", function()
			local model = MapFixtures.valid()
			local info, problems = MapInfo.read(model)
			t.expect(problems).toHaveLength(0)
			t.expect(info).toEqual({
				Id = "FixtureMap",
				DisplayName = "Fixture Map",
				SupportedModes = { "*" },
				MaxPlayers = 8,
				IsTestMap = false,
			})
			t.expect(MapInfo.supportsMode(info, "TurfWar")).toBe(true)
			model:Destroy()
		end)

		t.it("parses mode lists and rejects bad ids", function()
			t.expect((MapInfo.parseModes("TurfWar, TeamDeathmatch"))).toEqual({ "TurfWar", "TeamDeathmatch" })
			t.expect((MapInfo.parseModes(" * "))).toEqual({ "*" })
			local modes, why = MapInfo.parseModes("TurfWar,TurfWar")
			t.expect(modes).toBeNil()
			t.expect(why).toContain("twice")
			t.expect((MapInfo.parseModes("Turf War"))).toBeNil()
			t.expect((MapInfo.parseModes("TurfWar,"))).toBeNil()
		end)

		t.it("lists every missing or malformed attribute", function()
			local model = Instance.new("Model")
			model.Name = "Blank"
			model:SetAttribute(MAP.MaxPlayers, 2.5)
			local info, problems = MapInfo.read(model)
			local byAttribute: { [string]: string } = {}
			for _, problem in problems do
				byAttribute[problem.Attribute] = problem.Severity
			end
			t.expect(byAttribute[MAP.DisplayName]).toBe("Error")
			t.expect(byAttribute[MAP.SupportedModes]).toBe("Error")
			t.expect(byAttribute[MAP.MaxPlayers]).toBe("Error")
			t.expect(byAttribute[MAP.IsTestMap]).toBe("Warning")
			t.expect(info.DisplayName).toBe("Blank")
			t.expect(MapInfo.supportsMode(info, "TurfWar")).toBe(false)
			model:Destroy()
		end)

		t.it("writes metadata for builders", function()
			local model = Instance.new("Model")
			model.Name = "Written"
			MapInfo.write(model, { DisplayName = "Written Map", SupportedModes = "TurfWar", MaxPlayers = 8, IsTestMap = true })
			local info, problems = MapInfo.read(model)
			t.expect(problems).toHaveLength(0)
			t.expect(info.SupportedModes).toEqual({ "TurfWar" })
			t.expect(info.IsTestMap).toBe(true)
			model:Destroy()
		end)
	end)

	t.describe("MapQuery", function()
		t.it("groups spawn pads by team and finds pad tops", function()
			local model = MapFixtures.valid()
			local pads = MapQuery.getSpawnPads(model)
			t.expect(#pads[1]).toBe(1)
			t.expect(#pads[2]).toBe(1)
			local pad = MapQuery.getSpawnPad(model, 1)
			t.expect(pad).never.toBeNil()
			t.expect(MapQuery.getPadTop(pad :: BasePart)).toBeCloseTo(Vector3.new(0, 0.4, -48), 1e-4)
			t.expect(MapQuery.getSpawnPad(model, 3)).toBeNil()
			model:Destroy()
		end)

		t.it("reads bounds and kill volumes", function()
			local model = MapFixtures.valid()
			local bounds = MapQuery.getBounds(model)
			t.expect(bounds).never.toBeNil()
			if bounds then
				t.expect(bounds.MinX).toBeCloseTo(-32, 1e-4)
				t.expect(bounds.MaxZ).toBeCloseTo(64, 1e-4)
				t.expect(bounds.MinY).toBeCloseTo(-4, 1e-4)
				t.expect(bounds.Size).toBeCloseTo(Vector3.new(64, 64, 128), 1e-4)
			end
			local volumes = MapQuery.getKillVolumes(model)
			t.expect(#volumes).toBe(1)
			t.expect(MapQuery.isInKillVolume(volumes, Vector3.new(0, -40, 0))).toBe(true)
			t.expect(MapQuery.isInKillVolume(volumes, Vector3.new(0, 1, 0))).toBe(false)
			model:Destroy()
		end)

		t.it("validates its inputs at the boundary", function()
			t.expect(function()
				MapQuery.getTagged((nil :: any) :: Instance, TAGS.BotNode)
			end).toThrow("map must be an Instance")
			t.expect(function()
				MapInfo.read((5 :: any) :: Instance)
			end).toThrow("map must be an Instance")
			t.expect(function()
				MapQuery.isInKillVolume({}, (nil :: any) :: Vector3)
			end).toThrow("position must be a Vector3")
			t.expect(function()
				MapQuery.getPadTop((Instance.new("Folder") :: any) :: BasePart)
			end).toThrow("pad must be a BasePart")
		end)

		t.it("reads marker positions and team ids from parts and attachments", function()
			local model = MapFixtures.valid()
			local holder = MapFixtures.part(model, "Floor")
			local attachment = Instance.new("Attachment")
			attachment.Position = Vector3.new(0, 3, 0)
			attachment:SetAttribute(MARKER.TeamId, 2)
			attachment:AddTag(TAGS.BotNode)
			attachment.Parent = holder
			local nodes = MapQuery.getBotNodes(model)
			t.expect(#nodes).toBe(1)
			t.expect(MapQuery.getMarkerPosition(nodes[1])).toBeCloseTo(Vector3.new(0, 1, 0), 1e-4)
			t.expect(MapQuery.getTeamId(nodes[1])).toBe(2)
			t.expect(MapQuery.getTeamId(holder)).toBe(0)
			t.expect(#MapQuery.getGeometryParts(model)).toBe(8)
			model:Destroy()
		end)
	end)
end
