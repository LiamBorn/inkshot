# D5 (the user's decision 2026-11-12, relayed by the audit lead; client_ui_meta#6), InventoryController.InventoryMotion
# (FinalInventory's file, its session archived): CONTENTS is back on a crate's pop-up (the EXISTING 11-04 toggle and
# rows; no new design), now listing the per-skin odds from CrateConfig.finalOdds (InventoryModel.finalTiers). This
# reverses the user's 11-11 removal on purpose; the switch keeps the 11-11 look one flip away.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryMotion"
HUNKS = [
    (
        """Pages.Contents = false -- the user, 11-11: CONTENTS removed from a crate's pop-up; true = the 11-04 toggle (needs Popup.List)
""",
        """-- (2026-11-12, audit D5: the user's decision via the audit lead) CONTENTS is back on a crate's pop-up with each skin's
-- odds (InventoryModel.finalTiers from CrateConfig.finalOdds): this reverses the user's 11-11 removal on purpose.
-- false = the 11-11 look again (CONTENTS removed); true = the 11-04 toggle (needs Popup.List)
Pages.Contents = true
""",
    ),
]
