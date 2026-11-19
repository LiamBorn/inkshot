--!nocheck
-- GameplayNew rollback (2026-10-14): the parked V1 HUD back as the live StarterGui.UI.GameplayHUDScreen; the GameplayNew
-- template back to StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew; the quest banner's CoverParts back. No code change:
-- MatchHud binds GameplayNew only on a Layout = "GameplayNew" template.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local parked = drafts:FindFirstChild("GameplayHUDScreen_PreGameplayNew")
local quest = UI:FindFirstChild("QuestCompletedScreen")
if not (live and live:GetAttribute("Layout") == "GameplayNew") then return "the live HUD is not GameplayNew: nothing to roll back" end
if not parked then return "no Drafts.GameplayHUDScreen_PreGameplayNew" end
if drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") then return "Drafts.GameplayHUDScreen_GameplayNew exists: rename it first" end
local rec = CHS:TryBeginRecording("GameplayNew rollback")
local ok, err = pcall(function()
	live.Name = "GameplayHUDScreen_GameplayNew"
	live.Parent = drafts
	parked.Name = "GameplayHUDScreen"
	parked:SetAttribute("Note", nil)
	parked.Parent = UI
	if quest and quest:GetAttribute("CoverPartsV1") then
		quest:SetAttribute("CoverParts", quest:GetAttribute("CoverPartsV1"))
		quest:SetAttribute("CoverPartsV1", nil)
	end
end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "FAILED: " .. tostring(err) end
return "rolled back: the V1 HUD is live again"
