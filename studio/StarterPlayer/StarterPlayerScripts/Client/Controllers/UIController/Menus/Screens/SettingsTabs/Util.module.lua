--!strict
--[[
	SettingsTabs.Util — the small shared helpers of the NewInkShot Settings screen (Menus.Screens.SettingsTabs):
	  Util.motion(menus)       Menus.Model.SettingsTabsMotion, or Util.Fallback (the same numbers: PLAN §5) until it exists
	  anim / animGet / animTo  a value easing to a target on the screen's own clock (a pure function of time)
	  press / pressScale       M5 press: 0.94 in 0.07 s Quad Out while held, back with Back Out after the release
	  group / apply / release / writeBase   the tracking transparency fader (UiScreens' Transitions own transparency during a
	                           screen fade: snapshot the live values when a fade starts, write base + (1 - base) * hidden,
	                           adopt a value someone else wrote mid-fade, write the bases back at alpha 1)
	  setText / textOf / setTextColor / textLabels   the importer's texts: a TextLabel, or a Frame of Shadow + Text
	  place / boxOf / normalize   Offset design px boxes (AnchorPoint aware); normalize turns a Scale layout into Offset
	  need / find / tryRequire / frame   lookups and plain parts
	Nothing here runs by itself. Owner: the build's binder helper (2026-11-18).
]]

local TweenService = game:GetService("TweenService")

local Util = {}

----------------------------------------------------------------------------------------------------------- motion
local function s(time: number, style: string, dir: string, extra: { [string]: any }?): any
	local spec: { [string]: any } = { Time = time, Style = style, Dir = dir }
	if extra ~= nil then
		for k, v in extra do
			spec[k] = v
		end
	end
	return spec
end

local function ease(spec: any, alpha: number): number
	if alpha <= 0 then
		return 0
	elseif alpha >= 1 then
		return 1
	end
	return TweenService:GetValue(alpha, (Enum.EasingStyle :: any)[spec.Style], (Enum.EasingDirection :: any)[spec.Dir])
end

