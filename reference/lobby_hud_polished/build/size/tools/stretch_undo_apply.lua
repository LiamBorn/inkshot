-- Undoes stretch_fix.lua (2026-11-03): each leaderboard bar gets back the ScaleType kept in ScaleTypeBefore (Slice).
-- template_undo.lua then also puts back the original SliceCenter. DRY = true only reports.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local plan, todo = {}, {}
for _, d in gui:GetDescendants() do
	local before = d:GetAttribute("ScaleTypeBefore")
	if d:IsA("ImageLabel") and type(before) == "string" then
		local value = (Enum.ScaleType :: any)[before]
		assert(value ~= nil, d:GetFullName() .. ": unknown ScaleTypeBefore " .. before)
		table.insert(todo, { Inst = d, To = value })
		table.insert(plan, d:GetFullName() .. " ScaleType -> " .. before)
	end
end
if DRY then
	return "DRY RUN ok:\n" .. table.concat(plan, "\n")
end
local rec = CHS:TryBeginRecording("LobbyHUD leaderboard bars: Stretch undo")
local ok, err = pcall(function()
	for _, item in todo do
		item.Inst.ScaleType = item.To
		item.Inst:SetAttribute("ScaleTypeBefore", nil)
		item.Inst:SetAttribute("Note", "dark row bar, 9-slice: SliceScale = AbsoluteSize.Y / SliceHeight")
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "undone:\n" .. table.concat(plan, "\n")
