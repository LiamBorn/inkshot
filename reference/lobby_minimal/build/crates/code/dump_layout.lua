-- dump_layout.lua (lm-crates, Edit): the bound preview clone (_G.CratePreview, StarterGui.CratePreview) at each device
-- size: Minimal root resized, the kit's fit refreshed, a frame stepped, every visible GuiObject's box posted as JSON to
-- serve.py (captures/<state>_<w>x<h>.json). __STATE__ names the binder state the caller set up.
local Http = game:GetService("HttpService")
local b = _G.CratePreview
local gui = game.StarterGui:FindFirstChild("CratePreview")
assert(b and gui, "run the preview first")
local root = gui.Minimal
local SIZES = { { 1920, 1080 }, { 2560, 1440 }, { 3840, 2160 }, { 1366, 768 }, { 1280, 720 }, { 1024, 768 }, { 1180, 820 },
	{ 932, 430 }, { 844, 390 }, { 800, 360 }, { 667, 375 } }
local ONLY = __ONLY__
local out = {}
for _, size in SIZES do
	local w, h = size[1], size[2]
	if ONLY and not (ONLY[1] == w and ONLY[2] == h) then
		continue
	end
	root.Size = UDim2.fromOffset(w, h)
	task.wait()
	b._fit:Refresh()
	b:Step(1 / 60)
	task.wait()
	local rootPos, rootSize = root.AbsolutePosition, root.AbsoluteSize
	local items = {}
	for _, d in gui:GetDescendants() do
		if not d:IsA("GuiObject") then
			continue
		end
		local visible = true
		local node: Instance? = d
		while node and node ~= gui do
			if node:IsA("GuiObject") and not node.Visible then
				visible = false
				break
			end
			node = node.Parent
		end
		if not visible then
			continue
		end
		local item: any = {
			Path = string.sub(d:GetFullName(), #gui:GetFullName() + 2),
			Class = d.ClassName,
			X = d.AbsolutePosition.X - rootPos.X,
			Y = d.AbsolutePosition.Y - rootPos.Y,
			W = d.AbsoluteSize.X,
			H = d.AbsoluteSize.Y,
			Z = d.ZIndex,
			BgT = d.BackgroundTransparency,
			Bg = d.BackgroundColor3:ToHex(),
		}
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			item.Text = d.ContentText ~= "" and d.ContentText or d.Text
			item.TextSize = d.TextSize
			item.TextT = d.TextTransparency
			item.TextColor = d.TextColor3:ToHex()
			item.AlignX = d.TextXAlignment.Name
			item.Bold = d.FontFace.Weight.Value >= 600
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			item.Image = d.Image
			item.ImageT = d.ImageTransparency
			item.ImageColor = d.ImageColor3:ToHex()
		end
		local corner = d:FindFirstChildOfClass("UICorner")
		if corner then
			item.Radius = corner.CornerRadius.Offset
		end
		local stroke = d:FindFirstChildOfClass("UIStroke")
		if stroke then
			item.Stroke = stroke.Color:ToHex()
			item.StrokeT = stroke.Transparency
		end
		table.insert(items, item)
	end
	local doc = { State = "__STATE__", W = w, H = h, Root = { X = rootPos.X, Y = rootPos.Y, W = rootSize.X, H = rootSize.Y },
		Mode = b._fit.Mode, Scale = b._fit.Scale, Inspect = b:Inspect(), Items = items }
	-- the binder's Inspect may carry non-JSON values: keep only plain fields
	doc.Inspect = { Phase = doc.Inspect.Phase, Mode = doc.Inspect.Mode, Title = doc.Inspect.Title, SummaryPlain = doc.Inspect.SummaryPlain,
		AgainVisible = doc.Inspect.AgainVisible, AgainLabel = doc.Inspect.AgainLabel, Hints = doc.Inspect.Hints }
	local name = string.format("__STATE___%dx%d.json", w, h)
	local reply = Http:PostAsync("http://127.0.0.1:8907/save?dir=captures&name=" .. name, Http:JSONEncode(doc), Enum.HttpContentType.TextPlain)
	table.insert(out, name .. " " .. #items .. " items, mode " .. doc.Mode .. ", " .. tostring(reply))
end
root.Size = UDim2.fromScale(1, 1)
task.wait()
b._fit:Refresh()
return table.concat(out, "\n")
