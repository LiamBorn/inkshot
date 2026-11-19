--[[ Lay a draft's Screen out in an off-viewport W x H box (Edit mode) and POST every GuiObject (visible or not) with its
	box (relative to the box, design px when W x H = 1920 x 1080), look and attributes to the local receiver.
	usage: loadstring(GetAsync(".../tools/dump.lua"))()(guiPath, w, h, postUrl) ]]
return function(path: string, W: number, H: number, url: string)
	local HS = game:GetService("HttpService")
	local node: Instance = game.StarterGui.UI
	for part in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(part) :: Instance
		assert(node, "missing " .. path)
	end
	local src = node :: ScreenGui
	local holder = Instance.new("ScreenGui")
	holder.Name = "_lhp_import_dump"
	holder.Archivable = false
	holder.IgnoreGuiInset = true
	holder.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	holder.Enabled = false
	holder.Parent = game.StarterGui
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(W, H)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = holder
	local screen = src.Screen:Clone()
	screen.Parent = box
	task.wait()
	task.wait()
	local o = box.AbsolutePosition
	local function c3(c: Color3) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end
	local items = {}
	local function walk(inst: Instance, rel: string, shown: boolean)
		for _, c in inst:GetChildren() do
			if c:IsA("GuiObject") then
				local p, s = c.AbsolutePosition - o, c.AbsoluteSize
				local e: { [string]: any } = { p = rel .. c.Name, c = c.ClassName, x = p.X, y = p.Y, w = s.X, h = s.Y, z = c.ZIndex,
					r = c.Rotation, v = c.Visible, sh = shown and c.Visible, bg = c3(c.BackgroundColor3), bt = c.BackgroundTransparency }
				local corner = c:FindFirstChildOfClass("UICorner")
				if corner then e.cr = { corner.CornerRadius.Scale, corner.CornerRadius.Offset } end
				for _, k in c:GetChildren() do
					if k:IsA("UIStroke") then
						local g = k:FindFirstChildOfClass("UIGradient")
						e.st = { c3(k.Color), k.Transparency, k.Thickness, k.ApplyStrokeMode.Name, g ~= nil }
					elseif k:IsA("UIGradient") then
						local cs, ts = {}, {}
						for _, kp in k.Color.Keypoints do table.insert(cs, { kp.Time, c3(kp.Value) }) end
						for _, kp in k.Transparency.Keypoints do table.insert(ts, { kp.Time, kp.Value }) end
						e.gr = { rot = k.Rotation, c = cs, t = ts }
					elseif k:IsA("UIShadow") then
						e.ds = { k.Offset.X.Offset, k.Offset.Y.Offset, k.BlurRadius.Offset, c3(k.Color), k.Transparency }
					elseif k:IsA("UIPadding") then
						e.pad = { k.PaddingTop.Scale, k.PaddingBottom.Scale }
					end
				end
				if c:IsA("TextLabel") or c:IsA("TextButton") then
					e.t = c.Text
					e.tc = c3(c.TextColor3)
					e.tt = c.TextTransparency
					e.f = c.FontFace.Family
					e.fw = c.FontFace.Weight.Name
					e.ax = c.TextXAlignment.Name
				end
				if c:IsA("ImageLabel") or c:IsA("ImageButton") then
					e.i = c.Image
					e.ic = c3(c.ImageColor3)
					e.it = c.ImageTransparency
					e.sc = c.ScaleType.Name
					if c.ScaleType == Enum.ScaleType.Slice then
						local r = c.SliceCenter
						e.slice = { r.Min.X, r.Min.Y, r.Max.X, r.Max.Y, c.SliceScale }
					end
				end
				local attrs = {}
				for k, v in c:GetAttributes() do
					attrs[k] = if typeof(v) == "Color3" then "#" .. v:ToHex() else (if typeof(v) == "UDim2" or typeof(v) == "Vector2" then tostring(v) else v)
				end
				if next(attrs) then e.a = attrs end
				table.insert(items, e)
				walk(c, rel .. c.Name .. ".", shown and c.Visible)
			end
		end
	end
	walk(screen, "", true)
	local gattrs = {}
	for k, v in src:GetAttributes() do gattrs[k] = v end
	local kids = {}
	for _, c in src:GetChildren() do table.insert(kids, c.Name .. ":" .. c.ClassName) end
	local body = HS:JSONEncode({ gui = path, w = W, h = H, attrs = gattrs, kids = kids,
		props = { Enabled = src.Enabled, IgnoreGuiInset = src.IgnoreGuiInset, ScreenInsets = src.ScreenInsets.Name,
			ZIndexBehavior = src.ZIndexBehavior.Name, ResetOnSpawn = src.ResetOnSpawn, DisplayOrder = src.DisplayOrder },
		items = items })
	holder:Destroy()
	return HS:PostAsync(url, body, Enum.HttpContentType.ApplicationJson)
end
