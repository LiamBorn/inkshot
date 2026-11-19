--!strict
--[[
	GooWipe — the respawn transition from the user's reference video (2026-10-07: "Do the respawn transition like
	the video too"): the player's own ink covers the screen at once with a small white glow in the middle, and once
	released (the respawn has swapped the view under it) a soft, glowing, blobby hole opens from the centre and
	speeds up until it is past the screen's corners.

	It plays on the InkSplatterScreen (the Transition layer, over everything) using the template's Screen.GooWipe:
	  Hole   white art: opaque with a soft blob hole in the middle (painted with the ink: ImageColor3)
	  Glow   the white glow around the hole's rim (white with a touch of the ink)
	The binder adds four solid ink panels around the Hole while it is smaller than the screen. The InkSplatter
	splats are hidden while the wipe plays. Without Screen.GooWipe there is no wipe (GooWipe.Supports).

	  local handle = GooWipe.Play({ Color = ownInk, Hold = 0.12, Screen = inkSplatterScreen })
	  handle:IsCovered()  handle:Release()  handle:IsDone()  handle:Cancel()  handle:GetPhase()
	  handle.Covered / handle.Done (Signals, like InkSplatter's handle)
	The handle is InkSplatter's subset RespawnFlow uses (MatchHud plays it for the respawn; the lobby's splatter is
	unchanged). Options.Manual = true: no Heartbeat; specs drive it with handle:StepAt(t).
	Pure: GooWipe.coverDiameter(t), GooWipe.revealDiameter(u, from, to), GooWipe.clearDiameter(width, height).
	(2026-10-08, user request: "Make the respawn transition tween smoother too") Nothing jumps any more: the ink
	closes in from the screen's edges onto the glow dot over Close (easing to a stop: closeDiameter) instead of
	flipping on in one frame, and only then counts as covered (CoverLead grows by Close, so the timer's respawn
	still lands under a full cover); the dot swells with a smoothstep; the hole opens from rest and keeps speeding
	up (revealDiameter: no jump to full speed) over a longer Reveal; the glow keeps breathing and fades smoothly as
	it opens. Reduced motion: the cover fades in over Close and fades out on release.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local InkSplatter = require(script.Parent.InkSplatter)
local UiFx = require(script.Parent.UiFx)

type Signal<T...> = Signal.Signal<T...>

export type PlayOptions = {
	Color: Color3?, -- the ink (default lime)
	Hold: number?, -- least seconds fully covered (default 0.12)
	Screen: ScreenGui?, -- the InkSplatterScreen clone
	Sound: boolean?, -- default true
	Manual: boolean?, -- specs: no Heartbeat, StepAt drives it
}

export type Phase = "Closing" | "Covered" | "Clearing" | "Done"

type View = {
	Gui: ScreenGui,
	Root: GuiObject,
	Wipe: GuiObject,
	Hole: ImageLabel,
	Glow: ImageLabel?,
	Panels: { Frame },
	Hidden: { GuiObject }, -- the splats, hidden while the wipe plays
}

type Fields = {
	Covered: Signal<()>,
	Done: Signal<boolean>,
	_options: PlayOptions,
	_view: View?,
	_start: number,
	_covered: boolean,
	_released: boolean,
	_releaseAt: number?, -- s after the start the reveal begins
	_revealFrom: number,
	_closeFrom: number, -- (2026-10-08) the hole's diameter when the close starts (past the screen's corners)
	_shown: number, -- the hole's last diameter (screen widths)
	_done: boolean,
	_connection: RBXScriptConnection?,
}

local GooWipe = {}
local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable({} :: Fields, Handle))

