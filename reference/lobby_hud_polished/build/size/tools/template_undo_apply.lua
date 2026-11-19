-- Undoes template_fix.lua (2026-11-03 LobbyHUD size pass) on StarterGui.UI.LobbyScreen: removes the size switches
-- (the binders fall back to 1 = the Figma size) and puts each leaderboard bar's SliceCenter back from its
-- SliceCenterBefore attribute. The code (HudPolished / HudCorner with the switches) can stay: at 1 it lays out as before.
-- DRY = true only reports.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local KEYS = { "HotbarSize", "SpawnSize", "PartySize", "PlayersSize", "TopBarSize", "SizeNote" }
local plan, bars = {}, {}
for _, key in KEYS do
	if gui:GetAttribute(key) ~= nil then
		table.insert(plan, "remove " .. key .. " (" .. tostring(gui:GetAttribute(key)) .. ")")
	end
end
for _, d in gui:GetDescendants() do
	local before = d:GetAttribute("SliceCenterBefore")
	if d:IsA("ImageLabel") and type(before) == "string" then
		local a, b, c, e = string.match(before, "^(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)$")
		assert(a ~= nil, d:GetFullName() .. " SliceCenterBefore is not x,y,x,y")
		table.insert(bars, { Inst = d, To = Rect.new(tonumber(a), tonumber(b), tonumber(c), tonumber(e)) })
		table.insert(plan, d:GetFullName() .. " SliceCenter -> " .. before)
	end
end
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording("LobbyHUD size pass undo")
local ok, err = pcall(function()
	for _, key in KEYS do
		gui:SetAttribute(key, nil)
	end
	for _, b in bars do
		b.Inst.SliceCenter = b.To
		b.Inst:SetAttribute("SliceCenterBefore", nil)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "undone:\n" .. table.concat(plan, "\n")
