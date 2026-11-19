-- read-only: live facts for the dead-spec triage (audit-hud-ui, 11-13)
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local out = {}
local ATTRS = { "Design", "Version", "Layout", "Spawn", "Look", "Style", "MotionStyle", "Bound" }
local function attrs(inst)
	local t = {}
	for _, a in ATTRS do
		local v = inst:GetAttribute(a)
		if v ~= nil then
			table.insert(t, a .. "=" .. tostring(v))
		end
	end
	return table.concat(t, " ")
end
local ui = game.StarterGui:FindFirstChild("UI")
table.insert(out, "UI:")
for _, c in ui:GetChildren() do
	if c.Name ~= "Drafts" then
		table.insert(out, "  " .. c.Name .. " [" .. c.ClassName .. "] " .. attrs(c))
	end
end
local drafts = ui:FindFirstChild("Drafts")
local names = {}
for _, c in (if drafts then drafts:GetChildren() else {}) do
	table.insert(names, c.Name .. (if attrs(c) ~= "" then "{" .. attrs(c) .. "}" else ""))
end
table.sort(names)
table.insert(out, "Drafts (" .. #names .. "): " .. table.concat(names, ", "))
local ss = {}
for _, c in game.ServerStorage:GetChildren() do
	table.insert(ss, c.Name .. "[" .. c.ClassName .. "]")
end
table.sort(ss)
table.insert(out, "ServerStorage: " .. table.concat(ss, ", "))
SPECS_PLACEHOLDER
local diff = {}
for _, s in SPECS do
	local inst = resolve(s[1])
	if inst == nil then
		table.insert(diff, "MISSING " .. s[1])
	elseif sum(inst.Source) ~= s[2] then
		table.insert(diff, "CHANGED " .. s[1] .. " live " .. sum(inst.Source) .. " (" .. #inst.Source .. " B) autosave " .. s[2])
	end
end
table.insert(out, "spec diffs vs autosave: " .. #diff)
for _, d in diff do
	table.insert(out, "  " .. d)
end
return table.concat(out, "\n")
