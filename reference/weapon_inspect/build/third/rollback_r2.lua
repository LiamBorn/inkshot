-- Weapon inspect in third person, round 2 (2026-11-12: Lower 2.9 + the room rule): rollback. Paste into execute_luau /
-- the command bar in EDIT mode.
--   MODE "Switch"  = the whole third-person show off, live (attribute ThirdShow = false on Shared.Config.InspectConfig):
--                    use rollback.lua for that. This file only undoes round 2.
--   MODE "Scripts" = the five scripts and the spec back to what they were before round 2, from
--                    ServerStorage.WeaponInspect_Rollback_Third2 (Source copies with Path / Bytes / Checksum attributes).
--                    All or none: every live script must still be exactly what round 2 left (AFTER below), so a later
--                    edit by anyone is never overwritten. After it the camera fix of 2026-11-12 00:39 stays, the gun
--                    sits low again (Lower 2.0) and a wall behind the player jams the lens at 1.8 studs again.
--   Only the numbers: InspectConfig.Showcase.Third.Lower (2.9; 2.0 before), MinRoom / LetGoRoom (remove both = no room
--                    rule; the code treats a missing MinRoom as "always roomy").
-- 2026-11-12 12:22Z: the first-person wall fix (../wall/) added two numbers to InspectConfig after this round, so the
-- InspectConfig row below no longer matches the live script and MODE "Scripts" refuses. Run ../wall/rollback.lua
-- MODE "Scripts" first; then this one answers "restore" for all six again.
-- 2026-11-12 about 22:10Z: the bug-fix batch put hunks on WeaponController (now 3502172708) and CameraController (now
-- 321486699), so those two rows refuse as well. Run reference/audit_cleanup/audit-gameplay/rollback.lua first (it
-- restores exactly the two AFTER values below), then ../wall/rollback.lua, then this file.
-- Run this file BEFORE reference/tps_polish/rollback.lua MODE "Scripts": since 22:15Z that one takes its hunks out of
-- FollowRig by text and leaves this round's closeUpRoom in place, after which the FollowRig row here no longer matches.
local MODE = "Scripts"
local DRY_RUN = true

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers

local function sum(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end

assert(MODE == "Scripts", 'MODE: "Scripts" (the live switch is rollback.lua MODE "Switch")')

-- name in the rollback folder, the live script, round 2's checksum of it (AFTER), the one before round 2 (BEFORE)
local RESTORE = {
	{ "InspectConfig", RS.Shared.Config.InspectConfig, 1055919479, 2532563023 },
	{ "InspectThird", Controllers.WeaponController.InspectThird, 4165631328, 2230919571 },
	{ "WeaponController", Controllers.WeaponController, 4123847596, 3706521830 },
	{ "CameraController", Controllers.CameraController, 1896546650, 2887009298 },
	{ "FollowRig", Controllers.CameraController.FollowRig, 4232635294, 719669457 },
	{ "InspectThirdSpec", SS.Tests.Weapons:FindFirstChild("InspectThird.spec"), 3123757708, 57341892 },
}

local folder = SS:FindFirstChild("WeaponInspect_Rollback_Third2")
assert(folder, "ServerStorage.WeaponInspect_Rollback_Third2 is missing")
local problems, plan = {}, {}
for _, row in RESTORE do
	local copy = folder:FindFirstChild(row[1])
	local live = row[2] and sum(row[2].Source)
	if row[2] == nil then
		table.insert(problems, row[1] .. ": the live script is missing")
	elseif copy == nil then
		table.insert(problems, row[1] .. ": no copy")
	elseif sum(copy.Source) ~= row[4] then
		table.insert(problems, row[1] .. ": the copy is not the script from before round 2 (" .. sum(copy.Source) .. ")")
	elseif live == row[4] then
		table.insert(plan, row[1] .. ": already as before round 2")
	elseif live ~= row[3] then
		table.insert(problems, row[2]:GetFullName() .. ": changed since round 2 (" .. live .. ", expected " .. row[3] .. ")")
	else
		table.insert(plan, row[1] .. ": restore")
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
return "restored:\n" .. table.concat(plan, "\n")
