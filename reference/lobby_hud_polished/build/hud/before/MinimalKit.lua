--!strict
--[[
	MinimalKit — builds and animates the "InkShot Minimal (temp)" lobby frames (Lobby Minimal plan 2026-10-29,
	reference/lobby_minimal/PLAN.md; build contract reference/lobby_minimal/build/BUILD_CONTRACT.md; record
	reference/lobby_minimal/build/lead/CHANGES.md). Tokens live in Shared.Config.MinimalStyle (one switch:
	MinimalStyle attribute LobbyStyle = "Minimal" | "Current").

	SCALING (one rule for PC, console, tablet and phone)
	  gui.Minimal (full screen, anchor 0.5) > Scrim (2 x 2, behind) + Canvas (Offset = the design size, UIScale "Fit").
	  Desktop design 1920 x 1080, Fit = min(W / 1920, H / 1080). Phone (screen < 500 pt tall): design 1097 x 507,
	  Fit = min(W / 1097, H / 507), so body text is ~14 pt and a primary button ~43 pt. Inside the canvas every
	  GuiObject is anchored 0.5, 0.5 and placed in Scale of its parent with Kit.place(obj, x, y, w, h) (x, y = the
	  top-left corner in the parent's design px; each container keeps DesignW / DesignH attributes). Texts, radii and
	  strokes are design px; the Fit UIScale scales them (no UiScale BaseThickness needed).

	BUILD (template builders in Edit, and runtime clones)
	  Kit.make(class, props?, parent?) -> Instance          GuiObjects: anchor 0.5, no border, transparent unless filled
	  Kit.design(container, w, h)   Kit.place(obj, x, y, w, h) -> obj   Kit.size(obj) -> (w, h) design px
	  Kit.corner(obj, r)   Kit.stroke(obj, colour?, transparency?, thickness?, contextual?) -> UIStroke
	  Kit.text(parent, { Name, Text, Role = "Body", Color = "T1", X, Y, W, H, AlignX = "Left", AlignY = "Center",
	           Wrap = false, Caps = false, Weight? }) -> TextLabel
	  Kit.icon(parent, { Name, Icon, X, Y, Size = 24, Color = "T1" }) -> ImageLabel     (Kit.Icons[Icon] asset ids)
	  Kit.image(parent, { Name, Image, X, Y, W, H, Fit = "Fit" }) -> ImageLabel
	  Kit.panel(parent, { Name, X, Y, W, H, Radius = 16, Fill = "S1", Line = true }) -> Frame
	  Kit.card(parent, { Name, X, Y, W, H, Rarity? }) -> Frame  (children Edge [3 px rarity line], Ring [K6 accent ring])
	  Kit.button(parent, { Name, Kind = "Primary" | "Secondary" | "Ghost" | "Quiet" | "Disabled", Text, Icon?, IconRight?,
	           X, Y, W, H, Small? }) -> TextButton  (children Row > Icon / Label / IconRight, Ring, Pose UIScale)
	  Kit.chip(parent, { Name, Text, Dot?, Color?, X, Y, W?, H = 26 }) -> Frame
	  Kit.keycap(parent, { Name, Key, Pad?, X, Y }) -> Frame
	  Kit.screen(gui, { Name = "Minimal" }) -> { Root, Scrim, Canvas }         the scaled board in a ScreenGui
	  Kit.shell(canvas, { Title, Tabs?, Hints?, Mode = "Desktop" }) -> Shell   Back, Title, Tabs, Currency, Divider,
	           Content (design container), Foot (key hints). Kit.layoutShell(shell, mode) re-places it.
	  Kit.comingSoon(parent, { Name, Icon, Title, Line, Rows = { { Icon, Text } }, X, Y, W, Extra = 100 }) -> Frame
	           (children Badge > Icon, Label, Headline, Line, Rows > Row_i; attribute ContentBottom = y under the rows)
	  NOTE: place a container BEFORE building its children (Kit.place reads the parent's DesignW / DesignH).
	  Kit.toast(parent, { Bottom = 112 }) -> Frame      Kit.popover(parent, { Name, X, Y, W, H }) -> Frame (+ Dim)
	  Kit.spinner(parent, { Name, X, Y, Size = 22 }) -> ImageLabel

	RUN (binders; every motion is a function of the binder's own clock: Step(dt), deterministic for specs)
	  Kit.fit(root, canvas, onMode?) -> Fitter { Mode, Scale, Refresh(), Destroy() }   (also on AbsoluteSize changes)
	  Kit.motion() -> Motion { Step(dt), val(x) -> Val, after(seconds, fn), each(fn(t)), T }
	      Val: :to(target, seconds, ease?, delay?) (delay 0 replaces queued tweens, > 0 queues), :set(x),
	           :play(fn(p) -> offset, seconds), .V (now), :rest() (where it will settle)
	  Kit.ease.<name>(x)   linear outQuad inQuad outCubic inCubic inOutCubic outBack
	  Kit.fader(root) -> Fader { Apply(alpha), Restore(), Refresh(), Capture(inst) }   group alpha, no CanvasGroup
	      (bases are captured once; Refresh only adds new instances; Capture(inst) re-bases one you changed)
	  Kit.reveal(m, obj, { Rise = 16 }) -> Reveal { Show(delay?), Hide(delay?), Set(on), Rebase(), Shown }  K1 / K2
	      (it owns obj.Visible: an object with attribute LayoutHidden = true stays hidden; Rebase() after a re-layout)
	  Kit.open(m, shell, groups, blur?) / Kit.close(m, shell, groups, blur?) -> seconds until done   K1 / K2
	  Kit.fxButton(m, button) -> { Hover(on), Press(), Focus(on), Deny(label?), SetKind(kind), Rebase(), Kind }  K4-K6, K9
	  Kit.fxCard(m, card) -> { Hover(on), Select(on), Press() }                                       K4 / K6
	  Kit.fxTabs(m, tabs, onChange?) -> { Set(i), Index }                                              K3
	  Kit.fxToast(m, toast) -> { Show(text, kind?, icon?, hold?) }                                     K7
	  Kit.fxCount(m, label, from?, format?) -> { To(n), Set(n), Value }                                K8
	  Kit.denier(m, obj, label?) -> { Deny(), Rebase() }   (fxButton has its own :Deny(label?))            K9
	  Kit.fxPopover(m, pop) -> { Open(), Close(), IsOpen() }                                           K10
	  Kit.fxSpinner(m, spinner)                                                                         the one loop
	  Kit.blur(m) -> { Open(), Close(), Destroy() }   Lighting "MinimalBlur" (client, while a frame shows)
	  Kit.wire(button, onActivate, options?) -> UiFx handle   sounds, touch, gamepad (UiFx.Button with the kit's look)
	  Kit.inputKind() -> "Keyboard" | "Gamepad" | "Touch"     Kit.onInputKind(fn) -> RBXScriptConnection
	  Kit.setHints(shell, { { Keys = { "Q", "E" }, Pad = { "LB", "RB" }, Label = "Tabs" } }, kind?)
	  Kit.setText(label, text)  Kit.fmt(n) -> "133,711"  Kit.mark(inst) (runtime attribute "MinimalRuntime")
	Owner: Lobby Minimal lead (2026-10-29).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Style = require(ReplicatedStorage.Shared.Config.MinimalStyle)

local Kit = {}
Kit.Style = Style
Kit.RuntimeAttribute = "MinimalRuntime"

-- Uploaded white line icons (2 px strokes on a 24 grid, rendered 96 x 96 by build/lead/icons/render_icons.mjs, 2026-10-29).
Kit.Icons = {
	back = "rbxassetid://93810093528957", close = "rbxassetid://131724491086952", lock = "rbxassetid://81081400794770",
	check = "rbxassetid://78701079839671", search = "rbxassetid://101806458636172", info = "rbxassetid://139642393163149",
	star = "rbxassetid://78968912155763", crate = "rbxassetid://136718244585020", bolt = "rbxassetid://93081464162174",
	clock = "rbxassetid://122593528579696", users = "rbxassetid://112085242998894", user = "rbxassetid://99766270202122",
	play = "rbxassetid://107012953782436", eye = "rbxassetid://108806275782987", cart = "rbxassetid://112048855188142",
	ticket = "rbxassetid://95212202398951", gamepad = "rbxassetid://76642322469061", swords = "rbxassetid://83905023138302",
	flag = "rbxassetid://139286480451756", target = "rbxassetid://135181233888482", trophy = "rbxassetid://89778726682794",
	sparkle = "rbxassetid://125517473761319", plus = "rbxassetid://100563611294485", arrow = "rbxassetid://106080501068185",
	refresh = "rbxassetid://119314759730510", gift = "rbxassetid://133257341536683", gun = "rbxassetid://108564446060401",
	spinner = "rbxassetid://76340997437669", chevron = "rbxassetid://95389303186007", dot = "rbxassetid://122652653047749",
}
Kit.Coin = "rbxassetid://71380295552106" -- coin picture (uploaded 2026-10-29)
Kit.Gem = "rbxassetid://133025753349175" -- gem picture (uploaded 2026-10-29)

local C = Style.Color

local function colour(c: any): Color3
	if typeof(c) == "Color3" then
		return c
	end
	return (C :: any)[c or "T1"] or C.T1
end

local function lerpColor(a: Color3, b: Color3, p: number): Color3
	return a:Lerp(b, math.clamp(p, 0, 1))
end
Kit.lerpColor = lerpColor
Kit.colour = colour

function Kit.fmt(n: number): string
	local s = tostring(math.floor((n or 0) + 0.5))
	local neg = string.sub(s, 1, 1) == "-"
	if neg then
		s = string.sub(s, 2)
	end
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (if neg then "-" else "") .. out
end

function Kit.mark(inst: Instance): Instance
	inst:SetAttribute(Kit.RuntimeAttribute, true)
	return inst
end

function Kit.setText(label: Instance, text: string)
	local l = label :: any
	if l.Text ~= text then
		l.Text = text
	end
end

-- ================================================================== BUILD

function Kit.make(class: string, props: { [string]: any }?, parent: Instance?): Instance
	local inst = Instance.new(class)
	local p = props or {}
	if inst:IsA("GuiObject") then
		local g = inst :: GuiObject
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.BorderSizePixel = 0
		g.BackgroundTransparency = if p.BackgroundColor3 ~= nil then 0 else 1
		g.BackgroundColor3 = C.S1
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		local t = inst :: any
		t.FontFace = Style.font("Medium")
		t.TextColor3 = C.T1
		t.TextSize = 18
		t.Text = ""
		t.RichText = false
	end
	if inst:IsA("TextButton") or inst:IsA("ImageButton") then
		(inst :: any).AutoButtonColor = false
	end
	for k, v in p do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Kit.design(container: Instance, w: number, h: number): Instance
	container:SetAttribute("DesignW", w)
	container:SetAttribute("DesignH", h)
	return container
end

function Kit.size(obj: Instance): (number, number)
	return (obj:GetAttribute("DesignW") :: number?) or 0, (obj:GetAttribute("DesignH") :: number?) or 0
end

-- x, y = top-left in the parent's design px; the object gets Scale units and its own DesignW / DesignH
function Kit.place(obj: Instance, x: number, y: number, w: number, h: number): Instance
	local parent = obj.Parent
	local pw, ph = 1920, 1080
	if parent then
		local a, b = Kit.size(parent)
		if a > 0 and b > 0 then
			pw, ph = a, b
		end
	end
	local g = obj :: GuiObject
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	g.Size = UDim2.fromScale(w / pw, h / ph)
	Kit.design(obj, w, h)
	obj:SetAttribute("DesignX", x)
	obj:SetAttribute("DesignY", y)
	return obj
end

function Kit.corner(obj: Instance, r: number): UICorner
	local c = obj:FindFirstChildOfClass("UICorner") or Kit.make("UICorner", {}, obj)
	local corner = c :: UICorner
	corner.CornerRadius = UDim.new(0, if r >= 999 then 999 else r)
	return corner
end

function Kit.stroke(obj: Instance, col: any?, transparency: number?, thickness: number?, contextual: boolean?): UIStroke
	local s = Kit.make("UIStroke", {
		Color = colour(col or "Line"),
		Transparency = transparency or Style.LineTransparency,
		Thickness = thickness or 1,
		ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
	}, obj) :: UIStroke
	return s
end

local ALIGN_X = { Left = Enum.TextXAlignment.Left, Center = Enum.TextXAlignment.Center, Right = Enum.TextXAlignment.Right }
local ALIGN_Y = { Top = Enum.TextYAlignment.Top, Center = Enum.TextYAlignment.Center, Bottom = Enum.TextYAlignment.Bottom }

function Kit.text(parent: Instance, o: { [string]: any }): TextLabel
	local role = (Style.Type :: any)[o.Role or "Body"] or Style.Type.Body
	local text = o.Text or ""
	if o.Caps then
		text = string.upper(text)
	end
	local label = Kit.make("TextLabel", {
		Name = o.Name or "Text",
		Text = text,
		FontFace = Style.font(o.Weight or role.Weight),
		TextSize = o.Size or role.Size,
		TextColor3 = colour(o.Color or (if o.Role == "Small" or o.Role == "Label" then "T2" else "T1")),
		TextXAlignment = ALIGN_X[o.AlignX or "Left"],
		TextYAlignment = ALIGN_Y[o.AlignY or "Center"],
		TextWrapped = o.Wrap == true,
		TextTruncate = if o.Wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
		LineHeight = o.LineHeight or 1.15,
	}, parent) :: TextLabel
	Kit.place(label, o.X or 0, o.Y or 0, o.W or 200, o.H or math.ceil((o.Size or role.Size) * 1.4))
	return label
end

function Kit.icon(parent: Instance, o: { [string]: any }): ImageLabel
	local size = o.Size or 24
	local img = Kit.make("ImageLabel", {
		Name = o.Name or "Icon",
		Image = (Kit.Icons :: any)[o.Icon or ""] or "",
		ImageColor3 = colour(o.Color or "T1"),
		ScaleType = Enum.ScaleType.Fit,
	}, parent) :: ImageLabel
	img:SetAttribute("Icon", o.Icon or "")
	Kit.place(img, o.X or 0, o.Y or 0, size, size)
	return img
end

function Kit.image(parent: Instance, o: { [string]: any }): ImageLabel
	local img = Kit.make("ImageLabel", {
		Name = o.Name or "Picture",
		Image = o.Image or "",
		ScaleType = if o.Fit == "Crop" then Enum.ScaleType.Crop else Enum.ScaleType.Fit,
	}, parent) :: ImageLabel
	Kit.place(img, o.X or 0, o.Y or 0, o.W or 64, o.H or 64)
	return img
end

function Kit.panel(parent: Instance, o: { [string]: any }): Frame
	local f = Kit.make("Frame", { Name = o.Name or "Panel", BackgroundColor3 = colour(o.Fill or "S1") }, parent) :: Frame
	Kit.place(f, o.X or 0, o.Y or 0, o.W or 100, o.H or 100)
	Kit.corner(f, o.Radius or Style.Radius.Panel)
	if o.Line ~= false then
		Kit.stroke(f, "Line", o.LineTransparency or Style.LineTransparency, 1)
	end
	return f
end

-- the K6 ring: an accent outline 2 px outside the object (hidden until selected / focused)
local function ring(obj: Instance, radius: number): Frame
	local w, h = Kit.size(obj)
	local r = Kit.make("Frame", { Name = "Ring", ZIndex = ((obj :: any).ZIndex or 1) + 2 }, obj) :: Frame
	Kit.place(r, -5, -5, w + 10, h + 10)
	Kit.corner(r, radius + 4)
	local s = Kit.stroke(r, "Accent", 0, 2)
	s.Name = "RingStroke"
	r.Visible = false
	return r
end
Kit.ring = ring

function Kit.card(parent: Instance, o: { [string]: any }): Frame
	local f = Kit.make("Frame", { Name = o.Name or "Card", BackgroundColor3 = C.S1 }, parent) :: Frame
	Kit.place(f, o.X or 0, o.Y or 0, o.W or 200, o.H or 120)
	Kit.corner(f, Style.Radius.Card)
	Kit.stroke(f, "Line", Style.LineTransparency, 1)
	local w = o.W or 200
	local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = Style.rarity(o.Rarity), ZIndex = f.ZIndex + 1 }, f) :: Frame
	Kit.place(edge, Style.Radius.Card - 2, 0, w - (Style.Radius.Card - 2) * 2, 3)
	Kit.corner(edge, 2)
	edge.Visible = o.Rarity ~= nil
	ring(f, Style.Radius.Card)
	Kit.make("UIScale", { Name = "Pose" }, f)
	return f
end

local BUTTON_LOOK = {
	Primary = { Fill = "Accent", Text = "OnAccent", H = 56, Size = 20, Pad = 28 },
	Secondary = { Fill = "S2", Text = "T1", H = 48, Size = 18, Pad = 20 },
	Ghost = { Fill = nil, Text = "T2", H = 48, Size = 18, Pad = 12 },
	Quiet = { Fill = "S1", Text = "T1", H = 44, Size = 18, Pad = 16 }, -- the shell's Back (with a 1 px line)
	Disabled = { Fill = "S1", Text = "T3", H = 48, Size = 18, Pad = 20 },
}
Kit.ButtonLook = BUTTON_LOOK

local function paintButton(btn: TextButton, kind: string)
	local look = (BUTTON_LOOK :: any)[kind] or BUTTON_LOOK.Secondary
	btn:SetAttribute("Kind", kind)
	btn.BackgroundColor3 = if look.Fill then colour(look.Fill) else C.S1
	btn.BackgroundTransparency = if look.Fill then 0 else 1
	local row = btn:FindFirstChild("Row")
	if row then
		for _, d in row:GetChildren() do
			if d:IsA("TextLabel") then
				d.TextColor3 = colour(look.Text)
			elseif d:IsA("ImageLabel") and d:GetAttribute("Icon") ~= nil then
				d.ImageColor3 = colour(look.Text)
			end
		end
	end
end
Kit.paintButton = paintButton

function Kit.button(parent: Instance, o: { [string]: any }): TextButton
	local kind = o.Kind or "Secondary"
	local look = (BUTTON_LOOK :: any)[kind] or BUTTON_LOOK.Secondary
	local h = o.H or (if o.Small then 40 else look.H)
	local w = o.W or 160
	local btn = Kit.make("TextButton", { Name = o.Name or "Button", Text = "", Selectable = true }, parent) :: TextButton
	Kit.place(btn, o.X or 0, o.Y or 0, w, h)
	Kit.corner(btn, if o.Small then 8 else Style.Radius.Button)
	local row = Kit.make("Frame", { Name = "Row" }, btn) :: Frame
	Kit.place(row, 0, 0, w, h)
	Kit.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, row)
	local size = o.Size or (if o.Small then 16 else look.Size)
	if o.Icon then
		local ic = Kit.icon(row, { Name = "Icon", Icon = o.Icon, Size = if o.Small then 18 else 22, Color = look.Text })
		ic.LayoutOrder = 1
	end
	if o.Coin then
		local coin = Kit.image(row, { Name = "Coin", Image = Kit.Coin, W = 22, H = 22 })
		coin.LayoutOrder = 2
	end
	local label = Kit.make("TextLabel", {
		Name = "Label",
		Text = o.Text or "",
		FontFace = Style.font("Bold"),
		TextSize = size,
		TextColor3 = colour(look.Text),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 3,
	}, row) :: TextLabel
	label.Visible = (o.Text or "") ~= ""
	if o.IconRight then
		local ic = Kit.icon(row, { Name = "IconRight", Icon = o.IconRight, Size = if o.Small then 18 else 22, Color = look.Text })
		ic.LayoutOrder = 4
	end
	ring(btn, Style.Radius.Button)
	Kit.make("UIScale", { Name = "Pose" }, btn)
	paintButton(btn, kind)
	return btn
end

function Kit.chip(parent: Instance, o: { [string]: any }): Frame
	local h = o.H or 26
	local text = string.upper(o.Text or "")
	local w = o.W or math.max(48, #text * 8.6 + (if o.Dot then 34 else 22))
	local chip = Kit.make("Frame", { Name = o.Name or "Chip", BackgroundColor3 = colour(o.Fill or "S2") }, parent) :: Frame
	Kit.place(chip, o.X or 0, o.Y or 0, w, h)
	Kit.corner(chip, 999)
	local x = 10
	if o.Dot then
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = colour(o.Dot) }, chip) :: Frame
		Kit.place(dot, 10, (h - 8) / 2, 8, 8)
		Kit.corner(dot, 999)
		x = 24
	end
	Kit.text(chip, { Name = "Label", Text = text, Role = "Label", Color = o.Color or "T2", X = x, Y = 0, W = w - x - 8, H = h })
	return chip
end

function Kit.keycap(parent: Instance, o: { [string]: any }): Frame
	local key = o.Key or "?"
	local pad = o.Pad == true and #key <= 2 and key ~= "LB" and key ~= "RB" and key ~= "LT" and key ~= "RT"
	local w = if pad then 28 else math.max(30, #key * 8.4 + 16)
	local cap = Kit.make("Frame", { Name = o.Name or ("Key_" .. key), BackgroundColor3 = C.S2 }, parent) :: Frame
	Kit.place(cap, o.X or 0, o.Y or 0, w, 28)
	Kit.corner(cap, if pad then 999 else Style.Radius.Key)
	Kit.stroke(cap, "Line", Style.Line2Transparency, 1)
	Kit.text(cap, { Name = "Key", Text = key, Role = "Label", Color = "T1", AlignX = "Center", X = 0, Y = 0, W = w, H = 28 })
	return cap
end

-- the scaled board inside a ScreenGui: Root (full screen) > Scrim (2 x 2, not Active) + Canvas (Fit UIScale)
function Kit.screen(gui: Instance, o: { [string]: any }?): { Root: Frame, Scrim: Frame, Canvas: Frame }
	local opts = o or {}
	local root = Kit.make("Frame", {
		Name = opts.Name or "Minimal",
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, gui) :: Frame
	root:SetAttribute("Design", "Minimal")
	local scrim = Kit.make("Frame", {
		Name = "Scrim",
		BackgroundColor3 = C.Scrim,
		BackgroundTransparency = Style.ScrimTransparency,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(2, 2),
		Active = false,
	}, root) :: Frame
	local canvas = Kit.make("Frame", {
		Name = "Canvas",
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1920, 1080),
		ZIndex = 2,
	}, root) :: Frame
	Kit.design(canvas, 1920, 1080)
	Kit.make("UIScale", { Name = "Fit", Scale = 1 }, canvas)
	return { Root = root, Scrim = scrim, Canvas = canvas }
end

-- ------------------------------------------------------------------ shell

export type Shell = {
	Root: Frame,
	Top: Frame,
	Back: TextButton,
	Title: TextLabel,
	Tabs: Frame?,
	Currency: Frame,
	Coins: TextLabel,
	Gems: TextLabel,
	Divider: Frame,
	Content: Frame,
	Foot: Frame,
	Mode: string,
}

local function tabsWidth(labels: { string }): { number }
	local out = {}
	for i, l in labels do
		out[i] = math.floor(#l * 9.6 + 32 + 0.5)
	end
	return out
end

function Kit.shell(canvas: Instance, o: { [string]: any }): Shell
	local root = Kit.make("Frame", { Name = "Shell" }, canvas) :: Frame
	Kit.place(root, 0, 0, 1920, 1080)
	local top = Kit.make("Frame", { Name = "Top" }, root) :: Frame
	Kit.place(top, 64, 0, 1792, 112)
	local back = Kit.button(top, { Name = "Back", Kind = "Quiet", Text = "Back", Icon = "back", X = 0, Y = 34, W = 96, H = 44, Size = 18 })
	Kit.stroke(back, "Line", Style.LineTransparency, 1)
	local title = Kit.text(top, { Name = "Title", Text = o.Title or "", Role = "Title", X = 124, Y = 26, W = 420, H = 60 })
	local tabs: Frame? = nil
	if o.Tabs and #o.Tabs > 0 then
		local widths = tabsWidth(o.Tabs)
		local total = 0
		for _, w in widths do
			total += w + 8
		end
		local tf = Kit.make("Frame", { Name = "Tabs" }, top) :: Frame
		Kit.place(tf, 0, 32, total, 48)
		local x = 0
		for i, label in o.Tabs do
			local tb = Kit.make("TextButton", { Name = "Tab_" .. i, Text = "", Selectable = true }, tf) :: TextButton
			Kit.place(tb, x, 0, widths[i], 48)
			tb:SetAttribute("TabIndex", i)
			Kit.text(tb, { Name = "Label", Text = label, Role = "Body", Weight = "Bold", Color = if i == 1 then "T1" else "T2",
				AlignX = "Center", X = 0, Y = 0, W = widths[i], H = 44 })
			ring(tb, 8)
			x += widths[i] + 8
		end
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Accent }, tf) :: Frame
		Kit.place(bar, 16, 45, widths[1] - 32, 3)
		Kit.corner(bar, 2)
		tabs = tf
	end
	local cur = Kit.make("Frame", { Name = "Currency" }, top) :: Frame
	Kit.place(cur, 1792 - 300, 34, 300, 44)
	local function pill(name: string, x: number, w: number, image: string, amount: string): TextLabel
		local p = Kit.make("Frame", { Name = name, BackgroundColor3 = C.S1 }, cur) :: Frame
		Kit.place(p, x, 0, w, 44)
		Kit.corner(p, 999)
		Kit.stroke(p, "Line", Style.LineTransparency, 1)
		Kit.image(p, { Name = "Picture", Image = image, X = 10, Y = 9, W = 26, H = 26 })
		return Kit.text(p, { Name = "Amount", Text = amount, Role = "Number", X = 44, Y = 0, W = w - 56, H = 44 })
	end
	local coins = pill("Coins", 0, 180, Kit.Coin, "0")
	local gems = pill("Gems", 192, 108, Kit.Gem, "0")
	local divider = Kit.make("Frame", { Name = "Divider", BackgroundColor3 = C.Line, BackgroundTransparency = Style.LineTransparency }, root) :: Frame
	Kit.place(divider, 64, 112, 1792, 1)
	local content = Kit.make("Frame", { Name = "Content" }, root) :: Frame
	Kit.place(content, 64, 136, 1792, 832)
	local foot = Kit.make("Frame", { Name = "Foot" }, root) :: Frame
	Kit.place(foot, 64, 1000, 1792, 48)
	local shell: Shell = {
		Root = root, Top = top, Back = back, Title = title, Tabs = tabs, Currency = cur, Coins = coins, Gems = gems,
		Divider = divider, Content = content, Foot = foot, Mode = "Desktop",
	}
	if o.Hints then
		Kit.setHints(shell, o.Hints, "Keyboard")
	end
	Kit.layoutShell(shell, o.Mode or "Desktop")
	return shell
end

-- re-place the shell for a mode ("Desktop" 1920 x 1080 | "Phone" 1097 x 507); Content keeps its children, whose
-- layout is the screen's own job (its Layout function reads shell.Content's DesignW / DesignH)
function Kit.layoutShell(shell: Shell, mode: string)
	local d = (Style.Design :: any)[mode] or Style.Design.Desktop
	local s = (Style.Shell :: any)[mode] or Style.Shell.Desktop
	local W, H = d.X, d.Y
	shell.Mode = mode
	Kit.place(shell.Root, 0, 0, W, H)
	local phone = mode == "Phone"
	Kit.place(shell.Top, s.Side, 0, W - s.Side * 2, s.TopH)
	local topW = W - s.Side * 2
	local barY = (s.TopH - 44) / 2
	local backW, backH = if phone then 112 else 96, if phone then 56 else 44 -- phones: a >= 34 pt tap target
	Kit.place(shell.Back, 0, (s.TopH - backH) / 2, backW, backH)
	local backRow = shell.Back:FindFirstChild("Row")
	if backRow then
		Kit.place(backRow, 0, 0, backW, backH)
	end
	local ring0 = shell.Back:FindFirstChild("Ring")
	if ring0 then
		Kit.place(ring0, -5, -5, backW + 10, backH + 10)
	end
	shell.Title.TextSize = if phone then 28 else 40
	local titleX = backW + 28
	local titleW = math.max(140, math.floor(#shell.Title.Text * (if phone then 15 else 21) + 8))
	Kit.place(shell.Title, titleX, (s.TopH - (if phone then 40 else 60)) / 2, titleW, if phone then 40 else 60)
	local tabs = shell.Tabs
	if tabs then
		local tw, th = Kit.size(tabs)
		Kit.place(tabs, titleX + titleW + (if phone then 16 else 24), (s.TopH - th) / 2, tw, th)
	end
	Kit.place(shell.Currency, topW - 300, barY, 300, 44)
	Kit.place(shell.Divider, s.Side, s.TopH, W - s.Side * 2, 1)
	Kit.place(shell.Content, s.Side, s.ContentY, W - s.Side * 2, if phone then H - s.ContentY - 12 else s.ContentH)
	-- LayoutHidden: hidden by the layout (Kit.reveal never shows it); phones have no key hints
	shell.Foot.Visible = not phone
	shell.Foot:SetAttribute("LayoutHidden", phone)
	if not phone then
		Kit.place(shell.Foot, s.Side, s.FootY, W - s.Side * 2, s.FootH)
	end
end

-- key hints, right-aligned in the footer: list of { Keys = { "Q", "E" }, Pad = { "LB", "RB" }, Label = "Tabs" }
function Kit.setHints(shell: Shell, list: { { [string]: any } }, kind: string?)
	local foot = shell.Foot
	for _, c in foot:GetChildren() do
		if c:GetAttribute("Hint") then
			c:Destroy()
		end
	end
	shell.Foot:SetAttribute("HintKind", kind or "Keyboard")
	if kind == "Touch" then
		return
	end
	local fw = Kit.size(foot)
	local pad = kind == "Gamepad"
	-- lay out right to left
	local x = fw
	for i = #list, 1, -1 do
		local h = list[i]
		local keys = (if pad then h.Pad else h.Keys) or h.Keys or {}
		local labelW = math.floor(#(h.Label or "") * 8.2 + 4)
		x -= labelW
		local lab = Kit.text(foot, { Name = "HintLabel_" .. i, Text = h.Label or "", Role = "Small", Color = "T2", X = x, Y = 10, W = labelW, H = 28 })
		lab:SetAttribute("Hint", true)
		x -= 8
		for k = #keys, 1, -1 do
			local key = keys[k]
			local isPad = pad and #key <= 2 and key ~= "LB" and key ~= "RB" and key ~= "LT" and key ~= "RT"
			local w = if isPad then 28 else math.max(30, #key * 8.4 + 16)
			x -= w
			local cap = Kit.keycap(foot, { Name = "HintKey_" .. i .. "_" .. k, Key = key, Pad = pad, X = x, Y = 10 })
			cap:SetAttribute("Hint", true)
			x -= 6
		end
		x -= 24
	end
end

function Kit.comingSoon(parent: Instance, o: { [string]: any }): Frame
	local w = o.W or 720
	local rows = o.Rows or {}
	local lineH = if #(o.Line or "") > 70 then 52 else 26
	-- heights first: a container must have its design size before its children are placed
	local total = 96 + 28 + 18 + 10 + 52 + 12 + lineH + (if #rows > 0 then 32 + #rows * 68 - 12 else 0)
	local extra = o.Extra or 100 -- room under the rows for the screen's own action / tip
	local f = Kit.make("Frame", { Name = o.Name or "Soon" }, parent) :: Frame
	Kit.place(f, o.X or 0, o.Y or 0, w, total + extra)
	local y = 0
	local badge = Kit.panel(f, { Name = "Badge", X = (w - 96) / 2, Y = y, W = 96, H = 96, Radius = 24 })
	Kit.icon(badge, { Name = "Icon", Icon = o.Icon or "sparkle", Size = 44, X = 26, Y = 26 })
	y += 96 + 28
	Kit.text(f, { Name = "Label", Text = "Coming soon", Caps = true, Role = "Label", Color = "Accent", AlignX = "Center", X = 0, Y = y, W = w, H = 18 })
	y += 18 + 10
	Kit.text(f, { Name = "Headline", Text = o.Title or "Coming soon", Role = "Title", AlignX = "Center", X = 0, Y = y, W = w, H = 52 })
	y += 52 + 12
	Kit.text(f, { Name = "Line", Text = o.Line or "", Role = "Body", Color = "T2", AlignX = "Center", AlignY = "Top", Wrap = true, X = (w - 560) / 2, Y = y, W = 560, H = lineH })
	y += lineH
	if #rows > 0 then
		y += 32
		local list = Kit.make("Frame", { Name = "Rows" }, f) :: Frame
		Kit.place(list, (w - 460) / 2, y, 460, #rows * 68 - 12)
		for i, r in rows do
			local row = Kit.panel(list, { Name = "Row_" .. i, X = 0, Y = (i - 1) * 68, W = 460, H = 56, Radius = 12 })
			Kit.icon(row, { Name = "Icon", Icon = r[1], Size = 22, Color = "T2", X = 18, Y = 17 })
			Kit.text(row, { Name = "Text", Text = r[2], Role = "Body", Color = "T2", X = 54, Y = 0, W = 390, H = 56 })
		end
		y += #rows * 68 - 12
	end
	f:SetAttribute("ContentBottom", y)
	return f
end

function Kit.toast(parent: Instance, o: { [string]: any }?): Frame
	local opts = o or {}
	local pw, ph = Kit.size(parent)
	local w, h = 520, 56
	local t = Kit.make("Frame", { Name = opts.Name or "Toast", BackgroundColor3 = C.S2, ZIndex = 50 }, parent) :: Frame
	Kit.place(t, (pw - w) / 2, ph - (opts.Bottom or 112) - h, w, h)
	Kit.corner(t, 12)
	Kit.stroke(t, "Line", Style.Line2Transparency, 1)
	Kit.icon(t, { Name = "Icon", Icon = "check", Size = 22, Color = "Accent", X = 16, Y = 17 })
	Kit.text(t, { Name = "Message", Text = "", Role = "Body", Weight = "Bold", X = 50, Y = 0, W = w - 66, H = h })
	t.Visible = false
	return t
end

function Kit.popover(parent: Instance, o: { [string]: any }): Frame
	local pw, ph = Kit.size(parent)
	local dim = Kit.make("Frame", {
		Name = (o.Name or "Popover") .. "Dim",
		BackgroundColor3 = C.Scrim,
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 40,
	}, parent) :: Frame
	Kit.place(dim, -pw, -ph, pw * 3, ph * 3)
	dim.Visible = false
	local pop = Kit.panel(parent, { Name = o.Name or "Popover", X = o.X or 0, Y = o.Y or 0, W = o.W or 400, H = o.H or 240, LineTransparency = Style.Line2Transparency })
	pop.ZIndex = 41
	Kit.make("UIScale", { Name = "Pose" }, pop)
	pop.Visible = false
	return pop
end

function Kit.spinner(parent: Instance, o: { [string]: any }): ImageLabel
	local img = Kit.icon(parent, { Name = o.Name or "Spinner", Icon = "spinner", Size = o.Size or 22, Color = o.Color or "T2", X = o.X or 0, Y = o.Y or 0 })
	return img
end

-- ================================================================== RUN

function Kit.inputKind(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	end
	if string.find(last.Name, "Gamepad") then
		return "Gamepad"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled then
		return "Touch"
	end
	return "Keyboard"
end

function Kit.onInputKind(fn: (string) -> ()): RBXScriptConnection
	local current = Kit.inputKind()
	return UserInputService.LastInputTypeChanged:Connect(function()
		local now = Kit.inputKind()
		if now ~= current then
			current = now
			fn(now)
		end
	end)
end

-- ------------------------------------------------------------------ fit (one scaling rule)

export type Fitter = { Mode: string, Scale: number, Refresh: (self: Fitter) -> (), Destroy: (self: Fitter) -> () }

function Kit.modeFor(width: number, height: number): string
	if height > 1 and height < Style.PhoneHeight then
		return "Phone"
	end
	return "Desktop"
end

function Kit.fit(root: GuiObject, canvas: Frame, onMode: ((string) -> ())?): Fitter
	local fitScale = canvas:FindFirstChild("Fit") :: UIScale?
	local self: any = { Mode = "Desktop", Scale = 1 }
	function self.Refresh(_: any)
		local size = root.AbsoluteSize
		local mode = Kit.modeFor(size.X, size.Y)
		local d = (Style.Design :: any)[mode]
		canvas.Size = UDim2.fromOffset(d.X, d.Y)
		Kit.design(canvas, d.X, d.Y)
		local k = 1
		if size.X > 1 and size.Y > 1 then
			k = math.min(size.X / d.X, size.Y / d.Y)
		end
		self.Scale = k
		if fitScale then
			fitScale.Scale = k
		end
		if mode ~= self.Mode then
			self.Mode = mode
			if onMode then
				onMode(mode)
			end
		end
	end
	local conn = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Refresh()
	end)
	function self.Destroy(_: any)
		conn:Disconnect()
	end
	self:Refresh()
	if self.Mode == "Desktop" and onMode then
		onMode("Desktop")
	end
	return self :: Fitter
end

-- ------------------------------------------------------------------ easing + motion clock

Kit.ease = table.freeze({
	linear = function(x: number): number return x end,
	outQuad = function(x: number): number return 1 - (1 - x) * (1 - x) end,
	inQuad = function(x: number): number return x * x end,
	outCubic = function(x: number): number return 1 - (1 - x) ^ 3 end,
	inCubic = function(x: number): number return x * x * x end,
	inOutCubic = function(x: number): number
		return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
	end,
	outBack = function(x: number): number return 1 + 2.2 * (x - 1) ^ 3 + 1.2 * (x - 1) ^ 2 end,
})

export type Val = {
	V: number,
	to: (self: Val, target: number, seconds: number?, ease: string?, delay: number?) -> Val,
	set: (self: Val, x: number) -> Val,
	play: (self: Val, fn: (number) -> number, seconds: number, delay: number?) -> Val,
	rest: (self: Val) -> number,
}
export type Motion = {
	T: number,
	Step: (self: Motion, dt: number) -> (),
	val: (self: Motion, x: number?) -> Val,
	after: (self: Motion, seconds: number, fn: () -> ()) -> (),
	each: (self: Motion, fn: (number) -> ()) -> (),
	Clear: (self: Motion) -> (),
}

function Kit.motion(): Motion
	local m: any = { T = 0, _vals = {}, _active = {}, _timers = {}, _each = {} }
	local function newVal(x0: number): any
		local v: any = { V = x0, _x = x0, _o = 0, _segs = {}, _fx = nil }
		function v:to(target: number, seconds: number?, ease: string?, delay: number?)
			local t0 = m.T + (delay or 0)
			if (delay or 0) <= 0 then
				self._segs = {}
			else
				local keep = {}
				for _, s in self._segs do
					if s.t0 < t0 then
						table.insert(keep, s)
					end
				end
				self._segs = keep
			end
			table.insert(self._segs, { t0 = t0, d = seconds or 0.2, b = target, e = (Kit.ease :: any)[ease or "outCubic"] or Kit.ease.outCubic, a = nil })
			m._active[self] = true
			return self
		end
		function v:set(x: number)
			self._x = x
			self.V = x + self._o
			self._segs = {}
			return self
		end
		function v:play(fn: (number) -> number, seconds: number, delay: number?)
			self._fx = { fn = fn, t0 = m.T + (delay or 0), d = seconds }
			m._active[self] = true
			return self
		end
		function v:rest(): number
			local n = #self._segs
			return if n > 0 then self._segs[n].b else self._x
		end
		function v:_step(t: number)
			while #self._segs > 0 do
				local s = self._segs[1]
				if t < s.t0 then
					break
				end
				if s.a == nil then
					s.a = self._x
				end
				local p = if s.d <= 0 then 1 else math.min(1, (t - s.t0) / s.d)
				self._x = s.a + (s.b - s.a) * s.e(p)
				local nxt = self._segs[2]
				if p >= 1 or (nxt and t >= nxt.t0) then
					table.remove(self._segs, 1)
					continue
				end
				break
			end
			local fx = self._fx
			if fx then
				local p = if fx.d <= 0 then 1 else (t - fx.t0) / fx.d
				if p >= 1 then
					self._o = 0
					self._fx = nil
				elseif p >= 0 then
					self._o = fx.fn(p)
				end
			end
			self.V = self._x + self._o
			if #self._segs == 0 and self._fx == nil then
				m._active[self] = nil
			end
		end
		return v
	end
	function m:val(x: number?): Val
		return newVal(x or 0)
	end
	function m:after(seconds: number, fn: () -> ())
		table.insert(self._timers, { at = self.T + seconds, fn = fn })
	end
	function m:each(fn: (number) -> ())
		table.insert(self._each, fn)
	end
	function m:Step(dt: number)
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		self.T += d
		local t = self.T
		for v in self._active do
			v:_step(t)
		end
		if #self._timers > 0 then
			local due = {}
			local keep = {}
			for _, tm in self._timers do
				if tm.at <= t then
					table.insert(due, tm)
				else
					table.insert(keep, tm)
				end
			end
			self._timers = keep
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, tm in due do
				tm.fn()
			end
		end
		for _, fn in self._each do
			fn(t)
		end
	end
	function m:Clear()
		self._active = {}
		self._timers = {}
		self._each = {}
	end
	return m :: Motion
end

-- ------------------------------------------------------------------ group alpha (no CanvasGroup)

export type Fader = { Apply: (self: Fader, alpha: number) -> (), Restore: (self: Fader) -> (), Refresh: (self: Fader) -> (), Capture: (self: Fader, inst: Instance) -> () }

local FADE_PROPS = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

function Kit.fader(root: Instance): Fader
	local self: any = { _base = {}, _alpha = 1 }
	local function capture(inst: Instance)
		local props = (FADE_PROPS :: any)[inst.ClassName]
		if props and self._base[inst] == nil then
			local b = {}
			for _, p in props do
				b[p] = (inst :: any)[p]
			end
			self._base[inst] = b
		end
	end
	-- adds instances created since (their current transparencies are their base) and drops destroyed ones; bases
	-- already captured stay, so a Refresh while faded out never captures the faded values
	function self.Refresh(_: any)
		for inst in self._base do
			if inst ~= root and not inst:IsDescendantOf(root) then
				self._base[inst] = nil
			end
		end
		capture(root)
		for _, d in root:GetDescendants() do
			capture(d)
		end
	end
	-- re-base one instance after the binder changed its transparency on purpose (call while fully shown)
	function self.Capture(_: any, inst: Instance)
		self._base[inst] = nil
		capture(inst)
	end
	function self.Apply(_: any, alpha: number)
		local a = math.clamp(alpha, 0, 1)
		self._alpha = a
		for inst, b in self._base do
			if inst.Parent ~= nil or inst == root then
				for p, base in b do
					(inst :: any)[p] = 1 - (1 - base) * a
				end
			end
		end
	end
	function self.Restore(_: any)
		self:Apply(1)
	end
	self:Refresh()
	return self :: Fader
end

-- ------------------------------------------------------------------ reveal (K1 per group, K2 out)

export type Reveal = { Show: (self: Reveal, delay: number?) -> (), Hide: (self: Reveal, delay: number?) -> (), Set: (self: Reveal, on: boolean) -> (), Shown: boolean }

function Kit.reveal(m: Motion, obj: GuiObject, o: { [string]: any }?): Reveal
	local opts = o or {}
	local rise = opts.Rise or Style.Motion.K1.Rise
	local a = m:val(0)
	local y = m:val(rise)
	local fader = Kit.fader(obj)
	local base = obj.Position
	local self: any = { Shown = false }
	function self.Show(_: any, delay: number?)
		self.Shown = true
		fader:Refresh()
		fader:Apply(a.V)
		a:to(1, Style.Motion.K1.Content, "outCubic", delay or 0)
		y:to(0, Style.Motion.K1.Content, "outCubic", delay or 0)
	end
	function self.Hide(_: any, delay: number?)
		self.Shown = false
		a:to(0, Style.Motion.K2.Content, "inCubic", delay or 0)
		y:to(Style.Motion.K2.Drop, Style.Motion.K2.Content, "inCubic", delay or 0)
	end
	function self.Set(_: any, on: boolean)
		self.Shown = on
		a:set(if on then 1 else 0)
		y:set(if on then 0 else rise)
	end
	-- call right after a re-layout placed obj (its Position is the layout's again)
	function self.Rebase(_: any)
		base = obj.Position
	end
	m:each(function()
		obj.Visible = a.V > 0.001 and obj:GetAttribute("LayoutHidden") ~= true
		fader:Apply(a.V)
		obj.Position = base + UDim2.fromOffset(0, y.V)
	end)
	return self :: Reveal
end

-- K1 / K2 for a whole frame: groups reveal 30 ms apart (first 6), the blur comes with the scrim
function Kit.open(m: Motion, groups: { Reveal }, blur: any?): number
	local k = Style.Motion.K1
	for i, g in groups do
		g:Show(0.04 + k.Stagger * math.min(i - 1, k.MaxStagger - 1))
	end
	if blur then
		blur:Open()
	end
	return 0.04 + k.Stagger * math.min(#groups - 1, k.MaxStagger - 1) + k.Content
end

function Kit.close(m: Motion, groups: { Reveal }, blur: any?): number
	for _, g in groups do
		g:Hide(0)
	end
	if blur then
		blur:Close()
	end
	return Style.Motion.K2.Content
end

-- ------------------------------------------------------------------ buttons, cards, tabs

local function ringOf(obj: Instance): (Frame?, UIStroke?)
	local r = obj:FindFirstChild("Ring") :: Frame?
	return r, if r then r:FindFirstChildOfClass("UIStroke") else nil
end

function Kit.fxButton(m: Motion, btn: TextButton): any
	local hov, prs, foc, shake = m:val(0), m:val(0), m:val(0), m:val(0)
	local pose = btn:FindFirstChild("Pose") :: UIScale?
	local r, rs = ringOf(btn)
	local base = btn.Position
	local self: any = { Kind = btn:GetAttribute("Kind") or "Secondary" }
	-- K9 on this button (its Position belongs to this fx, so the shake lives here too)
	function self.Deny(_: any, label: TextLabel?)
		local k = Style.Motion.K9
		shake:play(function(p: number): number
			return k.Amp * math.sin(p * math.pi * 2 * k.Swings) * (1 - p)
		end, k.Shake)
		if label then
			local c0 = label.TextColor3
			label.TextColor3 = C.Danger
			m:after(k.RedFor, function()
				label.TextColor3 = c0
			end)
		end
	end
	function self.Hover(_: any, on: boolean)
		hov:to(if on then 1 else 0, Style.Motion.K4.Hover, "outQuad")
	end
	function self.Press(_: any)
		prs:to(1, Style.Motion.K5.Down, "outQuad")
		prs:to(0, Style.Motion.K5.Up, "outQuad", Style.Motion.K5.Down)
	end
	function self.Focus(_: any, on: boolean)
		foc:to(if on then 1 else 0, Style.Motion.K6.Select, "outQuad")
	end
	function self.SetKind(_: any, kind: string)
		self.Kind = kind
		paintButton(btn, kind)
	end
	m:each(function()
		if pose then
			pose.Scale = 1 - (1 - Style.Motion.K5.Scale) * prs.V
		end
		btn.Position = base + UDim2.fromOffset(shake.V, -Style.Motion.K4.Lift * hov.V)
		local kind = self.Kind
		if kind == "Secondary" then
			btn.BackgroundColor3 = lerpColor(C.S2, C.S3, hov.V)
		elseif kind == "Quiet" then
			btn.BackgroundColor3 = lerpColor(C.S1, C.S2, hov.V)
		elseif kind == "Primary" then
			btn.BackgroundColor3 = lerpColor(C.Accent, Color3.new(1, 1, 1), 0.12 * hov.V)
		elseif kind == "Ghost" then
			local row = btn:FindFirstChild("Row")
			local label = row and row:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = lerpColor(C.T2, C.T1, hov.V)
			end
		end
		if r and rs then
			r.Visible = foc.V > 0.01
			rs.Transparency = 1 - foc.V
		end
	end)
	function self.Rebase(_: any)
		base = btn.Position
	end
	return self
end

function Kit.fxCard(m: Motion, card: Frame): any
	local hov, sel, prs = m:val(0), m:val(0), m:val(0)
	local pose = card:FindFirstChild("Pose") :: UIScale?
	local r, rs = ringOf(card)
	local self: any = {}
	function self.Hover(_: any, on: boolean)
		hov:to(if on then 1 else 0, Style.Motion.K4.Hover, "outQuad")
	end
	function self.Select(_: any, on: boolean)
		sel:to(if on then 1 else 0, Style.Motion.K6.Select, "outQuad")
	end
	function self.Press(_: any)
		prs:to(1, Style.Motion.K5.Down, "outQuad")
		prs:to(0, Style.Motion.K5.Up, "outQuad", Style.Motion.K5.Down)
	end
	function self.IsSelected(_: any): boolean
		return sel:rest() > 0.5
	end
	m:each(function()
		card.BackgroundColor3 = lerpColor(lerpColor(C.S1, C.S2, hov.V), C.S3, sel.V)
		if pose then
			pose.Scale = 1 - 0.015 * prs.V
		end
		if r and rs then
			r.Visible = sel.V > 0.01
			rs.Transparency = 1 - sel.V
		end
	end)
	return self
end

function Kit.fxTabs(m: Motion, tabs: Frame, onChange: ((number, number) -> ())?): any
	local bar = tabs:FindFirstChild("Bar") :: Frame
	local items = {}
	for _, c in tabs:GetChildren() do
		local i = c:GetAttribute("TabIndex")
		if typeof(i) == "number" then
			items[i] = c
		end
	end
	local function barBox(i: number): (number, number)
		local it = items[i]
		local x = (it:GetAttribute("DesignX") :: number?) or 0
		local w = (it:GetAttribute("DesignW") :: number?) or 80
		return x + 16, w - 32
	end
	local bx0, bw0 = barBox(1)
	local bx, bw = m:val(bx0), m:val(bw0)
	local cols = {}
	for i in items do
		cols[i] = m:val(if i == 1 then 1 else 0)
	end
	local self: any = { Index = 1 }
	function self.Set(_: any, i: number, silent: boolean?)
		if i == self.Index or items[i] == nil then
			return
		end
		local dir = if i > self.Index then 1 else -1
		cols[self.Index]:to(0, Style.Motion.K3.Content)
		cols[i]:to(1, Style.Motion.K3.Content)
		self.Index = i
		local x, w = barBox(i)
		bx:to(x, Style.Motion.K3.Bar)
		bw:to(w, Style.Motion.K3.Bar)
		if onChange and not silent then
			onChange(i, dir)
		end
	end
	self.Items = items
	m:each(function()
		local pw, ph = Kit.size(tabs)
		if pw > 0 and ph > 0 then
			bar.Position = UDim2.fromScale((bx.V + bw.V / 2) / pw, (45 + 1.5) / ph)
			bar.Size = UDim2.fromScale(bw.V / pw, 3 / ph)
		end
		for i, it in items do
			local label = it:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = lerpColor(C.T2, C.T1, cols[i].V)
			end
		end
	end)
	return self
end

-- ------------------------------------------------------------------ toast, count, deny, popover, spinner

function Kit.fxToast(m: Motion, toast: Frame): any
	local a, y = m:val(0), m:val(Style.Motion.K7.Rise)
	local base = toast.Position
	local fader = Kit.fader(toast)
	local msg = toast:FindFirstChild("Message") :: TextLabel?
	local icon = toast:FindFirstChild("Icon") :: ImageLabel?
	local self: any = { Text = "" }
	function self.Show(_: any, text: string, kind: string?, iconName: string?, hold: number?)
		self.Text = text
		if msg then
			msg.Text = text
		end
		if icon then
			icon.Image = (Kit.Icons :: any)[iconName or (if kind == "Error" then "info" else "check")] or ""
			icon.ImageColor3 = if kind == "Error" then C.Danger else C.Accent
		end
		fader:Refresh()
		local k = Style.Motion.K7
		a:set(0)
		y:set(k.Rise)
		a:to(1, k.In)
		y:to(0, k.In)
		a:to(0, k.Out, "inCubic", k.In + (hold or k.Hold))
		y:to(8, k.Out, "inCubic", k.In + (hold or k.Hold))
	end
	function self.IsShowing(_: any): boolean
		return a.V > 0.01 or a:rest() > 0
	end
	m:each(function()
		toast.Visible = a.V > 0.001
		fader:Apply(a.V)
		toast.Position = base + UDim2.fromOffset(0, y.V)
	end)
	return self
end

function Kit.fxCount(m: Motion, label: TextLabel, from: number?, format: ((number) -> string)?): any
	local v = m:val(from or 0)
	local fmt = format or Kit.fmt
	local self: any = {}
	function self.To(_: any, n: number)
		v:to(n, Style.Motion.K8.Count, "outCubic")
	end
	function self.Set(_: any, n: number)
		v:set(n)
		label.Text = fmt(n)
	end
	function self.Value(_: any): number
		return v:rest()
	end
	label.Text = fmt(from or 0)
	m:each(function()
		Kit.setText(label, fmt(v.V))
	end)
	return self
end

-- K9 for anything that isn't a fxButton: returns the function that shakes it (one per object; the object's Position
-- belongs to this denier from now on, call :Rebase() after a re-layout)
function Kit.denier(m: Motion, obj: GuiObject, label: TextLabel?): any
	local k = Style.Motion.K9
	local x = m:val(0)
	local base = obj.Position
	local self: any = {}
	function self.Deny(_: any)
		x:play(function(p: number): number
			return k.Amp * math.sin(p * math.pi * 2 * k.Swings) * (1 - p)
		end, k.Shake)
		if label then
			local c0 = label.TextColor3
			label.TextColor3 = C.Danger
			m:after(k.RedFor, function()
				label.TextColor3 = c0
			end)
		end
	end
	function self.Rebase(_: any)
		base = obj.Position
	end
	m:each(function()
		if x.V ~= 0 or obj.Position ~= base then
			obj.Position = base + UDim2.fromOffset(x.V, 0)
		end
	end)
	return self
end

function Kit.fxPopover(m: Motion, pop: Frame): any
	local parent = pop.Parent :: Instance
	local dim = parent:FindFirstChild(pop.Name .. "Dim") :: Frame?
	local a = m:val(0)
	local pose = pop:FindFirstChild("Pose") :: UIScale?
	local fader = Kit.fader(pop)
	local k = Style.Motion.K10
	local self: any = {}
	function self.Open(_: any)
		fader:Refresh()
		a:to(1, k.Pop)
	end
	function self.Close(_: any)
		a:to(0, 0.12, "inCubic")
	end
	function self.IsOpen(_: any): boolean
		return a:rest() > 0.5
	end
	m:each(function()
		pop.Visible = a.V > 0.001
		fader:Apply(a.V)
		if pose then
			pose.Scale = k.From + (1 - k.From) * a.V
		end
		if dim then
			dim.Visible = a.V > 0.001
			dim.BackgroundTransparency = 1 - k.Dim * a.V
		end
	end)
	return self
end

function Kit.fxSpinner(m: Motion, spinner: GuiObject)
	m:each(function(t: number)
		spinner.Rotation = (t * 360) % 360
	end)
end

-- ------------------------------------------------------------------ the lobby blur (client only, while a frame shows)

local BLUR_NAME = "MinimalBlur"
function Kit.blur(m: Motion): any
	local v = m:val(0)
	local self: any = {}
	local function effect(): BlurEffect?
		if not RunService:IsRunning() or not RunService:IsClient() then
			return nil
		end
		local b = Lighting:FindFirstChild(BLUR_NAME) :: BlurEffect?
		if b == nil then
			b = Instance.new("BlurEffect")
			b.Name = BLUR_NAME
			b.Size = 0
			b.Parent = Lighting
		end
		return b
	end
	function self.Open(_: any)
		v:to(Style.Motion.K1.Blur, Style.Motion.K1.Scrim)
	end
	function self.Close(_: any)
		v:to(0, Style.Motion.K2.Scrim, "inCubic")
	end
	function self.Set(_: any, on: boolean)
		v:set(if on then Style.Motion.K1.Blur else 0)
	end
	function self.Value(_: any): number
		return v.V
	end
	function self.Destroy(_: any)
		local b = Lighting:FindFirstChild(BLUR_NAME) :: BlurEffect?
		if b then
			b.Size = 0
		end
	end
	m:each(function()
		local b = effect()
		if b then
			b.Size = v.V
			b.Enabled = v.V > 0.05
		end
	end)
	return self
end

-- ------------------------------------------------------------------ wiring (UiFx: sounds, touch, gamepad)

local uiFx: any = nil
local function getUiFx(): any
	if uiFx == nil then
		local ok, mod = pcall(function()
			return require((script.Parent :: Instance):FindFirstChild("UiFx") :: ModuleScript)
		end)
		uiFx = if ok then mod else false
	end
	return if uiFx then uiFx else nil
end

-- (2026-10-30, live playtest) gamepad focus never shows Roblox's default blue box on a minimal frame: a button whose
-- binder draws its own focus (OnFocus: the K6 Ring, a row select) gets a blank selection image, any other button the
-- K6 accent ring (one shared image each, like UiFx.SelectionRingFor)
local selectionImages: { [string]: Frame } = {}
local function selectionImage(kind: string): Frame
	local img = selectionImages[kind]
	if img == nil then
		img = Instance.new("Frame")
		img.Name = "MinimalSelection" .. kind
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		if kind == "Ring" then
			img.Size = UDim2.new(1, 10, 1, 10)
			img.Position = UDim2.fromOffset(-5, -5)
			Kit.corner(img, Style.Radius.Button + 4)
			Kit.stroke(img, "Accent", 0, 2)
		end
		selectionImages[kind] = img
	end
	return img :: Frame
end

-- options: { Sound = cue | false, OnHover = fn(on), OnFocus = fn(on) }
function Kit.wire(button: GuiButton, onActivate: (() -> ())?, options: { [string]: any }?): any
	local o = options or {}
	local fx = getUiFx()
	for _, c in button:GetChildren() do
		if c.Name == "UiFxHitArea" then
			c:Destroy()
		end
	end
	local handle = nil
	if fx then
		handle = fx.Button(button, {
			HoverScale = 1,
			PressScale = 1,
			SelectionRing = false,
			Sound = if o.Sound ~= nil then o.Sound else "UiClick",
			DripSound = false,
		})
	end
	pcall(function()
		button.SelectionImageObject = selectionImage(if o.OnFocus then "Blank" else "Ring")
	end)
	local conns = {}
	if onActivate then
		if handle and handle.Activated then
			table.insert(conns, handle.Activated:Connect(onActivate))
		else
			table.insert(conns, button.Activated:Connect(onActivate))
		end
	end
	if o.OnHover then
		table.insert(conns, button.MouseEnter:Connect(function() o.OnHover(true) end))
		table.insert(conns, button.MouseLeave:Connect(function() o.OnHover(false) end))
	end
	if o.OnFocus then
		table.insert(conns, button.SelectionGained:Connect(function() o.OnFocus(true) end))
		table.insert(conns, button.SelectionLost:Connect(function() o.OnFocus(false) end))
	end
	return { Handle = handle, Connections = conns, Disconnect = function()
		for _, c in conns do
			c:Disconnect()
		end
	end }
end

function Kit.select(obj: GuiObject?)
	if obj and RunService:IsRunning() then
		pcall(function()
			GuiService.SelectedObject = obj
		end)
	end
end

return table.freeze(Kit)
