--!strict
--[[
	VoterField — the voters' splats on the map-vote cards (Map Voting build, mv-screen, 2026-10-22; reference/map_voting/
	PLAN.md §10 V1–V8 + B3b / B4, §16 D8; build/CONTRACT.md; record build/mv-screen/CHANGES.md). Pure (no Instances):
	MapVotingScreenV2 draws what it says. A port of the mock-up's VoteScript.sim (reference/map_voting/preview/src/
	vote.js, the same numbers), made incremental: the binder hands it the ballots every frame (Sync) and steps it (Step).

	Every voter is a soft circle (radius 25 card px x its crowd size) on the card they voted for. The circles push apart,
	wander slowly (at most 10 px/s across, 6 px/s up and down) and stay in the card's top two-thirds and off the mode tag,
	so the map name and the tag stay readable (V3). A new ballot lands on the free spot farthest from the others (28
	random tries; near the middle of an empty card). A changed ballot flies to its new card on a 70 px arc in 0.42 s (B4);
	a voter who leaves dries away (kept Linger s, still pushing). A crowd shrinks (D8): up to 5 voters full size, 6–8 at
	0.86, 9–12 at 0.74; over Cap (12) the card shows Cap - 1 splats and a "+N" splat for the rest (the local player always
	keeps a splat). Physics runs in fixed 1/120 s sub-steps, so a recording or a spec steps it the same way every time;
	every random draw comes from the injected Random (one per client: placements are not synced, V8).

	Units: card px = the unscaled 393 x 210 design card (0, 0 = its top-left). Board px = the 1920 x 1080 design board,
	where card i's top-left is Rects[i].X / Y and one card px is Rects[i].Scale board px (only flights use board px).

	  VoterField.new(options?) -> Field     options { Cards, Rects, Size, Random, Cap, Me, Tag, Clock }
	  field:SetRects(rects)   field:SetMe(userId?)   field:SetCards(count)
	  field:Sync(cards, quiet?) -> { Event }  cards[i] = the UserIds on card i, oldest ballot first; quiet = they were
	                                          there already (a late join, a reopen): placed at rest, no events
	  field:Step(dt)   field:Settle(seconds)   field:Hop(userId)   field:Clear()
	  field:Get(userId) -> Voter?   field:List() -> { Voter }   field:Plus(card) -> number   field:Count(card) -> number
	  field:Shown(card) -> number   field:BoardPosition(voter) -> Vector2   field:Flying(voter) -> number? (0..1)
	  VoterField.crowdScale(count) -> number    VoterField.region(scale, size?) -> Box    VoterField.Defaults
]]

export type Box = { X0: number, Y0: number, X1: number, Y1: number }
export type Rect = { X: number, Y: number, Scale: number }
export type Flight = { From: Vector2, To: Vector2, FromCard: number, At: number, Duration: number }

export type Voter = {
	UserId: number,
	Card: number, -- the card it is on (during a flight: the card it flies to)
	X: number, -- card px on Card (during a flight: where it lands)
	Y: number,
	VX: number, -- card px / s
	VY: number,
	Scale: number, -- the crowd size it heads for (1 / 0.86 / 0.74)
	Size: number, -- the size now (eases toward Scale)
	P1: number, -- wander phases (radians)
	P2: number,
	Wobble: number, -- a phase for the drawn ±6° wobble
	Sign: number, -- ±1: the side its splat turns in from
	Beat: number, -- 0..6: its place in the winner's bounce (R3)
	Order: number, -- arrival order (draw order)
	ArrivedAt: number, -- Clock when it landed on the field
	Quiet: boolean, -- it was there already (no splat-on)
	Flight: Flight?,
	LandedAt: number?, -- the end of its last flight
	LeftAt: number?, -- it dries away from here
	HopAt: number?, -- B3b: the local player pressed their own card
}

export type Event = { Kind: string, UserId: number, Card: number, From: number? } -- Kind "Arrive" | "Move" | "Leave"

export type Options = {
	Cards: number?,
	Rects: { Rect }?,
	Size: Vector2?,
	Random: Random?,
	Cap: number?,
	Me: number?,
	Tag: Box?,
	Clock: number?,
}

