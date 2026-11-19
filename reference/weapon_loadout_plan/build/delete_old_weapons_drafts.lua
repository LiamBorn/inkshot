-- delete_old_weapons_drafts.lua — 2026-11-18, the user ("Yes, delete them", after the FinalWeapons frame went): removes the
-- seven older parked Weapons frames from StarterGui.UI.Drafts (record build/CHANGES.md). Kept: WeaponsScreen_Loadout (the
-- live frame's raw import), the WeaponShop* drafts and WeaponsFrameSettingsScreen_Import (other screens). Only
-- WeaponsScreen.spec still bound one (WeaponsScreen_Temp); it already skips without it, so only its skip text changes.
-- Every check first; nothing changes unless all pass. One ChangeHistory recording (Ctrl+Z in Studio restores it all).
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function count(s, sub)
	local n, i = 0, 1
	while true do
		local a, b = string.find(s, sub, i, true)
		if a == nil then return n end
		n += 1
		i = b + 1
	end
end
local NAMES = {
	"WeaponsScreen_Temp", -- 2026-10-13 temp WEAPONS frame
	"WeaponsScreen_Import_Loadout1015", -- 2026-10-15 InkShot Loadout import
	"WeaponsScreen_Import", -- 2026-11-04 FinalWeapons raw import
	"WeaponsScreen_FinalV1", -- FinalWeapons as of 2026-11-05
	"WeaponsScreen_V3", -- FinalWeapons rework draft, 2026-11-08
	"WeaponsScreen_FinalV2", -- FinalWeapons as of 2026-11-08
	"WeaponsScreen_V4", -- FinalWeapons update draft, 2026-11-10
}
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI and UI:FindFirstChild("Drafts")
local live = UI and UI:FindFirstChild("WeaponsScreen")
if Drafts == nil or live == nil or live:GetAttribute("Design") ~= "Loadout" then
	return "NOTHING CHANGED: UI.WeaponsScreen is not the Weapon Loadout screen (or no Drafts)"
end
local targets = {}
for _, name in NAMES do
	local found = {}
	for _, c in Drafts:GetChildren() do
		if c.Name == name then table.insert(found, c) end
	end
	if #found ~= 1 then return "NOTHING CHANGED: Drafts." .. name .. " found " .. #found .. " times" end
	local g = found[1]
	if not g:IsA("ScreenGui") or g == live or g:IsDescendantOf(live) or g.Enabled then
		return "NOTHING CHANGED: Drafts." .. name .. " is not a disabled parked ScreenGui"
	end
	table.insert(targets, { g, #g:GetDescendants() })
end
for _, keep in { "WeaponsScreen_Loadout" } do
	if Drafts:FindFirstChild(keep) == nil then return "NOTHING CHANGED: Drafts." .. keep .. " (to keep) is missing" end
end
local spec = game:GetService("ServerStorage").Tests.Lobby:FindFirstChild("WeaponsScreen.spec")
if spec == nil then return "NOTHING CHANGED: no Tests.Lobby.WeaponsScreen.spec" end
local OLD = "\"WEAPONS screen (StarterGui.UI.WeaponsScreen is not in this place)\""
local NEW = "\"the temp WEAPONS frame (Drafts.WeaponsScreen_Temp was deleted 2026-11-18)\""
local src = spec.Source
if count(src, OLD) ~= 1 then return "NOTHING CHANGED: WeaponsScreen.spec has the skip text " .. count(src, OLD) .. " times" end
local a, b = string.find(src, OLD, 1, true)
local patched = string.sub(src, 1, a - 1) .. NEW .. string.sub(src, b + 1)
if loadstring(patched) == nil then return "NOTHING CHANGED: WeaponsScreen.spec would not compile" end
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS: delete the seven older parked Weapons frames")
local report = {}
local ok, err = pcall(function()
	local updated = pcall(function() SES:UpdateSourceAsync(spec, function() return patched end) end)
	if not updated or spec.Source ~= patched then spec.Source = patched end
	local back = spec.Source
	table.insert(report, string.format("WeaponsScreen.spec: %d / %d -> %d / %d %s", #src, sum(src), #back, sum(back), if back == patched then "ok" else "MISMATCH"))
	for _, x in targets do
		x[1].Parent = nil
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then return "FAILED (recording cancelled): " .. tostring(err) end
local total = 0
for i, x in targets do
	total += x[2]
	table.insert(report, string.format("deleted Drafts.%s (%d descendants); still there: %s", NAMES[i], x[2], tostring(Drafts:FindFirstChild(NAMES[i]) ~= nil)))
end
table.insert(report, "total " .. total .. " descendants; Drafts.WeaponsScreen_Loadout kept: " .. tostring(Drafts:FindFirstChild("WeaponsScreen_Loadout") ~= nil))
return table.concat(report, "\n")
