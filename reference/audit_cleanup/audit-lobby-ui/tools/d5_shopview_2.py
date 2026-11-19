# D5 (the user's decision 2026-11-12, relayed by the audit lead; client_ui_meta#6), ShopController.ShopView (Shop v2's
# file, its session archived), round 2 after meta#5: the BUY WITH GEMS confirm's odds rows come from the roll's own table,
# CrateConfig.finalOdds (one row per skin), when it is there: one row per tier (roll order, Common first, as oddsOf) with
# the tier's chance = its skins' chances added up, how many skins and each one's chance; plus the duplicate refund
# (CrateConfig.refundOf, coins). Without finalOdds the rows stay oddsOf's and there is no Refund.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
HUNKS = [
    (
        """            odds = rows
        end
    end
    return {""",
        """            odds = rows
        end
    end
    -- (2026-11-12, audit D5) the roll's own table when it is there: tier rows with each skin's chance, and the refund
    local refund: number? = nil
    if offer.Kind == "Crate" and type(crates) == "table" and type(crates.finalOdds) == "function" then
        local ok, list = pcall(crates.finalOdds, offer.ItemId)
        if ok and type(list) == "table" and #list > 0 then
            local rows: { any }, byTier: { [string]: any } = {}, {}
            for _, row in ipairs(list) do
                if type(row) == "table" and type(row.Tier) == "string" and type(row.Percent) == "number" then
                    local r = byTier[row.Tier]
                    if r == nil then
                        r = { Rarity = ShopView.rarityName(row.Tier) or tostring(row.Tier), Percent = 0, Skins = 0, Each = row.Percent }
                        byTier[row.Tier] = r
                        table.insert(rows, r)
                    elseif r.Each ~= nil and math.abs(r.Each - row.Percent) > 1e-9 then
                        r.Each = nil -- the tier's skins differ: no single "each"
                    end
                    r.Percent += row.Percent
                    r.Skins += 1
                end
            end
            odds = rows
        end
        if type(crates.refundOf) == "function" then
            local okRefund, coins = pcall(crates.refundOf, offer.ItemId)
            refund = if okRefund then num(coins) else nil
        end
    end
    return {""",
    ),
    (
        """        Balance = balance,
        Odds = odds,
    }""",
        """        Balance = balance,
        Odds = odds,
        Refund = refund, -- (audit D5) coins for a duplicate skin
    }""",
    ),
]
