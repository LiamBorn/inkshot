#!/usr/bin/env python3
"""Draft R5B (round 4, the lead's item 2): the 75 Developer Product ids created 2026-11-13 go into the configs.

Source: reference/audit_cleanup/products/products.tsv (75 rows: Group, Key, Product name, Price, ..., ProductId), the same
ids as products/fill_ids_plan.md (cross-checked below). ShopCatalog: PACK_PRODUCT_IDS (10), PACK_GIFT_PRODUCT_IDS (10),
DEAL_GIFT_PRODUCT_IDS (5), DEAL_PRODUCT_IDS (48 new lines, the table was empty). BundleCatalog.Bundles.TestBundle:
ProductId + GiftProductId. Nothing else changes: the 0-id paths (SOON live, Studio test purchases) stay for any product
added later. New spec Audit/Server/ProductIds: every id non-zero and unique (75), every deal of the pool and every pack has
both, and ShopCatalog.ofProduct / ofGiftProduct / giftProductId and BundleCatalog.ofProduct resolve each one.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5b_products.py
"""
import csv
import os
import re

NAME = "R5B"

HERE = os.path.dirname(os.path.abspath(__file__))
PRODUCTS = os.path.join(HERE, "..", "..", "products")

rows = list(csv.reader(open(os.path.join(PRODUCTS, "products.tsv"), encoding="utf-8"), delimiter="\t"))[1:]
assert len(rows) == 75
by_group: dict = {}
for group, key, _name, _price, _rarity, field, _icon, pid in rows:
    assert pid.isdigit() and int(pid) > 0, (key, pid)
    by_group.setdefault(group, {})[key] = int(pid)
assert len({int(r[7]) for r in rows}) == 75, "ids not unique"

# cross-check against fill_ids_plan.md (every "Key = id," line in it)
plan = open(os.path.join(PRODUCTS, "fill_ids_plan.md"), encoding="utf-8").read()
plan_pairs = re.findall(r"^\s*(\w+) = (\d+),$", plan, re.M)
assert len(plan_pairs) == 75, len(plan_pairs)
tsv_pairs = sorted((k if g not in ("Bundle", "Bundle gift") else ("ProductId" if g == "Bundle" else "GiftProductId"), str(v))
                   for g, d in by_group.items() for k, v in d.items())
assert sorted(plan_pairs) == tsv_pairs, "fill_ids_plan.md and products.tsv disagree"

PACK_KEYS = ["Gems500", "Gems1200", "Gems3000", "Gems6500", "Gems15000",
             "Coins5000", "Coins12000", "Coins30000", "Coins65000", "Coins150000"]
TIERS = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
packs, gifts, tiers, deals = by_group["Pack"], by_group["Pack gift"], by_group["Deal gift (tier)"], by_group["Deal skin"]
assert sorted(packs) == sorted(PACK_KEYS) and sorted(gifts) == sorted(PACK_KEYS) and sorted(tiers) == sorted(TIERS)
assert len(deals) == 48

NOTE = "(audit 2026-11-13, round 4)"


def block(name, keys, ids, comments=None):
    lines = [f"local {name}: {{ [string]: number }} = {{\n"]
    for k in keys:
        c = (comments or {}).get(k)
        lines.append(f"⇥{k} = {ids[k]},{' -- ' + c if c else ''}\n")
    lines.append("}\n")
    return "".join(lines)


old_pack = block("PACK_PRODUCT_IDS", PACK_KEYS, {k: 0 for k in PACK_KEYS}, {"Gems6500": "(Shop v2)"})
new_pack = block("PACK_PRODUCT_IDS", PACK_KEYS, packs, {"Gems6500": "(Shop v2)"})
old_gift = block("PACK_GIFT_PRODUCT_IDS", PACK_KEYS, {k: 0 for k in PACK_KEYS})
new_gift = block("PACK_GIFT_PRODUCT_IDS", PACK_KEYS, gifts)
old_tier = block("DEAL_GIFT_PRODUCT_IDS", TIERS, {k: 0 for k in TIERS})
new_tier = block("DEAL_GIFT_PRODUCT_IDS", TIERS, tiers)
old_deal = "local DEAL_PRODUCT_IDS: { [string]: number } = {\n⇥-- [SkinId] = productId, e.g. InkAK_Chalk = 1234567890\n}\n"
new_deal = ("local DEAL_PRODUCT_IDS: { [string]: number } = {\n⇥-- [SkinId] = productId: one product per deal skin\n"
            + "".join(f"⇥{k} = {deals[k]},\n" for k in sorted(deals)) + "}\n")

