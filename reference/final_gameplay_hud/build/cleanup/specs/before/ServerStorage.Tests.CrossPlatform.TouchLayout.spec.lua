--!strict
-- Touch layout placement: the controls never cover the touch HUD (Chat 14 compact layout) on phones,
-- tablets and portrait screens, thumbs get large targets, the MAP target is the HUD minimap corner.
-- (Chat 41) The standalone MAP column starts below the wave H designer HUD's mode label (its runtime goal
-- line included), measured on a detached copy of the designer GameplayHUDScreen at every screen size.
-- (2026-10-10, gun inspect) The INSPECT button after SETTINGS (below it on landscape screens, beside it on portrait
-- ones, below it beside the live map card), clear of the zones, the controls and the designer HUD on touch.
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) MELEE and SLIDE in the right cluster (where Chat 14's
-- gone 3-line feed band was: the KillFeed zone is the designer HUD's top-right feed now, the special orb column is
-- dropped), EMOTE and BOARD below the live map card (none without it), clear of the controls and the designer HUD.
-- (2026-10-19, WeaponSlots; reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) a card row (GunSlots.SlotStyle =
-- "Cards") counts as its three cards, as touch draws them: on each screen its box is moved left of TouchSlots so the cards
-- themselves are centred (GameplayHUDNew.Cards); a plate row (no SlotStyle) counts as its GunSlots box, as before.
-- (2026-10-19, the user's fixes) the Trythis roster rows count at their RosterScale size (x1.4 with an empty round).
-- (2026-10-20) the card row at the binder's sizes (115 / 144, x1.15 of the template's Edit view).
-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) the touch-HUD checks run on every
-- match HUD template: the live one, plus the Final draft before its swap (Drafts.GameplayHUDScreen_Final) or the parked
-- Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards). On a Final template GameplayHUDNew (+ its Final binder)
-- is stepped on Touch over a round's data, and its own parts (clock, Points splats, top 10, tag counter, announcement
-- plate, coin feed, currency pill) count as touch draws them (D29); the kill feed rides to its TouchPosition (top right)
-- as before.
-- (2026-10-27, XP Feed + NewCrossHair; reference/final_gameplay_hud/build/polish/CHANGES.md) the crosshair counts at the
-- size the game draws it (drawnRig: HudGeometry leaves CrosshairRig's RigScale out), and the parked FinalV1 (the
-- polish's rollback) is checked beside the live FinalV2.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-10-21) the Final round store's attributes
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudLayout = require(Controllers.UIController.Layout)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local TouchMath = require(Controllers.MobileController.TouchMath)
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
-- top-right, beside the scores, and leaves the column alone. (2026-10-10, gun inspect) INSPECT beside the gear on
-- portrait screens is part of the column.
local function sharesColumn(label: Rect, plain: TouchLayout.Layout, size: Vector2, hudScale: number): boolean
	local gap = TouchConfig.Map.LabelGap * hudScale
	local settingsGap = TouchConfig.Settings.Gap * hudScale
	local settingsSize = TouchConfig.Settings.Size * hudScale
	local inspectGap = TouchConfig.Inspect.Gap * hudScale
	local inspectSize = TouchConfig.Inspect.Size * hudScale
	local map = plain.MapButton
	local columnMaxX = if size.Y > size.X
		then map.Max.X + settingsGap + settingsSize + inspectGap + inspectSize
		else math.max(map.Max.X, map.Min.X + settingsSize, map.Min.X + inspectSize)
	return label.Min.X < columnMaxX + gap and label.Max.X > map.Min.X - gap and label.Min.Y < map.Max.Y + gap
end

-- (2026-10-10, gun inspect) The designer HUD's parts that may show on touch (the map card aside), by path under Screen;
-- Top's children are added one by one. Controls / Actions / KeyBar / WeaponPanel hide on touch; EnemyHealthbar and
-- IncomingShot are looks only (copied elsewhere); EnemyInkBorder and InkFx are full-screen layers.
local TOUCH_HUD_PARTS = {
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
local GAMEPLAY_NEW_PARTS = { "Player", "GunSlots", "WeaponName", "KeyBar", "Controls", "Abilities" } -- (2026-10-16) + GameplayHUDNew's ability row

-- (2026-10-21, FinalGameplayHUD; build/CONTRACT.md) the Final template's own parts, counted where they show after the
-- Touch step: the clock + mode, the Points splats, the top 10, the tag counter, the announcement plate / ability banner,
-- the coin feed and the currency pill (the M MAP plate is part of the map card: Minimap.Pill)
local FINAL_PARTS = { "Timer", "PointsL", "PointsR", "Top10", "TagCounter", "Announce", "CoinFeed", "Currency" }

-- (2026-10-21) the match HUD templates the touch-HUD checks run on: the live one, plus the Final draft before its swap
-- (Drafts.GameplayHUDScreen_Final) or the parked Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards), so the
-- next HUD and the rollback are both checked
local function hudTemplates(): { ScreenGui }
	local list: { ScreenGui } = {}
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") then
		table.insert(list, live)
	end
	local liveDesign = if live ~= nil then live:GetAttribute("Design") else nil
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	for _, pair in { { "GameplayHUDScreen_Final", "Final" }, { "GameplayHUDScreen_TrythisCards", "Trythis" } } do
		local draft = if drafts ~= nil then drafts:FindFirstChild(pair[1]) else nil
		if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Design") == pair[2] and liveDesign ~= pair[2] then
			table.insert(list, draft)
		end
	end
	-- (2026-10-27, polish) the parked FinalV1 (the 10-21 Final HUD: the orange coin line and the per-class rig), the
	-- rollback of the live FinalV2 (XP Feed + NewCrossHair)
	local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV1") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Design") == "Final" and live ~= nil and live:GetAttribute("Version") ~= "FinalV1" then
		table.insert(list, parked)
	end
	return list
