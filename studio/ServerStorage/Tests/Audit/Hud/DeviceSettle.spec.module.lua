--!strict
-- Audit/Hud/DeviceSettle (2026-11-14, audit client_ui_hud#23; DECISIONS_OVERNIGHT Round 6): SettingsFinal.SettleDevice. Off
-- (the default) = today: every device change (mouse <-> pad) lays the rows out again at once. On: the layout follows only
-- once the device has stayed changed for DeviceSettle s: a flicker that ends on the same device rebuilds nothing, a real
-- switch rebuilds once. SettingsFinal on a script-free copy of its template with a fake app (Menus/SettingsFinal's way);
-- rebuilds counted on the instance's _buildPages.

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

type World = { App: any, Gui: ScreenGui, Screen: any, Canvas: Frame, Device: { string }, Builds: { number } }

local function build(): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		values[key] = value
	end
	local current = { "KeyboardMouse" }
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return current[1]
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
	return { App = app, Gui = gui, Screen = screen, Canvas = canvas, Device = current, Builds = builds }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function rowKey(world: World): any
	local rows = (world.Gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke("Rows", 4)
	return rows[4].Key
end

local function flip(world: World, device: string)
	world.Device[1] = device
	world.App.DeviceChanged:Fire()
end

return function(t: TestKit.Context)
	t.describe("the Settings rows and device flicker (audit client_ui_hud#23)", function()
		local function withSwitch(value: boolean, settle: number, body: () -> ())
			local was, wasSettle = SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle
			SettingsFinal.SettleDevice = value
			SettingsFinal.DeviceSettle = settle
			local ok, err = pcall(body)
			SettingsFinal.SettleDevice, SettingsFinal.DeviceSettle = was, wasSettle
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the default, today): a mouse -> pad -> mouse flicker rebuilds the rows twice, at once", function()
			t.expect(SettingsFinal.SettleDevice).toBe(false)
			withSwitch(false, 0.5, function()
				local world = build()
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("AimAssist")
				flip(world, "KeyboardMouse")
				t.expect(world.Builds[1]).toBe(2)
				destroy(world)
			end)
		end)

		t.it("on: a flicker that ends on the same device rebuilds nothing; a real switch rebuilds once, after the settle", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				flip(world, "KeyboardMouse")
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
				t.expect(rowKey(world)).toBe("ToggleAim")
				flip(world, "Gamepad")
				t.expect(rowKey(world)).toBe("ToggleAim") -- not yet: the device has to settle
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(1)
				t.expect(rowKey(world)).toBe("AimAssist")
				destroy(world)
			end)
		end)

		t.it("on: a change pending when the screen goes does nothing after Destroy", function()
			withSwitch(true, 0.2, function()
				local world = build()
				flip(world, "Gamepad")
				destroy(world)
				task.wait(0.35)
				t.expect(world.Builds[1]).toBe(0)
			end)
		end)
	end)
end
