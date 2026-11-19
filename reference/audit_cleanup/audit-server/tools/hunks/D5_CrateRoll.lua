-- path: ServerScriptService.Server.Services.CrateService.CrateRoll
-- D5 (server_meta#6): an ordinary roll draws its skin straight from CrateConfig.finalOdds (the shown odds = the roll).
return {
	{ [==[⇥  CrateRoll.roll(crateId, rng, rigTier?) -> { Tier, SkinId, Rigged }
⇥      the tier by CrateConfig.oddsOf (only tiers the crate has skins of), then a uniform skin of that tier.]==], [==[⇥  CrateRoll.roll(crateId, rng, rigTier?) -> { Tier, SkinId, Rigged }
⇥      (audit 2026-11-12, D5) one draw over CrateConfig.finalOdds (pickSkin: weights = each skin's Percent): the odds
⇥      the Shop and the crate pop-up show are this roll's own table (the same chances as the old tier-then-uniform draw).
⇥  CrateRoll.pickSkin(crateId, rng) -> FinalOdd?      that draw alone (nil: no odds)]==] },
	{ [==[function CrateRoll.roll(crateId: string, rng: Random, rigTier: string?): Roll
⇥local tier: string? = nil
⇥local rigged = false
⇥if rigTier ~= nil then
⇥⇥tier = CrateRoll.rigTier(crateId, rigTier)
⇥⇥rigged = tier ~= nil
⇥end
⇥if tier == nil then
⇥⇥tier = CrateRoll.pickTier(crateId, rng)
⇥end]==], [==[-- (audit 2026-11-12, D5) One weighted draw over CrateConfig.finalOdds.
function CrateRoll.pickSkin(crateId: string, rng: Random): CrateConfig.FinalOdd?
⇥local rows = CrateConfig.finalOdds(crateId)
⇥local total = 0
⇥for _, row in rows do
⇥⇥total += row.Percent
⇥end
⇥if total <= 0 then
⇥⇥return nil
⇥end
⇥local x = rng:NextNumber() * total
⇥local sum = 0
⇥for _, row in rows do
⇥⇥sum += row.Percent
⇥⇥if x < sum then
⇥⇥⇥return row
⇥⇥end
⇥end
⇥return rows[#rows]
end

function CrateRoll.roll(crateId: string, rng: Random, rigTier: string?): Roll
⇥local tier: string? = nil
⇥local rigged = false
⇥if rigTier ~= nil then
⇥⇥tier = CrateRoll.rigTier(crateId, rigTier)
⇥⇥rigged = tier ~= nil
⇥end
⇥if tier == nil then
⇥⇥-- (audit 2026-11-12, D5) an ordinary roll: the skin straight from the shown odds
⇥⇥local row = CrateRoll.pickSkin(crateId, rng)
⇥⇥assert(row ~= nil, "CrateRoll: unknown crate or no odds: " .. tostring(crateId))
⇥⇥return { Tier = row.Tier, SkinId = row.SkinId, Rigged = false }
⇥end]==] },
}
