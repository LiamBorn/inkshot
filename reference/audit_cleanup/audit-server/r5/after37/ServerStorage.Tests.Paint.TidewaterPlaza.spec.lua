--!strict
--[[
	TurfGrid on Chat 16's production map (ServerStorage.Maps.TidewaterPlaza) — a second fixture:
	registration agrees with Chat 16's MapValidator statistics (same PAINT_API rules, independent
	code), the two 180-degree halves register identically, and splats stay fast on a big map.
	Skipped when the map is not built in this place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild("TidewaterPlaza")
	if map == nil then
		t.skip("Tidewater Plaza (ServerStorage.Maps.TidewaterPlaza is not built in this place)", function() end)
		return
	end
	local mapRoot = map :: Instance

	t.it("registers every paint face and agrees with Chat 16's validator counts", function()
		local grid = TurfGrid.new()
		local started = os.clock()
		local count = grid:RegisterMap(mapRoot)
		local registerMs = (os.clock() - started) * 1000
		t.expect(#grid:GetWarnings()).toBe(0)
		local dead, void = 0, 0
		for id = 1, count do
			local _, surfaceDead, surfaceVoid = grid:GetSurfaceCellCounts(id)
			dead += surfaceDead
			void += surfaceVoid
		end
		print(
			string.format(
				"[PaintTidewater] %d surfaces, %d cells (%d dead, %d void), %d scoreable, layout %08x, registered in %.1f ms",
				count,
				grid:GetTotalCells(),
				dead,
				void,
				grid:GetTotalScoreableCells(),
				grid:GetLayoutHash(),
				registerMs
			)
		)
		-- (audit 2026-11-13, round 4: shared#37) server only: the map validator is a dev tool now (ServerStorage.DevTools); before, a missing
		-- validator silently skipped this cross-check
		local devTools = game:GetService("ServerStorage"):FindFirstChild("DevTools")
		local validatorModule = devTools and devTools:FindFirstChild("MapValidator")
		if validatorModule == nil then
			return
		end
		local MapValidator = (require :: any)(validatorModule)
		local report = MapValidator.Validate(mapRoot, { CheckReachability = false })
		local stats = report.Stats
		print(
			string.format(
				"[PaintTidewater] MapValidator: %d paint faces, %d paint cells, %d turf cells, %d dead cells",
				stats.PaintFaces,
				stats.PaintCells,
				stats.TurfCells,
				stats.DeadCells
			)
		)
		t.expect(count).toBe(stats.PaintFaces)
		t.expect(grid:GetTotalCells()).toBe(stats.PaintCells)
		t.expect(grid:GetTotalScoreableCells()).toBe(stats.TurfCells)
	end)

	t.it("gives both 180-degree halves the same turf and paints fast", function()
		local grid = TurfGrid.new()
		grid:RegisterMap(mapRoot)
		-- Symmetry: the scoreable cells of faces on each side of z = 0 (by face centre) match.
		local south, north = 0, 0
		for _, surface in grid:GetSurfaces() do
			if not surface.Scoreable then
				continue
			end
			local center = surface.Frame * Vector3.new(surface.SizeU / 2, surface.SizeV / 2, 0)
			local cells, dead, void = grid:GetSurfaceCellCounts(surface.Id)
			if center.Z < -0.5 then
				south += cells - dead - void
			elseif center.Z > 0.5 then
				north += cells - dead - void
			end
		end
		t.expect(south).toBe(north)

		-- InkAK-sized shots on random scoreable faces
		local rng = Random.new(4901)
		local floors = {}
		for _, surface in grid:GetSurfaces() do
			if surface.Scoreable then
				table.insert(floors, surface)
			end
		end
		local records = {}
		for index = 1, 300 do
			local surface = floors[rng:NextInteger(1, #floors)]
			local frame = surface.Frame
			local position = frame.Position
				+ frame.RightVector * rng:NextNumber(0, surface.SizeU)
				+ frame.UpVector * rng:NextNumber(0, surface.SizeV)
				+ surface.Normal * 0.1
			records[index] = PaintCodec.QuantizeSpec({
				Position = position,
				Radius = 3.4 * rng:NextNumber(0.85, 1.15),
				Normal = surface.Normal,
				Direction = Vector3.new(rng:NextNumber(-1, 1), -0.3, rng:NextNumber(-1, 1)),
				Stretch = 0.7,
			}, 1 + index % 2, rng:NextInteger(0, 65535), index, 0)
		end
		local started = os.clock()
		for _, record in records do
			grid:ApplyRecord(record)
		end
		local micros = (os.clock() - started) / #records * 1e6
		print(string.format("[PaintTidewater] InkAK shots: %.1f us/splat over %d splats", micros, #records))
		t.expect(micros).toBeLessThan(5000)
		t.expect(grid:GetHash()).toBe(grid:ComputeHash())
	end)
end
