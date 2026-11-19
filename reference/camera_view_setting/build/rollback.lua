--[[ Camera view setting rollback (2026-11-10; reference/camera_view_setting/build/CHANGES.md). Run in Edit (execute_luau).
	PART = "switch" (default): CameraConfig.FirstPerson.MatchViewChoice true -> false. Matches are first person only again
	  (the 2026-11-06 rule), the CAMERA VIEW row is unlisted; nothing else changes. Specs that pin MatchViewChoice = true
	  (FirstPerson.spec, SettingsVisibility.spec, SettingsFinal.spec) then fail until PART "code" runs.
	PART = "code": takes every 2026-11-10 hunk back out (code + the 4 specs), new -> old, one file at a time. Each new text
	  must be found exactly once (other sessions' edits elsewhere in a file are kept); a file whose text moved is skipped
	  and reported. Saved MatchView values stay in profiles (SettingsSchema.reconcile drops the field once it is gone).
	  Run "code" on its own (not after "switch": CameraConfig's line would read false and be skipped).
	Not compile-checked locally (no Luau on this Mac); a syntax error stops the whole script before it changes anything. ]]
local PART = "switch"
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return #src .. "/" .. h end
local SES = game:GetService("ScriptEditorService")
if PART == "switch" then
	local m = game.ReplicatedStorage.Shared.Config.CameraConfig
	local src = m.Source
	local a, b = string.find(src, "\t\tMatchViewChoice = true,\n", 1, true)
	if not a or string.find(src, "\t\tMatchViewChoice = true,\n", b + 1, true) then return "MatchViewChoice = true not found once (already off?)" end
	local out = string.sub(src, 1, a - 1) .. "\t\tMatchViewChoice = false,\n" .. string.sub(src, b + 1)
	SES:UpdateSourceAsync(m, function() return out end)
	return "MatchViewChoice -> false; CameraConfig " .. sum(m.Source)
end
local FILES = {
	{ Path = function() return game.ReplicatedStorage.Shared.Config.CameraConfig end, Name = "CameraConfig.lua", Hunks = {
		{ [====[		ForcedThirdPersonKeys = { "Emote", "Lobby" } :: { string },
		-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
		-- reference/camera_view_setting/build/CHANGES.md) true: while ForceInMatch, SETTINGS > CONTROLS lists CAMERA VIEW
		-- (the MatchView setting: 1ST PERSON, the default / 3RD PERSON). A player who picks 3RD PERSON plays matches and the
		-- TEST range in third person (FirstPerson.allowedView); 1ST PERSON keeps every ForceInMatch rule above. The P key
		-- stays off. false = the 2026-11-06 rule (first person only, no row).
		MatchViewChoice = true,
]====], [====[		ForcedThirdPersonKeys = { "Emote", "Lobby" } :: { string },
]====] },
	} },
	{ Path = function() return game.ReplicatedStorage.Shared.Config.SettingsConfig end, Name = "SettingsConfig.lua", Hunks = {
		{ [====[		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
		-- (2026-11-10, user request) the view in matches while CameraConfig.FirstPerson.ForceInMatch: First = through the
		-- eyes (default), Third = behind the character (FirstPerson.allowedView; MatchViewChoice lists it)
		MatchView = { Kind = "enum", Default = "First", Values = { "First", "Third" } },
]====], [====[		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
]====] },
		{ [====[	rebuilds it when this changes, and AvatarConfig.Rig says who may pick R15.
	(2026-11-10, user request, additive; reference/camera_view_setting) MatchView: the view in matches, First (the default)
	or Third, listed as SETTINGS > CONTROLS > CAMERA VIEW while CameraConfig.FirstPerson.MatchViewChoice. A new field so
	every saved profile starts in first person (CameraView, the 2026-11-03 setting, was saved as "Third" by default).
]]]====], [====[	rebuilds it when this changes, and AvatarConfig.Rig says who may pick R15.
]]]====] },
	} },
	{ Path = function() return game.ReplicatedStorage.Shared.Types.Player end, Name = "Player.lua", Hunks = {
		{ [====[	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
	MatchView: CameraView, -- (2026-11-10, additive) the view in matches: first (default) / third person
]====], [====[	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
]====] },
		{ [====[	(2026-11-08, PartyUI round 2) PlayerSettings PartyInvites (additive SettingsConfig field; reference/party_ui/build/r2).
	(2026-11-10) PlayerSettings MatchView (additive SettingsConfig field; reference/camera_view_setting).
]====], [====[	(2026-11-08, PartyUI round 2) PlayerSettings PartyInvites (additive SettingsConfig field; reference/party_ui/build/r2).
]====] },
	} },
	{ Path = function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson end, Name = "FirstPerson.lua", Hunks = {
		{ [====[-- (2026-11-06) "First" whatever was saved while forced (`forced` nil = CameraConfig.FirstPerson.ForceInMatch).
-- (2026-11-10) While forced, "Third" when `matchView` (the MatchView setting) is "Third" and the choice is on (`choice`
-- nil = CameraConfig.FirstPerson.MatchViewChoice); the saved CameraView (`view`) is still ignored.
function FirstPerson.allowedView(view: any, studio: boolean, forced: boolean?, matchView: any?, choice: boolean?): any
	if forcedOr(forced) then
		local allowed = if choice == nil then FIRST.MatchViewChoice == true else choice == true
		if allowed and matchView == FirstPerson.View.Third then
			return FirstPerson.View.Third
		end
		return FirstPerson.View.First
	end]====], [====[-- (2026-11-06) "First" whatever was saved while forced (`forced` nil = CameraConfig.FirstPerson.ForceInMatch).
function FirstPerson.allowedView(view: any, studio: boolean, forced: boolean?): any
	if forcedOr(forced) then
		return FirstPerson.View.First
	end]====] },
		{ [====[-- (2026-11-10) True while players may pick third person for matches in SETTINGS (CameraConfig.FirstPerson.MatchViewChoice,
-- with ForceInMatch).
function FirstPerson.choice(): boolean
	return FirstPerson.forced() and FIRST.MatchViewChoice == true
end

local function forcedOr(forced: boolean?): boolean]====], [====[local function forcedOr(forced: boolean?): boolean]====] },
		{ [====[	`forced` (nil = the config) so specs can drive both rules.
	(2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	reference/camera_view_setting/build/CHANGES.md) choice(): CameraConfig.FirstPerson.MatchViewChoice (with ForceInMatch).
	While forced, allowedView takes the MatchView setting (`matchView`): "Third" when the player picked 3RD PERSON and the
	choice is on (`choice` nil = the config), "First" otherwise (the default, and a missing or unknown value). A third
	person view then plays exactly like the pre-11-06 one (wanted is false for it); 1ST PERSON keeps every forced rule.
	Owner: settings live build]====], [====[	`forced` (nil = the config) so specs can drive both rules.
	Owner: settings live build]====] },
	} },
	{ Path = function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController end, Name = "CameraController.lua", Hunks = {
		{ [====[	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
]====], [====[	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)
]====] },
		{ [====[	the third person. The death cam (Spectate) and the match-end show (Scripted) keep their own cameras.
	(2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	reference/camera_view_setting/build/CHANGES.md) With CameraConfig.FirstPerson.MatchViewChoice the MatchView setting
	(SETTINGS > CONTROLS > CAMERA VIEW) picks the match view: 1ST PERSON (the default) keeps every rule above, 3RD PERSON
	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
]====], [====[	the third person. The death cam (Spectate) and the match-end show (Scripted) keep their own cameras.
]====] },
	} },
	{ Path = function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.SettingsLayout end, Name = "SettingsLayout.lua", Hunks = {
		{ [====[			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },
			{
				-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person") the match
				-- view while CameraConfig.FirstPerson.ForceInMatch (FirstPerson.allowedView), listed while MatchViewChoice too
				Key = "MatchView",
				Label = "Camera view",
				Hint = "Through your character's eyes, or behind it",
				ValueLabels = { First = "1ST PERSON", Third = "3RD PERSON" },
				Optional = true,
				Unlisted = not (CameraConfig.FirstPerson.ForceInMatch == true and CameraConfig.FirstPerson.MatchViewChoice == true),
			},
]====], [====[			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },
]====] },
		{ [====[	nothing then; its saved value is kept for the rollback).
	(2026-11-10, user request; reference/camera_view_setting) the MatchView row "Camera view" (1ST PERSON / 3RD PERSON)
	after Field of view: listed while CameraConfig.FirstPerson.ForceInMatch and MatchViewChoice (Unlisted otherwise); the
	CameraView row stays unlisted while forced.
]]]====], [====[	nothing then; its saved value is kept for the rollback).
]]]====] },
	} },
	{ Path = function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.FinalLayout end, Name = "FinalLayout.lua", Hunks = {
		{ [====[			setting("CameraView", "CAMERA VIEW", "Play behind your character or through its eyes (P)"),
			-- (2026-11-10, user request; reference/camera_view_setting) 1ST PERSON / 3RD PERSON in matches: SettingsLayout's
			-- MatchView row, listed while CameraConfig.FirstPerson.MatchViewChoice (the P key stays off)
			setting("MatchView", "CAMERA VIEW", "Play through your character's eyes or from behind it", {
				OptionLabels = { "1ST PERSON", "3RD PERSON" },
			}),
]====], [====[			setting("CameraView", "CAMERA VIEW", "Play behind your character or through its eyes (P)"),
]====] },
	} },
	{ Path = function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range end, Name = "Range.lua", Hunks = {
		{ [====[			view = if FORCE_FIRST_PERSON
				then (if MATCH_VIEW_CHOICE and setting("MatchView") == "Third" then "Third" else "First")
				elseif setting("CameraView") == "First" then "First"
				else "Third"
]====], [====[			view = if FORCE_FIRST_PERSON or setting("CameraView") == "First" then "First" else "Third"
]====] },
		{ [====[local FORCE_FIRST_PERSON = (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.ForceInMatch == true
-- (2026-11-10, reference/camera_view_setting) ... and like a match, the MatchView setting may pick third person
local MATCH_VIEW_CHOICE = FORCE_FIRST_PERSON
	and (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.MatchViewChoice == true
]====], [====[local FORCE_FIRST_PERSON = (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.ForceInMatch == true
]====] },
	} },
	{ Path = function() return game.ServerStorage.Tests.InputCamera["Settings.spec"] end, Name = "Settings.spec.lua", Hunks = {
		{ [====[	"MasterVolume",
	"MatchView", -- 2026-11-10 (additive): the view in matches, first / third person
]====], [====[	"MasterVolume",
]====] },
	} },
	{ Path = function() return game.ServerStorage.Tests.InputCamera["FirstPerson.spec"] end, Name = "FirstPerson.spec.lua", Hunks = {
		{ [====[	-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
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
]====], [====[	t.describe("ForceInMatch (matches are first person only)", function()
]====] },
		{ [====[			-- (2026-11-10) + the MatchView setting (reference/camera_view_setting)
			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))', 1, true)).never.toBeNil()
]====], [====[			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)', 1, true)).never.toBeNil()
]====] },
	} },
	{ Path = function() return game.ServerStorage.Tests.Menus["SettingsVisibility.spec"] end, Name = "SettingsVisibility.spec.lua", Hunks = {
		{ [====[		-- (2026-11-10, user request; reference/camera_view_setting) the match Camera view (MatchView) is listed on every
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
]====], [====[		t.it("keeps every other row on every device, in and out of Studio", function()
]====] },
		{ [====[			t.expect(shownKeys(t, studio, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
]====], [====[			t.expect(shownKeys(t, studio, "Camera")).toEqual({ "FieldOfView", "InvertY", "AimFovScale" })
]====] },
		{ [====[			t.expect(live.Source.Values.FieldOfView).toBe(82)
			t.expect(live.Source.Values.MatchView).toBe("First") -- (2026-11-10) a shown row: back to first person
]====], [====[			t.expect(live.Source.Values.FieldOfView).toBe(82)
]====] },
		{ [====[			live.Source:Set("FieldOfView", 95)
			live.Source:Set("MatchView", "Third")
]====], [====[			live.Source:Set("FieldOfView", 95)
]====] },
		{ [====[			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "MatchView", "InvertY", "AimFovScale" })
]====], [====[			t.expect(shownKeys(t, live, "Camera")).toEqual({ "FieldOfView", "InvertY", "AimFovScale" })
]====] },
		{ [====[		-- (2026-11-10, reference/camera_view_setting) the match Camera view (MatchView) follows FIELD OF VIEW; RESET puts it
		-- back to first person
		t.it("hides Camera view in and out of Studio while ForceInMatch: FIELD OF VIEW takes the first slot, focus, RESET", function()
]====], [====[		t.it("hides Camera view in and out of Studio while ForceInMatch: FIELD OF VIEW takes the first slot, focus, RESET", function()
]====] },
	} },
	{ Path = function() return game.ServerStorage.Tests.Menus["SettingsFinal.spec"] end, Name = "SettingsFinal.spec.lua", Hunks = {
		{ [====[		-- (2026-11-10, user request; reference/camera_view_setting) the match CAMERA VIEW (MatchView) sits right after the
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
]====], [====[		t.it("shows values in the game's units (D3)", function()
]====] },
	} },
}
local results = {}
for _, f in FILES do
	local ok, m = pcall(f.Path)
	if not ok or m == nil then
		table.insert(results, f.Name .. ": MISSING")
		continue
	end
	local src = m.Source
	local good = true
	for i, pair in f.Hunks do
		local a, b = string.find(src, pair[1], 1, true)
		if not a or string.find(src, pair[1], b + 1, true) then
			good = false
			table.insert(results, f.Name .. ": SKIPPED (hunk " .. i .. " not found once)")
			break
		end
		src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
	end
	if good then
		if not loadstring(src) then
			table.insert(results, f.Name .. ": SKIPPED (would not compile)")
		else
			SES:UpdateSourceAsync(m, function() return src end)
			table.insert(results, f.Name .. ": restored " .. sum(m.Source))
		end
	end
end
return table.concat(results, "\n")
