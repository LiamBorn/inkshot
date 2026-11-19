--!strict
--[[
	DripMath — pure geometry of the UiFx drip animation (unit-tested).

	A drip is an ImageLabel named Drip, Drip1, Drip2 or Drip3 (any "Drip<digits>") behind a button's (or a
	panel's) art. Its authored rect is the SHOWN shape. To make it run DOWN, it is re-expressed top-anchored
	(same rect, AnchorPoint.Y = 0) and only its height changes:
	  stretch 0      HIDDEN: zero height at its top edge, which sits behind the art (nothing is drawn)
	  0 < s < 1      pulled back up behind the art
	  1              the authored shape
	  > 1            longer than authored (the drop runs past it)
	Buttons rest HIDDEN (wave H user requirement 2026-10-04, Chat 33): hover / gamepad selection grow the
	drips out into the authored shape (with a small overshoot), leaving retracts them, a click pulls them
	up and drips them down fast past the authored length, a touch press drips them down fast. Panels rest
	on the authored shape (Intro oozes them in from short).
	Style "Ooze" (a button's DripStyle attribute / option; the lobby plates' droplets, 2026-10-05): the drips
	rest on the authored shape and, while hovered / selected, drip like a hanging drop (DripMath.Ooze).
	Owner: Chat 30 (rest-hidden buttons: Chat 33; Ooze: the lobby plate drips).
]]

export type Pose = { Position: UDim2, Size: UDim2, AnchorPoint: Vector2 }

export type Kind = "Overshoot" | "Drop" | "Pull" | "Intro"

export type Style = "Run" | "Ooze" -- Run: the kit default (see above); Ooze: see DripMath.Ooze

local DripMath = {}

DripMath.Hidden = 0 -- the rest of a button's drips
DripMath.Shown = 1 -- the authored shape

-- Stretch per kind (index 1.. gives each drip of a button its own length, so they never move as one).
DripMath.Stretch = table.freeze({
	Overshoot = { 1.1, 1.16, 1.12, 1.18 }, -- appearing: runs a little past the authored shape, then settles
	Drop = { 1.3, 1.42, 1.36, 1.46 }, -- click / touch press: drips down fast past the authored length
	Pull = { 0.3, 0.36, 0.33, 0.38 }, -- click: pulled back up first
	Intro = { 0.35, 0.4, 0.3, 0.45 }, -- a panel appearing: oozes from short to the authored shape
})

function DripMath.isDripName(name: string): boolean
	return string.match(name, "^Drip%d*$") ~= nil
end

-- Drip order inside one button: "Drip" first, then by number.
function DripMath.order(name: string): number
	local digits = string.match(name, "^Drip(%d*)$")
	if digits == nil then
		return math.huge
	end
	return if digits == "" then 0 else (tonumber(digits) or math.huge)
end

function DripMath.stretchFor(kind: Kind, index: number): number
	local list = DripMath.Stretch[kind]
	if list == nil then
		error(string.format("DripMath.stretchFor: unknown kind %s", tostring(kind)), 2)
	end
	local i = ((math.max(1, math.floor(index)) - 1) % #list) + 1
	return list[i]
end

-- True when a stretch draws nothing (the hidden rest of a button's drip).
function DripMath.isHidden(stretch: number): boolean
	return not (stretch > 1e-3)
end

-- The same rect with AnchorPoint.Y = 0 (top edge kept), X anchor unchanged.
function DripMath.topAnchored(rest: Pose): Pose
	local anchor = rest.AnchorPoint
	local p, s = rest.Position, rest.Size
	return {
		Position = UDim2.new(
			p.X.Scale,
			p.X.Offset,
			p.Y.Scale - anchor.Y * s.Y.Scale,
			math.round(p.Y.Offset - anchor.Y * s.Y.Offset)
		),
		Size = s,
		AnchorPoint = Vector2.new(anchor.X, 0),
	}
end

-- The top-anchored pose with its height multiplied by `stretch` (width and top unchanged). A hidden
-- stretch is exactly zero height (scale and offset), so no sliver shows at any resolution.
function DripMath.stretched(rest: Pose, stretch: number): Pose
	local top = DripMath.topAnchored(rest)
	local s = top.Size
	local k = if stretch == stretch and stretch >= 0 then stretch else 1
	local height = if DripMath.isHidden(k) then UDim.new(0, 0) else UDim.new(s.Y.Scale * k, math.round(s.Y.Offset * k))
	return {
		Position = top.Position,
		Size = UDim2.new(s.X, height),
		AnchorPoint = top.AnchorPoint,
	}
end

-- Bottom edge (scale part, relative to the button) of a pose: where the drop hangs.
function DripMath.bottomScale(pose: Pose): number
	return pose.Position.Y.Scale + (1 - pose.AnchorPoint.Y) * pose.Size.Y.Scale
end

-- "Ooze" for that exact value, else "Run" (the kit default): attribute values are untrusted.
function DripMath.styleOf(value: any): Style
	return if value == "Ooze" then "Ooze" else "Run"
end

--[[
	Ooze: while its button is hovered / selected a drip hangs like a drop of ink (the user's reference
	video, 2026-10-05): it runs slowly down past the authored length (Run, Sine Out: quick start, slowing
	at the bottom), hangs there (Hang), is pulled back up a little shorter than authored (Pull, Sine In:
	slow start, snapping up), rests (Rest), and runs down again: one cycle every ~3.9 s. Its first run
	starts at once from wherever the drip is (normally the authored shape). Each drip has its own lengths
	and a small Delay, so the drips of one button never move as one.
]]
DripMath.Ooze = table.freeze({
	Run = 1.3, -- seconds
	Hang = 0.4,
	Pull = 0.8,
	Rest = 1.4,
	Long = table.freeze({ 1.5, 1.62, 1.56, 1.66 }), -- stretch at the bottom of a run, per drip index
	Short = table.freeze({ 0.72, 0.68, 0.7, 0.66 }), -- stretch when pulled back up
	Delay = table.freeze({ 0, 0.35, 0.2, 0.5 }), -- seconds before a drip's first run
})

-- Seconds of one ooze cycle (run, hang, pull, rest).
function DripMath.oozePeriod(): number
	local ooze = DripMath.Ooze
	return ooze.Run + ooze.Hang + ooze.Pull + ooze.Rest
end

-- The stretch of drip `index`, `t` seconds after its button started oozing; its first run starts from
-- `from` (default: the authored shape).
function DripMath.oozeStretch(t: number, index: number, from: number?): number
	local ooze = DripMath.Ooze
	local i = ((math.max(1, math.floor(index)) - 1) % #ooze.Long) + 1
	local long, short = ooze.Long[i], ooze.Short[i]
	local start = if from ~= nil and from == from then from else DripMath.Shown
	local elapsed = t - ooze.Delay[i]
	if not (elapsed > 0) then
		return start
	end
	local period = DripMath.oozePeriod()
	local cycle = math.floor(elapsed / period)
	local phase = elapsed - cycle * period
	local top = if cycle == 0 then start else short
	if phase < ooze.Run then
		return top + (long - top) * math.sin(phase / ooze.Run * math.pi / 2)
	end
	phase -= ooze.Run
	if phase < ooze.Hang then
		return long
	end
	phase -= ooze.Hang
	if phase < ooze.Pull then
		return long + (short - long) * (1 - math.cos(phase / ooze.Pull * math.pi / 2))
	end
	return short
end

return DripMath
