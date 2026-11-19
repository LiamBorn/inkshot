--[[
	Rollback for bug 2 (2026-11-06, matches are first person only). Paste into Studio's execute_luau (Edit mode).

	Part A (instant, recommended): flips CameraConfig.FirstPerson.ForceInMatch to false. Everything comes back as it was
	on 2026-11-03: the saved CameraView decides, P switches views, SETTINGS lists CAMERA VIEW and its key, Super Jump
	flights and emotes ease to third person, deploys ease in, the TEST range follows the setting.
	The new code stays in place, idle (every new path checks ForceInMatch).

	Part B (full source restore) is not scripted: the Studio Assistant HTTP allowlist blocks localhost bridges, so a
	restore means pasting the files in before/ (checksums in CHANGES.md) through ScriptEditorService, each only after
	checking the live source still has the "after" checksum.
]]

local SES = game:GetService("ScriptEditorService")
local config = game.ReplicatedStorage.Shared.Config.CameraConfig
local FROM = "\t\tForceInMatch = true,\n"
local TO = "\t\tForceInMatch = false,\n"
local REVERT = false -- true: put the switch back on (ForceInMatch = true)

local from, to = FROM, TO
if REVERT then
	from, to = TO, FROM
end
local src = config.Source
local a, b = string.find(src, from, 1, true)
if a == nil then
	return "not found: " .. from .. " (already switched?)"
end
if string.find(src, from, b + 1, true) ~= nil then
	return "found twice; edit by hand"
end
local new = string.sub(src, 1, a - 1) .. to .. string.sub(src, b + 1)
SES:UpdateSourceAsync(config, function()
	return new
end)
return "CameraConfig.FirstPerson.ForceInMatch -> " .. (if REVERT then "true" else "false")
