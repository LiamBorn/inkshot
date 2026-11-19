--!strict
-- The pure input mapping layer driven by simulated keyboard/mouse, gamepad and touch input:
-- every device must produce the same abstract actions (CONTRACTS §7, INKWAVE_Movement.md §15).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local InputFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController
local InputBindings = require(InputFolder.InputBindings)
local InputProcessor = require(InputFolder.InputProcessor)

type Processor = InputProcessor.InputProcessor

local KEYBOARD = Enum.UserInputType.Keyboard
local PAD = Enum.UserInputType.Gamepad1
local MOUSE1 = Enum.UserInputType.MouseButton1
local MOUSE2 = Enum.UserInputType.MouseButton2
local UNKNOWN = Enum.KeyCode.Unknown
local MOUSE_RAD = math.rad(InputConfig.Mouse.DegreesPerPixel)
-- (2026-10-16, GameplayHUDNew D8) the Special's key: X (Q with InputConfig's HudNewInput = false, both layouts before)
local SPECIAL_KEY = if InputConfig.HudNew then Enum.KeyCode.X else Enum.KeyCode.Q

local function newProcessor(device: InputBindings.Device?): (Processor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function(newDevice: InputBindings.Device)
			table.insert(events, "device:" .. newDevice)
		end,
		OnMove = function(vector: Vector2)
			table.insert(events, string.format("move:%.2f,%.2f", vector.X, vector.Y))
		end,
	}, device)
	return processor, events
end

local function key(processor: Processor, keyCode: Enum.KeyCode, down: boolean, now: number?)
	processor:HandleButton(KEYBOARD, keyCode, down, now or 0)
end

local function pad(processor: Processor, keyCode: Enum.KeyCode, down: boolean, now: number?)
	processor:HandleButton(PAD, keyCode, down, now or 0)
end

local function mouse(processor: Processor, inputType: Enum.UserInputType, down: boolean, now: number?)
	processor:HandleButton(inputType, UNKNOWN, down, now or 0)
end

local function withoutDeviceEvents(events: { string }): { string }
	local filtered: { string } = {}
	for _, event in events do
		if string.sub(event, 1, 7) ~= "device:" then
			table.insert(filtered, event)
		end
	end
	return filtered
end

local function settings(overrides: { [string]: any }?): InputProcessor.ProcessorSettings
	local base: { [string]: any } = {
		MouseSensitivity = 1,
		GamepadSensitivity = 1,
		TouchSensitivity = 1,
		InvertY = false,
		ToggleSquid = false,
	}
	local extra: { [string]: any } = overrides or {}
	for name, value in extra do
		base[name] = value
	end
	return base :: any
end

-- One abstract play session, written once per device.
type Step = { Keyboard: (Processor, number) -> (), Gamepad: (Processor, number) -> () }

local SESSION: { Step } = {
	{ -- move forward
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.W, true, now)
		end,
		Gamepad = function(p)
			p:SetStick("Left", Vector2.new(0, 1))
		end,
	},
	{ -- dive into squid form
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.LeftShift, true, now)
		end,
		Gamepad = function(p, now)
			p:SetTrigger("Left", 0.8, now)
		end,
	},
	{ -- pop out
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.LeftShift, false, now)
		end,
		Gamepad = function(p, now)
			p:SetTrigger("Left", 0.05, now)
		end,
	},
	{ -- fire burst
		Keyboard = function(p, now)
			mouse(p, MOUSE1, true, now)
		end,
		Gamepad = function(p, now)
			p:SetTrigger("Right", 1, now)
		end,
	},
	{
		Keyboard = function(p, now)
			mouse(p, MOUSE1, false, now)
		end,
		Gamepad = function(p, now)
			p:SetTrigger("Right", 0, now)
		end,
	},
	{ -- jump
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.Space, true, now)
			key(p, Enum.KeyCode.Space, false, now)
		end,
		Gamepad = function(p, now)
			pad(p, Enum.KeyCode.ButtonA, true, now)
			pad(p, Enum.KeyCode.ButtonA, false, now)
		end,
	},
	{ -- aim and throw the sub (wave H: the pad's quick grenade is B; RB cycles weapon slots; 2026-10-07: G)
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.G, true, now)
			key(p, Enum.KeyCode.G, false, now)
		end,
		Gamepad = function(p, now)
			pad(p, Enum.KeyCode.ButtonB, true, now)
			pad(p, Enum.KeyCode.ButtonB, false, now)
		end,
	},
	{ -- wave H: pick weapon slot 2, then reload
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.Two, true, now)
			key(p, Enum.KeyCode.Two, false, now)
			key(p, Enum.KeyCode.R, true, now)
			key(p, Enum.KeyCode.R, false, now)
		end,
		Gamepad = function(p, now)
			pad(p, Enum.KeyCode.DPadUp, true, now)
			pad(p, Enum.KeyCode.DPadUp, false, now)
			pad(p, Enum.KeyCode.ButtonX, true, now)
			pad(p, Enum.KeyCode.ButtonX, false, now)
		end,
	},
	{ -- special (2026-10-14, GameplayNew: Q / 4 / pad Y; F and R3 are the quick melee's now; 2026-10-16: X / pad Y)
		Keyboard = function(p, now)
			key(p, SPECIAL_KEY, true, now)
			key(p, SPECIAL_KEY, false, now)
		end,
		Gamepad = function(p, now)
			pad(p, Enum.KeyCode.ButtonY, true, now)
			pad(p, Enum.KeyCode.ButtonY, false, now)
		end,
	},
	{ -- hold the map and pick Super Jump target 2
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.M, true, now)
			key(p, Enum.KeyCode.Two, true, now)
			key(p, Enum.KeyCode.Two, false, now)
			key(p, Enum.KeyCode.M, false, now + 0.5) -- (2026-10-16) held: a peek (a tap latches the map)
		end,
		Gamepad = function(p, now)
			pad(p, Enum.KeyCode.ButtonSelect, true, now)
			pad(p, Enum.KeyCode.DPadUp, true, now)
			pad(p, Enum.KeyCode.DPadUp, false, now)
			pad(p, Enum.KeyCode.ButtonSelect, false, now + 0.5) -- (2026-10-16) held: a peek
		end,
	},
	{ -- stop
		Keyboard = function(p, now)
			key(p, Enum.KeyCode.W, false, now)
		end,
		Gamepad = function(p)
			p:SetStick("Left", Vector2.zero)
		end,
	},
}

