--!strict
--[[
	SettingsTabs.Popup — the two pop-outs of the NewInkShot Settings rows (PLAN §5 M9 / M13; the preview's ui.dropdown / ui.pick /
	ui.palette / ui.pickColour):
	  Popup.dropdown(layer, anchor, labels, current, ctx) -> Popup   M9: the list grows from the box (scale 0.92 -> 1 + fade), the
	                                    options fade in 35 ms apart; it opens UPWARD when the list would leave the panel
	  Popup.palette(layer, anchor, colours, current, ctx) -> Popup   M13: 8 chips pop out under the swatch (Back Out from 0.9)
	  popup:Render(t) -> busy    popup:Move(dir)    popup:Pick(index?)    popup:Close(picked?)    popup:Destroy()
	  popup.Index (the choice)   popup.Closed (true once folded)   popup.Options (the option buttons, for pad selection)
	`anchor` = { x, y, w, h } of the control in the layer's design px, plus Bottom (the panel's bottom edge, design px) and Art
	(the control's white box picture to stretch behind the options, or nil). ctx = { M, Now, Wake, OnPick(index), Cue }.
	The pick itself is the row's (OnPick); this module only draws. Owner: the build's binder helper (2026-11-18).
]]

local Util = require(script.Parent.Util)

local Popup = {}
Popup.__index = Popup

local LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)
local WHITE = Color3.new(1, 1, 1)

local function button(name: string, parent: Instance, z: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Text = ""
	b.ZIndex = z
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Selectable = true
	local blank = Instance.new("Frame")
	blank.Name = "NoSelection"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)
	b.SelectionImageObject = blank
	blank.Parent = b
	b.Parent = parent
	return b
end

----------------------------------------------------------------------------------------------------------- dropdown
function Popup.dropdown(layer: Instance, anchor: any, labels: { string }, current: number, ctx: any): any
	local M = ctx.M
	local D = M.T.Dropdown
	local z = 60
	local optionH = D.OptionH or 40
	local gap = D.Gap or 6
	local pad = 6
	local h = #labels * optionH + pad * 2
	local below = anchor.y + anchor.h + gap
	local up = below + h > (anchor.Bottom or math.huge) - 4
	local top = if up then anchor.y - gap - h else below
	local root = Util.frame("DropdownList", layer)
	root.ZIndex = z
	root.AnchorPoint = Vector2.new(0.5, if up then 1 else 0)
	root.Position = UDim2.fromOffset(anchor.x + anchor.w / 2, if up then top + h else top)
	root.Size = UDim2.fromOffset(anchor.w, h)
	local scale = Util.scaleOf(root, "Pop")
	scale.Scale = D.Open.From or 0.92
	-- the box: the dropdown's own white art stretched (its slant), with its shadow; else a white frame
	if anchor.Shadow ~= nil then
		local shadow = anchor.Shadow:Clone()
		shadow.Name = "Shadow"
		shadow.AnchorPoint = Vector2.new(0.5, 0.5)
		shadow.Position = UDim2.new(0.5, 3.5, 0.5, 3.5)
		shadow.Size = UDim2.fromScale(1, 1)
		shadow.ZIndex = z
		shadow.Parent = root
	end
	local back: GuiObject
	if anchor.Art ~= nil then
		local art = anchor.Art:Clone()
		art.Name = "Box"
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		art.Size = UDim2.fromScale(1, 1)
		art.ZIndex = z + 1
		art.Parent = root
		back = art
	else
		local f = Util.frame("Box", root)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundTransparency = 0
		f.BackgroundColor3 = WHITE
		f.ZIndex = z + 1
		back = f
	end
	local options = {}
	local highlights = {}
	for i, label in labels do
		local y = pad + (i - 1) * optionH
		local b = button("Option" .. i, root, z + 3)
		b.Position = UDim2.fromOffset(anchor.w / 2, y + optionH / 2)
		b.Size = UDim2.fromOffset(anchor.w - 8, optionH)
		local hi = Util.frame("Highlight", b)
		hi.Position = UDim2.fromScale(0.5, 0.5)
		hi.Size = UDim2.fromScale(1, 0.9)
		hi.BackgroundColor3 = M.C.DropText
		hi.BackgroundTransparency = 1
		hi.ZIndex = z + 2
		local text = Instance.new("TextLabel")
		text.Name = "Label"
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0, 0.5)
		text.Position = UDim2.new(0, 10, 0.5, 1)
		text.Size = UDim2.new(1, -16, 0, 22)
		text.FontFace = LUCKIEST
		text.TextSize = 21
		text.TextScaled = true
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextColor3 = M.C.DropText
		text.Text = label
		text.ZIndex = z + 4
		text.Parent = b
		options[i] = b
		highlights[i] = hi
	end
	local self = setmetatable({
		Kind = "Dropdown",
		Root = root,
		Scale = scale,
		Options = options,
		Highlights = highlights,
		Index = current,
		Picked = nil,
		Up = up,
		OpenAt = ctx.Now(),
		CloseAt = nil,
		Closed = false,
		Group = Util.group("Dropdown", { root }),
		_back = back,
		_ctx = ctx,
		_connections = {},
	}, Popup)
	for i, b in options do
		table.insert(self._connections, b.Activated:Connect(function()
			self:Pick(i)
		end))
		table.insert(self._connections, b.MouseEnter:Connect(function()
			if self.CloseAt == nil then
				self.Index = i
				ctx.Wake(ctx.Now() + 0.2)
			end
		end))
	end
	Util.apply(self.Group, 0)
	ctx.Wake(self.OpenAt + 0.6)
	return self
end

