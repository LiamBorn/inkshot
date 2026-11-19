--!strict
-- PaintCodec: quantisation, batch and snapshot round trips, malformed input, sizes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

type SplatRecord = PaintTypes.SplatRecord

-- Exact field-by-field equality (Vector3 components compared as numbers).
local function sameRecord(a: SplatRecord, b: SplatRecord): (boolean, string?)
	for _, key in { "Sequence", "OwnerId", "Shape", "Radius", "Stretch", "Length", "Seed", "ServerTime" } do
		if (a :: any)[key] ~= (b :: any)[key] then
			return false, string.format("%s: %s ~= %s", key, tostring((a :: any)[key]), tostring((b :: any)[key]))
		end
	end
	for _, key in { "Position", "Normal", "Direction" } do
		local va, vb = (a :: any)[key], (b :: any)[key]
		if (va == nil) ~= (vb == nil) then
			return false, key .. " presence differs"
		end
		if va ~= nil and (va.X ~= vb.X or va.Y ~= vb.Y or va.Z ~= vb.Z) then
			return false, string.format("%s: %s ~= %s", key, tostring(va), tostring(vb))
		end
	end
	return true, nil
end

local function randomRecords(rng: Random, count: number, first: number): { SplatRecord }
	local records = {}
	for index = 1, count do
		local spec = {
			Position = Vector3.new(rng:NextNumber(-500, 500), rng:NextNumber(-50, 200), rng:NextNumber(-500, 500)),
			Radius = rng:NextNumber(0.05, 60),
			Shape = if rng:NextNumber() < 0.3 then "Stripe" else "Round",
			Normal = if rng:NextNumber() < 0.6 then PaintFixtures.randomUnit(rng) else nil,
			Direction = if rng:NextNumber() < 0.6 then PaintFixtures.randomUnit(rng) else nil,
			Stretch = if rng:NextNumber() < 0.5 then rng:NextNumber(0, 7.9) else nil,
			Length = if rng:NextNumber() < 0.5 then rng:NextNumber(0, 300) else nil,
		} :: any
		if rng:NextNumber() < 0.05 then
			-- far away: exercises the wide (i32) position encoding
			spec.Position = Vector3.new(rng:NextNumber(131000, 200000), 5, -rng:NextNumber(131000, 200000))
		end
		records[index] = PaintCodec.QuantizeSpec(
			spec,
			rng:NextInteger(0, 255),
			rng:NextInteger(0, 65535),
			first + index - 1,
			1727000000 + index * 0.013 + rng:NextNumber(0, 0.01)
		)
	end
	return records
end

