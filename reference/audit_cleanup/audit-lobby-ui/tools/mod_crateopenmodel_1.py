# Modular (2026-11-13, client_ui_meta#34), CrateController.CrateOpenModel: the crate pictures come from CrateConfig's Icon
# (audit-server adds it in its Modular batch, today's values) instead of a third copy. LANDS ONLY AFTER CrateConfig
# carries Icon.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenModel"
HUNKS = [
    (
        """-- The crate pictures the Inventory already uses (InventoryModel.CrateIcons, 2026-10-14 uploads).
Model.CrateIcons = table.freeze({
    KoiCrate = "rbxassetid://84947905280829",
    StreetPaint = "rbxassetid://103799298909626",
    NeonArcade = "rbxassetid://103735045190258",
    CosmicVault = "rbxassetid://78237156454492",
})""",
        """-- The crate pictures the Inventory uses: (2026-11-13, audit Modular client_ui_meta#34) each crate's Icon in CrateConfig
-- (one owner; was a copy of InventoryModel.CrateIcons)
Model.CrateIcons = (function(): { [string]: string }
    local out: { [string]: string } = {}
    for _, crate in CrateConfig.List do
        if type((crate :: any).Icon) == "string" then
            out[crate.Id] = (crate :: any).Icon
        end
    end
    return table.freeze(out)
end)()""",
    ),
]
