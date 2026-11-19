-- audit-server round 8, read-only: the queue / matchmaking and movement-validation sources (+ their specs) to the log.
local TAG = "ASRVPULL12"
local SSS = game:GetService("ServerScriptService")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local list = {}
local function add(inst)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		table.insert(list, inst)
	end
end
local function addTree(inst)
	if inst == nil then return end
	add(inst)
	for _, d in inst:GetDescendants() do
		add(d)
	end
end
local S = SSS.Server.Services
addTree(S:FindFirstChild("QueueService"))
addTree(S:FindFirstChild("MovementValidationService"))
local mm = S:FindFirstChild("MatchmakingService")
add(mm)
for _, n in { "MatchFormer", "QueueRules", "OpenMatches", "Catalog" } do
	add(mm and mm:FindFirstChild(n))
end
local sec = S:FindFirstChild("SecurityService")
add(sec and sec:FindFirstChild("ValidationConfig"))
add(RS.Shared.Config:FindFirstChild("QueueConfig"))
add(RS.Shared.Config:FindFirstChild("MovementConfig"))
local tests = SS:FindFirstChild("Tests")
if tests then
	for _, d in tests:GetDescendants() do
		if d:IsA("ModuleScript") then
			local n = d.Name
			if string.find(n, "Movement", 1, true) or string.find(n, "Noclip", 1, true) or string.find(n, "QueueCore", 1, true)
				or string.find(n, "MatchFormer", 1, true) or string.find(n, "QueueRules", 1, true) or string.find(n, "QueuePool", 1, true)
				or string.find(n, "LowsQueue", 1, true) or n == "Matchmaking.spec" then
				add(d)
			end
		end
	end
end
local function sum(s)
	local h = 0
	for k = 1, #s do h = (h * 31 + string.byte(s, k)) % 4294967296 end
	return h
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end
local lines, n, names = 0, 0, {}
for id, inst in list do
	local p = inst:GetFullName()
	n += 1
	local src = inst.Source
	local chunks, cur = {}, ""
	for at = 1, #src, 64 do
		local piece = esc(string.sub(src, at, at + 63))
		if #cur + #piece > 840 then table.insert(chunks, cur); cur = "" end
		cur ..= piece
	end
	if cur ~= "" or #chunks == 0 then table.insert(chunks, cur) end
	print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, sum(src), p))
	for i, c in chunks do
		print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
		lines += 1
		if lines % 50 == 0 then task.wait() end
	end
	table.insert(names, string.format("%s %d %d", p, #src, sum(src)))
	task.wait()
end
return string.format("%s printed %d scripts, %d lines\n%s", TAG, n, lines, table.concat(names, "\n"))