end

-- (2026-10-21) a round's data for a Final template's binder: 10 v 10 TDM, the viewer (id 1, team 1) deployed with a
-- streak, the clock at 1:30, scores 12 : 9 (an empty store hides the Points splats and the top 10)
local function roundStore(): any
	local ATTR = Keys.CombatantAttributes
	local store = HudStore.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 20 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 13)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:ApplyAttribute(1, (ATTR :: any).Streak or "Streak", 3)
	store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkShotgun")
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 90, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 12 }, { Id = 2, Score = 9 } }, Combatants = {} })
	return store
end

-- (2026-10-21) a Final template's GameplayHUDNew (+ its Final binder) stepped 3 s on Touch beside GameplayScreen, as
-- MatchHud steps them, so the Final parts stand where touch draws them; nil where the binder doesn't take the copy
local function stepFinal(gui: ScreenGui, store: any, screen: any): any
	local HudNew = require(Controllers.UIController.MatchHud.Screens.GameplayHUDNew) :: any
	local hud = HudNew.new({ Gui = gui, Store = store })
	if hud == nil then
		return nil
	end
	local start = Workspace:GetServerTimeNow()
	for i = 1, 180 do
		local frame = { Dt = 1 / 60, Now = 1 + i / 60, ServerNow = start + i / 60, Device = "Touch", Camera = Workspace.CurrentCamera }
		screen:Step(frame)
		hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })
	end
	return hud
end

