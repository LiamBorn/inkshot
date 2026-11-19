--!strict
--[[
	Quality — LOD selection for FXController (pure). The GraphicsQuality setting picks a tier; "Auto"
	follows the player's Roblox graphics level (UserGameSettings.SavedQualityLevel, 1..10) and falls
	back to FXConfig.AutoQuality.Default when it is Automatic. Tiers scale particle counts, distances,
	per-frame budgets and which recipe lines / screen effects run. Visual only: no gameplay reads this.
	(2026-11-02, FinalSettings; reference/final_settings/build/systems) capTier / capParams: the PARTICLES setting
	(Low / Medium cap the particles; High = the graphics tier alone).
	(audit 2026-11-13, Round 5, client_gameplay#8) sharedDevice / sharedAuto: one meaning of "Auto" for the FX, the
	shots, the puppets, the paint and the diagnostics while the switch SharedAuto (this module's attribute; unset = off)
	is on: the Roblox graphics level when the player set one, else the screen size. Off: nil, each keeps its own rule.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local GuiService = game:GetService("GuiService")

export type Tier = FXConfig.Tier
export type TierParams = FXConfig.TierParams

export type AutoRules = { Default: string, LowMax: number, MediumMax: number }

local Quality = {}

local RANK: { [string]: number } = { Low = 1, Medium = 2, High = 3 }

-- Tier from the GraphicsQuality setting and the Roblox saved graphics level (nil = Automatic). (audit 2026-11-13,
-- client_gameplay#8) `device`: the screen's tier (sharedDevice), used for Automatic instead of AutoQuality.Default.
function Quality.resolve(setting: any, savedLevel: number?, rules: AutoRules?, device: Tier?): Tier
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
	if device == "Low" or device == "Medium" or device == "High" then
		return device
	end
	local default = auto.Default
	if default == "Low" or default == "Medium" or default == "High" then
		return default
	end
	return "Medium"
end

-- (audit 2026-11-13, Round 5, client_gameplay#8) A screen size (Enum.DisplaySize or its name) -> its tier: Small (phones)
-- Low, Medium (tablets) Medium, Large or unknown High.
function Quality.deviceTier(displaySize: any): Tier
	local name = if typeof(displaySize) == "EnumItem" then (displaySize :: EnumItem).Name else displaySize
	if name == "Small" then
		return "Low"
	elseif name == "Medium" then
		return "Medium"
	end
	return "High"
end

-- The screen's tier for "Auto" while the switch SharedAuto is on; nil while it is off (callers keep their own rule).
function Quality.sharedDevice(): Tier?
	if script:GetAttribute("SharedAuto") ~= true then
		return nil
	end
	local ok, size = pcall(function(): any
		return GuiService.ViewportDisplaySize
	end)
	return Quality.deviceTier(if ok then size else nil)
end

-- What "Auto" means on this device while SharedAuto is on (the Roblox level the player set, else the screen); nil off.
function Quality.sharedAuto(): Tier?
	local device = Quality.sharedDevice()
	if device == nil then
		return nil
	end
	local saved: number? = nil
	pcall(function()
		saved = Quality.levelFromSaved(UserSettings():GetService("UserGameSettings").SavedQualityLevel)
	end)
	return Quality.resolve("Auto", saved, nil, device)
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

-- (2026-11-02, FinalSettings) The lower of `tier` and the PARTICLES setting: "Low" / "Medium" cap it, "High" (or
-- anything else) leaves it alone. The ink VFX (ProjectileRenderer) use it.
function Quality.capTier(tier: string, particles: any): Tier
	if (particles == "Low" or particles == "Medium") and RANK[particles] < (RANK[tier] or 2) then
		return particles
	end
	return tier :: any
end

-- (2026-11-02) The tier's params with the FXConfig.ParticleCaps fields capped at the PARTICLES setting's tier (the
-- lower value wins). The same table when nothing is capped (High, or a tier at or below the cap).
function Quality.capParams(params: TierParams, particles: any): TierParams
	if particles ~= "Low" and particles ~= "Medium" then
		return params
	end
	local cap = Quality.params(particles) :: any
	local capped: { [string]: any }? = nil
	for _, field in ((FXConfig :: any).ParticleCaps or {}) :: { string } do
		local have = (params :: any)[field]
		local limit = cap[field]
		if type(have) == "number" and type(limit) == "number" and limit < have then
			local copy = capped or table.clone(params :: any)
			copy[field] = limit
			capped = copy
		end
	end
	return if capped ~= nil then (capped :: any) :: TierParams else params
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
