"""ls-rarity's exact-string edits (LoadoutSelect build, 2026-10-17). The same pairs go to Studio through multi_edit.

  python3 edits.py apply <Script> <in.lua> <out.lua>   apply the pairs (each old string must occur exactly once)
  python3 edits.py json <Script>                       print the multi_edit "edits" array
Scripts: ItemCatalog, EquipViewV2, LoadoutModel, GameplayHUDNew, LoadoutModelSpec.
"""
import json
import sys

EDITS = {}

# ---------------------------------------------------------------- ReplicatedStorage.Shared.Config.ItemCatalog
EDITS["ItemCatalog"] = [
    (
        "\tOwner: Chat 20 (Chat 35: wave H arsenal, prices, skin plumbing; weapon showroom stream A, 2026-10-08:\n"
        "\tpremium skins; titles build helper A, 2026-10-12: title cosmetics; skin crates build helper A, 2026-10-12: crate\n"
        "\tskins). Values are data; tune freely.\n",
        "\tITEM RARITY (LoadoutSelect build, ls-rarity, 2026-10-17; reference/loadout_select/PLAN.md §6, D5 A): every arsenal\n"
        "\tweapon and both specials name their `Rarity` (\"Common\" | \"Uncommon\" | \"Rare\" | \"Epic\" | \"Legendary\"), set from the\n"
        "\tRARITY table below: change a tier there. Shared/Config/ItemRarity reads it (an arsenal item without one gets its\n"
        "\tcoin-price tier) for the name looks of the Equip / LoadoutSelect screen, the lobby Weapons screen and the match HUD.\n"
        "\tSkins keep their own `Rarity` (Shared/Config/Rarity).\n"
        "\n"
        "\tOwner: Chat 20 (Chat 35: wave H arsenal, prices, skin plumbing; weapon showroom stream A, 2026-10-08:\n"
        "\tpremium skins; titles build helper A, 2026-10-12: title cosmetics; skin crates build helper A, 2026-10-12: crate\n"
        "\tskins; LoadoutSelect build ls-rarity, 2026-10-17: item rarity). Values are data; tune freely.\n",
    ),
    (
        "-- (wave H) The three weapon slots of a loadout.\n"
        "export type LoadoutSlot = \"Primary\" | \"Secondary\" | \"Utility\"\n",
        "-- (wave H) The three weapon slots of a loadout.\n"
        "export type LoadoutSlot = \"Primary\" | \"Secondary\" | \"Utility\"\n"
        "\n"
        "-- (LoadoutSelect) A weapon's or ability's rarity: the look of its name (Shared/Config/ItemRarity).\n"
        "export type ItemTier = \"Common\" | \"Uncommon\" | \"Rare\" | \"Epic\" | \"Legendary\"\n",
    ),
    (
        "\tArsenal: ArsenalInfo?, -- (wave H) set for the 7 loadout / shop items\n",
        "\tArsenal: ArsenalInfo?, -- (wave H) set for the 7 loadout / shop items\n"
        "\tRarity: ItemTier?, -- (LoadoutSelect) arsenal weapons and specials: the look of the name (RARITY below)\n",
    ),
    (
        "\tInkRPG = { Price = 3500, Starter = false, ShopOrder = 7 },\n"
        "}\n",
        "\tInkRPG = { Price = 3500, Starter = false, ShopOrder = 7 },\n"
        "}\n"
        "\n"
        "-- (LoadoutSelect, 2026-10-17; PLAN D5 A) The rarity of every arsenal weapon and special: the look of its name in the\n"
        "-- Equip / LoadoutSelect screen, the lobby Weapons screen and the match HUD (Shared/Config/ItemRarity). Change a tier\n"
        "-- here. An arsenal item missing here gets its coin-price tier (ItemRarity.PriceTiers).\n"
        "local RARITY: { [string]: ItemTier } = {\n"
        "\tInkAK = \"Common\",\n"
        "\tInkBurstRifle = \"Uncommon\",\n"
        "\tInkShotgun = \"Rare\",\n"
        "\tInkSniper = \"Epic\",\n"
        "\tInkPistol = \"Common\",\n"
        "\tInkGrenade = \"Common\",\n"
        "\tInkRPG = \"Legendary\",\n"
        "\tTidalSlam = \"Rare\", -- abilities (the Special, key X)\n"
        "\tInkTempest = \"Epic\",\n"
        "}\n",
    ),
    (
        "\tassert(byId[item.Id] == nil, \"ItemCatalog: duplicate id \" .. item.Id)\n"
        "\tbyId[item.Id] = item\n"
        "end\n",
        "\tassert(byId[item.Id] == nil, \"ItemCatalog: duplicate id \" .. item.Id)\n"
        "\tbyId[item.Id] = item\n"
        "end\n"
        "-- (LoadoutSelect) Each weapon's and special's Rarity (RARITY above; ItemRarity ignores a misspelt tier and the spec\n"
        "-- Data/ItemRarity names it).\n"
        "for id, tier in RARITY do\n"
        "\tlocal item = byId[id]\n"
        "\tif item ~= nil then\n"
        "\t\titem.Rarity = tier\n"
        "\telse\n"
        "\t\twarn(\"ItemCatalog: RARITY names an unknown item \" .. id)\n"
        "\tend\n"
        "end\n",
    ),
]