-- (2026-10-21) the Final parts shown after the Touch step, as drawn: their hidden pieces (the top 10's card template,
-- unused coin rows, idle ink drops, a lane that isn't up) are dropped from the copy, which is thrown away, since
-- HudGeometry.bounds counts hidden children too; and a holder that draws nothing itself (the announcement layer, a lane,
-- a row) counts as the pieces it draws, so only what shows is measured
local function draws(g: GuiObject): boolean
	if g.BackgroundTransparency < 0.999 then
		return true
	end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and (g :: any).Image ~= "" and (g :: any).ImageTransparency < 0.999 then
		return true
	end
	if (g:IsA("TextLabel") or g:IsA("TextButton")) and (g :: any).Text ~= "" and (g :: any).TextTransparency < 0.999 then
		return true
	end
	local stroke = g:FindFirstChildOfClass("UIStroke")
	return stroke ~= nil and stroke.Enabled and stroke.Transparency < 0.999
end
local function addDrawn(node: GuiObject, name: string, parts: { [string]: GuiObject })
	if node:IsA("CanvasGroup") and node.GroupTransparency >= 0.999 then
		return
	end
	if draws(node) then
		parts[name] = node
		return
	end
	for _, child in node:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			addDrawn(child, name .. "." .. child.Name, parts)
		end
	end
end
local function addFinalParts(root: Instance, parts: { [string]: GuiObject })
	for _, name in FINAL_PARTS do
		local part = root:FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") and part.Visible then
			for _, d in part:GetDescendants() do
				if d:IsA("GuiObject") and not d.Visible and d.Parent ~= nil then
					d:Destroy()
				end
			end
			addDrawn(part, name, parts)
		end
	end
end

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

-- (2026-10-27, polish) The crosshair as the game draws it. CrosshairRig lays its parts out in a 200 px root that its
-- RigScale (the Crosshair box's px / 200) shrinks to the box; HudGeometry leaves UIScales out, so the copy's root is
-- sized to the box's width instead (the rig's parts are in Scale of the root; the per-class rig's few Offset parts can
-- only measure larger). NewCrossHair's spread lines sit past the 200 px root (+-245 rig px at the shotgun's rest):
-- measured unscaled they reached INSPECT and the touch buttons on phones, while drawn they stay within +-85 px of the
-- centre of an iPhone SE.
local function drawnRig(gui: Instance)
	local screen = gui:FindFirstChild("Screen")
	local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
	local root = if crosshair ~= nil then crosshair:FindFirstChild("CrosshairRig") else nil
	if root == nil or not root:IsA("GuiObject") then
		return
	end
	root.Size = UDim2.fromScale(1, 1)
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.AspectType = Enum.AspectType.ScaleWithParentSize
	square.DominantAxis = Enum.DominantAxis.Width
	square.Parent = root
end

