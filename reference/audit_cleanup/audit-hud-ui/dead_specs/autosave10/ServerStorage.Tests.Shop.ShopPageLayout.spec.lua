--!strict
--[[
	Shop/ShopPageLayout (Shop v2 build, shop2-import, 2026-11-11; reference/shop_v2/build/import/CHANGES.md):
	LobbyController.Screens.ShopPage.ShopLayout v2 (CONTRACT §4.4; PLAN §6, M13, D42, D43, E19).
	Checked on a clone of shop2-import's template (Drafts.WeaponShopScreen_Page, CONTRACT §3) with a card cloned from
	Templates.Card / CardWide into every slot, inside a non-Archivable ServerStorage folder (Edit mode: nothing is drawn,
	nothing stays): modeFor at the importer's 11 sizes; the v2 touchGeom (the preview's numbers); the board page scroll
	(CanvasSize = 2160 x the window's scale in Offset, ScrollingEnabled off, wheel notches of T.PageScroll.Wheel that add
	up, the thumb drag 1:1 and the thumb following the page, ScrollTo / ScrollBy / Follow / SectionAt / InView); the Wide
	pins (BACK left; coins, gems and the ScrollBar right) and the TV's x0.92; the D42 touch row with all five sections in
	order, the cards' touch layout (58 px prices and gift squares, texts >= 14 pt), nothing off the canvas; and the round
	trip back to the authored template (Destroy included). The binder's own spec (Shop/ShopPage) covers the screen with
	data; this one covers where things sit.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ShopPage = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage
local ShopLayout = require(ShopPage.ShopLayout) :: any
local ShopMotion = require(ShopPage.ShopMotion) :: any

local FOLDER = "ShopPageLayoutSpec"
local TOPBAR = 58 -- Roblox's top bar at its tallest
local SIZES = { -- the importer's 11 sizes: name, W, H, device, expected mode
	{ "iPhone SE", 667, 375, "Touch", "Phone" },
	{ "iPhone 15 safe", 734, 372, "Touch", "Phone" },
	{ "Android 20:9", 844, 390, "Touch", "Phone" },
	{ "iPad 4:3", 1024, 768, "Touch", "Tablet" },
	{ "iPad Air", 1180, 820, "Touch", "Tablet" },
	{ "Console 720p", 1280, 720, "Console", "Console" },
	{ "Steam Deck", 1280, 800, "Gamepad", "Board" },
	{ "PC 1080p", 1920, 1080, "MouseKeyboard", "Board" },
	{ "21:9", 2560, 1080, "MouseKeyboard", "Wide" },
	{ "Ultrawide 1440", 3440, 1440, "MouseKeyboard", "Wide" },
	{ "4K", 3840, 2160, "MouseKeyboard", "Board" },
}
local SECTIONS = { "Featured", "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" }

-- the box a part draws: its Size, times its "BigText" UIScale when UiScale.FitLine drew a tall FitLine label at 100 px
-- and scaled it up (Size = BaseSize / scale then). Whether FitLine does that depends on the parent's on-screen height at
-- that moment (the Studio window, a reparent not laid out yet), so the round trip compares what is drawn, not Size.
local function drawnSize(d: GuiObject): UDim2
	local big = d:FindFirstChild("BigText")
	local k = if big ~= nil and big:IsA("UIScale") then big.Scale else 1
	local z = d.Size
	return UDim2.new(z.X.Scale * k, z.X.Offset * k, z.Y.Scale * k, z.Y.Offset * k)
end

local function sameSize(a: UDim2, b: UDim2): boolean
	return math.abs(a.X.Scale - b.X.Scale) < 1e-5 and math.abs(a.Y.Scale - b.Y.Scale) < 1e-5
		and math.abs(a.X.Offset - b.X.Offset) < 1e-3 and math.abs(a.Y.Offset - b.Y.Offset) < 1e-3
end

local function source(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("WeaponShopScreen_Page") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "ShopPage" then
		return live
	end
	return nil
end

type Rig = { Folder: Folder, Gui: ScreenGui, Screen: Frame, Board: Frame, Content: Frame, Page: ScrollingFrame, Layout: any, Before: { [Instance]: any }, Cards: { GuiObject } }

-- a card cloned into every slot (as the binder will), Size 1, 1 of the slot
local function fillSlots(screen: Instance, content: Instance): { GuiObject }
	local tpl = screen:FindFirstChild("Templates") :: Instance
	local cards = {}
	for _, name in { "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" } do
		local holder = (content:FindFirstChild(name) :: Instance):FindFirstChild("Cards") :: Instance
		for _, slot in holder:GetChildren() do
			if slot:IsA("GuiObject") and string.match(slot.Name, "^Slot%d+$") then
				local wide = slot:GetAttribute("Wide") == true
				local card = ((tpl:FindFirstChild(if wide then "CardWide" else "Card") :: Instance):Clone()) :: GuiObject
				card.AnchorPoint = Vector2.new(0.5, 0.5)
				card.Position = UDim2.fromScale(0.5, 0.5)
				card.Size = UDim2.fromScale(1, 1)
				card.Visible = true
				local gift = card:FindFirstChild("GiftBtn")
				if gift ~= nil and gift:IsA("GuiObject") then
					gift.Visible = true
				end
				card.Parent = slot
				table.insert(cards, card)
			end
		end
	end
	return cards
end

local function rig(view: Vector2, device: string?, tenFoot: boolean?, clear: boolean?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local src = source()
	assert(src ~= nil, "Drafts.WeaponShopScreen_Page is missing (shop2-import's template)")
	local gui = src:Clone()
	gui.Enabled = false
	gui.Parent = folder
	if clear == false then
		gui:SetAttribute("ClearTopbar", false)
	end
	local screen = gui:FindFirstChild("Screen") :: Frame
	local board = screen:FindFirstChild("Board") :: Frame
	local page = board:FindFirstChild("Page") :: ScrollingFrame
	local content = page:FindFirstChild("Content") :: Frame
	local cards = fillSlots(screen, content)
	local before: { [Instance]: any } = {}
	for _, d in screen:GetDescendants() do
		if d:IsA("GuiObject") then
			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible, BaseSize = d:GetAttribute("BaseSize"), Drawn = drawnSize(d) }
		end
	end
	local layout = ShopLayout.new(screen, {
		Viewport = view,
		Device = device or "MouseKeyboard",
		TenFoot = tenFoot == true,
		Insets = { Top = TOPBAR },
		Motion = ShopMotion,
		NoInput = true,
	})
	layout:Apply()
	return { Folder = folder, Gui = gui, Screen = screen, Board = board, Content = content, Page = page, Layout = layout, Before = before, Cards = cards }
end

local function done(r: Rig)
	r.Layout:Destroy()
	r.Folder:Destroy()
end

local function report(t: TestKit.Context, errs: { string })
	if #errs > 0 then
		t.fail(#errs .. " problem(s): " .. table.concat(errs, " | ", 1, math.min(#errs, 12)))
	end
end

local function near(errs: { string }, name: string, got: number?, want: number, tol: number?)
	if got == nil or math.abs(got - want) > (tol or 0.5) then
		table.insert(errs, string.format("%s = %s, want %.2f", name, tostring(got), want))
	end
end

local function boxNear(errs: { string }, name: string, b: any, want: { number }, tol: number?)
	if b == nil then
		table.insert(errs, name .. ": no box")
		return
	end
	local d = math.max(math.abs(b.x - want[1]), math.abs(b.y - want[2]), math.abs(b.w - want[3]), math.abs(b.h - want[4]))
	if d > (tol or 0.5) then
		table.insert(errs, string.format("%s = {%.1f, %.1f, %.1f, %.1f}, want {%.1f, %.1f, %.1f, %.1f}", name, b.x, b.y, b.w, b.h, want[1], want[2], want[3], want[4]))
	end
end

local function find(root: Instance, path: string): any
	local n: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		n = if n ~= nil then n:FindFirstChild(name) else nil
	end
	return n
end

local function pageSpec(group: string, field: string, default: number): number
	local T = if type(ShopMotion) == "table" then ShopMotion.T else nil
	local g = if type(T) == "table" then T.PageScroll else nil
	local s = if type(g) == "table" then g[group] else nil
	local v = if type(s) == "table" then s[field] else nil
	return if type(v) == "number" then v else default
end

-- what differs from the snapshot (the round trip's messages): parent / box / visibility, plus the BaseSize attribute
-- (UiScale's FitLine box) and a BigText scale, which explain a text label's box
local function diffOf(d: GuiObject, was: any): string?
	local parts = {}
	if d.Parent ~= was.Parent then
		table.insert(parts, "Parent " .. (if was.Parent then was.Parent.Name else "nil") .. " -> " .. (if d.Parent then d.Parent.Name else "nil"))
	end
	if d.Position ~= was.Position then
		table.insert(parts, "Position " .. tostring(was.Position) .. " -> " .. tostring(d.Position))
	end
	if not sameSize(drawnSize(d), was.Drawn) then
		table.insert(parts, "Size " .. tostring(was.Size) .. " -> " .. tostring(d.Size) .. " (drawn " .. tostring(was.Drawn) .. " -> " .. tostring(drawnSize(d)) .. ")")
	end
	if d.Visible ~= was.Visible then
		table.insert(parts, "Visible " .. tostring(was.Visible) .. " -> " .. tostring(d.Visible))
	end
	if #parts == 0 then
		return nil
	end
	table.insert(parts, "BaseSize " .. tostring(was.BaseSize) .. " -> " .. tostring(d:GetAttribute("BaseSize")))
	local big = d:FindFirstChild("BigText")
	if big ~= nil and big:IsA("UIScale") then
		table.insert(parts, "BigText " .. big.Scale)
	end
	return (d:GetFullName():gsub("^.-Screen%.", "")) .. ": " .. table.concat(parts, ", ")
end

local function settle(L: any)
	for _ = 1, 20 do
		L:Step(0.1)
	end
end

return function(t: TestKit.Context)
	t.describe("modeFor and the scales (pure)", function()
		t.it("the importer's 11 sizes pick Phone / Tablet / Console / Board / Wide", function()
			local errs = {}
			for _, s in SIZES do
				local m = ShopLayout.modeFor(Vector2.new(s[2], s[3]), s[4], { TenFoot = s[4] == "Console" })
				if m ~= s[5] then
					table.insert(errs, string.format("%s: %s, want %s", s[1], m, s[5]))
				end
			end
			report(t, errs)
		end)
		t.it("canvas 507 / H on a phone, 800 / H on a tablet; the window min(W / 1920, H / 1080), x0.92 on a TV", function()
			t.expect(ShopLayout.canvasK("Phone", Vector2.new(844, 390))).toBeCloseTo(1.3, 1e-9)
			t.expect(ShopLayout.canvasK("Tablet", Vector2.new(1024, 768))).toBeCloseTo(800 / 768, 1e-9)
			t.expect(ShopLayout.canvasK("Board", Vector2.new(1920, 1080))).toBeNil()
			t.expect(ShopLayout.boardScale("Board", Vector2.new(2560, 1080))).toBeCloseTo(1, 1e-9)
			t.expect(ShopLayout.boardScale("Console", Vector2.new(1920, 1080))).toBeCloseTo(0.92, 1e-9)
			t.expect(ShopLayout.PageH).toBe(2160)
		end)
	end)

	t.describe("touchGeom = the v2 preview's numbers (D42)", function()
		t.it("the plan's phone: Featured 392 x 366, cards 224.6 x 300, the wide card 480.2 x 300, five sections in order", function()
			local G = ShopLayout.touchGeom(1097.2, 507, "Phone")
			local errs = {}
			boxNear(errs, "Featured", { x = G.ft.box[1], y = G.ft.box[2], w = G.ft.box[3], h = G.ft.box[4] }, { 14, 62, 392, 366 })
			near(errs, "k", G.k, 300 / 345.12, 1e-6)
			local x = 14 + 392 + 30
			for _, id in { "Deals", "Offers", "GemPacks", "CoinPacks" } do
				near(errs, id .. " head x", G.heads[id][1], x, 0.01)
				near(errs, id .. " head y", G.heads[id][2], 62, 0.01)
				for i, sb in G.slots[id] do
					near(errs, id .. i .. " x", sb[1], x, 0.01)
					near(errs, id .. i .. " y", sb[2], 104, 0.01)
					near(errs, id .. i .. " h", sb[4], 300, 0.01)
					local w = if (id == "GemPacks" or id == "CoinPacks") and i == 5 then 552.4 else 258.39
					near(errs, id .. i .. " w", sb[3], w * 300 / 345.12, 0.01)
					x += sb[3] + 12
				end
				x += 30 - 12
			end
			near(errs, "contentW", G.contentW, x + 14, 0.01)
			near(errs, "maxScroll", G.maxScroll, x + 14 - 1097.2, 0.01)
			near(errs, "strip top", G.stripY[1], 52, 0.01)
			near(errs, "strip bottom", G.stripY[2], 418, 0.01)
			near(errs, "wide card", G.slots.GemPacks[5][3], 480.2, 0.05)
			near(errs, "price height (card units x k)", G.card.buy.box[4] * G.k, 58, 0.05)
			near(errs, "gift square (card units x k)", G.card.gift[3] * G.k, 58, 0.05)
			near(errs, "name font (canvas px)", G.card.nameFs * G.k, 19.5, 1e-6)
			near(errs, "sub font (canvas px)", G.card.subFs * G.k, 18.2, 1e-6)
			report(t, errs)
		end)
		t.it("the tablet (u = 1.3): everything x1.3 from y0 = 118", function()
			local G = ShopLayout.touchGeom(1066.667, 800, "Tablet")
			t.expect(G.u).toBe(1.3)
			t.expect(G.ft.box[3]).toBeCloseTo(392 * 1.3, 1e-6)
			t.expect(G.slots.Deals[1][4]).toBeCloseTo(390, 1e-6)
			t.expect(G.heads.Deals[2]).toBeCloseTo(118, 1e-6)
		end)
	end)

	t.describe("board modes: the page scrolls (M13)", function()
		t.it("PC 1080p: the window at 1:1, the page canvas 2160 px in Offset, ScrollingEnabled off, the thumb at the top", function()
			local r = rig(Vector2.new(1920, 1080))
			local L = r.Layout
			local info = L:Inspect()
			local ok, err = pcall(function()
				t.expect(info.Mode).toBe("Board")
				t.expect(#info.Missing).toBe(0)
				t.expect(L:Px()).toBeCloseTo(1, 1e-6)
				t.expect(r.Page.CanvasSize.Y.Offset).toBeCloseTo(2160, 1e-3)
				t.expect(r.Page.CanvasSize.Y.Scale).toBe(0)
				t.expect(r.Page.CanvasSize.X.Scale).toBe(1)
				t.expect(r.Page.ScrollingEnabled).toBe(false)
				t.expect(r.Page.Visible).toBe(true)
				t.expect(info.Scroll.Y).toBe(0)
				t.expect(info.Scroll.Max).toBe(1080)
				t.expect(info.Scroll.Section).toBe("Featured")
				local thumb = find(r.Board, "ScrollBar.Thumb")
				t.expect(thumb.Position.Y.Scale).toBeCloseTo(0.25, 1e-4) -- the 469 thumb's centre on the 938 track
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("ScrollTo sections (top - 56), Top / End, ScrollBy; the glide is T.PageScroll.Section; the thumb follows", function()
			local r = rig(Vector2.new(1920, 1080))
			local L = r.Layout
			local ok, err = pcall(function()
				local sectionT = pageSpec("Section", "Time", 0.32)
				t.expect(L:ScrollTo("Offers")).toBeCloseTo(522.7 - 56, 0.2)
				L:Step(sectionT / 2)
				local mid = L:Inspect().Scroll.Y
				t.expect(mid > 0 and mid < 466.7).toBe(true)
				L:Step(sectionT)
				t.expect(L:Inspect().Scroll.Y).toBeCloseTo(466.7, 0.2)
				t.expect(L:SectionAt()).toBe("Offers")
				t.expect(r.Page.CanvasPosition.Y).toBeCloseTo(466.7, 0.5)
				t.expect(L:ScrollTo("GemPacks")).toBe(1080) -- 1181 - 56 is past the end: clamped
				settle(L)
				t.expect(L:SectionAt()).toBe("GemPacks")
				local thumb = find(r.Board, "ScrollBar.Thumb")
				t.expect(thumb.Position.Y.Scale).toBeCloseTo(0.75, 1e-4)
				t.expect(L:ScrollTo("Top")).toBe(0)
				settle(L)
				t.expect(L:ScrollBy(300)).toBeCloseTo(300, 1e-6)
				settle(L)
				t.expect(L:Inspect().Scroll.Y).toBeCloseTo(300, 0.01)
				t.expect(L:ScrollTo("End")).toBe(1080)
				t.expect(L:ScrollTo("Featured")).toBe(0)
				t.expect(L:ScrollTo("Packs")).toBe(1080)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("the wheel: 180 px a notch over 0.18 s, notches during a glide add up, clamped at the ends", function()
			local r = rig(Vector2.new(1920, 1080))
			local L = r.Layout
			local ok, err = pcall(function()
				local step = pageSpec("Wheel", "Step", 180)
				local time = pageSpec("Wheel", "Time", 0.18)
				t.expect(L:Wheel(1)).toBeCloseTo(step, 1e-6)
				L:Step(time / 3)
				t.expect(L:Wheel(1)).toBeCloseTo(2 * step, 1e-6) -- the second notch adds to the first's target
				local q = L:Inspect().Scroll.Queue
				t.expect(q > step and q < 2 * step).toBe(true)
				L:Step(time)
				t.expect(L:Inspect().Scroll.Y).toBeCloseTo(2 * step, 0.01)
				for _ = 1, 10 do
					L:Wheel(1)
				end
				settle(L)
				t.expect(L:Inspect().Scroll.Y).toBe(1080)
				L:Wheel(-100)
				settle(L)
				t.expect(L:Inspect().Scroll.Y).toBe(0)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("dragging the thumb scrolls 1:1 (1080 / 469 page px a thumb px) and stops at the ends", function()
			local r = rig(Vector2.new(1920, 1080))
			local L = r.Layout
			local ok, err = pcall(function()
				L:Drag("Begin", 300)
				L:Drag("Move", 300 + 234.5)
				t.expect(L:Inspect().Scroll.Y).toBeCloseTo(540, 0.01)
				t.expect(L:Inspect().Scroll.Dragging).toBe(true)
				L:Drag("Move", 300 + 2000)
				t.expect(L:Inspect().Scroll.Y).toBe(1080)
				L:Drag("End")
				t.expect(L:Inspect().Scroll.Dragging).toBe(false)
				-- at 4K the window is 2x: a thumb px is half a design px of the thumb
				local r2 = rig(Vector2.new(3840, 2160))
				local ok2, err2 = pcall(function()
					r2.Layout:Drag("Begin", 0)
					r2.Layout:Drag("Move", 469)
					t.expect(r2.Layout:Inspect().Scroll.Y).toBeCloseTo(540, 0.01)
					t.expect(r2.Page.CanvasSize.Y.Offset).toBeCloseTo(4320, 1e-3)
				end)
				done(r2)
				assert(ok2, err2)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("Follow keeps a card's row fully in view; InView sees the second screen only when scrolled", function()
			local r = rig(Vector2.new(1920, 1080))
			local L = r.Layout
			local ok, err = pcall(function()
				local gem = find(r.Content, "GemPacks.Cards.Slot2")
				local deal = find(r.Content, "DailyDeals.Cards.Slot1")
				t.expect(L:InView(gem)).toBe(false)
				t.expect(L:InView(deal)).toBe(true)
				t.expect(L:InView(find(r.Board, "Left.BackBtn"))).toBe(true)
				local to = L:Follow(gem:FindFirstChildWhichIsA("GuiObject") :: any)
				t.expect(to).toBeCloseTo(1233 + 345.12 - (1080 - 24), 0.5)
				settle(L)
				t.expect(L:InView(gem)).toBe(true)
				t.expect(L:Follow(deal)).toBeCloseTo(153 - 56, 0.5) -- back up so the deals row is clear of the top
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("21:9 and ultrawide: BACK pins left; coins, gems and the ScrollBar pin right; the page stays centred", function()
			local errs = {}
			for _, view in { Vector2.new(2560, 1080), Vector2.new(3440, 1440) } do
				local r = rig(view)
				local L = r.Layout
				local ok, err = pcall(function()
					t.expect(L:Mode()).toBe("Wide")
					local px = L:Px()
					local shift = (view.X / (1920 * px) - 1) / 2
					for name, sign in { Left = -1, Right = 1, ScrollBar = 1 } do
						local part = r.Board:FindFirstChild(name) :: GuiObject
						local was = r.Before[part].Position
						near(errs, name .. " pin", part.Position.X.Scale, was.X.Scale + sign * shift, 1e-4)
					end
					near(errs, "page canvas", r.Page.CanvasSize.Y.Offset, math.ceil(2160 * px - 1e-6), 1e-3)
				end)
				done(r)
				assert(ok, err)
			end
			report(t, errs)
		end)
		t.it("a TV: the window x0.92, a B glyph right of BACK; the page canvas scales with it", function()
			local r = rig(Vector2.new(1920, 1080), "Console", true)
			local L = r.Layout
			local ok, err = pcall(function()
				local info = L:Inspect()
				t.expect(info.Mode).toBe("Console")
				t.expect(L:Px()).toBeCloseTo(0.92, 1e-6)
				t.expect(info.Glyph).toBe(true)
				t.expect(r.Page.CanvasSize.Y.Offset).toBeCloseTo(math.ceil(2160 * 0.92 - 1e-6), 1e-3) -- Offset is whole: 1987.2 -> 1988
			end)
			done(r)
			assert(ok, err)
		end)
	end)

	t.describe("touch modes: the D42 row with five sections", function()
		t.it("the phone: the page hidden, the five sections in the row in order, the slots at touchGeom", function()
			local r = rig(Vector2.new(844, 390), "Touch", false, false)
			local L = r.Layout
			local ok, err = pcall(function()
				local info = L:Inspect()
				t.expect(info.Mode).toBe("Phone")
				t.expect(#info.Missing).toBe(0)
				t.expect(info.Row).toBe(true)
				t.expect(r.Page.Visible).toBe(false)
				t.expect((r.Board:FindFirstChild("ScrollBar") :: GuiObject).Visible).toBe(false)
				local G = ShopLayout.touchGeom(info.Canvas.W, 507, "Phone")
				local errs = {}
				local lastX = -math.huge
				for _, name in SECTIONS do
					local sec = r.Board:FindFirstChild("Row") and (r.Board:FindFirstChild("Row") :: Instance):FindFirstChild(name)
					if sec == nil then
						table.insert(errs, name .. " not in the row")
						continue
					end
					local b = L:Box(sec)
					if b == nil or b.x <= lastX then
						table.insert(errs, name .. " out of order")
					else
						lastX = b.x
					end
				end
				boxNear(errs, "Featured", L:Box(find(r.Board, "Row.Featured")), { 14, 62, 392, 366 }, 0.5)
				for _, pair in { { "DailyDeals", "Deals" }, { "CratesBoosts", "Offers" }, { "GemPacks", "GemPacks" }, { "CoinPacks", "CoinPacks" } } do
					for i, sb in G.slots[pair[2]] do
						boxNear(errs, pair[1] .. ".Slot" .. i, L:Box(find(r.Board, "Row." .. pair[1] .. ".Cards.Slot" .. i)), sb, 0.5)
					end
					boxNear(errs, pair[1] .. ".Header", L:Box(find(r.Board, "Row." .. pair[1] .. ".Header")), G.heads[pair[2]], 0.5)
				end
				report(t, errs)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("the cards' touch layout: 58 px prices with a 58 px gift square, the item 26 px up, the board look comes back", function()
			local r = rig(Vector2.new(844, 390), "Touch", false, false)
			local L = r.Layout
			local ok, err = pcall(function()
				local errs = {}
				local k = L:Inspect().K
				for _, card in r.Cards do
					local buy = card:FindFirstChild("BuyBtn") :: GuiObject
					local gift = card:FindFirstChild("GiftBtn") :: GuiObject
					local bb, gb = L:Box(buy), L:Box(gift)
					near(errs, card:GetFullName() .. " price h", bb and bb.h, 58, 0.1)
					near(errs, card:GetFullName() .. " gift w", gb and gb.w, 58, 0.1)
					near(errs, card:GetFullName() .. " gift h", gb and gb.h, 58, 0.1)
					if bb ~= nil and gb ~= nil and bb.x + bb.w > gb.x + 0.5 then
						table.insert(errs, card:GetFullName() .. ": the price runs into the gift square")
					end
					if bb ~= nil and bb.h / k < 44 - 1e-6 then
						table.insert(errs, card:GetFullName() .. ": price under 44 pt")
					end
				end
				for _, tx in L:Inspect().Texts do
					if tx.Pt < 14 - 1e-6 then
						table.insert(errs, string.format("%s %.2f pt", tx.Path, tx.Pt))
					end
				end
				-- the item moved up 26 board px (in the face's scale), and back on the board
				local card = r.Cards[1]
				local item = find(card, "Face.Item") :: GuiObject
				local was = r.Before[item].Position
				near(errs, "item up", item.Position.Y.Scale, was.Y.Scale - 26 / 336.88, 1e-5)
				L:SetViewport(Vector2.new(1920, 1080))
				L:SetDevice("MouseKeyboard")
				t.expect(L:Mode()).toBe("Board")
				near(errs, "item back", item.Position.Y.Scale, was.Y.Scale, 1e-6)
				local buy = card:FindFirstChild("BuyBtn") :: GuiObject
				if buy.Size ~= r.Before[buy].Size or buy.Position ~= r.Before[buy].Position then
					table.insert(errs, "the price button did not come back")
				end
				report(t, errs)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("Adopt / Release: a card cloned in on the phone gets the touch layout; Rest gives the mode's box; the board look comes back", function()
			local r = rig(Vector2.new(844, 390), "Touch", false, false)
			local L = r.Layout
			local ok, err = pcall(function()
				local errs = {}
				local old = r.Cards[1]
				local slot = old.Parent :: Instance
				L:Release(old)
				old:Destroy()
				local tpl = r.Screen:FindFirstChild("Templates") :: Instance
				local card = ((tpl:FindFirstChild("Card") :: Instance):Clone()) :: GuiObject
				card.AnchorPoint = Vector2.new(0.5, 0.5)
				card.Position = UDim2.fromScale(0.5, 0.5)
				card.Size = UDim2.fromScale(1, 1)
				card.Visible = true
				-- the binder's own item box (convention 2), set before Adopt
				local item = find(card, "Face.Item") :: GuiObject
				item.Position = UDim2.fromScale(0.5, 0.4)
				item.Size = UDim2.fromScale(0.8, 0.6)
				local buy = card:FindFirstChild("BuyBtn") :: GuiObject
				local buyP, buyS = buy.Position, buy.Size
				card.Parent = slot
				L:Adopt(card)
				t.expect(L:Inspect().Adopted).toBe(1)
				local bb = L:Box(buy)
				near(errs, "adopted price h", bb and bb.h, 58, 0.1)
				local rp, rs = L:Rest(buy)
				if rp ~= buy.Position or rs ~= buy.Size then
					table.insert(errs, "Rest(BuyBtn) on the phone is not its touch box")
				end
				near(errs, "adopted item up", item.Position.Y.Scale, 0.4 - 26 / 336.88, 1e-5)
				L:Adopt(card) -- adopting again mid-touch keeps the binder's boxes
				L:SetViewport(Vector2.new(1920, 1080))
				L:SetDevice("MouseKeyboard")
				t.expect(L:Mode()).toBe("Board")
				if buy.Position ~= buyP or buy.Size ~= buyS then
					table.insert(errs, "the adopted price button did not come back")
				end
				near(errs, "adopted item back", item.Position.Y.Scale, 0.4, 1e-6)
				local rp2, rs2 = L:Rest(buy)
				if rp2 ~= buyP or rs2 ~= buyS then
					table.insert(errs, "Rest(BuyBtn) on the board is not the binder's box")
				end
				L:SetViewport(Vector2.new(844, 390))
				L:SetDevice("Touch")
				local bb2 = L:Box(buy)
				near(errs, "re-laid price h", bb2 and bb2.h, 58, 0.1)
				L:Release(card)
				t.expect(L:Inspect().Adopted).toBe(0)
				report(t, errs)
			end)
			done(r)
			assert(ok, err)
		end)
		t.it("touch ScrollTo: each section's head (- 14u), End, a card scrolled just into view; the bar moves", function()
			local r = rig(Vector2.new(844, 390), "Touch", false, false)
			local L = r.Layout
			local ok, err = pcall(function()
				local G = ShopLayout.touchGeom(L:Inspect().Canvas.W, 507, "Phone")
				t.expect(L:ScrollTo("CoinPacks")).toBeCloseTo(math.min(G.maxScroll, G.heads.CoinPacks[1] - 14), 0.01)
				settle(L)
				t.expect(L:SectionAt()).toBe("CoinPacks")
				t.expect(L:ScrollTo("Offers")).toBeCloseTo(G.heads.Offers[1] - 14, 0.01)
				settle(L)
				t.expect(L:SectionAt()).toBe("Offers")
				t.expect(L:ScrollTo("End")).toBeCloseTo(G.maxScroll, 1e-6)
				t.expect(L:ScrollTo("Start")).toBe(0)
				settle(L)
				t.expect(L:InView(find(r.Board, "Row.GemPacks.Cards.Slot5"))).toBe(false)
				L:Follow(find(r.Board, "Row.GemPacks.Cards.Slot5"))
				settle(L)
				t.expect(L:InView(find(r.Board, "Row.GemPacks.Cards.Slot5"))).toBe(true)
			end)
			done(r)
			assert(ok, err)
		end)
	end)

	t.describe("every size (the importer's 11)", function()
		t.it("no part missing, the window / canvas on the screen, BACK / counters on the screen, touch >= 44 pt / 14 pt", function()
			local errs = {}
			for _, s in SIZES do
				local view = Vector2.new(s[2], s[3])
				local r = rig(view, s[4], s[4] == "Console")
				local L = r.Layout
				local ok, err = pcall(function()
					local info = L:Inspect()
					if info.Mode ~= s[5] then
						table.insert(errs, string.format("%s: %s, want %s", s[1], info.Mode, s[5]))
					end
					if #info.Missing > 0 then
						table.insert(errs, s[1] .. " missing " .. table.concat(info.Missing, ","))
					end
					local bb = info.BoardBox
					if bb.x < -0.5 or bb.y < -0.5 or bb.x + bb.w > view.X + 0.5 or bb.y + bb.h > view.Y + 0.5 then
						table.insert(errs, s[1] .. ": the window / canvas off the screen")
					end
					local W, H = info.Canvas.W, info.Canvas.H
					for _, name in { "Left.BackBtn", "Right.Coins.Holder", "Right.Gems.Holder" } do
						local b = L:Box(find(r.Board, name))
						if b == nil then
							table.insert(errs, s[1] .. " " .. name .. ": no box")
						elseif info.Mode == "Wide" then
							-- pinned to the screen's edges: measured in window px, the side margin added
							local margin = (view.X / L:Px() - 1920) / 2
							if b.x < -margin - 0.5 or b.x + b.w > 1920 + margin + 0.5 then
								table.insert(errs, s[1] .. " " .. name .. " off the screen")
							end
						elseif b.x < -0.5 or b.y < -2.5 or b.x + b.w > W + 0.5 or b.y + b.h > H + 0.5 then
							table.insert(errs, string.format("%s %s off {%.1f,%.1f,%.1f,%.1f} in %.0fx%.0f", s[1], name, b.x, b.y, b.w, b.h, W, H))
						end
					end
					if info.Mode == "Phone" or info.Mode == "Tablet" then
						for _, b in info.Buttons do
							if math.min(b.W, b.H) < 44 - 1e-6 then
								table.insert(errs, string.format("%s %s %.1f x %.1f pt", s[1], b.Path, b.W, b.H))
							end
						end
						for _, tx in info.Texts do
							if tx.Pt < 14 - 1e-6 then
								table.insert(errs, string.format("%s %s %.2f pt", s[1], tx.Path, tx.Pt))
							end
						end
					else
						near(errs, s[1] .. " canvas", r.Page.CanvasSize.Y.Offset, math.ceil(2160 * L:Px() - 1e-6), 1e-3)
					end
				end)
				done(r)
				if not ok then
					table.insert(errs, s[1] .. ": " .. tostring(err))
				end
			end
			report(t, errs)
		end)
	end)

	t.describe("the round trip", function()
		t.it("phone -> PC -> 21:9 -> tablet -> PC: every authored part back; Destroy restores the template", function()
			local r = rig(Vector2.new(844, 390), "Touch")
			local L = r.Layout
			local ok, err = pcall(function()
				L:SetViewport(Vector2.new(2560, 1080))
				L:SetDevice("MouseKeyboard")
				L:SetViewport(Vector2.new(1024, 768))
				L:SetDevice("Touch")
				L:SetViewport(Vector2.new(1920, 1080))
				L:SetDevice("MouseKeyboard")
				t.expect(L:Mode()).toBe("Board")
				local errs = {}
				for d, was in r.Before do
					if d.Parent ~= nil and d:GetAttribute("ShopLayoutPart") ~= true and d.Name ~= "Thumb" then
						local why = diffOf(d, was)
						if why ~= nil then
							table.insert(errs, why)
						end
					end
				end
				report(t, errs)
			end)
			L:Destroy()
			local ok2, err2 = pcall(function()
				t.expect(r.Board:FindFirstChild("Row")).toBeNil()
				t.expect(r.Board:FindFirstChild("RowBar")).toBeNil()
				t.expect(r.Page.ScrollingEnabled).toBe(true)
				local errs = {}
				for d, was in r.Before do
					local why = if d.Parent ~= nil and d.Name ~= "Thumb" then diffOf(d, was) else nil
					if why ~= nil then
						table.insert(errs, why)
					end
				end
				report(t, errs)
			end)
			r.Folder:Destroy()
			assert(ok, err)
			assert(ok2, err2)
		end)
	end)
end
