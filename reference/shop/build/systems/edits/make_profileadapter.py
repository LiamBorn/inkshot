import json
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
e("""	profile v12; ItemId -> SkinId, strings only, "Default" dropped); {} while the view has none.
]]
""",
"""	profile v12; ItemId -> SkinId, strings only, "Default" dropped); {} while the view has none.
	(2026-11-04, Shop build shop-systems) Gems: the gem balance (ProfileView.Gems, additive at profile v12; a whole number,
	0 while the view has none). The lobby, Shop and Missions counters read LobbyData.Gems.
]]
""")
e("""	SkinByGun: { [string]: string }?, -- (2026-10-30, minimal Weapons screen W3) the skin worn per gun ({} = none)
}
""",
"""	SkinByGun: { [string]: string }?, -- (2026-10-30, minimal Weapons screen W3) the skin worn per gun ({} = none)
	Gems: number?, -- (2026-11-04, Shop build) the gem balance (ProfileView.Gems; 0 when the view has none)
}
""")
e("""		SkinByGun = {}, -- (2026-10-30, W3)
""",
"""		SkinByGun = {}, -- (2026-10-30, W3)
		Gems = 0, -- (2026-11-04, Shop build)
""")
e("""	data.Coins = math.max(0, num(view.Currency) or num(view.Coins) or 0)
""",
"""	data.Coins = math.max(0, num(view.Currency) or num(view.Coins) or 0)
	data.Gems = math.max(0, math.floor(num(view.Gems) or 0)) -- (2026-11-04, Shop build) the gem balance
""")
json.dump(edits, open("edits/ProfileAdapter.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "ProfileAdapter edits")
