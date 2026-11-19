--!strict
-- (2026-11-18, NewInkShot Settings build; reference/settings_newinkshot/build/binder/CHANGES.md) Menus/Model/TabsLayout: the five
-- tabs and their row order (PLAN §4, ★ D10 SHOOT, ★ D13 the kept live rows, ★ D14 the 🔧 rows left out, ★ D15 no KEYBINDS on
-- touch), the device filters, "hide until available" for a missing field, and the value maths in game units (★ D7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Menus = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus
local TabsLayout = require(Menus.Model.TabsLayout)

local function ids(rows: { any }): { string }
	local list = {}
	for _, row in rows do
		table.insert(list, row.Id)
	end
	return list
end

-- every field the tabs use, present (the 🆕 ones included), so the order checks don't depend on the systems push
local function allFields(): { [string]: any }
	local fields = table.clone(SettingsConfig.Fields :: any)
	for name, spec in {
		ControllerDeadzone = { Kind = "number", Default = 0.11, Min = 0, Max = 0.5 },
		ScrollWheelEquip = { Kind = "boolean", Default = true },
		ToggleMatchInfo = { Kind = "boolean", Default = false },
		ReducedVignettes = { Kind = "boolean", Default = false },
		ShowDeathEffects = { Kind = "boolean", Default = true },
		ShowNametags = { Kind = "boolean", Default = true },
		DamageMarkerType = { Kind = "enum", Default = "Stacked", Values = { "Stacked", "Static", "Off" } },
		OverrideSpecial = { Kind = "boolean", Default = false },
	} do
		if fields[name] == nil then
			fields[name] = spec
		end
	end
	return fields
end

return function(t: TestKit.Context)
	t.describe("TabsLayout", function()
		t.it("has the five tabs in the frames' order", function()
			local list, labels = {}, {}
			for _, tab in TabsLayout.Tabs do
				table.insert(list, tab.Id)
				table.insert(labels, tab.Label)
			end
			t.expect(list).toEqual({ "General", "Visuals", "Keybinds", "Crosshair", "Audio" })
			t.expect(labels).toEqual({ "GENERAL", "VISUALS", "KEYBINDS", "CROSSHAIR", "AUDIO" })
		end)

		t.it("leaves the four 🔧 rows out (★ D14)", function()
			local hidden = 0
			for _ in TabsLayout.HIDDEN do
				hidden += 1
			end
			t.expect(hidden).toBe(4)
			for _, tab in TabsLayout.Tabs do
				for _, row in tab.Rows do
					t.expect(TabsLayout.HIDDEN[row.Title]).toBeNil()
				end
			end
		end)

		t.it("lists GENERAL's frame rows first, then the kept live rows (★ D13)", function()
			local rows = ids(TabsLayout.rows("General", "KeyboardMouse", { Fields = allFields(), Studio = true, CanPickR15 = false }))
			t.expect(rows[1]).toBe("FieldOfView")
			t.expect(rows[2]).toBe("GamepadSensitivity")
			t.expect(rows[3]).toBe("ControllerDeadzone")
			t.expect(rows[4]).toBe("ScrollWheelEquip")
			t.expect(rows[5]).toBe("ToggleMatchInfo")
			t.expect(rows[6]).toBe("MouseSensitivity")
			t.expect(table.find(rows, "TouchSensitivity")).toBeNil() -- touch only
			t.expect(table.find(rows, "AimAssist")).toBeNil() -- pad / touch only
			t.expect(table.find(rows, "ToggleAim")).never.toBeNil() -- mouse only
			t.expect(table.find(rows, "AvatarRig")).toBeNil() -- only for players who may pick R15
		end)

		t.it("filters by device", function()
			local fields = allFields()
			local pad = ids(TabsLayout.rows("General", "Gamepad", { Fields = fields, Studio = true, CanPickR15 = false }))
			t.expect(table.find(pad, "AimAssist")).never.toBeNil()
			t.expect(table.find(pad, "MouseSensitivity")).toBeNil()
			t.expect(table.find(pad, "ToggleAim")).toBeNil()
			local touch = ids(TabsLayout.rows("General", "Touch", { Fields = fields, Studio = true, CanPickR15 = false }))
			t.expect(table.find(touch, "TouchSensitivity")).never.toBeNil()
			local rig = ids(TabsLayout.rows("General", "KeyboardMouse", { Fields = fields, Studio = true, CanPickR15 = true }))
			t.expect(table.find(rig, "AvatarRig")).never.toBeNil()
		end)

		t.it("has no KEYBINDS tab on touch (★ D15)", function()
			local list = {}
			for _, tab in TabsLayout.tabs("Touch") do
				table.insert(list, tab.Id)
			end
			t.expect(list).toEqual({ "General", "Visuals", "Crosshair", "Audio" })
			t.expect(#TabsLayout.rows("Keybinds", "Touch")).toBe(0)
			t.expect(#TabsLayout.tabs("KeyboardMouse")).toBe(5)
		end)

		t.it("lists the frame's 8 binds, then the 10 other live binds (★ D10 SHOOT)", function()
			local binds = {}
			for _, id in { "Zoom", "Jump", "Fire", "Inspect", "Reload", "Slide", "Slot1", "Slot2", "Slot3", "SubWeapon", "Melee", "Squid",
				"Special", "Emote", "Map", "Leaderboard", "Lobby", "FreeCursor" } do
				binds[id] = { Id = id }
			end
			local rows = TabsLayout.rows("Keybinds", "KeyboardMouse", { Binds = binds })
			local actions, titles = {}, {}
			for _, row in rows do
				table.insert(actions, row.Action)
				table.insert(titles, row.Title)
			end
			t.expect(actions).toEqual({ "Zoom", "Jump", "Fire", "Inspect", "Reload", "Slide", "Slot1", "Slot2", "Slot3", "SubWeapon", "Melee",
				"Squid", "Special", "Emote", "Map", "Leaderboard", "Lobby", "FreeCursor" })
			t.expect(titles[3]).toBe("SHOOT")
			binds.FreeCursor = nil
			t.expect(#TabsLayout.rows("Keybinds", "KeyboardMouse", { Binds = binds })).toBe(17) -- an action not in this build
		end)

		t.it("hides a row until its field exists", function()
			local fields = table.clone(SettingsConfig.Fields :: any)
			fields.ControllerDeadzone = nil
			fields.DamageMarkerType = nil
			local general = ids(TabsLayout.rows("General", "Gamepad", { Fields = fields, Studio = true, CanPickR15 = false }))
			t.expect(table.find(general, "ControllerDeadzone")).toBeNil()
			t.expect(table.find(general, "FieldOfView")).never.toBeNil()
			local visuals = ids(TabsLayout.rows("Visuals", "KeyboardMouse", { Fields = fields, Studio = true }))
			t.expect(table.find(visuals, "DamageMarkerType")).toBeNil()
			fields.ControllerDeadzone = { Kind = "number", Default = 0.11, Min = 0, Max = 0.5 }
			general = ids(TabsLayout.rows("General", "Gamepad", { Fields = fields, Studio = true, CanPickR15 = false }))
			t.expect(table.find(general, "ControllerDeadzone")).toBe(3)
		end)

		t.it("prints values in game units (★ D7)", function()
			local fields = allFields()
			local function row(tabId: string, id: string): any
				for _, r in TabsLayout.findTab(tabId).Rows do
					if r.Id == id then
						return r
					end
				end
				return nil
			end
			t.expect(TabsLayout.format(row("General", "FieldOfView"), 82)).toBe("82")
			t.expect(TabsLayout.format(row("General", "GamepadSensitivity"), 1)).toBe("1.00")
			t.expect(TabsLayout.format(row("General", "ControllerDeadzone"), 0.11)).toBe("0.11")
			t.expect(TabsLayout.format(row("General", "UiScale"), 1)).toBe("100%")
			t.expect(TabsLayout.format(row("Audio", "MasterVolume"), 0.8)).toBe("80%")
			t.expect(TabsLayout.format(row("Crosshair", "CrosshairOutlineT"), 0.2)).toBe("80%") -- shows the opacity
			t.expect(TabsLayout.format(row("General", "ToggleAim"), false)).toBe("HOLD")
			t.expect(TabsLayout.format(row("Visuals", "ColorblindInks"), true)).toBe("COLOR-BLIND")
			t.expect(TabsLayout.format(row("Visuals", "CameraShake"), 1)).toBe("ON")
			local fov = row("General", "FieldOfView")
			t.expect(TabsLayout.nudge(fov, 100, 1, fields)).toBe(100)
			t.expect(TabsLayout.nudge(fov, 82, -1, fields)).toBe(81)
			t.expect(TabsLayout.nudge(row("Audio", "MasterVolume"), 0.8, 1, fields)).toBeCloseTo(0.85, 1e-6)
			t.expect(TabsLayout.nudge(row("Crosshair", "CrosshairOutlineT"), 0.2, 1, fields)).toBeCloseTo(0.15, 1e-6)
			t.expect(TabsLayout.fraction(fov, 82, fields)).toBeCloseTo(17 / 35, 1e-6)
			t.expect(TabsLayout.valueAt(fov, 17 / 35, fields)).toBe(82)
			t.expect(TabsLayout.toggled(row("Visuals", "CameraShake"), false)).toBe(0)
		end)

		t.it("gives the binding a row for every field the tabs edit", function()
			local keys = {}
			for _, r in TabsLayout.bindingRows(allFields()) do
				keys[r.Key] = r
			end
			for _, name in { "FieldOfView", "ControllerDeadzone", "CrosshairR", "CrosshairG", "CrosshairB", "MatchView", "CameraView",
				"ColorblindInks", "DamageMarkerType", "UiVolume" } do
				t.expect(keys[name]).never.toBeNil()
			end
			t.expect(keys.ControllerDeadzone.Step).toBe(0.01)
			t.expect(keys.DamageMarkerType.Kind).toBe("Choice")
		end)
	end)
end