# ---------------------------------------------------------------- EquipController.EquipViewV2 (the Tiers block only)
EDITS["EquipViewV2"] = [
    (
        "-- Tile colour per item (PLAN D4 A: shop-price tiers on the Figma's five rarity faces). An item missing here is Common.\n"
        "EquipViewV2.Tiers = {\n"
        "\tRandom = \"Common\",\n"
        "\tInkAK = \"Common\", InkPistol = \"Common\", InkGrenade = \"Common\", -- starters\n"
        "\tInkBurstRifle = \"Uncommon\", -- 1,500\n"
        "\tInkShotgun = \"Rare\", -- 2,000\n"
        "\tInkSniper = \"Epic\", -- 3,000\n"
        "\tInkRPG = \"Legendary\", -- 3,500\n"
        "\tTidalSlam = \"Rare\", InkTempest = \"Epic\", -- abilities (free): picked for looks\n"
        "}\n",
        "-- Tile colour per item on the Figma's five rarity faces (PLAN D4 A). LoadoutSelect D5 A (2026-10-17): the tiers are\n"
        "-- Shared/Config/ItemRarity.Tiers (each weapon's and ability's ItemCatalog Rarity field) plus the Random tile; the copy\n"
        "-- below (the shop-price tiers) is used only if ItemRarity can't be required. An item missing here is Common.\n"
        "EquipViewV2.Tiers = (function(): { [string]: string }\n"
        "\tlocal tiers: { [string]: string } = {\n"
        "\t\tRandom = \"Common\",\n"
        "\t\tInkAK = \"Common\", InkPistol = \"Common\", InkGrenade = \"Common\", -- starters\n"
        "\t\tInkBurstRifle = \"Uncommon\", -- 1,500\n"
        "\t\tInkShotgun = \"Rare\", -- 2,000\n"
        "\t\tInkSniper = \"Epic\", -- 3,000\n"
        "\t\tInkRPG = \"Legendary\", -- 3,500\n"
        "\t\tTidalSlam = \"Rare\", InkTempest = \"Epic\", -- abilities (free): picked for looks\n"
        "\t}\n"
        "\tlocal ok, ItemRarity = pcall(require, ReplicatedStorage.Shared.Config:FindFirstChild(\"ItemRarity\") :: any)\n"
        "\tif ok and type(ItemRarity) == \"table\" and type((ItemRarity :: any).Tiers) == \"table\" then\n"
        "\t\ttiers = { Random = \"Common\" }\n"
        "\t\tfor id, tier in (ItemRarity :: any).Tiers do\n"
        "\t\t\ttiers[id] = tier\n"
        "\t\tend\n"
        "\tend\n"
        "\treturn tiers\n"
        "end)()\n",
    ),
]

