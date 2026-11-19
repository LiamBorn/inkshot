--!strict
--[[
	SettingsTabs.Rows — one row of the NewInkShot Settings list: the control and its micro-motion (PLAN §5; the preview's
	ui.toggle / ui.step / ui.setFrac / ui.release / ui.dropdown / ui.rebind / ui.bindKey / ui.cancelRebind / ui.moveAway /
	ui.unbind / ui.palette are the spec). Rows.new(proto, row, ctx) clones nothing: `proto` is the row's own copy.
	  Slider  M7 − / + (press 0.94, the fill eases 0.16 s Cubic Out, the value pops 1.12; held: repeats after 0.4 s every 0.08 s),
	          drag the track (the fill follows, the value prints live, the release pops it)
	  Toggle  M6 the knob slides 0.24 s Cubic Out, stretches 1.24 wide mid-way, pink <-> green cross at the middle; the pill presses
	  Drop    M9 opens the list (ctx.OpenDrop), the arrow turns 180, a pick pops the value 1.08
	  Key     M10 two slots: a click listens (KeyBindsController:Capture, 5 s; "PRESS A KEY" pulses 1.4 Hz), the D8 clash rule
	          moves a key from another action (that row shakes and shows its spare / default / "—"), Esc cancels with a pop, the
	          trash clears both keys (★ D24; KeyBinds.Clear slot 1, else only the spare), a pad shows the fixed button (★ D16)
	  Swatch  M13 the palette (ctx.OpenPalette); a pick recolours the swatch (CrosshairR / G / B)
	Every row: the hover / pad-focus outline (M3 / M14, your TOGGLE MATCH INFO look), a full-row Hit button (pad selection, tap
	to show the row in the info panel).
	view: Gui, Row, Kind, H, Hit, Group, Outline | :Render(t) -> busy | :Refresh(instant?) | :Activate() | :Adjust(dir) -> bool |
	      :SetOutline(on, focus?) | :IsDefault() | :ResetToDefault(delay) | :SetDevice(device, phone) | :Listening() | :StopListening()
	      | :MovedAway(slot) | :Destroy()
	ctx: { M, Binding, Fields, Keys (KeyBindsController?), KeyBinds?, Now, Wake(untilT), Cue(name), Device(), OnFocus(view, via),
	       OnChanged(view), OpenDrop(view), OpenPalette(view), StopOthers(view), MovedAway(actionId, slot), Swatches }
	Owner: the build's binder helper (2026-11-18).
]]

local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Util = require(script.Parent.Util)
local TabsLayout = require(script.Parent.Parent.Parent.Model.TabsLayout)

local Rows = {}
Rows.__index = Rows

local KEY_MAX_ONE, KEY_MAX_TWO = 110, 62 -- one key may use 110 px, two keys share their slots (<= 62 px each)
local PRESS_A_KEY = "PRESS A KEY"
local OUTLINE_DX, OUTLINE_DY, OUTLINE_W, OUTLINE_EXTRA_H = -4.6, -4.3, 521, 11 -- your TOGGLE MATCH INFO outline: 521 x (row + 11)

local function part(root: Instance, name: string): any
	return root:FindFirstChild(name)
end

local function hitButton(name: string, parent: Instance, z: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Text = ""
	b.ZIndex = z
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.Size = UDim2.fromScale(1, 1)
	b.Selectable = false
	b:SetAttribute("SettingsTabsRuntime", true)
	b.Parent = parent
	return b
end

local function keyWidth(text: string, size: number): number
	local ok, v = pcall(function(): Vector2
		return TextService:GetTextSize(text, size, Enum.Font.LuckiestGuy, Vector2.new(10000, 1000))
	end)
	return if ok then v.X else #text * size * 0.6
end

function Rows.new(proto: Frame, row: any, ctx: any): any
	local M = ctx.M
	local kind = row.Kind
	local gui = proto
	gui.Name = "Row_" .. row.Id
	gui.Visible = true
	local h = gui.Size.Y.Offset
	local self: any = setmetatable({
		Gui = gui,
		Row = row,
		Kind = kind,
		H = h,
		Group = Util.group("Row_" .. row.Id, { gui }),
		Outline = nil,
		OutlineA = Util.anim(0, M.T.Hover),
		_ctx = ctx,
		_connections = {},
		_k = {},
		_destroyed = false,
	}, Rows)
	-- the row's lowest layer: the Hit sits there, every control above it
	local minZ = math.huge
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") then
			minZ = math.min(minZ, child.ZIndex)
		end
	end
	if minZ == math.huge then
		minZ = 1
	end
	for _, name in { "Minus", "Plus", "Track", "Fill", "ValueBox", "Toggle", "Dropdown", "Key1", "Key2", "Trash", "Swatch", "Title", "Caption" } do
		local p = part(gui, name)
		if p ~= nil and p:IsA("GuiObject") and p.ZIndex <= minZ then
			p.ZIndex = minZ + 1
		end
	end
	local hit = hitButton("Hit", gui, minZ)
	hit.Selectable = true
	local blank = Instance.new("Frame")
	blank.Name = "NoSelection"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)
	blank.Parent = hit
	hit.SelectionImageObject = blank
	self.Hit = hit
	table.insert(self._connections, hit.Activated:Connect(function()
		ctx.OnFocus(self, "Tap")
		if ctx.Device() == "Gamepad" then
			self:Activate()
		end
	end))
	self:_words()
	self:_build()
	return self
end

