# D5 (the user's decision 2026-11-12, relayed by the audit lead; client_ui_meta#6), InventoryController.InventoryModel
# (FinalInventory's file, its session archived): the crate pop-up's odds rows come from the roll's own table,
# CrateConfig.finalOdds (one row per skin), when it is there: a tier's chance = its skins' chances added up, and the
# row's skins line gives each skin's chance ("8.75% each · 1/4 owned"; one skin: "1 skin · 1 owned", the chance
# column is that skin's). Without finalOdds nothing changes (the crate's tier odds, "4 skins · 1 owned").
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryModel"
HUNKS = [
    (
        """    SkinsText: string, -- "2 skins · 1 owned"
    Fill: number, -- Chance / the crate's commonest tier (the bar's share), 0..1
}""",
        """    SkinsText: string, -- "2 skins · 1 owned" ("3% each · 1/2 owned" from CrateConfig.finalOdds, D5)
    Fill: number, -- Chance / the crate's commonest tier (the bar's share), 0..1
    Each: number?, -- (D5) each skin's chance in this tier, percent (CrateConfig.finalOdds); nil without it
    EachText: string?, -- (D5) "3%"
}""",
    ),
    (
        """function InventoryModel.finalTiers(crateId: string, owned: { [string]: boolean }?): { FinalTier }
    local out: { FinalTier } = {}
    local crate = CrateConfig.ById[crateId]
    if crate == nil then
        return out
    end
    local top = 0
    for _, tier in InventoryModel.FinalTierOrder do
        local percent = (crate.Odds :: any)[tier]
        if type(percent) == "number" and #CrateConfig.skinsOf(crateId, tier) > 0 then
            top = math.max(top, percent)
        end
    end
    for _, tier in InventoryModel.FinalTierOrder do
        local percent = (crate.Odds :: any)[tier]
        local skins = CrateConfig.skinsOf(crateId, tier)
        if type(percent) == "number" and percent > 0 and #skins > 0 then
            local have = 0
            for _, skin in skins do
                if owned ~= nil and (owned :: any)[skin.SkinId] == true then
                    have += 1
                end
            end
            local name = (InventoryModel.FinalTierColor :: any)[tier] :: string
            local pair = (InventoryModel.FinalColors :: any)[name]
            table.insert(out, {
                Tier = tier,
                Label = string.upper(tier),
                Color = pair.Face,
                Plate = pair.Plate,
                ColorName = name,
                Skins = #skins,
                Owned = have,
                Chance = percent,
                Text = InventoryModel.percentText(percent),
                SkinsText = #skins .. (if #skins == 1 then " skin" else " skins") .. InventoryModel.MinSep .. have .. " owned",
                Fill = if top > 0 then percent / top else 0,
            })
        end
    end
    return out
end""",
        """-- (2026-11-12, audit D5) the roll's own table, CrateConfig.finalOdds (one row per skin, Percent 0..100), by tier:
-- { [tier] = { Sum, Each, SkinIds } } (Each = nil when a tier's skins differ); nil while finalOdds is missing or empty
local function finalGroups(crateId: string): { [string]: any }?
    local finalOdds = (CrateConfig :: any).finalOdds
    if type(finalOdds) ~= "function" then
        return nil
    end
    local ok, rows = pcall(finalOdds, crateId)
    if not ok or type(rows) ~= "table" or #rows == 0 then
        return nil
    end
    local groups: { [string]: any } = {}
    for _, row in rows do
        if type(row) == "table" and type(row.Tier) == "string" and type(row.Percent) == "number" then
            local g = groups[row.Tier]
            if g == nil then
                g = { Sum = 0, Each = row.Percent, SkinIds = {} }
                groups[row.Tier] = g
            elseif g.Each ~= nil and math.abs(g.Each - row.Percent) > 1e-9 then
                g.Each = nil
            end
            g.Sum += row.Percent
            table.insert(g.SkinIds, row.SkinId)
        end
    end
    return groups
end

function InventoryModel.finalTiers(crateId: string, owned: { [string]: boolean }?): { FinalTier }
    local out: { FinalTier } = {}
    local crate = CrateConfig.ById[crateId]
    if crate == nil then
        return out
    end
    -- (audit D5) a tier's chance and its skins: the roll's table when it is there, else the crate's tier odds
    local groups = finalGroups(crateId)
    local function tierOf(tier: string): (number?, { any })
        if groups ~= nil then
            local g = groups[tier]
            return if g ~= nil then g.Sum else nil, if g ~= nil then g.SkinIds else {}
        end
        local ids = {}
        for _, skin in CrateConfig.skinsOf(crateId, tier) do
            table.insert(ids, skin.SkinId)
        end
        local percent = (crate.Odds :: any)[tier]
        return if type(percent) == "number" then percent else nil, ids
    end
    local top = 0
    for _, tier in InventoryModel.FinalTierOrder do
        local percent, ids = tierOf(tier)
        if percent ~= nil and #ids > 0 then
            top = math.max(top, percent)
        end
    end
    for _, tier in InventoryModel.FinalTierOrder do
        local percent, ids = tierOf(tier)
        if percent ~= nil and percent > 0 and #ids > 0 then
            local have = 0
            for _, id in ids do
                if owned ~= nil and (owned :: any)[id] == true then
                    have += 1
                end
            end
            local name = (InventoryModel.FinalTierColor :: any)[tier] :: string
            local pair = (InventoryModel.FinalColors :: any)[name]
            local each = if groups ~= nil and groups[tier] ~= nil then groups[tier].Each else nil
            -- (audit D5) "8.75% each · 1/4 owned" (fits the 11-04 row's skins label); one skin or no finalOdds: as before
            local skinsText = if each ~= nil and #ids > 1
                then InventoryModel.percentText(each) .. " each" .. InventoryModel.MinSep .. have .. "/" .. #ids .. " owned"
                else #ids .. (if #ids == 1 then " skin" else " skins") .. InventoryModel.MinSep .. have .. " owned"
            table.insert(out, {
                Tier = tier,
                Label = string.upper(tier),
                Color = pair.Face,
                Plate = pair.Plate,
                ColorName = name,
                Skins = #ids,
                Owned = have,
                Chance = percent,
                Text = InventoryModel.percentText(percent),
                SkinsText = skinsText,
                Fill = if top > 0 then percent / top else 0,
                Each = each,
                EachText = if each ~= nil then InventoryModel.percentText(each) else nil,
            })
        end
    end
    return out
end""",
    ),
]
