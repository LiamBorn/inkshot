-- Weapon inspect in third person (2026-11-11): rollback. Paste into execute_luau / the command bar in EDIT mode.
--   MODE "Switch"  = off, live: the attribute ThirdShow = false on Shared.Config.InspectConfig. No turn, no close-up;
--                    everything else of the inspect stays. A running game reads it at once.
--   MODE "On"      = on again (the attribute removed: InspectConfig.Showcase.Third.Enabled decides).
--   MODE "Scripts" = the five scripts back from ServerStorage.WeaponInspect_Rollback_Third, the two new ones removed.
--                    All or none: every live script must still be exactly what this build left (AFTER below), so a
--                    later edit by anyone (CameraController and FollowRig belong to the camera-view build) is never
--                    overwritten. If one differs, take this build's hunks out by hand (CHANGES.md lists them).
-- 2026-11-12: the first- and third-person polish builds put their own hunks into WeaponController, CameraController and
-- PuppetAnimator after this build, and this build added one more hunk to WeaponController (the third-person field-of-view
-- fix). MODE "Scripts" therefore refuses now (the checksums below are this build's of 2026-11-11). Use MODE "Switch".
local MODE = "Switch"
local DRY_RUN = true

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers

local function sum(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end

local config = RS.Shared.Config.InspectConfig
if MODE == "Switch" or MODE == "On" then
	if not DRY_RUN then
		config:SetAttribute("ThirdShow", if MODE == "Switch" then false else nil)
	end
	return (if DRY_RUN then "DRY RUN: would set" else "set") .. " InspectConfig ThirdShow = " .. (if MODE == "Switch" then "false" else "nil")
end
assert(MODE == "Scripts", 'MODE: "Switch" | "On" | "Scripts"')

-- name in the rollback folder, the live script, this build's checksum of it (AFTER), the untouched one (BEFORE)
local RESTORE = {
	{ "InspectConfig_before", config, 2532563023, 3241449204 },
	{ "PuppetAnimator_before", RS.Shared.Characters.PuppetAnimator, 354642947, 2932164592 },
	{ "WeaponController_before", Controllers.WeaponController, 2154648857, 1573479953 },
	{ "CameraController_before", Controllers.CameraController, 3231574525, 2994573907 },
	{ "FollowRig_before", Controllers.CameraController.FollowRig, 2551187357, 1919560141 },
}
local REMOVE = {
	{ Controllers.WeaponController:FindFirstChild("InspectThird"), 2230919571 },
	{ SS.Tests.Weapons:FindFirstChild("InspectThird.spec"), 57341892 },
}

local folder = SS:FindFirstChild("WeaponInspect_Rollback_Third")
assert(folder, "ServerStorage.WeaponInspect_Rollback_Third is missing")
local problems, plan = {}, {}
for _, row in RESTORE do
	local copy = folder:FindFirstChild(row[1])
	local live = sum(row[2].Source)
	if copy == nil then
		table.insert(problems, row[1] .. ": no copy")
	elseif sum(copy.Source) ~= row[4] then
		table.insert(problems, row[1] .. ": the copy is not the untouched script (" .. sum(copy.Source) .. ")")
	elseif live == row[4] then
		table.insert(plan, row[2].Name .. ": already the untouched script")
	elseif live ~= row[3] then
		table.insert(problems, row[2]:GetFullName() .. ": changed since this build (" .. live .. ", expected " .. row[3] .. ")")
	else
		table.insert(plan, row[2].Name .. ": restore")
	end
end
for _, row in REMOVE do
	local item = row[1]
	if item ~= nil then
		if sum(item.Source) ~= row[2] then
			table.insert(problems, item:GetFullName() .. ": changed since this build (" .. sum(item.Source) .. ")")
		else
			table.insert(plan, item.Name .. ": remove")
		end
	end
end
if #problems > 0 then
	return "NOTHING DONE:\n" .. table.concat(problems, "\n")
end
if DRY_RUN then
	return "DRY RUN, would:\n" .. table.concat(plan, "\n")
end
local ScriptEditorService = game:GetService("ScriptEditorService")
for _, row in RESTORE do
	local copy = folder:FindFirstChild(row[1])
	if sum(row[2].Source) ~= row[4] then
		local source = copy.Source
		ScriptEditorService:UpdateSourceAsync(row[2], function() return source end)
	end
end
for _, row in REMOVE do
	if row[1] ~= nil then row[1]:Destroy() end
end
config:SetAttribute("ThirdShow", nil)
return "restored:\n" .. table.concat(plan, "\n")
