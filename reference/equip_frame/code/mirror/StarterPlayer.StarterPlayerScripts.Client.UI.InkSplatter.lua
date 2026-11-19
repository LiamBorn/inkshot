--!strict
--[[
	InkSplatter — the ink transition on the designer's InkSplatterScreen (Splat1-5 ImageLabels, white art):
	EVERY splat gets its own random colour from a bright ink palette (InkSplatter.Palette: lime, magenta,
	orange, purple, cyan, yellow, pink, blue; all different while there are fewer splats than colours, never
	the same twice in a row; a fresh set on every play — seeded only by options.Seed, for specs; user
	requirement 2026-10-04) and they splash onto the screen (staggered scale-up, slight rotation, fade-in)
	over a full-screen ink backdrop until the screen is covered at any aspect ratio, hold, then clear (the
	backdrop fades while the splats drip down and fade), with sounds. SingleColor = true paints every splat
	options.Color instead. Timing: the pure Timeline module. Used from the lobby into the round (cover ->
	camera cut -> clear) and wherever it reads well.

	  local handle = InkSplatter.Play({ Color = teamInk, Hold = 0.2 })   -- Color: the backdrop's ink
	  handle.Covered:Connect(function() ... cut the camera ... end)   -- at most once
	  handle.Done:Connect(function(completed) ... end)                 -- exactly once (false = cancelled)
	  -- or wait for your own work while covered:
	  local handle = InkSplatter.Play({ Color = inkColor, WaitForRelease = true })
	  handle.Covered:Wait(); doTheCut(); handle:Release()

	PlayOptions: Color (Color3?: the backdrop's ink, darkened; default a palette colour), SingleColor
	(every splat in Color), Palette ({ Color3 }? instead of InkSplatter.Palette), Hold (s fully covered,
	default 0.25), WaitForRelease (hold until :Release(), at least Hold), Screen (ScreenGui; default the one
	SetDefaultScreen gave — UiScreens sets its InkSplatterScreen clone), Sound (default true: "UiSplatIn" /
	"UiSplatClear"), Seed (rotations and colours; nil = random), OnCovered, OnDone(completed).
	InkSplatter.pickColors(count, palette, random) -> { Color3 } is the pure colour choice.
	Handle: Covered: Signal<()>, Done: Signal<(boolean)>, :Release(), :Cancel(), :IsCovered(), :IsDone(),
	:GetPhase(). One splatter plays at a time: Play cancels the previous one. Without a screen the handle
	completes at once (Covered, then Done(true)) so a caller's flow never waits on a missing transition.
	Runtime only: works on the client's clone; the authored screen is never touched.
	Owner: Chat 30.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local UiFx = require(script.Parent.UiFx)
local Timeline = require(script.Timeline)

type Signal<T...> = Signal.Signal<T...>

export type PlayOptions = {
	Color: Color3?,
	SingleColor: boolean?,
	Palette: { Color3 }?,
	Hold: number?,
	WaitForRelease: boolean?,
	Screen: ScreenGui?,
	Sound: boolean?,
	Seed: number?,
	OnCovered: (() -> ())?,
	OnDone: ((completed: boolean) -> ())?,
}

type SplatRest = { Position: UDim2, Rotation: number, ImageTransparency: number, ImageColor3: Color3 }
type SplatView = { Image: ImageLabel, Scale: UIScale, Rest: SplatRest }
type ScreenView = { Gui: ScreenGui, Root: GuiObject, Splats: { SplatView }, Backdrop: Frame }

type HandleFields = {
	Covered: Signal<()>,
	Done: Signal<boolean>,
	_options: PlayOptions,
	_timeline: Timeline.Timeline?,
	_view: ScreenView?,
	_start: number,
	_covered: boolean,
	_clearing: boolean,
	_done: boolean,
	_connection: RBXScriptConnection?,
}

local SCREEN_ROOT = "Screen"
local SPLAT_PATTERN = "^Splat(%d+)$"
local SCALE_NAME = "UiFxSplatScale"
local BACKDROP_NAME = "UiFxBackdrop"
local BACKDROP_SHADE = 0.22 -- the backdrop is the ink a little darker, so the splats read on it
local BLACK = Color3.new(0, 0, 0)

local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable({} :: HandleFields, Handle))

local InkSplatter = {}

InkSplatter.Timeline = Timeline

-- Bright, saturated, clearly different inks (the game's ink family).
InkSplatter.Palette = table.freeze({
	Color3.fromRGB(178, 240, 44), -- lime
	Color3.fromRGB(236, 40, 160), -- magenta
	Color3.fromRGB(255, 138, 22), -- orange
	Color3.fromRGB(146, 64, 242), -- purple
	Color3.fromRGB(24, 210, 232), -- cyan
	Color3.fromRGB(255, 214, 32), -- yellow
	Color3.fromRGB(255, 102, 190), -- pink
	Color3.fromRGB(46, 108, 255), -- blue
})

--[[
	One colour per splat: a shuffled palette, so all splats differ while count <= #palette; past that the
	palette is reshuffled with a first colour different from the last one used (never twice in a row).
]]
function InkSplatter.pickColors(count: number, palette: { Color3 }, random: Random): { Color3 }
	local colors: { Color3 } = {}
	local size = #palette
	if size == 0 then
		return colors
	end
	local bag: { Color3 } = {}
	while #colors < count do
		if #bag == 0 then
			bag = table.clone(palette)
			for i = size, 2, -1 do
				local j = random:NextInteger(1, i)
				bag[i], bag[j] = bag[j], bag[i]
			end
			local last: Color3? = colors[#colors]
			if size > 1 and last ~= nil and bag[size] == last then
				bag[1], bag[size] = bag[size], bag[1] -- the next pick (taken from the end) differs from the last
			end
		end
		table.insert(colors, table.remove(bag) :: Color3)
	end
	return colors
end

local defaultScreen: ScreenGui? = nil
local current: Handle? = nil
local views: { [ScreenGui]: ScreenView } = {} -- strong keys; a screen leaves when it is destroyed
local seedCounter = 0
local warnedMissing = false

function InkSplatter.SetDefaultScreen(gui: ScreenGui?)
	if gui ~= nil and (typeof(gui) ~= "Instance" or not gui:IsA("ScreenGui")) then
		error("InkSplatter.SetDefaultScreen: gui must be a ScreenGui or nil", 2)
	end
	defaultScreen = gui
end

function InkSplatter.GetDefaultScreen(): ScreenGui?
	return defaultScreen
end

function InkSplatter.IsPlaying(): boolean
	return current ~= nil
end

-- Finds the splats once per screen, records their authored look and adds the scale + backdrop.
local function prepare(gui: ScreenGui): ScreenView
	local cached = views[gui]
	if cached ~= nil and cached.Backdrop.Parent ~= nil then
		return cached
	end
	local rootInstance = gui:FindFirstChild(SCREEN_ROOT)
	local root: GuiObject
	if rootInstance ~= nil and rootInstance:IsA("GuiObject") then
		root = rootInstance
	else
		local fallback = Instance.new("Frame")
		fallback.Name = SCREEN_ROOT
		fallback.BackgroundTransparency = 1
		fallback.Size = UDim2.fromScale(1, 1)
		fallback.Parent = gui
		root = fallback
	end
	local found: { { Order: number, Image: ImageLabel } } = {}
	for _, child in root:GetChildren() do
		local digits = string.match(child.Name, SPLAT_PATTERN)
		if digits ~= nil and child:IsA("ImageLabel") then
			table.insert(found, { Order = tonumber(digits) or 0, Image = child })
		end
	end
	table.sort(found, function(a, b)
		return a.Order < b.Order
	end)
	local splats: { SplatView } = {}
	for _, entry in found do
		local image = entry.Image
		local existing = image:FindFirstChild(SCALE_NAME)
		local scale: UIScale
		if existing ~= nil and existing:IsA("UIScale") then
			scale = existing
		else
			scale = Instance.new("UIScale")
			scale.Name = SCALE_NAME
			scale.Parent = image
		end
		table.insert(splats, {
			Image = image,
			Scale = scale,
			Rest = {
				Position = image.Position,
				Rotation = image.Rotation,
				ImageTransparency = image.ImageTransparency,
				ImageColor3 = image.ImageColor3,
			},
		})
	end
	local backdropInstance = root:FindFirstChild(BACKDROP_NAME)
	local backdrop: Frame
	if backdropInstance ~= nil and backdropInstance:IsA("Frame") then
		backdrop = backdropInstance
	else
		backdrop = Instance.new("Frame")
		backdrop.Name = BACKDROP_NAME
		backdrop.BorderSizePixel = 0
		backdrop.Size = UDim2.fromScale(1, 1)
		backdrop.Position = UDim2.fromScale(0, 0)
		backdrop.BackgroundTransparency = 1
		backdrop.ZIndex = 0 -- behind the splats (ZIndexBehavior Sibling)
		backdrop.Active = false
		backdrop.Parent = root
	end
	local view: ScreenView = { Gui = gui, Root = root, Splats = splats, Backdrop = backdrop }
	views[gui] = view
	gui.Destroying:Once(function()
		if views[gui] == view then
			views[gui] = nil
		end
	end)
	return view
end

local function restore(view: ScreenView)
	for _, splat in view.Splats do
		local image, rest = splat.Image, splat.Rest
		image.Position = rest.Position
		image.Rotation = rest.Rotation
		image.ImageTransparency = rest.ImageTransparency
		image.ImageColor3 = rest.ImageColor3
		splat.Scale.Scale = 1
	end
	view.Backdrop.BackgroundTransparency = 1
end

local function apply(view: ScreenView, timeline: Timeline.Timeline, t: number)
	for index, splat in view.Splats do
		local sample = Timeline.sampleSplat(timeline, index, t)
		local image, rest = splat.Image, splat.Rest
		splat.Scale.Scale = sample.Scale
		image.Rotation = rest.Rotation + sample.Rotation
		image.ImageTransparency = rest.ImageTransparency + (1 - rest.ImageTransparency) * sample.Transparency
		image.Position = rest.Position + UDim2.fromScale(0, sample.DropY)
	end
	view.Backdrop.BackgroundTransparency = Timeline.sampleBackdrop(timeline, t)
end

local function finish(self: Handle, completed: boolean)
	if self._done then
		return
	end
	self._done = true
	local connection = self._connection
	if connection ~= nil then
		connection:Disconnect()
		self._connection = nil
	end
	local view = self._view
	if view ~= nil then
		restore(view)
		view.Gui.Enabled = false
	end
	if current == self then
		current = nil
	end
	self.Done:Fire(completed)
	local onDone = self._options.OnDone
	if onDone ~= nil then
		task.spawn(onDone, completed)
	end
end

local function markCovered(self: Handle)
	if self._covered then
		return
	end
	self._covered = true
	self.Covered:Fire()
	local onCovered = self._options.OnCovered
	if onCovered ~= nil then
		task.spawn(onCovered)
	end
end

local function step(self: Handle)
	local view, timeline = self._view, self._timeline
	if view == nil or timeline == nil or self._done then
		return
	end
	local t = os.clock() - self._start
	apply(view, timeline, t)
	if t >= timeline.InEnd then
		markCovered(self)
	end
	if not self._clearing and t >= timeline.HoldEnd then
		self._clearing = true
		if self._options.Sound ~= false then
			UiFx.PlaySound(UiFx.Sounds.SplatClear)
		end
	end
	if t >= Timeline.clearEnd(timeline) then
		finish(self, true)
	end
end

function InkSplatter.Play(options: PlayOptions): Handle
	if type(options) ~= "table" then
		error("InkSplatter.Play: options must be a table", 2)
	end
	if options.Color ~= nil and typeof(options.Color) ~= "Color3" then
		error("InkSplatter.Play: options.Color must be a Color3 or nil", 2)
	end
	if options.SingleColor == true and options.Color == nil then
		error("InkSplatter.Play: SingleColor needs options.Color (a Color3)", 2)
	end
	local previous = current
	if previous ~= nil then
		finish(previous, false)
	end
	local self = setmetatable({
		Covered = Signal.new() :: Signal<()>,
		Done = Signal.new() :: Signal<boolean>,
		_options = options,
		_timeline = nil :: Timeline.Timeline?,
		_view = nil :: ScreenView?,
		_start = os.clock(),
		_covered = false,
		_clearing = false,
		_done = false,
		_connection = nil :: RBXScriptConnection?,
	}, Handle)
	local gui = options.Screen or defaultScreen
	if gui == nil then
		if not warnedMissing then
			warnedMissing = true
			warn("[InkSplatter] no InkSplatterScreen: the transition is skipped")
		end
		task.defer(function()
			markCovered(self)
			finish(self, true)
		end)
		return self
	end
	local view = prepare(gui)
	seedCounter += 1
	local timeline = Timeline.new({
		Count = #view.Splats,
		Hold = options.Hold,
		WaitForRelease = options.WaitForRelease,
		ReducedMotion = UiFx.IsReducedMotion(),
		Seed = options.Seed or seedCounter,
	})
	self._view = view
	self._timeline = timeline
	local palette = options.Palette or InkSplatter.Palette
	local colors: { Color3 }
	local single: Color3? = options.Color
	if options.SingleColor == true and single ~= nil then
		colors = table.create(#view.Splats, single)
	else
		local random = if options.Seed ~= nil then Random.new(options.Seed) else Random.new()
		colors = InkSplatter.pickColors(#view.Splats, palette, random)
	end
	for index, splat in view.Splats do
		splat.Image.ImageColor3 = colors[index] or Color3.new(1, 1, 1)
	end
	local base = single or colors[#colors] or palette[1] or Color3.new(1, 1, 1)
	view.Backdrop.BackgroundColor3 = base:Lerp(BLACK, BACKDROP_SHADE)
	apply(view, timeline, 0)
	gui.Enabled = true
	current = self
	if options.Sound ~= false then
		UiFx.PlaySound(UiFx.Sounds.SplatIn)
	end
	self._connection = RunService.Heartbeat:Connect(function()
		step(self)
	end)
	return self
end

-- Cancels the running splatter (Done(false)).
function InkSplatter.Stop()
	local running = current
	if running ~= nil then
		finish(running, false)
	end
end

-- Ends a WaitForRelease hold (the clear starts once the screen has been covered for at least Hold).
function Handle.Release(self: Handle)
	local timeline = self._timeline
	if timeline ~= nil and not self._done then
		Timeline.release(timeline, os.clock() - self._start)
	end
end

function Handle.Cancel(self: Handle)
	finish(self, false)
end

function Handle.IsCovered(self: Handle): boolean
	return self._covered
end

function Handle.IsDone(self: Handle): boolean
	return self._done
end

function Handle.GetPhase(self: Handle): Timeline.Phase
	local timeline = self._timeline
	if self._done or timeline == nil then
		return "Done"
	end
	return Timeline.phase(timeline, os.clock() - self._start)
end

return InkSplatter
