--!strict
-- (2026-11-11, FinalInventory PAGES build, lead; reference/final_inventory_v2/build/lead/CHANGES.md, contract
-- reference/final_inventory_v2/build/CONTRACT.md §4.4, §4.5, §5, §6)
-- The lead's additive pieces for the fourth Inventory look "Pages": InventoryLayout.pages / pagesPopupRow / pageOf /
-- pageCount (the plan preview's BOARD and touchGeom: 15 per page on PC / Wide / Console, 10 on a tablet, 5 on a phone; the
-- strip's pitch and edge fades; touch text >= 14 pt and arrows >= 44 pt), InventoryMotion.Pages (the user's 11-11 picks
-- as switches; the Selected pop's Back Out = Roblox's; relPage wraps; fade), InventoryPad's paging options (▶ / ◀ past a
-- row's end hand off to OnEdge; X presses INSPECT; the ring rides a turn) and the dispatcher's "Pages" branch (falls back
-- to "Final" until the Pages binder exists). The 11-05 Final look's specs cover the unchanged paths.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local InventoryLayout = require(IC.InventoryLayout) :: any
local InventoryMotion = require(IC.InventoryMotion) :: any
local InventoryPad = require(IC.InventoryPad) :: any
local InventoryScreen = require(IC.InventoryScreen) :: any

local DEVICES = {
	{ Mode = "PC", Viewport = Vector2.new(1920, 1080), Per = 15, Canvas = { 1920, 1080 }, Pitch = 1200 },
	{ Mode = "Wide", Viewport = Vector2.new(2560, 1080), Per = 15, Canvas = { 1920, 1080 }, Pitch = 1200 },
	{ Mode = "Console", Viewport = Vector2.new(1920, 1080), Per = 15, Canvas = { 1920, 1080 }, Pitch = 1200 },
	{ Mode = "Tablet", Viewport = Vector2.new(1024, 768), Per = 10, Canvas = { 1067, 800 }, Pitch = 1100 },
	{ Mode = "Phone", Viewport = Vector2.new(844, 390), Per = 5, Canvas = { 1097, 507 }, Pitch = 1160 },
}

local function near(t: TestKit.Context, label: string, actual: number, expected: number, eps: number?)
	if math.abs(actual - expected) <= (eps or 1e-3) then
		t.expect(true).toBe(true)
	else
		t.expect(string.format("%s = %.4f", label, actual)).toBe(string.format("%s = %.4f", label, expected))
	end
end

local function button(name: string, parent: Instance, x: number, y: number, w: number, h: number): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	b.Parent = parent
	return b
end

-- a page of n cards on the PC board, a ring layer, BACK and the "+" buttons, and a pad over them
local function padWorld(n: number): (any, { ImageButton }, Frame)
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.Size = UDim2.fromOffset(1920, 1080)
	local geo = InventoryLayout.pages("Console", Vector2.new(1920, 1080))
	local cards = {}
	for j = 0, n - 1 do
		local x, y = geo.Slot(j)
		cards[j + 1] = button("Card_" .. (j + 1), board, x, y, geo.CardSize.W, geo.CardSize.H)
	end
	local back = button("BackBtn", board, geo.Back.X, geo.Back.Y, geo.Back.W, geo.Back.H)
	local gem = button("GemPlus", board, geo.Gems.Plus.X, geo.Gems.Plus.Y, geo.Gems.Plus.W, geo.Gems.Plus.H)
	local coin = button("CoinPlus", board, geo.Coins.Plus.X, geo.Coins.Plus.Y, geo.Coins.Plus.W, geo.Coins.Plus.H)
	local pad = InventoryPad.new({ Layer = board, Back = back, GemPlus = gem, CoinPlus = coin, Enabled = true })
	return pad, cards, board
end

