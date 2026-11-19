--!strict
--[[
	SpawnCut — the lobby's SPAWN -> match transition (user request 2026-10-10: "a UI transition frame from when a user
	clicks Spawn to get teleported to the gameplay", copying their reference video; notes reference/spawn_in). An old
	TV switching on, measured frame by frame from the video (real seconds, TimeScale 1):
	  cover    0.11 s  the screen fades to a dark navy-black (quad out); then it counts as covered
	  hold     >= 0.03 s dark (LobbyController cuts the camera to the spawned character under it, then releases)
	  sweep    0.075 s a thin grey line runs in from both side edges along the middle and meets in the centre
	  flash    0.085 s from 0.065 s: a brighter white line grows out of the centre to full width (quad out)
	  split    0.19 s  the line splits in two: the dark halves slide apart (quad in-out, 0.27 s), the new view shows
	                   between them (masked, not squashed); their edges carry the line, white settling to grey
	  done     0.46 s after the release
	Reduced motion: the dark cover fades in and out, no lines.

	It plays on the InkSplatterScreen (the Transition layer) using the template's Screen.SpawnCut (hidden):
	  Backdrop              the full-screen dark cover (its colour is the cover's)
	  Top / Bottom          the two dark halves that slide apart (each with an Edge line at the split)
	  LineLeft / LineRight  the grey sweep line (colour and thickness from the template)
	  Flash                 the bright line
	Thicknesses are the template's pixel heights at a 1080 px tall screen. SpawnCut attributes: TimeScale (1 = the
	reference's speed, 2 = half speed), CoverSound / RevealSound (UI cue names, "" = none). The screen's other parts
	(the splatter's splats) are hidden while it plays and restored after.

	  local handle = SpawnCut.Play({ Screen = inkSplatterScreen })
	  handle.Covered:Connect(...)  handle:Release()  handle.Done:Connect(...)  handle:Cancel()  handle:GetPhase()
	The same handle as InkSplatter / SplatWipe / GooWipe. It always waits for :Release() (MaxHold seconds at most).
	Options.Manual = true: no Heartbeat; specs drive it with handle:StepAt(t).
	Pure: SpawnCut.sample(r, timeScale) -> the reveal's pose at r real seconds after the release.
	Owner: spawn-in transition session (2026-10-10).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local GooWipe = require(script.Parent.GooWipe)
local InkSplatter = require(script.Parent.InkSplatter)
local SplatWipe = require(script.Parent.SplatWipe)
local UiFx = require(script.Parent.UiFx)

type Signal<T...> = Signal.Signal<T...>

export type PlayOptions = {
	Screen: ScreenGui?, -- the InkSplatterScreen clone
	Hold: number?, -- least real seconds fully covered (default SpawnCut.Hold)
	MaxHold: number?, -- covered this long without a release: it releases itself (default SpawnCut.MaxHold)
	Sound: boolean?, -- default true (the template's CoverSound / RevealSound)
	Manual: boolean?, -- specs: no Heartbeat, StepAt drives it
}

export type Phase = "Covering" | "Covered" | "Clearing" | "Done"

-- The reveal at one moment: widths are fractions of the screen's width, Open of its height (each half's travel).
export type Pose = {
	Sweep: number, -- 0..0.5: how far each grey line has run in from its edge
	Flash: number, -- 0..1: the bright line's width
	Lines: boolean, -- the lines show (before the split)
	Open: number, -- 0..0.5: how far each dark half has slid away from the middle
	Split: boolean, -- the halves are apart (the backdrop is gone)
	EdgeWhite: number, -- 1 = the split edges are the flash's white, 0 = the template's grey
	Done: boolean,
}

type Part = { Object: Frame, Thickness: number, Color: Color3 }
type Rest = { Color: Color3, Size: UDim2, Position: UDim2, Visible: boolean }

type View = {
	Gui: ScreenGui,
	Root: GuiObject,
	Cut: GuiObject,
	Backdrop: Frame,
	Top: Frame,
	Bottom: Frame,
	TopEdge: Part?,
	BottomEdge: Part?,
	LineLeft: Part,
	LineRight: Part,
	Flash: Part,
	Hidden: { GuiObject },
}

type Fields = {
	Covered: Signal<()>,
	Done: Signal<boolean>,
	_options: PlayOptions,
	_view: View?,
	_scale: number,
	_start: number,
	_covered: boolean,
	_coveredAt: number?,
	_released: boolean,
	_releaseAt: number?, -- real s after the start the reveal begins
	_pose: Pose?,
	_done: boolean,
	_connection: RBXScriptConnection?,
}

local SpawnCut = {}
local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable({} :: Fields, Handle))

-- Real seconds at TimeScale 1, measured from the reference video (30 fps, so +-0.017 s).
SpawnCut.Fade = 0.11 -- the dark cover fades in; covered after it
SpawnCut.Hold = 0.03 -- least real seconds fully dark before the lines
SpawnCut.Sweep = 0.075 -- the grey line runs in from both edges to the centre (linear)
SpawnCut.FlashAt = 0.065 -- the bright line starts growing from the centre ...
SpawnCut.Flash = 0.085 -- ... and is full width after this (quad out)
SpawnCut.SplitAt = 0.19 -- the line splits and the halves start sliding apart ...
SpawnCut.Open = 0.27 -- ... and are off the screen after this (quad in-out)
SpawnCut.EdgeSettle = 0.05 -- the split edges go from white to the template's grey
SpawnCut.ReducedFade = 0.2 -- reduced motion: the cover fades out
SpawnCut.MaxHold = 10 -- never left dark: a cover without a release clears itself after this
SpawnCut.DesignHeight = 1080 -- the template's line thicknesses are pixels at this screen height
SpawnCut.CoverSound = "" -- defaults when the template has no attribute ("" = silent, as the reference)
SpawnCut.RevealSound = "UiOpen"

local CUT_NAME = "SpawnCut"
local DARK = Color3.fromRGB(17, 14, 21)
local GREY = Color3.fromRGB(184, 184, 188)
local WHITE = Color3.fromRGB(242, 242, 244)

local current: Handle? = nil
local rests: { [GuiObject]: { [Frame]: Rest } } = {}

local function quadOut(u: number): number
	u = math.clamp(u, 0, 1)
	return 1 - (1 - u) * (1 - u)
end

local function quadInOut(u: number): number
	u = math.clamp(u, 0, 1)
	return if u < 0.5 then 2 * u * u else 1 - 2 * (1 - u) * (1 - u)
end

-- Real seconds from the start until the screen is covered.
function SpawnCut.coverTime(timeScale: number?): number
	return SpawnCut.Fade * (timeScale or 1)
end

-- Real seconds from the release until the view is clear.
function SpawnCut.revealTime(timeScale: number?): number
	return (SpawnCut.SplitAt + SpawnCut.Open) * (timeScale or 1)
end

-- The cover's opacity (0..1) at t real seconds after the start.
function SpawnCut.coverAlpha(t: number, timeScale: number?): number
	return quadOut(t / SpawnCut.coverTime(timeScale))
end

-- The reveal's pose r real seconds after the release.
function SpawnCut.sample(r: number, timeScale: number?): Pose
	local k = timeScale or 1
	local splitAt = SpawnCut.SplitAt * k
	local split = r >= splitAt
	local open = if split then 0.5 * quadInOut((r - splitAt) / (SpawnCut.Open * k)) else 0
	return {
		Sweep = 0.5 * math.clamp(r / (SpawnCut.Sweep * k), 0, 1),
		Flash = quadOut((r - SpawnCut.FlashAt * k) / (SpawnCut.Flash * k)),
		Lines = r >= 0 and not split,
		Open = open,
		Split = split,
		EdgeWhite = if split then 1 - math.clamp((r - splitAt) / (SpawnCut.EdgeSettle * k), 0, 1) else 1,
		Done = r >= SpawnCut.revealTime(k),
	}
end

function SpawnCut.Supports(gui: ScreenGui?): boolean
	if gui == nil then
		return false
	end
	local root = gui:FindFirstChild("Screen")
	local cut = if root ~= nil then root:FindFirstChild(CUT_NAME) else nil
	if cut == nil or not cut:IsA("GuiObject") then
		return false
	end
	for _, name in { "Backdrop", "Top", "Bottom", "LineLeft", "LineRight", "Flash" } do
		local part = cut:FindFirstChild(name)
		if part == nil or not part:IsA("Frame") then
			return false
		end
	end
	return true
end

-- The template's look of every Frame in the cut, recorded once per clone (Play changes them; finish restores).
local function restsOf(cut: GuiObject): { [Frame]: Rest }
	local cached = rests[cut]
	if cached ~= nil then
		return cached
	end
	local made: { [Frame]: Rest } = {}
	for _, object in cut:GetDescendants() do
		if object:IsA("Frame") then
			made[object] = { Color = object.BackgroundColor3, Size = object.Size, Position = object.Position, Visible = object.Visible }
		end
	end
	rests[cut] = made
	cut.Destroying:Once(function()
		rests[cut] = nil
	end)
	return made
end

local function part(frame: Frame, record: Rest?): Part
	local size = if record ~= nil then record.Size else frame.Size
	return {
		Object = frame,
		Thickness = math.max(size.Y.Offset, 1),
		Color = if record ~= nil then record.Color else frame.BackgroundColor3,
	}
end

local function prepare(gui: ScreenGui): View?
	if not SpawnCut.Supports(gui) then
		return nil
	end
	local root = gui:FindFirstChild("Screen") :: GuiObject
	local cut = root:FindFirstChild(CUT_NAME) :: GuiObject
	local record = restsOf(cut)
	local top = cut:FindFirstChild("Top") :: Frame
	local bottom = cut:FindFirstChild("Bottom") :: Frame
	local topEdge = top:FindFirstChild("Edge")
	local bottomEdge = bottom:FindFirstChild("Edge")
	local hidden: { GuiObject } = {}
	for _, child in root:GetChildren() do
		if child ~= cut and child:IsA("GuiObject") and child.Visible then
			table.insert(hidden, child)
		end
	end
	local function edge(found: Instance?): Part?
		return if found ~= nil and found:IsA("Frame") then part(found, record[found]) else nil
	end
	local lineLeft = cut:FindFirstChild("LineLeft") :: Frame
	local lineRight = cut:FindFirstChild("LineRight") :: Frame
	local flash = cut:FindFirstChild("Flash") :: Frame
	return {
		Gui = gui,
		Root = root,
		Cut = cut,
		Backdrop = cut:FindFirstChild("Backdrop") :: Frame,
		Top = top,
		Bottom = bottom,
		TopEdge = edge(topEdge),
		BottomEdge = edge(bottomEdge),
		LineLeft = part(lineLeft, record[lineLeft]),
		LineRight = part(lineRight, record[lineRight]),
		Flash = part(flash, record[flash]),
		Hidden = hidden,
	}
end

local function restore(view: View)
	for frame, rest in restsOf(view.Cut) do
		frame.BackgroundColor3 = rest.Color
		frame.Size = rest.Size
		frame.Position = rest.Position
		frame.Visible = rest.Visible
	end
	view.Backdrop.BackgroundTransparency = 0
end

-- A line's pixel thickness on this screen (the template's pixels are at DesignHeight).
local function thickness(p: Part, height: number): number
	return math.max(1, math.floor(p.Thickness * height / SpawnCut.DesignHeight + 0.5))
end

-- Draws the covered screen (no lines) at `alpha` opacity.
local function drawCover(view: View, alpha: number)
	view.Backdrop.Visible = true
	view.Backdrop.BackgroundTransparency = 1 - alpha
	view.Top.Visible = false
	view.Bottom.Visible = false
	view.LineLeft.Object.Visible = false
	view.LineRight.Object.Visible = false
	view.Flash.Object.Visible = false
end

-- The cut's size in pixels (a detached copy in a spec has none: the camera's viewport, else 1080p).
local function screenSize(view: View): Vector2
	local size = view.Cut.AbsoluteSize
	if size.X >= 2 and size.Y >= 2 then
		return size
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil and camera.ViewportSize.X >= 2 and camera.ViewportSize.Y >= 2 then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

local function drawReveal(view: View, pose: Pose)
	local size = screenSize(view)
	local width, height = size.X, size.Y
	local middle = height / 2
	-- before the split: dark, with the grey line running in and the bright one growing out of the centre
	view.Backdrop.Visible = not pose.Split
	view.Backdrop.BackgroundTransparency = 0
	local sweep = pose.Sweep * width
	local left, right, flash = view.LineLeft, view.LineRight, view.Flash
	local line = thickness(left, height)
	left.Object.Visible = pose.Lines and sweep >= 1
	left.Object.AnchorPoint = Vector2.new(0.5, 0.5)
	left.Object.Size = UDim2.fromOffset(sweep, line)
	left.Object.Position = UDim2.fromOffset(sweep / 2, middle)
	right.Object.Visible = pose.Lines and sweep >= 1
	right.Object.AnchorPoint = Vector2.new(0.5, 0.5)
	right.Object.Size = UDim2.fromOffset(sweep, thickness(right, height))
	right.Object.Position = UDim2.fromOffset(width - sweep / 2, middle)
	local flashWidth = pose.Flash * width
	flash.Object.Visible = pose.Lines and flashWidth >= 1
	flash.Object.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Object.Size = UDim2.fromOffset(flashWidth, thickness(flash, height))
	flash.Object.Position = UDim2.fromOffset(width / 2, middle)
	-- after it: the two dark halves slide apart, their edges carrying the line
	view.Top.Visible = pose.Split
	view.Bottom.Visible = pose.Split
	if not pose.Split then
		return
	end
	local travel = pose.Open * height
	local half = middle + 2 -- a little overlap at the seam: no gap line at the start
	view.Top.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Top.Size = UDim2.new(1, 0, 0, half)
	view.Top.Position = UDim2.new(0.5, 0, 0, middle - travel - half / 2)
	view.Bottom.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Bottom.Size = UDim2.new(1, 0, 0, half)
	view.Bottom.Position = UDim2.new(0.5, 0, 0, middle + travel + half / 2)
	for index, edge in { view.TopEdge, view.BottomEdge } do
		if edge ~= nil then
			local object = edge.Object
			object.Visible = true
			object.AnchorPoint = Vector2.new(0.5, 0.5)
			object.Size = UDim2.new(1, 0, 0, thickness(edge, height))
			object.Position = if index == 1 then UDim2.fromScale(0.5, 1) else UDim2.fromScale(0.5, 0)
			object.BackgroundColor3 = edge.Color:Lerp(flash.Color, pose.EdgeWhite)
		end
	end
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
		view.Cut.Visible = false
		for _, object in view.Hidden do
			object.Visible = true
		end
		-- the screen is shared with the other transitions: leave it on while one of them plays
		if not (InkSplatter.IsPlaying() or SplatWipe.IsPlaying() or GooWipe.IsPlaying()) then
			view.Gui.Enabled = false
		end
	end
	if current == self then
		current = nil
	end
	self.Done:Fire(completed)
end

local function cue(self: Handle, attribute: string, fallback: string)
	local view = self._view
	if self._options.Sound == false or view == nil then
		return
	end
	local name = view.Cut:GetAttribute(attribute)
	UiFx.PlaySound(if type(name) == "string" then name else fallback)
end

function Handle.StepAt(self: Handle, t: number)
	local view = self._view
	if view == nil or self._done then
		return
	end
	local k = self._scale
	local reduced = UiFx.IsReducedMotion()
	local releaseAt = self._releaseAt
	if releaseAt == nil or t < releaseAt then
		drawCover(view, SpawnCut.coverAlpha(t, k))
		if t >= SpawnCut.coverTime(k) and not self._covered then
			self._covered = true
			self._coveredAt = t
			self.Covered:Fire()
		end
		local coveredAt = self._coveredAt
		if not self._released and coveredAt ~= nil and t - coveredAt >= (self._options.MaxHold or SpawnCut.MaxHold) then
			self:Release(t) -- nobody released it: never leave the player on a dark screen
		end
		return
	end
	local r = t - releaseAt
	if reduced then
		local u = math.clamp(r / (SpawnCut.ReducedFade * k), 0, 1)
		drawCover(view, 1 - u)
		if u >= 1 then
			finish(self, true)
		end
		return
	end
	local pose = SpawnCut.sample(r, k)
	self._pose = pose
	drawReveal(view, pose)
	if pose.Done then
		finish(self, true)
	end
end

local function elapsed(self: Handle): number
	return os.clock() - self._start
end

function SpawnCut.Play(options: PlayOptions): Handle
	local previous = current
	if previous ~= nil then
		finish(previous, false)
	end
	if InkSplatter.IsPlaying() then
		InkSplatter.Stop() -- one transition at a time on the InkSplatterScreen
	end
	local self = setmetatable({
		Covered = Signal.new() :: Signal<()>,
		Done = Signal.new() :: Signal<boolean>,
		_options = options,
		_view = nil :: View?,
		_scale = 1,
		_start = os.clock(),
		_covered = false,
		_coveredAt = nil :: number?,
		_released = false,
		_releaseAt = nil :: number?,
		_pose = nil :: Pose?,
		_done = false,
		_connection = nil :: RBXScriptConnection?,
	}, Handle)
	local gui = options.Screen
	local view = if gui ~= nil then prepare(gui) else nil
	if view == nil then
		-- no cut on this screen: done at once, as InkSplatter does without its screen
		self._covered = true
		self._done = true
		return self
	end
	self._view = view
	local scale = view.Cut:GetAttribute("TimeScale")
	self._scale = if type(scale) == "number" and scale > 0 then scale else 1
	for _, object in view.Hidden do
		object.Visible = false
	end
	view.Cut.Visible = true
	view.Gui.Enabled = true
	current = self
	self:StepAt(0)
	cue(self, "CoverSound", SpawnCut.CoverSound)
	if options.Manual ~= true then
		self._connection = RunService.Heartbeat:Connect(function()
			self:StepAt(elapsed(self))
		end)
	end
	return self
end

-- The view under the cover is ready (camera cut): the lines start once it has been dark for at least Hold.
function Handle.Release(self: Handle, at: number?)
	if self._done or self._released then
		return
	end
	self._released = true
	local t = at or elapsed(self)
	local reduced = UiFx.IsReducedMotion()
	local hold = if reduced then 0 else (self._options.Hold or SpawnCut.Hold) * self._scale
	self._releaseAt = math.max(t, SpawnCut.coverTime(self._scale) + hold)
	cue(self, "RevealSound", SpawnCut.RevealSound)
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

function Handle.GetPhase(self: Handle): Phase
	if self._done then
		return "Done"
	end
	if not self._covered then
		return "Covering"
	end
	return if self._releaseAt ~= nil then "Clearing" else "Covered"
end

-- The last reveal pose drawn (nil before the reveal).
function Handle.GetPose(self: Handle): Pose?
	return self._pose
end

function SpawnCut.IsPlaying(): boolean
	return current ~= nil
end

-- Template defaults (the builder and specs): the cover's dark and the lines' grey / white.
SpawnCut.Colors = table.freeze({ Dark = DARK, Grey = GREY, White = WHITE })

return SpawnCut
