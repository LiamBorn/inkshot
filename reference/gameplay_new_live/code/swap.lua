--!nocheck
-- GameplayNew swap (2026-10-14): the GameplayNew template becomes the live StarterGui.UI.GameplayHUDScreen; the V1 HUD is
-- parked as StarterGui.UI.Drafts.GameplayHUDScreen_PreGameplayNew (rollback: rollback.lua). The quest banner covers the
-- new top (CoverParts). Checks everything first; changes nothing unless every check passes.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local new = drafts:FindFirstChild("GameplayHUDScreen_GameplayNew")
local quest = UI:FindFirstChild("QuestCompletedScreen")
if not (live and live:IsA("ScreenGui")) then return "no live GameplayHUDScreen" end
if live:GetAttribute("Layout") == "GameplayNew" then return "already swapped" end
if not (new and new:IsA("ScreenGui") and new:GetAttribute("Layout") == "GameplayNew") then return "no Drafts.GameplayHUDScreen_GameplayNew" end
if drafts:FindFirstChild("GameplayHUDScreen_PreGameplayNew") then return "Drafts.GameplayHUDScreen_PreGameplayNew already exists" end
local rec = CHS:TryBeginRecording("GameplayNew swap")
local ok, err = pcall(function()
	live.Name = "GameplayHUDScreen_PreGameplayNew"
	live:SetAttribute("Note", "V1 match HUD parked 2026-10-14 by the GameplayNew swap (reference/gameplay_new_live/CHANGES.md); rollback.lua puts it back")
	live.Parent = drafts
	new.Name = "GameplayHUDScreen"
	new.Enabled = false
	new.Parent = UI
	if quest then
		quest:SetAttribute("CoverPartsV1", quest:GetAttribute("CoverParts"))
		quest:SetAttribute("CoverParts", "Top.TopBar, Top.Roster, Top.Score, Top.Clock, Top.GameInfo, Top.Ally, Top.Enemy")
	end
end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "FAILED: " .. tostring(err) end
return "swapped: live GameplayHUDScreen = GameplayNew (" .. #new:GetDescendants() .. " descendants); V1 parked in Drafts"
