-- Lead (11-13): which scripts OUTSIDE the accepted builds' rollback folders name one of them?
-- Read-only. Result in ServerStorage attribute AuditRollbackRefs (+ [AUDREF] log lines with the matching lines).
local SS = game:GetService("ServerStorage")
local NAMES = {
	"WeaponInspect_Rollback", "FpsPolish_Rollback", "TpsPolish_Rollback", "UpdateList_Rollback", "AvatarR6_Rollback",
}
local FOLDERS = {
	"WeaponInspect_Rollback", "WeaponInspect_Rollback_Hud", "WeaponInspect_Rollback_Settings",
	"WeaponInspect_Rollback_Third", "WeaponInspect_Rollback_Third2", "WeaponInspect_Rollback_Wall",
	"FpsPolish_Rollback", "TpsPolish_Rollback", "UpdateList_Rollback", "AvatarR6_Rollback",
}
SS:SetAttribute("AuditRollbackRefs", "running " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local ok, err = pcall(function()
		local inside = {}
		local present = {}
		for _, n in FOLDERS do
			local f = SS:FindFirstChild(n)
			if f then
				inside[f] = true
				local scripts = 0
				for _, d in f:GetDescendants() do
					if d:IsA("LuaSourceContainer") then scripts += 1 end
				end
				table.insert(present, string.format("%s(%s, %d desc, %d scripts)", n, f.ClassName, #f:GetDescendants(), scripts))
			else
				table.insert(present, n .. "(MISSING)")
			end
		end
		local function isInside(d)
			local p = d.Parent
			while p do
				if inside[p] then return true end
				p = p.Parent
			end
			return false
		end
		local roots = { "ServerScriptService", "ServerStorage", "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui", "StarterPack", "Workspace", "Lighting", "SoundService", "Teams", "Chat", "TextChatService" }
		local hits, n = {}, 0
		for _, rn in roots do
			local okS, svc = pcall(function() return game:GetService(rn) end)
			if not (okS and svc) then continue end
			for _, d in svc:GetDescendants() do
				if d:IsA("LuaSourceContainer") and not isInside(d) then
					n += 1
					local src = (d :: any).Source
					for _, name in NAMES do
						if string.find(src, name, 1, true) then
							table.insert(hits, d:GetFullName() .. " :: " .. name)
							local shown = 0
							for line in string.gmatch(src, "[^\n]+") do
								if string.find(line, name, 1, true) then
									shown += 1
									print("[AUDREF] " .. d:GetFullName() .. " | " .. string.sub(line, 1, 220))
									if shown >= 3 then break end
								end
							end
						end
					end
					if n % 60 == 0 then task.wait() end
				end
			end
		end
		SS:SetAttribute("AuditRollbackRefs", string.format("done %s: %d scripts scanned\nFOLDERS %s\nHITS %d\n%s",
			os.date("!%H:%M:%S"), n, table.concat(present, "; "), #hits, table.concat(hits, "\n")))
	end)
	if not ok then SS:SetAttribute("AuditRollbackRefs", "error: " .. tostring(err)) end
end)
return "started"
