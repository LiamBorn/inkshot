import sys
p = sys.argv[1]
s = open(p).read()
def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:80], s.count(old))
    s = s.replace(old, new)

rep("""-- ones, below it beside the live map card), clear of the zones, the controls and the designer HUD on touch.
""", """-- ones, below it beside the live map card), clear of the zones, the controls and the designer HUD on touch.
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) MELEE and SLIDE in the right cluster (where Chat 14's
-- gone 3-line feed band was: the KillFeed zone is the designer HUD's top-right feed now, the special orb column is
-- dropped), EMOTE and BOARD below the live map card (none without it), clear of the controls and the designer HUD.
""")

rep("""local TOUCH_HUD_PARTS = {
	"KillFeed",
	"Toast",
	"ToastSlot",
	"ModeLabel",
	"Crosshair",
	"Loadout",
	"HealthBar",
	"Countdown",
	"Callout",
	"SpecialPrompt",
	"KillBanner",
	"Abilities",
}
""", """local TOUCH_HUD_PARTS = {
	"KillFeed",
	"Toast",
	"ToastSlot",
	"ModeLabel",
	"Crosshair",
	"Loadout",
	"HealthBar",
	"Countdown",
	"Callout",
	"SpecialPrompt",
	"KillBanner",
	"Abilities",
}
-- (2026-10-14, GameplayNew) the new HUD's own parts (reference/gameplay_new/PLAN.md C1), counted only where the
-- template has them and they show after the Touch step (the key bar and column hide on touch)
local GAMEPLAY_NEW_PARTS = { "Player", "GunSlots", "WeaponName", "KeyBar", "Controls" }
""")

