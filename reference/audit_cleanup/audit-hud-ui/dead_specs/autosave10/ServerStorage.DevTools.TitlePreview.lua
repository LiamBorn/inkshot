--!nocheck
--[[
	TitlePreview — Edit-mode preview of title looks (titles build, helper B1, 2026-10-12; DevTools only).
	Builds a non-Archivable ScreenGui in StarterGui with each title rendered at a FIXED time (Tween / RenderStepped do
	not run while Studio is idle), for screen_capture comparisons against reference/titles/media.

	  local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	  local TP = F.new():Require(game.ServerStorage.DevTools.TitlePreview)
	  TP.Show({ "FrostGlint", "GoldVolt" }, 5.4)                     -- grid, Preview surface, Size 64
	  TP.Show("FrostGlint", { 0.05, 0.15, 0.3, 0.5, 0.8, 1.2, 2.4 })  -- one row per id, one column per time
	  TP.Show("GoldVolt", 5.4, { Size = 78, At = Vector2.new(620, 430), Background = Color3.fromRGB(150, 160, 178) })
	  TP.Clear()                                                       -- (or TP.Clear("C1") for an Owner)
	Options: Name ("Liam"), Size (64), Surface ("Preview" | "Overhead" | "Row"), Ink (Color3, cobalt), Lod ("Full"),
	  Owner (suffix: ScreenGui "TitlesPreview_<Owner>", so helpers don't clear each other), Cols, Background (Color3),
	  At (Vector2: one title centred at that screen px, like the stills' x 620 y 430), Labels (true), Rows (true: also
	  draw each title as a server-list row under it, RowSize 22), Steps (frames stepped up to t, default 1), Cam (0).
	Returns a summary string (look id, ready, width, pooled objects per title).
]]

local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local StarterPlayer = game:GetService("StarterPlayer")

local Titles = StarterPlayer.StarterPlayerScripts.Client.UI.Titles
local TitleRender = require(Titles.TitleRender)

local TitlePreview = {}

local COBALT = Color3.fromRGB(47, 91, 255)
local LABEL_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local function guiName(owner)
	return if owner and owner ~= "" then "TitlesPreview_" .. owner else "TitlesPreview"
end

function TitlePreview.Clear(owner)
	local old = StarterGui:FindFirstChild(guiName(owner))
	if old then
		old:Destroy()
	end
end

local function label(parent, text, x, y, size)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AutoLocalize = false
	l.FontFace = LABEL_FONT
	l.TextSize = size or 16
	l.TextColor3 = Color3.fromRGB(200, 196, 230)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Size = UDim2.fromOffset(400, (size or 16) + 4)
	l.Position = UDim2.fromOffset(x, y)
	l.ZIndex = 1
	l.Parent = parent
	return l
end

local function waitReady(renders)
	local deadline = os.clock() + 8
	while os.clock() < deadline do
		local all = true
		for _, r in renders do
			if not r.Ready then
				all = false
				break
			end
		end
		if all then
			return true
		end
		task.wait(0.05)
	end
	return false
end

function TitlePreview.Show(ids, t, opts)
	opts = opts or {}
	if type(ids) == "string" then
		ids = { ids }
	end
	local times = if type(t) == "table" then t else { t or 5.4 }
	local size = opts.Size or 64
	local surface = opts.Surface or "Preview"
	local name = opts.Name or "Liam"
	local ink = opts.Ink or COBALT
	local lod = opts.Lod or "Full"
	local steps = math.max(1, opts.Steps or 1)

	TitlePreview.Clear(opts.Owner)
	local gui = Instance.new("ScreenGui")
	gui.Name = guiName(opts.Owner)
	gui.Archivable = false
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local bg = Instance.new("Frame")
	bg.Name = "Backdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = opts.Background or Color3.fromRGB(42, 47, 69)
	bg.ZIndex = 0
	bg.Parent = gui

	local cells = {}
	if opts.At then
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.AnchorPoint = Vector2.new(0.5, 0.5)
		cell.Size = UDim2.fromOffset(size * 8, size * 4)
		cell.Position = UDim2.fromOffset(opts.At.X, opts.At.Y)
		cell.Parent = bg
		table.insert(cells, { frame = cell, id = ids[1], t = times[1] })
	else
		local multiTime = #times > 1
		local cellW = math.floor(size * (if multiTime then 4.2 else 7))
		local cellH = math.floor(size * (if opts.Rows then 4.2 else 3.4))
		local cols = if multiTime then #times else (opts.Cols or math.max(1, math.floor(1880 / cellW)))
		local index = 0
		for _, id in ids do
			for _, tt in times do
				local col, row = index % cols, index // cols
				index += 1
				local cell = Instance.new("Frame")
				cell.Name = id .. "@" .. tostring(tt)
				cell.BackgroundTransparency = 1
				cell.Size = UDim2.fromOffset(cellW, cellH)
				cell.Position = UDim2.fromOffset(20 + col * cellW, 20 + row * cellH)
				cell.Parent = bg
				if opts.Labels ~= false then
					label(cell, id .. "  t=" .. tostring(tt), 6, 2, 14)
				end
				table.insert(cells, { frame = cell, id = id, t = tt })
			end
		end
	end

	local renders = {}
	for _, c in cells do
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Size = UDim2.fromOffset(4, 4)
		holder.Position = if opts.At then UDim2.fromScale(0.5, 0.5)
			elseif opts.Rows then UDim2.fromScale(0.5, 0.42)
			else UDim2.fromScale(0.5, 0.55)
		holder.Parent = c.frame
		c.render = TitleRender.new(holder, c.id, name, { Size = size, Surface = surface, Ink = ink })
		c.render:SetCam(opts.Cam or 0)
		table.insert(renders, c.render)
		if opts.Rows then
			local rowBar = Instance.new("Frame")
			rowBar.BackgroundColor3 = Color3.fromRGB(30, 26, 52)
			rowBar.BorderSizePixel = 0
			rowBar.ClipsDescendants = true
			rowBar.AnchorPoint = Vector2.new(0.5, 0.5)
			rowBar.Size = UDim2.fromOffset(260, 44)
			rowBar.Position = UDim2.fromScale(0.5, 0.86)
			rowBar.Parent = c.frame
			local rowHolder = Instance.new("Frame")
			rowHolder.BackgroundTransparency = 1
			rowHolder.AnchorPoint = Vector2.new(0.5, 0.5)
			rowHolder.Size = UDim2.fromOffset(4, 4)
			rowHolder.Position = UDim2.fromScale(0.35, 0.5)
			rowHolder.Parent = rowBar
			c.row = TitleRender.new(rowHolder, c.id, name, { Size = opts.RowSize or 22, Surface = "Row", Ink = ink })
			table.insert(renders, c.row)
		end
	end
	gui.Parent = StarterGui
	local ready = waitReady(renders)

	local lines = {}
	for _, c in cells do
		for step = 1, steps do
			local tt = if steps == 1 then c.t else c.t * step / steps
			c.render:Step(tt, 1 / 60, lod)
			if c.row then
				c.row:Step(tt, 1 / 60, lod)
			end
		end
		local s = c.render:Stats()
		table.insert(
			lines,
			string.format(
				"%s t=%.2f look=%s ready=%s w=%.1f h=%.1f painter=%d visible=%d name=%d total=%d",
				c.id,
				c.t,
				c.render.LookId,
				tostring(c.render.Ready),
				c.render.Width,
				c.render.Height,
				s.Painter,
				s.PainterVisible,
				s.Name,
				s.Total
			)
		)
	end
	-- let the pictures arrive before a capture
	local images = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("ImageLabel") and d.Image ~= "" then
			table.insert(images, d)
		end
	end
	if #images > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(images)
		end)
	end
	table.insert(lines, "ready=" .. tostring(ready) .. " gui=" .. gui:GetFullName())
	return table.concat(lines, "\n")
end

return TitlePreview
