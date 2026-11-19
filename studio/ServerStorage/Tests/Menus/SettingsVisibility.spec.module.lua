--!strict
-- (2026-10-11, user requests) Settings rows a player cannot use are not listed:
--   * Aim assist: "only for console and Mobile Players. PC-users cannot use this. So it shouldnt appear at all";
--   * Camera view (1st / 3rd person): "should only be visible while in Studio but Not inside the game".
-- SettingsLayout.isRowShown / shownRows, SettingsBinding.ResetGroup's `shown` filter, and both SETTINGS screens
-- (SettingsDesigner on a script-free copy of StarterGui.UI.SettingsScreen, SettingsClassic): the shown rows take the
-- slots in order (no blank slot), follow a device change while open, empty tabs hide and RESET leaves hidden rows alone.
-- Edit mode; nothing is shown.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsClassic = require(Menus.Screens.SettingsClassic)
local SettingsDesigner = require(Menus.Screens.SettingsDesigner)
local SettingsLayout = require(Menus.Model.SettingsLayout)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)

local SCREEN = (Keys.UiScreens :: any).SettingsScreen or "SettingsScreen"
local DEVICES = { "KeyboardMouse", "Gamepad", "Touch" }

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

type State = { Device: string, Studio: boolean? }

local function makeApp(state: State, source: any, groups: { SettingsLayout.Group }?): any
	local toasts: { string } = {}
	return {
		Settings = SettingsBinding.new(source, groups),
		Studio = state.Studio,
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return state.Device
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function() end,
		Toast = function(text: string)
			table.insert(toasts, text)
		end,
		Cue = function() end,
		Toasts = toasts,
	}
end

type World = { App: any, Gui: ScreenGui, Screen: any, Source: any, Canvas: Frame, Slots: { UDim2 }, State: State }