----------------------------------------------------------------------------------------------------------- building
-- the row's words: the title (and caption) fitted to the room left of its control (TextScaled, one line)
local CONTROL_OF = { Slider = "ValueBox", Toggle = "Toggle", Drop = "Dropdown", Key = "Key1", Swatch = "Swatch" }
function Rows._words(self: any)
	local gui, row = self.Gui, self.Row
	local control = gui:FindFirstChild(CONTROL_OF[self.Kind] or "")
	local right = if control ~= nil and control:IsA("GuiObject") then Util.boxOf(control).x - 10 else 514 - 24
	if self.Kind == "Key" and control ~= nil then
		right = Util.boxOf(control).x - 6
	end
	for _, pair in { { "Title", row.Title }, { "Caption", row.Caption or "" } } do
		local holder = gui:FindFirstChild(pair[1])
		if holder ~= nil and holder:IsA("GuiObject") then
			local b = Util.boxOf(holder)
			local w = math.max(40, right - b.x)
			Util.placeText(holder, b.x, b.y, w, b.h)
			for _, label in Util.textLabels(holder) do
				label.TextScaled = true
				label.TextWrapped = true
				label.TextXAlignment = Enum.TextXAlignment.Left
			end
			Util.setText(holder, pair[2])
		end
	end
end

function Rows._build(self: any)
	local gui, ctx, kind = self.Gui, self._ctx, self.Kind
	local k = self._k
	local M = ctx.M
	if kind == "Slider" then
		k.Track = part(gui, "Track")
		k.Fill = part(gui, "Fill")
		k.Art = if k.Fill ~= nil then part(k.Fill, "Art") else nil
		k.ValueBox = part(gui, "ValueBox")
		k.Value = if k.ValueBox ~= nil then part(k.ValueBox, "Value") else part(gui, "Value")
		k.Minus, k.Plus = part(gui, "Minus"), part(gui, "Plus")
		local tb = Util.boxOf(k.Track)
		k.TrackBox = tb
		if k.Fill ~= nil then
			local fb = Util.boxOf(k.Fill)
			k.FillY, k.FillH = fb.y, fb.h
			k.Fill.AnchorPoint = Vector2.new(0, 0.5)
			if k.Art ~= nil then
				-- the clip shows the value's share of the art; the art keeps its authored spot (left-anchored)
				k.Fill.ClipsDescendants = true
				local ab = Util.boxOf(k.Art)
				k.Art.AnchorPoint = Vector2.new(0, 0.5)
				k.Art.Position = UDim2.fromOffset(ab.x, ab.y + ab.h / 2)
				k.ArtX, k.ArtW = ab.x, ab.w
			end
		end
		k.ValueScale = Util.scaleOf(k.Value or gui, "Pop")
		k.Frac = Util.anim(0, M.T.Slider.Nudge)
		k.PopAt = -1e9
		k.MinusP, k.PlusP = Util.press(), Util.press()
		k.MinusScale = if k.Minus ~= nil then Util.scaleOf(k.Minus, "Press") else nil
		k.PlusScale = if k.Plus ~= nil then Util.scaleOf(k.Plus, "Press") else nil
		for dir, button in { [-1] = k.Minus, [1] = k.Plus } do
			if button ~= nil then
				button.Selectable = false
				local big = hitButton("Reach", button, button.ZIndex + 1)
				big.Size = UDim2.fromScale(1.5, 1.5)
				table.insert(self._connections, big.InputBegan:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						self:_holdStart(dir)
					end
				end))
				table.insert(self._connections, big.InputEnded:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						self:_holdEnd(dir)
					end
				end))
			end
		end
		-- drag: a hit area over the track
		local drag = hitButton("TrackHit", gui, (k.Track.ZIndex or 1) + 3)
		drag.Size = UDim2.fromOffset(tb.w, tb.h + 14)
		drag.Position = UDim2.fromOffset(tb.x + tb.w / 2, tb.y + tb.h / 2)
		k.Drag = drag
		table.insert(self._connections, drag.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				self:_dragStart(input)
			end
		end))
		table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
			if k.Dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				self:_dragTo(input.Position)
			end
		end))
		table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if k.Dragging then
					self:_dragEnd()
				end
				if k.Hold ~= nil then
					self:_holdEnd(k.Hold.Dir)
				end
			end
		end))
		if k.Value ~= nil then
			for _, label in Util.textLabels(k.Value) do
				label.TextXAlignment = Enum.TextXAlignment.Center -- M8: the text stays centred in its box
			end
			if k.ValueBox ~= nil and (k.Value :: any):IsA("GuiObject") then
				local vb = Util.boxOf(k.ValueBox)
				local lb = Util.boxOf(k.Value)
				Util.place(k.Value, 0, lb.y, vb.w, lb.h)
			end
		end
	elseif kind == "Toggle" then
		k.Toggle = part(gui, "Toggle")
		k.Pill = if k.Toggle ~= nil then part(k.Toggle, "Pill") else nil
		k.KnobOff = if k.Toggle ~= nil then part(k.Toggle, "KnobOff") else nil
		k.KnobOn = if k.Toggle ~= nil then part(k.Toggle, "KnobOn") else nil
		k.OffBox = if k.KnobOff ~= nil then Util.boxOf(k.KnobOff) else nil
		k.OnBox = if k.KnobOn ~= nil then Util.boxOf(k.KnobOn) else nil
		k.On = Util.anim(0, M.T.Toggle)
		k.FlipAt = -1e9
		k.PillP = Util.press()
		k.PillScale = if k.Toggle ~= nil then Util.scaleOf(k.Toggle, "Press") else nil
		if k.Toggle ~= nil then
			k.Toggle.Selectable = false
			table.insert(self._connections, k.Toggle.Activated:Connect(function()
				ctx.OnFocus(self, "Control")
				self:_flip()
			end))
		end
	elseif kind == "Drop" then
		k.Dropdown = part(gui, "Dropdown")
		k.Box = if k.Dropdown ~= nil then part(k.Dropdown, "Box") else nil
		k.Shadow = if k.Dropdown ~= nil then part(k.Dropdown, "Shadow") else nil
		k.Value = if k.Dropdown ~= nil then part(k.Dropdown, "Value") else nil
		k.Arrow = if k.Dropdown ~= nil then part(k.Dropdown, "Arrow") else nil
		k.ArrowA = Util.anim(0, M.T.Dropdown.Arrow)
		k.PopAt = -1e9
		k.ValueScale = Util.scaleOf(k.Value or gui, "Pop")
		if k.Value ~= nil and k.Dropdown ~= nil then
			-- the value has the box's room (left of the arrow), whatever the sample word was
			local db = Util.boxOf(k.Dropdown)
			local lb = Util.boxOf(k.Value)
			local right = if k.Arrow ~= nil then Util.boxOf(k.Arrow).x - 6 else db.w - 8
			Util.place(k.Value, lb.x, lb.y, math.max(lb.w, right - lb.x), lb.h)
			for _, label in Util.textLabels(k.Value) do
				label.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
		if k.Dropdown ~= nil then
			k.Dropdown.Selectable = false
			table.insert(self._connections, k.Dropdown.Activated:Connect(function()
				ctx.OnFocus(self, "Control")
				ctx.OpenDrop(self)
			end))
		end
	elseif kind == "Key" then
		k.Keys = { part(gui, "Key1"), part(gui, "Key2") }
		k.Trash = part(gui, "Trash")
		k.Boxes = {}
		k.BaseSize = {}
		k.Scales = {}
		k.Shown = { "", "" }
		k.PopAt = { -1e9, -1e9 }
		k.ShakeAt = { -1e9, -1e9 }
		k.SinkAt = { -1e9, -1e9 }
		k.UnbindAt = -1e9
		for i, label in k.Keys do
			if label ~= nil then
				k.Boxes[i] = Util.boxOf(label)
				local labels = Util.textLabels(label)
				local first = labels[1]
				k.BaseSize[i] = if first ~= nil then first.TextSize else 30
				k.ShadowBase = k.ShadowBase or {}
				k.ShadowBase[i] = if labels[2] ~= nil then labels[2].TextTransparency else nil
				k.Scales[i] = Util.scaleOf(label, "Pop")
				local target: any = label
				if not label:IsA("GuiButton") then
					target = hitButton("Click", label, label.ZIndex + 1)
				end
				target.Selectable = false
				table.insert(self._connections, target.Activated:Connect(function()
					ctx.OnFocus(self, "Control")
					self:_listen(i)
				end))
			end
		end
		if k.Trash ~= nil then
			k.Trash.Selectable = false
			k.TrashP = Util.press()
			k.TrashScale = Util.scaleOf(k.Trash, "Press")
			local big = hitButton("Reach", k.Trash, k.Trash.ZIndex + 1)
			big.Size = UDim2.fromScale(1.6, 1.6)
			table.insert(self._connections, big.Activated:Connect(function()
				ctx.OnFocus(self, "Control")
				self:_unbind()
			end))
		end
	elseif kind == "Swatch" then
		k.Swatch = part(gui, "Swatch")
		k.Box = if k.Swatch ~= nil then (part(k.Swatch, "Box") or k.Swatch) else nil
		k.PopAt = -1e9
		k.SwScale = if k.Swatch ~= nil then Util.scaleOf(k.Swatch, "Pop") else nil
		if k.Swatch ~= nil then
			k.Swatch.Selectable = false
			table.insert(self._connections, k.Swatch.Activated:Connect(function()
				ctx.OnFocus(self, "Control")
				ctx.OpenPalette(self)
			end))
		end
	end
	self:Refresh(true)
