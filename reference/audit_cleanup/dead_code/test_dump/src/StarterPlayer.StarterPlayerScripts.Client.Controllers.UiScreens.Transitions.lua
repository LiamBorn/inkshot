--!strict
--[[
	Transitions — show / hide animations of whole screens without CanvasGroups (a render texture per
	screen is too costly on phones): the transparency of every visible part (backgrounds, images, texts,
	text strokes, UIStrokes, UIShadows) is driven from its authored value to invisible, and the screen's
	root frames get a UIScale ("Pop") or a vertical offset ("Slide").

	  Transitions.Play(gui, kind, direction, seconds, onDone?)   kind "Fade" | "Pop" | "Slide" | "None",
	                                                             direction "In" | "Out"
	  Transitions.Cancel(gui)    Transitions.IsRunning(gui)    Transitions.GetVisibility(gui) -> 0..1
	A transition started while another runs on the same screen continues from the current visibility
	(hide during a show reverses smoothly). The authored values are recorded when a transition starts
	from rest and written back exactly when it ends, so screen code may change transparencies between
	transitions (not during one).
	Owner: Chat 30.
]]

local RunService = game:GetService("RunService")

export type Kind = "Fade" | "Pop" | "Slide" | "None"
export type Direction = "In" | "Out"

-- (2026-11-12, audit client_ui_meta#15) Gate: the part's root frame when that root was hidden as the fade started (capture)
type Entry = { Instance: Instance, Property: string, Base: number, Gate: GuiObject? }
type RootRest = { Frame: GuiObject, Position: UDim2, Scale: UIScale? }

type GuiState = {
	Visibility: number, -- 0 hidden .. 1 shown
	Entries: { Entry }?, -- recorded authored values while a transition is in flight
	Roots: { RootRest }?,
	Running: Running?,
}

type Running = {
	Gui: LayerCollector,
	Kind: Kind,
	Direction: Direction,
	From: number,
	To: number,
	Seconds: number,
	Elapsed: number,
	OnDone: ((completed: boolean) -> ())?,
}

local POP_IN_FROM = 0.94
local POP_OUT_TO = 0.96
local SLIDE_FROM = 0.06 -- screen heights
local POP_SCALE_NAME = "UiScreensPop"

local Transitions = {}

local states: { [Instance]: GuiState } = {} -- strong keys; a screen leaves when it is destroyed
local running: { [Instance]: Running } = {}
local stepper: RBXScriptConnection? = nil

local function stateOf(gui: Instance, shown: boolean): GuiState
	local state = states[gui]
	if state == nil then
		state = { Visibility = if shown then 1 else 0, Entries = nil, Roots = nil, Running = nil }
		states[gui] = state
		gui.Destroying:Once(function()
			states[gui] = nil
			running[gui] = nil
		end)
	end
	return state :: GuiState
end

local function record(entries: { Entry }, instance: Instance, property: string, value: number)
	if value < 1 then
		table.insert(entries, { Instance = instance, Property = property, Base = value })
	end
end

local function capture(gui: Instance): { Entry }
	local entries: { Entry } = {}
	-- (2026-11-12, audit client_ui_meta#15) a root frame that is hidden when the fade starts (a parked look: three of
	-- InventoryScreen's four) gates its whole subtree: the per-frame step skips those parts while the root stays hidden.
	-- Every part is still recorded, written on Play's first frame and written back at the end, as before.
	local function take(item: Instance, gate: GuiObject?)
		local first = #entries + 1
		if item:IsA("GuiObject") then
			record(entries, item, "BackgroundTransparency", item.BackgroundTransparency)
			if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				local text = item :: any
				record(entries, item, "TextTransparency", text.TextTransparency)
				record(entries, item, "TextStrokeTransparency", text.TextStrokeTransparency)
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
				record(entries, item, "ImageTransparency", (item :: any).ImageTransparency)
			end
		elseif item:IsA("UIStroke") then
			record(entries, item, "Transparency", item.Transparency)
		elseif item.ClassName == "UIShadow" then
			local ok, value = pcall(function(): any
				return (item :: any).Transparency
			end)
			if ok and type(value) == "number" then
				record(entries, item, "Transparency", value)
			end
		end
		if gate ~= nil then
			for index = first, #entries do
				entries[index].Gate = gate
			end
		end
	end
	for _, child in gui:GetChildren() do
		local gate: GuiObject? = nil
		if child:IsA("GuiObject") and not child.Visible then
			gate = child
		end
		take(child, gate)
		for _, item in child:GetDescendants() do
			take(item, gate)
		end
	end
	return entries
end

local function captureRoots(gui: Instance): { RootRest }
	local roots: { RootRest } = {}
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(roots, { Frame = child, Position = child.Position, Scale = nil })
		end
	end
	return roots
end

local function popScale(root: RootRest): UIScale
	local scale = root.Scale
	if scale == nil or scale.Parent == nil then
		local existing = root.Frame:FindFirstChild(POP_SCALE_NAME)
		if existing ~= nil and existing:IsA("UIScale") then
			scale = existing
		else
			local created = Instance.new("UIScale")
			created.Name = POP_SCALE_NAME
			created.Parent = root.Frame
			scale = created
		end
		root.Scale = scale
	end
	return scale :: UIScale
end

local function quadOut(u: number): number
	return 1 - (1 - u) * (1 - u)
end

local function quadIn(u: number): number
	return u * u
end

-- Writes the look of `visibility` (0 hidden .. 1 shown).
local function render(state: GuiState, kind: Kind, direction: Direction, visibility: number, gated: boolean?)
	local hidden = 1 - visibility
	local entries = state.Entries
	if entries ~= nil then
		-- (2026-11-12, audit client_ui_meta#15) gated (the per-frame step): parts whose gate is still hidden are skipped
		-- (nothing of them draws); once the gate shows, they follow the fade again from that step
		local lastGate: GuiObject? = nil
		local lastShut = false
		for _, entry in entries do
			local gate = entry.Gate
			if gated and gate ~= nil then
				if gate ~= lastGate then
					lastGate = gate
					lastShut = not gate.Visible
				end
				if lastShut then
					continue
				end
			end
			if entry.Instance.Parent ~= nil then
				(entry.Instance :: any)[entry.Property] = entry.Base + (1 - entry.Base) * hidden
			end
		end
	end
	local roots = state.Roots
	if roots ~= nil then
		for _, root in roots do
			if kind == "Pop" then
				local from = if direction == "In" then POP_IN_FROM else POP_OUT_TO
				popScale(root).Scale = from + (1 - from) * visibility
			elseif kind == "Slide" then
				root.Frame.Position = root.Position + UDim2.fromScale(0, SLIDE_FROM * hidden)
			end
		end
	end
end

-- Writes the authored values back and forgets them (the screen is at rest).
local function settle(state: GuiState)
	local entries = state.Entries
	if entries ~= nil then
		for _, entry in entries do
			if entry.Instance.Parent ~= nil then
				(entry.Instance :: any)[entry.Property] = entry.Base
			end
		end
	end
	local roots = state.Roots
	if roots ~= nil then
		for _, root in roots do
			root.Frame.Position = root.Position
			local scale = root.Scale
			if scale ~= nil then
				scale.Scale = 1
			end
		end
	end
	state.Entries = nil
	state.Roots = nil
end

local function finish(gui: Instance, run: Running, completed: boolean)
	running[gui] = nil
	local state = states[gui]
	if state ~= nil then
		state.Running = nil
		if completed then
			state.Visibility = run.To
		end
	end
	-- The callback first: a finished hide disables the screen before its authored values come back.
	local onDone = run.OnDone
	if onDone ~= nil then
		task.spawn(onDone, completed)
	end
	if completed and state ~= nil then
		settle(state)
	end
end

local function step(dt: number)
	for gui, run in running do
		local state = states[gui]
		if state == nil or gui.Parent == nil then
			finish(gui, run, false)
			continue
		end
		run.Elapsed += dt
		local u = if run.Seconds > 0 then math.clamp(run.Elapsed / run.Seconds, 0, 1) else 1
		local eased = if run.Direction == "In" then quadOut(u) else quadIn(u)
		local visibility = run.From + (run.To - run.From) * eased
		state.Visibility = visibility
		render(state, run.Kind, run.Direction, visibility, true) -- (2026-11-12, audit client_ui_meta#15) gated
		if u >= 1 then
			finish(gui, run, true)
		end
	end
	if next(running) == nil and stepper ~= nil then
		(stepper :: RBXScriptConnection):Disconnect()
		stepper = nil
	end
end

function Transitions.Play(
	gui: LayerCollector,
	kind: Kind,
	direction: Direction,
	seconds: number,
	onDone: ((completed: boolean) -> ())?
)
	local target = if direction == "In" then 1 else 0
	local state = stateOf(gui, direction == "Out")
	local previous = running[gui]
	if previous ~= nil then
		running[gui] = nil
		state.Running = nil
		local previousDone = previous.OnDone
		if previousDone ~= nil then
			task.spawn(previousDone, false)
		end
	end
	if state.Entries == nil then
		-- From rest: the current values are the authored ones.
		state.Entries = capture(gui)
		state.Roots = captureRoots(gui)
	end
	local from = state.Visibility
	if kind == "None" or seconds <= 0 or from == target then
		state.Visibility = target
		if onDone ~= nil then
			task.spawn(onDone, true)
		end
		settle(state)
		return
	end
	local run: Running = {
		Gui = gui,
		Kind = kind,
		Direction = direction,
		From = from,
		To = target,
		Seconds = seconds * math.abs(target - from),
		Elapsed = 0,
		OnDone = onDone,
	}
	running[gui] = run
	state.Running = run
	render(state, kind, direction, from)
	if stepper == nil then
		stepper = RunService.Heartbeat:Connect(step)
	end
end

-- Stops a running transition where it is (no callback completion; the values are written back).
function Transitions.Cancel(gui: Instance)
	local run = running[gui]
	if run ~= nil then
		finish(gui, run, false)
	end
	local state = states[gui]
	if state ~= nil then
		settle(state)
	end
end

function Transitions.IsRunning(gui: Instance): boolean
	return running[gui] ~= nil
end

function Transitions.GetVisibility(gui: Instance): number
	local state = states[gui]
	return if state ~= nil then state.Visibility else 0
end

-- Marks a screen at rest as shown / hidden without animating (UiScreens on Show / Hide with "None").
function Transitions.SetVisibility(gui: Instance, visibility: number)
	local state = stateOf(gui, visibility >= 1)
	state.Visibility = math.clamp(visibility, 0, 1)
end

return Transitions