-- The art (make_wipe_art.py): the hole's radius is R0 of the picture's half-size, at least MIN_FACTOR of it.
GooWipe.HoleRadius = 0.5
GooWipe.MinFactor = 0.875
GooWipe.Edge = 0.035
-- Timing (the reference video: covered with a small glow, then the hole is past the corners in about 0.4 s).
GooWipe.StartDiameter = 0.03 -- screen widths: the glow dot
GooWipe.WaitDiameter = 0.06 -- it swells to this while the respawn is awaited
GooWipe.WaitGrow = 0.35 -- s
GooWipe.Close = 0.25 -- (2026-10-08) s: the ink closes in from the edges onto the glow dot (then it is covered)
GooWipe.Reveal = 0.6 -- s (2026-10-08: was 0.42 with a jump to full speed)
GooWipe.RevealEase = 0.55 -- (2026-10-08) the reveal's u^2 share (the rest is u^4): from rest, then faster
GooWipe.Spin = 25 -- degrees per second: the blob turns a little as it opens
GooWipe.Hold = 0.12 -- least seconds fully covered (after the close)
GooWipe.CoverLead = 0.2 + GooWipe.Close -- RespawnFlow starts the timer's cover this long before the respawn

local DEFAULT_INK = Color3.fromRGB(178, 240, 44)
local PANEL_NAMES = { "GooPanelTop", "GooPanelBottom", "GooPanelLeft", "GooPanelRight" }
local PANEL_INSET = 0.15 -- of the picture: >= (1 - 1/sqrt 2) / 2 covers the turned corners; < 0.2 keeps off the hole

local current: Handle? = nil

-- (2026-10-08) The hole's diameter `t` seconds into the close: from `from` (open past the corners) onto the glow
-- dot, fast at first (still off screen) and easing to a stop on the dot.
function GooWipe.closeDiameter(t: number, from: number): number
	local u = math.clamp(t / GooWipe.Close, 0, 1)
	local eased = 1 - (1 - u) ^ 3
	return from + (GooWipe.StartDiameter - from) * eased
end

-- The hole's diameter (screen widths) `t` seconds into the cover (after the close): the glow dot swelling while it
-- waits (2026-10-08: a smoothstep, so it starts from rest where the close stopped).
function GooWipe.coverDiameter(t: number): number
	local u = math.clamp(t / GooWipe.WaitGrow, 0, 1)
	local eased = u * u * (3 - 2 * u)
	return GooWipe.StartDiameter + (GooWipe.WaitDiameter - GooWipe.StartDiameter) * eased
end

-- The hole's diameter at reveal progress `u` (0..1) from `from` to `to` (screen widths): (2026-10-08) from rest, then
-- ever faster (RevealEase u^2 + the rest u^4), about a third of the screen wide halfway, past the corners at the end.
function GooWipe.revealDiameter(u: number, from: number, to: number): number
	u = math.clamp(u, 0, 1)
	local ease = GooWipe.RevealEase
	return from + (to - from) * (ease * u * u + (1 - ease) * u ^ 4)
end

-- (2026-10-08) The glow's strength `t` seconds after the start: it breathes gently.
local function breathe(t: number): number
	return 0.85 + 0.15 * math.sin(t * 9)
end

-- The diameter (screen widths) at which even the hole's narrowest part is past the screen's corners.
function GooWipe.clearDiameter(width: number, height: number): number
	if width <= 0 then
		return 2
	end
	local halfDiagonal = math.sqrt(width * width + height * height) / 2
	-- hole diameter D = picture size * R0; its narrowest radius (with the soft edge) must pass the corner
	local pictureHalf = halfDiagonal / (GooWipe.HoleRadius * GooWipe.MinFactor - GooWipe.Edge)
	return (pictureHalf * 2 * GooWipe.HoleRadius) / width * 1.04
end

function GooWipe.Supports(gui: ScreenGui?): boolean
	if gui == nil then
		return false
	end
	local root = gui:FindFirstChild("Screen")
	local wipe = if root ~= nil then root:FindFirstChild("GooWipe") else nil
	local hole = if wipe ~= nil then wipe:FindFirstChild("Hole") else nil
	return hole ~= nil and hole:IsA("ImageLabel")
end

