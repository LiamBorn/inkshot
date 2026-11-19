-- Paste into execute_luau (Edit). Prints each script's source to the Studio log in escaped chunks;
-- tools/unpull.py <TAG> <outdir> rebuilds the files and checks bytes + checksum.
-- HTTP from Studio to this Mac is refused (Assistant HTTP allowlist), so the log is the way out.
local TAG = "R4PULL1"
local PATHS = {
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesMinimal",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Hud",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Dummies",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMotion",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LoadoutStage",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5",
	"StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleText",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.DiagnosticsController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.ShopModel",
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
return table.concat(done, "\n")
