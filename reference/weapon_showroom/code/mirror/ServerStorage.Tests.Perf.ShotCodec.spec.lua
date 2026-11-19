--!strict
-- Chat 25: ShotsFired batching correctness — ShotCodec round trips every ShotFired field exactly
-- (random shots of every weapon, with and without Charge / Variant), refuses what it cannot encode,
-- chunks under the unreliable size limit in order, and decodes hostile buffers without throwing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type ShotFired = NetTypes.ShotFired

local function randomShot(random: Random, index: number): ShotFired
	local ids = WeaponData.GetIds()
	local direction = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	if direction.Magnitude < 1e-3 then
		direction = Vector3.xAxis
	end
	local shot: ShotFired = {
		ShooterId = random:NextInteger(1, 65535),
		WeaponId = ids[(index - 1) % #ids + 1],
		Origin = Vector3.new(random:NextNumber(-2000, 2000), random:NextNumber(-50, 400), random:NextNumber(-2000, 2000)),
		Direction = direction.Unit,
		Seed = random:NextInteger(0, 2147483646),
		ServerTime = 1727600000 + random:NextNumber(0, 100000),
	}
	if index % 3 == 0 then
		shot.Charge = random:NextNumber()
	end
	if index % 4 == 0 then
		shot.Variant = ShotCodec.VARIANTS[random:NextInteger(1, #ShotCodec.VARIANTS)]
	end
	return shot
end

local function same(a: ShotFired, b: ShotFired): boolean
	return a.ShooterId == b.ShooterId
		and a.WeaponId == b.WeaponId
		and a.Origin == b.Origin
		and a.Direction == b.Direction
		and a.Seed == b.Seed
		and a.ServerTime == b.ServerTime
		and a.Charge == b.Charge
		and a.Variant == b.Variant
end

return function(t: TestKit.Context)
	t.describe("ShotCodec", function()
		t.it("round-trips every field exactly for random shots of every weapon", function()
			local random = Random.new(2501)
			local shots: { ShotFired } = {}
			for index = 1, 200 do
				table.insert(shots, randomShot(random, index))
			end
			local records: { buffer } = {}
			for _, shot in shots do
				t.expect(ShotCodec.CanEncode(shot)).toBe(true)
				table.insert(records, ShotCodec.EncodeRecord(shot))
			end
			local decoded: { ShotFired } = {}
			for _, chunk in ShotCodec.Chunk(records, 100000) do
				for _, shot in ShotCodec.Decode(chunk) do
					table.insert(decoded, shot)
				end
			end
			t.expect(#decoded).toBe(#shots)
			local mismatches = 0
			for index, shot in shots do
				if not same(shot, decoded[index]) then
					mismatches += 1
				end
			end
			t.expect(mismatches).toBe(0)
		end)

		t.it("encodes a shot in 40-49 bytes, far below the table message it replaces", function()
			local shot: ShotFired = {
				ShooterId = 12,
				WeaponId = "InkAK",
				Origin = Vector3.new(10.5, 3.25, -40),
				Direction = Vector3.new(0, -0.2, -1).Unit,
				Seed = 123456789,
				ServerTime = 1727600000.125,
			}
			t.expect(buffer.len(ShotCodec.EncodeRecord(shot))).toBe(40)
			shot.Charge = 0.5
			shot.Variant = "ChargeHold"
			t.expect(buffer.len(ShotCodec.EncodeRecord(shot))).toBe(49)
			local tableBytes = Net.EstimatePayloadBytes(shot)
			local batchBytes = Net.EstimatePayloadBytes({ Data = ShotCodec.Encode({ shot }) })
			t.expect(batchBytes).toBeLessThan(tableBytes * 0.7)
		end)

		t.it("refuses shots it cannot encode exactly", function()
			local base: ShotFired = {
				ShooterId = 1,
				WeaponId = "InkAK",
				Origin = Vector3.zero,
				Direction = Vector3.xAxis,
				Seed = 0,
				ServerTime = 1,
			}
			local function with(key: string, value: any): any
				local copy: any = table.clone(base)
				copy[key] = value
				return copy
			end
			t.expect(ShotCodec.CanEncode(base)).toBe(true)
			t.expect(ShotCodec.CanEncode(with("ShooterId", 65536))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("ShooterId", 1.5))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("WeaponId", "NotAWeapon"))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("Variant", "Sideways"))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("Seed", 4294967296))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("ServerTime", 0 / 0))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("Charge", math.huge))).toBe(false)
			t.expect(ShotCodec.CanEncode(with("Origin", Vector3.new(0 / 0, 0, 0)))).toBe(false)
			t.expect(ShotCodec.CanEncode(nil)).toBe(false)
			t.expect(function()
				ShotCodec.EncodeRecord(with("WeaponId", "NotAWeapon"))
			end).toThrow("CanEncode")
		end)

		t.it("chunks batches under the unreliable limit, in order", function()
			local random = Random.new(77)
			local records: { buffer } = {}
			local shots: { ShotFired } = {}
			for index = 1, 60 do
				local shot = randomShot(random, index)
				table.insert(shots, shot)
				table.insert(records, ShotCodec.EncodeRecord(shot))
			end
			local limit = NetworkConfig.UnreliableMaxBytes - 32
			local chunks = ShotCodec.Chunk(records, limit)
			t.expect(#chunks).toBeGreaterThan(1)
			local cursor = 0
			for _, chunk in chunks do
				t.expect(buffer.len(chunk)).toBeLessThanOrEqual(limit)
				t.expect(Net.EstimatePayloadBytes({ Data = chunk })).toBeLessThanOrEqual(NetworkConfig.UnreliableMaxBytes)
				for _, shot in ShotCodec.Decode(chunk) do
					cursor += 1
					t.expect(same(shot, shots[cursor])).toBe(true)
				end
			end
			t.expect(cursor).toBe(60)
			t.expect(#ShotCodec.Chunk({}, limit)).toBe(0)
		end)

		t.it("decodes hostile or truncated buffers without throwing", function()
			local random = Random.new(9)
			local good = ShotCodec.Encode({ randomShot(random, 1), randomShot(random, 3), randomShot(random, 4) })
			t.expect(#ShotCodec.Decode(good)).toBe(3)
			-- truncated: only the complete records before the cut
			local cut = buffer.create(buffer.len(good) - 5)
			buffer.copy(cut, 0, good, 0, buffer.len(cut))
			t.expect(#ShotCodec.Decode(cut)).toBe(2)
			-- wrong version, lying count, unknown weapon index, garbage flags
			local wrongVersion = buffer.create(buffer.len(good))
			buffer.copy(wrongVersion, 0, good)
			buffer.writeu8(wrongVersion, 0, 99)
			t.expect(#ShotCodec.Decode(wrongVersion)).toBe(0)
			local lyingCount = buffer.create(buffer.len(good))
			buffer.copy(lyingCount, 0, good)
			buffer.writeu8(lyingCount, 1, 200)
			t.expect(#ShotCodec.Decode(lyingCount)).toBe(3)
			local badWeapon = buffer.create(buffer.len(good))
			buffer.copy(badWeapon, 0, good)
			buffer.writeu8(badWeapon, ShotCodec.HEADER_BYTES + 2, 250)
			t.expect(#ShotCodec.Decode(badWeapon)).toBe(0)
			local badFlags = buffer.create(buffer.len(good))
			buffer.copy(badFlags, 0, good)
			buffer.writeu8(badFlags, ShotCodec.HEADER_BYTES + 3, 0xF0)
			t.expect(#ShotCodec.Decode(badFlags)).toBe(0)
			local random2 = Random.new(4)
			for _ = 1, 200 do
				local noise = buffer.create(random2:NextInteger(0, 120))
				for offset = 0, buffer.len(noise) - 1 do
					buffer.writeu8(noise, offset, random2:NextInteger(0, 255))
				end
				t.expect(type(ShotCodec.Decode(noise))).toBe("table")
			end
			t.expect(#ShotCodec.Decode("not a buffer" :: any)).toBe(0)
		end)
	end)
end