return function(t: TestKit.Context)
	t.describe("InventoryLayout.pages: pages per device (D15) and the strip (D10)", function()
		t.it("15 per page on PC / Wide / Console, 10 on a tablet, 5 on a phone, with the preview's canvases and pitches", function()
			for _, d in DEVICES do
				local g = InventoryLayout.pages(d.Mode, d.Viewport)
				t.expect(d.Mode .. " per page " .. g.PerPage).toBe(d.Mode .. " per page " .. d.Per)
				near(t, d.Mode .. " canvas W", g.Canvas.W, d.Canvas[1], 0.5)
				near(t, d.Mode .. " canvas H", g.Canvas.H, d.Canvas[2], 0.5)
				near(t, d.Mode .. " pitch", g.Pitch, d.Pitch, 0.5)
			end
		end)

		t.it("puts slot 1 where the user's frame has it and the board's 5 x 3 grid on the Figma steps", function()
			local g = InventoryLayout.pages("PC", Vector2.new(1920, 1080))
			local x0, y0 = g.Slot(0)
			local x14, y14 = g.Slot(14)
			near(t, "slot 1 x", x0, 439.4)
			near(t, "slot 1 y", y0, 148)
			near(t, "slot 15 x", x14, 439.4 + 4 * 211.68)
			near(t, "slot 15 y", y14, 148 + 2 * 274.32)
			near(t, "card W", g.CardSize.W, 194.4)
			near(t, "card H", g.CardSize.H, 241.2)
			near(t, "pager x", g.Pager.X, 785)
			near(t, "pager y", g.Pager.Y, 972)
			near(t, "pop-up x", g.Popup.X, 656)
			near(t, "pop-up y", g.Popup.Y, 395)
			t.expect(g.Subtitles).toBe(true)
			t.expect(g.NameLines).toBe(1)
		end)

		t.it("shows the whole page at rest and none of its neighbours (no hard clip needed)", function()
			for _, d in DEVICES do
				local g = InventoryLayout.pages(d.Mode, d.Viewport)
				local P = InventoryMotion.Pages
				for j = 0, g.PerPage - 1 do
					local cx = g.SlotCentre(j)
					near(t, d.Mode .. " slot " .. j .. " shown", P.fade(cx, g.Fade), 1)
					near(t, d.Mode .. " slot " .. j .. " next page hidden", P.fade(cx + g.Pitch, g.Fade), 0)
					near(t, d.Mode .. " slot " .. j .. " previous page hidden", P.fade(cx - g.Pitch, g.Fade), 0)
				end
			end
		end)

		t.it("keeps touch names >= 14 pt, no subtitles on touch and the arrows >= 44 pt", function()
			for _, d in DEVICES do
				if d.Mode == "Tablet" or d.Mode == "Phone" then
					local g = InventoryLayout.pages(d.Mode, d.Viewport)
					t.expect(d.Mode .. " subtitles " .. tostring(g.Subtitles)).toBe(d.Mode .. " subtitles false")
					t.expect(g.NameLines).toBe(2)
					local namePt = g.Text.Name * g.Scale
					t.expect(d.Mode .. " name >= 14 pt: " .. tostring(namePt >= 14)).toBe(d.Mode .. " name >= 14 pt: true")
					local arrowPt = 75 * g.Pager.K * g.Scale
					t.expect(d.Mode .. " arrow >= 44 pt: " .. tostring(arrowPt >= 44)).toBe(d.Mode .. " arrow >= 44 pt: true")
				end
			end
		end)

		t.it("scales the board x0.92 on a console and pins BACK / the bars on a wide screen", function()
			near(t, "console scale", InventoryLayout.pages("Console", Vector2.new(1920, 1080)).Scale, 0.92)
			local wide = InventoryLayout.pages("Wide", Vector2.new(2560, 1080))
			near(t, "wide right pin", wide.Pins.Right, 320)
			near(t, "wide left pin", wide.Pins.Left, -320)
			t.expect(InventoryLayout.pages("Console", Vector2.new(1920, 1080)).Glyph ~= nil).toBe(true)
		end)

		t.it("counts pages: 0 things = 1 page, 15 = 1, 16 = 2, 80 = 6, 81 = 6; index 15 is page 2 slot 0", function()
			t.expect(InventoryLayout.pageCount(0, 15)).toBe(1)
			t.expect(InventoryLayout.pageCount(15, 15)).toBe(1)
			t.expect(InventoryLayout.pageCount(16, 15)).toBe(2)
			t.expect(InventoryLayout.pageCount(80, 15)).toBe(6)
			t.expect(InventoryLayout.pageCount(81, 15)).toBe(6)
			t.expect(InventoryLayout.pageCount(80, 5)).toBe(16)
			local p, s = InventoryLayout.pageOf(15, 15)
			t.expect(p .. "/" .. s).toBe("2/0")
		end)
	end)

	t.describe("InventoryLayout.pagesPopupRow (CONTENTS removed 11-11, D17)", function()
		t.it("centres a crate's amounts on Box x 304, 24 apart (x1 at board 823.5 as in the user's frame)", function()
			for n = 1, 3 do
				local amounts = { 1, 5, 7 }
				local row = InventoryLayout.pagesPopupRow("Crate", table.move(amounts, 1, n, 1, {}))
				local first, last = row.Open1, row["Open" .. n]
				near(t, n .. " amounts centred", (first.X + last.X + last.W) / 2, 304)
				t.expect(row.Contents == nil and row.Desc == nil).toBe(true)
			end
			near(t, "x1 on the board", 656 + InventoryLayout.pagesPopupRow("Crate", { 1, 5, 7 }).Open1.X, 823.5)
		end)

		t.it("puts a boost's description first, then the amounts 64 after it; skins / titles INSPECT then EQUIP", function()
			local use = InventoryLayout.pagesPopupRow("Use", { 1, 5 })
			near(t, "Desc x", use.Desc.X, 105.5)
			near(t, "x1 x", use.Open1.X, use.Desc.X + 159 + 64)
			local skin = InventoryLayout.pagesPopupRow("Skin")
			near(t, "INSPECT x", skin.Inspect.X, 113)
			near(t, "EQUIP x", skin.Equip.X, 336)
			near(t, "pair centred", (skin.Inspect.X + skin.Equip.X + skin.Equip.W) / 2, 304)
			local title = InventoryLayout.pagesPopupRow("Title")
			near(t, "title EQUIP x", title.Equip.X, 336)
		end)
	end)

	t.describe("InventoryMotion.Pages (the user's 11-11 picks)", function()
		t.it("ships with counts on every card, the Selected pop, CONTENTS on (D5, 11-12), wrap and the 0.30 s turn", function()
			local P = InventoryMotion.Pages
			t.expect(P.CountOnAll).toBe(true)
			t.expect(P.SelectPop).toBe(true)
			t.expect(P.Contents).toBe(true) -- (2026-11-12, audit D5) was false: the user removed CONTENTS on 11-11
			t.expect(P.Wrap).toBe(true)
			near(t, "turn", P.T.Turn.Time, 0.30)
			near(t, "wheel gap", P.Wheel.Gap, 0.18)
			near(t, "swipe threshold", P.Swipe.Threshold, 0.18)
			near(t, "pager alpha", P.PagerAlpha, 0.35)
			near(t, "select pop from", P.T.SelectPop.Pop.From, 0.85)
			near(t, "select pop time", P.T.SelectPop.Pop.Time, 0.22)
		end)

		t.it("pops the Selected look with Roblox's own Back Out (s = 1.70158)", function()
			local P = InventoryMotion.Pages
			for _, x in { 0, 0.2, 0.545, 0.8, 1 } do
				near(t, "back out " .. x, P.robloxBackOut(x), InventoryMotion.ease(P.T.SelectPop.Pop, x), 1e-4)
			end
			near(t, "~1.5 % past at +0.12 s", 0.85 + 0.15 * P.robloxBackOut(0.12 / 0.22), 1.0147, 2e-4)
		end)

		t.it("wraps page positions with 2+ pages and not with one", function()
			local P = InventoryMotion.Pages
			t.expect(P.relPage(2, 0, 3)).toBe(-1) -- the last page sits left of page 1
			t.expect(P.relPage(1, 0, 3)).toBe(1)
			t.expect(P.relPage(0, 2, 3)).toBe(1) -- on the last page, page 1 is next (wrap)
			t.expect(P.relPage(0, 0, 1)).toBe(0)
			t.expect(P.relPage(1, 0, 3, false)).toBe(1)
			t.expect(P.relPage(2, 0, 3, false)).toBe(2)
		end)
	end)

	t.describe("InventoryPad paging (D13, D27)", function()
		t.it("hands ▶ past a row's last card and ◀ past its first to OnEdge, and focuses what it returns", function()
			local pad, cards, board = padWorld(15)
			local calls = {}
			local target = cards[11]
			pad:Grid(cards, 5, {
				OnEdge = function(dir: number, row: number, col: number): GuiObject?
					table.insert(calls, string.format("%d,%d,%d", dir, row, col))
					return target
				end,
				Glide = 0.30,
			})
			pad:Focus(cards[5])
			local got = pad:_move("Right")
			t.expect(calls[1]).toBe("1,0,4")
			t.expect(got).toBe(target)
			t.expect(pad:Inspect().Focus).toBe("Card_11")
			near(t, "ring glide on a turn", pad:Inspect().Ring.Glide, 0.30)
			pad:Focus(cards[6])
			pad:_move("Left")
			t.expect(calls[2]).toBe("-1,1,0")
			t.expect(pad:Inspect().Paged).toBe(true)
			pad:Destroy()
			board:Destroy()
		end)

		t.it("moves inside the page as before and stays put when OnEdge returns nil", function()
			local pad, cards, board = padWorld(7)
			pad:Grid(cards, 5, {
				OnEdge = function(): GuiObject?
					return nil
				end,
			})
			pad:Focus(cards[2])
			t.expect(pad:_move("Right")).toBe(cards[3])
			pad:Focus(cards[7]) -- the page's last card (row 2, column 2): ▶ is the edge
			t.expect(pad:_move("Right")).toBe(cards[7])
			t.expect(pad:Inspect().Focus).toBe("Card_7")
			pad:Destroy()
			board:Destroy()
		end)

		t.it("without the options it is the 11-05 pad: ▶ at a row's end runs on to the next row", function()
			local pad, cards, board = padWorld(10)
			pad:Grid(cards, 5)
			pad:Focus(cards[5])
			t.expect(pad:_move("Right")).toBe(cards[6])
			t.expect(pad:Inspect().Paged).toBe(false)
			pad:Destroy()
			board:Destroy()
		end)

		t.it("keeps the slot when a turn swaps the page's cards (LB / RB), gliding like the strip", function()
			local pad, cards, board = padWorld(15)
			pad:Grid(cards, 5, { OnEdge = function(): GuiObject? return nil end, Glide = 0.30 })
			pad:Focus(cards[8])
			local nextPage = {}
			for i = 1, 4 do
				nextPage[i] = button("Card_P2_" .. i, board, (cards[i] :: any).Position.X.Offset, (cards[i] :: any).Position.Y.Offset, 10, 10)
			end
			pad:Grid(nextPage, 5, { OnEdge = function(): GuiObject? return nil end, Glide = 0.30 })
			t.expect(pad:Inspect().Focus).toBe("Card_P2_4") -- slot 8 doesn't exist on a 4-card page: the last card
			near(t, "glide", pad:Inspect().Ring.Glide, 0.30)
			pad:Destroy()
			board:Destroy()
		end)

		t.it("lets X press INSPECT / PREVIEW in a skin or title pop-up", function()
			local pad, cards, board = padWorld(3)
			pad:Grid(cards, 5)
			local inspect = button("InspectBtn", board, 769, 624, 159, 50)
			local equip = button("EquipBtn", board, 992, 624, 159, 50)
			local pressed = {}
			pad:Popup({ inspect, equip }, {
				Focus = equip,
				Card = cards[1],
				X = inspect,
				OnX = function(btn: GuiObject)
					table.insert(pressed, btn.Name)
				end,
			})
			t.expect(pad:Inspect().Focus).toBe("EquipBtn")
			t.expect(pad:Inspect().X).toBe("InspectBtn")
			t.expect(pad:_x()).toBe(true)
			t.expect(pressed[1]).toBe("InspectBtn")
			pad:Popup(nil)
			t.expect(pad:Inspect().X).toBe(nil)
			pad:Destroy()
			board:Destroy()
		end)
	end)

	t.describe("the dispatcher's Pages branch (rollback = Look \"Final\")", function()
		t.it("binds Pages only with the Pages frame and binder; otherwise Look Pages falls back to Final", function()
			local gui = Instance.new("ScreenGui")
			local final = Instance.new("Frame")
			final.Name = "Final"
			final.Parent = gui
			gui:SetAttribute("Look", "Final")
			t.expect(InventoryScreen.designOf(gui)).toBe("Final")
			gui:SetAttribute("Look", "Pages")
			local hasBinder = IC:FindFirstChild("InventoryScreenPages") ~= nil
			t.expect(InventoryScreen.designOf(gui)).toBe("Final") -- no Pages frame yet
			local pages = Instance.new("Frame")
			pages.Name = "Pages"
			pages.Parent = gui
			t.expect(InventoryScreen.designOf(gui)).toBe(if hasBinder then "Pages" else "Final")
			gui:Destroy()
		end)
	end)
end