local DEFAULTS = table.freeze({
	Size = Vector2.new(393, 210), -- the design card
	Radius = 25, -- a splat's soft circle at full size (card px)
	Cap = 12, -- splats per card before the "+N" splat (D8)
	Step = 1 / 120, -- physics sub-step (s)
	Tries = 28, -- random candidates for an arrival spot
	Tag = table.freeze({ X0 = 6, Y0 = 4, X1 = 86, Y1 = 40 }) :: Box, -- the mode tag (card px), as the mock-up keeps off it
	TagReach = Vector2.new(34, 30), -- arrivals avoid the tag by this much more (the mock-up: x < 120, y < 70)
	TagPenalty = 400,
	Top = 0.66, -- voters stay in the card's top two-thirds (the map name below)
	Edge = 8, -- card px from the card's sides
	TopEdge = 2, -- card px from the card's top
	WanderX = 10, -- px / s
	WanderY = 6,
	WanderRateX = 0.55, -- radians / s
	WanderRateY = 0.8,
	Follow = 1.6, -- how fast a voter follows its wander (per s)
	Push = 26, -- soft-circle push
	TagPush = 50,
	Wall = 40,
	Damping = 2.2, -- per s
	MaxSpeed = 60, -- px / s
	FlightTime = 0.42, -- s (B4)
	Arc = 70, -- board px a changed ballot rises on its way (B4)
	Linger = 0.5, -- s a leaver stays (drying, still pushing) before it goes
	SizeEase = 0.12, -- s: crowd size changes ease in
})

local VoterField = {}
VoterField.__index = VoterField
VoterField.Defaults = DEFAULTS

type Fields = {
	Clock: number,
	_sim: number, -- physics time (whole sub-steps)
	_cards: number,
	_rects: { Rect },
	_size: Vector2,
	_random: Random,
	_cap: number,
	_me: number?,
	_tag: Box,
	_live: { Voter },
	_byId: { [number]: Voter },
	_plus: { [number]: number },
	_counts: { [number]: number },
	_order: number,
}

export type Field = typeof(setmetatable({} :: Fields, VoterField))

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function inOutCubic(u: number): number
	local x = math.clamp(u, 0, 1)
	return if x < 0.5 then 4 * x * x * x else 1 - (-2 * x + 2) ^ 3 / 2
end

-- The size a voter's splat takes on a card holding `count` splats (D8).
function VoterField.crowdScale(count: number): number
	if count <= 5 then
		return 1
	elseif count <= 8 then
		return 0.86
	end
	return 0.74
end

-- Where a splat's centre may go on a card (card px), for a splat at `scale`.
function VoterField.region(scale: number, size: Vector2?): Box
	local card = size or DEFAULTS.Size
	local r = DEFAULTS.Radius * scale
	return {
		X0 = r + DEFAULTS.Edge,
		X1 = card.X - r - DEFAULTS.Edge,
		Y0 = r + DEFAULTS.TopEdge,
		Y1 = card.Y * DEFAULTS.Top,
	}
end

local function defaultRects(count: number): { Rect }
	local rects: { Rect } = {}
	for index = 1, count do
		table.insert(rects, { X = (index - 1) * 409, Y = 0, Scale = 1 })
	end
	return rects
end

