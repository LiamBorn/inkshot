--!strict
-- (2026-10-15, InkShot Settings build; reference/settings_inkshot/build/coordinator/CHANGES.md) Menus/Screens/SettingsInkShot
-- on a script-free copy of the InkShot template (StarterGui.UI.SettingsScreen once swapped, else
-- Drafts.SettingsScreen_InkShot; Edit mode, nothing shown): the template contract, every row on its tab with the
-- device / Studio rules, sliders (knob kept inside the track), OFF / ON and choice pills, RESET and RESET ALL ("SURE?"
-- first), tabs, the list dropdown on open / fold on close / tab switch, centre anchors, and "no dead buttons".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsInkShot = require(Menus.Screens.SettingsInkShot)
local InkShotLayout = require(Menus.Model.InkShotLayout)

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("SettingsScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "InkShot" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_InkShot") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

type World = { App: any, Gui: ScreenGui, Screen: any, Values: { [string]: any }, Canvas: Frame, Backs: { number }, Toasts: { string }, Device: { string } }

local function build(device: string?, studio: boolean?): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local ok, clean = SettingsSchema.sanitizeValue(key, value)
		if ok and values[key] ~= clean then
			values[key] = clean
			source.Changed:Fire(key, clean)
		end
	end
	local backs, toasts, current = { 0 }, {}, { device or "KeyboardMouse" }
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return current[1]
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function()
			backs[1] += 1
		end,
		Toast = function(text: string)
			table.insert(toasts, text)
		end,
		Cue = function() end,
		Studio = if studio == nil then true else studio,
	}
	local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsInkShot.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Values = values, Canvas = canvas, Backs = backs, Toasts = toasts, Device = current }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function bridge(world: World, ...: any): any
	return (world.Gui:FindFirstChild("InkShotBridge") :: BindableFunction):Invoke(...)
end

