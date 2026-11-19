--!strict
--[[
	Quality — LOD selection for FXController (pure). The GraphicsQuality setting picks a tier; "Auto"
	follows the player's Roblox graphics level (UserGameSettings.SavedQualityLevel, 1..10) and falls
	back to FXConfig.AutoQuality.Default when it is Automatic. Tiers scale particle counts, distances,
	per-frame budgets and which recipe lines / screen effects run. Visual only: no gameplay reads this.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

export type Tier = FXConfig.Tier
export type TierParams = FXConfig.TierParams

export type AutoRules = { Default: string, LowMax: number, MediumMax: number }

local Quality = {}

local RANK: { [string]: number } = { Low = 1, Medium = 2, High = 3 }

-- Tier from the GraphicsQuality setting and the Roblox saved graphics level (nil = Automatic).
function Quality.resolve(setting: any, savedLevel: number?, rules: AutoRules?): Tier
	if setting == "Low" or setting == "Medium" or setting == "High" then
		return setting
	end
	local auto = rules or (FXConfig.AutoQuality :: AutoRules)
	if type(savedLevel) == "number" and savedLevel == savedLevel and savedLevel >= 1 then
		if savedLevel <= auto.LowMax then
			return "Low"
		elseif savedLevel <= auto.MediumMax then
			return "Medium"
		end
		return "High"
	end
	local default = auto.Default
	if default == "Low" or default == "Medium" or default == "High" then
		return default
	end
	return "Medium"
end

-- Roblox SavedQualitySetting -> 1..10, or nil for Automatic / anything unexpected.
function Quality.levelFromSaved(saved: any): number?
	if typeof(saved) ~= "EnumItem" then
		return nil
	end
	local value = (saved :: EnumItem).Value
	if value >= 1 and value <= 10 then
		return value
	end
	return nil
end

function Quality.rank(tier: string): number
	return RANK[tier] or 2
end

function Quality.params(tier: string): TierParams
	local params = (FXConfig.Quality :: { [string]: TierParams })[tier]
	if params == nil then
		return (FXConfig.Quality :: { [string]: TierParams }).Medium
	end
	return params
end

-- Particle count after the tier scale: a line that emits keeps at least one particle.
function Quality.scaleCount(base: number, scale: number): number
	if type(base) ~= "number" or base ~= base or base <= 0 then
		return 0
	end
	if type(scale) ~= "number" or scale ~= scale or scale <= 0 then
		return 0
	end
	return math.max(1, math.floor(base * scale + 0.5))
end

-- Whether a recipe line (MinQuality 1..3, default 1) runs on a tier.
function Quality.lineAllowed(lineMinQuality: number?, params: TierParams): boolean
	return (lineMinQuality or 1) <= params.MinQuality
end

-- Distance culling: always true for local effects.
function Quality.inRange(distance: number, maxDistance: number, isLocal: boolean?): boolean
	if isLocal then
		return true
	end
	return distance == distance and distance <= maxDistance
end

return table.freeze(Quality)