local function prepare(gui: ScreenGui): View?
	if not GooWipe.Supports(gui) then
		return nil
	end
	local root = gui:FindFirstChild("Screen") :: GuiObject
	local wipe = root:FindFirstChild("GooWipe") :: GuiObject
	local hole = wipe:FindFirstChild("Hole") :: ImageLabel
	local glowInstance = wipe:FindFirstChild("Glow")
	local panels: { Frame } = {}
	for index, name in PANEL_NAMES do
		local existing = wipe:FindFirstChild(name)
		local panel: Frame
		if existing ~= nil and existing:IsA("Frame") then
			panel = existing
		else
			panel = Instance.new("Frame")
			panel.Name = name
			panel.BorderSizePixel = 0
			panel.BackgroundTransparency = 0
			panel.ZIndex = hole.ZIndex
			panel.Active = false
			panel.Parent = wipe
		end
		panels[index] = panel
	end
	local hidden: { GuiObject } = {}
	for _, child in root:GetChildren() do
		if child ~= wipe and child:IsA("GuiObject") and child.Visible then
			table.insert(hidden, child)
		end
	end
	return {
		Gui = gui,
		Root = root,
		Wipe = wipe,
		Hole = hole,
		Glow = if glowInstance ~= nil and glowInstance:IsA("ImageLabel") then glowInstance else nil,
		Panels = panels,
		Hidden = hidden,
	}
end

