local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.UIKit["Contracts.spec"]
local src = m.Source
if #src ~= 25274 or sum(src) ~= 2000352646 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	RequestStorePurchase = { Owner = "StoreService", Payload = "StorePurchaseRequest" },
	-- (2026-10-13, weapons screen build, helper S) the passives of one weapon and the NEW badges seen]====], [====[	RequestStorePurchase = { Owner = "StoreService", Payload = "StorePurchaseRequest" },
	-- (2026-11-11, Shop v2, shop2-server) the Shop gift picker: which players in this server own the item (read-only)
	RequestGiftCheck = { Owner = "StoreService", Payload = "GiftCheckRequest" },
	-- (2026-10-13, weapons screen build, helper S) the passives of one weapon and the NEW badges seen]====] },
{ [====[			end
			t.expect(#names).toBe(18) -- (weapons screen build) + RequestSetPassives, RequestMarkSeen; (Inventory build) + RequestOpenCrate, RequestUseItem; (Equip frame v2) + RequestEquipLoadout; (2026-10-30, Lobby Minimal W3) + RequestWearSkin; (2026-11-04, Missions build) + RequestClaimMission, RequestMissionsReset; (2026-11-08, FinalWeapons FAVORITE) + RequestSetFavorite; (2026-11-11, FinalInventory pages build) + RequestEquipTitle
			local services = ServerScriptService.Server.Services]====], [====[			end
			t.expect(#names).toBe(19) -- (weapons screen build) + RequestSetPassives, RequestMarkSeen; (Inventory build) + RequestOpenCrate, RequestUseItem; (Equip frame v2) + RequestEquipLoadout; (2026-10-30, Lobby Minimal W3) + RequestWearSkin; (2026-11-04, Missions build) + RequestClaimMission, RequestMissionsReset; (2026-11-08, FinalWeapons FAVORITE) + RequestSetFavorite; (2026-11-11, FinalInventory pages build) + RequestEquipTitle; (2026-11-11, Shop v2) + RequestGiftCheck
			local services = ServerScriptService.Server.Services]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 25510 or sum(src) ~= 2367758726 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
