--!strict
-- (Chat 37) The renderer's feel at 8 v 8: the local player's predicted ink (drawn at once, reconciled with the
-- confirmed records, repainted from the grid when nobody confirms it), lite stamps for ink nobody sees, urgent
-- ink overtaking a backlog, and the latency statistics. CPU-only canvases (no EditableImages, no Instances in
-- Workspace), surfaces from the shared registration code.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer
local RendererCore = require(rendering.RendererCore)

type SplatRecord = PaintTypes.SplatRecord
type PaintSurface = PaintTypes.PaintSurface

local LIME = Color3.fromRGB(180, 238, 30)
local MAGENTA = Color3.fromRGB(226, 38, 196)

-- A 40 x 40 floor (not parented to Workspace), registered by the shared code.
local function buildScene(): (Folder, { PaintSurface })
	local folder = Instance.new("Folder")
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Size = Vector3.new(40, 2, 40)
	floor.CFrame = CFrame.new(0, -1, 0)
	floor:SetAttribute(Keys.PaintAttributes.PaintFaces, "Top")
	CollectionService:AddTag(floor, Keys.Tags.PaintSurface)
	floor.Parent = folder
	local grid = TurfGrid.new()
	grid:RegisterMap(folder)
	return folder, grid:GetSurfaces()
end

local function paletteRoot(): Folder
	local root = Instance.new("Folder")
	local owners = Instance.new("Folder")
	owners.Name = Keys.Instances.PaintOwnersFolder
	owners.Parent = root
	for id, color in { [1] = LIME, [2] = MAGENTA } do
		local value = Instance.new("Color3Value")
		value.Name = tostring(id)
		value.Value = color
		value.Parent = owners
	end
	return root
end

local function record(owner: number, position: Vector3, radius: number, seed: number): SplatRecord
	return {
		Sequence = 1,
		OwnerId = owner,
		Shape = "Round",
		Position = position,
		Radius = radius,
		Normal = Vector3.yAxis,
		Direction = nil,
		Stretch = 0,
		Length = nil,
		Seed = seed,
		ServerTime = 0,
	}
end

type Setup = {
	Core: RendererCore.RendererCore,
	Surfaces: { PaintSurface },
	Folder: Folder,
	Time: { Now: number },
	View: { Value: any },
}

local function setup(gridOwner: number?): Setup
	local folder, surfaces = buildScene()
	local clock = { Now = 0 }
	local view = { Value = nil :: any }
	local core = RendererCore.new({
		Quality = "High",
		UseImages = false,
		PaletteRoot = paletteRoot() :: Instance,
		FallbackParent = folder :: Instance,
		Clock = function(): number
			return clock.Now
		end,
		ServerClock = function(): number
			return clock.Now
		end,
		View = function(): any
			return view.Value
		end,
		Warn = function() end,
	})
	core:SetSurfaces(surfaces)
	-- the gameplay grid as the renderer reads it for rebuilds and repaints: every cell `gridOwner`
	core:SetGridSource(function(_surfaceId: number, _u: number, _v: number): number
		return gridOwner or 0
	end)
	core:SetLocalOwner(1)
	return { Core = core, Surfaces = surfaces, Folder = folder, Time = clock, View = view }
end

local function stepFrames(s: Setup, frames: number)
	for _ = 1, frames do
		s.Time.Now += 1 / 60
		s.Core:Step(1000)
	end
end

local function floorId(s: Setup): number
	return s.Surfaces[1].Id
end

local function floorUV(s: Setup, position: Vector3): (number, number)
	local rel = s.Surfaces[1].Frame:PointToObjectSpace(position)
	return rel.X, rel.Y
end

local function teardown(s: Setup)
	s.Folder:Destroy()
	s.Core:Destroy()
end

