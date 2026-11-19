--!strict
--[[
	FinalMotion — the numbers and pure curves of SplattedScreenV2's "Final" mode (DeathScreenFinal, 2026-10-21).
	Plan: reference/deathscreen_final/PLAN.md §6-§7 (D3, D5, D8, D9, M5-M14); contract:
	reference/deathscreen_final/build/CONTRACT.md. The approved videos are rendered from
	reference/deathscreen_final/preview/src/ds.js; every curve here is that file's, line for line (named after it).
	Pure: no Instances. Times are real seconds unless marked "plan s" (InkSplat.TimeScale); px are design px of the
	1920 x 1080 frame.

	FinalMotion.wiggle(t, landed, impacts?) -> Wiggle    M13 (ds.js splatWiggle): the splat's jelly wiggle
	FinalMotion.waveAt(edge, along, t, wave?) -> px      M14 (ds.js waveAt): the border's inner edge at a point
	FinalMotion.waveEase(t, wave?) -> 0..1               M14: the wave eases in once the slam has settled
	FinalMotion.stripOffset(edge, along, depth, t, wave?) -> px   M14: one strip's move (still where strip groups meet)
	FinalMotion.stretch(depth, offset) -> factor         M14: a strip's length for its slime to move by `offset`
	FinalMotion.fillFor(diedAt, readyAt?, serverNow, fallback) -> 0..1   D3: SPAWN's lime fill while it waits
	FinalMotion.lockUntil(info) -> number?               D9: LOBBY's combat lock end (server time), nil = none
	FinalMotion.hover(record, now, from?) -> 0..1        M8 (ds.js hoverAmount): how hovered a button is
	FinalMotion.shake(age) -> px                         M11: the refused LOBBY press's shake
	FinalMotion.keyLine(key?) -> string                  D5 / D8: "[" .. key .. "]", "" for no key (touch)
	FinalMotion.tone(tone?) -> "busy" | "refused" | ""   SetLeave's tone (LobbyLeave.label's "Busy" / "Refused")
]]

local FinalMotion = {}

local DESIGN_W, DESIGN_H = 1920, 1080

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function scaled(colors: { Color3 }, k: number): { Color3 }
	local out = {}
	for index, color in colors do
		out[index] = Color3.new(color.R * k, color.G * k, color.B * k)
	end
	return table.freeze(out)
end

-- LOBBY lands 0.12 s after SPAWN (plan s 0.53 = 2.12 s), the same landing turning in from the other side (M5)
FinalMotion.LobbyEnter = 0.53
FinalMotion.Well = table.freeze({ From = 0.6, Peak = 1.04, Hit = 0.1, Settle = 0.14, Turn = 8 }) -- V1's SPLAT_WELL
FinalMotion.GooLobbyDelay = 0.12 -- the Goo style: LOBBY fades in this much after SPAWN

-- the faces (UIGradient keypoints, top / middle / bottom)
FinalMotion.Lime = table.freeze({ rgb(225, 255, 152), rgb(175, 255, 0), rgb(114, 204, 0) })
FinalMotion.Dark = 0.42 -- (D3) SPAWN waits dark: the lime x 0.42 (ds.js DARK_LIME), a lime Fill growing over it
FinalMotion.DarkLime = scaled(FinalMotion.Lime, FinalMotion.Dark)
FinalMotion.LobbyFace = table.freeze({ rgb(255, 255, 255), rgb(150, 150, 150), rgb(85, 85, 85) })
FinalMotion.Locked = 0.62 -- (D9) LOBBY during the combat lock: its face x 0.62
FinalMotion.LockedFace = scaled(FinalMotion.LobbyFace, FinalMotion.Locked)
FinalMotion.Blend = 0.15 -- s: dark -> lime at the ready time; locked -> lit at the lock's end
FinalMotion.LobbyPop = 1.08 -- the lock ends: a pop at full speed

-- extra transparency while waiting: SPAWN's word 75 %, its key line 60 %; LOBBY locked: word 60 %, key line 45 %
FinalMotion.Dim = table.freeze({ SpawnWord = 0.25, SpawnKey = 0.4, LobbyWord = 0.4, LobbyKey = 0.55 })

