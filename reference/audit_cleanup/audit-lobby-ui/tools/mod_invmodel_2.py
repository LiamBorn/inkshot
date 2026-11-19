# Modular (2026-11-13, client_ui_meta#34), InventoryController.InventoryModel, round 2 (after D5): a crate's picture and
# card colour come from CrateConfig (Icon, Rarity: audit-server adds both in its Modular batch, with today's values)
# and a consumable's from ConsumableConfig's Rarity (audit-gameplay adds it; until then finalColor's Blue default)
# instead of copies here; FinalTierColor moves above FinalCardColor so the card colour can use it. Same values today.
# LANDS ONLY AFTER CrateConfig carries Icon + Rarity.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryModel"
HUNKS = [
    (
        """InventoryModel.CrateIcons = table.freeze({
    KoiCrate = "rbxassetid://84947905280829",
    StreetPaint = "rbxassetid://103799298909626",
    NeonArcade = "rbxassetid://103735045190258",
    CosmicVault = "rbxassetid://78237156454492",
})""",
        """-- (2026-11-13, audit Modular client_ui_meta#34) each crate's Icon in CrateConfig (one owner)
InventoryModel.CrateIcons = (function(): { [string]: string }
    local out: { [string]: string } = {}
    for _, crate in CrateConfig.List do
        if type((crate :: any).Icon) == "string" then
            out[crate.Id] = (crate :: any).Icon
        end
    end
    return table.freeze(out)
end)()""",
    ),
    (
        """-- D4: each item's colour.
InventoryModel.FinalCardColor = table.freeze({
    StreetPaint = "Grey",
    NeonArcade = "Green",
    CosmicVault = "Purple",
    KoiCrate = "Orange",
    XpBoost = "Blue",
    CoinBoost = "Blue",
    QuestReroll = "Blue",
})
-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin
-- (CrateConfig), so there is no Mythic row.
InventoryModel.FinalTierOrder = table.freeze({ "Legendary", "Epic", "Rare", "Uncommon", "Common" })
InventoryModel.FinalTierColor = table.freeze({
    Legendary = "Orange",
    Epic = "Purple",
    Rare = "Blue",
    Uncommon = "Green",
    Common = "Grey",
})""",
        """-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin
-- (CrateConfig), so there is no Mythic row.
InventoryModel.FinalTierOrder = table.freeze({ "Legendary", "Epic", "Rare", "Uncommon", "Common" })
InventoryModel.FinalTierColor = table.freeze({
    Legendary = "Orange",
    Epic = "Purple",
    Rare = "Blue",
    Uncommon = "Green",
    Common = "Grey",
})
-- D4: each item's colour; (2026-11-13, audit Modular client_ui_meta#34) its Rarity's colour (FinalTierColor): a crate's
-- Rarity in CrateConfig, a consumable's in ConsumableConfig (one owner each); without one, finalColor's defaults
InventoryModel.FinalCardColor = (function(): { [string]: string }
    local out: { [string]: string } = {}
    for _, crate in CrateConfig.List do
        local color = (InventoryModel.FinalTierColor :: any)[(crate :: any).Rarity]
        if type(color) == "string" then
            out[crate.Id] = color
        end
    end
    for id, item in InventoryModel.consumables().Items do
        local color = (InventoryModel.FinalTierColor :: any)[(item :: any).Rarity]
        if type(color) == "string" then
            out[id] = color
        end
    end
    return table.freeze(out)
end)()""",
    ),
]
