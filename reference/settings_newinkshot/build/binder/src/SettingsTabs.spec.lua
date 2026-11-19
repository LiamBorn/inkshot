--!strict
-- (2026-11-18, NewInkShot Settings build; reference/settings_newinkshot/build/binder/CHANGES.md) Menus/Screens/SettingsTabs on a
-- script-free copy of the NewInkShot Settings template (StarterGui.UI.SettingsScreen once it is the Tabs design, else
-- Drafts.SettingsScreen_Tabs, else the code-built SettingsTabs.StandIn; Edit mode, frozen clock, fake settings source and a
-- fake KeyBindsController on the real KeyBinds rules): M1 open + the idle stop, M2 tab switch + the info header (★ D22),
-- slider − / + (steps, clamps, game units), toggle, dropdown pick, key rebind + the D8 clash rule + the trash, RESET TAB only
-- while the tab differs (SURE? first), LOBBY only in a leavable match (LEAVE? first), the close flush (★ D26), the devices.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local TabsLayout = require(Menus.Model.TabsLayout)
local SettingsTabs = require(Menus.Screens.SettingsTabs)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

local function template(): (ScreenGui, string)
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Tabs" then
		return live, "live"
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Tabs") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft, "draft"
	end
	return SettingsTabs.StandIn.template(), "stand-in"
end

-- a KeyBindsController on the real KeyBinds rules (Set / Clear / Reset are pure there)
local function fakeKeys(): any
	local keys: any = { Changed = Signal.new(), Overrides = {}, Captures = {}, Flushes = 0 }
	function keys:IsEnabled(): boolean
		return true
	end
	function keys:Get(id: string): { string }
		return KeyBinds.Resolve(self.Overrides)[id] or {}
	end
	function keys:Default(id: string): { string }
		local row = KeyBinds.ById[id]
		return if row ~= nil then table.clone(row.Default) else {}
	end
	function keys:DisplayName(name: string): string
		return KeyBinds.DisplayName(name)
	end
	function keys:IsReserved(name: string): boolean
		return KeyBinds.IsReserved(name)
	end
	local function apply(self: any, overrides: any, result: any): any
		if result.Error == nil then
			self.Overrides = overrides
			for _, id in result.Changed do
				self.Changed:Fire(id)
			end
		end
		return result
	end
	function keys:Set(id: string, slot: number, name: string): any
		local o, r = KeyBinds.Set(self.Overrides, id, slot, name)
		return apply(self, o, r)
	end
	function keys:Clear(id: string, slot: number?): any
		local o, r = KeyBinds.Clear(self.Overrides, id, slot)
		return apply(self, o, r)
	end
	function keys:Reset(id: string): any
		local o, r = KeyBinds.Reset(self.Overrides, id)
		return apply(self, o, r)
	end
	function keys:Capture(onKey: (string?) -> ()): () -> ()
		table.insert(self.Captures, onKey)
		return function() end
	end
	function keys:IsCapturing(): boolean
		return false
	end
	function keys:Flush(): boolean
		self.Flushes += 1
		return true
	end
	return keys
end

type World = { App: any, Gui: ScreenGui, Screen: any, Values: { [string]: any }, Canvas: Frame, Backs: { number }, Keys: any, Source: any, Kind: string }