# ---------------------------------------------------------------- LobbyController.LoadoutModel (Tiers, PriceTiers, doc line)
EDITS["LoadoutModel"] = [
    (
        "\t  LoadoutModel.Tiers                          itemId -> tile tier (a copy of EquipViewV2.Tiers; tierOf falls back\n"
        "\t                                              by price)\n",
        "\t  LoadoutModel.Tiers                          itemId -> tile tier (Shared/Config/ItemRarity.Tiers + Random, as\n"
        "\t                                              EquipViewV2.Tiers builds it; tierOf falls back by price)\n",
    ),
    (
        "-- Tile colour per item (D5 A: Equip v2's price tiers on the Figma tile art). Copied from the live\n"
        "-- StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV2.Tiers (2026-10-15, EquipViewV2 checksum\n"
        "-- 3589925455); the spec Lobby/LoadoutModel checks the two stay equal. An item missing here gets its price tier.\n"
        "LoadoutModel.Tiers = table.freeze({\n"
        "\tRandom = \"Common\",\n"
        "\tInkAK = \"Common\",\n"
        "\tInkPistol = \"Common\",\n"
        "\tInkGrenade = \"Common\", -- starters\n"
        "\tInkBurstRifle = \"Uncommon\", -- 1,500\n"
        "\tInkShotgun = \"Rare\", -- 2,000\n"
        "\tInkSniper = \"Epic\", -- 3,000\n"
        "\tInkRPG = \"Legendary\", -- 3,500\n"
        "\tTidalSlam = \"Rare\",\n"
        "\tInkTempest = \"Epic\", -- abilities (free): picked for looks\n"
        "} :: { [string]: string })\n"
        "\n"
        "-- The fallback for an item missing from Tiers: the first step whose Below exceeds its coin price, else Legendary\n"
        "-- (the price steps EquipViewV2.Tiers' comments name: free, 1,500, 2,000, 3,000, 3,500).\n"
        "LoadoutModel.PriceTiers = table.freeze({\n"
        "\ttable.freeze({ Below = 1, Tier = \"Common\" }),\n"
        "\ttable.freeze({ Below = 2000, Tier = \"Uncommon\" }),\n"
        "\ttable.freeze({ Below = 3000, Tier = \"Rare\" }),\n"
        "\ttable.freeze({ Below = 3500, Tier = \"Epic\" }),\n"
        "})\n",
        "-- (LoadoutSelect D5 A, 2026-10-17) Shared/Config/ItemRarity: every weapon's and ability's ItemCatalog Rarity field (the\n"
        "-- user sets them there); nil if it can't be required, and then the copies below keep the 2026-10-17 tiers.\n"
        "local ItemRarity: any = (function(): any\n"
        "\tlocal shared = game:GetService(\"ReplicatedStorage\"):FindFirstChild(\"Shared\")\n"
        "\tlocal config = if shared ~= nil then shared:FindFirstChild(\"Config\") else nil\n"
        "\tlocal module = if config ~= nil then config:FindFirstChild(\"ItemRarity\") else nil\n"
        "\tif module == nil or not module:IsA(\"ModuleScript\") then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal ok, value = pcall(require, module)\n"
        "\treturn if ok and type(value) == \"table\" and type(value.Tiers) == \"table\" then value else nil\n"
        "end)()\n"
        "\n"
        "-- Tile colour per item: ItemRarity.Tiers (every arsenal weapon and special) plus the Random tile, the same table\n"
        "-- EquipController.EquipViewV2.Tiers builds (the spec Lobby/LoadoutModel checks both read ItemRarity). An item missing\n"
        "-- here gets its price tier.\n"
        "LoadoutModel.Tiers = table.freeze((function(): { [string]: string }\n"
        "\tlocal tiers: { [string]: string } = { Random = \"Common\" }\n"
        "\tlocal source: { [string]: string } = if ItemRarity ~= nil\n"
        "\t\tthen ItemRarity.Tiers\n"
        "\t\telse {\n"
        "\t\t\tInkAK = \"Common\",\n"
        "\t\t\tInkPistol = \"Common\",\n"
        "\t\t\tInkGrenade = \"Common\", -- starters\n"
        "\t\t\tInkBurstRifle = \"Uncommon\", -- 1,500\n"
        "\t\t\tInkShotgun = \"Rare\", -- 2,000\n"
        "\t\t\tInkSniper = \"Epic\", -- 3,000\n"
        "\t\t\tInkRPG = \"Legendary\", -- 3,500\n"
        "\t\t\tTidalSlam = \"Rare\",\n"
        "\t\t\tInkTempest = \"Epic\", -- abilities (free): picked for looks\n"
        "\t\t}\n"
        "\tfor id, tier in source do\n"
        "\t\ttiers[id] = tier\n"
        "\tend\n"
        "\treturn tiers\n"
        "end)())\n"
        "\n"
        "-- The fallback for an item missing from Tiers: the first step whose Below exceeds its coin price, else Legendary\n"
        "-- (ItemRarity.PriceTiers: free, 1,500, 2,000, 3,000, 3,500; the copy is used only without ItemRarity).\n"
        "LoadoutModel.PriceTiers = if ItemRarity ~= nil and type(ItemRarity.PriceTiers) == \"table\"\n"
        "\tthen ItemRarity.PriceTiers\n"
        "\telse table.freeze({\n"
        "\t\ttable.freeze({ Below = 1, Tier = \"Common\" }),\n"
        "\t\ttable.freeze({ Below = 2000, Tier = \"Uncommon\" }),\n"
        "\t\ttable.freeze({ Below = 3000, Tier = \"Rare\" }),\n"
        "\t\ttable.freeze({ Below = 3500, Tier = \"Epic\" }),\n"
        "\t})\n",
    ),
]

