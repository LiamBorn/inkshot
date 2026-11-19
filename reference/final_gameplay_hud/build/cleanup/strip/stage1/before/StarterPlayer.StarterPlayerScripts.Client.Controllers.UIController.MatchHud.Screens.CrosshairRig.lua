--!strict
--[[
	CrosshairRig (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md) — the per-class crosshair and the
	ink gauge drawn inside GameplayHUDScreen.Screen.Crosshair. They replace the Reticle image and the vertical InkTank
	(GameplayScreen hides those; the template's Crosshair attribute CrosshairStyle = "Classic" keeps the old ones).

	  * Six crosshairs (CrosshairConfig.Styles), picked per weapon (styleFor): Rifle (cross + dot), SMG (four arcs),
	    Sniper (brackets that close as the charge fills, a ring of ticks, gold at full), Explosive (ring + notches, a dashed
	    splash ring while a rocket is loaded), Shotgun (pellet ring + ticks), Pistol (compact cross).
	  * Bloom from ReticleState.Spread above the gun's first-shot cone; kicks per shot; hit-marker ticks (white, gold for
	    a heavy hit, red for a splat); the enemy-hover red; arms at 50 % while reloading and a "ready" pop after.
	  * Squid form (the user's request, measured from their reference video): the whole rig, gauge included, snaps 20
	    degrees toward the way the player moves (right = clockwise, left = counter-clockwise) in 0.05 s, snaps across on
	    a direction change, and eases back upright when they pop out (tau 0.075 s). The centre never moves.
	  * The ink gauge: a drop icon over a pill bar at the reference's recharge-widget spot; the share (fill) and the
	    fade come from GameplayScreen's existing gauge logic (SetGauge / SetGaugeAlpha).

	Drawing: every part is a pair of Frames, a navy one behind a white one (no UIStroke on the strokes, so joints don't
	get dark seams), positioned in design px about the Crosshair box's centre; the tilt is applied to each part's
	position and Rotation (the root itself never rotates). Rings are two Frames with UIStrokes. The root's UIScale
	carries the box's size (AbsoluteSize / 200) x the HUD's entrance pose x the feedback kick x the ready pop.
	Transparencies are only written while no UiScreens fade owns the screen (Render's `still`).

	CrosshairRig.Sim is the pure state (specs step it directly).
	Owner: crosshair redesign session (2026-10-12).

	(2026-10-15, InkShot Settings: reference/settings_inkshot/build/crosshair/CHANGES.md) The player's crosshair settings
	(SettingsConfig Crosshair*) restyle every class and keep its shape: Dot -> every dot x (value / 3), Bar Thickness ->
	every line / ring width x (value / 3), Bar Length -> the cross styles' bars x (value / 8) (they grow outward: the gap
	stays), Red / Green / Blue -> the base colour (the hostile and splat reds still mix from it), Stroke -> the navy back
	layer (off = hidden) and its transparency. A 0 hides that part; the defaults draw today's crosshair exactly. A rig in a
	running client follows SettingsController by itself (GetValue + Changed); options.Settings gives it another source,
	or false for none (ApplySettings only: the Settings panel's CrosshairPreview). The hit ticks keep their sizes and
	colours (they follow the Stroke setting); the ink gauge keeps its own look.
	Switch: attribute UseSettings = false on this module (or on the Crosshair box) = today's fixed look.

	(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/crosshair/CHANGES.md) The reference video's look and
	feedback:
	  * D23: pure white parts with only a faint soft edge (CrosshairConfig.Look: a 0.7 px back layer at about 26 %, in
	    place of the navy outline), the sniper's "( )" at 3.8. The Stroke Transparency setting maps onto it
	    (edgeTransparency: its default draws the soft edge, 0 stays solid, 1 none).
	  * D22: on Hit the whole crosshair takes the hit's colour (white / #ffd23f / #ff3b3b, HitTint), holds and eases back;
	    a stronger colour is never cut short by a weaker hit. The ticks keep their white / gold / red; the gauge its ink.
	  * D24: while the gauge's fill rises, pooled ink bubbles in the gauge's colour rise off the bar's filled part and out
	    of the drop and pop in a tiny white ring (Bubbles). They turn with the rig; none while full, after a shot, with
	    reduced motion, or while a fade owns the screen (`still`).
	Switches: CrosshairConfig.Switches SoftEdge / Bubbles / HitTint, or an attribute of the same name = false on this
	module or on the Crosshair box.

	(2026-10-19, Trythis HUD: reference/gameplay_hud_trythis/build/arc/CHANGES.md; plan PLAN.md §5 I1-I7) The ink arc:
	when the Crosshair box has the attribute GaugeStyle = "Arc" (the Trythis template) the gauge is drawn as the Figma
	"Ink Arc" (CrosshairConfig.Arc), a curve right of the centre filled from its bottom end up, in place of the drop +
	pill. Same API and inputs (SetGauge / SetGaugeAlpha / Render): the same share, low flag, team ink and fade.
	  * Pictures (outline + track, a white stroke tinted for the fill / ghost / red flash, a shine, a light line, a dot),
	    cropped along the arc by vertical UIGradients (the arc is monotonic in y); a dot's upper half keeps each crop's end
	    round. Placed with Scale (sub-pixel), turned with the rig (the squid tilt, I7).
	  * I1 a pale ghost of what was just spent; I2 a pulsing meniscus + the rig's ink bubbles off the arc's outer side
	    while the share rises; I3 a shine up the arc and a x1.1 pop when it fills; I4 the fill pulses toward red when low;
	    I5 Refused(now): the arc shakes and its empty part flashes red twice.
	Without the attribute nothing changes (no arc parts are made). GaugeStyle = "Pill" on this module forces the pill.

	(2026-10-27, polish: reference/final_gameplay_hud/build/polish/crosshair/CHANGES.md; PLAN.md §16 H1-H11, D38-D42)
	NewCrossHair: when the Crosshair box has CrosshairStyle = "New" (and this module's attribute NewStyle is not false:
	a live kill switch), EVERY gun draws the Figma NewCrossHair (CrosshairConfig.New) in place of its class's shape
	(D38): a ring, a dot and four spread lines, pictures tinted with the rig's colour, placed with Scale of the box.
	  * The drawing is the rifle's rest. Spread factor k = the class's rest + bloom + kick + the squid pop, x0.5 aimed,
	    never under New.MinSpread; line centres (+-177 k, +-56 k). A gun switch shrinks the lines where they are and
	    grows them back while k eases to the new class's rest (no crossfade, no pull to the centre).
	  * H1 land (the first frame, Reset, the HUD's reticle entrance at match start / a respawn): the ring draws itself
	    clockwise from 12 o'clock (two clipped halves), the dot pops, the lines fly in from x1.6, 0.04 s apart.
	  * Shot: dot x1.25, ring x1.03. Hit: the lines pinch 14 %, the ring flashes full; headshot: dot x1.7. Splat: the
	    lines close into a diamond at +-52 framing the ring and the ink arc and spring back, the ring pops x1.3, a ring
	    of the team's ink bursts from r 68 and 8 droplets fly off the lines (fading before they could reach the arc).
	    Hostile: the ring at 75 %. Colours: the rig's (hostile red, the hit tints). No hit ticks.
	  * Squid: dims to 30 % (the ink arc keeps full strength); the tilt turns everything, the arc included. Sniper: the
	    lines close toward the diamond with the charge and ticks fill the ring clockwise (gold at full). Rocket: the
	    ring at 45 % until loaded, ticks refill it over ArmTime, then a pop.
	  * The ink arc sits at its drawn spot (Arc.Path + New.ArcOffset: arcPlace). The root's scale is the box's px / 200
	    (H1-H5 replace the HUD's entrance scale and per-shot kick; the reload's ready pop moves to the ring).
	  * Settings: the colour; Dot x the dot, Length x the lines, Width (and Stroke) the charge ticks; the pictures'
	    strokes, glow and dark edge are baked (Width / Stroke / Stroke Transparency don't reach them).
	Without the attribute (or with NewStyle = false) nothing changes and no NewCrossHair part is made.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local STYLES: any = CrosshairConfig.Styles
local MOTION: any = CrosshairConfig.Motion
local GAUGE: any = CrosshairConfig.Gauge
local LOOK: any = CrosshairConfig.Look
local TINT: any = CrosshairConfig.HitTint -- (2026-10-16, GameplayHUDNew D22)
local BUBBLES: any = CrosshairConfig.Bubbles -- (2026-10-16, D24)
local ARC: any = CrosshairConfig.Arc -- (2026-10-19, Trythis HUD) the ink arc
local NEW: any = CrosshairConfig.New -- (2026-10-27, polish) the Figma NewCrossHair
local TINT_KEY: { [string]: string } = { hit = "Hit", head = "Head", kill = "Kill" }
local DESIGN = 200 -- the Crosshair box in design px
local NEVER = -math.huge
local STYLE_ORDER = { "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }

export type StepInput = {
	WeaponId: string?,
	Style: string?, -- (2026-10-15) forces a class (the Settings panel's CrosshairPreview); nil = the weapon's
	Spread: number?, -- ReticleState.Spread (degrees); the rig subtracts the gun's first-shot cone
	Charge: number?, -- 0..1
	Zoom: number?, -- 0..1
	Hostile: boolean?,
	Squid: boolean?,
	Swim: number?, -- 0..1
	Lateral: number?, -- -1..1, camera-relative sideways movement, right +
	YawRate: number?, -- degrees/s of camera turn, right + (2026-10-12: no longer picks the squid tilt's side)
	Reloading: boolean?,
	Ammo: number?,
	Reduced: boolean?,
}

------------------------------------------------------------------------------------------------
-- Maths
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number, b: number): number
	return if x < a then a elseif x > b then b else x
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function easeOut(t: number): number
	return 1 - (1 - clamp(t, 0, 1)) ^ 3
end
local function backOut(t: number): number
	t = clamp(t, 0, 1)
	local c = 1.9
	return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2
end
local function approach(value: number, target: number, rate: number, dt: number): number
	return target + (value - target) * math.exp(-rate * dt)
end
local function hash(n: number): number
	local s = math.sin(n * 127.1 + 311.7) * 43758.5453
	return s - math.floor(s)
end
local function sign(x: number): number
	return if x < 0 then -1 else 1
end
-- (2026-10-19, Trythis HUD) a quick swell and settle over `duration`: 1 -> peak in the first 30 % (quart out) -> 1
-- (cubic out); 1 outside it (the plan preview's bump)
local function bump(t: number, duration: number, peak: number): number
	if t <= 0 or t >= duration then
		return 1
	end
	local u = t / duration
	if u < 0.3 then
		return lerp(1, peak, 1 - (1 - u / 0.3) ^ 4)
	end
	return lerp(peak, 1, easeOut((u - 0.3) / 0.7))
end
-- (2026-10-27, polish: NewCrossHair) the plan preview's curves: quart out; back out with overshoot `s`; a pop from
-- `from` up to `peak` (the first 55 %, quart out) and back to 1 (cubic out), `from` before it starts
local function outQuart(t: number): number
	return 1 - (1 - clamp(t, 0, 1)) ^ 4
end
local function outBack(t: number, s: number): number
	local u = clamp(t, 0, 1) - 1
	return 1 + (s + 1) * u * u * u + s * u * u
end
local function popIn(t: number, duration: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / duration
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(from, peak, outQuart(u / 0.55))
	end
	return lerp(peak, 1, easeOut((u - 0.55) / 0.45))
end

------------------------------------------------------------------------------------------------
-- (2026-10-19, Trythis HUD) The ink arc's geometry: a polyline from its bottom end up to its top end (the fill's
-- direction) in design px from the crosshair's centre, with cumulative lengths
------------------------------------------------------------------------------------------------

local ARC_PTS: { Vector2 } = {}
local ARC_CUM: { number } = {}
local ARC_LEN = 0
do
	local centre: Vector2 = ARC.Centre
	local steps: number = ARC.Steps
	local function cubic(p: { Vector2 }, t: number): Vector2
		local u = 1 - t
		return p[1] * (u * u * u) + p[2] * (3 * u * u * t) + p[3] * (3 * u * t * t) + p[4] * (t * t * t)
	end
	local path: { { Vector2 } } = ARC.Path
	for index = #path, 1, -1 do
		local seg = path[index]
		local up = { seg[4] - centre, seg[3] - centre, seg[2] - centre, seg[1] - centre }
		for i = (if #ARC_PTS == 0 then 0 else 1), steps do
			table.insert(ARC_PTS, cubic(up, i / steps))
		end
	end
	ARC_CUM[1] = 0
	for i = 2, #ARC_PTS do
		ARC_CUM[i] = ARC_CUM[i - 1] + (ARC_PTS[i] - ARC_PTS[i - 1]).Magnitude
	end
	ARC_LEN = ARC_CUM[#ARC_CUM]
end

-- The arc's point at `share` of its length from the bottom end (0..1), and its outward normal there (away from the
-- crosshair: the arc's outer side).
local function arcAt(share: number): (Vector2, Vector2)
	local s = clamp(share, 0, 1) * ARC_LEN
	local lo, hi = 1, #ARC_CUM
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if ARC_CUM[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = ARC_PTS[lo], ARC_PTS[hi]
	local span = ARC_CUM[hi] - ARC_CUM[lo]
	local point = a:Lerp(b, if span > 0 then (s - ARC_CUM[lo]) / span else 0)
	local along = b - a -- up the arc
	local normal = Vector2.new(-along.Y, along.X)
	return point, if normal.Magnitude > 0 then normal.Unit else Vector2.new(1, 0)
end

------------------------------------------------------------------------------------------------
-- Sim: the pure state
------------------------------------------------------------------------------------------------

local Sim = {}

export type SimState = {
	Now: number,
	Style: string,
	WeaponId: string?,
	PrevStyle: string?,
	PrevGap: number,
	PrevLoaded: boolean,
	SwitchAt: number,
	Gap: number, -- bloom, px
	Kick: number, -- px (cross / arcs / brackets) or a ratio of the radius (rings)
	Shots: number,
	ShotAt: number,
	Squid: boolean,
	SquidAt: number, -- the last dive or side switch (the snap's start)
	SurfaceAt: number,
	Tilt: number, -- degrees, + = clockwise (right)
	TiltFrom: number,
	Side: number, -- 1 right, -1 left
	Pop: number, -- px: the squid pop / hold
	Charge: number,
	FullAt: number,
	Zoom: number,
	Hostile: number, -- 0..1
	HitAt: number,
	HitKind: string,
	TintKind: string?, -- (2026-10-16, D22) the hit colour the whole crosshair wears ("hit" / "head" / "kill")
	TintAt: number,
	Reloading: boolean,
	ReadyAt: number,
	Loaded: boolean,
	ArmedAt: number,
	Reduced: boolean,
}

function Sim.new(style: string?): SimState
	return {
		Now = 0,
		Style = style or CrosshairConfig.Default,
		WeaponId = nil,
		PrevStyle = nil,
		PrevGap = 0,
		PrevLoaded = true,
		SwitchAt = NEVER,
		Gap = 0,
		Kick = 0,
		Shots = 0,
		ShotAt = NEVER,
		Squid = false,
		SquidAt = NEVER,
		SurfaceAt = NEVER,
		Tilt = 0,
		TiltFrom = 0,
		Side = 1,
		Pop = 0,
		Charge = 0,
		FullAt = NEVER,
		Zoom = 0,
		Hostile = 0,
		HitAt = NEVER,
		HitKind = "hit",
		TintKind = nil,
		TintAt = NEVER,
		Reloading = false,
		ReadyAt = NEVER,
		Loaded = true,
		ArmedAt = NEVER,
		Reduced = false,
	}
end

-- The style a weapon draws: CrosshairConfig.Weapons, then its WeaponConfig Reticle kind (ByReticle), then Default.
local function styleFor(weaponId: string?): string
	if weaponId ~= nil and weaponId ~= "" then
		local mapped = (CrosshairConfig.Weapons :: any)[weaponId]
		if mapped ~= nil and STYLES[mapped] ~= nil then
			return mapped
		end
		local def = (WeaponConfig.Weapons :: any)[weaponId]
		if type(def) == "table" and type(def.Reticle) == "string" then
			local byKind = (CrosshairConfig.ByReticle :: any)[def.Reticle]
			if byKind ~= nil and STYLES[byKind] ~= nil then
				return byKind
			end
		end
	end
	return CrosshairConfig.Default
end

-- The gun's first-shot cone in degrees (WeaponConfig Spread.Ground x FirstShotScale): no bloom at rest.
local function minSpread(weaponId: string?): number
	local def = if weaponId ~= nil then (WeaponConfig.Weapons :: any)[weaponId] else nil
	local spread = if type(def) == "table" then def.Spread else nil
	if type(spread) ~= "table" or type(spread.Ground) ~= "number" then
		return 0
	end
	return spread.Ground * (if type(spread.FirstShotScale) == "number" then spread.FirstShotScale else 1)
end

-- Advances the state to `now` (dt seconds since the last step).
function Sim.step(s: SimState, now: number, dt: number, input: StepInput)
	s.Now = now
	-- the weapon and its style: a new gun swings in (the old style collapses when the style changes)
	local weaponId = input.WeaponId
	local forced = input.Style -- (2026-10-15) the Settings panel's preview picks the class itself
	local style = if forced ~= nil and STYLES[forced] ~= nil then forced else styleFor(weaponId)
	if weaponId ~= s.WeaponId then
		if s.WeaponId ~= nil then
			s.SwitchAt = now
			s.PrevStyle = if style ~= s.Style then s.Style else nil
			s.PrevGap = s.Gap
			s.PrevLoaded = s.Loaded
			s.Kick = 0
			s.Charge = 0
		end
		s.WeaponId = weaponId
		s.Style = style
	elseif style ~= s.Style then
		s.Style = style
	end
	local st = STYLES[s.Style]
	-- bloom: the live spread above the first-shot cone
	local over = math.max(0, (input.Spread or 0) - minSpread(weaponId))
	local target = math.min(st.Max or 0, over * (st.PerDeg or 0))
	s.Gap = approach(s.Gap, target, if target > s.Gap then MOTION.BloomOpen else MOTION.BloomClose, dt)
	s.Kick = approach(s.Kick, 0, if st.Kind == "Brackets" then MOTION.SniperKickClose else MOTION.KickClose, dt)
	-- squid tilt: toward the way the player moves sideways, else the last side. (2026-10-12, user: "Crosshair shifting
	-- right and left when in squid mode") The camera's turn no longer picks the side: steering with the mouse while
	-- swimming straight flipped the tilt across (+-20 degrees) on every change of turn direction.
	local reduced = input.Reduced == true
	s.Reduced = reduced
	local squid = input.Squid == true
	local lateral = input.Lateral or 0
	local side = s.Side
	if math.abs(lateral) > MOTION.SideDead then
		side = sign(lateral)
	end
	if squid and not s.Squid then
		s.Side = side
		s.SquidAt = now
		s.TiltFrom = s.Tilt
		s.Pop = math.max(s.Pop, MOTION.SquidPop)
	elseif squid and side ~= s.Side then
		s.Side = side
		s.SquidAt = now
		s.TiltFrom = s.Tilt
		s.Pop = math.min(MOTION.SquidPop, s.Pop + MOTION.SidePop) -- the arms open a little more on a side switch
	elseif not squid then
		s.Side = side
	end
	if not squid and s.Squid then
		s.SurfaceAt = now
	end
	s.Squid = squid
	local tiltTo = (if reduced then CrosshairConfig.Reduced.Tilt else MOTION.Tilt) * s.Side
	if squid then
		local p = (now - s.SquidAt) / MOTION.TiltIn
		s.Tilt = if p < 1 then lerp(s.TiltFrom, tiltTo, easeOut(p)) else tiltTo
		s.Pop = approach(s.Pop, MOTION.SquidHold * clamp(input.Swim or 1, 0, 1), MOTION.SquidSettle, dt)
	else
		s.Tilt *= math.exp(-dt / MOTION.TiltOutTau)
		if math.abs(s.Tilt) < 1e-3 then
			s.Tilt = 0
		end
		s.Pop = approach(s.Pop, 0, MOTION.BloomClose, dt)
	end
	if reduced then
		s.Tilt = 0
	end
	-- sniper charge (gold flash when it fills), zoom, enemy-hover red
	local was = s.Charge
	s.Charge = clamp(input.Charge or 0, 0, 1)
	if s.Charge >= 0.999 and was < 0.999 then
		s.FullAt = now
	end
	s.Zoom = clamp(input.Zoom or 0, 0, 1)
	s.Hostile = approach(s.Hostile, if input.Hostile then 1 else 0, MOTION.HostileRate, dt)
	-- reloads: a "ready" pop when one ends; the rocket re-arms
	local reloading = input.Reloading == true
	if s.Reloading and not reloading then
		s.ReadyAt = now
	end
	s.Reloading = reloading
	local loaded = not reloading and (input.Ammo == nil or input.Ammo > 0)
	if loaded and not s.Loaded then
		s.ArmedAt = now
	end
	s.Loaded = loaded
end

-- The local player fired: the class's kick (the sniper's brackets jump out; the rings punch).
function Sim.shot(s: SimState, now: number)
	local st = STYLES[s.Style]
	s.Shots += 1
	s.ShotAt = now
	if st.Kind == "Brackets" then
		s.Kick = st.Kick
	else
		s.Kick += st.Kick
	end
end

function Sim.hit(s: SimState, now: number, kind: string)
	s.HitAt = now
	s.HitKind = if kind == "kill" or kind == "head" then kind else "hit"
	-- (2026-10-16, D22) the whole crosshair's colour: a new hit takes over unless a stronger colour is still holding
	local new = TINT[TINT_KEY[s.HitKind]]
	local current = if s.TintKind ~= nil then TINT[TINT_KEY[s.TintKind :: string]] else nil
	if current == nil or now - s.TintAt > current.Hold or new.Priority >= current.Priority then
		s.TintKind = s.HitKind
		s.TintAt = now
	end
end

-- (2026-10-16, D22) The hit colour the whole crosshair wears at `now` and how much of it (1 while it holds, then down to
-- 0 over its Fade); nil, 0 when none.
function Sim.tint(s: SimState, now: number): (Color3?, number)
	local kind = s.TintKind
	if kind == nil then
		return nil, 0
	end
	local tint = TINT[TINT_KEY[kind]]
	local since = now - s.TintAt
	if since < 0 or since >= tint.Hold + tint.Fade then
		return tint.Color, 0
	end
	if since < tint.Hold then
		return tint.Color, 1
	end
	return tint.Color, 1 - clamp((since - tint.Hold) / tint.Fade, 0, 1)
end

-- px the parts sit beyond the style's rest (bloom + kick + squid pop).
function Sim.arms(s: SimState): number
	local st = STYLES[s.Style]
	local kick = if st.Kind == "Ring" or st.Kind == "Blast" then s.Kick * (st.Radius or 0) else s.Kick
	return s.Gap + s.Pop + kick
end

------------------------------------------------------------------------------------------------
-- (2026-10-15, InkShot Settings) The player's crosshair settings -> the look every class draws with
------------------------------------------------------------------------------------------------

-- The Settings fields the rig reads (SettingsConfig.Fields; FALLBACK keeps today's look if a field is missing there).
local SETTING_KEYS = { "CrosshairDot", "CrosshairWidth", "CrosshairLength", "CrosshairR", "CrosshairG", "CrosshairB", "CrosshairOutline", "CrosshairOutlineT" }
local FALLBACK: { [string]: any } = {
	CrosshairDot = { Default = 3, Min = 0, Max = 10 },
	CrosshairWidth = { Default = 3, Min = 0, Max = 10 },
	CrosshairLength = { Default = 8, Min = 0, Max = 30 },
	CrosshairR = { Default = 255, Min = 0, Max = 255 },
	CrosshairG = { Default = 255, Min = 0, Max = 255 },
	CrosshairB = { Default = 255, Min = 0, Max = 255 },
	CrosshairOutline = { Default = true },
	CrosshairOutlineT = { Default = LOOK.OutlineTransparency, Min = 0, Max = 1 },
}
local IS_SETTING: { [string]: boolean } = {}
for _, key in SETTING_KEYS do
	IS_SETTING[key] = true
end

-- Dot / Width / Length: x each class's own numbers (1 = today); Color: replaces LOOK.White; Outline / OutlineT: the navy
-- back layer shown and its transparency at full alpha; Custom: some value differs from its default.
export type Look = { Dot: number, Width: number, Length: number, Color: Color3, Outline: boolean, OutlineT: number, Custom: boolean }

local function fieldSpec(key: string): any
	local fields: any = SettingsConfig.Fields
	local spec = if type(fields) == "table" then fields[key] else nil
	return if type(spec) == "table" and spec.Default ~= nil then spec else FALLBACK[key]
end

-- A number setting clamped into its range (its default when missing or not a number), and that default.
local function numberSetting(values: { [string]: any }?, key: string): (number, number)
	local spec = fieldSpec(key)
	local default: number = if type(spec.Default) == "number" then spec.Default else FALLBACK[key].Default
	local value = if values ~= nil then values[key] else nil
	if type(value) ~= "number" or value ~= value then
		value = default
	end
	return clamp(value, spec.Min or -math.huge, spec.Max or math.huge), default
end

local function factor(value: number, default: number): number
	return if value == default then 1 elseif default > 0 then value / default else 1
end

-- A class's size x a setting's factor. Frame offsets are whole px (UDim offsets truncate: 2.7 draws as 2), so a changed
-- size keeps at least 1 design px unless its setting is 0 (hidden); at the default (factor 1) it is today's number.
local function sized(base: number, f: number): number
	return if f == 1 then base elseif f <= 0 then 0 else math.max(1, base * f)
end

-- The look for these Crosshair* values (nil or a missing key = its default; the defaults = today's crosshair).
local function lookFrom(values: { [string]: any }?): Look
	local dot, dotDefault = numberSetting(values, "CrosshairDot")
	local width, widthDefault = numberSetting(values, "CrosshairWidth")
	local length, lengthDefault = numberSetting(values, "CrosshairLength")
	local r, rDefault = numberSetting(values, "CrosshairR")
	local g, gDefault = numberSetting(values, "CrosshairG")
	local b, bDefault = numberSetting(values, "CrosshairB")
	local outlineT, outlineTDefault = numberSetting(values, "CrosshairOutlineT")
	local outlineDefault = fieldSpec("CrosshairOutline").Default ~= false
	local given = if values ~= nil then values.CrosshairOutline else nil
	local outline = if type(given) == "boolean" then given else outlineDefault
	r, g, b = math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5)
	local white = r == 255 and g == 255 and b == 255
	return {
		Dot = factor(dot, dotDefault),
		Width = factor(width, widthDefault),
		Length = factor(length, lengthDefault),
		Color = if white then LOOK.White else Color3.fromRGB(r, g, b),
		Outline = outline,
		OutlineT = outlineT,
		Custom = dot ~= dotDefault
			or width ~= widthDefault
			or length ~= lengthDefault
			or r ~= rDefault
			or g ~= gDefault
			or b ~= bDefault
			or outline ~= outlineDefault
			or outlineT ~= outlineTDefault,
	}
end

local DEFAULT_LOOK = lookFrom(nil)

-- The switch: UseSettings = false on this module or on the Crosshair box = today's fixed look (the settings are ignored).
local function settingsOn(crosshair: Instance?): boolean
	if script:GetAttribute("UseSettings") == false then
		return false
	end
	return crosshair == nil or crosshair:GetAttribute("UseSettings") ~= false
end

-- (2026-10-16, GameplayHUDNew) A rollback switch (SoftEdge / Bubbles / HitTint): CrosshairConfig.Switches, turned off
-- live by an attribute of the same name = false on this module or on the Crosshair box.
local function switchOn(crosshair: Instance?, name: string): boolean
	if script:GetAttribute(name) == false then
		return false
	end
	if crosshair ~= nil and crosshair:GetAttribute(name) == false then
		return false
	end
	return (CrosshairConfig.Switches :: any)[name] ~= false
end

-- (2026-10-19, Trythis HUD) The gauge's look: "Arc" when the Crosshair box has GaugeStyle = "Arc" (the Trythis
-- template), else "Pill" (today's drop + bar). GaugeStyle = "Pill" on this module forces the pill (a live kill switch).
local function gaugeStyle(crosshair: Instance?): string
	if script:GetAttribute("GaugeStyle") == "Pill" then
		return "Pill"
	end
	return if crosshair ~= nil and crosshair:GetAttribute("GaugeStyle") == "Arc" then "Arc" else "Pill"
end

-- (2026-10-27, polish) NewCrossHair: on when the Crosshair box has CrosshairStyle = "New" (the FinalV2 template) and
-- this module's attribute NewStyle isn't false (a live kill switch).
local function newStyleOn(crosshair: Instance?): boolean
	if script:GetAttribute("NewStyle") == false then
		return false
	end
	return crosshair ~= nil and crosshair:GetAttribute("CrosshairStyle") == "New"
end

-- (2026-10-16, D23) The back layer's transparency for a Stroke Transparency value. With the soft edge the setting's
-- default (LOOK.OutlineTransparency) draws as LOOK.Soft.Transparency, 0 stays solid and 1 none (linear between);
-- without it the value as it is.
local function edgeTransparency(value: number, soft: boolean): number
	local default: number = LOOK.OutlineTransparency
	if not soft or default <= 0 or default >= 1 then
		return value
	end
	local to: number = LOOK.Soft.Transparency
	if value <= default then
		return value / default * to
	end
	return to + (value - default) / (1 - default) * (1 - to)
end

-- The client's SettingsController in a running game (nil in Edit mode, on the server, or when it can't be loaded).
local function liveSettings(): any
	if not RunService:IsRunning() or not RunService:IsClient() then
		return nil
	end
	local controllers = script:FindFirstAncestor("Controllers")
	local module = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, controller = pcall(function(): any
		return require(module :: any)
	end)
	return if ok and type(controller) == "table" and type(controller.GetValue) == "function" then controller else nil
end

-- The Crosshair* values of a settings source (its GetValue per key; a key it doesn't know keeps its default).
local function readSettings(source: any): { [string]: any }
	local values = {}
	for _, key in SETTING_KEYS do
		local ok, value = pcall(source.GetValue, source, key)
		if ok then
			values[key] = value
		end
	end
	return values
end

------------------------------------------------------------------------------------------------
-- Drawing primitives
------------------------------------------------------------------------------------------------

type Part = {
	Frame: GuiObject,
	Used: number,
	X: number,
	Y: number,
	W: number,
	H: number,
	R: number,
	T: number,
	C: Color3?,
}

type Seg = { Back: Part, Front: Part }

local function newFrame(parent: Instance, name: string, z: number, color: Color3, round: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Archivable = false
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	f.ZIndex = z
	f.Visible = false
	f.Active = false
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
	end
	f.Parent = parent
	return f
end

local function newPart(frame: GuiObject): Part
	return { Frame = frame, Used = -1, X = math.huge, Y = math.huge, W = -1, H = -1, R = math.huge, T = -1, C = nil }
end

-- Writes a part: centre (x, y) in design px from the rig's centre, size, rotation, transparency, colour.
local function put(part: Part, frameId: number, x: number, y: number, w: number, h: number, r: number, transparency: number, color: Color3?, still: boolean)
	part.Used = frameId
	local f = part.Frame
	if not f.Visible then
		f.Visible = true
	end
	if math.abs(part.X - x) > 0.01 or math.abs(part.Y - y) > 0.01 then
		part.X, part.Y = x, y
		f.Position = UDim2.new(0.5, x, 0.5, y)
	end
	if math.abs(part.W - w) > 0.01 or math.abs(part.H - h) > 0.01 then
		part.W, part.H = w, h
		f.Size = UDim2.fromOffset(w, h)
	end
	if math.abs(part.R - r) > 0.05 then
		part.R = r
		f.Rotation = r
	end
	if color ~= nil and part.C ~= color then
		part.C = color
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageColor3 = color
		else
			f.BackgroundColor3 = color
		end
	end
	if not still and math.abs(part.T - transparency) > 0.004 then
		part.T = transparency
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageTransparency = transparency
		else
			f.BackgroundTransparency = transparency
		end
	end
end

-- (2026-10-19, Trythis HUD) `put` for an arc picture, placed and sized with Scale of the rig's DESIGN box: sub-pixel
-- (UDim offsets are whole px), so a round end sits exactly on its crop line. Image parts only.
local function putFine(part: Part, frameId: number, x: number, y: number, w: number, h: number, r: number, transparency: number, color: Color3?, still: boolean)
	part.Used = frameId
	local f = part.Frame :: ImageLabel
	if not f.Visible then
		f.Visible = true
	end
	if math.abs(part.X - x) > 0.002 or math.abs(part.Y - y) > 0.002 then
		part.X, part.Y = x, y
		f.Position = UDim2.fromScale(0.5 + x / DESIGN, 0.5 + y / DESIGN)
	end
	if math.abs(part.W - w) > 0.002 or math.abs(part.H - h) > 0.002 then
		part.W, part.H = w, h
		f.Size = UDim2.fromScale(w / DESIGN, h / DESIGN)
	end
	if math.abs(part.R - r) > 0.01 then
		part.R = r
		f.Rotation = r
	end
	if color ~= nil and part.C ~= color then
		part.C = color
		f.ImageColor3 = color
	end
	if not still and math.abs(part.T - transparency) > 0.004 then
		part.T = transparency
		f.ImageTransparency = transparency
	end
end

-- (2026-10-19) A crop of an arc picture: a UIGradient along the picture's height (time 0 = its top). Top / Bottom: the
-- shown span's ends as last written (-1 none, -2 never written).
type Crop = { Gradient: UIGradient, Top: number, Bottom: number }

-- A transparency sequence through `points` ({ time, value } in increasing time, may run past 0..1): flat before the
-- first and after the last, linear between, cut to 0..1.
local function cropSequence(points: { { number } }): NumberSequence
	if #points == 0 then
		return NumberSequence.new(0)
	end
	local function valueAt(t: number): number
		local first = points[1]
		if t <= first[1] then
			return first[2]
		end
		for i = 2, #points do
			local q = points[i]
			if t <= q[1] then
				local p = points[i - 1]
				local span = q[1] - p[1]
				return if span > 1e-9 then p[2] + (q[2] - p[2]) * (t - p[1]) / span else q[2]
			end
		end
		return points[#points][2]
	end
	local keys = { NumberSequenceKeypoint.new(0, valueAt(0)) }
	local last = 0
	for _, point in points do
		local t = point[1]
		if t > last + 1e-4 and t < 1 - 1e-4 then
			table.insert(keys, NumberSequenceKeypoint.new(t, valueAt(t)))
			last = t
		end
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, valueAt(1)))
	return NumberSequence.new(keys)
end

-- Shows the picture from `top` down to `bottom` (fractions of its height; nil = no crop at that end). Each crop end is
-- solid at its line and fades out over `edgeTop` above / `edgeBottom` below it.
local function crop(c: Crop, top: number?, bottom: number?, edgeTop: number, edgeBottom: number)
	local t = if top ~= nil then top else -1
	local b = if bottom ~= nil then bottom else -1
	if math.abs(c.Top - t) < 1e-4 and math.abs(c.Bottom - b) < 1e-4 then
		return
	end
	c.Top, c.Bottom = t, b
	local points = {}
	if top ~= nil then
		table.insert(points, { top - edgeTop, 1 })
		table.insert(points, { top, 0 })
	end
	if bottom ~= nil then
		table.insert(points, { bottom, 0 })
		table.insert(points, { bottom + edgeBottom, 1 })
	end
	c.Gradient.Transparency = cropSequence(points)
end

------------------------------------------------------------------------------------------------
-- The rig
------------------------------------------------------------------------------------------------

local CrosshairRig = {}
CrosshairRig.__index = CrosshairRig
CrosshairRig.Sim = Sim
CrosshairRig.styleFor = styleFor
CrosshairRig.minSpread = minSpread
CrosshairRig.lookFrom = lookFrom -- (2026-10-15, InkShot Settings)
CrosshairRig.SettingKeys = SETTING_KEYS
CrosshairRig.DefaultLook = DEFAULT_LOOK
CrosshairRig.liveSettings = liveSettings -- (the Settings panel's CrosshairPreview reads the same source)
CrosshairRig.readSettings = readSettings
CrosshairRig.edgeTransparency = edgeTransparency -- (2026-10-16, GameplayHUDNew D23)
CrosshairRig.switchOn = switchOn
CrosshairRig.gaugeStyle = gaugeStyle -- (2026-10-19, Trythis HUD)
CrosshairRig.arcAt = arcAt
CrosshairRig.ArcLength = ARC_LEN
CrosshairRig.newStyleOn = newStyleOn -- (2026-10-27, polish) NewCrossHair

-- (2026-10-16, D24) A pooled recharge bubble: its body (ink, a white rim; the pop's ring) and its highlight.
type Bubble = {
	Body: Part,
	Shine: Part,
	Rim: UIStroke,
	RimT: number,
	RimW: number,
	Alive: boolean,
	Born: number,
	Life: number,
	X: number, -- design px from the rig's centre, upright
	Y: number,
	Drift: number,
	Rise: number,
	Radius: number,
	Phase: number,
	-- (2026-10-19, Trythis HUD) the way it rises (a unit vector: up off the pill, the outer side off the arc) and the px
	-- it drifts up over its life (the arc's)
	NX: number,
	NY: number,
	Up: number,
}

-- (2026-10-19, Trythis HUD) The ink arc's parts (made only for a GaugeStyle = "Arc" box): pictures, the crops along the
-- arc, and the dots that keep the crops' ends round.
type ArcParts = {
	Track: Part,
	Red: Part,
	RedCrop: Crop,
	Ghost: Part,
	GhostCrop: Crop,
	GhostEnd: Part,
	GhostEndCrop: Crop,
	Fill: Part,
	FillCrop: Crop,
	FillEnd: Part,
	FillEndCrop: Crop,
	Highlight: Part,
	HighlightCrop: Crop,
	HighlightEnd: Part,
	HighlightEndCrop: Crop,
	Shine: Part,
	ShineCrop: Crop,
	Meniscus: Part,
}

-- (2026-10-27, polish) NewCrossHair's parts (made for a CrosshairStyle = "New" box) and its clock-stepped state.
-- A native ring: a round Frame whose UIStroke draws outside its edge (the stroke's last written look).
type NewStroke = { Part: Part, Stroke: UIStroke, T: number, W: number, C: Color3? }
-- One half of the land's clockwise draw: a clipping frame holding the ring picture, cut by a hard UIGradient step.
type NewHalf = { Clip: Part, Art: ImageLabel, Sweep: UIGradient, T: number, C: Color3?, Turn: number }
type NewBurst = { Ring: NewStroke, Alive: boolean, Born: number, Color: Color3 }
type NewDrop = {
	Body: Part,
	Stroke: UIStroke,
	StrokeT: number,
	Alive: boolean,
	Born: number,
	SX: number, -- its line's diamond spot (signs)
	SY: number,
	Angle: number, -- radians, upright
	Distance: number,
	Size: number,
	Delay: number,
	Hold: number,
	Color: Color3,
}
type NewParts = {
	Ring: Part, -- the ring picture (white at 48 %)
	Halves: { NewHalf }, -- the land's draw: right (12 -> 6 o'clock), left (6 -> 12)
	Boost: NewStroke, -- over the picture: the opacity above its 48 % (hostile 75 %, the hit flashes)
	Dot: Part,
	Lines: { Part }, -- TL, TR, BR, BL (the order they land in)
	Ticks: { Seg }, -- the sniper's charge and the rocket's re-arm around the ring
	Bursts: { NewBurst },
	Drops: { NewDrop },
	Rng: Random,
	Clock: number?, -- the last New frame's time (nil: the eases snap)
	Rest: number, -- the eased class rest
	Aim: number, -- the eased zoom
	Dim: number, -- the eased squid dim, 0..1
	LandAt: number, -- H1's start
	Pending: boolean, -- land on the next drawn frame
	Entering: boolean, -- the HUD's reticle pose was small last frame
	HitAt: number, -- the last hit of any kind (the pinch, the ring's flash)
	HeadAt: number,
	KillAt: number,
	BurstAt: number, -- the splat the last burst was made for
	-- the last frame (Inspect)
	K: number,
	Diamond: number,
	RingScale: number,
	RingOpacity: number,
	DotScale: number,
	Alpha: number,
	Landing: number, -- 0..1 through H1
	TicksShown: number,
	LineX: { number },
	LineY: { number },
	LineK: { number },
	LineLength: { number },
	LineAlpha: { number },
}

type RigData = {
	_crosshair: GuiObject,
	_root: Frame,
	_scale: UIScale,
	_s: SimState,
	_frameId: number,
	_all: { Part },
	_segs: { [string]: { Seg } }, -- per style, plus "Ticks"
	_rings: { [string]: { Back: Frame, Front: Frame, BackStroke: UIStroke, FrontStroke: UIStroke, Part: Part, BackPart: Part } },
	_gauge: { Track: Seg, Fill: Part, Outline: Part, Ghost: Part, Solid: Part },
	_poseScale: number,
	_poseShown: boolean,
	_kick: number,
	_red: number,
	_gaugeFraction: number,
	_gaugeShow: number,
	_gaugeLow: boolean,
	_gaugeColor: Color3, -- (2026-10-12, user request) the player's team ink (white without one)
	_now: number,
	_visible: boolean,
	_destroyed: boolean,
	_look: Look, -- (2026-10-15, InkShot Settings) the player's crosshair settings
	_boxSize: number?, -- (2026-10-15) the box's px when set (the Settings panel's preview), else its AbsoluteSize
	_settingsConnection: any,
	-- (2026-10-16, GameplayHUDNew)
	_soft: boolean, -- D23: this frame draws the soft edge (Switches.SoftEdge)
	_color: Color3, -- the colour the crosshair drew with (hit tint included)
	_tint: number, -- D22: how much of the hit colour it wore
	_bubbles: { Bubble }, -- D24
	_bubbleRng: Random,
	_bubbleDue: number, -- bubbles owed (Rate x time while refilling)
	_bubbleClock: number?, -- the last Render's time
	_bubbleFraction: number?, -- the gauge's share at the last Render
	_refillAt: number, -- when the share last rose
	_bubblesMade: number, -- bubbles spawned so far (Inspect)
	-- (2026-10-19, Trythis HUD) the ink arc
	_zBase: number, -- the rig's first ZIndex (the crosshair box's + 1)
	_arcOn: boolean, -- this frame draws the arc (GaugeStyle = "Arc")
	_arc: ArcParts?, -- made on the first arc frame (at bind for an Arc box)
	_arcClock: number?, -- the last arc frame's time
	_arcFraction: number?, -- the share at the last arc frame
	_arcGhost: number?, -- I1: the ghost's share
	_arcGhostHold: number, -- the ghost holds until then
	_arcFullAt: number, -- I3: when the share last reached full
	_refusedAt: number, -- I5: the last refused trigger / reload (Refused)
	_arcPop: number, -- this frame's full pop (scale)
	_arcShake: number, -- this frame's refused shake (px)
	_arcTilt: number, -- this frame's turn (degrees)
	_arcRed: boolean, -- this frame flashes the empty part red
	_arcMeniscus: boolean, -- this frame draws the meniscus
	_arcShining: boolean, -- this frame draws the full shine
	-- (2026-10-27, polish) NewCrossHair
	_new: NewParts?, -- made on the first New frame (at bind for a New box)
	_newOn: boolean, -- the last frame drew NewCrossHair
	_arcShift: Vector2, -- where the ink arc is drawn from its Path spot (New.ArcOffset on a New frame, else zero)
}

export type Rig = typeof(setmetatable({} :: RigData, CrosshairRig))

-- (2026-10-15, InkShot Settings) Settings: a settings source (GetValue + Changed); nil = SettingsController in a running
-- client (none in Edit mode); false = none (ApplySettings only).
export type Options = { Settings: any? }

local function newSeg(self: RigData, name: string, z: number): Seg
	local back = newFrame(self._root, name .. "Back", z, LOOK.Outline, true)
	local front = newFrame(self._root, name, z + 1, LOOK.White, true)
	local seg = { Back = newPart(back), Front = newPart(front) }
	table.insert(self._all, seg.Back)
	table.insert(self._all, seg.Front)
	return seg
end

local function newRing(self: RigData, name: string, z: number)
	local function make(suffix: string, zz: number, color: Color3): (Frame, UIStroke)
		local f = newFrame(self._root, name .. suffix, zz, color, true)
		f.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = f
		return f, stroke
	end
	local back, backStroke = make("Back", z, LOOK.Outline)
	local front, frontStroke = make("", z + 1, LOOK.White)
	local ring = { Back = back, Front = front, BackStroke = backStroke, FrontStroke = frontStroke, Part = newPart(front), BackPart = newPart(back) }
	ring.Part.T = 1
	ring.BackPart.T = 1
	table.insert(self._all, ring.Part)
	table.insert(self._all, ring.BackPart)
	return ring
end

local function newImage(self: RigData, name: string, z: number, color: Color3, asset: string?): Part
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.Archivable = false
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = asset or GAUGE.IconImage
	image.ImageColor3 = color
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = z
	image.Visible = false
	image.Active = false
	image.Parent = self._root
	local part = newPart(image)
	table.insert(self._all, part)
	return part
end

-- (2026-10-16, D24) One pooled bubble: a round ink body with a white rim (UIStroke; alone it is the pop's ring) and a
-- white highlight above it.
local function newBubble(self: RigData, index: number, z: number): Bubble
	local body = newFrame(self._root, "Bubble" .. index, z, LOOK.White, true)
	body.BackgroundTransparency = 1
	local rim = Instance.new("UIStroke")
	rim.Color = LOOK.White
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Thickness = BUBBLES.RimWidth
	rim.Transparency = 1
	rim.Parent = body
	local shine = newFrame(self._root, "Bubble" .. index .. "Shine", z + 1, LOOK.White, true)
	shine.BackgroundTransparency = 1
	local bubble: Bubble = {
		Body = newPart(body),
		Shine = newPart(shine),
		Rim = rim,
		RimT = 1,
		RimW = BUBBLES.RimWidth,
		Alive = false,
		Born = NEVER,
		Life = 1,
		X = 0,
		Y = 0,
		Drift = 0,
		Rise = 0,
		Radius = 0,
		Phase = 0,
		NX = 0,
		NY = -1,
		Up = 0,
	}
	bubble.Body.T = 1
	bubble.Shine.T = 1
	table.insert(self._all, bubble.Body)
	table.insert(self._all, bubble.Shine)
	return bubble
end

-- (2026-10-19, Trythis HUD) The ink arc's parts, made once (hidden until drawn), above the crosshair's parts and its
-- tick marks: the track, the red flash, the ghost, the fill, the light line, the shine, the meniscus.
local function buildArc(self: RigData): ArcParts
	local existing = self._arc
	if existing ~= nil then
		return existing
	end
	local z = self._zBase + 6
	local white = LOOK.White
	local function cropOf(part: Part): Crop
		local gradient = Instance.new("UIGradient")
		gradient.Name = "Crop"
		gradient.Rotation = 90 -- along the picture's height: time 0 = its top
		gradient.Parent = part.Frame
		return { Gradient = gradient, Top = -2, Bottom = -2 }
	end
	local track = newImage(self, "ArcTrack", z, white, ARC.TrackImage)
	local red = newImage(self, "ArcRed", z + 1, ARC.Refused.Color, ARC.StrokeImage)
	local ghost = newImage(self, "ArcGhost", z + 2, white, ARC.StrokeImage)
	local ghostEnd = newImage(self, "ArcGhostEnd", z + 2, white, ARC.DotImage)
	local fill = newImage(self, "ArcFill", z + 3, white, ARC.StrokeImage)
	local fillEnd = newImage(self, "ArcFillEnd", z + 3, white, ARC.DotImage)
	local highlight = newImage(self, "ArcHighlight", z + 4, white, ARC.HighlightImage)
	local highlightEnd = newImage(self, "ArcHighlightEnd", z + 4, white, ARC.DotImage)
	local shine = newImage(self, "ArcShine", z + 5, white, ARC.ShineImage)
	local meniscus = newImage(self, "ArcMeniscus", z + 6, white, ARC.DotImage)
	local parts: ArcParts = {
		Track = track,
		Red = red,
		RedCrop = cropOf(red),
		Ghost = ghost,
		GhostCrop = cropOf(ghost),
		GhostEnd = ghostEnd,
		GhostEndCrop = cropOf(ghostEnd),
		Fill = fill,
		FillCrop = cropOf(fill),
		FillEnd = fillEnd,
		FillEndCrop = cropOf(fillEnd),
		Highlight = highlight,
		HighlightCrop = cropOf(highlight),
		HighlightEnd = highlightEnd,
		HighlightEndCrop = cropOf(highlightEnd),
		Shine = shine,
		ShineCrop = cropOf(shine),
		Meniscus = meniscus,
	}
	self._arc = parts
	-- a running client warms the five pictures (made at runtime, so a first shot never draws them blank); through the
	-- instances: ContentProvider can't tell an image from a bare id string
	if RunService:IsRunning() and RunService:IsClient() then
		local holders = { track.Frame, red.Frame, shine.Frame, highlight.Frame, meniscus.Frame }
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync(holders)
			end)
		end)
	end
	return parts
end

-- (2026-10-19, Trythis HUD) Follows the Crosshair box's GaugeStyle: the arc's parts are made on its first frame; the
-- bubbles move above the arc (or back under the pill's ticks) and start over; the arc's own state starts over.
local function applyGaugeStyle(self: RigData)
	local arcOn = gaugeStyle(self._crosshair) == "Arc"
	if arcOn and self._arc == nil then
		buildArc(self)
	end
	if arcOn == self._arcOn then
		return
	end
	self._arcOn = arcOn
	local z = self._zBase + (if arcOn then 13 else 3)
	for _, bubble in self._bubbles do
		bubble.Alive = false
		bubble.Body.Frame.ZIndex = z
		bubble.Shine.Frame.ZIndex = z + 1
	end
	self._arcClock = nil
	self._arcFraction = nil
	self._arcGhost = nil
	self._arcGhostHold = NEVER
	self._arcFullAt = NEVER
end

-- (2026-10-27, polish) NewCrossHair: the lines in the order they land in, and each one's diamond spot (signs)
local NEW_LINES = { "TL", "TR", "BR", "BL" }
local NEW_SIGNS: { { number } } = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

-- A hidden native ring for NewCrossHair: a round Frame with a UIStroke drawn outside its edge.
local function newStroke(self: RigData, name: string, z: number): NewStroke
	local frame = newFrame(self._root, name, z, LOOK.White, true)
	frame.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = LOOK.White
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Transparency = 1
	stroke.Parent = frame
	local part = newPart(frame)
	table.insert(self._all, part)
	return { Part = part, Stroke = stroke, T = 1, W = -1, C = nil }
end

-- (2026-10-27, polish) NewCrossHair's parts, made once (hidden until drawn), under the ink arc's: the splat's ink ring and
-- droplets, the ring picture and the two halves of its land, the native ring over it, the ticks, the dot, the lines.
local function buildNew(self: RigData): NewParts
	local existing = self._new
	if existing ~= nil then
		return existing
	end
	local z = self._zBase
	local white = LOOK.White
	local root = self._root
	local bursts: { NewBurst } = {}
	for index = 1, NEW.Burst.Pool do
		table.insert(bursts, { Ring = newStroke(self, "NewBurst" .. index, z), Alive = false, Born = NEVER, Color = white })
	end
	local drops: { NewDrop } = {}
	for index = 1, NEW.Drops.Pool do
		local body = newFrame(root, "NewDrop" .. index, z, white, true)
		body.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Color = NEW.Drops.StrokeColor
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = NEW.Drops.Stroke
		stroke.Transparency = 1
		stroke.Parent = body
		local part = newPart(body)
		part.T = 1
		table.insert(self._all, part)
		table.insert(drops, {
			Body = part,
			Stroke = stroke,
			StrokeT = 1,
			Alive = false,
			Born = NEVER,
			SX = 1,
			SY = 1,
			Angle = 0,
			Distance = 1,
			Size = 6,
			Delay = 0,
			Hold = 0.22,
			Color = white,
		})
	end
	local ring = newImage(self, "NewRing", z + 1, white, NEW.RingImage)
	local halves: { NewHalf } = {}
	for index, side in { "R", "L" } do
		local clip = newFrame(root, "NewRingHalf" .. side, z + 1, white, false)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		local art = Instance.new("ImageLabel")
		art.Name = "Art"
		art.Archivable = false
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.BackgroundTransparency = 1
		art.BorderSizePixel = 0
		art.Image = NEW.RingImage
		art.ImageColor3 = white
		art.ScaleType = Enum.ScaleType.Stretch
		-- the whole ring, centred on the half's inner edge (the ring's centre)
		art.Size = UDim2.fromScale(2, 1)
		art.Position = UDim2.fromScale(if side == "R" then 0 else 1, 0.5)
		art.ZIndex = z + 1
		art.Active = false
		-- a hard step through the ring's centre: the gradient's start side shows. Rotation = the draw's angle from 12
		-- o'clock (0: the left half shows, 90: the top, 180: the right, 270: the bottom), so the right half sweeps 0-180
		-- and the left 180-360
		local sweep = Instance.new("UIGradient")
		sweep.Name = "Sweep"
		sweep.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.499, 0),
			NumberSequenceKeypoint.new(0.501, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		local turn = if side == "R" then 0 else 180
		sweep.Rotation = turn
		sweep.Parent = art
		art.Parent = clip
		local part = newPart(clip)
		table.insert(self._all, part)
		halves[index] = { Clip = part, Art = art, Sweep = sweep, T = 0, C = white, Turn = turn }
	end
	local boost = newStroke(self, "NewRingBoost", z + 2)
	local ticks: { Seg } = {}
	for index = 1, NEW.Ticks.Count do
		table.insert(ticks, newSeg(self, "NewTick" .. index, z + 2))
	end
	local dot = newImage(self, "NewDot", z + 4, white, NEW.DotImage)
	local lines: { Part } = {}
	for index, key in NEW_LINES do
		lines[index] = newImage(self, "NewLine" .. key, z + 5, white, NEW.LineImages[key])
	end
	local parts: NewParts = {
		Ring = ring,
		Halves = halves,
		Boost = boost,
		Dot = dot,
		Lines = lines,
		Ticks = ticks,
		Bursts = bursts,
		Drops = drops,
		Rng = Random.new(29),
		Clock = nil,
		Rest = 1,
		Aim = 0,
		Dim = 0,
		LandAt = NEVER,
		Pending = true,
		Entering = false,
		HitAt = NEVER,
		HeadAt = NEVER,
		KillAt = NEVER,
		BurstAt = NEVER,
		K = 1,
		Diamond = 0,
		RingScale = 1,
		RingOpacity = NEW.RingOpacity,
		DotScale = 1,
		Alpha = 1,
		Landing = 0,
		TicksShown = 0,
		LineX = { 0, 0, 0, 0 },
		LineY = { 0, 0, 0, 0 },
		LineK = { 1, 1, 1, 1 },
		LineLength = { 1, 1, 1, 1 },
		LineAlpha = { 0, 0, 0, 0 },
	}
	self._new = parts
	-- a running client warms the pictures (made at runtime, so a first frame never draws them blank)
	if RunService:IsRunning() and RunService:IsClient() then
		local holders = { ring.Frame, dot.Frame, lines[1].Frame, lines[2].Frame, lines[3].Frame, lines[4].Frame }
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync(holders)
			end)
		end)
	end
	return parts
end

function CrosshairRig.new(crosshair: GuiObject, options: Options?): Rig
	local root = Instance.new("Frame")
	root.Name = "CrosshairRig"
	root.Archivable = false
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(DESIGN, DESIGN)
	root.ZIndex = crosshair.ZIndex
	root.Active = false
	local scale = Instance.new("UIScale")
	scale.Name = "RigScale"
	scale.Parent = root
	root:SetAttribute("Note", "Runtime crosshair (CrosshairRig, 2026-10-12): per-class parts + the ink gauge")
	local data: RigData = {
		_crosshair = crosshair,
		_root = root,
		_scale = scale,
		_s = Sim.new(),
		_frameId = 0,
		_all = {},
		_segs = {},
		_rings = {},
		_gauge = nil :: any,
		_poseScale = 1,
		_poseShown = true,
		_kick = 1,
		_red = 0,
		_gaugeFraction = 1,
		_gaugeShow = 0,
		_gaugeLow = false,
		_gaugeColor = LOOK.White,
		_now = 0,
		_visible = true,
		_destroyed = false,
		_look = DEFAULT_LOOK,
		_boxSize = nil,
		_settingsConnection = nil,
		_soft = true,
		_color = LOOK.White,
		_tint = 0,
		_bubbles = {},
		_bubbleRng = Random.new(7),
		_bubbleDue = 1,
		_bubbleClock = nil,
		_bubbleFraction = nil,
		_refillAt = NEVER,
		_bubblesMade = 0,
		_zBase = crosshair.ZIndex + 1,
		_arcOn = false,
		_arc = nil,
		_arcClock = nil,
		_arcFraction = nil,
		_arcGhost = nil,
		_arcGhostHold = NEVER,
		_arcFullAt = NEVER,
		_refusedAt = NEVER,
		_arcPop = 1,
		_arcShake = 0,
		_arcTilt = 0,
		_arcRed = false,
		_arcMeniscus = false,
		_arcShining = false,
		_new = nil,
		_newOn = false,
		_arcShift = Vector2.zero,
	}
	local z = crosshair.ZIndex + 1
	-- every style's parts exist from the start (a screen fade records them; switching only shows / hides)
	local counts: { [string]: number } = {
		Rifle = 5,
		Pistol = 5,
		SMG = 4 * STYLES.SMG.Segments + 1,
		Sniper = 2 * STYLES.Sniper.Segments + STYLES.Sniper.RingTicks + 1,
		Explosive = 4 + STYLES.Explosive.Dashes + 1,
		Shotgun = 4 + 1,
		Ticks = 4,
	}
	for name, count in counts do
		local list = {}
		for index = 1, count do
			table.insert(list, newSeg(data, name .. index, z + (if name == "Ticks" then 4 else 0)))
		end
		data._segs[name] = list
	end
	data._rings.Explosive = newRing(data, "ExplosiveRing", z)
	data._rings.Shotgun = newRing(data, "ShotgunRing", z)
	-- the gauge: track (navy + white), fill, the drop's outline, ghost and solid (the solid is cropped to the share)
	data._gauge = {
		Track = newSeg(data, "GaugeTrack", z),
		Fill = newPart(newFrame(root, "GaugeFill", z + 2, LOOK.White, true)),
		Outline = newImage(data, "GaugeDropOutline", z, LOOK.Outline, GAUGE.OutlineImage),
		Ghost = newImage(data, "GaugeDrop", z + 1, LOOK.White),
		Solid = newImage(data, "GaugeDropFill", z + 2, LOOK.White),
	}
	table.insert(data._all, data._gauge.Fill)
	-- (2026-10-16, D24) the recharge bubbles, above the gauge's fill
	for index = 1, BUBBLES.Pool do
		table.insert(data._bubbles, newBubble(data, index, z + 3))
	end
	-- (2026-10-19, Trythis HUD) a GaugeStyle = "Arc" box gets the arc's parts now (a screen fade records them)
	applyGaugeStyle(data)
	-- (2026-10-27, polish) and a CrosshairStyle = "New" box NewCrossHair's
	if newStyleOn(crosshair) then
		buildNew(data)
	end
	root.Parent = crosshair
	local rig: Rig = setmetatable(data, CrosshairRig) :: any
	-- (2026-10-15, InkShot Settings) the player's crosshair settings: options.Settings, else SettingsController in a
	-- running client; false = none
	local source: any = if options ~= nil then options.Settings else nil
	if source == nil then
		source = liveSettings()
	end
	if type(source) == "table" then
		rig:BindSettings(source)
	end
	return rig
end

function CrosshairRig.Step(self: Rig, now: number, dt: number, input: StepInput)
	self._now = now
	Sim.step(self._s, now, math.max(dt, 0), input)
end

function CrosshairRig.Shot(self: Rig, now: number)
	Sim.shot(self._s, now)
	-- (2026-10-16, D24) no bubbles while shooting (as the old tank's, 10-08): any still rising go at once
	for _, bubble in self._bubbles do
		bubble.Alive = false
	end
	self._refillAt = NEVER
	self._arcGhostHold = now + ARC.Ghost.Hold -- (2026-10-19, Trythis HUD I1) the arc's ghost holds what was spent
end

function CrosshairRig.Hit(self: Rig, now: number, kind: string)
	Sim.hit(self._s, now, kind)
	-- (2026-10-27, polish) NewCrossHair keeps each kind's moment (a headshot's dot pop survives its splat that follows)
	local new = self._new
	if new ~= nil then
		new.HitAt = now
		if kind == "head" then
			new.HeadAt = now
		elseif kind == "kill" then
			new.KillAt = now
		end
	end
end

-- (2026-10-19, Trythis HUD I5) A refused trigger pull (nothing to fire) or reload: the ink arc shakes +-3.2 px for
-- 0.3 s and its empty part flashes red twice. A call inside Arc.Refused.Gap of the last one is ignored (the weapon's
-- empty click repeats while the trigger is held). `now` is the clock Render gets. The pill gauge shows nothing for it.
function CrosshairRig.Refused(self: Rig, now: number)
	if type(now) ~= "number" or now ~= now or now - self._refusedAt < ARC.Refused.Gap then
		return
	end
	self._refusedAt = now
end

-- `color` (2026-10-12, user request): the ink the gauge fills with, the player's team ink (white when nil).
function CrosshairRig.SetGauge(self: Rig, fraction: number, low: boolean, color: Color3?)
	self._gaugeFraction = clamp(if fraction == fraction then fraction else 0, 0, 1)
	self._gaugeLow = low == true
	self._gaugeColor = if typeof(color) == "Color3" then color else LOOK.White
end

function CrosshairRig.SetGaugeAlpha(self: Rig, show: number)
	self._gaugeShow = clamp(show, 0, 1)
end

function CrosshairRig.SetPose(self: Rig, scale: number, shown: boolean, kick: number, red: number)
	self._poseScale = scale
	self._poseShown = shown
	self._kick = kick
	self._red = clamp(red, 0, 1)
end

-- (2026-10-15, InkShot Settings) The look from these Crosshair* values (nil = the defaults = today's crosshair), drawn by
-- the next Render. While the UseSettings switch is off it stays today's look.
function CrosshairRig.ApplySettings(self: Rig, values: { [string]: any }?)
	self._look = if settingsOn(self._crosshair) then lookFrom(values) else DEFAULT_LOOK
end

-- Follows a settings source (GetValue + Changed(key, value)): its Crosshair* values now and after every change of one.
function CrosshairRig.BindSettings(self: Rig, source: any)
	if self._settingsConnection ~= nil then
		pcall(function()
			self._settingsConnection:Disconnect()
		end)
		self._settingsConnection = nil
	end
	self:ApplySettings(readSettings(source))
	local changed = source.Changed
	if type(changed) == "table" or typeof(changed) == "RBXScriptSignal" then
		local ok, connection = pcall(function(): any
			return changed:Connect(function(key: any)
				if type(key) == "string" and IS_SETTING[key] == true and not self._destroyed then
					self:ApplySettings(readSettings(source))
				end
			end)
		end)
		if ok then
			self._settingsConnection = connection
		end
	end
end

-- The box's size in px (the Settings panel's preview: its layout size without the ancestors' UIScales); nil = the box's
-- AbsoluteSize, as in a match.
function CrosshairRig.SetBoxSize(self: Rig, px: number?)
	self._boxSize = if type(px) == "number" and px == px and px > 0 then px else nil
end

------------------------------------------------------------------------------------------------
-- Render
------------------------------------------------------------------------------------------------

type Draw = {
	Frame: number,
	Still: boolean,
	Tilt: number, -- degrees: the whole rig's turn
	K: number, -- geometry scale (the old style's collapse)
	Alpha: number,
	ArmAlpha: number,
	Color: Color3,
	Back: boolean, -- (2026-10-15, InkShot Settings) the navy back layers are drawn (the Stroke setting)
	BackT: number, -- their transparency at full alpha (2026-10-16: edgeTransparency of the Stroke Transparency setting)
	BackColor: Color3, -- (2026-10-16, D23) the soft edge's dark (LOOK.Outline), or the navy with SoftEdge off
	OW: number, -- (2026-10-16, D23) how much wider the back layer is, each side
}

local function rotate(x: number, y: number, degrees: number): (number, number)
	if degrees == 0 then
		return x, y
	end
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return x * c - y * s, x * s + y * c
end

-- A stroke from its centre (x, y), along `angle` degrees, `len` long (end caps included) and `w` wide. (2026-10-15,
-- InkShot Settings) A 0 length or width draws nothing (the part hides); the back layer follows the Stroke setting.
local function stroke(seg: Seg, d: Draw, x: number, y: number, len: number, w: number, angle: number, alpha: number, color: Color3?)
	if len <= 0 or w <= 0 then
		return
	end
	local k = d.K
	local px, py = rotate(x * k, y * k, d.Tilt)
	local ow = d.OW
	local L, W = math.max(len * k, w * k), w * k
	local a = d.Alpha * alpha
	if d.Back then
		put(seg.Back, d.Frame, px, py, L + 2 * ow, W + 2 * ow, angle + d.Tilt, 1 - (1 - d.BackT) * a, d.BackColor, d.Still)
	end
	put(seg.Front, d.Frame, px, py, L, W, angle + d.Tilt, 1 - a, color or d.Color, d.Still)
end

local function dot(seg: Seg, d: Draw, size: number, alpha: number)
	stroke(seg, d, 0, 0, size, size, 0, alpha)
end

-- A full ring of centre-line radius r and width w (UIStrokes draw outside a Frame's edge). (2026-10-15, InkShot
-- Settings) A 0 width draws nothing; the back ring follows the Stroke setting.
local function ring(self: RigData, key: string, d: Draw, r: number, w: number, alpha: number)
	if w <= 0 then
		return
	end
	local ringData = self._rings[key]
	local k = d.K
	local ow = d.OW
	local inner = math.max(0, r * k - w * k / 2)
	local a = d.Alpha * alpha
	local frontPart, backPart = ringData.Part, ringData.BackPart
	frontPart.Used = d.Frame
	if not ringData.Front.Visible then
		ringData.Front.Visible = true
	end
	if d.Back then
		backPart.Used = d.Frame
		if not ringData.Back.Visible then
			ringData.Back.Visible = true
		end
	end
	if math.abs(frontPart.W - inner) > 0.01 then
		frontPart.W = inner
		ringData.Front.Size = UDim2.fromOffset(inner * 2, inner * 2)
		ringData.Front.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- (2026-10-16, D23) the back ring follows the edge's width too (the SoftEdge switch can change it live)
	local backInner = math.max(0, inner - ow)
	if math.abs(backPart.W - backInner) > 0.01 then
		backPart.W = backInner
		ringData.Back.Size = UDim2.fromOffset(backInner * 2, backInner * 2)
		ringData.Back.Position = UDim2.fromScale(0.5, 0.5)
	end
	if math.abs(frontPart.H - w * k) > 0.01 then
		frontPart.H = w * k
		ringData.FrontStroke.Thickness = w * k
	end
	if math.abs(backPart.H - (w * k + 2 * ow)) > 0.01 then
		backPart.H = w * k + 2 * ow
		ringData.BackStroke.Thickness = w * k + 2 * ow
	end
	if frontPart.C ~= d.Color then
		frontPart.C = d.Color
		ringData.FrontStroke.Color = d.Color
	end
	if backPart.C ~= d.BackColor then
		backPart.C = d.BackColor
		ringData.BackStroke.Color = d.BackColor
	end
	if not d.Still then
		if math.abs(frontPart.T - (1 - a)) > 0.004 then
			frontPart.T = 1 - a
			ringData.FrontStroke.Transparency = 1 - a
		end
		local backT = 1 - (1 - d.BackT) * a
		if d.Back and math.abs(backPart.T - backT) > 0.004 then
			backPart.T = backT
			ringData.BackStroke.Transparency = backT
		end
	end
end

-- An arc of radius r about (cx, cy) from a0 to a1 degrees, drawn as `n` strokes from `segs`, starting at `first`.
local function arc(segs: { Seg }, first: number, n: number, d: Draw, cx: number, cy: number, r: number, a0: number, a1: number, w: number, alpha: number, color: Color3?): number
	local step = (a1 - a0) / n
	local half = math.rad(step / 2)
	local chord = 2 * r * math.sin(math.abs(half))
	for i = 0, n - 1 do
		local am = a0 + step * (i + 0.5)
		local rad = math.rad(am)
		local rr = r * math.cos(half)
		stroke(segs[first + i], d, cx + math.cos(rad) * rr, cy + math.sin(rad) * rr, chord + w, w, am + 90, alpha, color)
	end
	return first + n
end

local function drawStyle(self: RigData, name: string, d: Draw, spread: number, kick: number)
	local s = self._s
	local st = STYLES[name]
	local segs = self._segs[name]
	local kind = st.Kind
	-- (2026-10-15, InkShot Settings) the player's sizes: every dot, every line / ring width, the cross bars' length
	local look = self._look
	-- (2026-10-16, D23) the sniper's chunky 3.8 brackets go back to 2.8 with SoftEdge off
	local width = sized(if kind == "Brackets" and not self._soft then LOOK.Navy.SniperWidth else st.Width, look.Width)
	local dotSize = sized(st.Dot, look.Dot)
	if kind == "Cross" then
		-- the bars grow outward: their inner end (the gap) stays where it is today
		local len = sized(st.Len, look.Length)
		local dist = st.Rest + (len - st.Len) / 2 + spread + kick
		for q = 0, 3 do
			local a = math.rad(q * 90)
			stroke(segs[q + 1], d, math.cos(a) * dist, math.sin(a) * dist, len, width, q * 90, d.ArmAlpha)
		end
		dot(segs[5], d, dotSize, 1)
	elseif kind == "Arcs" then
		local jitter = if s.Now - s.ShotAt < st.JitterTime and not s.Reduced then st.Jitter else 0
		local base = st.Radius + spread + kick
		local index = 1
		for q = 0, 3 do
			local r = base + (hash(s.Shots * 4 + q) - 0.5) * 2 * jitter
			local mid = 45 + q * 90
			index = arc(segs, index, st.Segments, d, 0, 0, r, mid - st.Arc / 2, mid + st.Arc / 2, width, d.ArmAlpha)
		end
		dot(segs[index], d, dotSize, 1)
	elseif kind == "Brackets" then
		local charge = easeOut(s.Charge)
		local rest = lerp(st.Rest, st.Zoomed, s.Zoom)
		local gap = lerp(rest, st.Charged, charge) + kick + spread
		local R = st.Height * st.Height / (8 * st.Sag) + st.Sag / 2
		local half = math.deg(math.asin(clamp(st.Height / 2 / R, 0, 1)))
		local index = 1
		for _, side in { -1, 1 } do
			local base = if side > 0 then 0 else 180
			index = arc(segs, index, st.Segments, d, side * (gap - R), 0, R, base - half, base + half, width, d.ArmAlpha)
		end
		-- the charge ring: ticks fill clockwise from the top; gold flash at full
		local full = if s.FullAt > NEVER then math.max(0, 1 - (s.Now - s.FullAt) / MOTION.FullFlash) else 0
		local count = st.RingTicks
		local shown = if s.Charge > 0.001 then math.floor(s.Charge * count + 1e-4) else 0
		local rr = st.Ring * (1 + MOTION.FullFlashGrow * full)
		local tickColor = d.Color:Lerp(LOOK.Gold, full)
		local ringWidth = sized(st.RingWidth, look.Width)
		local tickLen = 2 * rr * math.sin(math.pi / count) * 0.6 + ringWidth * 0.5
		for i = 0, shown - 1 do
			local a = -90 + (i + 0.5) * 360 / count
			local rad = math.rad(a)
			stroke(segs[index + i], d, math.cos(rad) * rr, math.sin(rad) * rr, tickLen, ringWidth, a + 90, 1, tickColor)
		end
		dot(segs[index + count], d, dotSize, 1)
	elseif kind == "Blast" then
		local r = st.Radius * (1 + kick) + spread * 0.5
		local ringAlpha = (if s.Loaded then 1 else st.UnloadedAlpha) * d.ArmAlpha
		ring(self, "Explosive", d, r, width, ringAlpha)
		for q = 0, 3 do
			local a = 45 + q * 90
			local rad = math.rad(a)
			local c = r - st.Notch / 2
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Notch + width, width, a, ringAlpha)
		end
		if s.Loaded then
			local armed = if s.ArmedAt > NEVER then clamp((s.Now - s.ArmedAt) / st.ArmTime, 0, 1) else 1
			if s.Reduced then
				armed = 1
			end
			local ro = st.Outer * lerp(0.6, 1, backOut(armed))
			local spin = (1 - easeOut(armed)) * 45
			local halfArc = math.rad(st.DashArc / 2)
			local dashWidth = sized(st.DashWidth, look.Width)
			for q = 0, st.Dashes - 1 do
				local m = q * (360 / st.Dashes) + spin + 22.5
				local rad = math.rad(m)
				local c = ro * math.cos(halfArc)
				stroke(segs[5 + q], d, math.cos(rad) * c, math.sin(rad) * c, 2 * ro * math.sin(halfArc) + dashWidth, dashWidth, m + 90, st.DashAlpha * smooth(armed * 1.5))
			end
		end
		dot(segs[5 + st.Dashes], d, dotSize, 1)
	elseif kind == "Ring" then
		local r = st.Radius * (1 + kick) + spread
		ring(self, "Shotgun", d, r, width, d.ArmAlpha)
		for q = 0, 3 do
			local a = q * 90
			local rad = math.rad(a)
			local c = r + st.TickGap + st.Tick / 2 + (width - st.Width) -- a thicker ring pushes its ticks out (same gap)
			stroke(segs[q + 1], d, math.cos(rad) * c, math.sin(rad) * c, st.Tick + width, width, a, d.ArmAlpha)
		end
		dot(segs[5], d, dotSize, 1)
	end
end

local function drawTicks(self: RigData, d: Draw)
	local s = self._s
	local kill = s.HitKind == "kill"
	local p = (s.Now - s.HitAt) / (if kill then MOTION.KillTicks else MOTION.HitTicks)
	if p < 0 or p >= 1 then
		return
	end
	local color = if kill then LOOK.Red elseif s.HitKind == "head" then LOOK.Gold else LOOK.White
	local r0 = MOTION.HitTickRadius + MOTION.HitTickGrow * easeOut(p) + (if kill then 4 else 0)
	local len = if kill then MOTION.KillTickLen else MOTION.HitTickLen
	local w = if kill then MOTION.KillTickWidth else MOTION.HitTickWidth
	local segs = self._segs.Ticks
	local tickDraw = table.clone(d)
	tickDraw.K = 1
	for q = 0, 3 do
		local a = 45 + q * 90
		local rad = math.rad(a)
		local c = r0 + len / 2
		stroke(segs[q + 1], tickDraw, math.cos(rad) * c, math.sin(rad) * c, len + w, w, a, 1 - smooth(p), color)
	end
end

-- (2026-10-19, Trythis HUD) Where an arc point (design px from the rig's centre, upright) draws this frame: the full
-- pop about the arc's middle, the refused shake along the arc's x, then the rig's turn.
local function arcPlace(self: RigData, x: number, y: number): (number, number)
	local pivot: Vector2 = ARC.Pivot
	local pop = self._arcPop
	-- (2026-10-27, polish) on a NewCrossHair frame the whole arc sits at its drawn spot (New.ArcOffset; zero otherwise)
	local shift = self._arcShift
	return rotate(pivot.X + shift.X + (x - pivot.X) * pop + self._arcShake, pivot.Y + shift.Y + (y - pivot.Y) * pop, self._arcTilt)
end

-- (2026-10-19, Trythis HUD; PLAN.md §5) The ink arc in place of the drop + pill. Its state (the full moment, the ghost)
-- steps even while it is hidden; it draws with the gauge's fade (SetGaugeAlpha) like the pill.
local function drawArc(self: RigData, d: Draw, now: number)
	local s = self._s
	local arc = buildArc(self)
	local last = self._arcClock
	local dt = if last ~= nil then clamp(now - last, 0, 0.1) else 0
	self._arcClock = now
	local frac = self._gaugeFraction
	local before = self._arcFraction
	self._arcFraction = frac
	local fullShare: number = ARC.FullShare
	local emptyShare: number = ARC.EmptyShare
	local F = ARC.Full
	-- I3: it just filled (not a gun switch's ease to a fuller gun)
	if before ~= nil and frac >= fullShare and before < fullShare and now - s.SwitchAt >= F.Quiet then
		self._arcFullAt = now
	end
	-- I1: the ghost of what was just spent: held after a shot (Shot) or a drop, then drained; never more than Max over
	-- the fill; none while a gun switch eases the share
	local G = ARC.Ghost
	local switching = now - s.SwitchAt < G.SwitchQuiet
	if before ~= nil and frac < before - G.Drop and not switching then
		self._arcGhostHold = math.max(self._arcGhostHold, now + G.Hold)
	end
	local ghost = self._arcGhost
	if ghost == nil or switching or ghost < frac then
		ghost = frac
	elseif now >= self._arcGhostHold then
		ghost = math.max(frac, ghost - G.Drain * dt)
	end
	ghost = math.min(ghost :: number, frac + G.Max)
	self._arcGhost = ghost
	-- this frame's motion: the refused shake (I5), the full pop (I3), the rig's turn (I7); none of the first two with
	-- reduced motion (the colours stay)
	local reduced = s.Reduced
	local R = ARC.Refused
	local since = now - self._refusedAt
	self._arcShake = if not reduced and since >= 0 and since < R.Shake
		then R.Amplitude * (1 - since / R.Shake) * math.sin(2 * math.pi * R.Rate * since)
		else 0
	local fullSince = now - self._arcFullAt
	self._arcPop = if reduced then 1 else bump(fullSince, F.Pop, F.PopScale)
	self._arcTilt = d.Tilt
	self._arcRed = false
	self._arcMeniscus = false
	self._arcShining = false
	local alpha = smooth(self._gaugeShow) * d.Alpha
	if alpha <= 0.002 then
		return
	end
	local still = d.Still
	local frameId = d.Frame
	local tilt = d.Tilt
	local pop = self._arcPop
	local box = ARC.Box
	local cx, cy = arcPlace(self, box.X + box.Width / 2, box.Y + box.Height / 2)
	local bw, bh = box.Width * pop, box.Height * pop
	local edge = ARC.Edge / box.Height
	local dotEdge = ARC.Edge / ARC.Width
	local dot = ARC.Width * pop
	local function v(point: Vector2): number -- a point's place down the pictures (0 top .. 1 bottom)
		return (point.Y - box.Y) / box.Height
	end
	-- the outline and the track
	putFine(arc.Track, frameId, cx, cy, bw, bh, tilt, 1 - alpha, nil, still)
	local top = arcAt(frac)
	local vTop = v(top)
	local ink = self._gaugeColor
	local fillColor = ink
	if self._gaugeLow then
		-- I4: low: the fill pulses toward red (no text)
		fillColor = ink:Lerp(ARC.Low.Color, ARC.Low.Mix * (0.5 + 0.5 * math.sin(now * GAUGE.LowPulseRate)))
	end
	local filled = frac > emptyShare
	local full = frac >= fullShare
	-- the ghost and the red flash lie exactly on the track: drawn solid in their colour pre-mixed over it (the same look
	-- as their opacity, and a round end never doubles up where it meets its crop)
	local trackColor: Color3 = ARC.TrackColor
	-- I5: a refused trigger flashes the empty part red twice (under the ghost and the fill)
	if not still and not full and since >= 0 and since < R.Flash * 2 * R.Flashes and (since // R.Flash) % 2 == 0 then
		self._arcRed = true
		crop(arc.RedCrop, nil, if filled then vTop else nil, 0, edge)
		putFine(arc.Red, frameId, cx, cy, bw, bh, tilt, 1 - alpha, trackColor:Lerp(R.Color, R.Opacity), still)
	end
	-- I1: the ghost, from the fill's top up to what was spent, with a round top end
	if ghost > frac + 0.004 then
		local ghostTop = arcAt(ghost)
		local ghostColor = trackColor:Lerp(ink:Lerp(LOOK.White, G.Lighten), G.Opacity)
		local ghostT = 1 - alpha
		local whole = ghost >= fullShare
		crop(arc.GhostCrop, if whole then nil else v(ghostTop), if filled then vTop else nil, edge, edge)
		putFine(arc.Ghost, frameId, cx, cy, bw, bh, tilt, ghostT, ghostColor, still)
		if not whole then
			local gx, gy = arcPlace(self, ghostTop.X, ghostTop.Y)
			crop(arc.GhostEndCrop, nil, 0.5, 0, dotEdge)
			putFine(arc.GhostEnd, frameId, gx, gy, dot, dot, tilt, ghostT, ghostColor, still)
		end
	end
	-- the fill from the bottom end up, with a round top end
	if filled then
		if full then
			crop(arc.FillCrop, nil, nil, 0, 0)
		else
			crop(arc.FillCrop, vTop, nil, edge, 0)
			local fx, fy = arcPlace(self, top.X, top.Y)
			crop(arc.FillEndCrop, nil, 0.5, 0, dotEdge)
			putFine(arc.FillEnd, frameId, fx, fy, dot, dot, tilt, 1 - alpha, fillColor, still)
		end
		putFine(arc.Fill, frameId, cx, cy, bw, bh, tilt, 1 - alpha, fillColor, still)
	end
	-- the light line inside the fill (lighter ink, toward the outer side), stopping short of the fill's top
	if frac > ARC.HighlightMin then
		local lightColor = ink:Lerp(LOOK.White, ARC.HighlightLighten)
		if full then
			crop(arc.HighlightCrop, nil, nil, 0, 0)
		else
			local offset: Vector2 = ARC.HighlightOffset
			local lineTop = arcAt((frac * ARC_LEN - ARC.HighlightInset) / ARC_LEN) + offset
			crop(arc.HighlightCrop, v(lineTop), nil, edge, 0)
			local hx, hy = arcPlace(self, lineTop.X, lineTop.Y)
			local size = ARC.HighlightWidth * pop
			crop(arc.HighlightEndCrop, nil, 0.5, 0, ARC.Edge / ARC.HighlightWidth)
			putFine(arc.HighlightEnd, frameId, hx, hy, size, size, tilt, 1 - alpha, lightColor, still)
		end
		putFine(arc.Highlight, frameId, cx, cy, bw, bh, tilt, 1 - alpha, lightColor, still)
	end
	-- I3: the shine runs up the arc when it fills
	local u = fullSince / F.Shine
	if not still and not reduced and u > 0 and u < 1 then
		self._arcShining = true
		local from = u * ARC_LEN - F.Lead -- px along the arc from the bottom end
		local to = from + F.Length
		local feather = F.Feather / box.Height
		crop(arc.ShineCrop, if to < ARC_LEN then v((arcAt(to / ARC_LEN))) else nil, if from > 0 then v((arcAt(from / ARC_LEN))) else nil, feather, feather)
		putFine(arc.Shine, frameId, cx, cy, bw, bh, tilt, 1 - F.Opacity * (1 - u * u) * alpha, LOOK.White, still)
	end
	-- I2: a bright meniscus pulses on the fill's top while it refills (the bubbles: drawBubbles)
	local M = ARC.Meniscus
	if not still and not full and frac > M.MinFill and now - self._refillAt < BUBBLES.RiseHold then
		self._arcMeniscus = true
		local mx, my = arcPlace(self, top.X, top.Y)
		local size = 2 * M.Radius * pop
		local opacity = M.Opacity + M.Pulse * math.sin(2 * math.pi * now / M.Period)
		putFine(arc.Meniscus, frameId, mx, my, size, size, 0, 1 - opacity * alpha, LOOK.White, still)
	end
end

local function drawGauge(self: RigData, d: Draw, now: number)
	if self._arcOn then
		drawArc(self, d, now) -- (2026-10-19, Trythis HUD) GaugeStyle = "Arc"
		return
	end
	local alpha = smooth(self._gaugeShow) * d.Alpha
	if alpha <= 0.002 then
		return
	end
	local g = self._gauge
	local frac = self._gaugeFraction
	local low = self._gaugeLow
	local pulse = if low then 0.5 + 0.5 * math.sin(self._now * GAUGE.LowPulseRate) else 0
	local gd = table.clone(d)
	gd.K = 1
	gd.Alpha = alpha
	-- the track: translucent white over its edge (2026-10-16, D23: the soft edge, or the navy outline with SoftEdge off)
	local tx, ty = rotate(GAUGE.BarX, GAUGE.BarY, d.Tilt)
	local ow = d.OW
	local soft = self._soft
	local trackEdge = if soft then LOOK.Soft.TrackTransparency else GAUGE.OutlineTransparency
	local dropEdge = if soft then LOOK.Soft.DropTransparency else LOOK.OutlineTransparency
	put(g.Track.Back, d.Frame, tx, ty, GAUGE.BarWidth + 2 * ow, GAUGE.BarHeight + 2 * ow, d.Tilt, 1 - (1 - trackEdge) * alpha, d.BackColor, d.Still)
	put(g.Track.Front, d.Frame, tx, ty, GAUGE.BarWidth, GAUGE.BarHeight, d.Tilt, 1 - (1 - GAUGE.TrackTransparency) * alpha, LOOK.White, d.Still)
	-- the fill from the left: the right end recedes as it drains (the reference)
	if frac > 0.001 then
		local len = math.max(GAUGE.BarHeight, GAUGE.BarWidth * frac)
		local fx, fy = rotate(GAUGE.BarX - GAUGE.BarWidth / 2 + len / 2, GAUGE.BarY, d.Tilt)
		local ink = self._gaugeColor -- (2026-10-12, user request) the team's ink
		local fillColor = if low then ink:Lerp(LOOK.Red, 0.5 + 0.5 * pulse) else ink
		put(g.Fill, d.Frame, fx, fy, len, GAUGE.BarHeight, d.Tilt, 1 - alpha, fillColor, d.Still)
	end
	-- the drop: ghost white, its filled share solid (cropped from the left, in step with the bar)
	local pixels: Vector2 = GAUGE.IconPixels
	local h = GAUGE.IconHeight
	local w = h * pixels.X / pixels.Y
	local ix, iy = rotate(GAUGE.IconX, GAUGE.IconY, d.Tilt)
	local outlinePixels: Vector2 = GAUGE.OutlinePixels
	put(g.Outline, d.Frame, ix, iy, w * outlinePixels.X / pixels.X, h * outlinePixels.Y / pixels.Y, d.Tilt, 1 - (1 - dropEdge) * alpha, d.BackColor, d.Still)
	put(g.Ghost, d.Frame, ix, iy, w, h, d.Tilt, 1 - (1 - GAUGE.GhostTransparency) * alpha, LOOK.White, d.Still)
	if frac > 0.01 then
		local sw = w * frac
		local sx, sy = rotate(GAUGE.IconX - w / 2 + sw / 2, GAUGE.IconY, d.Tilt)
		local solidColor = if low then self._gaugeColor:Lerp(LOOK.Red, 0.55 * pulse) else self._gaugeColor
		put(g.Solid, d.Frame, sx, sy, sw, h, d.Tilt, 1 - alpha, solidColor, d.Still)
		local solid = g.Solid.Frame :: ImageLabel
		local rect = Vector2.new(pixels.X * frac, pixels.Y)
		if (solid.ImageRectSize - rect).Magnitude > 0.05 then
			solid.ImageRectOffset = Vector2.zero
			solid.ImageRectSize = rect
		end
	end
end

-- (2026-10-16, D24) A new bubble off the bar's filled part, or (DropShare of them) out of the drop.
local function spawnBubble(self: RigData, now: number)
	local bubble: Bubble? = nil
	for _, candidate in self._bubbles do
		if not candidate.Alive then
			bubble = candidate
			break
		end
	end
	if bubble == nil then
		return
	end
	local rng = self._bubbleRng
	local function between(range: { number }): number
		return rng:NextNumber(range[1], range[2])
	end
	if self._arcOn then
		-- (2026-10-19, Trythis HUD I2) off the arc: from the fill's top part, out of its outer side, drifting up a little
		local from: { [string]: number } = ARC.Bubbles
		local point, normal = arcAt(clamp(self._gaugeFraction - from.Behind * rng:NextNumber(), from.From, 1))
		local side = if rng:NextNumber() < from.InnerShare then -1 else 1
		bubble.X, bubble.Y = point.X, point.Y
		bubble.NX, bubble.NY = normal.X * side, normal.Y * side
		bubble.Up = from.Up
		bubble.Rise = between(BUBBLES.Rise)
		bubble.Drift = 0
	else
		bubble.NX, bubble.NY, bubble.Up = 0, -1, 0 -- straight up off the pill or the drop
		if rng:NextNumber() < BUBBLES.DropShare then
			bubble.X = GAUGE.IconX + (rng:NextNumber() - 0.5) * GAUGE.IconHeight * 0.4
			bubble.Y = GAUGE.IconY + GAUGE.IconHeight * 0.25
			bubble.Rise = between(BUBBLES.DropRise)
		else
			local left = GAUGE.BarX - GAUGE.BarWidth / 2
			bubble.X = left + 3 + rng:NextNumber() * math.max(2, GAUGE.BarWidth * self._gaugeFraction - 6)
			bubble.Y = GAUGE.BarY - GAUGE.BarHeight / 2 + 1
			bubble.Rise = between(BUBBLES.Rise)
		end
		bubble.Drift = (rng:NextNumber() * 2 - 1) * BUBBLES.Drift
	end
	bubble.Radius = between(BUBBLES.Radius)
	bubble.Life = between(BUBBLES.Life)
	bubble.Phase = rng:NextNumber() * 6
	bubble.Born = now
	bubble.Alive = true
	self._bubblesMade += 1
end

local function rim(bubble: Bubble, thickness: number, transparency: number, still: boolean)
	if math.abs(bubble.RimW - thickness) > 0.01 then
		bubble.RimW = thickness
		bubble.Rim.Thickness = thickness
	end
	if not still and math.abs(bubble.RimT - transparency) > 0.004 then
		bubble.RimT = transparency
		bubble.Rim.Transparency = transparency
	end
end

-- (2026-10-16, D24) The recharge bubbles: spawned while the gauge's share rises (Rate a second), drawn in the rig's
-- turn. `on`: the Bubbles switch. None while full, with reduced motion or while a fade owns the screen (`still`).
local function drawBubbles(self: RigData, d: Draw, now: number, on: boolean)
	local s = self._s
	local last = self._bubbleClock
	local dt = if last ~= nil then clamp(now - last, 0, 0.1) else 0
	self._bubbleClock = now
	local frac = self._gaugeFraction
	local before = self._bubbleFraction
	self._bubbleFraction = frac
	if before ~= nil and dt > 0 and frac > before + BUBBLES.MinRise * dt then
		self._refillAt = now
	end
	local gauge = smooth(self._gaugeShow) * d.Alpha
	local quiet = not on or s.Reduced or d.Still
	if quiet then
		for _, bubble in self._bubbles do
			bubble.Alive = false
		end
		self._bubbleDue = 1
		return
	end
	local refilling = now - self._refillAt < BUBBLES.RiseHold
		and frac < BUBBLES.Full
		and gauge > BUBBLES.MinGauge
		and now - s.SwitchAt >= BUBBLES.SwitchQuiet
	if refilling then
		self._bubbleDue += dt * BUBBLES.Rate
		while self._bubbleDue >= 1 do
			self._bubbleDue -= 1
			spawnBubble(self, now)
		end
	else
		self._bubbleDue = 1 -- the next refill starts with a bubble at once
	end
	local alpha = math.min(1, gauge * 1.4)
	local ink = self._gaugeColor
	for _, bubble in self._bubbles do
		if not bubble.Alive then
			continue
		end
		local age = now - bubble.Born
		local u = age / bubble.Life
		local pop = (age - bubble.Life) / BUBBLES.Pop
		if u < 0 or pop >= 1 then
			bubble.Alive = false
			continue
		end
		local rising = math.min(u, 1)
		-- (2026-10-19, Trythis HUD) along its own way (up off the pill; the outer side off the arc, drifting up), placed
		-- in the arc's motion on an arc frame
		local out = bubble.Rise * easeOut(rising)
		local x = bubble.X + bubble.NX * out + bubble.Drift * rising + math.sin(u * BUBBLES.WobbleRate + bubble.Phase) * BUBBLES.Wobble
		local y = bubble.Y + bubble.NY * out - bubble.Up * rising
		local arcOn = self._arcOn
		local px: number, py: number
		if arcOn then
			px, py = arcPlace(self, x, y)
		else
			px, py = rotate(x, y, d.Tilt)
		end
		local a = alpha * (if u < BUBBLES.FadeIn then u / BUBBLES.FadeIn else 1)
		if u < 1 then
			-- rising: an ink body (the UIStroke rim sits outside its edge) and a white highlight up-left of its centre
			local r = bubble.Radius * (0.6 + 0.6 * rising)
			local w = BUBBLES.RimWidth
			local size = math.max(0, 2 * (r - w / 2))
			put(bubble.Body, d.Frame, px, py, size, size, 0, 1 - a * BUBBLES.BodyOpacity, ink, d.Still)
			rim(bubble, w, 1 - a * BUBBLES.RimOpacity, d.Still)
			local sx: number, sy: number
			if arcOn then
				sx, sy = arcPlace(self, x - r * BUBBLES.ShineOffset, y - r * BUBBLES.ShineOffset)
			else
				sx, sy = rotate(x - r * BUBBLES.ShineOffset, y - r * BUBBLES.ShineOffset, d.Tilt)
			end
			local shine = 2 * r * BUBBLES.Shine
			put(bubble.Shine, d.Frame, sx, sy, shine, shine, 0, 1 - a, LOOK.White, d.Still)
		else
			-- the pop: a tiny white ring that grows and fades
			local p = math.max(0, pop)
			local r = bubble.Radius * 1.2 * (BUBBLES.PopFrom + BUBBLES.PopGrow * p) -- x1.2 .. x2 its last size
			local w = BUBBLES.RingWidth
			local size = math.max(0, 2 * (r - w / 2))
			put(bubble.Body, d.Frame, px, py, size, size, 0, 1, nil, d.Still)
			rim(bubble, w, 1 - a * (1 - p), d.Still)
		end
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-27, polish: PLAN.md §16 H1-H11) NewCrossHair
------------------------------------------------------------------------------------------------

-- Places a part (any GuiObject) with Scale of the rig's DESIGN box (sub-pixel: UDim offsets are whole px): its centre
-- (x, y) in design px from the rig's centre, its size and rotation. Shows it and marks it drawn this frame.
local function placeScaled(part: Part, frameId: number, x: number, y: number, w: number, h: number, r: number)
	part.Used = frameId
	local f = part.Frame
	if not f.Visible then
		f.Visible = true
	end
	if math.abs(part.X - x) > 0.002 or math.abs(part.Y - y) > 0.002 then
		part.X, part.Y = x, y
		f.Position = UDim2.fromScale(0.5 + x / DESIGN, 0.5 + y / DESIGN)
	end
	if math.abs(part.W - w) > 0.002 or math.abs(part.H - h) > 0.002 then
		part.W, part.H = w, h
		f.Size = UDim2.fromScale(w / DESIGN, h / DESIGN)
	end
	if math.abs(part.R - r) > 0.01 then
		part.R = r
		f.Rotation = r
	end
end

-- placeScaled + the colour and transparency (an image's ImageColor3 / ImageTransparency, a frame's background). The
-- transparency is written only while no fade owns the screen (`still`).
local function putScaled(part: Part, frameId: number, x: number, y: number, w: number, h: number, r: number, transparency: number, color: Color3?, still: boolean)
	placeScaled(part, frameId, x, y, w, h, r)
	local f = part.Frame
	if color ~= nil and part.C ~= color then
		part.C = color
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageColor3 = color
		else
			f.BackgroundColor3 = color
		end
	end
	if not still and math.abs(part.T - transparency) > 0.004 then
		part.T = transparency
		if f:IsA("ImageLabel") then
			(f :: ImageLabel).ImageTransparency = transparency
		else
			f.BackgroundTransparency = transparency
		end
	end
end

-- A native ring about (x, y): centre-line radius r and width w (its UIStroke draws outside the frame's edge), its colour
-- and opacity (the transparency only when not `still`).
local function strokeRing(ring: NewStroke, frameId: number, x: number, y: number, r: number, w: number, alpha: number, color: Color3, still: boolean)
	local inner = math.max(0, r - w / 2)
	placeScaled(ring.Part, frameId, x, y, inner * 2, inner * 2, 0)
	if math.abs(ring.W - w) > 0.005 then
		ring.W = w
		ring.Stroke.Thickness = w
	end
	if ring.C ~= color then
		ring.C = color
		ring.Stroke.Color = color
	end
	local t = 1 - clamp(alpha, 0, 1)
	if not still and math.abs(ring.T - t) > 0.004 then
		ring.T = t
		ring.Stroke.Transparency = t
	end
end

-- `stroke` placed with Scale (the ticks around NewCrossHair's ring, which sits sub-pixel); the back layer follows the
-- Stroke setting as everywhere.
local function strokeScaled(seg: Seg, d: Draw, x: number, y: number, len: number, w: number, angle: number, alpha: number, color: Color3?)
	if len <= 0 or w <= 0 then
		return
	end
	local px, py = rotate(x, y, d.Tilt)
	local ow = d.OW
	local L = math.max(len, w)
	local a = d.Alpha * alpha
	if d.Back then
		putScaled(seg.Back, d.Frame, px, py, L + 2 * ow, w + 2 * ow, angle + d.Tilt, 1 - (1 - d.BackT) * a, d.BackColor, d.Still)
	end
	putScaled(seg.Front, d.Frame, px, py, L, w, angle + d.Tilt, 1 - a, color or d.Color, d.Still)
end

-- A flash `since` s after it started: 1 through its Hold, then down to 0 over its Fade (0 before and after).
local function flashOf(since: number, spec: any): number
	if since < 0 or since >= spec.Hold + spec.Fade then
		return 0
	end
	if since < spec.Hold then
		return 1
	end
	return 1 - (since - spec.Hold) / spec.Fade
end

-- How far an upright point (design px from the rig's centre) is from the ink arc's outline where NewCrossHair draws it
-- (Arc.Path + New.ArcOffset, New.ArcHalf each side): <= 0 on it. Far from the arc's box it doesn't walk the arc.
local function arcClearance(x: number, y: number): number
	local offset: Vector2 = NEW.ArcOffset
	local px, py = x - offset.X, y - offset.Y
	local box = ARC.Box
	if px < box.X - 24 or px > box.X + box.Width + 24 or py < box.Y - 24 or py > box.Y + box.Height + 24 then
		return math.huge
	end
	local best = math.huge
	for i = 2, #ARC_PTS do
		local a, b = ARC_PTS[i - 1], ARC_PTS[i]
		local abx, aby = b.X - a.X, b.Y - a.Y
		local span = abx * abx + aby * aby
		local t = if span > 0 then clamp(((px - a.X) * abx + (py - a.Y) * aby) / span, 0, 1) else 0
		local dx, dy = px - (a.X + abx * t), py - (a.Y + aby * t)
		local distance = dx * dx + dy * dy
		if distance < best then
			best = distance
		end
	end
	return math.sqrt(best) - NEW.ArcHalf
end

-- (H5) A splat's burst: a ring of the team's ink from just outside the ink arc, and PerLine droplets off each line's
-- diamond spot spread over +-Arc/2 of its outward diagonal (InkSplat.drops). Pooled: a free one, else the oldest.
local function spawnBurst(N: NewParts, at: number, color: Color3)
	local ring: NewBurst = N.Bursts[1]
	for _, candidate in N.Bursts do
		if not candidate.Alive then
			ring = candidate
			break
		end
		if candidate.Born < ring.Born then
			ring = candidate
		end
	end
	ring.Alive = true
	ring.Born = at
	ring.Color = color
	local D = NEW.Drops
	local rng = N.Rng
	local arc = math.rad(D.Arc)
	local span = arc / D.PerLine
	for index = 1, #NEW_SIGNS do
		local signs = NEW_SIGNS[index]
		local first = math.atan2(signs[2], signs[1]) - arc / 2
		for i = 1, D.PerLine do
			local drop: NewDrop = N.Drops[1]
			for _, candidate in N.Drops do
				if not candidate.Alive then
					drop = candidate
					break
				end
				if candidate.Born < drop.Born then
					drop = candidate
				end
			end
			drop.Alive = true
			drop.Born = at
			drop.SX, drop.SY = signs[1], signs[2]
			drop.Angle = first + span * (i - 0.5) + (rng:NextNumber() - 0.5) * span * 0.7
			drop.Distance = lerp(D.Distance[1], D.Distance[2], rng:NextNumber())
			drop.Size = lerp(D.Size[1], D.Size[2], rng:NextNumber())
			drop.Delay = rng:NextNumber() * D.Delay
			drop.Hold = D.Hold + rng:NextNumber() * D.HoldJitter
			drop.Color = color
		end
	end
end

-- (PLAN.md §16 H1-H11) NewCrossHair for every class, in place of drawStyle + drawTicks: its own state steps on the
-- frame clock (like the arc's); design px from the box's centre placed with Scale; the rig's colour (d.Color: hostile
-- red, the hit tints) and turn (d.Tilt); transparencies only while no fade owns the screen (d.Still).
local function drawNew(self: RigData, d: Draw, now: number)
	local s = self._s
	local N = buildNew(self)
	local last = N.Clock
	local dt = if last ~= nil then clamp(now - last, 0, 0.1) else 0
	N.Clock = now
	local reduced = s.Reduced
	local still = d.Still
	local frameId = d.Frame
	local tilt = d.Tilt
	local color = d.Color
	local look = self._look
	local st = STYLES[s.Style]
	local classes = NEW.Classes
	local class = classes[s.Style] or classes.Rifle
	-- the class's rest: the old gun's until its lines have shrunk away (Switch.Out), then it eases to the new one's
	local switchSince = now - s.SwitchAt
	local SW = NEW.Switch
	local restClass = class
	if s.PrevStyle ~= nil and switchSince >= 0 and switchSince < SW.Out then
		restClass = classes[s.PrevStyle :: string] or class
	end
	local squid = if s.Squid then 1 else 0
	if last == nil then
		N.Rest = restClass.Rest
		N.Aim = s.Zoom
		N.Dim = squid
	else
		local rest: number = restClass.Rest
		N.Rest = approach(N.Rest, rest, if rest > N.Rest then MOTION.BloomOpen else MOTION.BloomClose, dt)
		N.Aim = approach(N.Aim, s.Zoom, 3 / NEW.Aim.Time, dt)
		N.Dim = approach(N.Dim, squid, 1 / NEW.Squid.Tau, dt)
	end
	-- H1: it lands on its first frame, after Reset or being hidden (Pending), and when the HUD's reticle entrance starts
	-- (its pose scale drops under Land.Entering: the match start's Intro, a respawn's Reland)
	local L = NEW.Land
	local entering = self._poseScale < L.Entering
	if entering and not N.Entering then
		N.Pending = true
	end
	N.Entering = entering
	if N.Pending then
		N.Pending = false
		N.LandAt = now
	end
	local lt = if reduced then math.huge else now - N.LandAt
	-- the hits: the pinch (any hit), the headshot's dot, the splat's diamond; the ring flashes to full
	local it, ht, kt = now - N.HitAt, now - N.HeadAt, now - N.KillAt
	local FL = NEW.Flash
	local fKill = flashOf(kt, FL.Kill)
	local flash = math.max(flashOf(it, FL.Hit), flashOf(ht, FL.Head), fKill)
	-- H2/H3/H7/H8: the spread factor: the class's rest + its bloom + the shots' kick + the squid pop, x0.5 aimed
	local bloom = s.Gap / math.max(st.Max or 0, 1) * class.Grow
	local styleKick: number = st.Kick or 0
	local kick = if styleKick > 0 then s.Kick / styleKick * class.Kick else 0
	local aim = N.Aim
	local k = (N.Rest + bloom + kick + s.Pop / 100) * lerp(1, NEW.Aim.Lines, aim)
	-- H4: a hit pinches the lines in and back
	local H = NEW.Hit
	if it >= 0 and it < H.In + H.Out then
		k *= 1 - H.Pinch * (if it < H.In then outQuart(it / H.In) else 1 - easeOut((it - H.In) / H.Out))
	end
	k = math.max(k, NEW.MinSpread) -- H11: the lines never reach the ink arc
	-- H5: the splat's diamond (springing back out with an overshoot); H9: the sniper's charge closes the lines toward it
	local SP = NEW.Splat
	local w = 0
	if kt >= 0 and kt < SP.In then
		w = outQuart(kt / SP.In)
	elseif kt >= SP.In and kt < SP.Hold then
		w = 1
	elseif kt >= SP.Hold and kt < SP.Hold + SP.Back then
		w = 1 - outBack((kt - SP.Hold) / SP.Back, SP.Overshoot)
	end
	local brackets = st.Kind == "Brackets"
	if brackets then
		w = 1 - (1 - easeOut(s.Charge)) * (1 - w)
	end
	-- H3: a gun switch: the lines shrink where they are and fade, then grow back (no crossfade, no pull to the centre)
	local lineScale, switchAlpha = 1, 1
	if not reduced and switchSince >= 0 then
		if switchSince < SW.Out then
			local u = switchSince / SW.Out
			lineScale = lerp(1, SW.Length, easeOut(u))
			switchAlpha = 1 - u
		elseif switchSince < SW.Out + SW.In then
			local u = (switchSince - SW.Out) / SW.In
			lineScale = lerp(SW.Length, 1, outBack(u, SW.Back))
			switchAlpha = u
		end
	end
	-- H9: the rocket: its ring at 45 % while unloaded; once loaded, ticks refill it over ArmTime, then it pops
	local blast = st.Kind == "Blast"
	local T = NEW.Ticks
	local rearming = blast and s.Loaded and s.ArmedAt > NEVER and not reduced
	local armed = if rearming then clamp((now - s.ArmedAt) / st.ArmTime, 0, 1) else 1
	local armPop = if rearming then bump(now - s.ArmedAt - st.ArmTime, T.ArmPopTime, T.ArmPop) else 1
	-- the reload's ready pop (today's x1.12), on the ring only
	local ready = (now - s.ReadyAt) / MOTION.ReadyPop
	local readyPop = if ready >= 0 and ready < 1 and not reduced then 1 + MOTION.ReadyPopScale * math.sin(math.pi * ready) else 1
	-- the ring's scale: the splat's pop (or the ready / re-arm pop), a shot's breath, x0.85 aimed; the dot's
	local ringPop = math.max(if kt >= 0 then bump(kt, SP.RingTime, SP.Ring) else 1, readyPop, armPop)
	local ringScale = ringPop * bump(now - s.ShotAt, NEW.Shot.RingTime, NEW.Shot.Ring) * lerp(1, NEW.Aim.Ring, aim)
	local dotScale = bump(now - s.ShotAt, NEW.Shot.DotTime, NEW.Shot.Dot)
		* bump(ht, H.HeadDotTime, H.HeadDot)
		* (if kt >= 0 then bump(kt, SP.DotTime, SP.Dot) else 1)
		* popIn(lt - L.DotDelay, L.Dot, 0, L.DotPeak)
	-- H8: Ink Form dims the parts (the ink arc keeps its strength)
	local alpha = lerp(1, NEW.Squid.Alpha, N.Dim)
	local ringAlpha = alpha * (if blast and not s.Loaded then st.UnloadedAlpha else 1)
	-- the ring's opacity: the art's 48 %, 75 % with an enemy under the aim, full in a hit's flash; the native ring over
	-- the picture adds what the art can't (over: 1 - (1 - 0.48) (1 - boost))
	local base: number = NEW.RingOpacity
	local opacity = math.min(1, math.max(lerp(base, NEW.Hostile.Ring, s.Hostile), flash))
	local boost = clamp(1 - (1 - opacity) / (1 - base), 0, 1)
	local ringArt: Vector2 = NEW.RingArt
	local box = NEW.RingBox * ringScale
	if lt >= 0 and lt < L.Ring then
		-- H1: the ring draws itself clockwise from 12 o'clock: the right half sweeps 0-180 degrees, the left 180-360
		-- (drawn upright: clipping needs an unturned frame, and the ring is round)
		local turn = 360 * easeOut(lt / L.Ring)
		for index, half in N.Halves do
			local right = index == 1
			if (right and turn > 0.5) or (not right and turn > 180.5) then
				local rotation = if right then math.min(turn, 180) else turn
				placeScaled(half.Clip, frameId, ringArt.X + (if right then box / 4 else -box / 4), ringArt.Y, box / 2, box, 0)
				if math.abs(half.Turn - rotation) > 0.01 then
					half.Turn = rotation
					half.Sweep.Rotation = rotation
				end
				if half.C ~= color then
					half.C = color
					half.Art.ImageColor3 = color
				end
				local t = 1 - ringAlpha
				if not still and math.abs(half.T - t) > 0.004 then
					half.T = t
					half.Art.ImageTransparency = t
				end
			end
		end
	else
		local ax, ay = rotate(ringArt.X, ringArt.Y, tilt)
		putScaled(N.Ring, frameId, ax, ay, box, box, tilt, 1 - ringAlpha, color, still)
		if boost > 0.002 then
			local centre: Vector2 = NEW.RingCentre
			local cx, cy = rotate(centre.X, centre.Y, tilt)
			local width = NEW.RingWidth * ringScale + SP.RingWiden * fKill
			strokeRing(N.Boost, frameId, cx, cy, NEW.RingRadius * ringScale, width, boost * ringAlpha, color, still)
		end
	end
	-- H9: ticks fill the ring clockwise from the top: the sniper's charge (gold flash at full), the rocket's re-arm
	local shown = 0
	local tickColor = color
	local grow = 1
	if brackets and s.Charge > 0.001 then
		shown = math.floor(s.Charge * T.Count + 1e-4)
		local full = if s.FullAt > NEVER then math.max(0, 1 - (now - s.FullAt) / MOTION.FullFlash) else 0
		tickColor = color:Lerp(LOOK.Gold, full)
		grow = 1 + MOTION.FullFlashGrow * full
	elseif blast and s.Loaded and armed < 1 then
		shown = math.floor(armed * T.Count + 1e-4)
	end
	shown = math.min(shown, T.Count)
	if shown > 0 then
		local centre: Vector2 = NEW.RingCentre
		local rr = NEW.RingRadius * ringScale * grow
		local tickWidth = sized(T.Width, look.Width)
		local tickLen = 2 * rr * math.sin(math.pi / T.Count) * 0.6 + tickWidth * 0.5
		for i = 0, shown - 1 do
			local a = -90 + (i + 0.5) * 360 / T.Count
			local rad = math.rad(a)
			strokeScaled(N.Ticks[i + 1], d, centre.X + math.cos(rad) * rr, centre.Y + math.sin(rad) * rr, tickLen, tickWidth, a + 90, alpha, tickColor)
		end
	end
	-- the dot (Settings: Dot)
	local dotBox = NEW.DotBox * dotScale * look.Dot
	if dotBox > 0.01 then
		local dotArt: Vector2 = NEW.DotArt
		local dx, dy = rotate(dotArt.X, dotArt.Y, tilt)
		putScaled(N.Dot, frameId, dx, dy, dotBox, dotBox, tilt, 1 - alpha, color, still)
	end
	-- the four lines (Settings: Length): they fly in on the land (TL, TR, BR, BL), sit at (+-177 k, +-56 k) and close
	-- into the diamond; arms at 50 % while reloading (d.ArmAlpha)
	local spread: Vector2 = NEW.Spread
	local diamond: number = NEW.Diamond
	local lineArt: Vector2 = NEW.LineArt
	local size = NEW.LineBox * lineScale * look.Length
	for index = 1, #NEW_SIGNS do
		local signs = NEW_SIGNS[index]
		local sx, sy = signs[1], signs[2]
		local li = lt - L.Stagger * (index - 1)
		local fly = if li >= 0 then lerp(L.LineFrom, 1, outBack(li / L.LineTime, L.LineBack)) else L.LineFrom
		local lk = math.max(k * fly, NEW.MinSpread)
		local px = lerp(sx * spread.X * lk, sx * diamond, w)
		local py = lerp(sy * spread.Y * lk, sy * diamond, w)
		local lineAlpha = (if li >= 0 then clamp(li / L.LineFade, 0, 1) else 0) * switchAlpha * alpha * d.ArmAlpha
		N.LineX[index], N.LineY[index], N.LineK[index] = px, py, lk
		N.LineLength[index], N.LineAlpha[index] = lineScale * look.Length, lineAlpha
		if li >= 0 and size > 0.01 then
			local x, y = rotate(px + lineArt.X, py + lineArt.Y, tilt)
			putScaled(N.Lines[index], frameId, x, y, size, size, tilt, 1 - lineAlpha, color, still)
		end
	end
	-- H5: the splat's ink burst (the team's ink: the gauge's colour), made once per splat; none with reduced motion. It
	-- draws only while no fade owns the screen.
	if N.KillAt > N.BurstAt then
		N.BurstAt = N.KillAt
		if not reduced and kt >= 0 and kt < 0.25 then
			spawnBurst(N, N.KillAt, self._gaugeColor)
		end
	end
	if not still then
		local B = NEW.Burst
		for _, burst in N.Bursts do
			if burst.Alive then
				local u = (now - burst.Born) / B.Time
				if u >= 1 then
					burst.Alive = false
				elseif u >= 0 then
					strokeRing(burst.Ring, frameId, 0, 0, lerp(B.From, B.To, easeOut(u)), B.Width * (1 - B.Thin * u), B.Opacity * (1 - u * u), burst.Color, false)
				end
			end
		end
		local D = NEW.Drops
		local arcOn = self._arcOn
		for _, drop in N.Drops do
			if not drop.Alive then
				continue
			end
			local pt = now - drop.Born
			local tp = pt / D.TimeScale - drop.Delay
			if tp >= drop.Hold + D.Fade then
				drop.Alive = false
				continue
			end
			if tp <= 0 then
				continue
			end
			local slow = math.exp(-D.Drag * tp)
			local r = D.Radius * (D.Start + drop.Distance * (1 - slow))
			local stretch = 1 + 1.4 * slow
			local dropGrow = if tp < 0.05 then lerp(0.5, 1, tp / 0.05) else 1
			local a = 1
			if tp > drop.Hold then
				local u = clamp((tp - drop.Hold) / D.Fade, 0, 1)
				a = 1 - u
				dropGrow *= 1 - 0.5 * u
			end
			local dw = drop.Size * dropGrow * stretch
			local dh = drop.Size * dropGrow / math.sqrt(stretch)
			-- off its line's diamond spot, turned with the rig, then gravity (screen down)
			local x, y = rotate(drop.SX * diamond + math.cos(drop.Angle) * r, drop.SY * diamond + math.sin(drop.Angle) * r, tilt)
			y += D.Gravity * pt * pt * 0.5
			-- H11: it fades out over Clear px before it could touch the ink arc
			if arcOn then
				local ux, uy = rotate(x, y, -tilt)
				a *= clamp((arcClearance(ux, uy) - math.max(dw, dh) / 2 - D.Stroke) / D.Clear, 0, 1)
			end
			if a > 0.002 then
				putScaled(drop.Body, frameId, x, y, dw, dh, math.deg(drop.Angle) + tilt, 1 - a, drop.Color, false)
				if math.abs(drop.StrokeT - (1 - a)) > 0.004 then
					drop.StrokeT = 1 - a
					drop.Stroke.Transparency = 1 - a
				end
			end
		end
	end
	-- the frame, for Inspect
	N.K = k
	N.Diamond = w
	N.RingScale = ringScale
	N.RingOpacity = opacity
	N.DotScale = dotScale
	N.Alpha = alpha
	N.Landing = if reduced then 1 else clamp(lt / (L.Stagger * 3 + L.LineTime), 0, 1)
	N.TicksShown = shown
end

-- Writes the instances for this frame. `still`: a UiScreens fade owns the transparencies (they aren't written).
function CrosshairRig.Render(self: Rig, now: number, still: boolean)
	if self._destroyed then
		return
	end
	local root = self._root
	local s = self._s
	s.Now = now
	local visible = self._poseShown and self._visible
	if root.Visible ~= visible then
		root.Visible = visible
	end
	if not visible then
		local new = self._new
		if new ~= nil then
			new.Pending = true -- (2026-10-27, polish) NewCrossHair lands again when it shows (H1 / H10)
		end
		return
	end
	-- (2026-10-27, polish) NewCrossHair: the box's CrosshairStyle = "New", live (turning it on lands it)
	local newOn = newStyleOn(self._crosshair)
	if newOn ~= self._newOn then
		self._newOn = newOn
		local new = self._new
		if new ~= nil then
			new.Pending = true
			new.Clock = nil
		end
	end
	-- the box's size x the HUD's entrance pose x the feedback kick x the ready pop (NewCrossHair: the box's size; H1-H5
	-- are its entrance and kicks)
	local box = self._boxSize or self._crosshair.AbsoluteSize.X -- (2026-10-15) the Settings preview sets its own
	local base = if box > 0 then box / DESIGN else 1
	local ready = (now - s.ReadyAt) / MOTION.ReadyPop
	local readyPop = if ready >= 0 and ready < 1 and not s.Reduced then 1 + MOTION.ReadyPopScale * math.sin(math.pi * ready) else 1
	local scale = if newOn then base else base * self._poseScale * self._kick * readyPop
	if math.abs(self._scale.Scale - scale) > 1e-4 then
		self._scale.Scale = scale
	end
	self._frameId += 1
	local frameId = self._frameId
	local look = self._look -- (2026-10-15, InkShot Settings) the player's colour and stroke
	local color = look.Color:Lerp(LOOK.Hostile, s.Hostile)
	if self._red > 0 then
		color = color:Lerp(LOOK.Red:Lerp(LOOK.White, 0.2), self._red)
	end
	-- (2026-10-16, D22) the hit's colour over everything (white / yellow / red), back over its Fade
	local tintAmount = 0
	if switchOn(self._crosshair, "HitTint") then
		local tint, amount = Sim.tint(s, now)
		if tint ~= nil and amount > 0 then
			color = color:Lerp(tint, amount)
			tintAmount = amount
		end
	end
	self._color = color
	self._tint = tintAmount
	-- (2026-10-16, D23) the soft edge, or the 10-12 navy outline with SoftEdge off
	local soft = switchOn(self._crosshair, "SoftEdge")
	self._soft = soft
	local d: Draw = {
		Frame = frameId,
		Still = still,
		Tilt = s.Tilt,
		K = 1,
		Alpha = 1,
		ArmAlpha = if s.Reloading then MOTION.ReloadAlpha else 1,
		Color = color,
		Back = look.Outline,
		BackT = edgeTransparency(look.OutlineT, soft),
		BackColor = if soft then LOOK.Outline else LOOK.Navy.Outline,
		OW = if soft then LOOK.OutlineWidth else LOOK.Navy.OutlineWidth,
	}
	if newOn then
		drawNew(self, d, now) -- (2026-10-27, polish) every class draws NewCrossHair (D38); no hit ticks
	else
		local spread = s.Gap + s.Pop
		-- a weapon switch: the old style collapses, the new one swings in from wide
		local since = now - s.SwitchAt
		if s.PrevStyle ~= nil and since >= 0 and since < MOTION.SwitchOut then
			local p = since / MOTION.SwitchOut
			local old = table.clone(d)
			old.K = lerp(1, MOTION.SwitchOutScale, p)
			old.Alpha = 1 - p
			local wasLoaded = s.Loaded
			s.Loaded = s.PrevLoaded
			drawStyle(self, s.PrevStyle :: string, old, s.PrevGap, 0)
			s.Loaded = wasLoaded
		end
		local styleDraw = d
		local extra = 0
		local intro = since - MOTION.SwitchOut * 0.5
		if since >= 0 and intro < MOTION.SwitchIn and not s.Reduced then
			local p = clamp(intro / MOTION.SwitchIn, 0, 1)
			styleDraw = table.clone(d)
			styleDraw.Alpha = smooth(p * 1.6)
			styleDraw.Tilt = d.Tilt - MOTION.SwitchTurn * (1 - easeOut(p))
			extra = MOTION.SwitchSpread * (1 - backOut(p))
		end
		drawStyle(self, s.Style, styleDraw, spread + extra, s.Kick)
		drawTicks(self, d)
	end
	self._arcShift = if newOn then NEW.ArcOffset else Vector2.zero -- (2026-10-27, polish) the ink arc's drawn spot (H11)
	applyGaugeStyle(self) -- (2026-10-19, Trythis HUD) the Crosshair box's GaugeStyle, live
	drawGauge(self, d, now)
	drawBubbles(self, d, now, switchOn(self._crosshair, "Bubbles")) -- (2026-10-16, D24)
	-- hide what this frame didn't draw
	for _, part in self._all do
		if part.Used ~= frameId and part.Frame.Visible then
			part.Frame.Visible = false
		end
	end
end

function CrosshairRig.SetVisible(self: Rig, visible: boolean)
	self._visible = visible
end

-- A new round: the state starts over (the style follows the next Step).
function CrosshairRig.Reset(self: Rig)
	local style = self._s.Style
	self._s = Sim.new(style)
	self._gaugeShow = 0
	self._gaugeFraction = 1
	self._gaugeLow = false
	self._red = 0
	self._kick = 1
	-- (2026-10-16, D24) no bubble carries over a respawn
	for _, bubble in self._bubbles do
		bubble.Alive = false
	end
	self._bubbleDue = 1
	self._bubbleClock = nil
	self._bubbleFraction = nil
	self._refillAt = NEVER
	self._tint = 0
	-- (2026-10-19, Trythis HUD) the arc starts over: no ghost, pop, shake or red flash carries over
	self._arcClock = nil
	self._arcFraction = nil
	self._arcGhost = nil
	self._arcGhostHold = NEVER
	self._arcFullAt = NEVER
	self._refusedAt = NEVER
	self._arcPop = 1
	self._arcShake = 0
	-- (2026-10-27, polish) NewCrossHair lands again (H1); no hit, burst or ease carries over
	local new = self._new
	if new ~= nil then
		new.Pending = true
		new.Clock = nil
		new.HitAt, new.HeadAt, new.KillAt, new.BurstAt = NEVER, NEVER, NEVER, NEVER
		for _, burst in new.Bursts do
			burst.Alive = false
		end
		for _, drop in new.Drops do
			drop.Alive = false
		end
	end
end

function CrosshairRig.Inspect(self: Rig): { [string]: any }
	local s = self._s
	local alive = 0
	for _, bubble in self._bubbles do
		if bubble.Alive then
			alive += 1
		end
	end
	local clock = self._bubbleClock
	local refilling = clock ~= nil and clock - self._refillAt < BUBBLES.RiseHold
	-- (2026-10-27, polish) NewCrossHair at the last Render (nil when the box isn't New): the spread factor, the diamond
	-- (0..1), the ring's scale and opacity, the lines (upright centres in design px, their own factor, length, alpha)
	local newView: { [string]: any }? = nil
	local new = self._new
	if self._newOn and new ~= nil then
		local lines = {}
		for index, key in NEW_LINES do
			table.insert(lines, {
				Name = key,
				X = new.LineX[index],
				Y = new.LineY[index],
				K = new.LineK[index],
				Length = new.LineLength[index],
				Alpha = new.LineAlpha[index],
			})
		end
		local bursts, drops = 0, 0
		for _, burst in new.Bursts do
			if burst.Alive then
				bursts += 1
			end
		end
		for _, drop in new.Drops do
			if drop.Alive then
				drops += 1
			end
		end
		newView = {
			On = true,
			K = new.K,
			Diamond = new.Diamond,
			Ring = new.RingScale,
			RingOpacity = new.RingOpacity,
			Dot = new.DotScale,
			Alpha = new.Alpha,
			Aim = new.Aim,
			Rest = new.Rest,
			Lines = lines,
			Land = new.Landing,
			LandAt = new.LandAt,
			Ticks = new.TicksShown,
			Bursts = bursts,
			Drops = drops,
			ArcOffset = NEW.ArcOffset,
		}
	end
	return {
		Style = s.Style,
		WeaponId = s.WeaponId,
		Tilt = s.Tilt,
		Side = s.Side,
		Squid = s.Squid,
		Arms = Sim.arms(s),
		Charge = s.Charge,
		Hostile = s.Hostile,
		Loaded = s.Loaded,
		Visible = self._poseShown and self._visible and not self._destroyed,
		Scale = self._scale.Scale,
		Gauge = {
			Color = self._gaugeColor,
			Fraction = self._gaugeFraction,
			Alpha = smooth(self._gaugeShow),
			Low = self._gaugeLow,
			Shown = self._gaugeShow > 0.001,
			Style = if self._arcOn then "Arc" else "Pill", -- (2026-10-19, Trythis HUD)
		},
		-- (2026-10-19, Trythis HUD) the ink arc's state at the last Render (nil on a pill gauge)
		Arc = if self._arcOn
			then {
				Fraction = self._gaugeFraction,
				Ghost = if self._arcGhost ~= nil then self._arcGhost else self._gaugeFraction,
				Shake = self._arcShake,
				Pop = self._arcPop,
				Tilt = self._arcTilt,
				Shining = self._arcShining,
				Red = self._arcRed,
				Meniscus = self._arcMeniscus,
				Length = ARC_LEN,
				Offset = self._arcShift, -- (2026-10-27, polish) New.ArcOffset on a NewCrossHair frame
			}
			else nil,
		New = newView, -- (2026-10-27, polish)
		Look = table.clone(self._look), -- (2026-10-15, InkShot Settings)
		Root = self._root,
		-- (2026-10-16, GameplayHUDNew) the colour drawn (hit tint included), the tint, the edge, the bubbles
		Color = self._color,
		Tint = { Kind = s.TintKind, Amount = self._tint },
		SoftEdge = self._soft,
		Bubbles = alive,
		BubblesMade = self._bubblesMade,
		Refilling = refilling,
	}
end

function CrosshairRig.Destroy(self: Rig)
	if self._destroyed then
		return
	end
	self._destroyed = true
	if self._settingsConnection ~= nil then
		pcall(function()
			self._settingsConnection:Disconnect()
		end)
		self._settingsConnection = nil
	end
	self._root:Destroy()
end

return CrosshairRig