local function build(device: string?, canQuit: boolean?, crosshair: boolean?): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	-- the 🆕 fields may not be in the schema yet: keep their defaults here so their rows work in the spec
	for _, row in TabsLayout.bindingRows() do
		if values[row.Key] == nil then
			values[row.Key] = row.Default
		end
	end
	local source: any = { Changed = Signal.new(), Flushes = 0 }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local okCall, valid, clean = pcall(SettingsSchema.sanitizeValue, key, value)
		local v = if okCall and valid then clean else value -- a 🆕 field the schema doesn't know yet: kept as sent
		if values[key] ~= v then
			values[key] = v
			source.Changed:Fire(key, v)
		end
	end
	function source.Flush(self: any): boolean
		self.Flushes += 1
		return true
	end
	local backs, quits = { 0 }, { 0 }
	local current = { device or "KeyboardMouse" }
	local keys = fakeKeys()
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		MatchChanged = Signal.new(),
		QuitChanged = Signal.new(),
		GetDevice = function()
			return current[1]
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function()
			backs[1] += 1
		end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
		CanQuitMatch = function()
			return canQuit == true
		end,
		QuitMatch = function()
			quits[1] += 1
			return true, nil
		end,
		KeyBindsController = keys,
		Quits = quits,
		-- (2026-11-19) the real crosshair preview module on request (in Edit the screen can't find it: no LocalPlayer)
		CrosshairPreview = if crosshair == true then require(Controllers.UIController.MatchHud.Screens.CrosshairPreview) else nil,
	}
	local src, kind = template()
	local gui = ScreenCloner.CloneScreen(src, nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsTabs.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Values = values, Canvas = canvas, Backs = backs, Keys = keys, Source = source, Kind = kind }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function bridge(world: World, ...: any): any
	return (world.Gui:FindFirstChild("TabsBridge") :: BindableFunction):Invoke(...)
end

local function openAt(world: World, seconds: number?)
	bridge(world, "Freeze", 1000)
	world.Screen:Show()
	bridge(world, "At", seconds or 3)
end

local function state(world: World): any
	return bridge(world, "Inspect")
end

local function rowIndex(world: World, id: string): number?
	return table.find(state(world).Rows, id)
end

