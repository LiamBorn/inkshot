-- Lead: delete the leftover groups the user approved (2026-11-12: "Clutter + Party UI rollbacks").
-- Run only after: the reference scan is clean, pull_groups.lua backed everything up (scripts + manifest), and a
-- labelled Version History save exists. Each target must exist with the expected class; anything else is skipped.
local SS = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local CHS = game:GetService("ChangeHistoryService")
local SOUND_IDS = { --[[ filled from inspect_leftovers.lua: the one ping's SoundId ]] }
local out = {}
local rec = nil
pcall(function() rec = CHS:TryBeginRecording("AuditCleanupRemovals", "Audit clean-up: remove leftover groups") end)
local function take(parent, name, class)
	local found = {}
	for _, c in parent:GetChildren() do
		if c.Name == name then table.insert(found, c) end
	end
	if #found == 0 then
		table.insert(out, "missing " .. parent:GetFullName() .. "." .. name)
		return
	end
	for _, c in found do
		if not c:IsA(class) then
			table.insert(out, "SKIP (class " .. c.ClassName .. ") " .. c:GetFullName())
			continue
		end
		local n = #c:GetDescendants() + 1
		local path = c:GetFullName()
		c:Destroy()
		table.insert(out, string.format("removed %s [%s] %d instance(s)", path, class, n))
	end
end
take(SS.Maps, "SpecArena", "Model")
take(SS, "DsSpecsCheck", "Folder")
take(SS, "WorkspaceVfxPack_Moved_2026-10-12", "Folder")
take(SS, "LogoBackup_2026_11_06", "Folder")
take(SS, "ShopImportStage", "Folder")
take(SS, "ImportStage", "Folder")
take(SS, "Loaded", "Folder")
take(SS, "InvStage", "Folder")
take(SS, "__ReclassTemp", "Folder")
take(SS, "PartyUI_Rollback", "Folder")
take(SS, "PartyUI_Rollback_R2", "Folder")
local sounds = 0
for _, c in SoundService:GetChildren() do
	if c:IsA("Sound") and c.Name == "Sound" and SOUND_IDS[(c :: any).SoundId] then
		c:Destroy()
		sounds += 1
	end
end
table.insert(out, "removed SoundService 'Sound' x" .. sounds)
if rec then pcall(function() CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end) end
table.insert(out, "change history recording: " .. tostring(rec))
return table.concat(out, "\n")
