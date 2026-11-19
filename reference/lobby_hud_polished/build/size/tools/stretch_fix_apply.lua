-- LobbyHUD size pass, follow-up (2026-11-03; build/size/CHANGES.md "Creased bar ends"): the six leaderboard bars
-- (Players.Slot1-5.Bar, Players.YouBar) become plain stretched pictures. As 9-slices they either drew ~4 px low (no
-- top / bottom slice) or, sliced top and bottom, broke their slanted left ends into steps where the slices meet (Roblox
-- snaps each slice to whole pixels). HudCorner always scales these bars evenly (bar, its slot and your white bar keep
-- the art's shape), so Stretch draws them exactly as Figma. Each bar keeps its old ScaleType in ScaleTypeBefore.
-- DRY = true only checks. Undo: stretch_undo.lua.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local players = gui.Screen:FindFirstChild("Players")
assert(players ~= nil, "no Screen.Players")
local bars = { players:FindFirstChild("YouBar") }
for i = 1, 5 do
	local slot = players:FindFirstChild("Slot" .. i)
	table.insert(bars, if slot ~= nil then slot:FindFirstChild("Bar") else nil)
end
assert(#bars == 6, "a leaderboard bar is missing")
local plan = {}
for _, bar in bars do
	assert(bar:IsA("ImageLabel"), bar:GetFullName() .. " is not an ImageLabel")
	table.insert(plan, string.format("%s ScaleType %s -> Stretch", bar:GetFullName(), bar.ScaleType.Name))
end
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording("LobbyHUD leaderboard bars: Stretch")
local ok, err = pcall(function()
	for _, bar in bars do
		if bar:GetAttribute("ScaleTypeBefore") == nil then
			bar:SetAttribute("ScaleTypeBefore", bar.ScaleType.Name)
		end
		bar.ScaleType = Enum.ScaleType.Stretch
		bar:SetAttribute("Note", "(2026-11-03) a plain stretched picture: HudCorner scales it evenly, so it draws exactly as Figma; as a 9-slice it drew low / creased its slanted end (build/size/CHANGES.md)")
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "applied:\n" .. table.concat(plan, "\n")
