--!strict
--[[
	CrateService/CrateRoll — what one crate drops (skin crates build, helper B, 2026-10-12; build/CONTRACT.md §0, §4
	"Open" step 1; PLAN.md §6.1). Pure: no instances, no yields; the caller passes the Random (CrateService uses a
	fresh server `Random.new()`, never seeded from a UserId, so a roll can't be predicted).

	  CrateRoll.roll(crateId, rng, rigTier?) -> { Tier, SkinId, Rigged }
	      (audit 2026-11-12, D5) one draw over CrateConfig.finalOdds (pickSkin: weights = each skin's Percent): the odds
	      the Shop and the crate pop-up show are this roll's own table (the same chances as the old tier-then-uniform draw).
	  CrateRoll.pickSkin(crateId, rng) -> FinalOdd?      that draw alone (nil: no odds)
	      `rigTier` (admin `craterig`, the opener's own rolls only) forces the tier: CrateRoll.rigTier picks it.
	  CrateRoll.pickTier(crateId, rng) -> Tier?          the weighted tier draw alone (nil: no odds)
	  CrateRoll.rigTier(crateId, tier) -> Tier?          the tier a rig gives in this crate: `tier` itself when the
	      crate has skins of it, else the best tier below it that the crate has (a "Mythic" rig in a crate without
	      Mythic skins gives Legendary), else nil (unknown tier: the roll is not rigged)
	  CrateRoll.tiersWithSkins(crateId?) -> { Tier }     tiers some crate (or this crate) has skins of, Common first
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)

export type Roll = { Tier: string, SkinId: string, Rigged: boolean }

local CrateRoll = {}

local function knownTier(tier: any): boolean
	return type(tier) == "string" and table.find(CrateConfig.Tiers, tier) ~= nil
end

function CrateRoll.tiersWithSkins(crateId: string?): { string }
	local out: { string } = {}
	for _, tier in CrateConfig.Tiers do
		local has = false
		for _, crate in CrateConfig.List do
			if (crateId == nil or crate.Id == crateId) and #CrateConfig.skinsOf(crate.Id, tier) > 0 then
				has = true
				break
			end
		end
		if has then
			table.insert(out, tier)
		end
	end
	return out
end

function CrateRoll.pickTier(crateId: string, rng: Random): string?
	local odds = CrateConfig.oddsOf(crateId)
	local total = 0
	for _, entry in odds do
		total += entry.Percent
	end
	if total <= 0 then
		return nil
	end
	local x = rng:NextNumber() * total
	local sum = 0
	for _, entry in odds do
		sum += entry.Percent
		if x < sum then
			return entry.Tier
		end
	end
	return odds[#odds].Tier
end

function CrateRoll.rigTier(crateId: string, tier: any): string?
	if not knownTier(tier) or not CrateConfig.IsCrate(crateId) then
		return nil
	end
	local wanted = CrateConfig.tierOrder(tier)
	local best: string? = nil
	local bestOrder = 0
	for _, candidate in CrateConfig.Tiers do
		local order = CrateConfig.tierOrder(candidate)
		if order <= wanted and order > bestOrder and #CrateConfig.skinsOf(crateId, candidate) > 0 then
			best, bestOrder = candidate, order
		end
	end
	return best
end

-- (audit 2026-11-12, D5) One weighted draw over CrateConfig.finalOdds.
function CrateRoll.pickSkin(crateId: string, rng: Random): CrateConfig.FinalOdd?
	local rows = CrateConfig.finalOdds(crateId)
	local total = 0
	for _, row in rows do
		total += row.Percent
	end
	if total <= 0 then
		return nil
	end
	local x = rng:NextNumber() * total
	local sum = 0
	for _, row in rows do
		sum += row.Percent
		if x < sum then
			return row
		end
	end
	return rows[#rows]
end

function CrateRoll.roll(crateId: string, rng: Random, rigTier: string?): Roll
	local tier: string? = nil
	local rigged = false
	if rigTier ~= nil then
		tier = CrateRoll.rigTier(crateId, rigTier)
		rigged = tier ~= nil
	end
	if tier == nil then
		-- (audit 2026-11-12, D5) an ordinary roll: the skin straight from the shown odds
		local row = CrateRoll.pickSkin(crateId, rng)
		assert(row ~= nil, "CrateRoll: unknown crate or no odds: " .. tostring(crateId))
		return { Tier = row.Tier, SkinId = row.SkinId, Rigged = false }
	end
	assert(tier ~= nil, "CrateRoll: unknown crate or no odds: " .. tostring(crateId))
	local pool = CrateConfig.skinsOf(crateId, tier :: string)
	assert(#pool > 0, "CrateRoll: " .. tostring(crateId) .. " has no " .. tostring(tier) .. " skin")
	local skin = pool[rng:NextInteger(1, #pool)]
	return { Tier = tier :: string, SkinId = skin.SkinId, Rigged = rigged }
end

return table.freeze(CrateRoll)
