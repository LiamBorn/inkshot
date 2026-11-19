--!strict
--[[
	UiFx — the wave H UI kit for every button and panel of the designer's screens (Documentation/WAVE_H.md
	§4.7). Behaviour lives here, never in LocalScripts inside the UI.

	Buttons
	  UiFx.Button(button, options?) -> ButtonHandle      idempotent (same handle; options merge)
	      hover / press / gamepad-select / disabled states (ButtonState) with smooth tweens: a UIScale
	      "UiFxScale" (hover 1.04, press 0.95), the designer's state layers (Hover / Pressed or StateHovered
	      / StatePressed children) shown per state, disabled dims the art (ImageColor3 / TextColor3 x 0.5);
	      drips (children Drip, Drip1, Drip2, Drip3...) are HIDDEN at rest (tucked behind the art: zero
	      height and invisible), grow out from behind and run down into their authored shape on hover /
	      gamepad selection (small overshoot, staggered), retract on leave; a click pulls them up, drips them
	      down fast past the authored length, then settles (still hovered) or retracts; a touch press drips
	      them down fast and they retract shortly after the release; sounds through the configured player (hover
	      "UiHover", activation "UiClick", disabled "UiError", drip "UiDrip"); a gamepad selection ring
	      (SelectionImageObject); on touch devices a transparent hit area brings small buttons up to
	      MinTouchSize px. A button whose DripStyle (option, else its "DripStyle" attribute) is "Ooze" keeps
	      its drips on the authored shape and oozes them while hovered / selected (DripMath.Ooze: down past
	      the authored length, hang, back up, rest, again); leaving / Reset bring them back to the shape.
	  handle.Activated: Signal<()>   fires for clicks, taps, gamepad A and UiFx.Activate — connect THIS,
	                                 not button.Activated (it skips disabled buttons and includes the hit
	                                 area and programmatic activations)
	  handle.StateChanged: Signal<(Visual)>
	  handle:SetDisabled(bool)  handle:IsDisabled()  handle:GetVisual()  handle:Splash()  handle:Destroy()
	  UiFx.Get(button) -> ButtonHandle?     UiFx.Activate(button) -> boolean (a keyboard shortcut, e.g. F)
	  UiFx.BindAll(root, options?) -> number     UiFx.ResetButtons(root)   (a screen was hidden)
	Drips (any GuiObject: buttons, vote panels, weapon cards)
	  UiFx.Drips(container, { RestHidden?, Style? }) -> DripSet?   buttons bind theirs RestHidden (the kit
	      default for every button); panels rest on the authored shape; Style "Ooze" rests on the authored
	      shape and Extend oozes until Rest / Snap   :Extend() :Rest(delay?) :Splash(settleExtended?)
	      :Press() :Intro() :Snap(stretch?) :IsExtended() :IsHidden() :IsOozing() :GetState()
	Gamepad
	  UiFx.SelectionRingFor(gui) -> Frame    UiFx.Select(object?)   UiFx.FirstSelectable(root) -> GuiObject?
	  UiFx.LinkSelection(list, "Vertical" | "Horizontal", wrap?)    UiFx.LinkGrid(rows, wrap?)
	Colour
	  UiFx.ShadeSequence(color, amount?) -> ColorSequence     (white art: light top, colour, dark bottom)
	  UiFx.Gradient(target, Color3 | ColorSequence, options?) -> UIGradient    UiFx.ClearGradient(target)
	  UiFx.Shine(target, options?) -> Shine   a soft light band sweeping over an image (none with reduced
	                                          motion); options Period / Width / Strength / Rotation, and
	                                          Sweep / Easing (a pass) / Mask (the band's shape: a white
	                                          silhouette for coloured art)
	  UiFx.TeamColor(teamId) -> Color3?   UiFx.PaintOwnerColor(ownerId) -> Color3?
	Text
	  UiFx.SetText(label, text)   also sets its copy ("<Name>Shadow", or "Shadow" next to "Text")
	Setup / motion / sound
	  UiFx.Configure({ PlaySound = (cue) -> (), ReducedMotion = boolean? })   (UiScreens does it)
	  UiFx.PlaySound(cue | false | nil)   UiFx.IsReducedMotion()   UiFx.Tween(instance, seconds | TweenInfo,
	  goals) -> Tween?   UiFx.Sounds (cue names)   UiFx.Timing (durations)
	  UiFx.HonorsReducedMotion()   UiFx.resolveReduced(override, honor, robloxValue) -> boolean (pure: the rule)
	Reduced motion (Configure, else GuiService.ReducedMotionEnabled, the Roblox accessibility setting, ONLY while this
	module's HonorReducedMotion attribute is true): drips only fade in / out (authored shape, no growth), no shine, no
	scale bounces; state layers, dimming and sounds stay. (2026-10-12, live fix, user: "Reduce Motion: ignore it
	game-wide — every animation plays in full for everyone, like in Studio. One switch; can be reverted.") The
	switch is off by default (attribute false / absent): every player gets the full motion; true = the rollback
	(reference/live_fix_motion/CHANGES.md).
	Owner: Chat 30.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local ButtonState = require(script.ButtonState)
local DripMath = require(script.DripMath)

type Signal<T...> = Signal.Signal<T...>
type Visual = ButtonState.Visual
type ButtonEvent = ButtonState.Event
type Pose = DripMath.Pose

export type SoundPlayer = (cue: string) -> ()

export type ButtonOptions = {
	Sound: (string | false)?, -- activation cue (default "UiClick"); false = silent
	HoverSound: (string | false)?, -- default "UiHover"
	DisabledSound: (string | false)?, -- default "UiError"
	DripSound: (string | false)?, -- default "UiDrip" (only buttons with drips)
	Drips: boolean?, -- default true (when Drip* children exist)
	DripStyle: DripMath.Style?, -- default: the button's "DripStyle" attribute, else "Run" (rest hidden)
	HoverScale: number?, -- default 1.04
	PressScale: number?, -- default 0.95
	MinTouchSize: number?, -- px; default 44 (touch devices only; 0 = never add a hit area)
	SelectionRing: boolean?, -- default true
	OnActivated: (() -> ())?,
}

export type GradientOptions = {
	Rotation: number?, -- default 90 (top -> bottom)
	Amount: number?, -- ShadeSequence amount for a Color3 (default 0.22)
	UseExisting: boolean?, -- default true: recolour the target's own UIGradient instead of adding one
}

export type ShineOptions = {
	Period: number?, -- seconds between sweeps (default 3.6)
	Width: number?, -- half-width of the band, 0..0.5 (default 0.12)
	Strength: number?, -- 0..1 (default 0.35)
	Rotation: number?, -- degrees (default 20)
	Sweep: number?, -- seconds one pass takes (default 35 % of Period); it waits out the rest of the period
	Easing: Enum.EasingStyle?, -- of a pass, in-out (default Sine); Linear crosses at an even speed
	Mask: string?, -- the band's shape (default: the target's own image, i.e. white art). For coloured art a
	-- white silhouette of it, same framing: a copy of coloured art can't brighten it
}

export type Shine = { Destroy: (self: Shine) -> () }

local SOUNDS = table.freeze({
	Hover = "UiHover",
	Click = "UiClick",
	Confirm = "UiConfirm",
	Back = "UiBack",
	Error = "UiError",
	Drip = "UiDrip",
	Open = "UiOpen",
	Close = "UiClose",
	SplatIn = "UiSplatIn",
	SplatClear = "UiSplatClear",
	VoteTick = "UiVoteTick",
	VoteLock = "UiVoteLock",
})

local TIMING = table.freeze({
	Hover = 0.16,
	Press = 0.07,
	Release = 0.14,
	Pulse = 0.08, -- press flash of a gamepad / keyboard activation
	DripGrow = 0.26, -- hidden -> overshoot (hover / selection)
	DripSettle = 0.16, -- overshoot / drop -> the authored shape
	DripRetract = 0.22, -- back behind the art
	DripStagger = 0.05,
	DripPull = 0.08, -- click: pulled up
	DripDrop = 0.14, -- click / touch press: down fast past the authored length
	DripHold = 0.05, -- a dropped drip hangs this long before it retracts
	DripTouchRelease = 0.12, -- a touch release retracts the drips this much later
	DripFade = 0.15, -- reduced motion: fade in / out
	DripIntro = 0.45,
	OozeResume = 0.45, -- Ooze: a click's pull + drop + settle, then the ooze resumes (still hovered)
	PointerActivation = 0.25, -- an activation this soon after a pointer release was that click
})

local DEFAULT_HOVER_SCALE = 1.04
local DEFAULT_PRESS_SCALE = 0.95
local DEFAULT_MIN_TOUCH = 44
local DIM = 0.5 -- disabled art colour multiplier
local SCALE_NAME = "UiFxScale"
local HIT_AREA_NAME = "UiFxHitArea"
local GRADIENT_NAME = "UiFxGradient"
local SHINE_NAME = "UiFxShine"
local RING_NAME = "UiFxSelectionRing"
local LAYER_NAMES = { Hover = { "Hover", "StateHovered" }, Pressed = { "Pressed", "StatePressed" } }
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local UiFx = {}

UiFx.Sounds = SOUNDS
UiFx.Timing = TIMING
UiFx.ButtonState = ButtonState
UiFx.DripMath = DripMath

------------------------------------------------------------------------------------------------
-- Setup, sound and motion
------------------------------------------------------------------------------------------------

local soundPlayer: SoundPlayer? = nil
local reducedOverride: boolean? = nil

function UiFx.Configure(options: { PlaySound: SoundPlayer?, ReducedMotion: boolean? })
	if type(options) ~= "table" then
		error("UiFx.Configure: options must be a table", 2)
	end
	if options.PlaySound ~= nil then
		soundPlayer = options.PlaySound
	end
	if options.ReducedMotion ~= nil then
		reducedOverride = options.ReducedMotion == true
	end
end

-- Forgets the configuration (specs).
function UiFx.ResetConfiguration()
	soundPlayer = nil
	reducedOverride = nil
end

function UiFx.PlaySound(cue: (string | false)?)
	if type(cue) ~= "string" or cue == "" then
		return
	end
	local player = soundPlayer
	if player ~= nil then
		local ok, err = pcall(function(): string?
			player(cue)
			return nil
		end)
		if not ok then
			warn("[UiFx] sound " .. cue .. ": " .. tostring(err))
		end
	end
end

-- (2026-10-12, live fix: Reduce Motion ignored game-wide) The rule, pure (specs): a Configure override wins; otherwise
-- Roblox's Reduce Motion setting (robloxValue) counts only when the switch (honor) is on.
function UiFx.resolveReduced(override: boolean?, honor: boolean, robloxValue: boolean?): boolean
	if override ~= nil then
		return override == true
	end
	return honor == true and robloxValue == true
end

-- (2026-10-12) The rollback switch: this module's HonorReducedMotion attribute. true = honour Roblox's Reduce Motion
-- setting again; false / absent (the default) = the full motion for everyone, like in Studio.
function UiFx.HonorsReducedMotion(): boolean
	return script:GetAttribute("HonorReducedMotion") == true
end

function UiFx.IsReducedMotion(): boolean
	if reducedOverride ~= nil then
		return reducedOverride
	end
	local honor = UiFx.HonorsReducedMotion()
	local roblox: boolean? = nil
	if honor then -- (2026-10-12) Roblox's setting is read only while the switch is on
		local ok, value = pcall(function(): any
			return (GuiService :: any).ReducedMotionEnabled
		end)
		roblox = ok and value == true
	end
	return UiFx.resolveReduced(nil, honor, roblox)
end

-- A tween that is played at once (instant set with reduced motion or a zero duration).
function UiFx.Tween(instance: Instance, info: TweenInfo | number, goals: { [string]: any }): Tween?
	local tweenInfo = if typeof(info) == "TweenInfo"
		then info
		else TweenInfo.new(info :: number, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if UiFx.IsReducedMotion() or tweenInfo.Time <= 0 then
		for key, value in goals do
			(instance :: any)[key] = value
		end
		return nil
	end
	local tween = TweenService:Create(instance, tweenInfo, goals)
	tween:Play()
	return tween
end

------------------------------------------------------------------------------------------------
-- Drips
------------------------------------------------------------------------------------------------

type DripItem = {
	Image: GuiObject,
	Rest: Pose, -- the authored rect (the shown shape)
	Index: number,
	Token: number,
	Tween: Tween?,
	Fade: Tween?,
	Stretch: number, -- the last target
	Transparency: number, -- authored ImageTransparency (reduced-motion fades come back to it)
	Visible: boolean, -- authored Visible (restored by Destroy)
}

type DripFields = {
	Container: GuiObject,
	RestHidden: boolean,
	Style: DripMath.Style,
	_items: { DripItem },
	_extended: boolean,
	_destroyed: boolean,
	_ooze: RBXScriptConnection?, -- the per-frame ooze while extended (Style "Ooze")
	_oozeToken: number,
}

export type DripOptions = {
	RestHidden: boolean?, -- rest = hidden behind the art (buttons); default false = the authored shape (panels)
	Style: DripMath.Style?, -- "Ooze": rests on the authored shape (RestHidden ignored), Extend oozes
}

local DripSet = {}
DripSet.__index = DripSet

export type DripSet = typeof(setmetatable({} :: DripFields, DripSet))

-- Strong keys on purpose (weak Instance keys can be collected while the Instance still exists);
-- entries leave on Destroy / Destroying.
local dripSets: { [Instance]: DripSet } = {}

local function poseOf(image: GuiObject): Pose
	return { Position = image.Position, Size = image.Size, AnchorPoint = image.AnchorPoint }
end

local function setPose(image: GuiObject, pose: Pose)
	image.AnchorPoint = pose.AnchorPoint
	image.Position = pose.Position
	image.Size = pose.Size
end

local function imageTransparency(image: GuiObject): number
	if image:IsA("ImageLabel") or image:IsA("ImageButton") then
		return (image :: any).ImageTransparency
	end
	return 0
end

local function setImageTransparency(image: GuiObject, value: number)
	if image:IsA("ImageLabel") or image:IsA("ImageButton") then
		(image :: any).ImageTransparency = value
	end
end

local function cancelItem(item: DripItem)
	item.Token += 1
	local current = item.Tween
	if current ~= nil then
		current:Cancel()
		item.Tween = nil
	end
	local fade = item.Fade
	if fade ~= nil then
		fade:Cancel()
		item.Fade = nil
		setImageTransparency(item.Image, item.Transparency)
	end
end

-- Instantly to `stretch`; a hidden stretch is also made invisible (no sliver at any resolution).
local function snapItem(item: DripItem, stretch: number)
	cancelItem(item)
	item.Stretch = stretch
	setPose(item.Image, DripMath.stretched(item.Rest, stretch))
	item.Image.Visible = not DripMath.isHidden(stretch)
end

-- Tweens a drip's height to `stretch` (shown at once when growing; hidden when it lands on zero).
local function dripTo(
	item: DripItem,
	stretch: number,
	seconds: number,
	style: Enum.EasingStyle,
	direction: Enum.EasingDirection,
	delay: number,
	onDone: (() -> ())?
)
	cancelItem(item)
	local token = item.Token
	item.Stretch = stretch
	local image = item.Image
	if not DripMath.isHidden(stretch) then
		image.Visible = true -- a hidden drip has zero height: nothing shows before it grows
	end
	local pose = DripMath.stretched(item.Rest, stretch)
	local tween = TweenService:Create(
		image,
		TweenInfo.new(seconds, style, direction, 0, false, delay),
		{ Size = pose.Size, Position = pose.Position }
	)
	item.Tween = tween
	tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state ~= Enum.PlaybackState.Completed or item.Token ~= token then
			return
		end
		item.Tween = nil
		if DripMath.isHidden(stretch) then
			image.Visible = false
		end
		if onDone ~= nil then
			onDone()
		end
	end)
	tween:Play()
end

-- Reduced motion: the authored shape fades in, or fades out and hides.
local function fadeItem(item: DripItem, shown: boolean)
	cancelItem(item)
	local token = item.Token
	local image = item.Image
	if shown then
		item.Stretch = DripMath.Shown
		setPose(image, DripMath.stretched(item.Rest, DripMath.Shown))
		if not image.Visible then
			setImageTransparency(image, 1)
			image.Visible = true
		end
	elseif not image.Visible then
		item.Stretch = DripMath.Hidden
		setPose(image, DripMath.stretched(item.Rest, DripMath.Hidden))
		return
	end
	if not (image:IsA("ImageLabel") or image:IsA("ImageButton")) then
		if not shown then
			snapItem(item, DripMath.Hidden)
		end
		return
	end
	local fade = TweenService:Create(
		image,
		TweenInfo.new(TIMING.DripFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ ImageTransparency = if shown then item.Transparency else 1 }
	)
	item.Fade = fade
	fade.Completed:Connect(function(state: Enum.PlaybackState)
		if state ~= Enum.PlaybackState.Completed or item.Token ~= token then
			return
		end
		item.Fade = nil
		if not shown then
			local target = item.Image
			item.Stretch = DripMath.Hidden
			target.Visible = false
			setPose(target, DripMath.stretched(item.Rest, DripMath.Hidden))
			setImageTransparency(target, item.Transparency)
		end
	end)
	fade:Play()
end

-- The drip's live stretch (its height over the authored one), e.g. halfway through a tween.
local function currentStretch(item: DripItem): number
	local rest, now = item.Rest.Size.Y, item.Image.Size.Y
	if rest.Scale ~= 0 then
		return now.Scale / rest.Scale
	elseif rest.Offset ~= 0 then
		return now.Offset / rest.Offset
	end
	return item.Stretch
end

local function stopOoze(set: DripSet)
	set._oozeToken += 1
	local connection = set._ooze
	if connection ~= nil then
		connection:Disconnect()
		set._ooze = nil
	end
end

-- Style "Ooze" while extended: every frame each drip takes its stretch from DripMath.oozeStretch, its
-- first run starting where it is. Reduced motion: the authored shape, nothing moves.
local function startOoze(set: DripSet)
	stopOoze(set)
	local starts: { number } = {}
	for index, item in set._items do
		starts[index] = currentStretch(item)
		cancelItem(item)
		item.Image.Visible = item.Visible
	end
	if UiFx.IsReducedMotion() then
		for _, item in set._items do
			snapItem(item, DripMath.Shown)
			item.Image.Visible = item.Visible
		end
		return
	end
	local began = os.clock()
	local function step()
		local elapsed = os.clock() - began
		for index, item in set._items do
			local stretch = DripMath.oozeStretch(elapsed, item.Index, starts[index])
			item.Stretch = stretch
			setPose(item.Image, DripMath.stretched(item.Rest, stretch))
		end
	end
	step()
	set._ooze = RunService.Heartbeat:Connect(step)
end

-- The drips of `container` (children named Drip / Drip<n>), or nil when it has none. Cached: the first
-- call decides RestHidden and Style (UiFx.Button binds a button's drips RestHidden, or with its
-- DripStyle, before anything else).
function UiFx.Drips(container: GuiObject, options: DripOptions?): DripSet?
	local cached: DripSet? = dripSets[container]
	if cached ~= nil and not cached._destroyed then
		return cached
	end
	local found: { GuiObject } = {}
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") and DripMath.isDripName(child.Name) then
			table.insert(found, child)
		end
	end
	if #found == 0 then
		return nil
	end
	table.sort(found, function(a: GuiObject, b: GuiObject): boolean
		local oa, ob = DripMath.order(a.Name), DripMath.order(b.Name)
		if oa == ob then
			return a.Name < b.Name
		end
		return oa < ob
	end)
	local style = DripMath.styleOf(if options ~= nil then options.Style else nil)
	local restHidden = style ~= "Ooze" and options ~= nil and options.RestHidden == true
	local items: { DripItem } = {}
	for index, image in found do
		local item: DripItem = {
			Image = image,
			Rest = poseOf(image),
			Index = index,
			Token = 0,
			Tween = nil,
			Fade = nil,
			Stretch = DripMath.Shown,
			Transparency = imageTransparency(image),
			Visible = image.Visible,
		}
		image.Active = false -- never sinks input meant for the buttons under a long drip
		snapItem(item, if restHidden then DripMath.Hidden else DripMath.Shown)
		if not restHidden then
			image.Visible = item.Visible
		end
		table.insert(items, item)
	end
	local set = setmetatable({
		Container = container,
		RestHidden = restHidden,
		Style = style,
		_items = items,
		_extended = false,
		_destroyed = false,
		_ooze = nil,
		_oozeToken = 0,
	}, DripSet)
	dripSets[container] = set
	container.Destroying:Once(function()
		stopOoze(set)
		if dripSets[container] == set then
			dripSets[container] = nil
		end
	end)
	return set
end

-- Hover / gamepad selection: the drips grow out from behind the art and run down into the authored shape
-- (a small overshoot, then settle), staggered.
function DripSet.Extend(self: DripSet)
	if self._destroyed or self._extended then
		return
	end
	self._extended = true
	if self.Style == "Ooze" then
		startOoze(self) -- already on the authored shape: hover drips it
		return
	end
	for _, item in self._items do
		if UiFx.IsReducedMotion() then
			fadeItem(item, true)
		else
			local delay = (item.Index - 1) * TIMING.DripStagger
			dripTo(item, DripMath.stretchFor("Overshoot", item.Index), TIMING.DripGrow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, delay, function()
				dripTo(item, DripMath.Shown, TIMING.DripSettle, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0)
			end)
		end
	end
end

-- Leave / deselect: back behind the art (buttons) or back to the authored shape (panels). `delay`
-- (seconds) waits before retracting (a touch release).
function DripSet.Rest(self: DripSet, delay: number?)
	if self._destroyed then
		return
	end
	stopOoze(self)
	self._extended = false
	local target = if self.RestHidden then DripMath.Hidden else DripMath.Shown
	local count = #self._items
	for _, item in self._items do
		if UiFx.IsReducedMotion() then
			if self.RestHidden then
				fadeItem(item, false)
			else
				snapItem(item, DripMath.Shown)
			end
		else
			-- the last drip retracts first: they fold back in the reverse order they ran out
			local stagger = (count - item.Index) * TIMING.DripStagger * 0.5
			dripTo(item, target, TIMING.DripRetract, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, (delay or 0) + stagger)
		end
	end
end

-- Click / activation: pull back up (when out), drip down fast past the authored length, then settle on
-- the authored shape (still hovered / selected) or retract.
function DripSet.Splash(self: DripSet, settleExtended: boolean?)
	if self._destroyed then
		return
	end
	stopOoze(self)
	local extended = settleExtended == true
	self._extended = extended
	if self.Style == "Ooze" and extended and not UiFx.IsReducedMotion() then
		-- still hovered / selected after the click: the ooze resumes once the splash has settled
		local token = self._oozeToken
		task.delay(TIMING.OozeResume, function()
			if not self._destroyed and self._extended and self._oozeToken == token then
				startOoze(self)
			end
		end)
	end
	for _, item in self._items do
		if UiFx.IsReducedMotion() then
			if extended then
				fadeItem(item, true)
			elseif self.RestHidden then
				fadeItem(item, false)
			end
			continue
		end
		local function settle()
			if extended or not self.RestHidden then
				dripTo(item, DripMath.Shown, TIMING.DripSettle, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0)
			else
				dripTo(item, DripMath.Hidden, TIMING.DripRetract, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, TIMING.DripHold)
			end
		end
		local function drop()
			dripTo(item, DripMath.stretchFor("Drop", item.Index), TIMING.DripDrop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, settle)
		end
		if item.Stretch > DripMath.stretchFor("Pull", item.Index) then
			dripTo(item, DripMath.stretchFor("Pull", item.Index), TIMING.DripPull, Enum.EasingStyle.Quad, Enum.EasingDirection.In, (item.Index - 1) * 0.03, drop)
		else
			-- hidden (keyboard / gamepad activation, touch): straight down
			dripTo(item, DripMath.stretchFor("Drop", item.Index), TIMING.DripDrop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, (item.Index - 1) * 0.03, settle)
		end
	end
end

-- A touch press (no hover): the drips run down fast past the authored length and hang there while held.
function DripSet.Press(self: DripSet)
	if self._destroyed then
		return
	end
	stopOoze(self)
	self._extended = true
	for _, item in self._items do
		if UiFx.IsReducedMotion() then
			fadeItem(item, true)
		else
			dripTo(item, DripMath.stretchFor("Drop", item.Index), TIMING.DripDrop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, (item.Index - 1) * 0.03, function()
				dripTo(item, DripMath.Shown, TIMING.DripSettle, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0)
			end)
		end
	end
end

-- A panel appearing: drips start short and ooze to their authored length. Buttons' drips stay hidden.
function DripSet.Intro(self: DripSet)
	if self._destroyed or self.RestHidden or UiFx.IsReducedMotion() then
		return
	end
	stopOoze(self)
	self._extended = false
	for _, item in self._items do
		snapItem(item, DripMath.stretchFor("Intro", item.Index))
		dripTo(
			item,
			DripMath.Shown,
			TIMING.DripIntro,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out,
			(item.Index - 1) * TIMING.DripStagger
		)
	end
end

-- Instantly to `stretch` (default: the rest — hidden for buttons, the authored shape for panels).
function DripSet.Snap(self: DripSet, stretch: number?)
	if self._destroyed then
		return
	end
	stopOoze(self)
	local value = stretch or (if self.RestHidden then DripMath.Hidden else DripMath.Shown)
	self._extended = not DripMath.isHidden(value) and (self.RestHidden or value > 1)
	for _, item in self._items do
		snapItem(item, value)
		if not self.RestHidden and not DripMath.isHidden(value) then
			item.Image.Visible = item.Visible
		end
	end
end

function DripSet.IsExtended(self: DripSet): boolean
	return self._extended
end

-- True while a Style "Ooze" set is oozing (hovered / selected).
function DripSet.IsOozing(self: DripSet): boolean
	return self._ooze ~= nil
end

-- Each drip's current target stretch (oozing: its live stretch) and visibility (specs, DevBridges).
function DripSet.GetState(
	self: DripSet
): { Extended: boolean, RestHidden: boolean, Style: DripMath.Style, Oozing: boolean, Targets: { number }, Visible: { boolean } }
	local targets: { number } = {}
	local visible: { boolean } = {}
	for _, item in self._items do
		table.insert(targets, item.Stretch)
		table.insert(visible, item.Image.Visible)
	end
	return {
		Extended = self._extended,
		RestHidden = self.RestHidden,
		Style = self.Style,
		Oozing = self._ooze ~= nil,
		Targets = targets,
		Visible = visible,
	}
end

-- True when no drip of the set is drawn (hidden rest).
function DripSet.IsHidden(self: DripSet): boolean
	for _, item in self._items do
		if item.Image.Visible and not DripMath.isHidden(item.Stretch) then
			return false
		end
	end
	return true
end

-- Restores the authored poses (and visibility) and forgets the set.
function DripSet.Destroy(self: DripSet)
	if self._destroyed then
		return
	end
	self._destroyed = true
	stopOoze(self)
	for _, item in self._items do
		cancelItem(item)
		setPose(item.Image, item.Rest)
		item.Image.Visible = item.Visible
		setImageTransparency(item.Image, item.Transparency)
	end
	if dripSets[self.Container] == self then
		dripSets[self.Container] = nil
	end
end

------------------------------------------------------------------------------------------------
-- Selection ring and gamepad helpers
------------------------------------------------------------------------------------------------

local rings: { [Instance]: Frame } = {} -- strong keys; a ScreenGui's ring leaves when it is destroyed
local defaultRing: Frame? = nil

local function newRing(): Frame
	local ring = Instance.new("Frame")
	ring.Name = RING_NAME
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Size = UDim2.new(1, 12, 1, 12)
	ring.Position = UDim2.fromOffset(-6, -6)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	return ring
end

-- The gamepad selection ring used for buttons of `gui` (one per ScreenGui; never parented).
function UiFx.SelectionRingFor(gui: Instance?): Frame
	if gui == nil then
		local ring = defaultRing
		if ring == nil then
			ring = newRing()
			defaultRing = ring
		end
		return ring :: Frame
	end
	local known: Frame? = rings[gui]
	if known ~= nil then
		return known
	end
	local created = newRing()
	rings[gui] = created
	gui.Destroying:Once(function()
		rings[gui] = nil
	end)
	return created
end

-- Ring thickness for a screen scale (UiScale factor).
function UiFx.SetRingScale(gui: Instance?, factor: number)
	local ring = UiFx.SelectionRingFor(gui)
	local stroke = ring:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Thickness = math.max(2, 3 * factor)
	end
	local pad = math.max(4, math.round(6 * factor))
	ring.Size = UDim2.new(1, pad * 2, 1, pad * 2)
	ring.Position = UDim2.fromOffset(-pad, -pad)
end

local function isShownSelectable(object: GuiObject): boolean
	if not object.Selectable or not object.Visible then
		return false
	end
	local gui = object:FindFirstAncestorWhichIsA("LayerCollector")
	if gui ~= nil and gui:IsA("ScreenGui") and not gui.Enabled then
		return false
	end
	local parent = object.Parent
	while parent ~= nil and parent:IsA("GuiObject") do
		if not parent.Visible then
			return false
		end
		parent = parent.Parent
	end
	return true
end

-- The first visible selectable GuiButton below `root` (in tree order), or nil.
function UiFx.FirstSelectable(root: Instance): GuiObject?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("GuiButton") and descendant.Name ~= HIT_AREA_NAME and isShownSelectable(descendant) then
			return descendant
		end
	end
	return nil
end

-- Gamepad selection (nil clears it). Objects that cannot be selected right now are ignored.
function UiFx.Select(object: GuiObject?)
	if object == nil then
		GuiService.SelectedObject = nil
		return
	end
	if isShownSelectable(object) then
		GuiService.SelectedObject = object
	end
end

-- NextSelection links along a list (Vertical: Up / Down; Horizontal: Left / Right).
function UiFx.LinkSelection(list: { GuiObject }, axis: "Vertical" | "Horizontal", wrap: boolean?)
	local count = #list
	for index, object in list do
		local before: GuiObject? = list[index - 1] or (if wrap then list[count] else nil)
		local after: GuiObject? = list[index + 1] or (if wrap then list[1] else nil)
		local target = object :: any -- NextSelection* accept nil (no link)
		if axis == "Vertical" then
			target.NextSelectionUp = before
			target.NextSelectionDown = after
		elseif axis == "Horizontal" then
			target.NextSelectionLeft = before
			target.NextSelectionRight = after
		else
			error("UiFx.LinkSelection: axis must be \"Vertical\" or \"Horizontal\"", 2)
		end
	end
end

-- NextSelection links over rows of a grid (rows may differ in length; short columns clamp).
function UiFx.LinkGrid(rows: { { GuiObject } }, wrap: boolean?)
	for _, row in rows do
		UiFx.LinkSelection(row, "Horizontal", wrap)
	end
	local rowCount = #rows
	for r, row in rows do
		for c, object in row do
			local function at(rowIndex: number): GuiObject?
				local target = rows[rowIndex]
				if target == nil or #target == 0 then
					return nil
				end
				return target[math.min(c, #target)]
			end
			local up: GuiObject? = at(r - 1) or (if wrap then at(rowCount) else nil)
			local down: GuiObject? = at(r + 1) or (if wrap then at(1) else nil)
			local target = object :: any -- NextSelection* accept nil (no link)
			target.NextSelectionUp = up
			target.NextSelectionDown = down
		end
	end
end

------------------------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------------------------

type DimEntry = { Instance: GuiObject, Property: string, Base: Color3 }

type ButtonFields = {
	Instance: GuiButton,
	Activated: Signal<()>,
	StateChanged: Signal<Visual>,
	_options: ButtonOptions,
	_state: ButtonState.State,
	_visual: Visual,
	_scale: UIScale,
	_scaleTween: Tween?,
	_hoverLayer: GuiObject?,
	_pressedLayer: GuiObject?,
	_drips: DripSet?,
	_dims: { DimEntry }?,
	_hitArea: TextButton?,
	_connections: { RBXScriptConnection },
	_lastPointerUp: number,
	_lastTouchUp: number, -- os.clock() of the last finger lifted from the button
	_pulseToken: number,
	_destroyed: boolean,
}

local Button = {}
Button.__index = Button

export type ButtonHandle = typeof(setmetatable({} :: ButtonFields, Button))

local handles: { [Instance]: ButtonHandle } = {} -- strong keys; a handle leaves on Destroy (button Destroying)

local function findLayer(button: Instance, names: { string }): GuiObject?
	for _, name in names do
		local child = button:FindFirstChild(name)
		if child ~= nil and child:IsA("GuiObject") then
			return child
		end
	end
	return nil
end

local function scaleFor(self: ButtonHandle, visual: Visual): number
	if visual == "Hot" then
		return self._options.HoverScale or DEFAULT_HOVER_SCALE
	elseif visual == "Pressed" then
		return self._options.PressScale or DEFAULT_PRESS_SCALE
	end
	return 1
end

local function tweenScale(self: ButtonHandle, target: number, seconds: number)
	local current = self._scaleTween
	if current ~= nil then
		current:Cancel()
		self._scaleTween = nil
	end
	if UiFx.IsReducedMotion() then
		self._scale.Scale = 1 -- no bounces: the layers and dimming carry the state
		return
	end
	local tween = TweenService:Create(
		self._scale,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = target }
	)
	self._scaleTween = tween
	tween:Play()
end

local function setDimmed(self: ButtonHandle, dimmed: boolean)
	if dimmed then
		if self._dims ~= nil then
			return
		end
		local dims: { DimEntry } = {}
		for _, descendant in self.Instance:GetDescendants() do
			if descendant.Name == HIT_AREA_NAME then
				continue
			end
			local property = if descendant:IsA("ImageLabel") or descendant:IsA("ImageButton")
				then "ImageColor3"
				elseif descendant:IsA("TextLabel") or descendant:IsA("TextButton") then "TextColor3"
				else nil
			if property ~= nil then
				local item = descendant :: any
				local base: Color3 = item[property]
				local entry: DimEntry = { Instance = item, Property = property, Base = base }
				table.insert(dims, entry)
				item[property] = base:Lerp(BLACK, DIM)
			end
		end
		self._dims = dims
	else
		local dims = self._dims
		if dims == nil then
			return
		end
		self._dims = nil
		for _, entry in dims do
			if entry.Instance.Parent ~= nil then
				(entry.Instance :: any)[entry.Property] = entry.Base
			end
		end
	end
end

local function applyVisual(self: ButtonHandle, visual: Visual, before: Visual)
	local hoverOn, pressedOn = ButtonState.layers(visual)
	local hover = self._hoverLayer
	if hover ~= nil then
		hover.Visible = hoverOn
	end
	local pressed = self._pressedLayer
	if pressed ~= nil then
		pressed.Visible = pressedOn
	end
	local seconds = if visual == "Pressed" then TIMING.Press elseif visual == "Hot" then TIMING.Hover else TIMING.Release
	tweenScale(self, scaleFor(self, visual), seconds)
	local drips = self._drips
	if drips ~= nil then
		if visual == "Hot" then
			drips:Extend() -- (no-op when already out, e.g. after a press)
		elseif visual == "Pressed" then
			if before == "Idle" then
				drips:Press() -- a touch press: no hover came first
			end
		elseif os.clock() - self._lastTouchUp <= TIMING.PointerActivation then
			drips:Rest(TIMING.DripTouchRelease) -- a lifted finger: retract shortly after the release
		else
			drips:Rest()
		end
	end
	if visual == "Disabled" then
		setDimmed(self, true)
	elseif before == "Disabled" then
		setDimmed(self, false)
	end
	if visual == "Hot" and before == "Idle" then
		UiFx.PlaySound(if self._options.HoverSound == nil then SOUNDS.Hover else self._options.HoverSound)
	end
end

local function handleEvent(self: ButtonHandle, event: ButtonEvent)
	if self._destroyed then
		return
	end
	local nextState: ButtonState.State, visual: Visual = ButtonState.apply(self._state, event)
	local before: Visual = self._visual
	self._state = nextState
	if event == "PressUp" then
		self._lastPointerUp = os.clock()
	elseif event == "TouchEnded" then
		self._lastTouchUp = os.clock()
		self._lastPointerUp = os.clock()
	end
	if visual ~= before then
		self._visual = visual
		applyVisual(self, visual, before)
		self.StateChanged:Fire(visual)
	end
end

-- A short press flash for activations without a pointer press (gamepad A, keyboard shortcuts).
local function pulse(self: ButtonHandle)
	if UiFx.IsReducedMotion() then
		return
	end
	self._pulseToken += 1
	local token = self._pulseToken
	tweenScale(self, scaleFor(self, "Pressed"), TIMING.Press)
	task.delay(TIMING.Pulse, function()
		if self._destroyed or self._pulseToken ~= token then
			return
		end
		tweenScale(self, scaleFor(self, self._visual), TIMING.Release)
	end)
end

local function activate(self: ButtonHandle, fromPointer: boolean)
	if self._destroyed then
		return
	end
	if self._state.Disabled then
		UiFx.PlaySound(if self._options.DisabledSound == nil then SOUNDS.Error else self._options.DisabledSound)
		return
	end
	UiFx.PlaySound(if self._options.Sound == nil then SOUNDS.Click else self._options.Sound)
	local drips = self._drips
	if drips ~= nil then
		-- a touch tap dripped on its press and retracts after the release; clicks and pad / keyboard
		-- activations splash (settling out while hovered / selected)
		if not (fromPointer and os.clock() - self._lastTouchUp <= TIMING.PointerActivation) then
			drips:Splash(self._visual == "Hot" or self._visual == "Pressed")
		end
		UiFx.PlaySound(if self._options.DripSound == nil then SOUNDS.Drip else self._options.DripSound)
	end
	if not fromPointer then
		pulse(self)
	end
	self.Activated:Fire()
	local callback = self._options.OnActivated
	if callback ~= nil then
		task.spawn(callback)
	end
end

-- Brings a small button up to MinTouchSize px with a transparent hit area (touch devices only).
local function updateHitArea(self: ButtonHandle)
	local minimum = self._options.MinTouchSize or DEFAULT_MIN_TOUCH
	local button = self.Instance
	if minimum <= 0 or not UserInputService.TouchEnabled then
		return
	end
	local scale = if self._scale.Scale > 0 then self._scale.Scale else 1
	local size = button.AbsoluteSize / scale
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local extraX = math.max(0, minimum - size.X)
	local extraY = math.max(0, minimum - size.Y)
	local hit = self._hitArea
	if extraX <= 0 and extraY <= 0 then
		if hit ~= nil then
			hit.Size = UDim2.fromScale(1, 1)
		end
		return
	end
	if hit == nil then
		local created = Instance.new("TextButton")
		created.Name = HIT_AREA_NAME
		created.Text = ""
		created.BackgroundTransparency = 1
		created.BorderSizePixel = 0
		created.AutoButtonColor = false
		created.Selectable = false
		created.AnchorPoint = Vector2.new(0.5, 0.5)
		created.Position = UDim2.fromScale(0.5, 0.5)
		local top = 0
		for _, child in button:GetChildren() do
			if child:IsA("GuiObject") then
				top = math.max(top, child.ZIndex)
			end
		end
		created.ZIndex = top + 1
		created.Parent = button
		table.insert(self._connections, created.MouseEnter:Connect(function()
			handleEvent(self, "PointerEnter")
		end))
		table.insert(self._connections, created.MouseLeave:Connect(function()
			handleEvent(self, "PointerLeave")
		end))
		table.insert(self._connections, created.MouseButton1Down:Connect(function()
			handleEvent(self, "PressDown")
		end))
		table.insert(self._connections, created.MouseButton1Up:Connect(function()
			handleEvent(self, "PressUp")
		end))
		table.insert(self._connections, created.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				handleEvent(self, "TouchEnded")
			end
		end))
		table.insert(self._connections, created.Activated:Connect(function()
			activate(self, true)
		end))
		self._hitArea = created
		hit = created
	end
	(hit :: TextButton).Size = UDim2.new(1, math.ceil(extraX), 1, math.ceil(extraY))
end

local function mergeOptions(base: ButtonOptions, extra: ButtonOptions?): ButtonOptions
	local merged = table.clone(base) :: any
	if extra ~= nil then
		for key, value in extra :: any do
			merged[key] = value
		end
	end
	return merged :: ButtonOptions
end

-- A button's drip style: the DripStyle option, else the designer's "DripStyle" attribute.
local function dripStyleOf(button: GuiButton, options: ButtonOptions): DripMath.Style
	if options.DripStyle ~= nil then
		return DripMath.styleOf(options.DripStyle)
	end
	return DripMath.styleOf(button:GetAttribute("DripStyle"))
end

function UiFx.Button(button: GuiButton, options: ButtonOptions?): ButtonHandle
	if typeof(button) ~= "Instance" or not button:IsA("GuiButton") then
		error("UiFx.Button: button must be a GuiButton", 2)
	end
	if options ~= nil and type(options) ~= "table" then
		error("UiFx.Button: options must be a table or nil", 2)
	end
	local existing: ButtonHandle? = handles[button]
	if existing ~= nil and not existing._destroyed then
		if options ~= nil then
			existing._options = mergeOptions(existing._options, options)
			if options.Drips == false and existing._drips ~= nil then
				(existing._drips :: DripSet):Destroy()
				existing._drips = nil
			end
			if options.SelectionRing == false then
				(button :: any).SelectionImageObject = nil
			end
		end
		return existing
	end
	local opts = mergeOptions({}, options)
	local scale = button:FindFirstChild(SCALE_NAME)
	local uiScale: UIScale
	if scale ~= nil and scale:IsA("UIScale") then
		uiScale = scale
	else
		uiScale = Instance.new("UIScale")
		uiScale.Name = SCALE_NAME
		uiScale.Parent = button
	end
	local self = setmetatable({
		Instance = button,
		Activated = Signal.new() :: Signal<()>,
		StateChanged = Signal.new() :: Signal<Visual>,
		_options = opts,
		_state = ButtonState.new(),
		_visual = "Idle" :: Visual,
		_scale = uiScale,
		_scaleTween = nil :: Tween?,
		_hoverLayer = findLayer(button, LAYER_NAMES.Hover),
		_pressedLayer = findLayer(button, LAYER_NAMES.Pressed),
		_drips = if opts.Drips == false
			then nil
			else UiFx.Drips(button, { RestHidden = true, Style = dripStyleOf(button, opts) }),
		_dims = nil :: { DimEntry }?,
		_hitArea = nil :: TextButton?,
		_connections = {} :: { RBXScriptConnection },
		_lastPointerUp = -math.huge,
		_lastTouchUp = -math.huge,
		_pulseToken = 0,
		_destroyed = false,
	}, Button)
	handles[button] = self
	button.AutoButtonColor = false
	-- The designer's layers start hidden (the Scalers showed them only on hover / press).
	local hover, pressed = self._hoverLayer, self._pressedLayer
	if hover ~= nil then
		hover.Visible = false
	end
	if pressed ~= nil then
		pressed.Visible = false
	end
	if opts.SelectionRing ~= false and button.Selectable then
		button.SelectionImageObject = UiFx.SelectionRingFor(button:FindFirstAncestorWhichIsA("LayerCollector"))
	end
	local connections = self._connections
	table.insert(connections, button.MouseEnter:Connect(function()
		handleEvent(self, "PointerEnter")
	end))
	table.insert(connections, button.MouseLeave:Connect(function()
		handleEvent(self, "PointerLeave")
	end))
	table.insert(connections, button.MouseButton1Down:Connect(function()
		handleEvent(self, "PressDown")
	end))
	table.insert(connections, button.MouseButton1Up:Connect(function()
		handleEvent(self, "PressUp")
	end))
	table.insert(connections, button.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			handleEvent(self, "TouchEnded")
		end
	end))
	table.insert(connections, button.SelectionGained:Connect(function()
		handleEvent(self, "SelectionGained")
	end))
	table.insert(connections, button.SelectionLost:Connect(function()
		handleEvent(self, "SelectionLost")
	end))
	table.insert(connections, button.Activated:Connect(function()
		activate(self, os.clock() - self._lastPointerUp <= TIMING.PointerActivation)
	end))
	table.insert(connections, button:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		updateHitArea(self)
	end))
	table.insert(connections, button.Destroying:Connect(function()
		self:Destroy()
	end))
	updateHitArea(self)
	return self
