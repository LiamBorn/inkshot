-- LobbyHUD size pass (2026-11-03; reference/lobby_hud_polished/build/size/CHANGES.md) on the LIVE template
-- StarterGui.UI.LobbyScreen (Version "LobbyHUDNewPolished"):
--   1. the size switches (1 = the Figma size): HotbarSize / SpawnSize / PartySize 1.25 (HudPolished),
--      PlayersSize 1.3 + TopBarSize 1.25 (HudCorner; the status line follows the top bar)
--   2. the leaderboard bars' 9-slice also slices the top and bottom of the art: with SliceCenter rows 0..88 Roblox drew
--      the bar ~4 px (at 640 px tall) below its box, so every name and number sat high in its row
-- DRY = true only checks and reports. Undo: template_undo.lua (puts back the values this records in the Before attribute).
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local players = gui.Screen:FindFirstChild("Players")
assert(players ~= nil, "no Screen.Players")
local SIZES = { HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25, PlayersSize = 1.3, TopBarSize = 1.25 }
local BAR = Rect.new(32, 30, 522, 58)
local YOU = Rect.new(32, 30, 666, 62)
local bars = {}
for i = 1, 5 do
	local bar = players:FindFirstChild("Slot" .. i) and players["Slot" .. i]:FindFirstChild("Bar")
	assert(bar ~= nil and bar:IsA("ImageLabel") and bar.ScaleType == Enum.ScaleType.Slice, "Slot" .. i .. ".Bar is not a 9-slice ImageLabel")
	table.insert(bars, { Inst = bar, To = BAR })
end
local you = players:FindFirstChild("YouBar")
assert(you ~= nil and you:IsA("ImageLabel") and you.ScaleType == Enum.ScaleType.Slice, "YouBar is not a 9-slice ImageLabel")
table.insert(bars, { Inst = you, To = YOU })

local plan = {}
for key, value in SIZES do
	table.insert(plan, string.format("%s %s -> %s", key, tostring(gui:GetAttribute(key)), tostring(value)))
end
for _, b in bars do
	table.insert(plan, string.format("%s SliceCenter %s -> %s", b.Inst:GetFullName(), tostring(b.Inst.SliceCenter), tostring(b.To)))
end
table.sort(plan)
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording("LobbyHUD size pass")
local ok, err = pcall(function()
	for key, value in SIZES do
		gui:SetAttribute(key, value)
	end
	gui:SetAttribute("SizeNote", "2026-11-03 size pass (reference/lobby_hud_polished/build/size/CHANGES.md): <Name>Size 1 = the Figma size; HudPolished: Hotbar / Spawn / Party, HudCorner: Players / TopBar (the status line follows the top bar)")
	for _, b in bars do
		local s = b.Inst.SliceCenter
		b.Inst:SetAttribute("SliceCenterBefore", string.format("%d,%d,%d,%d", s.Min.X, s.Min.Y, s.Max.X, s.Max.Y))
		b.Inst.SliceCenter = b.To
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "applied:\n" .. table.concat(plan, "\n")
