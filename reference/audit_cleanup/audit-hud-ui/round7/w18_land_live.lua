-- audit-hud-ui round 7, window 3: SettingsFinal PhoneTap / PhoneEdge (#26 #46), GameplayHUDNew TopBarClear + ServerStatus
-- offsets (#28), specs Audit/Hud/PhoneLayout, SafeScreens (#27 + meta #8 kit part), TopBar. Every switch OFF. Every
-- check before any write; rollback copies made when missing. Runs land in DevTools attribute HudR7A.
local DRY = false
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal, Base = 2682798292, After = 209820269, Swaps = {
	{ [==[SettingsFinal.SettleDevice = false
SettingsFinal.DeviceSettle = 0.5
]==], [==[SettingsFinal.SettleDevice = false
SettingsFinal.DeviceSettle = 0.5
-- (2026-11-14, audit client_ui_hud#26; DECISIONS_OVERNIGHT Round 7) phone tap size. true: on a phone LOBBY / RESET / SAVE
-- and BACK are at least PhoneTapPt pt tall (each one's width grows with its height, so the art keeps its shape),
-- PhoneGapPt pt apart, and the list ends above the taller footer; false (default) = today: 109 x 34 pt buttons 6 pt
-- apart, BACK 128 x 40 pt
SettingsFinal.PhoneTap = false
SettingsFinal.PhoneTapPt = 44
SettingsFinal.PhoneGapPt = 8
-- (2026-11-14, audit client_ui_hud#46; DECISIONS_OVERNIGHT Round 7) phone side margin. The ScreenGui is already inside
-- the device's safe area (DeviceSafeInsets). true: a small fixed margin of PhoneEdgePt pt at each side on a phone;
-- false (default) = today: 44 pt (57 canvas px) on top of the safe area, at each side
SettingsFinal.PhoneEdge = false
SettingsFinal.PhoneEdgePt = 12
]==] },
	{ [==[	local safe, railW, tabGap = if phone then 57 else 30, if phone then 208 else 290, if phone then 8 else 14
]==], [==[	local safe, railW, tabGap = if phone then 57 else 30, if phone then 208 else 290, if phone then 8 else 14
	-- (2026-11-14, audit client_ui_hud#46) PhoneEdge: a small fixed margin inside the safe-area ScreenGui
	local edge = phone and SettingsFinal.PhoneEdge == true
	if edge then
		safe = SettingsFinal.PhoneEdgePt * PHONE_K
	end
]==] },
	{ [==[	local bk = if phone then { w = 141.6, h = 44.5 } else { w = 159, h = 50 }
	local by = P.y + P.h - (if phone then 13 else 20) - bk.h
	local sx = P.x + P.w - (if phone then 22 else 24) - bk.w
]==], [==[	local bk = if phone then { w = 141.6, h = 44.5 } else { w = 159, h = 50 }
	-- (2026-11-14, audit client_ui_hud#26) PhoneTap: on a phone the footer buttons and BACK are at least PhoneTapPt tall
	-- (the width follows the height), PhoneGapPt apart, and the list's clip ends above them (today's 10.5 px gap)
	local tap = phone and SettingsFinal.PhoneTap == true
	local gapB = if phone then 8 else 10
	local backH = 52
	if tap then
		local tapH = SettingsFinal.PhoneTapPt * PHONE_K
		if bk.h < tapH then
			bk = { w = bk.w * tapH / bk.h, h = tapH }
		end
		backH = math.max(backH, tapH)
		gapB = math.max(gapB, SettingsFinal.PhoneGapPt * PHONE_K)
		-- RESET and SAVE always fit side by side (a very small phone narrows them; with LOBBY the three share the row)
		bk.w = math.min(bk.w, (P.w - 2 * 22 - gapB) / 2)
	end
	local by = P.y + P.h - (if phone then 13 else 20) - bk.h
	local sx = P.x + P.w - (if phone then 22 else 24) - bk.w
	if tap then
		list.clipBottom = math.min(list.clipBottom, by - 10.5)
	end
]==] },
	{ [==[		Reset = box(sx - (if phone then 8 else 10) - bk.w, by, bk.w, bk.h),
]==], [==[		Reset = box(sx - gapB - bk.w, by, bk.w, bk.h),
]==] },
	{ [==[		Lobby = box(sx - 2 * ((if phone then 8 else 10) + bk.w), by, bk.w, bk.h), -- (2026-11-10) left of RESET, the same gap
]==], [==[		Lobby = box(sx - 2 * (gapB + bk.w), by, bk.w, bk.h), -- (2026-11-10) left of RESET, the same gap
]==] },
	{ [==[		Back = if phone then box(safe, H - 14 - 52, 166, 52) else box(safe, H - 24 - 62, 197, 62),
]==], [==[		Back = if phone then box(safe, H - 14 - backH, 166 * backH / 52, backH) else box(safe, H - 24 - 62, 197, 62),
]==] },
	{ [==[	local gap3 = if phone then 8 else 10
]==], [==[	local gap3 = gapB -- (2026-11-14) PhoneTap's gap when on (off: 8 on a phone, 10 on a tablet, as before)
]==] },
	{ [==[	L.Key = L.Mode .. "|" .. device .. "|" .. tostring(L.HideDesc)
]==], [==[	L.Key = L.Mode .. "|" .. device .. "|" .. tostring(L.HideDesc)
	if edge then
		L.Key ..= "|edge" -- (2026-11-14, Round 7) PhoneEdge on: the rows are wider
	end
	if tap then
		L.Key ..= "|tap" -- (2026-11-14, Round 7) PhoneTap on: the list ends higher
	end
]==] },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew, Base = 816128839, After = 2611754077, Swaps = {
	{ [==[local Players = game:GetService("Players")
]==], [==[local GuiService = game:GetService("GuiService") -- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopbarInset
local Players = game:GetService("Players")
]==] },
	{ [==[GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission
]==], [==[GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission
-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) the top row against Roblox's own top bar. The HUD ScreenGui
-- (DeviceSafeInsets, IgnoreGuiInset) shares the top bar's band; Roblox's buttons take only its top-left corner
-- (GuiService.TopbarInset: 208 x 58 px measured on PC, nothing at the right), so on a short screen (a phone) the full
-- top-10 roster's left end reaches them. true: when the HUD binds, each TopRow part whose box reaches Roblox's buttons
-- starts TopBarGap px below the band (the parts in its free middle keep their place); false (default) = today's places
GameplayHUDNew.TopBarClear = false
GameplayHUDNew.TopBarGap = 4
GameplayHUDNew.TopRow = { "Timer", "PointsL", "PointsR", "Top10", "ServerStatus", "TagCounter", "ModeLabel" }
]==] },
	{ [==[	if Ui.gui(root, "Abilities.AbilityX") == nil or (Ui.gui(root, "AllyPoints") == nil and not trythis) then
		return nil
	end
	local self = setmetatable({
]==], [==[	if Ui.gui(root, "Abilities.AbilityX") == nil or (Ui.gui(root, "AllyPoints") == nil and not trythis) then
		return nil
	end
	-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopBarClear (off by default): before any part's home is
	-- read, the top-row parts that reach Roblox's top-bar buttons move below them (the top bar up, the screen laid out)
	if GameplayHUDNew.TopBarClear == true and root:IsA("GuiObject") then
		local inset = GuiService.TopbarInset
		local at, size = gui.AbsolutePosition, gui.AbsoluteSize
		if inset.Max.Y > 0 and size.X > 0 and size.Y > 0 then
			GameplayHUDNew.clearTopBar(root, { X = at.X, Y = at.Y, W = size.X, H = size.Y }, inset)
		end
	end
	local self = setmetatable({
]==] },
	{ [==[function GameplayHUDNew.new(options: Options): GameplayHUDNew?
]==], [==[-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) a part's box (px) in its parent's box: scale + offset, its
-- AnchorPoint, then its UIAspectRatioConstraint (as the engine lays it out; no rotation)
type TopBox = { X: number, Y: number, W: number, H: number }
function GameplayHUDNew.layoutBox(object: GuiObject, parent: TopBox): TopBox
	local w = parent.W * object.Size.X.Scale + object.Size.X.Offset
	local h = parent.H * object.Size.Y.Scale + object.Size.Y.Offset
	local x = parent.X + parent.W * object.Position.X.Scale + object.Position.X.Offset
	local y = parent.Y + parent.H * object.Position.Y.Scale + object.Position.Y.Offset
	local c = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if c ~= nil and c.AspectRatio > 0 and w > 0 and h > 0 then
		local ratio = c.AspectRatio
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
	end
	return { X = x - w * object.AnchorPoint.X, Y = y - h * object.AnchorPoint.Y, W = w, H = h }
end

-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) how far down (px) a box (screen px) must move to clear
-- Roblox's buttons: they take the band (y under inset.Max.Y) left of inset.Min.X and right of inset.Max.X; 0 when the
-- box does not reach them (or there is no top bar)
function GameplayHUDNew.topBarPush(box: TopBox, inset: Rect, gap: number): number
	local band = inset.Max.Y
	if band <= 0 or box.Y >= band then
		return 0
	end
	if box.X >= inset.Min.X and box.X + box.W <= inset.Max.X then
		return 0
	end
	return band + gap - box.Y
end

-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) TopBarClear: the TopRow parts of `root` that reach Roblox's
-- buttons move below the band (their Position's Y offset; each keeps its push in a TopBarPush attribute). `screen` =
-- the HUD ScreenGui's box in screen px (AbsolutePosition / AbsoluteSize), `inset` = GuiService.TopbarInset. Returns
-- the pushes made (part name -> px).
function GameplayHUDNew.clearTopBar(root: GuiObject, screen: TopBox, inset: Rect, gap: number?): { [string]: number }
	local pushed: { [string]: number } = {}
	local rootBox = GameplayHUDNew.layoutBox(root, screen)
	for _, name in GameplayHUDNew.TopRow do
		local part = root:FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") and part.Visible then
			local push = math.ceil(GameplayHUDNew.topBarPush(GameplayHUDNew.layoutBox(part, rootBox), inset, gap or GameplayHUDNew.TopBarGap))
			if push > 0 then
				local p = part.Position
				part.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + push)
				part:SetAttribute("TopBarPush", push)
				pushed[name] = push
			end
		end
	end
	return pushed
end

function GameplayHUDNew.new(options: Options): GameplayHUDNew?
]==] },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus, Base = 991531194, After = 3578945920, Swaps = {
	{ [==[		local position = UDim2.fromScale(
			home.X.Scale - (scale - 1) * px / 2 / math.max(parent.AbsoluteSize.X, 1),
			home.Y.Scale + (scale - 1) * py / 2 / math.max(parent.AbsoluteSize.Y, 1)
		)
]==], [==[		-- (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7) the home's offsets stay (a TopBarClear push; today's
		-- template has none, so the place is the same)
		local position = UDim2.new(
			home.X.Scale - (scale - 1) * px / 2 / math.max(parent.AbsoluteSize.X, 1),
			home.X.Offset,
			home.Y.Scale + (scale - 1) * py / 2 / math.max(parent.AbsoluteSize.Y, 1),
			home.Y.Offset
		)
]==] },
} })
local SPECS = {}
table.insert(SPECS, { Name = "PhoneLayout.spec", Sum = 1422414934, Text = [==[--!strict
-- Audit/Hud/PhoneLayout (2026-11-14, audit client_ui_hud#26 #46; DECISIONS_OVERNIGHT Round 7): SettingsFinal's phone
-- footer and side margin. Two switches, both OFF by default (the look is the user's design):
--   PhoneTap  (#26) on a phone LOBBY / RESET / SAVE and BACK at least 44 pt tall, 8 pt apart (off: 109 x 34 pt, 6 pt apart)
--   PhoneEdge (#46) a 12 pt side margin on a phone (off: 44 pt on top of the safe-area ScreenGui)
-- The layout maths (SettingsFinal._computeLayout on a fake screen: device + size) for phones, a tablet and the board,
-- then the live path (a script-free copy of the template, a fake app, the Viewport override) for the boxes it places.
-- 1 canvas px = 1 / 1.3 pt on a phone (PHONE_K).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsFinal = require(Menus.Screens.SettingsFinal) :: any
local StandIn = require(Menus.Screens.SettingsFinal.StandIn)

local K = 1.3 -- PHONE_K
local EPS = 1e-6

local function layout(device: string, w: number, h: number): any
	local fake = setmetatable({}, {
		__index = {
			_device = function()
				return device
			end,
			_screenSize = function()
				return Vector2.new(w, h)
			end,
			_tenFoot = function()
				return false
			end,
		},
	})
	return SettingsFinal._computeLayout(fake)
end

local function withSwitches(tap: boolean, edge: boolean, body: () -> ())
	local wasTap, wasEdge = SettingsFinal.PhoneTap, SettingsFinal.PhoneEdge
	SettingsFinal.PhoneTap = tap
	SettingsFinal.PhoneEdge = edge
	local ok, err = pcall(body)
	SettingsFinal.PhoneTap, SettingsFinal.PhoneEdge = wasTap, wasEdge
	if not ok then
		error(err, 0)
	end
end

local function same(t: TestKit.Context, a: any, b: any, label: string)
	t.expect(a ~= nil and b ~= nil and label or "missing " .. label).toBe(label)
	for _, key in { "x", "y", "w", "h" } do
		t.expect(a[key]).toBeCloseTo(b[key], EPS)
	end
end

-- the boxes a layout places, by name (Squeeze when LOBBY shows and the three share the row)
local function footer(L: any, lobby: boolean): { any }
	local three = if lobby and L.Squeeze ~= nil then L.Squeeze else L
	local out = { three.Reset, three.Save }
	if lobby then
		table.insert(out, 1, three.Lobby)
	end
	return out
end

-- each box at least 44 pt tall, 8 pt apart, left to right without overlap, inside the panel's footer room
local function tapOk(t: TestKit.Context, L: any, row: { any })
	local P = L.Panel
	for i, b in row do
		t.expect(b.h / K).toBeGreaterThanOrEqual(44 - EPS)
		t.expect(b.x).toBeGreaterThanOrEqual(P.x + 22 - EPS)
		t.expect(b.x + b.w).toBeLessThanOrEqual(P.x + P.w - 22 + EPS)
		if i > 1 then
			local gap = b.x - (row[i - 1].x + row[i - 1].w)
			t.expect(gap / K).toBeGreaterThanOrEqual(8 - EPS)
		end
	end
end

local function template(): ScreenGui
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	return StandIn.template()
end

type World = { App: any, Gui: ScreenGui, Screen: any, Canvas: Frame, Builds: { number } }

local function build(): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return "Touch"
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
	}
	local gui = ScreenCloner.CloneScreen(template(), nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsFinal.new(app, canvas, gui, nil)
	local builds = { 0 }
	screen._buildPages = function(s: any, ...: any)
		builds[1] += 1
		return SettingsFinal._buildPages(s, ...)
	end
	return { App = app, Gui = gui, Screen = screen, Canvas = canvas, Builds = builds }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

return function(t: TestKit.Context)
	t.describe("SettingsFinal on a phone: tap size and side margin (audit client_ui_hud#26 #46)", function()
		t.it("both switches are OFF by default", function()
			t.expect(SettingsFinal.PhoneTap).toBe(false)
			t.expect(SettingsFinal.PhoneEdge).toBe(false)
			t.expect(SettingsFinal.PhoneTapPt).toBe(44)
			t.expect(SettingsFinal.PhoneGapPt).toBe(8)
			t.expect(SettingsFinal.PhoneEdgePt).toBe(12)
		end)

		t.it("off = today's phone footer (844 x 390): 109 x 34 pt buttons 6 pt apart, BACK 166 x 52 px, 57 px margins", function()
			withSwitches(false, false, function()
				local L = layout("Touch", 844, 390)
				t.expect(L.Mode).toBe("Phone")
				t.expect(L.Key).toBe("Phone|Touch|false")
				local P = L.Panel
				t.expect(L.Rail.x).toBe(57)
				t.expect(L.W - (P.x + P.w)).toBeCloseTo(57, 1e-6)
				t.expect(L.Save.w).toBeCloseTo(141.6, 1e-6)
				t.expect(L.Save.h).toBeCloseTo(44.5, 1e-6)
				t.expect(L.Save.x - (L.Reset.x + L.Reset.w)).toBeCloseTo(8, 1e-6)
				t.expect(L.Reset.x - (L.Lobby.x + L.Lobby.w)).toBeCloseTo(8, 1e-6)
				t.expect(L.Save.y).toBeCloseTo(P.y + P.h - 13 - 44.5, 1e-6)
				t.expect(L.Back.x).toBe(57)
				t.expect(L.Back.w).toBe(166)
				t.expect(L.Back.h).toBe(52)
				t.expect(L.Back.y).toBeCloseTo(L.H - 66, 1e-6)
				t.expect(L.List.clipBottom).toBeCloseTo(P.y + P.h - 68, 1e-6)
				-- the finding's numbers: under 44 pt tall, 6 pt apart
				t.expect(L.Save.h / K).toBeLessThan(44)
				t.expect((L.Save.x - (L.Reset.x + L.Reset.w)) / K).toBeLessThan(8)
			end)
		end)

		t.it("PhoneTap on: every footer button and BACK at least 44 pt tall, 8 pt apart, the art's shape kept", function()
			withSwitches(true, false, function()
				for _, size in { Vector2.new(844, 390), Vector2.new(932, 430), Vector2.new(667, 375), Vector2.new(640, 360), Vector2.new(568, 320) } do
					local L = layout("Touch", size.X, size.Y)
					t.expect(L.Mode).toBe("Phone")
					t.expect(string.sub(L.Key, -4)).toBe("|tap")
					tapOk(t, L, footer(L, false))
					tapOk(t, L, footer(L, true))
					t.expect(L.Back.h / K).toBeGreaterThanOrEqual(44 - EPS)
					t.expect(L.Back.w / L.Back.h).toBeCloseTo(166 / 52, 1e-6)
					-- the list ends above the buttons, today's 10.5 px gap
					t.expect(L.List.clipBottom).toBeLessThanOrEqual(L.Save.y - 10.5 + EPS)
					-- BACK stays under the rail's tabs (4 tabs, the open one tallest) on phones 360 pt tall or more; a 320 pt
					-- phone (568 x 320) touches the last tab today already (by 5.6 px; 10.9 px with PhoneTap: CHANGES.md)
					local R = L.Rail
					local tabs = R.top + 3 * (117.73 * R.k + R.gap) + 144.07 * R.k
					if size.Y >= 360 then
						t.expect(L.Back.y).toBeGreaterThan(tabs)
					end
				end
				-- a roomy phone keeps the art's shape (141.6 : 44.5)
				local L = layout("Touch", 844, 390)
				t.expect(L.Save.w / L.Save.h).toBeCloseTo(141.6 / 44.5, 1e-6)
				t.expect(L.Save.h).toBeCloseTo(44 * K, 1e-6)
			end)
		end)

		t.it("PhoneEdge on: 12 pt side margins on a phone; the panel and its rows get the width", function()
			local before
			withSwitches(false, false, function()
				before = layout("Touch", 844, 390)
			end)
			withSwitches(false, true, function()
				local L = layout("Touch", 844, 390)
				t.expect(string.sub(L.Key, -5)).toBe("|edge")
				t.expect(L.Rail.x / K).toBeCloseTo(12, 1e-6)
				t.expect(L.Back.x / K).toBeCloseTo(12, 1e-6)
				t.expect((L.W - (L.Panel.x + L.Panel.w)) / K).toBeCloseTo(12, 1e-6)
				t.expect(L.Panel.w - before.Panel.w).toBeCloseTo(2 * (57 - 12 * K), 1e-6)
				t.expect(L.List.w - before.List.w).toBeCloseTo(2 * (57 - 12 * K), 1e-6)
				-- the buttons themselves are today's
				t.expect(L.Save.w).toBeCloseTo(141.6, 1e-6)
				t.expect(L.Save.h).toBeCloseTo(44.5, 1e-6)
			end)
		end)

		t.it("both on, both off: a tablet and the board are unchanged (the switches are phone only)", function()
			for _, case in { { "Touch", 1024, 768 }, { "Touch", 1194, 834 }, { "KeyboardMouse", 1920, 1080 }, { "Gamepad", 1920, 1080 } } do
				local off, on
				withSwitches(false, false, function()
					off = layout(case[1], case[2], case[3])
				end)
				withSwitches(true, true, function()
					on = layout(case[1], case[2], case[3])
				end)
				t.expect(on.Key).toBe(off.Key)
				t.expect(on.Mode).toBe(off.Mode)
				for _, name in { "Save", "Reset", "Lobby", "Back", "Toast" } do
					if off[name] ~= nil then
						same(t, on[name], off[name], name)
					end
				end
				same(t, on.Panel, off.Panel, "Panel")
				t.expect(on.Rail.x).toBe(off.Rail.x)
				t.expect(on.List.clipBottom).toBe(off.List.clipBottom)
			end
		end)

		t.it("the screen places what the layout says, and a switch that is on rebuilds the rows once", function()
			local world = build()
			local ok, err = pcall(function()
				local screen = world.Screen
				withSwitches(false, false, function()
					screen._deviceOverride = "Touch"
					screen._viewOverride = Vector2.new(844, 390)
					screen:_relayout(false)
					local L = screen._L
					t.expect(L.Mode).toBe("Phone")
					same(t, screen._boxes[screen._saveButton], L.Save, "Save")
					same(t, screen._boxes[screen._back], L.Back, "Back")
					t.expect(screen._boxes[screen._saveButton].h).toBeCloseTo(44.5, 1e-6)
				end)
				local builds = world.Builds[1]
				withSwitches(true, true, function()
					screen:_relayout(false)
					local L = screen._L
					t.expect(world.Builds[1]).toBe(builds + 1)
					t.expect(screen._boxes[screen._saveButton].h / K).toBeGreaterThanOrEqual(44 - EPS)
					t.expect(screen._boxes[screen._back].h / K).toBeGreaterThanOrEqual(44 - EPS)
					same(t, screen._boxes[screen._resetButton], L.Reset, "Reset")
					screen:_relayout(false)
					t.expect(world.Builds[1]).toBe(builds + 1) -- the same key: no second rebuild
				end)
				withSwitches(false, false, function()
					screen:_relayout(false)
					t.expect(world.Builds[1]).toBe(builds + 2) -- back to today's key
					t.expect(screen._boxes[screen._saveButton].h).toBeCloseTo(44.5, 1e-6)
				end)
			end)
			destroy(world)
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
]==] })
table.insert(SPECS, { Name = "SafeScreens.spec", Sum = 761149234, Text = [==[--!strict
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
]==] })
table.insert(SPECS, { Name = "TopBar.spec", Sum = 3261677486, Text = [==[--!strict
-- Audit/Hud/TopBar (2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7): GameplayHUDNew.TopBarClear (OFF by
-- default: the look is the user's design) and its maths. The HUD ScreenGui (DeviceSafeInsets, IgnoreGuiInset) shares
-- Roblox's top-bar band. Measured 11-14 03:39Z in Play on PC: GuiService.TopbarInset (208, 0)-(1464, 58), nothing at
-- the right, so Roblox's buttons take only the band's top-left 208 x 58 px. A phone's band is modelled from that: the
-- buttons start at the left safe edge (iPhone 15 landscape: 59 pt) and end 208 px later; the band ends at the right safe
-- edge. On the live template only the full top-10 roster's left end reaches them on a phone; nothing does on PC.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screens = Controllers.UIController.MatchHud.Screens
local GameplayHUDNew = require(Screens.GameplayHUDNew) :: any
local ServerStatus = require(Screens.GameplayHUDNew.ServerStatus) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local PC_INSET = Rect.new(208, 0, 1464, 58)
local PHONE = { X = 59, Y = 0, W = 734, H = 372 } -- iPhone 15 landscape, the safe area (852 x 393 pt, insets 59 / 59 / 21)
local PHONE_INSET = Rect.new(59 + 208, 0, 852 - 59, 58)

local function hudCopy(host: Instance): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live == nil or not live:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(live, host)
end

local function box(x: number, y: number, w: number, h: number): any
	return { X = x, Y = y, W = w, H = h }
end

return function(t: TestKit.Context)
	t.describe("the HUD's top row against Roblox's top bar (audit client_ui_hud#28)", function()
		t.it("TopBarClear is OFF by default (today's places); 4 px gap; the top row's parts", function()
			t.expect(GameplayHUDNew.TopBarClear).toBe(false)
			t.expect(GameplayHUDNew.TopBarGap).toBe(4)
			t.expect(table.concat(GameplayHUDNew.TopRow, ",")).toBe("Timer,PointsL,PointsR,Top10,ServerStatus,TagCounter,ModeLabel")
		end)

		t.it("topBarPush: only a box that reaches Roblox's buttons moves, to the band's bottom + the gap", function()
			local push = GameplayHUDNew.topBarPush
			t.expect(push(box(300, 5, 200, 45), PC_INSET, 4)).toBe(0) -- the band's free middle
			t.expect(push(box(100, 60, 200, 40), PC_INSET, 4)).toBe(0) -- under the band
			t.expect(push(box(160, 38, 414, 65), PC_INSET, 4)).toBe(24) -- reaches the left corner: 58 + 4 - 38
			t.expect(push(box(1250, 10, 100, 20), Rect.new(208, 0, 1300, 58), 4)).toBe(52) -- something at the right
			t.expect(push(box(0, 0, 100, 20), Rect.new(0, 0, 0, 0), 4)).toBe(0) -- no top bar
		end)

		t.it("layoutBox: scale + offset, AnchorPoint and a FitWithinMaxSize ratio, as the engine lays it out", function()
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Position = UDim2.new(0.5, 0, 0.25, 10)
			frame.Size = UDim2.fromScale(0.5, 0.5)
			local ratio = Instance.new("UIAspectRatioConstraint")
			ratio.AspectRatio = 2
			ratio.Parent = frame
			local b = GameplayHUDNew.layoutBox(frame, box(0, 0, 800, 400))
			-- 400 x 200 box, ratio 2: 400 x 200 (fits), centred at (400, 110)
			t.expect(b.W).toBeCloseTo(400, 1e-6)
			t.expect(b.H).toBeCloseTo(200, 1e-6)
			t.expect(b.X).toBeCloseTo(200, 1e-6)
			t.expect(b.Y).toBeCloseTo(10, 1e-6)
			frame:Destroy()
		end)

		t.it("on the live template: on a phone only the full roster (Top10) moves under the band; on PC nothing moves", function()
			local host = Instance.new("Folder")
			local ok, err = pcall(function()
				local gui = hudCopy(host)
				t.expect(gui ~= nil).toBe(true)
				if gui == nil then
					return
				end
				local root = gui:FindFirstChild("Screen") :: GuiObject
				-- PC first (the template untouched)
				local pc = GameplayHUDNew.clearTopBar(root, box(0, 0, 1464, 640), PC_INSET)
				t.expect(next(pc)).toBeNil()
				-- a phone
				local top10 = root:FindFirstChild("Top10") :: GuiObject
				local before = top10.Position
				local topBox = GameplayHUDNew.layoutBox(top10, GameplayHUDNew.layoutBox(root, PHONE))
				t.expect(topBox.Y).toBeLessThan(58)
				t.expect(topBox.X).toBeLessThan(PHONE_INSET.Min.X)
				local pushes = GameplayHUDNew.clearTopBar(root, PHONE, PHONE_INSET)
				local names = {}
				for name in pushes do
					table.insert(names, name)
				end
				table.sort(names)
				t.expect(table.concat(names, ",")).toBe("Top10")
				local expected = math.ceil(58 + 4 - topBox.Y)
				t.expect(pushes.Top10).toBe(expected)
				t.expect(top10.Position.Y.Offset).toBe(before.Y.Offset + expected)
				t.expect(top10.Position.Y.Scale).toBe(before.Y.Scale)
				t.expect(top10:GetAttribute("TopBarPush")).toBe(expected)
				-- the clock, the Points and the status row stay where they are
				for _, name in { "Timer", "PointsL", "PointsR", "ServerStatus", "TagCounter" } do
					local part = root:FindFirstChild(name) :: GuiObject?
					if part ~= nil then
						t.expect(part:GetAttribute("TopBarPush")).toBeNil()
					end
				end
			end)
			host:Destroy()
			if not ok then
				error(err, 0)
			end
		end)

		t.it("ServerStatus keeps a pushed home's offset on a phone (its x1.5 compact row; offsets were dropped before)", function()
			local host = Instance.new("Frame")
			local ok, err = pcall(function()
				local gui = hudCopy(host)
				if gui == nil then
					return
				end
				local status = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("ServerStatus") :: GuiObject
				status.Parent = host
				local p = status.Position
				status.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + 25)
				local row = ServerStatus.new({ Root = status, Live = false })
				row:Step({ Now = 1, Dt = 1 / 60, Device = "Touch" })
				t.expect(status.Position.Y.Offset).toBe(p.Y.Offset + 25)
				t.expect(status.Position.Y.Scale).toBeCloseTo(p.Y.Scale, 1e-6)
				row:Step({ Now = 2, Dt = 1 / 60, Device = "KeyboardMouse" })
				t.expect(status.Position.Y.Offset).toBe(p.Y.Offset + 25)
			end)
			host:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
]==] })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local folder = game.ServerStorage.Tests.Audit.Hud
for _, s in SPECS do
	if sum(s.Text) ~= s.Sum then
		return "REFUSED (nothing landed): spec text " .. s.Name .. " checksum"
	end
	local fn, cerr = loadstring(s.Text, "=" .. s.Name)
	if fn == nil then
		return "REFUSED (nothing landed): spec " .. s.Name .. " does not compile: " .. tostring(cerr)
	end
	local existing = folder:FindFirstChild(s.Name)
	if existing ~= nil and sum(existing.Source) ~= s.Sum then
		return "REFUSED (nothing landed): spec " .. s.Name .. " exists with other text"
	end
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] ~= nil and copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B) copy %s", r.Inst.Name, r.P.Base, r.P.After, #r.Text, if copies[r] ~= nil then "exists" else "to make"))
	end
	for _, s in SPECS do
		table.insert(names, string.format("spec %s %d (%d B) %s", s.Name, s.Sum, #s.Text, if folder:FindFirstChild(s.Name) ~= nil then "exists (same)" else "to make"))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
local out = {}
for _, r in ready do
	local copy = copies[r]
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", r.Inst:GetFullName())
		copy:SetAttribute("BeforeSum", sum(r.Inst.Source))
		copy.Parent = rollback
	end
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copy:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
for _, s in SPECS do
	local m = folder:FindFirstChild(s.Name)
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = s.Name
		m.Parent = folder
		local text = s.Text
		SES:UpdateSourceAsync(m, function()
			return text
		end)
	end
	table.insert(out, string.format("SPEC %s %d%s", s.Name, sum(m.Source), if sum(m.Source) == s.Sum then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR7A", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/PhoneLayout > ", "Audit/Hud/SafeScreens > ", "Audit/Hud/TopBar > ", "Audit/Hud/DeviceSettle > ", "Menus/SettingsFinal > ", "Menus/SettingsLobby > ", "Menus/SettingsInMatch > ", "Hud/GameplayHUDNew > ", "Hud/GameplayShowcase > ", "Hud/FinalHud > ", "CrossPlatform/TouchLayout > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 8 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR7A", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
