"""2026-11-10 camera view setting: the user's "Also add to the settings to allow the player to be able to switch from
1st person to 3rd person". Each file: exact single-occurrence hunks over pull/<name> -> code/<name> (+ .hunks.json).

Design (CHANGES.md): a new MatchView setting (First = default / Third), SETTINGS > CONTROLS > CAMERA VIEW, behind
CameraConfig.FirstPerson.MatchViewChoice. While ForceInMatch, FirstPerson.allowedView takes MatchView: 1ST PERSON keeps
every 11-06 rule, 3RD PERSON plays the match in third person. CameraView (the 11-03 setting, saved "Third" by default)
is untouched, so every saved profile starts in first person. The P key stays off.
"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from hunks_lib import apply

Q = "add to the settings to allow the player to be able to switch from 1st person to 3rd person"

# ---------------------------------------------------------------- CameraConfig
apply("CameraConfig.lua", [(
"""		ForcedThirdPersonKeys = { "Emote", "Lobby" } :: { string },
""",
"""		ForcedThirdPersonKeys = { "Emote", "Lobby" } :: { string },
		-- (2026-11-10, user: "%s";
		-- reference/camera_view_setting/build/CHANGES.md) true: while ForceInMatch, SETTINGS > CONTROLS lists CAMERA VIEW
		-- (the MatchView setting: 1ST PERSON, the default / 3RD PERSON). A player who picks 3RD PERSON plays matches and the
		-- TEST range in third person (FirstPerson.allowedView); 1ST PERSON keeps every ForceInMatch rule above. The P key
		-- stays off. false = the 2026-11-06 rule (first person only, no row).
		MatchViewChoice = true,
""" % Q)])

# ---------------------------------------------------------------- SettingsConfig
apply("SettingsConfig.lua", [(
"""	rebuilds it when this changes, and AvatarConfig.Rig says who may pick R15.
]]""",
"""	rebuilds it when this changes, and AvatarConfig.Rig says who may pick R15.
	(2026-11-10, user request, additive; reference/camera_view_setting) MatchView: the view in matches, First (the default)
	or Third, listed as SETTINGS > CONTROLS > CAMERA VIEW while CameraConfig.FirstPerson.MatchViewChoice. A new field so
	every saved profile starts in first person (CameraView, the 2026-11-03 setting, was saved as "Third" by default).
]]"""), (
"""		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
""",
"""		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
		-- (2026-11-10, user request) the view in matches while CameraConfig.FirstPerson.ForceInMatch: First = through the
		-- eyes (default), Third = behind the character (FirstPerson.allowedView; MatchViewChoice lists it)
		MatchView = { Kind = "enum", Default = "First", Values = { "First", "Third" } },
""")])

# ---------------------------------------------------------------- Types.Player
apply("Player.lua", [(
"""	(2026-11-08, PartyUI round 2) PlayerSettings PartyInvites (additive SettingsConfig field; reference/party_ui/build/r2).
""",
"""	(2026-11-08, PartyUI round 2) PlayerSettings PartyInvites (additive SettingsConfig field; reference/party_ui/build/r2).
	(2026-11-10) PlayerSettings MatchView (additive SettingsConfig field; reference/camera_view_setting).
"""), (
"""	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
""",
"""	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
	MatchView: CameraView, -- (2026-11-10, additive) the view in matches: first (default) / third person
""")])

# ---------------------------------------------------------------- CameraController.FirstPerson
apply("FirstPerson.lua", [(
"""	`forced` (nil = the config) so specs can drive both rules.
	Owner: settings live build""",
"""	`forced` (nil = the config) so specs can drive both rules.
	(2026-11-10, user: "%s";
	reference/camera_view_setting/build/CHANGES.md) choice(): CameraConfig.FirstPerson.MatchViewChoice (with ForceInMatch).
	While forced, allowedView takes the MatchView setting (`matchView`): "Third" when the player picked 3RD PERSON and the
	choice is on (`choice` nil = the config), "First" otherwise (the default, and a missing or unknown value). A third
	person view then plays exactly like the pre-11-06 one (wanted is false for it); 1ST PERSON keeps every forced rule.
	Owner: settings live build""" % Q), (
"""local function forcedOr(forced: boolean?): boolean""",
"""-- (2026-11-10) True while players may pick third person for matches in SETTINGS (CameraConfig.FirstPerson.MatchViewChoice,
-- with ForceInMatch).
function FirstPerson.choice(): boolean
	return FirstPerson.forced() and FIRST.MatchViewChoice == true
end

