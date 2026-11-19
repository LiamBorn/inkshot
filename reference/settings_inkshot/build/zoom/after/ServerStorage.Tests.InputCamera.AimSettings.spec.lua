--!strict
--[[
	AimSettings (2026-10-15, InkShot Settings build, settings-zoom; reference/settings_inkshot/build/zoom/CHANGES.md):
	Aiming Sensitivity, Aiming FOV Scale and Toggle Aim. The maths (WeaponController.AimSettings, Zoom.ScaleKick, the
	client weapon's camera effects with a scale), the rollback switch (AimSettingsEnabled), InputProcessor's right-click
	latch with settings.ToggleAim, and the wiring left in WeaponController / InputController (source checks, so an
	InkSync that drops a hunk fails here). At the defaults everything is today's zoom.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)
local Charger = require(ReplicatedStorage.Shared.Weapons.Archetypes.Charger)
local Shooter = require(ReplicatedStorage.Shared.Weapons.Archetypes.Shooter)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Parent.Weapons.Archetypes.Support.FakeClient)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AimSettings = require(Controllers.WeaponController.AimSettings)
local InputProcessor = require(Controllers.InputController.InputProcessor)

type Processor = InputProcessor.InputProcessor

local FIELDS = SettingsConfig.Fields
local AK_ZOOM = assert(WeaponData.Require("InkAK").Zoom)
local SNIPER = WeaponData.Require("InkSniper")
local SNIPER_ZOOM = assert(SNIPER.Zoom)
local PAD = Enum.UserInputType.Gamepad1
local KEYBOARD = Enum.UserInputType.Keyboard
local MOUSE1 = Enum.UserInputType.MouseButton1
local MOUSE2 = Enum.UserInputType.MouseButton2
local UNKNOWN = Enum.KeyCode.Unknown

-- Every gun's zoom block (WeaponConfig Zoom): the kicks the setting scales.
local function zoomBlocks(): { [string]: Zoom.Params }
	local blocks: { [string]: Zoom.Params } = {}
	for _, id in WeaponData.GetIds() do
		local params = Zoom.Params(WeaponData.Require(id))
		if params ~= nil then
			blocks[id] = params
		end
	end
	return blocks
end

local function getter(values: { [string]: any }): (key: string) -> any
	return function(key: string): any
		return values[key]
	end
end

local function defaults(): (key: string) -> any
	return function(key: string): any
		local spec = FIELDS[key]
		return if spec ~= nil then spec.Default else nil
	end
end

local function newProcessor(): (Processor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "KeyboardMouse")
	return processor, events
end

local function setToggleAim(processor: Processor, on: boolean?, now: number)
	processor:SetSettings({
		MouseSensitivity = FIELDS.MouseSensitivity.Default,
		GamepadSensitivity = FIELDS.GamepadSensitivity.Default,
		TouchSensitivity = FIELDS.TouchSensitivity.Default,
		InvertY = FIELDS.InvertY.Default,
		ToggleSquid = FIELDS.ToggleSquid.Default,
		ToggleAim = on,
	}, now)
end

local function rightMouse(processor: Processor, down: boolean, now: number)
	processor:HandleButton(MOUSE2, UNKNOWN, down, now)
end

local function rightClick(processor: Processor, now: number)
	rightMouse(processor, true, now)
	rightMouse(processor, false, now)
end

local function stickClick(processor: Processor, now: number)
	processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, now)
	processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, false, now)
end

