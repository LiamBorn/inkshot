--!nocheck
-- GameplayHUDNew rollback (2026-10-16): the parked GameplayNew HUD back as the live StarterGui.UI.GameplayHUDScreen; the
-- GameplayHUDNew template back to StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew; the quest banner's CoverParts back.
-- No code change: MatchHud binds GameplayHUDNew only on a Layout = "GameplayHUDNew" template (GameplayNew on
-- "GameplayNew"). Gameplay switches (separate): SpecialConfig.Lock.UseSeconds = 5, SubWeaponConfig.GrenadeCooldown = 0,
-- InputConfig attribute HudNewInput = false, CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint = false.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local parked = drafts:FindFirstChild("GameplayHUDScreen_GameplayNew")
local quest = UI:FindFirstChild("QuestCompletedScreen")
if not (live and live:GetAttribute("Layout") == "GameplayHUDNew") then return "the live HUD is not GameplayHUDNew: nothing to roll back" end
if not parked then return "no Drafts.GameplayHUDScreen_GameplayNew" end
if drafts:FindFirstChild("GameplayHUDScreen_HUDNew") then return "Drafts.GameplayHUDScreen_HUDNew exists: rename it first" end
local rec = CHS:TryBeginRecording("GameplayHUDNew rollback")
local ok, err = pcall(function()
	live.Name = "GameplayHUDScreen_HUDNew"
	live.Parent = drafts
	parked.Name = "GameplayHUDScreen"
	parked:SetAttribute("Note", nil)
	parked.Parent = UI
	if quest and quest:GetAttribute("CoverPartsGameplayNew") then
		quest:SetAttribute("CoverParts", quest:GetAttribute("CoverPartsGameplayNew"))
		quest:SetAttribute("CoverPartsGameplayNew", nil)
	end
end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "FAILED: " .. tostring(err) end
return "rolled back: the GameplayNew HUD is live again"
