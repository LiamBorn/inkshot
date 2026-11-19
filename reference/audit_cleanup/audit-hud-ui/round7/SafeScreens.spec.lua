--!strict
-- Audit/Hud/SafeScreens (2026-11-14, audit client_ui_hud#27 + the UI kit part of client_ui_meta#8; DECISIONS_OVERNIGHT Round 7):
-- the two fullscreen (ScreenInsets None) screens this chat owns, checked against a phone's safe area; neither needed a change.
-- #27: the death screen is a
-- fullscreen ScreenGui (ScreenInsets None: its ink border reaches under a notch) that also holds SPAWN and LOBBY. The
-- finding asked for the card to be checked against a notched phone's safe area. The card sits in a 16:9 board fitted inside
-- the screen (deathscreen_final PLAN D15), so on a phone wider than 16:9 the board is full height and centred: the card's
-- buttons end 67.8 / 1080 of the screen height above the bottom edge. This spec lays the LIVE template's numbers out for
-- phone and tablet profiles (points, with their landscape safe-area insets) and pins that both buttons stay inside the
-- device's safe area, clear of the home bar and the notch. A template change that moves the card lower or wider fails it.
-- meta #8 (kit part): the splat screen (InkSplatterScreen: SplatWipe, GooWipe and InkSplatter's layer) is a cover that must
-- reach under the notch and the home bar (a DeviceSafeInsets cover would leave the notch strips uncovered). It stays None +
-- IgnoreGuiInset, and nothing in it can be pressed (no GuiButton, nothing Active), so it can never hold a tap under a notch.

local StarterGui = game:GetService("StarterGui")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Rect = { x: number, y: number, w: number, h: number }
-- landscape, in points: screen size and the safe-area insets (left, right, bottom; landscape has no top inset)
local PROFILES: { { Name: string, W: number, H: number, L: number, R: number, B: number } } = {
	{ Name = "iPhone X / XS / 11 Pro", W = 812, H = 375, L = 44, R = 44, B = 21 },
	{ Name = "iPhone 11 / XR", W = 896, H = 414, L = 48, R = 48, B = 21 },
	{ Name = "iPhone 12-14", W = 844, H = 390, L = 47, R = 47, B = 21 },
	{ Name = "iPhone 14 Pro / 15 / 16", W = 852, H = 393, L = 59, R = 59, B = 21 },
	{ Name = "iPhone 15 Pro Max", W = 932, H = 430, L = 59, R = 59, B = 21 },
	{ Name = "iPhone SE (2nd / 3rd)", W = 667, H = 375, L = 0, R = 0, B = 0 },
	{ Name = "Android 20:9", W = 800, H = 360, L = 32, R = 0, B = 0 },
	{ Name = "iPad Pro 11", W = 1194, H = 834, L = 0, R = 0, B = 20 },
}

local function live(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local gui = if ui ~= nil then ui:FindFirstChild("SplattedScreen") else nil
	return if gui ~= nil and gui:IsA("ScreenGui") then gui else nil
end

-- a child's box inside its parent's box (scale + offset, AnchorPoint; no rotation)
local function place(child: GuiObject, parent: Rect): Rect
	local w = parent.w * child.Size.X.Scale + child.Size.X.Offset
	local h = parent.h * child.Size.Y.Scale + child.Size.Y.Offset
	local x = parent.x + parent.w * child.Position.X.Scale + child.Position.X.Offset - w * child.AnchorPoint.X
	local y = parent.y + parent.h * child.Position.Y.Scale + child.Position.Y.Offset - h * child.AnchorPoint.Y
	return { x = x, y = y, w = w, h = h }
end

-- the box after its UIAspectRatioConstraint (if any): fitted in the unconstrained box, kept at the AnchorPoint
local function constrain(object: GuiObject, box: Rect): Rect
	local c = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if c == nil then
		return box
	end
	local ratio = c.AspectRatio
	local w, h = box.w, box.h
	if c.AspectType == Enum.AspectType.FitWithinMaxSize then
		if w / h > ratio then
			w = h * ratio
		else
			h = w / ratio
		end
	elseif c.DominantAxis == Enum.DominantAxis.Width then
		h = w / ratio
	else
		w = h * ratio
	end
	local ax, ay = object.AnchorPoint.X, object.AnchorPoint.Y
	return { x = box.x + (box.w - w) * ax, y = box.y + (box.h - h) * ay, w = w, h = h }
end

-- the path Screen -> Board -> SplatCard -> button, each constrained like the engine lays it out
local function buttonBox(gui: ScreenGui, name: string, screen: Rect): Rect?
	local root = gui:FindFirstChild("Screen") :: GuiObject?
	local board = if root ~= nil then root:FindFirstChild("Board") :: GuiObject? else nil
	local card = if board ~= nil then board:FindFirstChild("SplatCard") :: GuiObject? else nil
	local button = if card ~= nil then card:FindFirstChild(name) :: GuiObject? else nil
	if root == nil or board == nil or card == nil or button == nil then
		return nil
	end
	local r = constrain(root, place(root, screen))
	local b = constrain(board, place(board, r))
	local c = constrain(card, place(card, b))
	return constrain(button, place(button, c))
end

return function(t: TestKit.Context)
	t.describe("the death screen's SPAWN / LOBBY inside a phone's safe area (audit client_ui_hud#27)", function()
		t.it("the template is the fullscreen design the finding names (None, IgnoreGuiInset) with both buttons", function()
			local gui = live()
			t.expect(gui ~= nil).toBe(true)
			if gui == nil then
				return
			end
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			for _, name in { "SpawnButton", "LobbyButton" } do
				t.expect(buttonBox(gui, name, { x = 0, y = 0, w = 1920, h = 1080 }) ~= nil).toBe(true)
			end
		end)

		t.it("on a 1920 x 1080 screen the buttons are the Figma boxes (275 x 100, bottom edge 67.8 px above the screen's)", function()
			local gui = live()
			if gui == nil then
				return
			end
			local spawn = buttonBox(gui, "SpawnButton", { x = 0, y = 0, w = 1920, h = 1080 }) :: Rect
			local lobby = buttonBox(gui, "LobbyButton", { x = 0, y = 0, w = 1920, h = 1080 }) :: Rect
			t.expect(spawn.w).toBeCloseTo(275, 0.5)
			t.expect(spawn.h).toBeCloseTo(100, 0.5)
			t.expect(1080 - (spawn.y + spawn.h)).toBeCloseTo(67.8, 0.5)
			t.expect(1080 - (lobby.y + lobby.h)).toBeCloseTo(67.8, 0.5)
		end)

		t.it("on every phone / tablet profile both buttons lie inside the safe area (home bar, notch) with room to spare", function()
			local gui = live()
			if gui == nil then
				return
			end
			for _, p in PROFILES do
				local screen = { x = 0, y = 0, w = p.W, h = p.H }
				for _, name in { "SpawnButton", "LobbyButton" } do
					local b = buttonBox(gui, name, screen) :: Rect
					t.expect(b.x).toBeGreaterThanOrEqual(p.L)
					t.expect(b.x + b.w).toBeLessThanOrEqual(p.W - p.R)
					-- above the home bar's band, by at least 2 pt
					t.expect(p.H - p.B - (b.y + b.h)).toBeGreaterThanOrEqual(2)
					t.expect(b.y).toBeGreaterThanOrEqual(0)
				end
			end
		end)
	end)

	t.describe("the splat screen stays a fullscreen cover with nothing to press (audit client_ui_meta#8, kit part)", function()
		t.it("InkSplatterScreen: ScreenInsets None, IgnoreGuiInset, no GuiButton and nothing Active in it", function()
			local ui = StarterGui:FindFirstChild("UI")
			local gui = if ui ~= nil then ui:FindFirstChild("InkSplatterScreen") else nil
			t.expect(gui ~= nil and gui:IsA("ScreenGui")).toBe(true)
			if gui == nil or not gui:IsA("ScreenGui") then
				return
			end
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.None)
			t.expect(gui.IgnoreGuiInset).toBe(true)
			local pressable = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiButton") or (d:IsA("GuiObject") and d.Active) then
					table.insert(pressable, d:GetFullName())
				end
			end
			t.expect(table.concat(pressable, ", ")).toBe("")
			-- the wipe parts the kit plays on cover the whole screen
			local screen = gui:FindFirstChild("Screen") :: GuiObject?
			t.expect(screen ~= nil).toBe(true)
			if screen ~= nil then
				t.expect(screen.Size).toBe(UDim2.fromScale(1, 1))
				for _, name in { "SplatWipe", "GooWipe" } do
					local part = screen:FindFirstChild(name) :: GuiObject?
					t.expect(part ~= nil and part.Size == UDim2.fromScale(1, 1)).toBe(true)
				end
			end
		end)
	end)
end