function VoterField.new(options: Options?): Field
	local o: Options = options or {}
	local cards = math.max(1, math.floor(o.Cards or (if o.Rects ~= nil then #(o.Rects :: { Rect }) else 3)))
	local fields: Fields = {
		Clock = o.Clock or 0,
		_sim = o.Clock or 0,
		_cards = cards,
		_rects = if o.Rects ~= nil then table.clone(o.Rects) else defaultRects(cards),
		_size = o.Size or DEFAULTS.Size,
		_random = o.Random or Random.new(),
		_cap = math.max(2, math.floor(o.Cap or DEFAULTS.Cap)),
		_me = o.Me,
		_tag = o.Tag or DEFAULTS.Tag,
		_live = {},
		_byId = {},
		_plus = {},
		_counts = {},
		_order = 0,
	}
	return setmetatable(fields, VoterField)
end

function VoterField.SetRects(self: Field, rects: { Rect })
	self._rects = table.clone(rects)
end

function VoterField.SetMe(self: Field, userId: number?)
	self._me = userId
end

function VoterField.SetCards(self: Field, count: number)
	self._cards = math.max(1, math.floor(count))
	while #self._rects < self._cards do
		table.insert(self._rects, { X = #self._rects * 409, Y = 0, Scale = 1 })
	end
end

local function rectOf(self: Field, card: number): Rect
	return self._rects[card] or { X = (card - 1) * 409, Y = 0, Scale = 1 }
end

-- A voter's centre in board px (along its arc while it flies).
function VoterField.BoardPosition(self: Field, voter: Voter): Vector2
	local flight = voter.Flight
	if flight ~= nil then
		local e = inOutCubic((self.Clock - flight.At) / flight.Duration)
		local x = lerp(flight.From.X, flight.To.X, e)
		local y = lerp(flight.From.Y, flight.To.Y, e) - DEFAULTS.Arc * math.sin(math.pi * e)
		return Vector2.new(x, y)
	end
	local rect = rectOf(self, voter.Card)
	return Vector2.new(rect.X + voter.X * rect.Scale, rect.Y + voter.Y * rect.Scale)
end

-- 0..1 through its flight, or nil when it sits on a card.
function VoterField.Flying(self: Field, voter: Voter): number?
	local flight = voter.Flight
	if flight == nil then
		return nil
	end
	return math.clamp((self.Clock - flight.At) / flight.Duration, 0, 1)
end

-- The free spot on `card` farthest from the other voters there (card px).
local function spot(self: Field, card: number, exclude: Voter?): (number, number)
	local region = VoterField.region(1, self._size)
	local others: { Voter } = {}
	for _, voter in self._live do
		if voter ~= exclude and voter.Card == card and voter.LeftAt == nil then
			table.insert(others, voter)
		end
	end
	local reachX = self._tag.X1 + DEFAULTS.TagReach.X
	local reachY = self._tag.Y1 + DEFAULTS.TagReach.Y
	local middle = (region.X0 + region.X1) / 2
	local bestX, bestY, bestD = middle, (region.Y0 + region.Y1) / 2, -math.huge
	for _ = 1, DEFAULTS.Tries do
		local x = lerp(region.X0, region.X1, self._random:NextNumber())
		local y = lerp(region.Y0, region.Y1, self._random:NextNumber())
		local d: number
		if #others == 0 then
			d = 1e9 - math.abs(x - middle)
		else
			d = math.huge
			for _, other in others do
				local dx, dy = other.X - x, other.Y - y
				d = math.min(d, math.sqrt(dx * dx + dy * dy))
			end
		end
		if x < reachX and y < reachY then
			d -= DEFAULTS.TagPenalty
		end
		if d > bestD then
			bestX, bestY, bestD = x, y, d
		end
	end
	return bestX, bestY
end

local function remove(self: Field, voter: Voter)
	local index = table.find(self._live, voter)
	if index ~= nil then
		table.remove(self._live, index)
	end
	if self._byId[voter.UserId] == voter then
		self._byId[voter.UserId] = nil
	end
end

local function arrive(self: Field, userId: number, card: number, quiet: boolean): Voter
	local x, y = spot(self, card, nil)
	self._order += 1
	local random = self._random
	local voter: Voter = {
		UserId = userId,
		Card = card,
		X = x,
		Y = y,
		VX = 0,
		VY = 0,
		Scale = 1,
		Size = 1,
		P1 = random:NextNumber() * 2 * math.pi,
		P2 = random:NextNumber() * 2 * math.pi,
		Wobble = random:NextNumber() * 2 * math.pi,
		Sign = if random:NextNumber() < 0.5 then -1 else 1,
		Beat = random:NextInteger(0, 6),
		Order = self._order,
		ArrivedAt = if quiet then self.Clock - 10 else self.Clock,
		Quiet = quiet,
		Flight = nil,
		LandedAt = nil,
		LeftAt = nil,
		HopAt = nil,
	}
	table.insert(self._live, voter)
	self._byId[userId] = voter
	-- a crowd: start at the size the card gives (no grow-then-shrink)
	local count = 0
	for _, other in self._live do
		if other.Card == card and other.LeftAt == nil then
			count += 1
		end
	end
	voter.Scale = VoterField.crowdScale(count)
	voter.Size = voter.Scale
	return voter
end

--[[
	Takes the ballots (cards[i] = the UserIds on card i, oldest ballot first; a UserId on two cards counts on the first)
	and returns what changed: "Arrive" (a new splat lands), "Move" (a changed ballot flies, From = the old card), "Leave"
	(the voter left or a crowd pushed them into the "+N"). quiet: the voters were already there (a late join / a
	reopen): new ones are placed at rest, without events.
]]
function VoterField.Sync(self: Field, cards: { { number } }, quiet: boolean?): { Event }
	local events: { Event } = {}
	local wanted: { [number]: number } = {}
	local shownLists: { { number } } = {}
	for card = 1, self._cards do
		local list: { number } = {}
		local here: { [number]: boolean } = {}
		for _, userId in cards[card] or {} do
			if type(userId) == "number" and userId == userId and wanted[userId] == nil and not here[userId] then
				here[userId] = true
				table.insert(list, userId)
			end
		end
		local count = #list
		local shown = if count > self._cap then self._cap - 1 else count
		local me = self._me
		if count > self._cap and me ~= nil then
			local at = table.find(list, me)
			if at ~= nil and at > shown then
				table.remove(list, at)
				table.insert(list, 1, me)
			end
		end
		local visible: { number } = {}
		for index = 1, shown do
			local userId = list[index]
			table.insert(visible, userId)
			wanted[userId] = card
		end
		-- the ballots beyond the cap: claimed (not shown elsewhere), counted in "+N"
		for index = shown + 1, count do
			wanted[list[index]] = wanted[list[index]] or -card
		end
		self._plus[card] = count - shown
		self._counts[card] = count
		shownLists[card] = visible
	end
	for card = self._cards + 1, #self._plus do
		self._plus[card] = 0
		self._counts[card] = 0
	end
	-- leavers (and voters a crowd folded into its "+N")
	for _, voter in table.clone(self._live) do
		local target = wanted[voter.UserId]
		if voter.LeftAt == nil and (target == nil or target < 0) then
			voter.LeftAt = self.Clock
			voter.Flight = nil
			table.insert(events, { Kind = "Leave", UserId = voter.UserId, Card = voter.Card })
		end
	end
	-- arrivals and changed ballots, card by card in ballot order
	for card = 1, self._cards do
		for _, userId in shownLists[card] do
			local voter = self._byId[userId]
			if voter == nil or voter.LeftAt ~= nil then
				if voter ~= nil then
					remove(self, voter) -- dried copy of a voter who came back: gone at once
				end
				arrive(self, userId, card, quiet == true)
				if quiet ~= true then
					table.insert(events, { Kind = "Arrive", UserId = userId, Card = card })
				end
			elseif voter.Card ~= card then
				local from = self:BoardPosition(voter)
				local fromCard = voter.Card
				local x, y = spot(self, card, voter)
				local rect = rectOf(self, card)
				voter.Flight = {
					From = from,
					To = Vector2.new(rect.X + x * rect.Scale, rect.Y + y * rect.Scale),
					FromCard = fromCard,
					At = self.Clock,
					Duration = DEFAULTS.FlightTime,
				}
				voter.Card = card
				voter.X = x
				voter.Y = y
				voter.VX = 0
				voter.VY = 0
				table.insert(events, { Kind = "Move", UserId = userId, Card = card, From = fromCard })
			end
		end
	end
	return events
end

-- One physics sub-step of `h` s at physics time `t`.
local function physics(self: Field, h: number, t: number)
	local live = self._live
	local counts: { [number]: number } = {}
	for _, voter in live do
		if voter.LeftAt == nil then
			counts[voter.Card] = (counts[voter.Card] or 0) + 1
		end
	end
	local size = self._size
	local tag = self._tag
	local damping = math.exp(-DEFAULTS.Damping * h)
	local ease = 1 - math.exp(-h / DEFAULTS.SizeEase)
	for _, voter in live do
		if voter.LeftAt == nil then
			voter.Scale = VoterField.crowdScale(counts[voter.Card] or 1)
		end
		voter.Size += (voter.Scale - voter.Size) * ease
		local flight = voter.Flight
		if flight ~= nil then
			if t - flight.At >= flight.Duration then
				voter.Flight = nil
				voter.LandedAt = flight.At + flight.Duration
				voter.VX = 0
				voter.VY = 0
			end
			continue
		end
		local r = DEFAULTS.Radius * voter.Size
		local x0, x1 = r + DEFAULTS.Edge, size.X - r - DEFAULTS.Edge
		local y0, y1 = r + DEFAULTS.TopEdge, size.Y * DEFAULTS.Top
		-- wander (V3: at most 10 px/s across, 6 px/s up and down)
		local wx = DEFAULTS.WanderX * math.sin(t * DEFAULTS.WanderRateX + voter.P1)
		local wy = DEFAULTS.WanderY * math.sin(t * DEFAULTS.WanderRateY + voter.P2)
		voter.VX += (wx - voter.VX) * DEFAULTS.Follow * h
		voter.VY += (wy - voter.VY) * DEFAULTS.Follow * h
		-- soft circles push apart
		local reach = r * 2
		for _, other in live do
			if other == voter or other.Card ~= voter.Card or other.Flight ~= nil then
				continue
			end
			local dx, dy = voter.X - other.X, voter.Y - other.Y
			local d = math.sqrt(dx * dx + dy * dy)
			if d < 0.01 then
				d = 0.01
			end
			if d < reach then
				local f = (reach - d) * DEFAULTS.Push * h * 60
				voter.VX += dx / d * f
				voter.VY += dy / d * f
			end
		end
		-- off the mode tag
		local qx = math.clamp(voter.X, tag.X0, tag.X1)
		local qy = math.clamp(voter.Y, tag.Y0, tag.Y1)
		local tx, ty = voter.X - qx, voter.Y - qy
		local td = math.sqrt(tx * tx + ty * ty)
		if td < r then
			local nx, ny = 0.6, 0.8
			if td > 0.01 then
				nx, ny = tx / td, ty / td
			end
			voter.VX += nx * (r - td) * DEFAULTS.TagPush * h
			voter.VY += ny * (r - td) * DEFAULTS.TagPush * h
		end
		-- inside the card's top two-thirds
		if voter.X < x0 then
			voter.VX += (x0 - voter.X) * DEFAULTS.Wall * h
		end
		if voter.X > x1 then
			voter.VX -= (voter.X - x1) * DEFAULTS.Wall * h
		end
		if voter.Y < y0 then
			voter.VY += (y0 - voter.Y) * DEFAULTS.Wall * h
		end
		if voter.Y > y1 then
			voter.VY -= (voter.Y - y1) * DEFAULTS.Wall * h
		end
		voter.VX *= damping
		voter.VY *= damping
		local speed = math.sqrt(voter.VX * voter.VX + voter.VY * voter.VY)
		if speed > DEFAULTS.MaxSpeed then
			voter.VX *= DEFAULTS.MaxSpeed / speed
			voter.VY *= DEFAULTS.MaxSpeed / speed
		end
		voter.X += voter.VX * h
		voter.Y += voter.VY * h
	end
end

-- Moves the field `dt` s on (physics in whole 1/120 s sub-steps; leavers go after Linger).
function VoterField.Step(self: Field, dt: number)
	local seconds = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 1) else 0
	self.Clock += seconds
	local h = DEFAULTS.Step
	local guard = 0
	while self._sim + h <= self.Clock + 1e-9 and guard < 240 do
		self._sim += h
		guard += 1
		physics(self, h, self._sim)
	end
	if guard >= 240 then
		self._sim = self.Clock
	end
	for _, voter in table.clone(self._live) do
		local left = voter.LeftAt
		if left ~= nil and self.Clock - left >= DEFAULTS.Linger then
			remove(self, voter)
		end
	end
end

-- Lets the voters push apart for `seconds` without moving the clock (after a quiet Sync).
function VoterField.Settle(self: Field, seconds: number)
	local h = DEFAULTS.Step
	for _ = 1, math.clamp(math.floor(seconds / h + 0.5), 0, 600) do
		physics(self, h, self._sim)
	end
end

-- B3b: the local player pressed their own card again: their splat hops.
function VoterField.Hop(self: Field, userId: number): boolean
	local voter = self._byId[userId]
	if voter == nil or voter.LeftAt ~= nil then
		return false
	end
	voter.HopAt = self.Clock
	return true
end

function VoterField.Clear(self: Field)
	table.clear(self._live)
	table.clear(self._byId)
	table.clear(self._plus)
	table.clear(self._counts)
end

function VoterField.Get(self: Field, userId: number): Voter?
	return self._byId[userId]
end

-- Every voter on the field (leavers too, while they dry), in arrival order.
function VoterField.List(self: Field): { Voter }
	return self._live
end

-- How many ballots on `card` fold into its "+N" splat (0 = no "+N").
function VoterField.Plus(self: Field, card: number): number
	return self._plus[card] or 0
end

-- Every ballot on `card` (shown or in the "+N").
function VoterField.Count(self: Field, card: number): number
	return self._counts[card] or 0
end

-- The splats on `card` now (not leaving; flying ones count on the card they fly to).
function VoterField.Shown(self: Field, card: number): number
	local count = 0
	for _, voter in self._live do
		if voter.Card == card and voter.LeftAt == nil then
			count += 1
		end
	end
	return count
end

return VoterField
