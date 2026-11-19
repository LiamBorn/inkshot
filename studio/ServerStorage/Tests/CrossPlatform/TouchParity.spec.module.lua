--!strict
-- Touch feeds InputController's own state machine (InputProcessor) through the virtual API, so the
-- gameplay rules are the keyboard/mouse ones: the same action stream, ToggleSquid, the Map context
-- blocking fire and sub, move vectors and look deltas. The router is wired exactly as
-- MobileController wires it (SetVirtualAction / SetVirtualMove / AddVirtualLook with lookPixels).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InputProcessor = require(Controllers.InputController.InputProcessor)
local HudLayout = require(Controllers.UIController.Layout)
local TouchLayout = require(Controllers.MobileController.TouchLayout)
local TouchMath = require(Controllers.MobileController.TouchMath)
local TouchRouter = require(Controllers.MobileController.TouchRouter)

type Processor = InputProcessor.InputProcessor

local KEYBOARD = Enum.UserInputType.Keyboard
local UNKNOWN = Enum.KeyCode.Unknown
local PHONE = Vector2.new(844, 390)

local function newProcessor(toggleSquid: boolean?): (Processor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "Touch")
	if toggleSquid then
		processor:SetSettings({
			MouseSensitivity = 1,
			GamepadSensitivity = 1,
			TouchSensitivity = 1,
			InvertY = false,
			ToggleSquid = true,
		}, 0)
	end
	return processor, events
end

-- A router wired to a processor the way MobileController wires it to InputController.
local function touchRig(toggleSquid: boolean?): (TouchRouter.TouchRouter, Processor, { string }, TouchLayout.Layout)
	local processor, events = newProcessor(toggleSquid)
	local look = TouchConfig.Look
	local router = TouchRouter.new({
		SetAction = function(action: string, down: boolean)
			processor:SetVirtualAction(action, down, 0)
		end,
		SetMove = function(vector: Vector2)
			processor:SetVirtualMove(vector)
		end,
		AddLook = function(pixels: Vector2)
			processor:AddVirtualLook(
				TouchMath.lookPixels(pixels, look.DegreesPerPixel, look.PitchScale, InputConfig.Touch.DegreesPerPixel)
			)
		end,
	})
	local layout = TouchLayout.compute(PHONE, { HudScale = HudLayout.computeScale(PHONE, true), TopInset = 0 })
	router:SetLayout(layout)
	router:SetMode("Full")
	return router, processor, events, layout
end

local function tap(router: TouchRouter.TouchRouter, id: string, position: Vector2)
	router:Began(id, position)
	router:Ended(id, position)
end

local function key(processor: Processor, keyCode: Enum.KeyCode, down: boolean)
	processor:HandleButton(KEYBOARD, keyCode, down, 0)
end

local function mouse(processor: Processor, inputType: Enum.UserInputType, down: boolean)
	processor:HandleButton(inputType, UNKNOWN, down, 0)
end

