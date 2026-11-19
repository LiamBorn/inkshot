-- Lead: print every live script's checksum to the Studio log as "[AUDSUM] <checksum> <bytes> <full name>" (spaces in
-- the name -> "_"), for lead/tools/compare_sums.py. Read only. Progress / result in ServerStorage attribute AuditSum.
local SS = game:GetService("ServerStorage")
SS:SetAttribute("AuditSum", "running " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local ok, err = pcall(function()
		local list = {}
		for _, d in game:GetDescendants() do
			if d:IsA("LuaSourceContainer") then table.insert(list, d) end
		end
		local bytes = 0
		for i, d in list do
			local src = (d :: any).Source
			local h = 0
			for j = 1, #src do
				h = (h * 31 + string.byte(src, j)) % 4294967296
			end
			bytes += #src
			print(string.format("[AUDSUM] %d %d %s", h, #src, (string.gsub(d:GetFullName(), " ", "_"))))
			if i % 20 == 0 then task.wait() end
		end
		SS:SetAttribute("AuditSum", string.format("done %s: %d scripts, %d bytes", os.date("!%H:%M:%S"), #list, bytes))
	end)
	if not ok then SS:SetAttribute("AuditSum", "error: " .. tostring(err)) end
end)
return "started"
