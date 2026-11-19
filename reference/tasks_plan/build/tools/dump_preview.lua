-- dump_preview.lua — TASKS build (2026-11-19): Studio draws nothing while the Mac is locked, so the preview's visible
-- parts are printed into Studio's log (TKDUMP <tag> <i> <chunk>) and tools/redraw.py paints them from the uploaded PNGs.
-- Run in Edit after the preview driver has bound the binder on StarterGui.TasksPreview (state in _G.TasksPreview).
local HttpService = game:GetService("HttpService")
local TAG = (...) or "rest"
local g = game.StarterGui:FindFirstChild("TasksPreview")
assert(g ~= nil, "no TasksPreview")
local items = {}
local function rgb(c: Color3) return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) } end
local function scaleOf(inst: Instance): number
	local k = 1
	local node: Instance? = inst
	while node ~= nil and node ~= g do
		local s = node:FindFirstChildOfClass("UIScale")
		if s ~= nil then
			k *= s.Scale
		end
		node = node.Parent
	end
	return k
end
local function walk(inst: Instance, clip: { number }?, order: number)
	if inst:IsA("GuiObject") then
		if not inst.Visible then
			return
		end
		local p, s = inst.AbsolutePosition, inst.AbsoluteSize
		local e: { [string]: any } = { n = inst.Name, x = p.X, y = p.Y, w = s.X, h = s.Y, c = clip }
		if math.abs(inst.Rotation) > 0.01 then e.r = inst.Rotation end
		if inst.BackgroundTransparency < 1 then
			e.bg = rgb(inst.BackgroundColor3)
			e.bgT = inst.BackgroundTransparency
		end
		local grad = inst:FindFirstChildOfClass("UIGradient")
		if grad ~= nil and grad.Enabled then
			local cs, ts = {}, {}
			for _, k in grad.Color.Keypoints do table.insert(cs, { k.Time, rgb(k.Value) }) end
			for _, k in grad.Transparency.Keypoints do table.insert(ts, { k.Time, k.Value }) end
			e.gr = { c = cs, t = ts, r = grad.Rotation, o = { grad.Offset.X, grad.Offset.Y } }
		end
		local corner = inst:FindFirstChildOfClass("UICorner")
		if corner ~= nil then e.cr = { corner.CornerRadius.Scale, corner.CornerRadius.Offset } end
		local stroke = inst:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil and stroke.Enabled and stroke.Transparency < 1 then
			e.st = { stroke.Thickness, rgb(stroke.Color), stroke.Transparency, stroke.ApplyStrokeMode.Name }
		end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			local img = (inst :: any).Image :: string
			if img ~= "" and (inst :: any).ImageTransparency < 1 then
				e.img = string.match(img, "%d+")
				e.imgT = (inst :: any).ImageTransparency
				e.tint = rgb((inst :: any).ImageColor3)
				if (inst :: any).ScaleType == Enum.ScaleType.Tile then
					local ts = (inst :: any).TileSize :: UDim2
					e.tile = { ts.X.Scale * s.X + ts.X.Offset, ts.Y.Scale * s.Y + ts.Y.Offset }
				elseif (inst :: any).ScaleType == Enum.ScaleType.Fit then
					e.fit = true
				end
			end
		end
		if inst:IsA("TextLabel") and inst.TextTransparency < 1 and inst.Text ~= "" then
			e.t = inst.Text
			e.rich = inst.RichText
			e.ts = inst.TextSize * scaleOf(inst)
			e.tc = rgb(inst.TextColor3)
			e.tT = inst.TextTransparency
			e.ax = string.sub(inst.TextXAlignment.Name, 1, 1)
		end
		e.o = order
		table.insert(items, e)
		if inst.ClipsDescendants then
			local r = { p.X, p.Y, p.X + s.X, p.Y + s.Y }
			if clip ~= nil then
				r = { math.max(r[1], clip[1]), math.max(r[2], clip[2]), math.min(r[3], clip[3]), math.min(r[4], clip[4]) }
			end
			clip = r
		end
	end
	-- children: by ZIndex, then child order (ZIndexBehavior Sibling)
	local kids = {}
	for i, ch in inst:GetChildren() do
		if ch:IsA("GuiObject") then
			table.insert(kids, { ch, ch.ZIndex, i })
		end
	end
	table.sort(kids, function(a, b)
		if a[2] ~= b[2] then
			return a[2] < b[2]
		end
		return a[3] < b[3]
	end)
	for _, k in kids do
		walk(k[1], clip, order + 1)
	end
end
local root = g:FindFirstChild("Missions")
walk(root, nil, 0)
local json = HttpService:JSONEncode({ size = { g.AbsoluteSize.X, g.AbsoluteSize.Y }, items = items })
local n = 0
for i = 1, #json, 900 do
	n += 1
	print("TKDUMP " .. TAG .. " " .. n .. " " .. string.sub(json, i, i + 899))
end
print("TKDUMP_END " .. TAG .. " " .. n .. " " .. #json)
return TAG .. ": " .. #items .. " items, " .. n .. " chunks, " .. #json .. " bytes"