-- the plan's numbers (PLAN §5 = SettingsTabsMotion's), used only while that module is missing
Util.Fallback = {
	T = {
		Open = {
			Squares = s(0.15, "Quad", "Out"), Status = s(0.22, "Cubic", "Out", { Delay = 0.04 }),
			TabFade = s(0.16, "Quad", "Out", { Delay = 0.05, Stagger = 0.05 }), TabSlide = s(0.24, "Cubic", "Out", { Delay = 0.05, Stagger = 0.05, From = -26 }),
			PanelFade = s(0.22, "Cubic", "Out", { Delay = 0.08 }), PanelScale = s(0.28, "Cubic", "Out", { Delay = 0.08, From = 0.97 }),
			InfoFade = s(0.18, "Quad", "Out", { Delay = 0.16 }), InfoSlide = s(0.24, "Cubic", "Out", { Delay = 0.16, From = -10 }),
			RowFade = s(0.17, "Quad", "Out", { Delay = 0.21, Stagger = 0.04 }), RowSlide = s(0.24, "Cubic", "Out", { Delay = 0.21, Stagger = 0.04, From = -16 }),
			CloseFade = s(0.18, "Quad", "Out", { Delay = 0.43 }), ClosePop = s(0.26, "Back", "Out", { Delay = 0.43, From = 0.9 }),
			FootFade = s(0.16, "Quad", "Out", { Delay = 0.47 }), FootPop = s(0.26, "Back", "Out", { Delay = 0.47, From = 0.9 }),
			Focus = s(0.15, "Cubic", "Out", { Delay = 0.21 }),
		},
		Tab = {
			Swap = s(0.23, "Cubic", "Out"), Pop = s(0.30, "Sine", "InOut", { Peak = 1.05 }), OldRows = s(0.09, "Quad", "In", { To = -12 }),
			NewRowFade = s(0.16, "Quad", "Out", { Delay = 0.09, Stagger = 0.035 }), NewRowSlide = s(0.23, "Cubic", "Out", { Delay = 0.09, Stagger = 0.035, From = 16 }),
			InfoOut = s(0.09, "Quad", "In", { To = -8 }), InfoFade = s(0.17, "Quad", "Out", { Delay = 0.09 }),
			InfoSlide = s(0.23, "Cubic", "Out", { Delay = 0.09, From = 10 }), Preview = s(0.17, "Quad", "Out", { Delay = 0.07 }),
		},
		Hover = s(0.12, "Quad", "Out", { Peak = 1.05 }),
		Focus = s(0.15, "Cubic", "Out"),
		Press = { Down = s(0.07, "Quad", "Out", { To = 0.94 }), Up = s(0.17, "Back", "Out") },
		Toggle = s(0.24, "Cubic", "Out", { Squash = 1.24 }),
		Slider = {
			Nudge = s(0.16, "Cubic", "Out", { RepeatDelay = 0.4, RepeatEvery = 0.08 }),
			ValuePop = s(0.16, "Sine", "InOut", { Peak = 1.12 }),
			Release = s(0.10, "Quad", "Out"),
		},
		Dropdown = {
			Open = s(0.23, "Cubic", "Out", { From = 0.92 }), Option = s(0.16, "Quad", "Out", { Stagger = 0.035 }),
			Arrow = s(0.23, "Cubic", "Out", { To = 180 }), Fold = s(0.11, "Cubic", "In", { Delay = 0.09, To = 0.96 }),
			Pop = s(0.28, "Sine", "InOut", { Peak = 1.08 }), OptionH = 40, Gap = 6, Highlight = 0.88,
		},
		Rebind = {
			Sink = s(0.07, "Quad", "Out", { To = 4 }), Rise = s(0.14, "Quad", "Out"), PulseHz = 1.4, Timeout = 5,
			Pop = s(0.26, "Sine", "InOut", { Peak = 1.15 }), Shake = s(0.30, "Linear", "In", { Amplitude = 7, Swings = 3 }),
			Unbind = s(0.12, "Quad", "In"), Dash = s(0.17, "Quad", "Out"), Cancel = s(0.20, "Sine", "InOut", { Peak = 1.08 }),
		},
		Scroll = s(0.42, "Cubic", "Out", { Step = 90, Margin = 18 }),
		Close = { RowFold = s(0.11, "Cubic", "In", { Stagger = 0.022, To = -12 }), Window = s(0.17, "Cubic", "In", { Delay = 0.12, To = 0.985 }),
			Lobby = s(0.15, "Quad", "Out") },
		Palette = { Open = s(0.28, "Back", "Out", { From = 0.9 }), Fade = s(0.12, "Quad", "Out"), Fold = s(0.11, "Cubic", "In", { Delay = 0.08 }), Chip = 28 },
		Foot = { In = s(0.28, "Back", "Out", { From = 0 }), Fade = s(0.12, "Quad", "Out"), Arm = s(0.14, "Quad", "Out"), Disarm = 3, Stagger = 0.04,
			Slider = s(0.38, "Cubic", "Out"), Out = s(0.11, "Cubic", "In") },
		Blur = s(0.15, "Quad", "Out", { Size = 12 }),
	},
	InkFx = false,
	Blur = true,
	HideSystems = true,
	C = {
		TabOn = Color3.fromHex("ffffff"), TabOff = Color3.fromHex("0a0514"), TabOffAlpha = 0.42, TabLabelOn = Color3.fromHex("040a51"),
		TabLabelOff = Color3.fromHex("ffffff"), TabLabelShadow = Color3.fromHex("1c0a17"), Face = Color3.fromHex("353545"),
		Rim = Color3.fromHex("4a495e"), Title = Color3.fromHex("ffffff"), Caption = Color3.fromHex("9c9ba6"), Outline = Color3.fromHex("ffffff"),
		Button = Color3.fromHex("fefefd"), Glyph = Color3.fromHex("020414"), Track = Color3.fromHex("22202c"), FillFrom = Color3.fromHex("02c3fe"),
		FillTo = Color3.fromHex("a6f2ff"), ValueText = Color3.fromHex("060707"), Pill = Color3.fromHex("00051a"), KnobOff = Color3.fromHex("f5017c"),
		KnobOnFrom = Color3.fromHex("04f3ae"), KnobOnTo = Color3.fromHex("0aec5d"), DropText = Color3.fromHex("040519"), Panel = Color3.fromHex("00051b"),
		PanelAlpha = 0.45, Divider = Color3.fromHex("ffffff"), Thumb = Color3.fromHex("adacb3"), InfoTitle = Color3.fromHex("ffffff"),
		Underline = Color3.fromHex("ffffff"), Description = Color3.fromHex("b9b6bd"), Sure = Color3.fromHex("f5017c"),
		CloseRim = Color3.fromHex("f21b52"), CloseFace = Color3.fromHex("c21143"), PalettePanel = Color3.fromHex("00051a"),
	},
	Swatches = {
		Color3.fromHex("ffffff"), Color3.fromHex("49f365"), Color3.fromHex("02c3fe"), Color3.fromHex("ffd21f"),
		Color3.fromHex("f5017c"), Color3.fromHex("ff8a1f"), Color3.fromHex("b07cff"), Color3.fromHex("000000"),
	},
	ease = ease,
	at = function(spec: any, elapsed: number, index: number?): number
		local start = (spec.Delay or 0) + (spec.Stagger or 0) * ((index or 1) - 1)
		return ease(spec, (elapsed - start) / spec.Time)
	end,
	bump = function(q: number): number
		if q <= 0 or q >= 1 then
			return 0
		end
		return math.sin(math.pi * q)
	end,
}