-- M8: hover (or a held press): x1.05, 3 px up, the word yellow (the lobby's hovered title); LOBBY's face +18 % white
FinalMotion.Hover = table.freeze({ Grow = 0.05, Lift = 3, In = 0.1, Out = 0.12, White = 0.18, Yellow = rgb(255, 226, 64) })
-- M9 / M10: a press flashes the face white
FinalMotion.Flash = table.freeze({ Amount = 0.6, Time = 0.3 })
FinalMotion.KeyFade = 0.3 -- s: SPAWN's key line fades once the respawn is asked for or under way (M9)
-- M11: a refused LOBBY press: a shake, the error cue, the reason in red on the key line for 2 s
FinalMotion.Refused = table.freeze({ Color = rgb(255, 90, 90), Hold = 2, Shake = 6, ShakeHz = 12, ShakeTime = 0.3 })
FinalMotion.Back = 0.15 -- s: SPAWN fades back in when a leave is refused after it dried away

FinalMotion.Texts = table.freeze({
	Spawn = "SPAWN",
	Spawning = "SPAWNING...",
	Lobby = "LOBBY",
	Leaving = "LEAVING...",
	InCombat = "IN COMBAT", -- a press during the combat lock (nothing is sent)
	CantNow = "Can't now", -- the request couldn't be sent
})

-- M13 (2026-10-21, user: "Make the splat have like a wiggle animation effect"): once the splat has landed it squashes
-- and stretches like jelly (x and y in opposite phase, a second faster wave on top) and sways; something hitting the
-- card (SPAWN lighting up, a press, a refused LOBBY press) adds a bigger damped wobble; its droplet bobs.
FinalMotion.Wiggle = table.freeze({
	Squash = 0.034, -- +-3.4 %
	Hz = 1.25,
	Sway = 2, -- degrees
	SwayHz = 0.6,
	In = 0.4, -- s to ease in once the splat has landed
	Burst = 0.09, -- an impact: +-9 % at 3.2 a second, gone in about 0.8 s
	BurstHz = 3.2,
	BurstDamp = 5.5,
	BurstTurn = 3.2,
	BurstLife = 1.2, -- s an impact is counted
	Drop = 4, -- px the droplet bobs
	DropHz = 0.9,
})

-- M14 (2026-10-21, user: "Have the border have like a constant motion wave effect as well as keeping the
-- dripping"): the defaults of the template's Border.Wave attributes. Reach: px a strip runs in from its screen edge;
-- Taper: px over which the side strips' wave eases out toward the top / bottom bands (stripOffset).
FinalMotion.Wave = table.freeze({ Amp = 10, L1 = 760, T1 = 2.6, L2 = 430, T2 = 3.7, From = 0.62, In = 0.5, Reach = 240, Taper = 100 })
FinalMotion.Edges = table.freeze({ Top = 0, Right = 1, Bottom = 2, Left = 3 } :: { [string]: number })

export type Wiggle = { SX: number, SY: number, Rotation: number, DX: number, DY: number, Squash: number, Running: boolean }
export type Wave = { Amp: number, L1: number, T1: number, L2: number, T2: number, From: number, In: number, Reach: number, Taper: number }
export type Hover = { Hot: boolean, Since: number, LeftAt: number? }

local STILL: Wiggle = table.freeze({ SX = 1, SY = 1, Rotation = 0, DX = 0, DY = 0, Squash = 0, Running = false })
FinalMotion.Still = STILL

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- M13 `t` s after the splat, which landed at `landed` (1.64 s); `impacts` = their times in s after the splat (only
-- those after the landing count, each for BurstLife s).
function FinalMotion.wiggle(t: number, landed: number, impacts: { number }?): Wiggle
	local w = FinalMotion.Wiggle
	local k = math.clamp((t - landed) / w.In, 0, 1)
	if k <= 0 then
		return STILL
	end
	local e = smooth(k)
	local wave = (math.sin(2 * math.pi * w.Hz * t) + 0.35 * math.sin(2 * math.pi * w.Hz * 2.1 * t + 1.3)) / 1.35
	local squash = w.Squash * e * wave
	local turn = w.Sway * e * math.sin(2 * math.pi * w.SwayHz * t + 0.7)
	for _, at in impacts or {} do
		local age = t - at
		if age > 0 and age <= w.BurstLife and at >= landed then
			local decay = math.exp(-w.BurstDamp * age)
			squash += w.Burst * decay * math.sin(2 * math.pi * w.BurstHz * age)
			turn += w.BurstTurn * decay * math.sin(2 * math.pi * w.BurstHz * 0.5 * age)
		end
	end
	return {
		SX = 1 + squash,
		SY = 1 - squash,
		Rotation = turn,
		DX = 1.2 * e * math.cos(2 * math.pi * w.DropHz * 0.8 * t + 0.4),
		DY = w.Drop * e * math.sin(2 * math.pi * w.DropHz * t + 2),
		Squash = squash,
		Running = true,
	}
end

-- M14: the slime's inner edge offset (px, + = further in) at `along` px on `edge` (0 top, 1 right, 2 bottom, 3 left;
-- along = x on the top / bottom, y on the sides) `t` s after the splat. Waves travel clockwise around the frame (a
-- smaller ripple runs the other way) and fade to nothing in the corners.
function FinalMotion.waveAt(edge: number, along: number, t: number, wave: Wave?): number
	local w = wave or FinalMotion.Wave
	local length = if edge % 2 == 0 then DESIGN_W else DESIGN_H
	local s = if edge == 0
		then along
		elseif edge == 1 then DESIGN_W + along
		elseif edge == 2 then DESIGN_W + DESIGN_H + (DESIGN_W - along)
		else 2 * DESIGN_W + DESIGN_H + (DESIGN_H - along)
	local envelope = math.max(0, math.sin(math.pi * math.clamp(along / length, 0, 1))) ^ 0.8
	return w.Amp
		* envelope
		* (0.65 * math.sin(2 * math.pi * (s / w.L1 - t / w.T1)) + 0.35 * math.sin(2 * math.pi * (s / w.L2 + t / w.T2) + 1.7))
end

-- M14: 0 until the slam has settled (From), then eased in over In s.
function FinalMotion.waveEase(t: number, wave: Wave?): number
	local w = wave or FinalMotion.Wave
	if w.In <= 0 then
		return if t >= w.From then 1 else 0
	end
	return smooth(math.clamp((t - w.From) / w.In, 0, 1))
end

-- M14: how far the slime's inner edge moves in one strip (px, + = further in): the wave at its place, except that the
-- strip groups always meet without a gap or a step (the plan: "the seams between the strip groups stay still") -- a
-- strip whose slime runs to its far end (a corner pool, Depth >= Reach) stays put, and the side strips ease to
-- nothing within Taper px of the top / bottom bands.
function FinalMotion.stripOffset(edge: number, along: number, depth: number, t: number, wave: Wave?): number
	local w = wave or FinalMotion.Wave
	if depth >= w.Reach - 0.5 then
		return 0
	end
	local offset = FinalMotion.waveAt(edge, along, t, w)
	if edge % 2 == 1 and w.Taper > 0 then
		local k = math.min(math.clamp((along - w.Reach) / w.Taper, 0, 1), math.clamp((DESIGN_H - w.Reach - along) / w.Taper, 0, 1))
		offset *= smooth(k)
	end
	return offset
end

-- M14: the length factor of a strip (anchored at its screen edge) whose slime runs `depth` px in, so that its inner
-- edge moves by `offset` px.
function FinalMotion.stretch(depth: number, offset: number): number
	return 1 + offset / math.max(depth, 1)
end

-- D3: SPAWN's fill (0..1) at server time `serverNow`: the time since the splat over the wait (full at the ready time;
-- `fallback` s after the splat without a ready time).
function FinalMotion.fillFor(diedAt: number, readyAt: number?, serverNow: number, fallback: number): number
	local target = if readyAt ~= nil then readyAt else diedAt + fallback
	local span = target - diedAt
	if span <= 0 then
		return 1
	end
	return math.clamp((serverNow - diedAt) / span, 0, 1)
