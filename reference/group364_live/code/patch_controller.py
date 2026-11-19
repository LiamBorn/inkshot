"""Group 364 live: exact-text edits to LobbyController (comments, the SKINS button's path).

Usage: python3 patch_controller.py <LobbyController.before.lua> <LobbyController.lua>
"""
import sys

EDITS = [
("""	  Shop     WeaponShopScreen: tabs, Owned / For Sale / Premium, stats, exists count, net worth, coins,
	           BUY -> CONFIRM -> RequestPurchaseItem (result from the profile), EQUIP into the equipped loadout
""", """	  Shop     WeaponShopScreen (Figma Group 364 since 2026-10-05): RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC tabs
	           (SMGS "soon": no SMG yet), OWNED / FOR SALE / NORMAL CHEST ("soon" until premium items exist), stats,
	           exists count, coins, BUY -> CONFIRM -> RequestPurchaseItem (result from the profile), EQUIP into
	           the equipped loadout
"""),
("""				local button = Common.find(shopBinder.Gui, "Screen.Buttons.SkinsBtn")""",
 """				local button = Common.find(shopBinder.Gui, "Screen.Categories.SkinsBtn") -- (Group 364)"""),
("""		-- { Screen = "WeaponShopScreen", Path = "Screen.WeaponCard.Panel.EquipBtn" }""",
 """		-- { Screen = "WeaponShopScreen", Path = "Screen.StatsCard.Panel.EquipBtn" }"""),
("""	-- the lobby's settings button wears a close button's art: the loadout screen's (Group 326) or, since Group 357
	-- has a BACK button instead, the shop's identical one
""", """	-- the lobby's settings button wears a close button's art: the loadout screen's (Group 326) or the shop's (Group
	-- 317). Since Group 364 the shop has a BACK button as well, and the lobby template carries its own
	-- LobbySettingsBtn (LobbyScreen uses it as it is): these are fallbacks for older templates
"""),
]


def apply(text: str) -> str:
    for old, new in EDITS:
        count = text.count(old)
        if count != 1:
            sys.exit(f"LobbyController: edit anchor found {count} times: {old[:70]!r}")
        text = text.replace(old, new)
    return text


if __name__ == "__main__":
    open(sys.argv[2], "w").write(apply(open(sys.argv[1]).read()))
    print("wrote", sys.argv[2])