local function forcedOr(forced: boolean?): boolean"""), (
"""-- (2026-11-06) "First" whatever was saved while forced (`forced` nil = CameraConfig.FirstPerson.ForceInMatch).
function FirstPerson.allowedView(view: any, studio: boolean, forced: boolean?): any
	if forcedOr(forced) then
		return FirstPerson.View.First
	end""",
"""-- (2026-11-06) "First" whatever was saved while forced (`forced` nil = CameraConfig.FirstPerson.ForceInMatch).
-- (2026-11-10) While forced, "Third" when `matchView` (the MatchView setting) is "Third" and the choice is on (`choice`
-- nil = CameraConfig.FirstPerson.MatchViewChoice); the saved CameraView (`view`) is still ignored.
function FirstPerson.allowedView(view: any, studio: boolean, forced: boolean?, matchView: any?, choice: boolean?): any
	if forcedOr(forced) then
		local allowed = if choice == nil then FIRST.MatchViewChoice == true else choice == true
		if allowed and matchView == FirstPerson.View.Third then
			return FirstPerson.View.Third
		end
		return FirstPerson.View.First
	end""")])

# ---------------------------------------------------------------- CameraController
apply("CameraController.lua", [(
"""	the third person. The death cam (Spectate) and the match-end show (Scripted) keep their own cameras.
""",
"""	the third person. The death cam (Spectate) and the match-end show (Scripted) keep their own cameras.
	(2026-11-10, user: "%s";
	reference/camera_view_setting/build/CHANGES.md) With CameraConfig.FirstPerson.MatchViewChoice the MatchView setting
	(SETTINGS > CONTROLS > CAMERA VIEW) picks the match view: 1ST PERSON (the default) keeps every rule above, 3RD PERSON
	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
""" % Q), (
"""	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)
""",
"""	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
""")])

# ---------------------------------------------------------------- Menus.Model.SettingsLayout
apply("SettingsLayout.lua", [(
"""	nothing then; its saved value is kept for the rollback).
]]""",
"""	nothing then; its saved value is kept for the rollback).
	(2026-11-10, user request; reference/camera_view_setting) the MatchView row "Camera view" (1ST PERSON / 3RD PERSON)
	after Field of view: listed while CameraConfig.FirstPerson.ForceInMatch and MatchViewChoice (Unlisted otherwise); the
	CameraView row stays unlisted while forced.
]]"""), (
"""			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },
""",
"""			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },
			{
				-- (2026-11-10, user: "%s") the match
				-- view while CameraConfig.FirstPerson.ForceInMatch (FirstPerson.allowedView), listed while MatchViewChoice too
				Key = "MatchView",
				Label = "Camera view",
				Hint = "Through your character's eyes, or behind it",
				ValueLabels = { First = "1ST PERSON", Third = "3RD PERSON" },
				Optional = true,
				Unlisted = not (CameraConfig.FirstPerson.ForceInMatch == true and CameraConfig.FirstPerson.MatchViewChoice == true),
			},
""" % Q)])

# ---------------------------------------------------------------- Menus.Model.FinalLayout
apply("FinalLayout.lua", [(
"""			setting("CameraView", "CAMERA VIEW", "Play behind your character or through its eyes (P)"),
""",
"""			setting("CameraView", "CAMERA VIEW", "Play behind your character or through its eyes (P)"),
			-- (2026-11-10, user request; reference/camera_view_setting) 1ST PERSON / 3RD PERSON in matches: SettingsLayout's
			-- MatchView row, listed while CameraConfig.FirstPerson.MatchViewChoice (the P key stays off)
			setting("MatchView", "CAMERA VIEW", "Play through your character's eyes or from behind it", {
				OptionLabels = { "1ST PERSON", "3RD PERSON" },
			}),
""")])

# ---------------------------------------------------------------- LobbyController.Showroom.Range
apply("Range.lua", [(
"""local FORCE_FIRST_PERSON = (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.ForceInMatch == true
""",
"""local FORCE_FIRST_PERSON = (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.ForceInMatch == true
-- (2026-11-10, reference/camera_view_setting) ... and like a match, the MatchView setting may pick third person
local MATCH_VIEW_CHOICE = FORCE_FIRST_PERSON
	and (require(ReplicatedStorage.Shared.Config.CameraConfig) :: any).FirstPerson.MatchViewChoice == true
"""), (
"""			view = if FORCE_FIRST_PERSON or setting("CameraView") == "First" then "First" else "Third"
""",
"""			view = if FORCE_FIRST_PERSON
				then (if MATCH_VIEW_CHOICE and setting("MatchView") == "Third" then "Third" else "First")
				elseif setting("CameraView") == "First" then "First"
				else "Third"
""")])
