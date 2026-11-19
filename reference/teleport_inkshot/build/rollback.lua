-- Teleporting InkShot rollback: the Teleporting design (493:875) goes back live; the InkShot template is parked as
-- Drafts.StageMapScreen_InkShot. No code change needed (the binder and MapController feature-detect the design).
-- Optional, for the old motion too: MapController.MapCamera Look.Style = "Lean" and InputConfig Map Kind = "Hold"
-- (see build/camera-input/CHANGES.md).
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local live = ui:FindFirstChild("StageMapScreen")
local old = ui.Drafts:FindFirstChild("StageMapScreen_Teleporting")
assert(live and live:GetAttribute("Version") == "TeleportingInkShot", "live StageMapScreen is not the InkShot design")
assert(old, "Drafts.StageMapScreen_Teleporting missing")
local rec = CHS:TryBeginRecording("Teleporting InkShot rollback")
local enabled = live.Enabled
live.Name = "StageMapScreen_InkShot"
live.Enabled = false
live.Parent = ui.Drafts
old.Name = "StageMapScreen"
old.Enabled = enabled
old.Parent = ui
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "rolled back: live = " .. tostring(ui.StageMapScreen:GetAttribute("Figma"))
