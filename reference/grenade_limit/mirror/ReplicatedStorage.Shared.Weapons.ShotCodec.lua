--!strict
--[[
	ShotCodec — the binary layout of ShotsFired: several cosmetic ShotFired payloads in one buffer
	(ServerToClient, unreliable; WeaponService queues each recipient's shots and flushes them once
	per server frame). Replaces one table message per shot (~100+ bytes with key names) by a compact
	record (40-49 bytes). Owner: Chat 25 (Documentation/PERFORMANCE.md).

	Layout (little endian):
		u8 VERSION, u8 count
		count x record:
			u16 ShooterId
			u8  weapon     1-based index into WeaponData.GetIds() (sorted ids: identical on server/client)
			u8  flags      bit0 Charge present, bit1 Variant present
			f32 x3 Origin, f32 x3 Direction     (Vector3 components ARE float32: lossless)
			u32 Seed
			f64 ServerTime
			[f64 Charge]  [u8 variant: 1-based index into VARIANTS]
	Every field round-trips exactly. A shot that cannot be encoded (ShooterId outside u16, unknown
	weapon or variant, Seed outside u32, non-finite numbers) is sent as a plain ShotFired instead
	(CanEncode false). Decode never throws: a malformed buffer yields the records before the fault.

		ShotCodec.CanEncode(shot): boolean
		ShotCodec.EncodeRecord(shot): buffer                   -- one record (encode once, copy per recipient)
		ShotCodec.Pack(records, first?, last?): buffer         -- header + records[first..last]
		ShotCodec.Chunk(records, maxBytes): { buffer }         -- packed batches no larger than maxBytes
		ShotCodec.Encode(shots): buffer                        -- convenience: Pack of EncodeRecord
		ShotCodec.Decode(data): { ShotFired }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type ShotFired = NetTypes.ShotFired

local VERSION = 1
local HEADER_BYTES = 2
local BASE_BYTES = 2 + 1 + 1 + 12 + 12 + 4 + 8 -- 40
local MAX_COUNT = 255
local FLAG_CHARGE = 1
local FLAG_VARIANT = 2
local U32 = 4294967296

-- Every Variant a ShotFired carries today (Roller flicks, Dualies hands, Charger laser telegraphs).
local VARIANTS: { string } = { "Flick", "FlickVertical", "L", "R", "ChargeBegin", "ChargeHold", "ChargeEnd" }

local WEAPON_IDS: { string } = WeaponData.GetIds()
local WEAPON_INDEX: { [string]: number } = {}
for index, id in WEAPON_IDS do
	WEAPON_INDEX[id] = index
end
local VARIANT_INDEX: { [string]: number } = {}
for index, name in VARIANTS do
	VARIANT_INDEX[name] = index
end

local ShotCodec = {}
ShotCodec.VERSION = VERSION
ShotCodec.HEADER_BYTES = HEADER_BYTES
ShotCodec.VARIANTS = table.freeze(table.clone(VARIANTS))

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function finiteVector(value: any): boolean
	return typeof(value) == "Vector3" and finite(value.X) and finite(value.Y) and finite(value.Z)
end

function ShotCodec.CanEncode(shot: any): boolean
	if type(shot) ~= "table" then
		return false
	end
	local id = shot.ShooterId
	local seed = shot.Seed
	if type(id) ~= "number" or id < 0 or id > 65535 or id % 1 ~= 0 then
		return false
	end
	if type(seed) ~= "number" or seed < 0 or seed >= U32 or seed % 1 ~= 0 then
		return false
	end
	if WEAPON_INDEX[shot.WeaponId] == nil or not finiteVector(shot.Origin) or not finiteVector(shot.Direction) then
		return false
	end
	if not finite(shot.ServerTime) then
		return false
	end
	if shot.Charge ~= nil and not finite(shot.Charge) then
		return false
	end
	if shot.Variant ~= nil and VARIANT_INDEX[shot.Variant] == nil then
		return false
	end
	return true
end

-- Bytes one encoded record takes.
function ShotCodec.RecordSize(shot: ShotFired): number
	return BASE_BYTES + (if shot.Charge ~= nil then 8 else 0) + (if shot.Variant ~= nil then 1 else 0)
end

function ShotCodec.EncodeRecord(shot: ShotFired): buffer
	if not ShotCodec.CanEncode(shot) then
		error("ShotCodec.EncodeRecord: shot cannot be encoded (check CanEncode first)", 2)
	end
	local data = buffer.create(ShotCodec.RecordSize(shot))
	local flags = (if shot.Charge ~= nil then FLAG_CHARGE else 0) + (if shot.Variant ~= nil then FLAG_VARIANT else 0)
	buffer.writeu16(data, 0, shot.ShooterId)
	buffer.writeu8(data, 2, WEAPON_INDEX[shot.WeaponId])
	buffer.writeu8(data, 3, flags)
	local origin, direction = shot.Origin, shot.Direction
	buffer.writef32(data, 4, origin.X)
	buffer.writef32(data, 8, origin.Y)
	buffer.writef32(data, 12, origin.Z)
	buffer.writef32(data, 16, direction.X)
	buffer.writef32(data, 20, direction.Y)
	buffer.writef32(data, 24, direction.Z)
	buffer.writeu32(data, 28, shot.Seed)
	buffer.writef64(data, 32, shot.ServerTime)
	local offset = BASE_BYTES
	if shot.Charge ~= nil then
		buffer.writef64(data, offset, shot.Charge)
		offset += 8
	end
	if shot.Variant ~= nil then
		buffer.writeu8(data, offset, VARIANT_INDEX[shot.Variant])
	end
	return data
end

-- Header + records[first..last] (defaults: all of them; at most 255 records).
function ShotCodec.Pack(records: { buffer }, first: number?, last: number?): buffer
	local from = first or 1
	local to = last or #records
	local count = to - from + 1
	if count < 0 or count > MAX_COUNT then
		error("ShotCodec.Pack: between 0 and 255 records per batch", 2)
	end
	local size = HEADER_BYTES
	for index = from, to do
		size += buffer.len(records[index])
	end
	local data = buffer.create(size)
	buffer.writeu8(data, 0, VERSION)
	buffer.writeu8(data, 1, count)
	local offset = HEADER_BYTES
	for index = from, to do
		local record = records[index]
		buffer.copy(data, offset, record)
		offset += buffer.len(record)
	end
	return data
end

-- Packed batches, each at most maxBytes long (and 255 records); order preserved.
function ShotCodec.Chunk(records: { buffer }, maxBytes: number): { buffer }
	local chunks: { buffer } = {}
	local first = 1
	local size = HEADER_BYTES
	for index, record in records do
		local length = buffer.len(record)
		if index > first and (size + length > maxBytes or index - first >= MAX_COUNT) then
			table.insert(chunks, ShotCodec.Pack(records, first, index - 1))
			first = index
			size = HEADER_BYTES
		end
		size += length
	end
	if first <= #records then
		table.insert(chunks, ShotCodec.Pack(records, first, #records))
	end
	return chunks
end

function ShotCodec.Encode(shots: { ShotFired }): buffer
	local records: { buffer } = {}
	for _, shot in shots do
		table.insert(records, ShotCodec.EncodeRecord(shot))
	end
	return ShotCodec.Pack(records)
end

function ShotCodec.Decode(data: any): { ShotFired }
	local shots: { ShotFired } = {}
	if typeof(data) ~= "buffer" then
		return shots
	end
	local length = buffer.len(data)
	if length < HEADER_BYTES or buffer.readu8(data, 0) ~= VERSION then
		return shots
	end
	local count = buffer.readu8(data, 1)
	local offset = HEADER_BYTES
	for _ = 1, count do
		if offset + BASE_BYTES > length then
			break
		end
		local weaponId = WEAPON_IDS[buffer.readu8(data, offset + 2)]
		local flags = buffer.readu8(data, offset + 3)
		local size = BASE_BYTES + (if bit32.band(flags, FLAG_CHARGE) ~= 0 then 8 else 0) + (if bit32.band(flags, FLAG_VARIANT) ~= 0 then 1 else 0)
		if weaponId == nil or flags > 3 or offset + size > length then
			break
		end
		local shot: ShotFired = {
			ShooterId = buffer.readu16(data, offset),
			WeaponId = weaponId,
			Origin = Vector3.new(buffer.readf32(data, offset + 4), buffer.readf32(data, offset + 8), buffer.readf32(data, offset + 12)),
			Direction = Vector3.new(
				buffer.readf32(data, offset + 16),
				buffer.readf32(data, offset + 20),
				buffer.readf32(data, offset + 24)
			),
			Seed = buffer.readu32(data, offset + 28),
			ServerTime = buffer.readf64(data, offset + 32),
		}
		local cursor = offset + BASE_BYTES
		if bit32.band(flags, FLAG_CHARGE) ~= 0 then
			shot.Charge = buffer.readf64(data, cursor)
			cursor += 8
		end
		if bit32.band(flags, FLAG_VARIANT) ~= 0 then
			local variant = VARIANTS[buffer.readu8(data, cursor)]
			if variant == nil then
				break
			end
			shot.Variant = variant
		end
		table.insert(shots, shot)
		offset += size
	end
	return shots
end

return table.freeze(ShotCodec)
