--!strict
--[[
	AimCodec — the AimSnapshots buffer layout (Types/Net.AimSnapshots): 6 bytes per entry,
	{ CombatantId u16, Yaw i16, Pitch i16 }, little endian. Yaw covers [-pi, pi] and pitch
	[-pi/2, pi/2] at 16-bit resolution (~0.0001 rad / ~0.00005 rad).

		AimCodec.Encode(entries: { AimEntry }): buffer
		AimCodec.Decode(data: buffer, maxEntries?): { AimEntry }?   -- nil for a malformed buffer
		AimCodec.WrapYaw(yaw): number, AimCodec.ClampPitch(pitch): number
	Owner: Chat 07 (relay on behalf of CharacterService, see CharacterService/AimRelay).
]]

export type AimEntry = { CombatantId: number, Yaw: number, Pitch: number }

local ENTRY_BYTES = 6
local MAX_ID = 65535
local HALF_PI = math.pi / 2
local YAW_SCALE = 32767 / math.pi
local PITCH_SCALE = 32767 / HALF_PI

local AimCodec = {}

AimCodec.EntryBytes = ENTRY_BYTES
AimCodec.MaxCombatantId = MAX_ID

function AimCodec.WrapYaw(yaw: number): number
	return (yaw + math.pi) % (2 * math.pi) - math.pi
end

function AimCodec.ClampPitch(pitch: number): number
	return math.clamp(pitch, -HALF_PI, HALF_PI)
end

local function quantise(value: number, scale: number): number
	return math.clamp(math.round(value * scale), -32767, 32767)
end

-- Entries whose CombatantId does not fit a u16 (or is not an integer) are skipped.
function AimCodec.Encode(entries: { AimEntry }): buffer
	local valid: { AimEntry } = {}
	for _, entry in entries do
		local id = entry.CombatantId
		if id >= 0 and id <= MAX_ID and id % 1 == 0 and entry.Yaw == entry.Yaw and entry.Pitch == entry.Pitch then
			table.insert(valid, entry)
		end
	end
	local data = buffer.create(#valid * ENTRY_BYTES)
	for index, entry in valid do
		local offset = (index - 1) * ENTRY_BYTES
		buffer.writeu16(data, offset, entry.CombatantId)
		buffer.writei16(data, offset + 2, quantise(AimCodec.WrapYaw(entry.Yaw), YAW_SCALE))
		buffer.writei16(data, offset + 4, quantise(AimCodec.ClampPitch(entry.Pitch), PITCH_SCALE))
	end
	return data
end

function AimCodec.Decode(data: any, maxEntries: number?): { AimEntry }?
	if typeof(data) ~= "buffer" then
		return nil
	end
	local length = buffer.len(data)
	if length % ENTRY_BYTES ~= 0 then
		return nil
	end
	local count = length // ENTRY_BYTES
	if maxEntries ~= nil and count > maxEntries then
		return nil
	end
	local entries: { AimEntry } = table.create(count)
	for index = 1, count do
		local offset = (index - 1) * ENTRY_BYTES
		table.insert(entries, {
			CombatantId = buffer.readu16(data, offset),
			Yaw = buffer.readi16(data, offset + 2) / YAW_SCALE,
			Pitch = buffer.readi16(data, offset + 4) / PITCH_SCALE,
		})
	end
	return entries
end

return table.freeze(AimCodec)