end

-- the hover / focus outline: the template's Outline108 / Outline73 (by row height), laid 4.6 px around the row
function Rows.SetOutlineArt(self: any, art: GuiObject?)
	if art == nil then
		return
	end
	art.Name = "Outline"
	art.Visible = true
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	local w = if art.Size.X.Offset > 0 then art.Size.X.Offset else OUTLINE_W
	local h = if art.Size.Y.Offset > 0 then art.Size.Y.Offset else self.H + OUTLINE_EXTRA_H
	art.Position = UDim2.fromOffset(OUTLINE_DX + w / 2, OUTLINE_DY + h / 2)
	art.Size = UDim2.fromOffset(w, h)
	art.ZIndex = self.Hit.ZIndex + 6
	if art:IsA("ImageLabel") or art:IsA("ImageButton") then
		(art :: any).ImageTransparency = 1
	else
		art.BackgroundTransparency = 1
	end
	art.Parent = self.Gui
	self.Outline = art
end

----------------------------------------------------------------------------------------------------------- values
function Rows._value(self: any, field: string?): any
	local binding = self._ctx.Binding
	local key = field or self.Row.Field
	if binding == nil or key == nil then
		return nil
	end
	local v = binding:Value(key)
	if v == nil then
		local spec = (self._ctx.Fields or {})[key]
		v = if spec ~= nil then spec.Default else nil
	end
	return v
end

function Rows._set(self: any, value: any, field: string?): boolean
	local binding = self._ctx.Binding
	local key = field or self.Row.Field
	if binding == nil or key == nil then
		return false
	end
	local ok, done = pcall(binding.SetValue, binding, key, value)
	local changed = ok and done == true
	if changed then
		self._ctx.OnChanged(self)
	end
	return changed
end

