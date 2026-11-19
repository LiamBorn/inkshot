-- Lead (11-13): remove the accepted builds' 10 in-place rollback folders (the user, 12:5xZ: "Yes, all accepted").
-- Run only after: scan_rollback_refs.lua is clean, pull_rollbacks.lua backed everything up (scripts checked by
-- unpull.py), and a labelled Version History save exists. Each target must be a direct child of ServerStorage with the
-- expected class; anything else is skipped and reported. ServerStorage.AuditRollback stays (audit batch not accepted).
local SS = game:GetService("ServerStorage")
local CHS = game:GetService("ChangeHistoryService")
local TARGETS = {
	"WeaponInspect_Rollback", "WeaponInspect_Rollback_Hud", "WeaponInspect_Rollback_Settings",
	"WeaponInspect_Rollback_Third", "WeaponInspect_Rollback_Third2", "WeaponInspect_Rollback_Wall",
	"FpsPolish_Rollback", "TpsPolish_Rollback", "UpdateList_Rollback", "AvatarR6_Rollback",
}
local CLASS = "Folder"
local out = {}
local rec = nil
pcall(function() rec = CHS:TryBeginRecording("AcceptedBuildRollbacks", "Remove accepted builds' rollback folders") end)
for _, name in TARGETS do
	local found = {}
	for _, c in SS:GetChildren() do
		if c.Name == name then table.insert(found, c) end
	end
	if #found == 0 then
		table.insert(out, "missing ServerStorage." .. name)
		continue
	end
	for _, c in found do
		if not c:IsA(CLASS) then
			table.insert(out, "SKIP (class " .. c.ClassName .. ") " .. c:GetFullName())
			continue
		end
		local n = #c:GetDescendants() + 1
		local path = c:GetFullName()
		c:Destroy()
		table.insert(out, string.format("removed %s [%s] %d instance(s)", path, CLASS, n))
	end
end
if rec then pcall(function() CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end) end
table.insert(out, "change history recording: " .. tostring(rec))
return table.concat(out, "\n")
