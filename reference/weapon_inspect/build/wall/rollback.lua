-- Weapon inspect, first person, a wall in front of the eye (2026-11-12): rollback. Paste into execute_luau / the
-- command bar in EDIT mode.
--   MODE "Switch"  = off, live: attribute ShowWallPull = "Hip" on CharacterVisualController.FpsViewModel. The Showcase
--                    inspect borrows the hip's whole wall pull again (a long gun fills the screen by a wall).
--   MODE "On"      = on again (the attribute removed).
--   MODE "Scripts" = FpsViewModel and InspectConfig back from ServerStorage.WeaponInspect_Rollback_Wall, the new spec
--                    removed. All or none: each live script must still be exactly what this fix left (AFTER below), so
--                    a later edit by anyone is never overwritten. Run this BEFORE ../third/rollback_r2.lua if the
--                    third-person round 2 is to go back too (that one gates on InspectConfig as it was before this).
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

local view = Controllers.CharacterVisualController.FpsViewModel
if MODE == "Switch" or MODE == "On" then
	if not DRY_RUN then
		view:SetAttribute("ShowWallPull", if MODE == "Switch" then "Hip" else nil)
	end
	return (if DRY_RUN then "DRY RUN: would set" else "set") .. " FpsViewModel ShowWallPull = " .. (if MODE == "Switch" then '"Hip"' else "nil")
end
assert(MODE == "Scripts", 'MODE: "Switch" | "On" | "Scripts"')

-- name in the rollback folder, the live script, this fix's checksum of it (AFTER), the one before it (BEFORE)
local RESTORE = {
	{ "FpsViewModel", view, 2739291031, 3644962339 },
	{ "InspectConfig", RS.Shared.Config.InspectConfig, 3955580104, 1055919479 },
}
local spec = SS.Tests.InputCamera:FindFirstChild("FpsShowWall.spec")
local SPEC_SUM = 2696487681

local folder = SS:FindFirstChild("WeaponInspect_Rollback_Wall")
assert(folder, "ServerStorage.WeaponInspect_Rollback_Wall is missing")
local problems, plan = {}, {}
for _, row in RESTORE do
	local copy = folder:FindFirstChild(row[1])
	local live = sum(row[2].Source)
	if copy == nil then
		table.insert(problems, row[1] .. ": no copy")
	elseif sum(copy.Source) ~= row[4] then
		table.insert(problems, row[1] .. ": the copy is not the script from before this fix (" .. sum(copy.Source) .. ")")
	elseif live == row[4] then
		table.insert(plan, row[1] .. ": already as before this fix")
	elseif live ~= row[3] then
		table.insert(problems, row[2]:GetFullName() .. ": changed since this fix (" .. live .. ", expected " .. row[3] .. ")")
	else
		table.insert(plan, row[1] .. ": restore")
	end
end
if spec ~= nil then
	if sum(spec.Source) ~= SPEC_SUM then
		table.insert(problems, spec:GetFullName() .. ": changed since this fix (" .. sum(spec.Source) .. ")")
	else
		table.insert(plan, "FpsShowWall.spec: remove")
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
if spec ~= nil then
	spec:Destroy()
end
view:SetAttribute("ShowWallPull", nil)
return "restored:\n" .. table.concat(plan, "\n")