local function colourOf(self: any): Color3
	local fields = self.Row.Fields or {}
	local r, g, b = self:_value(fields[1]), self:_value(fields[2]), self:_value(fields[3])
	return Color3.fromRGB(math.floor((tonumber(r) or 255) + 0.5), math.floor((tonumber(g) or 255) + 0.5), math.floor((tonumber(b) or 255) + 0.5))
end

-- re-reads the binding / the binds; `instant` = no motion (bind time, a device switch)
function Rows.Refresh(self: any, instant: boolean?)
	if self._destroyed then
		return
	end
	local k, ctx, row = self._k, self._ctx, self.Row
	local t = ctx.Now()
	if self.Kind == "Slider" then
		local v = self:_value()
		local f = TabsLayout.fraction(row, v, ctx.Fields)
		if instant then
			Util.animSet(k.Frac, f)
		elseif not k.Dragging and math.abs(k.Frac.To - f) > 1e-4 then
			Util.animTo(ctx.M, k.Frac, f, t, ctx.M.T.Slider.Nudge)
		end
		local text = TabsLayout.format(row, v)
		if k.Value ~= nil and Util.textOf(k.Value) ~= text then
			Util.setText(k.Value, text)
			if not instant then
				k.PopAt = t
			end
		end
	elseif self.Kind == "Toggle" then
		local on = if TabsLayout.isOn(row, self:_value()) then 1 else 0
		if instant then
			Util.animSet(k.On, on)
		elseif k.On.To ~= on then
			Util.animTo(ctx.M, k.On, on, t, ctx.M.T.Toggle)
			k.FlipAt = t
		end
	elseif self.Kind == "Drop" then
		local text = TabsLayout.format(row, self:_value())
		if k.Value ~= nil and Util.textOf(k.Value) ~= text then
			Util.setText(k.Value, text)
			if not instant then
				k.PopAt = t
			end
		end
	elseif self.Kind == "Key" then
		self:_showKeys(instant == true)
	elseif self.Kind == "Swatch" then
		local c = colourOf(self)
		if k.Box ~= nil then
			if k.Box:IsA("ImageLabel") or k.Box:IsA("ImageButton") then
				(k.Box :: any).ImageColor3 = c
			else
				k.Box.BackgroundColor3 = c
			end
		end
		if not instant and k.Colour ~= nil and k.Colour ~= c then
			k.PopAt = t
		end
		k.Colour = c
	end
	if not instant then
		ctx.Wake(t + 0.45)
	end
end

function Rows.IsDefault(self: any): boolean
	local row, ctx = self.Row, self._ctx
	local fields = ctx.Fields or {}
	if self.Kind == "Key" then
		local keys = ctx.Keys
		if keys == nil then
			return true
		end
		local ok, now = pcall(keys.Get, keys, row.Action)
		local okD, def = pcall(keys.Default, keys, row.Action)
		if not ok or not okD then
			return true
		end
		return table.concat(now or {}, "|") == table.concat(def or {}, "|")
	elseif self.Kind == "Swatch" then
		for _, name in row.Fields or {} do
			local spec = fields[name]
			if spec ~= nil and self:_value(name) ~= spec.Default then
				return false
			end
		end
		return true
	end
	local spec = fields[row.Field]
	if spec == nil then
		return true
	end
	local v = self:_value()
	if type(v) == "number" and type(spec.Default) == "number" then
		return math.abs(v - spec.Default) < 1e-6
	end
	return v == spec.Default
end

-- RESET TAB's second press: this row glides back to its default `delay` s from now (M15)
function Rows.ResetToDefault(self: any, delay: number)
	local ctx = self._ctx
	task.delay(delay, function()
		if self._destroyed then
			return
		end
		local row, fields = self.Row, ctx.Fields or {}
		local t = ctx.Now()
		if self.Kind == "Key" then
			local keys = ctx.Keys
			if keys ~= nil and not self:IsDefault() then
				pcall(keys.Reset, keys, row.Action)
				self._k.PopAt = { t, t }
				ctx.OnChanged(self)
			end
		elseif self.Kind == "Swatch" then
			for _, name in row.Fields or {} do
				local spec = fields[name]
				if spec ~= nil then
					self:_set(spec.Default, name)
				end
			end
			self:Refresh(false)
		else
			local spec = fields[row.Field]
			if spec ~= nil and not self:IsDefault() then
				if self.Kind == "Slider" then
					Util.animTo(ctx.M, self._k.Frac, TabsLayout.fraction(row, spec.Default, fields), t, ctx.M.T.Foot.Slider)
				end
				self:_set(spec.Default)
				self:Refresh(false)
			end
		end
		ctx.Wake(ctx.Now() + 0.5)
	end)
end

----------------------------------------------------------------------------------------------------------- slider
function Rows._nudge(self: any, dir: number): boolean
	local row, ctx = self.Row, self._ctx
	local v = self:_value()
	local nextV = TabsLayout.nudge(row, v, dir, ctx.Fields)
	if type(v) == "number" and math.abs(nextV - v) < 1e-9 then
		return false
	end
	if self:_set(nextV) then
		self:Refresh(false)
		ctx.Cue("Tick")
		return true
	end
	return false
end

function Rows._holdStart(self: any, dir: number)
	local k, ctx = self._k, self._ctx
	if k.Dragging then
		return
	end
	ctx.OnFocus(self, "Control")
	local t = ctx.Now()
	local p = if dir < 0 then k.MinusP else k.PlusP
	p.DownAt, p.UpAt = t, -1e9
	self:_nudge(dir)
	local token = {}
	k.Hold = { Dir = dir, Token = token }
	local S = ctx.M.T.Slider.Nudge
	task.delay(S.RepeatDelay or 0.4, function()
		while k.Hold ~= nil and k.Hold.Token == token and not self._destroyed do
			if not self:_nudge(dir) then
				break
			end
			task.wait(S.RepeatEvery or 0.08)
		end
	end)
	ctx.Wake(t + 0.4)
