local SES = game:GetService("ScriptEditorService")
local DRY = false
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		if part ~= "game" then
			node = node:FindFirstChild(part)
			assert(node ~= nil, "missing " .. path)
		end
	end
	return node
end
local report = {}
local jobs = {}
table.insert(jobs, { name = "InventoryScreenTabs.r3", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs", beforeLen = 95361, beforeSum = 1363671930, afterLen = 95242, afterSum = 3833200472, edits = {
	{ "\tif label.AbsoluteSize.X > 1 and (not label.TextFits or (label.TextBounds.Y > 0 and label.TextBounds.Y < 11)) then\n", "\tif label.AbsoluteSize.X > 1 and not label.TextFits then\n" },
	{ "-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor\n-- size, or only fits drawn under 11 px tall (phones, tablets: \"NEON ARCADE CRATE\" lost its last word below the box or\n-- squeezed to 8 pt), drops its trailing CRATE; the card shows the crate and the info panel keeps the whole name.\n-- Checked again after every build and layout (Binder._fitNames).\n", "-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor\n-- size (phones, tablets: \"NEON ARCADE CRATE\" lost its last word below the box) drops its trailing CRATE; the card shows\n-- the crate and the info panel keeps the whole name. Checked again after every build and layout (Binder._fitNames).\n" }
} })
-- every job is checked before anything is written (all or none)
local ready = {}
for _, j in jobs do
	local inst = find(j.path)
	local src = inst.Source
	if #src ~= j.beforeLen or sum(src) ~= j.beforeSum then
		if #src == j.afterLen and sum(src) == j.afterSum then
			table.insert(report, j.name .. ": already applied")
			continue
		end
		error(j.name .. ": live source changed (" .. #src .. " / " .. sum(src) .. ", expected " .. j.beforeLen .. " / " .. j.beforeSum .. ")", 0)
	end
	for _, e in j.edits do
		local a, b = string.find(src, e[1], 1, true)
		assert(a ~= nil, j.name .. ": anchor missing: " .. string.sub(e[1], 1, 60))
		assert(string.find(src, e[1], b + 1, true) == nil, j.name .. ": anchor twice: " .. string.sub(e[1], 1, 60))
		src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
	end
	assert(#src == j.afterLen and sum(src) == j.afterSum, j.name .. ": result " .. #src .. " / " .. sum(src) .. " expected " .. j.afterLen .. " / " .. j.afterSum)
	local fn, err = loadstring(src)
	assert(fn ~= nil, j.name .. ": compile: " .. tostring(err))
	table.insert(ready, { j = j, inst = inst, src = src })
end
for _, r in ready do
	if DRY then
		table.insert(report, r.j.name .. ": DRY ok -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	else
		SES:UpdateSourceAsync(r.inst, function()
			return r.src
		end)
		local back = r.inst.Source
		assert(#back == r.j.afterLen and sum(back) == r.j.afterSum, r.j.name .. ": read-back mismatch")
		table.insert(report, r.j.name .. ": pushed " .. r.j.beforeLen .. " / " .. r.j.beforeSum .. " -> " .. r.j.afterLen .. " / " .. r.j.afterSum)
	end
end
return table.concat(report, "\n")
