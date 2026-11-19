-- path: ReplicatedStorage.Shared.Config.CrateConfig
-- D5 (server_meta#6, shared#6): the chance of every final outcome (per skin); CrateRoll draws from it, the UI shows it.
return {
	{ [==[⇥  CrateConfig.refundOf(crateId) -> number               coins for a duplicate]==], [==[⇥  CrateConfig.refundOf(crateId) -> number               coins for a duplicate
⇥  CrateConfig.finalOdds(crateId) -> { FinalOdd }         (audit 2026-11-12, D5) every final outcome's chance: one row per
⇥                                                         skin { SkinId, ItemId, Name, Tier, Percent } in roll order
⇥                                                         (tiers Common first, then the crate's skin order); Percent =
⇥                                                         tier percent / that tier's skins in the crate (0..100,
⇥                                                         unrounded; the rows sum to 100). CrateService.CrateRoll draws
⇥                                                         from exactly these rows; a duplicate pays refundOf instead.]==] },
	{ [==[export type Crate = {]==], [==[-- (audit 2026-11-12, D5) one final outcome of a crate and its chance (percent of 100)
export type FinalOdd = { SkinId: string, ItemId: string, Name: string, Tier: Tier, Percent: number }

export type Crate = {]==] },
	{ [==[function CrateConfig.refundOf(crateId: string): number
⇥local crate = byId[crateId]
⇥return if crate ~= nil then math.floor(crate.Value * CrateConfig.RefundFraction) else 0
end]==], [==[function CrateConfig.refundOf(crateId: string): number
⇥local crate = byId[crateId]
⇥return if crate ~= nil then math.floor(crate.Value * CrateConfig.RefundFraction) else 0
end

-- (audit 2026-11-12, D5 / server_meta#6 / shared#6) The chance of every final outcome of one crate (see the header):
-- one row per skin, roll order, Percent = the tier's percent / that crate's skins in the tier. Unknown crate: {}.
function CrateConfig.finalOdds(crateId: string): { FinalOdd }
⇥local out: { FinalOdd } = {}
⇥for _, entry in CrateConfig.oddsOf(crateId) do
⇥⇥local skins = CrateConfig.skinsOf(crateId, entry.Tier)
⇥⇥for _, skin in skins do
⇥⇥⇥table.insert(out, {
⇥⇥⇥⇥SkinId = skin.SkinId,
⇥⇥⇥⇥ItemId = skin.ItemId,
⇥⇥⇥⇥Name = skin.Name,
⇥⇥⇥⇥Tier = entry.Tier,
⇥⇥⇥⇥Percent = entry.Percent / #skins,
⇥⇥⇥})
⇥⇥end
⇥end
⇥return out
end]==] },
}
