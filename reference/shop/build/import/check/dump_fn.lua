-- Layout dump for a local redraw when Studio isn't drawing (shop-import 2026-11-04): lays a copy of the draft's Screen out
-- in a 1920 x 1080 box off-viewport and lists every visible GuiObject in draw order (Sibling ZIndex: a parent, then its
-- children by ZIndex / order) as compact arrays:
-- {class, x, y, w, h, absRot, bgRGB|0, bgT, cornerScale, cornerOffset, image, tintRGB, imgT, scaleType, text, font, textRGB, textT, alignX, textBoundsH, strokeT|-1}
return function(src)
	local HS = game:GetService("HttpService")
	local holder = Instance.new("ScreenGui")
	holder.Name = "Dump" .. src.Name
	holder.Archivable = false
	holder.IgnoreGuiInset = true
	holder.Parent = game.StarterGui
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(1920, 1080)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = holder
	local screen = src.Screen:Clone()
	screen.Parent = box
	task.wait()
	task.wait()
	local o = box.AbsolutePosition
	local items = {}
	local function r1(v) return math.round(v * 10) / 10 end
	local function rgb(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
	local function walk(g)
		if not g.Visible then return end
		local p, s = g.AbsolutePosition - o, g.AbsoluteSize
		local corner = g:FindFirstChildOfClass("UICorner")
		local e = { g.ClassName, r1(p.X), r1(p.Y), r1(s.X), r1(s.Y), r1(g.AbsoluteRotation),
			if g.BackgroundTransparency < 1 then rgb(g.BackgroundColor3) else 0, r1(g.BackgroundTransparency),
			corner and corner.CornerRadius.Scale or 0, corner and corner.CornerRadius.Offset or 0 }
		if g:IsA("ImageLabel") or g:IsA("ImageButton") then
			e[11], e[12], e[13], e[14] = g.Image, rgb(g.ImageColor3), r1(g.ImageTransparency), g.ScaleType.Name
		end
		if g:IsA("TextLabel") then
			local st = g:FindFirstChildOfClass("UIStroke")
			e[11], e[12], e[13], e[14] = "", { 255, 255, 255 }, 1, ""
			e[15], e[16], e[17], e[18], e[19], e[20], e[21] = g.Text, g.FontFace.Family .. ":" .. g.FontFace.Weight.Name, rgb(g.TextColor3), r1(g.TextTransparency), g.TextXAlignment.Name, r1(g.TextBounds.Y), st and r1(st.Transparency) or -1
		end
		table.insert(items, e)
		local kids = {}
		for i, c in g:GetChildren() do if c:IsA("GuiObject") then table.insert(kids, { c, i }) end end
		table.sort(kids, function(a, b) if a[1].ZIndex ~= b[1].ZIndex then return a[1].ZIndex < b[1].ZIndex end return a[2] < b[2] end)
		for _, k in kids do walk(k[1]) end
	end
	local ok, err = pcall(walk, screen)
	holder:Destroy()
	if not ok then return "dump failed: " .. tostring(err) end
	return HS:JSONEncode({ size = { 1920, 1080 }, items = items })
end
