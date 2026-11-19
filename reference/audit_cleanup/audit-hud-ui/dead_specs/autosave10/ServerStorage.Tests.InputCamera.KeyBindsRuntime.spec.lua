--!strict
-- InputCamera/KeyBindsRuntime — key rebinding at runtime (2026-10-15, InkShot Settings build, session settings-rebind;
-- reference/settings_inkshot/build/rebind/CHANGES.md): InputBindings.Rebuild from KeyBinds.InputOverrides (soft clash
-- check, the Super Jump gate, movement keys never taken, Rebuild(nil) = the shipped maps), the inputs InputController binds
-- per action afterwards (GetInfo(action).CasInputs), InputProcessor following the new keys, and the key texts refreshing:
-- Glyphs, MatchHud.KeyHints (Scoreboard / Board / Lobby too) and HudKeycaps. Every test puts the shipped keys back.
-- (2026-11-06, reference/keycaps_spec_fix) The HudKeycaps case follows the Grenade cap (SubWeapon): the HUD's only Reload
-- cap (GameplayNew's KeyBar.ReloadBtn) went with that template in the 2026-10-28 old-HUD cleanup (stage 1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudKeycaps = require(Controllers.UIController.MatchHud.HudKeycaps)
local InputBindings = require(Controllers.InputController.InputBindings)
local InputProcessor = require(Controllers.InputController.InputProcessor)
local KeyHints = require(Controllers.UIController.MatchHud.KeyHints)

local KEYBOARD = Enum.UserInputType.Keyboard
local PAD = Enum.UserInputType.Gamepad1
local UNKNOWN = Enum.KeyCode.Unknown
local MOUSE_BUTTONS = { Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseButton3 }

-- Everything InputBindings maps, as text: a snapshot to compare two builds.
local function snapshot(): { [string]: string }
	local out: { [string]: string } = {}
	for _, item in Enum.KeyCode:GetEnumItems() do
		if item.Value > 0 and item.Value < 1000 then
			local list = InputBindings.ResolveAll(KEYBOARD, item)
			if #list > 0 then
				out["Key." .. item.Name] = table.concat(list, ",")
			end
			local kind, _, direction = InputBindings.Resolve(KEYBOARD, item)
			if kind == "Move" then
				out["Move." .. item.Name] = tostring(direction)
			end
			for _, action in InputBindings.Actions do
				local gate = InputBindings.InputGate(KEYBOARD, item, action)
				if gate ~= nil then
					out["Gate." .. item.Name .. "." .. action] = gate
				end
			end
		elseif item.Value >= 1000 then
			local list = InputBindings.ResolveAll(PAD, item)
			if #list > 0 then
				out["Pad." .. item.Name] = table.concat(list, ",")
			end
		end
	end
	for _, button in MOUSE_BUTTONS do
		local list = InputBindings.ResolveAll(button, UNKNOWN)
		if #list > 0 then
			out["Mouse." .. button.Name] = table.concat(list, ",")
		end
	end
	for _, action in InputBindings.Actions do
		local parts: { string } = {}
		for _, input in InputBindings.GetInfo(action).CasInputs do
			table.insert(parts, tostring(input))
		end
		out["Cas." .. action] = table.concat(parts, ",")
	end
	return out
end

-- Puts stored rows in force the way the client does (KeyBindsController -> KeyBinds -> InputController's Rebuild).
local function rebind(overrides: any): { string }
	KeyBinds.SetOverrides(overrides)
	return InputBindings.Rebuild(KeyBinds.InputOverrides())
end

local function newProcessor(): (any, { string })
	local pressed: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, down: boolean)
			if down then
				table.insert(pressed, action)
			end
		end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "KeyboardMouse")
	return processor, pressed
end

local function texts(glyphs: { Glyphs.Glyph }): { string }
	local out: { string } = {}
	for _, glyph in glyphs do
		table.insert(out, glyph.Text)
	end
	return out
end

