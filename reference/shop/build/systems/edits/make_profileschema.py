import json
T = "\t"
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})

# A: header paragraph after SkinByGun's
e(T + "    skin and ownership when one is worn and at every spawn). The owner view carries a copy as ProfileView.SkinByGun.\n"
  + T + "Every owned weapon / skin is an item instance",
  T + "    skin and ownership when one is worn and at every spawn). The owner view carries a copy as ProfileView.SkinByGun.\n"
  + T + "(2026-11-04, Shop build shop-systems, shared with the Missions build: ADDITIVE at v12 like SkinByGun, no version bump and\n"
  + T + "no migration, so a rolled-back server simply drops it; reference/shop/build/systems/CHANGES.md; DataService/Gems is the\n"
  + T + "one write rule, used inside Update mutators, and DataService:AddGems its one-update wrapper)\n"
  + T + "  Gems = the gem balance, a whole number in 0..MaxGems (= ProgressionConfig.CurrencyMax). A profile saved before it\n"
  + T + "    has none: reconcile makes it 0 WITHOUT a repair (a bad value is floored / clamped, NaN becomes 0) and validate accepts it\n"
  + T + "    absent. The owner view carries it as ProfileView.Gems (0 when absent).\n"
  + T + "Every owned weapon / skin is an item instance")
# A2: owner line
e(T + "lm-weapons, 2026-10-30).\n]]",
  T + "lm-weapons, 2026-10-30; Gems: Shop build shop-systems, 2026-11-04).\n]]")
# B: stored type
e(T + "SkinByGun: { [string]: string }?, -- (2026-10-30, W3; additive at v12) the skin worn per gun (InventoryService)\n",
  T + "SkinByGun: { [string]: string }?, -- (2026-10-30, W3; additive at v12) the skin worn per gun (InventoryService)\n"
  + T + "Gems: number?, -- (2026-11-04, Shop build; additive at v12) the gem balance, 0..MaxGems (DataService/Gems)\n")
# C: bound
e("ProfileSchema.MaxSkinGuns = 64\n",
  "ProfileSchema.MaxSkinGuns = 64\n"
  "-- (2026-11-04, Shop build) Gems bound: the most gems a profile holds (the coin cap; DataService/Gems clamps grants to it)\n"
  "ProfileSchema.MaxGems = ProgressionConfig.CurrencyMax\n")
# D: known fields
e(T + "SkinByGun = true, -- (2026-10-30, W3; additive at v12)\n",
  T + "SkinByGun = true, -- (2026-10-30, W3; additive at v12)\n"
  + T + "Gems = true, -- (2026-11-04, Shop build; additive at v12)\n")
# E: new()
e(T + T + "SkinByGun = {}, -- (2026-10-30, W3) every gun wears \"Default\"\n",
  T + T + "SkinByGun = {}, -- (2026-10-30, W3) every gun wears \"Default\"\n"
  + T + T + "Gems = 0, -- (2026-11-04, Shop build) no gems\n")
# F: reconcile
e(T + "note(\"SkinByGun\", data.SkinByGun ~= nil and not Util.deepEqual(skinByGun, data.SkinByGun))\n",
  T + "note(\"SkinByGun\", data.SkinByGun ~= nil and not Util.deepEqual(skinByGun, data.SkinByGun))\n"
  + T + "-- (2026-11-04, Shop build; additive at v12) the gem balance: absent (saved before the Shop) becomes 0 without a repair\n"
  + T + "local gems = wholeInRange(data.Gems, 0, ProfileSchema.MaxGems) or 0\n"
  + T + "note(\"Gems\", data.Gems ~= nil and gems ~= data.Gems)\n")
# G: reconcile result
e(T + T + "SkinByGun = skinByGun,\n" + T + "}\n" + T + "return result, repairs\n",
  T + T + "SkinByGun = skinByGun,\n" + T + T + "Gems = gems, -- (2026-11-04, Shop build)\n" + T + "}\n" + T + "return result, repairs\n")
# H: validate
e(T + "local skinByGunOk, skinByGunReason = validateSkinByGun(data) -- (2026-10-30, W3)\n"
  + T + "if not skinByGunOk then\n" + T + T + "return false, skinByGunReason\n" + T + "end\n",
  T + "local skinByGunOk, skinByGunReason = validateSkinByGun(data) -- (2026-10-30, W3)\n"
  + T + "if not skinByGunOk then\n" + T + T + "return false, skinByGunReason\n" + T + "end\n"
  + T + "-- (2026-11-04, Shop build; additive at v12) Gems: absent (a migrated profile not reconciled yet) or a whole number in range\n"
  + T + "if data.Gems ~= nil and not (Util.isInteger(data.Gems) and data.Gems >= 0 and data.Gems <= ProfileSchema.MaxGems) then\n"
  + T + T + "return false, \"Gems must be a whole number in range\"\n"
  + T + "end\n")
# I: view
e(T + "extended.KeyBinds = KeyBinds.sanitize(data.KeyBinds)\n",
  T + "extended.KeyBinds = KeyBinds.sanitize(data.KeyBinds)\n"
  + T + "-- (2026-11-04, Shop build; additive at v12) the gem balance (the lobby, Shop and Missions counters). Types/Player.ProfileView\n"
  + T + "-- does not declare Gems yet (the coordinator owns that file), hence the untyped alias.\n"
  + T + "extended.Gems = if type(data.Gems) == \"number\" then data.Gems else 0\n")
json.dump(edits, open("edits/ProfileSchema.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
