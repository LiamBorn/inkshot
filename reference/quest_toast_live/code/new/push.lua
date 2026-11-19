--!nocheck
-- Quest banner live (2026-10-11): pushes code/new/* (served by code/server.py on 127.0.0.1:8851) into the place.
-- manifest.json lists each script: Path (dots; a name containing a dot comes after "/"), Kind "edit" (the live source
-- must still have checksum Old) / "new" (must not exist yet) / "spec-new" (created by multi_edit; skipped here), and
-- the New checksum. Nothing is written unless every file arrived intact, compiles, and every live source is as pulled.
-- Set DRY = true for the checks only.
local DRY = false
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:8851/"

local function checksum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function resolve(path)
	local head, tail = string.match(path, "^(.-)/(.+)$")
	local names = string.split(head or path, ".")
	if tail == nil then
		tail = table.remove(names) -- the last name
	end
	local node = game
	for i = 2, #names do -- names[1] == "game"
		node = node and node:FindFirstChild(names[i])
	end
	return node and node:FindFirstChild(tail), node, tail
end

local manifest = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "manifest.json?t=" .. os.clock(), true))
local plan, problems = {}, {}
for _, e in manifest do
	if e.Kind ~= "spec-new" then
		local src = HttpService:GetAsync(BASE .. e.Short .. ".lua?t=" .. os.clock(), true)
		if #src ~= e.Bytes or checksum(src) ~= e.New then
			table.insert(problems, e.Short .. ": transfer mismatch")
		end
		local ok, err = loadstring(src, "=" .. e.Short)
		if not ok then
			table.insert(problems, e.Short .. ": compile error " .. tostring(err))
		end
		local inst, parent, name = resolve(e.Path)
		if e.Kind == "edit" then
			if inst == nil then
				table.insert(problems, e.Short .. ": not found at " .. e.Path)
			else
				local live = checksum(inst.Source)
				if live == e.New then
					table.insert(problems, e.Short .. ": already pushed")
				elseif live ~= e.Old then
					table.insert(problems, e.Short .. string.format(": live source changed (%d, expected %d)", live, e.Old))
				end
			end
		elseif e.Kind == "new" then
			if inst ~= nil then
				table.insert(problems, e.Short .. ": already exists")
			elseif parent == nil then
				table.insert(problems, e.Short .. ": no parent for " .. e.Path)
			end
		end
		table.insert(plan, { Entry = e, Source = src, Instance = inst, Parent = parent, Name = name })
	end
end
if #problems > 0 then
	return "NOTHING PUSHED: " .. table.concat(problems, " | ")
end
if DRY then
	return "dry run ok: " .. #plan .. " scripts"
end
local done = {}
for _, item in plan do
	local inst = item.Instance
	if inst == nil then
		inst = Instance.new("ModuleScript")
		inst.Name = item.Name
		inst.Parent = item.Parent
	end
	ScriptEditorService:UpdateSourceAsync(inst, function()
		return item.Source
	end)
	local after = checksum(inst.Source)
	table.insert(done, item.Entry.Short .. (if after == item.Entry.New then " ok" else " MISMATCH " .. after))
end
return "pushed: " .. table.concat(done, ", ")
