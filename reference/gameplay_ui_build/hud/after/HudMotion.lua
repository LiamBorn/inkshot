--!strict
--[[
	HudMotion (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2) — the match HUD's presence
	timeline and its small shared motion helpers, on the InkSplat kit (its presets, at its TimeScale).

	Presence (pure; every pose is a function of the time since the cue, so specs sample any instant):
	  HudMotion.new() -> HudMotion
	  :Intro(at)               the match-start assembly, from `at` (MatchHud: the HUD shows, not after a respawn)
	  :Reland(at)              the player's own parts land again (MatchHud: the respawn's reveal)
	  :SetRelandHold(hold?)    (2026-11-18, FinalV5 D1) while hold() says true, :Reland keeps the HUD as it is (Duels)
	  :Clear()                 no cue: every part at rest
	  :Pose(key, now) -> Pose  { Scale, Rotation, Shown, Busy } of one part (keys: HudMotion.Keys)
	  :Pour(key, now) -> number   0..1: how full a filling part is (Health pours in after it lands)
	  :Slide(key, now) -> number  design px to the right a part still is (Weapons slides in from the edge)
	  :Since(key, now) -> number? seconds since that part's landing started under the current cue (nil = no cue)
	  :Busy(now) -> boolean    any part still moving
	  :Inspect() -> { [string]: any }
	  HudMotion.Keys / IntroSteps / RelandSteps / IntroLength / RelandLength   the timeline itself (specs)
	Callers multiply Pose.Scale into the ONE UIScale they already drive on that part (Ui.scaleOf(part, "HudPop") and
	the like; never a second UIScale on one object), add Pose.Rotation to the part's authored Rotation, and keep a
	part that isn't Shown yet at Scale 0.001. Reduced motion: every pose is at rest.

	Reaction curves (pure; age = real seconds since the event):
	  HudMotion.stamp(age, from?) -> number    a number / name / title stamps down (kit Stamp, from x1.6)
	  HudMotion.punch(age, peak?) -> number    a part on screen reacts (kit punch, x1.12)
	  HudMotion.press(age) -> number           a button pressed: 0.93 -> 1.06 -> 1 (PLAN.md §2.2 "Press")
	  HudMotion.kick(age, amount, length) -> number   real-time feedback: 1 -> 1 + amount -> 1 over `length` s
	  HudMotion.stampEnd() / punchEnd() / pressEnd() -> number   real seconds until at rest

	One-shot shine (runtime, stepped; no TweenService):
	  HudMotion.Shine.new(image, options?) -> Shine   a white band copy of `image` (or options.Mask) sweeping once
	  :Play(now) / :Step(now) / :IsPlaying(now) / :Destroy()
	  options: Duration (real s, default 0.5), Width (0..0.45, default 0.16), Strength (0..1, default 0.6),
	  Rotation (degrees, default 20), Mask (image id: a white silhouette for coloured art)

	Owner: the HUD redesign session (2026-10-11).
]]

local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.UI.InkSplat)

local HudMotion = {}
HudMotion.__index = HudMotion

