-- RETIRED 2026-11-18: the user had the parked FinalWeapons frame (Drafts.WeaponsScreen_FinalV3) deleted
-- (build/delete_finalv3.lua), so this script now stops at its first check ("NOTHING CHANGED: ... is missing"). To go back,
-- bring the frame back first (Ctrl+Z in the same Studio session, or from an older version in the place's Version History).
-- rollback.lua — undoes swap.lua (WEAPONS / Weapon Loadout, 2026-11-17; record build/CHANGES.md). No code change: the
-- WeaponsScreen dispatcher binds whatever template is live (Design "Final" -> WeaponsScreenFinal).
--   StarterGui.UI.WeaponsScreen (Design "Loadout")   -> StarterGui.UI.Drafts.WeaponsScreen_LoadoutLive
--   StarterGui.UI.Drafts.WeaponsScreen_FinalV3       -> StarterGui.UI.WeaponsScreen
--   EquipController's BlankJoin back to what it was (BlankJoinBefore)
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "no StarterGui.UI")
local Drafts = UI:FindFirstChild("Drafts")
local live = UI:FindFirstChild("WeaponsScreen")
local parked = Drafts and Drafts:FindFirstChild("WeaponsScreen_FinalV3")
local problems = {}
if live == nil or live:GetAttribute("Design") ~= "Loadout" then
	table.insert(problems, "UI.WeaponsScreen is not the Weapon Loadout screen")
end
if parked == nil or parked:GetAttribute("Design") ~= "Final" then
	table.insert(problems, "Drafts.WeaponsScreen_FinalV3 (the FinalWeapons screen) is missing")
end
if Drafts and Drafts:FindFirstChild("WeaponsScreen_LoadoutLive") ~= nil then
	table.insert(problems, "Drafts.WeaponsScreen_LoadoutLive exists already")
end
if #problems > 0 then
	return "NOTHING CHANGED:\n" .. table.concat(problems, "\n")
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS: back to FinalWeapons")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "WeaponsScreen_LoadoutLive"
	live.Parent = Drafts
	parked:SetAttribute("Parked", nil)
	parked.Name = "WeaponsScreen"
	parked.Parent = UI
	local equip = game:GetService("StarterPlayer"):FindFirstChild("EquipController", true)
	if equip ~= nil and equip:GetAttribute("BlankJoinBefore") ~= nil then
		equip:SetAttribute("BlankJoin", equip:GetAttribute("BlankJoinBefore"))
		equip:SetAttribute("BlankJoinBefore", nil)
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then "rolled back: UI.WeaponsScreen is the FinalWeapons screen again" else "FAILED: " .. tostring(err)
