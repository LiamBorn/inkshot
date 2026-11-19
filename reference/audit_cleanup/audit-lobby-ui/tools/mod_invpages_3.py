# Modular (2026-11-13, client_ui_meta#34), InventoryController.InventoryScreenPages, round 3: a crate stack's card rarity
# comes from CrateConfig's Rarity (audit-server adds it, today's values) instead of a copy. LANDS ONLY AFTER CrateConfig
# carries Rarity.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
HUNKS = [
    (
        """local STACK_RARITY = { StreetPaint = "Common", NeonArcade = "Uncommon", CosmicVault = "Epic", KoiCrate = "Legendary" }""",
        """-- (2026-11-13, audit Modular client_ui_meta#34) a stack's card rarity: a crate's Rarity in CrateConfig, a consumable's
-- in ConsumableConfig (one owner each); without one, the defaults below (Common / Rare)
local STACK_RARITY = (function(): { [string]: string }
    local out: { [string]: string } = {}
    for _, crate in (require(ReplicatedStorage.Shared.Config.CrateConfig) :: any).List do
        if type(crate.Rarity) == "string" then
            out[crate.Id] = crate.Rarity
        end
    end
    for id, item in InventoryModel.consumables().Items do
        if type((item :: any).Rarity) == "string" then
            out[id] = (item :: any).Rarity
        end
    end
    return out
end)()""",
    ),
    (
        '''        local rarity = if kind == "Crate" then (STACK_RARITY[item.Id] or "Common") else "Rare"''',
        '''        local rarity = STACK_RARITY[item.Id] or (if kind == "Crate" then "Common" else "Rare") -- (audit Modular client_ui_meta#34)''',
    ),
]
