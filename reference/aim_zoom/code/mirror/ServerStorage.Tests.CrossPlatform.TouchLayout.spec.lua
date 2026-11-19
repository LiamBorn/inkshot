--!strict
-- Touch layout placement: the controls never cover the touch HUD (Chat 14 compact layout) on phones,
-- tablets and portrait screens, thumbs get large targets, the MAP target is the HUD minimap corner.
-- (Chat 41) The standalone MAP column starts below the wave H designer HUD's mode label (its runtime goal
-- line included), measured on a detached copy of the designer GameplayHUDScreen at every screen size.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudLayout = require(Controllers.UIController.Layout)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local HudGeometry = require(Controllers.MobileController.HudGeometry)
local GameplayScreen = require(Controllers.UIController.MatchHud.Screens.GameplayScreen)
local HudStore = require(Controllers.UIController.MatchHud.Store)
local LobbyLayout = require(Controllers.LobbyController.Layout)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

-- Logical (point) resolutions: iPhones, Androids, iPads, Android tablets, portrait, desktop touch.
local VIEWPORTS: { Vector2 } = {
	Vector2.new(844, 390), -- iPhone 12-14
	Vector2.new(667, 375), -- iPhone SE / 8
	Vector2.new(932, 430), -- iPhone Pro Max
	Vector2.new(896, 414), -- iPhone 11
	Vector2.new(800, 360), -- Android 20:9
	Vector2.new(915, 412), -- Pixel 7
	Vector2.new(740, 360), -- Galaxy S8
	Vector2.new(640, 360), -- small Android 16:9
	Vector2.new(1024, 768), -- iPad
	Vector2.new(1180, 820), -- iPad Air
	Vector2.new(1366, 1024), -- iPad Pro 12.9
	Vector2.new(1280, 800), -- Android tablet
	Vector2.new(962, 601), -- Galaxy Tab
	Vector2.new(1920, 1080), -- touch laptop
	Vector2.new(390, 844), -- portrait phone
	Vector2.new(375, 667), -- portrait small phone
	Vector2.new(768, 1024), -- portrait iPad
	-- (Chat 41) Chat 39's fake viewports and Studio windows
	Vector2.new(1280, 720),
	Vector2.new(2560, 1080),
	Vector2.new(1131, 770),
	Vector2.new(1435, 770),
}

local GAP = 2 -- pixels demanded between a control and any HUD element

--[[
	(Chat 41) Calls `body` with the designer HUD's mode label on a detached, script-free copy of
	GameplayHUDScreen driven by GameplayScreen (which adds the goal line under the mode name at runtime);
	the label is nil where the place has no designer UI. The copy is destroyed afterwards.
]]
local function withModeLabel(body: (label: GuiObject?) -> ())
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") then
		body(nil)
		return
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local screen = GameplayScreen.new({ Gui = gui, Store = HudStore.new() })
	local found = gui:FindFirstChild("ModeLabel", true)
	local label: GuiObject? = if found ~= nil and found:IsA("GuiObject") then found else nil
	local ok, problem = pcall(function(): string?
		body(label)
		return nil
	end)
	screen:Destroy()
	host:Destroy()
	if not ok then
		error(problem, 0)
	end
end

local function sizeKey(size: Vector2): string
	return string.format("%dx%d", size.X, size.Y)
end

-- The mode label's rect (layer pixels) at every size in `sizes`, by sizeKey (empty without the designer UI).
local function labelRects(sizes: { Vector2 }): { [string]: Rect }
	local rects: { [string]: Rect } = {}
	withModeLabel(function(label: GuiObject?)
		if label == nil then
			return
		end
		for _, size in sizes do
			local rect = HudGeometry.bounds(label, size)
			if rect ~= nil then
				rects[sizeKey(size)] = rect
			end
		end
	end)
	return rects
end

-- (Group 356) TouchLayout.compute's rule: a label moves the MAP column only when it overlaps the column (the gear
-- beside MAP on portrait screens) and starts above the MAP button's bottom; the Group 356 HUD's mode label sits
-- top-right, beside the scores, and leaves the column alone.
local function sharesColumn(label: Rect, plain: TouchLayout.Layout, size: Vector2, hudScale: number): boolean
	local gap = TouchConfig.Map.LabelGap * hudScale
	local settingsGap = TouchConfig.Settings.Gap * hudScale
	local settingsSize = TouchConfig.Settings.Size * hudScale
	local map = plain.MapButton
	local columnMaxX = if size.Y > size.X then map.Max.X + settingsGap + settingsSize else math.max(map.Max.X, map.Min.X + settingsSize)
	return label.Min.X < columnMaxX + gap and label.Max.X > map.Min.X - gap and label.Min.Y < map.Max.Y + gap
