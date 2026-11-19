-- Lead (11-13): backup of the accepted builds' 10 rollback folders (the user: "Yes, all accepted").
-- Paste into execute_luau (Edit). Prints every script under ROOTS to the Studio log in escaped chunks,
-- plus one manifest line per instance, then sets ServerStorage attribute AuditBackup2Done.
-- Rebuild: python3 reference/tps_polish/tools/unpull.py AUDBK2 <outdir>   (scripts)
--          grep -a "\[AUDMF2\]" <log>                                      (manifest)
local TAG, MTAG = "AUDBK2", "AUDMF2"
local SS = game:GetService("ServerStorage")
local ROOTS = {
	SS:FindFirstChild("WeaponInspect_Rollback"),
	SS:FindFirstChild("WeaponInspect_Rollback_Hud"),
	SS:FindFirstChild("WeaponInspect_Rollback_Settings"),
	SS:FindFirstChild("WeaponInspect_Rollback_Third"),
	SS:FindFirstChild("WeaponInspect_Rollback_Third2"),
	SS:FindFirstChild("WeaponInspect_Rollback_Wall"),
	SS:FindFirstChild("FpsPolish_Rollback"),
	SS:FindFirstChild("TpsPolish_Rollback"),
	SS:FindFirstChild("UpdateList_Rollback"),
	SS:FindFirstChild("AvatarR6_Rollback"),
}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end
local function extra(d)
	local ok, v = pcall(function()
		if d:IsA("Sound") then return (d :: any).SoundId end
		if d:IsA("MeshPart") then return (d :: any).MeshId .. " " .. (d :: any).TextureID end
		if d:IsA("Decal") or d:IsA("Texture") then return (d :: any).Texture end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then return (d :: any).Image end
		if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then return (d :: any).Texture end
		if d:IsA("SpecialMesh") then return (d :: any).MeshId .. " " .. (d :: any).TextureId end
		return ""
	end)
	return ok and tostring(v) or ""
end
SS:SetAttribute("AuditBackup2Done", "running")
task.spawn(function()
	local lines, id, scripts, insts = 0, 0, 0, 0
	local function tick()
		lines += 1
		if lines % 50 == 0 then task.wait() end
	end
	for _, root in ROOTS do
		if root == nil then continue end
		for _, d in ipairs({ root, table.unpack(root:GetDescendants()) }) do
			insts += 1
			print(string.format("[%s] %s\t%s\t%s", MTAG, esc(d:GetFullName()), d.ClassName, esc(extra(d))))
			tick()
			if d:IsA("LuaSourceContainer") then
				local src = (d :: any).Source
				local chunks, cur = {}, ""
				for at = 1, #src, 64 do
					local piece = esc(string.sub(src, at, at + 63))
					if #cur + #piece > 840 then
						table.insert(chunks, cur)
						cur = ""
					end
					cur ..= piece
				end
				if cur ~= "" or #chunks == 0 then table.insert(chunks, cur) end
				id += 1
				scripts += 1
				local path = string.gsub(d:GetFullName(), "[%s/]", "_")
				print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, sum(src), path))
				for i, c in chunks do
					print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
					tick()
				end
			end
		end
	end
	SS:SetAttribute("AuditBackup2Done", string.format("done %d scripts %d instances", scripts, insts))
end)
return "started"