local EXPECTED_SESSION = {
	"move:0.00,1.00",
	"+Squid",
	"-Squid",
	"+Fire",
	"-Fire",
	"+Jump",
	"-Jump",
	"+SubWeapon",
	"-SubWeapon",
	"+Slot2",
	"-Slot2",
	"+Reload",
	"-Reload",
	"+Special",
	"-Special",
	"+Map",
	"+SuperJump2",
	"-SuperJump2",
	"-Map",
	"move:0.00,0.00",
}

return function(t: TestKit.Context)
	t.describe("device parity", function()
		t.it("keyboard/mouse and gamepad produce the same abstract action stream", function()
			local keyboard, keyboardEvents = newProcessor("KeyboardMouse")
			local gamepad, gamepadEvents = newProcessor("KeyboardMouse")
			for index, step in SESSION do
				step.Keyboard(keyboard, index)
				step.Gamepad(gamepad, index)
			end
			t.expect(withoutDeviceEvents(keyboardEvents)).toEqual(EXPECTED_SESSION)
			t.expect(withoutDeviceEvents(gamepadEvents)).toEqual(EXPECTED_SESSION)
			t.expect(gamepad:GetDevice()).toBe("Gamepad")
			t.expect(keyboard:GetDevice()).toBe("KeyboardMouse")
		end)

		t.it("touch virtual inputs produce the same actions", function()
			local touch, events = newProcessor("KeyboardMouse")
			touch:SetVirtualMove(Vector2.new(0, 1))
			touch:SetVirtualAction("Squid", true, 1)
			touch:SetVirtualAction("Squid", false, 2)
			touch:SetVirtualAction("Fire", true, 3)
			touch:SetVirtualAction("Fire", false, 4)
			touch:SetVirtualAction("Jump", true, 5)
			touch:SetVirtualAction("Jump", false, 5)
			t.expect(withoutDeviceEvents(events)).toEqual({
				"move:0.00,1.00",
				"+Squid",
				"-Squid",
				"+Fire",
				"-Fire",
				"+Jump",
				"-Jump",
			})
			t.expect(touch:GetDevice()).toBe("Touch")
		end)

		t.it("maps every contract action for both devices", function()
			local expected = {
				"Fire",
				"Squid",
				"Jump",
				"SubWeapon",
				"Special",
				"Map",
				"SuperJump1",
				"SuperJump2",
				"SuperJump3",
				"SuperJump4",
				-- (2026-10-11) the map pins every teammate: keys 5-9 too (keyboard only), and the base on 0 / d-pad down
				"SuperJump5",
				"SuperJump6",
				"SuperJump7",
				"SuperJump8",
				"SuperJump9",
				"SuperJump0",
				-- wave H (Chat 32): weapon slots and reload
				"Slot1",
				"Slot2",
				"Slot3",
				"SlotNext",
				"SlotPrevious",
				"Reload",
				"Zoom", -- 2026-10-07: aim down the sights
				"Inspect", -- 2026-10-10: the gun inspect (V / D-pad down; Gameplay only)
			}
			if InputConfig.GameplayNew then -- (2026-10-14) the emote, the slide and the quick melee
				table.insert(expected, "Emote")
				table.insert(expected, "Slide")
				table.insert(expected, "Melee")
			end
			t.expect(InputBindings.Actions).toEqual(expected)
			local _, special = InputBindings.Resolve(KEYBOARD, SPECIAL_KEY)
			t.expect(special).toBe("Special")
			if InputConfig.HudNew then
				-- (2026-10-16, GameplayHUDNew D8) X is the Special; Q is free, 4 is only Super Jump pin 4 (the held map)
				t.expect((InputBindings.Resolve(KEYBOARD, Enum.KeyCode.Q))).toBeNil()
				t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.Four)).toEqual({ "SuperJump4" })
			end
			-- (2026-10-14, GameplayNew) R3 is the quick melee's; the Special keeps pad Y
			local _, specialPad = InputBindings.Resolve(PAD, if InputConfig.GameplayNew then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonR3)
			t.expect(specialPad).toBe("Special")
			local _, sub = InputBindings.Resolve(KEYBOARD, Enum.KeyCode.G)
			t.expect(sub).toBe("SubWeapon")
			local _, zoom = InputBindings.Resolve(MOUSE2, UNKNOWN) -- 2026-10-07: RMB zooms, the grenade moved to G
			t.expect(zoom).toBe("Zoom")
			t.expect((InputBindings.Resolve(KEYBOARD, Enum.KeyCode.E))).toBeNil()
			local _, zoomPad = InputBindings.Resolve(PAD, Enum.KeyCode.ButtonL3)
			t.expect(zoomPad).toBe("Zoom")
			local _, map = InputBindings.Resolve(KEYBOARD, Enum.KeyCode.M)
			t.expect(map).toBe("Map")
			local _, squid = InputBindings.Resolve(KEYBOARD, Enum.KeyCode.RightShift)
			t.expect(squid).toBe("Squid")
			local kind, _, direction = InputBindings.Resolve(KEYBOARD, Enum.KeyCode.Left)
			t.expect(kind).toBe("Move")
			t.expect(direction).toBe(Vector2.new(-1, 0))
			t.expect((InputBindings.Resolve(KEYBOARD, Enum.KeyCode.Z))).toBeNil()
			-- any gamepad slot maps the same
			local _, jump = InputBindings.Resolve(Enum.UserInputType.Gamepad3, Enum.KeyCode.ButtonA)
			t.expect(jump).toBe("Jump")
			t.expect(InputBindings.TriggerAction("Left")).toBe("Squid")
			t.expect(InputBindings.TriggerAction("Right")).toBe("Fire")
		end)
	end)

	t.describe("sources", function()
		t.it("ignores key auto-repeat and keeps an action down until every source is released", function()
			local processor, events = newProcessor()
			mouse(processor, MOUSE1, true)
			mouse(processor, MOUSE1, true) -- repeat
			processor:SetTrigger("Right", 0.9, 0)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Fire" })
			mouse(processor, MOUSE1, false)
			t.expect(processor:IsDown("Fire")).toBe(true)
			processor:SetTrigger("Right", 0, 0)
			t.expect(processor:IsDown("Fire")).toBe(false)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Fire", "-Fire" })
		end)

		t.it("reads analog triggers with the 0.3 threshold", function()
			local processor = newProcessor()
			processor:SetTrigger("Left", 0.29, 0)
			t.expect(processor:IsDown("Squid")).toBe(false)
			processor:SetTrigger("Left", 0.31, 0)
			t.expect(processor:IsDown("Squid")).toBe(true)
			processor:SetTrigger("Left", 0.2, 0)
			t.expect(processor:IsDown("Squid")).toBe(false)
		end)

		t.it("treats W and Up as one direction and normalises diagonals", function()
			local processor = newProcessor()
			key(processor, Enum.KeyCode.W, true)
			key(processor, Enum.KeyCode.Up, true)
			t.expect(processor:GetMoveVector()).toBe(Vector2.new(0, 1))
			key(processor, Enum.KeyCode.D, true)
			t.expect(processor:GetMoveVector()).toBeCloseTo(Vector2.new(1, 1).Unit, 1e-5)
			key(processor, Enum.KeyCode.W, false)
			t.expect(processor:GetMoveVector()).toBeCloseTo(Vector2.new(1, 1).Unit, 1e-5)
		end)

		t.it("applies the move stick dead zones (0.14 / 0.95) and clamps the sum", function()
			local processor, events = newProcessor()
			processor:SetStick("Left", Vector2.new(0.1, 0))
			t.expect(processor:GetMoveVector()).toBe(Vector2.zero)
			t.expect(#events).toBe(0)
			processor:SetStick("Left", Vector2.new(0.545, 0))
			t.expect(processor:GetMoveVector()).toBeCloseTo(Vector2.new(0.5, 0), 1e-5)
			key(processor, Enum.KeyCode.W, true)
			t.expect(processor:GetMoveVector().Magnitude).toBeCloseTo(1, 1e-5)
		end)
	end)

	t.describe("map and contexts", function()
		t.it("holding the map blocks fire and look, and fire resumes when it is released", function()
			local processor, events = newProcessor()
			mouse(processor, MOUSE1, true, 1)
			key(processor, Enum.KeyCode.M, true, 2)
			t.expect(processor:GetEffectiveContext()).toBe("Map")
			t.expect(processor:IsDown("Fire")).toBe(false)
			processor:AddMouseDelta(Vector2.new(50, 0))
			t.expect(processor:ConsumeLookDelta()).toBe(Vector2.zero)
			key(processor, Enum.KeyCode.M, false, 3)
			t.expect(processor:IsDown("Fire")).toBe(true)
			t.expect(processor:GetLastPressTime("Fire")).toBe(3)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Fire", "+Map", "-Fire", "-Map", "+Fire" })
		end)

		t.it("only accepts Super Jump targets while the map is held or in the Map context", function()
			local processor, events = newProcessor()
			key(processor, Enum.KeyCode.One, true)
			key(processor, Enum.KeyCode.One, false)
			-- wave H: 1 / 2 / 3 pick weapon slots in gameplay (never a Super Jump target)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Slot1", "-Slot1" })
			processor:SetContext("Map", 1)
			pad(processor, Enum.KeyCode.DPadDown, true, 1)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Slot1", "-Slot1", "+SuperJump0" }) -- (2026-10-11) the base
		end)

		t.it("Menu releases held actions; returning re-presses Hold actions but never Press actions", function()
			local processor, events = newProcessor()
			key(processor, Enum.KeyCode.LeftShift, true, 1)
			key(processor, Enum.KeyCode.Space, true, 1)
			key(processor, Enum.KeyCode.W, true, 1)
			processor:SetContext("Menu", 2)
			t.expect(processor:IsDown("Squid")).toBe(false)
			t.expect(processor:IsDown("Jump")).toBe(false)
			t.expect(processor:GetMoveVector()).toBe(Vector2.zero)
			key(processor, SPECIAL_KEY, true, 3) -- ignored in menus (2026-10-14: Q, the Special's key in both layouts; 2026-10-16: X)
			t.expect(processor:IsDown("Special")).toBe(false)
			processor:SetContext("Gameplay", 4)
			t.expect(processor:IsDown("Squid")).toBe(true)
			t.expect(processor:IsDown("Jump")).toBe(false)
			t.expect(processor:IsDown("Special")).toBe(false)
			t.expect(processor:GetMoveVector()).toBe(Vector2.new(0, 1))
			t.expect(withoutDeviceEvents(events)).toEqual({
				"+Squid",
				"+Jump",
				"move:0.00,1.00",
				"-Squid",
				"-Jump",
				"move:0.00,0.00",
				"+Squid",
				"move:0.00,1.00",
			})
		end)

		t.it("a re-press by a context change is not a physical press (Chat 39: the deploy slot)", function()
			local processor = newProcessor()
			t.expect(processor:IsPhysicalPress("SubWeapon")).toBe(false) -- never pressed
			processor:SetContext("Menu", 1) -- the lobby
			key(processor, Enum.KeyCode.G, true, 2) -- G held in the lobby (a stray key)
			t.expect(processor:IsDown("SubWeapon")).toBe(false)
			processor:SetContext("Gameplay", 3) -- the deploy: the held sub input is pressed again...
			t.expect(processor:IsDown("SubWeapon")).toBe(true)
			t.expect(processor:IsPhysicalPress("SubWeapon")).toBe(false) -- ...but not by the player
			key(processor, Enum.KeyCode.G, false, 4)
			key(processor, Enum.KeyCode.G, true, 5) -- a real press in this life
			t.expect(processor:IsPhysicalPress("SubWeapon")).toBe(true)
			key(processor, Enum.KeyCode.G, false, 6)
			-- an unlock (controls locked by the match phase) re-presses held Fire the same way
			mouse(processor, MOUSE1, true, 7)
			t.expect(processor:IsPhysicalPress("Fire")).toBe(true)
			processor:SetControlsLocked(true, 8)
			processor:SetControlsLocked(false, 9)
			t.expect(processor:IsDown("Fire")).toBe(true)
			t.expect(processor:IsPhysicalPress("Fire")).toBe(false)
			-- wheel notches are physical presses
			processor:HandleWheel(-1, 10)
			t.expect(processor:IsPhysicalPress("SlotNext")).toBe(true)
		end)

		t.it("Disabled blocks everything and ReleaseAll forgets held inputs", function()
			local processor = newProcessor()
			processor:SetContext("Disabled", 0)
			mouse(processor, MOUSE1, true)
			t.expect(processor:IsDown("Fire")).toBe(false)
			processor:SetContext("Gameplay", 1)
			t.expect(processor:IsDown("Fire")).toBe(true)
			processor:ReleaseAll(2)
			t.expect(processor:IsDown("Fire")).toBe(false)
			mouse(processor, MOUSE1, false) -- the late release is harmless
			t.expect(processor:IsDown("Fire")).toBe(false)
		end)

		-- (2026-10-16, InkShot Teleporting D2; reference/teleport_inkshot/PLAN.md §7) InputConfig TapLatch on Map
		local latchCase = if InputBindings.GetInfo("Map").TapLatch ~= nil then t.it else t.skip
		latchCase("(Teleporting) a tap of M / View opens the map and it stays; the next tap closes it; a hold peeks", function()
			t.expect(InputBindings.GetInfo("Map").TapLatch).toBeCloseTo(0.3, 1e-6)
			for _, device in { "Keyboard", "Gamepad" } do
				local processor, events = newProcessor()
				local function press(down: boolean, now: number)
					if device == "Keyboard" then
						key(processor, Enum.KeyCode.M, down, now)
					else
						pad(processor, Enum.KeyCode.ButtonSelect, down, now)
					end
				end
				mouse(processor, MOUSE1, true, 0.5) -- firing
				press(true, 1)
				press(false, 1.1) -- a tap
				t.expect(processor:IsDown("Map")).toBe(true)
				t.expect(processor:IsLatched("Map")).toBe(true)
				t.expect(processor:GetEffectiveContext()).toBe("Map")
				t.expect(processor:IsDown("Fire")).toBe(false) -- the open map blocks fire, as when held
				key(processor, Enum.KeyCode.Two, true, 1.5) -- Super Jump keys work on the latched map
				key(processor, Enum.KeyCode.Two, false, 1.6)
				press(true, 2) -- the next tap closes it on the press
				t.expect(processor:IsDown("Map")).toBe(false)
				t.expect(processor:GetEffectiveContext()).toBe("Gameplay")
				t.expect(processor:IsDown("Fire")).toBe(true) -- still held: fire resumes
				press(true, 2.01) -- auto-repeat changes nothing
				press(false, 2.05)
				t.expect(processor:IsDown("Map")).toBe(false) -- that press's release never reopens it
				press(true, 3)
				press(false, 3.5) -- held 0.5 s: a peek, closed on the release
				t.expect(processor:IsDown("Map")).toBe(false)
				t.expect(withoutDeviceEvents(events)).toEqual({
					"+Fire",
					"+Map",
					"-Fire",
					"+SuperJump2",
					"-SuperJump2",
					"-Map",
					"+Fire",
					"+Map",
					"-Fire",
					"-Map",
					"+Fire",
				})
			end
		end)

		latchCase("(Teleporting) menus, locked phases, ReleaseAll, Unlatch and Release end a latched map; touch still toggles", function()
			local processor = newProcessor()
			local function tap(now: number)
				key(processor, Enum.KeyCode.M, true, now)
				key(processor, Enum.KeyCode.M, false, now + 0.1)
			end
			tap(1)
			processor:SetContext("Menu", 2)
			t.expect(processor:IsDown("Map")).toBe(false)
			processor:SetContext("Gameplay", 3)
			t.expect(processor:IsDown("Map")).toBe(false) -- not back after the menu
			tap(4)
			processor:SetControlsLocked(true, 5)
			processor:SetControlsLocked(false, 6)
			t.expect(processor:IsDown("Map")).toBe(false)
			tap(7)
			processor:ReleaseAll(8)
			t.expect(processor:IsDown("Map")).toBe(false)
			tap(9)
			t.expect(processor:Unlatch("Map", 10)).toBe(true)
			t.expect(processor:IsDown("Map")).toBe(false)
			t.expect(processor:GetEffectiveContext()).toBe("Gameplay")
			-- InputController:Release = Unlatch + CancelAction: a held peek ends too and the key's release is ignored
			key(processor, Enum.KeyCode.M, true, 11)
			processor:Unlatch("Map", 11.5)
			processor:CancelAction("Map", 11.5)
			t.expect(processor:IsDown("Map")).toBe(false)
			key(processor, Enum.KeyCode.M, false, 11.6)
			t.expect(processor:IsDown("Map")).toBe(false)
			tap(12) -- the next tap works as usual
			t.expect(processor:IsDown("Map")).toBe(true)
			-- a tap while locked never latches
			processor:Unlatch("Map", 13)
			processor:SetControlsLocked(true, 14)
			tap(15)
			processor:SetControlsLocked(false, 16)
			t.expect(processor:IsDown("Map")).toBe(false)
			-- the touch source holds (the MAP target toggles it itself), however quick
			processor:SetVirtualAction("Map", true, 17)
			t.expect(processor:IsDown("Map")).toBe(true)
			processor:SetVirtualAction("Map", false, 17.05)
			t.expect(processor:IsDown("Map")).toBe(false)
			t.expect(processor:IsLatched("Map")).toBe(false)
		end)

		t.it("a match phase that locks controls disables Gameplay and Map but not Menu", function()
			local processor, events = newProcessor()
			mouse(processor, MOUSE1, true, 1)
			processor:SetControlsLocked(true, 2)
			t.expect(processor:IsControlsLocked()).toBe(true)
			t.expect(processor:GetEffectiveContext()).toBe("Disabled")
			t.expect(processor:IsDown("Fire")).toBe(false)
			key(processor, Enum.KeyCode.M, true, 3)
			t.expect(processor:IsDown("Map")).toBe(false)
			key(processor, Enum.KeyCode.M, false, 3)
			processor:SetContext("Menu", 4)
			t.expect(processor:GetEffectiveContext()).toBe("Menu")
			processor:SetContext("Gameplay", 5)
			processor:SetControlsLocked(false, 6)
			t.expect(processor:GetEffectiveContext()).toBe("Gameplay")
			t.expect(processor:IsDown("Fire")).toBe(true) -- still held: pressed again
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Fire", "-Fire", "+Fire" })
		end)

		t.it("CancelAction drops the cancelled binding's sources but keeps triggers", function()
			local processor = newProcessor()
			mouse(processor, MOUSE1, true)
			processor:SetTrigger("Right", 1, 0)
			processor:CancelAction("Fire", 1)
			t.expect(processor:IsDown("Fire")).toBe(true)
			processor:SetTrigger("Right", 0, 2)
			t.expect(processor:IsDown("Fire")).toBe(false)
		end)
	end)

	t.describe("press times, buffering and toggles", function()
		t.it("stamps the last press for 'most recent press wins' (fire vs squid)", function()
			local processor = newProcessor()
			t.expect(processor:GetLastPressTime("Fire")).toBe(-math.huge)
			key(processor, Enum.KeyCode.LeftShift, true, 10)
			mouse(processor, MOUSE1, true, 10.5)
			t.expect(processor:GetLastPressTime("Squid")).toBe(10)
			t.expect(processor:GetLastPressTime("Fire")).toBe(10.5)
			t.expect(processor:GetLastPressTime("Fire") >= processor:GetLastPressTime("Squid")).toBe(true)
		end)

		t.it("buffers a press once within its window (jump 0.13 s)", function()
			local processor = newProcessor()
			key(processor, Enum.KeyCode.Space, true, 5)
			key(processor, Enum.KeyCode.Space, false, 5.02)
			t.expect(processor:ConsumeBufferedPress("Jump", 0.13, 5.1)).toBe(true)
			t.expect(processor:ConsumeBufferedPress("Jump", 0.13, 5.11)).toBe(false)
			pad(processor, Enum.KeyCode.ButtonA, true, 6)
			t.expect(processor:ConsumeBufferedPress("Jump", 0.13, 6.2)).toBe(false) -- expired
		end)

		t.it("ToggleSquid turns Squid into a toggle; menus clear it", function()
			local processor, events = newProcessor()
			processor:SetSettings(settings({ ToggleSquid = true }), 0)
			key(processor, Enum.KeyCode.LeftShift, true, 1)
			key(processor, Enum.KeyCode.LeftShift, false, 1.1)
			t.expect(processor:IsDown("Squid")).toBe(true)
			key(processor, Enum.KeyCode.LeftShift, true, 2)
			key(processor, Enum.KeyCode.LeftShift, false, 2.1)
			t.expect(processor:IsDown("Squid")).toBe(false)
			processor:SetTrigger("Left", 1, 3)
			processor:SetTrigger("Left", 0, 3.1)
			t.expect(processor:IsDown("Squid")).toBe(true)
			processor:SetContext("Menu", 4)
			processor:SetContext("Gameplay", 5)
			t.expect(processor:IsDown("Squid")).toBe(false)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+Squid", "-Squid", "+Squid", "-Squid" })
		end)
	end)

	t.describe("devices", function()
		t.it("switches on real activity only and reports each change once", function()
			local processor, events = newProcessor("KeyboardMouse")
			processor:SetStick("Right", Vector2.new(0.2, 0)) -- resting noise
			processor:AddMouseDelta(Vector2.new(1, 0)) -- below 2 px
			t.expect(#events).toBe(0)
			processor:SetStick("Right", Vector2.new(0.5, 0))
			processor:SetStick("Right", Vector2.new(0.6, 0))
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 1)
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 5)
			processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1)
			key(processor, Enum.KeyCode.W, true)
			t.expect(events).toEqual({
				"device:Gamepad",
				"device:KeyboardMouse",
				"device:Touch",
				"device:KeyboardMouse",
				"move:0.00,1.00",
			})
		end)

		-- (2026-11-03, mobile gameplay; reference/mobile_gameplay/CHANGES.md) a phone recording showed the touch controls for
		-- one frame per tap: the phone's emulated mouse (moved by touches and Gameplay's centre lock) took the device back
		local guardCase = if InputConfig.Touch.DeviceGuard == true then t.it else t.skip

		guardCase("keeps Touch on hardware without a mouse or keyboard: the emulated mouse neither switches nor looks", function()
			local processor, events = newProcessor("Touch")
			processor:SetHardware({ Mouse = false, Keyboard = false })
			t.expect(processor:GetHardware()).toEqual({ Mouse = false, Keyboard = false })
			processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1, 10)
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 80, 20) -- long after the touch: still no mouse
			processor:NoteDeviceActivity(Enum.UserInputType.MouseButton1, 1, 20)
			processor:NoteDeviceActivity(Enum.UserInputType.Keyboard, 1, 20)
			processor:AddMouseDelta(Vector2.new(40, -25), 20)
			processor:AddMouseDelta(Vector2.new(40, -25)) -- no `now` either
			processor:HandleWheel(-1, 20)
			t.expect(processor:ConsumeLookDelta()).toBe(Vector2.zero)
			mouse(processor, MOUSE2, true, 20)
			key(processor, Enum.KeyCode.W, true, 20)
			t.expect(processor:GetDevice()).toBe("Touch")
			for _, event in events do
				t.expect(string.sub(event, 1, 7)).never.toBe("device:")
			end
			-- touch input itself still drives everything
			processor:AddVirtualLook(Vector2.new(10, 0))
			t.expect(processor:ConsumeLookDelta().X).toBeLessThan(0)
			processor:SetVirtualAction("Fire", true, 21)
			t.expect(processor:IsDown("Fire")).toBe(true)
			-- a pad still takes over (a controller paired to a phone)
			processor:SetStick("Left", Vector2.new(0.8, 0))
			t.expect(processor:GetDevice()).toBe("Gamepad")
		end)

		guardCase("ignores a touch's mouse echo for MouseEchoSeconds on a touch screen with a mouse", function()
			local echo = InputConfig.Touch.MouseEchoSeconds
			t.expect(echo > 0).toBe(true)
			local processor, events = newProcessor("KeyboardMouse")
			processor:SetHardware({ Mouse = true, Keyboard = true })
			processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1, 10)
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 30, 10 + echo * 0.5)
			processor:AddMouseDelta(Vector2.new(30, 0), 10 + echo * 0.5)
			t.expect(processor:ConsumeLookDelta()).toBe(Vector2.zero)
			t.expect(processor:GetDevice()).toBe("Touch")
			-- a dragging finger keeps stamping the touch activity
			processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1, 10 + echo * 0.9)
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 30, 10 + echo * 1.5)
			t.expect(processor:GetDevice()).toBe("Touch")
			-- the real mouse after the window: keyboard/mouse again, and it looks
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 30, 10 + echo * 2 + 0.01)
			t.expect(processor:GetDevice()).toBe("KeyboardMouse")
			processor:AddMouseDelta(Vector2.new(30, 0), 10 + echo * 2 + 0.02)
			t.expect(processor:ConsumeLookDelta().X).toBeLessThan(0)
			-- a key is never a touch's echo
			processor:NoteDeviceActivity(Enum.UserInputType.Touch, 1, 30)
			key(processor, Enum.KeyCode.W, true, 30.1)
			t.expect(processor:GetDevice()).toBe("KeyboardMouse")
			t.expect(events).toEqual({
				"device:Touch",
				"device:KeyboardMouse",
				"device:Touch",
				"device:KeyboardMouse",
				"move:0.00,1.00",
			})
		end)

		-- (2026-11-03) the Final HUD's Ink Grenade icon: a HUD tap is a real hold of SubWeapon (IsDown, Pressed / Released)
		-- and leaves the device alone
		t.it("holds an action from a HUD tap without touching the device", function()
			for _, device in { "KeyboardMouse", "Touch", "Gamepad" } do
				local processor, events = newProcessor(device :: any)
				processor:SetHudAction("SubWeapon", true, 1)
				t.expect(processor:IsDown("SubWeapon")).toBe(true)
				processor:SetHudAction("SubWeapon", true, 1.02) -- a second tap while held: nothing
				processor:SetHudAction("SubWeapon", false, 1.1)
				t.expect(processor:IsDown("SubWeapon")).toBe(false)
				t.expect(processor:GetDevice()).toBe(device)
				t.expect(events).toEqual({ "+SubWeapon", "-SubWeapon" })
			end
			-- a key held at the same time keeps it down past the HUD's release
			local processor, events = newProcessor("KeyboardMouse")
			key(processor, Enum.KeyCode.G, true, 1)
			processor:SetHudAction("SubWeapon", true, 1.05)
			processor:SetHudAction("SubWeapon", false, 1.15)
			t.expect(processor:IsDown("SubWeapon")).toBe(true)
			key(processor, Enum.KeyCode.G, false, 1.3)
			t.expect(withoutDeviceEvents(events)).toEqual({ "+SubWeapon", "-SubWeapon" })
		end)

		guardCase("lets the keyboard switch where only a keyboard exists (a tablet with a keyboard case)", function()
			local processor = newProcessor("Touch")
			processor:SetHardware({ Mouse = false, Keyboard = true })
			processor:NoteDeviceActivity(Enum.UserInputType.MouseMovement, 50, 1)
			t.expect(processor:GetDevice()).toBe("Touch")
			key(processor, Enum.KeyCode.W, true, 2)
			t.expect(processor:GetDevice()).toBe("KeyboardMouse")
		end)
	end)

	t.describe("look", function()
		t.it("converts mouse pixels at 0.0021 rad/px x sensitivity, with invert", function()
			local processor = newProcessor()
			processor:AddMouseDelta(Vector2.new(100, -50))
			local delta = processor:ConsumeLookDelta()
			t.expect(delta.X).toBeCloseTo(-100 * MOUSE_RAD, 1e-5) -- right = negative yaw (turn right)
			t.expect(delta.Y).toBeCloseTo(50 * MOUSE_RAD, 1e-5) -- mouse up = look up
			t.expect(MOUSE_RAD).toBeCloseTo(0.0021, 1e-6)
			t.expect(processor:ConsumeLookDelta()).toBe(Vector2.zero)
			processor:SetSettings(settings({ MouseSensitivity = 2, InvertY = true }), 0)
			processor:AddMouseDelta(Vector2.new(10, -10))
			local inverted = processor:ConsumeLookDelta()
			t.expect(inverted.X).toBeCloseTo(-20 * MOUSE_RAD, 1e-5)
			t.expect(inverted.Y).toBeCloseTo(-20 * MOUSE_RAD, 1e-5)
		end)

		t.it("turns at 3.6 rad/s yaw and 2.4 rad/s pitch at full stick before the edge boost", function()
			local processor = newProcessor()
			processor:SetStick("Right", Vector2.new(1, 0))
			for _ = 1, 3 do -- let the 16 ms low-pass settle
				processor:Update(1 / 60)
			end
			processor:ConsumeLookDelta()
			for _ = 1, 6 do -- 0.05 .. 0.15 s: edge timer still below its 0.16 s delay
				processor:Update(1 / 60)
			end
			local yawDelta = processor:ConsumeLookDelta().X
			t.expect(yawDelta).toBeCloseTo(-3.6 * 0.1, 0.36 * 0.02)

			local pitcher = newProcessor()
			pitcher:SetStick("Right", Vector2.new(0, 1))
			for _ = 1, 3 do
				pitcher:Update(1 / 60)
			end
			pitcher:ConsumeLookDelta()
			for _ = 1, 6 do
				pitcher:Update(1 / 60)
			end
			t.expect(pitcher:ConsumeLookDelta().Y).toBeCloseTo(2.4 * 0.1, 0.24 * 0.02)
		end)

		t.it("follows the response curve at half deflection and boosts yaw 55 % at the rim", function()
			local half = newProcessor()
			half:SetStick("Right", Vector2.new(0.5, 0))
			for _ = 1, 30 do
				half:Update(1 / 60)
			end
			half:ConsumeLookDelta()
			for _ = 1, 30 do
				half:Update(1 / 60)
			end
			local m = (0.5 - 0.11) / 0.85
			local expectedRate = 3.6 * 0.62 * (m / 0.75) ^ 1.6
			t.expect(-half:ConsumeLookDelta().X).toBeCloseTo(expectedRate * 0.5, expectedRate * 0.5 * 0.01)

			local rim = newProcessor()
			rim:SetStick("Right", Vector2.new(1, 0))
			for _ = 1, 60 do
				rim:Update(1 / 60)
			end
			rim:ConsumeLookDelta()
			for _ = 1, 30 do
				rim:Update(1 / 60)
			end
			t.expect(-rim:ConsumeLookDelta().X).toBeCloseTo(3.6 * 1.55 * 0.5, 3.6 * 1.55 * 0.5 * 0.01)
		end)

		t.it("ignores the stick inside the 0.11 dead zone and scales with pad sensitivity", function()
			local processor = newProcessor()
			processor:SetStick("Right", Vector2.new(0.08, 0.05)) -- |v| = 0.094 < 0.11
			for _ = 1, 30 do
				processor:Update(1 / 60)
			end
			t.expect(processor:ConsumeLookDelta()).toBe(Vector2.zero)
			local fast = newProcessor()
			fast:SetSettings(settings({ GamepadSensitivity = 2 }), 0)
			fast:SetStick("Right", Vector2.new(0, -1))
			for _ = 1, 3 do
				fast:Update(1 / 60)
			end
			fast:ConsumeLookDelta()
			for _ = 1, 6 do
				fast:Update(1 / 60)
			end
			t.expect(fast:ConsumeLookDelta().Y).toBeCloseTo(-2 * 2.4 * 0.1, 0.48 * 0.02)
		end)

		t.it("scales touch drags by TouchSensitivity and clamps the virtual stick", function()
			local processor = newProcessor()
			processor:SetSettings(settings({ TouchSensitivity = 0.5 }), 0)
			processor:AddVirtualLook(Vector2.new(40, 0))
			t.expect(processor:ConsumeLookDelta().X).toBeCloseTo(-40 * math.rad(InputConfig.Touch.DegreesPerPixel) * 0.5, 1e-5)
			processor:SetVirtualMove(Vector2.new(0, 3))
			t.expect(processor:GetMoveVector()).toBeCloseTo(Vector2.new(0, 1), 1e-5)
			t.expect(processor:GetDevice()).toBe("Touch")
		end)
	end)
end
