--!strict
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
