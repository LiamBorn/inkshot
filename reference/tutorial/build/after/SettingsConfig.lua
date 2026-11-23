--!strict
--[[
	SettingsConfig — defaults and valid ranges for every PlayerSettings field (Types/Player).

	One source of truth for the client (SettingsController clamps and edits) and the server
	(DataService validates, clamps and persists). Defaults follow INKWAVE @ 53b9aa3 DEFAULT_SETTINGS.
	Owner: Chat 00 (moved here from DataService/SettingsSchema, Chat 20). Changes: request via handoff.
	Chat 27B (additive): UiVolume (AudioController's UI bus), ColorblindInks (client-side ink remap to
	TeamConfig.ColorblindPalette, visuals only) and OnboardingDone (the first-time tips were dismissed).
	A field with Hidden = true is persisted like any other but is not a player-facing option: the
	SETTINGS screen never lists it, so its "reset this tab" never touches it either.
	(2026-10-10, user request, additive) CameraView: "Third" (default) or "First" person (CameraController/FirstPerson).
	(2026-10-15, InkShot Settings, additive; reference/settings_inkshot) AimSensitivity / AimFovScale / ToggleAim (zoom),
	WeaponsVolume / MovementVolume (AudioController buses), Crosshair* (CrosshairRig look; the defaults reproduce
	today's crosshair: the rig scales each style by setting / default).
	(2026-11-02, FinalSettings, additive; reference/final_settings/build/systems) HitSounds (the hit-marker / headshot
	ticks, AudioController), MuteInBackground (silence while the window is in the background, AudioController), Shadows
	(Lighting.GlobalShadows on this client), Particles (Low / Medium cap the effects' particles, FXController and the
	ink VFX; High = the graphics tier alone) and UiScale (the HUD and menus x 0.8-1.2); DisplaySettingsController
	draws Shadows, UiScale and the ShowFps counter.
	(2026-11-08, PartyUI round 2, plan D18, additive; reference/party_ui/build/r2/CONTRACT.md) PartyInvites: who may invite
	you to a party (Everyone, the default / Friends / Nobody); PartyService enforces it (QueueConfig.Party.InvitePrivacy).
	(2026-11-08, user request, additive; reference/avatar_r6) AvatarRig: the body you wear (R6, the default / R15); AvatarService
	rebuilds it when this changes, and AvatarConfig.Rig says who may pick R15.
	(2026-11-10, user request, additive; reference/camera_view_setting) MatchView: the view in matches, First (the default)
	or Third, listed as SETTINGS > CONTROLS > CAMERA VIEW while CameraConfig.FirstPerson.MatchViewChoice. A new field so
	every saved profile starts in first person (CameraView, the 2026-11-03 setting, was saved as "Third" by default).
	(2026-11-11, Update List build, additive; reference/update_list/build/CONTRACT.md, PLAN D14 / D15) LastSeenUpdate
	(Hidden): the newest Update of Shared.Config.UpdateLog this player has seen. UpdateListController opens the Update
	List by itself once while UpdateLogModel.latest() is above it, and closing the list saves latest() into it.
	(2026-11-12, Missions Panel build, additive; reference/lobby_hud_polished/build/missions, PLAN §14 D42) MissionsPanel
	(Hidden): the lobby's Missions Panel is "Open" (the default) or "Tucked" away behind its arrow (LobbyScreen.HudMissions
	saves it when the player presses the arrow; phones always start tucked away and never save).
	(2026-11-18, NewInkShot Settings, systems helper, additive; reference/settings_newinkshot/build/systems/CHANGES.md) the
	5-tab Settings screen's eight new rows (its PLAN §4a), every default = today's game: ControllerDeadzone (the look stick's
	inner dead zone, InputProcessor; 0.11 = InputConfig's LookDeadZone; the rows step 0.01), ScrollWheelEquip (the mouse
	wheel cycles the weapon slots), ToggleMatchInfo (a Match Info key press opens / closes the score-board instead of
	holding it, MatchHud), ReducedVignettes (the screen-edge vignettes at SettingsController.Readers'
	REDUCED_VIGNETTE_SCALE), ShowDeathEffects (the goo burst when someone is splatted, FXController), ShowNametags (names
	and titles over other players' heads: EnemyBars, TitleController, LobbyWalk), DamageMarkerType (Stacked = today's
	damage numbers / Static = one running total per enemy / Off; CombatTextScreen) and OverrideSpecial (every gun draws
	the default crosshair class, CrosshairRig).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type FieldSpec = {
	Kind: "number" | "boolean" | "enum",
	Default: any,
	Min: number?,
	Max: number?,
	Values: { string }?,
	Hidden: boolean?, -- (Chat 27B) persisted state, not a menu option (OnboardingDone)
}

return Immutable.deepFreeze({
	Version = 1,
	Fields = {
		MouseSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		GamepadSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		TouchSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		InvertY = { Kind = "boolean", Default = false },
		FieldOfView = { Kind = "number", Default = 82, Min = 65, Max = 100 }, -- horizontal degrees (Hor+)
		ToggleSquid = { Kind = "boolean", Default = false }, -- hold by default (GAMEPLAY.md Q10)
		AimAssist = { Kind = "boolean", Default = true }, -- gamepad/touch only
		CameraShake = { Kind = "number", Default = 1, Min = 0, Max = 1 },
		MasterVolume = { Kind = "number", Default = 0.8, Min = 0, Max = 1 },
		MusicVolume = { Kind = "number", Default = 0.6, Min = 0, Max = 1 },
		SfxVolume = { Kind = "number", Default = 0.85, Min = 0, Max = 1 },
		UiVolume = { Kind = "number", Default = 0.85, Min = 0, Max = 1 }, -- menu / interface sounds (UI bus)
		GraphicsQuality = { Kind = "enum", Default = "Auto", Values = { "Auto", "Low", "Medium", "High" } },
		ShowFps = { Kind = "boolean", Default = false },
		ColorblindInks = { Kind = "boolean", Default = false }, -- visuals only: gameplay never changes
		OnboardingDone = { Kind = "boolean", Default = false, Hidden = true }, -- first-time tips dismissed
		-- (2026-10-10, user request) Third = behind the character (default), First = through its eyes (CameraController)
		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
		-- (2026-11-10, user request) the view in matches while CameraConfig.FirstPerson.ForceInMatch: First = through the
		-- eyes (default), Third = behind the character (FirstPerson.allowedView; MatchViewChoice lists it)
		MatchView = { Kind = "enum", Default = "First", Values = { "First", "Third" } },
		-- (2026-10-15, InkShot Settings) zoom: look speed while aiming (x the sensitivity), share of each gun's zoom,
		-- and click-to-aim for the mouse (pad / touch already toggle)
		AimSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		AimFovScale = { Kind = "number", Default = 1, Min = 0, Max = 1 },
		ToggleAim = { Kind = "boolean", Default = false },
		-- (2026-10-15) the Weapons / Movement buses (children of Master, beside SFX)
		WeaponsVolume = { Kind = "number", Default = 1, Min = 0, Max = 1 },
		MovementVolume = { Kind = "number", Default = 1, Min = 0, Max = 1 },
		-- (2026-10-15) the crosshair: dot / bar thickness / bar length (the defaults = today's look), colour, outline
		CrosshairDot = { Kind = "number", Default = 3, Min = 0, Max = 10 },
		CrosshairWidth = { Kind = "number", Default = 3, Min = 0, Max = 10 },
		CrosshairLength = { Kind = "number", Default = 8, Min = 0, Max = 30 },
		CrosshairR = { Kind = "number", Default = 255, Min = 0, Max = 255 },
		CrosshairG = { Kind = "number", Default = 255, Min = 0, Max = 255 },
		CrosshairB = { Kind = "number", Default = 255, Min = 0, Max = 255 },
		CrosshairOutline = { Kind = "boolean", Default = true },
		CrosshairOutlineT = { Kind = "number", Default = 0.2, Min = 0, Max = 1 },
		-- (2026-11-02, FinalSettings) audio: the hit-marker / headshot ticks, and silence while the game is in the background
		HitSounds = { Kind = "boolean", Default = true },
		MuteInBackground = { Kind = "boolean", Default = false },
		-- (2026-11-02) graphics: shadows, the particle cap (High = the graphics tier alone) and the HUD / menu scale
		Shadows = { Kind = "boolean", Default = true },
		Particles = { Kind = "enum", Default = "High", Values = { "Low", "Medium", "High" } },
		UiScale = { Kind = "number", Default = 1, Min = 0.8, Max = 1.2 },
		-- (2026-11-08, PartyUI D18) who may invite you to a party (PartyCore refuses the rest: TargetFriendsOnly / TargetPrivate)
		PartyInvites = { Kind = "enum", Default = "Everyone", Values = { "Everyone", "Friends", "Nobody" } },
		-- (2026-11-08) the body you wear (RigChoice, AvatarService)
		AvatarRig = { Kind = "enum", Default = "R6", Values = { "R6", "R15" } },
		-- (2026-11-11, Update List D15) the newest UpdateLog Update this player has seen (persisted state, not a menu
		-- option): the list opens by itself while UpdateLogModel.latest() is above it (D14)
		LastSeenUpdate = { Kind = "number", Default = 0, Min = 0, Max = 1000000, Hidden = true },
		-- (2026-11-12, Missions Panel D42) the lobby's Missions Panel: open, or tucked away behind its arrow (persisted
		-- state, not a menu option)
		MissionsPanel = { Kind = "enum", Default = "Open", Values = { "Open", "Tucked" }, Hidden = true },
		-- (2026-11-18, NewInkShot Settings) the 5-tab screen's new rows; every default = today's game
		ControllerDeadzone = { Kind = "number", Default = 0.11, Min = 0, Max = 0.5 }, -- the look stick's dead zone
		ScrollWheelEquip = { Kind = "boolean", Default = true }, -- the mouse wheel cycles the weapon slots
		ToggleMatchInfo = { Kind = "boolean", Default = false }, -- a Match Info key press toggles the score-board
		ReducedVignettes = { Kind = "boolean", Default = false }, -- the screen-edge vignettes weaker
		ShowDeathEffects = { Kind = "boolean", Default = true }, -- the goo burst when someone is splatted
		ShowNametags = { Kind = "boolean", Default = true }, -- names and titles over other players' heads
		DamageMarkerType = { Kind = "enum", Default = "Stacked", Values = { "Stacked", "Static", "Off" } },
		OverrideSpecial = { Kind = "boolean", Default = false }, -- every gun draws the default crosshair class
		-- (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md) the tutorial's finished steps (persisted
		-- state, not a menu option): 0 = not started .. 3 = done (TutorialController, TutorialModel.Total)
		TutorialStep = { Kind = "number", Default = 0, Min = 0, Max = 3, Hidden = true },
	} :: { [string]: FieldSpec },
})
