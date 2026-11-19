--!strict
--[[
	SuperJump/Map/MapHint (Chat 41) — the tactical map's key hint while the designer StageMapScreen frames the
	map: it leaves the bottom line (where it ran over the match HUD's health bar on PC, and where the touch
	loadout and buttons are) for the free band between the designer's StageTitle and PlayerList, just above the
	panel. Checked on detached copies of the designer screens at PC, phone, tablet and portrait sizes for
	several map shapes, PC and touch (where the stage title moves right of the touch MAP / SETTINGS column): above
	the panel, clear of the title, the player list, the HUD loadout (PC bottom-left, touch bottom centre) and the
	touch column, room for the longest hint (PC keys) at the smallest text.
	(2026-10-19, WeaponSlots; reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) a card row (GunSlots.SlotStyle =
	"Cards") is the HUD loadout as GameplayHUDNew.Cards lays it out: the cards and the weapon name on PC; on touch the three
	cards, centred on GameplayHUDNew.TouchSlots (the box moves left by their offset from its centre); a plate row is
	checked as before. (2026-10-20) The cards and the name at the binder's sizes (115 / 144, x1.15 of the template's).
	(2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) checked on every match HUD
	template: the live one, plus the Final draft before its swap (Drafts.GameplayHUDScreen_Final) or the parked Trythis
	one after it (Drafts.GameplayHUDScreen_TrythisCards); the Final template keeps the card row and the mode label.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MapCursor = require(Controllers.MapController.MapCursor) :: any
local MapView = require(Controllers.MapController.MapView)
local HudGeometry = require(Controllers.MobileController.HudGeometry)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local TouchMath = require(Controllers.MobileController.TouchMath)
local HudLayout = require(Controllers.UIController.Layout)
local GameplayScreen = require(Controllers.UIController.MatchHud.Screens.GameplayScreen)
local GameplayNew = require(Controllers.UIController.MatchHud.Screens.GameplayNew) -- (2026-10-14) TouchSlots
local HudNew = require(Controllers.UIController.MatchHud.Screens.GameplayHUDNew) :: any -- (2026-10-19) the card row's TouchSlots
local StageMapScreen = require(Controllers.UIController.MatchHud.Screens.StageMapScreen)
local HudStore = require(Controllers.UIController.MatchHud.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

-- (2026-10-20, WeaponSlots) a card row's cards where GameplayHUDNew.Cards draws them at rest (Slot1 held; its sizes and
-- layout keep the row's right edge and bottom), on a copy whose template still has the Figma's Edit-view sizes;
-- withName also puts the weapon name 8 px left of Slot1 on the cards' bottom line (the binder's rule)
local function layoutCards(gunSlots: Instance, withName: boolean)
	local module = Controllers.UIController.MatchHud.Screens.GameplayHUDNew:FindFirstChild("Cards")
	local ok, Cards = false, nil :: any
	if module ~= nil and module:IsA("ModuleScript") then
		ok, Cards = pcall(require, module)
	end
	if not ok or type(Cards) ~= "table" or type(Cards.layout) ~= "function" then
		return
	end
	local w, h = Cards.W, Cards.H
	local boxes = Cards.layout({ Cards.HeldSize, Cards.Idle, Cards.Idle })
	for index, box in boxes do
		local slot = gunSlots:FindFirstChild("Slot" .. index)
		if slot ~= nil and slot:IsA("GuiObject") then
			slot.Size = UDim2.fromScale(box.W / w, box.W / h)
			slot.Position = UDim2.fromScale((box.X + box.W / 2) / w, (Cards.Bottom - box.W / 2) / h)
		end
	end
	local name = gunSlots:FindFirstChild("WeaponName")
	local state = if name ~= nil then name:FindFirstChild("Legendary") else nil
	local text = if state ~= nil then state:FindFirstChild("Text") else nil
	if withName and name ~= nil and name:IsA("GuiObject") and text ~= nil and text:IsA("GuiObject") then
		local rightK = text.Position.X.Scale + text.Size.X.Scale / 2
		local nw, nh = name.Size.X.Scale * w, name.Size.Y.Scale * h
		local right = boxes[1].X - Cards.NameGap
		name.Position = UDim2.fromScale((right - rightK * nw + nw / 2) / w, (Cards.Bottom - nh / 2) / h)
	end
end

local SIZES: { Vector2 } = {
	Vector2.new(1920, 1080),
	Vector2.new(1435, 770),
	Vector2.new(1131, 770),
	Vector2.new(1280, 720),
	Vector2.new(2560, 1080),
	Vector2.new(1024, 768),
	Vector2.new(844, 390),
	Vector2.new(640, 360),
	Vector2.new(375, 667),
	Vector2.new(390, 844),
}
local ASPECTS = { 0.66, 1, 1.5, 2.2 } -- map rasters from tall to wide
-- the longest hint (keyboard keys); touch and gamepad lines are shorter
local LONGEST = "[1] [2] [3] Super Jump to a teammate   [4] Base   ·   point + click a pin   ·   release [M]"
local MIN_TEXT = 9

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- (2026-10-06) The designer chrome this hint keeps clear of is the Group 311 StageMapScreen (StageTitle, PlayerList):
-- the live template while it is that design, else its backup in Drafts (the live Teleporting design runs the map in
-- diorama mode, without the panel or this hint).
local function group311(): ScreenGui?
	local live = template("StageMapScreen")
	if live ~= nil and live:FindFirstChild("StageTitle", true) ~= nil then
		return live
	end
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local found = if drafts ~= nil then drafts:FindFirstChild("StageMapScreen_Group311") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- (2026-10-21, FinalGameplayHUD) the match HUD templates the loadout check runs on: the live one, plus the Final draft
-- before its swap (Drafts.GameplayHUDScreen_Final) or the parked Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards)
local function hudTemplates(): { ScreenGui }
	local list: { ScreenGui } = {}
	local live = template("GameplayHUDScreen")
	if live ~= nil then
		table.insert(list, live)
	end
	local liveDesign = if live ~= nil then live:GetAttribute("Design") else nil
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	for _, pair in { { "GameplayHUDScreen_Final", "Final" }, { "GameplayHUDScreen_TrythisCards", "Trythis" } } do
		local draft = if drafts ~= nil then drafts:FindFirstChild(pair[1]) else nil
		if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Design") == pair[2] and liveDesign ~= pair[2] then
			table.insert(list, draft)
		end
	end
	return list
