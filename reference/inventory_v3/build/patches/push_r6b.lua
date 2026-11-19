local SES = game:GetService("ScriptEditorService")
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function apply(m, hunks, baseLen, baseCk, wantLen, wantCk)
	local src = m.Source
	if not (#src == baseLen and ck(src) == baseCk) then return m.Name .. ": base " .. #src .. " " .. ck(src) end
	for i, h in hunks do
		local a, e = string.find(src, h[1], 1, true)
		if a == nil then return m.Name .. ": hunk " .. i .. " not found" end
		if string.find(src, h[1], e + 1, true) ~= nil then return m.Name .. ": hunk " .. i .. " not unique" end
		src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, e + 1)
	end
	if not (#src == wantLen and ck(src) == wantCk) then return m.Name .. ": result " .. #src .. " " .. ck(src) end
	local fn, err = loadstring(src)
	if fn == nil then return m.Name .. ": compile " .. tostring(err) end
	SES:UpdateSourceAsync(m, function() return src end)
	return m.Name .. ": pushed " .. #m.Source .. " " .. ck(m.Source)
end
local out = {}
table.insert(out, apply(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs, {
{ [==[-- screen pt per local px of a board part: every UIScale from it up to the board (the board's Fit included)
function Binder._screenK(self: any, obj: Instance): number
	local k = 1
	local x: Instance? = obj
	local stop = self.board.Parent
	while x ~= nil and x ~= stop do
		for _, c in x:GetChildren() do
			if c:IsA("UIScale") then
				k *= c.Scale
			end
		end
		x = x.Parent
	end
	return k
end
]==], [==[-- screen pt per local px of a board part: the layout's UIScales from it up to the board (the groups' Place, the board's
-- Fit). The motion Poses are left out: they breathe with hover / press / the entrance (r6b: they made 44 read 43.6).
function Binder._screenK(self: any, obj: Instance): number
	local k = 1
	local x: Instance? = obj
	local stop = self.board.Parent
	while x ~= nil and x ~= stop do
		for _, c in x:GetChildren() do
			if c:IsA("UIScale") and (c.Name == "Place" or c.Name == "Fit") then
				k *= c.Scale
			end
		end
		x = x.Parent
	end
	return k
end
]==] }
}, 92706, 4279581546, 92880, 2064470315))
return table.concat(out, "\n")
