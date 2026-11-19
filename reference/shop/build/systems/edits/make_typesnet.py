import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""export type StorePurchaseRequest = { Kind: "Buy" | "Gift", BundleId: string, RecipientUserId: number? }
""",
"""-- (Shop build, shop-systems, 2026-11-04) Or buy a gem pack (Kind "Pack", PackId: Shared/Config/ShopCatalog Packs) or one
-- of today's daily deals (Kind "Deal", DealId: a ShopCatalog DealPool id). A request carries only the id its Kind needs
-- (RequestSchemas); RecipientUserId only with a bundle.
export type StorePurchaseRequest = {
	Kind: "Buy" | "Gift" | "Pack" | "Deal",
	BundleId: string?, -- Buy / Gift
	PackId: string?, -- (Shop build) Pack
	DealId: string?, -- (Shop build) Deal
	RecipientUserId: number?, -- Gift
}
""")
e("""export type StoreCatalog = { Bundles: { [string]: StoreBundleState } }
""",
"""-- (Shop build, 2026-11-04) ... and the gem packs and today's daily deals: price, whether they can be bought (a product,
-- or Studio test purchases of a product id 0: StudioTest = true) and a deal's ownership; Day = the server's UTC day
-- (ShopCatalog.dayIndex) those deals belong to. Sent again when the UTC day turns.
export type StoreShopState = {
	PriceRobux: number?, -- nil while the product id is 0 or unknown
	Purchasable: boolean,
	Owned: boolean?, -- deals only
}
export type StoreCatalog = {
	Bundles: { [string]: StoreBundleState },
	Packs: { [string]: StoreShopState }?, -- (Shop build) by PackId
	Deals: { [string]: StoreShopState }?, -- (Shop build) today's, by DealId
	Day: number?, -- (Shop build)
	StudioTest: boolean?, -- (Shop build) this server runs Studio test purchases of product id 0
}
""")
e("""-- Reason = "GiftKept" (Detail says why) and the buyer keeps the gift: their next Gift request for that bundle sends it
-- without a new purchase.
export type StoreResult = {
	BundleId: string?,
	Action: "Buy" | "Gift",
""",
"""-- Reason = "GiftKept" (Detail says why) and the buyer keeps the gift: their next Gift request for that bundle sends it
-- without a new purchase.
-- (Shop build, 2026-11-04) Every StoreResult names its request's Kind (a bundle's = its Action). A pack / deal answer:
-- Action "Buy", PackId / DealId; refusals also UnknownPack | UnknownDeal (NotOnSale = not one of today's deals); granted:
-- Gems (a pack's gems, or a deal's RefundGems with Reason "Refunded" when the skin was owned meanwhile) and Balance (the
-- gem balance after it), a deal's Granted / Serials. Simulated = true: a Studio test purchase of a product id 0 (no Robux).
export type StoreResult = {
	Kind: ("Buy" | "Gift" | "Pack" | "Deal")?, -- (Shop build) always sent
	BundleId: string?,
	PackId: string?, -- (Shop build)
	DealId: string?, -- (Shop build)
	Action: "Buy" | "Gift",
""")
e("""	Serials: { [string]: number }?,
	RecipientUserId: number?,
}
-- "GiftReceived": """,
"""	Serials: { [string]: number }?,
	RecipientUserId: number?,
	Gems: number?, -- (Shop build) gems granted
	Balance: number?, -- (Shop build) the gem balance after the grant
	Simulated: boolean?, -- (Shop build) a Studio test purchase
}
-- "GiftReceived": """)
json.dump(edits, open("edits/TypesNet.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "Types/Net edits")