end

function Rows._holdEnd(self: any, dir: number)
	local k, ctx = self._k, self._ctx
	local p = if dir < 0 then k.MinusP else k.PlusP
	if p ~= nil and p.UpAt < p.DownAt then
		p.UpAt = ctx.Now()
	end
	k.Hold = nil
	ctx.Wake(ctx.Now() + 0.3)
end

function Rows._fracAt(self: any, position: Vector3 | Vector2): number
	local track = self._k.Track
	local x0, w = track.AbsolutePosition.X, track.AbsoluteSize.X
	if w <= 0 then
		return 0
	end
	return math.clamp((position.X - x0) / w, 0, 1)
end

function Rows._dragStart(self: any, input: InputObject)
	local k, ctx = self._k, self._ctx
	ctx.OnFocus(self, "Control")
	k.Dragging = true
	self:_dragTo(input.Position)
	ctx.Wake(ctx.Now() + 0.3)
end

function Rows._dragTo(self: any, position: Vector3 | Vector2)
	local k, ctx, row = self._k, self._ctx, self.Row
	local f = self:_fracAt(position)
	Util.animSet(k.Frac, f) -- the fill follows the pointer, no tween
	local v = TabsLayout.valueAt(row, f, ctx.Fields)
	if self:_set(v) and k.Value ~= nil then
		Util.setText(k.Value, TabsLayout.format(row, v))
	end
	ctx.Wake(ctx.Now() + 0.2)
end

function Rows._dragEnd(self: any)
	local k, ctx, row = self._k, self._ctx, self.Row
	k.Dragging = false
	local t = ctx.Now()
	Util.animTo(ctx.M, k.Frac, TabsLayout.fraction(row, self:_value(), ctx.Fields), t, ctx.M.T.Slider.Release)
	k.PopAt = t -- the release pops the value
	ctx.Wake(t + 0.3)
end

----------------------------------------------------------------------------------------------------------- toggle / drop
function Rows._flip(self: any)
	local k, ctx, row = self._k, self._ctx, self.Row
	local on = not TabsLayout.isOn(row, self:_value())
	Util.tap(ctx.M, k.PillP, ctx.Now())
	if self:_set(TabsLayout.toggled(row, on)) then
		self:Refresh(false)
		ctx.Cue("Toggle")
	end
end

-- a pick from the open list / ◀▶ on a closed one
function Rows.Choose(self: any, index: number)
	local options = self.Row.Options or {}
	local option = options[index]
	if option == nil then
		return
	end
	if self:_set(option.Value) then
		self:Refresh(false)
		self._ctx.Cue("Select")
	end
end

function Rows.ArrowOpen(self: any, open: boolean)
	local k, ctx = self._k, self._ctx
	if k.ArrowA ~= nil then
		Util.animTo(ctx.M, k.ArrowA, if open then (ctx.M.T.Dropdown.Arrow.To or 180) else 0, ctx.Now())
		ctx.Wake(ctx.Now() + 0.3)
	end
end

----------------------------------------------------------------------------------------------------------- keys
local function keyNames(self: any): { string }
	local keys = self._ctx.Keys
	if keys == nil then
		return {}
	end
	local ok, list = pcall(keys.Get, keys, self.Row.Action)
	return if ok and type(list) == "table" then list else {}
end

local function display(self: any, name: string?): string
	if name == nil or name == "" then
		return ""
	end
	local keys = self._ctx.Keys
	if keys ~= nil then
		local ok, text = pcall(keys.DisplayName, keys, name)
		if ok and type(text) == "string" then
			return text
		end
	end
	return string.upper(name)
end

-- writes one slot's words, fitted (one key <= 110 px, two keys <= 62 px each)
function Rows._keyText(self: any, i: number, text: string, two: boolean)
	local k = self._k
	local label = k.Keys[i]
	if label == nil then
		return
	end
	local box = k.Boxes[i]
	local max = if two then KEY_MAX_TWO else (if i == 1 then KEY_MAX_ONE else 80)
	local labels = Util.textLabels(label)
	local scaled = labels[1] ~= nil and labels[1].TextScaled
	if scaled then
		local w = math.min(max, math.max(box.w, keyWidth(text, k.BaseSize[i])))
		Util.placeText(label, box.x + box.w / 2 - w / 2, box.y, w, box.h)
	else
		local size = k.BaseSize[i]
		local w = keyWidth(text, size)
		if text == PRESS_A_KEY then
			size = 17
		elseif w > max and w > 0 then
			size = math.max(10, math.floor(size * max / w))
		end
		for _, l in labels do
			l.TextSize = size
		end
	end
	Util.setText(label, text)
	k.Shown[i] = text
end

function Rows._showKeys(self: any, instant: boolean)
	local k, ctx = self._k, self._ctx
	if k.Listening ~= nil then
		return
	end
	if ctx.Device() == "Gamepad" then
		self:_keyText(1, TabsLayout.padText(self.Row.Action), false)
		self:_keyText(2, "", false)
		if k.Trash ~= nil then
			k.Trash.Visible = false
		end
		return
	end
	if k.Trash ~= nil then
		k.Trash.Visible = true
	end
	local names = keyNames(self)
	local two = names[2] ~= nil
	local first = if names[1] ~= nil then display(self, names[1]) else "—"
	local second = if names[2] ~= nil then display(self, names[2]) else ""
	local t = ctx.Now()
	for i, text in { first, second } do
		if k.Shown[i] ~= text then
			if not instant and text ~= "" and text ~= "—" then
				k.PopAt[i] = t
			end
			self:_keyText(i, text, two)
		end
	end
	if not instant then
		ctx.Wake(t + 0.4)
	end
