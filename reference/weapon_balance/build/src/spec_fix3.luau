local DRY = ...
local EDITS = {
	{ path = { "ServerStorage", "Tests", "Specials", "Integration", "SpecialLive.spec" }, old = [[		t.it("leaps under server control, slams, paints and damages with falloff", function()
			S.SpecialService:SetCharge(slammer.Id, 1)
]], new = [[		t.it("leaps under server control, slams, paints and damages with falloff", function()
			-- (2026-11-04) the lock test above shares this describe's bots and event list: its Activate / Rise / Cancel would
			-- open the phase list below (pre-existing since the 10-07 lock test; masked until the 11-03 armour change)
			table.clear(events)
			S.SpecialService:SetCharge(slammer.Id, 1)
]] },
}
-- spec_edit: exact, unique plain-text replacements in scripts whose names contain dots (multi_edit cannot reach them).
-- EDITS = { { path = { "ServerStorage", "Tests", "Combat", "Arsenal.spec" }, old = "...", new = "..." }, ... }
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(parts)
	local node = game
	for _, p in parts do
		node = node:FindFirstChild(p)
		if node == nil then
			return nil
		end
	end
	return node
end
local function count(hay, needle)
	local n, from = 0, 1
	while true do
		local i = string.find(hay, needle, from, true)
		if i == nil then
			return n
		end
		n += 1
		from = i + #needle
	end
end
local byScript, order, report = {}, {}, {}
for _, e in EDITS do
	local key = table.concat(e.path, "/")
	if byScript[key] == nil then
		byScript[key] = {}
		table.insert(order, key)
	end
	table.insert(byScript[key], e)
end
for _, key in order do
	local edits = byScript[key]
	local inst = resolve(edits[1].path)
	assert(inst ~= nil, "missing " .. key)
	local src = inst.Source
	local before = sum(src)
	for _, e in edits do
		local n = count(src, e.old)
		assert(n == 1, key .. ": expected 1 match, found " .. n .. " for: " .. string.sub(e.old, 1, 80))
		local i = string.find(src, e.old, 1, true)
		src = string.sub(src, 1, i - 1) .. e.new .. string.sub(src, i + #e.old)
	end
	if not DRY then
		SES:UpdateSourceAsync(inst, function() return src end)
	end
	table.insert(report, key .. " " .. before .. " -> " .. sum(src) .. (DRY and " (dry)" or ""))
end
return table.concat(report, "\n")
