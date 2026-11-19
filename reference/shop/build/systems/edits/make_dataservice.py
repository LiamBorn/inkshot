import json
T = "\t"
edits = []
def e(old, new):
    edits.append({"old": old, "new": new})
# header
e(T + "Remotes: RequestSaveSettings (Net.Server.On + Schema validator), PlayerDataSync (Net.Server.Fire to\n",
  T + "(2026-11-04, Shop build shop-systems, shared with the Missions build) :AddGems(player, amount): the gem balance (profile\n"
  + T + "Gems, additive at v12; ProfileSchema) changes only by DataService/Gems' rule: Gems.add inside an Update mutator, or this\n"
  + T + "one-update wrapper for writers that change nothing else.\n"
  + T + "Remotes: RequestSaveSettings (Net.Server.On + Schema validator), PlayerDataSync (Net.Server.Fire to\n")
# require
e("local ProfileSchema = require(script.ProfileSchema)\n",
  "local ProfileSchema = require(script.ProfileSchema)\n"
  "local Gems = require(script.Gems) -- (2026-11-04, Shop build) the gem balance's write rule\n")
# API
e("-- \"Pending\" until the store is chosen, then \"Mock\" (Studio without DataStore access) or \"DataStore\".\n",
  "--[[\n"
  + T + "(2026-11-04, Shop build shop-systems, shared with the Missions build) Adds `amount` gems to the player's balance (a\n"
  + T + "negative amount spends them) in ONE profile update, by DataService/Gems' rule: a grant is clamped at Gems.Max, a spend\n"
  + T + "larger than the balance is refused \"NotEnough\", a non-whole amount \"BadAmount\"; a refusal changes nothing. Writers\n"
  + T + "that also change their own state (a store receipt, a claimed mission) call Gems.add inside their own Update instead.\n"
  + T + "Does not yield. Returns (true, nil, balance) or (false, reason, balance?).\n"
  + "]]\n"
  + "function DataService:AddGems(player: Player, amount: number): (boolean, string?, number?)\n"
  + T + "local current = manager\n"
  + T + "if current == nil then\n"
  + T + T + "return false, \"NotReady\", nil\n"
  + T + "end\n"
  + T + "local data = current:GetData(player)\n"
  + T + "if data == nil then\n"
  + T + T + "return false, \"NotLoaded\", nil\n"
  + T + "end\n"
  + T + "local allowed, why = Gems.check(data, amount)\n"
  + T + "if not allowed or amount == 0 then\n"
  + T + T + "return allowed, why, Gems.get(data)\n"
  + T + "end\n"
  + T + "local refusal: string? = nil\n"
  + T + "local balance: number? = nil\n"
  + T + "local ok, problem = current:Update(player, function(profile)\n"
  + T + T + "local added, reason = Gems.add(profile, amount)\n"
  + T + T + "refusal = if added then nil else reason\n"
  + T + T + "balance = Gems.get(profile)\n"
  + T + "end)\n"
  + T + "if not ok then\n"
  + T + T + "return false, problem, nil\n"
  + T + "end\n"
  + T + "if refusal ~= nil then\n"
  + T + T + "return false, refusal, balance\n"
  + T + "end\n"
  + T + "return true, nil, balance\n"
  + "end\n"
  + "\n"
  + "-- \"Pending\" until the store is chosen, then \"Mock\" (Studio without DataStore access) or \"DataStore\".\n")
json.dump(edits, open("edits/DataService.json", "w"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
