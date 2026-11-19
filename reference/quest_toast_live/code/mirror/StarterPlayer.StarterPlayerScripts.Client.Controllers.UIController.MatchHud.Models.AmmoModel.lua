--!strict
--[[
	AmmoModel — the crosshair's ammo text and reload progress (Documentation/WAVE_H.md §4.3 / §4.4).

	"28 | 90" = rounds in the active magazine (record attribute Ammo) | rounds the ink tank can still
	reload (floor(tank ink / the weapon's InkPerRound)). Without a magazine (MagSize missing or 0: a weapon
	that fires straight from the tank) there is no ammo text. Reload progress is measured from the moment
	the client saw Reloading turn on to ReloadEndsAt (server time), so it needs no weapon table.
	Pure: no Instances.
]]

local AmmoModel = {}

AmmoModel.LOW_FRACTION = 0.25 -- a magazine at or below this share (at least 1 round) reads as low

local function finite(value: number?): boolean
	return value ~= nil and value == value and value ~= math.huge and value ~= -math.huge
end

-- Rounds the tank can still reload, or nil when unknown.
function AmmoModel.reserve(ink: number?, inkPerRound: number?): number?
	if not finite(ink) or not finite(inkPerRound) then
		return nil
	end
	local perRound = inkPerRound :: number
	if perRound <= 0 then
		return nil
	end
	return math.max(0, math.floor((ink :: number) / perRound + 1e-6))
end

-- "28 | 90", "28" (reserve unknown) or nil (no magazine).
function AmmoModel.text(ammo: number?, magSize: number?, reserve: number?): string?
	if not finite(magSize) or (magSize :: number) <= 0 or not finite(ammo) then
		return nil
	end
	local rounds = math.max(0, math.floor(ammo :: number))
	if reserve == nil then
		return tostring(rounds)
	end
	return string.format("%d | %d", rounds, math.max(0, math.floor(reserve)))
end

function AmmoModel.isLow(ammo: number?, magSize: number?): boolean
	if not finite(ammo) or not finite(magSize) or (magSize :: number) <= 0 then
		return false
	end
	local threshold = math.max(1, math.floor((magSize :: number) * AmmoModel.LOW_FRACTION))
	return (ammo :: number) <= threshold
end

-- 0..1 from `startedAt` to `endsAt` at `now` (server times), or nil when not reloading.
function AmmoModel.reloadProgress(startedAt: number?, endsAt: number?, now: number): number?
	if not finite(endsAt) then
		return nil
	end
	local finish = endsAt :: number
	local start = if finite(startedAt) then startedAt :: number else now
	local span = finish - start
	if span <= 1e-3 then
		return if now >= finish then 1 else 0
	end
	return math.clamp((now - start) / span, 0, 1)
end

return AmmoModel