end

local function font(): Enum.Font
	local ok, value = pcall(function(): Enum.Font
		return (Enum.Font :: any).BuilderSansBold
	end)
	return if ok and value ~= nil then value else Enum.Font.GothamBold
end

-- The largest text size (<= max) at which `text` wraps into `box` (0 when not even MIN_TEXT fits).
local function fittingSize(text: string, box: Vector2, max: number): number
	for size = math.floor(max), MIN_TEXT, -1 do
		local bounds = TextService:GetTextSize(text, size, font(), Vector2.new(box.X, math.huge))
		if bounds.X <= box.X + 0.5 and bounds.Y <= box.Y + 0.5 then
			return size
		end
	end
	return 0
end

return function(t: TestKit.Context)
	t.describe("the map's key hint above the panel (Chat 41)", function()
		t.it("keeps the classic panel fit", function()
			local size = MapView.panelSize(Vector2.new(1920, 1080), 0.5)
			t.expect(size).toBeCloseTo(Vector2.new(1080 * 0.72 * 0.5, 1080 * 0.72), 1e-3)
			local wide = MapView.panelSize(Vector2.new(1000, 1000), 3)
			t.expect(wide).toBeCloseTo(Vector2.new(900, 300), 1e-3)
			t.expect(MapView.panelTop(Vector2.new(1920, 1080), 0.5)).toBeCloseTo(1080 * 0.53 - 1080 * 0.36, 1e-3)
		end)

		t.it("goes beside the chrome when there is room, below it when not, never over the panel", function()
			local viewport = Vector2.new(1435, 770)
			local chrome = { Title = Rect.new(28, 24, 508, 171), List = Rect.new(1154, 18, 1413, 232) }
			local box = MapView.hintRect(viewport, 260, chrome, 0.713)
			t.expect(box.Min.X >= 508).toBe(true)
			t.expect(box.Max.X <= 1154).toBe(true)
			t.expect(box.Max.Y <= 260).toBe(true)
			t.expect(box.Min.Y >= 770 * 0.015 - 1e-9).toBe(true)
			t.expect(box.Height > 20).toBe(true)
			-- a narrow band beside the title: below the title and the list instead, from the title's left edge
			local narrow = { Title = Rect.new(117, 20, 262, 60), List = Rect.new(298, 15, 369, 74) }
			local below = MapView.hintRect(Vector2.new(375, 667), 113, narrow, 0.6176)
			t.expect(below.Min.Y >= 74).toBe(true)
			t.expect(below.Max.Y <= 113).toBe(true)
			t.expect(below.Min.X >= 117).toBe(true)
			t.expect(below.Width > 200).toBe(true)
			-- no room anywhere: the band beside, collapsed to a point instead of turning inside out
			local squeezed = MapView.hintRect(viewport, 60, { Title = Rect.new(0, 0, 700, 50), List = Rect.new(705, 0, 900, 50) }, 1)
			t.expect(squeezed.Width).toBe(0)
			t.expect(squeezed.Height >= 0).toBe(true)
		end)

		t.it("puts the touch stage title right of exactly the column TouchLayout draws", function()
			for _, viewport in SIZES do
				local touch = TouchLayout.compute(viewport, { HudScale = HudLayout.computeScale(viewport, true) })
				local right = math.max(touch.MapButton.Max.X, touch.SettingsButton.Max.X)
				t.expect(StageMapScreen.touchColumnRight(viewport)).toBeCloseTo(right, 1e-3)
				-- already clear: no shift; otherwise just past the column
				t.expect(StageMapScreen.touchTitleShift(viewport, right + 500)).toBe(0)
				t.expect(StageMapScreen.touchTitleShift(viewport, 0) > right).toBe(true)
			end
		end)

		t.it("clears the designer chrome, the HUD loadout and the touch column at every size and map shape", function()
			local stage = group311()
			-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft
			-- before its swap or the parked Trythis one after it)
			local huds = hudTemplates()
			if stage == nil or #huds == 0 then
				return -- no designer UI in this place
			end
			local failures: { string } = {}
			for _, hud in huds do
				local host = Instance.new("Folder")
				local stageGui = ScreenCloner.CloneScreen(stage, host)
				local hudGui = ScreenCloner.CloneScreen(hud, host)
				local screen = GameplayScreen.new({ Gui = hudGui, Store = HudStore.new() })
				local title = stageGui:FindFirstChild("StageTitle", true) :: GuiObject
				local list = stageGui:FindFirstChild("PlayerList", true) :: GuiObject
				-- (2026-10-14, GameplayNew) the new HUD's loadout is GunSlots, which GameplayNew moves to TouchSlots on touch
				local gunSlots = hudGui:FindFirstChild("Loadout", true) == nil
				local loadout = (hudGui:FindFirstChild("Loadout", true) or hudGui:FindFirstChild("GunSlots", true)) :: GuiObject
				-- (2026-10-19, WeaponSlots) a card row: on touch GameplayHUDNew.Cards centres its three cards on
				-- GameplayHUDNew.TouchSlots and hides the weapon name (which HudGeometry.bounds would count, hidden)
				local cardRow = gunSlots and loadout:GetAttribute("SlotStyle") == "Cards"
				if cardRow then
					layoutCards(loadout, true) -- (2026-10-20) the binder's card sizes and name spot, not the template's
				end
				-- the cards' centre across the box (scale): the touch spot puts it on TouchSlots
				local cardsCentre = 0.5
				if cardRow then
					local left, right = math.huge, -math.huge
					for index = 1, 3 do
						local card = loadout:FindFirstChild("Slot" .. index)
						if card ~= nil and card:IsA("GuiObject") then
							left = math.min(left, card.Position.X.Scale - card.Size.X.Scale / 2)
							right = math.max(right, card.Position.X.Scale + card.Size.X.Scale / 2)
						end
					end
					if left < right then
						cardsCentre = (left + right) / 2
					end
				end
				local function cardsBounds(viewport: Vector2): Rect
					local all: Rect? = nil
					for index = 1, 3 do
						local card = loadout:FindFirstChild("Slot" .. index)
						if card ~= nil and card:IsA("GuiObject") then
							local rect = HudGeometry.bounds(card, viewport) :: Rect
							all = if all == nil
								then rect
								else Rect.new(
									math.min(all.Min.X, rect.Min.X),
									math.min(all.Min.Y, rect.Min.Y),
									math.max(all.Max.X, rect.Max.X),
									math.max(all.Max.Y, rect.Max.Y)
								)
						end
					end
					return all or (HudGeometry.bounds(loadout, viewport) :: Rect)
				end
				local label = hudGui:FindFirstChild("ModeLabel", true) :: GuiObject
				for _, viewport in SIZES do
					local authoredTitle = HudGeometry.bounds(title, viewport) :: Rect
					local listRect = HudGeometry.bounds(list, viewport) :: Rect
					local scale = MapCursor.pixelScale(viewport.Y)
					-- the HUD loadout where PC / gamepad (authored) and touch (bottom centre) put it
					local pcLoadout = HudGeometry.bounds(loadout, viewport) :: Rect
					local anchor, position = loadout.AnchorPoint, loadout.Position
					if cardRow then
						local spot = HudNew.TouchSlots
						loadout.Position = spot
						local _, boxSize = HudGeometry.solve(loadout, viewport)
						local shift = (cardsCentre - 0.5) * boxSize.X
						loadout.Position = UDim2.new(spot.X.Scale, spot.X.Offset - math.floor(shift + 0.5), spot.Y.Scale, spot.Y.Offset)
					elseif gunSlots then
						loadout.Position = GameplayNew.TouchSlots
					else
						loadout.AnchorPoint = Vector2.new(0.5, 1)
						loadout.Position = UDim2.fromScale(0.5, 0.99)
					end
					local touchLoadout = if cardRow then cardsBounds(viewport) else HudGeometry.bounds(loadout, viewport) :: Rect
					loadout.AnchorPoint, loadout.Position = anchor, position
					-- the touch MAP / SETTINGS column under the mode label
					local touch = TouchLayout.compute(viewport, {
						HudScale = HudLayout.computeScale(viewport, true),
						ModeLabelRect = HudGeometry.bounds(label, viewport),
					})
					-- on touch the stage title starts right of the MAP / SETTINGS column (StageMapScreen)
					-- on touch the stage title starts right of the MAP / SETTINGS column and shrinks where it would reach
					-- the panel (StageMapScreen); its unscaled box is the designer subtree's
					local extent = StageMapScreen.titleExtent(title, viewport)
					if (extent - Vector2.new(authoredTitle.Width, authoredTitle.Height)).Magnitude > 1 then
						table.insert(failures, string.format("%dx%d: titleExtent %s vs the laid-out %s", viewport.X, viewport.Y, tostring(extent), tostring(authoredTitle)))
					end
					local shift = StageMapScreen.touchTitleShift(viewport, authoredTitle.Min.X)
					local hudScale = HudLayout.computeScale(viewport, true)
					for _, aspect in ASPECTS do
						local panelSize = MapView.panelSize(viewport, aspect)
						local panelTop = MapView.panelTop(viewport, aspect)
						local panel = Rect.new(viewport.X / 2 - panelSize.X / 2, panelTop, viewport.X / 2 + panelSize.X / 2, panelTop + panelSize.Y)
						local touchLeft = authoredTitle.Min.X + shift
						local titleScale = StageMapScreen.touchTitleScale(touchLeft, authoredTitle.Min.Y, extent, panel, 10 * hudScale)
						local touchTitle = Rect.new(touchLeft, authoredTitle.Min.Y, touchLeft + extent.X * titleScale, authoredTitle.Min.Y + extent.Y * titleScale)
						for _, case in { { Device = "PC", Title = authoredTitle, Loadout = pcLoadout }, { Device = "Touch", Title = touchTitle, Loadout = touchLoadout } } do
							local titleRect: Rect = case.Title
							local where = string.format("%s %dx%d %s aspect %.2f", hud.Name, viewport.X, viewport.Y, case.Device, aspect)
							if case.Device == "Touch" then
								local clear: { [string]: Rect } = { Map = touch.MapButton, Settings = touch.SettingsButton, List = listRect }
								if titleScale > 0.5 + 1e-6 then
									clear.Panel = panel -- at the smallest scale a wide map may still reach it
								end
								for name, rect in clear do
									if TouchMath.rectsOverlap(titleRect, rect) then
										table.insert(failures, string.format("%s: the stage title (x %.2f) over %s", where, titleScale, name))
									end
								end
							end
							local box = MapView.hintRect(viewport, panelTop, { Title = titleRect, List = listRect }, scale)
							local function check(ok: boolean, what: string)
								if not ok then
									table.insert(failures, where .. ": " .. what .. " " .. tostring(box))
								end
							end
							check(box.Max.Y <= panelTop + 1e-3, "over the panel")
							check(box.Min.Y >= 0 and box.Max.X <= viewport.X and box.Min.X >= 0, "off screen")
							local others: { [string]: Rect } = { Title = titleRect, List = listRect, Loadout = case.Loadout :: Rect }
							if case.Device == "Touch" then
								others.Map = touch.MapButton
								others.Settings = touch.SettingsButton
							end
							for name, rect in others do
								check(not TouchMath.rectsOverlap(box, rect), "overlaps " .. name)
							end
							check(fittingSize(LONGEST, Vector2.new(box.Width, box.Height), 18 * scale) >= MIN_TEXT, "the hint does not fit")
						end
					end
				end
				screen:Destroy()
				host:Destroy()
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)
	end)
end