return function(t: TestKit.Context)
	t.it("produces the keyboard/mouse action stream from the touch buttons", function()
		local router, _, touchEvents, layout = touchRig()
		local buttons = layout.Buttons
		router:Began("fire", buttons.Fire.Center)
		router:Ended("fire", buttons.Fire.Center)
		router:Began("squid", buttons.Squid.Center)
		router:Ended("squid", buttons.Squid.Center)
		tap(router, "jump", buttons.Jump.Center)
		router:Began("bomb", buttons.SubWeapon.Center)
		router:Moved("bomb", buttons.SubWeapon.Center + Vector2.new(-40, -20)) -- aim, then throw
		router:Ended("bomb", buttons.SubWeapon.Center + Vector2.new(-40, -20))
		tap(router, "special", buttons.Special.Center)

		local keyboard, keyEvents = newProcessor()
		mouse(keyboard, Enum.UserInputType.MouseButton1, true)
		mouse(keyboard, Enum.UserInputType.MouseButton1, false)
		key(keyboard, Enum.KeyCode.LeftShift, true)
		key(keyboard, Enum.KeyCode.LeftShift, false)
		key(keyboard, Enum.KeyCode.Space, true)
		key(keyboard, Enum.KeyCode.Space, false)
		key(keyboard, Enum.KeyCode.G, true) -- 2026-10-07: the grenade moved to G
		key(keyboard, Enum.KeyCode.G, false)
		-- (2026-10-14, GameplayNew) the Special's Q (F is the quick melee's now); (2026-10-16, GameplayHUDNew) X
		local specialKey = if InputConfig.HudNew then Enum.KeyCode.X else Enum.KeyCode.Q
		key(keyboard, specialKey, true)
		key(keyboard, specialKey, false)

		t.expect(touchEvents).toEqual(keyEvents)
		t.expect(touchEvents).toEqual({
			"+Fire",
			"-Fire",
			"+Squid",
			"-Squid",
			"+Jump",
			"-Jump",
			"+SubWeapon",
			"-SubWeapon",
			"+Special",
			"-Special",
		})
	end)

	t.it("turns SQUID into a toggle with the ToggleSquid setting, like Shift", function()
		local router, processor, touchEvents, layout = touchRig(true)
		local squid = layout.Buttons.Squid.Center
		tap(router, "s1", squid)
		t.expect(processor:IsDown("Squid")).toBe(true)
		tap(router, "s2", squid)
		t.expect(processor:IsDown("Squid")).toBe(false)

		local keyboard, keyEvents = newProcessor(true)
		key(keyboard, Enum.KeyCode.LeftShift, true)
		key(keyboard, Enum.KeyCode.LeftShift, false)
		key(keyboard, Enum.KeyCode.LeftShift, true)
		key(keyboard, Enum.KeyCode.LeftShift, false)
		t.expect(touchEvents).toEqual(keyEvents)
		t.expect(touchEvents).toEqual({ "+Squid", "-Squid" })
	end)

	t.it("lets the open map block FIRE and BOMB but not JUMP, like holding M", function()
		local router, _, touchEvents, layout = touchRig()
		local mapCenter = (layout.Map.Min + layout.Map.Max) / 2
		tap(router, "map", mapCenter) -- toggle open
		tap(router, "fire", layout.Buttons.Fire.Center)
		tap(router, "bomb", layout.Buttons.SubWeapon.Center)
		tap(router, "jump", layout.Buttons.Jump.Center)
		tap(router, "map", mapCenter) -- toggle closed

		local keyboard, keyEvents = newProcessor()
		key(keyboard, Enum.KeyCode.M, true)
		mouse(keyboard, Enum.UserInputType.MouseButton1, true)
		mouse(keyboard, Enum.UserInputType.MouseButton1, false)
		key(keyboard, Enum.KeyCode.G, true)
		key(keyboard, Enum.KeyCode.G, false)
		key(keyboard, Enum.KeyCode.Space, true)
		key(keyboard, Enum.KeyCode.Space, false)
		-- (2026-10-16, Teleporting D2) held 1 s: a peek, closed on the release (a tap would latch the map open)
		keyboard:HandleButton(KEYBOARD, Enum.KeyCode.M, false, 1)

		t.expect(touchEvents).toEqual(keyEvents)
		t.expect(touchEvents).toEqual({ "+Map", "+Jump", "-Jump", "-Map" })
	end)

	t.it("toggles the zoom with taps on ZOOM, like left-stick clicks; RMB holds it (2026-10-07)", function()
		local router, processor, touchEvents, layout = touchRig()
		local zoom = layout.Buttons.Zoom.Center
		tap(router, "z1", zoom)
		t.expect(processor:IsDown("Zoom")).toBe(true) -- the finger lifted: still zoomed
		tap(router, "z2", zoom)
		t.expect(processor:IsDown("Zoom")).toBe(false)

		local pad, padEvents = newProcessor()
		for _ = 1, 2 do
			pad:HandleButton(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL3, true, 0)
			pad:HandleButton(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL3, false, 0)
		end
		t.expect(touchEvents).toEqual(padEvents)
		t.expect(touchEvents).toEqual({ "+Zoom", "-Zoom" })

		local keyboard, keyEvents = newProcessor()
		mouse(keyboard, Enum.UserInputType.MouseButton2, true)
		t.expect(keyboard:IsDown("Zoom")).toBe(true)
		mouse(keyboard, Enum.UserInputType.MouseButton2, false)
		t.expect(keyEvents).toEqual({ "+Zoom", "-Zoom" })
	end)

	t.it("moves with the stick and looks with drags through the processor", function()
		local router, processor, _, layout = touchRig()
		local down = Vector2.new(150, 250)
		router:Began("stick", down)
		router:Moved("stick", down + Vector2.new(0, -layout.StickRadius))
		t.expect(processor:GetMoveVector()).toBeCloseTo(Vector2.new(0, 1), 1e-5)
		router:Began("look", Vector2.new(600, 120))
		router:Moved("look", Vector2.new(650, 120))
		t.expect(processor:ConsumeLookDelta().X).toBeCloseTo(-math.rad(50 * TouchConfig.Look.DegreesPerPixel), 1e-5)
		router:Ended("stick", down + Vector2.new(0, -layout.StickRadius))
		t.expect(processor:GetMoveVector()).toEqual(Vector2.zero)
	end)

	t.it("stops everything when the router hides (menus, locked phases)", function()
		local router, processor, touchEvents, layout = touchRig()
		router:Began("fire", layout.Buttons.Fire.Center)
		router:Began("stick", Vector2.new(150, 250))
		router:Moved("stick", Vector2.new(150, 250 - layout.StickRadius))
		router:SetMode("Hidden")
		t.expect(processor:IsDown("Fire")).toBe(false)
		t.expect(processor:GetMoveVector()).toEqual(Vector2.zero)
		t.expect(touchEvents).toEqual({ "+Fire", "-Fire" })
	end)
end
