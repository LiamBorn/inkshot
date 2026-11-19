-- Dead code scan (round 8 B), call 1 of 2: READ-ONLY manifest of every script for the require graph.
-- Paste into execute_luau (Edit). Prints to the Studio log, tag AUDDT1 (rebuild: tools/parse_manifest.py):
--   T <id> <parentId|0> <class> <name>          every LuaSourceContainer, each of its ancestors, StarterGui.UI's and
--                                               StarterGui.UI.Drafts' children
--   S <id> <bytes> <sum> <enabled> <runContext>  every LuaSourceContainer (sum = (h*31+byte) mod 2^32)
--   A <id> <attr> <type> <value>                every attribute of the T instances (scripts, their folders, screens)
--   G <id> <tag>                                CollectionService tags of the T instances
--   V <count> <value> | <first instance>        every distinct identifier-like string attribute value / StringValue
--                                               value anywhere in the place (possible dynamic module names)
--   O <objectValue full name> | <targetId>      ObjectValues that point at a script or one of its ancestors
-- Nothing in the place is changed. Progress / result in ServerStorage attribute DeadCodeScan.
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local TAG = "AUDDT1"
SS:SetAttribute("DeadCodeScan", "running " .. os.date("!%H:%M:%S"))
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end
task.spawn(function()
	local ok, err = pcall(function()
		local lines = 0
		local function out(s)
			print(s)
			lines += 1
			if lines % 150 == 0 then task.wait() end
		end
		local ids, rows, nextId = {}, {}, 0
		local function idOf(inst)
			local id = ids[inst]
			if id then return id end
			local p = inst.Parent
			local pid = 0
			if p ~= nil and p ~= game then pid = idOf(p) end
			nextId += 1
			id = nextId
			ids[inst] = id
			table.insert(rows, inst)
			out(string.format("[%s] T %d %d %s %s", TAG, id, pid, inst.ClassName, esc(inst.Name)))
			return id
		end
		-- every instance, service by service (some services refuse GetDescendants)
		local all = {}
		for _, service in game:GetChildren() do
			local okD, list = pcall(function() return service:GetDescendants() end)
			if okD then
				table.insert(all, service)
				for _, d in list do table.insert(all, d) end
			end
		end
		local scripts = {}
		for _, d in all do
			if d:IsA("LuaSourceContainer") then table.insert(scripts, d) end
		end
		local bytes = 0
		for i, d in scripts do
			local id = idOf(d)
			local src = (d :: any).Source
			local h = 0
			for j = 1, #src do
				h = (h * 31 + string.byte(src, j)) % 4294967296
			end
			bytes += #src
			local okE, enabled = pcall(function() return (d :: any).Enabled end)
			local okR, rc = pcall(function() return tostring((d :: any).RunContext) end)
			out(string.format("[%s] S %d %d %d %s %s", TAG, id, #src, h, okE and tostring(enabled) or "-", okR and rc or "-"))
			if i % 25 == 0 then task.wait() end
		end
		local SG = game:GetService("StarterGui")
		local ui = SG:FindFirstChild("UI")
		if ui then
			for _, k in ui:GetChildren() do idOf(k) end
			local drafts = ui:FindFirstChild("Drafts")
			if drafts then
				for _, k in drafts:GetChildren() do idOf(k) end
			end
		end
		for _, inst in table.clone(rows) do
			for k, v in inst:GetAttributes() do
				out(string.format("[%s] A %d %s %s %s", TAG, ids[inst], esc(k), typeof(v), esc(tostring(v))))
			end
			for _, t in CS:GetTags(inst) do
				out(string.format("[%s] G %d %s", TAG, ids[inst], esc(t)))
			end
		end
		-- possible dynamic names: string attribute values and StringValues anywhere
		local seen, order = {}, {}
		local objs = 0
		for i, d in all do
			for _, v in d:GetAttributes() do
				if type(v) == "string" and #v <= 60 and string.match(v, "^[%a_][%w_%.]*$") then
					if not seen[v] then
						seen[v] = { 0, d:GetFullName() }
						table.insert(order, v)
					end
					seen[v][1] += 1
				end
			end
			if d:IsA("StringValue") then
				local v = (d :: any).Value
				if #v <= 60 and string.match(v, "^[%a_][%w_%.]*$") then
					if not seen[v] then
						seen[v] = { 0, d:GetFullName() }
						table.insert(order, v)
					end
					seen[v][1] += 1
				end
			elseif d:IsA("ObjectValue") then
				local t = (d :: any).Value
				if t ~= nil and ids[t] then
					objs += 1
					out(string.format("[%s] O %s | %d", TAG, esc(d:GetFullName()), ids[t]))
				end
			end
			if i % 3000 == 0 then task.wait() end
		end
		for _, v in order do
			out(string.format("[%s] V %d %s | %s", TAG, seen[v][1], esc(v), esc(seen[v][2])))
		end
		SS:SetAttribute("DeadCodeScan", string.format("done %s: %d instances, %d scripts, %d bytes, %d rows, %d values, %d objectvalues, %d lines",
			os.date("!%H:%M:%S"), #all, #scripts, bytes, nextId, #order, objs, lines))
	end)
	if not ok then SS:SetAttribute("DeadCodeScan", "error: " .. tostring(err)) end
end)
return "started"