end

function Button.SetDisabled(self: ButtonHandle, disabled: boolean)
	handleEvent(self, if disabled then "Disable" else "Enable")
end

function Button.IsDisabled(self: ButtonHandle): boolean
	return self._state.Disabled
end

function Button.GetVisual(self: ButtonHandle): Visual
	return self._visual
end

function Button.GetState(self: ButtonHandle): ButtonState.State
	return table.clone(self._state)
end

-- Feeds one state event (UiScreens' DevBridge and specs; the engine events do this normally).
function Button.Feed(self: ButtonHandle, event: ButtonEvent)
	handleEvent(self, event)
end

-- The click drip without an activation (e.g. a confirm elsewhere).
function Button.Splash(self: ButtonHandle)
	local drips = self._drips
	if drips ~= nil then
		drips:Splash(self._visual == "Hot" or self._visual == "Pressed")
	end
end

-- Back to rest (screen hidden): hover / press / selection cleared, drips and scale at rest at once.
function Button.Reset(self: ButtonHandle)
	if self._destroyed then
		return
	end
	handleEvent(self, "Reset")
	local current = self._scaleTween
	if current ~= nil then
		current:Cancel()
		self._scaleTween = nil
	end
	self._scale.Scale = 1
	local drips = self._drips
	if drips ~= nil then
		drips:Snap() -- the rest: hidden behind the art (Ooze: the authored shape)
	end
end

function Button.Destroy(self: ButtonHandle)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local current = self._scaleTween
	if current ~= nil then
		current:Cancel()
	end
	setDimmed(self, false)
	local drips = self._drips
	if drips ~= nil then
		drips:Destroy()
	end
	local hit = self._hitArea
	if hit ~= nil then
		hit:Destroy()
	end
	if self._scale.Parent ~= nil then
		self._scale.Scale = 1
	end
	self.Activated:Destroy()
	self.StateChanged:Destroy()
	if handles[self.Instance] == self then
		handles[self.Instance] = nil
	end
end

function UiFx.Get(button: Instance): ButtonHandle?
	local handle: ButtonHandle? = handles[button]
	if handle ~= nil and not handle._destroyed then
		return handle
	end
	return nil
end

-- Activates a bound button from code (a keyboard shortcut): same sound, drips, flash and Activated.
function UiFx.Activate(button: Instance): boolean
	local handle = UiFx.Get(button)
	if handle == nil then
		return false
	end
	activate(handle, false)
	return not handle._state.Disabled
end

-- Binds every GuiButton below `root` (UiFx hit areas excepted); returns how many are bound.
function UiFx.BindAll(root: Instance, options: ButtonOptions?): number
	local count = 0
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("GuiButton") and descendant.Name ~= HIT_AREA_NAME then
			UiFx.Button(descendant, options)
			count += 1
		end
	end
	return count
end

-- Every bound button below `root` back to rest (its screen was hidden).
function UiFx.ResetButtons(root: Instance)
	for button, handle in handles do
		if not handle._destroyed and button:IsDescendantOf(root) then
			handle:Reset()
		end
	end
end

------------------------------------------------------------------------------------------------
-- Colour
------------------------------------------------------------------------------------------------

-- A light-to-dark sequence of `color` for white art (0 = top / start).
function UiFx.ShadeSequence(color: Color3, amount: number?): ColorSequence
	local a = math.clamp(amount or 0.22, 0, 1)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, a)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, color:Lerp(BLACK, a)),
	})
