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
	Owner: Chat 30 (rest-hidden buttons: Chat 33).
]]

export type Pose = { Position: UDim2, Size: UDim2, AnchorPoint: Vector2 }

export type Kind = "Overshoot" | "Drop" | "Pull" | "Intro"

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

return DripMath
