--!strict
--[[
	LoadingScreen — the join's loading screen (reference/loading_screen/PLAN.md; user request 2026-10-10: "create me a
	loading screen for the game", the INKSHOT logo animated like the user's reference video, a Hypershot join).

	ReplicatedFirst.LoadingBoot starts it in the first frames after Roblox's own join screen; the template is the
	sibling ScreenGui ReplicatedFirst.LoadingGui. Nothing here requires ReplicatedStorage (it isn't there yet): the
	ink-splat curves are copies of Client/UI/InkSplat's, at the reference's 1x speed (not InkSplat.TimeScale).

	The screen (PLAN.md §3): the INKSHOT logo on a dark ink backdrop, a red rules line, a rotating tip, the bar and a
	status line.
	  Intro (I = 0 once the logo's pictures are in, 1.0 s): INK slams in from the left and SHOT from the right; they
	         collide, punch once, throw their droplets; a lock-on ring snaps onto the crosshair O; the texts and the
	         bar come in.
	  Idle   the logo sits still (the reference, and the kit's rule); a shine crosses it every 3 s; the bar starts
	         empty once it is in and follows the real loading stages, at most FillRate a second (a join already loaded
	         under it still shows it run from 0); a new tip every 4.5 s.
	  Outro  (O = 0 once loading is done, 3.35 s, timed from the reference): the texts and bar go; 0.64 burst
	         (ink-neon chevrons, glow, sparkles, a brighter logo); 0.86 zoom x1.35 about the letters' baseline and an
	         ink shot fires out through the O and the T; the glow settles; 2.35 Revealing fires (the lobby plays its
	         entrance) and the whole screen fades out; 3.35 Done fires and the ScreenGui is destroyed.
	Real progress (PLAN.md §4): five stages with weights and timeouts. Join (game.Loaded) and Boot (the client root's
	BootState) are watched here; Save, Lobby and Pictures are reported by Client/Controllers/LoadingController. The
	bar never goes backwards; whatever happens the screen leaves after 45 s (a failed boot: after 5 s).
	Backdrop splats (2026-10-10, user: "the little faded splats, have it tween/animate"): the Backdrop's faint "Ink..."
	splats splat in with the intro, then drift, turn and swell slowly (each on its own slow waves, never in step), and
	swell and glow with the outro's burst and zoom.
	Reduced motion (options.Reduced, else GuiService.ReducedMotionEnabled ONLY while this module's HonorReducedMotion
	attribute is true; 2026-10-12, live fix, user: "Reduce Motion: ignore it game-wide — every animation plays in full
	for everyone, like in Studio. One switch; can be reverted.": the attribute is false by default = full motion for
	everyone, true = the rollback; reference/live_fix_motion/CHANGES.md; the V2 look asks the core, CORE.ReducedMotion):
	no slams, shake, zoom, shot or sparkles; the intro is a 0.3 s fade, the outro a brightness flash, a hold and the fade.
	Low graphics (SavedQualityLevel <= 3): no sparkles, no glow, 4 shot droplets.
	Studio: the module's StudioMode attribute: "Short" (default: no minimum time, the outro squeezed into ~1.4 s),
	"Full" or "Off" (no screen).

	Module API (the join's screen; both LoadingBoot and LoadingController require this one table):
	  LoadingScreen.Start(options?) -> Screen?      LoadingScreen.Get() -> Screen?      LoadingScreen.ShouldShow()
	  LoadingScreen.Report(stage, fraction)  .Finish(stage)  .SetTips(tips)  .Abort(reason?)
	  LoadingScreen.IsActive()   (a screen is up)    .IsHolding() (up and not yet revealing: the lobby waits)
	  LoadingScreen.IsDone()     (no screen, or it is gone)     .Inspect()
	  LoadingScreen.Revealing / .Done : RBXScriptSignal (fired by the join's screen)
	  LoadingScreen.Beat : RBXScriptSignal<beat>  the outro's hits ("Burst", "Zoom"): LoadingController plays sounds
	Screen (LoadingScreen.new(options): previews, specs):
	  options { Template: ScreenGui?, Parent: Instance?, Manual: boolean? (no RenderStepped: StepAt), Mode: "Full" |
	            "Short"?, Reduced: boolean?, Low: boolean?, Fake: number? (every stage done after that many s),
	            Clock: (() -> number)?, Watch: boolean? (Join / Boot from the game; default true unless Manual),
	            Loaded / BootState: (() -> ...)? (specs: what Join / Boot read) }
	  screen:StepAt(t) (Manual: t = seconds since it showed)   screen:Pose(kind, t, fill?) (a still: "intro" | "idle"
	  | "outro")   :Report / :Finish / :SetTips / :Inspect / :Abort / :Destroy   screen.Revealing / .Done (Event)
	Pure (specs): LoadingScreen.Timeline.intro(t, reduced?) / .idle(t, reduced?) / .outro(t, reduced?, short?) -> Pose,
	  .drop(i, t) / .shot(t, low?) / .sparkle(i, t) / .splat(i, t, reduced?); LoadingScreen.Progress.new() / .report /
	  .finish / .step / .target / .status / .complete; LoadingScreen.Times (the beats), LoadingScreen.Stages.
	Studio only: LoadingScreen.DevBridge (BindableFunction child of the module, made at Start): "State", "Replay"
	{ Mode?, Hold? }, "Freeze" { Kind, T, Fill? }, "Stage" { Name, Fraction? }, "Outro".
	(2026-10-11, loading screen v2: reference/loading_screen_v2/PLAN.md) Style: the module's Style attribute picks the look.
	"V2" (the default once ReplicatedFirst.LoadingGuiV2 and the child module V2 exist) is the studio card, the INKSHOT
	pop, the dev's tip bubble with its easter eggs, the LOADING bar and the blur reveal; "V1" is this file's own look
	(LoadingScreen.new + LoadingGui), kept as the instant rollback. Both share the stages, the events and the DevBridge
	(which also takes "Tap" and "Shoot" for v2's easter eggs). LoadingScreen.Style() / .TemplateName().
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md) the trip to a match
	server and back. V2 screens take options.Variant: "Teleport" (the teleport screen, Client.UI.TeleportScreen: never the
	join's screen, no events), "Match" (arriving on a match server: the stages Join, Boot, Save, Roster, Pictures) or
	"Return" (arriving back on a lobby server); options.Hint (the TeleportData) and options.Arriving (the copy
	TeleportService:GetArrivingTeleportGui() returned: the new screen takes over from it). No Variant = today's join.
	  LoadingScreen.StartArrival(options) -> Screen?   a new join's screen once the last one is gone (the Studio trip)
	  LoadingScreen.NewTeleport(options) -> Screen?    a V2 screen in the Teleport variant (nil: Style V1 / no parts)
	  LoadingScreen.SetRoster(roster)   .Variant() -> string?   .ReleaseRevealBlur()   .Started : RBXScriptSignal
	  LoadingScreen.MatchStages; Progress.new(stages?) (each state keeps its own stage list)
	DevBridge adds "Teleport" { Hint?, Phase? }, "Arrive" { Variant?, Hint?, Hold? } and "Roster" <roster>.
	Owner: loading screen build, 2026-10-10.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LoadingScreen = {}

------------------------------------------------------------------------------------------------
-- Beats (seconds, the reference's 1x speed)
------------------------------------------------------------------------------------------------

local Times = {
	-- intro (I)
	Slam = 0.18, -- the halves meet
	SlamFrom = 0.6, -- logo widths each half starts away (0.30 of the screen)
	SlamTurn = 10,
	DropGap = 0.015,
	DropFly = 0.12,
	LockFrom = 0.3,
	LockLand = 0.55,
	LockLeave = 0.85,
	TextsIn = 0.55,
	TextGap = 0.06,
	TextFade = 0.12,
	TextRise = 12, -- design px
	IntroEnd = 1.0,
	ReducedIntro = 0.3,
	SplatIn = { 0.04, 0.12 }, -- intro s each backdrop splat lands ("Ink..." children of Backdrop, in name order)
	-- idle
	ShineFirst = 1.2,
	ShinePeriod = 3.0,
	ShinePass = 0.8,
	TipEvery = 4.5,
	TipFade = 0.2,
	-- outro (O)
	Cut = 0.08,
	Burst = 0.64,
	Zoom = 0.86,
	ZoomTime = 0.06,
	ZoomScale = 1.35,
	Settle = 1.6,
	Reveal = 2.35,
	End = 3.35,
	ShortEnd = 1.4, -- Studio "Short": the outro squeezed into this
	-- progress
	MinShown = 2.5, -- the outro never starts sooner (a fast join still shows the bar move)
	Cap = 45, -- the screen leaves by then, whatever happens
	FailedWait = 5, -- a failed boot: the outro after this
	ArtWait = 2, -- the logo's pictures get this long before the intro plays anyway
	FillDone = 0.995,
	FillWait = 0.5,
	-- (2026-10-10, user: "the bar starts from the beginning") the bar runs from empty once it is in, at most this many
	-- bar-widths a second, so a join that has already loaded under it still shows it fill from 0
	FillRate = 0.55,
}
LoadingScreen.Times = Times

------------------------------------------------------------------------------------------------
-- Curves (copies of Client/UI/InkSplat's, 1x)
------------------------------------------------------------------------------------------------

local function clamp01(u: number): number
	return math.clamp(u, 0, 1)
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

-- a landing: from `from` to `peak` at `hit`, at rest (1) at hit + settle
local function land(t: number, from: number, peak: number, hit: number, settle: number): number
	if t <= 0 then
		return from
	end
	if t < hit then
		return lerp(from, peak, outQuart(t / hit))
	end
	return lerp(peak, 1, outCubic(clamp01((t - hit) / settle)))
end

-- a reaction: 1 -> peak -> 1 (InkSplat.punch)
local function punch(t: number, peak: number, up: number, down: number): number
	if t <= 0 or t >= up + down then
		return 1
	end
	if t < up then
		return lerp(1, peak, outQuart(t / up))
	end
	return lerp(peak, 1, outCubic((t - up) / down))
end

-- a decaying shake (design px)
local function shake(t: number, amplitude: number, length: number): Vector2
	if t <= 0 or t >= length then
		return Vector2.zero
	end
	local k = amplitude * (1 - t / length) ^ 2
	return Vector2.new(math.sin(t * 97) * k, math.cos(t * 71) * k)
end

-- a value that jumps to `top` at 0 and eases to `rest` by `length`
local function decay(t: number, top: number, rest: number, length: number): number
	return lerp(top, rest, outCubic(clamp01(t / length)))
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

local function random(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

------------------------------------------------------------------------------------------------
-- Timeline (pure): a pose per instant
------------------------------------------------------------------------------------------------

export type Half = { X: number, Y: number, Rotation: number, Scale: number, Alpha: number, Flash: number }
export type Text = { Alpha: number, Rise: number }
export type Pose = {
	Ink: Half, -- X / Y: offsets in logo fractions; Alpha 0..1; Flash: the white mask's opacity
	Shot: Half,
	Shake: Vector2, -- design px
	Zoom: number, -- about the letters' baseline
	DropT: number, -- s since the droplets were thrown (< 0: not yet; large: at home)
	DropAlpha: number,
	Reticle: { Scale: number, Alpha: number, Rotation: number },
	OFlash: number,
	Shine: number?, -- the band's centre across the logo (0..1), nil = none
	Glow: number,
	Chevrons: { Scale: number, Alpha: number },
	SparkT: number, -- s since the burst (< 0 = none)
	ShotT: number, -- s since the ink shot fired (< 0 = none)
	Texts: { Rules: Text, Tip: Text, Bar: Text, Status: Text },
	SplatPunch: number, -- the backdrop splats' swell with the outro's burst and zoom (1 = none)
	SplatGlow: number, -- extra opacity of the backdrop splats (0 = their own)
	Fade: number, -- the whole screen (1 shown .. 0 gone)
}

local TEXT_ORDER = { "Rules", "Tip", "Bar", "Status" }

local function half(): Half
	return { X = 0, Y = 0, Rotation = 0, Scale = 1, Alpha = 1, Flash = 0 }
end

-- everything at rest: the logo still, the texts shown, no effects
local function rest(): Pose
	return {
		Ink = half(),
		Shot = half(),
		Shake = Vector2.zero,
		Zoom = 1,
		DropT = 99,
		DropAlpha = 1,
		Reticle = { Scale = 1, Alpha = 0, Rotation = 0 },
		OFlash = 0,
		Shine = nil,
		Glow = 0,
		Chevrons = { Scale = 1, Alpha = 0 },
		SparkT = -1,
		ShotT = -1,
		Texts = {
			Rules = { Alpha = 1, Rise = 0 },
			Tip = { Alpha = 1, Rise = 0 },
			Bar = { Alpha = 1, Rise = 0 },
			Status = { Alpha = 1, Rise = 0 },
		},
		SplatPunch = 1,
		SplatGlow = 0,
		Fade = 1,
	}
end

local Timeline = {}
LoadingScreen.Timeline = Timeline

function Timeline.rest(): Pose
	return rest()
end

-- The intro, `t` s after the logo's pictures came in.
function Timeline.intro(t: number, reduced: boolean?): Pose
	local pose = rest()
	if reduced then
		local a = clamp01(t / Times.ReducedIntro)
		pose.Ink.Alpha, pose.Shot.Alpha, pose.DropAlpha = a, a, a
		for _, name in TEXT_ORDER do
			(pose.Texts :: any)[name].Alpha = a
		end
		return pose
	end
	-- the slam: INK from the left, SHOT from the right, turned; opaque within 0.04 s
	local alpha = clamp01(t / 0.04)
	if t < Times.Slam then
		local u = outQuart(clamp01(t / Times.Slam))
		pose.Ink.X, pose.Ink.Rotation = -Times.SlamFrom * (1 - u), -Times.SlamTurn * (1 - u)
		pose.Shot.X, pose.Shot.Rotation = Times.SlamFrom * (1 - u), Times.SlamTurn * (1 - u)
	end
	pose.Ink.Alpha, pose.Shot.Alpha = alpha, alpha
	-- the impact: both halves punch once, a small shake, a white flash
	local hit = t - Times.Slam
	local scale = punch(hit, 1.06, 0.06, 0.16)
	pose.Ink.Scale, pose.Shot.Scale = scale, scale
	local flash = if hit >= 0 then 0.3 * (1 - clamp01(hit / 0.14)) else 0
	pose.Ink.Flash, pose.Shot.Flash = flash, flash
	pose.Shake = shake(hit, 3, 0.12)
	pose.DropT = hit
	-- the lock-on: the ring shrinks onto the O, lands with a flash, then lets go
	if t >= Times.LockFrom then
		local u = clamp01((t - Times.LockFrom) / (Times.LockLand - Times.LockFrom))
		pose.Reticle.Scale = lerp(2.2, 1, outCubic(u))
		pose.Reticle.Rotation = lerp(70, 0, outCubic(u))
		pose.Reticle.Alpha = clamp01(u / 0.4) * (1 - clamp01((t - Times.LockLeave) / (Times.IntroEnd - Times.LockLeave)))
	end
	if t >= Times.LockLand then
		pose.OFlash = 0.6 * (1 - clamp01((t - Times.LockLand) / 0.2))
	end
	-- the texts and the bar fade in and rise, one after the other
	for i, name in TEXT_ORDER do
		local start = Times.TextsIn + (i - 1) * Times.TextGap
		local u = clamp01((t - start) / Times.TextFade)
		local text: Text = (pose.Texts :: any)[name]
		text.Alpha = u
		text.Rise = Times.TextRise * (1 - outCubic(u))
	end
	return pose
end

function Timeline.introEnd(reduced: boolean?): number
	return if reduced then Times.ReducedIntro else Times.IntroEnd
end

-- While loading (`t` = s since the intro started): the logo sits still; the shine crosses it every 3 s.
function Timeline.idle(t: number, reduced: boolean?): Pose
	local pose = rest()
	if not reduced and t >= Times.ShineFirst then
		local k = (t - Times.ShineFirst) % Times.ShinePeriod
		if k < Times.ShinePass then
			pose.Shine = lerp(-0.15, 1.15, k / Times.ShinePass)
		end
	end
	return pose
end

-- The outro, `t` s after loading was done. `short`: Studio's squeezed version.
function Timeline.outro(t: number, reduced: boolean?, short: boolean?): Pose
	if short then
		t *= Times.End / Times.ShortEnd
	end
	local pose = rest()
	local out = 1 - clamp01(t / Times.Cut)
	for _, name in TEXT_ORDER do
		(pose.Texts :: any)[name].Alpha = out
	end
	pose.DropT = 99
	-- the burst: chevrons, glow, sparkles, a brighter logo
	local burst = t - Times.Burst
	local zoom = t - Times.Zoom
	local flash = 0
	if burst >= 0 then
		pose.Chevrons.Alpha = clamp01(burst / 0.04)
		pose.Chevrons.Scale = if reduced then 1 else lerp(0.9, 1, outQuart(clamp01(burst / 0.06)))
		pose.Glow = 0.55
		flash = decay(burst, 0.28, 0.16, Times.Zoom - Times.Burst)
		pose.SparkT = if reduced then -1 else burst
	end
	-- the zoom and the shot
	if zoom >= 0 then
		pose.Glow = decay(zoom, 0.85, 0.45, Times.Settle - Times.Zoom)
		flash = decay(zoom, 0.5, 0.1, Times.Settle - Times.Zoom)
		if not reduced then
			local u = clamp01(zoom / Times.ZoomTime)
			pose.Zoom = lerp(1, Times.ZoomScale, 1 - (1 - u) ^ 2)
			pose.Shake = shake(zoom, 4, 0.15)
			pose.Reticle.Alpha = 1
			pose.Reticle.Scale = lerp(1.5, 1, outQuart(clamp01(zoom / 0.06)))
			pose.OFlash = 0.7 * (1 - clamp01(zoom / 0.25))
			pose.ShotT = zoom
		end
	end
	pose.Ink.Flash, pose.Shot.Flash = flash, flash
	-- the backdrop splats swell with the burst and again with the zoom, and glow a little
	if burst >= 0 then
		pose.SplatGlow = decay(burst, 0.7, 0.3, Times.Settle - Times.Burst)
		if not reduced then
			pose.SplatPunch = math.max(punch(burst, 1.07, 0.08, 0.3), punch(zoom, 1.1, 0.06, 0.35))
		end
	end
	-- the reveal: the whole screen fades into the lobby
	pose.Fade = 1 - clamp01((t - Times.Reveal) / (Times.End - Times.Reveal))
	return pose
end

-- The outro's length in real seconds (Studio "Short" squeezes it).
function Timeline.outroEnd(short: boolean?): number
	return if short then Times.ShortEnd else Times.End
end

function Timeline.revealAt(short: boolean?): number
	return if short then Times.Reveal * Times.ShortEnd / Times.End else Times.Reveal
end

-- Droplet `i` (1..n, left to right), `t` s after the throw: flies from the seam to its spot (Dot: from 0, peak
-- x1.15). Returns progress (0 seam .. 1 home), scale, alpha.
function Timeline.drop(i: number, t: number): (number, number, number)
	local u = t - (i - 1) * Times.DropGap
	if u <= 0 then
		return 0, 0, 0
	end
	return outQuart(clamp01(u / Times.DropFly)), land(u, 0, 1.15, 0.06, 0.08), 1
end

export type ShotPose = {
	HeadX: number, -- logo fractions
	HeadAlpha: number,
	TrailLeft: number,
	TrailRight: number,
	TrailAlpha: number,
	TrailThin: number,
	Drops: { { X: number, Y: number, Alpha: number } }, -- Y: offset down from the O, logo heights
}

local SHOT_FROM = 0.757 -- the O's centre (art/layout.json "o"); the template's OCentre attribute wins at runtime
local SHOT_TO = 1.8
local SHOT_TRAVEL = 0.16
local SHOT_DRY_FROM, SHOT_DRY = 0.2, 0.54

-- The ink shot, `t` s after it fired (from = the O's centre in logo fractions).
function Timeline.shot(t: number, low: boolean?, from: number?): ShotPose?
	if t < 0 then
		return nil
	end
	local origin = from or SHOT_FROM
	local travel = clamp01(t / SHOT_TRAVEL)
	local head = lerp(origin, SHOT_TO, travel)
	local dry = clamp01((t - SHOT_DRY_FROM) / SHOT_DRY)
	local drops = {}
	local count = if low then 4 else 8
	for j = 1, count do
		local x = lerp(origin + 0.06, 1.55, j / (count + 1))
		local born = SHOT_TRAVEL * (x - origin) / (SHOT_TO - origin)
		local age = t - born
		if age >= 0 then
			table.insert(drops, {
				X = x + age * 0.05,
				Y = 1.4 * age * age + 0.02 * age,
				Alpha = 1 - clamp01(age / 0.6),
			})
		end
	end
	return {
		HeadX = head,
		HeadAlpha = 1 - clamp01((t - SHOT_TRAVEL) / 0.05),
		TrailLeft = origin,
		TrailRight = math.max(origin + 0.01, head - 0.025),
		TrailAlpha = 1 - dry * dry,
		TrailThin = lerp(1, 0.85, dry),
		Drops = drops,
	}
end

export type SparklePose = { X: number, Y: number, Scale: number, Alpha: number, Rotation: number, Size: number }

-- the 14 sparkles' spots around the logo (seeded: the same every time)
local SPARKLES: { { X: number, Y: number, Size: number, Phase: number, Delay: number } } = {}
do
	local nextUnit = random(20261010)
	for i = 1, 14 do
		local angle = (i - 1) / 14 * math.pi * 2 + (nextUnit() - 0.5) * 0.35
		local reach = 0.85 + nextUnit() * 0.3
		table.insert(SPARKLES, {
			X = 0.5 + math.cos(angle) * 0.5 * reach,
			Y = 0.5 + math.sin(angle) * 0.56 * reach,
			Size = 0.7 + nextUnit() * 0.6,
			Phase = nextUnit() * math.pi * 2,
			Delay = (i - 1) * 0.02,
		})
	end
end

-- Sparkle `i`, `t` s after the burst: pops in (x1.3 peak), then twinkles.
function Timeline.sparkle(i: number, t: number): SparklePose?
	local spot = SPARKLES[i]
	if spot == nil then
		return nil
	end
	local u = t - spot.Delay
	if u <= 0 then
		return nil
	end
	local scale = land(u, 0, 1.3, 0.06, 0.1)
	local alpha = 1
	if u > 0.2 then
		local twinkle = 0.6 + 0.4 * math.cos(2 * math.pi * (u - 0.2) / 0.75 + spot.Phase)
		scale *= twinkle
		alpha = 0.45 + 0.55 * twinkle
	end
	return { X = spot.X, Y = spot.Y, Scale = scale, Alpha = alpha, Rotation = u * 40 + spot.Phase * 10, Size = spot.Size }
end

-- each backdrop splat's slow drift: { period s, size } of its swell, turn (degrees) and sway (screen fractions)
local SPLAT_DRIFT = {
	{ Swell = { 7.0, 0.05 }, Turn = { 11.0, 5 }, SwayX = { 9.0, 0.012 }, SwayY = { 13.0, 0.016 }, Phase = 0.0 },
	{ Swell = { 8.5, 0.06 }, Turn = { 12.5, 6 }, SwayX = { 10.0, 0.014 }, SwayY = { 7.5, 0.012 }, Phase = 1.9 },
}
local SPLAT_FROM, SPLAT_PEAK, SPLAT_HIT, SPLAT_SETTLE, SPLAT_TURN = 0.55, 1.05, 0.22, 0.35, 12
local SPLAT_FADE, SPLAT_RAMP = 0.15, 1.5

export type SplatPose = { X: number, Y: number, Rotation: number, Scale: number, Alpha: number }

-- Backdrop splat `i`, `t` s after the intro started: it lands (x0.55 -> x1.05 -> x1, turning in from 12 degrees), then
-- drifts: a slow swell, turn and sway that start from rest and ease in. Reduced motion: a plain fade in, still.
function Timeline.splat(i: number, t: number, reduced: boolean?): SplatPose
	local starts = Times.SplatIn
	local start = starts[i] or (starts[#starts] + 0.08 * (i - #starts))
	local u = t - start
	if u <= 0 then
		return { X = 0, Y = 0, Rotation = 0, Scale = 1, Alpha = 0 }
	end
	if reduced then
		return { X = 0, Y = 0, Rotation = 0, Scale = 1, Alpha = clamp01(u / Times.ReducedIntro) }
	end
	local landed = SPLAT_HIT + SPLAT_SETTLE
	local sign = if i % 2 == 0 then -1 else 1
	local turnIn = SPLAT_TURN * sign * (1 - outCubic(clamp01(u / landed)))
	local d = u - landed
	local x, y, turn, swell = 0, 0, 0, 0
	if d > 0 then
		local drift = SPLAT_DRIFT[(i - 1) % #SPLAT_DRIFT + 1]
		local k = smooth(clamp01(d / SPLAT_RAMP))
		local function wave(spec: { number }, offset: number): number
			local phase = drift.Phase + offset
			return k * spec[2] * (math.sin(2 * math.pi * d / spec[1] + phase) - math.sin(phase))
		end
		swell = wave(drift.Swell, 0)
		turn = wave(drift.Turn, 1.1) * sign
		x = wave(drift.SwayX, 2.3)
		y = wave(drift.SwayY, 3.7)
	end
	return {
		X = x,
		Y = y,
		Rotation = turnIn + turn,
		Scale = land(u, SPLAT_FROM, SPLAT_PEAK, SPLAT_HIT, SPLAT_SETTLE) * (1 + swell),
		Alpha = clamp01(u / SPLAT_FADE),
	}
end

------------------------------------------------------------------------------------------------
-- Progress (pure): the stages the bar follows
------------------------------------------------------------------------------------------------

export type StageSpec = { Name: string, Weight: number, Timeout: number?, Status: string, Late: string? }

local Stages: { StageSpec } = {
	{ Name = "Join", Weight = 0.25, Timeout = nil, Status = "Joining the server..." },
	{ Name = "Boot", Weight = 0.15, Timeout = 30, Status = "Starting up..." },
	{ Name = "Save", Weight = 0.25, Timeout = 20, Status = "Fetching your save...", Late = "Your save is taking a while..." },
	{ Name = "Lobby", Weight = 0.20, Timeout = 30, Status = "Loading the lobby..." },
	{ Name = "Pictures", Weight = 0.15, Timeout = 6, Status = "Loading..." },
}
LoadingScreen.Stages = Stages

-- (2026-10-20, matchmaking) arriving on a match server (Variant "Match"): no lobby; the Roster stage waits for the
-- match's players (LoadingController reports it from MatchRosterReady / MatchRosterExpected; the server fills the
-- empty seats with bots after its 20 s wait, so 25 s at most)
local MatchStages: { StageSpec } = {
	{ Name = "Join", Weight = 0.25, Timeout = nil, Status = "Joining the match..." },
	{ Name = "Boot", Weight = 0.15, Timeout = 30, Status = "Starting up..." },
	{ Name = "Save", Weight = 0.25, Timeout = 20, Status = "Fetching your save...", Late = "Your save is taking a while..." },
	{ Name = "Roster", Weight = 0.20, Timeout = 25, Status = "Waiting for players..." },
	{ Name = "Pictures", Weight = 0.15, Timeout = 6, Status = "Loading..." },
}
LoadingScreen.MatchStages = MatchStages

export type StageState = { Fraction: number, Done: boolean, TimedOut: boolean, ActiveAt: number?, DoneAt: number? }
export type ProgressState = { Stages: { [string]: StageState }, Late: string?, LateUntil: number, Specs: { StageSpec }? }

local Progress = {}
LoadingScreen.Progress = Progress

local CREEP, CREEP_TIME = 0.35, 4 -- an active stage with no news creeps up to 35 % (time constant 4 s)

-- (2026-10-20) `stages`: the list this state follows (default Stages; the Match variant passes MatchStages)
function Progress.new(stages: { StageSpec }?): ProgressState
	local specs = stages or Stages
	local state: ProgressState = { Stages = {}, Late = nil, LateUntil = -math.huge, Specs = specs }
	for _, spec in specs do
		state.Stages[spec.Name] = { Fraction = 0, Done = false, TimedOut = false, ActiveAt = nil, DoneAt = nil }
	end
	return state
end

-- A stage's fraction (0..1); it never goes down.
function Progress.report(state: ProgressState, name: string, fraction: number)
	local stage = state.Stages[name]
	if stage == nil or stage.Done or fraction ~= fraction then
		return
	end
	stage.Fraction = math.max(stage.Fraction, clamp01(fraction))
end

function Progress.finish(state: ProgressState, name: string, now: number)
	local stage = state.Stages[name]
	if stage == nil or stage.Done then
		return
	end
	stage.Fraction = 1
	stage.Done = true
	stage.DoneAt = now
end

-- Timers: each stage's timeout runs from the moment every stage before it is done; an active stage with no news
-- creeps a little. Returns the names that timed out this step.
function Progress.step(state: ProgressState, now: number): { string }
	local timedOut = {}
	local before = true
	for _, spec in state.Specs or Stages do
		local stage = state.Stages[spec.Name]
		if before and not stage.Done then
			if stage.ActiveAt == nil then
				stage.ActiveAt = now
			end
			local active = now - (stage.ActiveAt :: number)
			stage.Fraction = math.max(stage.Fraction, CREEP * (1 - math.exp(-active / CREEP_TIME)))
			if spec.Timeout ~= nil and active >= spec.Timeout then
				Progress.finish(state, spec.Name, now)
				stage.TimedOut = true
				table.insert(timedOut, spec.Name)
				if spec.Late ~= nil then
					state.Late = spec.Late
					state.LateUntil = now + 2.5
				end
			end
		end
		if not stage.Done then
			before = false
		end
	end
	return timedOut
end

-- The bar's target: the weights of the stages done plus the running ones' fractions.
function Progress.target(state: ProgressState): number
	local total = 0
	for _, spec in state.Specs or Stages do
		total += spec.Weight * state.Stages[spec.Name].Fraction
	end
	return clamp01(total)
end

function Progress.complete(state: ProgressState): boolean
	for _, spec in state.Specs or Stages do
		if not state.Stages[spec.Name].Done then
			return false
		end
	end
	return true
end

-- The status line: the first stage not done (a timed-out stage's note shows for a moment).
function Progress.status(state: ProgressState, now: number): string
	if state.Late ~= nil and now < state.LateUntil then
		return state.Late :: string
	end
	for _, spec in state.Specs or Stages do
		if not state.Stages[spec.Name].Done then
			return spec.Status
		end
	end
	return "Loading..."
end

------------------------------------------------------------------------------------------------
-- Tips (device-neutral until LoadingController sends the device's own)
------------------------------------------------------------------------------------------------

LoadingScreen.Tips = {
	"Ink the ground: the team with the most turf wins.",
	"Swim through your own ink to move fast and refill your tank.",
	"Inking fills your special gauge. When it glows, use it!",
	"Bombs use a big chunk of ink: throw them where it counts.",
	"Weekly quests pay coins: check them on the leaderboard.",
}

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

export type Options = {
	Template: ScreenGui?,
	Parent: Instance?,
	Manual: boolean?,
	Mode: string?,
	Reduced: boolean?,
	Low: boolean?,
	Fake: number?,
	Clock: (() -> number)?,
	Watch: boolean?,
	Loaded: (() -> boolean)?, -- specs: instead of game:IsLoaded()
	BootState: (() -> string?)?, -- specs: instead of the client root's BootState attribute
	-- v2 only (LoadingScreen.V2)
	Dev: string?, -- "Liam" | "Night" (default: one at random)
	Seed: number?,
	Rare: boolean?,
	TemplateV2: ScreenGui?,
	-- (2026-10-20, matchmaking; V2 only) see LoadingScreen.V2's header
	Variant: string?, -- nil (the join) | "Teleport" | "Match" | "Return" (V1: the Match stages, audit shared#45)
	Hint: { [string]: any }?, -- the TeleportData (display only)
	Arriving: ScreenGui?, -- GetArrivingTeleportGui()'s copy: the new screen takes over from it
	MinSeconds: number?,
}

export type Screen = {
	Gui: ScreenGui,
	Revealing: RBXScriptSignal,
	Done: RBXScriptSignal,
	StepAt: (self: Screen, t: number) -> (),
	Pose: (self: Screen, kind: string, t: number, fill: number?) -> (),
	Report: (self: Screen, stage: string, fraction: number) -> (),
	Finish: (self: Screen, stage: string) -> (),
	SetTips: (self: Screen, tips: { string }) -> (),
	ForceOutro: (self: Screen) -> (),
	IsHolding: (self: Screen) -> boolean,
	IsDone: (self: Screen) -> boolean,
	Inspect: (self: Screen) -> { [string]: any },
	Abort: (self: Screen, reason: string?) -> (),
	Destroy: (self: Screen) -> (),
}

-- (2026-10-12, live fix: Reduce Motion ignored game-wide) The rule, pure (specs): an explicit option (o.Reduced) wins;
-- otherwise Roblox's Reduce Motion setting (robloxValue) counts only when the switch (honor) is on.
function LoadingScreen.resolveReduced(override: boolean?, honor: boolean, robloxValue: boolean?): boolean
	if override ~= nil then
		return override == true
	end
	return honor == true and robloxValue == true
end

-- (2026-10-12) The rollback switch: this module's HonorReducedMotion attribute. true = honour Roblox's Reduce Motion
-- setting again (v1 and v2); false / absent (the default) = the full motion for everyone, like in Studio.
function LoadingScreen.HonorsReducedMotion(): boolean
	return script:GetAttribute("HonorReducedMotion") == true
end

local function reducedMotion(): boolean
	local honor = LoadingScreen.HonorsReducedMotion()
	local roblox: boolean? = nil
	if honor then -- (2026-10-12) Roblox's setting is read only while the switch is on
		local ok, value = pcall(function(): any
			return (GuiService :: any).ReducedMotionEnabled
		end)
		roblox = ok and value == true
	end
	return LoadingScreen.resolveReduced(nil, honor, roblox)
end

local function lowGraphics(): boolean
	local ok, level = pcall(function(): any
		return UserSettings().GameSettings.SavedQualityLevel
	end)
	if not ok or typeof(level) ~= "EnumItem" or level == Enum.SavedQualitySetting.Automatic then
		return false
	end
	return (level :: EnumItem).Value <= 3
end

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

-- a part's resting look, recorded from the template (Studio edits stay the designer's)
type Rest = { Position: UDim2, Size: UDim2, Rotation: number, Bg: number, Image: number, Text: number, Stroke: number }

local function record(object: Instance): Rest?
	if not object:IsA("GuiObject") then
		return nil
	end
	local stroke = object:FindFirstChildOfClass("UIStroke")
	return {
		Position = object.Position,
		Size = object.Size,
		Rotation = object.Rotation,
		Bg = object.BackgroundTransparency,
		Image = if object:IsA("ImageLabel") or object:IsA("ImageButton") then object.ImageTransparency else 1,
		Text = if object:IsA("TextLabel") or object:IsA("TextButton") then object.TextTransparency else 1,
		Stroke = if stroke ~= nil then stroke.Transparency else 0,
	}
end

local function studioMode(): string
	local mode = script:GetAttribute("StudioMode")
	return if mode == "Full" or mode == "Off" or mode == "Short" then mode else "Short"
end

type HalfParts = { Frame: Frame, Punch: UIScale, Art: ImageLabel, Shine: ImageLabel, Flash: ImageLabel, Gradient: UIGradient }

local revealEvent = Instance.new("BindableEvent")
local doneEvent = Instance.new("BindableEvent")
local beatEvent = Instance.new("BindableEvent")
LoadingScreen.Revealing = revealEvent.Event
LoadingScreen.Done = doneEvent.Event
LoadingScreen.Beat = beatEvent.Event -- (beat: "Burst" | "Zoom") the outro's hits, for sounds (LoadingController)
-- (2026-10-20, matchmaking) a new join's screen became current (Start, StartArrival): LoadingController attaches to it
local startedEvent = Instance.new("BindableEvent")
LoadingScreen.Started = startedEvent.Event

local current: Screen? = nil

-- (2026-10-11) the look: "V2" unless the Style attribute says "V1" or v2's parts are missing (v1 is the fallback)
function LoadingScreen.Style(): string
	if script:GetAttribute("Style") == "V1" then
		return "V1"
	end
	local ready = script:FindFirstChild("V2") ~= nil and script.Parent ~= nil and script.Parent:FindFirstChild("LoadingGuiV2") ~= nil
	return if ready then "V2" else "V1"
end

function LoadingScreen.TemplateName(): string
	return if LoadingScreen.Style() == "V2" then "LoadingGuiV2" else "LoadingGui"
end

function LoadingScreen.new(options: Options?): Screen
	local o: Options = options or {}
	local template = o.Template or script.Parent:FindFirstChild("LoadingGui")
	assert(template ~= nil and template:IsA("ScreenGui"), "LoadingScreen: no LoadingGui template")
	local clock = o.Clock or os.clock
	local manual = o.Manual == true
	local watch = if o.Watch ~= nil then o.Watch else not manual
	local reduced = if o.Reduced ~= nil then o.Reduced else reducedMotion()
	local low = if o.Low ~= nil then o.Low else lowGraphics()
	local mode = o.Mode or (if RunService:IsStudio() then studioMode() else "Full")
	local short = mode == "Short"

	local gui = (template :: ScreenGui):Clone()
	gui.Name = "LoadingScreen"
	gui.Enabled = true
	local revealing = Instance.new("BindableEvent")
	local finished = Instance.new("BindableEvent")

	local fader = find(gui, "Fader") :: Frame
	local board = find(gui, "Fader.Board") :: Frame
	local logo = find(gui, "Fader.Board.Logo") :: Frame
	local zoomScale = find(logo, "Zoom") :: UIScale
	local pivot = tonumber(logo:GetAttribute("Pivot")) or 0.82
	local oAttr = logo:GetAttribute("OCentre")
	local oCentre: Vector2 = if typeof(oAttr) == "Vector2" then oAttr else Vector2.new(SHOT_FROM, 0.51)

	local rests: { [Instance]: Rest } = {}
	for _, object in gui:GetDescendants() do
		local r = record(object)
		if r ~= nil then
			rests[object] = r
		end
	end
	local function restOf(object: Instance): Rest
		return rests[object] :: Rest
	end

	-- the parts
	local function halfParts(name: string): HalfParts
		local frame = find(logo, name) :: Frame
		local shine = find(frame, "Shine") :: ImageLabel
		return {
			Frame = frame,
			Punch = find(frame, "Punch") :: UIScale,
			Art = find(frame, "Art") :: ImageLabel,
			Shine = shine,
			Flash = find(frame, "Flash") :: ImageLabel,
			Gradient = shine:FindFirstChildOfClass("UIGradient") :: UIGradient,
		}
	end
	local inkParts, shotParts = halfParts("Ink"), halfParts("Shot")
	local glow = find(logo, "Glow") :: ImageLabel
	local chevrons = find(logo, "Chevrons") :: ImageLabel
	local reticle = find(logo, "Reticle") :: ImageLabel
	local oflash = find(logo, "OFlash") :: Frame
	local trail = find(logo, "InkShot.Trail") :: ImageLabel
	local head = find(logo, "InkShot.Head") :: ImageLabel
	local shotDrops: { Frame } = {}
	for i = 1, 8 do
		local d = find(logo, "InkShot.Drop" .. i)
		if d ~= nil then
			table.insert(shotDrops, d :: Frame)
		end
	end
	local drops: { ImageLabel } = {}
	for i = 1, 32 do
		local d = find(logo, "Drops.Drop" .. i)
		if d == nil then
			break
		end
		table.insert(drops, d :: ImageLabel)
	end
	local sparkles: { ImageLabel } = {}
	for i = 1, 14 do
		local s = find(logo, "Sparkles.Sparkle" .. i)
		if s ~= nil then
			table.insert(sparkles, s :: ImageLabel)
		end
	end
	local backdropParts: { GuiObject } = {}
	local splats: { ImageLabel } = {} -- the faint ink splats ("Ink..." pictures of the Backdrop), animated
	for _, object in (find(gui, "Fader.Backdrop") :: Instance):GetDescendants() do
		if object:IsA("ImageLabel") and string.sub(object.Name, 1, 3) == "Ink" then
			table.insert(splats, object)
		elseif object:IsA("GuiObject") then
			table.insert(backdropParts, object)
		end
	end
	table.sort(splats, function(a: ImageLabel, b: ImageLabel): boolean
		return a.Name < b.Name
	end)
	table.insert(backdropParts, find(gui, "Fader.Backdrop") :: GuiObject)
	local texts: { [string]: GuiObject } = {
		Rules = find(board, "Rules") :: GuiObject,
		Tip = find(board, "Tip") :: GuiObject,
		Bar = find(board, "Bar") :: GuiObject,
		Status = find(board, "Status") :: GuiObject,
	}
	local bar = texts.Bar :: Frame
	local fill = find(bar, "Fill") :: Frame
	local gloss = find(fill, "Gloss") :: Frame
	local barHead = find(bar, "Head") :: ImageLabel
	local insetAttr = bar:GetAttribute("Inset")
	local inset: Vector2 = if typeof(insetAttr) == "Vector2" then insetAttr else Vector2.new(0.008, 0.2)
	local strokes: { UIStroke } = {}
	for _, object in gui:GetDescendants() do
		if object:IsA("UIStroke") and tonumber(object:GetAttribute("BaseThickness")) ~= nil then
			table.insert(strokes, object)
		end
	end
	local tipLabel = texts.Tip :: TextLabel
	local statusLabel = texts.Status :: TextLabel

	-- state
	local self = {} :: Screen
	self.Gui = gui
	self.Revealing = revealing.Event
	self.Done = finished.Event
	-- (audit 2026-11-13, Round 5, shared#45) on a match server V1 follows the match's stages (no Lobby stage there) and
	-- says which variant it is, so LoadingController reports the Roster stage (V1 draws no seats: same look as before)
	local progress = Progress.new(if o.Variant == "Match" then MatchStages else nil)
	local screenAny: any = self
	screenAny.Variant = o.Variant
	local phase = "Waiting"
	local startedAt = clock()
	local now = startedAt
	local artReady = manual
	local artAt: number? = nil
	local introAt: number? = nil
	local outroAt: number? = nil
	local paced = 0 -- the target the bar may show: 0 until the bar is in, then towards the real one at FillRate
	local pacedFullAt: number? = nil
	local revealed = false
	local destroyed = false
	local failed = false
	local capped = false
	local fillShown, fillVelocity = 0, 0
	local lastTarget = 0
	local headPunchAt = -math.huge
	local doneCount = 0
	local tips: { string } = table.clone(LoadingScreen.Tips)
	local tipIndex = 1
	local tipAt: number? = nil -- when the tip on show came in (nil until the intro shows the texts)
	local tipSwapped = false
	local lastStep = now
	local nextWatch = 0
	local connection: RBXScriptConnection? = nil
	local stageLog: { string } = {}
	local frozen: { Kind: string, T: number, Fill: number? }? = nil
	local beatsFired: { [string]: boolean } = {}

	local function seconds(): number
		return now - startedAt
	end

	local function log(text: string)
		table.insert(stageLog, string.format("%.2f %s", seconds(), text))
	end

	local function stampAttribute(name: string, value: any)
		local parent = gui.Parent
		if parent ~= nil and parent:IsA("PlayerGui") then
			parent:SetAttribute(name, value)
		end
	end

	-- stroke thickness follows the board's size (design 1080 px tall)
	local function scaleStrokes()
		local k = board.AbsoluteSize.Y / 1080
		if k <= 0 then
			return
		end
		for _, stroke in strokes do
			stroke.Thickness = (tonumber(stroke:GetAttribute("BaseThickness")) or 1) * k
		end
	end

	local function setTip(text: string)
		tipLabel.Text = text
	end

	-- the shine band: a vertical white band at `centre` (logo fractions) across a half's own gradient
	local BAND = 0.1
	local function shineHalf(parts: HalfParts, centre: number?, alpha: number)
		if centre == nil or alpha <= 0 then
			parts.Shine.ImageTransparency = 1
			return
		end
		local r = restOf(parts.Frame)
		local left = r.Position.X.Scale - r.Size.X.Scale / 2
		local width = r.Size.X.Scale
		local local_ = (centre - left) / width
		local w = BAND / width
		parts.Shine.ImageTransparency = 1 - 0.55 * alpha
		parts.Gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(math.clamp(0.5 - w, 0.001, 0.498), 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(math.clamp(0.5 + w, 0.502, 0.999), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		parts.Gradient.Offset = Vector2.new(local_ - 0.5, 0)
	end

	local function applyHalf(parts: HalfParts, h: Half, fade: number, shineAt: number?)
		local r = restOf(parts.Frame)
		parts.Frame.Position = r.Position + UDim2.fromScale(h.X, h.Y)
		parts.Frame.Rotation = r.Rotation + h.Rotation
		parts.Punch.Scale = h.Scale
		local a = h.Alpha * fade
		parts.Art.ImageTransparency = 1 - (1 - restOf(parts.Art).Image) * a
		parts.Flash.ImageTransparency = 1 - math.clamp(h.Flash, 0, 1) * a
		shineHalf(parts, shineAt, a)
	end

	local function applyFill(f: number, alpha: number)
		local w = 1 - 2 * inset.X
		fill.Size = UDim2.fromScale(w * f, 1 - 2 * inset.Y)
		fill.Position = UDim2.fromScale(inset.X + w * f / 2, 0.5)
		fill.Visible = f > 0.002
		local hr = restOf(barHead)
		local pop = punch(now - headPunchAt, 1.15, 0.06, 0.16)
		barHead.Position = UDim2.fromScale(inset.X + w * f, hr.Position.Y.Scale)
		barHead.Size = UDim2.fromScale(hr.Size.X.Scale * pop, hr.Size.Y.Scale * pop)
		barHead.Rotation = hr.Rotation + f * 220
		fill.BackgroundTransparency = 1 - (1 - restOf(fill).Bg) * alpha
		gloss.BackgroundTransparency = 1 - (1 - restOf(gloss).Bg) * alpha
		barHead.ImageTransparency = 1 - (1 - hr.Image) * alpha * (if f > 0.002 then 1 else 0)
	end

	local function applyText(name: string, t: Text, fade: number, extra: number)
		local object = texts[name]
		local r = restOf(object)
		local a = t.Alpha * fade * extra
		object.Position = r.Position + UDim2.fromScale(0, t.Rise / 1080)
		object.Visible = a > 0.001
		if object:IsA("TextLabel") then
			object.TextTransparency = 1 - (1 - r.Text) * a
		end
		object.BackgroundTransparency = 1 - (1 - r.Bg) * a
		local stroke = object:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Transparency = 1 - (1 - r.Stroke) * a
		end
	end

	-- the tip: a new one every TipEvery s (TipFade out, swap, TipFade in); returns its alpha
	local function stepTip(): number
		if tipAt == nil or #tips == 0 then
			return 1
		end
		local k = now - (tipAt :: number)
		if k >= Times.TipEvery + Times.TipFade then
			tipIndex = tipIndex % #tips + 1
			setTip(tips[tipIndex])
			tipAt = now
			tipSwapped = true
			k = 0
		end
		if k >= Times.TipEvery then
			return 1 - (k - Times.TipEvery) / Times.TipFade
		elseif tipSwapped and k < Times.TipFade then
			return k / Times.TipFade
		end
		return 1
	end
	local tipShown = 1
	local splatT = -1 -- s since the intro started (the backdrop splats' own clock, across intro, idle and outro)

	-- the whole pose onto the parts
	local function apply(pose: Pose, fillValue: number)
		local fade = pose.Fade
		tipShown = stepTip()
		for _, object in backdropParts do
			local r = restOf(object)
			object.BackgroundTransparency = 1 - (1 - r.Bg) * fade
			if object:IsA("ImageLabel") then
				object.ImageTransparency = 1 - (1 - r.Image) * fade
			end
		end
		-- the faint ink splats: land, drift, swell with the outro
		for i, splat in splats do
			local r = restOf(splat)
			local sp = Timeline.splat(i, splatT, reduced)
			local scale = sp.Scale * pose.SplatPunch
			splat.Position = r.Position + UDim2.fromScale(sp.X, sp.Y)
			splat.Rotation = r.Rotation + sp.Rotation
			splat.Size = UDim2.fromScale(r.Size.X.Scale * scale, r.Size.Y.Scale * scale)
			splat.ImageTransparency = 1 - math.clamp((1 - r.Image) * (1 + pose.SplatGlow), 0, 1) * sp.Alpha * fade
		end
		-- the logo: zoom about the baseline, shake
		local lr = restOf(logo)
		zoomScale.Scale = pose.Zoom
		local lift = (pivot - 0.5) * lr.Size.Y.Scale * (1 - pose.Zoom)
		logo.Position = lr.Position + UDim2.fromScale(pose.Shake.X / 1920, lift + pose.Shake.Y / 1080)
		applyHalf(inkParts, pose.Ink, fade, pose.Shine)
		applyHalf(shotParts, pose.Shot, fade, pose.Shine)
		glow.ImageTransparency = 1 - (if low then 0 else pose.Glow) * fade
		chevrons.ImageTransparency = 1 - pose.Chevrons.Alpha * fade
		local cr = restOf(chevrons)
		chevrons.Size = UDim2.fromScale(cr.Size.X.Scale * pose.Chevrons.Scale, cr.Size.Y.Scale * pose.Chevrons.Scale)
		-- droplets: from the seam to their spots
		local seam = Vector2.new(0.48, 0.5)
		local halfAlpha = math.max(pose.Ink.Alpha, pose.Shot.Alpha)
		for i, d in drops do
			local r = restOf(d)
			local p, s, a = Timeline.drop(i, pose.DropT)
			local home = Vector2.new(r.Position.X.Scale, r.Position.Y.Scale)
			local at = seam:Lerp(home, p)
			d.Position = UDim2.fromScale(at.X, at.Y)
			d.Size = UDim2.fromScale(r.Size.X.Scale * s, r.Size.Y.Scale * s)
			d.ImageTransparency = 1 - (1 - r.Image) * a * pose.DropAlpha * halfAlpha * fade
		end
		-- the lock-on ring and the O's flash
		local rr = restOf(reticle)
		reticle.ImageTransparency = 1 - pose.Reticle.Alpha * fade
		reticle.Size = UDim2.fromScale(rr.Size.X.Scale * pose.Reticle.Scale, rr.Size.Y.Scale * pose.Reticle.Scale)
		reticle.Rotation = rr.Rotation + pose.Reticle.Rotation
		oflash.BackgroundTransparency = 1 - pose.OFlash * fade
		-- the ink shot
		local shot = if pose.ShotT >= 0 then Timeline.shot(pose.ShotT, low, oCentre.X) else nil
		if shot ~= nil then
			local tr = restOf(trail)
			local width = shot.TrailRight - shot.TrailLeft
			trail.Position = UDim2.fromScale((shot.TrailLeft + shot.TrailRight) / 2, tr.Position.Y.Scale)
			trail.Size = UDim2.fromScale(width, tr.Size.Y.Scale * shot.TrailThin)
			trail.ImageTransparency = 1 - shot.TrailAlpha * fade
			local hr = restOf(head)
			head.Position = UDim2.fromScale(shot.HeadX, hr.Position.Y.Scale)
			head.ImageTransparency = 1 - shot.HeadAlpha * fade
			for j, d in shotDrops do
				local info = shot.Drops[j]
				if info ~= nil then
					local dr = restOf(d)
					d.Position = UDim2.fromScale(info.X, dr.Position.Y.Scale + info.Y)
					d.BackgroundTransparency = 1 - info.Alpha * fade
				else
					d.BackgroundTransparency = 1
				end
			end
		else
			trail.ImageTransparency = 1
			head.ImageTransparency = 1
			for _, d in shotDrops do
				d.BackgroundTransparency = 1
			end
		end
		-- sparkles
		for i, s in sparkles do
			local sp = if pose.SparkT >= 0 and not low then Timeline.sparkle(i, pose.SparkT) else nil
			if sp ~= nil then
				local r = restOf(s)
				s.Position = UDim2.fromScale(sp.X, sp.Y)
				s.Size = UDim2.fromScale(r.Size.X.Scale * sp.Size * sp.Scale, r.Size.Y.Scale * sp.Size * sp.Scale)
				s.Rotation = sp.Rotation
				s.ImageTransparency = 1 - sp.Alpha * fade
			else
				s.ImageTransparency = 1
			end
		end
		-- texts and bar
		applyText("Rules", pose.Texts.Rules, fade, 1)
		applyText("Tip", pose.Texts.Tip, fade, tipShown)
		applyText("Status", pose.Texts.Status, fade, 1)
		applyText("Bar", pose.Texts.Bar, fade, 1)
		applyFill(fillValue, pose.Texts.Bar.Alpha * fade)
	end

	local function poseNow(): Pose
		if phase == "Waiting" then
			local pose = rest()
			pose.Ink.Alpha, pose.Shot.Alpha, pose.DropAlpha = 0, 0, 0
			for _, name in TEXT_ORDER do
				(pose.Texts :: any)[name].Alpha = 0
			end
			return pose
		elseif phase == "Intro" then
			return Timeline.intro(now - (introAt :: number), reduced)
		elseif phase == "Idle" then
			return Timeline.idle(now - (introAt :: number), reduced)
		elseif phase == "Outro" or phase == "Done" then
			return Timeline.outro(now - (outroAt :: number), reduced, short)
		end
		return rest()
	end

	-- the bar has faded in (the intro's texts: Bar is the third), or the intro is over
	local BAR_IN = Times.TextsIn + 2 * Times.TextGap + Times.TextFade
	local function barIn(): boolean
		if phase == "Idle" or phase == "Outro" then
			return true
		end
		return phase == "Intro" and now - (introAt :: number) >= (if reduced then Times.ReducedIntro else BAR_IN)
	end

	-- Join and Boot, from the game itself
	local function watchGame()
		if not watch or now < nextWatch then
			return
		end
		nextWatch = now + 0.2
		if (if o.Loaded ~= nil then o.Loaded() else game:IsLoaded()) then
			self:Finish("Join")
		end
		local state: any
		if o.BootState ~= nil then
			state = o.BootState()
		else
			local player = Players.LocalPlayer
			local scripts = if player ~= nil then player:FindFirstChildOfClass("PlayerScripts") else nil
			local client = if scripts ~= nil then scripts:FindFirstChild("Client") else nil
			state = if client ~= nil then client:GetAttribute("BootState") else nil
		end
		if state == "Ready" then
			self:Finish("Boot")
		elseif state == "Failed" and not failed then
			failed = true
			log("boot failed")
		end
	end

	local function startOutro()
		if outroAt ~= nil then
			return
		end
		outroAt = now
		phase = "Outro"
		log("outro")
		stampAttribute("LoadingOutroAt", seconds())
	end

	local function finishUp()
		if destroyed then
			return
		end
		destroyed = true
		phase = "Done"
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		if not revealed then
			revealed = true
			revealing:Fire()
			if current == self then
				revealEvent:Fire()
			end
		end
		log("done")
		stampAttribute("LoadingDoneAt", seconds())
		if not manual then
			print("[LoadingScreen] " .. table.concat(stageLog, ", "))
		end
		finished:Fire()
		if current == self then
			doneEvent:Fire()
		end
		gui:Destroy()
	end

	local function step()
		if destroyed then
			return
		end
		if frozen ~= nil then
			return
		end
		watchGame()
		if o.Fake ~= nil and seconds() >= (o.Fake :: number) then
			for _, spec in Stages do
				self:Finish(spec.Name)
			end
		end
		for _, name in Progress.step(progress, now) do
			log(name .. " timed out")
		end
		-- the bar: starts empty once it is in (FillRate at most: "the bar starts from the beginning"), then a critically
		-- damped chase of that, never backwards; the head punches as it passes each finished stage
		local target = Progress.target(progress)
		lastTarget = math.max(lastTarget, target)
		local elapsed = math.max(0, now - lastStep)
		local dt = math.min(1 / 15, elapsed)
		lastStep = now
		if barIn() then
			local before = paced
			paced = math.min(lastTarget, paced + Times.FillRate * math.min(elapsed, 0.25))
			local edge = 0
			for _, spec in Stages do
				edge += spec.Weight
				if before < edge - 1e-6 and paced >= edge - 1e-6 then
					headPunchAt = now
				end
			end
		end
		if paced >= 1 - 1e-6 and pacedFullAt == nil then
			pacedFullAt = now
		end
		local omega = 16
		local accel = omega * omega * (paced - fillShown) - 2 * omega * fillVelocity
		fillVelocity += accel * dt
		local nextFill = fillShown + fillVelocity * dt
		fillShown = math.clamp(nextFill, fillShown, math.max(paced, fillShown))
		if fillShown >= paced then
			fillVelocity = 0
		end
		-- phases
		if phase == "Waiting" and (artReady or seconds() >= Times.ArtWait) then
			phase = "Intro"
			introAt = now
			artAt = seconds()
			tipAt = now
			log("intro")
			stampAttribute("LoadingIntroAt", seconds())
		end
		if phase == "Intro" and now - (introAt :: number) >= Timeline.introEnd(reduced) then
			phase = "Idle"
		end
		if phase == "Idle" then
			local complete = Progress.complete(progress)
			local shown = seconds()
			if not capped and shown >= Times.Cap then
				capped = true
				log("cap")
			end
			local filled = fillShown >= Times.FillDone or (pacedFullAt ~= nil and now - (pacedFullAt :: number) >= Times.FillWait)
			local ready = (complete and (short or shown >= Times.MinShown) and filled)
				or capped
				or (failed and shown >= Times.FailedWait)
			if ready then
				startOutro()
			end
		end
		if phase == "Outro" then
			local o_ = now - (outroAt :: number)
			local k = if short then Times.ShortEnd / Times.End else 1
			for _, beat in { "Burst", "Zoom" } do
				if not beatsFired[beat] and o_ >= (Times :: any)[beat] * k then
					beatsFired[beat] = true
					if current == self then
						beatEvent:Fire(beat)
					end
				end
			end
			if not revealed and o_ >= Timeline.revealAt(short) then
				revealed = true
				log("reveal")
				stampAttribute("LoadingRevealAt", seconds())
				revealing:Fire()
				if current == self then
					revealEvent:Fire()
				end
			end
			if o_ >= Timeline.outroEnd(short) then
				finishUp()
				return
			end
		end
		-- status and tip
		local status = if failed
			then "Something went wrong. Rejoin if the game doesn't start."
			elseif capped then "Almost there..."
			else Progress.status(progress, now)
		if statusLabel.Text ~= status then
			statusLabel.Text = status
		end
		splatT = if introAt ~= nil then now - (introAt :: number) else -1
		apply(poseNow(), fillShown)
	end
	local function guarded()
		local ok, err = pcall(step)
		if not ok then
			warn("[LoadingScreen] step failed, leaving: " .. tostring(err))
			self:Abort(tostring(err))
		end
	end

	-- API
	function self.StepAt(_self: Screen, t: number)
		now = startedAt + t
		guarded()
	end

	function self.Pose(_self: Screen, kind: string, t: number, fillValue: number?)
		frozen = { Kind = kind, T = t, Fill = fillValue }
		local pose = if kind == "intro" then Timeline.intro(t, reduced)
			elseif kind == "outro" then Timeline.outro(t, reduced, short)
			elseif kind == "waiting" then (function(): Pose
				local p = rest()
				p.Ink.Alpha, p.Shot.Alpha, p.DropAlpha = 0, 0, 0
				for _, name in TEXT_ORDER do
					(p.Texts :: any)[name].Alpha = 0
				end
				return p
			end)()
			else Timeline.idle(t, reduced)
		now = startedAt + math.max(t, 0)
		splatT = if kind == "waiting" then -1 elseif kind == "outro" then 4 + t else t
		apply(pose, fillValue or fillShown)
	end

	function self.Report(_self: Screen, stage: string, fraction: number)
		Progress.report(progress, stage, fraction)
	end

	function self.Finish(_self: Screen, stage: string)
		local s = progress.Stages[stage]
		if s == nil or s.Done then
			return
		end
		Progress.finish(progress, stage, now)
		doneCount += 1
		log(stage)
	end

	function self.SetTips(_self: Screen, list: { string })
		if type(list) ~= "table" or #list == 0 then
			return
		end
		tips = table.clone(list)
		tipIndex = math.random(1, #tips)
		if tipAt == nil then
			setTip(tips[tipIndex]) -- not shown yet: the device's own tip comes in with the texts
		end
	end

	function self.ForceOutro(_self: Screen)
		for _, spec in Stages do
			self:Finish(spec.Name)
		end
		frozen = nil
		if phase == "Idle" or phase == "Intro" or phase == "Waiting" then
			if phase ~= "Idle" then
				phase = "Idle"
				introAt = introAt or now
			end
			startOutro()
		end
	end

	function self.IsHolding(_self: Screen): boolean
		return not destroyed and not revealed
	end

	function self.IsDone(_self: Screen): boolean
		return destroyed
	end

	function self.Inspect(_self: Screen): { [string]: any }
		local stages = {}
		for _, spec in Stages do
			local s = progress.Stages[spec.Name]
			stages[spec.Name] = { Fraction = math.floor(s.Fraction * 1000) / 1000, Done = s.Done, TimedOut = s.TimedOut }
		end
		return {
			Phase = phase,
			Mode = mode,
			Reduced = reduced,
			Low = low,
			Shown = seconds(),
			Target = lastTarget,
			Paced = paced,
			Fill = fillShown,
			Stages = stages,
			Status = statusLabel.Text,
			Tip = tipLabel.Text,
			ArtAt = artAt,
			Failed = failed,
			Capped = capped,
			Revealed = revealed,
			Log = table.clone(stageLog),
		}
	end

	function self.Abort(_self: Screen, reason: string?)
		log("abort " .. tostring(reason))
		finishUp()
	end

	function self.Destroy(_self: Screen)
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		destroyed = true
		gui:Destroy()
	end

	-- show it: the backdrop draws at once (no pictures); the logo waits for its art (ArtWait at most)
	tipLabel.Text = tips[1]
	scaleStrokes()
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(scaleStrokes)
	gui.Parent = o.Parent or (function(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
	end)()
	-- (audit 2026-11-13, Round 5, shared#45) V1 takes the teleport screen's copy down too once it is up (V2 does; the
	-- copy stayed over V1 on a trip)
	if o.Arriving ~= nil and gui.Parent ~= nil then
		pcall(function()
			(o.Arriving :: Instance):Destroy()
		end)
	end
	scaleStrokes()
	stampAttribute("LoadingShownAt", 0)
	apply(poseNow(), 0)
	if not manual then
		task.spawn(function()
			local ok = pcall(function()
				ContentProvider:PreloadAsync({ gui })
			end)
			if not ok then
				log("art preload failed")
			end
			artReady = true
		end)
		connection = RunService.RenderStepped:Connect(function()
			now = clock()
			guarded()
		end)
	end
	return self
end

------------------------------------------------------------------------------------------------
-- The join's screen
------------------------------------------------------------------------------------------------

-- (2026-10-11) what the V2 look shares with this core: the stages, the beats, Studio's mode and the module's events
local CORE: { [string]: any } = { Progress = Progress, Stages = Stages, Times = Times, StudioMode = studioMode, Tips = LoadingScreen.Tips }
CORE.ReducedMotion = reducedMotion -- (2026-10-12) v2 follows the core's switch (HonorReducedMotion)
CORE.MatchStages = MatchStages -- (2026-10-20, matchmaking) the Match variant's stages
function CORE.Emit(screen: any, name: string, ...: any)
	if current ~= screen then
		return
	end
	if name == "Revealing" then
		revealEvent:Fire()
	elseif name == "Done" then
		doneEvent:Fire()
	elseif name == "Beat" then
		beatEvent:Fire(...)
	end
end
LoadingScreen._core = CORE -- specs

-- A screen in the current Style.
local function newScreen(options: Options?): Screen
	if LoadingScreen.Style() == "V2" then
		local module = script:FindFirstChild("V2") :: ModuleScript
		return (require(module) :: any).new(options, CORE)
	end
	local screen = LoadingScreen.new(options)
	-- (2026-10-20, matchmaking) v1 has no arrival look: its own screen covers, the arriving copy goes
	local arriving = if options ~= nil then options.Arriving else nil
	if arriving ~= nil then
		pcall(function()
			(arriving :: ScreenGui):Destroy()
		end)
	end
	return screen
end

-- Whether the join should show it (Studio: StudioMode "Off" turns it off).
function LoadingScreen.ShouldShow(): boolean
	return not (RunService:IsStudio() and studioMode() == "Off")
end

local function installDevBridge()
	if not RunService:IsStudio() or script:FindFirstChild("DevBridge") ~= nil then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(command: string, arg: any): any
		local args = if type(arg) == "table" then arg else {}
		if command == "State" then
			return LoadingScreen.Inspect()
		elseif command == "Replay" then
			-- a fresh screen whose stages are all done after Hold s (default 2.5)
			local old = current
			if old ~= nil and not old:IsDone() then
				old:Destroy()
			end
			local screen = newScreen({ Mode = args.Mode, Fake = tonumber(args.Hold) or 2.5, Watch = false, Dev = args.Dev, Rare = args.Rare })
			current = screen
			return true
		elseif command == "Freeze" then
			local screen = current
			if screen == nil or screen:IsDone() then
				screen = newScreen({ Manual = true, Mode = args.Mode, Dev = args.Dev })
				current = screen
			end
			;(screen :: Screen):Pose(tostring(args.Kind or "idle"), tonumber(args.T) or 0, tonumber(args.Fill))
			return LoadingScreen.Inspect()
		elseif command == "Stage" then
			if args.Fraction ~= nil then
				LoadingScreen.Report(tostring(args.Name), tonumber(args.Fraction) or 0)
			else
				LoadingScreen.Finish(tostring(args.Name))
			end
			return LoadingScreen.Inspect()
		elseif command == "Outro" then
			if current ~= nil then
				(current :: Screen):ForceOutro()
			end
			return true
		elseif command == "Tap" or command == "Shoot" then
			-- (v2) the easter eggs: poke the dev / shoot the crosshair
			local screen = current :: any
			if screen ~= nil and type(screen[command]) == "function" then
				screen[command](screen)
				return LoadingScreen.Inspect()
			end
			return false
		elseif command == "Destroy" then
			if current ~= nil then
				(current :: Screen):Destroy()
			end
			return true
		elseif command == "Teleport" then
			-- (2026-10-20, matchmaking) a teleport screen in PlayerGui (a preview: Destroy it from the result's Gui)
			local screen = LoadingScreen.NewTeleport({ Hint = args.Hint, Dev = args.Dev })
			if screen ~= nil and args.Phase == "Joining" then
				(screen :: any):SetSolid(true)
			end
			return screen
		elseif command == "Arrive" then
			-- (2026-10-20, matchmaking) an arrival screen whose stages are all done after Hold s (default 2.5)
			local old = current
			if old ~= nil and not old:IsDone() then
				old:Destroy()
			end
			current = nil
			local screen = LoadingScreen.StartArrival({
				Variant = if args.Variant == "Return" then "Return" else "Match",
				Hint = if type(args.Hint) == "table" then args.Hint else { Kind = args.Variant or "Match" },
				Fake = tonumber(args.Hold) or 2.5,
				Watch = false,
				Dev = args.Dev,
			})
			return screen ~= nil
		elseif command == "Roster" then
			LoadingScreen.SetRoster(args)
			return LoadingScreen.Inspect()
		end
		error("LoadingScreen.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
end

-- Starts the join's screen (once). Returns it, or nil when it is off or already running.
function LoadingScreen.Start(options: Options?): Screen?
	if current ~= nil then
		return nil
	end
	local screen = newScreen(options)
	current = screen
	installDevBridge()
	startedEvent:Fire()
	return screen
end

-- (2026-10-20, matchmaking) A new join's screen while this client is already in (the Studio trip's arrival on the
-- simulated match server, or back in the lobby): allowed once the last screen is gone. Same options as Start
-- (Variant "Match" / "Return", Hint, Arriving). Returns it, or nil while a screen is still up.
function LoadingScreen.StartArrival(options: Options?): Screen?
	if current ~= nil and not (current :: Screen):IsDone() then
		return nil
	end
	local screen = newScreen(options)
	current = screen
	installDevBridge()
	startedEvent:Fire()
	return screen
end

-- (2026-10-20, matchmaking) The teleport screen's look (Client.UI.TeleportScreen): a V2 screen in the Teleport variant,
-- never the join's screen (no Revealing / Done / Beat). nil when Style is V1 or the template has no teleport parts.
function LoadingScreen.NewTeleport(options: Options?): Screen?
	if LoadingScreen.Style() ~= "V2" then
		return nil
	end
	local template = script.Parent:FindFirstChild("LoadingGuiV2")
	if template == nil or template:GetAttribute("TeleportParts") == nil then
		return nil
	end
	local o: { [string]: any } = table.clone((options or {}) :: any)
	o.Variant = "Teleport"
	local module = script:FindFirstChild("V2") :: ModuleScript
	return (require(module) :: any).new(o, CORE)
end

-- (2026-10-20, matchmaking) The current screen's variant: "Match" / "Return" / nil (a join)
function LoadingScreen.Variant(): string?
	local screen = current :: any
	return if screen ~= nil and not screen:IsDone() then screen.Variant else nil
end

-- (2026-10-20, matchmaking) The match's seats for the Match variant's roster (LoadingController, every 0.2 s)
function LoadingScreen.SetRoster(roster: { [string]: any })
	local screen = current :: any
	if screen ~= nil and type(screen.SetRoster) == "function" then
		screen:SetRoster(roster)
	end
end

-- (2026-10-20, matchmaking) The Match variant's reveal leaves the world blurred (14) for the Equip frame; the match flow
-- ends that blur once the frame's own blur is up (it clears by itself after V2.T.MatchBlurHold otherwise)
function LoadingScreen.ReleaseRevealBlur()
	local Lighting = game:GetService("Lighting")
	local blur = Lighting:FindFirstChild("LoadingRevealBlur")
	if blur == nil or not blur:IsA("BlurEffect") or blur:GetAttribute("Releasing") == true then
		return
	end
	blur:SetAttribute("Releasing", true)
	-- eased out, not cut: the Equip frame's own blur holds the world under it
	local tween = game:GetService("TweenService"):Create(blur, TweenInfo.new(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Size = 0 })
	tween.Completed:Connect(function()
		blur:Destroy()
	end)
	tween:Play()
end

function LoadingScreen.Get(): Screen?
	return current
end

function LoadingScreen.Report(stage: string, fraction: number)
	if current ~= nil then
		(current :: Screen):Report(stage, fraction)
	end
end

function LoadingScreen.Finish(stage: string)
	if current ~= nil then
		(current :: Screen):Finish(stage)
	end
end

function LoadingScreen.SetTips(tips: { string })
	if current ~= nil then
		(current :: Screen):SetTips(tips)
	end
end

function LoadingScreen.Abort(reason: string?)
	if current ~= nil then
		(current :: Screen):Abort(reason)
	end
end

function LoadingScreen.IsActive(): boolean
	return current ~= nil and not (current :: Screen):IsDone()
end

function LoadingScreen.IsHolding(): boolean
	return current ~= nil and (current :: Screen):IsHolding()
end

function LoadingScreen.IsDone(): boolean
	return current == nil or (current :: Screen):IsDone()
end

function LoadingScreen.Inspect(): { [string]: any }?
	return if current ~= nil then (current :: Screen):Inspect() else nil
end

return LoadingScreen