export type Pose = { Scale: number, Rotation: number, Shown: boolean, Busy: boolean }
type Step = {
	Delay: number, -- real s after the cue
	Preset: InkSplat.Preset,
	Sign: number, -- which way it turns in
	From: number?, -- start scale (overrides the preset's)
}

local P = InkSplat.Presets
-- Panels start small: the HUD's sections can't fade (no CanvasGroups), so they grow from almost nothing instead.
local PANEL_FROM = 0.15
local HIDDEN = 0.001

local function step(delay: number, preset: InkSplat.Preset, sign: number?, from: number?): Step
	return { Delay = delay, Preset = preset, Sign = sign or 1, From = from }
end

-- (PLAN.md §2 "Sequences") the match-start assembly, real seconds after the cue (the kit plays at 1/4 speed)
local CARD_ORDER = { 8, 6, 4, 2, 0, 1, 3, 5, 7, 9 } -- kill-bar slots land from the middle outward
local INTRO: { [string]: Step } = {
	Timer = step(0.0, P.Splat, 1),
	ScoreL = step(0.16, P.Splat, 1),
	ScoreR = step(0.16, P.Splat, -1),
	Goal = step(0.34, P.Stamp, 1),
	Mode = step(0.34, P.Stamp, -1),
	Feed = step(0.5, P.Panel, 1, PANEL_FROM),
	Health = step(0.56, P.Panel, 1, PANEL_FROM),
	Ability1 = step(0.64, P.Panel, 1, PANEL_FROM),
	Weapons = step(0.7, P.Panel, -1, PANEL_FROM),
	Ability2 = step(0.72, P.Panel, -1, PANEL_FROM),
	Ability3 = step(0.8, P.Panel, 1, PANEL_FROM),
	AbilityKey = step(0.86, P.Dot, 1),
	KeyBar = step(0.86, P.Panel, 1, PANEL_FROM),
	Key1 = step(0.92, P.Panel, -1, PANEL_FROM),
	Map = step(0.96, P.Panel, 1, PANEL_FROM),
	Key2 = step(1.0, P.Panel, -1, PANEL_FROM),
	Key3 = step(1.08, P.Panel, -1, PANEL_FROM),
	Reticle = step(1.22, P.Dot, 1),
	MapPill = step(1.26, P.Stamp, 1, 1.4),
}
for slot, order in CARD_ORDER do
	INTRO["Card" .. slot] = step(0.4 + order * 0.05, P.Dot, 1)
end
-- the respawn: only the player's own parts land again, under the wipe's reveal
local RELAND: { [string]: Step } = {
	Reticle = step(0.0, P.Dot, 1),
	Health = step(0.0, P.Panel, 1, PANEL_FROM),
	Weapons = step(0.1, P.Panel, -1, PANEL_FROM),
	Ability1 = step(0.16, P.Panel, 1, PANEL_FROM),
	KeyBar = step(0.22, P.Panel, 1, PANEL_FROM),
	Ability2 = step(0.26, P.Panel, -1, PANEL_FROM),
	Ability3 = step(0.35, P.Panel, 1, PANEL_FROM),
	AbilityKey = step(0.4, P.Dot, 1),
}
-- filling and sliding extras (real s after the part's own landing starts)
local POUR = { Intro = { Lead = 0.25, Length = 0.7 }, Reland = { Lead = 0.1, Length = 0.6 } }
local SLIDE = { Intro = { Distance = 400, Length = 0.6 }, Reland = { Distance = 300, Length = 0.5 } }

HudMotion.IntroSteps = INTRO -- (specs) key -> { Delay, Preset, Sign, From }
HudMotion.RelandSteps = RELAND
HudMotion.Keys = (function(): { string }
	local keys = {}
	for key in INTRO do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end)()

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function landEnd(s: Step): number
	return s.Delay + InkSplat.landEnd(s.Preset)
end

local function lastEnd(table_: { [string]: Step }, extra: number): number
	local latest = 0
	for _, s in table_ do
		latest = math.max(latest, landEnd(s))
	end
	return latest + extra
end
local INTRO_END = lastEnd(INTRO, POUR.Intro.Lead + POUR.Intro.Length)
local RELAND_END = lastEnd(RELAND, POUR.Reland.Lead + POUR.Reland.Length)
HudMotion.IntroLength = INTRO_END
HudMotion.RelandLength = RELAND_END

type Fields = {
	_introAt: number?,
	_relandAt: number?,
	_reduced: (() -> boolean)?,
	_relandHold: (() -> boolean)?, -- (2026-11-18, FinalV5 D1)
}
export type HudMotion = typeof(setmetatable({} :: Fields, HudMotion))

function HudMotion.new(options: { Reduced: (() -> boolean)? }?): HudMotion
	local self = setmetatable({} :: Fields, HudMotion)
	self._introAt = nil
	self._relandAt = nil
	self._reduced = if options ~= nil then options.Reduced else nil
	self._relandHold = nil
	return self
end

function HudMotion.Intro(self: HudMotion, at: number)
	self._introAt = at
	self._relandAt = nil
end

function HudMotion.Reland(self: HudMotion, at: number)
	-- (2026-11-18, FinalV5 D1) a hold that says true keeps the HUD as it is (a Duel's rounds: it stays on between them)
	local hold = self._relandHold
	if hold ~= nil then
		local ok, held = pcall(hold)
		if ok and held == true then
			self._relandAt = nil
			return
		end
	end
	self._relandAt = at
end

-- (2026-11-18, FinalV5 D1; reference/gameplay_ui_build/hud/CHANGES.md) :Reland plays nothing while `hold` () says true (the
-- FinalV5 HUD sets one for Duels and clears it when it goes); nil = the re-land always plays (FinalV4 never sets one)
function HudMotion.SetRelandHold(self: HudMotion, hold: (() -> boolean)?)
	self._relandHold = hold
end

function HudMotion.Clear(self: HudMotion)
	self._introAt = nil
	self._relandAt = nil
end

local function reduced(self: HudMotion): boolean
	local source = self._reduced
	if source ~= nil then
		local ok, value = pcall(source)
		return ok and value == true
	end
	return UiFx.IsReducedMotion()
end

-- The cue that owns `key` at `now`: ("Intro" | "Reland", its time, its step) or nil when the part is at rest.
local function owner(self: HudMotion, key: string, now: number): (string?, number, Step?)
	local relandAt = self._relandAt
	if relandAt ~= nil then
		local s = RELAND[key]
		if s ~= nil and now - relandAt < RELAND_END then
			return "Reland", relandAt, s
		end
	end
	local introAt = self._introAt
	if introAt ~= nil then
		local s = INTRO[key]
		if s ~= nil and now - introAt < INTRO_END then
			return "Intro", introAt, s
		end
	end
	return nil, 0, nil
end

local REST: Pose = { Scale = 1, Rotation = 0, Shown = true, Busy = false }

function HudMotion.Pose(self: HudMotion, key: string, now: number): Pose
	local cue, at, s = owner(self, key, now)
	if cue == nil or s == nil or reduced(self) then
		return REST
	end
	local age = now - at - s.Delay
	if age <= 0 then
		return { Scale = HIDDEN, Rotation = 0, Shown = false, Busy = true }
	end
	if age >= InkSplat.landEnd(s.Preset) then
		return REST
	end
	local pose = InkSplat.land(age, s.Preset, s.Sign, s.From)
	return { Scale = math.max(pose.Scale, HIDDEN), Rotation = pose.Rotation, Shown = true, Busy = true }
end

function HudMotion.Since(self: HudMotion, key: string, now: number): number?
	local cue, at, s = owner(self, key, now)
	if cue == nil or s == nil then
		return nil
	end
	return now - at - s.Delay
end

function HudMotion.Pour(self: HudMotion, key: string, now: number): number
	local cue, at, s = owner(self, key, now)
	if cue == nil or s == nil or reduced(self) then
		return 1
	end
	local pour = if cue == "Reland" then POUR.Reland else POUR.Intro
	local u = (now - at - s.Delay - pour.Lead) / pour.Length
	return outCubic(math.clamp(u, 0, 1))
end

function HudMotion.Slide(self: HudMotion, key: string, now: number): number
	local cue, at, s = owner(self, key, now)
	if cue == nil or s == nil or reduced(self) then
		return 0
	end
	local slide = if cue == "Reland" then SLIDE.Reland else SLIDE.Intro
	local u = math.clamp((now - at - s.Delay) / slide.Length, 0, 1)
	return slide.Distance * (1 - outQuart(u))
end

function HudMotion.Busy(self: HudMotion, now: number): boolean
	local relandAt, introAt = self._relandAt, self._introAt
	return (relandAt ~= nil and now - relandAt < RELAND_END) or (introAt ~= nil and now - introAt < INTRO_END)
end

function HudMotion.Inspect(self: HudMotion): { [string]: any }
	return { IntroAt = self._introAt, RelandAt = self._relandAt, IntroLength = INTRO_END, RelandLength = RELAND_END, RelandHold = self._relandHold ~= nil }
end

------------------------------------------------------------------------------------------------
-- Reaction curves
------------------------------------------------------------------------------------------------

function HudMotion.stamp(age: number, from: number?): number
	if age <= 0 or age >= InkSplat.landEnd(P.Stamp) then
		return 1
	end
	return math.max(InkSplat.land(age, P.Stamp, 1, from).Scale, HIDDEN)
end

function HudMotion.stampEnd(): number
	return InkSplat.landEnd(P.Stamp)
end

function HudMotion.punch(age: number, peak: number?): number
	return InkSplat.punch(age, peak)
end

function HudMotion.punchEnd(): number
	return InkSplat.punchEnd()
end

-- (PLAN.md §2.2 "Press", plan seconds at the kit's speed) 0.93 at 0.05, 1.06 at 0.12, 1 at 0.26
local PRESS_DOWN, PRESS_UP, PRESS_SETTLE = 0.05, 0.07, 0.14
function HudMotion.press(age: number): number
	local tp = age / InkSplat.TimeScale
	if tp <= 0 or tp >= PRESS_DOWN + PRESS_UP + PRESS_SETTLE then
		return 1
	end
	if tp < PRESS_DOWN then
		return 1 + (0.93 - 1) * outQuart(tp / PRESS_DOWN)
	end
	if tp < PRESS_DOWN + PRESS_UP then
		return 0.93 + (1.06 - 0.93) * outQuart((tp - PRESS_DOWN) / PRESS_UP)
	end
	return 1.06 + (1 - 1.06) * outCubic((tp - PRESS_DOWN - PRESS_UP) / PRESS_SETTLE)
end

function HudMotion.pressEnd(): number
	return (PRESS_DOWN + PRESS_UP + PRESS_SETTLE) * InkSplat.TimeScale
end

-- Real-time feedback (not slowed by the kit): a smooth bump of `amount` that is back at rest after `length` s.
function HudMotion.kick(age: number, amount: number, length: number): number
	if age <= 0 or age >= length then
		return 1
	end
	return 1 + amount * math.sin(math.pi * age / length)
end

------------------------------------------------------------------------------------------------
-- One-shot shine
------------------------------------------------------------------------------------------------

local Shine = {}
Shine.__index = Shine

type ShineFields = {
	_overlay: ImageLabel,
	_gradient: UIGradient,
	_startedAt: number?,
	_duration: number,
}
export type Shine = typeof(setmetatable({} :: ShineFields, Shine))
export type ShineOptions = { Duration: number?, Width: number?, Strength: number?, Rotation: number?, Mask: string? }

local WHITE = Color3.new(1, 1, 1)

function Shine.new(image: ImageLabel | ImageButton, options: ShineOptions?): Shine
	local o: ShineOptions = options or {}
	local width = math.clamp(o.Width or 0.16, 0.02, 0.45)
	local strength = math.clamp(o.Strength or 0.6, 0, 1)
	local source = image :: any
	local overlay = Instance.new("ImageLabel")
	overlay.Name = "HudShine"
	overlay.Archivable = false
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.AnchorPoint = Vector2.new(0.5, 0.5)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Image = if o.Mask ~= nil and o.Mask ~= "" then o.Mask else source.Image
	if o.Mask == nil or o.Mask == "" then
		overlay.ImageRectOffset = source.ImageRectOffset
		overlay.ImageRectSize = source.ImageRectSize
	end
	overlay.ScaleType = source.ScaleType
	overlay.SliceCenter = source.SliceCenter
	overlay.SliceScale = source.SliceScale
	overlay.ImageColor3 = WHITE
	overlay.ZIndex = image.ZIndex
	overlay.Active = false
	overlay.Visible = false
	overlay:SetAttribute("InkSplatFx", true)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(WHITE)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - width, 1),
		NumberSequenceKeypoint.new(0.5, 1 - strength),
		NumberSequenceKeypoint.new(0.5 + width, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Rotation = o.Rotation or 20
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = overlay
	overlay.Parent = image
	local self = setmetatable({} :: ShineFields, Shine)
	self._overlay = overlay
	self._gradient = gradient
	self._startedAt = nil
	self._duration = math.max(0.05, o.Duration or 0.5)
	return self
end

function Shine.Play(self: Shine, now: number)
	if UiFx.IsReducedMotion() then
		return
	end
	self._startedAt = now
end

function Shine.IsPlaying(self: Shine, now: number): boolean
	local started = self._startedAt
	return started ~= nil and now >= started and now - started < self._duration
end

function Shine.Step(self: Shine, now: number)
	local started = self._startedAt
	local overlay = self._overlay
	if started == nil or now < started or now - started >= self._duration then
		if overlay.Visible then
			overlay.Visible = false
		end
		if started ~= nil and now - started >= self._duration then
			self._startedAt = nil
		end
		return
	end
	local u = (now - started) / self._duration
	u = -(math.cos(math.pi * u) - 1) / 2 -- in-out sine
	overlay.Visible = true
	self._gradient.Offset = Vector2.new(-1 + 2 * u, 0)
end

function Shine.Destroy(self: Shine)
	self._overlay:Destroy()
end

HudMotion.Shine = Shine


return HudMotion
