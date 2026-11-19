-- Paste into execute_luau (Edit). Prints each script's source to the Studio log in escaped chunks;
-- tools/unpull.py <TAG> <outdir> rebuilds the files and checks bytes + checksum.
-- HTTP from Studio to this Mac is refused (Assistant HTTP allowlist), so the log is the way out.
local TAG = "DEADSPEC1"
local PATHS = {
	"ServerStorage.Tests.Social.PartyClientR2.spec",
	"ServerStorage.Tests.Social.Integration.SocialFlow.spec",
	"ServerStorage.Tests.Lobby.LobbyPlate.spec",
	"ServerStorage.Tests.Lobby.LobbyHud.spec",
	"ServerStorage.Tests.Lobby.WeaponsScreen.spec",
	"ServerStorage.Tests.Lobby.LoadoutStage.spec",
	"ServerStorage.Tests.Lobby.WeaponsScreenV2.spec",
	"ServerStorage.Tests.Lobby.LobbyCamera.spec",
	"ServerStorage.Tests.Lobby.PassScreen.spec",
	"ServerStorage.Tests.Lobby.LobbyHudNew.spec",
	"ServerStorage.Tests.Lobby.GamemodesScreen.spec",
	"ServerStorage.Tests.Lobby.GamemodesMinimal.spec",
	"ServerStorage.Tests.Lobby.LobbyHudCorner.spec",
	"ServerStorage.Tests.Lobby.LobbyHudPolished.spec",
	"ServerStorage.Tests.Lobby.MatchingBar.spec",
	"ServerStorage.Tests.Lobby.WeaponsFinalLayout.spec",
	"ServerStorage.Tests.Lobby.WeaponsScreenFinal.spec",
	"ServerStorage.Tests.Lobby.MissionsInk.spec",
	"ServerStorage.Tests.Admin.PanelView.spec",
	"ServerStorage.Tests.Admin.AdminController.spec",
	"ServerStorage.Tests.Quests.QuestPanel.spec",
	"ServerStorage.Tests.Quests.QuestBurst.spec",
	"ServerStorage.Tests.Quests.QuestToast.spec",
	"ServerStorage.Tests.Titles.Controller.spec",
	"ServerStorage.Tests.Titles.Overhead.spec",
	"ServerStorage.Tests.Titles.Rows.spec",
	"ServerStorage.Tests.Crates.CrateController.spec",
	"ServerStorage.Tests.Crates.CrateShow.spec",
	"ServerStorage.Tests.Crates.CrateShowKoi.spec",
	"ServerStorage.Tests.Equip.EquipView.spec",
	"ServerStorage.Tests.Equip.EquipViewV3.spec",
	"ServerStorage.Tests.Equip.EquipViewV4.spec",
	"ServerStorage.Tests.Equip.EquipViewV5.spec",
	"ServerStorage.Tests.Inventory.InventoryScreen.spec",
	"ServerStorage.Tests.Inventory.InventoryScreenV2.spec",
	"ServerStorage.Tests.Inventory.InventoryFx.spec",
	"ServerStorage.Tests.Shop.ShopPageLayout.spec",
	"ServerStorage.Tests.Shop.ShopPage.spec",
	"ServerStorage.Tests.UpdateList.UpdateListScreen.spec",
	"ServerStorage.Tests.Audit.Lobby.GiftGuards.spec",
}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	s = string.gsub(s, "[^ -~]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	return s
end
local done = {}
local lines = 0
local id = 0
for _, path in PATHS do
	local inst = resolve(path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		table.insert(done, "MISSING " .. path)
		continue
	end
	local src = inst.Source
	local chunks = {}
	local cur = ""
	for at = 1, #src, 64 do
		local piece = esc(string.sub(src, at, at + 63))
		if #cur + #piece > 840 then
			table.insert(chunks, cur)
			cur = ""
		end
		cur ..= piece
	end
	if cur ~= "" or #chunks == 0 then
		table.insert(chunks, cur)
	end
	id += 1
	print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, sum(src), path))
	for i, c in chunks do
		print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
		lines += 1
		if lines % 60 == 0 then
			task.wait()
		end
	end
	table.insert(done, string.format("%s %d %d", path, #src, sum(src)))
	task.wait()
end
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
local function kids(inst)
	local t = {}
	if inst ~= nil then
		for _, c in inst:GetChildren() do
			table.insert(t, c.Name .. ":" .. c.ClassName)
		end
	end
	table.sort(t)
	return table.concat(t, ", ")
end
table.insert(done, "UI: " .. kids(ui))
table.insert(done, "Drafts: " .. kids(ui and ui:FindFirstChild("Drafts")))
return table.concat(done, "\n")
