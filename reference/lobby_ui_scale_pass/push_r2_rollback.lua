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
table.insert(jobs, { name = "InventoryScreenTabs", path = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs", beforeLen = 95242, beforeSum = 3833200472, afterLen = 94119, afterSum = 3773680538, edits = {
	{ "\t\tif gl ~= nil then\n\t\t\tgl.Visible = geo.Glyphs\n\t\tend\n\tend\n\tself:_fitNames() -- (2026-11-20, scale pass I1) the names on the new card size\n\tself:_thumb()\nend\n", "\t\tif gl ~= nil then\n\t\t\tgl.Visible = geo.Glyphs\n\t\tend\n\tend\n\tself:_thumb()\nend\n" },
	{ "\tself:_fitNames() -- (2026-11-20, scale pass I1) the cards are placed now\n\t-- canvas\n\tlocal rows = math.ceil(slots / 3)\n", "\t-- canvas\n\tlocal rows = math.ceil(slots / 3)\n" },
	{ "\t\tfitName(sname, card.Name)\n", "\t\tsname.Text = card.Name\n" },
	{ "\t\tfitName(rname, card.Name)\n", "\t\trname.Text = card.Name\n" },
	{ "-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor\n-- size (phones, tablets: \"NEON ARCADE CRATE\" lost its last word below the box) drops its trailing CRATE; the card shows\n-- the crate and the info panel keeps the whole name. Checked again after every build and layout (Binder._fitNames).\nlocal function fitName(label: Instance?, name: string)\n\tif label == nil or not label:IsA(\"TextLabel\") then\n\t\treturn\n\tend\n\tlabel.Text = name\n\tif label.AbsoluteSize.X > 1 and not label.TextFits then\n\t\tlocal short = string.gsub(name, \"%s+[Cc][Rr][Aa][Tt][Ee]$\", \"\")\n\t\tif short ~= name then\n\t\t\tlabel.Text = short\n\t\tend\n\tend\nend\n\nfunction Binder._fitNames(self: any)\n\tfor _, rec in self.cards or {} do\n\t\tif rec.card ~= nil and rec.rest ~= nil and rec.sel ~= nil then\n\t\t\tfitName(rec.rest:FindFirstChild(\"ItemName\"), rec.card.Name)\n\t\t\tfitName(rec.sel:FindFirstChild(\"ItemName\"), rec.card.Name)\n\t\tend\n\tend\nend\n\nfunction Binder._makeCard(self: any, i: number, card: any?): any\n", "function Binder._makeCard(self: any, i: number, card: any?): any\n" }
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
