import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""	helper S, 2026-10-13; RequestMapVote { OptionId | MapId }: map voting build, mv-server, 2026-10-22; RequestWearSkin:
	minimal Weapons screen W3, lm-weapons, 2026-10-30).
""",
"""	helper S, 2026-10-13; RequestMapVote { OptionId | MapId }: map voting build, mv-server, 2026-10-22; RequestWearSkin:
	minimal Weapons screen W3, lm-weapons, 2026-10-30; RequestStorePurchase Kind "Pack" / "Deal": Shop build,
	shop-systems, 2026-11-04).
""")
e("""local RequestSchemas = {}
""",
"""--[[
	(Shop build, shop-systems, 2026-11-04; reference/shop/build/CONTRACT.md §4.7) RequestStorePurchase: { Kind = "Buy" |
	"Gift", BundleId, RecipientUserId? } (the weapon showroom's Robux bundles), { Kind = "Pack", PackId } (a gem pack) or
	{ Kind = "Deal", DealId } (a daily deal): a closed table that carries exactly the id its Kind needs (1-64 byte UTF-8);
	RecipientUserId only with a bundle (as before). StoreService checks the ids, today's deals and ownership.
]]
local storePurchaseFields = Schema.table({
	Kind = Schema.string({ oneOf = { "Buy", "Gift", "Pack", "Deal" } }),
	BundleId = Schema.optional(id()),
	PackId = Schema.optional(id()),
	DealId = Schema.optional(id()),
	RecipientUserId = Schema.optional(Schema.number({ min = -MAX_USER_ID, max = MAX_USER_ID, integer = true })),
})
local STORE_ID_FIELDS = { "BundleId", "PackId", "DealId" }
local STORE_ID_OF_KIND: { [string]: string } = { Buy = "BundleId", Gift = "BundleId", Pack = "PackId", Deal = "DealId" }
local function storePurchase(value: any): (boolean, string?)
	local ok, problem = storePurchaseFields(value)
	if not ok then
		return false, problem
	end
	local kind: string = value.Kind
	local needed = STORE_ID_OF_KIND[kind]
	for _, field in STORE_ID_FIELDS do
		if field == needed and value[field] == nil then
			return false, field .. ": required"
		elseif field ~= needed and value[field] ~= nil then
			return false, field .. ": not allowed with Kind " .. kind
		end
	end
	if value.RecipientUserId ~= nil and needed ~= "BundleId" then
		return false, "RecipientUserId: not allowed with Kind " .. kind
	end
	return true, nil
end

local RequestSchemas = {}
""")
e("""	-- (weapon showroom) buy or gift a Robux bundle; the server checks the bundle, the recipient and ownership
	RequestStorePurchase = Schema.table({
		Kind = Schema.string({ oneOf = { "Buy", "Gift" } }),
		BundleId = id(),
		RecipientUserId = Schema.optional(Schema.number({ min = -MAX_USER_ID, max = MAX_USER_ID, integer = true })),
	}),
""",
"""	-- (weapon showroom) buy or gift a Robux bundle; the server checks the bundle, the recipient and ownership.
	-- (Shop build, 2026-11-04) or buy a gem pack / a daily deal (storePurchase above: exactly the id its Kind needs)
	RequestStorePurchase = storePurchase,
""")
json.dump(edits, open("edits/RequestSchemas.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "RequestSchemas edits")
