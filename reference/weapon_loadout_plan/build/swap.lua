-- swap.lua — WEAPONS (Weapon Loadout) go-live, 2026-11-17; record reference/weapon_loadout_plan/build/CHANGES.md.
-- The user: "Make sure to remove the current Weapon Loadout frame and replace it with the new one".
--   StarterGui.UI.WeaponsScreen (the FinalWeapons screen, Design "Final")  -> parked as StarterGui.UI.Drafts.WeaponsScreen_FinalV3
--   StarterGui.UI.Drafts.WeaponsScreen_LoadoutLive (Design "Loadout")      -> StarterGui.UI.WeaponsScreen (same name: Keys,
--                                                                             ScreenPolicy and the screen counts stay valid)
--   D9: EquipController's BlankJoin = false (the join / prematch loadout picker opens on your saved loadout, so a lobby
--   EQUIP shows from the first spawn). rollback.lua undoes all three. Checks first: nothing changes unless all pass.
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "no StarterGui.UI")
local Drafts = UI:FindFirstChild("Drafts")
assert(Drafts, "no StarterGui.UI.Drafts")
local live = UI:FindFirstChild("WeaponsScreen")
local new = Drafts:FindFirstChild("WeaponsScreen_LoadoutLive")
local problems = {}
if live == nil or not live:IsA("ScreenGui") then
	table.insert(problems, "UI.WeaponsScreen is missing")
elseif live:GetAttribute("Design") ~= "Final" or live:FindFirstChild("Final") == nil then
	table.insert(problems, "UI.WeaponsScreen is not the FinalWeapons screen (Design " .. tostring(live:GetAttribute("Design")) .. ")")
end
if new == nil or not new:IsA("ScreenGui") then
	table.insert(problems, "Drafts.WeaponsScreen_LoadoutLive is missing")
elseif new:GetAttribute("Design") ~= "Loadout" or new:GetAttribute("Version") ~= "WeaponLoadout" then
	table.insert(problems, "Drafts.WeaponsScreen_LoadoutLive is not the Weapon Loadout template")
end
if Drafts:FindFirstChild("WeaponsScreen_FinalV3") ~= nil then
	table.insert(problems, "Drafts.WeaponsScreen_FinalV3 exists already")
end
local equip = game:GetService("StarterPlayer"):FindFirstChild("EquipController", true)
if equip == nil then
	table.insert(problems, "EquipController is missing")
end
if #problems > 0 then
	return "NOTHING CHANGED:\n" .. table.concat(problems, "\n")
end

local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS: Weapon Loadout live")
local ok, err = pcall(function()
	-- the live ScreenGui's settings carry over (ScreenPolicy sets DisplayOrder 41 at runtime)
	for _, prop in { "DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "ClipToDeviceSafeArea", "SafeAreaCompatibility" } do
		pcall(function()
			new[prop] = live[prop]
		end)
	end
	new.Enabled = false
	live.Enabled = false
	live:SetAttribute("Parked", "2026-11-17: replaced by the Weapon Loadout frame (NewInkShot 2214:919); build/rollback.lua brings it back")
	live.Name = "WeaponsScreen_FinalV3"
	live.Parent = Drafts
	new.Name = "WeaponsScreen"
	new:SetAttribute("Swapped", "2026-11-17")
	new.Parent = UI
	equip:SetAttribute("BlankJoinBefore", equip:GetAttribute("BlankJoin"))
	equip:SetAttribute("BlankJoin", false)
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "FAILED (recording cancelled): " .. tostring(err)
end
local now = UI:FindFirstChild("WeaponsScreen")
return string.format("live: %s (Design %s, Version %s) | parked: %s | EquipController.BlankJoin = %s (was %s)",
	now:GetFullName(), tostring(now:GetAttribute("Design")), tostring(now:GetAttribute("Version")),
	Drafts.WeaponsScreen_FinalV3:GetFullName(), tostring(equip:GetAttribute("BlankJoin")), tostring(equip:GetAttribute("BlankJoinBefore")))