--[[
	(2026-10-10, gun inspect) Calls `body` with the designer HUD as touch lays it out: a detached, script-free copy of
	GameplayHUDScreen stepped by GameplayScreen on the Touch device (the map card at its TouchPosition, the loadout row
	at the bottom centre). `card` is nil where the place has no designer UI. The copy is destroyed afterwards.
	(2026-10-21, FinalGameplayHUD) `template` is the copy's source (default: the live GameplayHUDScreen); a Final template
	is also stepped by GameplayHUDNew on a round's data (stepFinal), and its own parts count as drawn (addFinalParts).
]]
local function withTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }) -> (), template: ScreenGui?)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = template or (if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil)
	if source == nil or not source:IsA("ScreenGui") then
		body(nil, {})
		return
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	local isFinal = gui:GetAttribute("Design") == "Final"
	local store = if isFinal then roundStore() else HudStore.new()
	local screen = GameplayScreen.new({ Gui = gui, Store = store })
	screen:Step({
		Dt = 1 / 60,
		Now = 1,
		ServerNow = Workspace:GetServerTimeNow(),
		Device = "Touch",
		Camera = Workspace.CurrentCamera,
	})
	local final: any = if isFinal then stepFinal(gui, store, screen) else nil
	drawnRig(gui) -- (2026-10-27, polish) the rig at its drawn size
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
		local top = root:FindFirstChild("Top")
		if top ~= nil then
			for _, child in top:GetChildren() do
				if child:IsA("GuiObject") then
					parts["Top." .. child.Name] = child
				end
			end
		end
		if final ~= nil then
			addFinalParts(root, parts)
		end
	end
	local ok, problem = pcall(function(): string?
		body(card, parts)
		return nil
	end)
	if final ~= nil then
		pcall(final.Destroy, final)
	end
	screen:Destroy()
	host:Destroy()
	if not ok then
		error(problem, 0)
	end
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
				-- (2026-10-10, gun inspect) INSPECT follows the gear: below it on landscape screens, beside it on portrait ones
				local inspectGap = TouchConfig.Inspect.Gap * hudScale
				local inspect = layout.InspectButton
				local inspectAt = if size.Y > size.X
					then Vector2.new(settings.Max.X + inspectGap, settings.Min.Y)
					else Vector2.new(settings.Min.X, settings.Max.Y + inspectGap)
				if (inspect.Min - inspectAt).Magnitude > 1e-3 or inspect.Max.Y > size.Y or inspect.Max.X > size.X then
					table.insert(failures, string.format("%dx%d: INSPECT at %s", size.X, size.Y, tostring(inspect.Min)))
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
					-- (2026-10-11, HUD redesign) >= : the redesign's 30 px Mode text box no longer overhangs its frame
					t.expect(bounds.Max.Y >= pos.Y + rectSize.Y - 1e-3).toBe(true)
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
			-- (2026-10-10, gun inspect) and INSPECT with them
			t.expect(pushed.InspectButton.Min.Y).toBeCloseTo(pushed.SettingsButton.Max.Y + TouchConfig.Inspect.Gap * hudScale, 1e-3)
			t.expect(TouchLayout.findOverlaps(pushed, {}, GAP)).toHaveLength(0)
			-- moved back onto the label: reported
			pushed.MapButton = Rect.new(pushed.MapButton.Min - Vector2.new(0, 40), pushed.MapButton.Max - Vector2.new(0, 40))
			pushed.SettingsButton = Rect.new(Vector2.new(20, 100), Vector2.new(60, 140))
			pushed.InspectButton = Rect.new(Vector2.new(70, 60), Vector2.new(110, 100))
			local problems = TouchLayout.findOverlaps(pushed, {}, GAP)
			t.expect(problems).toContain("MapButton x ModeLabel")
			t.expect(problems).toContain("SettingsButton x ModeLabel")
			t.expect(problems).toContain("InspectButton x ModeLabel")
			-- (2026-10-10, gun inspect) a portrait screen: a label over INSPECT (beside the gear) moves the column too
			local tallSize = Vector2.new(768, 1024)
			local plainTall, tallScale = layoutFor(tallSize, 0)
			local inspectZone = plainTall.InspectButton
			local overInspect = Rect.new(Vector2.new(inspectZone.Min.X + 4, 4), Vector2.new(inspectZone.Max.X - 4, inspectZone.Min.Y + 10))
			t.expect(overInspect.Min.X > plainTall.SettingsButton.Max.X).toBe(true) -- right of the gear: only INSPECT is under it
			local moved = layoutFor(tallSize, 0, nil, overInspect)
			t.expect(moved.MapButton.Min.Y).toBeCloseTo(overInspect.Max.Y + TouchConfig.Map.LabelGap * tallScale, 1e-3)
			t.expect(TouchLayout.findOverlaps(moved, {}, GAP)).toHaveLength(0)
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

		-- (2026-10-10, gun inspect; reference/gun_inspect/PLAN.md §5.2) INSPECT right after SETTINGS, SETTINGS' size and
		-- gap: below it on landscape screens, beside it on portrait ones (below it would reach a small portrait phone's
		-- centre banners), with and without the Roblox top bar's inset; SETTINGS keeps its place to the pixel
		t.it("(2026-10-10, gun inspect) puts INSPECT after SETTINGS: below it on landscape, beside it on portrait", function()
			for _, size in VIEWPORTS do
				local hudScale = HudLayout.computeScale(size, true)
				for _, topInset in { 0, (58 + 8) / hudScale } do
					local layout = layoutFor(size, topInset)
					local map, settings, inspect = layout.MapButton, layout.SettingsButton, layout.InspectButton
					local settingsGap = TouchConfig.Settings.Gap * hudScale
					local gap = TouchConfig.Inspect.Gap * hudScale
					local where = string.format("%dx%d inset %.0f", size.X, size.Y, topInset)
					if size.Y > size.X then
						t.expect(settings.Min).toBeCloseTo(Vector2.new(map.Max.X + settingsGap, map.Min.Y), 1e-3)
						t.expect(inspect.Min).toBeCloseTo(Vector2.new(settings.Max.X + gap, settings.Min.Y), 1e-3)
					else
						t.expect(settings.Min).toBeCloseTo(Vector2.new(map.Min.X, map.Max.Y + settingsGap), 1e-3)
						t.expect(inspect.Min).toBeCloseTo(Vector2.new(settings.Min.X, settings.Max.Y + gap), 1e-3)
					end
					t.expect(Vector2.new(inspect.Width, inspect.Height)).toBeCloseTo(Vector2.one * TouchConfig.Inspect.Size * hudScale, 1e-3)
					t.expect(if inspect.Max.X <= size.X and inspect.Max.Y <= size.Y then "on screen" else where).toBe("on screen")
					if size.X > size.Y and size.Y <= 500 then
						t.expect(inspect.Height).toBeGreaterThanOrEqual(44) -- the touch target on landscape phones
					end
				end
			end
			-- moved onto the HUD top bar, onto SETTINGS or off the screen: reported like any control
			local size = Vector2.new(844, 390)
			local layout, hudScale = layoutFor(size, 0)
			local zones = TouchLayout.hudZones(size, hudScale, 0)
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toHaveLength(0)
			layout.InspectButton = Rect.new(zones.TopBar.Min, zones.TopBar.Min + Vector2.new(40, 40))
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("InspectButton x TopBar")
			layout.InspectButton = layout.SettingsButton
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("InspectButton x SettingsButton")
			layout.InspectButton = layout.MapButton
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("InspectButton x MapButton")
			layout.InspectButton = Rect.new(Vector2.new(size.X - 20, 100), Vector2.new(size.X + 20, 140))
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("InspectButton x Screen")
			local fire = layout.Buttons.Fire.Center
			layout.InspectButton = Rect.new(fire - Vector2.new(10, 10), fire + Vector2.new(10, 10))
			t.expect(TouchLayout.findOverlaps(layout, zones, GAP)).toContain("Fire x InspectButton")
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
				-- (2026-10-10, gun inspect) INSPECT below SETTINGS beside the card, on every screen (beside SETTINGS a
				-- portrait screen's INSPECT would cover the designer HUD's kill bar), never on the card
				local inspect = layout.InspectButton
				t.expect(inspect.Min).toBeCloseTo(Vector2.new(settings.Min.X, settings.Max.Y + TouchConfig.Inspect.Gap * hudScale), 1e-3)
				t.expect(inspect.Max.X <= size.X and inspect.Max.Y <= size.Y).toBe(true)
				t.expect(TouchMath.rectsOverlap(inspect, minimap)).toBe(false)
				t.expect(TouchMath.rectsOverlap(inspect, settings)).toBe(false)
				layout.InspectButton = minimap
				t.expect(TouchLayout.findOverlaps(layout, {}, GAP)).toContain("InspectButton x Map")
			end
		end)

		-- (2026-10-10, gun inspect) the layout INSPECT shows in during a round: the designer HUD's map card is the MAP
		-- target, SETTINGS beside it, INSPECT below SETTINGS; checked against the HUD's own parts as touch lays them out
		-- (the kill bar, scores, goal, banners, call-outs, crosshair, loadout row, health bar, ...) on every screen.
		-- (The standalone MAP column only shows while the map is open, when INSPECT hides, or on a HUD without a card.)
		t.it("(2026-10-10, gun inspect) keeps INSPECT beside the live map card clear of the designer HUD on every screen", function()
			-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft before
			-- its swap or the parked Trythis one after it)
			local failures: { string } = {}
			for _, template in hudTemplates() do
				withTouchHud(function(card: GuiObject?, parts: { [string]: GuiObject })
					if card == nil then
						return -- no designer UI in this place
					end
					for _, size in VIEWPORTS do
						local hudScale = HudLayout.computeScale(size, true)
						local position, cardSize = HudGeometry.solve(card, size)
						local minimap = Rect.new(position, position + cardSize)
						local layout = layoutFor(size, 0, minimap)
						local settings, inspect = layout.SettingsButton, layout.InspectButton
						local where = template.Name .. " " .. sizeKey(size)
						local wanted = Vector2.new(settings.Min.X, settings.Max.Y + TouchConfig.Inspect.Gap * hudScale)
						if (inspect.Min - wanted).Magnitude > 1e-3 then
							table.insert(failures, string.format("%s: INSPECT at %s", where, tostring(inspect.Min)))
						end
						if inspect.Max.X > size.X or inspect.Max.Y > size.Y then
							table.insert(failures, where .. ": INSPECT off the screen")
						end
						if TouchMath.rectsOverlap(inspect, minimap, GAP) then
							table.insert(failures, where .. ": INSPECT x the map card")
						end
						for name, part in parts do
							local rect = HudGeometry.bounds(part, size)
							if rect ~= nil and TouchMath.rectsOverlap(inspect, rect, GAP) then
								table.insert(failures, string.format("%s: INSPECT x %s %s", where, name, tostring(rect)))
							end
						end
						-- the round buttons and the resting stick never reach it
						for _, problem in TouchLayout.findOverlaps(layout, {}, GAP) do
							if string.find(problem, "InspectButton", 1, true) ~= nil then
								table.insert(failures, where .. ": " .. problem)
							end
						end
					end
				end, template)
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
			end
		end)
	end)

	-- (2026-10-14, GameplayNew; PLAN.md D15) EMOTE and BOARD below the live map card, MELEE and SLIDE in the right cluster
	local newCase = if TouchConfig.HudExtras == true then t.it else t.skip
	-- The live match HUD as touch lays it out (withTouchHud's steps on the template the game uses now: after the
	-- GameplayNew swap that is the new HUD, while the checks above may read the parked one)
	local LIVE_HUD_NAME = "GameplayHUDScreen"
	-- (2026-10-21, FinalGameplayHUD) `template` is the copy's source (default: the live one); on a Final template the binder
	-- runs on a round's data (stepFinal) and the Final parts count as drawn (addFinalParts)
	local function withLiveTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }, place: ((Vector2) -> ())?) -> (), template: ScreenGui?)
		local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
		local live = template or (if templates ~= nil then templates:FindFirstChild(LIVE_HUD_NAME) else nil)
		if live == nil or not live:IsA("ScreenGui") then
			body(nil, {})
			return
		end
		local host = Instance.new("Folder")
		local gui = ScreenCloner.CloneScreen(live, host)
		local isFinal = gui:GetAttribute("Design") == "Final"
		local store = if isFinal then roundStore() else HudStore.new()
		local screen = GameplayScreen.new({ Gui = gui, Store = store })
		local frame = { Dt = 1 / 60, Now = 1, ServerNow = Workspace:GetServerTimeNow(), Device = "Touch", Camera = Workspace.CurrentCamera }
		screen:Step(frame)
		-- MatchHud also steps the GameplayNew binder on that layout: on touch it hides WeaponName and moves GunSlots to the
		-- bottom-centre row (Slot4 hidden)
		local hud: any = nil
		local touchSlots: UDim2? = nil -- (2026-10-19, WeaponSlots) GameplayHUDNew's gun row spot on touch
		if gui:GetAttribute("Layout") == "GameplayNew" then
			local GameplayNew = require(Controllers.UIController.MatchHud.Screens.GameplayNew) :: any
			hud = GameplayNew.new({ Gui = gui, Store = store })
			if hud ~= nil then
				hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })
			end
		elseif gui:GetAttribute("Layout") == "GameplayHUDNew" then
			-- (2026-10-16, GameplayHUDNew D18) on touch its binder moves the gun row to the bottom centre and the ability row
			-- above it, and hides the weapon name
			local HudNew = require(Controllers.UIController.MatchHud.Screens.GameplayHUDNew) :: any
			touchSlots = HudNew.TouchSlots
			if isFinal then
				hud = stepFinal(gui, store, screen) -- (2026-10-21) its Final parts' phone layout too
			else
				hud = HudNew.new({ Gui = gui, Store = store })
				if hud ~= nil then
					hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })
				end
			end
		end
		drawnRig(gui) -- (2026-10-27, polish) the rig at its drawn size
		local root = gui:FindFirstChild("Screen")
		local found = if root ~= nil then root:FindFirstChild("Minimap") else nil
		local card: GuiObject? = if found ~= nil and found:IsA("GuiObject") then found else nil
		local parts: { [string]: GuiObject } = {}
		local place: ((Vector2) -> ())? = nil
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
					if name == "GunSlots" and part:GetAttribute("SlotStyle") == "Cards" then
						-- (2026-10-19, WeaponSlots) the card row as touch draws it: its three cards (GameplayHUDNew.Cards hides the
						-- weapon name there, and HudGeometry.bounds would count it, hidden, far left of the cards)
						layoutCards(part, false) -- (2026-10-20) the binder's card sizes, not the template's
						local left, right = math.huge, -math.huge
						for index = 1, 3 do
							local cardPart = part:FindFirstChild("Slot" .. index)
							if cardPart ~= nil and cardPart:IsA("GuiObject") then
								parts["GunSlots.Slot" .. index] = cardPart
								left = math.min(left, cardPart.Position.X.Scale - cardPart.Size.X.Scale / 2)
								right = math.max(right, cardPart.Position.X.Scale + cardPart.Size.X.Scale / 2)
							end
						end
						-- (lead, 2026-10-19) on touch the box sits left of TouchSlots so the cards are centred: by the cards'
						-- centre's distance from the box's centre, at the box's width on that screen (Cards.Step)
						local spot = touchSlots
						if spot ~= nil and left < right then
							local box = part
							local centre = (left + right) / 2
							place = function(size: Vector2)
								box.Position = spot
								local _, boxSize = HudGeometry.solve(box, size)
								local shift = (centre - 0.5) * boxSize.X
								box.Position = UDim2.new(spot.X.Scale, spot.X.Offset - math.floor(shift + 0.5), spot.Y.Scale, spot.Y.Offset)
							end
						end
					else
						parts[name] = part
					end
				end
			end
			local top = root:FindFirstChild("Top")
			if top ~= nil then
				for _, child in top:GetChildren() do
					if child:IsA("GuiObject") then
						parts["Top." .. child.Name] = child
						-- (2026-10-19, the Trythis roster) HudGeometry leaves UIScale out: a row grown by its RosterScale counts
						-- at its drawn size (its Size scaled about its centre, as the UIScale draws it; the copy is thrown away)
						local grow = child:FindFirstChild("RosterScale")
						if grow ~= nil and grow:IsA("UIScale") and grow.Scale ~= 1 then
							local k, size = grow.Scale, child.Size
							child.Size = UDim2.new(size.X.Scale * k, size.X.Offset * k, size.Y.Scale * k, size.Y.Offset * k)
							grow.Scale = 1
						end
					end
				end
			end
			if isFinal and hud ~= nil then
				addFinalParts(root, parts) -- (2026-10-21)
			end
		end
		local ok, problem = pcall(function(): string?
			body(card, parts, place)
			return nil
		end)
		if hud ~= nil then
			pcall(hud.Destroy, hud) -- (2026-10-21) addFinalParts may have dropped pieces it holds
		end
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
			-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates)
			local failures: { string } = {}
			for _, template in hudTemplates() do
				withLiveTouchHud(function(card: GuiObject?, parts: { [string]: GuiObject }, place: ((Vector2) -> ())?)
					if card == nil then
						return -- no designer UI in this place
					end
					for _, size in VIEWPORTS do
						if place ~= nil then
							place(size) -- (2026-10-19, WeaponSlots) the card row where touch draws it on this screen
						end
						local position, cardSize = HudGeometry.solve(card, size)
						local minimap = Rect.new(position, position + cardSize)
						local layout = layoutFor(size, 0, minimap)
						local where = template.Name .. " " .. sizeKey(size)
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
				end, template)
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; "))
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