S = "ReplicatedStorage.Shared.Config.ShopCatalog"
JOBS = [
    (S, "pull", [
        ("-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).\n",
         "-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).\n"
         f"-- {NOTE} filled with the 75 Developer Products created 2026-11-13 (fixed prices, Managed pricing off;\n"
         "-- reference/audit_cleanup/products/products.tsv): every deal, pack and gift below, and the bundle's two (BundleCatalog).\n"),
        (old_pack, new_pack),
        (old_deal, new_deal),
        (old_gift, new_gift),
        (old_tier, new_tier),
    ]),
    ("ReplicatedStorage.Shared.Config.BundleCatalog", "after", [
        ("⇥⇥ProductId = 0,\n⇥⇥GiftProductId = 0,\n",
         f"⇥⇥ProductId = {by_group['Bundle']['TestBundle']}, -- {NOTE} \"Koi Skin Bundle\" (created 2026-11-13)\n"
         f"⇥⇥GiftProductId = {by_group['Bundle gift']['TestBundle']}, -- {NOTE} \"Gift: Koi Skin Bundle\"\n"),
    ]),
    # Shop/ShopGems (Shop v2's spec of StoreService, the archived session's; the REAL ShopCatalog): three tests relied on the
    # packs having no product yet. The NoProduct / Simulated ones keep exactly their old catalog through setup({
    # NoPackProducts = true }) (the real catalog with every pack's ids at 0); StoreCatalog's live answer is now "sold".
    ("ServerStorage.Tests.Shop.ShopGems.spec", "r5/pulled", [
        ("local function setup(): any\n",
         f"-- {NOTE} the REAL ShopCatalog with every pack's product ids at 0, as it was before the products were created\n"
         "-- (2026-11-13): the 0-id paths (Studio test purchases Simulated, NoProduct on live servers) stay covered\n"
         "local function noPackProducts(): any\n"
         "⇥local zeroed: { [string]: any } = {}\n"
         "⇥for _, id in ShopCatalog.AllPackOrder do\n"
         "⇥⇥local copy = table.clone(ShopCatalog.pack(id))\n"
         "⇥⇥copy.ProductId = 0\n"
         "⇥⇥copy.GiftProductId = 0\n"
         "⇥⇥zeroed[id] = table.freeze(copy)\n"
         "⇥end\n"
         "⇥return setmetatable({\n"
         "⇥⇥pack = function(id: string?): any\n"
         "⇥⇥⇥return if type(id) == \"string\" then zeroed[id] else nil\n"
         "⇥⇥end,\n"
         "⇥⇥giftProductId = function(kind: string?, id: string?): number\n"
         "⇥⇥⇥return if kind == \"Pack\" then 0 else ShopCatalog.giftProductId(kind, id)\n"
         "⇥⇥end,\n"
         "⇥}, { __index = ShopCatalog })\n"
         "end\n\n"
         "local function setup(options: { NoPackProducts: boolean? }?): any\n"),
        ("⇥⇥Shop = ShopCatalog,\n",
         f"⇥⇥Shop = if options ~= nil and options.NoPackProducts then noPackProducts() else ShopCatalog, -- {NOTE}\n"),
        ("⇥⇥⇥local env = setup()\n⇥⇥⇥local alpha = join(env, 1)\n⇥⇥⇥give(env, alpha, { Gems = 300 })\n",
         f"⇥⇥⇥local env = setup({{ NoPackProducts = true }}) -- {NOTE} a pack without a product, as before\n"
         "⇥⇥⇥local alpha = join(env, 1)\n⇥⇥⇥give(env, alpha, { Gems = 300 })\n"),
        ("⇥⇥t.it(\"runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct\", function()\n⇥⇥⇥local env = setup()\n",
         "⇥⇥t.it(\"runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct\", function()\n"
         f"⇥⇥⇥local env = setup({{ NoPackProducts = true }}) -- {NOTE} the 0-id paths, on the catalog before the products\n"),
        ("⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({ Purchasable = false, Giftable = false }) -- product ids 0, live\n",
         f"⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({{ Purchasable = true, Giftable = true }}) -- {NOTE} real products, live\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-13, round 4): the 75 Developer Products created 2026-11-13 are in the configs
-- (reference/audit_cleanup/products/products.tsv): every deal of the pool and every gem / coin pack has its own product and
-- gift product, every deal rarity tier has its gift product, and the Koi bundle has both. Every id is non-zero and unique,
-- and each one resolves to what it sells: ShopCatalog.ofProduct (deals, packs), ShopCatalog.ofGiftProduct (pack gifts,
-- deal tiers), ShopCatalog.giftProductId (Deal / Pack / Bundle) and BundleCatalog.ofProduct (Buy / Gift).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

return function(t: TestKit.Context)
⇥t.describe("Developer Product ids (created 2026-11-13)", function()
⇥⇥t.it("75 ids, every one non-zero and unique: 48 deals, 10 packs, 10 pack gifts, 5 deal tiers, the bundle's 2", function()
⇥⇥⇥local seen: { [number]: string } = {}
⇥⇥⇥local count = 0
⇥⇥⇥local function add(id: number, label: string)
⇥⇥⇥⇥t.expect(type(id) == "number" and id > 0).toBe(true)
⇥⇥⇥⇥if seen[id] ~= nil then
⇥⇥⇥⇥⇥error(string.format("product %d is used twice: %s and %s", id, seen[id], label))
⇥⇥⇥⇥end
⇥⇥⇥⇥seen[id] = label
⇥⇥⇥⇥count += 1
⇥⇥⇥end
⇥⇥⇥t.expect(#ShopCatalog.DealOrder).toBe(48)
⇥⇥⇥for _, id in ShopCatalog.DealOrder do
⇥⇥⇥⇥add(ShopCatalog.DealPool[id].ProductId, "deal " .. id)
⇥⇥⇥end
⇥⇥⇥t.expect(#ShopCatalog.AllPackOrder).toBe(10)
⇥⇥⇥for _, id in ShopCatalog.AllPackOrder do
⇥⇥⇥⇥add(ShopCatalog.Packs[id].ProductId, "pack " .. id)
⇥⇥⇥⇥add(ShopCatalog.Packs[id].GiftProductId, "pack gift " .. id)
⇥⇥⇥end
⇥⇥⇥for _, tier in TIERS do
⇥⇥⇥⇥add(ShopCatalog.DealGiftProducts[tier], "deal gift " .. tier)
⇥⇥⇥end
⇥⇥⇥local bundle = BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
⇥⇥⇥add(bundle.ProductId, "bundle")
⇥⇥⇥add(bundle.GiftProductId, "bundle gift")
⇥⇥⇥t.expect(count).toBe(75)
⇥⇥end)

⇥⇥t.it("every deal sells through its own product and gifts through its tier's", function()
⇥⇥⇥for _, id in ShopCatalog.DealOrder do
⇥⇥⇥⇥local deal = ShopCatalog.DealPool[id]
⇥⇥⇥⇥local found, kind = ShopCatalog.ofProduct(deal.ProductId)
⇥⇥⇥⇥t.expect(kind).toBe("Deal")
⇥⇥⇥⇥t.expect((found :: any).Id).toBe(id)
⇥⇥⇥⇥t.expect(deal.GiftProductId).toBe(ShopCatalog.DealGiftProducts[deal.Rarity])
⇥⇥⇥⇥t.expect(ShopCatalog.giftProductId("Deal", id)).toBe(deal.GiftProductId)
⇥⇥⇥⇥t.expect(ShopCatalog.giftable("Deal", id, false)).toBe(true) -- live servers show the gift button now
⇥⇥⇥end
⇥⇥⇥for _, tier in TIERS do
⇥⇥⇥⇥local kind, what = ShopCatalog.ofGiftProduct(ShopCatalog.DealGiftProducts[tier])
⇥⇥⇥⇥t.expect(kind).toBe("Deal")
⇥⇥⇥⇥t.expect(what).toBe(tier)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("every gem and coin pack sells and gifts through its own products", function()
⇥⇥⇥for _, id in ShopCatalog.AllPackOrder do
⇥⇥⇥⇥local pack = ShopCatalog.Packs[id]
⇥⇥⇥⇥local found, kind = ShopCatalog.ofProduct(pack.ProductId)
⇥⇥⇥⇥t.expect(kind).toBe("Pack")
⇥⇥⇥⇥t.expect((found :: any).Id).toBe(id)
⇥⇥⇥⇥local giftKind, giftPack = ShopCatalog.ofGiftProduct(pack.GiftProductId)
⇥⇥⇥⇥t.expect(giftKind).toBe("Pack")
⇥⇥⇥⇥t.expect((giftPack :: any).Id).toBe(id)
⇥⇥⇥⇥t.expect(ShopCatalog.giftProductId("Pack", id)).toBe(pack.GiftProductId)
⇥⇥⇥⇥t.expect(ShopCatalog.canBuy(pack.ProductId, false)).toBe(true) -- live servers sell it now (no SOON)
⇥⇥⇥⇥t.expect(ShopCatalog.studioTest(pack.ProductId, true)).toBe(false) -- Studio prompts the real product too
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("the Koi bundle (and the Featured card) sell and gift through the bundle's products", function()
⇥⇥⇥local bundle = BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
⇥⇥⇥local bought, how = BundleCatalog.ofProduct(bundle.ProductId)
⇥⇥⇥t.expect((bought :: any).Id).toBe("TestBundle")
⇥⇥⇥t.expect(how).toBe("Buy")
⇥⇥⇥local gifted, giftHow = BundleCatalog.ofProduct(bundle.GiftProductId)
⇥⇥⇥t.expect((gifted :: any).Id).toBe("TestBundle")
⇥⇥⇥t.expect(giftHow).toBe("Gift")
⇥⇥⇥t.expect(ShopCatalog.giftProductId("Bundle", "TestBundle")).toBe(bundle.GiftProductId)
⇥⇥⇥t.expect(ShopCatalog.Featured.BundleId).toBe("TestBundle")
⇥⇥⇥t.expect(ShopCatalog.Featured.GiftProductId).toBe(bundle.GiftProductId)
⇥⇥⇥-- a bundle product is never read as a deal or a pack, and the other way round
⇥⇥⇥t.expect((ShopCatalog.ofProduct(bundle.ProductId))).toBeNil()
⇥⇥⇥t.expect((ShopCatalog.ofGiftProduct(bundle.GiftProductId))).toBeNil()
⇥⇥⇥t.expect((BundleCatalog.ofProduct(ShopCatalog.Packs[ShopCatalog.AllPackOrder[1]].ProductId))).toBeNil()
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "ProductIds.spec", SPEC),
]
