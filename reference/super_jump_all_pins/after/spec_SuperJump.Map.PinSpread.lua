--!strict
--[[
	SuperJump/Map/PinSpread (2026-10-11, user request: "if there is multiple bots like 10 vs 10 u should see them all")
	— the stage map's crowded Super Jump markers stay readable (MapController.PinSpread, pure):
	  * markers far apart stand on their own ground points;
	  * ten markers on one spot (a 10 v 10 team at its base) become two rows of five above it, the first one (the
	    base) on the spot, no two boxes closer than the gap, all on screen;
	  * near the top / right edge of the screen the rows go below / to the free side instead;
	  * last frame's slot is kept while it stays free, and a marker whose own spot frees up goes back to it.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local PinSpread = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.PinSpread) :: any

local VIEWPORT = Vector2.new(1920, 1080)
local W, H, GAP = 118, 145, 5.4 -- a crowded 1080p marker box (MapView: 0.8 x 0.85 of 173.6 x 213 design px)

local function item(key: number, x: number, y: number, width: number?): any
	return { Key = key, X = x, Y = y, Width = width or W, Height = H }
end

local function crowd(x: number, y: number, count: number): { any }
	local list = {}
	for key = 0, count - 1 do
		table.insert(list, item(key, x, y))
	end
	return list
end

-- Fails when two placed boxes come closer than the gap or one leaves the screen.
local function checkClear(t: TestKit.Context, items: { any }, slots: { [number]: Vector2 })
	for i, a in items do
		local sa = slots[a.Key]
		t.expect(sa).never.toBeNil()
		local ax, ay = a.X + sa.X, a.Y + sa.Y
		if ax - a.Width / 2 < GAP - 1e-6 or ax + a.Width / 2 > VIEWPORT.X - GAP + 1e-6 or ay - a.Height < GAP - 1e-6 or ay > VIEWPORT.Y - GAP + 1e-6 then
			t.fail(string.format("marker %d leaves the screen at (%.1f, %.1f)", a.Key, ax, ay))
		end
		for j = i + 1, #items do
			local b = items[j]
			local sb = slots[b.Key]
			if PinSpread.overlaps(ax, ay, a.Width, a.Height, b.X + sb.X, b.Y + sb.Y, b.Width, b.Height, GAP) then
				t.fail(string.format("markers %d and %d overlap", a.Key, b.Key))
			end
		end
	end
end

return function(t: TestKit.Context)
	t.describe("PinSpread", function()
		t.it("leaves markers that don't overlap on their own ground points", function()
			local items = { item(0, 400, 800), item(1, 900, 600), item(2, 900 + W + GAP + 1, 600), item(3, 1500, 300) }
			local slots = PinSpread.place(items, nil, VIEWPORT, GAP)
			for _, entry in items do
				t.expect(slots[entry.Key]).toEqual(Vector2.zero)
			end
		end)

		t.it("spreads ten markers on one spot into two rows of five above it", function()
			local items = crowd(960, 700, 10)
			local slots = PinSpread.place(items, nil, VIEWPORT, GAP)
			checkClear(t, items, slots)
			t.expect(slots[0]).toEqual(Vector2.zero) -- the first (the base) keeps its spot
			local rows: { [number]: number } = {}
			for key = 0, 9 do
				local slot = slots[key]
				t.expect(slot.Y <= 0).toBe(true) -- never below the spot while there is room above
				t.expect(math.abs(slot.X) <= 2.2 * (W + GAP)).toBe(true) -- a compact block, not a long line
				local row = math.round(math.abs(slot.Y) / (H + GAP))
				rows[row] = (rows[row] or 0) + 1
			end
			t.expect(rows[0]).toBe(5)
			t.expect(rows[1]).toBe(5)
			-- the next keys stand closest: 1 and 2 beside the base
			t.expect(math.abs(slots[1].X)).toBeCloseTo(0.5 * 2 * (W + GAP), 0.1)
			t.expect(slots[1].Y).toBe(0)
			t.expect(slots[2].X).toBeCloseTo(-slots[1].X, 1e-6)
		end)

		t.it("uses the free side near the top and right edges, never leaving the screen", function()
			for _, spot in { Vector2.new(960, 200), Vector2.new(1820, 700), Vector2.new(100, 1000) } do
				local items = crowd(spot.X, spot.Y, 10)
				checkClear(t, items, PinSpread.place(items, nil, VIEWPORT, GAP))
			end
		end)

		t.it("handles long names (wider boxes) and two crowds at once", function()
			local items = {}
			for key = 0, 4 do
				table.insert(items, item(key, 700, 760, if key % 2 == 0 then W * 2.4 else W))
			end
			for key = 5, 9 do
				table.insert(items, item(key, 760, 740))
			end
			checkClear(t, items, PinSpread.place(items, nil, VIEWPORT, GAP))
		end)

		t.it("keeps last frame's slot while it is free and goes home once its own spot is free", function()
			local items = crowd(960, 700, 4)
			local first = PinSpread.place(items, nil, VIEWPORT, GAP)
			-- a slot a little dearer than the best one is kept (no flip-flopping as teammates move)
			local previous = table.clone(first)
			previous[3] = Vector2.new(-(W + GAP) * 2 - 0.05, 0)
			local again = PinSpread.place(items, previous, VIEWPORT, GAP)
			t.expect(again[3]).toEqual(previous[3])
			checkClear(t, items, again)
			-- a kept slot that is taken now is given up
			previous[3] = first[1]
			local moved = PinSpread.place(items, previous, VIEWPORT, GAP)
			t.expect(moved[3] == first[1]).toBe(false)
			checkClear(t, items, moved)
			-- marker 3 walks away: back on its own point
			items[4] = item(3, 300, 300)
			local home = PinSpread.place(items, again, VIEWPORT, GAP)
			t.expect(home[3]).toEqual(Vector2.zero)
		end)

		t.it("weights rows: sideways is cheapest, up dearer, down dearest", function()
			t.expect(PinSpread.cost(100, 0)).toBeCloseTo(100, 1e-9)
			t.expect(PinSpread.cost(0, -100) > PinSpread.cost(100, 0)).toBe(true)
			t.expect(PinSpread.cost(0, 100) > PinSpread.cost(0, -100)).toBe(true)
			t.expect(PinSpread.overlaps(0, 100, 10, 10, 10 + GAP + 0.01, 100, 10, 10, GAP)).toBe(false)
			t.expect(PinSpread.overlaps(0, 100, 10, 10, 10 + GAP - 0.01, 100, 10, 10, GAP)).toBe(true)
			t.expect(PinSpread.overlaps(0, 100, 10, 10, 0, 100 - 10 - GAP - 0.01, 10, 10, GAP)).toBe(false)
		end)
	end)
end