return function(t: TestKit.Context)
	t.afterEach(function()
		KeyBinds._TestEnabled = nil
		KeyBinds.SetOverrides(nil)
		KeyBinds.Refresh()
		InputBindings.Rebuild(nil)
	end)

	t.describe("InputBindings.Rebuild", function()
		t.it("Rebuild(nil) and an empty override give back exactly the shipped maps", function()
			local shipped = snapshot()
			rebind({ Reload = { "T" }, SubWeapon = { "MouseButton3" }, Squid = { "LeftShift" } })
			t.expect(snapshot()).never.toEqual(shipped)
			t.expect(InputBindings.Rebuild(nil)).toEqual({})
			t.expect(snapshot()).toEqual(shipped)
			t.expect(InputBindings.Rebuild({})).toEqual({})
			t.expect(snapshot()).toEqual(shipped)
		end)

		t.it("nothing rebound means nothing to rebuild (InputController keeps the shipped bindings)", function()
			t.expect(KeyBinds.InputOverrides()).toBeNil()
			rebind({ Reload = { "R" } }) -- the default: not stored
			t.expect(KeyBinds.InputOverrides()).toBeNil()
		end)

		t.it("a rebound key drives its action and the old key nothing; ContextActionService gets the new inputs", function()
			t.expect(rebind({ Reload = { "T" } })).toEqual({})
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.T)).toEqual({ "Reload" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.R)).toEqual({})
			t.expect(InputBindings.GetInfo("Reload").CasInputs).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonX })
			t.expect(InputBindings.KeysFor("Reload")).toEqual({ Enum.KeyCode.T })
			local processor, pressed = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.R, true, 1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.T, true, 2)
			t.expect(pressed).toEqual({ "Reload" })
		end)

		t.it("moves mouse buttons too: the left button can melee or throw, a key can fire", function()
			rebind({ Fire = { "F" }, SubWeapon = { "MouseButton1" } })
			t.expect(InputBindings.ResolveAll(Enum.UserInputType.MouseButton1, UNKNOWN)).toEqual({ "SubWeapon" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.F)).toEqual({ "Fire" })
			t.expect(InputBindings.GetInfo("Fire").CasInputs).toEqual({ Enum.KeyCode.F })
			t.expect(InputBindings.TriggerAction("Right")).toBe("Fire") -- the pad's trigger stays
			local processor, pressed = newProcessor()
			processor:HandleButton(Enum.UserInputType.MouseButton1, UNKNOWN, true, 1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.F, true, 2)
			t.expect(pressed).toEqual({ "SubWeapon", "Fire" })
		end)

		t.it("keeps the held map's Super Jump keys: a digit drives a rebound action only where the weapon slots are on", function()
			t.expect(rebind({ Reload = { "Five" } })).toEqual({})
			local five = InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.Five)
			t.expect(table.find(five, "Reload")).never.toBeNil()
			t.expect(table.find(five, "SuperJump5")).never.toBeNil()
			t.expect(InputBindings.InputGate(KEYBOARD, Enum.KeyCode.Five, "Reload")).toBe("Slot")
			local processor, pressed = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Five, true, 1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Five, false, 2)
			t.expect(pressed).toEqual({ "Reload" })
			processor:SetContext("Map", 3)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Five, true, 4)
			t.expect(pressed).toEqual({ "Reload", "SuperJump5" })
		end)

		t.it("checks overrides softly: a clashing or movement key is left out, never an error", function()
			local dropped = InputBindings.Rebuild({
				Reload = { Keys = { Enum.KeyCode.W, Enum.KeyCode.M, Enum.KeyCode.T }, MouseButtons = {} },
			})
			t.expect(dropped).toEqual({ "Reload:W", "Reload:M" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.M)).toEqual({ "Map" })
			t.expect((InputBindings.Resolve(KEYBOARD, Enum.KeyCode.W))).toBe("Move")
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.T)).toEqual({ "Reload" })
			-- the next build is strict-clean again
			t.expect(InputBindings.Rebuild(nil)).toEqual({})
		end)

		t.it("gives every action the inputs InputController binds: its keys in force, then its pad buttons", function()
			rebind({ Squid = { "LeftShift" }, Jump = { "Space", "RightShift" }, Map = { "CapsLock" } })
			t.expect(InputBindings.GetInfo("Squid").CasInputs).toEqual({ Enum.KeyCode.LeftShift })
			t.expect(InputBindings.GetInfo("Jump").CasInputs).toEqual({ Enum.KeyCode.Space, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonA })
			t.expect(InputBindings.GetInfo("Map").CasInputs).toEqual({ Enum.KeyCode.CapsLock, Enum.KeyCode.ButtonSelect })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.RightShift)).toEqual({ "Jump" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonA)).toEqual({ "Jump" })
		end)
	end)

	t.describe("key texts", function()
		t.it("Glyphs and KeyHints name the keys in force and go back with them", function()
			rebind({ Reload = { "T" }, Fire = { "F", "MouseButton1" }, Leaderboard = { "CapsLock" }, Lobby = {} })
			t.expect(Glyphs.Text("Reload", "KeyboardMouse")).toBe("T")
			t.expect(Glyphs.Text("Reload", "Gamepad")).toBe("X") -- pads keep their layout
			t.expect(texts(Glyphs.All("Fire", "KeyboardMouse"))).toEqual({ "F", "LMB" })
			t.expect(KeyHints.text("Reload", "KeyboardMouse")).toBe("T")
			t.expect(KeyHints.text("Scoreboard", "KeyboardMouse")).toBe("CAPS")
			t.expect(KeyHints.text("Board", "KeyboardMouse")).toBe("CAPS")
			t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("") -- no key: the row hides its cap
			t.expect(KeyHints.text("Scoreboard", "Gamepad")).toBe("")
			t.expect(KeyHints.text("Reload", "Touch")).toBe("")
			KeyBinds.SetOverrides(nil)
			t.expect(Glyphs.Text("Reload", "KeyboardMouse")).toBe("R")
			t.expect(texts(Glyphs.All("Fire", "KeyboardMouse"))).toEqual({ "LMB" })
			t.expect(KeyHints.text("Scoreboard", "KeyboardMouse")).toBe("TAB")
			t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("L")
		end)

		t.it("KeyBinds' Enabled = false shows the shipped keys again", function()
			rebind({ Reload = { "T" }, Lobby = { "J" } })
			KeyBinds._TestEnabled = false
			KeyBinds.Refresh()
			t.expect(Glyphs.Text("Reload", "KeyboardMouse")).toBe("R")
			t.expect(KeyHints.text("Lobby", "KeyboardMouse")).toBe("L")
			t.expect(KeyBinds.InputOverrides()).toBeNil()
		end)

		t.it("HudKeycaps press their caps with the keys in force (mouse buttons too) and refresh on Changed", function()
			-- (2026-11-06) an action InputConfig binds (G, pad B) whose cap the live HUD has: KeyBar.GrenadeBtn.Keycap
			t.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.G, Enum.KeyCode.ButtonB })
			local root = Instance.new("Folder")
			local options = {
				Clock = function(): number
					return 0
				end,
				Factor = function(): number
					return 1
				end,
			}
			local manual = HudKeycaps.new(root, { Clock = options.Clock, Factor = options.Factor, Input = false })
			local live = HudKeycaps.new(root, { Clock = options.Clock, Factor = options.Factor })
			local manualKeys = (manual :: any)._byKey
			local liveKeys = (live :: any)._byKey
			t.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })
			t.expect(liveKeys[Enum.KeyCode.Tab]).toEqual({ "Scoreboard" })
			rebind({ SubWeapon = { "T" }, Leaderboard = { "MouseButton3" }, Lobby = { "J" } })
			t.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonB })
			t.expect(HudKeycaps.inputsFor("Scoreboard")).toEqual({ Enum.UserInputType.MouseButton3 })
			t.expect(HudKeycaps.keysFor("Scoreboard")).toEqual({})
			t.expect(HudKeycaps.keysFor("Lobby")).toEqual({ Enum.KeyCode.J })
			t.expect(HudKeycaps.keysFor("Settings")).toEqual({ Enum.KeyCode.K, Enum.KeyCode.ButtonStart }) -- fixed
			-- the listening caps follow KeyBinds.Changed; the others on :RebindKeys
			t.expect(liveKeys[Enum.KeyCode.T]).toEqual({ "SubWeapon" })
			t.expect(liveKeys[Enum.KeyCode.G]).toBeNil()
			t.expect(liveKeys[Enum.KeyCode.ButtonB]).toEqual({ "SubWeapon" }) -- pads keep their buttons
			t.expect(liveKeys[Enum.UserInputType.MouseButton3]).toEqual({ "Scoreboard" })
			t.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })
			manual:RebindKeys()
			t.expect(manualKeys[Enum.KeyCode.G]).toBeNil()
			t.expect(manualKeys[Enum.KeyCode.J]).toEqual({ "Lobby" })
			manual:Destroy()
			live:Destroy()
			root:Destroy()
		end)
	end)
end
