--!strict
--[[
	Missions/MissionsStore — the stored profile field `Missions` (Missions build, ms-systems, 2026-11-04; ADDITIVE at schema
	v12 like Gems / SkinByGun: no version bump, no migration, so a rolled-back server simply drops it). ProfileSchema calls
	reconcile (on load) and validate (after every mutation); MissionsService is its only writer. Pure.

	Missions = {
	  Day = the UTC day the Daily slots were drawn for (Shared/Missions/MissionsDay; 0 = never drawn),
	  Daily = { at most MaxDailySlots Shared/Missions/MissionsDraw.Slot: Template, Variant { Weapon? }, Text, Target,
	            Progress (0..Target), DoneAt (unix, 0 = not done), Claimed, Coins, Gems },
	  LastDay = { the previous day's template ids } (avoided by the next draw while possible),
	  ResetDay = the UTC day RESET was last used (0 = never),
	  Special = { Daily3 = the day it was last claimed, Weekly3 = the quest week it was last claimed } (0 = never),
	  Track = { Season, Xp (season total), Claimed = { tier numbers, ascending, unique } },
	}
	A profile saved before the field has none: reconcile keeps it absent WITHOUT a repair and validate accepts it absent
	(MissionsService draws the first day on load). The owner view is Shared/Missions/MissionsView (ProfileView.Missions).

		MissionsStore.reconcile(raw) -> (Missions?, changed: boolean)   repaired, never wiped: unreadable numbers become 0
		    (Day 0 = drawn again), slots are kept only when valid after flooring / clamping (a slot whose identity, target,
		    reward or Claimed flag is unreadable is dropped: never paid twice, never guessed; MissionsService tops the day
		    up), unknown fields are dropped; a non-table becomes nil
		MissionsStore.validate(value) -> (ok, why?)    nil passes; anything else must be exactly the shape above
		MissionsStore.new(day, slots, lastDay, track?) -> Missions       a freshly drawn field
	Bounds: MaxDailySlots 12, MaxTextLength 80, MaxTiers 64, MaxNumber 2^31 (days, weeks, XP), MaxReward 1e9.
	Owner: Missions build, ms-systems (2026-11-04).
]]

local MissionsStore = {}

MissionsStore.MaxDailySlots = 12
MissionsStore.MaxTextLength = 80
MissionsStore.MaxIdLength = 64
MissionsStore.MaxTiers = 64
MissionsStore.MaxNumber = 2 ^ 31
MissionsStore.MaxReward = 1e9

local FIELDS = table.freeze({ Day = true, Daily = true, LastDay = true, ResetDay = true, Special = true, Track = true })
local SLOT_FIELDS = table.freeze({
	Template = true,
	Variant = true,
	Text = true,
	Target = true,
	Progress = true,
	DoneAt = true,
	Claimed = true,
	Coins = true,
	Gems = true,
})
local SPECIAL_FIELDS = table.freeze({ Daily3 = true, Weekly3 = true })
local TRACK_FIELDS = table.freeze({ Season = true, Xp = true, Claimed = true })

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge and value == math.floor(value)
end

local function wholeIn(value: any, low: number, high: number): boolean
	return isInteger(value) and value >= low and value <= high
end

local function isShort(value: any, limit: number): boolean
	return type(value) == "string" and #value >= 1 and #value <= limit and utf8.len(value) ~= nil
end

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #value
end

-- A readable whole number in low..high (floored, clamped), else nil.
local function floorIn(value: any, low: number, high: number): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return math.clamp(math.floor(value), low, high)
end

------------------------------------------------------------------------------------------------
-- validate
------------------------------------------------------------------------------------------------

local function validVariant(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key, entry in value do
		if key ~= "Weapon" or not isShort(entry, MissionsStore.MaxIdLength) then
			return false
		end
	end
	return true
end

function MissionsStore.validSlot(value: any): (boolean, string?)
	if type(value) ~= "table" then
		return false, "must be a table"
	end
	for key in value do
		if not SLOT_FIELDS[key] then
			return false, "has an unknown field"
		end
	end
	if not isShort(value.Template, MissionsStore.MaxIdLength) then
		return false, "needs a Template"
	end
	if not validVariant(value.Variant) then
		return false, "Variant must be { Weapon? }"
	end
	if not isShort(value.Text, MissionsStore.MaxTextLength) then
		return false, "Text must be a short string"
	end
	if not wholeIn(value.Target, 1, MissionsStore.MaxNumber) then
		return false, "Target must be a whole number >= 1"
	end
	if not wholeIn(value.Progress, 0, value.Target) then
		return false, "Progress must be a whole number in 0..Target"
	end
	if not wholeIn(value.DoneAt, 0, 2 ^ 40) then
		return false, "DoneAt must be a whole number >= 0"
	end
	if type(value.Claimed) ~= "boolean" then
		return false, "Claimed must be a boolean"
	end
	if not wholeIn(value.Coins, 0, MissionsStore.MaxReward) or not wholeIn(value.Gems, 0, MissionsStore.MaxReward) then
		return false, "Coins and Gems must be whole numbers in range"
	end
	return true, nil
end

local function validIds(list: any): boolean
	if not isArray(list) or #list > MissionsStore.MaxDailySlots then
		return false
	end
	local seen: { [string]: boolean } = {}
	for _, id in list do
		if not isShort(id, MissionsStore.MaxIdLength) or seen[id] then
			return false
		end
		seen[id] = true
	end
	return true
end

local function validTiers(list: any): boolean
	if not isArray(list) or #list > MissionsStore.MaxTiers then
		return false
	end
	local last = 0
	for _, tier in list do
		if not wholeIn(tier, 1, MissionsStore.MaxTiers) or tier <= last then
			return false -- ascending, so unique
		end
		last = tier
	end
	return true
end

function MissionsStore.validate(value: any): (boolean, string?)
	if value == nil then
		return true, nil
	end
	if type(value) ~= "table" then
		return false, "Missions must be a table"
	end
	for key in value do
		if not FIELDS[key] then
			return false, "Missions has an unknown field"
		end
	end
	if not wholeIn(value.Day, 0, MissionsStore.MaxNumber) then
		return false, "Missions.Day must be a whole number >= 0"
	end
	if not isArray(value.Daily) or #value.Daily > MissionsStore.MaxDailySlots then
		return false, string.format("Missions.Daily must be an array of at most %d", MissionsStore.MaxDailySlots)
	end
	for index, slot in value.Daily do
		local ok, why = MissionsStore.validSlot(slot)
		if not ok then
			return false, string.format("Missions.Daily[%d] %s", index, why or "is invalid")
		end
	end
	if not validIds(value.LastDay) then
		return false, "Missions.LastDay must hold unique template ids"
	end
	if not wholeIn(value.ResetDay, 0, MissionsStore.MaxNumber) then
		return false, "Missions.ResetDay must be a whole number >= 0"
	end
	local special = value.Special
	if type(special) ~= "table" then
		return false, "Missions.Special must be a table"
	end
	for key in special do
		if not SPECIAL_FIELDS[key] then
			return false, "Missions.Special has an unknown field"
		end
	end
	if not wholeIn(special.Daily3, 0, MissionsStore.MaxNumber) or not wholeIn(special.Weekly3, 0, MissionsStore.MaxNumber) then
		return false, "Missions.Special must hold whole numbers >= 0"
	end
	local track = value.Track
	if type(track) ~= "table" then
		return false, "Missions.Track must be a table"
	end
	for key in track do
		if not TRACK_FIELDS[key] then
			return false, "Missions.Track has an unknown field"
		end
	end
	if not wholeIn(track.Season, 1, MissionsStore.MaxNumber) then
		return false, "Missions.Track.Season must be a whole number >= 1"
	end
	if not wholeIn(track.Xp, 0, MissionsStore.MaxNumber) then
		return false, "Missions.Track.Xp must be a whole number >= 0"
	end
	if not validTiers(track.Claimed) then
		return false, "Missions.Track.Claimed must hold ascending tier numbers"
	end
	return true, nil
end

------------------------------------------------------------------------------------------------
-- reconcile
------------------------------------------------------------------------------------------------

local function reconcileSlot(value: any): any
	if type(value) ~= "table" then
		return nil
	end
	local variant: any = value.Variant
	if variant == nil then
		variant = {}
	elseif type(variant) == "table" then
		variant = { Weapon = variant.Weapon }
	end
	local target = value.Target
	local progress = value.Progress
	if wholeIn(target, 1, MissionsStore.MaxNumber) then
		progress = floorIn(progress, 0, target) or progress
	end
	local candidate = {
		Template = value.Template,
		Variant = variant,
		Text = value.Text,
		Target = target,
		Progress = progress,
		DoneAt = floorIn(value.DoneAt, 0, 2 ^ 40) or 0,
		Claimed = value.Claimed,
		Coins = floorIn(value.Coins, 0, MissionsStore.MaxReward) or value.Coins,
		Gems = floorIn(value.Gems, 0, MissionsStore.MaxReward) or value.Gems,
	}
	return if MissionsStore.validSlot(candidate) then candidate else nil
end

local function reconcileIds(raw: any): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, id in ipairs(raw) do
		if #out >= MissionsStore.MaxDailySlots then
			break
		end
		if isShort(id, MissionsStore.MaxIdLength) and not seen[id] then
			seen[id] = true
			table.insert(out, id)
		end
	end
	return out
end

local function reconcileTiers(raw: any): { number }
	local set: { [number]: boolean } = {}
	if type(raw) == "table" then
		for _, tier in ipairs(raw) do
			if wholeIn(tier, 1, MissionsStore.MaxTiers) then
				set[tier] = true
			end
		end
	end
	local out: { number } = {}
	for tier in set do
		table.insert(out, tier)
	end
	table.sort(out)
	return out
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function MissionsStore.reconcile(raw: any): (any, boolean)
	if raw == nil then
		return nil, false
	end
	if type(raw) ~= "table" then
		return nil, true
	end
	local daily: { any } = {}
	if type(raw.Daily) == "table" then
		for _, value in ipairs(raw.Daily) do
			if #daily >= MissionsStore.MaxDailySlots then
				break
			end
			local slot = reconcileSlot(value)
			if slot ~= nil then
				table.insert(daily, slot)
			end
		end
	end
	local special = if type(raw.Special) == "table" then raw.Special else {}
	local track = if type(raw.Track) == "table" then raw.Track else {}
	local result = {
		Day = floorIn(raw.Day, 0, MissionsStore.MaxNumber) or 0,
		Daily = daily,
		LastDay = reconcileIds(raw.LastDay),
		ResetDay = floorIn(raw.ResetDay, 0, MissionsStore.MaxNumber) or 0,
		Special = {
			Daily3 = floorIn(special.Daily3, 0, MissionsStore.MaxNumber) or 0,
			Weekly3 = floorIn(special.Weekly3, 0, MissionsStore.MaxNumber) or 0,
		},
		Track = {
			Season = floorIn(track.Season, 1, MissionsStore.MaxNumber) or 1,
			Xp = floorIn(track.Xp, 0, MissionsStore.MaxNumber) or 0,
			Claimed = reconcileTiers(track.Claimed),
		},
	}
	return result, not deepEqual(result, raw)
end

function MissionsStore.new(day: number, slots: { any }, lastDay: { string }?, track: any?): any
	return {
		Day = day,
		Daily = slots,
		LastDay = lastDay or {},
		ResetDay = 0,
		Special = { Daily3 = 0, Weekly3 = 0 },
		Track = track or { Season = 1, Xp = 0, Claimed = {} },
	}
end

return table.freeze(MissionsStore)
