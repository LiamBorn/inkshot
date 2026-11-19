import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""	simulate / reset tools. Uses its own test skins and bundles (the real catalog's skins are stream A's).
	Owner: weapon showroom stream B.
""",
"""	simulate / reset tools. Uses its own test skins and bundles (the real catalog's skins are stream A's).
	(Shop build, shop-systems, 2026-11-04) Every StoreResult now also names its request's Kind (a bundle's = its Action);
	the exact-shape checks below carry it. Packs and daily deals: Tests/Shop/StorePacks.
	Owner: weapon showroom stream B.
""")
e("""			t.expect(cancelled).toEqual({ BundleId = "Koi", Action = "Buy", Ok = false, Reason = "Cancelled" })
""",
"""			t.expect(cancelled).toEqual({ BundleId = "Koi", Action = "Buy", Kind = "Buy", Ok = false, Reason = "Cancelled" })
""")
e("""				BundleId = "Koi",
				Action = "Gift",
				Ok = false,
				Reason = "Cancelled",
				RecipientUserId = 2,
			})
""",
"""				BundleId = "Koi",
				Action = "Gift",
				Kind = "Gift",
				Ok = false,
				Reason = "Cancelled",
				RecipientUserId = 2,
			})
""")
e("""			t.expect(result).toEqual({ BundleId = "Koi", Action = "Gift", Ok = true, RecipientUserId = 2 })
""",
"""			t.expect(result).toEqual({ BundleId = "Koi", Action = "Gift", Kind = "Gift", Ok = true, RecipientUserId = 2 })
""")
e("""			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ BundleId = "Koi", Action = "Gift", Ok = true, RecipientUserId = 3 })
""",
"""			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ BundleId = "Koi", Action = "Gift", Kind = "Gift", Ok = true, RecipientUserId = 3 })
""")
json.dump(edits, open("edits/StoreServiceSpec.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "spec edits")