end

type SavedGradient = { Color: ColorSequence, Rotation: number, Enabled: boolean }

local reusedGradients: { [UIGradient]: SavedGradient } = {} -- strong keys; cleared by ClearGradient / Destroying

--[[
	Colours white art: a UIGradient on `target` with `colors` (a Color3 becomes ShadeSequence(color)).
	Reuses the target's own UIGradient by default (one gradient applies per object), remembering the
	authored one for ClearGradient.
]]
function UiFx.Gradient(target: GuiObject, colors: Color3 | ColorSequence, options: GradientOptions?): UIGradient
	local opts: GradientOptions = options or {}
	local sequence: ColorSequence
	if typeof(colors) == "ColorSequence" then
		sequence = colors
	elseif typeof(colors) == "Color3" then
		sequence = UiFx.ShadeSequence(colors, opts.Amount)
	else
		error("UiFx.Gradient: colors must be a Color3 or a ColorSequence", 2)
	end
	local found = target:FindFirstChild(GRADIENT_NAME)
	local gradient: UIGradient
	if found ~= nil and found:IsA("UIGradient") then
		gradient = found
	else
		local own = if opts.UseExisting == false then nil else target:FindFirstChildOfClass("UIGradient")
		if own ~= nil then
			gradient = own
			if reusedGradients[own] == nil then
				reusedGradients[own] = { Color = own.Color, Rotation = own.Rotation, Enabled = own.Enabled }
				own.Destroying:Once(function()
					reusedGradients[own] = nil
				end)
			end
		else
			gradient = Instance.new("UIGradient")
			gradient.Name = GRADIENT_NAME
			gradient.Parent = target
		end
	end
	gradient.Color = sequence
	gradient.Rotation = opts.Rotation or 90
	gradient.Enabled = true
	return gradient