----------------------------------------------------------------------------------------------------------- palette
function Popup.palette(layer: Instance, anchor: any, colours: { Color3 }, current: number, ctx: any): any
	local M = ctx.M
	local P = M.T.Palette
	local z = 60
	local chipW = P.Chip or 28
	local pitch, padX = chipW + 6, 8
	local w, h = #colours * pitch - 6 + padX * 2, 46
	local root = Util.frame("Palette", layer)
	root.ZIndex = z
	root.AnchorPoint = Vector2.new(1, 0)
	root.Position = UDim2.fromOffset(anchor.x + anchor.w, anchor.y + anchor.h + 10)
	root.Size = UDim2.fromOffset(w, h)
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = M.C.PalettePanel
	local scale = Util.scaleOf(root, "Pop")
	scale.Scale = P.Open.From or 0.9
	local options = {}
	local rings = {}
	for i, colour in colours do
		local b = button("Chip" .. i, root, z + 2)
		b.BackgroundTransparency = 0
		b.BackgroundColor3 = colour
		b.Position = UDim2.fromOffset(padX + (i - 1) * pitch + chipW / 2, 8 + 15)
		b.Size = UDim2.fromOffset(chipW, 30)
		local ring = Instance.new("UIStroke")
		ring.Name = "Ring"
		ring.Color = WHITE
		ring.Thickness = 3
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		ring.Transparency = if i == current then 0 else 1
		ring.Parent = b
		options[i] = b
		rings[i] = ring
	end
	local self = setmetatable({
		Kind = "Palette",
		Root = root,
		Scale = scale,
		Options = options,
		Rings = rings,
		Index = current,
		Picked = nil,
		OpenAt = ctx.Now(),
		CloseAt = nil,
		Closed = false,
		Group = Util.group("Palette", { root }),
		_ctx = ctx,
		_connections = {},
	}, Popup)
	for i, b in options do
		table.insert(self._connections, b.Activated:Connect(function()
			self:Pick(i)
		end))
		table.insert(self._connections, b.MouseEnter:Connect(function()
			if self.CloseAt == nil then
				self.Index = i
				ctx.Wake(ctx.Now() + 0.2)
			end
		end))
	end
	Util.apply(self.Group, 0)
	ctx.Wake(self.OpenAt + 0.6)
	return self
end

----------------------------------------------------------------------------------------------------------- shared
-- ◀▶ / ▲▼ while open: the choice moves (wraps)
function Popup.Move(self: any, dir: number)
	if self.CloseAt ~= nil then
		return
	end
	local n = #self.Options
	self.Index = ((self.Index - 1 + (if dir < 0 then -1 else 1)) % n) + 1
	self._ctx.Wake(self._ctx.Now() + 0.2)
end

-- a pick (click, tap, A): highlighted, then folded; the row applies it through OnPick
function Popup.Pick(self: any, index: number?)
	if self.CloseAt ~= nil then
		return
	end
	local i = index or self.Index
	self.Index = i
	self.Picked = i
	local ctx = self._ctx
	if ctx.OnPick ~= nil then
		ctx.OnPick(i)
	end
	self:Close(true)
end

-- folds (M9 fold 0.11 s Cubic In after 0.09 s for a pick; at once otherwise)
function Popup.Close(self: any, picked: boolean?)
	if self.CloseAt ~= nil then
		return
	end
	local ctx = self._ctx
	local spec = if self.Kind == "Palette" then ctx.M.T.Palette.Fold else ctx.M.T.Dropdown.Fold
	local t = ctx.Now()
	self.CloseAt = if picked then t else t - (spec.Delay or 0)
	if ctx.OnClose ~= nil then
		ctx.OnClose(picked == true)
	end
	ctx.Wake(t + 0.4)
end

function Popup.Render(self: any, t: number): boolean
	if self.Closed then
		return false
	end
	local ctx = self._ctx
	local M = ctx.M
	local e = t - self.OpenAt
	local alpha, scale
	if self.Kind == "Palette" then
		local P = M.T.Palette
		alpha = M.ease(P.Fade, e / P.Fade.Time)
		local from = P.Open.From or 0.9
		scale = from + (1 - from) * M.ease(P.Open, e / P.Open.Time)
		for i, ring in self.Rings do
			ring.Transparency = if i == self.Index then 0 else 1
		end
	else
		local D = M.T.Dropdown
		alpha = M.ease(D.Open, e / D.Open.Time)
		local from = D.Open.From or 0.92
		scale = from + (1 - from) * M.ease(D.Open, e / D.Open.Time)
		for i, hi in self.Highlights do
			local a = M.at(D.Option, e, i)
			Util.writeBase(self.Group, hi, "BackgroundTransparency", if i == self.Index then (D.Highlight or 0.88) else 1)
			local label = self.Options[i]:FindFirstChild("Label")
			if label ~= nil then
				Util.writeBase(self.Group, label, "TextTransparency", 1 - a)
			end
		end
	end
	local busy = e < 0.6
	if self.CloseAt ~= nil then
		local spec = if self.Kind == "Palette" then M.T.Palette.Fold else M.T.Dropdown.Fold
		local c = t - self.CloseAt - (spec.Delay or 0)
		local q = M.ease(spec, c / spec.Time)
		alpha *= 1 - q
		scale *= 1 - (1 - (spec.To or 0.96)) * q
		if c >= spec.Time then
			self.Closed = true
			self:Destroy()
			return false
		end
		busy = true
	end
	self.Scale.Scale = scale
	Util.apply(self.Group, alpha)
	return busy
end

function Popup.Destroy(self: any)
	for _, c in self._connections do
		c:Disconnect()
	end
	table.clear(self._connections)
	self.Closed = true
	if self.Root.Parent ~= nil then
		self.Root:Destroy()
	end
end

return Popup