end

-- D9: when LOBBY's combat lock ends (DeathInfo.LobbyLockUntil, server time); nil when there is none (absent, not a
-- number, or not after the splat: LOBBY lands lit).
function FinalMotion.lockUntil(info: { DiedAt: number, LobbyLockUntil: number? }): number?
	local at = info.LobbyLockUntil
	if type(at) ~= "number" or at ~= at or at <= info.DiedAt then
		return nil
	end
	return at
end

-- M8: 0..1, up in Hover.In s, down in Hover.Out s; a hover that started before `from` (the ready time, the lock's
-- end) counts from then.
function FinalMotion.hover(record: Hover, now: number, from: number?): number
	if not record.Hot and record.LeftAt == nil then
		return 0
	end
	local h = FinalMotion.Hover
	local since = math.max(record.Since, from or -math.huge)
	if record.Hot then
		return math.clamp((now - since) / h.In, 0, 1)
	end
	local leftAt = record.LeftAt :: number
	if now < leftAt then
		return 0 -- a clock that started over (a new death on a fresh Step clock): long gone
	end
	local reached = math.clamp((leftAt - since) / h.In, 0, 1)
	return reached * (1 - math.clamp((now - leftAt) / h.Out, 0, 1))
end

-- M11: the refused press's sideways shake, `age` s after it (+-6 px at 12 Hz, gone in 0.3 s).
function FinalMotion.shake(age: number): number
	local r = FinalMotion.Refused
	if age < 0 or age >= r.ShakeTime then
		return 0
	end
	return r.Shake * math.sin(2 * math.pi * r.ShakeHz * age) * (1 - age / r.ShakeTime)
end

-- D5 / D8: a key line ("[SPACE]", "[L]", "[Y]"); "" for no key (touch).
function FinalMotion.keyLine(key: string?): string
	if type(key) ~= "string" or key == "" then
		return ""
	end
	return "[" .. key .. "]"
end

-- SetLeave's tone: LobbyLeave.label gives "Idle" / "Busy" / "Refused"; any case is accepted.
function FinalMotion.tone(tone: string?): string
	local lower = if type(tone) == "string" then string.lower(tone) else ""
	return if lower == "busy" or lower == "refused" then lower else ""
end

return table.freeze(FinalMotion)
