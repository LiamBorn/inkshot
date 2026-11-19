-- (2026-11-03) the user: "make it so that the bottom middle buttons only appear hovering when a player clicks on them or
-- hovers over the button they want to click. Right now the loadout just stays hovering": StarterGui.UI.LobbyScreen
-- LitRest "Loadout" (D1) -> "None" (HudPolished: nothing lit at rest). The old value stays in LitRestBefore.
-- Undo: set LitRest back to "Loadout" (or run lit_rest_undo.lua). DRY = true only reports.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "LitRest " .. tostring(gui:GetAttribute("LitRest")) .. " -> None"
if DRY then
	return "DRY RUN ok: " .. line
end
local rec = CHS:TryBeginRecording("LobbyHUD LitRest None")
local ok, err = pcall(function()
	if gui:GetAttribute("LitRestBefore") == nil then
		gui:SetAttribute("LitRestBefore", gui:GetAttribute("LitRest"))
	end
	gui:SetAttribute("LitRest", "None")
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "applied: " .. line