# ---------------------------------------------------------------- MatchHud.Screens.GameplayHUDNew (tier lookup only)
EDITS["GameplayHUDNew"] = [
    (
        "\t                       name in its price tier's look (D1 / D2 / D3), a 0.15 s cross-fade on a switch\n",
        "\t                       name in its rarity's look (D1 / D2 / D3; ItemRarity), a 0.15 s cross-fade on a switch\n",
    ),
    (
        "-- (D1) the held gun's price tier (LoadoutModel.Tiers, kept equal to EquipViewV2.Tiers by the spec Lobby/LoadoutModel);\n"
        "-- this copy is used only when LoadoutModel can't be required\n"
        "GameplayHUDNew.Tiers = {\n",
        "-- (D1) the held gun's tier (LoadoutSelect D5 A, 2026-10-17: Shared/Config/ItemRarity, each item's ItemCatalog Rarity\n"
        "-- field; see tierOf); this copy is used only when neither ItemRarity nor LoadoutModel can be required\n"
        "GameplayHUDNew.Tiers = {\n",
    ),
    (
        "-- (D1 A) an item's tier: LoadoutModel.tierOf (the Loadout screen's colours), else the copy above, else Common.\n"
        "function GameplayHUDNew.tierOf(id: string?): string\n"
        "\tif id == nil or id == \"\" then\n"
        "\t\treturn \"Common\"\n"
        "\tend\n"
        "\tif LoadoutModel ~= nil and type(LoadoutModel.Tiers) == \"table\" and LoadoutModel.Tiers[id] ~= nil then\n",
        "-- (LoadoutSelect D5 A) Shared/Config/ItemRarity: every weapon's and ability's tier (its ItemCatalog Rarity field)\n"
        "local ItemRarity: any = config(\"ItemRarity\")\n"
        "\n"
        "-- (D1 A) an item's tier: ItemRarity's (the ItemCatalog Rarity field, else its price tier), else LoadoutModel's (the\n"
        "-- Loadout screen's: the same tiers + Random), else the copy above (RainCloud), else Common.\n"
        "function GameplayHUDNew.tierOf(id: string?): string\n"
        "\tif id == nil or id == \"\" then\n"
        "\t\treturn \"Common\"\n"
        "\tend\n"
        "\tif ItemRarity ~= nil and type(ItemRarity.Tiers) == \"table\" and ItemRarity.Tiers[id] ~= nil then\n"
        "\t\treturn ItemRarity.Tiers[id]\n"
        "\tend\n"
        "\tif LoadoutModel ~= nil and type(LoadoutModel.Tiers) == \"table\" and LoadoutModel.Tiers[id] ~= nil then\n",
    ),
]


