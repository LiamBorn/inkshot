# INVENTORY tabs build (2026-11-17): the exact-string hunks for the three live scripts this build edits.
# Writes after_<name>.lua and edits_<name>.json (multi_edit's edits) and prints lengths + checksums (h*31+byte mod 2^32).
import json
def ck(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
H = {}
# ---------------------------------------------------------------- the dispatcher: Look = "Tabs" -> InventoryScreenTabs
H['InventoryScreen'] = [(
'''function InventoryScreen.designOf(gui: Instance?): string
	if gui ~= nil and gui:GetAttribute("Look") == "Pages" then''',
'''function InventoryScreen.designOf(gui: Instance?): string
	-- (2026-11-17, INVENTORY tabs build, reference/inventory_v3/build/CHANGES.md) the user's NewInkShot INVENTORY with tabs
	-- (Figma 2214:1093): the ScreenGui has a "Tabs" frame and Look = "Tabs" -> InventoryScreenTabs (checked first; it hides
	-- Screen, Minimal, Final and Pages while bound). Rollback = reference/inventory_v3/build/lead/rollback.lua (Look =
	-- "Pages" with the parked Pages frame back). A missing Tabs frame or binder falls back to Pages, then Final.
	if gui ~= nil and gui:GetAttribute("Look") == "Tabs" then
		local holder = script.Parent
		if gui:FindFirstChild("Tabs") ~= nil and holder ~= nil and holder:FindFirstChild("InventoryScreenTabs") ~= nil then
			return "Tabs"
		end
		if gui:FindFirstChild("Pages") ~= nil and holder ~= nil and holder:FindFirstChild("InventoryScreenPages") ~= nil then
			return "Pages"
		end
		if gui:FindFirstChild("Final") ~= nil then
			return "Final"
		end
	end
	if gui ~= nil and gui:GetAttribute("Look") == "Pages" then'''),
('''-- "Pages" for the FInalInventory pages look (2026-11-11),''', '''-- "Tabs" for the INVENTORY tabs look (2026-11-17), "Pages" for the FInalInventory pages look (2026-11-11),''')]
# ---------------------------------------------------------------- Flow: UNEQUIP's plan
H['Flow'] = [(
'''-- stylua: ignore
local EQUIP_TEXT: { [string]: string } = {''',
'''-- (2026-11-17, INVENTORY tabs build) UNEQUIP: the servers take a worn title off with TitleId = "" and put a skin's gun back
-- on its default look with SkinId = "Default" (both always accepted: TitleCore / SkinWear). Key = the worn card's key (the
-- binder's Feedback answers it); PendingKey = where the controller waits for the answer ("Unequip:Title" /
-- "Unequip:Skin:<gun>": the answer carries TitleId "" / the gun + SkinId "Default"). "NotWorn" = already off.
function Flow.unequipPlan(state: any, kind: any, id: any): (any?, string?)
	local current: any = if type(state) == "table" then state else {}
	if type(id) ~= "string" or id == "" then
		return nil, "Unknown"
	end
	if kind == "Skin" then
		local catalog = (ItemCatalog.Skins :: any)[id]
		if catalog == nil then
			return nil, "Unknown"
		end
		local gun: string = catalog.ItemId
		local worn = if type(current.SkinByGun) == "table" then current.SkinByGun[gun] else nil
		if worn ~= id then
			return nil, "NotWorn"
		end
		return {
			Kind = "Skin",
			Id = "Default",
			Key = Flow.cardKey("Skin", id),
			PendingKey = "Unequip:Skin:" .. gun,
			Gun = gun,
			Remote = "RequestWearSkin",
			Payload = { ItemId = gun, SkinId = "Default" },
			Unequip = true,
		},
			nil
	elseif kind == "Title" then
		if current.EquippedTitle ~= id then
			return nil, "NotWorn"
		end
		return {
			Kind = "Title",
			Id = "",
			Key = Flow.cardKey("Title", id),
			PendingKey = "Unequip:Title",
			Gun = nil,
			Remote = "RequestEquipTitle",
			Payload = { TitleId = "" },
			Unequip = true,
		},
			nil
	end
	return nil, "Unknown"
end

-- stylua: ignore
local EQUIP_TEXT: { [string]: string } = {''')]
# ---------------------------------------------------------------- InventoryController: the Unequip action, its request and answers
H['InventoryController'] = [
('''type PendingEquip = { Kind: string, Id: string, Key: string, Gun: string?, SentAt: number }''',
 '''type PendingEquip = { Kind: string, Id: string, Key: string, Gun: string?, SentAt: number, CardKey: string?, Unequip: boolean? }'''),
('''-- Notify WearSkinResult { ItemId, SkinId, Ok, Reason? } / EquipTitleResult { TitleId, Ok, Reason? }: only answers to''',
'''-- (2026-11-17, INVENTORY tabs build, reference/inventory_v3/build/CHANGES.md) UNEQUIP (the Tabs look's button): a worn
-- skin goes back to its gun's default look (RequestWearSkin { ItemId, SkinId = "Default" }), a worn title comes off
-- (RequestEquipTitle { TitleId = "" }). Answers -> binder:Feedback("Unequipped" | "UnequipRefused", the card's key, notice?).
-- Already off -> "Unequipped" at once, nothing sent. FakeData: a thing only the fake owns comes off locally.
function InventoryController:RequestUnequip(kind: any, id: any): (boolean, string)
	local plan, reason = Flow.unequipPlan(state, kind, id)
	local key = if type(kind) == "string" and type(id) == "string" then Flow.cardKey(kind, id) else nil
	if plan == nil then
		if key ~= nil then
			if reason == "NotWorn" then
				feedback("Unequipped", key, nil)
				return true, "NotWorn"
			end
			feedback("UnequipRefused", key, Flow.equipNotice(kind, reason))
		end
		return false, reason or "Unknown"
	end
	local current = plan :: any
	if pages.Equips[current.PendingKey] ~= nil then
		return false, "Busy" -- a double press: no notice
	end
	if fake ~= nil then
		local fakeOnlyThing = if current.Kind == "Skin" then (synced.Skins or {})[id] == nil else (synced.Titles or {})[id] ~= true
		if fakeOnlyThing then
			note("unequip:" .. current.Key .. ":fake")
			wearLocally(current.Kind, current.Id, current.Gun, true)
			feedback("Unequipped", current.Key, nil)
			return true, "Fake"
		end
	end
	local sent, problem = env.Fire(current.Remote, current.Payload)
	if not sent then
		warnOnce("Fire" .. current.Remote, current.Remote .. " could not be sent: " .. tostring(problem))
		feedback("UnequipRefused", current.Key, Flow.equipNotice(current.Kind, "Unavailable"))
		return false, "Unavailable"
	end
	pages.Equips[current.PendingKey] = {
		Kind = current.Kind,
		Id = current.Id,
		Key = current.PendingKey,
		Gun = current.Gun,
		SentAt = env.Clock(),
		CardKey = current.Key,
		Unequip = true,
	}
	note("unequip:" .. current.Key)
	return true, "Sent"
end

-- Notify WearSkinResult { ItemId, SkinId, Ok, Reason? } / EquipTitleResult { TitleId, Ok, Reason? }: only answers to'''),
('''function InventoryController:HandleEquipResult(kind: string, data: any, text: any): (boolean, string)
	if type(data) ~= "table" then
		return false, "Invalid"
	end
''',
'''function InventoryController:HandleEquipResult(kind: string, data: any, text: any): (boolean, string)
	if type(data) ~= "table" then
		return false, "Invalid"
	end
	-- (2026-11-17, INVENTORY tabs build) an UNEQUIP's answer: TitleId "" / SkinId "Default" (with its gun)
	if (kind == "Title" and data.TitleId == "") or (kind == "Skin" and data.SkinId == "Default") then
		local pk = if kind == "Title" then "Unequip:Title" else "Unequip:Skin:" .. tostring(data.ItemId)
		local waiting = pages.Equips[pk]
		if waiting == nil then
			return false, "Stale"
		end
		pages.Equips[pk] = nil
		pages.LastEquip = data
		if data.Ok == true then
			wearLocally(waiting.Kind, waiting.Id, waiting.Gun)
			feedback("Unequipped", waiting.CardKey or pk, nil)
			return true, "Unequipped"
		end
		feedback("UnequipRefused", waiting.CardKey or pk, Flow.equipNotice(kind, data.Reason, text))
		return true, "Refused"
	end
'''),
('''			pages.Equips[key] = nil
			feedback("EquipRefused", key, Flow.equipNotice(equip.Kind, "Timeout"))''',
'''			pages.Equips[key] = nil
			feedback(if equip.Unequip then "UnequipRefused" else "EquipRefused", equip.CardKey or key, Flow.equipNotice(equip.Kind, "Timeout"))'''),
('''	Equip = function(kind: string, id: string)
		InventoryController:RequestEquip(kind, id)
	end,''',
'''	Equip = function(kind: string, id: string)
		InventoryController:RequestEquip(kind, id)
	end,
	-- (2026-11-17, INVENTORY tabs build) the Tabs look's UNEQUIP (skins back to the gun's default look, titles off)
	Unequip = function(kind: string, id: string)
		InventoryController:RequestUnequip(kind, id)
	end,'''),
]
for name, hunks in H.items():
    src = open(f'before_{name}.lua').read()
    edits = []
    for old, new in hunks:
        assert src.count(old) == 1, (name, src.count(old), old[:70])
        src = src.replace(old, new)
        edits.append({'old_string': old, 'new_string': new})
    open(f'after_{name}.lua', 'w').write(src)
    json.dump(edits, open(f'edits_{name}.json', 'w'), indent=1, ensure_ascii=False)
    b = open(f'before_{name}.lua', 'rb').read(); a = src.encode()
    print(f'{name}: before {len(b)} {ck(b)} -> after {len(a)} {ck(a)}')