return function(t: TestKit.Context)
	t.describe("settings", function()
		t.it("has the three fields with the contract's ranges and today's defaults", function()
			local sensitivity, fovScale, toggleAim = FIELDS.AimSensitivity :: any, FIELDS.AimFovScale :: any, FIELDS.ToggleAim :: any
			t.expect(sensitivity.Kind).toBe("number")
			t.expect(sensitivity.Default).toBe(1)
			t.expect(sensitivity.Min).toBe(0.2)
			t.expect(sensitivity.Max).toBe(3)
			t.expect(fovScale.Kind).toBe("number")
			t.expect(fovScale.Default).toBe(1)
			t.expect(fovScale.Min).toBe(0)
			t.expect(fovScale.Max).toBe(1)
			t.expect(toggleAim.Kind).toBe("boolean")
			t.expect(toggleAim.Default).toBe(false)
		end)

		t.it("keeps the rollback switch on the module (AimSettingsEnabled)", function()
			t.expect(AimSettings.Attribute).toBe("AimSettingsEnabled")
			local live = Controllers.WeaponController.AimSettings:GetAttribute(AimSettings.Attribute)
			t.expect(typeof(live)).toBe("boolean")
		end)
	end)

	t.describe("maths", function()
		t.it("gives today's zoom at the defaults", function()
			local sensitivity, fovScale, toggleAim = AimSettings.Read(defaults(), true)
			t.expect(sensitivity).toBe(1)
			t.expect(fovScale).toBe(1)
			t.expect(toggleAim).toBe(false)
			local count = 0
			for _, params in zoomBlocks() do
				count += 1
				t.expect(AimSettings.ScaleKick(params.FovKick, fovScale)).toBe(params.FovKick)
				local fov, boom = Zoom.CameraEffects(params, fovScale)
				t.expect(fov).toBe(params.FovKick)
				t.expect(boom).toBe(params.Boom)
				local plainFov, plainBoom = Zoom.CameraEffects(params)
				t.expect(plainFov).toBe(params.FovKick)
				t.expect(plainBoom).toBe(params.Boom)
			end
			t.expect(count).toBeGreaterThan(0)
			for _, matched in { 1, 0.42, 0.137 } do
				t.expect(AimSettings.LookScale(matched, sensitivity)).toBe(matched)
			end
		end)

		t.it("scales each gun's zoom kick (0 = no narrowing) and never its boom", function()
			t.expect(Zoom.ScaleKick(-18, 0.5)).toBe(-9)
			for _, params in zoomBlocks() do
				t.expect(AimSettings.ScaleKick(params.FovKick, 0)).toBe(0)
				t.expect(AimSettings.ScaleKick(params.FovKick, 0.25)).toBeCloseTo(params.FovKick * 0.25, 1e-12)
				t.expect(Zoom.ScaleKick(params.FovKick, nil)).toBe(params.FovKick)
				local fov, boom = Zoom.CameraEffects(params, 0)
				t.expect(fov).toBe(0)
				t.expect(boom).toBe(params.Boom)
			end
			-- out of range: clamped to 0..1, NaN = the gun's own kick
			t.expect(Zoom.ScaleKick(-18, -1)).toBe(0)
			t.expect(Zoom.ScaleKick(-18, 2)).toBe(-18)
			t.expect(Zoom.ScaleKick(-18, 0 / 0)).toBe(-18)
		end)

		t.it("multiplies the FOV-matched look speed by the sensitivity", function()
			t.expect(AimSettings.LookScale(0.5, 2)).toBe(1)
			t.expect(AimSettings.LookScale(0.5, 0.2)).toBeCloseTo(0.1, 1e-12)
			t.expect(AimSettings.LookScale(0.5, 3)).toBe(1.5)
			t.expect(AimSettings.LookScale(1, 1)).toBe(1)
			t.expect(AimSettings.LookScale(0.5, -1)).toBe(0) -- never negative
		end)

		t.it("reads clamped settings and falls back to the defaults on bad values", function()
			local s1, f1, a1 = AimSettings.Read(getter({ AimSensitivity = 9, AimFovScale = -2, ToggleAim = true }), true)
			t.expect(s1).toBe(3)
			t.expect(f1).toBe(0)
			t.expect(a1).toBe(true)
			local s2, f2, a2 = AimSettings.Read(getter({ AimSensitivity = "x", AimFovScale = 0 / 0, ToggleAim = "yes" }), true)
			t.expect(s2).toBe(1)
			t.expect(f2).toBe(1)
			t.expect(a2).toBe(false)
			local s3, f3, a3 = AimSettings.Read(getter({ AimSensitivity = 0.2, AimFovScale = 0.35, ToggleAim = false }), true)
			t.expect(s3).toBe(0.2)
			t.expect(f3).toBe(0.35)
			t.expect(a3).toBe(false)
		end)

		t.it("ignores all three while the switch is off", function()
			local s, f, a = AimSettings.Read(getter({ AimSensitivity = 2.5, AimFovScale = 0.3, ToggleAim = true }), false)
			t.expect(s).toBe(1)
			t.expect(f).toBe(1)
			t.expect(a).toBe(false)
			local holder = Instance.new("Folder")
			t.expect(AimSettings.IsEnabled(holder)).toBe(true) -- no attribute: on
			holder:SetAttribute(AimSettings.Attribute, false)
			t.expect(AimSettings.IsEnabled(holder)).toBe(false)
			holder:SetAttribute(AimSettings.Attribute, true)
			t.expect(AimSettings.IsEnabled(holder)).toBe(true)
			holder:Destroy()
		end)
	end)

	t.describe("client weapon (camera only)", function()
		t.it("scales the AK's zoom kick, not its boom or its accuracy", function()
			local h = FakeClient.new(Shooter, "InkAK")
			t.expect((h.Weapon:GetCameraEffects(0.5))).toBeNil() -- not zoomed: nothing to scale
			h.Weapon:SetZoom(true)
			local fov, boom = h.Weapon:GetCameraEffects()
			t.expect(fov).toBe(AK_ZOOM.FovKick) -- no scale: today's
			t.expect(boom).toBe(AK_ZOOM.Boom)
			local full = h.Weapon:GetCameraEffects(1)
			t.expect(full).toBe(AK_ZOOM.FovKick)
			local half, halfBoom = h.Weapon:GetCameraEffects(0.5)
			t.expect(half).toBeCloseTo(AK_ZOOM.FovKick * 0.5, 1e-12)
			t.expect(halfBoom).toBe(AK_ZOOM.Boom)
			local none, noneBoom = h.Weapon:GetCameraEffects(0)
			t.expect(none).toBe(0)
			t.expect(noneBoom).toBe(AK_ZOOM.Boom)
			FakeClient.Run(h, AK_ZOOM.InTime + 0.05)
			t.expect(h.Weapon:GetZoom()).toBe(1)
			t.expect(h.Weapon:GetZoomSpreadScale()).toBeCloseTo(AK_ZOOM.SpreadScale, 1e-12) -- accuracy unchanged
		end)

		t.it("leaves a charging sniper's charge zoom alone at Aiming FOV Scale 0", function()
			local h = FakeClient.new(Charger, "InkSniper")
			h.Weapon:SetZoom(true)
			t.expect((h.Weapon:GetCameraEffects(1))).toBe(SNIPER_ZOOM.FovKick)
			local scoped = h.Weapon:GetCameraEffects(0)
			t.expect(scoped).toBeGreaterThanOrEqual(0) -- the scope's kick is gone
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, 1)
			t.expect((h.Weapon:GetCameraEffects(0))).toBe((SNIPER.Charger :: any).FovKickFull)
			t.expect((h.Weapon:GetCameraEffects(1))).toBe(SNIPER_ZOOM.FovKick)
		end)
	end)

	t.describe("Toggle Aim (InputProcessor)", function()
		t.it("off (the default): the right mouse button holds, as today", function()
			for _, case in { { On = nil :: boolean? }, { On = false } } do
				local processor, events = newProcessor()
				setToggleAim(processor, case.On, 0)
				rightMouse(processor, true, 1)
				t.expect(processor:IsDown("Zoom")).toBe(true)
				t.expect(processor:IsLatched("Zoom")).toBe(false)
				rightMouse(processor, false, 2)
				t.expect(processor:IsDown("Zoom")).toBe(false)
				t.expect(events).toEqual({ "+Zoom", "-Zoom" })
			end
		end)

		t.it("on: a right click latches Zoom and the next click releases it", function()
			local processor, events = newProcessor()
			setToggleAim(processor, true, 0)
			rightClick(processor, 1)
			t.expect(processor:IsDown("Zoom")).toBe(true) -- released: still zoomed
			t.expect(processor:IsLatched("Zoom")).toBe(true)
			t.expect(processor:IsPhysicalPress("Zoom")).toBe(true)
			-- a duplicate begin (a second binding of the button) toggles once
			rightMouse(processor, true, 2)
			rightMouse(processor, true, 2)
			rightMouse(processor, false, 3)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(events).toEqual({ "+Zoom", "-Zoom" })
		end)

		t.it("on: the pad and touch still toggle, and a click toggles the same latch", function()
			local processor = newProcessor()
			setToggleAim(processor, true, 0)
			stickClick(processor, 1)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightClick(processor, 2)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			processor:SetVirtualAction("Zoom", true, 3)
			processor:SetVirtualAction("Zoom", false, 3)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightClick(processor, 4)
			t.expect(processor:IsDown("Zoom")).toBe(false)
		end)

		t.it("on: Unlatch (a splat, a respawn, squid form), a menu, the map and ReleaseAll end a clicked zoom", function()
			local processor = newProcessor()
			setToggleAim(processor, true, 0)
			rightClick(processor, 1)
			t.expect(processor:Unlatch("Zoom", 2)).toBe(true) -- WeaponController.syncZoom when it can't zoom
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 3)
			processor:SetContext("Menu", 4)
			processor:SetContext("Gameplay", 5)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 6)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, true, 7) -- the map blocks aiming
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, false, 8)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 9)
			processor:SetControlsLocked(true, 10)
			processor:SetControlsLocked(false, 11)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 12)
			processor:ReleaseAll(13)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 14)
			t.expect(processor:IsDown("Zoom")).toBe(true) -- still works afterwards
		end)

		t.it("switching it ends a clicked zoom; a button held from before ends as the hold it began as", function()
			local processor = newProcessor()
			setToggleAim(processor, true, 0)
			rightClick(processor, 1)
			setToggleAim(processor, false, 2) -- the setting turned off mid-zoom
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(processor:IsLatched("Zoom")).toBe(false)
			-- held, then turned on: the release still lets go (nothing sticks)
			rightMouse(processor, true, 3)
			setToggleAim(processor, true, 4)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightMouse(processor, false, 5)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightClick(processor, 6)
			t.expect(processor:IsDown("Zoom")).toBe(true) -- clicks toggle from now on
			-- clicked on and still pressed, then turned off: the zoom ends and the next press holds
			rightClick(processor, 7)
			rightMouse(processor, true, 8)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			setToggleAim(processor, false, 9)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			rightMouse(processor, false, 10)
			rightMouse(processor, true, 11)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightMouse(processor, false, 12)
			t.expect(processor:IsDown("Zoom")).toBe(false)
		end)

		t.it("on: every other mouse button and key still holds (Fire, Squid)", function()
			local processor = newProcessor()
			setToggleAim(processor, true, 0)
			processor:HandleButton(MOUSE1, UNKNOWN, true, 1)
			t.expect(processor:IsDown("Fire")).toBe(true)
			processor:HandleButton(MOUSE1, UNKNOWN, false, 2)
			t.expect(processor:IsDown("Fire")).toBe(false)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.LeftShift, true, 3)
			t.expect(processor:IsDown("Squid")).toBe(true)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.LeftShift, false, 4)
			t.expect(processor:IsDown("Squid")).toBe(false)
		end)
	end)

	t.describe("wiring", function()
		t.it("WeaponController scales the zoom kick and the look speed through AimSettings", function()
			local source = Controllers.WeaponController.Source
			for _, needle in {
				"require(script.AimSettings)",
				"AimSettings.Current()",
				"current:GetCameraEffects(aimFovScale)",
				"AimSettings.ScaleKick(zoomParams.FovKick, aimFovScale)",
				"AimSettings.LookScale(matched, aimSensitivity)",
			} do
				t.expect(string.find(source, needle, 1, true) ~= nil).toBe(true)
			end
		end)

		t.it("InputController applies Toggle Aim live and on the switch", function()
			local source = Controllers.InputController.Source
			for _, needle in {
				"ToggleAim = true,",
				"AimSettings.Read(",
				"AimSettings.SwitchChanged(applySettings)",
			} do
				t.expect(string.find(source, needle, 1, true) ~= nil).toBe(true)
			end
		end)
	end)
end