return function(t: TestKit.Context)
	t.describe("SettingsTabs", function()
		t.it("binds the template and opens on the GENERAL tab (M1)", function()
			local world = build()
			openAt(world, 3)
			local s = state(world)
			t.expect(s.Design).toBe("Tabs")
			t.expect(s.Phase).toBe("open")
			t.expect(s.TabId).toBe("General")
			t.expect(s.Tabs).toEqual({ "General", "Visuals", "Keybinds", "Crosshair", "Audio" })
			t.expect(s.Rows[1]).toBe("FieldOfView")
			t.expect(s.Info).toBe("FIELD OF VIEW") -- ★ D22: the tab's first row
			t.expect(s.Stepping).toBe(false) -- a frozen clock never steps
			t.expect(s.Thumb).toBe(s.MaxScroll > 0)
			destroy(world)
		end)

		t.it("staggers the rows in after the reveal and rests at full alpha", function()
			local world = build()
			bridge(world, "Freeze", 1000)
			world.Screen:Show()
			bridge(world, "At", 0)
			local page = world.Screen:_page()
			local face = page.Rows[1].Gui:FindFirstChild("Face") :: any
			t.expect(face.ImageTransparency).toBeGreaterThan(0.95)
			bridge(world, "At", 3)
			t.expect(face.ImageTransparency).toBeLessThan(0.05)
			destroy(world)
		end)

		t.it("switches tabs (M2): the rows and the info header follow", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", "Visuals")
			bridge(world, "At", 5)
			local s = state(world)
			t.expect(s.TabId).toBe("Visuals")
			t.expect(s.Rows[1]).toBe("Shadows")
			t.expect(s.Info).toBe("SHADOWS")
			t.expect(s.Preview).toBe(false)
			bridge(world, "Tab", "Crosshair")
			bridge(world, "At", 8)
			t.expect(state(world).Preview).toBe(true)
			t.expect(state(world).Info).toBe("COLOR")
			destroy(world)
		end)

		-- (2026-11-19, the user: "Fix the crosshair preview corner marks") the preview draws the real match crosshair (a ring, a
		-- dot and four spread lines at +-177, +-56 of the rig's 200-px box); at match size the lines stood past the box's sides
		t.it("fits the crosshair preview inside its box at every LINE LENGTH, and clips it", function()
			local world = build(nil, nil, true)
			openAt(world, 3)
			bridge(world, "Tab", "Crosshair")
			bridge(world, "At", 8)
			local screen: any = world.Screen
			local box: any = screen._previewBox
			t.expect(box).never.toBeNil()
			local clip: any = box:FindFirstChild("CrosshairClip")
			t.expect(clip).never.toBeNil()
			t.expect(clip.ClipsDescendants).toBe(true)
			t.expect(clip.Size).toEqual(UDim2.fromScale(1, 1))
			t.expect(screen._crosshair).never.toBeNil()
			t.expect(screen._crosshair._frame).toBe(clip)
			t.expect(screen._crosshair._scale).toBe(SettingsTabs.PreviewScale)
			-- the rig's 200 px = 200 of the box's design px (DesignHeight = the box's height) x PreviewScale; a line picture's
			-- half box grows with LINE LENGTH (x Max / Default at the longest)
			local cfg: any = CrosshairConfig.New
			local length: any = SettingsConfig.Fields.CrosshairLength
			local half = cfg.LineBox / 2 * length.Max / length.Default
			local s = SettingsTabs.PreviewScale
			t.expect((cfg.Spread.X + half) * s).toBeLessThanOrEqual(box.Size.X.Offset / 2)
			t.expect((cfg.Spread.Y + half) * s).toBeLessThanOrEqual(box.Size.Y.Offset / 2)
			destroy(world)
		end)

		t.it("steps a slider with − / + in game units and clamps it", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Row", "FieldOfView", "Plus")
			t.expect(world.Values.FieldOfView).toBe(83)
			t.expect(bridge(world, "Row", "FieldOfView", "Text")).toBe("83")
			bridge(world, "Row", "FieldOfView", "Minus")
			bridge(world, "Row", "FieldOfView", "Minus")
			t.expect(world.Values.FieldOfView).toBe(81)
			world.Source:Set("FieldOfView", 100)
			bridge(world, "Row", "FieldOfView", "Plus")
			t.expect(world.Values.FieldOfView).toBe(100)
			t.expect(bridge(world, "Row", "FieldOfView", "Text")).toBe("100")
			destroy(world)
		end)

		t.it("flips a toggle and picks from a dropdown (M6 / M9)", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", "Visuals")
			bridge(world, "At", 5)
			bridge(world, "Row", "Shadows", "Activate")
			t.expect(world.Values.Shadows).toBe(false)
			bridge(world, "Row", "ColorblindInks", "Activate")
			t.expect(bridge(world, "Popup")).never.toBeNil()
			t.expect(bridge(world, "Popup").Kind).toBe("Dropdown")
			bridge(world, "Pick", 2)
			task.wait(0.2) -- the value swaps as the list folds (+0.09 s)
			t.expect(world.Values.ColorblindInks).toBe(true)
			t.expect(bridge(world, "Row", "ColorblindInks", "Adjust", -1)).toBe(true)
			t.expect(world.Values.ColorblindInks).toBe(false)
			destroy(world)
		end)

		t.it("rebinds a key, moves a clashing key (D8) and clears with the trash", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", "Keybinds")
			bridge(world, "At", 5)
			t.expect(state(world).Rows[1]).toBe("Key.Zoom")
			bridge(world, "Row", "Key.Jump", "Listen", 1)
			t.expect(state(world).Listening).toBe("Key.Jump")
			bridge(world, "Row", "Key.Jump", "Captured", "F") -- F is MELEE's
			t.expect(world.Keys:Get("Jump")[1]).toBe("F")
			t.expect(table.find(world.Keys:Get("Melee"), "F")).toBeNil()
			t.expect(state(world).Listening).toBeNil()
			t.expect(state(world).ResetTab.Shown).toBe(true)
			-- Escape cancels: nothing changes
			bridge(world, "Row", "Key.Reload", "Listen", 1)
			bridge(world, "Row", "Key.Reload", "Captured", nil)
			t.expect(world.Keys:Get("Reload")[1]).toBe("R")
			-- the trash: the spare always goes (both keys once KeyBinds allows slot 1, ★ D24)
			bridge(world, "Row", "Key.Slide", "Unbind")
			task.wait(0.25)
			t.expect(world.Keys:Get("Slide")[2]).toBeNil()
			destroy(world)
		end)

		t.it("shows RESET TAB only while the tab differs, SURE? first (M15, ★ D12)", function()
			local world = build()
			openAt(world, 3)
			t.expect(state(world).ResetTab.Shown).toBe(false)
			bridge(world, "Row", "FieldOfView", "Plus")
			t.expect(state(world).ResetTab.Shown).toBe(true)
			bridge(world, "Press", "Reset")
			t.expect(state(world).ResetTab.Text).toBe("SURE?")
			t.expect(world.Values.FieldOfView).toBe(83)
			bridge(world, "Press", "Reset")
			task.wait(1.4)
			t.expect(world.Values.FieldOfView).toBe(82)
			t.expect(state(world).ResetTab.Shown).toBe(false)
			destroy(world)
		end)

		t.it("shows LOBBY only in a leavable match, LEAVE? first (★ D11)", function()
			local world = build(nil, false)
			openAt(world, 3)
			t.expect(state(world).Lobby.Shown).toBe(false)
			destroy(world)
			local match = build(nil, true)
			openAt(match, 3)
			t.expect(state(match).Lobby.Shown).toBe(true)
			bridge(match, "Press", "Lobby")
			t.expect(state(match).Lobby.Text).toBe("LEAVE?")
			t.expect(match.App.Quits[1]).toBe(0)
			bridge(match, "Press", "Lobby")
			t.expect(match.App.Quits[1]).toBe(1)
			destroy(match)
		end)

		t.it("closes with the fold, flushes the edits (★ D26) and stops stepping", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Freeze", false)
			world.Screen:Hide()
			task.wait(0.45)
			local s = state(world)
			t.expect(s.Phase).toBe("closed")
			t.expect(s.Stepping).toBe(false)
			t.expect(world.Source.Flushes).toBe(1)
			t.expect(world.Keys.Flushes).toBe(1)
			t.expect(world.Gui.Enabled).toBe(false)
			destroy(world)
		end)

		t.it("does not step while idle", function()
			local world = build()
			openAt(world, 3)
			local beats = 0
			local c = RunService.Heartbeat:Connect(function()
				beats += 1
			end)
			task.wait(0.2)
			c:Disconnect()
			if beats == 0 then
				destroy(world)
				return -- Studio is not stepping (in the background): nothing to measure
			end
			bridge(world, "Freeze", false)
			task.wait(1.2)
			t.expect(state(world).Stepping).toBe(false)
			destroy(world)
		end)

		t.it("lays out each device (PLAN §6)", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Viewport", { 1920, 1080 })
			t.expect(state(world).Mode).toBe("Board")
			t.expect(state(world).Scale).toBeCloseTo(1, 1e-3)
			bridge(world, "Device", "Gamepad")
			bridge(world, "TenFoot", true)
			local s = state(world)
			t.expect(s.Mode).toBe("TV")
			t.expect(s.Scale).toBeCloseTo(0.92, 1e-3)
			t.expect(s.Hints).toBe(true)
			bridge(world, "Tab", "Keybinds")
			bridge(world, "At", 6)
			t.expect(bridge(world, "Row", "Key.Zoom", "Keys")[1]).never.toBe("RMB") -- a pad shows the fixed button (★ D16)
			bridge(world, "TenFoot", false)
			bridge(world, "Device", "Touch")
			bridge(world, "Viewport", { 844, 390 })
			s = state(world)
			t.expect(s.Mode).toBe("Phone")
			t.expect(s.Tabs).toEqual({ "General", "Visuals", "Crosshair", "Audio" })
			t.expect(s.TabId).never.toBe("Keybinds")
			bridge(world, "Viewport", { 1024, 768 })
			t.expect(state(world).Mode).toBe("Tablet")
			destroy(world)
		end)

		t.it("follows the hovered row in the info panel (M3)", function()
			local world = build()
			openAt(world, 3)
			local second = state(world).Rows[2]
			bridge(world, "Hover", 2)
			bridge(world, "At", 4)
			local title = nil
			for _, row in TabsLayout.findTab("General").Rows do
				if row.Id == second then
					title = row.Info.Title
				end
			end
			t.expect(state(world).Info).toBe(title)
			t.expect(state(world).Hover).toBe(second)
			destroy(world)
		end)
	end)
end
