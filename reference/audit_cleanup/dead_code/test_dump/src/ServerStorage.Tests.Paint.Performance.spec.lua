--!strict
--[[
	Paint performance measurements on SpecArena (printed; bounds are loose sanity limits).
	Edit-mode runs go through FreshRequire (loadstring + setfenv: no native code, slower global
	access), so these numbers are pessimistic; the handoff also records playtest (Server) numbers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

type SplatSpec = PaintTypes.SplatSpec
type SplatRecord = PaintTypes.SplatRecord

export type Measurement = { Label: string, MicrosPerSplat: number, CellsPerSplat: number }

local KINDS: { { Label: string, Radius: number, Stretch: number?, Stripe: boolean?, Directed: boolean? } } = {
	{ Label = "trail drip R1.76", Radius = 1.76 },
	{ Label = "charger line R2.2 s1.2", Radius = 2.2, Stretch = 1.2, Directed = true },
	{ Label = "roller band R2.48", Radius = 2.48, Stripe = true, Directed = true },
	{ Label = "InkAK shot R3.4 s0.7", Radius = 3.4, Stretch = 0.7, Directed = true },
	{ Label = "blaster burst R6", Radius = 6 },
	{ Label = "victim burst R6.8", Radius = 6.8 },
	{ Label = "Ink Grenade R10.8", Radius = 10.8 },
	{ Label = "Tidal Slam R15", Radius = 15 },
}

local function arena(): Instance?
	local maps = ServerStorage:FindFirstChild("Maps")
	return maps and maps:FindFirstChild("SpecArena")
end

-- Measures ApplyRecord on `grid` for every kind; also usable from a playtest (see handoff).
local function measure(grid: TurfGrid.TurfGrid, count: number, seed: number): { Measurement }
	local rng = Random.new(seed)
	local results = {}
	local sequence = 0
	for _, kind in KINDS do
		local records: { SplatRecord } = table.create(count)
		for index = 1, count do
			-- open floor between the bases (both halves), impact 0.1 above the floor
			local position = Vector3.new(rng:NextNumber(-60, 60), 0.1, rng:NextNumber(-70, 70))
			local spec: SplatSpec = { Position = position, Radius = kind.Radius * rng:NextNumber(0.85, 1.15), Normal = Vector3.yAxis }
			if kind.Directed then
				local angle = rng:NextNumber(0, 2 * math.pi)
				spec.Direction = Vector3.new(math.cos(angle), -0.3, math.sin(angle))
			end
			spec.Stretch = kind.Stretch
			if kind.Stripe then
				spec.Shape = "Stripe"
			end
			sequence += 1
			records[index] = PaintCodec.QuantizeSpec(spec, 1 + index % 2, rng:NextInteger(0, 65535), sequence, 0)
		end
		local cells = 0
		local started = os.clock()
		for _, record in records do
			cells += grid:ApplyRecord(record).CellsChanged
		end
		local elapsed = os.clock() - started
		table.insert(results, { Label = kind.Label, MicrosPerSplat = elapsed / count * 1e6, CellsPerSplat = cells / count })
	end
	return results
end

return function(t: TestKit.Context)
	t.it("measures splat application, registration, snapshots and batches", function()
		local map = arena()
		if map == nil then
			t.fail("ServerStorage.Maps.SpecArena is missing")
			return
		end
		local grid = TurfGrid.new()
		local started = os.clock()
		grid:RegisterMap(map)
		local registerMs = (os.clock() - started) * 1000
		local lines = { string.format("[PaintPerf] SpecArena registration: %.1f ms (%d surfaces, %d cells)", registerMs, grid:GetSurfaceCount(), grid:GetTotalCells()) }
		local results = measure(grid, 200, 4601)
		for _, result in results do
			table.insert(lines, string.format("[PaintPerf] %-26s %8.1f us/splat  %6.1f cells changed/splat", result.Label, result.MicrosPerSplat, result.CellsPerSplat))
			t.expect(result.MicrosPerSplat).toBeLessThan(20000)
		end
		-- snapshot of a heavily painted grid
		local rng = Random.new(4602)
		for n = 1, 600 do
			grid:ApplyRecord(PaintFixtures.randomRecord(rng, grid, 2, n))
		end
		started = os.clock()
		local snapshot = PaintCodec.EncodeSnapshot(grid)
		local encodeMs = (os.clock() - started) * 1000
		local replica = TurfGrid.new()
		replica:RegisterMap(map)
		started = os.clock()
		local ok = PaintCodec.ApplySnapshot(replica, snapshot)
		local applyMs = (os.clock() - started) * 1000
		t.expect(ok).toBe(true)
		table.insert(lines, string.format("[PaintPerf] snapshot after 600 random splats: %d bytes, encode %.1f ms, apply %.1f ms", buffer.len(snapshot), encodeMs, applyMs))
		-- batch encode/decode cost
		local records = {}
		for n = 1, 256 do
			records[n] = PaintFixtures.randomRecord(rng, grid, 2, n)
		end
		started = os.clock()
		local data = PaintCodec.EncodeBatch(records, grid:GetHash())
		local encodeUs = (os.clock() - started) * 1e6 / 256
		started = os.clock()
		local decoded = PaintCodec.DecodeBatch(data, 1, 256)
		local decodeUs = (os.clock() - started) * 1e6 / 256
		t.expect(decoded).never.toBeNil()
		table.insert(lines, string.format("[PaintPerf] batch of 256 mixed records: %d bytes (%.1f B/record), encode %.1f us/record, decode %.1f us/record", buffer.len(data), (buffer.len(data) - 14) / 256, encodeUs, decodeUs))
		print(table.concat(lines, "\n"))
	end)
end
