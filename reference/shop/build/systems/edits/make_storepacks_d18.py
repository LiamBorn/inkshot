import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""	deals, and the shared gem rule (DataService/Gems). Uses its own test skins, bundles, packs and deals.
""",
"""	deals, the shared gem rule (DataService/Gems) and the D18 Shop visit key (InventoryService/Passives: one "Shop:<day>"
	Seen key, the newest). Uses its own test skins, bundles, packs and deals.
""")
e("""			t.expect(ProfileSchema.CurrentVersion).toBe(12) -- no version bump for Gems
		end)
	end)
end
""",
"""			t.expect(ProfileSchema.CurrentVersion).toBe(12) -- no version bump for Gems
		end)
	end)

	t.describe("the Shop visit (D18: the profile's Seen key)", function()
		t.it("keeps one Shop:<day> key, the newest, through RequestMarkSeen's path and a reload", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20760" })).toBe(1)
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20761", "Skin:InkAK_Koi" })).toBe(2)
			local seen = dataOf(env, alpha).Seen
			t.expect(table.find(seen, "Shop:20761")).never.toBeNil()
			t.expect(table.find(seen, "Skin:InkAK_Koi")).never.toBeNil()
			t.expect(table.find(seen, "Shop:20760")).toBeNil() -- the older visit is dropped
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20759" })).toBe(0) -- an older day never comes back
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20761" })).toBe(0) -- the same day twice
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:020762", "Shop:abc", "shop:20762" })).toBe(0) -- not canonical
			local shopKeys = 0
			for _, key in dataOf(env, alpha).Seen do
				if string.sub(key, 1, 5) == "Shop:" then
					shopKeys += 1
				end
			end
			t.expect(shopKeys).toBe(1)
			-- ProfileSchema keeps it through a reload (reconcile keeps unique short keys), and the owner view carries it
			local data = ProfileSchema.reconcile(dataOf(env, alpha), env.Server.Clock.Now())
			t.expect(table.find(data.Seen, "Shop:20761")).never.toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			t.expect(table.find((ProfileSchema.toView(data, nil) :: any).Seen, "Shop:20761")).never.toBeNil()
		end)
	end)
end
""")
json.dump(edits, open("edits/StorePacksD18.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
