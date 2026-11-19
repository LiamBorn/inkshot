--!strict
--[[
	AdminDashboardController.DashView: binds the dashboard ScreenGui (the Figma "AdminPanel v2" import) and draws
	every page, state and effect (admin dashboard, 2026-10-14). Record: reference/admin_dashboard/build/CHANGES.md;
	motion = PLAN §6 / Config.Motion, ported from the approved preview (reference/admin_dashboard/preview/src).

	Template contract (ScreenGui "AdminDashboardScreen", attribute Version = "AdminDashboardV2"):
	  Screen.Board.Rail      TabPlates.Plate1-5, Highlight, Tabs.Tab<PageId>Btn (Icon, Label), CloseBtn
	  Screen.Board.Grid      RowL1-8, RowR1-8 (only their places are used; they are hidden)
	  Screen.Board.Templates ToggleRow SliderRow DropdownRow ButtonsRow StepperRow ConfirmRow TextRow EmptyRow
	  Screen.Board.Toast, .DropList (Header, Item), .AdminBadge, .OnChip  (templates, hidden)
	Everything moves from Step(dt) only (deterministic for specs). The view never sends anything: it calls
	hooks.Act(rv, action, payload) and the controller sends, then calls view:Answer(rv, ok, text).

	DashView.new(gui, hooks) -> view
	  view:Open(how) view:Close() view:IsOpen() view:SetPage(id) view:Step(dt)
	  view:Answer(rv, ok, text, lines?, silent?) view:Pending(rv, on) view:Toast(text, ok, lines?)
	  view:PadStep(dir) (a gamepad D-pad on a selected slider)
	  view:Find(pageId, title) -> rv     view:Press(rv, what, index?) (DevBridge / specs)
	  view:Inspect() -> table            view:Destroy()
	hooks = { Act, Context (-> DashModel ctx), Lobby (-> boolean), Options (rv -> options), Mouse (-> Vector2) }
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.AdminDashboardConfig)
local DashModel = require(script.Parent.DashModel)

local M = Config.Motion
local C = Config.Colors
local DESIGN_H = 1080
local GRID_W, GRID_H = 892, 607
local ROW_W, ROW_H = 428, 68
local MARGIN = 18 -- px around a row inside its CanvasGroup (room for the glow, ring and shake)

------------------------------------------------------------------------------------------------ curves
local function clamp(x: number, a: number, b: number): number
	return math.max(a, math.min(b, x))
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
-- land: from -> peak (out-quart over hit) -> 1 (out-cubic over settle); alpha in over the first 40 ms
local function land(t: number, from: number, peak: number, hit: number, settle: number): (number, number)
	if t <= 0 then
		return from, 0
	end
	local a = clamp(t / 0.04, 0, 1)
	if t < hit then
		return lerp(from, peak, outQuart(t / hit)), a
	end
	return lerp(peak, 1, outCubic(clamp((t - hit) / settle, 0, 1))), a
end
local function dry(t: number, time: number, scale: number): (number, number)
	if t <= 0 then
		return 1, 1
	end
	local u = clamp(t / time, 0, 1)
	u *= u
	return 1 - (1 - scale) * u, 1 - u
end
local function press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, outQuart(t / 0.05))
	elseif t < 0.12 then
		return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end
local function punch(t: number, peak: number): number
	if t <= 0 or t >= 0.22 then
		return 1
	end
	if t < 0.06 then
		return lerp(1, peak, outQuart(t / 0.06))
	end
	return lerp(peak, 1, outCubic((t - 0.06) / 0.16))
end
-- burst ring: scale 0.35 -> 1 -> 1.12, alpha 0.9 -> 0 (seconds, full speed)
local function burst(t: number): (number, number)
	local tp = t / 1.1
	if tp <= 0 or tp >= 0.4 then
		return 1, 0
	end
	if tp < 0.08 then
		return lerp(0.35, 1, outQuart(tp / 0.08)), 0.9 * clamp(tp / 0.03, 0, 1)
	end
	local u = clamp((tp - 0.08) / 0.32, 0, 1)
	return lerp(1, 1.12, outCubic(u)), 0.9 * (1 - u * u)