-- open at a fixed clock (the binder's motion only moves with _render(t))
local function openAt(world: World, t0: number)
	world.Screen:Show()
	world.Screen:_stopStepping()
	world.Screen._openAt = t0
	world.Screen._buildAt = t0 + 0.14
	world.Screen._phase = "opening"
	world.Screen:_render(t0 + 2)
end

local function viewOf(world: World, key: string): any
	for _, view in world.Screen._views do
		if view.Shown and (view.Item.Key == key or view.Item.Action == key or view.Item.Label == key) then
			return view
		end
	end
	return nil
end

return function(t: TestKit.Context)
	if template() == nil then
		t.it("has the InkShot template (skipped: not in this place)", function() end)
		return
	end

	t.describe("template", function()
		t.it("binds the InkShot design and marks it bound", function()
			local world = build()
			t.expect(world.Gui:GetAttribute("SettingsBound")).toBe(true)
			t.expect(world.Gui:FindFirstChild("InkShotBridge")).never.toBeNil()
			destroy(world)
		end)
		t.it("keeps every part, runtime ones included, anchored at 0.5, 0.5", function()
			local world = build()
			openAt(world, 100)
			local bad = 0
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					bad += 1
				end
			end
			t.expect(bad).toBe(0)
			destroy(world)
		end)
		t.it("refuses a template that misses a part (the facade falls back)", function()
			local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 57)
			local board = gui:FindFirstChild("Board", true) :: Instance
			(board:FindFirstChild("ResetAllBtn") :: Instance):Destroy()
			local ok = pcall(SettingsInkShot.new, { Settings = SettingsBinding.new({ Changed = Signal.new(), GetValue = function() return nil end, Set = function() end }) } :: any, Instance.new("Frame"), gui, nil)
			t.expect(ok).toBe(false)
			gui:Destroy()
		end)
	end)

	t.describe("GENERAL rows", function()
		t.it("lists the settings in the plan's order on keyboard + mouse in Studio", function()
			local world = build("KeyboardMouse", true)
			local rows = bridge(world, "State").Rows
			-- (2026-11-06) no CameraView: Unlisted while CameraConfig.FirstPerson.ForceInMatch (matches are first person only)
			t.expect(rows).toEqual({
				"GAMEPLAY", "MouseSensitivity", "AimSensitivity", "FieldOfView", "AimFovScale", "ToggleAim",
				"InvertY", "ToggleSquid", "CameraShake", "AUDIO", "MasterVolume", "WeaponsVolume", "MovementVolume",
				"SfxVolume", "MusicVolume", "UiVolume", "GRAPHICS", "GraphicsQuality", "ShowFps", "ColorblindInks",
			})
			destroy(world)
		end)
		-- (2026-11-03, FPS template port) first person is live: the row shows outside Studio too (was hidden 10-11..11-03)
		-- (2026-11-06, matches are first person only) Unlisted while CameraConfig.FirstPerson.ForceInMatch, in and out of Studio
		t.it("does not list Third Person Camera while matches are first person only (ForceInMatch), in or out of Studio", function()
			for _, studio in { false, true } do
				local world = build("KeyboardMouse", studio)
				t.expect(table.find(bridge(world, "State").Rows, "CameraView")).toBeNil()
				destroy(world)
			end
		end)
		t.it("on a controller: aim assist shows, toggle aim hides, Camera Sensitivity edits the controller speed", function()
			local world = build("Gamepad", true)
			local rows = bridge(world, "State").Rows
			t.expect(table.find(rows, "AimAssist")).never.toBeNil()
			t.expect(table.find(rows, "ToggleAim")).toBeNil()
			bridge(world, "Fraction", "MouseSensitivity", 1)
			t.expect(world.Values.GamepadSensitivity).toBe(3)
			t.expect(world.Values.MouseSensitivity).toBe(1)
			destroy(world)
		end)
		t.it("re-flows when the device changes", function()
			local world = build("KeyboardMouse", true)
			world.Device[1] = "Touch"
			world.App.DeviceChanged:Fire()
			t.expect(table.find(bridge(world, "State").Rows, "AimAssist")).never.toBeNil()
			destroy(world)
		end)
	end)

	t.describe("controls", function()
		t.it("sliders set the value from their track (ends = min / max)", function()
			local world = build()
			t.expect(bridge(world, "Fraction", "FieldOfView", 1)).toBe(100)
			t.expect(bridge(world, "Fraction", "FieldOfView", 0)).toBe(65)
			t.expect(bridge(world, "Fraction", "MasterVolume", 0.5)).toBe(0.5)
			destroy(world)
		end)
		t.it("keeps the knob inside the track at both ends", function()
			local world = build()
			openAt(world, 50)
			bridge(world, "Fraction", "FieldOfView", 1)
			world.Screen:_render(os.clock() + 1)
			local view = viewOf(world, "FieldOfView")
			local knob = view.Knob :: GuiObject
			local share = knob.Size.X.Scale
			t.expect(knob.Position.X.Scale <= 1 - share / 2 + 1e-3).toBe(true)
			bridge(world, "Fraction", "FieldOfView", 0)
			world.Screen:_render(os.clock() + 1)
			t.expect(knob.Position.X.Scale >= share / 2 - 1e-3).toBe(true)
			destroy(world)
		end)
		-- (2026-11-06) Third Person Camera is not listed while ForceInMatch: a pick on it does nothing (the value stays)
		t.it("OFF / ON pick the value (Third Person Camera: not listed while ForceInMatch, a pick does nothing)", function()
			local world = build()
			local saved = world.Values.CameraView
			bridge(world, "Pick", "CameraView", "First")
			t.expect(world.Values.CameraView).toBe(saved)
			bridge(world, "Pick", "ToggleAim", true)
			t.expect(world.Values.ToggleAim).toBe(true)
			destroy(world)
		end)
		t.it("Quality pills pick the graphics setting", function()
			local world = build()
			bridge(world, "Pick", "GraphicsQuality", "High")
			t.expect(world.Values.GraphicsQuality).toBe("High")
			destroy(world)
		end)
		t.it("left / right adjust the focused row", function()
			local world = build()
			local view = viewOf(world, "FieldOfView")
			world.Screen:HandleAdjust(view.Hit, 1)
			t.expect(world.Values.FieldOfView).toBe(83)
			local toggle = viewOf(world, "InvertY")
			world.Screen:HandleAdjust(toggle.Hit, 1)
			t.expect(world.Values.InvertY).toBe(true)
			destroy(world)
		end)
	end)

	t.describe("resets", function()
		t.it("RESET puts the row in the info panel back to its default", function()
			local world = build()
			bridge(world, "Fraction", "FieldOfView", 1)
			bridge(world, "Focus", "FieldOfView")
			bridge(world, "Press", "Reset")
			t.expect(world.Values.FieldOfView).toBe(82)
			destroy(world)
		end)
		t.it("RESET ALL asks SURE? first, then resets the tab and toasts once", function()
			local world = build()
			bridge(world, "Pick", "ToggleAim", true)
			bridge(world, "Fraction", "MusicVolume", 0)
			bridge(world, "Press", "ResetAll")
			t.expect(bridge(world, "State").Armed).toBe(true)
			t.expect(world.Values.ToggleAim).toBe(true)
			bridge(world, "Press", "ResetAll")
			task.wait(0.8) -- the rows reset 30 ms apart (the wave)
			t.expect(world.Values.ToggleAim).toBe(false)
			t.expect(world.Values.MusicVolume).toBe(0.6)
			t.expect(#world.Toasts).toBe(1)
			destroy(world)
		end)
	end)

	t.describe("tabs", function()
		t.it("CROSSHAIR lists size, colour and stroke rows", function()
			local world = build()
			openAt(world, 10)
			bridge(world, "Tab", 2)
			world.Screen:_render(os.clock() + 1)
			local rows = bridge(world, "State").Rows
			t.expect(rows).toEqual({ "SIZE", "CrosshairDot", "CrosshairWidth", "CrosshairLength", "COLOR", "CrosshairR", "CrosshairG", "CrosshairB", "STROKE", "CrosshairOutline", "CrosshairOutlineT" })
			t.expect(bridge(world, "Fraction", "CrosshairLength", 0.5)).toBe(15)
			destroy(world)
		end)
		t.it("CONTROLS lists a key row per action, grouped", function()
			local world = build()
			openAt(world, 10)
			bridge(world, "Tab", 3)
			world.Screen:_render(os.clock() + 1)
			local rows = bridge(world, "State").Rows
			t.expect(rows[1]).toBe("COMBAT")
			local binds = 0
			for _, view in world.Screen._views do
				if view.Shown and view.Kind == "Bind" then
					binds += 1
				end
			end
			t.expect(binds >= 18).toBe(true)
			destroy(world)
		end)
		t.it("CREDITS lists the team and the INKWAVE licence notice", function()
			local world = build()
			openAt(world, 10)
			bridge(world, "Tab", 4)
			world.Screen:_render(os.clock() + 1)
			local rows = bridge(world, "State").Rows
			t.expect(table.find(rows, "LICENSES")).never.toBeNil()
			t.expect(table.find(rows, InkShotLayout.MIT_NOTICE)).never.toBeNil()
			destroy(world)
		end)
		t.it("Q / E (HandleTab) wrap around the four tabs", function()
			local world = build()
			openAt(world, 10)
			world.Screen:HandleTab(-1)
			t.expect(bridge(world, "State").Tab).toBe(4)
			destroy(world)
		end)
	end)

	t.describe("motion", function()
		t.it("opening drops the list down row by row", function()
			local world = build()
			world.Screen:Show()
			world.Screen:_stopStepping()
			world.Screen._openAt = 0
			world.Screen._buildAt = 0.14
			world.Screen._phase = "opening"
			local first, second = viewOf(world, "GAMEPLAY"), viewOf(world, "MouseSensitivity")
			world.Screen:_render(0.15)
			local h1, h2 = first.Slot.Size.Y.Scale, second.Slot.Size.Y.Scale
			t.expect(h1 > h2).toBe(true) -- the first row unrolls before the second
			world.Screen:_render(2)
			t.expect(math.abs(second.Slot.Size.Y.Scale - second.FullH / 682.56) < 1e-3).toBe(true)
			destroy(world)
		end)
		t.it("closing folds the list up and calls nothing but Back on the X", function()
			local world = build()
			openAt(world, 0)
			bridge(world, "Press", "Close")
			t.expect(world.Backs[1]).toBe(1)
			world.Screen:Hide()
			world.Screen:_render(world.Screen._closeAt + 0.6)
			local view = viewOf(world, "GAMEPLAY")
			t.expect(view.Slot.Size.Y.Scale < 0.01).toBe(true)
			destroy(world)
		end)
	end)

	t.describe("no dead buttons", function()
		t.it("every button in the screen has a job", function()
			local world = build()
			openAt(world, 0)
			local known: { [Instance]: boolean } = {}
			local screen = world.Screen
			for _, button in screen._tabs do
				known[button] = true
			end
			known[screen._close] = true
			known[screen._reset] = true
			known[screen._resetAllBtn] = true
			for _, view in screen._views do
				if view.Hit ~= nil then
					known[view.Hit] = true
				end
				for _, pill in view.Pills or {} do
					known[pill.Button] = true
				end
				for _, box in view.Boxes or {} do
					known[box.Button] = true
				end
			end
			local dead = {}
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiButton") and not known[d] and d.Name ~= "UiFxHitArea" and d.Visible then
					local hidden = false
					local a = d.Parent
					while a ~= nil and a ~= world.Gui do
						if a:IsA("GuiObject") and not a.Visible then
							hidden = true
						end
						a = a.Parent
					end
					if not hidden then
						table.insert(dead, d:GetFullName())
					end
				end
			end
			t.expect(dead).toEqual({})
			destroy(world)
		end)
	end)
end
