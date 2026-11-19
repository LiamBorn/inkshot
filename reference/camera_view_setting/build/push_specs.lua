local results = {}
local function push0()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.InputCamera["Settings.spec"]
local src = m.Source
if #src ~= 6746 or sum(src) ~= 2608203429 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	"MasterVolume",
]====], [====[	"MasterVolume",
	"MatchView", -- 2026-11-10 (additive): the view in matches, first / third person
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 6828 or sum(src) ~= 931109799 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "Settings.spec: " .. tostring(push0()))
local function push1()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.InputCamera["FirstPerson.spec"]
local src = m.Source
if #src ~= 20262 or sum(src) ~= 345616222 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)', 1, true)).never.toBeNil()
]====], [====[			-- (2026-11-10) + the MatchView setting (reference/camera_view_setting)
			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))', 1, true)).never.toBeNil()
]====] },
{ [====[	t.describe("ForceInMatch (matches are first person only)", function()
]====], [====[	-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	-- reference/camera_view_setting/build/CHANGES.md) the MatchView setting picks the match view (MatchViewChoice)
	t.describe("MatchView (1st / 3rd person in SETTINGS while ForceInMatch)", function()
		t.it("is a new setting that starts in first person, and the choice is on", function()
			local field = (SettingsConfig.Fields :: any).MatchView
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("enum")
			t.expect(field.Default).toBe("First")
			t.expect(field.Values).toEqual({ "First", "Third" })
			t.expect(FIRST.MatchViewChoice).toBe(true)
			t.expect(FirstPerson.choice()).toBe(true)
			t.expect((SettingsConfig.Fields :: any).CameraView.Default).toBe("Third") -- the 11-03 setting is untouched
		end)

		t.it("plays third person only when the player picked it, first person otherwise, whatever CameraView says", function()
			for _, studio in { true, false } do
				for _, saved in { "First", "Third", "?" } do
					t.expect(FirstPerson.allowedView(saved, studio, true, "Third")).toBe("Third")
					t.expect(FirstPerson.allowedView(saved, studio, true, "First")).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, true, nil)).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, true, "Sideways")).toBe("First")
					t.expect(FirstPerson.allowedView(saved, studio, nil, "Third")).toBe("Third") -- the config's rules
				end
			end
		end)

		t.it("with the choice off (the rollback) a picked third person is ignored; not forced, CameraView decides", function()
			t.expect(FirstPerson.allowedView("Third", false, true, "Third", false)).toBe("First")
			t.expect(FirstPerson.allowedView("First", true, true, "Third", false)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", false, false, "First")).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false, false, "Third")).toBe("First")
		end)

		t.it("a third person pick plays the match in third person (body shown); 1ST PERSON keeps every forced rule", function()
			local third = FirstPerson.allowedView("Third", false, true, "Third")
			for _, profile in { "Kid", "Squid", "Submerged" } do
				t.expect(FirstPerson.wanted(third, profile, false, {}, true)).toBe(false)
				t.expect(FirstPerson.wanted(third, profile, true, {}, true)).toBe(false) -- a Super Jump flight
			end
			local state = FirstPerson.new()
			state.Blend = 1
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted(third, "Kid", false, {}, true))
			end
			t.expect(state.Blend).toBe(0)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(false)
			local first = FirstPerson.allowedView("Third", false, true, "First")
			for _ = 1, 120 do
				FirstPerson.stepBlend(state, DT, FirstPerson.wanted(first, "Kid", false, {}, true))
			end
			t.expect(state.Blend).toBe(1)
			t.expect(FirstPerson.hidesBody(state.Blend)).toBe(true)
			t.expect(FirstPerson.wanted(first, "Squid", true, {}, true)).toBe(true) -- squid + flight stay first person
		end)

		t.it("CameraController reads MatchView only through allowedView", function()
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			local reads = 0
			for _ in string.gmatch(source, 'GetValue%("MatchView"%)') do
				reads += 1
			end
			t.expect(reads).toBe(1)
		end)
	end)

	t.describe("ForceInMatch (matches are first person only)", function()
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 23899 or sum(src) ~= 721546516 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "FirstPerson.spec: " .. tostring(push1()))
local function push2()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.Menus["SettingsVisibility.spec"]
local src = m.Source
if #src ~= 15068 or sum(src) ~= 3271514518 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[		t.it("hides Camera view in and out of Studio while ForceInMatch: FIELD OF VIEW takes the first slot, focus, RESET", function()
]====], [====[		-- (2026-11-10, reference/camera_view_setting) the match Camera view (MatchView) follows FIELD OF VIEW; RESET puts it
		-- back to first person
		t.it("hides Camera view in and out of Studio while ForceInMatch: FIELD OF VIEW takes the first slot, focus, RESET", function()
]====] },
{ [====[			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "InvertY", "AimFovScale" })
]====], [====[			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
]====] },
{ [====[			live.Source:Set("FieldOfView", 95)
]====], [====[			live.Source:Set("FieldOfView", 95)
			live.Source:Set("MatchView", "Third")
]====] },
{ [====[			t.expect(live.Source.Values.FieldOfView).toBe(82)
]====], [====[			t.expect(live.Source.Values.FieldOfView).toBe(82)
			t.expect(live.Source.Values.MatchView).toBe("First") -- (2026-11-10) a shown row: back to first person
]====] },
{ [====[			t.expect(shownKeys(t, studio, "Camera")).toEqual({ "FieldOfView", "InvertY", "AimFovScale" })
]====], [====[			t.expect(shownKeys(t, studio, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
]====] },
{ [====[		t.it("keeps every other row on every device, in and out of Studio", function()
]====], [====[		-- (2026-11-10, user request; reference/camera_view_setting) the match Camera view (MatchView) is listed on every
		-- device, in and out of Studio, while ForceInMatch and MatchViewChoice; without the choice (the rollback) nowhere
		t.it("lists the match Camera view (MatchView) everywhere while MatchViewChoice", function()
			local row = SettingsLayout.findRow("MatchView") :: SettingsLayout.Row
			t.expect(row).never.toBeNil()
			t.expect(CameraConfig.FirstPerson.MatchViewChoice).toBe(true)
			t.expect(row.Unlisted).toBeNil()
			t.expect(row.Kind).toBe("Choice")
			t.expect(row.Default).toBe("First")
			t.expect(row.Values).toEqual({ "First", "Third" })
			local off = table.clone(row) :: any
			off.Unlisted = true -- what MatchViewChoice = false builds
			for _, device in DEVICES do
				for _, studio in { true, false } do
					t.expect(SettingsLayout.isRowShown(row, device, studio)).toBe(true)
					t.expect(SettingsLayout.isRowShown(off, device, studio)).toBe(false)
				end
			end
		end)

		t.it("keeps every other row on every device, in and out of Studio", function()
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 16393 or sum(src) ~= 2305239035 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "SettingsVisibility.spec: " .. tostring(push2()))
local function push3()
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.Menus["SettingsFinal.spec"]
local src = m.Source
if #src ~= 23069 or sum(src) ~= 2397822016 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[		t.it("shows values in the game's units (D3)", function()
]====], [====[		-- (2026-11-10, user request; reference/camera_view_setting) the match CAMERA VIEW (MatchView) sits right after the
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
]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 24454 or sum(src) ~= 2518047841 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)

end
table.insert(results, "SettingsFinal.spec: " .. tostring(push3()))
return table.concat(results, "\n")