end
local function ease(v: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	local nv = v + (target - v) * (1 - math.exp(-dt / (tau / 3)))
	if math.abs(target - nv) < 1e-4 then
		return target
	end
	return nv
end

------------------------------------------------------------------------------------------------ helpers
local function find(root: Instance, path: string): any
	local node: any = root
	for part in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(part)
	end
	return node
end
local function setText(label: any, text: string)
	if label and label:IsA("TextLabel") and label.Text ~= text then
		label.Text = text
	end
end
local function corner(parent: Instance, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, if scale then 0 else 10)
	c.Parent = parent
	return c
end

local function rv_send(self: any, rv: any, what: string, payload: any)
	self.Hooks.Act(rv, what, payload)
end

-- (review fix 2026-10-14) a gamepad is driving: rows get selected, the D-pad steps sliders
local function padActive(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:sub(1, 7) == "Gamepad"
end

local DashView = {}
DashView.__index = DashView

export type View = typeof(setmetatable({} :: any, DashView))

function DashView.new(gui: ScreenGui, hooks: any): View
	local self = setmetatable({}, DashView) :: any
	self.Gui = gui
	self.Hooks = hooks
	self.T = 0
	self.OpenState = false
	self.OpenAt = -99
	self.CloseAt = -99
	self.Page = Config.Pages[1].Id
	self.PrevPage = nil
	self.PageAt = -99
	self.Toasts = {}
	self.Connections = {}
	self.Drag = nil
	self.List = nil
	local screen = gui:WaitForChild("Screen", 10) :: any
	local board = screen and screen:WaitForChild("Board", 10)
	assert(board, "AdminDashboardScreen has no Screen.Board")
	self.Board = board
	self.Grid = board.Grid
	self.Rail = board.Rail
	-- templates out of sight
	for _, name in { "Templates", "Toast", "DropList", "AdminBadge", "OnChip" } do
		local t = board:FindFirstChild(name)
		if t then
			t.Visible = false
		end
	end
	self.Templates = board.Templates
	-- the scrim behind the board
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.AnchorPoint = Vector2.new(0.5, 0.5)
	scrim.Position = UDim2.fromScale(0.5, 0.5)
	scrim.Size = UDim2.fromScale(2, 2)
	scrim.BackgroundColor3 = Color3.fromRGB(5, 7, 13)
	scrim.BackgroundTransparency = 1
	scrim.BorderSizePixel = 0
	scrim.ZIndex = 0
	scrim.Active = true -- a click between plates never reaches the game (no shot); the gui is off when closed
	scrim.Parent = screen
	screen.ZIndex = 1
	board.ZIndex = 2
	self.Scrim = scrim
	-- the slots the Figma rows mark
	self.Slots = {}
	for c = 0, 1 do
		self.Slots[c] = {}
		for r = 0, 7 do
			local f = self.Grid:FindFirstChild((if c == 0 then "RowL" else "RowR") .. tostring(r + 1))
			assert(f, "AdminDashboardScreen grid slot missing")
			self.Slots[c][r] = { Position = f.Position, Size = f.Size }
			f.Visible = false
		end
	end
	self:_buildRail()
	self.Pages = {}
	for _, page in Config.Pages do
		self.Pages[page.Id] = self:_buildPage(page)
	end
	self.HlY = self:_tabY(1)
	gui.Enabled = false
	return self
end

------------------------------------------------------------------------------------------------ rail
function DashView:_tabY(i: number): number
	return (34 + 77 * (i - 1)) / 607
end

function DashView:_buildRail()
	local rail = self.Rail
	self.Tabs = {}
	for i, page in Config.Pages do
		local btn = find(rail, "Tabs.Tab" .. page.Id .. "Btn")
		local plate = find(rail, "TabPlates.Plate" .. i)
		if btn then
			local scale = Instance.new("UIScale")
			scale.Parent = btn
			local pscale = Instance.new("UIScale")
			if plate then
				pscale.Parent = plate
			end
			table.insert(self.Tabs, { Id = page.Id, Button = btn, Plate = plate, Scale = scale, PlateScale = pscale, Index = i })
			table.insert(self.Connections, btn.Activated:Connect(function()
				self:SetPage(page.Id)
			end))
		end
	end
	local close = rail:FindFirstChild("CloseBtn")
	if close then
		self.CloseScale = Instance.new("UIScale")
		self.CloseScale.Parent = close
		table.insert(self.Connections, close.Activated:Connect(function()
			self.Hooks.Act(nil, "Close")
		end))
	end
	self.Highlight = rail:FindFirstChild("Highlight")
	self.RailScale = Instance.new("UIScale")
	self.RailScale.Parent = rail
end

------------------------------------------------------------------------------------------------ rows
local KIND_TEMPLATE = {
	Toggle = "ToggleRow", Slider = "SliderRow", Dropdown = "DropdownRow", Target = "DropdownRow",
	Buttons = "ButtonsRow", Stepper = "StepperRow", Confirm = "ConfirmRow", Text = "TextRow", Empty = "EmptyRow",
}

function DashView:_buildPage(page: any): any
	local frame = Instance.new("Frame")
	frame.Name = page.Id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = self.Grid
	local pv = { Id = page.Id, Config = page, Frame = frame, Rows = {}, Target = nil :: any, Stored = {} }
	local hooks = self.Hooks
	pv.Target = DashModel.targetFrom(if page.Target == "me" then { Wire = "me", Label = "you" }
		elseif page.Target == "all" then { Wire = "all", Label = "Everyone" }
		else nil, Players.LocalPlayer and Players.LocalPlayer.UserId)
	for _, row in page.Rows do
		-- (2026-11-12, audit client_ui_meta#3, decision D3) the crate rig is a Studio test tool: no row for it in a live
		-- game (the server refuses craterig outside Studio as well)
		if type(row.Send) == "table" and row.Send[1] == "craterig" and not game:GetService("RunService"):IsStudio() then
			continue
		end
		if row.Store and row.StoreDefault ~= nil then
			pv.Stored[row.Store] = row.StoreDefault -- (review fix 2026-10-14) the value the placeholder shows (ban 1 day)
		end
		table.insert(pv.Rows, self:_buildRow(pv, row))
	end
	return pv
end

function DashView:_buildRow(pv: any, row: any): any
	local slot = self.Slots[row.Col][row.Row]
	local group = Instance.new("CanvasGroup")
	group.Name = string.format("Row%s%d", if row.Col == 0 then "L" else "R", row.Row + 1)
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundTransparency = 1
	group.Size = UDim2.new(slot.Size.X.Scale + 2 * MARGIN / GRID_W, 0, slot.Size.Y.Scale + 2 * MARGIN / GRID_H, 0)
	group.Position = slot.Position
	group.Active = row.Kind ~= "Empty" -- clicks on a plate never reach the game (no shot)
	group.Parent = pv.Frame
	local scale = Instance.new("UIScale")
	scale.Parent = group
	local template = self.Templates:FindFirstChild(KIND_TEMPLATE[row.Kind] or "EmptyRow")
	local body = (template :: any):Clone()
	body.Name = "Body"
	body.Visible = true
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(ROW_W / (ROW_W + 2 * MARGIN), ROW_H / (ROW_H + 2 * MARGIN))
	body.Parent = group
	local rv: any = {
		Row = row, Page = pv, Group = group, Body = body, Scale = scale, Plate = body:FindFirstChild("Plate"),
		Hover = 0, HoverTarget = 0, OkAt = -99, ErrAt = -99, PendAt = -99, FlipAt = -99, ShineAt = -99, StepAt = -99,
		PickAt = -99, ArmedAt = -99, PressAt = -99, Value = nil :: any, On = false, OnK = 0, Nudge = false,
		BtnAt = {}, SideAt = { Minus = -99, Plus = -99 }, Frac = 0, DragK = 0,
	}
	if row.Kind == "Empty" then
		return rv
	end
	setText(body:FindFirstChild("Title"), row.Title or "")
	setText(body:FindFirstChild("Sub"), row.Sub or "")
	-- one edge stroke for hover / OK / refused
	local plate = rv.Plate
	if plate then
		local glow = Instance.new("UIStroke")
		glow.Name = "Glow"
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		glow.Transparency = 1
		glow.Parent = plate
		rv.Glow = glow
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(0.5, 0.5)
		shine.Size = UDim2.fromScale(1, 1)
		shine.BackgroundColor3 = C.White
		shine.BackgroundTransparency = 0
		shine.Visible = false
		shine.ZIndex = 2
		corner(shine)
		local g = Instance.new("UIGradient")
		g.Rotation = 18
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.84),
			NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = shine
		shine.Parent = plate
		rv.Shine, rv.ShineGrad = shine, g
	end
	-- pending spinner, top right
	local pend = Instance.new("Frame")
	pend.Name = "Pending"
	pend.AnchorPoint = Vector2.new(0.5, 0.5)
	pend.Position = UDim2.fromScale(1 - 15 / ROW_W, 15 / ROW_H)
	pend.Size = UDim2.fromScale(16 / ROW_W, 16 / ROW_H)
	pend.BackgroundTransparency = 1
	pend.Visible = false
	pend.ZIndex = 20
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = pend
	corner(pend, 0.5)
	local ring = Instance.new("UIStroke")
	ring.Color = C.White
	ring.Parent = pend
	local rg = Instance.new("UIGradient")
	rg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.15), NumberSequenceKeypoint.new(1, 1) })
	rg.Parent = ring
	pend.Parent = body
	rv.Pend, rv.PendStroke = pend, ring

	local kind = row.Kind
	if kind == "Toggle" then
		self:_bindToggle(rv)
	elseif kind == "Slider" then
		self:_bindSlider(rv)
	elseif kind == "Dropdown" or kind == "Target" then
		self:_bindDropdown(rv)
	elseif kind == "Buttons" then
		self:_bindButtons(rv)
	elseif kind == "Stepper" then
		self:_bindStepper(rv)
	elseif kind == "Confirm" then
		self:_bindConfirm(rv)
	elseif kind == "Text" then
		self:_bindText(rv)
	end
	-- hover
	table.insert(self.Connections, group.MouseEnter:Connect(function()
		if rv.HoverTarget == 0 and rv.Hover < 0.05 then
			rv.ShineAt = self.T
		end
		rv.HoverTarget = 1
	end))
	table.insert(self.Connections, group.MouseLeave:Connect(function()
		rv.HoverTarget = 0
	end))
	return rv
end

function DashView:_bindToggle(rv: any)
	local body = rv.Body
	local sw = body:FindFirstChild("Switch")
	rv.Switch = sw
	rv.Off = sw and sw:FindFirstChild("Off")
	rv.On_ = sw and sw:FindFirstChild("On")
	rv.Tint = body:FindFirstChild("Tint")
	rv.Edge = body:FindFirstChild("Edge")
	if rv.Edge then
		rv.EdgeSize = rv.Edge.Size
	end
	if sw then
		local s = Instance.new("UIScale")
		s.Parent = sw
		rv.SwitchScale = s
		for _, sq in { rv.Off, rv.On_ } do
			if sq then
				local u = Instance.new("UIScale")
				u.Parent = sq
			end
		end
		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundTransparency = 1
		ring.Size = rv.On_ and rv.On_.Size or UDim2.fromScale(0.35, 0.75)
		ring.ZIndex = 10
		corner(ring, 0.3)
		local st = Instance.new("UIStroke")
		st.Color = C.On
		st.Transparency = 1
		st.Parent = ring
		local rs = Instance.new("UIScale")
		rs.Parent = ring
		ring.Parent = sw
		rv.Ring, rv.RingStroke, rv.RingScale = ring, st, rs
		-- (review fix 2026-10-14) the half pressed decides (red = off, green = on), from the press itself: a finger
		-- on a touch laptop is not the last mouse position. A gamepad's A (no press position) flips it.
		table.insert(self.Connections, sw.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				rv.PressX, rv.PressXAt = input.Position.X, os.clock()
			end
		end))
		table.insert(self.Connections, sw.Activated:Connect(function()
			local on = not rv.On
			if rv.PressX and os.clock() - rv.PressXAt < 2 and sw.AbsoluteSize.X > 0 then
				local rel = (rv.PressX - sw.AbsolutePosition.X) / sw.AbsoluteSize.X
				if rel >= 0 and rel <= 1 then
					on = rel >= 0.5
				end
			end
			rv.PressX = nil
			self:Press(rv, if on then "On" else "Off")
		end))
	end
