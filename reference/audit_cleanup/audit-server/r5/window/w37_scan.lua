-- audit-server shared #37 (read-only): every reference in the live place to the server-only modules that move out of
-- ReplicatedStorage (the module paths, relative requires inside them, dynamic lookups, folder walks), with each hit
-- script's checksum; the hit scripts' full sources are printed to the Studio log (tools/unpull.py ASRVPULL10 <dir>).
-- Result: DevTools attribute AuditServer37Scan.
local TAG = "ASRVPULL10"
local holder = game:GetService("ServerStorage").DevTools
local MOVING = {
	"Config.BotNames", "Config.GunGameConfig", "Maps.MapValidator", "Maps.MapReachability", "Missions.MissionsDraw",
	"Missions.MissionsRules", "Missions.MissionsStore", "Modes.Awards", "Objectives.FlagConfig", "Objectives.FlagRules",
	"Ranked.Glicko2", "Ranked.PartyRules", "Ranked.Penalty", "Ranked.Placement", "Ranked.Search", "Ranked.Season",
	"Ranked.TeamRating", "Common.BotUse",
}
-- plain-text patterns: the module paths, relative requires of the moving names, and folder walks; a quoted name counts
-- only on a lookup line (FindFirstChild / WaitForChild / require), so UI frames named "Search" or "Season" don't
local PATTERNS, QUOTED = {}, {}
for _, m in MOVING do
	table.insert(PATTERNS, m)
	local name = string.match(m, "%.(%w+)$")
	table.insert(PATTERNS, "Parent." .. name)
	table.insert(PATTERNS, "script." .. name)
	table.insert(QUOTED, "\"" .. name .. "\"")
end
for _, walk in {
	"Shared.Ranked:", "Shared.Objectives", "Shared.Missions:", "Shared.Maps:", "Shared.Modes:", "Config:GetChildren",
	"Common:GetChildren", "Archetypes:GetDescendants", "Shared:GetDescendants", "Shared:GetChildren", "DevTools:GetChildren",
	"DevTools:GetDescendants", "Bots:GetChildren", "Shared.Ranked[", "Shared.Objectives[", "Shared.Missions[", "Shared.Maps[",
} do
	table.insert(PATTERNS, walk)
end
-- the moving modules themselves are always pulled (before copies; their own relative requires)
local ALWAYS: { [string]: boolean } = {}
for _, m in MOVING do
	local full = if m == "Common.BotUse" then "ReplicatedStorage.Shared.Weapons.Archetypes.Common.BotUse" else "ReplicatedStorage.Shared." .. m
	ALWAYS[full] = true
end
-- folder names on a lookup line: reported, not pulled (the folders stay, except an emptied Shared.Objectives)
local FOLDERS = { "\"Objectives\"", "\"Ranked\"" }
local function lookupLine(line)
	return string.find(line, "FindFirstChild", 1, true) ~= nil or string.find(line, "WaitForChild", 1, true) ~= nil
		or string.find(line, "require", 1, true) ~= nil
end

local function sum(s)
	local h = 0
	for k = 1, #s do
		h = (h * 31 + string.byte(s, k)) % 4294967296
	end
	return h
end
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end

