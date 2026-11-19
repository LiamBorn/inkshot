-- Lead: read-only look at the removal candidates that need a closer check (DevTools leftovers, SoundService sounds,
-- the empty folders) and a reference scan over every script. Runs in task.spawn; result in ServerStorage attribute.
local SS = game:GetService("ServerStorage")
SS:SetAttribute("AuditLeadScan", "running")
task.spawn(function()
	local out = {}
	-- DevTools: children, class, size, attributes count
	local dev = SS:FindFirstChild("DevTools")
	if dev then
		local attrs = dev:GetAttributes()
		local n = 0
		for _ in attrs do n += 1 end
		table.insert(out, "DevTools attributes: " .. n)
		for _, c in dev:GetChildren() do
			local size = ""
			if c:IsA("LuaSourceContainer") then size = #((c :: any).Source) .. " B" end
			if c:IsA("StringValue") then size = #((c :: any).Value) .. " B" end
			local m = 0
			for _ in c:GetAttributes() do m += 1 end
			table.insert(out, string.format("DevTools.%s [%s] %s desc=%d attrs=%d archivable=%s", c.Name, c.ClassName, size, #c:GetDescendants(), m, tostring(c.Archivable)))
		end
	end
	-- SoundService children
	local ids, count = {}, 0
	for _, c in game:GetService("SoundService"):GetChildren() do
		if c:IsA("Sound") and c.Name == "Sound" then
			count += 1
			ids[(c :: any).SoundId] = (ids[(c :: any).SoundId] or 0) + 1
		elseif not c:IsA("Sound") or c.Name ~= "Sound" then
			table.insert(out, "SoundService other child: " .. c.Name .. " [" .. c.ClassName .. "]")
		end
	end
	for id, n in ids do table.insert(out, string.format("SoundService Sound x%d id=%s", n, id)) end
	table.insert(out, "SoundService 'Sound' total " .. count)
	-- reference scan
	local patterns = {
		"SpecArena", "DsSpecsCheck", "VfxPack_Moved", "WorkspaceVfxPack", "LogoBackup", "ShopImportStage", "ImportStage",
		"InvStage", "__ReclassTemp", "PartyUI_Rollback", "ServerStorage.Loaded", "\"Loaded\"", "SoundService.Sound",
		"SoundService:FindFirstChild(\"Sound\"", "SoundService:WaitForChild(\"Sound\"", "SoundService:GetChildren", "SoundService:GetDescendants",
		"BaseFieldBackups",
	}
	local hits = {}
	for _, p in patterns do hits[p] = {} end
	local roots = { game:GetService("ServerScriptService"), SS, game:GetService("ReplicatedStorage"), game:GetService("ReplicatedFirst"), game:GetService("StarterPlayer"), game:GetService("StarterGui"), game:GetService("Workspace") }
	local scanned = 0
	for _, r in roots do
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				local ok, src = pcall(function() return (d :: any).Source end)
				if ok and src then
					scanned += 1
					for _, p in patterns do
						if string.find(src, p, 1, true) then
							local list = hits[p]
							if #list < 14 then table.insert(list, d:GetFullName()) end
						end
					end
					if scanned % 40 == 0 then task.wait() end
				end
			end
		end
	end
	table.insert(out, "scanned " .. scanned)
	for _, p in patterns do
		table.insert(out, p .. " -> " .. #hits[p] .. (if #hits[p] > 0 then ": " .. table.concat(hits[p], ", ") else ""))
	end
	SS:SetAttribute("AuditLeadScan", table.concat(out, "\n"))
end)
return "started"