-- Draws the hole at `diameter` screen widths (the picture centred; panels cover what it doesn't).
local function draw(view: View, diameter: number, rotation: number, glowAlpha: number)
	local size = view.Root.AbsoluteSize
	local width, height = math.max(size.X, 1), math.max(size.Y, 1)
	local picture = math.max(1, diameter * width / GooWipe.HoleRadius)
	local hole = view.Hole
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromOffset(picture, picture)
	hole.Rotation = rotation
	local glow = view.Glow
	if glow ~= nil then
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.fromOffset(picture, picture)
		glow.Rotation = rotation
		glow.ImageTransparency = 1 - glowAlpha
	end
	-- the panels reach 15 % of the picture inside its edge: the picture turns, and a square turned any way still
	-- covers its inscribed circle, which holds that inner box (0.35 of the picture from the centre: clear of the hole)
	local inset = picture * PANEL_INSET
	local side = math.max(0, (width - picture) / 2 + inset)
	local band = math.max(0, (height - picture) / 2 + inset)
	local top, bottom, left, right = view.Panels[1], view.Panels[2], view.Panels[3], view.Panels[4]
	top.Visible, bottom.Visible = band > 1, band > 1
	left.Visible, right.Visible = side > 1, side > 1
	top.AnchorPoint, top.Position, top.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.new(1, 0, 0, band)
	bottom.AnchorPoint, bottom.Position, bottom.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.new(1, 0, 0, band)
	left.AnchorPoint, left.Position, left.Size = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.new(0, side, 1, 0)
	right.AnchorPoint, right.Position, right.Size = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.new(0, side, 1, 0)
end

local function paint(view: View, ink: Color3)
	view.Hole.ImageColor3 = ink
	local glow = view.Glow
	if glow ~= nil then
		glow.ImageColor3 = Color3.new(1, 1, 1):Lerp(ink, 0.2) -- white, a touch of the ink (the reference's rim)
	end
	for _, panel in view.Panels do
		panel.BackgroundColor3 = ink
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
		view.Wipe.Visible = false
		for _, object in view.Hidden do
			object.Visible = true
		end
		view.Gui.Enabled = false
	end
	if current == self then
		current = nil
	end
	self.Done:Fire(completed)
end

function Handle.StepAt(self: Handle, t: number)
	local view = self._view
	if view == nil or self._done then
		return
	end
	local rotation = GooWipe.Spin * t
	local releaseAt = self._releaseAt
	local reduced = UiFx.IsReducedMotion()
	if (releaseAt == nil or t < releaseAt) and t < GooWipe.Close then
		-- (2026-10-08) closing: the ink flows in from the edges onto the glow dot (reduced motion: the cover fades in)
		local p = t / GooWipe.Close
		if reduced then
			local diameter = GooWipe.StartDiameter
			self._shown = diameter
			draw(view, diameter, rotation, breathe(t) * p)
			view.Hole.ImageTransparency = 1 - p
			for _, panel in view.Panels do
				panel.BackgroundTransparency = 1 - p
			end
		else
			local diameter = GooWipe.closeDiameter(t, self._closeFrom)
			self._shown = diameter
			draw(view, diameter, rotation, breathe(t) * math.clamp(p * 2 - 1, 0, 1))
		end
		return
	end
	if releaseAt == nil or t < releaseAt then
		-- covered: the glow dot, gently breathing
		if reduced then
			view.Hole.ImageTransparency = 0
			for _, panel in view.Panels do
				panel.BackgroundTransparency = 0
			end
		end
		local diameter = GooWipe.coverDiameter(t - GooWipe.Close)
		self._shown = diameter
		draw(view, diameter, rotation, breathe(t))
		if not self._covered then
			self._covered = true
			self.Covered:Fire()
		end
		return
	end
	local u = (t - releaseAt) / GooWipe.Reveal
	local size = view.Root.AbsoluteSize
	local target = GooWipe.clearDiameter(size.X, size.Y)
	if reduced then
		-- no opening: the cover fades out
		view.Hole.ImageTransparency = math.clamp(u, 0, 1)
		for _, panel in view.Panels do
			panel.BackgroundTransparency = math.clamp(u, 0, 1)
		end
		if view.Glow ~= nil then
			(view.Glow :: ImageLabel).ImageTransparency = 1
		end
	else
		local diameter = GooWipe.revealDiameter(u, self._revealFrom, target)
		self._shown = diameter
		-- (2026-10-08) the glow keeps breathing and fades smoothly as the hole opens
		local fadeOut = math.clamp(u, 0, 1)
		draw(view, diameter, rotation, breathe(t) * (1 - 0.8 * fadeOut * fadeOut * (3 - 2 * fadeOut)))
	end
	if u >= 1 then
		finish(self, true)
	end
end

local function now(self: Handle): number
	return os.clock() - self._start
end

function GooWipe.Play(options: PlayOptions): Handle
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
		_start = os.clock(),
		_covered = false,
		_released = false,
		_releaseAt = nil :: number?,
		_revealFrom = GooWipe.WaitDiameter,
		_closeFrom = 2,
		_shown = 0,
		_done = false,
		_connection = nil :: RBXScriptConnection?,
	}, Handle)
	local gui = options.Screen
	local view = if gui ~= nil then prepare(gui) else nil
	if view == nil then
		-- no wipe on this screen: done at once, as InkSplatter does without its screen
		self._covered = true
		self._done = true
		-- (2026-11-12, audit client_ui_meta#17) and, as InkSplatter does, Covered then Done(true) right after, so a caller that
		-- connects after Play still hears them (every caller today checks Supports first or polls IsDone)
		task.defer(function()
			self.Covered:Fire()
			self.Done:Fire(true)
		end)
		return self
	end
	self._view = view
	-- (2026-10-08) the close starts with the hole open past the screen's corners
	local size = view.Root.AbsoluteSize
	self._closeFrom = GooWipe.clearDiameter(size.X, size.Y)
	for _, object in view.Hidden do
		object.Visible = false
	end
	view.Hole.ImageTransparency = 0
	for _, panel in view.Panels do
		panel.BackgroundTransparency = 0
	end
	paint(view, options.Color or DEFAULT_INK)
	view.Wipe.Visible = true
	view.Gui.Enabled = true
	current = self
	self:StepAt(0)
	if options.Sound ~= false then
		UiFx.PlaySound(UiFx.Sounds.SplatIn)
	end
	if options.Manual ~= true then
		self._connection = RunService.Heartbeat:Connect(function()
			self:StepAt(now(self))
		end)
	end
	return self
end

-- The view under the cover is ready: the hole opens once the cover has held for at least Hold.
function Handle.Release(self: Handle, at: number?)
	if self._done or self._released then
		return
	end
	self._released = true
	local t = at or now(self)
	self._releaseAt = math.max(t, GooWipe.Close + (self._options.Hold or GooWipe.Hold)) -- (2026-10-08) covered first
	self._revealFrom = math.max(self._shown, GooWipe.StartDiameter)
	if self._options.Sound ~= false then
		UiFx.PlaySound(UiFx.Sounds.SplatClear)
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

function Handle.GetPhase(self: Handle): Phase
	if self._done then
		return "Done"
	end
	if not self._covered then
		return "Closing" -- (2026-10-08)
	end
	return if self._releaseAt ~= nil then "Clearing" else "Covered"
end

-- The hole's diameter last drawn (screen widths).
function Handle.GetDiameter(self: Handle): number
	return self._shown
end

function GooWipe.IsPlaying(): boolean
	return current ~= nil
end

return GooWipe
