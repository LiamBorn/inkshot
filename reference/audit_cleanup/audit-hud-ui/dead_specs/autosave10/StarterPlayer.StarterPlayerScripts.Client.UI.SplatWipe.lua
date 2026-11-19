--!strict
--[[
	SplatWipe — the respawn transition as an ink splat (reference/ui_motion/PLAN.md §4.2). User request 2026-10-09:
	"just do the respawn animation right at the end, where it is spawning the user back in the match": it replaces
	GooWipe for the respawn only (MatchHud's RespawnFlow); the lobby's deploy splatter is unchanged.

	Cover: five splats of the player's ink land one after another (InkSplat Wipe preset, 0.045 plan s apart),
	throwing big droplets across what is still showing; a solid ink backdrop seals the gaps, and then it counts as
	covered. Reveal (after Release, once the respawn has swapped the view under it): a splat-shaped hole (Splat1's
	outline) blasts open from the centre, fast at first, with a white flash on its rim, and it is done once even its
	narrowest valley is past the screen's corners. Everything plays at InkSplat.TimeScale (1/4 speed).

	It plays on the InkSplatterScreen (the Transition layer) using the template's Screen.SplatWipe (hidden):
	  Cover1..Cover5   white splat art (the screen's own five splats), placed to cover (painted with the ink)
	  Backdrop         a Frame that seals the cover (painted with the ink)
	  Hole             white art: opaque with Splat1 cut out, centred on its body (painted with the ink)
	  Rim              white art: a ring just outside the hole's outline (stays white)
	The binder adds four solid ink panels around the Hole while it is smaller than the screen, and a droplet layer.
	The screen's other parts (the splatter's splats) are hidden while it plays and restored after.

	  local handle = SplatWipe.Play({ Color = ownInk, Hold = 0.12, Screen = inkSplatterScreen })
	  handle:IsCovered()  handle:Release()  handle:IsDone()  handle:Cancel()  handle:GetPhase()
	  handle.Covered / handle.Done (Signals) — the same handle as GooWipe and InkSplatter (RespawnFlow's subset)
	Options.Manual = true: no Heartbeat; specs drive it with handle:StepAt(t).
	(2026-10-13, the menus' open wipe: UiScreens.OpenWipe) Options.Skip = real seconds of the wipe already played when it
	starts: Skip = SplatWipe.coverTime() starts covered (no landing, no splat-in cue), then Release blasts the hole open.
	(2026-10-12, user: "Full death animation playing" in the published game) With Roblox's Reduce Motion setting on
	(UiFx.IsReducedMotion) the wipe was only a fade. The template part's attribute FullMotion = true plays the whole
	wipe anyway (reducedFor); FullMotion = false honours the setting again (rollback).
	(2026-11-06, user: "Speed up the animation/effect when someone is opening up a UI Frame or just spawning into a
	match ... Opening should be a lot quicker"; reference/wipe_speed) Options.Speed plays the whole wipe (landing,
	droplets, seal, blast, rim flash) that many times faster; default 1, so the respawn and the match end keep their pace.
	Hold stays real seconds; Skip is seconds of the wipe at Speed 1; StepAt / Release take real seconds since the start.
	The match-entry wipes (LobbyController's SPAWN deploy, MatchmakingController's teleport cover, MatchTripController's
	arrival) pass Speed = SplatWipe.spawnSpeed(): this module's attribute SpawnSpeed, else SplatWipe.SpawnSpeed (2);
	SpawnSpeed = 1 is the rollback. The menus' open wipe has its own Speed attribute (UiScreens.OpenWipe).
	Pure: SplatWipe.coverTime(speed?), SplatWipe.spawnSpeed(), SplatWipe.revealDiameter(u, from, to),
	SplatWipe.clearDiameter(width, height).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local InkSplat = require(script.Parent.InkSplat)
local InkSplatter = require(script.Parent.InkSplatter)
local UiFx = require(script.Parent.UiFx)

type Signal<T...> = Signal.Signal<T...>

export type PlayOptions = {
	Color: Color3?, -- the ink (default lime)
	Hold: number?, -- least real seconds fully covered (default 0.12)
	Screen: ScreenGui?, -- the InkSplatterScreen clone
	Sound: boolean?, -- default true
	Manual: boolean?, -- specs: no Heartbeat, StepAt drives it
	Skip: number?, -- (2026-10-13) seconds of the wipe (at Speed 1) already played at the start (coverTime(): starts covered)
	Speed: number?, -- (2026-11-06) the whole wipe plays this many times faster (default 1; Hold stays real seconds)
}

export type Phase = "Covering" | "Covered" | "Clearing" | "Done"

type Cover = { Image: ImageLabel, Scale: UIScale, Rotation: number, Sign: number }

type View = {
	Gui: ScreenGui,
	Root: GuiObject,
	Wipe: GuiObject,
	Covers: { Cover },
	Backdrop: GuiObject?,
	Hole: ImageLabel,
	Rim: ImageLabel?,
	Panels: { Frame },
	Hidden: { GuiObject },
	Layer: Frame,
	Spray: InkSplat.Spray,
	FullMotion: boolean, -- (2026-10-12) Screen.SplatWipe's FullMotion attribute: the whole wipe even with Reduce Motion on
}

type Fields = {
	Covered: Signal<()>,
	Done: Signal<boolean>,
	_options: PlayOptions,
	_view: View?,
	_start: number,
	_speed: number, -- (2026-11-06) Options.Speed: the wipe's clock runs this many times faster than real time
	_covered: boolean,
	_released: boolean,
	_releaseAt: number?, -- real s after the start the reveal begins
	_shown: number, -- the hole picture's last size (screen widths; 0 while covering)
	_launched: { boolean },
	_done: boolean,
	_connection: RBXScriptConnection?,
}

local SplatWipe = {}
local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable({} :: Fields, Handle))

-- The hole art (reference/ui_motion/build/art/make_wipe_art.py): Splat1's narrowest valley sits 0.2158 of the
-- picture's side from its centre; Edge leaves room for the soft outline.
SplatWipe.HoleValley = 0.2158
SplatWipe.Edge = 0.006
-- Plan seconds (PLAN.md §2.2), played at InkSplat.TimeScale.
SplatWipe.CoverGap = 0.045 -- between the cover splats
SplatWipe.Seal = 0.28 -- the backdrop seals the cover
SplatWipe.Cover = 0.3 -- covered (Covered fires)
SplatWipe.Reveal = 0.45 -- the hole's blast
SplatWipe.RimFlash = 0.14 -- the rim's white flash fades
SplatWipe.StartDiameter = 0.06 -- screen widths: the hole picture when the reveal starts
SplatWipe.Overshoot = 1.15 -- the blast aims this far past the clear size (it is done once clear)
SplatWipe.Spin = 0 -- degrees per plan second (it doesn't turn: its lobes reach close to the picture's edge)
SplatWipe.Hold = 0.12 -- least real seconds fully covered
-- RespawnFlow starts the timer's cover this long (real s) before the respawn: covered with a little margin.
SplatWipe.CoverLead = InkSplat.scaled(0.35)
-- (2026-11-06) The match-entry wipes' pace (spawnSpeed(): this module's SpawnSpeed attribute wins; 1 = the old pace).
SplatWipe.SpawnSpeed = 2
SplatWipe.MaxSpeed = 10
-- (2026-11-12, audit client_ui_meta#17) real seconds a cover may wait for its Release before it opens by itself. Every
-- caller releases far sooner (the longest: MatchHud's respawn / leave cover, RespawnFlow LeaveWait 8 s + a kept timer
-- cover 3 s + CharacterWait 1.2 s); this only ends a cover whose caller stopped before releasing it.
SplatWipe.MaxHold = 20

local DEFAULT_INK = Color3.fromRGB(178, 240, 44)
local PANEL_NAMES = { "SplatPanelTop", "SplatPanelBottom", "SplatPanelLeft", "SplatPanelRight" }
local PANEL_INSET = 0.04 -- of the picture: the panels overlap its edge (no seam); the hole stops 0.4375 of the picture
-- from its centre (make_wipe_art.py), so a 0.0625 solid margin stays clear of them (it never turns)
local REDUCED_FADE = 0.12 -- plan s
-- Big droplets thrown while the cover lands: { cover index, plan s }.
local SPRAYS: { { number } } = { { 1, 0.02 }, { 3, 0.11 } }
local SPRAY_OPTIONS: InkSplat.SprayOptions = {
	Count = 6,
	Distance = { 0.25, 0.8 },
	Size = { 24, 52 },
	Start = 0.35,
	Hold = 0.6,
	Fade = 0.3,
}

local current: Handle? = nil
-- (2026-11-12, audit client_ui_meta#1 = fix 8) One droplet spray per layer, reused by every wipe (InkSplatter keeps one
-- view per screen the same way): a new Spray each Play left its droplets in the layer for the session (12 per wipe, 132
-- after 11 in the audit's playtest). Strong keys; a layer leaves when it is destroyed.
local sprays: { [Frame]: InkSplat.Spray } = {}
local function sprayFor(layer: Frame): InkSplat.Spray
	local cached = sprays[layer]
	if cached ~= nil then
		return cached
	end
	local spray = InkSplat.Spray.new(layer)
	sprays[layer] = spray
	layer.Destroying:Once(function()
		if sprays[layer] == spray then
			sprays[layer] = nil
		end
	end)
	return spray
end

-- (2026-10-12) Reduced motion for this wipe: Roblox's Reduce Motion setting, unless the template part asks for the full
-- wipe (View.FullMotion).
local function reducedFor(view: View?): boolean
	return UiFx.IsReducedMotion() and not (view ~= nil and view.FullMotion)
end

-- (2026-11-06) A usable Speed: a positive number (clamped to 0.1..MaxSpeed), else `fallback`.
local function speedOf(value: any, fallback: number): number
	if type(value) == "number" and value > 0 and value == value then
		return math.clamp(value, 0.1, SplatWipe.MaxSpeed)
	end
	return fallback
end

-- Real seconds from the start until the screen is covered (at `speed`, default 1).
function SplatWipe.coverTime(speed: number?): number
	return InkSplat.scaled(SplatWipe.Cover) / speedOf(speed, 1)
end

-- (2026-11-06) The match-entry wipes' Speed: this module's SpawnSpeed attribute, else SplatWipe.SpawnSpeed.
function SplatWipe.spawnSpeed(): number
	return speedOf(script:GetAttribute("SpawnSpeed"), SplatWipe.SpawnSpeed)
end

-- The hole picture's size at reveal progress `u` (0..1) from `from` to `to` (screen widths): fast at first (cubic
-- ease-out), like a splat hitting.
function SplatWipe.revealDiameter(u: number, from: number, to: number): number
	u = math.clamp(u, 0, 1)
	return from + (to - from) * (1 - (1 - u) ^ 3)
end

-- The picture size (screen widths) at which even the hole's narrowest valley is past the screen's corners.
function SplatWipe.clearDiameter(width: number, height: number): number
	if width <= 0 then
		return 5
	end
	local halfDiagonal = math.sqrt(width * width + height * height) / 2
	return halfDiagonal / (SplatWipe.HoleValley - SplatWipe.Edge) / width
end

function SplatWipe.Supports(gui: ScreenGui?): boolean
	if gui == nil then
		return false
	end
	local root = gui:FindFirstChild("Screen")
	local wipe = if root ~= nil then root:FindFirstChild("SplatWipe") else nil
	local hole = if wipe ~= nil then wipe:FindFirstChild("Hole") else nil
	return hole ~= nil and hole:IsA("ImageLabel")
end

local function prepare(gui: ScreenGui): View?
	if not SplatWipe.Supports(gui) then
		return nil
	end
	local root = gui:FindFirstChild("Screen") :: GuiObject
	local wipe = root:FindFirstChild("SplatWipe") :: GuiObject
	local hole = wipe:FindFirstChild("Hole") :: ImageLabel
	local rimInstance = wipe:FindFirstChild("Rim")
	local backdropInstance = wipe:FindFirstChild("Backdrop")
	local covers: { Cover } = {}
	for index = 1, 9 do
		local image = wipe:FindFirstChild("Cover" .. index)
		if image == nil or not image:IsA("ImageLabel") then
			break
		end
		local scale = image:FindFirstChild("WipeScale")
		if scale == nil or not scale:IsA("UIScale") then
			local made = Instance.new("UIScale")
			made.Name = "WipeScale"
			made.Parent = image
			scale = made
		end
		local authored = image:GetAttribute("HomeRotation")
		if type(authored) ~= "number" then
			image:SetAttribute("HomeRotation", image.Rotation)
			authored = image.Rotation
		end
		table.insert(covers, { Image = image, Scale = scale :: UIScale, Rotation = authored :: number, Sign = if index % 2 == 1 then 1 else -1 })
	end
	local panels: { Frame } = {}
	for index, name in PANEL_NAMES do
		local existing = wipe:FindFirstChild(name)
		local panel: Frame
		if existing ~= nil and existing:IsA("Frame") then
			panel = existing
		else
			panel = Instance.new("Frame")
			panel.Name = name
			panel.Archivable = false
			panel.BorderSizePixel = 0
			panel.ZIndex = hole.ZIndex
			panel.Active = false
			panel.Parent = wipe
		end
		panels[index] = panel
	end
	local topZ = hole.ZIndex
	if rimInstance ~= nil and rimInstance:IsA("GuiObject") then
		topZ = math.max(topZ, rimInstance.ZIndex)
	end
	local layer = InkSplat.layer(wipe, "SplatDroplets", topZ + 1)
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
		Covers = covers,
		Backdrop = if backdropInstance ~= nil and backdropInstance:IsA("GuiObject") then backdropInstance else nil,
		Hole = hole,
		Rim = if rimInstance ~= nil and rimInstance:IsA("ImageLabel") then rimInstance else nil,
		Panels = panels,
		Hidden = hidden,
		Layer = layer,
		Spray = sprayFor(layer), -- (2026-11-12, audit fix 8) one per layer, reused
		FullMotion = wipe:GetAttribute("FullMotion") == true,
	}
end

local function paint(view: View, ink: Color3)
	for _, cover in view.Covers do
		cover.Image.ImageColor3 = ink
	end
	if view.Backdrop ~= nil then
		(view.Backdrop :: GuiObject).BackgroundColor3 = ink
	end
	view.Hole.ImageColor3 = ink
	for _, panel in view.Panels do
		panel.BackgroundColor3 = ink
	end
end

local function setCovers(view: View, shown: boolean)
	for _, cover in view.Covers do
		cover.Image.Visible = shown
	end
	if view.Backdrop ~= nil then
		(view.Backdrop :: GuiObject).Visible = shown
	end
end

local function setHole(view: View, shown: boolean)
	view.Hole.Visible = shown
	if view.Rim ~= nil then
		(view.Rim :: ImageLabel).Visible = shown
	end
	for _, panel in view.Panels do
		panel.Visible = shown
	end
end

-- Draws the hole picture `diameter` screen widths across (centred, turned); panels cover what it doesn't.
local function drawHole(view: View, diameter: number, rotation: number, rimAlpha: number)
	local size = view.Root.AbsoluteSize
	local width, height = math.max(size.X, 1), math.max(size.Y, 1)
	local picture = math.max(1, diameter * width)
	local hole = view.Hole
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromOffset(picture, picture)
	hole.Rotation = rotation
	local rim = view.Rim
	if rim ~= nil then
		rim.AnchorPoint = Vector2.new(0.5, 0.5)
		rim.Position = UDim2.fromScale(0.5, 0.5)
		rim.Size = UDim2.fromOffset(picture, picture)
		rim.Rotation = rotation
		rim.ImageTransparency = 1 - rimAlpha
	end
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
		view.Spray:Clear()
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

-- (2026-11-06) One frame at `t` seconds on the wipe's own clock (real seconds x Speed: every timing below is at Speed 1).
local function step(self: Handle, t: number)
	local view = self._view
	if view == nil or self._done then
		return
	end
	local reduced = reducedFor(view)
	local releaseAt = self._releaseAt
	local now = self._start + t
	if releaseAt == nil or t < releaseAt then
		-- covering, then covered: the splats land one after another and the backdrop seals them
		setHole(view, false)
		setCovers(view, true)
		local seal = InkSplat.scaled(if reduced then REDUCED_FADE else SplatWipe.Seal)
		for index, cover in view.Covers do
			local at = InkSplat.scaled(SplatWipe.CoverGap * (index - 1))
			local pose = if reduced then { Scale = 1, Rotation = 0, Alpha = 0 } else InkSplat.land(t - at, InkSplat.Presets.Wipe, cover.Sign)
			cover.Scale.Scale = math.max(pose.Scale, 0.001)
			cover.Image.Rotation = cover.Rotation + pose.Rotation
			cover.Image.ImageTransparency = 1 - pose.Alpha
		end
		local backdrop = view.Backdrop
		if backdrop ~= nil then
			backdrop.BackgroundTransparency = if reduced then 1 - math.clamp(t / seal, 0, 1) elseif t >= seal then 0 else 1
		end
		if not reduced then
			for index, spray in SPRAYS do
				local cover = view.Covers[spray[1]]
				if not self._launched[index] and cover ~= nil and t >= InkSplat.scaled(spray[2]) then
					self._launched[index] = true
					local image = cover.Image
					local rootAt = view.Layer.AbsolutePosition
					local centre = image.AbsolutePosition + image.AbsoluteSize / 2 - rootAt
					view.Spray:Launch(now, centre, image.AbsoluteSize.X / 2, view.Hole.ImageColor3, SPRAY_OPTIONS)
				end
			end
		end
		view.Spray:Step(now)
		self._shown = 0
		local coverAt = if reduced then seal else SplatWipe.coverTime()
		if t >= coverAt and not self._covered then
			self._covered = true
			self.Covered:Fire()
		end
		-- (2026-11-12, audit client_ui_meta#17) MaxHold without a Release: open as Release would (Hold is long past by then)
		if self._covered and not self._released and t >= coverAt + SplatWipe.MaxHold * self._speed then
			self._released = true
			self._releaseAt = t
			if self._options.Sound ~= false then
				UiFx.PlaySound(UiFx.Sounds.SplatClear)
			end
		end
		return
	end
	-- clearing: the splat-shaped hole blasts open
	setCovers(view, false)
	view.Spray:Clear()
	local u = (t - releaseAt) / InkSplat.scaled(if reduced then REDUCED_FADE else SplatWipe.Reveal)
	local size = view.Root.AbsoluteSize
	local clear = SplatWipe.clearDiameter(size.X, size.Y)
	if reduced then
		-- no blast: the cover fades out
		setHole(view, true)
		drawHole(view, 0.001, 0, 0)
		local fade = math.clamp(u, 0, 1)
		view.Hole.ImageTransparency = fade
		for _, panel in view.Panels do
			panel.BackgroundTransparency = fade
		end
		if u >= 1 then
			finish(self, true)
		end
		return
	end
	setHole(view, true)
	view.Hole.ImageTransparency = 0
	for _, panel in view.Panels do
		panel.BackgroundTransparency = 0
	end
	local diameter = SplatWipe.revealDiameter(u, SplatWipe.StartDiameter, clear * SplatWipe.Overshoot)
	self._shown = diameter
	local rimAlpha = 0.95 * (1 - math.clamp((t - releaseAt) / InkSplat.scaled(SplatWipe.RimFlash), 0, 1))
	drawHole(view, diameter, SplatWipe.Spin * t / InkSplat.TimeScale, rimAlpha)
	if diameter >= clear or u >= 1 then
		finish(self, true)
	end
end

-- `t`: real seconds since the start (specs drive a Manual wipe with it).
function Handle.StepAt(self: Handle, t: number)
	step(self, t * self._speed)
end

local function elapsed(self: Handle): number
	return os.clock() - self._start
end

function SplatWipe.Play(options: PlayOptions): Handle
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
		_speed = speedOf(options.Speed, 1),
		_covered = false,
		_released = false,
		_releaseAt = nil :: number?,
		_shown = 0,
		_launched = {},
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
	for _, object in view.Hidden do
		object.Visible = false
	end
	paint(view, options.Color or DEFAULT_INK)
	setHole(view, false)
	view.Wipe.Visible = true
	view.Gui.Enabled = true
	current = self
	-- (2026-10-13) Skip: that much of the wipe has already played (its sprays are spent; covered: no splat-in cue)
	local skip = math.max(0, options.Skip or 0)
	if skip > 0 then
		self._start -= skip / self._speed
		for index, spray in SPRAYS do
			if InkSplat.scaled(spray[2]) <= skip then
				self._launched[index] = true
			end
		end
	end
	step(self, skip) -- (2026-11-06) on the wipe's clock: exact at any Speed
	if options.Sound ~= false and skip < SplatWipe.coverTime() then
		UiFx.PlaySound(UiFx.Sounds.SplatIn)
	end
	if options.Manual ~= true then
		self._connection = RunService.Heartbeat:Connect(function()
			self:StepAt(elapsed(self))
		end)
	end
	return self
end

-- The view under the cover is ready: the hole blasts open once the cover has held for at least Hold.
function Handle.Release(self: Handle, at: number?)
	if self._done or self._released then
		return
	end
	self._released = true
	-- (2026-11-06) on the wipe's clock (x Speed); Hold stays real seconds
	local t = (at or elapsed(self)) * self._speed
	local coverAt = if reducedFor(self._view) then InkSplat.scaled(REDUCED_FADE) else SplatWipe.coverTime()
	self._releaseAt = math.max(t, coverAt + (self._options.Hold or SplatWipe.Hold) * self._speed)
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
		return "Covering"
	end
	return if self._releaseAt ~= nil then "Clearing" else "Covered"
end

-- The hole picture's size last drawn (screen widths; 0 while covering).
function Handle.GetDiameter(self: Handle): number
	return self._shown
end

function SplatWipe.IsPlaying(): boolean
	return current ~= nil
end

return SplatWipe
