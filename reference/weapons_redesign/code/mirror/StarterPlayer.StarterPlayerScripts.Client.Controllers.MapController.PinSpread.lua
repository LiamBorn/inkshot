--!strict
--[[
	PinSpread — keeps the stage map's Super Jump markers readable when teammates crowd one spot (pure; 2026-10-11, user
	request: "if there is multiple bots like 10 vs 10 u should see them all"). MapView calls it every frame of the
	diorama map with each marker's ground point (screen px) and box (bottom centre on its foot, px).

	  * In the caller's order (MapView: the base first, then the teammates by key), each marker stands on its own ground
	    point while nothing placed before it covers that box.
	  * Otherwise it takes the cheapest free slot around the point: steps of half a box sideways (up to 4 boxes out), on
	    its own row first, then the rows above (ROW_UP_COST), then below (ROW_DOWN_COST, for crowds at the top of the
	    screen). Ten markers on one spot (a 10 v 10 team at its base) end up as a block of two rows of five above it. Slots that leave the screen are taken only when no slot on screen is free; with no free slot at all
	    the marker stays on its point.
	  * Last frame's slot is kept while it is still free and costs at most KEEP box widths more than the best one, so
	    markers don't flip between two slots as teammates move. A marker whose own spot is free again goes back to it.
	MapView eases each marker toward its slot and draws a leader line from the moved foot down to the ground point.
	Owner: Chat 13 (private helper of MapController).
]]

export type Item = {
	Key: number, -- the pin index
	X: number, -- the ground point (screen px)
	Y: number,
	Width: number, -- the marker's box (px), bottom centre on its foot
	Height: number,
}

local COLUMN_STEP = 0.5 -- of the marker's box width (+ gap)
local MAX_COLUMNS = 8 -- half steps each way: up to 4 boxes out
local ROWS = { 0, -1, -2, 1, 2, -3, 3 } -- in box heights (+ gap); negative = up the screen
local ROW_UP_COST = 1.5 -- a row up costs this much more than the same distance sideways
local ROW_DOWN_COST = 2.6
local KEEP = 0.6 -- of a box width (see the header)
local EPS = 0.01 -- px added to every step: a box exactly one step over never counts as touching

local PinSpread = {}

PinSpread.ColumnStep = COLUMN_STEP
PinSpread.MaxColumns = MAX_COLUMNS

-- Whether boxes A and B (bottom centre at (x, y), `w` x `h`) come closer than `gap` px.
function PinSpread.overlaps(ax: number, ay: number, aw: number, ah: number, bx: number, by: number, bw: number, bh: number, gap: number): boolean
	if math.abs(ax - bx) >= (aw + bw) / 2 + gap then
		return false
	end
	return ay - ah < by + gap and by - bh < ay + gap
end

-- The cost of moving a foot by (dx, dy) px: its distance, rows up / down weighted.
function PinSpread.cost(dx: number, dy: number): number
	local weight = if dy < 0 then ROW_UP_COST elseif dy > 0 then ROW_DOWN_COST else 1
	return math.sqrt(dx * dx + (dy * weight) ^ 2)
end

--[[
	The foot offset (px, from the ground point) of every item, keyed by Item.Key: Vector2.zero for one on its own point.
	`previous` = last frame's result (the slots kept while free), `viewport` = the screen (px), `gap` = the space kept
	between two boxes and to the screen's edges (px).
]]
function PinSpread.place(items: { Item }, previous: { [number]: Vector2 }?, viewport: Vector2, gap: number): { [number]: Vector2 }
	local result: { [number]: Vector2 } = {}
	local placed: { { X: number, Y: number, W: number, H: number } } = {}
	local last: { [number]: Vector2 } = previous or {}
	for _, item in items do
		local w, h = item.Width, item.Height
		local function free(dx: number, dy: number): boolean
			local x, y = item.X + dx, item.Y + dy
			for _, box in placed do
				if PinSpread.overlaps(x, y, w, h, box.X, box.Y, box.W, box.H, gap) then
					return false
				end
			end
			return true
		end
		local function onScreen(dx: number, dy: number): boolean
			local x, y = item.X + dx, item.Y + dy
			return x - w / 2 >= gap and x + w / 2 <= viewport.X - gap and y - h >= gap and y <= viewport.Y - gap
		end
		local chosen = Vector2.zero
		if not free(0, 0) then
			local best: Vector2? = nil
			local bestCost = math.huge
			local outside: Vector2? = nil
			local outsideCost = math.huge
			for _, row in ROWS do
				local dy = row * (h + gap + EPS)
				for column = -MAX_COLUMNS, MAX_COLUMNS do
					local dx = column * (COLUMN_STEP * (w + gap) + EPS)
					if dx == 0 and dy == 0 then
						continue
					end
					local cost = PinSpread.cost(dx, dy)
					local seen = onScreen(dx, dy)
					if (seen and cost >= bestCost) or (not seen and cost >= outsideCost) then
						continue
					end
					if not free(dx, dy) then
						continue
					end
					if seen then
						best, bestCost = Vector2.new(dx, dy), cost
					else
						outside, outsideCost = Vector2.new(dx, dy), cost
					end
				end
			end
			local kept = last[item.Key]
			if kept ~= nil and kept.Magnitude > 0 and free(kept.X, kept.Y) then
				local keptCost = PinSpread.cost(kept.X, kept.Y)
				local limit = (if best ~= nil then bestCost else outsideCost) + KEEP * w
				if keptCost <= limit and (onScreen(kept.X, kept.Y) or best == nil) then
					best = kept
				end
			end
			chosen = best or outside or Vector2.zero
		end
		result[item.Key] = chosen
		table.insert(placed, { X = item.X + chosen.X, Y = item.Y + chosen.Y, W = w, H = h })
	end
	return result
end

return table.freeze(PinSpread)