holder:SetAttribute("AuditServer37Scan", "running")
local report, pulled, n, lines = {}, 0, 0, 0
for _, service in { "ServerScriptService", "ReplicatedStorage", "ServerStorage", "StarterPlayer", "ReplicatedFirst", "StarterGui" } do
	for _, d in game:GetService(service):GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			n += 1
			local ok, src = pcall(function() return (d :: any).Source end)
			if ok and type(src) == "string" then
				local hits = {}
				local lineNo = 0
				local pullIt = false
				for line in string.gmatch(src .. "\n", "(.-)\n") do
					lineNo += 1
					local hit, note = false, false
					for _, p in PATTERNS do
						if string.find(line, p, 1, true) then
							hit = true
							break
						end
					end
					if not hit and lookupLine(line) then
						for _, q in QUOTED do
							if string.find(line, q, 1, true) then
								hit = true
								break
							end
						end
						for _, q in FOLDERS do
							if string.find(line, q, 1, true) then
								note = true
							end
						end
					end
					if hit or note then
						local trimmed = string.gsub(line, "^%s+", "")
						table.insert(hits, string.format("%s%d: %s", if hit then "" else "(folder) ", lineNo, string.sub(trimmed, 1, 160)))
						pullIt = pullIt or hit
					end
				end
				if #hits > 0 then
					local full = d:GetFullName()
					table.insert(report, string.format("## %s %s %d %d\n  %s", d.ClassName, full, #src, sum(src), table.concat(hits, "\n  ")))
				end
				local fullName = d:GetFullName()
				if ALWAYS[fullName] or string.sub(fullName, 1, 42) == "ReplicatedStorage.Shared.Maps.MapValidator" then
					pullIt = true
				end
				if pullIt then
					local full = fullName
					-- the full source to the log (exact bytes; unpull.py checks length + checksum)
					pulled += 1
					local chunks, cur = {}, ""
					for at = 1, #src, 64 do
						local piece = esc(string.sub(src, at, at + 63))
						if #cur + #piece > 840 then table.insert(chunks, cur); cur = "" end
						cur ..= piece
					end
					if cur ~= "" or #chunks == 0 then table.insert(chunks, cur) end
					print(string.format("[%s] B %d %d %d %d %s", TAG, pulled, #chunks, #src, sum(src), full))
					for i, c in chunks do
						print(string.format("[%s] C %d %d %s|", TAG, pulled, i, c))
						lines += 1
						if lines % 50 == 0 then task.wait() end
					end
				end
			end
			if n % 40 == 0 then task.wait() end
		end
	end
end
-- what is in the moving modules' folders now (children, and anything not a ModuleScript)
local shape = {}
local Shared = game:GetService("ReplicatedStorage").Shared
for _, folder in { Shared.Ranked, Shared:FindFirstChild("Objectives"), Shared.Missions, Shared.Maps, Shared.Modes } do
	if folder ~= nil then
		local kids = {}
		for _, c in folder:GetChildren() do
			table.insert(kids, c.Name .. "(" .. c.ClassName .. ", " .. #c:GetChildren() .. ")")
		end
		table.sort(kids)
		table.insert(shape, folder:GetFullName() .. ": " .. table.concat(kids, ", "))
	end
end
local objectives = Shared:FindFirstChild("Objectives")
if objectives ~= nil then
	local attrs = {}
	for k, v in objectives:GetAttributes() do
		table.insert(attrs, tostring(k) .. "=" .. tostring(v))
	end
	table.insert(shape, string.format("Shared.Objectives is a %s, Archivable %s, attributes {%s}", objectives.ClassName, tostring(objectives.Archivable), table.concat(attrs, ", ")))
end
for _, pathParts in { { "ServerScriptService", "Server", "Bots" }, { "ServerScriptService", "Server", "Services", "MissionsService" }, { "ServerScriptService", "Server", "Services", "ModeService" }, { "ServerScriptService", "Server", "Services", "ObjectiveService" }, { "ServerScriptService", "Server", "Services", "RankedService" }, { "ServerScriptService", "Server", "Modes", "GunGameMode" }, { "ServerStorage", "DevTools" } } do
	local node: Instance? = game:GetService(pathParts[1])
	for i = 2, #pathParts do
		node = if node ~= nil then node:FindFirstChild(pathParts[i]) else nil
	end
	if node ~= nil then
		local kids = {}
		for _, c in node:GetChildren() do
			table.insert(kids, c.Name)
		end
		table.sort(kids)
		table.insert(shape, "destination " .. node:GetFullName() .. ": " .. table.concat(kids, ", "))
	end
end
local text = string.format("scanned %d scripts, %d with hits, %d log lines\n%s\n\n%s", n, pulled, lines, table.concat(shape, "\n"), table.concat(report, "\n"))
holder:SetAttribute("AuditServer37Scan", text)
return string.format("scanned %d scripts, %d with hits (sources printed, %d lines); report %d chars in AuditServer37Scan", n, pulled, lines, #text)
