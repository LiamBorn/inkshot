import json
edits = [{"old": """	-- single mutation can open a purchase prompt or touch the profile.
	RequestStorePurchase = {
		Fields = {
			field("Kind", "string", "QaNoSuchKind"),
			field("BundleId", "string", "QaNoSuchBundle"),
			field("RecipientUserId", "int", 987654321, true),
		},
	},
""", "new": """	-- single mutation can open a purchase prompt or touch the profile. (Shop build, 2026-11-04) The gem pack / daily deal
	-- ids ride along: unknown ids, never valid together with the unknown Kind (nor with each other: one id per Kind).
	RequestStorePurchase = {
		Fields = {
			field("Kind", "string", "QaNoSuchKind"),
			field("BundleId", "string", "QaNoSuchBundle"),
			field("PackId", "string", "QaNoSuchPack", true),
			field("DealId", "string", "QaNoSuchDeal", true),
			field("RecipientUserId", "int", 987654321, true),
		},
	},
"""}]
json.dump(edits, open("edits/RemoteFuzz.json", "w"), ensure_ascii=False, indent=1)
