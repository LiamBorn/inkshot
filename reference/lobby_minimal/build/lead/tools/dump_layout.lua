--[[ Lobby Minimal device check / preview without screen_capture (Studio not drawing).
	Run in Edit with a bound preview whose binder exposes :Refit() and :Step(dt):
	  local D = loadstring(HttpService:GetAsync("http://127.0.0.1:<port>/tools/dump_layout.lua"))()
	  D.dump(rootFrame, binder, { { 1920, 1080 }, { 844, 390 } }, "http://127.0.0.1:<port>/save?dir=dumps&name=<screen>")
	For each size: root.Size = fromOffset(w, h), binder:Refit(), a few Steps, then every visible GuiObject's box
	(relative to the root) and look are POSTed as JSON (one file per size: <name>_<w>x<h>.json).
	render_dump.py draws them (Builder Sans, the uploaded icons by id) and checks: off-root boxes, small touch
	targets in phone mode, tiny text. ]]
local Http = game:GetService("HttpService")
local D = {}

local function c3(c) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end

local function shown(g)
	local n = g
	while n do
		if n:IsA("GuiObject") and not n.Visible then return false end
		if n:IsA("LayerCollector") then break end
		n = n.Parent
	end
	return true
end

function D.collect(root)
	local o = root.AbsolutePosition
	local out = {}
	local function walk(inst, depth, z)
		for _, c in inst:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then
				local p, s = c.AbsolutePosition - o, c.AbsoluteSize
				local e = { n = c.Name, c = c.ClassName, d = depth, x = p.X, y = p.Y, w = s.X, h = s.Y, z = c.ZIndex,
					r = c.Rotation, bg = c3(c.BackgroundColor3), bt = c.BackgroundTransparency,
					btn = c:IsA("GuiButton") or nil, sel = c.Selectable or nil }
				local corner = c:FindFirstChildOfClass("UICorner")
				if corner then e.cr = corner.CornerRadius.Offset end
				for _, k in c:GetChildren() do
					if k:IsA("UIStroke") and k.Enabled then e.st = { c3(k.Color), k.Transparency, k.Thickness } end
				end
				if c:IsA("TextLabel") or c:IsA("TextButton") or c:IsA("TextBox") then
					e.t = c.Text e.tc = c3(c.TextColor3) e.tt = c.TextTransparency e.ts = c.TextSize
					e.tw = c.FontFace.Weight.Name e.ax = c.TextXAlignment.Name e.ay = c.TextYAlignment.Name e.wr = c.TextWrapped
				end
				if c:IsA("ImageLabel") or c:IsA("ImageButton") then
					e.i = c.Image e.ic = c3(c.ImageColor3) e.it = c.ImageTransparency
				end
				local scale = 1
				local n = c
				while n and n ~= root do
					for _, k in n:GetChildren() do if k:IsA("UIScale") then scale *= k.Scale end end
					n = n.Parent
				end
				e.k = scale
				table.insert(out, e)
				walk(c, depth + 1)
			end
		end
	end
	walk(root, 0)
	return out
end

function D.dump(root, binder, sizes, url)
	local results = {}
	local base = root.Size
	for _, sz in sizes do
		root.Size = UDim2.fromOffset(sz[1], sz[2])
		task.wait()
		if binder.Refit then binder:Refit() end
		for _ = 1, 30 do binder:Step(1 / 30) end
		task.wait()
		local nodes = D.collect(root)
		local body = Http:JSONEncode({ w = sz[1], h = sz[2], mode = (binder.Inspect and binder:Inspect().Mode) or "?", nodes = nodes })
		local name = string.format("%dx%d.json", sz[1], sz[2])
		local ok, res = pcall(function() return Http:PostAsync(url .. "_" .. name, body) end)
		table.insert(results, name .. " " .. #nodes .. " " .. (if ok then res else ("ERR " .. tostring(res))))
	end
	root.Size = base
	if binder.Refit then binder:Refit() end
	return table.concat(results, "\n")
end

return D
