--!strict
--[[
	VoterIcons — where the voters' avatar icons sit on a map card of the vote (Chat 38, user request
	2026-10-04). Pure: no Instances.

	Each voter's icon goes to a RANDOM spot in the card's free area: fully inside the card (with a margin),
	never over the map name or the vote count (blocked rects), and not on top of the other icons as far as
	the space allows — a few random candidates are tried and the one farthest from the others is kept.
	Positions are random per client (nothing is synced). The local player re-rolls their own icon by
	clicking their card again, at most once per Cooldown seconds (responsive, never jittery).
	Units: card scale (0..1 on both axes); an icon's size in card units is (height / card aspect, height).

		VoterIcons.place(random, size, bounds, blocked, others, tries?) -> Vector2   (the icon's centre)
		VoterIcons.rectOf(centre, size) -> Rect      VoterIcons.intersects(a, b) -> boolean
		VoterIcons.inside(rect, bounds) -> boolean   VoterIcons.canReroll(lastAt, now) -> boolean
		VoterIcons.sizeFor(cardAspect) -> Vector2    VoterIcons.bounds(margin?) -> Rect
]]

export type Rect = { X0: number, Y0: number, X1: number, Y1: number }

local VoterIcons = {}

VoterIcons.Cooldown = 0.3 -- seconds between two re-rolls of the local player's icon
VoterIcons.Tries = 40 -- random candidates per placement (the farthest from the others wins)
VoterIcons.Height = 0.46 -- icon height as a share of the card height
VoterIcons.Margin = 0.035 -- card edge margin (card units)
VoterIcons.MaxPerCard = 12

function VoterIcons.rectOf(centre: Vector2, size: Vector2): Rect
	return {
		X0 = centre.X - size.X / 2,
		Y0 = centre.Y - size.Y / 2,
		X1 = centre.X + size.X / 2,
		Y1 = centre.Y + size.Y / 2,
	}
end

function VoterIcons.intersects(a: Rect, b: Rect): boolean
	return a.X0 < b.X1 and b.X0 < a.X1 and a.Y0 < b.Y1 and b.Y0 < a.Y1
end

function VoterIcons.inside(rect: Rect, bounds: Rect): boolean
	local eps = 1e-6
	return rect.X0 >= bounds.X0 - eps and rect.Y0 >= bounds.Y0 - eps and rect.X1 <= bounds.X1 + eps and rect.Y1 <= bounds.Y1 + eps
end

-- An icon's size in card units for a card `aspect` (width / height) wide.
function VoterIcons.sizeFor(aspect: number): Vector2
	local ratio = if aspect == aspect and aspect > 0.1 then aspect else 2.75
	return Vector2.new(VoterIcons.Height / ratio, VoterIcons.Height)
end

function VoterIcons.bounds(margin: number?): Rect
	local m = margin or VoterIcons.Margin
	return { X0 = m, Y0 = m, X1 = 1 - m, Y1 = 1 - m }
end

local function overlapArea(a: Rect, b: Rect): number
	local w = math.min(a.X1, b.X1) - math.max(a.X0, b.X0)
	local h = math.min(a.Y1, b.Y1) - math.max(a.Y0, b.Y0)
	if w <= 0 or h <= 0 then
		return 0
	end
	return w * h
end

--[[
	A random centre for an icon of `size` inside `bounds`, off every `blocked` rect, as far as possible from
	the `others` (icon centres already on the card). Candidates that touch a blocked rect lose to any that
	do not; among clean ones the largest distance to the nearest other icon wins. Always inside `bounds`
	(an icon larger than the bounds is centred in them).
]]
function VoterIcons.place(random: Random, size: Vector2, bounds: Rect, blocked: { Rect }, others: { Vector2 }, tries: number?): Vector2
	local minX, maxX = bounds.X0 + size.X / 2, bounds.X1 - size.X / 2
	local minY, maxY = bounds.Y0 + size.Y / 2, bounds.Y1 - size.Y / 2
	if minX > maxX then
		minX = (bounds.X0 + bounds.X1) / 2
		maxX = minX
	end
	if minY > maxY then
		minY = (bounds.Y0 + bounds.Y1) / 2
		maxY = minY
	end
	local best: Vector2? = nil
	local bestBlocked = math.huge
	local bestScore = -math.huge
	local count = math.max(1, tries or VoterIcons.Tries)
	local attempt = 0
	while attempt < count or (bestBlocked > 0 and attempt < count * 4) do
		attempt += 1
		local centre = Vector2.new(minX + (maxX - minX) * random:NextNumber(), minY + (maxY - minY) * random:NextNumber())
		local rect = VoterIcons.rectOf(centre, size)
		local hit = 0
		for _, area in blocked do
			hit += overlapArea(rect, area)
		end
		-- distance to the nearest other icon, in icon sizes (x and y weighted by the icon's own size)
		local nearest = math.huge
		for _, other in others do
			local dx = (centre.X - other.X) / math.max(size.X, 1e-6)
			local dy = (centre.Y - other.Y) / math.max(size.Y, 1e-6)
			nearest = math.min(nearest, math.sqrt(dx * dx + dy * dy))
		end
		local score = if nearest == math.huge then random:NextNumber() else nearest
		if hit < bestBlocked - 1e-9 or (math.abs(hit - bestBlocked) <= 1e-9 and score > bestScore) then
			best = centre
			bestBlocked = hit
			bestScore = score
		end
	end
	return best :: Vector2
end

-- The local player's re-roll: allowed once Cooldown seconds passed since the last one.
function VoterIcons.canReroll(lastAt: number?, now: number): boolean
	return lastAt == nil or now - lastAt >= VoterIcons.Cooldown
end

return VoterIcons