return function(t: TestKit.Context)
	t.describe("quantisation", function()
		t.it("snaps every field to its wire step", function()
			local r = PaintCodec.QuantizeSpec({
				Position = Vector3.new(1.23456, -7.891, 100.0001),
				Radius = 3.4,
				Normal = Vector3.new(0, 2, 0),
				Direction = Vector3.new(1, 0, 1),
				Stretch = 0.7,
			}, 2, 1234.4, 9, 1700000000.123456)
			t.expect(r.Position.X * 64 % 1).toBe(0)
			t.expect(r.Position.Y * 64 % 1).toBe(0)
			t.expect(r.Position.Z * 64 % 1).toBe(0)
			t.expect(r.Position).toBeCloseTo(Vector3.new(1.23456, -7.891, 100.0001), 1 / 64)
			t.expect(r.Radius).toBe(109 / 32)
			t.expect(r.Normal).toBeCloseTo(Vector3.new(0, 1, 0), 1e-6)
			t.expect(r.Direction).toBeCloseTo(Vector3.new(90 / 127, 0, 90 / 127), 1e-6)
			t.expect(r.Stretch).toBe(22 / 32)
			t.expect(r.Seed).toBe(1234)
			t.expect(r.Sequence).toBe(9)
			t.expect(r.Shape).toBe("Round")
			t.expect(r.Length).toBeNil()
			t.expect(r.ServerTime * 1024 % 1).toBe(0)
			t.expect(math.abs(r.ServerTime - 1700000000.123456)).toBeLessThan(1 / 1024)
		end)

		t.it("drops degenerate vectors and keeps Stripe fields canonical", function()
			local r = PaintCodec.QuantizeSpec({
				Position = Vector3.zero,
				Radius = 0.001,
				Normal = Vector3.zero,
				Direction = Vector3.new(0.001, 0, 0) * 1e-6,
				Shape = "Stripe",
				Stretch = 3,
				Length = 5.01,
			}, 1, 0, 1, 0)
			t.expect(r.Normal).toBeNil()
			t.expect(r.Direction).toBeNil()
			t.expect(r.Radius).toBe(1 / 32) -- never zero
			t.expect(r.Stretch).toBe(0) -- stripes never smear
			t.expect(r.Length).toBe(160 / 32)
		end)
	end)

	t.describe("batches", function()
		t.it("round-trips random records bit for bit (with and without a hash)", function()
			local rng = Random.new(4301)
			for round = 1, 20 do
				local count = rng:NextInteger(0, 60)
				local first = rng:NextInteger(1, 100000)
				local records = randomRecords(rng, count, first)
				local hash = if round % 2 == 0 then rng:NextInteger(0, 4294967295) else nil
				local data = PaintCodec.EncodeBatch(records, hash)
				local decoded, decodedHash, err = PaintCodec.DecodeBatch(data, first, count)
				t.expect(err).toBeNil()
				t.expect(decodedHash).toBe(hash)
				local list = decoded :: { SplatRecord }
				t.expect(#list).toBe(count)
				for index = 1, count do
					local ok, why = sameRecord(records[index], list[index])
					if not ok then
						t.fail(string.format("round %d record %d: %s", round, index, why or ""))
					end
				end
			end
		end)

		t.it("rejects malformed buffers without throwing", function()
			local rng = Random.new(4302)
			local records = randomRecords(rng, 5, 1)
			local data = PaintCodec.EncodeBatch(records, 12345)
			local length = buffer.len(data)
			local function decode(b: buffer, first: number, count: number): string?
				local decoded, _, err = PaintCodec.DecodeBatch(b, first, count)
				if decoded ~= nil then
					return nil
				end
				return err
			end
			-- truncated
			local short = buffer.create(length - 1)
			buffer.copy(short, 0, data, 0, length - 1)
			t.expect(decode(short, 1, 5)).never.toBeNil()
			-- trailing bytes
			local long = buffer.create(length + 1)
			buffer.copy(long, 0, data, 0, length)
			t.expect(decode(long, 1, 5)).never.toBeNil()
			-- wrong count
			t.expect(decode(data, 1, 4)).never.toBeNil()
			t.expect(decode(data, 1, 6)).never.toBeNil()
			-- bad version / flags
			local badVersion = buffer.create(length)
			buffer.copy(badVersion, 0, data, 0, length)
			buffer.writeu8(badVersion, 0, 99)
			t.expect(decode(badVersion, 1, 5)).never.toBeNil()
			local badFlags = buffer.create(length)
			buffer.copy(badFlags, 0, data, 0, length)
			buffer.writeu8(badFlags, 14 + 1, 255)
			t.expect(decode(badFlags, 1, 5)).never.toBeNil()
			-- bad arguments
			t.expect(decode(data, 0, 5)).never.toBeNil()
			t.expect(decode(data, 1.5, 5)).never.toBeNil()
			local _, _, notBuffer = PaintCodec.DecodeBatch(("x" :: any) :: buffer, 1, 1)
			t.expect(notBuffer).never.toBeNil()
		end)

		t.it("measures bytes per batch (typical InkAK impacts)", function()
			local rng = Random.new(4303)
			local records = {}
			for index = 1, 20 do
				records[index] = PaintCodec.QuantizeSpec({
					Position = Vector3.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(-90, 90)),
					Radius = 3.4 * rng:NextNumber(0.85, 1.15),
					Normal = Vector3.yAxis,
					Direction = PaintFixtures.randomUnit(rng),
					Stretch = 0.7,
				}, 1, rng:NextInteger(0, 65535), index, 1727000000 + index * 0.05)
			end
			local data = PaintCodec.EncodeBatch(records, 42)
			local perRecord = (buffer.len(data) - 14) / 20
			print(string.format("[PaintCodec] 20 shot records + hash = %d bytes (%.1f bytes/record)", buffer.len(data), perRecord))
			t.expect(perRecord).toBe(24)
			local trail = PaintCodec.EncodeBatch({
				PaintCodec.QuantizeSpec({ Position = Vector3.new(1, 0, 1), Radius = 1.76, Normal = Vector3.yAxis }, 1, 5, 1, 0),
			}, nil)
			t.expect(buffer.len(trail) - 10).toBe(20)
		end)
	end)

	t.describe("snapshots", function()
		t.it("round-trips a painted grid into a fresh replica of the same map", function()
			local model = PaintFixtures.coverageMap()
			local server, client = TurfGrid.new(), TurfGrid.new()
			server:RegisterMap(model)
			client:RegisterMap(model)
			local rng = Random.new(4304)
			for n = 1, 150 do
				server:ApplyRecord(PaintFixtures.randomRecord(rng, server, 5, n))
			end
			local data = PaintCodec.EncodeSnapshot(server)
			local header = PaintCodec.ReadSnapshotHeader(data) :: PaintCodec.SnapshotHeader
			t.expect(header.SurfaceCount).toBe(server:GetSurfaceCount())
			t.expect(header.TotalCells).toBe(server:GetTotalCells())
			t.expect(header.GridHash).toBe(server:GetHash())
			local ok, err = PaintCodec.ApplySnapshot(client, data)
			t.expect(err).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(client:GetHash()).toBe(server:GetHash())
			t.expect(buffer.tostring(client:GetOwnersBuffer())).toBe(buffer.tostring(server:GetOwnersBuffer()))
			t.expect(client:GetCoverage()).toEqual(server:GetCoverage())
			print(string.format("[PaintCodec] snapshot of %d cells = %d bytes", server:GetTotalCells(), buffer.len(data)))
			model:Destroy()
		end)

		t.it("encodes an empty grid in a few bytes and rejects other layouts or corrupt runs", function()
			local model = PaintFixtures.coverageMap()
			local grid = TurfGrid.new()
			grid:RegisterMap(model)
			local empty = PaintCodec.EncodeSnapshot(grid)
			t.expect(buffer.len(empty)).toBeLessThanOrEqual(17 + 4)

			local other = Instance.new("Model")
			PaintFixtures.part(other, { Name = "Floor", Size = Vector3.new(12, 2, 10), CFrame = CFrame.new(0, -1, 0), PaintFaces = "Top" })
			local otherGrid = TurfGrid.new()
			otherGrid:RegisterMap(other)
			local ok, err = PaintCodec.ApplySnapshot(otherGrid, empty)
			t.expect(ok).toBe(false)
			t.expect(err).toContain("layout mismatch")

			-- corrupt: run longer than the grid
			local corrupt = buffer.create(buffer.len(empty))
			buffer.copy(corrupt, 0, empty, 0, buffer.len(empty))
			buffer.writeu8(corrupt, 17 + 1, 0x7F) -- first run length byte
			local ok2 = PaintCodec.ApplySnapshot(grid, corrupt)
			t.expect(ok2).toBe(false)
			local _, headerError = PaintCodec.ReadSnapshotHeader(buffer.create(3))
			t.expect(headerError).never.toBeNil()
			model:Destroy()
			other:Destroy()
		end)
	end)
end