end

-- Removes UiFx.Gradient's colouring (restores a reused authored gradient).
function UiFx.ClearGradient(target: GuiObject)
	local own = target:FindFirstChild(GRADIENT_NAME)
	if own ~= nil then
		own:Destroy()
	end
	for _, child in target:GetChildren() do
		if child:IsA("UIGradient") then
			local saved = reusedGradients[child]
			if saved ~= nil then
				child.Color = saved.Color
				child.Rotation = saved.Rotation
				child.Enabled = saved.Enabled
				reusedGradients[child] = nil
			end
		end
	end
end

local DEAD_SHINE: Shine = table.freeze({
	Destroy = function(_self: Shine) end,
}) :: any

--[[
	A soft light band sweeping over an image every Period seconds: a copy of the image (same shape)
	above it with a moving transparency band. Images only; nothing with reduced motion.
]]
function UiFx.Shine(target: GuiObject, options: ShineOptions?): Shine
	if UiFx.IsReducedMotion() or not (target:IsA("ImageLabel") or target:IsA("ImageButton")) then
		return DEAD_SHINE
	end
	local opts: ShineOptions = options or {}
	local period = math.max(0.5, opts.Period or 3.6)
	local sweep = math.clamp(opts.Sweep or period * 0.35, 0.1, period)
	local width = math.clamp(opts.Width or 0.12, 0.02, 0.45)
	local strength = math.clamp(opts.Strength or 0.35, 0, 1)
	local mask = if type(opts.Mask) == "string" and opts.Mask ~= "" then opts.Mask else nil
	local old = target:FindFirstChild(SHINE_NAME)
	if old ~= nil then
		old:Destroy()
	end
	local source = target :: any
	local overlay = Instance.new("ImageLabel")
	overlay.Name = SHINE_NAME
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.AnchorPoint = Vector2.new(0.5, 0.5)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Image = mask or source.Image
	if mask == nil then
		overlay.ImageRectOffset = source.ImageRectOffset
		overlay.ImageRectSize = source.ImageRectSize
	end
	overlay.ScaleType = source.ScaleType
	overlay.SliceCenter = source.SliceCenter
	overlay.SliceScale = source.SliceScale
	overlay.TileSize = source.TileSize
	overlay.ResampleMode = source.ResampleMode
	overlay.ImageColor3 = WHITE
	overlay.Active = false
	overlay.ZIndex = target.ZIndex
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(WHITE)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - width, 1),
		NumberSequenceKeypoint.new(0.5, 1 - strength),
		NumberSequenceKeypoint.new(0.5 + width, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Rotation = opts.Rotation or 20
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = overlay
	overlay.Parent = target
	local tween = TweenService:Create(
		gradient,
		TweenInfo.new(sweep, opts.Easing or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, period - sweep),
		{ Offset = Vector2.new(1, 0) }
	)
	tween:Play()
	-- (2026-11-12, audit client_ui_meta#23) the endless sweep stops with its overlay: a second Shine on the same target
	-- destroys the old overlay (above), and so does destroying the target, so a dropped handle never keeps tweening
	overlay.Destroying:Once(function()
		tween:Cancel()
	end)
	local shine = {
		Destroy = function(_self: Shine)
			tween:Cancel()
			overlay:Destroy()
		end,
	}
	return shine :: Shine
end

function UiFx.TeamColor(teamId: number): Color3?
	local teams = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
	local folder = if teams ~= nil then teams:FindFirstChild(tostring(teamId)) else nil
	local color = if folder ~= nil then folder:GetAttribute(Keys.TeamAttributes.Color) else nil
	return if typeof(color) == "Color3" then color else nil
end

function UiFx.PaintOwnerColor(ownerId: number): Color3?
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if owners ~= nil then owners:FindFirstChild(tostring(ownerId)) else nil
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- Text
------------------------------------------------------------------------------------------------

-- Sets a label's text and its designer copy ("<Name>Shadow", or "Shadow" next to a label named "Text").
function UiFx.SetText(label: Instance, text: string)
	if not (label:IsA("TextLabel") or label:IsA("TextButton")) then
		error("UiFx.SetText: label must be a TextLabel or TextButton", 2)
	end
	(label :: any).Text = text
	local parent = label.Parent
	if parent == nil then
		return
	end
	local copy = parent:FindFirstChild(label.Name .. "Shadow")
	if copy == nil and label.Name == "Text" then
		copy = parent:FindFirstChild("Shadow")
	end
	if copy ~= nil and (copy:IsA("TextLabel") or copy:IsA("TextButton")) then
		(copy :: any).Text = text
	end
end

return UiFx
