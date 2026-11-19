--!nocheck
-- C1 dev helper (not installed in the game): zoomed Edit-mode title preview for screen_capture.
-- Renders each cell at its real Size (32 overhead / 22 row) under a UIScale zoom, so UIStroke glows (capped at ~12 px
-- by the engine) look like the stills (size 32 x 2.45). Owner gui: StarterGui.TitlesPreview_C1.
-- cells = { { Id, T, At = Vector2, Zoom = 2.45, Size = 32, Surface = "Preview", Name = "Liam", Cam = 0, Row = false } }
return function(cells, opts)
	opts = opts or {}
	local StarterGui = game:GetService("StarterGui")
	for _, g in StarterGui:GetChildren() do
		if string.find(g.Name, "TitlesPreview") and g.Name ~= "TitlesPreview_C1" then
			return "BUSY " .. g.Name
		end
	end
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local TitleRender = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender)
	local old = StarterGui:FindFirstChild("TitlesPreview_C1")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TitlesPreview_C1"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = opts.Background or Color3.fromRGB(160, 170, 186)
	bg.Parent = gui
	local renders = {}
	for _, c in cells do
		local zoom = c.Zoom or 2.45
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromOffset(c.At.X, c.At.Y)
		holder.Size = UDim2.fromOffset(if c.Row then 260 else 4, if c.Row then 44 else 4)
		if c.Row then
			holder.BackgroundTransparency = 0
			holder.BackgroundColor3 = Color3.fromRGB(30, 26, 52)
			holder.ClipsDescendants = true
		end
		local sc = Instance.new("UIScale")
		sc.Scale = zoom
		sc.Parent = holder
		holder.Parent = bg
		local mount = holder
		if c.Row then
			mount = Instance.new("Frame")
			mount.BackgroundTransparency = 1
			mount.AnchorPoint = Vector2.new(0.5, 0.5)
			mount.Size = UDim2.fromOffset(4, 4)
			mount.Position = UDim2.fromScale(0.35, 0.5)
			mount.Parent = holder
		end
		local r = TitleRender.new(mount, c.Id, c.Name or "Liam", {
			Size = c.Size or (if c.Row then 22 else 32),
			Surface = c.Surface or (if c.Row then "Row" else "Preview"),
			Ink = c.Ink,
		})
		r:SetCam(c.Cam or 0)
		c.render = r
		table.insert(renders, r)
		if c.Label then
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Text = c.Label
			l.TextSize = 14
			l.TextColor3 = Color3.fromRGB(40, 40, 60)
			l.Size = UDim2.fromOffset(200, 18)
			l.AnchorPoint = Vector2.new(0.5, 0)
			l.Position = UDim2.fromOffset(c.At.X, c.At.Y + (c.LabelDy or 60))
			l.Parent = bg
		end
	end
	gui.Parent = StarterGui
	local deadline = os.clock() + 8
	while os.clock() < deadline do
		local all = true
		for _, r in renders do
			if not r.Ready then
				all = false
			end
		end
		if all then
			break
		end
		task.wait(0.05)
	end
	local lines = {}
	for _, c in cells do
		local steps = c.Steps or 1
		for s = 1, steps do
			c.render:Step(if steps == 1 then c.T else c.T * s / steps, 1 / 30, "Full")
		end
		local st = c.render:Stats()
		table.insert(lines, string.format("%s t=%.2f ready=%s w=%.1f gui=%d", c.Id, c.T, tostring(c.render.Ready), c.render.Width, st.GuiObjects))
	end
	local images = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("ImageLabel") and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	if #images > 0 then
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(images)
		end)
	end
	return table.concat(lines, "\n")
end
