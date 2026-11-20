local m = [==[
-- Lobby UI scale pass (2026-11-20): shared measuring library, pasted into Edit-mode execute_luau and kept in _G.LSP.
-- M.scan(root, origin, opts) walks every DRAWN GuiObject under root (all ancestors Visible, something to draw:
-- a picture, a text, a filled background or a stroke), clips it by every ClipsDescendants ancestor and returns
-- rects relative to `origin` (a Vector2: the screen's top-left in absolute px). M.check(scan, W, H, opts) lists:
--   OFF   a drawn part past the screen / safe rect by > 1 px (opts.safe = {L, T, R, B} insets in screen px)
--   TEXT  a text whose rendered bounds overflow its box by > 1 px (not TextScaled-fitted; TextTruncate excused)
--   SMALL a text drawn smaller than opts.minText px (rendered line height; phones use GUI px = points)
--   OVER  two named groups (opts.groups = { name = GuiObject }) whose drawn parts overlap by > 1 px
-- M.centre(g, origin, W, H) = the left / right and top / bottom margins of a part (for "is it centred" checks).
local M = {}

local function isDrawn(g: GuiObject): boolean
	if g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox") then
		if (g :: any).Text ~= "" and (g :: any).TextTransparency < 0.99 then
			return true
		end
	end
	if g:IsA("ImageLabel") or g:IsA("ImageButton") then
		if (g :: any).Image ~= "" and (g :: any).ImageTransparency < 0.99 then
			return true
		end
	end
	if g:IsA("ViewportFrame") then
		return true
	end
	if g.BackgroundTransparency < 0.99 then
		return true
	end
	local st = g:FindFirstChildOfClass("UIStroke")
	if st and st.Enabled and st.Transparency < 0.99 and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
		return true
	end
	return false
end

-- drawn = all GuiObject ancestors up to the ScreenGui / LayerCollector are Visible
local function shown(g: Instance, stop: Instance?): boolean
	local p: Instance? = g
	while p and p ~= stop do
		if p:IsA("GuiObject") then
			if not p.Visible then
				return false
			end
		elseif p:IsA("LayerCollector") then
			return (p :: any).Enabled ~= false
		end
		p = p.Parent
	end
	return true
end

local function clipRect(g: GuiObject, stop: Instance?)
	local x0, y0 = g.AbsolutePosition.X, g.AbsolutePosition.Y
	local x1, y1 = x0 + g.AbsoluteSize.X, y0 + g.AbsoluteSize.Y
	local p = g.Parent
	local clipped = false
	while p and p ~= stop and not p:IsA("LayerCollector") do
		if p:IsA("GuiObject") and p.ClipsDescendants then
			local px0, py0 = p.AbsolutePosition.X, p.AbsolutePosition.Y
			local px1, py1 = px0 + p.AbsoluteSize.X, py0 + p.AbsoluteSize.Y
			if x0 < px0 then x0 = px0; clipped = true end
			if y0 < py0 then y0 = py0; clipped = true end
			if x1 > px1 then x1 = px1; clipped = true end
			if y1 > py1 then y1 = py1; clipped = true end
		end
		p = p.Parent
	end
	return x0, y0, x1, y1, clipped
end

local function short(g: Instance, root: Instance): string
	local parts = {}
	local p: Instance? = g
	while p and p ~= root do
		table.insert(parts, 1, p.Name)
		p = p.Parent
	end
	return table.concat(parts, ".")
end
M.short = short

-- the drawn scale of a part: the product of every UIScale on it and its ancestors
function M.drawScale(g: Instance): number
	local k = 1
	local p: Instance? = g
	while p and not p:IsA("LayerCollector") do
		local u = p:FindFirstChildOfClass("UIScale")
		if u then
			k *= u.Scale
		end
		p = p.Parent
	end
	return k
end

-- rendered text size in screen px: TextSize x the drawn scale; a TextScaled label is solved the way Roblox fits it
-- (the largest whole size <= 100 whose wrapped / one-line text fits the unscaled box)
local TS = game:GetService("TextService")
function M.textInfo(t: any)
	local k = M.drawScale(t)
	local w, h = t.AbsoluteSize.X, t.AbsoluteSize.Y
	local uw, uh = w / math.max(k, 1e-6), h / math.max(k, 1e-6)
	local size = t.TextSize
	if t.TextScaled then
		local lo, hi = 1, 100
		local con = t:FindFirstChildOfClass("UITextSizeConstraint")
		if con then
			hi = math.min(hi, con.MaxTextSize)
		end
		local bound = Vector2.new(if t.TextWrapped then uw else 1e5, 1e5)
		while lo < hi do
			local mid = math.ceil((lo + hi) / 2)
			local ok, sz = pcall(function()
				return TS:GetTextSize(t.Text, mid, t.Font, bound)
			end)
			if ok and sz.X <= uw + 0.5 and sz.Y <= uh + 0.5 then
				lo = mid
			else
				hi = mid - 1
			end
		end
		size = lo
		if con then
			size = math.max(size, con.MinTextSize)
		end
	end
	local one = 0
	pcall(function()
		one = TS:GetTextSize("Hg", size, t.Font, Vector2.new(1e5, 1e5)).Y
	end)
	local lines = if one > 0 then math.max(1, math.floor(t.TextBounds.Y / (one * k) + 0.5)) else 1
	return {
		str = string.sub(t.Text, 1, 40), bx = t.TextBounds.X, by = t.TextBounds.Y, w = w, h = h,
		scaled = t.TextScaled, wrapped = t.TextWrapped, trunc = t.TextTruncate ~= Enum.TextTruncate.None,
		fits = t.TextFits, lines = lines, px = size * k, k = k,
	}
end

function M.scan(root: Instance, origin: Vector2, opts: any?)
	opts = opts or {}
	local out = {}
	local list = root:GetDescendants()
	if root:IsA("GuiObject") then
		table.insert(list, 1, root)
	end
	for _, d in list do
		if d:IsA("GuiObject") and shown(d, nil) and isDrawn(d) and not (opts.skip and opts.skip(d)) then
			local x0, y0, x1, y1, clipped = clipRect(d, nil)
			if x1 - x0 > 0.5 and y1 - y0 > 0.5 then
				local e = {
					g = d,
					path = short(d, root),
					x0 = x0 - origin.X, y0 = y0 - origin.Y, x1 = x1 - origin.X, y1 = y1 - origin.Y,
					clipped = clipped,
				}
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					local t = d :: any
					if t.Text ~= "" and t.TextTransparency < 0.99 then
						e.text = M.textInfo(t)
					end
				end
				table.insert(out, e)
			end
		end
	end
	return out
end

local function ov(a, b)
	return a.x0 < b.x1 - 1 and b.x0 < a.x1 - 1 and a.y0 < b.y1 - 1 and b.y0 < a.y1 - 1
end
M.ov = ov

function M.check(scan, W: number, H: number, opts: any?)
	opts = opts or {}
	local s = opts.safe or { 0, 0, 0, 0 }
	local L, T, R, B = s[1], s[2], W - s[3], H - s[4]
	local probs = {}
	local function add(kind, msg)
		table.insert(probs, kind .. " " .. msg)
	end
	for _, e in scan do
		if not e.clipped or opts.clippedToo then
			local dx0, dy0, dx1, dy1 = L - e.x0, T - e.y0, e.x1 - R, e.y1 - B
			local worst = math.max(dx0, dy0, dx1, dy1)
			if worst > 1 and not (opts.offOk and opts.offOk(e)) then
				add("OFF", string.format("%s by %.0f px (%.0f,%.0f %.0fx%.0f)", e.path, worst, e.x0, e.y0, e.x1 - e.x0, e.y1 - e.y0))
			end
		end
		local t = e.text
		if t then
			if not t.trunc and (t.bx > t.w + 1.5 or t.by > t.h + 1.5) and not (opts.textOk and opts.textOk(e)) then
				add("TEXT", string.format("%s '%s' %.0fx%.0f in %.0fx%.0f", e.path, t.str, t.bx, t.by, t.w, t.h))
			end
			if t.trunc and t.fits == false and not (opts.textOk and opts.textOk(e)) then
				add("CUT", string.format("%s '%s' truncated in %.0fx%.0f", e.path, t.str, t.w, t.h))
			end
			if opts.minText and t.px > 0 and t.px < opts.minText and not (opts.smallOk and opts.smallOk(e)) then
				add("SMALL", string.format("%s '%s' %.1f px", e.path, t.str, t.px))
			end
		end
	end
	if opts.groups then
		local names = {}
		for n in opts.groups do
			table.insert(names, n)
		end
		table.sort(names)
		local per = {}
		for _, n in names do
			per[n] = {}
			local g = opts.groups[n]
			for _, e in scan do
				if e.g == g or e.g:IsDescendantOf(g) then
					table.insert(per[n], e)
				end
			end
		end
		for i = 1, #names do
			for j = i + 1, #names do
				local hit = nil
				for _, a in per[names[i]] do
					for _, b in per[names[j]] do
						if ov(a, b) then
							hit = a.path .. " x " .. b.path
							break
						end
					end
					if hit then break end
				end
				if hit and not (opts.overOk and opts.overOk(names[i], names[j])) then
					add("OVER", names[i] .. "/" .. names[j] .. ": " .. hit)
				end
			end
		end
	end
	return probs
end

-- margins of a part: left, right, top, bottom (screen px) and the centre offset
function M.centre(g: GuiObject, origin: Vector2, W: number, H: number)
	local x0 = g.AbsolutePosition.X - origin.X
	local y0 = g.AbsolutePosition.Y - origin.Y
	local x1, y1 = x0 + g.AbsoluteSize.X, y0 + g.AbsoluteSize.Y
	return {
		L = x0, R = W - x1, T = y0, B = H - y1,
		dx = ((x0 + x1) / 2) - W / 2, dy = ((y0 + y1) / 2) - H / 2,
		w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y,
	}
end

function M.rect(g: GuiObject, origin: Vector2)
	local x0 = g.AbsolutePosition.X - origin.X
	local y0 = g.AbsolutePosition.Y - origin.Y
	return string.format("%.0f,%.0f %.0fx%.0f", x0, y0, g.AbsoluteSize.X, g.AbsoluteSize.Y)
end

-- the 13 sizes of this pass: name, W, H, device, safe insets {L, T, R, B} inside W x H
M.SIZES = {
	{ "iPhone SE", 667, 375, "Phone", { 0, 0, 0, 0 } },
	{ "iPhone 15 notch", 852, 393, "Phone", { 59, 0, 59, 21 } },
	{ "Android 20:9", 844, 390, "Phone", { 0, 0, 0, 0 } },
	{ "iPad 4:3", 1024, 768, "Tablet", { 0, 0, 0, 0 } },
	{ "iPad Air", 1180, 820, "Tablet", { 0, 0, 0, 20 } },
	{ "Console 720p", 1280, 720, "Console", { 0, 0, 0, 0 } },
	{ "Steam Deck", 1280, 800, "PC", { 0, 0, 0, 0 } },
	{ "PC 1080p", 1920, 1080, "PC", { 0, 0, 0, 0 } },
	{ "Console 1080p", 1920, 1080, "Console", { 0, 0, 0, 0 } },
	{ "21:9", 2560, 1080, "PC", { 0, 0, 0, 0 } },
	{ "Ultrawide 1440", 3440, 1440, "PC", { 0, 0, 0, 0 } },
	{ "Console 4K", 3840, 2160, "Console", { 0, 0, 0, 0 } },
	{ "PC 4K", 3840, 2160, "PC", { 0, 0, 0, 0 } },
}

return M
]==]
local h = [==[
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
		for _, ch in c.sg:GetChildren() do
			local cc = ch:Clone()
			if cc then
				cc.Parent = holder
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
]==]
local fm, e1 = loadstring(m) assert(fm, e1)
_G.LSP = _G.LSP or {}
_G.LSP.M = fm()
local fh, e2 = loadstring(h) assert(fh, e2)
fh()
return 'LSP loaded ' .. #m .. ' + ' .. #h