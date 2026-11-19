-- dump_layout.lua (lead, 2026-10-22): lays a copy of a draft's Screen out in a 1920 x 1080 box (Edit mode, no drawing
-- needed) and POSTs every visible GuiObject in draw order to the build server (check/studio_dump.json), in the format
-- reference/final_gameplay_hud_figma_export/check/redraw.py reads. Set DRAFT below.
local DRAFT = "MapVotingScreen_V2"
local H = game:GetService("HttpService")
local src = game.StarterGui.UI.Drafts:FindFirstChild(DRAFT) or game.StarterGui.UI:FindFirstChild(DRAFT)
assert(src, "no " .. DRAFT)
local holder = Instance.new("ScreenGui")
holder.Name = "MVDump"
holder.Archivable = false
holder.IgnoreGuiInset = true
holder.ScreenInsets = Enum.ScreenInsets.None
holder.ZIndexBehavior = src.ZIndexBehavior
local box = Instance.new("Frame")
box.Name = "Box"
box.Size = UDim2.fromOffset(1920, 1080)
box.BackgroundTransparency = 1
box.Parent = holder
local screen = src.Screen:Clone()
screen.Parent = box
holder.Parent = game.StarterGui
task.wait()
local origin = box.AbsolutePosition
local items = {}
local function c3(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
local function walk(g, path)
	if not g.Visible then return end
	local p = path .. "/" .. g.Name
	local e = { n = p, c = g.ClassName, x = g.AbsolutePosition.X - origin.X, y = g.AbsolutePosition.Y - origin.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
	if g.Rotation ~= 0 then e.r = g.Rotation end
	if g.BackgroundTransparency < 1 then e.bg = c3(g.BackgroundColor3); e.bgT = g.BackgroundTransparency end
	for _, k in g:GetChildren() do
		if k:IsA("UIGradient") and k.Enabled then
			local cs, ts = {}, {}
			for _, kp in k.Color.Keypoints do table.insert(cs, { kp.Time, c3(kp.Value) }) end
			for _, kp in k.Transparency.Keypoints do table.insert(ts, { kp.Time, kp.Value }) end
			e.gr = { rot = k.Rotation, c = cs, t = ts }
		elseif k:IsA("UICorner") then
			e.cr = { k.CornerRadius.Scale, k.CornerRadius.Offset }
		elseif k:IsA("UIStroke") and k.Enabled then
			e.st = { k.Thickness, c3(k.Color), k.Transparency, k.ApplyStrokeMode.Name }
		elseif k:IsA("UIShadow") then
			pcall(function() e.sh = { k.Offset.X, k.Offset.Y, 0, c3(k.Color), k.Transparency } end)
		end
	end
	if g:IsA("ImageLabel") or g:IsA("ImageButton") then
		e.img = g.Image; e.tint = c3(g.ImageColor3); e.imgT = g.ImageTransparency
	end
	if g:IsA("TextLabel") or g:IsA("TextButton") then
		e.t = g.Text; e.font = g.Font.Name; e.tc = c3(g.TextColor3); e.tT = g.TextTransparency
		e.ax = g.TextXAlignment.Name
	end
	table.insert(items, e)
	local kids = {}
	for i, k in g:GetChildren() do if k:IsA("GuiObject") then table.insert(kids, { k, i }) end end
	table.sort(kids, function(a, b) if a[1].ZIndex ~= b[1].ZIndex then return a[1].ZIndex < b[1].ZIndex end return a[2] < b[2] end)
	for _, k in kids do walk(k[1], p) end
end
walk(screen, "")
holder:Destroy()
local body = H:JSONEncode({ size = { 1920, 1080 }, items = items })
local r = H:PostAsync("http://127.0.0.1:8894/save?name=studio_dump.json&dir=check", body)
return "dumped " .. #items .. " parts: " .. r