end

function Rows.Listening(self: any): boolean
	return self._k.Listening ~= nil
end

function Rows.StopListening(self: any, quiet: boolean?)
	local k = self._k
	local l = k.Listening
	if l == nil then
		return
	end
	k.Listening = nil
	if l.Cancel ~= nil then
		pcall(l.Cancel)
	end
	if not quiet then
		k.PopAt[l.Slot] = self._ctx.Now() -- Esc / B: the old key comes back with a small pop
		k.CancelPop = true
	end
	k.Shown = { "?", "?" }
	self:_showKeys(true)
	self._ctx.Wake(self._ctx.Now() + 0.3)
end

function Rows._capture(self: any)
	local k, ctx = self._k, self._ctx
	local l = k.Listening
	local keys = ctx.Keys
	if l == nil or keys == nil then
		return
	end
	local token = {}
	l.Token = token
	local ok, cancel = pcall(keys.Capture, keys, function(name: string?)
		if k.Listening == nil or k.Listening.Token ~= token or self._destroyed then
			return
		end
		self:_captured(name)
	end)
	if ok then
		l.Cancel = cancel
	else
		self:StopListening(false)
	end
end

function Rows._deny(self: any, slot: number)
	local k, ctx = self._k, self._ctx
	k.ShakeAt[slot] = ctx.Now()
	ctx.Cue("Error")
	ctx.Wake(ctx.Now() + 0.4)
end

function Rows._listen(self: any, slot: number)
	local k, ctx = self._k, self._ctx
	local keys = ctx.Keys
	local t = ctx.Now()
	if ctx.Device() == "Gamepad" then
		self:_deny(1) -- pad binds are fixed (★ D16)
		return
	end
	local enabled = keys ~= nil and type(keys.Capture) == "function"
	if enabled and type(keys.IsEnabled) == "function" then
		local ok, on = pcall(keys.IsEnabled, keys)
		enabled = ok and on == true
	end
	if not enabled then
		self:_deny(slot)
		return
	end
	if k.Listening ~= nil then
		return
	end
	ctx.StopOthers(self)
	k.Listening = { Slot = slot, At = t }
	k.SinkAt[slot] = t -- M10: the key sinks 4 px, then rises
	task.delay(ctx.M.T.Rebind.Sink.Time, function()
		if k.Listening ~= nil and k.Listening.Slot == slot then
			self:_keyText(slot, PRESS_A_KEY, false)
		end
	end)
	ctx.Cue("Select")
	self:_capture()
	ctx.Wake(t + (ctx.M.T.Rebind.Timeout or 5) + 0.3)
end

function Rows._captured(self: any, name: string?)
	local k, ctx = self._k, self._ctx
	local keys = ctx.Keys
	local l = k.Listening
	if l == nil or keys == nil then
		return
	end
	if name == nil then
		self:StopListening(false) -- Escape, the Roblox menu or the 5 s timeout
		return
	end
	local reserved = false
	local okR, isR = pcall(keys.IsReserved, keys, name)
	reserved = okR and isR == true
	if name == "Backspace" then
		-- the panel's "clear the spare" (KeyBindsController's rule)
		k.Listening = nil
		pcall(keys.Clear, keys, self.Row.Action, 2)
		k.Shown = { "?", "?" }
		self:_showKeys(false)
		ctx.OnChanged(self)
		return
	end
	if reserved then
		self:_deny(l.Slot) -- a fixed key shakes and keeps listening
		self:_capture()
		return
	end
	local ok, result = pcall(keys.Set, keys, self.Row.Action, l.Slot, name)
	if not ok or type(result) ~= "table" or result.Error ~= nil then
		local readOnly = ok and type(result) == "table" and result.Error == "ReadOnly"
		self:_deny(l.Slot)
		if readOnly then
			self:StopListening(true)
		else
			self:_capture()
		end
		return
	end
	local slot = l.Slot
	k.Listening = nil
	k.Shown = { "?", "?" }
	self:_showKeys(true)
	k.PopAt[slot] = ctx.Now() -- the new key pops 1.15
	ctx.Cue("Toggle")
	ctx.OnChanged(self)
	local moved = result.Moved
	if type(moved) == "table" and moved.Action ~= nil and moved.Action ~= self.Row.Action then
		ctx.MovedAway(moved.Action, moved.Slot or 1)
	end
	ctx.Wake(ctx.Now() + 0.5)
end

-- the D8 clash rule's other side: this row lost the key in `slot`: it shakes, then shows what it has now
function Rows.MovedAway(self: any, slot: number)
	local k, ctx = self._k, self._ctx
	local t = ctx.Now()
	k.ShakeAt[slot] = t
	task.delay(ctx.M.T.Rebind.Shake.Time, function()
		if self._destroyed then
			return
		end
		k.Shown = { "?", "?" }
		self:_showKeys(true)
		k.PopAt[1] = ctx.Now()
		ctx.Wake(ctx.Now() + 0.4)
	end)
	ctx.Wake(t + 0.8)
end

-- the trash (★ D24): both keys go (KeyBinds.Clear slot 1 once the systems allow it; until then only the spare)
function Rows._unbind(self: any)
	local k, ctx = self._k, self._ctx
	local keys = ctx.Keys
	if keys == nil or ctx.Device() == "Gamepad" then
		return
	end
	if k.Listening ~= nil then
		self:StopListening(true)
	end
	Util.tap(ctx.M, k.TrashP, ctx.Now())
	k.UnbindAt = ctx.Now()
	task.delay(ctx.M.T.Rebind.Unbind.Time, function()
		if self._destroyed then
			return
		end
		pcall(keys.Clear, keys, self.Row.Action, 2)
		pcall(keys.Clear, keys, self.Row.Action, 1)
		k.Shown = { "?", "?" }
		self:_showKeys(true)
		k.DashAt = ctx.Now()
		ctx.OnChanged(self)
		ctx.Wake(ctx.Now() + 0.4)
	end)
	ctx.Cue("Tick")
	ctx.Wake(ctx.Now() + 0.5)
