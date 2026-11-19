-- soft-shutdown round 8 C, window 2: which specs read Bootstrap's source (read-only; task.spawn; attribute SoftShutdownScan)
local SS = game:GetService("ServerStorage")
SS:SetAttribute("SoftShutdownScan", "running")
task.spawn(function()
	local hits = {}
	local n = 0
	for _, d in SS.Tests:GetDescendants() do
		if d:IsA("ModuleScript") then
			n += 1
			local ok, src = pcall(function(): string
				return (d :: any).Source
			end)
			if ok and string.find(src, "Bootstrap", 1, true) then
				table.insert(hits, d:GetFullName())
			end
			if n % 40 == 0 then
				task.wait()
			end
		end
	end
	SS:SetAttribute("SoftShutdownScan", "done " .. n .. " specs\n" .. table.concat(hits, "\n"))
end)
return "started"
