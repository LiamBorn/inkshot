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
table.insert(jobs, { name = "WeaponLoadoutLayout", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponLoadoutLayout", beforeLen = 14191, beforeSum = 2945952672, afterLen = 14859, afterSum = 2079897856, edits = {
	{ "Layout.ConsoleScale = 0.92\n", "Layout.ConsoleScale = 0.92\n-- (2026-11-20, lobby UI scale pass W2; the user: \"Make the console description bigger too\") PLAN \194\1676 \"the description a\n-- step bigger (+2 px)\" on a TV: the description's box grows by this from its top-left (it is left-aligned, TextScaled),\n-- so its lines draw 16 px at 1080p (14 before), 11 at 720p, 32 at 4K; it stays inside the title card\nLayout.ConsoleDescription = Vector2.new(1.06, 1.15)\n" },
	{ "\t\t\tif mode == \"Console\" then\n\t\t\t\tboard.Size = UDim2.fromScale(Layout.ConsoleScale, Layout.ConsoleScale)\n\t\t\tend\n", "\t\t\tif mode == \"Console\" then\n\t\t\t\tboard.Size = UDim2.fromScale(Layout.ConsoleScale, Layout.ConsoleScale)\n\t\t\t\tlocal desc = find(board, \"Info.TitleCard.Description\")\n\t\t\t\tif desc ~= nil then\n\t\t\t\t\tlocal b = boxOf(desc, true)\n\t\t\t\t\tlocal g = Layout.ConsoleDescription\n\t\t\t\t\tput(desc, { x = b.x, y = b.y, w = b.w * g.X, h = b.h * g.Y }) -- restore() puts the authored box back\n\t\t\t\tend\n\t\t\tend\n" }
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
