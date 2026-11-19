--!strict
-- (2026-11-02, FinalSettings build; reference/final_settings/build/screen/CHANGES.md) Menus/Model/FinalLayout and
-- Menus/Screens/SettingsFinal on a script-free copy of the FinalSettings template (StarterGui.UI.SettingsScreen once it
-- is the Final design, else Drafts.SettingsScreen_Final, else the code-built SettingsFinal.StandIn; Edit mode, frozen
-- clock): the four pages per device (Language / Announcer hidden, Aim Mode / Aim Assist, no binds on touch), the
-- layouts (board, TV x0.92, phone / tablet touch), M1 open stagger and the idle stop, M2 tab switch with the
-- selected-tab splat, M13 close (fold, dry, values written back), M15 scrolling with soft edges, SAVE (toast + ink),
-- RESET (SURE? first, defaults, disarm), the pad (ring on row 1, X / Y), and "no dead buttons".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = Controllers.UIController.Menus
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local SettingsBinding = require(Menus.Model.SettingsBinding)
local SettingsLayout = require(Menus.Model.SettingsLayout)
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local FinalLayout = require(Menus.Model.FinalLayout)
local SettingsFinal = require(Menus.Screens.SettingsFinal)
local StandIn = require(Menus.Screens.SettingsFinal.StandIn)

