--!nocheck
-- GameplayHUDNew swap (2026-10-16): the GameplayHUDNew template becomes the live StarterGui.UI.GameplayHUDScreen; the
-- GameplayNew HUD is parked as StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew (rollback: rollback.lua). The quest
-- banner covers the new top (CoverParts; the GameplayNew value is kept in CoverPartsGameplayNew). Checks everything first
-- (the ScreenGui settings and switch attributes must match the live HUD's); changes nothing unless every check passes.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("GameplayHUDScreen")
local new = drafts:FindFirstChild("GameplayHUDScreen_HUDNew")
local quest = UI:FindFirstChild("QuestCompletedScreen")
if not (live and live:IsA("ScreenGui")) then return "no live GameplayHUDScreen" end
if live:GetAttribute("Layout") == "GameplayHUDNew" then return "already swapped" end
if live:GetAttribute("Layout") ~= "GameplayNew" then return "the live HUD is not GameplayNew: " .. tostring(live:GetAttribute("Layout")) end
if not (new and new:IsA("ScreenGui") and new:GetAttribute("Layout") == "GameplayHUDNew") then return "no Drafts.GameplayHUDScreen_HUDNew" end
if drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") then return "Drafts.GameplayHUDScreen_GameplayNew already exists" end
local diffs = {}
for _, prop in { "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "DisplayOrder", "Enabled" } do
	if live[prop] ~= new[prop] then
		table.insert(diffs, prop .. " " .. tostring(live[prop]) .. " vs " .. tostring(new[prop]))
	end
end
for key, value in live:GetAttributes() do
	if key ~= "Layout" and key ~= "Version" and key ~= "FigmaNode" and new:GetAttribute(key) ~= value then
		table.insert(diffs, "attribute " .. key)
	end
end
if #diffs > 0 then return "settings differ: " .. table.concat(diffs, "; ") end
local rec = CHS:TryBeginRecording("GameplayHUDNew swap")
local ok, err = pcall(function()
	live.Name = "GameplayHUDScreen_GameplayNew"
	live:SetAttribute("Note", "GameplayNew match HUD parked 2026-10-16 by the GameplayHUDNew swap (reference/gameplay_hud_new/build/lead/CHANGES.md); rollback.lua puts it back")
	live.Parent = drafts
	new.Name = "GameplayHUDScreen"
	new.Enabled = false
	new.Parent = UI
	if quest then
		quest:SetAttribute("CoverPartsGameplayNew", quest:GetAttribute("CoverParts"))
		quest:SetAttribute("CoverParts", "Top.TopBar, Top.Roster, Top.Score, Top.Clock, Top.GameInfo, Top.Ally, Top.Enemy, AllyPoints, EnemyPoints, Leading") -- (fix1.lua: the older names kept for the V1-era specs)
	end
end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "FAILED: " .. tostring(err) end
return "swapped: live GameplayHUDScreen = GameplayHUDNew (" .. #new:GetDescendants() .. " descendants); GameplayNew parked in Drafts"
