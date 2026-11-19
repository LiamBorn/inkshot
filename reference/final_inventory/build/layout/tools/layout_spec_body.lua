
local EPS = 1e-3

-- a number check that names what it checks when it fails
local function close(t: TestKit.Context, label: string, actual: number?, expected: number, eps: number?)
	if type(actual) == "number" and math.abs(actual - expected) <= (eps or EPS) then
		t.expect(true).toBe(true)
	else
		t.expect(string.format("%s = %s", label, tostring(actual))).toBe(string.format("%s = %.4f", label, expected))
	end
end

local function sameBox(t: TestKit.Context, label: string, b: any, arr: { number })
	close(t, label .. ".X", b.X, arr[1])
	close(t, label .. ".Y", b.Y, arr[2])
	close(t, label .. ".W", b.W, arr[3])
	close(t, label .. ".H", b.H, arr[4])
end

local function rotatedHalf(w: number, h: number, deg: number): (number, number)
	local r = math.rad(deg)
	local c, s = math.abs(math.cos(r)), math.abs(math.sin(r))
	return (w * c + h * s) / 2, (w * s + h * c) / 2
end

local function inside(inner: { number }, outer: any): boolean
	-- inner = { left, top, right, bottom }
	return inner[1] >= outer.X - 1e-6
		and inner[2] >= outer.Y - 1e-6
		and inner[3] <= outer.X + outer.W + 1e-6
		and inner[4] <= outer.Y + outer.H + 1e-6
end

local function overlaps(a: any, b: any): boolean
	return a.X < b.X + b.W and b.X < a.X + a.W and a.Y < b.Y + b.H and b.Y < a.Y + a.H
end

local function finiteAll(value: any, path: string, bad: { string })
	if type(value) == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			table.insert(bad, path)
		end
	elseif type(value) == "table" then
		for k, v in value do
			finiteAll(v, path .. "." .. tostring(k), bad)
		end
	end
end

local MODES = { "PC", "Wide", "Console", "Tablet", "Phone" }
local BOARD_MODES = { "PC", "Wide", "Console", "Tablet" }

