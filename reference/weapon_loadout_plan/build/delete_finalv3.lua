-- delete_finalv3.lua — 2026-11-18, the user: "Delete the parked old Weapons frame" (record build/CHANGES.md).
-- Removes StarterGui.UI.Drafts.WeaponsScreen_FinalV3 (the FinalWeapons screen parked by swap.lua on 2026-11-17, i.e. the
-- rollback; build/rollback.lua refuses to run without it). The older Weapons specs that bound it would otherwise fall back
-- to the 11-04 raw import (Drafts.WeaponsScreen_Import, older than their binder), so they now skip with the reason.
-- Every check runs first; nothing changes unless all pass. One ChangeHistory recording: Ctrl+Z in Studio brings it all
-- back until the place is closed; after that, an older version in the place's Version History still has it.
-- (This header line was corrected after the run; the script ran as 4,865 bytes / 2057075304.)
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
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI and UI:FindFirstChild("Drafts")
local live = UI and UI:FindFirstChild("WeaponsScreen")
local parked = Drafts and Drafts:FindFirstChild("WeaponsScreen_FinalV3")
if live == nil or live:GetAttribute("Design") ~= "Loadout" then
	return "NOTHING CHANGED: UI.WeaponsScreen is not the Weapon Loadout screen"
end
if parked == nil or not parked:IsA("ScreenGui") or parked:GetAttribute("Design") ~= "Final" or parked:GetAttribute("Parked") == nil then
	return "NOTHING CHANGED: Drafts.WeaponsScreen_FinalV3 is missing or not the parked FinalWeapons screen"
end
if parked == live or parked:IsDescendantOf(live) then
	return "NOTHING CHANGED: the target is the live screen"
end
local Lobby = game:GetService("ServerStorage").Tests.Lobby
local FALLBACK_OLD = "\tlocal import = drafts and drafts:FindFirstChild(\"WeaponsScreen_Import\")\n\treturn import and import:FindFirstChild(\"Final\")\n"
local FALLBACK_NEW = "\t-- (2026-11-18) the user deleted the parked FinalWeapons frame (Drafts.WeaponsScreen_FinalV3): no template is left for\n\t-- this binder, so skip. The 11-04 raw import (Drafts.WeaponsScreen_Import) is older than the binder and is not used.\n\treturn nil\n"
local SKIP_FINAL_OLD = "\"the Final template is not built yet (wf-import: StarterGui.UI.Drafts.WeaponsScreen_Import.Final)\""
local SKIP_FINAL_NEW = "\"FinalWeapons (its frame, Drafts.WeaponsScreen_FinalV3, was deleted 2026-11-18)\""
local patches = {
	{ Name = "WeaponsScreenFinal.spec", Edits = { { FALLBACK_OLD, FALLBACK_NEW }, { SKIP_FINAL_OLD, SKIP_FINAL_NEW } } },
	{ Name = "WeaponsFinalLayout.spec", Edits = { { FALLBACK_OLD, FALLBACK_NEW }, { SKIP_FINAL_OLD, SKIP_FINAL_NEW } } },
	{ Name = "WeaponsScreenMin.spec", Edits = { {
		"\"the minimal Weapons template is not built yet (template_min.lua)\"",
		"\"the minimal Weapons template is not in this place (Drafts.WeaponsScreen_FinalV3 was deleted 2026-11-18)\"",
	} } },
}
local plans = {}
for _, p in patches do
	local target = Lobby:FindFirstChild(p.Name)
	if target == nil then return "NOTHING CHANGED: no Tests.Lobby." .. p.Name end
	local src = target.Source
	local patched = src
	for _, e in p.Edits do
		local n = count(patched, e[1])
		if n ~= 1 then return "NOTHING CHANGED: " .. p.Name .. " has an old text " .. n .. " times (" .. #src .. " / " .. sum(src) .. ")" end
		local a, b = string.find(patched, e[1], 1, true)
		patched = string.sub(patched, 1, a - 1) .. e[2] .. string.sub(patched, b + 1)
	end
	if loadstring(patched) == nil then return "NOTHING CHANGED: " .. p.Name .. " would not compile" end
	table.insert(plans, { target, patched, #src, sum(src) })
end
local descendants = #parked:GetDescendants()
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS: delete the parked FinalWeapons frame (WeaponsScreen_FinalV3)")
local report = {}
local ok, err = pcall(function()
	for _, x in plans do
		local target, patched = x[1], x[2]
		local updated = pcall(function() SES:UpdateSourceAsync(target, function() return patched end) end)
		if not updated or target.Source ~= patched then target.Source = patched end
		local back = target.Source
		table.insert(report, string.format("%s: %d / %d -> %d / %d %s", target.Name, x[3], x[4], #back, sum(back), if back == patched then "ok" else "MISMATCH"))
	end
	parked.Parent = nil
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "FAILED (recording cancelled): " .. tostring(err)
end
table.insert(report, string.format("deleted Drafts.WeaponsScreen_FinalV3 (%d descendants); still there: %s", descendants,
	tostring(Drafts:FindFirstChild("WeaponsScreen_FinalV3") ~= nil)))
return table.concat(report, "\n")
