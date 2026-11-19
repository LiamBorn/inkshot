--!strict
-- Lobby/WeaponsFinalLayout (FinalWeapons build, wf-specs, 2026-11-04; reference/final_weapons/build/specs/CHANGES.md):
-- LobbyController.WeaponsFinalLayout (wf-layout; CONTRACT "WeaponsFinalLayout"; PLAN §6, D14-D16, preview/finalweapons.js
-- BOARD + touchGeom). The pure picks: mode per viewport + input (Phone < 500 pt tall on touch, Tablet = touch >= 500 pt,
-- Console = gamepad, Wide > 2:1), the card grid per mode (Desktop = the Figma slots, touch = touchGeom), the console pad
-- glyph spots. Then apply() on a non-Archivable copy of the template (StarterGui.UI.WeaponsScreen.Final after the swap,
-- else StarterGui.UI.Drafts.WeaponsScreen_Import.Final) laid out by the engine in an off-viewport box: nothing that draws
-- leaves the screen at the importer's 11 sizes in the mode each input picks (clipping respected; splats, shadows and
-- glows may bleed), the phone hides CUSTOMIZATION (D15), the console board is x0.92, ultrawide pins BACK left and the
-- coins right (D16); on the plan's phone (844 x 390 pt) the touch buttons are >= 44 pt and every text >= 14 pt.
-- Skipped until the module / the template exist; the geometry checks skip when Studio doesn't lay GUI out.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController

-- the input kinds Layout.mode takes (one place to change if wf-layout names them differently)
local MOUSE, PAD, TOUCH = "KeyboardMouse", "Gamepad", "Touch"
local INPUTS = { MOUSE, PAD, TOUCH }

-- the importer's 11 sizes (figma-roblox-ui-import scripts/studio/probe.lua), in GUI px (= pt)
local SIZES: { { any } } = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local PHONE = Vector2.new(844, 390) -- PLAN §6: the phone (1097 x 507 shown x1.75 = 844 x 390 pt)
local BLEED = 2.5 -- px of art overhang tolerated at the screen edge (as Lobby/LobbyLayout)
local TOUCH_MIN = 44 -- pt, PLAN §6 "TEST and the side buttons >= 44 pt"
local TEXT_MIN = 14 -- pt, PLAN §6 (touchGeom: "Text >= 14 pt")

local function moduleScript(): ModuleScript?
	local m = LobbyController:FindFirstChild("WeaponsFinalLayout")
	return if m ~= nil and m:IsA("ModuleScript") then m else nil
end

local function template(): Instance?
	local ui = StarterGui:FindFirstChild("UI")
	local live = ui and ui:FindFirstChild("WeaponsScreen")
	if live and live:FindFirstChild("Final") then
		return live:FindFirstChild("Final")
	end
	local drafts = ui and ui:FindFirstChild("Drafts")
	-- (2026-11-17, Weapon Loadout build; reference/weapon_loadout_plan/build/CHANGES.md) the FinalWeapons screen is parked as
	-- Drafts.WeaponsScreen_FinalV3 (the rollback) since UI.WeaponsScreen became the Weapon Loadout frame
	local parked = drafts and drafts:FindFirstChild("WeaponsScreen_FinalV3")
	if parked and parked:FindFirstChild("Final") then
		return parked:FindFirstChild("Final")
	end
	-- (2026-11-18) the user deleted the parked FinalWeapons frame (Drafts.WeaponsScreen_FinalV3): no template is left for
	-- this binder, so skip. The 11-04 raw import (Drafts.WeaponsScreen_Import) is older than the binder and is not used.
	return nil
end

