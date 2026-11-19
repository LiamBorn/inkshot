--!strict
-- (2026-10-10, user request: the Figma "Settings" screen made live) Menus/Screens/SettingsDesigner on a
-- script-free copy of the authored StarterGui.UI.SettingsScreen (Edit mode; nothing is shown): the template
-- contract it reads, one row per settings option in its tab (the new Camera view row included: 3RD PERSON /
-- 1ST PERSON pills), sliders / toggles / choices editing the source through SettingsBinding, tabs and the
-- selected look, RESET, Back, gamepad links, centre anchors, and the facade's classic fallback without a player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local Kit = require(Menus.Kit)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsDesigner = require(Menus.Screens.SettingsDesigner)
local SettingsFacade = require(Menus.Screens.Settings)
local SettingsLayout = require(Menus.Model.SettingsLayout)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)

local SCREEN = (Keys.UiScreens :: any).SettingsScreen or "SettingsScreen"

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild(Keys.Instances.StarterUi) or ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
	local gui = if folder ~= nil then folder:FindFirstChild(SCREEN) else nil
	-- (2026-10-15) once the InkShot design is live, SettingsDesigner (the rollback) is tested on the parked template
	-- (2026-11-02, FinalSettings go-live) and the same once any designed template (InkShot, Final, ...) is live
	if gui ~= nil and gui:GetAttribute("Design") ~= nil then
		local drafts = folder:FindFirstChild("Drafts")
		gui = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Pre_InkShot") else nil
	end
	return if gui ~= nil and gui:IsA("ScreenGui") then gui else nil
end

local function fakeSource(): any
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new(), Values = values }
	function source.GetValue(_self: any, key: string): any
		if not SettingsSchema.isKey(key) then
			error("unknown setting " .. key)
		end
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local ok, clean, reason = SettingsSchema.sanitizeValue(key, value)
		if not ok then
			error(tostring(reason))
		end
		if values[key] ~= clean then
			values[key] = clean
			source.Changed:Fire(key, clean)
		end
	end
	return source
end

type World = { App: any, Gui: ScreenGui, Screen: any, Source: any, Canvas: Frame, Backs: { number }, Toasts: { string } }

