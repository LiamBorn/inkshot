-- Missions (ms-import): layout dump of Drafts.MissionsScreen_Import ("draft") or Drafts.PassScreen_Missions ("template") for a visual check while Studio can't capture (Studio Edit mode).
-- Lays a copy of the draft's Screen out in an off-viewport 1920 x 1080 box (the Scaler's maths at factor 1 = the
-- authored values), waits two frames, and writes every visible GuiObject's absolute box (relative to the box),
-- rotation, ZIndex path, background / gradient / corner / stroke, picture and text to the draft's attribute
-- "LayoutDump" (JSON). Read it back with a plain return, then clear it. render_layout.py redraws it locally.
-- Runs in task.spawn (frame waits are slow while Studio is loaded); nothing is left behind but the attribute.
local Http = game:GetService("HttpService")
local WHICH = _G.msimport and _G.msimport.dumpTarget or "draft"
local drafts = game.StarterGui.UI.Drafts
local src = if WHICH == "template" then drafts.PassScreen_Missions.Missions else drafts.MissionsScreen_Import.Screen
_G.msimport = _G.msimport or {}
_G.msimport.dump = "running"
task.spawn(function()
	local holder = Instance.new("ScreenGui")
	holder.Name = "MissionsImportDump"
	holder.Archivable = false
	holder.IgnoreGuiInset = true -- (enabled so it gets laid out; its box sits at x 6000, off the viewport, as probe.lua's)
	holder.Parent = game.StarterGui
	local ok, err = pcall(function()
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(1920, 1080)
		box.Position = UDim2.fromOffset(6000, 0)
		box.BackgroundTransparency = 1
		box.Parent = holder
		local screen = src:Clone()
		screen.Parent = box
		local fit = screen:FindFirstChild("Board") and screen.Board:FindFirstChild("Fit")
		if fit then fit.Scale = 1 end
		task.wait()
		task.wait()
		local origin = box.AbsolutePosition
		local out = { Viewport = { 1920, 1080 }, Items = {} }
		local function hex(c: Color3) return c:ToHex() end
		local function visibleChain(o: Instance): boolean
			local x: Instance? = o
			while x ~= nil and x ~= box do
				if x:IsA("GuiObject") and not x.Visible then return false end
				x = x.Parent
			end
			return true
		end
		local function absRotation(o: Instance): number
			local r = 0
			local x: Instance? = o
			while x ~= nil and x ~= box do
				if x:IsA("GuiObject") then r += x.Rotation end
				x = x.Parent
			end
			return r
		end
		local function zpath(o: Instance): { number }
			local list = {}
			local x: Instance? = o
			while x ~= nil and x ~= box do
				if x:IsA("GuiObject") then table.insert(list, 1, x.ZIndex) end
				x = x.Parent
			end
			return list
		end
		local order = 0
		for _, d in screen:GetDescendants() do
			if d:IsA("GuiObject") and visibleChain(d) then
				order += 1
				local item: any = {
					Path = string.sub(d:GetFullName(), #screen:GetFullName() + 2),
					Class = d.ClassName, Order = order, Z = zpath(d),
					X = d.AbsolutePosition.X - origin.X, Y = d.AbsolutePosition.Y - origin.Y, W = d.AbsoluteSize.X, H = d.AbsoluteSize.Y,
					R = absRotation(d), Clip = d.ClipsDescendants, BgT = d.BackgroundTransparency, Bg = hex(d.BackgroundColor3),
				}
				local corner = d:FindFirstChildOfClass("UICorner")
				if corner then item.Corner = { corner.CornerRadius.Scale, corner.CornerRadius.Offset } end
				local stroke = d:FindFirstChildOfClass("UIStroke")
				if stroke and stroke.Enabled then
					item.Stroke = { stroke:GetAttribute("BaseThickness") or stroke.Thickness, hex(stroke.Color), stroke.Transparency, stroke.ApplyStrokeMode.Name }
				end
				local grad = d:FindFirstChildOfClass("UIGradient")
				if grad and grad.Enabled then
					local keys, tk = {}, {}
					for _, k in grad.Color.Keypoints do table.insert(keys, { k.Time, hex(k.Value) }) end
					for _, k in grad.Transparency.Keypoints do table.insert(tk, { k.Time, k.Value }) end
					item.Grad = { Rotation = grad.Rotation, Color = keys, Transparency = tk, Offset = { grad.Offset.X, grad.Offset.Y } }
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					item.Image = d.Image
					item.ImgT = d.ImageTransparency
					item.ImgC = hex(d.ImageColor3)
					item.Rect = { d.ImageRectOffset.X, d.ImageRectOffset.Y, d.ImageRectSize.X, d.ImageRectSize.Y }
					item.ScaleType = d.ScaleType.Name
					if d.ScaleType == Enum.ScaleType.Slice then item.Slice = { d.SliceCenter.Min.X, d.SliceCenter.Min.Y, d.SliceCenter.Max.X, d.SliceCenter.Max.Y, d.SliceScale } end
				end
				if d:IsA("TextLabel") then
					item.Text = d.Text
					item.TxtT = d.TextTransparency
					item.TxtC = hex(d.TextColor3)
					item.XAlign = d.TextXAlignment.Name
				end
				table.insert(out.Items, item)
			end
		end
		_G.msimport.dump = Http:JSONEncode(out)
	end)
	holder:Destroy()
	if not ok then
		_G.msimport.dump = "ERROR " .. tostring(err)
	end
end)
return "started"
