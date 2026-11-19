-- Teleporting InkShot go-live: the InkShot template becomes StarterGui.UI.StageMapScreen; the Teleporting design
-- (Figma 493:875) is parked as Drafts.StageMapScreen_Teleporting. The binder and MapController feature-detect the
-- design, so this is the whole swap (rollback.lua reverses it). (2026-10-16, reference/teleport_inkshot/build)
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local live = ui:FindFirstChild("StageMapScreen")
local new = ui.Drafts:FindFirstChild("StageMapScreen_InkShot")
assert(live and string.find(tostring(live:GetAttribute("Figma")), "493:875", 1, true), "live StageMapScreen is not the Teleporting design")
assert(new and new:GetAttribute("Version") == "TeleportingInkShot", "Drafts.StageMapScreen_InkShot missing")
assert(ui.Drafts:FindFirstChild("StageMapScreen_Teleporting") == nil, "Drafts.StageMapScreen_Teleporting already exists")
local rec = CHS:TryBeginRecording("Teleporting InkShot swap")
local enabled = live.Enabled
live.Name = "StageMapScreen_Teleporting"
live.Enabled = false
live.Parent = ui.Drafts
new.Name = "StageMapScreen"
new.Enabled = enabled
new.Parent = ui
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "swapped: live = " .. tostring(ui.StageMapScreen:GetAttribute("Figma")) .. "; parked = Drafts.StageMapScreen_Teleporting"
