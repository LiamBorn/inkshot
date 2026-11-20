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
table.insert(jobs, { name = "InventoryScreenTabs.r5", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs", beforeLen = 95361, beforeSum = 1363671930, afterLen = 96129, afterSum = 1317528923, edits = {
	{ "\tlocal R = self.R\n\t-- the grid window (phone: taller)\n", "\tlocal R = self.R\n\t-- (2026-11-20, lobby UI scale pass I2; the user: \"Make the CONTENTS label bigger on phones too\") on a phone the\n\t-- CONTENTS pill's words grow 22 -> 27 board px (8.3 pt -> 10.2 on an iPhone SE, 9.1 -> 11.2 on an iPhone 15); the\n\t-- pill keeps its size (its UIScale is the hover / press motion's) and the words still fit it. Bases kept in a table:\n\t-- UiScale reads Base* attributes.\n\tdo\n\t\tlocal k = if mode == \"Phone\" then 27 / 22 else 1\n\t\tself._contentsBase = self._contentsBase or {}\n\t\tfor _, name in { \"Label\", \"LabelShadow\" } do\n\t\t\tlocal l = find(R.contents, name)\n\t\t\tif l ~= nil and l:IsA(\"TextLabel\") then\n\t\t\t\tlocal base = self._contentsBase[name] or l.TextSize\n\t\t\t\tself._contentsBase[name] = base\n\t\t\t\tl.TextSize = math.floor(base * k + 0.5)\n\t\t\tend\n\t\tend\n\tend\n\t-- the grid window (phone: taller)\n" }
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