end

function DashView:_bindSlider(rv: any)
	local s = rv.Body:FindFirstChild("Slider")
	rv.Slider = s
	rv.Track, rv.Fill, rv.Knob, rv.ValueLabel = s and s:FindFirstChild("Track"), s and s:FindFirstChild("Fill"), s and s:FindFirstChild("Knob"), s and s:FindFirstChild("Value")
	rv.Tint, rv.Edge = nil, nil
	rv.Value = rv.Row.Min <= 1 and rv.Row.Max >= 1 and 1 or rv.Row.Min
	if rv.Knob then
		local k = Instance.new("UIScale")
		k.Parent = rv.Knob
		rv.KnobScale = k
	end
	if rv.ValueLabel then
		local v = Instance.new("UIScale")
		v.Parent = rv.ValueLabel
		rv.ValueScale = v
	end
	if s then
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.45, 0.5)
		hit.Size = UDim2.fromScale(0.95, 2.2)
		hit.ZIndex = 30
		hit.NextSelectionLeft = hit -- a gamepad's D-pad left / right steps the value (PadStep) instead of moving on
		hit.NextSelectionRight = hit
		hit.Parent = s
		rv.Hit = hit
		table.insert(self.Connections, hit.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				self:_dragStart(rv, input.Position.X, input)
			end
		end))
	end
end

function DashView:_sliderFracFromX(rv: any, x: number): number
	local track = rv.Track
	if not track or track.AbsoluteSize.X <= 0 then
		return 0
	end
	return clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
end

function DashView:_dragStart(rv: any, x: number, input: InputObject?)
	-- (review fix 2026-10-14) the drag follows the finger / button that started it, not any other touch
	self.Drag = { Rv = rv, From = rv.Value, Input = input, Touch = input ~= nil and input.UserInputType == Enum.UserInputType.Touch }
	self:_dragTo(x)
end

function DashView:_dragTo(x: number)
	local d = self.Drag
	if not d then
		return
	end
	local rv = d.Rv
	local row = rv.Row
	local v = DashModel.snap(row, row.Min + self:_sliderFracFromX(rv, x) * (row.Max - row.Min))
	if math.abs(v - rv.Value) > 1e-6 then
		rv.Value = v
		rv.StepAt = self.T
	end
end