return function(t: TestKit.Context)
	t.describe("InventoryLayout.mode", function()
		t.it("picks the layout from the device and the screen (PLAN §6)", function()
			local wideEdge = 16 / 9 + 0.01
			local cases: { { any } } = {
				{ Vector2.new(1920, 1080), "Mouse", "PC" },
				{ Vector2.new(1280, 720), "Mouse", "PC" },
				{ Vector2.new(1440, 900), "Mouse", "PC" },
				{ Vector2.new(1024, 768), "Mouse", "PC" },
				{ Vector2.new(1080 * (wideEdge - 0.005), 1080), "Mouse", "PC" },
				{ Vector2.new(1080 * (wideEdge + 0.005), 1080), "Mouse", "Wide" },
				{ Vector2.new(2560, 1080), "Mouse", "Wide" },
				{ Vector2.new(3440, 1440), "Mouse", "Wide" },
				{ Vector2.new(1920, 1080), "Gamepad", "Console" },
				{ Vector2.new(2560, 1080), "Gamepad", "Console" },
				{ Vector2.new(844, 390), "Touch", "Phone" },
				{ Vector2.new(932, 430), "Touch", "Phone" },
				{ Vector2.new(640, 360), "Touch", "Phone" },
				{ Vector2.new(390, 844), "Touch", "Phone" },
				{ Vector2.new(1000, 499), "Touch", "Phone" },
				{ Vector2.new(1000, 500), "Touch", "Tablet" },
				{ Vector2.new(1024, 768), "Touch", "Tablet" },
				{ Vector2.new(1366, 1024), "Touch", "Tablet" },
				{ Vector2.new(960, 600), "Touch", "Tablet" },
				{ Vector2.zero, "Touch", "Tablet" },
				{ Vector2.zero, "Mouse", "PC" },
				{ Vector2.new(1, 1), "Gamepad", "Console" },
			}
			for _, c in cases do
				local label = tostring(c[1]) .. " " .. tostring(c[2])
				t.expect(label .. " -> " .. InventoryLayout.mode(c[1], c[2])).toBe(label .. " -> " .. c[3])
			end
			t.expect(InventoryLayout.mode(nil, nil)).toBe("PC")
		end)
	end)

	t.describe("InventoryLayout.geometry against the preview engine", function()
		for _, F in FIXTURE do
			t.it(F.Name .. ": every box for n = 0..12 is the preview's", function()
				for n = 0, 12 do
					local geo = InventoryLayout.geometry(F.Mode, n, F.Viewport)
					local tag = F.Name .. " n=" .. n
					t.expect(geo.Mode).toBe(F.Mode)
					t.expect(geo.Count).toBe(n)
					close(t, tag .. " Canvas.W", geo.Canvas.W, F.W)
					close(t, tag .. " Canvas.H", geo.Canvas.H, F.H)
					close(t, tag .. " CardK", geo.CardK, F.K)
					t.expect(#geo.Cards).toBe(n)
					for i = 1, n do
						sameBox(t, tag .. " card " .. i, geo.Cards[i], { F.Slots[i][1], F.Slots[i][2], 270 * F.K, 335 * F.K })
						t.expect(geo.Cards[i].Slot).toBe(i - 1)
					end
					local spots = F.Spots[n]
					t.expect(#geo.Splats).toBe(#spots)
					for j, sp in spots do
						local s = geo.Splats[j]
						local b = F.Behind[j]
						close(t, tag .. " splat " .. j .. " CX", s.CX, sp[1])
						close(t, tag .. " splat " .. j .. " CY", s.CY, sp[2])
						close(t, tag .. " splat " .. j .. " W", s.W, b[1])
						close(t, tag .. " splat " .. j .. " H", s.H, b[2])
						close(t, tag .. " splat " .. j .. " X", s.X, sp[1] - b[1] / 2)
						close(t, tag .. " splat " .. j .. " Rotation", s.Rotation, -b[3])
						close(t, tag .. " splat " .. j .. " GX", s.GX, sp[1] - geo.Grid.X)
						close(t, tag .. " splat " .. j .. " GY", s.GY, sp[2] - geo.Grid.Y)
					end
					t.expect(geo.Splats[1] == nil or geo.Splats[1].Name == "TopRight").toBe(true)
					close(t, tag .. " Popup.X", geo.Popup.X, F.Pop[1])
					close(t, tag .. " Popup.Y", geo.Popup.Y, F.Pop[2])
					close(t, tag .. " Popup.K", geo.Popup.K, F.Pop[3])
					close(t, tag .. " Popup.W", geo.Popup.W, 635.52 * F.Pop[3])
					close(t, tag .. " Popup.H", geo.Popup.H, 308.16 * F.Pop[3])
					sameBox(t, tag .. " Back", geo.Back, F.Back)
					close(t, tag .. " Back.TextSize", geo.Back.TextSize, F.Back[5])
					sameBox(t, tag .. " TopBar", geo.TopBar, F.TopBar)
					sameBox(t, tag .. " Empty", geo.Empty, F.Empty)
					for _, key in { "Coins", "Gems" } do
						local C, G = (F :: any)[key], geo[key]
						sameBox(t, tag .. " " .. key .. ".Hold", G.Hold, C.Hold)
						sameBox(t, tag .. " " .. key .. ".Plus", G.Plus, C.Plus)
						sameBox(t, tag .. " " .. key .. ".Amount", G.Amount, C.Num)
						close(t, tag .. " " .. key .. ".Amount.TextSize", G.Amount.TextSize, C.NumFs)
						sameBox(t, tag .. " " .. key .. ".Icon", G.Icon, C.Icon)
					end
					close(t, tag .. " Text.Name", geo.Text.Name, F.Text.Name)
					close(t, tag .. " Text.Sub", geo.Text.Sub, F.Text.Sub)
					close(t, tag .. " Text.Count", geo.Text.Count, F.Text.Count)
					if F.StripY ~= nil then
						-- the phone row: the strip's box, its content and scroll (a < 12 px scroll is snapped to none)
						close(t, tag .. " Grid.Y", geo.Grid.Y, F.StripY[1])
						close(t, tag .. " Grid.H", geo.Grid.H, F.StripY[2] - F.StripY[1])
						-- (the preview floors the strip at 4 cards; it fits the cards you have here, the same from 4 on)
						local contentW = if n >= 4 then F.ContentW[n] else 44 + n * 263 + 10
						local maxScroll = math.max(0, contentW - F.W)
						local snapped = maxScroll <= 12
						close(t, tag .. " MaxScroll", geo.Grid.MaxScroll, if snapped then 0 else maxScroll)
						close(t, tag .. " ContentW", geo.Grid.ContentW, if snapped then F.W else contentW)
						t.expect(geo.Grid.Axis).toBe(if snapped then "None" else "X")
						if n >= 4 and not snapped then
							close(t, tag .. " MaxScroll = the preview's", geo.Grid.MaxScroll, F.MaxScroll[n])
						end
					end
				end
			end)
		end
	end)

	t.describe("canvas, scale and pins", function()
		t.it("PC: the board at 100 % on 16:9, fitted otherwise, no pins", function()
			local g = InventoryLayout.geometry("PC", 7, Vector2.new(1920, 1080))
			close(t, "scale", g.Scale, 1)
			close(t, "aspect", g.Aspect, 16 / 9)
			t.expect(g.BoardScale).toBe(1)
			t.expect(g.Pins.Left).toBe(0)
			t.expect(g.Pins.Right).toBe(0)
			close(t, "720p scale", InventoryLayout.geometry("PC", 7, Vector2.new(1280, 720)).Scale, 2 / 3)
			close(t, "16:10 scale", InventoryLayout.geometry("PC", 7, Vector2.new(1440, 900)).Scale, 0.75)
		end)
		t.it("Wide: BACK + the top bar pin left, coins / gems right (D16)", function()
			local g = InventoryLayout.geometry("Wide", 7, Vector2.new(2520, 1080))
			close(t, "scale", g.Scale, 1)
			close(t, "pin left", g.Pins.Left, -300)
			close(t, "pin right", g.Pins.Right, 300)
			close(t, "BACK on screen", InventoryLayout.pinned(g, g.Back, "Left").X, 17 - 300)
			close(t, "gem + on screen", InventoryLayout.pinned(g, g.Gems.Plus, "Right").X, 1823.2 + 300)
			local u = InventoryLayout.geometry("Wide", 7, Vector2.new(3440, 1440))
			close(t, "3440 scale", u.Scale, 1440 / 1080)
			close(t, "3440 pin", u.Pins.Right, (3440 / (1440 / 1080) - 1920) / 2)
			-- the gem "+" ends inside the screen, BACK starts at its left edge
			local right = InventoryLayout.pinned(u, u.Gems.Plus, "Right")
			t.expect(right.X + right.W).toBeLessThanOrEqual(1920 + 2 * u.Pins.Right)
			t.expect(InventoryLayout.pinned(u, u.Back, "Left").X).toBeGreaterThanOrEqual(-u.Pins.Right)
		end)
		t.it("Console: the board x0.92 for the title-safe area, a B glyph beside BACK", function()
			local g = InventoryLayout.geometry("Console", 7, Vector2.new(1920, 1080))
			t.expect(g.BoardScale).toBe(0.92)
			close(t, "scale", g.Scale, 0.92)
			t.expect(g.Pins.Left).toBe(0)
			sameBox(t, "B glyph", g.Glyph.B, { 17 + 265.29 + 14, 990, 44, 44 })
			t.expect(InventoryLayout.geometry("PC", 7).Glyph).toBeNil()
		end)
		t.it("Tablet / Phone: the touch canvas fills the screen (height 800 / 507)", function()
			local tab = InventoryLayout.geometry("Tablet", 7, Vector2.new(1180, 820))
			close(t, "tablet W", tab.Canvas.W, 800 * 1180 / 820)
			close(t, "tablet fills", tab.Scale, 1180 / tab.Canvas.W)
			close(t, "tablet fills (H)", tab.Scale, 820 / 800)
			local four3 = InventoryLayout.geometry("Tablet", 7, Vector2.new(1024, 768))
			close(t, "4:3 W", four3.Canvas.W, 1067)
			close(t, "4:3 scale", four3.Scale, 1024 / 1067)
			local ph = InventoryLayout.geometry("Phone", 7, Vector2.new(844, 390))
			close(t, "phone W", ph.Canvas.W, 507 * 844 / 390)
			close(t, "phone scale", ph.Scale, 390 / 507)
			close(t, "phone aspect", ph.Aspect, 844 / 390)
			local old = InventoryLayout.geometry("Phone", 7, Vector2.new(480, 320))
			close(t, "3:2 phone W (min)", old.Canvas.W, 900)
			close(t, "3:2 phone scale", old.Scale, 480 / 900)
		end)
		t.it("an unknown viewport lays out the mode's reference screen", function()
			for _, mode in MODES do
				local g = InventoryLayout.geometry(mode, 7, Vector2.zero)
				local ref = InventoryLayout.Constants.Reference[mode]
				t.expect(g.Viewport).toBe(ref)
				close(t, mode .. " scale", g.Scale, if mode == "Console" then 0.92 else 1)
			end
			t.expect(InventoryLayout.geometry("Nope", 3).Mode).toBe("PC")
		end)
	end)

	t.describe("the grid", function()
		t.it("two rows show on the board and the tablet; more rows scroll by rows (D14)", function()
			for _, mode in BOARD_MODES do
				for n = 0, 12 do
					local g = InventoryLayout.geometry(mode, n)
					local k = g.CardK
					if n <= 10 then
						t.expect(mode .. n .. g.Grid.Axis).toBe(mode .. n .. "None")
						t.expect(g.Grid.MaxScroll).toBe(0)
						close(t, mode .. " ContentH", g.Grid.ContentH, g.Grid.H)
					else
						t.expect(g.Grid.Axis).toBe("Y")
						close(t, mode .. " MaxScroll", g.Grid.MaxScroll, 381 * k)
						close(t, mode .. " ContentH", g.Grid.ContentH, g.Grid.H + 381 * k)
						close(t, mode .. " Step", g.Grid.Step, 381 * k)
					end
					close(t, mode .. " ContentW", g.Grid.ContentW, g.Grid.W)
					for i, c in g.Cards do
						close(t, mode .. " card " .. i .. " GX", c.GX, c.X - g.Grid.X)
						close(t, mode .. " card " .. i .. " GY", c.GY, c.Y - g.Grid.Y)
					end
				end
			end
		end)
		t.it("nothing the grid holds is clipped: hover, the count splat's stamp, the corner splats", function()
			for _, mode in BOARD_MODES do
				for n = 1, 10 do
					local g = InventoryLayout.geometry(mode, n)
					local k = g.CardK
					local hx, hy = rotatedHalf(87.17, 85.45, 10.41)
					for i, c in g.Cards do
						local grow = 0.02
						local scx, scy = c.X + 4.6 * k, c.Y + 3.9 * k
						t.expect(mode .. n .. " card " .. i .. " in grid: " .. tostring(inside({
							math.min(c.X - c.W * grow, scx - 1.6 * hx * k),
							math.min(c.Y - c.H * grow, scy - 1.6 * hy * k),
							c.X + c.W * (1 + grow),
							c.Y + c.H * (1 + grow) + 20 * k,
						}, g.Grid))).toBe(mode .. n .. " card " .. i .. " in grid: true")
					end
					for j, s in g.Splats do
						local ex, ey = rotatedHalf(s.W, s.H, s.Turn)
						t.expect(mode .. n .. " splat " .. j .. " in grid: " .. tostring(inside({ s.CX - ex, s.CY - ey, s.CX + ex, s.CY + ey }, g.Grid)))
							.toBe(mode .. n .. " splat " .. j .. " in grid: true")
					end
				end
			end
		end)
		t.it("the phone row: one row, a strip that scrolls sideways with soft ends (M14, E8)", function()
			for n = 0, 12 do
				local g = InventoryLayout.geometry("Phone", n)
				t.expect(g.PerRow).toBe(999)
				t.expect(g.Rows).toBe(if n > 0 then 1 else 0)
				t.expect(g.Grid.SoftStart).toBe(22)
				t.expect(g.Grid.SoftEnd).toBe(30)
				close(t, "phone step", g.Grid.Step, 263)
				for i, c in g.Cards do
					close(t, "phone card " .. i .. " GY", c.GY, 50)
					t.expect(c.Row).toBe(0)
					t.expect(c.Col).toBe(i - 1)
				end
			end
			close(t, "10 cards: 1,587 px to scroll (PLAN §6)", InventoryLayout.geometry("Phone", 10).Grid.MaxScroll, 1587)
		end)
		t.it("the cards never cover BACK, the coin / gem bars or Roblox's top bar", function()
			for _, mode in MODES do
				for _, n in { 1, 5, 7, 10 } do
					local g = InventoryLayout.geometry(mode, n)
					for i, c in g.Cards do
						for _, other in { g.Back, g.TopBar, g.Coins.Hold, g.Gems.Hold, g.Coins.Plus, g.Gems.Plus } do
							t.expect(mode .. n .. " card " .. i .. " overlaps: " .. tostring(overlaps(c, other)))
								.toBe(mode .. n .. " card " .. i .. " overlaps: false")
						end
					end
				end
			end
		end)
		t.it("the pop-up and its X stay on the canvas", function()
			local views = {
				PC = { Vector2.new(1920, 1080) },
				Wide = { Vector2.new(2520, 1080) },
				Console = { Vector2.new(1920, 1080) },
				Tablet = { Vector2.new(1024, 768), Vector2.new(1180, 820), Vector2.new(1366, 1024) },
				Phone = { Vector2.new(844, 390), Vector2.new(932, 430), Vector2.new(640, 360), Vector2.new(480, 320) },
			}
			for mode, list in views do
				for _, vp in list do
					local g = InventoryLayout.geometry(mode, 7, vp)
					local P = g.Popup
					local label = mode .. " " .. tostring(vp)
					-- the X's 120 px hit box sits on the Box's top-right corner; the border splat dips under its bottom-left
					t.expect(label .. " left " .. tostring(P.X >= 0)).toBe(label .. " left true")
					t.expect(label .. " right " .. tostring(P.X + 697.3 * P.K <= g.Canvas.W + 1e-6)).toBe(label .. " right true")
					t.expect(label .. " top " .. tostring(P.Y - 60.6 * P.K >= 0)).toBe(label .. " top true")
					t.expect(label .. " bottom " .. tostring(P.Y + 347 * P.K <= g.Canvas.H + 1e-6)).toBe(label .. " bottom true")
				end
			end
		end)
	end)

	t.describe("touch sizes (PLAN §6: text >= 14 pt, taps >= 44 pt)", function()
		local devices = {
			{ "Phone", Vector2.new(844, 390) },
			{ "Phone", Vector2.new(932, 430) },
			{ "Tablet", Vector2.new(1024, 768) },
			{ "Tablet", Vector2.new(1180, 820) },
		}
		t.it("every text is at least 14 pt", function()
			for _, d in devices do
				local g = InventoryLayout.geometry(d[1], 7, d[2])
				for key, pt in g.TextPt do
					t.expect(d[1] .. " " .. key .. " >= 14 pt: " .. tostring(pt >= 14 - 0.01))
						.toBe(d[1] .. " " .. key .. " >= 14 pt: true")
				end
			end
		end)
		t.it("every tap target is at least 44 pt (with its hit box)", function()
			for _, d in devices do
				local g = InventoryLayout.geometry(d[1], 7, d[2])
				local P = g.Popup
				local targets: { any } = { g.Back, g.Coins.Plus, g.Gems.Plus, g.Empty.Shop }
				for _, c in g.Cards do
					table.insert(targets, c)
				end
				local row = InventoryLayout.popupRow({ 1, 5, 10 }, "Crate", P.K)
				for _, b in { row.Contents, row.Open[1], row.Open[2], row.Open[3] } do
					table.insert(targets, { X = P.X + b.X, Y = P.Y + b.Y, W = b.W, H = b.H })
				end
				table.insert(targets, { X = P.X + 577.3 * P.K, Y = P.Y - 60.6 * P.K, W = 120 * P.K, H = 120 * P.K })
				for i, b in targets do
					local hit = InventoryLayout.hitBox(g, b)
					local pt = math.min(hit.W, hit.H) * g.Scale
					t.expect(d[1] .. " target " .. i .. " >= 44 pt: " .. tostring(pt >= 44 - 1e-6)).toBe(d[1] .. " target " .. i .. " >= 44 pt: true")
					close(t, "hit box keeps its centre X", hit.X + hit.W / 2, b.X + b.W / 2)
					close(t, "hit box keeps its centre Y", hit.Y + hit.H / 2, b.Y + b.H / 2)
				end
			end
		end)
		t.it("the board modes add no hit areas", function()
			local g = InventoryLayout.geometry("PC", 7)
			t.expect(g.MinTap).toBe(0)
			sameBox(t, "PC + hit box", InventoryLayout.hitBox(g, g.Coins.Plus), { 1593.3, 38.2, 34.7, 34.7 })
		end)
	end)

	t.describe("InventoryLayout.popupRow (rowLayout)", function()
		t.it("matches the preview for every amount set at k 1 / 1.1 / 1.14", function()
			for _, R in ROWS do
				local row = InventoryLayout.popupRow(R.Amounts, "Crate", R.K)
				local tag = string.format("k %.2f {%s}", R.K, table.concat(R.Amounts, ","))
				close(t, tag .. " CONTENTS", row.Contents.X, R.Contents)
				close(t, tag .. " CONTENTS.Y", row.Contents.Y, 229.48 * R.K)
				close(t, tag .. " CONTENTS.W", row.Contents.W, 159 * R.K)
				close(t, tag .. " CONTENTS.H", row.Contents.H, 50 * R.K)
				t.expect(#row.Open).toBe(#R.Amounts)
				for j, x in R.Open do
					close(t, tag .. " x" .. R.Amounts[j], row.Open[j].X, x)
					close(t, tag .. " x" .. R.Amounts[j] .. ".W", row.Open[j].W, 75 * R.K)
					t.expect(row.Open[j].Label).toBe("x" .. R.Amounts[j])
					t.expect(row.Open[j].Amount).toBe(R.Amounts[j])
				end
			end
		end)
		t.it("keeps the user's gaps and centre: 64 after CONTENTS, 24 between, centred on Box x 304", function()
			for _, am in { { 1 }, { 1, 3 }, { 1, 5, 7 }, { 1, 5, 10 } } do
				local row = InventoryLayout.popupRow(am, "Crate")
				close(t, "64 after CONTENTS", row.Open[1].X - (row.Contents.X + row.Contents.W), 64)
				for j = 2, #am do
					close(t, "24 between", row.Open[j].X - (row.Open[j - 1].X + row.Open[j - 1].W), 24)
				end
				local last = row.Open[#am]
				close(t, "centred", (row.Contents.X + last.X + last.W) / 2, 304)
			end
			local frame = InventoryLayout.popupRow({ 1, 5, 10 }, "Crate")
			close(t, "the frame's CONTENTS", frame.Contents.X, 56)
			close(t, "the frame's x1", frame.Open[1].X, 279)
			close(t, "the frame's x5", frame.Open[2].X, 378)
			close(t, "the frame's x10", frame.Open[3].X, 477)
		end)
		t.it("a consumable puts its Desc in CONTENTS' slot (D3)", function()
			local crate = InventoryLayout.popupRow({ 1, 5 }, "Crate")
			local use = InventoryLayout.popupRow({ 1, 5 }, "Consumable")
			t.expect(use.Contents).toBeNil()
			t.expect(crate.Desc).toBeNil()
			sameBox(t, "Desc", use.Desc, { crate.Contents.X, crate.Contents.Y, crate.Contents.W, crate.Contents.H })
			close(t, "same amounts", use.Open[2].X, crate.Open[2].X)
			t.expect(#InventoryLayout.popupRow(nil, "Crate").Open).toBe(0)
			close(t, "alone, centred", InventoryLayout.popupRow({}, "Crate").Contents.X, 224.5)
		end)
	end)

	t.describe("InventoryLayout.reflow (M11)", function()
		t.it("slides every card after the one that left one place back, in order", function()
			t.expect(InventoryLayout.reflow(7, 4)).toEqual({
				{ From = 5, To = 4, Order = 1 },
				{ From = 6, To = 5, Order = 2 },
				{ From = 7, To = 6, Order = 3 },
			})
			t.expect(#InventoryLayout.reflow(7, 1)).toBe(6)
			t.expect(InventoryLayout.reflow(7, 7)).toEqual({})
			t.expect(InventoryLayout.reflow(0, 1)).toEqual({})
			t.expect(InventoryLayout.reflow(7, 0)).toEqual({})
			t.expect(InventoryLayout.reflow(7, 8)).toEqual({})
		end)
		t.it("the first of a row moves up to the end of the row above; the corners follow (D31)", function()
			local g = InventoryLayout.geometry("PC", 7)
			local move = InventoryLayout.reflow(7, 2)[4]
			t.expect(move.From).toBe(6)
			local from = InventoryLayout.cardBox(g, move.From - 1)
			local to = InventoryLayout.cardBox(g, move.To - 1)
			t.expect(from.Row).toBe(1)
			t.expect(from.Col).toBe(0)
			t.expect(to.Row).toBe(0)
			t.expect(to.Col).toBe(4)
			local after = InventoryLayout.geometry("PC", 6)
			close(t, "bottom-right corner follows the new last card", after.Splats[2].CX, 260 + 270 - 4)
		end)
	end)

	t.describe("helpers", function()
		t.it("cardBox is any slot's Cards entry", function()
			for _, mode in MODES do
				local g = InventoryLayout.geometry(mode, 12)
				for i, c in g.Cards do
					local b = InventoryLayout.cardBox(g, i - 1)
					t.expect(b).toEqual(c)
				end
			end
		end)
		t.it("scrollFor brings a card into view (rows on the board, whole cards on the phone)", function()
			local ph = InventoryLayout.geometry("Phone", 7)
			close(t, "first card", InventoryLayout.scrollFor(ph, 1, 0), 0)
			close(t, "last card", InventoryLayout.scrollFor(ph, 7, 0), ph.Grid.MaxScroll)
			close(t, "back to the first", InventoryLayout.scrollFor(ph, 1, ph.Grid.MaxScroll), 0)
			close(t, "a card in view stays", InventoryLayout.scrollFor(ph, 3, 0), 0)
			local pc = InventoryLayout.geometry("PC", 12)
			close(t, "row 3", InventoryLayout.scrollFor(pc, 11, 0), 381)
			close(t, "row 1 again", InventoryLayout.scrollFor(pc, 1, 381), 0)
			close(t, "row 2 is in view either way", InventoryLayout.scrollFor(pc, 6, 381), 381)
			close(t, "nothing to scroll", InventoryLayout.scrollFor(InventoryLayout.geometry("PC", 7), 7, 50), 0)
			close(t, "clamped", InventoryLayout.clampScroll(ph, 1e6), ph.Grid.MaxScroll)
			close(t, "clamped low", InventoryLayout.clampScroll(ph, -5), 0)
		end)
		t.it("bar is the preview's thin bar under the phone row", function()
			local ph = InventoryLayout.geometry("Phone", 7)
			local w = math.max(40, 1097 * 1097 / ph.Grid.ContentW) - 20
			local a = InventoryLayout.bar(ph, 0)
			t.expect(a.Visible).toBe(true)
			sameBox(t, "bar at 0", a, { 10, 434, w, 6 })
			close(t, "bar at the end", InventoryLayout.bar(ph, ph.Grid.MaxScroll).X, 10 + (1077 - w))
			t.expect(InventoryLayout.bar(InventoryLayout.geometry("PC", 7), 0).Visible).toBe(false)
			t.expect(InventoryLayout.bar(InventoryLayout.geometry("PC", 12), 0).Visible).toBe(true)
		end)
		t.it("udim places an AnchorPoint 0.5 child in Scale", function()
			local pos, size = InventoryLayout.udim({ X = 100, Y = 50, W = 200, H = 100 }, 1000, 500)
			t.expect(pos).toEqual(UDim2.fromScale(0.2, 0.2))
			t.expect(size).toEqual(UDim2.fromScale(0.2, 0.2))
			local p2 = InventoryLayout.udim({ X = 300, Y = 150, W = 200, H = 100 }, 1000, 500, 200, 100)
			t.expect(p2).toEqual(UDim2.fromScale(0.2, 0.2))
		end)
		t.it("every number is finite on odd screens", function()
			local bad: { string } = {}
			for _, mode in MODES do
				for _, vp in { Vector2.new(4000, 600), Vector2.new(600, 4000), Vector2.new(1, 1), Vector2.zero, Vector2.new(100000, 100) } do
					for _, n in { 0, 1, 7, 13 } do
						local g = InventoryLayout.geometry(mode, n, vp)
						finiteAll(g, mode .. tostring(vp) .. "#" .. n, bad)
						finiteAll(InventoryLayout.bar(g, 50), "bar", bad)
						finiteAll({ InventoryLayout.scrollFor(g, n, 10) }, "scrollFor", bad)
					end
				end
			end
			t.expect(table.concat(bad, ", ")).toBe("")
		end)
		t.it("is pure: the module and its constants are frozen", function()
			t.expect(table.isfrozen(InventoryLayout)).toBe(true)
			t.expect(table.isfrozen(InventoryLayout.Constants)).toBe(true)
			local a = InventoryLayout.geometry("Tablet", 7, Vector2.new(1180, 820))
			local b = InventoryLayout.geometry("Tablet", 7, Vector2.new(1180, 820))
			t.expect(a).toEqual(b)
		end)
	end)
end
