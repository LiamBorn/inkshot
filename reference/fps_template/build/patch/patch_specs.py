# Exact-match spec edits for the FPS template port (each old string must match once).
import os, sys
root = sys.argv[1]
before, after = os.path.join(root, "specs/before"), os.path.join(root, "specs/after")
EDITS = {
"InputCamera.FirstPerson.spec.lua": [(
'''		-- (2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
		-- inside the game") outside Studio the camera stays third person; the saved value is not touched
		t.it("is Studio-only: allowedView keeps live games in the third person whatever the saved view", function()
			t.expect(FIRST.StudioOnly).toBe(true)
			t.expect(FirstPerson.allowedView("First", true)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", true)).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false)).toBe("Third")
			t.expect(FirstPerson.allowedView("Third", false)).toBe("Third")
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false), "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", true), "Kid", false, {})).toBe(true)
		end)''',
'''		-- (2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
		-- inside the game") was Studio-only; (2026-11-03, user request, FPS template port: "Users will be able to switch
		-- from 3rd person to 1st person shooting") StudioOnly is false: live games may use first person. StudioOnly = true
		-- is the rollback (allowedView then answers "Third" outside Studio, the saved value untouched).
		t.it("is open in live games since 2026-11-03: allowedView passes the saved view in and out of Studio", function()
			t.expect(FIRST.StudioOnly).toBe(false)
			t.expect(FirstPerson.allowedView("First", true)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", true)).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", false)).toBe("Third")
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false), "Kid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", true), "Kid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false), "Squid", false, {})).toBe(false) -- ink mode stays third person
		end)'''),
],
"InputCamera.KeyBinds.spec.lua": [
('''	"Slot1", "Slot2", "Slot3", "Special", "Emote", "Map", "Leaderboard", "Lobby", "FreeCursor",
}''',
'''	"Slot1", "Slot2", "Slot3", "Special", "Emote", "Map", "Leaderboard", "Lobby", "FreeCursor",
	"CameraView", -- (2026-11-03, FPS template port) the first / third person key (P)
}'''),
('''		t.it("lists the 18 CONTROLS rows in order, with the design's labels and groups", function()''',
'''		t.it("lists the 19 CONTROLS rows in order, with the design's labels and groups (Camera View since 2026-11-03)", function()'''),
('''			t.expect(groups).toEqual({ COMBAT = 6, MOVEMENT = 3, EQUIPMENT = 4, INTERFACE = 5 })''',
'''			t.expect(groups).toEqual({ COMBAT = 6, MOVEMENT = 3, EQUIPMENT = 4, INTERFACE = 6 })
			t.expect(KeyBinds.ById.CameraView.Default).toEqual({ "P" })
			t.expect(KeyBinds.ById.CameraView.Source).toBe("Hud")'''),
],
"Menus.SettingsFinal.spec.lua": [
('''		t.it("has the 18 binds with their pad buttons, and none on touch (D15)", function()''',
'''		t.it("has the 19 binds with their pad buttons, and none on touch (D15; Camera View since 2026-11-03)", function()'''),
('''			t.expect(#binds("KeyboardMouse")).toBe(18)
			t.expect(#binds("Gamepad")).toBe(18)''',
'''			t.expect(#binds("KeyboardMouse")).toBe(19)
			t.expect(#binds("Gamepad")).toBe(19)'''),
('''			t.expect(glyphs.Lobby).toBe("—")
		end)''',
'''			t.expect(glyphs.Lobby).toBe("—")
			t.expect(glyphs.CameraView).toBe("—") -- (2026-11-03) keyboard only; pads use the CAMERA VIEW row
		end)
		-- (2026-11-03, FPS template port) CAMERA VIEW (3RD / 1ST PERSON) after TOGGLE SQUID, a picker (stepper on touch)
		t.it("lists CAMERA VIEW in CONTROLS after TOGGLE SQUID, on every device", function()
			for _, device in { "KeyboardMouse", "Gamepad", "Touch" } do
				local items = FinalLayout.items(4, device)
				local at: number? = nil
				for index, item in items do
					if item.Key == "CameraView" then
						at = index
					end
				end
				t.expect(at).never.toBeNil()
				t.expect(items[(at :: number) - 1].Key).toBe("ToggleSquid")
				local kind = FinalLayout.rowKind(items[at :: number], SettingsLayout.findRow("CameraView"), device)
				t.expect(kind).toBe(if device == "Touch" then "Stepper" else "Picker")
			end
		end)'''),
],
"Menus.SettingsInkShot.spec.lua": [
('''		t.it("hides Third Person Camera outside Studio (first person is Studio-only)", function()
			local world = build("KeyboardMouse", false)
			t.expect(table.find(bridge(world, "State").Rows, "CameraView")).toBeNil()
			destroy(world)
		end)''',
'''		-- (2026-11-03, FPS template port) first person is live: the row shows outside Studio too (was hidden 10-11..11-03)
		t.it("lists Third Person Camera outside Studio too (first person is live since 2026-11-03)", function()
			local world = build("KeyboardMouse", false)
			t.expect(table.find(bridge(world, "State").Rows, "CameraView")).never.toBeNil()
			destroy(world)
		end)'''),
],
"Menus.SettingsVisibility.spec.lua": [
('''		t.it("lists Camera view in Studio only (CameraConfig.FirstPerson.StudioOnly)", function()
			local row = SettingsLayout.findRow("CameraView") :: SettingsLayout.Row
			t.expect(CameraConfig.FirstPerson.StudioOnly).toBe(true)
			t.expect(row.StudioOnly).toBe(true)
			for _, device in DEVICES do
				t.expect(SettingsLayout.isRowShown(row, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(row, device, false)).toBe(false)
				t.expect(SettingsLayout.isRowShown(row, device, nil)).toBe(RunService:IsStudio())
			end
		end)''',
'''		-- (2026-11-03, FPS template port) Camera view is live for everyone (CameraConfig.FirstPerson.StudioOnly false); the
		-- StudioOnly rule itself stays (a Studio-only copy of the row still needs Studio): StudioOnly = true is the rollback
		t.it("lists Camera view everywhere since 2026-11-03; a StudioOnly row still needs Studio", function()
			local row = SettingsLayout.findRow("CameraView") :: SettingsLayout.Row
			t.expect(CameraConfig.FirstPerson.StudioOnly).toBe(false)
			t.expect(row.StudioOnly).toBeNil()
			local studioOnly = table.clone(row) :: any
			studioOnly.StudioOnly = true
			for _, device in DEVICES do
				t.expect(SettingsLayout.isRowShown(row, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(row, device, false)).toBe(true)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, false)).toBe(false)
				t.expect(SettingsLayout.isRowShown(studioOnly, device, nil)).toBe(RunService:IsStudio())
			end
		end)'''),
('''		t.it("hides Camera view outside Studio: Field of view takes the first slot, focus and RESET follow", function()
			if template() == nil then
				return
			end
			local live = designer({ Device = "Gamepad", Studio = false })
			t.expect(live.Screen:HandleTab(1)).toBe(true)
			t.expect(live.Screen:GetActiveGroup()).toBe("Camera")
			t.expect(live.Screen:GetRow("CameraView").Root.Visible).toBe(false)
			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "InvertY", "AimFovScale" })
			local tabs = (live.Gui :: any).Screen.Tabs
			t.expect(live.Screen:DefaultFocus()).toBe(live.Screen:GetRow("FieldOfView").Hit)
			t.expect(live.Screen:GetRow("FieldOfView").Hit.NextSelectionUp).toBe(tabs.CameraBtn)
			t.expect(tabs.CameraBtn.NextSelectionDown).toBe(live.Screen:GetRow("FieldOfView").Hit)
			live.Source:Set("CameraView", "First") -- a saved Studio choice
			live.Source:Set("FieldOfView", 95)
			local Kit = require(Menus.Kit)
			t.expect(Kit.activate((live.Gui :: any).Screen.List.ResetBtn)).toBe(true)
			t.expect(live.Source.Values.FieldOfView).toBe(82)
			t.expect(live.Source.Values.CameraView).toBe("First") -- kept (the camera ignores it outside Studio)
			destroy(live)''',
'''		-- (2026-11-03, FPS template port) first person is live: Camera view shows outside Studio too, takes the first slot,
		-- focus starts on it and RESET puts it back to third person (it was hidden outside Studio 10-11..11-03)
		t.it("shows Camera view outside Studio too: first slot, focus and RESET follow", function()
			if template() == nil then
				return
			end
			local live = designer({ Device = "Gamepad", Studio = false })
			t.expect(live.Screen:HandleTab(1)).toBe(true)
			t.expect(live.Screen:GetActiveGroup()).toBe("Camera")
			t.expect(live.Screen:GetRow("CameraView").Root.Visible).toBe(true)
			t.expect(shownKeys(t, live, "Camera")).toEqual({ "CameraView", "FieldOfView", "InvertY", "AimFovScale" })
			local tabs = (live.Gui :: any).Screen.Tabs
			t.expect(live.Screen:DefaultFocus()).toBe(live.Screen:GetRow("CameraView").Hit)
			t.expect(live.Screen:GetRow("CameraView").Hit.NextSelectionUp).toBe(tabs.CameraBtn)
			t.expect(tabs.CameraBtn.NextSelectionDown).toBe(live.Screen:GetRow("CameraView").Hit)
			live.Source:Set("CameraView", "First")
			live.Source:Set("FieldOfView", 95)
			local Kit = require(Menus.Kit)
			t.expect(Kit.activate((live.Gui :: any).Screen.List.ResetBtn)).toBe(true)
			t.expect(live.Source.Values.FieldOfView).toBe(82)
			t.expect(live.Source.Values.CameraView).toBe("Third") -- a shown row resets to its default
			destroy(live)'''),
('''				if group.Id == "Camera" then
					table.insert(groups, { Id = group.Id, Label = group.Label, Icon = group.Icon, Rows = { SettingsLayout.findRow("CameraView") :: SettingsLayout.Row } })''',
'''				if group.Id == "Camera" then
					-- (2026-11-03) Camera view is live now: a Studio-only copy of it empties the tab outside Studio
					local hidden = table.clone(SettingsLayout.findRow("CameraView") :: SettingsLayout.Row) :: any
					hidden.StudioOnly = true
					table.insert(groups, { Id = group.Id, Label = group.Label, Icon = group.Icon, Rows = { hidden } })'''),
('''			screen:HandleTab(1)
			t.expect(row("CameraView").Visible).toBe(false)
			t.expect(row("FieldOfView").Visible).toBe(true)
			t.expect(screen:DefaultFocus()).toBe(row("FieldOfView"))''',
'''			screen:HandleTab(1)
			t.expect(row("CameraView").Visible).toBe(true) -- (2026-11-03) live for everyone
			t.expect(row("FieldOfView").Visible).toBe(true)
			t.expect(screen:DefaultFocus()).toBe(row("CameraView"))'''),
],
"AudioFX.AudioBuses.spec.lua": [
('''	"SplatlingSpin", "SplatlingReady", "SplatlingWind", "EmptyClick", "WeaponSwitch", "ReloadStart", "ReloadEnd",
}''',
'''	"SplatlingSpin", "SplatlingReady", "SplatlingWind", "EmptyClick", "WeaponSwitch", "ReloadStart", "ReloadEnd",
	-- (2026-11-03, FPS template port) the first-person rigs' animation-marker sounds (CharacterVisualController FpsViewModel)
	"FpsBlasterEquip", "FpsBlasterMagOut", "FpsBlasterMagIn", "FpsBlasterShoot1", "FpsBlasterShoot2", "FpsBlasterShoot3",
	"FpsAutoBlasterEquip", "FpsAutoBlasterMagOut", "FpsAutoBlasterMagIn", "FpsAutoBlasterCharger",
	"FpsAutoBlasterShoot1", "FpsAutoBlasterShoot2", "FpsAutoBlasterShoot3",
}'''),
],
}
for name, edits in EDITS.items():
    s = open(os.path.join(before, name), encoding="utf-8").read()
    for old, new in edits:
        n = s.count(old)
        if n != 1:
            raise SystemExit("%s: hunk matched %d times: %s" % (name, n, old[:120]))
        s = s.replace(old, new)
    open(os.path.join(after, name), "w", encoding="utf-8").write(s)
    c = 0
    for x in s.encode("utf-8"):
        c = (c * 31 + x) % 4294967296
    print(name, len(s.encode("utf-8")), c)
