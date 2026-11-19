--!strict
-- (2026-11-04, FinalInventory build, inv-layout; reference/final_inventory/build/layout/CHANGES.md)
-- InventoryController.InventoryPad, the FinalInventory screen's gamepad graph (PLAN.md §6 / ★ D17, M15, E9) on a
-- code-built board laid out with InventoryLayout's console boxes (Edit mode: offsets measure without a screen): the
-- grid in reading order (▶ at a row's end to the next row, ▲ from the first row to the gem "+", ▼ from the last row to
-- BACK, back to the card you came from), the console video's walk, the phone row, SHOP when there are no crates, a card
-- leaving (M11); the pop-up (ring on x1, ◀ ▶ along its row, nothing behind it selectable, re-lay M12, closing back to its
-- crate, X = CONTENTS at priority 3101 only on a pad and only with CONTENTS); the blank selection images (MinimalKit
-- v5's fix, kept against swaps); the ring's fade and 0.12 s Cubic Out glide over live boxes; Inspect / Destroy.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local InventoryPad = require(IC.InventoryPad) :: any
local InventoryLayout = require(IC.InventoryLayout) :: any

type World = {
	Board: Frame,
	Cards: { ImageButton },
	Back: ImageButton,
	Gem: ImageButton,
	Coin: ImageButton,
	Shop: ImageButton,
	Contents: ImageButton,
	Open: { ImageButton },
	Log: { string },
	X: { number },
	Pad: any,
}

local function button(name: string, parent: Instance, b: any): ImageButton
	local btn = Instance.new("ImageButton")
	btn.Name = name
	btn.BackgroundTransparency = 1
	btn.Position = UDim2.fromOffset(b.X, b.Y)
	btn.Size = UDim2.fromOffset(b.W, b.H)
	btn.Parent = parent
	return btn
end

local function world(n: number, perRow: number?, options: { [string]: any }?): World
	local o = options or {}
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.Size = UDim2.fromOffset(1920, 1080)
	local geo = InventoryLayout.geometry("Console", n)
	local cards = {}
	for i, c in geo.Cards do
		cards[i] = button("Card_" .. i, board, c)
	end
	local back = button("BackBtn", board, geo.Back)
	local gem = button("GemPlus", board, geo.Gems.Plus)
	local coin = button("CoinPlus", board, geo.Coins.Plus)
	local shop = button("ShopBtn", board, geo.Empty.Shop)
	shop.Visible = n == 0
	local P = geo.Popup
	local row = InventoryLayout.popupRow({ 1, 5, 10 }, "Crate", P.K)
	local function inPop(b: any): any
		return { X = P.X + b.X, Y = P.Y + b.Y, W = b.W, H = b.H }
	end
	local contents = button("ContentsBtn", board, inPop(row.Contents))
	local open = {}
	for j, b in row.Open do
		open[j] = button("Open" .. j, board, inPop(b))
	end
	if o.Ring then
		local ring = Instance.new("Frame")
		ring.Name = "FocusRing"
		ring.BackgroundTransparency = 1
		ring.Visible = false
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Parent = ring
		ring.Parent = board
	end
	local log: { string } = {}
	local x = { 0 }
	local pad = InventoryPad.new({
		Ring = board:FindFirstChild("FocusRing"),
		Layer = board,
		Back = back,
		GemPlus = gem,
		CoinPlus = coin,
		Shop = shop,
		Pixel = function(): number
			return 1
		end,
		OnFocus = function(obj: GuiObject?, kind: string, index: number?)
			table.insert(log, string.format("%s:%s:%s", if obj then obj.Name else "nil", kind, tostring(index)))
		end,
		OnContents = function()
			x[1] += 1
		end,
		Enabled = o.Enabled == true,
	})
	pad:Grid(cards, perRow or geo.PerRow)
	return {
		Board = board,
		Cards = cards,
		Back = back,
		Gem = gem,
		Coin = coin,
		Shop = shop,
		Contents = contents,
		Open = open,
		Log = log,
		X = x,
		Pad = pad,
	}
end

local function done(w: World)
	w.Pad:Destroy()
	w.Board:Destroy()
end

local function name(obj: Instance?): string
	return if obj ~= nil then obj.Name else "nil"
end

-- checks every link of `obj` by name: { Left, Right, Up, Down }
local function links(t: TestKit.Context, obj: GuiObject, expected: { string })
	local got = {
		name(obj.NextSelectionLeft),
		name(obj.NextSelectionRight),
		name(obj.NextSelectionUp),
		name(obj.NextSelectionDown),
	}
	t.expect(obj.Name .. " L R U D = " .. table.concat(got, " ")).toBe(obj.Name .. " L R U D = " .. table.concat(expected, " "))
end

local function close(t: TestKit.Context, label: string, actual: number?, expected: number, eps: number?)
	if type(actual) == "number" and math.abs(actual - expected) <= (eps or 1e-3) then
		t.expect(true).toBe(true)
	else
		t.expect(string.format("%s = %s", label, tostring(actual))).toBe(string.format("%s = %.4f", label, expected))
	end
end

return function(t: TestKit.Context)
	t.describe("the grid graph (D17)", function()
		t.it("links the 2 x 5 grid in reading order; ▲ from row 1 = the gem +, ▼ from the last row = BACK", function()
			local w = world(7)
			local c = w.Cards
			links(t, c[1], { "Card_1", "Card_2", "GemPlus", "Card_6" })
			links(t, c[2], { "Card_1", "Card_3", "GemPlus", "Card_7" })
			links(t, c[3], { "Card_2", "Card_4", "GemPlus", "Card_7" })
			links(t, c[5], { "Card_4", "Card_6", "GemPlus", "Card_7" })
			links(t, c[6], { "Card_5", "Card_7", "Card_1", "BackBtn" })
			links(t, c[7], { "Card_6", "Card_7", "Card_2", "BackBtn" })
			links(t, w.Gem, { "CoinPlus", "GemPlus", "GemPlus", "Card_5" })
			links(t, w.Coin, { "CoinPlus", "GemPlus", "CoinPlus", "Card_5" })
			links(t, w.Back, { "BackBtn", "BackBtn", "Card_6", "BackBtn" })
			done(w)
		end)
		t.it("walks like the console video: ring on the first crate, ▶ ▶ ▼ ▲, then back and up to the +", function()
			local w = world(7)
			local pad = w.Pad
			t.expect(pad:Default()).toBe(w.Cards[1])
			pad:Focus(pad:Default())
			local walk = {}
			for _, dir in { "Right", "Right", "Down", "Up", "Down", "Down", "Up", "Up", "Up", "Down", "Up", "Left", "Right", "Down" } do
				table.insert(walk, name(pad:_move(dir)))
			end
			t.expect(table.concat(walk, " ")).toBe(table.concat({
				"Card_2", "Card_3", "Card_7", "Card_2", -- the video's ▶ ▶ ▼ ▲
				"Card_7", "BackBtn", "Card_7", -- ▼ to BACK, ▲ back to the card you came from
				"Card_2", "GemPlus", "Card_2", -- ▲ to the gem +, ▼ back to the card you came from
				"GemPlus", "CoinPlus", "GemPlus", "Card_2",
			}, " "))
			done(w)
		end)
		t.it("the phone row: ▲ the gem +, ▼ BACK, ◀ ▶ along the row", function()
			local w = world(7, 999)
			local c = w.Cards
			links(t, c[1], { "Card_1", "Card_2", "GemPlus", "BackBtn" })
			links(t, c[4], { "Card_3", "Card_5", "GemPlus", "BackBtn" })
			links(t, c[7], { "Card_6", "Card_7", "GemPlus", "BackBtn" })
			links(t, w.Back, { "BackBtn", "BackBtn", "Card_1", "BackBtn" })
			t.expect(w.Pad:Inspect().PerRow).toBe(999)
			done(w)
		end)
		t.it("with no crates SHOP takes the grid's place", function()
			local w = world(0)
			t.expect(w.Pad:Default()).toBe(w.Shop)
			links(t, w.Shop, { "ShopBtn", "ShopBtn", "GemPlus", "BackBtn" })
			links(t, w.Gem, { "CoinPlus", "GemPlus", "GemPlus", "ShopBtn" })
			links(t, w.Back, { "BackBtn", "BackBtn", "ShopBtn", "BackBtn" })
			done(w)
		end)
		t.it("a card that leaves hands the ring to the card now at its place (M11)", function()
			local w = world(7)
			local c = w.Cards
			local pad = w.Pad
			pad:Focus(c[3])
			pad:Grid({ c[1], c[2], c[4], c[5], c[6], c[7] }, 5)
			t.expect(pad:Inspect().Focus).toBe("Card_4")
			t.expect(pad:Inspect().Index).toBe(3)
			-- the grid re-links: card 4 is third now, card 7 sixth (the second row's first)
			links(t, c[4], { "Card_2", "Card_5", "GemPlus", "Card_7" })
			links(t, c[7], { "Card_6", "Card_7", "Card_1", "BackBtn" })
			pad:Focus(c[7])
			pad:Grid({ c[1], c[2], c[4], c[5], c[6] }, 5)
			t.expect(pad:Inspect().Focus).toBe("Card_6")
			w.Shop.Visible = true
			pad:Grid({}, 5)
			t.expect(pad:Inspect().Focus).toBe("ShopBtn")
			done(w)
		end)
		t.it("the cards left re-link when one leaves (a row's end, BACK below)", function()
			local w = world(3)
			local pad = w.Pad
			pad:Grid({ w.Cards[1], w.Cards[2] }, 5)
			links(t, w.Cards[2], { "Card_1", "Card_2", "GemPlus", "BackBtn" })
			t.expect(pad:Inspect().Cards).toBe(2)
			done(w)
		end)
	end)

	t.describe("the pop-up (D17)", function()
		t.it("A opens it with the ring on x1; ◀ ▶ along its row; ▲ ▼ stay; nothing behind it is selectable", function()
			local w = world(7)
			local pad = w.Pad
			pad:Focus(w.Cards[2])
			pad:Popup({ w.Contents, w.Open[1], w.Open[2], w.Open[3] })
			local s = pad:Inspect()
			t.expect(s.Focus).toBe("Open1")
			t.expect(s.Kind).toBe("Button")
			t.expect(s.Index).toBe(2)
			t.expect(s.Popup).toBe(true)
			t.expect(s.Contents).toBe(true)
			links(t, w.Contents, { "ContentsBtn", "Open1", "ContentsBtn", "ContentsBtn" })
			links(t, w.Open[1], { "ContentsBtn", "Open2", "Open1", "Open1" })
			links(t, w.Open[3], { "Open2", "Open3", "Open3", "Open3" })
			for _, obj in { w.Cards[1], w.Cards[2], w.Cards[7], w.Back, w.Gem, w.Coin } do
				t.expect(obj.Name .. " selectable " .. tostring(obj.Selectable)).toBe(obj.Name .. " selectable false")
			end
			local walk = {}
			for _, dir in { "Left", "Left", "Right", "Right", "Right", "Right", "Up", "Down" } do
				table.insert(walk, name(pad:_move(dir)))
			end
			t.expect(table.concat(walk, " ")).toBe("ContentsBtn ContentsBtn Open1 Open2 Open3 Open3 Open3 Open3")
			done(w)
		end)
		t.it("closing (B / X / a tap outside) puts the ring back on its crate; the grid is selectable again", function()
			local w = world(7)
			local pad = w.Pad
			pad:Focus(w.Cards[2])
			pad:Popup({ w.Contents, w.Open[1], w.Open[2] })
			pad:_move("Right")
			pad:Popup(nil)
			local s = pad:Inspect()
			t.expect(s.Popup).toBe(false)
			t.expect(s.Focus).toBe("Card_2")
			for _, obj in { w.Cards[1], w.Cards[2], w.Cards[7], w.Back, w.Gem, w.Coin } do
				t.expect(obj.Name .. " selectable " .. tostring(obj.Selectable)).toBe(obj.Name .. " selectable true")
			end
			-- an empty row closes it too
			pad:Popup({ w.Contents, w.Open[1] })
			pad:Popup({})
			t.expect(pad:Inspect().Popup).toBe(false)
			t.expect(pad:Inspect().Focus).toBe("Card_2")
			done(w)
		end)
		t.it("re-lays (M12): the ring stays on its button, or takes the one now at its place", function()
			local w = world(7)
			local pad = w.Pad
			pad:Focus(w.Cards[2])
			pad:Popup({ w.Contents, w.Open[1], w.Open[2], w.Open[3] })
			pad:_move("Right")
			pad:_move("Right")
			t.expect(pad:Inspect().Focus).toBe("Open3")
			w.Open[3].Visible = false
			pad:Popup({ w.Contents, w.Open[1], w.Open[2] }) -- x7 shrank out: x1 x5 x7 -> x1 x2
			t.expect(pad:Inspect().Focus).toBe("Open2")
			links(t, w.Open[2], { "Open1", "Open2", "Open2", "Open2" })
			pad:_move("Left")
			pad:Popup({ w.Contents, w.Open[1], w.Open[2] })
			t.expect(pad:Inspect().Focus).toBe("Open1")
			pad:Popup(nil)
			t.expect(pad:Inspect().Focus).toBe("Card_2")
			done(w)
		end)
		t.it("opened by a tap or a click (no focus): the ring starts on x1 and goes back to that card", function()
			local w = world(7)
			local pad = w.Pad
			pad:Popup({ w.Contents, w.Open[1] }, { Card = w.Cards[5] })
			t.expect(pad:Inspect().Focus).toBe("Open1")
			pad:Popup(nil)
			t.expect(pad:Inspect().Focus).toBe("Card_5")
			pad:Popup({ w.Contents, w.Open[1], w.Open[2] }, { Focus = w.Open[2], Card = w.Cards[1] })
			t.expect(pad:Inspect().Focus).toBe("Open2")
			pad:Popup(nil)
			t.expect(pad:Inspect().Focus).toBe("Card_1")
			done(w)
		end)
		t.it("X = CONTENTS while the pop-up is open, only on a pad (CAS priority 3101)", function()
			local w = world(7)
			local pad = w.Pad
			t.expect(InventoryPad.Priority).toBe(3101)
			pad:Focus(w.Cards[2])
			pad:Popup({ w.Contents, w.Open[1] })
			t.expect(pad:_x()).toBe(false) -- mouse / touch: no X
			t.expect(pad:Inspect().XWanted).toBe(false)
			pad:SetEnabled(true)
			t.expect(pad:Inspect().XWanted).toBe(true)
			t.expect(pad:Inspect().XBound).toBe(false) -- Edit and specs never bind
			t.expect(pad:_x()).toBe(true)
			t.expect(w.X[1]).toBe(1)
			pad:Popup(nil)
			t.expect(pad:Inspect().XWanted).toBe(false)
			t.expect(pad:_x()).toBe(false)
			t.expect(w.X[1]).toBe(1)
			done(w)
		end)
		t.it("a consumable's row has no CONTENTS, so X does nothing (D3)", function()
			local w = world(7, nil, { Enabled = true })
			local pad = w.Pad
			pad:Focus(w.Cards[6])
			pad:Popup({ w.Open[1], w.Open[2] })
			t.expect(pad:Inspect().Contents).toBe(false)
			t.expect(pad:Inspect().XWanted).toBe(false)
			t.expect(pad:_x()).toBe(false)
			t.expect(pad:Inspect().Focus).toBe("Open1")
			done(w)
		end)
	end)

	t.describe("selection images (the Lobby Minimal kit's v5 fix)", function()
		t.it("every object the pad links draws no selection box of Roblox's or UiFx's", function()
			local w = world(7)
			w.Pad:Popup({ w.Contents, w.Open[1], w.Open[2], w.Open[3] })
			local blank = w.Cards[1].SelectionImageObject
			t.expect(blank).never.toBeNil()
			local b = blank :: GuiObject
			t.expect(b.BackgroundTransparency).toBe(1)
			t.expect(b.Size).toBe(UDim2.fromScale(0, 0))
			local all: { GuiObject } = { w.Back, w.Gem, w.Coin, w.Shop, w.Contents }
			for _, c in w.Cards do
				table.insert(all, c)
			end
			for _, o in w.Open do
				table.insert(all, o)
			end
			for _, obj in all do
				t.expect(obj.Name .. " " .. tostring(obj.SelectionImageObject == blank)).toBe(obj.Name .. " true")
			end
			done(w)
		end)
		t.it("keeps the blank when something swaps its own ring in (UiFx's deferred adoption)", function()
			local w = world(3)
			local blank = w.Cards[2].SelectionImageObject
			local other = Instance.new("Frame")
			w.Cards[2].SelectionImageObject = other
			w.Back.SelectionImageObject = other
			task.wait()
			t.expect(w.Cards[2].SelectionImageObject == blank).toBe(true)
			t.expect(w.Back.SelectionImageObject == blank).toBe(true)
			other:Destroy()
			done(w)
		end)
	end)

	t.describe("the ring (M15, E9)", function()
		t.it("fades in on a pad and glides 0.12 s Cubic Out to the next target", function()
			local w = world(7, nil, { Enabled = true })
			local pad = w.Pad
			pad:Focus(w.Cards[1])
			pad:Step(0)
			local s = pad:Inspect()
			-- appearing: no glide, the ring starts on the target (the card's box + 8 px on every side)
			close(t, "ring X", s.Ring.X, 260 - 8)
			close(t, "ring Y", s.Ring.Y, 205 - 8)
			close(t, "ring W", s.Ring.W, 270 + 16)
			close(t, "ring H", s.Ring.H, 335 + 16)
			close(t, "alpha at 0", s.Ring.Alpha, 0)
			pad:Step(0.06)
			close(t, "alpha half way (Quad Out)", pad:Inspect().Ring.Alpha, 0.75)
			pad:Step(0.06)
			close(t, "alpha in", pad:Inspect().Ring.Alpha, 1)
			local ring = w.Board:FindFirstChild("FocusRing") :: Frame
			t.expect(ring).never.toBeNil()
			t.expect(ring.Visible).toBe(true)
			close(t, "ring Position X", ring.Position.X.Scale, (252 + 286 / 2) / 1920)
			close(t, "ring Size Y", ring.Size.Y.Scale, 351 / 1080)
			pad:Focus(w.Cards[2])
			pad:Step(0.06)
			-- half the time: Cubic Out 0.875 of the way from card 1 to card 2
			close(t, "gliding X", pad:Inspect().Ring.X, 252 + (546 - 252) * 0.875)
			t.expect(pad:Inspect().Ring.Gliding).toBe(true)
			pad:Step(0.07)
			close(t, "landed X", pad:Inspect().Ring.X, 546)
			t.expect(pad:Inspect().Ring.Gliding).toBe(false)
			done(w)
		end)
		t.it("follows its target's live box (a scroll, the hover growth)", function()
			local w = world(7, nil, { Enabled = true })
			local pad = w.Pad
			pad:Focus(w.Cards[2])
			pad:Step(0.2)
			w.Cards[2].Position += UDim2.fromOffset(-100, 0)
			pad:Step(0.01)
			close(t, "scrolled", pad:Inspect().Ring.X, 546 - 100)
			local grow = Instance.new("UIScale")
			grow.Scale = 1.04
			grow.Parent = w.Cards[2]
			pad:Step(0.01)
			close(t, "grown", pad:Inspect().Ring.W, 270 * 1.04 + 16, 0.01)
			done(w)
		end)
		t.it("hides on mouse / touch, when the focus goes and when its target hides", function()
			local w = world(7, nil, { Enabled = true })
			local pad = w.Pad
			pad:Focus(w.Cards[1])
			pad:Step(0.2)
			pad:SetEnabled(false)
			pad:Step(0.12)
			close(t, "disabled", pad:Inspect().Ring.Alpha, 0)
			local ring = w.Board:FindFirstChild("FocusRing") :: Frame
			t.expect(ring.Visible).toBe(false)
			pad:SetEnabled(true)
			pad:Step(0.12)
			close(t, "enabled", pad:Inspect().Ring.Alpha, 1)
			w.Cards[1].Visible = false
			pad:Step(0.12)
			close(t, "target hidden", pad:Inspect().Ring.Alpha, 0)
			w.Cards[1].Visible = true
			pad:Step(0.12)
			close(t, "target back", pad:Inspect().Ring.Alpha, 1)
			pad:Focus(nil)
			pad:Step(0.12)
			close(t, "no focus", pad:Inspect().Ring.Alpha, 0)
			t.expect(pad:Inspect().Kind).toBe("None")
			done(w)
		end)
		t.it("uses the template's FocusRing when given, else makes its own (removed on Destroy)", function()
			local w = world(3, nil, { Ring = true, Enabled = true })
			local rings = 0
			for _, child in w.Board:GetChildren() do
				if child.Name == "FocusRing" then
					rings += 1
				end
			end
			t.expect(rings).toBe(1)
			w.Pad:Focus(w.Cards[1])
			w.Pad:Step(0.2)
			local stroke = (w.Board:FindFirstChild("FocusRing") :: Frame):FindFirstChildOfClass("UIStroke") :: UIStroke
			close(t, "the template's stroke shows", stroke.Transparency, 0)
			done(w)
			local v = world(3)
			t.expect(v.Board:FindFirstChild("FocusRing")).never.toBeNil()
			v.Pad:Destroy()
			t.expect(v.Board:FindFirstChild("FocusRing")).toBeNil()
			v.Board:Destroy()
		end)
		t.it("ringBox grows a box by the pad on every side", function()
			t.expect(InventoryPad.ringBox({ X = 10, Y = 20, W = 30, H = 40 }, 8)).toEqual({ X = 2, Y = 12, W = 46, H = 56 })
		end)
	end)

	t.describe("lifecycle", function()
		t.it("OnFocus reports every move with its kind and index", function()
			local w = world(7)
			local pad = w.Pad
			pad:Focus(w.Cards[3])
			pad:_move("Up")
			pad:_move("Left")
			pad:Focus(w.Back)
			pad:Popup({ w.Contents, w.Open[1] }, { Card = w.Cards[3] })
			pad:Popup(nil)
			pad:Focus(nil)
			t.expect(table.concat(w.Log, " ")).toBe(table.concat({
				"Card_3:Card:3",
				"GemPlus:Plus:2",
				"CoinPlus:Plus:1",
				"BackBtn:Back:nil",
				"Open1:Button:2",
				"Card_3:Card:3",
				"nil:None:nil",
			}, " "))
			done(w)
		end)
		t.it("Destroy restores what it changed and goes quiet", function()
			local w = world(7)
			local pad = w.Pad
			pad:Focus(w.Cards[1])
			pad:Popup({ w.Contents, w.Open[1] })
			t.expect(w.Cards[4].Selectable).toBe(false)
			pad:Destroy()
			t.expect(w.Cards[4].Selectable).toBe(true)
			t.expect(w.Back.Selectable).toBe(true)
			pad:Grid(w.Cards, 5)
			pad:Focus(w.Cards[2])
			pad:Popup(nil)
			pad:Step(0.1)
			pad:SetEnabled(true)
			pad:Destroy()
			t.expect(pad:_x()).toBe(false)
			t.expect(pad:_move("Right")).toBeNil()
			w.Board:Destroy()
		end)
	end)
end