local function designer(state: State, groups: { SettingsLayout.Group }?): World
	local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 57)
	local slots: { UDim2 } = {}
	local list = (gui :: any).Screen.List
	while list:FindFirstChild("Row" .. (#slots + 1)) ~= nil do
		table.insert(slots, list:FindFirstChild("Row" .. (#slots + 1)).Position)
	end
	local source = fakeSource()
	local app = makeApp(state, source, groups)
	local canvas = Instance.new("Frame")
	local screen = SettingsDesigner.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Source = source, Canvas = canvas, Slots = slots, State = state }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

-- The keys of `group`'s rows the designer shows now, in slot order (checked against the slot positions).
local function shownKeys(t: TestKit.Context, world: World, groupId: string): { string }
	local keys: { string } = {}
	local group: SettingsLayout.Group? = nil
	for _, candidate in world.App.Settings.Groups do
		if candidate.Id == groupId then
			group = candidate
		end
	end
	for _, row in (group :: SettingsLayout.Group).Rows do
		local view = world.Screen:GetRow(row.Key)
		if view.Root.Visible then
			table.insert(keys, row.Key)
			if world.Slots[#keys] ~= nil then -- (2026-10-15) tabs can now hold more rows than the design's slots
				t.expect(view.Root.Position).toEqual(world.Slots[#keys]) -- the next slot: no blank one
			end
		end
	end
	return keys
end

return function(t: TestKit.Context)
	t.describe("SettingsLayout row visibility", function()
		t.it("lists Aim assist on a gamepad and on touch only, never for mouse and keyboard", function()
			local row = SettingsLayout.findRow("AimAssist") :: SettingsLayout.Row
			t.expect(row.HideOnOtherDevices).toBe(true)
			t.expect(row.Devices).toEqual({ "Gamepad", "Touch" })
			t.expect(SettingsLayout.isRowShown(row, "KeyboardMouse", true)).toBe(false)
			t.expect(SettingsLayout.isRowShown(row, "Gamepad", true)).toBe(true)
			t.expect(SettingsLayout.isRowShown(row, "Touch", false)).toBe(true)
		end)

		-- (2026-11-03, FPS template port) Camera view is live for everyone (CameraConfig.FirstPerson.StudioOnly false); the
		-- StudioOnly rule itself stays (a Studio-only copy of the row still needs Studio): StudioOnly = true is the rollback
		-- (2026-11-06, matches are first person only) while CameraConfig.FirstPerson.ForceInMatch the row is Unlisted: no
		-- screen lists it, on any device, in or out of Studio; a copy without Unlisted (the rollback) is listed everywhere
		t.it("does not list Camera view while ForceInMatch; without it (rollback) everywhere; a StudioOnly row still needs Studio", function()
			local row = SettingsLayout.findRow("CameraView") :: SettingsLayout.Row
			t.expect(CameraConfig.FirstPerson.StudioOnly).toBe(false)
			t.expect(CameraConfig.FirstPerson.ForceInMatch).toBe(true)
			t.expect(row.StudioOnly).toBeNil()
			t.expect(row.Unlisted).toBe(true)
			local listed = table.clone(row) :: any
			listed.Unlisted = nil
			local studioOnly = table.clone(listed) :: any
			studioOnly.StudioOnly = true
			for _, device in DEVICES do
				t.expect(SettingsLayout.isRowShown(row, device, true)).toBe(false)
				t.expect(SettingsLayout.isRowShown(row, device, false)).toBe(false)
				t.expect(SettingsLayout.isRowShown(listed, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(listed, device, false)).toBe(true)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, false)).toBe(false)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, nil)).toBe(RunService:IsStudio())
			end
		end)

		-- (2026-11-10, user request; reference/camera_view_setting) the match Camera view (MatchView) is listed on every
		-- device, in and out of Studio, while ForceInMatch and MatchViewChoice; without the choice (the rollback) nowhere
		t.it("lists the match Camera view (MatchView) everywhere while MatchViewChoice", function()
			local row = SettingsLayout.findRow("MatchView") :: SettingsLayout.Row
			t.expect(row).never.toBeNil()
			t.expect(CameraConfig.FirstPerson.MatchViewChoice).toBe(true)
			t.expect(row.Unlisted).toBeNil()
			t.expect(row.Kind).toBe("Choice")
			t.expect(row.Default).toBe("First")
			t.expect(row.Values).toEqual({ "First", "Third" })
			local off = table.clone(row) :: any
			off.Unlisted = true -- what MatchViewChoice = false builds
			for _, device in DEVICES do
				for _, studio in { true, false } do
					t.expect(SettingsLayout.isRowShown(row, device, studio)).toBe(true)
					t.expect(SettingsLayout.isRowShown(off, device, studio)).toBe(false)
				end
			end
		end)

		t.it("keeps every other row on every device, in and out of Studio", function()
			for _, group in SettingsLayout.Groups do
				for _, row in group.Rows do
					if row.Key ~= "AimAssist" and row.Key ~= "CameraView" then
						for _, device in DEVICES do
							t.expect(SettingsLayout.isRowShown(row, device, false)).toBe(true)
						end
					end
				end
				t.expect(#SettingsLayout.shownRows(group, "KeyboardMouse", false)).toBeGreaterThan(0) -- no tab empties
			end
			local controls = SettingsLayout.Groups[1]
			t.expect(controls.Id).toBe("Controls")
			local keys = {}
			for _, row in SettingsLayout.shownRows(controls, "KeyboardMouse", false) do
				table.insert(keys, row.Key)
			end
			-- (2026-10-15) + Aiming sensitivity and Toggle aim (InkShot Settings)
			t.expect(keys).toEqual({ "MouseSensitivity", "GamepadSensitivity", "TouchSensitivity", "AimSensitivity", "ToggleAim" })
		end)
	end)

	t.describe("SettingsBinding.ResetGroup", function()
		t.it("resets only the rows the screen shows: a hidden row keeps its value", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			binding:SetValue("AimAssist", false)
			binding:SetValue("MouseSensitivity", 2)
			local count = binding:ResetGroup("Controls", function(row: SettingsLayout.Row): boolean
				return SettingsLayout.isRowShown(row, "KeyboardMouse", false)
			end)
			t.expect(count).toBe(1)
			t.expect(source.Values.MouseSensitivity).toBe(1)
			t.expect(source.Values.AimAssist).toBe(false)
			t.expect(binding:ResetGroup("Controls")).toBe(1) -- no filter: every row, as before
			t.expect(source.Values.AimAssist).toBe(true)
			binding:Destroy()
		end)
	end)

	t.describe("SettingsDesigner (the live Figma panel)", function()
		t.it("hides Aim assist for mouse and keyboard and closes the gap; it comes back on a gamepad while open", function()
			if template() == nil then
				return
			end
			local world = designer({ Device = "KeyboardMouse", Studio = true })
			t.expect(world.Screen:GetActiveGroup()).toBe("Controls")
			t.expect(world.Screen:GetRow("AimAssist").Root.Visible).toBe(false)
			t.expect(shownKeys(t, world, "Controls")).toEqual({ "MouseSensitivity", "GamepadSensitivity", "TouchSensitivity", "AimSensitivity", "ToggleAim" })
			world.State.Device = "Gamepad"
			world.App.DeviceChanged:Fire()
			t.expect(shownKeys(t, world, "Controls")).toEqual({ "MouseSensitivity", "GamepadSensitivity", "TouchSensitivity", "AimAssist", "AimSensitivity", "ToggleAim" })
			world.State.Device = "Touch"
			world.App.DeviceChanged:Fire()
			t.expect(world.Screen:GetRow("AimAssist").Root.Visible).toBe(true)
			world.State.Device = "KeyboardMouse"
			world.App.DeviceChanged:Fire()
			t.expect(shownKeys(t, world, "Controls")).toEqual({ "MouseSensitivity", "GamepadSensitivity", "TouchSensitivity", "AimSensitivity", "ToggleAim" })
			-- RESET on the mouse leaves the hidden Aim assist alone
			world.Source:Set("AimAssist", false)
			world.Source:Set("MouseSensitivity", 2)
			local Kit = require(Menus.Kit)
			t.expect(Kit.activate((world.Gui :: any).Screen.List.ResetBtn)).toBe(true)
			t.expect(world.Source.Values.MouseSensitivity).toBe(1)
			t.expect(world.Source.Values.AimAssist).toBe(false)
			destroy(world)
		end)

		-- (2026-11-03, FPS template port) first person is live: Camera view shows outside Studio too, takes the first slot,
		-- focus starts on it and RESET puts it back to third person (it was hidden outside Studio 10-11..11-03)
		-- (2026-11-06, matches are first person only) while ForceInMatch Camera view is listed nowhere: FIELD OF VIEW takes
		-- the first slot and the focus, and RESET leaves the unlisted CameraView value alone
		-- (2026-11-10, reference/camera_view_setting) the match Camera view (MatchView) follows FIELD OF VIEW; RESET puts it
		-- back to first person
		t.it("hides Camera view in and out of Studio while ForceInMatch: FIELD OF VIEW takes the first slot, focus, RESET", function()
			if template() == nil then
				return
			end
			local live = designer({ Device = "Gamepad", Studio = false })
			t.expect(live.Screen:HandleTab(1)).toBe(true)
			t.expect(live.Screen:GetActiveGroup()).toBe("Camera")
			t.expect(live.Screen:GetRow("CameraView").Root.Visible).toBe(false)
			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
			local tabs = (live.Gui :: any).Screen.Tabs
			t.expect(live.Screen:DefaultFocus()).toBe(live.Screen:GetRow("FieldOfView").Hit)
			t.expect(live.Screen:GetRow("FieldOfView").Hit.NextSelectionUp).toBe(tabs.CameraBtn)
			t.expect(tabs.CameraBtn.NextSelectionDown).toBe(live.Screen:GetRow("FieldOfView").Hit)
			live.Source:Set("CameraView", "First")
			live.Source:Set("FieldOfView", 95)
			live.Source:Set("MatchView", "Third")
			local Kit = require(Menus.Kit)
			t.expect(Kit.activate((live.Gui :: any).Screen.List.ResetBtn)).toBe(true)
			t.expect(live.Source.Values.FieldOfView).toBe(82)
			t.expect(live.Source.Values.MatchView).toBe("First") -- (2026-11-10) a shown row: back to first person
			t.expect(live.Source.Values.CameraView).toBe("First") -- a row nobody sees is not reset
			destroy(live)
			local studio = designer({ Device = "Gamepad", Studio = true })
			studio.Screen:HandleTab(1)
			t.expect(shownKeys(t, studio, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
			destroy(studio)
		end)

		t.it("hides a tab with no rows for the device and Q / E skip it", function()
			if template() == nil then
				return
			end
			local groups: { SettingsLayout.Group } = {}
			for _, group in SettingsLayout.Groups do
				if group.Id == "Camera" then
					-- (2026-11-03) Camera view is live now: a Studio-only copy of it empties the tab outside Studio
					local hidden = table.clone(SettingsLayout.findRow("CameraView") :: SettingsLayout.Row) :: any
					hidden.StudioOnly = true
					hidden.Unlisted = nil -- (2026-11-06) the StudioOnly rule alone, not ForceInMatch's Unlisted
					table.insert(groups, { Id = group.Id, Label = group.Label, Icon = group.Icon, Rows = { hidden } })
				else
					table.insert(groups, group)
				end
			end
			local world = designer({ Device = "KeyboardMouse", Studio = false }, groups)
			local tabs = (world.Gui :: any).Screen.Tabs
			t.expect(tabs.CameraBtn.Visible).toBe(false)
			t.expect(tabs.ControlsBtn.Visible).toBe(true)
			world.Screen:HandleTab(1)
			t.expect(world.Screen:GetActiveGroup()).toBe("Audio") -- Camera skipped
			world.Screen:HandleTab(-1)
			t.expect(world.Screen:GetActiveGroup()).toBe("Controls")
			destroy(world)
		end)
	end)

	t.describe("SettingsClassic (the fallback panel)", function()
		t.it("hides the same rows and follows a device change", function()
			local source = fakeSource()
			local state: State = { Device = "KeyboardMouse", Studio = false }
			local app = makeApp(state, source)
			local canvas = Instance.new("Frame")
			local screen: any = SettingsClassic.new(app, canvas)
			local root = screen.Root :: Instance
			local function row(key: string): GuiObject
				return root:FindFirstChild(key, true) :: GuiObject
			end
			t.expect(row("MouseSensitivity").Visible).toBe(true)
			t.expect(row("AimAssist").Visible).toBe(false)
			state.Device = "Gamepad"
			app.DeviceChanged:Fire()
			t.expect(row("AimAssist").Visible).toBe(true)
			t.expect(screen:DefaultFocus()).toBe(row("MouseSensitivity"))
			screen:HandleTab(1)
			-- (2026-11-06) Camera view is Unlisted while ForceInMatch (it was listed for everyone 11-03..11-06): FIELD OF VIEW leads
			t.expect(row("CameraView").Visible).toBe(false)
			t.expect(row("FieldOfView").Visible).toBe(true)
			t.expect(screen:DefaultFocus()).toBe(row("FieldOfView"))
			screen:Destroy()
			app.Settings:Destroy()
			canvas:Destroy()
		end)
	end)
end