function DashView:_dragEnd()
	local d = self.Drag
	if not d then
		return
	end
	self.Drag = nil
	if math.abs(d.Rv.Value - d.From) > 1e-6 then
		d.Rv.Optimistic = self.T -- (2026-11-12, audit client_ui_meta#19) kept until the server has it (as toggles)
		rv_send(self, d.Rv, "Value", d.Rv.Value)
	end
end


function DashView:_bindDropdown(rv: any)
	local dd = rv.Body:FindFirstChild("Dropdown")
	rv.Dropdown = dd
	rv.Label = dd and dd:FindFirstChild("Label")
	rv.Arrow = dd and dd:FindFirstChild("Arrow")
	rv.ArrowK = 0
	if dd then
		local s = Instance.new("UIScale")
		s.Parent = dd
		rv.DropScale = s
		table.insert(self.Connections, dd.Activated:Connect(function()
			self:Press(rv, "Open")
		end))
	end
	if rv.Row.Kind == "Target" and rv.Plate then
		local edge = Instance.new("Frame")
		edge.Name = "TargetEdge"
		edge.AnchorPoint = Vector2.new(0.5, 0.5)
		edge.Position = UDim2.fromScale(0.5, 0.5)
		edge.Size = UDim2.fromScale(1, 1)
		edge.BackgroundTransparency = 1
		edge.ZIndex = 3
		corner(edge)
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(184, 255, 46)
		st.Transparency = 0.45
		st.Thickness = 2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st:SetAttribute("BaseThickness", 2)
		st.Parent = edge
		edge.Parent = rv.Plate
		self:_setLabel(rv, rv.Page.Target.Label)
	else
		self:_setLabel(rv, rv.Row.Placeholder or (rv.Row.First and rv.Row.First.Label) or "Pick")
	end
end

function DashView:_setLabel(rv: any, text: string)
	setText(rv.Label, text)
end

function DashView:_bindButtons(rv: any)
	local frame = rv.Body:FindFirstChild("Buttons")
	local row = rv.Row
	local n = #row.Buttons
	rv.Buttons = {}
	if not frame then
		return
	end
	-- the frame spans the whole row; the buttons line up from the right edge (x 401), like the Figma
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	local longest = 0
	for _, b in row.Buttons do
		longest = math.max(longest, #(b.LobbyLabel or b.Label))
	end
	local w = if n >= 3 then 62 elseif longest > 6 then 82 else 70
	for i = 1, 3 do
		local btn = frame:FindFirstChild("Btn" .. i)
		if btn then
			if i <= n then
				local x = 401 - n * w - (n - 1) * 8 + (i - 1) * (w + 8) + w / 2
				btn.Position = UDim2.fromScale(x / ROW_W, 0.5)
				btn.Size = UDim2.fromScale(w / ROW_W, 40 / ROW_H)
				local s = Instance.new("UIScale")
				s.Parent = btn
				setText(btn:FindFirstChild("Label"), row.Buttons[i].Label)
				rv.Buttons[i] = { Button = btn, Scale = s, Label = btn:FindFirstChild("Label"), Spec = row.Buttons[i] }
				rv.BtnAt[i] = -99
				table.insert(self.Connections, btn.Activated:Connect(function()
					self:Press(rv, "Button", i)
				end))
			else
				btn.Visible = false
			end
		end
	end
	-- the title / sub stop before the first button
	local left = 401 - n * w - (n - 1) * 8
	for _, name in { "Title", "Sub" } do
		local l = rv.Body:FindFirstChild(name)
		if l then
			local width = (left - 18 - 8) / ROW_W
			l.Size = UDim2.new(width, 0, l.Size.Y.Scale, 0)
			l.Position = UDim2.new(18 / ROW_W + width / 2, 0, l.Position.Y.Scale, 0)
			l:SetAttribute("BaseSize", l.Size)
		end
	end
end

function DashView:_bindStepper(rv: any)
	local st = rv.Body:FindFirstChild("Stepper")
	local row = rv.Row
	rv.Value = row.Default or row.Min
	rv.Stepper = st
	rv.ValueLabel = st and st:FindFirstChild("Value")
	if not st then
		return
	end
	for _, side in { "Minus", "Plus" } do
		local lab = st:FindFirstChild(side)
		local s = Instance.new("UIScale")
		if lab then
			s.Parent = lab
		end
		rv[side .. "Scale"] = s
		local hit = Instance.new("TextButton")
		hit.Name = side .. "Hit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Size = UDim2.fromScale(0.26, 1)
		hit.Position = UDim2.fromScale(if side == "Minus" then 0.12 else 0.88, 0.5)
		hit.ZIndex = 30
		hit.Parent = st
		table.insert(self.Connections, hit.Activated:Connect(function()
			self:Press(rv, side)
		end))
	end
	local vs = Instance.new("UIScale")
	if rv.ValueLabel then
		vs.Parent = rv.ValueLabel
	end
	rv.ValueScale = vs
end

function DashView:_bindConfirm(rv: any)
	local b = rv.Body:FindFirstChild("Confirm")
	rv.Confirm = b
	rv.ConfirmLabel = b and b:FindFirstChild("Label")
	setText(rv.ConfirmLabel, rv.Row.Label or "Go")
	if b then
		local s = Instance.new("UIScale")
		s.Parent = b
		rv.ConfirmScale = s
		local drain = Instance.new("Frame")
		drain.Name = "Drain"
		drain.AnchorPoint = Vector2.new(0, 1)
		drain.Position = UDim2.fromScale(0, 1)
		drain.Size = UDim2.fromScale(0, 0.1)
		drain.BackgroundColor3 = C.White
		drain.BackgroundTransparency = 0.25
		drain.BorderSizePixel = 0
		drain.ZIndex = 5
		drain.Parent = b
		rv.Drain = drain
		table.insert(self.Connections, b.Activated:Connect(function()
			self:Press(rv, "Confirm")
		end))
	end
end

function DashView:_bindText(rv: any)
	local input = rv.Body:FindFirstChild("Input")
	local send = rv.Body:FindFirstChild("Send")
	local ph = input and input:FindFirstChild("Placeholder")
	if input and ph then
		local box = Instance.new("TextBox")
		box.Name = "Box"
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromScale(0.9, ph.Size.Y.Scale)
		box.BackgroundTransparency = 1
		box.Font = ph.Font
		box.TextScaled = true
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.TextColor3 = Color3.fromRGB(20, 20, 30)
		box.PlaceholderColor3 = Color3.fromRGB(139, 139, 139)
		box.PlaceholderText = rv.Row.Placeholder or ""
		box.ClearTextOnFocus = false
		box.Text = ""
		box.ZIndex = 5
		box.Parent = input
		ph.Visible = false
		rv.Box = box
		table.insert(self.Connections, box.FocusLost:Connect(function(enter: boolean)
			if rv.Row.Store then
				rv.Page.Stored[rv.Row.Store] = box.Text
			elseif enter and box.Text ~= "" then
				self:Press(rv, "Send")
			end
		end))
	end
	if send then
		if rv.Row.Store then
			send.Visible = false
			if input then
				input.Size = UDim2.fromScale((401 - 176) / ROW_W, input.Size.Y.Scale)
				input.Position = UDim2.fromScale((176 + (401 - 176) / 2) / ROW_W, 0.5)
			end
		else
			local s = Instance.new("UIScale")
			s.Parent = send
			rv.SendScale = s
			table.insert(self.Connections, send.Activated:Connect(function()
				self:Press(rv, "Send")
			end))
		end
	end
end

------------------------------------------------------------------------------------------------ actions
-- Every click lands here (the DevBridge and specs call it too). what: On | Off | Open | Button | Minus | Plus
-- | Confirm | Send | Pick
function DashView:Press(rv: any, what: string, index: any?)
	local t = self.T
	local row = rv.Row
	if what == "On" or what == "Off" then
		local on = what == "On"
		rv.FlipAt = t
		if rv.On == on then
			rv.Nudge = true
			return
		end
		rv.Nudge = false
		rv.On = on
		rv.Optimistic = t
		rv_send(self, rv, "Toggle", on)
	elseif what == "Open" then
		rv.PressAt = t
		self:_openList(rv)
	elseif what == "Pick" then
		self:_pick(rv, index)
	elseif what == "Button" then
		rv.BtnAt[index] = t
		local b = rv.Buttons[index]
		if b then
			-- (review fix 2026-10-14) a Mass button (Splat, Give Coins) aimed at a group asks "Sure?" first
			local target = rv.Page.Target
			if b.Spec.Mass and target and target.Kind == "Group" and (rv.BtnArmed ~= index or t - rv.BtnArmedAt > M.Confirm) then
				rv.BtnArmed, rv.BtnArmedAt = index, t
				return
			end
			rv.BtnArmed = nil
			rv_send(self, rv, "Button", b.Spec)
		end
	elseif what == "Minus" or what == "Plus" then
		rv.SideAt[what] = t
		rv.StepAt = t
		rv.Value = clamp(rv.Value + (if what == "Plus" then row.Step else -row.Step), row.Min, row.Max)
		rv.StepToken = (rv.StepToken or 0) + 1
		local token = rv.StepToken
		rv.SendAfter = { At = t + M.Stepper, Token = token }
	elseif what == "Confirm" then
		rv.PressAt = t
		if rv.ArmedAt < 0 or t - rv.ArmedAt > M.Confirm then
			rv.ArmedAt = t
			return
		end
		rv.ArmedAt = -99
		rv_send(self, rv, "Send", nil)
	elseif what == "Send" then
		local text = rv.Box and rv.Box.Text or ""
		rv.PressAt = t
		rv_send(self, rv, "Text", text)
	elseif what == "Value" then
		rv.Value = DashModel.snap(row, tonumber(index) or rv.Value)
		rv.StepAt = t
		rv_send(self, rv, "Value", rv.Value)
	end
end

function DashView:Pending(rv: any, on: boolean)
	if rv then
		rv.PendAt = if on then self.T else -99
	end
end

function DashView:Answer(rv: any, ok: boolean, text: string, lines: { string }?, silent: boolean?)
	if rv then
		rv.PendAt = -99
		if ok then
			rv.OkAt = self.T
		else
			rv.ErrAt = self.T
			if rv.Row.Kind == "Toggle" and rv.Optimistic then
				rv.On = not rv.On -- the server said no: the switch goes back
			end
		end
		rv.Optimistic = nil
	end
	if not silent then -- silent: the controller showed it on the "\" bar's toast (the panel is closed)
		self:Toast(text, ok, lines)
	end
end

------------------------------------------------------------------------------------------------ dropdown list
-- remove a list right away (a new one replaces it, or the panel closes)
function DashView:_killList()
	local l = self.List
	if l then
		if l.Catcher then
			l.CatcherConn:Disconnect()
			l.Catcher:Destroy()
		end
		if l.Frame then
			l.Frame:Destroy()
		end
		self.List = nil
	end
end

function DashView:_openList(rv: any)
	self:_killList()
	local opts = self.Hooks.Options(rv)
	local tpl = self.Board:FindFirstChild("DropList")
	if not tpl or not rv.Dropdown then
		return
	end
	local list = tpl:Clone()
	list.Name = "OpenList"
	list.Visible = true
	list.ZIndex = 50
	list.ClipsDescendants = true
	local header = list:FindFirstChild("Header")
	local item = list:FindFirstChild("Item")
	local hoverTpl = list:FindFirstChild("ItemHover")
	if hoverTpl then
		hoverTpl:Destroy()
	end
	if header then
		header.Parent = nil
	end
	if item then
		item.Parent = nil
	end
	-- geometry in design px, then board scale
	local count, px = 0, 6
	local items = {}
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Items"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AnchorPoint = Vector2.new(0.5, 0)
	scroll.Position = UDim2.fromScale(0.5, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(120, 120, 130)
	scroll.ZIndex = 51
	scroll.Parent = list
	local current = rv.Value
	for i, o in opts do
		local h = if o.Header then 24 else 34
		local part = if o.Header then (header and header:Clone()) else (item and item:Clone())
		if part then
			part.Name = if o.Header then "Header" .. i else "Item" .. i
			part.AnchorPoint = Vector2.new(0.5, 0.5)
			part.ZIndex = 52
			if o.Header then
				setText(part, string.upper(o.Label))
			else
				setText(part:FindFirstChild("ItemName"), o.Label)
				local thumb = part:FindFirstChild("Thumb")
				if thumb then
					thumb.Visible = false
				end
				local name = part:FindFirstChild("ItemName")
				if name then
					name.Position = UDim2.fromScale((14 + 160 / 2) / 250, name.Position.Y.Scale)
					name.Size = UDim2.fromScale(160 / 250, name.Size.Y.Scale)
				end
				local dot = part:FindFirstChild("Current")
				if dot then
					dot.Visible = (current ~= nil and o.Value == current)
				end
				part.BackgroundColor3 = Config.Colors.Lime
				part.BackgroundTransparency = 1
				-- (review fix 2026-10-14) not kept in self.Connections: they end with the list frame
				part.Activated:Connect(function()
					self:Press(rv, "Pick", i)
				end)
				part.MouseEnter:Connect(function()
					if self.List then
						self.List.Hover = i
					end
				end)
				part.SelectionGained:Connect(function()
					if self.List then
						self.List.Hover = i
					end
				end)
			end
			part:SetAttribute("Y", px + h / 2)
			part:SetAttribute("H", h)
			part.Parent = scroll
			table.insert(items, { Part = part, Index = i, Option = o })
		end
		px += h
		count += 1
	end
	local full = px + 6
	local shown = math.min(full, 12 * 34 + 12)
	-- place the list under the box, right edges lined up, in board scale
	local boardAbs, boardSize = self.Board.AbsolutePosition, self.Board.AbsoluteSize
	local box = rv.Dropdown
	local k = boardSize.Y / DESIGN_H
	local w = 250
	local right = (box.AbsolutePosition.X + box.AbsoluteSize.X - boardAbs.X) / k
	local top = (box.AbsolutePosition.Y + box.AbsoluteSize.Y - boardAbs.Y) / k + 6
	local left = math.min(right - w, 1920 - w - 20)
	if top + shown > 1060 then
		top = math.max(20, (box.AbsolutePosition.Y - boardAbs.Y) / k - 6 - shown)
	end
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.fromScale((left + w / 2) / 1920, top / DESIGN_H)
	list.Size = UDim2.fromScale(w / 1920, shown / DESIGN_H)
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.CanvasSize = UDim2.fromScale(1, full / shown)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	for _, it in items do
		local y, h = it.Part:GetAttribute("Y"), it.Part:GetAttribute("H")
		it.Part.Position = UDim2.fromScale(0.5, y / full)
		it.Part.Size = UDim2.fromScale(if it.Option.Header then 222 / 250 else 1, h / full)
	end
	list.Parent = self.Board
	-- a full-screen catcher behind the list closes it
	local catcher = Instance.new("TextButton")
	catcher.Name = "ListCatcher"
	catcher.Text = ""
	catcher.BackgroundTransparency = 1
	catcher.AnchorPoint = Vector2.new(0.5, 0.5)
	catcher.Position = UDim2.fromScale(0.5, 0.5)
	catcher.Size = UDim2.fromScale(3, 3)
	catcher.ZIndex = 49
	catcher.Parent = self.Board
	local closeConn = catcher.Activated:Connect(function()
		self:_closeList()
	end)
	self.List = { Rv = rv, Frame = list, Items = items, Options = opts, At = self.T, CloseAt = nil, Hover = nil, Catcher = catcher,
		CatcherConn = closeConn, Height = shown }
	if padActive() then
		for _, it in items do
			if not it.Option.Header and it.Part:IsA("GuiButton") then
				GuiService.SelectedObject = it.Part
				break
			end
		end
	end
end

function DashView:_closeList()
	local l = self.List
	if l and l.CloseAt == nil then
		l.CloseAt = self.T
		if l.Catcher then
			l.CatcherConn:Disconnect()
			l.Catcher:Destroy()
			l.Catcher = nil
		end
	end
end

function DashView:_pick(rv: any, index: number)
	local l = self.List
	if not l or l.Rv ~= rv then
		return
	end
	local o = l.Options[index]
	if not o or o.Header then
		return
	end
	l.Flash, l.FlashAt = index, self.T
	local t = self.T
	rv.PickAt = t + 0.12
	rv.PickLabel = o.Label
	l.CloseAt = t + 0.12
	if l.Catcher then
		l.CatcherConn:Disconnect()
		l.Catcher:Destroy()
		l.Catcher = nil
	end
	if rv.Row.Kind == "Target" then
		rv.Page.Target = DashModel.targetFrom(o, Players.LocalPlayer and Players.LocalPlayer.UserId)
		rv.Value = o.Value
		rv.OkAt = t + 0.12
		return
	end
	rv.Value = o.Value
	if rv.Row.Store then
		rv.Page.Stored[rv.Row.Store] = o.Wire
		rv.OkAt = t + 0.12
		return
	end
	rv_send(self, rv, "Pick", o)
end

------------------------------------------------------------------------------------------------ toasts
function DashView:Toast(text: string, ok: boolean, lines: { string }?)
	local tpl = self.Board:FindFirstChild("Toast")
	if not tpl or text == "" then
		return
	end
	local t = tpl:Clone()
	t.Name = "LiveToast"
	t.Visible = true
	t.ZIndex = 40
	local msg = t:FindFirstChild("Message")
	local icon = t:FindFirstChild("Icon")
	local body = text
	local extra = 0
	if lines and #lines > 0 then
		local shown = {}
		for i = 1, math.min(#lines, 6) do
			table.insert(shown, lines[i])
		end
		body = text .. "\n" .. table.concat(shown, "\n")
		extra = #shown
	end
	-- width from the text (design px, Fredoka One at the toast's 22 px), height grows per line
	local widest = 0
	for line in string.gmatch(body, "[^\n]+") do
		local size = TextService:GetTextSize(line, 22, Enum.Font.FredokaOne, Vector2.new(4000, 100))
		widest = math.max(widest, size.X)
	end
	local w = math.clamp(50 + widest + 24, 160, 900)
	local h = 46 + extra * 24
	t.Size = UDim2.fromScale(w / 1920, h / DESIGN_H)
	if msg then
		msg.Text = body
		msg.TextWrapped = extra > 0
		msg.TextScaled = true
		msg.TextYAlignment = if extra > 0 then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
		msg.Size = UDim2.fromScale((w - 50 - 16) / w, if extra > 0 then (h - 16) / h else msg.Size.Y.Scale)
		msg.Position = UDim2.fromScale((50 + (w - 50 - 16) / 2) / w, 0.5)
	end
	if icon then
		icon.Size = UDim2.fromScale(31 / w, 31 / h)
		icon.Position = UDim2.fromScale(23.5 / w, if extra > 0 then 23 / h else 0.5)
		icon.BackgroundColor3 = if ok then C.On else C.Off
		local tick = icon:FindFirstChild("Tick")
		if tick then
			tick.Visible = ok
		end
		if not ok then
			local x = Instance.new("TextLabel")
			x.Name = "Cross"
			x.Text = "✕"
			x.Font = Enum.Font.FredokaOne
			x.TextScaled = true
			x.TextColor3 = C.White
			x.BackgroundTransparency = 1
			x.AnchorPoint = Vector2.new(0.5, 0.5)
			x.Position = UDim2.fromScale(0.5, 0.5)
			x.Size = UDim2.fromScale(0.6, 0.6)
			x.Parent = icon
		end
	end
	local scale = Instance.new("UIScale")
	scale.Parent = t
	t.Parent = self.Board
	table.insert(self.Toasts, 1, { Frame = t, Scale = scale, At = self.T, Y = 724 + 18, H = h })
end

------------------------------------------------------------------------------------------------ open / close / pages
function DashView:Open(how: string?)
	if self.OpenState then
		return
	end
	self.OpenState = true
	self.OpenAt = self.T
	self.Gui.Enabled = true
	local pv = self.Pages[self.Page]
	if pv then
		pv.Frame.Visible = true
	end
	if padActive() then
		self:SelectFirst()
	end
end

-- (review fix 2026-10-14) gamepad: the current page's first control gets the selection
function DashView:SelectFirst()
	local pv = self.Pages[self.Page]
	for _, rv in (pv and pv.Rows) or {} do
		local b = rv.Switch or rv.Hit or rv.Dropdown or rv.Confirm or rv.Box
			or (rv.Buttons and rv.Buttons[1] and rv.Buttons[1].Button)
			or (rv.Stepper and rv.Stepper:FindFirstChild("PlusHit"))
		if b and b:IsA("GuiObject") then
			GuiService.SelectedObject = b
			return
		end
	end
end

-- (review fix 2026-10-14) gamepad D-pad left / right on a selected slider: one step, sent after a short pause
function DashView:PadStep(dir: number): boolean
	local sel = GuiService.SelectedObject
	local pv = self.Pages[self.Page]
	if sel == nil or pv == nil or not self.OpenState then
		return false
	end
	for _, rv in pv.Rows do
		if rv.Hit == sel then
			local row = rv.Row
			local v = DashModel.snap(row, rv.Value + dir * (row.Step or 0.25))
			if math.abs(v - rv.Value) > 1e-6 then
				rv.Value = v
				rv.StepAt = self.T
				-- (2026-11-12, audit client_ui_meta#19) the per-frame sync wrote the old value back before the send
				rv.Optimistic = self.T
				rv.StepToken = (rv.StepToken or 0) + 1
				rv.SendAfter = { At = self.T + M.Stepper, Token = rv.StepToken }
			end
			return true
		end
	end
	return false
end

-- (review fix 2026-10-14) gamepad B: an open list closes first; true when it did
function DashView:Back(): boolean
	if self.List and self.List.CloseAt == nil then
		self:_closeList()
		return true
	end
	return false
end

function DashView:Close()
	if not self.OpenState then
		return
	end
	self.OpenState = false
	self.CloseAt = self.T
	self:_killList()
	self.Drag = nil
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.Gui) then
		GuiService.SelectedObject = nil
	end
	for _, pv in self.Pages do
		for _, rv in pv.Rows do
			if rv.Box and rv.Box:IsFocused() then
				rv.Box:ReleaseFocus()
			end
		end
	end
end

function DashView:IsOpen(): boolean
	return self.OpenState
end

function DashView:SetPage(id: string)
	if id == self.Page or not self.Pages[id] then
		return
	end
	self:_closeList()
	self.PrevPage = self.Page
	self.Page = id
	self.PageAt = self.T
	self.Pages[id].Frame.Visible = true
end

function DashView:Find(pageId: string, title: string): any
	local pv = self.Pages[pageId]
	for _, rv in (pv and pv.Rows) or {} do
		if rv.Row.Title == title then
			return rv
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------ step
function DashView:_amount(t: number): number
	if self.OpenState then
		return outCubic(clamp((t - self.OpenAt) / M.Scrim.Fade, 0, 1))
	end
	return 1 - outCubic(clamp((t - self.CloseAt) / 0.22, 0, 1))
end

function DashView:Step(dt: number)
	self.T += dt
	local t = self.T
	local amt = self:_amount(t)
	local lobby = self.Hooks.Lobby()
	local visible = self.OpenState or t - self.CloseAt < M.Close.Hide
	if self.Gui.Enabled ~= visible then
		self.Gui.Enabled = visible
	end
	if not visible then
		self:_blur(0)
		return
	end
	local k = self.Board.AbsoluteSize.Y / DESIGN_H
	self.K = k
	self.Scrim.BackgroundTransparency = 1 - (if lobby then M.Scrim.Lobby else M.Scrim.Match) * amt
	self:_blur(if lobby then 6 * amt else 0)
	-- drag follows the pointer (a touch drag follows its own finger through InputChanged)
	if self.Drag and not self.Drag.Touch then
		self:_dragTo(UserInputService:GetMouseLocation().X)
	end
	self:_stepRail(t, dt, amt)
	for _, pv in self.Pages do
		local active = pv.Id == self.Page
		local leaving = pv.Id == self.PrevPage and t - self.PageAt < M.Page.Out + 0.3
		pv.Frame.Visible = active or leaving
		if active or leaving then
			for _, rv in pv.Rows do
				self:_stepRow(rv, t, dt, lobby, k)
			end
		end
	end
	self:_stepList(t)
	self:_stepToasts(t, dt)
end

-- the lobby world blurs behind the panel (PLAN §6); a match never blurs
function DashView:_blur(size: number)
	local blur = self.BlurEffect
	if blur == nil or blur.Parent == nil then
		if size <= 0.01 then
			return
		end
		blur = Instance.new("BlurEffect")
		blur.Name = "AdminDashboardBlur"
		blur.Parent = game:GetService("Lighting")
		self.BlurEffect = blur
	end
	blur.Size = size
	blur.Enabled = size > 0.01
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#28) a frame's text labels / images / icon frames, collected once and
-- again only after a descendant was added or removed (GetDescendants every frame before); the writes are the same
local function partsOf(holder: any, key: string, root: Instance): any
	local parts = holder[key]
	if parts == nil or parts.Root ~= root then
		if parts ~= nil then
			parts.Added:Disconnect()
			parts.Removing:Disconnect()
		end
		local fresh: any = { Root = root, Dirty = true, Labels = {}, Images = {}, Caps = {}, Icons = {} }
		fresh.Added = root.DescendantAdded:Connect(function()
			fresh.Dirty = true
		end)
		fresh.Removing = root.DescendantRemoving:Connect(function()
			fresh.Dirty = true
		end)
		holder[key] = fresh
		parts = fresh
	end
	if parts.Dirty then
		parts.Dirty = false
		table.clear(parts.Labels)
		table.clear(parts.Images)
		table.clear(parts.Caps)
		table.clear(parts.Icons)
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") then
				table.insert(parts.Labels, d)
			elseif d:IsA("ImageLabel") then
				table.insert(parts.Images, d)
			elseif d:IsA("Frame") then
				if d.Name == "Keycap" then
					table.insert(parts.Caps, d)
				elseif d.Name == "Icon" then
					table.insert(parts.Icons, d)
				end
			end
		end
	end
	return parts
end

function DashView:_stepRail(t: number, dt: number, amt: number)
	for i, tab in self.Tabs do
		local s, a = 1, amt
		if self.OpenState then
			local d = t - self.OpenAt - (i - 1) * M.Rail.Stagger
			s, a = land(d, M.Rail.From, M.Rail.Peak, M.Rail.Hit, M.Rail.Settle)
		else
			s, a = dry(t - self.CloseAt - (5 - i) * 0.015, 0.18, 0.85)
		end
		tab.Scale.Scale = s
		tab.PlateScale.Scale = s
		local on = tab.Id == self.Page
		local color = if on then C.Black else C.White
		local icon = tab.Button:FindFirstChild("Icon")
		local label = tab.Button:FindFirstChild("Label")
		if icon then
			icon.ImageColor3 = color
			icon.ImageTransparency = 1 - a
		end
		if label then
			label.TextColor3 = color
			label.TextTransparency = 1 - a
		end
		if tab.Plate then
			tab.Plate.BackgroundTransparency = 1 - 0.8 * a
		end
	end
	-- the white highlight slides to the active tab and stretches while it moves
	local idx = 1
	for i, page in Config.Pages do
		if page.Id == self.Page then
			idx = i
		end
	end
	local target = self:_tabY(idx)
	self.HlY = ease(self.HlY, target, dt, 0.12)
	local moving = math.abs(target - self.HlY) * 607
	if self.Highlight then
		self.Highlight.Position = UDim2.fromScale(0.5, self.HlY)
		self.Highlight.Size = UDim2.fromScale(1 - math.min(0.08, moving / 600), (68 / 607) * (1 + math.min(0.12, moving / 400)))
		self.Highlight.BackgroundTransparency = 1 - amt
	end
	local close = self.Rail:FindFirstChild("CloseBtn")
	if close then
		local s, a = 1, amt
		if self.OpenState then
			s, a = land(t - self.OpenAt - 0.2, 0, 1.15, 0.06, 0.08)
		end
		self.CloseScale.Scale = s
		local plate = close:FindFirstChild("Plate")
		if plate then
			plate.BackgroundTransparency = 1 - 0.8 * a
		end
		local parts = partsOf(self, "CloseParts", close) -- (2026-11-13, round 4 perf, audit client_ui_meta#28)
		for _, d in parts.Labels do
			d.TextTransparency = 1 - a
		end
		for _, d in parts.Caps do
			d.BackgroundTransparency = 1 - a
		end
	end
end

function DashView:_rowEntrance(rv: any, t: number): (number, number, number, number)
	-- -> scale, alpha, dx (design px), rotation
	local row = rv.Row
	if self.OpenState then
		local d = M.Open.First + row.Row * M.Open.RowDelay + row.Col * M.Open.ColDelay
		local age = t - self.OpenAt - d
		local s, a = land(age, M.Open.From, M.Open.Peak, M.Open.Hit, M.Open.Settle)
		local u = outCubic(clamp(age / M.Open.SlideTime, 0, 1))
		local sign = if row.Col == 0 then -1 else 1
		local rot = if age < M.Open.Hit then 4 * sign * (1 - age / M.Open.Hit) * 0.5 else 0
		return s, a, sign * M.Open.Slide * (1 - u), rot
	end
	local d = (7 - row.Row) * M.Close.RowDelay + (1 - row.Col) * M.Close.ColDelay
	local s, a = dry(t - self.CloseAt - d, M.Close.Time, M.Close.Scale)
	return s, a, 0, 0
end

function DashView:_pageFlip(rv: any, t: number): (number, number)
	-- -> scale, alpha (multiplied with the entrance)
	local age = t - self.PageAt
	if rv.Page.Id == self.PrevPage and age < M.Page.Out + 0.3 then
		local u = clamp((age - rv.Row.Row * 0.018) / M.Page.Out, 0, 1)
		return 1 - 0.1 * outCubic(u), 1 - u
	end
	if rv.Page.Id == self.Page and age < 0.8 then
		local u = clamp((age - M.Page.Gap - rv.Row.Row * M.Page.RowDelay - rv.Row.Col * 0.03) / M.Page.In, 0, 1)
		return lerp(0.9, 1, outBack(u, 2.2)), clamp(u * 3, 0, 1)
	end
	return 1, 1
end

function DashView:_stepRow(rv: any, t: number, dt: number, lobby: boolean, k: number)
	local row = rv.Row
	local s, a, dx, rot = self:_rowEntrance(rv, t)
	local fs, fa = self:_pageFlip(rv, t)
	rv.Hover = ease(rv.Hover, if self.OpenState then rv.HoverTarget else 0, dt, if rv.HoverTarget > rv.Hover then M.Hover.In else M.Hover.Out)
	local h = rv.Hover
	local eu = (t - rv.ErrAt) / M.Shake.Time
	if eu >= 0 and eu < 1 then
		dx += M.Shake.Px * math.sin(eu * math.pi * 2 * M.Shake.Swings) * (1 - eu)
	end
	local slot = self.Slots[row.Col][row.Row]
	rv.Group.Position = UDim2.new(slot.Position.X.Scale + dx / GRID_W, 0, slot.Position.Y.Scale - (M.Hover.Lift * h) / GRID_H, 0)
	rv.Group.Rotation = rot
	rv.Scale.Scale = s * fs * (1 + M.Hover.Scale * h)
	rv.Group.GroupTransparency = 1 - clamp(a * fa, 0, 1)
	if row.Kind == "Empty" then
		return
	end
	-- the edge: hover white, OK green, refused red
	local glow = rv.Glow
	if glow then
		local ok, er = (t - rv.OkAt) / M.Flash, (t - rv.ErrAt) / (M.Flash + 0.05)
		local color, alpha, thick = C.White, 0.28 * h, 2 * h
		if ok >= 0 and ok < 1 then
			color, alpha, thick = C.On, 0.95 * (1 - ok) ^ 2, 3
		end
		if er >= 0 and er < 1 then
			color, alpha, thick = C.Off, 0.95 * (1 - er) ^ 2, 3
		end
		glow.Color = color
		glow.Transparency = 1 - alpha
		glow.Thickness = math.max(0.01, thick * k)
	end
	-- the shine sweeps once per hover
	if rv.Shine then
		local su = (t - rv.ShineAt) / M.Hover.Shine
		local on = su >= 0 and su < 1
		rv.Shine.Visible = on
		if on then
			rv.ShineGrad.Offset = Vector2.new(lerp(-1, 1, outCubic(su)), 0)
		end
	end
	-- pending spinner
	local pending = rv.PendAt >= 0
	rv.Pend.Visible = pending
	if pending then
		rv.Pend.Rotation = ((t - rv.PendAt) * 900) % 360
		rv.PendStroke.Thickness = 3 * k
	end
	local kind = row.Kind
	if kind == "Toggle" then
		self:_stepToggle(rv, t, dt, k)
	elseif kind == "Slider" then
		if rv.SendAfter and t >= rv.SendAfter.At then
			local s2 = rv.SendAfter
			rv.SendAfter = nil
			if s2.Token == rv.StepToken then
				rv.Optimistic = self.T -- (audit client_ui_meta#19) from the send on, until the server answers
				rv_send(self, rv, "Value", rv.Value)
			end
		end
		self:_stepSlider(rv, t, dt)
	elseif kind == "Dropdown" or kind == "Target" then
		self:_stepDropdown(rv, t, dt)
	elseif kind == "Buttons" then
		if rv.BtnArmed and t - rv.BtnArmedAt > M.Confirm then
			rv.BtnArmed = nil
		end
		for i, b in rv.Buttons do
			local armed = rv.BtnArmed == i
			b.Scale.Scale = press(t - (rv.BtnAt[i] or -99)) * (if armed then 1 + 0.03 * math.sin((t - rv.BtnArmedAt) * 10) else 1)
			local dim = lobby and rv.Page.Id == "Powers" and b.Spec.Body == true
			b.Button.BackgroundTransparency = if dim then 0.65 else 0
			if b.BaseColor == nil then
				b.BaseColor = b.Button.BackgroundColor3
			end
			b.Button.BackgroundColor3 = if armed then C.Off else b.BaseColor
			if b.Label then
				b.Label.TextTransparency = if dim then 0.45 else 0
				setText(b.Label, if armed then "Sure?" elseif lobby and b.Spec.LobbyLabel then b.Spec.LobbyLabel else b.Spec.Label)
			end
		end
	elseif kind == "Stepper" then
		if rv.SendAfter and t >= rv.SendAfter.At then
			local s2 = rv.SendAfter
			rv.SendAfter = nil
			if s2.Token == rv.StepToken then
				rv_send(self, rv, "Value", rv.Value)
			end
		end
		setText(rv.ValueLabel, DashModel.formatValue(row, rv.Value))
		rv.ValueScale.Scale = punch(t - rv.StepAt, 1.22)
		rv.MinusScale.Scale = press(t - rv.SideAt.Minus)
		rv.PlusScale.Scale = press(t - rv.SideAt.Plus)
	elseif kind == "Confirm" then
		local armed = rv.ArmedAt >= 0 and t - rv.ArmedAt < M.Confirm
		if rv.Confirm then
			rv.Confirm.BackgroundColor3 = if armed then C.Off else C.White
			setText(rv.ConfirmLabel, if armed then "Sure?" else (row.Label or "Go"))
			if rv.ConfirmLabel then
				rv.ConfirmLabel.TextColor3 = if armed then C.White else C.Black
			end
			rv.Drain.Size = UDim2.fromScale(if armed then 1 - (t - rv.ArmedAt) / M.Confirm else 0, 0.1)
			local wob = if armed then 1 + 0.03 * math.sin((t - rv.ArmedAt) * 10) else 1
			rv.ConfirmScale.Scale = press(t - rv.PressAt) * wob
		end
	elseif kind == "Text" then
		if rv.SendScale then
			rv.SendScale.Scale = press(t - rv.PressAt)
		end
	end
end

function DashView:_stepToggle(rv: any, t: number, dt: number, k: number)
	rv.OnK = ease(rv.OnK, if rv.On then 1 else 0, dt, M.State)
	local on = rv.OnK
	local age = t - rv.FlipAt
	if rv.SwitchScale then
		rv.SwitchScale.Scale = press(age)
	end
	local popOff = if not rv.On and not rv.Nudge then punch(age, 1.2) else 1
	local popOn = if rv.On and not rv.Nudge then punch(age, 1.2) else 1
	if rv.Off then
		rv.Off.BackgroundTransparency = 1 - (0.25 + 0.75 * (1 - on))
		rv.Off.UIScale.Scale = (0.8 + 0.2 * (1 - on)) * popOff
	end
	if rv.On_ then
		rv.On_.BackgroundTransparency = 1 - (0.25 + 0.75 * on)
		rv.On_.UIScale.Scale = (0.8 + 0.2 * on) * popOn
	end
	if rv.Ring then
		local bs, ba = 1, 0
		if not rv.Nudge then
			bs, ba = burst(age)
		end
		local sq = if rv.On then rv.On_ else rv.Off
		if sq then
			rv.Ring.Position = sq.Position
		end
		rv.RingStroke.Color = if rv.On then C.On else C.Off
		rv.RingStroke.Transparency = 1 - ba
		rv.RingStroke.Thickness = 3 * k
		rv.RingScale.Scale = 0.9 + 1.3 * (bs - 0.35)
	end
	if rv.Edge and rv.EdgeSize then
		rv.Edge.Size = UDim2.new(rv.EdgeSize.X.Scale, 0, rv.EdgeSize.Y.Scale * on, 0)
		rv.Edge.BackgroundTransparency = if on < 0.01 then 1 else 0
	end
	if rv.Tint then
		rv.Tint.BackgroundTransparency = 1 - on
	end
end

function DashView:_stepSlider(rv: any, t: number, dt: number)
	local row = rv.Row
	local frac = (rv.Value - row.Min) / (row.Max - row.Min)
	rv.Frac = ease(rv.Frac, frac, dt, 0.07)
	rv.DragK = ease(rv.DragK, if self.Drag and self.Drag.Rv == rv then 1 else 0, dt, 0.1)
	local track = rv.Track
	if track and rv.Fill and rv.Knob then
		local left = track.Position.X.Scale - track.Size.X.Scale / 2
		local w = math.max(track.Size.X.Scale * rv.Frac, 7 / 371)
		rv.Fill.Size = UDim2.new(w, 0, rv.Fill.Size.Y.Scale, 0)
		rv.Fill.Position = UDim2.new(left + w / 2, 0, rv.Fill.Position.Y.Scale, 0)
		rv.Knob.Position = UDim2.new(left + track.Size.X.Scale * rv.Frac, 0, rv.Knob.Position.Y.Scale, 0)
		rv.KnobScale.Scale = 1 + 0.5 * rv.DragK
	end
	if rv.ValueLabel then
		setText(rv.ValueLabel, DashModel.formatValue(row, rv.Value))
		rv.ValueLabel.TextColor3 = if math.abs(rv.Value - 1) > 1e-6 then C.Lime else C.White
		rv.ValueScale.Scale = punch(t - rv.StepAt, 1.28)
	end
end

function DashView:_stepDropdown(rv: any, t: number, dt: number)
	local open = self.List ~= nil and self.List.Rv == rv and self.List.CloseAt == nil
	rv.ArrowK = ease(rv.ArrowK, if open then 1 else 0, dt, 0.12)
	if rv.Arrow then
		rv.Arrow.Rotation = 180 * rv.ArrowK
	end
	if rv.DropScale then
		rv.DropScale.Scale = press(t - rv.PressAt)
	end
	if rv.Label then
		local u = (t - rv.PickAt) / M.Dropdown.Flip
		if u >= 0 and u < 1 then
			rv.Label.TextTransparency = math.abs(math.cos(math.pi * u)) < 0.5 and 1 - math.abs(math.cos(math.pi * u)) * 2 or 0
			if u >= 0.5 and rv.PickLabel then
				setText(rv.Label, rv.PickLabel)
			end
		else
			rv.Label.TextTransparency = 0
			if u >= 1 and rv.PickLabel then
				setText(rv.Label, rv.PickLabel)
				rv.PickLabel = nil
			end
		end
	end
end

function DashView:_stepList(t: number)
	local l = self.List
	if not l then
		return
	end
	local frame = l.Frame
	local sy, a
	if l.CloseAt and t >= l.CloseAt then
		local v = clamp((t - l.CloseAt) / M.Dropdown.Fold, 0, 1)
		sy, a = 1 - 0.9 * outCubic(v), 1 - v
		if v >= 1 then
			frame:Destroy()
			self.List = nil
			if padActive() and l.Rv.Dropdown and self.OpenState then
				GuiService.SelectedObject = l.Rv.Dropdown
			end
			return
		end
	else
		local u = clamp((t - l.At) / M.Dropdown.Unfold, 0, 1)
		sy, a = 0.25 + 0.75 * outBack(u, 1.6), clamp(u / 0.3, 0, 1)
	end
	frame.Size = UDim2.fromScale(250 / 1920, (l.Height / DESIGN_H) * math.max(0.05, sy))
	frame.BackgroundTransparency = 1 - a
	for _, it in l.Items do
		local ui = clamp((t - l.At - 0.04 - M.Dropdown.Stagger * it.Index) / 0.16, 0, 1)
		local alpha = ui * a
		local part = it.Part
		if it.Option.Header then
			part.TextTransparency = 1 - alpha
		else
			local name = part:FindFirstChild("ItemName")
			if name then
				name.TextTransparency = 1 - alpha
			end
			local dot = part:FindFirstChild("Current")
			if dot and dot.Visible then
				dot.BackgroundTransparency = 1 - alpha
			end
			local flash = l.Flash == it.Index and l.FlashAt and t - l.FlashAt < 0.16
			if flash then
				part.BackgroundColor3 = C.On
				part.BackgroundTransparency = 0
			elseif l.Hover == it.Index and l.Flash == nil then
				part.BackgroundColor3 = C.Lime
				part.BackgroundTransparency = 1 - alpha
			else
				part.BackgroundTransparency = 1
			end
		end
	end
end

function DashView:_stepToasts(t: number, dt: number)
	local keep = {}
	for i, toast in self.Toasts do
		local age = t - toast.At
		if age > M.Toast.Life + M.Toast.Out or i > M.Toast.Max + 1 then
			toast.Frame:Destroy()
		else
			table.insert(keep, toast)
		end
	end
	self.Toasts = keep
	local y = 724
	for i, toast in self.Toasts do
		local target = y + toast.H / 2 - 23
		toast.Y = ease(toast.Y, target, dt, 0.12)
		y += toast.H + 8
		local age = t - toast.At
		local a = if age < M.Toast.In then age / M.Toast.In
			elseif age > M.Toast.Life then math.max(0, 1 - (age - M.Toast.Life) / M.Toast.Out)
			else 1
		if i > M.Toast.Max then
			a = 0
		end
		toast.Frame.Position = UDim2.fromScale(0.5, toast.Y / DESIGN_H)
		toast.Frame.BackgroundTransparency = 1 - 0.92 * a
		toast.Scale.Scale = if age < M.Toast.In then 0.92 + 0.08 * outBack(age / M.Toast.In) else 1
		local parts = partsOf(toast, "Parts", toast.Frame) -- (2026-11-13, round 4 perf, audit client_ui_meta#28)
		for _, d in parts.Labels do
			d.TextTransparency = 1 - a
		end
		for _, d in parts.Images do
			d.ImageTransparency = 1 - a
		end
		for _, d in parts.Icons do
			d.BackgroundTransparency = 1 - a
		end
	end
end

------------------------------------------------------------------------------------------------ state from the server
-- The controller calls this every frame with what the attributes say; optimistic toggles keep their value until
-- the server answers (or 1.5 s pass).
function DashView:SyncState(rv: any, value: any)
	local row = rv.Row
	if row.Kind == "Toggle" then
		if rv.Optimistic and self.T - rv.Optimistic < 1.5 then
			return
		end
		rv.Optimistic = nil
		local on = value == true
		if on ~= rv.On then
			rv.On = on
		end
	elseif row.Kind == "Slider" then
		if self.Drag and self.Drag.Rv == rv then
			return
		end
		if rv.Optimistic and self.T - rv.Optimistic < 1.5 then
			return
		end
		local v = if type(value) == "number" then value else 1
		if math.abs(v - rv.Value) > 1e-6 then
			rv.Value = v
		end
	elseif row.Kind == "Dropdown" then
		if self.List and self.List.Rv == rv then
			return
		end
		if rv.PickLabel then
			return
		end
		if value ~= nil and value ~= rv.Value then
			rv.Value = value.Value
			setText(rv.Label, value.Label)
		end
	end
end

function DashView:Inspect(): { [string]: any }
	local pv = self.Pages[self.Page]
	local rows = {}
	for _, rv in (pv and pv.Rows) or {} do
		if rv.Row.Kind ~= "Empty" then
			table.insert(rows, {
				Title = rv.Row.Title, Kind = rv.Row.Kind, On = rv.On, Value = rv.Value,
				Pending = rv.PendAt >= 0, Label = rv.Label and rv.Label.Text or nil,
			})
		end
	end
	return {
		Design = "V2", Open = self.OpenState, Page = self.Page, Enabled = self.Gui.Enabled, Rows = rows,
		Target = pv and pv.Target and pv.Target.Label, Toasts = #self.Toasts, List = self.List ~= nil,
	}
end

function DashView:Destroy()
	self:_killList()
	if self.BlurEffect then
		self.BlurEffect:Destroy()
	end
	for _, c in self.Connections do
		c:Disconnect()
	end
	self.Connections = {}
end

-- input the view tracks itself (slider drag release)
function DashView:InputEnded(input: InputObject)
	local d = self.Drag
	if not d then
		return
	end
	if (d.Touch and input == d.Input) or (not d.Touch and input.UserInputType == Enum.UserInputType.MouseButton1) then
		self:_dragEnd()
	end
end
function DashView:InputChanged(input: InputObject)
	local d = self.Drag
	if not d then
		return
	end
	if (d.Touch and input == d.Input) or (not d.Touch and input.UserInputType == Enum.UserInputType.MouseMovement) then
		self:_dragTo(input.Position.X)
	end
end

return DashView
