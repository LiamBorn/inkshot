--!strict
--[[
	SettingsSystems/SettingsTabsSystems (2026-11-18, NewInkShot Settings build, systems helper; reference/
	settings_newinkshot/build/systems/CHANGES.md): the eight new SettingsConfig fields (ControllerDeadzone,
	ScrollWheelEquip, ToggleMatchInfo, ReducedVignettes, ShowDeathEffects, ShowNametags, DamageMarkerType,
	OverrideSpecial) with today's defaults in both schemas and in SettingsLayout, SettingsController.Readers, every
	input / match-info reader at its default (today's game) and changed, and the D24 trash (KeyBinds.Clear(id, 1));
	the other readers are in SettingsTabsReaders.spec. A case that pins a setting unpins it (Readers.clearOverrides),
	so the other specs see today's game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig) :: any
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) :: any

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Readers = require(Controllers.SettingsController.Readers) :: any
local ClientSchema = require(Controllers.SettingsController.SettingsSchema) :: any
local SettingsLayout = require(Controllers.UIController.Menus.Model.SettingsLayout) :: any
local ServerSchema = require(ServerScriptService.Server.Services.DataService.SettingsSchema) :: any

local NEW = { "ControllerDeadzone", "ScrollWheelEquip", "ToggleMatchInfo", "ReducedVignettes", "ShowDeathEffects", "ShowNametags", "DamageMarkerType", "OverrideSpecial" }
local TOGGLES = { "ScrollWheelEquip", "ToggleMatchInfo", "ReducedVignettes", "ShowDeathEffects", "ShowNametags", "OverrideSpecial" }
local DEFAULTS: { [string]: any } = {
	ControllerDeadzone = 0.11,
	ScrollWheelEquip = true,
	ToggleMatchInfo = false,
	ReducedVignettes = false,
	ShowDeathEffects = true,
	ShowNametags = true,
	DamageMarkerType = "Stacked",
	OverrideSpecial = false,
}

local function groupOf(key: string): string?
	for _, group in SettingsLayout.Groups do
		for _, row in group.Rows do
			if row.Key == key then
				return group.Id
			end
		end
	end
	return nil
end

-- How many times `text` occurs in `source` (plain).
local function count(source: string, text: string): number
	local found, at = 0, 1
	while true do
		local first, last = string.find(source, text, at, true)
		if first == nil then
			return found
		end
		found += 1
		at = (last :: number) + 1
	end
end

return function(t: TestKit.Context)
	t.describe("fields", function()
		t.it("SettingsConfig has the eight with today's defaults, kinds, ranges and values (none Hidden)", function()
			local fields = SettingsConfig.Fields
			for key, default in DEFAULTS do
				local spec = fields[key]
				t.expect(spec).never.toBeNil()
				t.expect(spec.Default).toBe(default)
				t.expect(spec.Hidden).toBeNil()
			end
			t.expect(fields.ControllerDeadzone.Kind).toBe("number")
			t.expect(fields.ControllerDeadzone.Min).toBe(0)
			t.expect(fields.ControllerDeadzone.Max).toBe(0.5)
			t.expect(fields.ControllerDeadzone.Default).toBe(InputConfig.Gamepad.LookDeadZone) -- today's look stick
			for _, key in TOGGLES do
				t.expect(fields[key].Kind).toBe("boolean")
			end
			t.expect(fields.DamageMarkerType.Kind).toBe("enum")
			t.expect(fields.DamageMarkerType.Values).toEqual({ "Stacked", "Static", "Off" })
		end)

		t.it("the client schema defaults, clamps and refuses them like every field", function()
			local defaults = ClientSchema.defaults() :: any
			for key, default in DEFAULTS do
				t.expect(defaults[key]).toBe(default)
				t.expect(ClientSchema.isKey(key)).toBe(true)
			end
			local _, high = ClientSchema.sanitizeValue("ControllerDeadzone", 0.9)
			local _, low = ClientSchema.sanitizeValue("ControllerDeadzone", -1)
			t.expect(high).toBe(0.5)
			t.expect(low).toBe(0)
			t.expect((ClientSchema.sanitizeValue("DamageMarkerType", "Static"))).toBe(true)
			t.expect((ClientSchema.sanitizeValue("DamageMarkerType", "Pop"))).toBe(false)
			t.expect((ClientSchema.sanitizeValue("ShowNametags", "no"))).toBe(false)
			t.expect((ClientSchema.sanitizeValue("ControllerDeadzone", 0 / 0))).toBe(false)
		end)

		t.it("DataService takes them with no server change: the validator, sanitize, an old profile, isValid", function()
			local payload = ServerSchema.defaults() :: any
			payload.ControllerDeadzone = 0.3
			payload.ScrollWheelEquip = false
			payload.ToggleMatchInfo = true
			payload.ReducedVignettes = true
			payload.ShowDeathEffects = false
			payload.ShowNametags = false
			payload.DamageMarkerType = "Off"
			payload.OverrideSpecial = true
			t.expect((ServerSchema.validateRequest(payload))).toBe(true)
			local bad = table.clone(payload)
			bad.DamageMarkerType = "Pop"
			t.expect((ServerSchema.validateRequest(bad))).toBe(false)
			local current = ServerSchema.defaults()
			local saved = ServerSchema.sanitize({ DamageMarkerType = "Static", ControllerDeadzone = 2, ShowNametags = false }, current) :: any
			t.expect(saved.DamageMarkerType).toBe("Static")
			t.expect(saved.ControllerDeadzone).toBe(0.5)
			t.expect(saved.ShowNametags).toBe(false)
			t.expect((ServerSchema.isValid(saved))).toBe(true)
			t.expect((ServerSchema.sanitize({ DamageMarkerType = "Pop" }, current))).toBeNil()
			-- a profile saved before them: their defaults, no repairs
			local old = ServerSchema.defaults() :: any
			for _, key in NEW do
				old[key] = nil
			end
			local settings, repaired = ServerSchema.reconcile(old)
			t.expect(repaired).toEqual({})
			for key, default in DEFAULTS do
				t.expect((settings :: any)[key]).toBe(default)
			end
			t.expect((ServerSchema.isValid(settings))).toBe(true)
		end)
	end)

	t.describe("SettingsLayout rows", function()
		t.it("one row each, on ACCESSIBILITY / GRAPHICS (the pinned Controls / Camera / Audio lists untouched)", function()
			for _, key in NEW do
				t.expect(SettingsLayout.findRow(key)).never.toBeNil()
				t.expect(SettingsLayout.knownKeys()[key]).toBe("Optional")
			end
			for _, key in { "ToggleMatchInfo", "ScrollWheelEquip", "ControllerDeadzone", "ReducedVignettes" } do
				t.expect(groupOf(key)).toBe("Accessibility")
			end
			for _, key in { "ShowDeathEffects", "ShowNametags", "DamageMarkerType", "OverrideSpecial" } do
				t.expect(groupOf(key)).toBe("Graphics")
			end
		end)

		t.it("CONTROLLER DEADZONE: 0.00-0.50 in 0.01 steps shown as 0.11; DAMAGE MARKER TYPE: STACKED / STATIC / OFF", function()
			local row = SettingsLayout.findRow("ControllerDeadzone")
			t.expect(row.Kind).toBe("Slider")
			t.expect(row.Format).toBe("Decimal")
			t.expect(row.Step).toBe(0.01)
			t.expect(row.Min).toBe(0)
			t.expect(row.Max).toBe(0.5)
			t.expect(row.Default).toBe(0.11)
			t.expect(SettingsLayout.format(row, 0.11)).toBe("0.11")
			t.expect(SettingsLayout.format(row, 0.5)).toBe("0.50")
			t.expect(SettingsLayout.snap(row, 0.114)).toBe(0.11)
			t.expect(SettingsLayout.nudge(row, 0.11, 1)).toBe(0.12)
			t.expect(SettingsLayout.nudge(row, 0.5, 1)).toBe(0.5)
			local marker = SettingsLayout.findRow("DamageMarkerType")
			t.expect(marker.Kind).toBe("Choice")
			t.expect(marker.Values).toEqual({ "Stacked", "Static", "Off" })
			t.expect(SettingsLayout.format(marker, "Stacked")).toBe("STACKED")
			t.expect(SettingsLayout.format(marker, "Static")).toBe("STATIC")
			t.expect(SettingsLayout.cycle(marker, "Off", 1)).toBe("Stacked")
			for _, key in TOGGLES do
				t.expect(SettingsLayout.findRow(key).Kind).toBe("Toggle")
			end
		end)
	end)

	t.describe("SettingsController.Readers", function()
		t.afterEach(function()
			Readers.clearOverrides()
		end)

		t.it("reads today's game in Edit mode, the caller's fallback for an unknown key, and pins for specs", function()
			for key, default in DEFAULTS do
				t.expect(Readers.value(key, "fallback")).toBe(default)
			end
			t.expect(Readers.value("NoSuchSetting", "fallback")).toBe("fallback")
			t.expect(Readers.flag("NoSuchSetting", true)).toBe(true)
			t.expect(Readers.vignetteScale()).toBe(1)
			t.expect(Readers.REDUCED_VIGNETTE_SCALE).toBe(0.4)
			local seen = {}
			local connection = Readers.changed("ShowNametags", function(value: any)
				table.insert(seen, value)
			end)
			Readers.override("ShowNametags", false)
			Readers.override("ReducedVignettes", true)
			t.expect(Readers.flag("ShowNametags", true)).toBe(false)
			t.expect(Readers.vignetteScale()).toBe(0.4)
			Readers.override("ShowNametags", "nonsense") -- not a boolean: flag gives the fallback
			t.expect(Readers.flag("ShowNametags", true)).toBe(true)
			Readers.clearOverrides()
			t.expect(Readers.flag("ShowNametags", true)).toBe(true)
			t.expect(Readers.vignetteScale()).toBe(1)
			t.expect(seen).toEqual({ false, "nonsense", true })
			connection:Disconnect()
			Readers.override("ShowNametags", false)
			t.expect(#seen).toBe(3) -- disconnected
		end)
	end)

	t.describe("CONTROLLER DEADZONE + SCROLL WHEEL EQUIP (InputProcessor)", function()
		local function processor(settings: { [string]: any }?): any
			local InputProcessor = require(Controllers.InputController.InputProcessor) :: any
			local p = InputProcessor.new({
				OnAction = function() end,
				OnDevice = function() end,
				OnMove = function() end,
			}, "Gamepad")
			local base: { [string]: any } = { MouseSensitivity = 1, GamepadSensitivity = 1, TouchSensitivity = 1, InvertY = false, ToggleSquid = false }
			for key, value in settings or {} do
				base[key] = value
			end
			p:SetSettings(base, 0)
			return p
		end
		-- radians the camera turns right in 10 frames with the right stick at `stick`
		local function turned(p: any, stick: number): number
			p:SetStick("Right", Vector2.new(stick, 0))
			for _ = 1, 10 do
				p:Update(1 / 60)
			end
			return -p:ConsumeLookDelta().X
		end

		t.it("the look stick's dead zone is the setting (0.11 = today's LookDeadZone), kept under the outer edge", function()
			local InputProcessor = require(Controllers.InputController.InputProcessor) :: any
			local pad = InputConfig.Gamepad
			t.expect(InputProcessor.lookDeadZone(nil)).toBe(pad.LookDeadZone)
			t.expect(InputProcessor.lookDeadZone({ ControllerDeadzone = 0.3 } :: any)).toBe(0.3)
			t.expect(InputProcessor.lookDeadZone({ ControllerDeadzone = 0 / 0 } :: any)).toBe(pad.LookDeadZone)
			t.expect(InputProcessor.lookDeadZone({ ControllerDeadzone = 2 } :: any)).toBeCloseTo(pad.LookOuterDeadZone - 0.05, 1e-9)
			-- a stick at 0.2: today's 0.11 turns the camera, a 0.25 dead zone doesn't, 0.11 set = today exactly
			local today = turned(processor(), 0.2)
			t.expect(today).toBeGreaterThan(0)
			t.expect(turned(processor({ ControllerDeadzone = 0.25 }), 0.2)).toBe(0)
			t.expect(turned(processor({ ControllerDeadzone = 0.11 }), 0.2)).toBeCloseTo(today, 1e-9)
			-- a light touch today's dead zone ignores turns the camera with a small one
			t.expect(turned(processor(), 0.08)).toBe(0)
			t.expect(turned(processor({ ControllerDeadzone = 0.05 }), 0.08)).toBeGreaterThan(0)
		end)

		t.it("SCROLL WHEEL EQUIP off: the wheel no longer cycles the slots (on = today)", function()
			local on = processor()
			t.expect(on:HandleWheel(-1, 10)).toBe("SlotNext")
			t.expect(on:HandleWheel(1, 11)).toBe("SlotPrevious")
			local off = processor({ ScrollWheelEquip = false })
			t.expect(off:HandleWheel(-1, 10)).toBeNil()
			t.expect(off:HandleWheel(1, 11)).toBeNil()
			off:SetSettings({ MouseSensitivity = 1, GamepadSensitivity = 1, TouchSensitivity = 1, InvertY = false, ToggleSquid = false, ScrollWheelEquip = true }, 12)
			t.expect(off:HandleWheel(-1, 13)).toBe("SlotNext")
		end)

		t.it("InputController hands both to the processor and re-applies them on SettingsController.Changed", function()
			local source = Controllers.InputController.Source
			t.expect(count(source, "ControllerDeadzone = settings.ControllerDeadzone,")).toBe(1)
			t.expect(count(source, "ScrollWheelEquip = settings.ScrollWheelEquip,")).toBe(1)
			t.expect(count(source, "\tControllerDeadzone = true,")).toBe(1)
			t.expect(count(source, "\tScrollWheelEquip = true,")).toBe(1)
		end)
	end)

	t.describe("TOGGLE MATCH INFO (MatchHud.boardKeyStep)", function()
		t.it("off (today): the board shows while the key is held, nothing latches; on: each press opens / closes it", function()
			local MatchHud = require(Controllers.UIController.MatchHud) :: any
			local function step(toggles: boolean, down: boolean, was: boolean, latched: boolean): { boolean }
				local a, b = MatchHud.boardKeyStep(toggles, down, was, latched)
				return { a, b }
			end
			t.expect(step(false, true, false, false)).toEqual({ false, true })
			t.expect(step(false, false, true, false)).toEqual({ false, false })
			t.expect(step(false, true, true, true)).toEqual({ false, true }) -- a latch never outlives the setting
			t.expect(step(true, true, false, false)).toEqual({ true, true }) -- press: open
			t.expect(step(true, true, true, true)).toEqual({ true, true }) -- held: stays open (one flip per press)
			t.expect(step(true, false, true, true)).toEqual({ true, true }) -- released: stays open
			t.expect(step(true, true, false, true)).toEqual({ false, false }) -- the next press: closed
			t.expect(step(true, true, true, false)).toEqual({ false, false })
			local source = Controllers.UIController.MatchHud.Source
			t.expect(count(source, 'SettingsReaders.flag("ToggleMatchInfo", false)')).toBe(1)
			t.expect(count(source, "MatchHud.boardKeyStep(toggles, down, state._boardKeyWas == true, carried)")).toBe(1)
		end)
	end)

	t.describe("the trash (D24): KeyBinds.Clear(id, 1)", function()
		t.it("empties the whole row; storing, sending and loading take it; Reset brings the defaults back", function()
			local emptied, result = KeyBinds.Clear({}, "Reload", 1)
			t.expect(result.Error).toBeNil()
			t.expect(result.Changed).toEqual({ "Reload" })
			t.expect(emptied).toEqual({ Reload = {} })
			local resolved = KeyBinds.Resolve(emptied)
			t.expect(resolved.Reload).toEqual({})
			for _, keys in resolved do
				t.expect(table.find(keys, "R")).toBeNil() -- the freed key stays free
			end
			t.expect(KeyBinds.sanitize(emptied)).toEqual({ Reload = {} })
			t.expect((KeyBinds.validateBinds(emptied))).toBe(true)
			t.expect((KeyBinds.validateRequest({ Version = KeyBinds.Version, Binds = emptied }))).toBe(true)
			t.expect((KeyBinds.Clear({}, "Squid", 1))).toEqual({ Squid = {} }) -- both keys of a two-key row
			t.expect(KeyBinds.Resolve(KeyBinds.Set(emptied, "Reload", 1, "T")).Reload).toEqual({ "T" })
			local reset = KeyBinds.Reset(emptied, "Reload")
			t.expect(reset).toEqual({})
			t.expect(KeyBinds.Resolve(reset).Reload).toEqual({ "R" })
			t.expect((KeyBinds.Clear({}, "Squid", 2))).toEqual({ Squid = { "LeftShift" } }) -- the spare alone, as before
			local _, badSlot = KeyBinds.Clear({}, "Reload", 3)
			t.expect(badSlot.Error).toBe("BadSlot")
			local _, unknown = KeyBinds.Clear({}, "Nope", 1)
			t.expect(unknown.Error).toBe("UnknownAction")
		end)

		t.it("an emptied action has no keyboard / mouse input (InputController never fires it); its pad button stays", function()
			local InputBindings = require(Controllers.InputController.InputBindings) :: any
			KeyBinds._TestEnabled = true
			local ok, problem = pcall(function()
				KeyBinds.SetOverrides({ Reload = {} })
				local overrides = KeyBinds.InputOverrides()
				t.expect(overrides).never.toBeNil()
				t.expect(overrides.Reload.Keys).toEqual({})
				t.expect(overrides.Reload.MouseButtons).toEqual({})
				InputBindings.Rebuild(overrides)
				t.expect(InputBindings.KeysFor("Reload")).toEqual({})
				t.expect(table.find(InputBindings.GetInfo("Reload").CasInputs, Enum.KeyCode.ButtonX)).never.toBeNil()
				t.expect(KeyBinds.IsHeld("Reload")).toBe(false)
			end)
			KeyBinds.SetOverrides({})
			InputBindings.Rebuild(nil)
			KeyBinds._TestEnabled = nil
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
