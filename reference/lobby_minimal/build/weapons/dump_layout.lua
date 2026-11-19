-- dump_layout.lua (lm-weapons): for each size in _G.WeaponsMinSizes (default the 11 contract sizes), resizes the
-- preview's Minimal root (preview_open.lua), refreshes the Fit, steps, and POSTs every visible GuiObject's box,
-- colours, text and picture to the build server (captures/layout_<w>x<h>.json) plus a device-check summary.
local Http = game:GetService("HttpService")
local p = _G.WeaponsMinPreview
assert(p, "run preview_open.lua first")
local b, gui = p.B, p.Gui
local root = gui.Minimal
local SIZES = _G.WeaponsMinSizes or { { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 }, { 1366, 768 }, { 1280, 720 }, { 1024, 768 },
	{ 1180, 820 }, { 932, 430 }, { 844, 390 }, { 800, 360 }, { 667, 375 } }
local TAG = _G.WeaponsMinTag or "state"
_G.WeaponsMinSizes, _G.WeaponsMinTag = nil, nil
local function shown(d)
	local node = d
	while node and node ~= gui do
		if node:IsA("GuiObject") and not node.Visible then return false end
		node = node.Parent
	end
	return true
end
local function hex(c) return string.format("%02x%02x%02x", math.floor(c.R * 255 + .5), math.floor(c.G * 255 + .5), math.floor(c.B * 255 + .5)) end
local summary = {}
for _, s in SIZES do
	local w, h = s[1], s[2]
	root.Size = UDim2.fromOffset(w, h)
	root.Position = UDim2.fromOffset(w / 2, h / 2)
	b._fit:Refresh()
	for _ = 1, 30 do b:Step(1 / 30) end
	local fit = b._fit.Scale
	local items = {}
	local off, smallText, smallTouch, overflow = {}, {}, {}, {}
	local rp, rs = root.AbsolutePosition, root.AbsoluteSize
	local function walk(node, depth)
		local kids = node:GetChildren()
		table.sort(kids, function(a, c)
			local za = a:IsA("GuiObject") and a.ZIndex or 0
			local zc = c:IsA("GuiObject") and c.ZIndex or 0
			return za < zc
		end)
		for _, d in kids do
			if d:IsA("GuiObject") and shown(d) then
				local ap, as = d.AbsolutePosition, d.AbsoluteSize
				local e = { n = d.Name, c = d.ClassName, x = ap.X - rp.X, y = ap.Y - rp.Y, w = as.X, h = as.Y, r = d.Rotation, z = depth,
					bg = hex(d.BackgroundColor3), bt = d.BackgroundTransparency }
				local corner = d:FindFirstChildOfClass("UICorner")
				if corner then e.cr = corner.CornerRadius.Offset * fit + corner.CornerRadius.Scale * math.min(as.X, as.Y) end
				local stroke = d:FindFirstChildOfClass("UIStroke")
				if stroke and stroke.Enabled then e.sc, e.st, e.sw = hex(stroke.Color), stroke.Transparency, stroke.Thickness * fit end
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					e.t, e.tc, e.tt, e.ts = d.Text, hex(d.TextColor3), d.TextTransparency, d.TextSize * fit
					e.ax, e.ay = d.TextXAlignment.Name, d.TextYAlignment.Name
					e.fw = d.FontFace.Weight.Name
					if d.Text ~= "" and d.TextTransparency < 0.9 then
						if d.TextSize < 13 then table.insert(smallText, d.Name .. "=" .. d.TextSize) end
						if not d.TextFits then table.insert(overflow, d:GetFullName():gsub("^.-Minimal%.", "") .. " '" .. d.Text .. "'") end
					end
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					e.im, e.ic, e.it = d.Image, hex(d.ImageColor3), d.ImageTransparency
					e.icon = d:GetAttribute("Icon")
				end
				if d:IsA("ViewportFrame") then e.vp = true end
				-- the item a picture host shows (rows / skin cards / the stage)
				e.path = d:GetFullName():gsub("^.-Minimal%.", "")
				if (d.Name ~= "Scrim") and as.X > 0 and as.Y > 0 and d.Name ~= "Templates" then
					if ap.X < rp.X - 1 or ap.Y < rp.Y - 1 or ap.X + as.X > rp.X + rs.X + 1 or ap.Y + as.Y > rp.Y + rs.Y + 1 then
						table.insert(off, e.path)
					end
				end
				if d:IsA("GuiButton") and b:Inspect().Mode == "Phone" and as.Y / fit < 44 - 0.5 then
					table.insert(smallTouch, e.path .. "=" .. string.format("%.0f", as.Y / fit))
				end
				table.insert(items, e)
				walk(d, depth + 1)
			end
		end
	end
	walk(root, 0)
	local s2 = b:Inspect()
	local doc = { W = w, H = h, Fit = fit, Mode = s2.Mode, Item = s2.Item, View = s2.View, Worn = s2.Worn, ShownSkin = s2.ShownSkin,
		Tab = s2.Tab, Rows = s2.Rows, Items = items }
	local name = string.format("layout_%s_%dx%d.json", TAG, w, h)
	Http:PostAsync("http://127.0.0.1:8903/save?dir=captures&name=" .. name, Http:JSONEncode(doc), Enum.HttpContentType.TextPlain)
	table.insert(summary, string.format("%dx%d %s fit=%.3f items=%d off=%d smallText=%d smallTouch=%d overflow=%d%s%s%s", w, h, s2.Mode, fit, #items,
		#off, #smallText, #smallTouch, #overflow,
		if #off > 0 then " OFF[" .. table.concat(off, ", ", 1, math.min(#off, 6)) .. "]" else "",
		if #smallTouch > 0 then " TOUCH[" .. table.concat(smallTouch, ", ", 1, math.min(#smallTouch, 8)) .. "]" else "",
		if #overflow > 0 then " OVERFLOW[" .. table.concat(overflow, " | ", 1, math.min(#overflow, 8)) .. "]" else ""))
end
return table.concat(summary, "\n")