------------------------------------------------------------------------------------------------------------------------
-- the engine lays the copy out in a box far off the viewport (as the importer's probe)
------------------------------------------------------------------------------------------------------------------------

local probe: ScreenGui? = nil

local function holder(): ScreenGui
	local g = probe
	if g == nil or g.Parent == nil then
		local made = Instance.new("ScreenGui")
		made.Name = "WeaponsFinalLayoutSpec"
		made.Archivable = false
		made.IgnoreGuiInset = true
		made.ScreenInsets = Enum.ScreenInsets.None
		made.Parent = StarterGui
		probe = made
		return made
	end
	return g
end

local function clearProbe()
	if probe ~= nil then
		probe:Destroy()
		probe = nil
	end
end

-- does Studio lay GUI out right now (an Offset frame gets its AbsoluteSize)?
local function layoutLive(): boolean
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(321, 123)
	box.Position = UDim2.fromOffset(9000, 0)
	box.Parent = holder()
	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromScale(0.5, 0.5)
	inner.Parent = box
	task.wait()
	local ok = (inner.AbsoluteSize - Vector2.new(160.5, 61.5)).Magnitude < 1
	box:Destroy()
	return ok
end

local caseIndex = 0

-- a fresh copy of Final laid out at W x H in `mode`; the four side states are shown so each is checked
local function laidOut(Layout: any, size: Vector2, mode: string): (Frame, Instance)
	caseIndex += 1
	local box = Instance.new("Frame")
	box.Name = "Case" .. caseIndex
	box.Size = UDim2.fromOffset(size.X, size.Y)
	box.Position = UDim2.fromOffset(9000 + caseIndex * 4100, 0)
	box.BackgroundTransparency = 1
	box.Parent = holder()
	local copy = (template() :: Instance):Clone()
	copy.Parent = box
	for _, name in { "SkinsBtn", "PassivesBtn", "BuyBtn", "Message" } do
		local o = copy:FindFirstChild(name, true)
		if o ~= nil and o:IsA("GuiObject") then
			o.Visible = true
		end
	end
	Layout.apply(copy, mode)
	task.wait()
	return box, copy
end

-- every visible GuiObject's chain is visible (Visible on itself and all its ancestors up to `root`)
local function shown(o: Instance, root: Instance): boolean
	local node: Instance? = o
	while node ~= nil and node ~= root do
		if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
			return false
		end
		node = node.Parent
	end
	return true
end

-- splats, shadows, glows and the backdrop may run past the edge by design (the user's PRIMARY splat does); a halftone
-- Texture is a mostly see-through picture whose dots sit inside its button (on touch the open tab's is wider than the
-- tab, right-aligned, so its empty left part can reach past the screen's edge)
local function decor(o: GuiObject): boolean
	local n = o.Name
	return o:GetAttribute("LayoutDecor") == true
		or n == "Background"
		or n == "Texture"
		or string.find(n, "Splat", 1, true) ~= nil
		or string.find(n, "Shadow", 1, true) ~= nil
		or string.find(n, "Glow", 1, true) ~= nil
end

-- PLAN §6: touch layouts show the short stat labels (the binder writes them; the template carries the long ones)
local SHORT_LABELS = { "DPS", "DAMAGE", "HEADSHOT", "RPM", "RANGE", "MODE" }

local function useShortLabels(copy: Instance)
	for i, text in SHORT_LABELS do
		local stat = copy:FindFirstChild("Stat" .. i, true)
		local label = if stat ~= nil then stat:FindFirstChild("Label") else nil
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = text
		end
	end
end

-- does this object draw anything itself (a container with no fill draws nothing)?
local function draws(o: GuiObject): boolean
	if o.BackgroundTransparency < 0.99 then
		return true
	end
	if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and (o :: any).Image ~= "" and (o :: any).ImageTransparency < 0.99 then
		return true
	end
	if (o:IsA("TextLabel") or o:IsA("TextButton")) and (o :: any).Text ~= "" and (o :: any).TextTransparency < 0.99 then
		return true
	end
	return false
end

-- the parts that draw and leave the screen (after clipping by ClipsDescendants / ScrollingFrames)
local function offScreen(box: Frame, root: Instance, label: string): { string }
	local origin = box.AbsolutePosition
	local W, H = box.AbsoluteSize.X, box.AbsoluteSize.Y
	local problems: { string } = {}
	local function visit(node: Instance, lo: Vector2, hi: Vector2, path: string)
		for _, c in node:GetChildren() do
			if not c:IsA("GuiObject") or not c.Visible then
				continue
			end
			local g = c :: GuiObject
			if decor(g) then
				continue
			end
			local p = g.AbsolutePosition - origin
			local s = g.AbsoluteSize
			local a = Vector2.new(math.max(p.X, lo.X), math.max(p.Y, lo.Y))
			local b = Vector2.new(math.min(p.X + s.X, hi.X), math.min(p.Y + s.Y, hi.Y))
			local name = path .. "." .. g.Name
			if b.X > a.X and b.Y > a.Y and draws(g) then
				if a.X < -BLEED or a.Y < -BLEED or b.X > W + BLEED or b.Y > H + BLEED then
					table.insert(problems, string.format("%s: %s at (%d, %d, %d x %d)", label, name, a.X, a.Y, b.X - a.X, b.Y - a.Y))
				end
			end
			local nlo, nhi = lo, hi
			if g.ClipsDescendants or g:IsA("ScrollingFrame") then
				nlo = Vector2.new(math.max(lo.X, p.X), math.max(lo.Y, p.Y))
				nhi = Vector2.new(math.min(hi.X, p.X + s.X), math.min(hi.Y, p.Y + s.Y))
			end
			visit(g, nlo, nhi, name)
		end
	end
	visit(root, Vector2.new(-math.huge, -math.huge), Vector2.new(math.huge, math.huge), root.Name)
	return problems
end

local function failWith(t: TestKit.Context, problems: { string })
	if #problems > 0 then
		local first = {}
		for i = 1, math.min(#problems, 8) do
			first[i] = problems[i]
		end
		t.fail(string.format("%d problem(s): %s", #problems, table.concat(first, " | ")))
	end
end

local function find(root: Instance, name: string): GuiObject?
	local o = root:FindFirstChild(name, true)
	return if o ~= nil and o:IsA("GuiObject") then o else nil
end

-- a button's tappable box in pt: its own, or a larger hit area child ("Hit" / "HitArea") when it has one
local function tapBox(o: GuiObject): Vector2
	local size = o.AbsoluteSize
	for _, name in { "Hit", "HitArea" } do
		local hit = o:FindFirstChild(name)
		if hit ~= nil and hit:IsA("GuiObject") then
			local h = (hit :: GuiObject).AbsoluteSize
			size = Vector2.new(math.max(size.X, h.X), math.max(size.Y, h.Y))
		end
	end
	return size
end

return function(t: TestKit.Context)
	local mod = moduleScript()
	if mod == nil then
		t.skip("LobbyController.WeaponsFinalLayout is not built yet (wf-layout)", function() end)
		return
	end
	local Layout = require(mod) :: any

	t.afterEach(function()
		clearProbe()
	end)

	t.describe("mode: the layout per screen and input (PLAN §6)", function()
		t.it("a PC monitor is Desktop, also at 4K and up to 2:1", function()
			t.expect(Layout.mode(Vector2.new(1920, 1080), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(3840, 2160), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(1280, 800), MOUSE)).toBe("Desktop")
			t.expect(Layout.mode(Vector2.new(2000, 1000), MOUSE)).toBe("Desktop") -- exactly 2:1 is not wider than 2:1
		end)
		t.it("wider than 2:1 is Wide (21:9, 32:9)", function()
			t.expect(Layout.mode(Vector2.new(2560, 1080), MOUSE)).toBe("Wide")
			t.expect(Layout.mode(Vector2.new(3440, 1440), MOUSE)).toBe("Wide")
			t.expect(Layout.mode(Vector2.new(5120, 1440), MOUSE)).toBe("Wide")
		end)
		t.it("a gamepad is Console (TV 720p / 1080p / 4K, Steam Deck)", function()
			t.expect(Layout.mode(Vector2.new(1280, 720), PAD)).toBe("Console")
			t.expect(Layout.mode(Vector2.new(1920, 1080), PAD)).toBe("Console")
			t.expect(Layout.mode(Vector2.new(3840, 2160), PAD)).toBe("Console")
			t.expect(Layout.mode(Vector2.new(1280, 800), PAD)).toBe("Console")
		end)
		t.it("touch under 500 pt tall is Phone, 500 pt and up is Tablet", function()
			t.expect(Layout.mode(Vector2.new(667, 375), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(734, 372), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(844, 390), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(932, 430), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(1000, 499), TOUCH)).toBe("Phone")
			t.expect(Layout.mode(Vector2.new(1000, 500), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1024, 768), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1067, 800), TOUCH)).toBe("Tablet")
			t.expect(Layout.mode(Vector2.new(1180, 820), TOUCH)).toBe("Tablet")
		end)
		t.it("always one of the five modes, whatever the screen", function()
			local known = { Desktop = true, Wide = true, Console = true, Tablet = true, Phone = true }
			for _, s in SIZES do
				for _, input in INPUTS do
					local m = Layout.mode(Vector2.new(s[2], s[3]), input)
					t.expect(known[m]).toBe(true)
				end
			end
		end)
	end)

	t.describe("grid: the card spots per mode", function()
		t.it("Desktop is your reworked frame: 3 per row, 175 x 175 cards at the Figma slots, rows 203 px apart", function()
			local g = Layout.grid("Desktop")
			t.expect(g.PerRow).toBe(3)
			t.expect(g.Card).toBeCloseTo(Vector2.new(175, 175), 0.51)
			t.expect(g.RowStep).toBeCloseTo(203, 0.51)
			local want = { { 72, 287 }, { 272, 287 }, { 472, 287 }, { 72, 490 }, { 272, 490 }, { 472, 490 }, { 72, 693 }, { 272, 693 }, { 472, 693 } } -- (2026-11-10) column 3 at x 472
			t.expect(#g.Spots >= 4).toBe(true)
			for i = 1, math.min(#g.Spots, #want) do
				t.expect(g.Spots[i]).toBeCloseTo(Vector2.new(want[i][1], want[i][2]), 0.51)
			end
		end)
		t.it("(2026-11-10) your updated tabs at x 72 / 270 / 431 / 592 and the price splat (BUY) beside the gun", function()
			local plan = Layout.plan("Desktop")
			local want = { 72, 270, 431, 592 }
			for i = 1, 4 do
				t.expect(plan.Boxes.Tabs.x + plan.Boxes["Tab" .. i].x).toBeCloseTo(want[i], 0.51)
			end
			local buy, side = plan.Boxes.BuyBtn, plan.Boxes.Side
			t.expect(side.x + buy.x).toBeCloseTo(1039.911, 0.51)
			t.expect(side.y + buy.y).toBeCloseTo(739.844, 0.51)
		end)
		t.it("Phone: cards x0.6 (105 x 105), 3 across at x 20 / 137 / 254 (12 px gaps), rows 117 apart, under the tabs", function()
			local g = Layout.grid("Phone")
			t.expect(g.PerRow).toBe(3)
			t.expect(g.Card).toBeCloseTo(Vector2.new(105, 105), 0.51)
			t.expect(g.RowStep).toBeCloseTo(117, 0.51)
			t.expect(g.Spots[1].X).toBeCloseTo(20, 0.51)
			t.expect(g.Spots[2].X).toBeCloseTo(137, 0.51)
			t.expect(g.Spots[3].X).toBeCloseTo(254, 0.51)
			t.expect(g.Spots[2].Y).toBeCloseTo(g.Spots[1].Y, 0.01)
			t.expect(g.Spots[4].Y - g.Spots[1].Y).toBeCloseTo(117, 0.51)
			-- (2026-11-04, the lead: phone text >= 14 pt wins) the phone tabs grew to 44 pt, so the cards start under the tab
			-- row, never higher than touchGeom's y 126
			local tabs = Layout.plan("Phone").Boxes.Tabs
			t.expect(g.Spots[1].Y >= 126 - 0.51).toBe(true)
			t.expect(g.Spots[1].Y >= tabs.y + tabs.h).toBe(true)
		end)
		t.it("Tablet: cards x0.72 (126 x 126), 3 across from (20, 180), 14 / 16 px gaps", function()
			local g = Layout.grid("Tablet")
			t.expect(g.PerRow).toBe(3)
			t.expect(g.Card).toBeCloseTo(Vector2.new(126, 126), 0.51)
			t.expect(g.RowStep).toBeCloseTo(142, 0.51)
			t.expect(g.Spots[1]).toBeCloseTo(Vector2.new(20, 180), 0.51)
			t.expect(g.Spots[2]).toBeCloseTo(Vector2.new(160, 180), 0.51)
			t.expect(g.Spots[4]).toBeCloseTo(Vector2.new(20, 322), 0.51)
		end)
		t.it("every mode: 3 per row, spots in reading order, the view holds the first card", function()
			for _, mode in { "Desktop", "Wide", "Console", "Tablet", "Phone" } do
				local g = Layout.grid(mode)
				t.expect(g.PerRow).toBe(3)
				t.expect(#g.Spots >= 4).toBe(true)
				t.expect(g.Spots[2].X > g.Spots[1].X).toBe(true)
				t.expect(g.Spots[4].Y > g.Spots[1].Y).toBe(true)
				t.expect(typeof(g.View)).toBe("Rect")
				local v = g.View :: Rect
				t.expect(v.Min.X <= g.Spots[1].X + 0.5 and v.Min.Y <= g.Spots[1].Y + 0.5).toBe(true)
				t.expect(v.Width >= 3 * g.Card.X).toBe(true)
			end
		end)
	end)

	t.describe("glyphs: the console pad spots (D14)", function()
		t.it("Console has LB / RB (tabs), Y (TEST), X (SKINS), B (BACK)", function()
			local g = Layout.glyphs("Console")
			for _, key in { "LB", "RB", "Y", "X", "B" } do
				t.expect(typeof(g[key])).toBe("UDim2")
			end
		end)
		t.it("no pad glyphs on the mouse or touch layouts", function()
			for _, mode in { "Desktop", "Wide", "Tablet", "Phone" } do
				local g = Layout.glyphs(mode)
				t.expect(next(g or {})).toBeNil()
			end
		end)
	end)

	t.describe("apply on the template", function()
		if template() == nil then
			t.skip("FinalWeapons (its frame, Drafts.WeaponsScreen_FinalV3, was deleted 2026-11-18)", function() end)
			return
		end

		t.it("nothing that draws leaves the screen at the importer's 11 sizes, in the mode each input picks", function()
			if not layoutLive() then
				return -- Studio isn't laying GUI out (window in the background / screen locked): nothing to measure
			end
			local problems: { string } = {}
			local done: { [string]: boolean } = {}
			for _, s in SIZES do
				local size = Vector2.new(s[2], s[3])
				for _, input in INPUTS do
					local mode = Layout.mode(size, input)
					local key = s[1] .. "/" .. mode
					if done[key] then
						continue
					end
					done[key] = true
					local box, copy = laidOut(Layout, size, mode)
					for _, p in offScreen(box, copy, key) do
						table.insert(problems, p)
					end
					box:Destroy()
				end
			end
			failWith(t, problems)
		end)

		t.it("Phone hides CUSTOMIZATION (D15); Desktop shows it", function()
			local function title(copy: Instance): GuiObject?
				local board = find(copy, "Board")
				local o = if board ~= nil then board:FindFirstChild("Title") else nil
				return if o ~= nil and o:IsA("GuiObject") then o else find(copy, "Title")
			end
			local box, copy = laidOut(Layout, PHONE, "Phone")
			local phoneTitle = title(copy)
			t.expect(phoneTitle).never.toBeNil()
			t.expect(shown(phoneTitle :: GuiObject, copy)).toBe(false)
			box:Destroy()
			local box2, copy2 = laidOut(Layout, Vector2.new(1920, 1080), "Desktop")
			t.expect(shown(title(copy2) :: GuiObject, copy2)).toBe(true)
			box2:Destroy()
		end)

		t.it("Console draws the board x0.92 of Desktop's at the same screen (title-safe)", function()
			if not layoutLive() then
				return
			end
			local size = Vector2.new(1920, 1080)
			local box, copy = laidOut(Layout, size, "Desktop")
			local desk = (find(copy, "Board") :: GuiObject).AbsoluteSize
			box:Destroy()
			local box2, copy2 = laidOut(Layout, size, "Console")
			local tv = (find(copy2, "Board") :: GuiObject).AbsoluteSize
			box2:Destroy()
			t.expect(tv.X).toBeCloseTo(desk.X * 0.92, 2)
			t.expect(tv.Y).toBeCloseTo(desk.Y * 0.92, 2)
		end)

		t.it("Wide pins BACK to the left edge and the coins / gems to the right (D16)", function()
			if not layoutLive() then
				return
			end
			local size = Vector2.new(2560, 1080)
			local box, copy = laidOut(Layout, size, "Wide")
			local origin = box.AbsolutePosition
			local back = find(copy, "BackBtn") :: GuiObject
			local gems = find(copy, "Gems") :: GuiObject
			local board = find(copy, "Board") :: GuiObject
			local boardLeft = board.AbsolutePosition.X - origin.X
			t.expect(boardLeft > 100).toBe(true) -- the board itself stays centred (320 px in at 2560 x 1080)
			-- your frame keeps BACK 17 px and the gems 56 px from the board's edges: pinned, they keep that from the screen's
			t.expect(back.AbsolutePosition.X - origin.X < 80).toBe(true)
			t.expect(size.X - (gems.AbsolutePosition.X - origin.X + gems.AbsoluteSize.X) < 80).toBe(true)
			box:Destroy()
		end)

		-- (2026-11-04, the lead) touch targets >= 44 pt as drawn: the phone tabs and side buttons grew to 44 pt (they were
		-- the plan's 34 / 43 pt); each is a GuiButton, so UiScreens' UiFx.BindAll also gives it the touch hit area
		t.it("on the plan's phone (844 x 390 pt) every touch button is >= 44 pt as drawn: TEST, BACK, cards, tabs, SKINS, PASSIVES, BUY", function()
			if not layoutLive() then
				return
			end
			local box, copy = laidOut(Layout, PHONE, "Phone")
			local problems: { string } = {}
			local names = { "TestBtn", "BackBtn", "Card1", "Card2", "Card3", "Card4", "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab", "SkinsBtn", "PassivesBtn", "BuyBtn" }
			for _, name in names do
				local o = find(copy, name)
				if o == nil then
					table.insert(problems, name .. " is missing")
					continue
				end
				if not (o :: Instance):IsA("GuiButton") then
					table.insert(problems, name .. " is not a GuiButton")
				end
				local tap = tapBox(o :: GuiObject)
				if math.min(tap.X, tap.Y) < TOUCH_MIN - 0.01 then
					table.insert(problems, string.format("%s %.1f x %.1f pt", name, tap.X, tap.Y))
				end
			end
			box:Destroy()
			failWith(t, problems)
		end)

		t.it("on the plan's phone every text is >= 14 pt", function()
			if not layoutLive() then
				return
			end
			local box, copy = laidOut(Layout, PHONE, "Phone")
			useShortLabels(copy)
			task.wait()
			local problems: { string } = {}
			for _, d in copy:GetDescendants() do
				if not (d:IsA("TextLabel") or d:IsA("TextButton")) then
					continue
				end
				local label = d :: any
				if string.match(label.Text, "%S") == nil or label.TextTransparency >= 0.99 or not shown(d, copy) then
					continue
				end
				-- TextBounds is in on-screen px and one line of FredokaOne is TextSize tall (checked 2026-11-04)
				local lines = #string.split(label.Text, "\n")
				local pt = label.TextBounds.Y / math.max(1, lines)
				if pt < TEXT_MIN - 0.01 then
					table.insert(problems, string.format("%s %q %.1f pt", d:GetFullName():gsub("^.-%.Final%.", ""), label.Text, pt))
				end
			end
			box:Destroy()
			failWith(t, problems)
		end)

		t.it("apply can run again on the same frame (mode changes at runtime) and lands where a fresh apply does", function()
			if not layoutLive() then
				return
			end
			local size = Vector2.new(1920, 1080)
			local box, copy = laidOut(Layout, size, "Phone")
			Layout.apply(copy, "Console")
			Layout.apply(copy, "Desktop")
			task.wait()
			local box2, fresh = laidOut(Layout, size, "Desktop")
			local problems: { string } = {}
			for _, name in { "Title", "Grid", "TestBtn", "Side", "Stats", "BackBtn", "Coins", "Gems", "ItemName", "Kills" } do
				local a, b = find(copy, name), find(fresh, name)
				if a == nil or b == nil then
					table.insert(problems, name .. " missing")
					continue
				end
				local pa = (a :: GuiObject).AbsolutePosition - box.AbsolutePosition
				local pb = (b :: GuiObject).AbsolutePosition - box2.AbsolutePosition
				if (pa - pb).Magnitude > 1 or ((a :: GuiObject).AbsoluteSize - (b :: GuiObject).AbsoluteSize).Magnitude > 1 then
					table.insert(problems, string.format("%s at %s / %s vs %s / %s", name, tostring(pa), tostring((a :: GuiObject).AbsoluteSize), tostring(pb), tostring((b :: GuiObject).AbsoluteSize)))
				end
				if shown(a :: GuiObject, copy) ~= shown(b :: GuiObject, fresh) then
					table.insert(problems, name .. " visibility differs")
				end
			end
			box:Destroy()
			box2:Destroy()
			failWith(t, problems)
		end)
	end)
end
