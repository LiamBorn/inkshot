-- audit-server: print every server script (+ the Shared configs / DevTools this session owns) to the Studio log in
-- escaped chunks; tools/unpull.py <TAG> <outdir> rebuilds them and checks bytes + (h*31+byte) mod 2^32.
-- Runs in task.spawn and writes ServerStorage.DevTools attribute AuditServerPull = "<TAG> done <n>" at the end.
local TAG = "ASRVPULL1"
local ROOTS = {
	game:GetService("ServerScriptService"):FindFirstChild("Server"),
}
local SHARED_NAMES = {
	RankedConfig = true, QueueConfig = true, SecurityConfig = true, CrateConfig = true, ShopCatalog = true,
	BundleCatalog = true, MatchConfig = true, GunGameConfig = true, AdminDashboardConfig = true, BotNames = true,
	AvatarConfig = true,
}
local SHARED_FOLDERS = { Quests = true, Missions = true, Admin = true }
local function sum(s)
	local h = 0
	local n = #s
	local i = 1
	while i <= n do
		local j = math.min(i + 4095, n)
		for _, b in { string.byte(s, i, j) } do
			h = (h * 31 + b) % 4294967296
		end
		i = j + 1
	end
	return h
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	s = string.gsub(s, "[^ -~]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	return s
end
local list = {}
for _, root in ROOTS do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			table.insert(list, d)
		end
	end
end
local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
for _, d in shared:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		local take = SHARED_NAMES[d.Name] == true
		local p = d.Parent
		while not take and p ~= nil and p ~= shared do
			if SHARED_FOLDERS[p.Name] == true and p.Parent == shared then
				take = true
			end
			p = p.Parent
		end
		if take then
			table.insert(list, d)
		end
	end
end
local dev = game:GetService("ServerStorage"):FindFirstChild("DevTools")
if dev then
	for _, d in dev:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			table.insert(list, d)
		end
	end
end
local flag = dev or game:GetService("ServerStorage")
flag:SetAttribute("AuditServerPull", TAG .. " running " .. #list)
task.spawn(function()
	local lines = 0
	for id, inst in list do
		local src = inst.Source
		local chunks = {}
		local cur = ""
		for at = 1, #src, 64 do
			local piece = esc(string.sub(src, at, at + 63))
			if #cur + #piece > 840 then
				table.insert(chunks, cur)
				cur = ""
			end
			cur ..= piece
		end
		if cur ~= "" or #chunks == 0 then
			table.insert(chunks, cur)
		end
		print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, sum(src), inst:GetFullName()))
		for i, c in chunks do
			print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
			lines += 1
			if lines % 50 == 0 then
				task.wait()
			end
		end
		task.wait()
	end
	flag:SetAttribute("AuditServerPull", TAG .. " done " .. #list)
end)
return TAG .. " started " .. #list