# ---------------------------------------------------------------- ServerStorage.Tests.Lobby.LoadoutModel.spec
# The "copy of EquipViewV2.Tiers" pin becomes "both read ItemRarity"; the cases that pinned an item to today's tier
# now expect ItemRarity.of(item) (D5 A: the tiers are the user's to set in ItemCatalog).
EDITS["LoadoutModelSpec"] = [
    (
        "-- fake Data / Loadout / Purchase views, no instances: tile tiers (Equip v2's copy), lookups, search ranking, the\n",
        "-- fake Data / Loadout / Purchase views, no instances: tile tiers (ItemRarity's, as Equip v2's), lookups, search ranking, the\n",
    ),
    (
        "local Rarity = require(Config.Rarity)\n",
        "local Rarity = require(Config.Rarity)\n"
        "local ItemRarity = require(Config.ItemRarity) :: any -- (LoadoutSelect D5 A) every weapon's and ability's tier\n",
    ),
    (
        "\t\tt.it(\"Tiers is a copy of the live EquipViewV2.Tiers (Equip v2's price tiers)\", function()\n"
        "\t\t\tlocal ok, view = pcall(require, Controllers.EquipController.EquipViewV2)\n"
        "\t\t\tt.expect(ok).toBe(true)\n"
        "\t\t\tlocal live: { [string]: string } = {}\n"
        "\t\t\tfor id, tier in (view :: any).Tiers do\n"
        "\t\t\t\tlive[id] = tier\n"
        "\t\t\tend\n"
        "\t\t\tlocal copy: { [string]: string } = {}\n"
        "\t\t\tfor id, tier in LoadoutModel.Tiers do\n"
        "\t\t\t\tcopy[id] = tier\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(copy).toEqual(live)\n"
        "\t\tend)\n",
        "\t\tt.it(\"Tiers: LoadoutModel.Tiers and the live EquipViewV2.Tiers both read ItemRarity (+ the Random tile)\", function()\n"
        "\t\t\t-- (LoadoutSelect D5 A, 2026-10-17) every arsenal weapon and special: its ItemCatalog Rarity field, via ItemRarity\n"
        "\t\t\tlocal expected: { [string]: string } = { Random = \"Common\" }\n"
        "\t\t\tfor id, tier in ItemRarity.Tiers do\n"
        "\t\t\t\texpected[id] = tier\n"
        "\t\t\tend\n"
        "\t\t\tfor _, id in ARSENAL do\n"
        "\t\t\t\tt.expect(expected[id]).toBe(ItemRarity.of(id))\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(expected.TidalSlam).toBe(ItemRarity.of(\"TidalSlam\"))\n"
        "\t\t\tt.expect(expected.InkTempest).toBe(ItemRarity.of(\"InkTempest\"))\n"
        "\t\t\tlocal copy: { [string]: string } = {}\n"
        "\t\t\tfor id, tier in LoadoutModel.Tiers do\n"
        "\t\t\t\tcopy[id] = tier\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(copy).toEqual(expected)\n"
        "\t\t\tlocal ok, view = pcall(require, Controllers.EquipController.EquipViewV2)\n"
        "\t\t\tt.expect(ok).toBe(true)\n"
        "\t\t\tlocal live: { [string]: string } = {}\n"
        "\t\t\tfor id, tier in (view :: any).Tiers do\n"
        "\t\t\t\tlive[id] = tier\n"
        "\t\t\tend\n"
        "\t\t\tt.expect(live).toEqual(expected)\n"
        "\t\t\t-- the price fallback is ItemRarity's rule\n"
        "\t\t\tt.expect(LoadoutModel.PriceTiers).toEqual(ItemRarity.PriceTiers)\n"
        "\t\tend)\n",
    ),
    (
        "\t\tt.it(\"tierOf: the Tiers table first; SOON slots and the free starters are Common\", function()\n",
        "\t\tt.it(\"tierOf: the Tiers table first (each item's ItemRarity tier); SOON slots and unknown ids are Common\", function()\n",
    ),
    (
        "\t\t\tfor _, id in STARTERS do\n"
        "\t\t\t\tt.expect(LoadoutModel.tierOf(id, ctx)).toBe(\"Common\")\n"
        "\t\t\tend\n",
        "\t\t\tfor _, id in STARTERS do\n"
        "\t\t\t\tt.expect(LoadoutModel.tierOf(id, ctx)).toBe(ItemRarity.of(id))\n"
        "\t\t\tend\n",
    ),
    (
        "\t\tt.it(\"tierOf: the price fallback steps at 1, 2,000, 3,000, 3,500 and agrees with every priced arsenal tier\", function()\n",
        "\t\tt.it(\"tierOf: the price fallback steps at 1, 2,000, 3,000, 3,500 (ItemRarity's price rule)\", function()\n",
    ),
    (
        "\t\t\t-- the fallback names the same tier as the table for every arsenal gun (prices and tiers stay in step)\n"
        "\t\t\tlocal real = makeCtx()\n"
        "\t\t\tfor _, id in ARSENAL do\n"
        "\t\t\t\tlocal price = WeaponsModel.price(id, real)\n"
        "\t\t\t\tcatalog[\"Same\" .. id] = { Kind = \"Weapon\", Arsenal = { Slot = \"Primary\", Price = price } }\n"
        "\t\t\t\tt.expect(LoadoutModel.tierOf(\"Same\" .. id, ctx)).toBe(LoadoutModel.Tiers[id])\n"
        "\t\t\tend\n",
        "\t\t\t-- at every arsenal gun's price the fallback is ItemRarity's price rule (LoadoutSelect D5 A: the item's own tier is\n"
        "\t\t\t-- its ItemCatalog Rarity field, which the user may set away from its price)\n"
        "\t\t\tlocal real = makeCtx()\n"
        "\t\t\tfor _, id in ARSENAL do\n"
        "\t\t\t\tlocal price = WeaponsModel.price(id, real)\n"
        "\t\t\t\tcatalog[\"Same\" .. id] = { Kind = \"Weapon\", Arsenal = { Slot = \"Primary\", Price = price } }\n"
        "\t\t\t\tt.expect(LoadoutModel.tierOf(\"Same\" .. id, ctx)).toBe(ItemRarity.byPrice(price))\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tt.expect(slam.Tier).toBe(\"Rare\")\n",
        "\t\t\tt.expect(slam.Tier).toBe(ItemRarity.of(\"TidalSlam\"))\n",
    ),
    (
        "\t\t\t\tShortName = \"AK\",\n"
        "\t\t\t\tTier = \"Common\",\n",
        "\t\t\t\tShortName = \"AK\",\n"
        "\t\t\t\tTier = ItemRarity.of(\"InkAK\"),\n",
    ),
    (
        "\t\t\tt.expect(poor.Tier).toBe(\"Epic\")\n",
        "\t\t\tt.expect(poor.Tier).toBe(ItemRarity.of(\"InkSniper\"))\n",
    ),
    (
        "\t\t\tt.expect(rpg.Tier).toBe(\"Legendary\")\n",
        "\t\t\tt.expect(rpg.Tier).toBe(ItemRarity.of(\"InkRPG\"))\n",
    ),
    (
        "\t\t\t\t{ \"InkAK\", \"Common\", \"Gun\", \"Primary\" },\n"
        "\t\t\t\t{ \"InkSniper\", \"Epic\", \"Gun\", \"Primary\" },\n"
        "\t\t\t\t{ \"InkPistol\", \"Common\", \"Gun\", \"Secondary\" },\n"
        "\t\t\t\t{ \"InkRPG\", \"Legendary\", \"Gun\", \"Utility\" },\n"
        "\t\t\t\t{ \"InkGrenade\", \"Common\", \"Utility\", \"Utility\" },\n"
        "\t\t\t\t{ \"InkTempest\", \"Epic\", \"Ability\", \"Ability\" },\n",
        "\t\t\t\t{ \"InkAK\", ItemRarity.of(\"InkAK\"), \"Gun\", \"Primary\" },\n"
        "\t\t\t\t{ \"InkSniper\", ItemRarity.of(\"InkSniper\"), \"Gun\", \"Primary\" },\n"
        "\t\t\t\t{ \"InkPistol\", ItemRarity.of(\"InkPistol\"), \"Gun\", \"Secondary\" },\n"
        "\t\t\t\t{ \"InkRPG\", ItemRarity.of(\"InkRPG\"), \"Gun\", \"Utility\" },\n"
        "\t\t\t\t{ \"InkGrenade\", ItemRarity.of(\"InkGrenade\"), \"Utility\", \"Utility\" },\n"
        "\t\t\t\t{ \"InkTempest\", ItemRarity.of(\"InkTempest\"), \"Ability\", \"Ability\" },\n",
    ),
]


def apply(name, src):
    for old, new in EDITS[name]:
        count = src.count(old)
        if count != 1:
            raise SystemExit("%s: an old string occurs %d times (expected 1):\n%s" % (name, count, old[:200]))
        src = src.replace(old, new)
    return src


def main():
    if len(sys.argv) >= 5 and sys.argv[1] == "apply":
        name, src_path, out_path = sys.argv[2], sys.argv[3], sys.argv[4]
        src = open(src_path, encoding="utf-8", newline="").read()
        out = apply(name, src)
        with open(out_path, "w", encoding="utf-8", newline="") as f:
            f.write(out)
        print("applied %d edits to %s -> %s" % (len(EDITS[name]), name, out_path))
    elif len(sys.argv) >= 3 and sys.argv[1] == "json":
        print(json.dumps([{"old_string": o, "new_string": n} for o, n in EDITS[sys.argv[2]]], ensure_ascii=False))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