return function(t: TestKit.Context)
	t.it("draws the local player's predicted splat on the next frame, before any confirmed record", function()
		local s = setup()
		local spot = Vector3.new(-6, 0.56, 4)
		s.Core:PredictRecord(record(1, spot, 3.4, 77))
		stepFrames(s, 1)
		local u, v = floorUV(s, spot)
		local r, g, _, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(255) -- the body's first 40 % lands on the first frame
		t.expect((g :: number) > (r :: number)).toBe(true) -- lime: the local player's ink
		local latency = s.Core:GetLatency(false)
		t.expect(#latency.OwnRecent).toBe(1)
		t.expect(latency.OwnRecent[1].Predicted).toBe(true)
		t.expect(latency.OwnRecent[1].DrawnAt - latency.OwnRecent[1].Arrived <= 1 / 60 + 1e-9).toBe(true)
		t.expect(s.Core:GetStats().PredictedRecords).toBe(1)
		teardown(s)
	end)

	t.it("matches the confirmed record to its prediction (no second growth), and only the local player's ink", function()
		local s = setup()
		local spot = Vector3.new(8, 0.56, -8)
		s.Core:PredictRecord(record(1, spot, 3.4, 5))
		stepFrames(s, 10)
		-- another owner's splat at the same spot is not a confirmation
		s.Core:ApplyRecord(record(2, spot, 3.4, 6))
		t.expect(s.Core:GetStats().PredictionsMatched).toBe(0)
		local instantBefore = s.Core:GetStats().StampsInstant
		-- the server's copy: jittered radius, quantised position
		s.Core:ApplyRecord(record(1, spot + Vector3.new(0.3, 0, -0.2), 3.4 * 1.1, 9))
		t.expect(s.Core:GetStats().PredictionsMatched).toBe(1)
		stepFrames(s, 30)
		t.expect(s.Core:GetStats().StampsInstant).toBeGreaterThan(instantBefore)
		-- matched: nothing is repainted after the timeout
		s.Time.Now += PaintVisualConfig.Prediction.Timeout + 0.5
		stepFrames(s, 30)
		t.expect(s.Core:GetStats().PredictionsExpired).toBe(0)
		t.expect(s.Core:GetStats().Repaints).toBe(0)
		local latency = s.Core:GetLatency(false)
		t.expect(latency.PredictionToConfirmed.Count).toBe(1)
		teardown(s)
	end)

	t.it("repaints an unconfirmed prediction from the gameplay grid after the timeout", function()
		local s = setup(0) -- the grid holds no ink: the shot never painted on the server
		local spot = Vector3.new(0, 0.56, 0)
		s.Core:PredictRecord(record(1, spot, 3.4, 11))
		stepFrames(s, 60)
		local u, v = floorUV(s, spot)
		local _, _, _, before = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(before).toBe(255)
		s.Time.Now += PaintVisualConfig.Prediction.Timeout
		stepFrames(s, 60)
		local stats = s.Core:GetStats()
		t.expect(stats.PredictionsExpired).toBe(1)
		t.expect(stats.Repaints).toBe(1)
		local _, _, _, after = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(after).toBe(0) -- bare again, like the grid
		teardown(s)
	end)

	t.it("keeps the grid's ink where it repaints an unconfirmed prediction", function()
		local s = setup(2) -- the grid holds the other team's ink everywhere
		local spot = Vector3.new(10, 0.56, 10)
		s.Core:PredictRecord(record(1, spot, 3.4, 21))
		stepFrames(s, 30)
		s.Time.Now += PaintVisualConfig.Prediction.Timeout
		stepFrames(s, 60)
		local u, v = floorUV(s, spot)
		local r, g, _, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(255)
		t.expect((r :: number) > (g :: number)).toBe(true) -- magenta: what the gameplay grid says
		teardown(s)
	end)

	t.it("cancels a prediction that expires before it was drawn", function()
		local s = setup(0)
		s.Core:PredictRecord(record(1, Vector3.new(-12, 0.56, -12), 3.4, 31))
		-- no Step until the timeout passed: the prediction is dropped, nothing is drawn or repainted
		s.Time.Now += PaintVisualConfig.Prediction.Timeout + 0.1
		stepFrames(s, 30)
		local stats = s.Core:GetStats()
		t.expect(stats.PredictionsExpired).toBe(1)
		t.expect(stats.Repaints).toBe(0)
		local u, v = floorUV(s, Vector3.new(-12, 0, -12))
		local _, _, _, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(0)
		teardown(s)
	end)

	t.it("draws ink nobody sees lite (body only, at once, dry) and ink in view in full", function()
		local s = setup()
		-- the camera looks at -Z from z = +30: the splat behind it (z = +35) is off screen, the one ahead is in view
		s.View.Value = { Position = Vector3.new(0, 10, 30), Look = Vector3.new(0, -0.3, -1).Unit, CosLimit = math.cos(math.rad(45)) }
		s.Core:ApplyRecord(record(2, Vector3.new(0, 0.56, 10), 3.4, 41))
		stepFrames(s, 30)
		local stats = s.Core:GetStats()
		t.expect(stats.StampsLite).toBe(0)
		-- the decision is taken when the stamp is evaluated, with the camera of that frame
		s.View.Value = { Position = Vector3.new(0, 10, 30), Look = Vector3.new(0, 0, -1), CosLimit = math.cos(math.rad(45)) }
		s.Core:ApplyRecord(record(2, Vector3.new(0, 0.56, -18), 3.4, 42)) -- in view: full
		stepFrames(s, 30)
		s.View.Value = { Position = Vector3.new(0, 10, -30), Look = Vector3.new(0, 0, -1), CosLimit = math.cos(math.rad(45)) }
		s.Core:ApplyRecord(record(2, Vector3.new(0, 0.56, -10), 3.4, 43)) -- behind the camera now: lite
		stepFrames(s, 60)
		stats = s.Core:GetStats()
		t.expect(stats.StampsLite).toBe(1)
		-- the lite splat still covers its centre, already dry (0.9 x the palette colour)
		local u, v = floorUV(s, Vector3.new(0, 0, -10))
		local r, _, _, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(255)
		t.expect((r :: number) <= math.floor(226 * 0.9 * 1.04 + 1)).toBe(true)
		t.expect(stats.PendingDry <= 2).toBe(true)
		teardown(s)
	end)

	t.it("skips unchanged drips in view behind a short backlog, but never unchanged shots or drips without one", function()
		local s = setup()
		s.View.Value = { Position = Vector3.new(0, 10, 30), Look = Vector3.new(0, -0.3, -1).Unit, CosLimit = math.cos(math.rad(60)) }
		-- no backlog: an unchanged drip in view is drawn (it splashes over the ink below)
		s.Core:ApplyRecord(record(2, Vector3.new(2, 0.56, 6), 2, 60), 0)
		stepFrames(s, 30)
		t.expect(s.Core:GetStats().RecordsSkippedUnchanged).toBe(0)
		-- a backlog of more than UnchangedDripJobs jobs (records queued in one frame, intaken before any runs)
		local backlog = PaintVisualConfig.Lod.UnchangedDripJobs + 4
		for index = 1, backlog do
			s.Core:ApplyRecord(record(2, Vector3.new(-18 + index * 1.5, 0.56, -15), 2, 100 + index), 3)
		end
		s.Core:ApplyRecord(record(2, Vector3.new(8, 0.56, 0), 2, 61), 0) -- unchanged drip: skipped
		local shot = record(2, Vector3.new(-4, 0.56, 4), 2.8, 62)
		shot.Direction = Vector3.new(0, 0, -1)
		shot.Stretch = 0.4
		s.Core:ApplyRecord(shot, 0) -- unchanged shot impact in view: still drawn
		s.Core:Step(1000)
		t.expect(s.Core:GetStats().RecordsSkippedUnchanged).toBe(1)
		stepFrames(s, 60)
		local u, v = floorUV(s, Vector3.new(-4, 0, 4))
		local _, _, _, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(255)
		local du, dv = floorUV(s, Vector3.new(8, 0, 0))
		local _, _, _, bare = s.Core:ReadTexel(floorId(s), du, dv)
		t.expect(bare).toBe(0)
		teardown(s)
	end)

	t.it("reports the latency of drawn records (queue and total, own / near / far)", function()
		local s = setup()
		s.View.Value = { Position = Vector3.new(0, 10, 30), Look = Vector3.new(0, -0.3, -1).Unit, CosLimit = math.cos(math.rad(60)) }
		s.Time.Now = 10
		local confirmed = record(2, Vector3.new(4, 0.56, 4), 3.4, 51)
		confirmed.ServerTime = 9.95 -- painted on the server 50 ms ago
		s.Core:ApplyRecord(confirmed)
		stepFrames(s, 2)
		local latency = s.Core:GetLatency(true)
		t.expect(latency.All.Queue.Count).toBe(1)
		t.expect(latency.Near.Queue.Count).toBe(1)
		t.expect(latency.All.Total.Max >= 50 - 1e-6).toBe(true)
		t.expect(latency.All.Queue.Max <= 1000 / 60 + 1e-6).toBe(true)
		-- reset cleared the samples
		t.expect(s.Core:GetLatency(false).All.Queue.Count).toBe(0)
		teardown(s)
	end)
end