local function template(): (ScreenGui, string)
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("SettingsScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live, "live"
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("SettingsScreen_Final") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft, "draft"
	end
	return StandIn.template(), "stand-in"
end

type World = { App: any, Gui: ScreenGui, Screen: any, Values: { [string]: any }, Canvas: Frame, Backs: { number }, Device: { string } }

local function build(device: string?): World
	local values: { [string]: any } = SettingsSchema.defaults() :: any
	local source: any = { Changed = Signal.new() }
	function source.GetValue(_self: any, key: string): any
		return values[key]
	end
	function source.Set(_self: any, key: string, value: any)
		local ok, clean = SettingsSchema.sanitizeValue(key, value)
		if ok and values[key] ~= clean then
			values[key] = clean
			source.Changed:Fire(key, clean)
		end
	end
	local backs, current = { 0 }, { device or "KeyboardMouse" }
	local app: any = {
		Settings = SettingsBinding.new(source),
		DeviceChanged = Signal.new(),
		GetDevice = function()
			return current[1]
		end,
		GetPadStyle = function()
			return "Xbox"
		end,
		Back = function()
			backs[1] += 1
		end,
		Toast = function() end,
		Cue = function() end,
		Studio = true,
	}
	local source_, _ = template()
	local gui = ScreenCloner.CloneScreen(source_, nil, 57)
	local canvas = Instance.new("Frame")
	local screen = SettingsFinal.new(app, canvas, gui, nil)
	return { App = app, Gui = gui, Screen = screen, Values = values, Canvas = canvas, Backs = backs, Device = current }
end

local function destroy(world: World)
	world.Screen:Destroy()
	world.App.Settings:Destroy()
	world.Gui:Destroy()
	world.Canvas:Destroy()
end

local function bridge(world: World, ...: any): any
	return (world.Gui:FindFirstChild("FinalBridge") :: BindableFunction):Invoke(...)
end

-- open on a frozen clock and render `seconds` after the reveal
local function openAt(world: World, seconds: number?)
	bridge(world, "Freeze", 1000)
	world.Screen:Show()
	bridge(world, "At", seconds or 3)
end

local function keysOf(items: { any }): { string }
	local keys = {}
	for _, item in items do
		table.insert(keys, item.Key or item.Action or item.Label)
	end
	return keys
end

-- (2026-11-06) ... and the screen lists it (SettingsLayout.isRowShown on keyboard + mouse in Studio, the build() world):
-- Camera view is Unlisted while CameraConfig.FirstPerson.ForceInMatch
local function exists(item: any): boolean
	if item.Kind ~= "Setting" then
		return true
	end
	local row = SettingsLayout.findRow(item.Key)
	return row ~= nil and SettingsLayout.isRowShown(row, "KeyboardMouse", true)
end

return function(t: TestKit.Context)
	t.describe("FinalLayout", function()
		t.it("has the four pages and no Account page", function()
			local ids = {}
			for _, tab in FinalLayout.Tabs do
				table.insert(ids, tab.Id)
			end
			t.expect(ids).toEqual({ "General", "Audio", "Graphics", "Controls" })
			t.expect(FinalLayout.Tabs[1].Subtitle).toBe("Tune how InkShot looks, sounds and plays.")
		end)
		t.it("hides Language (D7) and Announcer (D8)", function()
			for _, tab in FinalLayout.Tabs do
				for _, item in tab.Items do
					t.expect(item.Label ~= "LANGUAGE" and item.Label ~= "ANNOUNCER").toBe(true)
				end
			end
			t.expect(FinalLayout.HIDDEN.Language).never.toBeNil()
			t.expect(FinalLayout.HIDDEN.Announcer).never.toBeNil()
		end)
		t.it("lists GENERAL and AUDIO in the ★ order", function()
			-- (2026-11-08, PartyUI round 2, D18; AVATAR TYPE: reference/avatar_r6) that row is only for players who may pick R15 (here: no player)
			local general = { "MusicVolume", "SfxVolume", "CameraShake", "ShowFps", "GraphicsQuality", "PartyInvites" }
			if require(game:GetService("ReplicatedStorage").Shared.Characters.RigChoice).canPickR15(0, false) then
				table.insert(general, #general, "AvatarRig")
			end
			t.expect(keysOf(FinalLayout.items(1, "KeyboardMouse"))).toEqual(general)
			t.expect(keysOf(FinalLayout.items(2, "KeyboardMouse"))).toEqual({
				"MasterVolume", "MusicVolume", "SfxVolume", "WeaponsVolume", "MovementVolume", "UiVolume", "HitSounds", "MuteInBackground",
			})
		end)
		-- (2026-11-08, PartyUI round 2, D18) PARTY INVITES closes GENERAL: a picker (a stepper on touch) over EVERYONE / FRIENDS / NOBODY
		t.it("lists PARTY INVITES in GENERAL (D18)", function()
			local items = FinalLayout.items(1, "KeyboardMouse")
			local party = items[#items]
			t.expect(party.Key).toBe("PartyInvites")
			t.expect(party.Label).toBe("PARTY INVITES")
			t.expect(party.Desc).toBe("Who can invite you to a party")
			local row = SettingsLayout.findRow("PartyInvites")
			t.expect(row).never.toBeNil()
			t.expect(FinalLayout.optionValues(party, row)).toEqual({ "Everyone", "Friends", "Nobody" })
			t.expect(FinalLayout.optionLabels(party, row)).toEqual({ "EVERYONE", "FRIENDS", "NOBODY" })
			t.expect(FinalLayout.rowKind(party, row, "KeyboardMouse")).toBe("Picker")
			t.expect(FinalLayout.rowKind(party, row, "Touch")).toBe("Stepper")
		end)
		t.it("lists GRAPHICS with the CROSSHAIR section and its live preview (D12)", function()
			t.expect(keysOf(FinalLayout.items(3, "KeyboardMouse"))).toEqual({
				"GraphicsQuality", "FieldOfView", "Shadows", "Particles", "ColorblindInks", "UiScale", "CROSSHAIR", "CROSSHAIR PREVIEW",
				"CrosshairDot", "CrosshairWidth", "CrosshairLength", "CrosshairR", "CrosshairG", "CrosshairB", "CrosshairOutline", "CrosshairOutlineT",
			})
		end)
		t.it("puts Aim Assist in Aim Mode's slot on a pad and on touch", function()
			t.expect(FinalLayout.items(4, "KeyboardMouse")[4].Key).toBe("ToggleAim")
			t.expect(FinalLayout.items(4, "Gamepad")[4].Key).toBe("AimAssist")
			t.expect(FinalLayout.items(4, "Touch")[4].Key).toBe("AimAssist")
		end)
		-- (2026-11-06, matches are first person only) 18 while CameraConfig.FirstPerson.ForceInMatch: the Camera View key (P)
		-- is not listed (FinalLayout.unlistedBind); with it off it is the 19th bind, pad glyph "—"
		t.it("has the 18 binds with their pad buttons, and none on touch (D15; Camera View 11-03..11-06, unlisted while forced)", function()
			local function binds(device: string): { any }
				local list = {}
				for _, item in FinalLayout.items(4, device, StandIn.actions()) do
					if item.Kind == "Bind" then
						table.insert(list, item)
					end
				end
				return list
			end
			t.expect(FinalLayout.unlistedBind("CameraView")).toBe(true)
			t.expect(FinalLayout.unlistedBind("Fire")).toBe(false)
			t.expect(#binds("KeyboardMouse")).toBe(18)
			t.expect(#binds("Gamepad")).toBe(18)
			t.expect(#binds("Touch")).toBe(0)
			local glyphs = {}
			for _, item in binds("Gamepad") do
				glyphs[item.Action] = item.PadGlyph
			end
			t.expect(glyphs.Fire).toBe("RT")
			t.expect(glyphs.Jump).toBe("A")
			t.expect(glyphs.Map).toBe("VIEW")
			t.expect(glyphs.Lobby).toBe("—")
			t.expect(glyphs.CameraView).toBeNil() -- (2026-11-06) not listed while ForceInMatch (was "—", keyboard only)
			t.expect(FinalLayout.padGlyph("CameraView")).toBe("—") -- the rollback's glyph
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
				-- (2026-11-06) the layout keeps it for the rollback; the screen skips it while ForceInMatch (Unlisted)
				t.expect(SettingsLayout.isRowShown(SettingsLayout.findRow("CameraView") :: any, device, true)).toBe(false)
			end
		end)
		-- (2026-11-10, user request; reference/camera_view_setting) the match CAMERA VIEW (MatchView) sits right after the
		-- unlisted CameraView item, so the screen shows it straight after TOGGLE SQUID; 1ST PERSON / 3RD PERSON; P stays off
		t.it("lists the match CAMERA VIEW (MatchView) after TOGGLE SQUID on every device; the P key stays unlisted", function()
			local row = SettingsLayout.findRow("MatchView")
			t.expect(row).never.toBeNil()
			for _, device in { "KeyboardMouse", "Gamepad", "Touch" } do
				local shown = {}
				for _, item in FinalLayout.items(4, device) do
					if exists(item) then
						table.insert(shown, item)
					end
				end
				local at: number? = nil
				for index, item in shown do
					if item.Key == "MatchView" then
						at = index
					end
				end
				t.expect(at).never.toBeNil()
				t.expect(shown[(at :: number) - 1].Key).toBe("ToggleSquid")
				t.expect(shown[at :: number].Label).toBe("CAMERA VIEW")
				t.expect(shown[at :: number].OptionLabels).toEqual({ "1ST PERSON", "3RD PERSON" })
				t.expect(FinalLayout.rowKind(shown[at :: number], row, device)).toBe(if device == "Touch" then "Stepper" else "Picker")
				t.expect(SettingsLayout.isRowShown(row :: any, device, true)).toBe(true)
				t.expect(SettingsLayout.isRowShown(row :: any, device, false)).toBe(true)
			end
			t.expect(FinalLayout.unlistedBind("CameraView")).toBe(true)
		end)
		t.it("shows values in the game's units (D3)", function()
			local function item(key: string): any
				for _, tab in FinalLayout.Tabs do
					for _, entry in tab.Items do
						if entry.Key == key then
							return entry
						end
					end
				end
				return nil
			end
			t.expect(FinalLayout.formatValue(item("MusicVolume"), 0.6)).toBe("60")
			t.expect(FinalLayout.formatValue(item("FieldOfView"), 82)).toBe("82")
			t.expect(FinalLayout.formatValue(item("MouseSensitivity"), 1)).toBe("1.00")
			t.expect(FinalLayout.formatValue(item("CrosshairOutlineT"), 0.2, { Min = 0, Max = 1 })).toBe("80")
			local opacity = item("CrosshairOutlineT")
			t.expect(FinalLayout.fraction(opacity, { Min = 0, Max = 1 }, 0.2)).toBeCloseTo(0.8, 1e-6)
			t.expect(FinalLayout.valueAt(opacity, { Min = 0, Max = 1 }, 0.8)).toBeCloseTo(0.2, 1e-6)
		end)
		t.it("turns pickers into steppers on touch (D13)", function()
			local quality = FinalLayout.items(1, "KeyboardMouse")[5]
			local row = SettingsLayout.findRow("GraphicsQuality")
			t.expect(FinalLayout.rowKind(quality, row, "KeyboardMouse")).toBe("Picker")
			t.expect(FinalLayout.rowKind(quality, row, "Touch")).toBe("Stepper")
			t.expect(FinalLayout.rowKind(FinalLayout.items(1, "KeyboardMouse")[3], SettingsLayout.findRow("CameraShake"), "Touch")).toBe("Toggle")
			t.expect(FinalLayout.rowKind(FinalLayout.items(4, "KeyboardMouse")[4], SettingsLayout.findRow("ToggleAim"), "KeyboardMouse")).toBe("Picker")
		end)
	end)

	t.describe("SettingsFinal: template and rows", function()
		t.it("binds the template, marks it bound and installs FinalBridge", function()
			local world = build()
			t.expect(world.Gui:GetAttribute("SettingsBound")).toBe(true)
			t.expect(world.Gui:FindFirstChild("FinalBridge")).never.toBeNil()
			destroy(world)
		end)
		t.it("refuses a template that misses a part (the facade falls back)", function()
			local source, _ = template()
			local gui = ScreenCloner.CloneScreen(source, nil, 57)
			local save = (gui:FindFirstChild("Footer", true) :: Instance):FindFirstChild("Save") :: Instance
			save:Destroy()
			local fake: any = { Settings = SettingsBinding.new({ Changed = Signal.new(), GetValue = function() return nil end, Set = function() end } :: any), DeviceChanged = Signal.new(), GetDevice = function() return "KeyboardMouse" end, Cue = function() end }
			local ok = pcall(SettingsFinal.new, fake, Instance.new("Frame"), gui, nil)
			t.expect(ok).toBe(false)
			gui:Destroy()
		end)
		t.it("builds every page's rows from FinalLayout (the fields that exist)", function()
			local world = build()
			for index, tab in FinalLayout.Tabs do
				local want = {}
				for _, item in FinalLayout.items(tab, "KeyboardMouse", StandIn.actions()) do
					if exists(item) then
						table.insert(want, item.Key or item.Action or item.Label)
					end
				end
				local got = {}
				for _, row in bridge(world, "Rows", index) do
					table.insert(got, row.Key or row.Action or row.Label)
				end
				t.expect(got).toEqual(want)
			end
			destroy(world)
		end)
		t.it("re-flows when the device changes (Aim Mode -> Aim Assist on a pad)", function()
			local world = build("KeyboardMouse")
			t.expect(bridge(world, "Rows", 4)[4].Key).toBe("ToggleAim")
			world.Device[1] = "Gamepad"
			world.App.DeviceChanged:Fire()
			t.expect(bridge(world, "Rows", 4)[4].Key).toBe("AimAssist")
			destroy(world)
		end)
		t.it("left / right adjust the focused row", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", 3)
			local rows = world.Screen._pages[3].Rows
			local fov, shadows = nil, nil
			for _, rv in rows do
				if rv.Key == "FieldOfView" then
					fov = rv
				elseif rv.Key == "Shadows" then
					shadows = rv
				end
			end
			t.expect(world.Screen:HandleAdjust(fov.Focus, 1)).toBe(true)
			t.expect(world.Values.FieldOfView > 82).toBe(true)
			if shadows ~= nil then
				world.Screen:HandleAdjust(shadows.Focus, -1)
				t.expect(world.Values.Shadows).toBe(false)
			end
			destroy(world)
		end)
	end)

	t.describe("SettingsFinal: motion", function()
		t.it("M1: the background is up first and the rows drop in 40 ms apart", function()
			local world = build()
			openAt(world, 0.25)
			local rows = world.Screen._pages[1].Rows
			t.expect(rows[1].Group.Alpha > rows[3].Group.Alpha).toBe(true)
			t.expect(rows[3].Group.Alpha).toBe(0)
			bridge(world, "At", 3)
			for _, rv in rows do
				t.expect(rv.Group.Active).toBe(false) -- at rest: released, the row's own values back
			end
			t.expect(bridge(world, "Inspect").Phase).toBe("open")
			destroy(world)
		end)
		t.it("M1: nothing keeps stepping once the open is over (idle)", function()
			local world = build()
			openAt(world, 12)
			local state = bridge(world, "Inspect")
			t.expect(state.Busy).toBe(false)
			t.expect(state.Stepping).toBe(false)
			destroy(world)
		end)
		t.it("M2: the rail restacks and the selected-tab splat jumps to the new tab and lands (+8 / +66, -9°)", function()
			local world = build()
			openAt(world, 3)
			local screen = world.Screen
			bridge(world, "Tab", 3)
			bridge(world, "Step", 0.02)
			t.expect(screen._tabs[1].H).toBeGreaterThan(130) -- the old tab still shrinking, the splat not moved yet
			bridge(world, "Step", 1.5)
			local tab = screen._tabs[3]
			t.expect(tab.H).toBeCloseTo(144.07, 0.01)
			t.expect(screen._tabs[1].H).toBeCloseTo(117.73, 0.01)
			local splat = screen._selSplat :: GuiObject
			local parent = screen._splatClipBox or screen._boxes[screen._rail] -- the splat sits in its board clip
			local cy = parent.y + splat.Position.Y.Scale * parent.h
			t.expect(cy).toBeCloseTo(tab.Y + 66, 0.5)
			t.expect(splat.Rotation).toBeCloseTo(-9, 0.01)
			t.expect(splat.Size.X.Scale * parent.w).toBeCloseTo(147, 0.5)
			t.expect(bridge(world, "Inspect").TabId).toBe("Graphics")
			t.expect(screen._pages[1].Frame.Visible).toBe(false)
			destroy(world)
		end)
		t.it("Q / E (HandleTab) wrap around the four tabs", function()
			local world = build()
			openAt(world, 3)
			world.Screen:HandleTab(-1)
			t.expect(bridge(world, "Inspect").Tab).toBe(4)
			world.Screen:HandleTab(1)
			t.expect(bridge(world, "Inspect").Tab).toBe(1)
			destroy(world)
		end)
		t.it("M13: closing folds the rows, dries the screen and writes every value back", function()
			local world = build()
			openAt(world, 3)
			local rv = world.Screen._pages[1].Rows[1]
			local before = {}
			for _, d in rv.View.Gui:GetDescendants() do
				if d:IsA("TextLabel") then
					before[d] = d.TextTransparency
				end
			end
			world.Screen:Hide()
			bridge(world, "Step", 0.2)
			t.expect(bridge(world, "Inspect").BoardScale < 1).toBe(true)
			t.expect(rv.Group.Alpha < 1).toBe(true)
			task.wait(0.4) -- the close ends 0.29 s in (real time): the screen goes off, then the values come back
			t.expect(world.Gui.Enabled).toBe(false)
			t.expect(bridge(world, "Inspect").Phase).toBe("closed")
			for label, value in before do
				t.expect(label.TextTransparency).toBeCloseTo(value, 1e-4)
			end
			destroy(world)
		end)
		t.it("M15: long pages scroll, with soft edges where rows hide", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", 4)
			bridge(world, "Step", 2)
			local state = bridge(world, "Inspect")
			t.expect(state.MaxScroll).toBeGreaterThan(600)
			t.expect(state.EdgeTop).toBe(false)
			t.expect(state.EdgeBottom).toBe(true)
			bridge(world, "Scroll", 400)
			state = bridge(world, "Inspect")
			t.expect(state.EdgeTop).toBe(true)
			bridge(world, "Scroll", 1e6)
			state = bridge(world, "Inspect")
			t.expect(state.Scroll).toBeCloseTo(state.MaxScroll, 1e-6)
			t.expect(state.EdgeBottom).toBe(false)
			destroy(world)
		end)
	end)

	t.describe("SettingsFinal: footer and pad", function()
		t.it("SAVE confirms with the toast and an ink press, and edits nothing (auto-save stays, D16)", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "InkRecorder")
			local before = table.clone(world.Values)
			bridge(world, "Press", "Save")
			t.expect(bridge(world, "Inspect").Toast).toBe("SETTINGS SAVED")
			local names = {}
			for _, call in bridge(world, "InkCalls") do
				table.insert(names, call.Name .. ":" .. tostring(call.Target))
			end
			t.expect(table.find(names, "Press:Save")).never.toBeNil()
			t.expect(table.find(names, "Toast:Toast")).never.toBeNil()
			t.expect(world.Values).toEqual(before)
			destroy(world)
		end)
		t.it("RESET asks SURE? first, then puts the page back to its defaults", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Freeze", false) -- the rows reset on the real clock, 40 ms apart
			world.App.Settings:SetValue("MusicVolume", 0.2)
			world.App.Settings:SetValue("ShowFps", true)
			bridge(world, "Press", "Reset")
			local state = bridge(world, "Inspect")
			t.expect(state.Armed).toBe(true)
			t.expect(state.ResetLabel).toBe("SURE?")
			t.expect(world.Values.MusicVolume).toBe(0.2)
			bridge(world, "Press", "Reset")
			task.wait(0.6)
			t.expect(world.Values.MusicVolume).toBe(0.6)
			t.expect(world.Values.ShowFps).toBe(false)
			t.expect(bridge(world, "Inspect").Armed).toBe(false)
			destroy(world)
		end)
		t.it("SURE? disarms after 3 s", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Press", "Reset")
			t.expect(bridge(world, "Inspect").Armed).toBe(true)
			bridge(world, "Step", 3.2)
			local state = bridge(world, "Inspect")
			t.expect(state.Armed).toBe(false)
			t.expect(state.ResetLabel).toBe("RESET")
			destroy(world)
		end)
		t.it("pad: glyphs show, the ring sits on row 1, Y saves and X resets (D14)", function()
			local world = build("Gamepad")
			bridge(world, "Freeze", 1000)
			world.Screen:Show()
			task.wait(0.3) -- the first row is selected 0.21 s after Show
			bridge(world, "At", 3)
			local state = bridge(world, "Inspect")
			t.expect(state.Glyphs).toBe(true)
			t.expect(state.Ring).toBe(true)
			t.expect(state.Focus).toBe("Row1@1")
			bridge(world, "Press", "PadY")
			t.expect(bridge(world, "Inspect").Toast).toBe("SETTINGS SAVED")
			bridge(world, "Press", "PadX")
			t.expect(bridge(world, "Inspect").Armed).toBe(true)
			destroy(world)
		end)
		t.it("console: the board is x0.92 inside a TV's safe area", function()
			local world = build("Gamepad")
			bridge(world, "TenFoot", true)
			openAt(world, 3)
			t.expect(bridge(world, "Inspect").BoardScale).toBeCloseTo(0.92, 1e-6)
			destroy(world)
		end)
		t.it("phone: the touch layout with 72 px rows, steppers and no key binds (D13 / D15)", function()
			local world = build("Touch")
			bridge(world, "Viewport", Vector2.new(844, 390))
			openAt(world, 3)
			local state = bridge(world, "Inspect")
			t.expect(state.Layout).toBe("Phone")
			t.expect(state.RowHeight).toBe(72)
			for _, row in bridge(world, "Rows", 4) do
				t.expect(row.Kind ~= "Key").toBe(true)
			end
			local kinds = {}
			for _, row in bridge(world, "Rows", 3) do
				kinds[row.Key or row.Label] = row.Kind
			end
			t.expect(kinds.GraphicsQuality).toBe("Stepper")
			destroy(world)
		end)
		t.it("tablet: the touch layout with 76 px rows", function()
			local world = build("Touch")
			bridge(world, "Viewport", Vector2.new(1024, 768))
			openAt(world, 3)
			local state = bridge(world, "Inspect")
			t.expect(state.Layout).toBe("Tablet")
			t.expect(state.RowHeight).toBe(76)
			destroy(world)
		end)
	end)

	t.describe("SettingsFinal: hygiene", function()
		t.it("anchors every part it adds at 0.5, 0.5", function()
			local world = build()
			openAt(world, 3)
			local mine = { "Scroller", "EdgeTop", "EdgeBottom", "Toast", "FocusRing", "InkLayer", "SplatDrops", "TitleOut", "SubtitleOut" }
			local bad = {}
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiObject") and (table.find(mine, d.Name) ~= nil or string.sub(d.Name, 1, 5) == "Glyph" or string.sub(d.Name, 1, 4) == "Page") then
					if d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5 then
						table.insert(bad, d:GetFullName())
					end
				end
			end
			t.expect(bad).toEqual({})
			destroy(world)
		end)
		t.it("no dead buttons: every visible button is a tab, BACK, RESET, SAVE or part of a row", function()
			local world = build()
			openAt(world, 3)
			local screen = world.Screen
			local known: { [Instance]: boolean } = { [screen._back] = true, [screen._resetButton] = true, [screen._saveButton] = true }
			for _, tab in screen._tabs do
				known[tab.Button] = true
			end
			local rows = {}
			for _, page in screen._pages do
				for _, rv in page.Rows do
					table.insert(rows, rv.View.Gui)
				end
			end
			local dead = {}
			for _, d in world.Gui:GetDescendants() do
				if d:IsA("GuiButton") and not known[d] and d.Name ~= "UiFxHitArea" then
					local inRow = false
					for _, gui in rows do
						if d:IsDescendantOf(gui) then
							inRow = true
						end
					end
					local hidden = false
					local a: Instance? = d
					while a ~= nil and a ~= world.Gui do
						if a:IsA("GuiObject") and not a.Visible then
							hidden = true
						end
						a = a.Parent
					end
					if not inRow and not hidden then
						table.insert(dead, d:GetFullName())
					end
				end
			end
			t.expect(dead).toEqual({})
			destroy(world)
		end)
	end)
end
