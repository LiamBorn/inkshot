--!strict
--[[
	Magazine — wave H magazine and reload accounting (Documentation/WAVE_H.md §4.4), pure. A weapon with
	a `Magazine = { Size, ReloadTime, InkPerRound }` block fires rounds from its magazine instead of ink
	from the tank; a reload draws InkPerRound x the rounds it adds from the ink tank when it COMPLETES
	(partial when the tank cannot pay for every missing round; refused when it cannot pay for one).

		Magazine.Params(definition?): Params?           -- nil for weapons without a magazine
		Magazine.Missing(params, ammo): number
		Magazine.RoundsFor(params, ammo, ink): number   -- rounds a reload completing now would add
		Magazine.InkFor(params, rounds): number
		Magazine.CanReload(params, ammo, ink): (boolean, string?)   -- "Full" | "NoInk"
		Magazine.ReloadEndsAt(params, start): number
		Magazine.AutoReloadAt(lastShotTime): number     -- an emptied magazine starts reloading here
		Magazine.Reserve(params, ink): number           -- whole rounds the tank holds (HUD "30 | 75")
	Owner: Chat 32.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type Params = { Size: number, ReloadTime: number, InkPerRound: number }

local FRAMEWORK = WeaponConfig.Framework.Magazine
-- Ink is a float (regen per frame): a tank within this of a whole round pays for it.
local INK_EPSILON = 1e-6

local Magazine = {}

Magazine.AutoReloadDelay = FRAMEWORK.AutoReloadDelay
Magazine.TimingSlack = FRAMEWORK.TimingSlack

function Magazine.Params(definition: any?): Params?
	local block = if type(definition) == "table" then definition.Magazine else nil
	if type(block) ~= "table" then
		return nil
	end
	return block :: any
end

function Magazine.Missing(params: Params, ammo: number): number
	return math.max(0, params.Size - math.max(0, ammo))
end

-- Whole rounds the tank holds at InkPerRound each.
function Magazine.Reserve(params: Params, ink: number): number
	if not (ink > 0) then
		return 0
	end
	return math.floor(ink / params.InkPerRound + INK_EPSILON)
end

function Magazine.RoundsFor(params: Params, ammo: number, ink: number): number
	return math.min(Magazine.Missing(params, ammo), Magazine.Reserve(params, ink))
end

function Magazine.InkFor(params: Params, rounds: number): number
	return params.InkPerRound * math.max(0, rounds)
end

-- Whether a reload may START: something missing and at least one round's ink in the tank.
function Magazine.CanReload(params: Params, ammo: number, ink: number): (boolean, string?)
	if Magazine.Missing(params, ammo) <= 0 then
		return false, "Full"
	end
	if Magazine.Reserve(params, ink) < 1 then
		return false, "NoInk"
	end
	return true, nil
end

function Magazine.ReloadEndsAt(params: Params, start: number): number
	return start + params.ReloadTime
end

function Magazine.AutoReloadAt(lastShotTime: number): number
	return lastShotTime + FRAMEWORK.AutoReloadDelay
end

return table.freeze(Magazine)
