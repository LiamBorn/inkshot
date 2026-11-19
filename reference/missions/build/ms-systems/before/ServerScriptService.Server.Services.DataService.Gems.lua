--!strict
--[[
	DataService/Gems — the gem balance's ONE write rule (Shop build, shop-systems, shared with the Missions build,
	2026-11-04; reference/shop/build/CONTRACT.md §4.7, record reference/shop/build/systems/CHANGES.md). The balance is the
	stored profile's Gems: a whole number in 0..ProfileSchema.MaxGems (= ProgressionConfig.CurrencyMax), ADDITIVE at
	schema v12 like SkinByGun (absent = 0; see ProfileSchema's header). Every server writer changes it through this
	module, INSIDE its own DataService:Update mutator, so the gems land atomically with the writer's own state (the
	store's receipt id, a claimed mission):

		DataService:Update(player, function(profile)
			Store.addReceipt(profile, purchaseId)
			local ok, why = Gems.add(profile, 500)
			...
		end)

	A writer that changes nothing else calls DataService:AddGems(player, amount) (one Update around Gems.add).

	  Gems.Max                                     ProfileSchema.MaxGems
	  Gems.get(profile) -> number                  the balance (0 when absent or unreadable)
	  Gems.check(profile, amount) -> (ok, reason?) whether add would succeed (nothing changes)
	  Gems.add(profile, amount) -> (ok, reason?)   amount > 0 grants (clamped at Max), < 0 spends (refused "NotEnough"
	                                               when the balance is short), 0 changes nothing; a non-whole or
	                                               non-finite amount is "BadAmount", a missing profile "NotLoaded". A
	                                               refusal leaves the profile untouched.
	Pure: no services, no yields.
	Owner: Shop build, shop-systems (2026-11-04).
]]

local ProfileSchema = require(script.Parent.ProfileSchema)

local Gems = {}

Gems.Max = ProfileSchema.MaxGems

local function isWhole(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge and math.floor(value) == value
end

-- The balance stored on `profile` (0 when absent, negative or unreadable).
function Gems.get(profile: any): number
	if type(profile) ~= "table" then
		return 0
	end
	local value = profile.Gems
	if not isWhole(value) or value < 0 then
		return 0
	end
	return math.min(value, Gems.Max)
end

-- Whether Gems.add(profile, amount) would succeed. Returns (true) or (false, "NotLoaded" | "BadAmount" | "NotEnough").
function Gems.check(profile: any, amount: number): (boolean, string?)
	if type(profile) ~= "table" then
		return false, "NotLoaded"
	end
	if not isWhole(amount) then
		return false, "BadAmount"
	end
	if amount < 0 and Gems.get(profile) + amount < 0 then
		return false, "NotEnough"
	end
	return true, nil
end

-- Adds `amount` gems to `profile` (a negative amount spends them). Call it inside a DataService:Update mutator.
-- Grants are clamped at Gems.Max. Returns (true) or (false, reason) with the profile untouched.
function Gems.add(profile: any, amount: number): (boolean, string?)
	local ok, why = Gems.check(profile, amount)
	if not ok then
		return false, why
	end
	if amount ~= 0 then
		profile.Gems = math.clamp(Gems.get(profile) + amount, 0, Gems.Max)
	end
	return true, nil
end

return table.freeze(Gems)