-- Menus.Model.SettingsTabsMotion when it loads (the lead's module), else the fallback; switching is this one line
function Util.motion(menus: Instance?): any
	local model = if menus ~= nil then menus:FindFirstChild("Model") else nil
	local module = if model ~= nil then model:FindFirstChild("SettingsTabsMotion") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, m = pcall(function(): any
			return (require :: any)(module)
		end)
		if ok and type(m) == "table" and type(m.T) == "table" and type(m.ease) == "function" then
			return m
		end
	end
	return Util.Fallback
end

----------------------------------------------------------------------------------------------------------- eased values
-- an eased value: { From, To, At, Spec }; get(t) is a pure function of the clock
function Util.anim(value: number, spec: any): any
	return { From = value, To = value, At = -1e9, Spec = spec }
end
function Util.animGet(M: any, a: any, t: number): number
	local u = (t - a.At) / math.max(a.Spec.Time, 1e-3)
	if u >= 1 then
		return a.To
	end
	if u <= 0 then
		return a.From
	end
	return a.From + (a.To - a.From) * M.ease(a.Spec, u)
end
function Util.animTo(M: any, a: any, value: number, t: number, spec: any?)
	if a.To == value and spec == nil then
		return
	end
	a.From = Util.animGet(M, a, t)
	a.To = value
	a.At = t
	if spec ~= nil then
		a.Spec = spec
	end
end
function Util.animSet(a: any, value: number)
	a.From, a.To, a.At = value, value, -1e9
end
function Util.animBusy(a: any, t: number): boolean
	return t < a.At + a.Spec.Time
end

-- M5 press: { DownAt, UpAt }; the scale it draws at t
function Util.press(): any
	return { DownAt = -1e9, UpAt = -1e9 }
end
function Util.pressScale(M: any, p: any, t: number): number
	local down, up = M.T.Press.Down, M.T.Press.Up
	if p.DownAt < -1e8 then
		return 1
	end
	local function amount(at: number): number
		return M.ease(down, (at - p.DownAt) / down.Time)
	end
	local low = down.To or 0.94
	if p.UpAt < p.DownAt or t < p.UpAt then
		return 1 + (low - 1) * amount(t)
	end
	local from = 1 + (low - 1) * amount(p.UpAt)
	local u = (t - p.UpAt) / up.Time
	if u >= 1 then
		return 1
	end
	return from + (1 - from) * M.ease(up, u)
end
function Util.pressBusy(M: any, p: any, t: number): boolean
	return p.DownAt > -1e8 and (p.UpAt < p.DownAt or t < p.UpAt + M.T.Press.Up.Time)
end
-- a tap: down now, up after the down time
function Util.tap(M: any, p: any, t: number)
	p.DownAt = t
	p.UpAt = t + M.T.Press.Down.Time
end

-- a pop: 1 + (Peak - 1) * bump over the spec's time
function Util.pop(M: any, at: number, spec: any, t: number): number
	local q = (t - at) / spec.Time
	if q <= 0 or q >= 1 then
		return 1
	end
	return 1 + ((spec.Peak or 1.05) - 1) * M.bump(q)
end

----------------------------------------------------------------------------------------------------------- fader
function Util.group(name: string, roots: { Instance? }): any
	local list = {}
	for _, root in roots do
		if root ~= nil then
			table.insert(list, root)
		end
	end
	return { Name = name, Roots = list, Props = {}, Active = false, Alpha = 1 }
end

local function snapshot(g: any)
	local props = {}
	local function add(object: Instance, name: string, value: number)
		table.insert(props, { Object = object, Name = name, Base = value, Last = value })
	end
	local function record(object: Instance)
		if object:IsA("GuiObject") then
			add(object, "BackgroundTransparency", object.BackgroundTransparency)
			if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
				add(object, "TextTransparency", (object :: any).TextTransparency)
				add(object, "TextStrokeTransparency", (object :: any).TextStrokeTransparency)
			elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
				add(object, "ImageTransparency", (object :: any).ImageTransparency)
			end
		elseif object:IsA("UIStroke") then
			add(object, "Transparency", object.Transparency)
		end
	end
	for _, root in g.Roots do
		if root.Parent ~= nil or root:IsA("GuiObject") then
			record(root)
			for _, d in root:GetDescendants() do
				record(d)
			end
		end
	end
	g.Props = props
	g.Active = true
end

local function setAlpha(g: any, alpha: number)
	if not g.Active then
		snapshot(g)
	end
	local hidden = 1 - math.clamp(alpha, 0, 1)
	for _, p in g.Props do
		local object = p.Object :: any
		local current = object[p.Name]
		if math.abs(current - p.Last) > 1e-4 then
			p.Base = current -- written by its owner mid-fade: fade that instead
		end
		local value = p.Base + (1 - p.Base) * hidden
		object[p.Name] = value
		p.Last = value
	end
	g.Alpha = alpha
end

function Util.release(g: any)
	if not g.Active then
		return
	end
	for _, p in g.Props do
		local object = p.Object :: any
		local current = object[p.Name]
		if math.abs(current - p.Last) > 1e-4 then
			p.Base = current
		end
		object[p.Name] = p.Base
	end
	g.Props = {}
	g.Active = false
	g.Alpha = 1
end

function Util.apply(g: any, alpha: number)
	if alpha >= 0.9995 then
		Util.release(g)
	else
		setAlpha(g, alpha)
	end
end

-- the screen's own state change of a faded part: the new value becomes its base (never missed by the fader)
function Util.writeBase(g: any, object: Instance, name: string, value: number)
	if g.Active then
		for _, p in g.Props do
			if p.Object == object and p.Name == name then
				p.Base = value
				local faded = value + (1 - value) * (1 - math.clamp(g.Alpha, 0, 1))
				;(object :: any)[name] = faded
				p.Last = faded
				return
			end
		end
	end
	;(object :: any)[name] = value
end

-- the base (authored / state) value of a faded part
function Util.baseOf(g: any, object: Instance, name: string): number
	if g.Active then
		for _, p in g.Props do
			if p.Object == object and p.Name == name then
				return p.Base
			end
		end
	end
	return (object :: any)[name]
end

----------------------------------------------------------------------------------------------------------- texts
function Util.textLabels(holder: Instance?): { any }
	if holder == nil then
		return {}
	end
	if holder:IsA("TextLabel") or holder:IsA("TextButton") then
		return { holder }
	end
	local list = {}
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			table.insert(list, label)
		end
	end
	return list
end
function Util.setText(holder: Instance?, text: string)
	for _, label in Util.textLabels(holder) do
		if label.Text ~= text then
			label.Text = text
		end
	end
end
function Util.textOf(holder: Instance?): string?
	local labels = Util.textLabels(holder)
	return if labels[1] ~= nil then labels[1].Text else nil
end
-- the front text's colour (a Shadow keeps its own)
function Util.setTextColor(holder: Instance?, color: Color3)
	if holder == nil then
		return
	end
	if holder:IsA("TextLabel") or holder:IsA("TextButton") then
		(holder :: any).TextColor3 = color
		return
	end
	local front = holder:FindFirstChild("Text")
	if front ~= nil and (front:IsA("TextLabel") or front:IsA("TextButton")) then
		front.TextColor3 = color
	end
end

----------------------------------------------------------------------------------------------------------- parts
function Util.need(parent: Instance, path: string): Instance
	local current = parent
	for part in string.gmatch(path, "[^%.]+") do
		local child = current:FindFirstChild(part)
		if child == nil then
			error(string.format("%s.%s is missing", current:GetFullName(), part), 0)
		end
		current = child
	end
	return current
end

function Util.find(parent: Instance?, name: string): Instance?
	if parent == nil then
		return nil
	end
	return parent:FindFirstChild(name) or parent:FindFirstChild(name, true)
end

function Util.tryRequire(module: Instance?): any
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require :: any)(module)
	end)
	if not ok then
		warn("[SettingsTabs] " .. module:GetFullName() .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end

function Util.findModule(root: Instance?, name: string): ModuleScript?
	if root == nil then
		return nil
	end
	local found = root:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("ModuleScript") then found else nil
end

function Util.frame(name: string, parent: Instance?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	if parent ~= nil then
		f.Parent = parent
	end
	return f
end

-- a UIScale child by name (FindFirstChild: a property may shadow it)
function Util.scaleOf(object: Instance, name: string): UIScale
	local found = object:FindFirstChild(name)
	if found ~= nil and found:IsA("UIScale") then
		return found
	end
	local made = Instance.new("UIScale")
	made.Name = name
	made.Parent = object
	return made
end

----------------------------------------------------------------------------------------------------------- geometry (design px)
-- { x, y, w, h } of an Offset-laid part, top-left relative to its parent's top-left
function Util.boxOf(object: GuiObject): any
	local p, s, a = object.Position, object.Size, object.AnchorPoint
	return { x = p.X.Offset - a.X * s.X.Offset, y = p.Y.Offset - a.Y * s.Y.Offset, w = s.X.Offset, h = s.Y.Offset }
end
function Util.place(object: GuiObject, x: number, y: number, w: number, h: number)
	local a = object.AnchorPoint
	object.Position = UDim2.fromOffset(x + a.X * w, y + a.Y * h)
	object.Size = UDim2.fromOffset(w, h)
end

-- places a text part at (x, y, w, h): a TextLabel, or a holder Frame / button whose Shadow / Text children keep their
-- offsets from its edges (the importer's drop-shadow texts)
function Util.placeText(holder: GuiObject, x: number, y: number, w: number, h: number)
	local old = Util.boxOf(holder)
	Util.place(holder, x, y, w, h)
	if holder:IsA("TextLabel") or holder:IsA("TextButton") then
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and label:IsA("GuiObject") then
			local lb = Util.boxOf(label)
			Util.place(label, lb.x, lb.y, w + (lb.w - old.w), h + (lb.h - old.h))
		end
	end
end

-- Turns every GuiObject under `root` (a parent `w` x `h` design px) from any Scale / Offset mix into pure Offset design px,
-- keeping each box exactly (the importer lays out in Scale; this screen moves things in design px under one UIScale).
-- Base* / FitLine attributes go too: UiScale.Attach must not resize anything under the Fit UIScale.
function Util.normalize(root: Instance, w: number, h: number)
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") then
			local p, s, a = child.Position, child.Size, child.AnchorPoint
			local cw = s.X.Scale * w + s.X.Offset
			local ch = s.Y.Scale * h + s.Y.Offset
			local cx = p.X.Scale * w + p.X.Offset
			local cy = p.Y.Scale * h + p.Y.Offset
			child.Size = UDim2.fromOffset(cw, ch)
			child.Position = UDim2.fromOffset(cx, cy)
			for _, attr in { "BaseSize", "FitLine", "BaseThickness", "BaseOffset", "BaseBlur", "BaseSpread" } do
				if child:GetAttribute(attr) ~= nil then
					child:SetAttribute(attr, nil)
				end
			end
			for _, sub in child:GetChildren() do
				if not sub:IsA("GuiObject") then
					for _, attr in { "BaseThickness", "BaseOffset", "BaseBlur", "BaseSpread" } do
						if sub:GetAttribute(attr) ~= nil then
							sub:SetAttribute(attr, nil)
						end
					end
				end
			end
			local _ = a
			Util.normalize(child, cw, ch)
		end
	end
end

return Util