local function build(device: string?): World
	local authored = template() :: ScreenGui
	local gui = ScreenCloner.CloneScreen(authored, nil, 57)
	local source = fakeSource()
	local backs = { 0 }
	local toasts: { string } = {}
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return device or "KeyboardMouse"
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
	}
	local canvas = Instance.new("Frame")
	local screen = SettingsDesigner.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Source = source, Canvas = canvas, Backs = backs, Toasts = toasts }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function rowCount(): number
	local count = 0
	for _, group in SettingsLayout.Groups do
		count += #group.Rows
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("SettingsScreen template", function()
		t.it("is a registered designer screen with tabs per settings group, row slots, RESET and a close button", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			t.expect((Keys.UiScreens :: any).SettingsScreen).toBe("SettingsScreen")
			local screen = gui:FindFirstChild("Screen") :: Instance
			for _, group in SettingsLayout.Groups do
				local tab = screen:FindFirstChild("Tabs") and (screen :: any).Tabs:FindFirstChild(group.Id .. "Btn")
				t.expect(tab ~= nil and tab:IsA("GuiButton")).toBe(true)
			end
			t.expect((screen :: any).CloseBtn:IsA("GuiButton")).toBe(true)
			t.expect((screen :: any).List.ResetBtn:IsA("GuiButton")).toBe(true)
			for index = 1, 4 do
				t.expect((screen :: any).List:FindFirstChild("Row" .. index)).never.toBeNil()
			end
			for _, path in { "Card.Face.Title.Text", "Card.Face.Description", "Card.Slider.Bar.Track.Fill", "Card.Slider.Bar.Knob", "Card.Slider.Value.Text" } do
				local current: Instance? = (screen :: any).List.Row1
				for part in string.gmatch(path, "[^%.]+") do
					current = if current ~= nil then current:FindFirstChild(part) else nil
				end
				t.expect(current).never.toBeNil()
			end
		end)
	end)

	t.describe("SettingsDesigner", function()
		t.it("builds one row per settings option, all anchored at their centre", function()
			local world = build()
			local screen = world.Screen
			for key, field in SettingsConfig.Fields do
				if field.Hidden == true then
					t.expect(screen:GetRow(key)).toBeNil()
				else
					t.expect(screen:GetRow(key)).never.toBeNil()
				end
			end
			local list = (world.Gui :: any).Screen.List
			local rows = 0
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") and child ~= list.ResetBtn then
					rows += 1
				end
			end
			t.expect(rows).toBe(rowCount()) -- the authored Row1-4 slots were replaced
			local off = {}
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
			destroy(world)
		end)

		-- (2026-11-06) the row is still built (its pills work for the rollback) but not listed while ForceInMatch
		t.it("shows the Camera view row as 3RD PERSON / 1ST PERSON pills that switch the setting", function()
			local world = build()
			local view = world.Screen:GetRow("CameraView")
			t.expect(view.GroupId).toBe("Camera")
			t.expect(#view.Options).toBe(2)
			t.expect(view.Options[1].Value).toBe("Third")
			t.expect(view.Options[2].Value).toBe("First")
			t.expect(view.Options[1].Normal.Title.Text.Text).toBe("3RD PERSON")
			t.expect(view.Options[2].Normal.Title.Text.Text).toBe("1ST PERSON")
			t.expect(view.Options[1].Selected.Visible).toBe(true) -- default: third person
			t.expect(view.Options[2].Selected.Visible).toBe(false)
			t.expect(Kit.activate(view.Hit)).toBe(true) -- a click on the row cycles
			t.expect(world.Source.Values.CameraView).toBe("First")
			t.expect(view.Options[2].Selected.Visible).toBe(true)
			t.expect(view.Options[1].Normal.Visible).toBe(true)
			t.expect(world.Screen:HandleAdjust(view.Hit, -1)).toBe(true)
			t.expect(world.Source.Values.CameraView).toBe("Third")
			t.expect(view.Value.Visible).toBe(false) -- the pills show the value
			destroy(world)
		end)

		t.it("edits sliders and toggles through the binding and paints them", function()
			local world = build()
			local fov = world.Screen:GetRow("FieldOfView")
			t.expect(world.Screen:HandleAdjust(fov.Hit, 1)).toBe(true)
			t.expect(world.Source.Values.FieldOfView).toBe(83)
			t.expect(fov.Value.Text.Text).toBe(SettingsLayout.format(fov.Row, 83))
			local fraction = SettingsLayout.fraction(fov.Row, 83)
			t.expect(fov.Fill.Size.X.Scale).toBeCloseTo(fraction, 1e-6)
			t.expect(fov.Knob.Position.X.Scale).toBeCloseTo(fraction, 1e-6)
			local invert = world.Screen:GetRow("InvertY")
			t.expect(invert.Options[1].Normal.Title.Text.Text).toBe("OFF")
			t.expect(Kit.activate(invert.Hit)).toBe(true)
			t.expect(world.Source.Values.InvertY).toBe(true)
			t.expect(invert.Options[2].Selected.Visible).toBe(true)
			world.Source:Set("MasterVolume", 0.3) -- an outside change (profile sync) repaints
			local master = world.Screen:GetRow("MasterVolume")
			t.expect(master.Value.Text.Text).toBe("30%")
			destroy(world)
		end)

		t.it("switches tabs with the selected look, links the focus and resets the shown tab", function()
			local world = build("Gamepad")
			local screen = world.Screen
			t.expect(screen:GetActiveGroup()).toBe("Controls")
			t.expect(screen:GetRow("MouseSensitivity").Root.Visible).toBe(true)
			t.expect(screen:GetRow("FieldOfView").Root.Visible).toBe(false)
			local tabs = (world.Gui :: any).Screen.Tabs
			t.expect(tabs.ControlsBtn.SelectedFace.Visible).toBe(true)
			t.expect(tabs.ControlsBtn.Face.Visible).toBe(false)
			t.expect(tabs.CameraBtn.Face.Visible).toBe(true)
			t.expect(tabs.CameraBtn.Face.Title.Text.Text).toBe("Camera") -- the tab keeps its authored words
			t.expect(screen:HandleTab(1)).toBe(true)
			t.expect(screen:GetActiveGroup()).toBe("Camera")
			t.expect(tabs.CameraBtn.SelectedFace.Visible).toBe(true)
			t.expect(screen:GetRow("FieldOfView").Root.Visible).toBe(true)
			-- (2026-11-06) Camera view is not listed while CameraConfig.FirstPerson.ForceInMatch: FIELD OF VIEW is the first row
			t.expect(screen:DefaultFocus()).toBe(screen:GetRow("FieldOfView").Hit)
			t.expect(screen:GetRow("FieldOfView").Hit.NextSelectionUp).toBe(tabs.CameraBtn)
			t.expect(tabs.CameraBtn.NextSelectionDown).toBe(screen:GetRow("FieldOfView").Hit)
			world.Source:Set("FieldOfView", 95)
			t.expect(Kit.activate((world.Gui :: any).Screen.List.ResetBtn)).toBe(true)
			t.expect(world.Source.Values.FieldOfView).toBe(SettingsConfig.Fields.FieldOfView.Default)
			t.expect(world.Toasts[1]).toBe("Defaults restored")
			t.expect(Kit.activate((world.Gui :: any).Screen.CloseBtn)).toBe(true)
			t.expect(world.Backs[1]).toBe(1)
			screen:HandleTab(-1)
			screen:HandleTab(-1)
			t.expect(screen:GetActiveGroup()).toBe("Accessibility") -- wraps around
			destroy(world)
		end)

		t.it("marks rows for another device and binds a clone only once", function()
			local world = build("Gamepad")
			t.expect(string.find(world.Screen:GetRow("MouseSensitivity").Description.Text, "MOUSE ONLY", 1, true)).toBe(1)
			t.expect(string.find(world.Screen:GetRow("GamepadSensitivity").Description.Text, "ONLY", 1, true)).toBeNil()
			t.expect(function()
				SettingsDesigner.new(world.App, world.Canvas, world.Gui, nil)
			end).toThrow()
			destroy(world)
		end)
	end)

	t.describe("Settings facade", function()
		t.it("uses the classic screen where the designer screen is not bound (no local player here)", function()
			local app: any = {
				Settings = SettingsBinding.new(fakeSource()),
				DeviceChanged = Signal.new(),
				GetDevice = function()
					return "KeyboardMouse"
				end,
				GetPadStyle = function()
					return "Xbox"
				end,
				Back = function() end,
				Toast = function() end,
				Cue = function() end,
			}
			local canvas = Instance.new("Frame")
			local screen = SettingsFacade.new(app, canvas)
			t.expect(screen.Id).toBe("Settings")
			t.expect(SettingsFacade.Kind(screen)).toBe("Classic")
			t.expect(screen.Gui).toBeNil()
			screen:Destroy()
			app.Settings:Destroy()
			canvas:Destroy()
		end)
	end)
end