rep("""	t.describe("thumb targets and placement", function()""", """	-- (2026-10-14, GameplayNew; PLAN.md D15) EMOTE and BOARD below the live map card, MELEE and SLIDE in the right cluster
	local newCase = if TouchConfig.HudExtras == true then t.it else t.skip
	-- The live match HUD as touch lays it out (withTouchHud's steps on the template the game uses now: after the
	-- GameplayNew swap that is the new HUD, while the checks above may read the parked one)
	local LIVE_HUD_NAME = "GameplayHUDScreen"
	local function withLiveTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }) -> ())
		local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
		local live = if templates ~= nil then templates:FindFirstChild(LIVE_HUD_NAME) else nil
		if live == nil or not live:IsA("ScreenGui") then
			body(nil, {})
			return
		end
		local host = Instance.new("Folder")
		local gui = ScreenCloner.CloneScreen(live, host)
		local screen = GameplayScreen.new({ Gui = gui, Store = HudStore.new() })
		screen:Step({ Dt = 1 / 60, Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "Touch", Camera = Workspace.CurrentCamera })
		local root = gui:FindFirstChild("Screen")
		local found = if root ~= nil then root:FindFirstChild("Minimap") else nil
		local card: GuiObject? = if found ~= nil and found:IsA("GuiObject") then found else nil
		local parts: { [string]: GuiObject } = {}
		if root ~= nil then
			for _, name in TOUCH_HUD_PARTS do
				local part = root:FindFirstChild(name)
				if part ~= nil and part:IsA("GuiObject") then
					parts[name] = part
				end
			end
			for _, name in GAMEPLAY_NEW_PARTS do
				local part = root:FindFirstChild(name)
				if part ~= nil and part:IsA("GuiObject") and part.Visible then
					parts[name] = part
				end
			end
			local top = root:FindFirstChild("Top")
			if top ~= nil then
				for _, child in top:GetChildren() do
					if child:IsA("GuiObject") then
						parts["Top." .. child.Name] = child
					end
				end
			end
		end
		local ok, problem = pcall(function(): string?
			body(card, parts)
			return nil
		end)
		screen:Destroy()
		host:Destroy()
		if not ok then
			error(problem, 0)
		end
	end

	-- the problems that name a new control (with a card, the hidden standalone MAP button is no one's business)
	local function newProblems(problems: { string }): { string }
		local mine: { string } = {}
		for _, problem in problems do
			for _, name in { "EmoteButton", "BoardButton", "Melee", "Slide" } do
				if string.find(problem, name, 1, true) ~= nil then
					table.insert(mine, problem)
					break
				end
			end
		end
		return mine
	end
	t.describe("(GameplayNew) the new HUD's touch buttons", function()
		newCase("puts EMOTE then BOARD below a live map card, left-aligned, thumb-sized, on screen, on nothing", function()
			for _, size in VIEWPORTS do
				local hudScale = HudLayout.computeScale(size, true)
				local minimap = Rect.new(Vector2.new(14, 38), Vector2.new(14, 38) + Vector2.new(70, 92) * (size.Y / 390))
				local layout = layoutFor(size, 0, minimap)
				local emote, board = layout.EmoteButton :: Rect, layout.BoardButton :: Rect
				local where = sizeKey(size)
				t.expect(emote).never.toBeNil()
				t.expect(board).never.toBeNil()
				local gap = TouchConfig.Emote.Gap * hudScale
				t.expect(emote.Min).toBeCloseTo(Vector2.new(minimap.Min.X, minimap.Max.Y + gap), 1e-3)
				t.expect(board.Min).toBeCloseTo(Vector2.new(emote.Min.X, emote.Max.Y + TouchConfig.Board.Gap * hudScale), 1e-3)
				t.expect(Vector2.new(emote.Width, board.Height)).toBeCloseTo(Vector2.one * TouchConfig.Emote.Size * hudScale, 1e-3)
				t.expect(if board.Max.X <= size.X and board.Max.Y <= size.Y then "on screen" else where).toBe("on screen")
				if size.X > size.Y and size.Y <= 500 then
					t.expect(emote.Height).toBeGreaterThanOrEqual(44) -- the touch target on landscape phones
				end
				local problems = newProblems(TouchLayout.findOverlaps(layout, {}, GAP))
				t.expect(if #problems == 0 then "clean" else where .. ": " .. table.concat(problems, ", ")).toBe("clean")
			end
			-- no card (the standalone MAP column: the map open, a HUD without a card): neither
			local plain = layoutFor(Vector2.new(844, 390), 0)
			t.expect(plain.EmoteButton).toBeNil()
			t.expect(plain.BoardButton).toBeNil()
		end)

		newCase("reports EMOTE / BOARD moved onto the card, SETTINGS, INSPECT, each other, a control or off the screen", function()
			local size = Vector2.new(844, 390)
			local minimap = Rect.new(20, 40, 90, 132)
			local layout = layoutFor(size, 0, minimap)
			t.expect(newProblems(TouchLayout.findOverlaps(layout, {}, GAP))).toHaveLength(0)
			layout.EmoteButton = minimap
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("EmoteButton x Map")
			layout.EmoteButton = layout.InspectButton
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("EmoteButton x InspectButton")
			layout.EmoteButton = layout.SettingsButton
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("EmoteButton x SettingsButton")
			layout.EmoteButton = layout.BoardButton
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("EmoteButton x BoardButton")
			local stick = layout.StickIdle
			layout.BoardButton = Rect.new(stick - Vector2.new(10, 10), stick + Vector2.new(10, 10))
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("StickIdle x BoardButton")
			layout.BoardButton = Rect.new(Vector2.new(20, size.Y - 20), Vector2.new(60, size.Y + 20))
			t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("BoardButton x Screen")
		end)

		newCase("puts MELEE above RELOAD and SLIDE above SPECIAL, smaller than FIRE, tappable on SPECIAL's top edge", function()
			local size = Vector2.new(844, 390)
			local layout = layoutFor(size)
			local scale = layout.Scale
			local melee, slide = layout.Buttons.Melee, layout.Buttons.Slide
			t.expect(melee.Center).toBeCloseTo(Vector2.new(844 - 200 * scale, 390 - 372 * scale), 1e-3)
			t.expect(slide.Center).toBeCloseTo(Vector2.new(844 - 91 * scale, 390 - 372 * scale), 1e-3)
			t.expect(melee.Radius).toBeCloseTo(layout.Buttons.Reload.Radius, 1e-9)
			t.expect(slide.Radius).toBeLessThan(layout.Buttons.Fire.Radius)
			t.expect(melee.Action).toBe("Melee")
			t.expect(slide.Action).toBe("Slide")
			local special = layout.Buttons.Special
			local top = special.Center - Vector2.new(0, special.Radius + (special.HitRadius - special.Radius) / 2)
			t.expect(TouchLayout.hitTest(layout, top)).toBe("Special")
			t.expect(TouchLayout.hitTest(layout, melee.Center)).toBe("Melee")
			t.expect(TouchLayout.hitTest(layout, slide.Center)).toBe("Slide")
		end)

		-- the layout in a round: the designer HUD's map card is the MAP target; EMOTE and BOARD below it, MELEE and SLIDE in
		-- the cluster, checked against the HUD's own parts as touch lays them out on every screen
		newCase("keeps EMOTE, BOARD, MELEE and SLIDE clear of the designer HUD on every screen", function()
			withLiveTouchHud(function(card: GuiObject?, parts: { [string]: GuiObject })
				if card == nil then
					return -- no designer UI in this place
				end
				local failures: { string } = {}
				for _, size in VIEWPORTS do
					local position, cardSize = HudGeometry.solve(card, size)
					local minimap = Rect.new(position, position + cardSize)
					local layout = layoutFor(size, 0, minimap)
					local where = sizeKey(size)
					local rects: { [string]: Rect } = {
						EmoteButton = layout.EmoteButton :: Rect,
						BoardButton = layout.BoardButton :: Rect,
					}
					for name, rect in rects do
						if rect.Max.X > size.X or rect.Max.Y > size.Y then
							table.insert(failures, where .. ": " .. name .. " off the screen")
						end
						if TouchMath.rectsOverlap(rect, minimap, GAP) then
							table.insert(failures, where .. ": " .. name .. " x the map card")
						end
					end
					for partName, part in parts do
						local bounds = HudGeometry.bounds(part, size)
						if bounds == nil then
							continue
						end
						for name, rect in rects do
							if TouchMath.rectsOverlap(rect, bounds, GAP) then
								table.insert(failures, string.format("%s: %s x %s %s", where, name, partName, tostring(bounds)))
							end
						end
						for _, name in { "Melee", "Slide" } do
							local button = layout.Buttons[name]
							if TouchMath.circleOverlapsRect(button.Center, button.Radius, bounds, GAP) then
								table.insert(failures, string.format("%s: %s x %s %s", where, name, partName, tostring(bounds)))
							end
						end
					end
					for _, problem in newProblems(TouchLayout.findOverlaps(layout, {}, GAP)) do
						table.insert(failures, where .. ": " .. problem)
					end
				end
				if #failures > 0 then
					t.fail(table.concat(failures, "; "))
				end
			end)
		end)
	end)

	t.describe("thumb targets and placement", function()""")
open(p, "w").write(s)
print("patched")