end

local function layoutFor(size: Vector2, topInset: number?, minimap: Rect?, label: Rect?): (TouchLayout.Layout, number)
	local hudScale = HudLayout.computeScale(size, true)
	return TouchLayout.compute(
		size,
		{ HudScale = hudScale, TopInset = topInset, MinimapRect = minimap, ModeLabelRect = label }
	),
		hudScale
end

return function(t: TestKit.Context)
	t.describe("no overlap with the touch HUD", function()
		t.it("keeps every control off every HUD zone on phones, tablets and portrait screens", function()
			local failures: { string } = {}
			local labels = labelRects(VIEWPORTS) -- (Chat 41) the designer mode label, where the place has it
			for _, size in VIEWPORTS do
				local hudScale = HudLayout.computeScale(size, true)
				-- With and without the Roblox top bar pushing the HUD's right column / minimap down.
				for _, topInset in { 0, (58 + 8) / hudScale } do
					local layout = layoutFor(size, topInset, nil, labels[sizeKey(size)])
					local zones = TouchLayout.hudZones(size, hudScale, topInset)
					local problems = TouchLayout.findOverlaps(layout, zones, GAP)
					if #problems > 0 then
						table.insert(
							failures,
							string.format("%dx%d inset %.0f: %s", size.X, size.Y, topInset, table.concat(problems, ", "))
						)
					end
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)

		t.it("starts the MAP column below the designer HUD's mode label and its goal line (Chat 41)", function()
			local labels = labelRects(VIEWPORTS)
			if next(labels) == nil then
				return -- no designer UI in this place: nothing to measure
			end
			local failures: { string } = {}
			for _, size in VIEWPORTS do
				local label = labels[sizeKey(size)]
				local plain, hudScale = layoutFor(size, 0)
				local layout = layoutFor(size, 0, nil, label)
				local gap = TouchConfig.Map.LabelGap * hudScale
				local map, settings = layout.MapButton, layout.SettingsButton
				local shares = sharesColumn(label, plain, size, hudScale)
				local wanted = if shares then math.max(plain.MapButton.Min.Y, label.Max.Y + gap) else plain.MapButton.Min.Y
				if math.abs(map.Min.Y - wanted) > 1e-3 or (shares and map.Min.Y < label.Max.Y + gap - 1e-3) then
					table.insert(failures, string.format("%dx%d: MAP top %.1f, label bottom %.1f", size.X, size.Y, map.Min.Y, label.Max.Y))
				end
				-- the gear keeps Chat 39's rules: below MAP on landscape screens, beside it on portrait ones
				local settingsGap = TouchConfig.Settings.Gap * hudScale
				local expected = if size.Y > size.X
					then Vector2.new(map.Max.X + settingsGap, map.Min.Y)
					else Vector2.new(map.Min.X, map.Max.Y + settingsGap)
				if (settings.Min - expected).Magnitude > 1e-3 or settings.Max.Y > size.Y then
					table.insert(failures, string.format("%dx%d: SETTINGS at %s", size.X, size.Y, tostring(settings.Min)))
				end
				local problems = TouchLayout.findOverlaps(layout, {}, GAP)
				if #problems > 0 then
					table.insert(failures, string.format("%dx%d: %s", size.X, size.Y, table.concat(problems, ", ")))
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
			-- Chat 39's screenshot size: the slot alone left the MAP button on the goal line there
			local window = Vector2.new(1131, 770)
			local plain, windowScale = layoutFor(window, 0)
			local label = labels[sizeKey(window)]
			if sharesColumn(label, plain, window, windowScale) then -- a mode label in the MAP column (Groups 307 / 353)
				t.expect(plain.MapButton.Min.Y < label.Max.Y + 1).toBe(true)
				t.expect(layoutFor(window, 0, nil, label).MapButton.Min.Y > label.Max.Y + 1).toBe(true)
			else -- (Group 356) beside the scores: the column stays where it is
				t.expect(layoutFor(window, 0, nil, label).MapButton.Min.Y).toBeCloseTo(plain.MapButton.Min.Y, 1e-3)
			end
		end)

		t.it("measures the mode label like the engine lays it out (HudGeometry vs LobbyController/Layout)", function()
			withModeLabel(function(label: GuiObject?)
				if label == nil then
					return
				end
				for _, size in { Vector2.new(844, 390), Vector2.new(1131, 770), Vector2.new(2560, 1080), Vector2.new(375, 667) } do
					-- the label's own rect, walked down from its ScreenGui with the lobby's independent solver
					local chain: { GuiObject } = {}
					local node: Instance? = label
					while node ~= nil and node:IsA("GuiObject") do
						table.insert(chain, 1, node)
						node = node.Parent
					end
					local pos, rectSize = Vector2.zero, size
					for _, link in chain do
						pos, rectSize = LobbyLayout.rect(link, pos, rectSize)
					end
					local solvedPos, solvedSize = HudGeometry.solve(label, size)
					t.expect(solvedPos).toBeCloseTo(pos, 1e-3)
					t.expect(solvedSize).toBeCloseTo(rectSize, 1e-3)
					-- the bounds hold the goal line below the mode name
					local bounds = HudGeometry.bounds(label, size) :: Rect
					t.expect(bounds.Max.Y > pos.Y + rectSize.Y).toBe(true)
					t.expect(bounds.Min.Y <= pos.Y + 1e-3).toBe(true)
				end
			end)
		end)

		t.it("follows a label only where it shares the MAP column, and reports one moved onto it", function()
			local size = Vector2.new(1024, 768)
			local plain, hudScale = layoutFor(size, 0)
			-- a label on the right half of the screen leaves the column alone
			local right = Rect.new(600, 10, 900, 300)
			t.expect(layoutFor(size, 0, nil, right).MapButton.Min.Y).toBeCloseTo(plain.MapButton.Min.Y, 1e-3)
			-- a label below the whole MAP column leaves it alone too
			local below = Rect.new(10, 600, 300, 640)
			t.expect(layoutFor(size, 0, nil, below).MapButton.Min.Y).toBeCloseTo(plain.MapButton.Min.Y, 1e-3)
			-- a tall label on the left pushes MAP (and the gear) down
			local tall = Rect.new(10, 10, 300, 120)
			local pushed = layoutFor(size, 0, nil, tall)
			t.expect(pushed.MapButton.Min.Y).toBeCloseTo(120 + TouchConfig.Map.LabelGap * hudScale, 1e-3)
			t.expect(pushed.SettingsButton.Min.Y).toBeCloseTo(pushed.MapButton.Max.Y + TouchConfig.Settings.Gap * hudScale, 1e-3)
			t.expect(TouchLayout.findOverlaps(pushed, {}, GAP)).toHaveLength(0)
			-- moved back onto the label: reported
			pushed.MapButton = Rect.new(pushed.MapButton.Min - Vector2.new(0, 40), pushed.MapButton.Max - Vector2.new(0, 40))
			pushed.SettingsButton = Rect.new(Vector2.new(20, 100), Vector2.new(60, 140))
			local problems = TouchLayout.findOverlaps(pushed, {}, GAP)
			t.expect(problems).toContain("MapButton x ModeLabel")
			t.expect(problems).toContain("SettingsButton x ModeLabel")
		end)

		t.it("drops the standalone MAP button below the HUD top bar in portrait", function()
			local size = Vector2.new(390, 844)
			local layout, hudScale = layoutFor(size, 0)
			t.expect(layout.MapButton.Min.Y).toBeCloseTo(TouchConfig.Portrait.MapMinTop * hudScale, 1e-3)
			t.expect(layout.MapButton.Min.Y).toBeGreaterThan(TouchLayout.hudZones(size, hudScale, 0).TopBar.Max.Y)
			-- A top-bar inset already pushes the slot lower: the button stays on the slot then.
			local inset = (58 + 8) / hudScale
			local pushed = layoutFor(size, inset)
			t.expect(pushed.MapButton.Min.Y).toBeCloseTo(pushed.MapSlot.Min.Y, 1e-3)
		end)

		t.it("puts the in-round SETTINGS button below MAP (beside it in portrait), on screen, thumb-sized (Chat 39)", function()
			for _, size in VIEWPORTS do
				local layout, hudScale = layoutFor(size, 0)
				local settings, map = layout.SettingsButton, layout.MapButton
				local gap = TouchConfig.Settings.Gap * hudScale
				if size.Y > size.X then
					t.expect(settings.Min.X).toBeCloseTo(map.Max.X + gap, 1e-3)
					t.expect(settings.Min.Y).toBeCloseTo(map.Min.Y, 1e-3)
				else
					t.expect(settings.Min.X).toBeCloseTo(map.Min.X, 1e-3)
					t.expect(settings.Min.Y).toBeCloseTo(map.Max.Y + gap, 1e-3)
				end
				t.expect(settings.Width).toBeCloseTo(TouchConfig.Settings.Size * hudScale, 1e-3)
				t.expect(settings.Max.Y <= size.Y).toBe(true)
				if size.X > size.Y and size.Y <= 500 then
					t.expect(settings.Height).toBeGreaterThanOrEqual(44) -- the touch target on landscape phones
				end
			end
			-- moved onto the HUD top bar: reported like any control
			local size = Vector2.new(844, 390)
			local layout, hudScale = layoutFor(size, 0)
			local zones = TouchLayout.hudZones(size, hudScale, 0)
			layout.SettingsButton = Rect.new(zones.TopBar.Min, zones.TopBar.Min + Vector2.new(40, 40))
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("SettingsButton x TopBar")
		end)

		t.it("reports a control that is moved onto the HUD", function()
			local size = Vector2.new(844, 390)
			local layout, hudScale = layoutFor(size, 0)
			local zones = TouchLayout.hudZones(size, hudScale, 0)
			layout.Buttons.Fire.Center = (zones.TopBar.Min + zones.TopBar.Max) / 2
			local problems = TouchLayout.findOverlaps(layout, zones, GAP)
			t.expect(problems).toContain("Fire x TopBar")
		end)

		t.it("reports controls that overlap each other or leave the screen", function()
			local size = Vector2.new(844, 390)
			local layout, hudScale = layoutFor(size, 0)
			layout.Buttons.Jump.Center = layout.Buttons.Fire.Center
			layout.Buttons.Special.Center = Vector2.new(size.X + 10, 100)
			local problems = TouchLayout.findOverlaps(layout, TouchLayout.hudZones(size, hudScale, 0), GAP)
			t.expect(problems).toContain("Fire x Jump")
			t.expect(problems).toContain("Special x Screen")
		end)

		t.it("mirrors the HUD's compact minimap slot for the MAP target, top inset included", function()
			local size = Vector2.new(844, 390)
			local hudScale = HudLayout.computeScale(size, true)
			local inset = 30
			local layout = layoutFor(size, inset)
			local slot = layout.MapSlot
			t.expect(slot.Min).toBeCloseTo(Vector2.new(42, 84 + inset) * hudScale, 1e-3)
			t.expect(Vector2.new(slot.Width, slot.Height)).toBeCloseTo(Vector2.new(150, 278) * hudScale, 1e-3)
			t.expect(layout.MapStandalone).toBe(true)
			t.expect(layout.Map.Min).toBeCloseTo(slot.Min, 1e-9)
			t.expect(layout.Map.Height).toBeCloseTo(TouchConfig.Map.ButtonHeight * hudScale, 1e-3)
		end)

		t.it("uses the live minimap rect when the HUD shows one", function()
			local minimap = Rect.new(20, 50, 100, 190)
			local layout = layoutFor(Vector2.new(844, 390), 0, minimap)
			t.expect(layout.MapStandalone).toBe(false)
			t.expect(layout.Map.Min).toEqual(minimap.Min)
			t.expect(layout.Map.Max).toEqual(minimap.Max)
		end)

		t.it("puts SETTINGS beside a live minimap, top-aligned, never on it (2026-10-06: the HUD's map card)", function()
			for _, size in VIEWPORTS do
				local hudScale = HudLayout.computeScale(size, true)
				local minimap = Rect.new(Vector2.new(14, 38), Vector2.new(14, 38) + Vector2.new(70, 92) * (size.Y / 390))
				local layout = layoutFor(size, 0, minimap)
				local settings = layout.SettingsButton
				t.expect(settings.Min.X).toBeCloseTo(minimap.Max.X + TouchConfig.Settings.Gap * hudScale, 1e-3)
				t.expect(settings.Min.Y).toBeCloseTo(minimap.Min.Y, 1e-3)
				t.expect(settings.Max.X <= size.X and settings.Max.Y <= size.Y).toBe(true)
				local apart = settings.Min.X >= minimap.Max.X or settings.Min.Y >= minimap.Max.Y
				t.expect(apart).toBe(true)
			end
		end)
	end)

	t.describe("thumb targets and placement", function()
		t.it("gives landscape phones thumb-sized targets with FIRE the largest", function()
			for _, size in VIEWPORTS do
				if size.X > size.Y and size.Y <= 500 then
					local layout = layoutFor(size)
					local fire = layout.Buttons.Fire
					t.expect(fire.Radius * 2).toBeGreaterThanOrEqual(70)
					for name, button in layout.Buttons do
						t.expect(button.HitRadius * 2).toBeGreaterThanOrEqual(44)
						if name ~= "Fire" then
							t.expect(button.Radius).toBeLessThan(fire.Radius)
						end
					end
				end
			end
		end)

		t.it("anchors the cluster to the bottom-right and the stick to the bottom-left (844x390)", function()
			local size = Vector2.new(844, 390)
			local layout = layoutFor(size)
			local scale = 390 / 760 -- the HUD touch scale of this phone
			t.expect(layout.Scale).toBeCloseTo(scale, 1e-9)
			t.expect(layout.Buttons.Fire.Center).toBeCloseTo(Vector2.new(844 - 266 * scale, 390 - 120 * scale), 1e-3)
			t.expect(layout.Buttons.Jump.Center).toBeCloseTo(Vector2.new(844 - 91 * scale, 390 - 95 * scale), 1e-3)
			t.expect(layout.StickIdle).toBeCloseTo(Vector2.new(340 * scale, 390 - 200 * scale), 1e-3)
			t.expect(layout.StickSplitX).toBeCloseTo(422, 1e-9)
			t.expect(layout.StickRadius).toBeCloseTo(TouchConfig.Stick.Radius * scale, 1e-9)
			t.expect(layout.Portrait).toBe(false)
		end)

		t.it("lifts both clusters on portrait screens", function()
			local size = Vector2.new(390, 844)
			local layout = layoutFor(size)
			local scale = layout.Scale
			local lift = TouchConfig.Portrait.Lift
			t.expect(layout.Portrait).toBe(true)
			t.expect(layout.Buttons.Fire.Center.Y).toBeCloseTo(844 + (-120 - lift) * scale, 1e-3)
			t.expect(layout.StickIdle.Y).toBeCloseTo(844 + (-200 - lift) * scale, 1e-3)
		end)

		t.it("clamps the control scale to TouchConfig.Scale", function()
			t.expect(TouchLayout.touchScale(1.2)).toBe(TouchConfig.Scale.Max)
			t.expect(TouchLayout.touchScale(0.1)).toBe(TouchConfig.Scale.Min)
			t.expect(TouchLayout.touchScale(0 / 0)).toBe(TouchConfig.Scale.Min)
			local layout = layoutFor(Vector2.new(1920, 1080))
			t.expect(layout.Scale).toBe(TouchConfig.Scale.Max)
			t.expect(layout.HudScale).toBeGreaterThan(layout.Scale)
		end)

		t.it("rejects invalid sizes and scales", function()
			t.expect(function()
				TouchLayout.compute(Vector2.new(0, 390), { HudScale = 0.5 })
			end).toThrow("size")
			t.expect(function()
				TouchLayout.compute(Vector2.new(844, 390), { HudScale = 0 })
			end).toThrow("HudScale")
		end)
	end)

	t.describe("hitTest", function()
		t.it("picks buttons by their hit circle, then the MAP target, else nothing", function()
			local layout = layoutFor(Vector2.new(844, 390))
			for name, button in layout.Buttons do
				t.expect(TouchLayout.hitTest(layout, button.Center)).toBe(name)
				-- Just outside the drawn circle but inside the thumb slop still counts.
				local edge = button.Center + Vector2.new(0, -(button.Radius + (button.HitRadius - button.Radius) / 2))
				t.expect(TouchLayout.hitTest(layout, edge)).toBe(name)
			end
			local mapCenter = (layout.Map.Min + layout.Map.Max) / 2
			t.expect(TouchLayout.hitTest(layout, mapCenter)).toBe("Map")
			t.expect(TouchLayout.hitTest(layout, Vector2.new(200, 300))).toBeNil() -- stick zone
			t.expect(TouchLayout.hitTest(layout, Vector2.new(600, 120))).toBeNil() -- look zone
		end)

		t.it("resolves overlapping hit areas by the nearest centre", function()
			local layout = layoutFor(Vector2.new(844, 390))
			local fire = layout.Buttons.Fire
			local jump = layout.Buttons.Jump
			-- A point just on Jump's side of the midpoint between the two centres.
			local between = fire.Center:Lerp(jump.Center, 0.55)
			local hit = TouchLayout.hitTest(layout, between)
			if (between - fire.Center).Magnitude <= fire.HitRadius and (between - jump.Center).Magnitude <= jump.HitRadius then
				t.expect(hit).toBe("Jump")
			end
		end)

		t.it("ignores buttons when asked (splatted: only the map)", function()
			local layout = layoutFor(Vector2.new(844, 390))
			t.expect(TouchLayout.hitTest(layout, layout.Buttons.Fire.Center, false)).toBeNil()
			t.expect(TouchLayout.hitTest(layout, (layout.Map.Min + layout.Map.Max) / 2, false)).toBe("Map")
		end)
	end)
end
