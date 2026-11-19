"""Group 364 live: exact-text edits to LobbyController/ShopModel (the tabs RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC).

Usage: python3 patch_shopmodel.py <ShopModel.before.lua> <ShopModel.lua>
Every old text must match exactly once (so a re-apply after an InkSync / Rojo overwrite is safe).
"""
import sys

EDITS = [
("""	Premium holds premium items once the catalog has some (Pricing.Premium); none exist yet, so it shows
	the designer's "?" slots. Prices are injected (Pricing) so the screen reads them from ItemCatalog the way
	the catalog provides them; the server (InventoryService) prices and validates every purchase.
]]""", """	Premium holds premium items once the catalog has some (Pricing.Premium); none exist yet (the screen's
	NORMAL CHEST slots are "soon" meanwhile). Prices are injected (Pricing) so the screen reads them from
	ItemCatalog the way the catalog provides them; the server (InventoryService) prices and validates every
	purchase.
	Tabs (Figma Group 364, 2026-10-05): RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC. The game has no SMG yet:
	the shop leaves a tab no item belongs to out of its tabs (ShopModel.offered) and the screen shows it as
	"soon"; the Ink Pistol is in MISC (the user's choice).
]]"""),
("""export type Category = string -- "Pistols" | "Automatics" | "Shotguns" | "Misc\"""",
 """export type Category = string -- "Rifles" | "SMGs" | "Shotguns" | "Snipers" | "Misc\""""),
("""ShopModel.Categories = table.freeze({ "Pistols", "Automatics", "Shotguns", "Misc" } :: { Category })
ShopModel.TabButtons = table.freeze({
	Pistols = "PistolsBtn",
	Automatics = "AutomaticsBtn",
	Shotguns = "ShotgunsBtn",
	Misc = "MiscBtn",
} :: { [Category]: string })
ShopModel.GroupSize = 3 -- slots per group on the designer screen
""", """ShopModel.Categories = table.freeze({ "Rifles", "SMGs", "Shotguns", "Snipers", "Misc" } :: { Category })
ShopModel.TabButtons = table.freeze({
	Rifles = "RiflesBtn",
	SMGs = "SmgsBtn",
	Shotguns = "ShotgunsBtn",
	Snipers = "SnipersBtn",
	Misc = "MiscBtn",
} :: { [Category]: string })
ShopModel.RowSize = 3 -- slots per row of the screen's weapon list (the designer's FOR SALE grid)
"""),
("""local FALLBACK_CATEGORY: { [string]: Category } = {
	InkPistol = "Pistols",
	InkAK = "Automatics", InkBurstRifle = "Automatics",
	InkShotgun = "Shotguns",
	InkSniper = "Misc", InkRPG = "Misc", InkGrenade = "Misc",
}""", """local FALLBACK_CATEGORY: { [string]: Category } = {
	InkAK = "Rifles", InkBurstRifle = "Rifles",
	InkShotgun = "Shotguns",
	InkSniper = "Snipers",
	InkPistol = "Misc", InkRPG = "Misc", InkGrenade = "Misc",
}"""),
("""-- Tabs that have something to show in this mode (the shop shows every tab).
function ShopModel.tabs(data: LobbyData, ctx: Context): { Category }
	local list: { Category } = {}
	for _, category in ShopModel.Categories do
		if ctx.Mode == "Shop" then
			table.insert(list, category)
		else""", """-- Whether any item of the game belongs to a category (SMGS: none yet, its tab is "soon").
function ShopModel.offered(category: Category, weapons: { [string]: any }?, sortOrder: ((itemId: string) -> number?)?): boolean
	for _, id in LoadoutRules.items(weapons, sortOrder) do
		if ShopModel.categoryOf(id, weapons) == category then
			return true
		end
	end
	return false
end

-- Tabs that have something to show in this mode (the shop: every tab some item belongs to).
function ShopModel.tabs(data: LobbyData, ctx: Context): { Category }
	local list: { Category } = {}
	for _, category in ShopModel.Categories do
		if ctx.Mode == "Shop" then
			if ShopModel.offered(category, ctx.Weapons, ctx.SortOrder) then
				table.insert(list, category)
			end
		else"""),
]


def apply(text: str, edits) -> str:
    for old, new in edits:
        count = text.count(old)
        if count != 1:
            sys.exit(f"edit anchor found {count} times: {old[:70]!r}")
        text = text.replace(old, new)
    return text


if __name__ == "__main__":
    source, target = sys.argv[1], sys.argv[2]
    open(target, "w").write(apply(open(source).read(), EDITS))
    print("wrote", target)