end

----------------------------------------------------------------------------------------------------------- shared input
-- A (pad) / a tap on the row's own control
function Rows.Activate(self: any): boolean
	local ctx = self._ctx
	if self.Kind == "Toggle" then
		self:_flip()
		return true
	elseif self.Kind == "Drop" then
		ctx.OpenDrop(self)
		return true
	elseif self.Kind == "Swatch" then
		ctx.OpenPalette(self)
		return true
	elseif self.Kind == "Key" then
		self:_listen(1)
		return true
	end
	return false
end

-- ◀▶ (pad D-pad, arrow keys)
function Rows.Adjust(self: any, dir: number): boolean
	local ctx, row = self._ctx, self.Row
	if self.Kind == "Slider" then
		local p = if dir < 0 then self._k.MinusP else self._k.PlusP
		Util.tap(ctx.M, p, ctx.Now())
		return self:_nudge(dir)
	elseif self.Kind == "Toggle" then
		local want = dir > 0
		if TabsLayout.isOn(row, self:_value()) ~= want then
			self:_flip()
		end
		return true
	elseif self.Kind == "Drop" then
		local options = row.Options or {}
		local index = TabsLayout.optionIndex(row, self:_value()) or 1
		local nextIndex = ((index - 1 + (if dir < 0 then -1 else 1)) % #options) + 1
		self:Choose(nextIndex)
		return true
	end
	return false
end

function Rows.SetOutline(self: any, on: boolean, focus: boolean?)
	local ctx = self._ctx
	Util.animTo(ctx.M, self.OutlineA, if on then 1 else 0, ctx.Now(), if focus then ctx.M.T.Focus else ctx.M.T.Hover)
	ctx.Wake(ctx.Now() + 0.25)
end

-- a phone hides the captions (the info panel says it) and centres one-line titles; a pad shows the fixed buttons
function Rows.SetDevice(self: any, device: string, phone: boolean)
	local gui = self.Gui
	local caption = gui:FindFirstChild("Caption")
	local title = gui:FindFirstChild("Title")
	local k = self._k
	if title ~= nil and k.TitleBox == nil then
		k.TitleBox = Util.boxOf(title)
	end
	if caption ~= nil then
		caption.Visible = not phone
		if title ~= nil and k.TitleBox ~= nil then
			local b = k.TitleBox
			local y = if phone and self.Kind ~= "Slider" then (self.H - b.h) / 2 else b.y
			Util.place(title, b.x, y, b.w, b.h)
		end
	end
	self.Hit.Selectable = not (self.Kind == "Key" and device == "Gamepad")
	if self.Kind == "Key" then
		self._k.Shown = { "?", "?" }
		self:_showKeys(true)
	end
end

----------------------------------------------------------------------------------------------------------- render
function Rows.Render(self: any, t: number): boolean
	local k, ctx, g = self._k, self._ctx, self.Group
	local M = ctx.M
	local busy = false
	-- the outline
	local o = Util.animGet(M, self.OutlineA, t)
	if self.Outline ~= nil then
		Util.writeBase(g, self.Outline, if self.Outline:IsA("ImageLabel") or self.Outline:IsA("ImageButton") then "ImageTransparency" else "BackgroundTransparency", 1 - o)
	end
	busy = busy or Util.animBusy(self.OutlineA, t)
	if self.Kind == "Slider" then
		local f = Util.animGet(M, k.Frac, t)
		busy = busy or Util.animBusy(k.Frac, t) or k.Dragging == true or k.Hold ~= nil
		if k.Fill ~= nil then
			local tb = k.TrackBox
			local w = math.max(0, f * tb.w)
			k.Fill.Position = UDim2.fromOffset(tb.x, k.FillY + k.FillH / 2)
			k.Fill.Size = UDim2.fromOffset(w, k.FillH)
			k.Fill.Visible = w > 0.5
			-- the fill's light end follows the value when the art carries a UIGradient (white art)
			local grad = if k.Art ~= nil then k.Art:FindFirstChildOfClass("UIGradient") else k.Fill:FindFirstChildOfClass("UIGradient")
			if grad ~= nil and w > 1 then
				local span = if k.Art ~= nil then (k.ArtW or tb.w) else w
				local visible = w - (if k.Art ~= nil then (k.ArtX or 0) else 0)
				local stop = math.clamp(visible / span, 0.02, 1)
				local start = math.clamp((visible - 21) / span, 0, stop - 0.001)
				grad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, M.C.FillFrom),
					ColorSequenceKeypoint.new(start, M.C.FillFrom),
					ColorSequenceKeypoint.new(stop, M.C.FillTo),
					ColorSequenceKeypoint.new(1, M.C.FillTo),
				})
			end
		end
		k.ValueScale.Scale = Util.pop(M, k.PopAt, M.T.Slider.ValuePop, t)
		busy = busy or t - k.PopAt < M.T.Slider.ValuePop.Time
		if k.MinusScale ~= nil then
			k.MinusScale.Scale = Util.pressScale(M, k.MinusP, t)
			busy = busy or Util.pressBusy(M, k.MinusP, t)
		end
		if k.PlusScale ~= nil then
			k.PlusScale.Scale = Util.pressScale(M, k.PlusP, t)
			busy = busy or Util.pressBusy(M, k.PlusP, t)
		end
	elseif self.Kind == "Toggle" then
		local p = Util.animGet(M, k.On, t)
		busy = busy or Util.animBusy(k.On, t)
		local q = (t - k.FlipAt) / M.T.Toggle.Time
		local squash = 1 + ((M.T.Toggle.Squash or 1.24) - 1) * M.bump(q)
		local a, b = k.OffBox, k.OnBox
		if a ~= nil and b ~= nil then
			local cx = (a.x + a.w / 2) + ((b.x + b.w / 2) - (a.x + a.w / 2)) * p
			local cy = (a.y + a.h / 2) + ((b.y + b.h / 2) - (a.y + a.h / 2)) * p
			local w = (a.w + (b.w - a.w) * p) * squash
			local h = a.h + (b.h - a.h) * p
			local mix = math.clamp((p - 0.35) / 0.3, 0, 1) -- pink <-> green cross at the middle
			for _, pair in { { k.KnobOff, 1 - mix }, { k.KnobOn, mix } } do
				local knob = pair[1]
				if knob ~= nil then
					knob.Position = UDim2.fromOffset(cx, cy)
					knob.Size = UDim2.fromOffset(w, h)
					knob.AnchorPoint = Vector2.new(0.5, 0.5)
					Util.writeBase(g, knob, if knob:IsA("ImageLabel") then "ImageTransparency" else "BackgroundTransparency", 1 - pair[2])
				end
			end
		end
		if k.PillScale ~= nil then
			k.PillScale.Scale = Util.pressScale(M, k.PillP, t)
			busy = busy or Util.pressBusy(M, k.PillP, t)
		end
	elseif self.Kind == "Drop" then
		k.ValueScale.Scale = Util.pop(M, k.PopAt, M.T.Dropdown.Pop, t)
		busy = busy or t - k.PopAt < M.T.Dropdown.Pop.Time
		if k.Arrow ~= nil then
			k.Arrow.Rotation = Util.animGet(M, k.ArrowA, t)
			busy = busy or Util.animBusy(k.ArrowA, t)
		end
	elseif self.Kind == "Key" then
		local R = M.T.Rebind
		for i, label in k.Keys do
			if label ~= nil then
				local box = k.Boxes[i]
				local dx, dy = 0, 0
				local sq = (t - k.ShakeAt[i]) / R.Shake.Time
				if sq > 0 and sq < 1 then
					dx = math.sin(sq * math.pi * 2 * (R.Shake.Swings or 3)) * (R.Shake.Amplitude or 7) * (1 - sq)
					busy = true
				end
				local age = t - k.SinkAt[i]
				if age >= 0 and age < R.Sink.Time then
					dy = (R.Sink.To or 4) * M.ease(R.Sink, age / R.Sink.Time)
					busy = true
				elseif age >= R.Sink.Time and age < R.Sink.Time + R.Rise.Time then
					dy = (R.Sink.To or 4) * (1 - M.ease(R.Rise, (age - R.Sink.Time) / R.Rise.Time))
					busy = true
				end
				local cur = Util.boxOf(label)
				label.Position = UDim2.fromOffset(box.x + box.w / 2 + dx + (label.AnchorPoint.X - 0.5) * cur.w, box.y + box.h / 2 + dy + (label.AnchorPoint.Y - 0.5) * cur.h)
				local scale = Util.pop(M, k.PopAt[i], if k.CancelPop then R.Cancel else R.Pop, t)
				if t - k.UnbindAt < R.Unbind.Time then
					scale = 1 - M.ease(R.Unbind, (t - k.UnbindAt) / R.Unbind.Time)
					busy = true
				end
				k.Scales[i].Scale = scale
				busy = busy or t - k.PopAt[i] < R.Pop.Time
				-- "PRESS A KEY" pulses (the only loop: while listening)
				local alpha = 0
				if k.Listening ~= nil and k.Listening.Slot == i then
					alpha = 0.28 - 0.28 * math.cos(2 * math.pi * (R.PulseHz or 1.4) * (t - k.Listening.At))
					busy = true
				elseif k.DashAt ~= nil and i == 1 and t - k.DashAt < R.Dash.Time then
					alpha = 1 - M.ease(R.Dash, (t - k.DashAt) / R.Dash.Time)
					busy = true
				end
				local labels = Util.textLabels(label)
				if labels[1] ~= nil then
					Util.writeBase(g, labels[1], "TextTransparency", alpha)
				end
				if labels[2] ~= nil then
					-- the drop shadow keeps its own strength (the template's), fading with the text
					local base = if k.ShadowBase ~= nil and k.ShadowBase[i] ~= nil then k.ShadowBase[i] else 0.65
					Util.writeBase(g, labels[2], "TextTransparency", 1 - (1 - base) * (1 - alpha))
				end
			end
		end
		if k.TrashScale ~= nil then
			k.TrashScale.Scale = Util.pressScale(M, k.TrashP, t)
			busy = busy or Util.pressBusy(M, k.TrashP, t)
		end
		if not busy then
			k.CancelPop = false
		end
	elseif self.Kind == "Swatch" then
		if k.SwScale ~= nil then
			k.SwScale.Scale = Util.pop(M, k.PopAt, M.T.Dropdown.Pop, t)
			busy = busy or t - k.PopAt < M.T.Dropdown.Pop.Time
		end
	end
	return busy
end

function Rows.Destroy(self: any)
	self._destroyed = true
	self:StopListening(true)
	self._k.Hold = nil
	for _, c in self._connections do
		c:Disconnect()
	end
	table.clear(self._connections)
	Util.release(self.Group)
	self.Gui:Destroy()
end

return Rows
