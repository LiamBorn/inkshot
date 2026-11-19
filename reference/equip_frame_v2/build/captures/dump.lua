-- helper C (2026-10-14): read-only layout dump of StarterGui.EquipV2Preview for the offline renderer.
-- Returns a function(rootFilter?) -> JSON string. Never edits anything.
local HttpService = game:GetService("HttpService")

local function r(n)
	return math.floor(n * 100 + 0.5) / 100
end
local function c3(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end
local function v2(v)
	return { r(v.X), r(v.Y) }
end
local function udim(u)
	return { r(u.Scale), r(u.Offset) }
end

return function(filter: string?)
	local gui = game:GetService("StarterGui"):FindFirstChild("EquipV2Preview")
	if gui == nil then
		return HttpService:JSONEncode({ error = "no preview" })
	end
	local function effVisible(o)
		local p = o
		while p and p ~= gui do
			if p:IsA("GuiObject") and not p.Visible then
				return false
			end
			if p.Name == "Looks" then
				return false
			end
			p = p.Parent
		end
		return true
	end
	local list = {}
	local index = {}
	local order = 0
	local function walk(o)
		for _, c in o:GetChildren() do
			if c:IsA("GuiObject") then
				order += 1
				local myOrder = order
				if effVisible(c) then
					local path = c:GetFullName():gsub("^StarterGui%.EquipV2Preview%.", "")
					if filter == nil or path:sub(1, #filter) == filter then
						local e = {
							i = myOrder,
							p = path,
							c = c.ClassName,
							pos = v2(c.AbsolutePosition),
							size = v2(c.AbsoluteSize),
							rot = r(c.Rotation),
							arot = r(c.AbsoluteRotation),
							z = c.ZIndex,
							bg = c3(c.BackgroundColor3),
							bgt = r(c.BackgroundTransparency),
							clip = c.ClipsDescendants or nil,
							parent = index[c.Parent],
						}
						if c:IsA("CanvasGroup") then
							e.gt = r(c.GroupTransparency)
							e.gc = c3(c.GroupColor3)
						end
						if c:IsA("ImageLabel") or c:IsA("ImageButton") then
							e.img = c.Image
							e.ic = c3(c.ImageColor3)
							e.it = r(c.ImageTransparency)
							e.st = c.ScaleType.Name
							e.loaded = c.IsLoaded
							local vp = c:FindFirstChildWhichIsA("ViewportFrame")
							if vp then
								e.viewport = vp.Visible
							end
							if c.ImageRectSize ~= Vector2.zero then
								e.rect = { r(c.ImageRectOffset.X), r(c.ImageRectOffset.Y), r(c.ImageRectSize.X), r(c.ImageRectSize.Y) }
							end
							if c.ScaleType == Enum.ScaleType.Slice then
								local s = c.SliceCenter
								e.slice = { s.Min.X, s.Min.Y, s.Max.X, s.Max.Y }
								e.sscale = r(c.SliceScale)
							end
							if c.ScaleType == Enum.ScaleType.Tile then
								e.tile = { udim(c.TileSize.X), udim(c.TileSize.Y) }
							end
						end
						if c:IsA("TextLabel") or c:IsA("TextButton") or c:IsA("TextBox") then
							e.text = c.Text
							e.tc = c3(c.TextColor3)
							e.tt = r(c.TextTransparency)
							e.ts = c.TextSize
							e.tsc = c.TextScaled or nil
							e.font = c.Font.Name
							pcall(function()
								e.family = c.FontFace.Family
								e.weight = c.FontFace.Weight.Name
							end)
							e.tx = c.TextXAlignment.Name
							e.ty = c.TextYAlignment.Name
							e.tw = c.TextWrapped or nil
							e.rich = c.RichText or nil
							e.tb = v2(c.TextBounds)
							e.fits = c.TextFits
							if c.TextStrokeTransparency < 1 then
								e.tst = r(c.TextStrokeTransparency)
								e.tsc3 = c3(c.TextStrokeColor3)
							end
							e.lh = c.LineHeight ~= 1 and r(c.LineHeight) or nil
						end
						local mods = {}
						for _, m in c:GetChildren() do
							if m:IsA("UIStroke") and m.Enabled then
								table.insert(mods, {
									k = "stroke",
									col = c3(m.Color),
									th = r(m.Thickness),
									t = r(m.Transparency),
									mode = m.ApplyStrokeMode.Name,
									join = m.LineJoinMode.Name,
								})
								pcall(function()
									mods[#mods].spos = m.BorderStrokePosition.Name
								end)
								local g = m:FindFirstChildOfClass("UIGradient")
								if g and g.Enabled then
									mods[#mods].grad = true
								end
							elseif m:IsA("UICorner") then
								table.insert(mods, { k = "corner", cr = udim(m.CornerRadius) })
							elseif m:IsA("UIGradient") and m.Enabled then
								local ck, tk = {}, {}
								for _, kp in m.Color.Keypoints do
									table.insert(ck, { r(kp.Time), c3(kp.Value) })
								end
								for _, kp in m.Transparency.Keypoints do
									table.insert(tk, { r(kp.Time), r(kp.Value) })
								end
								table.insert(mods, { k = "grad", col = ck, tr = tk, rot = r(m.Rotation), off = v2(m.Offset) })
							elseif m:IsA("UIScale") then
								table.insert(mods, { k = "scale", s = r(m.Scale) })
							elseif m:IsA("UIPadding") then
								table.insert(mods, {
									k = "pad",
									l = udim(m.PaddingLeft),
									r = udim(m.PaddingRight),
									t = udim(m.PaddingTop),
									b = udim(m.PaddingBottom),
								})
							elseif m:IsA("UITextSizeConstraint") then
								table.insert(mods, { k = "tsc", min = m.MinTextSize, max = m.MaxTextSize })
							end
						end
						if #mods > 0 then
							e.m = mods
						end
						table.insert(list, e)
						index[c] = myOrder
					end
				end
				walk(c)
			elseif c:IsA("Folder") then
				walk(c)
			end
		end
	end
	walk(gui)
	return HttpService:JSONEncode({
		gui = { size = v2(gui.AbsoluteSize), zb = gui.ZIndexBehavior.Name, inset = gui.IgnoreGuiInset },
		n = #list,
		objs = list,
	})
end
