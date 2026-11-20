-- Lobby UI scale pass (2026-11-20): the size harness, kept in _G.LSP next to the measuring library (measure.lua).
-- Roblox Studio's Edit viewport is one size (1464 x 640 here) and ScreenGuis always fill it, so:
--   LSP.stage(src, W, H)  a SurfaceGui whose canvas is EXACTLY W x H (FixedSize; its AbsoluteSize = the canvas) on a
--                         hidden part, holding clones of the ScreenGui's children + its attributes. A binder bound on it
--                         lays the screen out for that size (every binder here reads gui.AbsoluteSize). SurfaceGuis do not
--                         show in an Edit screen_capture, so it is for measuring only.
--   LSP.show(cells)       copies each laid-out stage into a non-Archivable ScreenGui "LSP_Show" as a W x H "Device"
--                         frame under one UIScale (a faithful, uniformly shrunk picture: Scale and Offset parts, texts and
--                         strokes all shrink together), with the unsafe strips (red) and Roblox's top-bar buttons box
--                         (yellow outline, GuiService.TopbarInset 208 x 58 measured on PC, after the left inset).
--   LSP.clear()           destroys every stage and the show gui.
-- Nothing here is Archivable; nothing is written to the live templates.
local StarterGui = game:GetService("StarterGui")
local LSP = _G.LSP

local function folder()
	local f = workspace:FindFirstChild("LSP_Stages")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LSP_Stages"
		f.Archivable = false
		f.Parent = workspace
	end
	return f
end

function LSP.stage(src: ScreenGui, W: number, H: number, tag: string?)
	local part = Instance.new("Part")
	part.Name = (tag or src.Name) .. "_" .. W .. "x" .. H
	part.Archivable = false
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(4, 4, 0.2)
	part.CFrame = CFrame.new(0, -4000, 0)
	part.Parent = folder()
	local sg = Instance.new("SurfaceGui")
	sg.Name = src.Name
	sg.Archivable = false
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(W, H)
	sg.ZIndexBehavior = src.ZIndexBehavior
	sg.LightInfluence = 0
	sg.Adornee = part
	for k, v in src:GetAttributes() do
		sg:SetAttribute(k, v)
	end
	for _, c in src:GetChildren() do
		local cc = c:Clone()
		if cc then
			cc.Parent = sg
		end
	end
	sg.Parent = part
	return sg, part
end

function LSP.clear()
	local f = workspace:FindFirstChild("LSP_Stages")
	if f then
		f:Destroy()
	end
	local s = StarterGui:FindFirstChild("LSP_Show")
	if s then
		s:Destroy()
	end
end

-- cells = { { sg = SurfaceGui, W, H, label, safe = {L, T, R, B}, inner = {x, y, w, h}?, bar = true? } }, left to right
function LSP.show(cells, opts)
	opts = opts or {}
	local old = StarterGui:FindFirstChild("LSP_Show")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LSP_Show"
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 900
	gui.ZIndexBehavior = cells[1].sg.ZIndexBehavior
	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	bg.ZIndex = -100
	bg.Parent = gui
	local vp = workspace.CurrentCamera.ViewportSize
	local pad, labelH = 8, 16
	local total = 0
	for _, c in cells do
		total += c.W / c.H
	end
	-- one row: every cell the same drawn height, as tall as fits
	local h = math.min(vp.Y - 2 * pad - labelH, (vp.X - pad * (#cells + 1)) / total)
	local x = pad
	for i, c in cells do
		local k = h / c.H
		local dev = Instance.new("Frame")
		dev.Name = "Device" .. i
		dev.Size = UDim2.fromOffset(c.W, c.H)
		dev.Position = UDim2.fromOffset(x, pad)
		dev.BackgroundColor3 = opts.world or Color3.fromRGB(70, 92, 120)
		dev.ClipsDescendants = true
		dev.ZIndex = -50
		local sc = Instance.new("UIScale")
		sc.Scale = k
		sc.Parent = dev
		-- the stage's laid-out tree, kept in its own W x H box at (0, 0)
		-- c.inner = {x, y, w, h}: a DeviceSafeInsets gui's own box inside the device (its stage is w x h)
		local holder = Instance.new("Frame")
		holder.Name = "Screen"
		local inner = c.inner
		holder.Size = if inner then UDim2.fromOffset(inner[3], inner[4]) else UDim2.fromScale(1, 1)
		holder.Position = if inner then UDim2.fromOffset(inner[1], inner[2]) else UDim2.new()
		holder.BackgroundTransparency = 1
		holder.Parent = dev
		-- binders make runtime parts with Archivable = false (rows, splats); Clone() skips those, so mark the STAGE's
		-- own copies archivable first (the stage hangs under a non-Archivable part: nothing is saved)
		for _, d in c.sg:GetDescendants() do
			d.Archivable = true
		end
		for _, ch in c.sg:GetChildren() do
			local cc = ch:Clone()
			if cc then
				cc.Parent = holder
			end
		end
		-- a UITextSizeConstraint counts absolute px, so under the picture's UIScale it must shrink with it (else a
		-- TextScaled label hits its floor in the picture although it fits on the device)
		for _, d in holder:GetDescendants() do
			if d:IsA("UITextSizeConstraint") then
				local lo = math.max(1, math.floor(d.MinTextSize * k + 0.5))
				d.MinTextSize = lo
				d.MaxTextSize = math.max(lo, math.floor(d.MaxTextSize * k + 0.5))
			end
		end
		-- overlays: unsafe strips and the top-bar box
		local s = c.safe or { 0, 0, 0, 0 }
		local function strip(name, px, py, sx, sy)
			if sx <= 0 or sy <= 0 then
				return
			end
			local f = Instance.new("Frame")
			f.Name = name
			f.Position = UDim2.fromOffset(px, py)
			f.Size = UDim2.fromOffset(sx, sy)
			f.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
			f.BackgroundTransparency = 0.6
			f.BorderSizePixel = 0
			f.ZIndex = 1000
			f.Parent = dev
		end
		strip("UnsafeL", 0, 0, s[1], c.H)
		strip("UnsafeR", c.W - s[3], 0, s[3], c.H)
		strip("UnsafeT", 0, 0, c.W, s[2])
		strip("UnsafeB", 0, c.H - s[4], c.W, s[4])
		if c.bar ~= false then
			local b = Instance.new("Frame")
			b.Name = "TopBarBox"
			b.Position = UDim2.fromOffset(s[1], 0)
			b.Size = UDim2.fromOffset(208, 58)
			b.BackgroundTransparency = 1
			b.ZIndex = 1001
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(255, 220, 0)
			st.Thickness = 3 / k
			st.Parent = b
			b.Parent = dev
		end
		dev.Parent = gui
		local lab = Instance.new("TextLabel")
		lab.Name = "Label" .. i
		lab.BackgroundTransparency = 1
		lab.Position = UDim2.fromOffset(x, pad + h + 1)
		lab.Size = UDim2.fromOffset(c.W * k, labelH)
		lab.Font = Enum.Font.GothamBold
		lab.TextSize = 12
		lab.TextColor3 = Color3.new(1, 1, 1)
		lab.Text = c.label or (c.W .. "x" .. c.H)
		lab.Parent = gui
		x += c.W * k + pad
	end
	gui.Parent = StarterGui
	return gui
end

return LSP
