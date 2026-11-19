--!strict
-- InputCamera/KeyBinds — Shared/Input/KeyBinds (2026-10-15, InkShot Settings build: key rebinding, session settings-rebind;
-- reference/settings_inkshot/build/rebind/CHANGES.md): the 18 CONTROLS rows and their defaults (InputConfig's keys), key
-- names, reserved keys, the D8 clash rule (a key moves; the loser's defaults come back when free, else NO KEY), Resolve /
-- Compact / sanitize, the strict validators and the live store (Changed, Rebound, Matches, InputOverrides, GlyphInputs,
-- the Enabled switch). Every test leaves the live store at the defaults.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IDS = {
	"Fire", "Zoom", "Reload", "Melee", "SubWeapon", "Inspect", "Squid", "Jump", "Slide",
	"Slot1", "Slot2", "Slot3", "Special", "Emote", "Map", "Leaderboard", "Lobby", "FreeCursor",
	"CameraView", -- (2026-11-03, FPS template port) the first / third person key (P)
}

local function key(name: string): any
	return { UserInputType = Enum.UserInputType.Keyboard, KeyCode = (Enum.KeyCode :: any)[name] }
end

local function mouse(name: string): any
	return { UserInputType = (Enum.UserInputType :: any)[name], KeyCode = Enum.KeyCode.Unknown }
end

return function(t: TestKit.Context)
	t.afterEach(function()
		KeyBinds._TestEnabled = nil
		KeyBinds.SetOverrides(nil)
		KeyBinds.Refresh()
	end)

	t.describe("rows", function()
		t.it("lists the 19 CONTROLS rows in order, with the design's labels and groups (Camera View since 2026-11-03)", function()
			if not InputConfig.GameplayNew then
				return -- the GameplayNewInput rollback has no Emote / Slide / Melee / Free Cursor rows
			end
			local ids: { string } = {}
			local groups: { [string]: number } = {}
			for _, row in KeyBinds.Actions do
				table.insert(ids, row.Id)
				groups[row.Group] = (groups[row.Group] or 0) + 1
				t.expect(KeyBinds.ById[row.Id]).toBe(row)
				t.expect(row.Hint ~= "").toBe(true)
			end
			t.expect(ids).toEqual(IDS)
			t.expect(groups).toEqual({ COMBAT = 6, MOVEMENT = 3, EQUIPMENT = 4, INTERFACE = 6 })
			t.expect(KeyBinds.ById.CameraView.Default).toEqual({ "P" })
			t.expect(KeyBinds.ById.CameraView.Source).toBe("Hud")
			t.expect(KeyBinds.ById.Fire.Label).toBe("Shoot")
			t.expect(KeyBinds.ById.SubWeapon.Label).toBe("Grenade")
			t.expect(KeyBinds.ById.Leaderboard.Label).toBe("Score-Board")
			t.expect(KeyBinds.ById.Slide.Label).toBe("Crouch / Slide")
		end)

		t.it("takes the defaults from InputConfig (keys, then mouse buttons) and the HUD's own keys", function()
			for _, row in KeyBinds.Actions do
				if row.Source == "Input" then
					local spec: any = nil
					for _, s in InputConfig.Actions do
						if s.Name == row.Id then
							spec = s
						end
					end
					t.expect(spec).never.toBeNil()
					local expected: { string } = {}
					for _, k in spec.Keys do
						table.insert(expected, k.Name)
					end
					for _, m in spec.MouseButtons do
						table.insert(expected, m.Name)
					end
					t.expect(row.Default).toEqual(expected)
				end
			end
			t.expect(KeyBinds.ById.Leaderboard.Default).toEqual({ "Tab" })
			t.expect(KeyBinds.ById.Lobby.Default).toEqual({ "L" })
			if InputConfig.GameplayNew then
				t.expect(KeyBinds.ById.FreeCursor.Default).toEqual({ "LeftAlt" })
				t.expect(KeyBinds.ById.Slide.Default).toEqual({ "C", "LeftControl" }) -- PLAN C8
				-- (2026-10-16, GameplayHUDNew D8) X alone; 4 / Q with InputConfig's HudNewInput = false
				t.expect(KeyBinds.ById.Special.Default).toEqual(if InputConfig.HudNew then { "X" } else { "Four", "Q" })
			end
			t.expect(KeyBinds.ById.Fire.Default).toEqual({ "MouseButton1" })
			t.expect(KeyBinds.ById.Squid.Default).toEqual({ "LeftShift", "RightShift" })
			t.expect(KeyBinds.Defaults()).toEqual(KeyBinds.Today()) -- nothing rebound = the shipped keys
		end)

		t.it("never binds a default key twice, and every default key can be bound", function()
			local seen: { [string]: string } = {}
			for _, row in KeyBinds.Actions do
				t.expect(#row.Default >= 1 and #row.Default <= KeyBinds.MaxKeys).toBe(true)
				for _, name in row.Default do
					if seen[name] ~= nil then
						t.fail(name .. " is the default of " .. seen[name] .. " and " .. row.Id)
					end
					seen[name] = row.Id
					t.expect(KeyBinds.IsKeyName(name)).toBe(true)
					t.expect(KeyBinds.IsReserved(name)).toBe(false)
				end
			end
			local ok, why = KeyBinds.validateBinds(KeyBinds.Defaults())
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
		end)
	end)

	t.describe("key names", function()
		t.it("shows the design's key caps", function()
			local cases = {
				MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB", LeftShift = "SHIFT", RightShift = "RSHIFT",
				Space = "SPACE", LeftControl = "LCTRL", Tab = "TAB", LeftAlt = "ALT", One = "1", Zero = "0", R = "R", F5 = "F5",
				CapsLock = "CAPS", KeypadOne = "NUM1",
			}
			for name, text in cases do
				t.expect(KeyBinds.DisplayName(name)).toBe(text)
			end
		end)

		t.it("knows keyboard keys and mouse buttons 1-3 only", function()
			for _, name in { "R", "Q", "Tab", "F1", "KeypadEnter", "Backspace", "MouseButton1", "MouseButton3" } do
				t.expect(KeyBinds.IsKeyName(name)).toBe(true)
			end
			for _, name in { "ButtonA", "DPadUp", "Thumbstick1", "Unknown", "MouseWheel", "MouseMovement", "World0", "Nope", "" } do
				t.expect(KeyBinds.IsKeyName(name)).toBe(false)
			end
			t.expect(KeyBinds.IsKeyName(nil)).toBe(false)
			t.expect(KeyBinds.InputOf("R")).toBe(Enum.KeyCode.R)
			t.expect(KeyBinds.InputOf("MouseButton2")).toBe(Enum.UserInputType.MouseButton2)
			t.expect(KeyBinds.NameOf(key("Q"))).toBe("Q")
			t.expect(KeyBinds.NameOf(mouse("MouseButton3"))).toBe("MouseButton3")
			t.expect(KeyBinds.NameOf(mouse("MouseWheel"))).toBeNil()
			t.expect(KeyBinds.NameOf({ UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode.ButtonA } :: any)).toBeNil()
		end)

		t.it("reserves Roblox's keys, K (Settings), the admin keys and movement", function()
			for _, name in { "Escape", "K", "F9", "F10", "F11", "F12", "LeftSuper", "RightSuper", "LeftMeta", "RightMeta", "Slash", "BackSlash", "RightBracket", "W", "A", "S", "D", "Up", "Down", "Left", "Right" } do
				t.expect(KeyBinds.IsReserved(name)).toBe(true)
				t.expect(KeyBinds.ReservedReason(name)).never.toBeNil()
			end
			for _, name in { "R", "Q", "E", "Tab", "LeftControl", "One", "MouseButton1", "Backspace" } do
				t.expect(KeyBinds.IsReserved(name)).toBe(false)
			end
			local overrides, result = KeyBinds.Set({}, "Jump", 2, "K")
			t.expect(result.Error).toBe("Reserved")
			t.expect(overrides).toEqual({})
			t.expect((KeyBinds.validateBinds({ Jump = { "Space", "Escape" } }))).toBe(false)
			-- a reserved key in stored data is dropped
			t.expect(KeyBinds.sanitize({ Reload = { "W", "T" } })).toEqual({ Reload = { "T" } })
		end)
	end)

	t.describe("the clash rule (D8)", function()
		t.it("puts a free key on an action and lets its old main key go", function()
			local overrides, result = KeyBinds.Set({}, "Reload", 1, "T")
			t.expect(result.Error).toBeNil()
			t.expect(overrides).toEqual({ Reload = { "T" } })
			t.expect(result.Changed).toEqual({ "Reload" })
			t.expect(result.Moved).toBeNil()
		end)

		t.it("moves a key from another action, whose default comes back when it is free", function()
			local first = KeyBinds.Set({}, "Reload", 1, "T")
			local overrides, result = KeyBinds.Set(first, "Melee", 1, "T")
			-- "T moved from Reload · Reload is back on R"
			t.expect(overrides).toEqual({ Melee = { "T" } })
			t.expect(result.Moved).toEqual({ Action = "Reload", Slot = 1 })
			t.expect(result.Restored).toEqual({ Action = "Reload", Key = "R" })
			t.expect(result.NoKey).toBeNil()
			t.expect(result.Changed).toEqual({ "Reload", "Melee" })
		end)

		t.it("leaves the other action with NO KEY when its default is taken", function()
			local overrides, result = KeyBinds.Set({}, "Melee", 1, "R")
			t.expect(overrides).toEqual({ Reload = {}, Melee = { "R" } })
			t.expect(result.Moved).toEqual({ Action = "Reload", Slot = 1 })
			t.expect(result.Restored).toBeNil()
			t.expect(result.NoKey).toBe("Reload")
			-- slot 2 of an action without keys sets its main
			local again = KeyBinds.Set(overrides, "Reload", 2, "Y")
			t.expect(KeyBinds.Resolve(again).Reload).toEqual({ "Y" })
		end)

		t.it("takes a spare quietly and moves the spare up when the main key goes", function()
			local spare, result = KeyBinds.Set({}, "Jump", 2, "RightShift")
			t.expect(KeyBinds.Resolve(spare).Squid).toEqual({ "LeftShift" })
			t.expect(KeyBinds.Resolve(spare).Jump).toEqual({ "Space", "RightShift" })
			t.expect(result.Moved).toEqual({ Action = "Squid", Slot = 2 })
			t.expect(result.NoKey).toBeNil()
			local main = KeyBinds.Set({}, "Reload", 1, "LeftShift")
			t.expect(KeyBinds.Resolve(main).Squid).toEqual({ "RightShift" })
		end)

		t.it("swaps the slots of a key the action already has and ignores a no-op", function()
			local swapped = KeyBinds.Set({}, "Squid", 1, "RightShift")
			t.expect(KeyBinds.Resolve(swapped).Squid).toEqual({ "RightShift", "LeftShift" })
			local same, result = KeyBinds.Set({}, "Squid", 1, "LeftShift")
			t.expect(same).toEqual({})
			t.expect(result.Changed).toEqual({})
			local lone = KeyBinds.Set({}, "Reload", 2, "R") -- a lone main key stays the main
			t.expect(lone).toEqual({})
		end)

		t.it("binds mouse buttons like keys", function()
			local overrides = KeyBinds.Set({}, "Fire", 2, "MouseButton3")
			local moved, result = KeyBinds.Set(overrides, "Melee", 1, "MouseButton1")
			local binds = KeyBinds.Resolve(moved)
			t.expect(binds.Fire).toEqual({ "MouseButton3" }) -- its spare moved up
			t.expect(binds.Melee).toEqual({ "MouseButton1" })
			t.expect(result.Moved).toEqual({ Action = "Fire", Slot = 1 })
		end)

		-- (2026-11-18, NewInkShot Settings D24: the trash) slot 1 now empties the whole row (it was "MainRequired")
		t.it("clears the spare, or with slot 1 the whole row (no key)", function()
			local cleared, result = KeyBinds.Clear({}, "Squid", 2)
			t.expect(cleared).toEqual({ Squid = { "LeftShift" } })
			t.expect(result.Changed).toEqual({ "Squid" })
			local emptied, main = KeyBinds.Clear({}, "Squid", 1)
			t.expect(main.Error).toBeNil()
			t.expect(emptied).toEqual({ Squid = {} })
			t.expect(KeyBinds.Resolve(emptied).Squid).toEqual({})
			local nothing = KeyBinds.Clear({}, "Reload")
			t.expect(nothing).toEqual({})
		end)

		t.it("resets an action to its defaults, taking them back from whoever holds them", function()
			local taken = KeyBinds.Set({}, "Melee", 1, "R") -- Reload has no key now
			local reset, result = KeyBinds.Reset(taken, "Reload")
			t.expect(reset).toEqual({}) -- Melee lost R and got its own F back
			t.expect(result.Moved).toEqual({ Action = "Melee", Slot = 1 })
			t.expect(result.Restored).toEqual({ Action = "Melee", Key = "F" })
			t.expect(result.Changed).toEqual({ "Reload", "Melee" })
		end)

		t.it("refuses unknown actions, slots and keys without changing anything", function()
			local base = KeyBinds.Set({}, "Reload", 1, "T")
			for _, case in {
				{ "Mystery", 1, "T", "UnknownAction" },
				{ "Reload", 3, "T", "BadSlot" },
				{ "Reload", 1, "ButtonA", "BadKey" },
				{ "Reload", 1, "Escape", "Reserved" },
			} do
				local overrides, result = KeyBinds.Set(base, case[1] :: string, case[2] :: number, case[3] :: string)
				t.expect(result.Error).toBe(case[4])
				t.expect(overrides).toEqual({ Reload = { "T" } })
			end
		end)
	end)

	t.describe("stored form", function()
		t.it("resolves stored rows over the defaults: stored rows win a key, bad entries are dropped", function()
			local binds = KeyBinds.Resolve({ Reload = { "M", "M", "Escape", "Nope" }, Mystery = { "Q" }, Jump = "Space", Lobby = {} } :: any)
			t.expect(binds.Reload).toEqual({ "M" })
			t.expect(binds.Map).toEqual({}) -- its only default (M) is a stored row's
			t.expect(binds.Jump).toEqual({ "Space" })
			t.expect(binds.Lobby).toEqual({}) -- a stored {} is "no key"
			t.expect(binds.Mystery).toBeNil()
			-- a stored row with nothing usable keeps its defaults
			t.expect(KeyBinds.Resolve({ Reload = { "Escape" } }).Reload).toEqual({ "R" })
		end)

		t.it("stores only the rows that differ from the defaults", function()
			t.expect(KeyBinds.Compact(KeyBinds.Defaults())).toEqual({})
			t.expect(KeyBinds.sanitize({ Reload = { "R" }, Melee = { "T" } })).toEqual({ Melee = { "T" } })
			t.expect(KeyBinds.sanitize("garbage")).toEqual({})
			t.expect(KeyBinds.sanitize(nil)).toEqual({})
			t.expect(KeyBinds.sanitize({ [1] = { "T" }, Reload = { [2] = "T" } } :: any)).toEqual({})
		end)

		t.it("validates sent and stored tables strictly", function()
			t.expect((KeyBinds.validateBinds({}))).toBe(true)
			t.expect((KeyBinds.validateBinds({ Reload = { "T" }, Lobby = {}, Fire = { "MouseButton1", "F" } }))).toBe(true)
			local tooMany: { [string]: any } = {}
			for i = 1, KeyBinds.MaxActions + 1 do
				tooMany["Row" .. i] = {}
			end
			for index, bad in {
				"R",
				{ Reload = "T" },
				{ Mystery = { "T" } },
				{ Reload = { "T", "Y", "U" } },
				{ Reload = { "T" }, Melee = { "T" } },
				{ Reload = { "NoSuchKey" } },
				{ Reload = { 1 } },
				{ [1] = { "T" } },
				tooMany,
			} :: { any } do
				if (KeyBinds.validateBinds(bad)) then
					t.fail("bad KeyBinds case " .. index .. " was accepted")
				end
			end
			t.expect((KeyBinds.validateRequest({ Version = KeyBinds.Version, Binds = { Reload = { "T" } } }))).toBe(true)
			for index, bad in {
				{ Binds = {} },
				{ Version = 2, Binds = {} },
				{ Version = "1", Binds = {} },
				{ Version = KeyBinds.Version },
				{ Version = KeyBinds.Version, Binds = {}, Extra = true },
				{ Version = KeyBinds.Version, Binds = { Reload = { "QaNoSuchKey" } } },
				"payload",
			} :: { any } do
				if (KeyBinds.validateRequest(bad)) then
					t.fail("bad request case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("live store", function()
		t.it("starts at the shipped keys: nothing rebound, no InputBindings overrides, no glyph overrides", function()
			t.expect(KeyBinds.Overrides()).toEqual({})
			t.expect(KeyBinds.All()).toEqual(KeyBinds.Defaults())
			t.expect(KeyBinds.InputOverrides()).toBeNil()
			for _, row in KeyBinds.Actions do
				t.expect(KeyBinds.Rebound(row.Id)).toBeNil()
				t.expect(KeyBinds.GlyphInputs(row.Id)).toBeNil()
			end
			t.expect(KeyBinds.Matches("Lobby", key("L"))).toBe(true)
			t.expect(KeyBinds.Matches("Leaderboard", key("Tab"))).toBe(true)
			t.expect(KeyBinds.Matches("Lobby", key("T"))).toBe(false)
			t.expect(KeyBinds.Matches("Mystery", key("L"))).toBe(false)
		end)

		t.it("puts stored rows in force and fires Changed with the ids that changed", function()
			local fired: { { string } } = {}
			local connection = KeyBinds.Changed:Connect(function(ids: { string })
				table.insert(fired, ids)
			end)
			local changed = KeyBinds.SetOverrides({ Reload = { "T" }, Fire = { "Y", "MouseButton1" }, Leaderboard = { "CapsLock" }, Lobby = {} })
			connection:Disconnect()
			t.expect(changed).toEqual({ "Fire", "Reload", "Leaderboard", "Lobby" })
			t.expect(fired).toEqual({ { "Fire", "Reload", "Leaderboard", "Lobby" } })
			t.expect(KeyBinds.Get("Reload")).toEqual({ "T" })
			t.expect(KeyBinds.Rebound("Reload")).toEqual({ "T" })
			t.expect(KeyBinds.Rebound("Jump")).toBeNil()
			t.expect(KeyBinds.Matches("Leaderboard", key("CapsLock"))).toBe(true)
			t.expect(KeyBinds.Matches("Leaderboard", key("Tab"))).toBe(false)
			t.expect(KeyBinds.Matches("Lobby", key("L"))).toBe(false)
			t.expect(KeyBinds.GlyphInputs("Fire")).toEqual({ Enum.KeyCode.Y, Enum.UserInputType.MouseButton1 })
			t.expect(KeyBinds.GlyphInputs("Leaderboard")).toBeNil() -- not an InputConfig action
			local inputs = KeyBinds.InputOverrides() :: any
			t.expect(inputs.Reload).toEqual({ Keys = { Enum.KeyCode.T }, MouseButtons = {} })
			t.expect(inputs.Fire).toEqual({ Keys = { Enum.KeyCode.Y }, MouseButtons = { Enum.UserInputType.MouseButton1 } })
			-- a stored row takes a key from a row left at its defaults (F is Melee's): that row has none
			KeyBinds.SetOverrides({ Fire = { "F" } })
			t.expect(KeyBinds.Get("Melee")).toEqual({})
			t.expect(inputs.Leaderboard).toBeNil()
			t.expect(inputs.Jump).toBeNil()
			-- the same rows again change nothing
			t.expect(KeyBinds.SetOverrides(KeyBinds.Overrides())).toEqual({})
		end)

		t.it("Enabled = false puts the shipped keys back everywhere (and Changed says so)", function()
			KeyBinds.SetOverrides({ Reload = { "T" } })
			local fired: { { string } } = {}
			local connection = KeyBinds.Changed:Connect(function(ids: { string })
				table.insert(fired, ids)
			end)
			KeyBinds._TestEnabled = false
			KeyBinds.Refresh()
			t.expect(KeyBinds.IsEnabled()).toBe(false)
			t.expect(KeyBinds.Get("Reload")).toEqual({ "R" })
			t.expect(KeyBinds.Rebound("Reload")).toBeNil()
			t.expect(KeyBinds.InputOverrides()).toBeNil()
			t.expect(KeyBinds.Overrides()).toEqual({ Reload = { "T" } }) -- kept for when it is back on
			KeyBinds._TestEnabled = nil
			KeyBinds.Refresh()
			connection:Disconnect()
			t.expect(fired).toEqual({ { "Reload" }, { "Reload" } })
			t.expect(KeyBinds.Get("Reload")).toEqual({ "T" })
		end)
	end)
end
