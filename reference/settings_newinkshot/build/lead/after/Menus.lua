--!strict
--[[
	Menus — the product flow (Chat 27), built and owned by UIController: loading screen, main menu
	(PLAY, LOCKER, SETTINGS, PROFILE, HOW TO PLAY, CREDITS, PRACTICE), matchmaking panel, private
	rooms, the in-match pause overlay, ink-wipe transitions, first-time tips, and the end-of-match
	REMATCH / MAIN MENU wiring. Documentation/UX_FLOW.md describes the flow.

	Structure (private children):
	  Model/*       pure logic (MenuFlow state machine, settings layout + binding, loadout rules,
	                playlists, queue, profile, onboarding) — specced in ServerStorage/Tests/Menus
	  Kit, MenuIcons, MenuTheme, MenuSounds   code-built UI kit (no uploaded assets)
	  Screens/*     one module per screen (MenuTypes.Screen), built lazily
	  Overlays/*    Backdrop (scrim + blur), Status (queue panel + toasts), Transition (wipes)

	Lifecycle: Menus.new(options) in UIController:Init (no Instances: state, Net listeners, the
	flow) and menus:Mount(playerGui, hud) once the HUD exists (builds the ScreenGuis, input
	bindings and the frame loop). Everything the menu changes elsewhere goes through public APIs:
	InputController:SetContext, UIController:SetHudVisible (via `hud`), CameraController:SetMode,
	SettingsController:Set, CharacterVisualController:CreateDisplayPuppet and the Remotes
	RequestJoinQueue / RequestLeaveQueue / RequestSetLoadout / RequestCustomLobbyAction /
	RequestSetReady. The server stays the authority for every outcome.

	Input: mouse / touch click the real GuiButtons; gamepad uses Roblox GUI selection (focus is
	always put back on the screen's default when lost); keyboard: arrows / Enter navigate and pick,
	Backspace = back, Q / E = tabs, P = open / close the menu (or pause in a match), C = cancel the
	search. Escape and the pad's Start open only the Roblox menu (wave H: no pause overlay on Escape).

	Settings-only mode (wave H, Chat 33; options.SettingsOnly, default RotationConfig.Enabled): the old
	menus leave the player flow. Nothing opens on join, no pause overlay, no P key, no queue / rooms /
	REMATCH; the only screen is SETTINGS (2026-10-10: drawn on the designer's StarterGui.UI.SettingsScreen,
	Screens/Settings -> SettingsDesigner), opened by UIController:OpenMenu("Settings") (the lobby's K /
	gamepad Start / settings buttons, LobbyController) over everything below the ink transition, closed by
	BACK / Backspace / B / CloseMenu. In this mode the facade never changes the input context, the HUD
	visibility or the camera (LobbyController owns them).
	(2026-11-06, bug fix "players can't open Settings in a match"; reference/bugfix_2026-11-06/settings_in_match/
	CHANGES.md) LobbyController is off on a match server (ServerRole "Match", the matchmaking build's gate), and it
	bound the only K / gamepad Start for this panel, so nothing opened it in a live match (Studio's trip keeps the lobby
	client, so no playtest showed it). Where the lobby's own binding ("Inkwave.Lobby") is not bound, this facade binds K /
	Start itself (InkMenu.SettingsKey, under the lobby's priority; K toggles, Start opens, a pad's Roblox-menu open opens
	it underneath, as the lobby does) and, while the panel is open, holds a Gameplay input context at Menu (gameplay
	input and the touch controls off, the cursor free; Gameplay again on close). With the lobby's binding there, nothing
	changes: the lobby decides.
	(2026-11-10, weapon inspect build D2; reference/weapon_inspect/build/settings/CHANGES.md) The match HUD's "L Lobby"
	pill made way for "V Inspect" and L no longer leaves a match while alive, so the SETTINGS screen has a LOBBY button
	(Screens/SettingsFinal). It leaves through this facade's own QUIT MATCH path: App.CanQuitMatch() (a running match the
	player is in: QuitModel.canLeave on the live MatchId / MatchPhase / Deployed, MenuSystem._matchFacts),
	App.QuitMatch(true) (the same RequestLeaveMatch, quiet: no toasts, the button shows the state), App.QuitChanged (the
	answer: "Left", or "Refused" + the reason) and App.MatchChanged (those facts changed). In settings-only mode a
	Notify LeftMatch is now taken when it answers a request this facade sent: Ok closes the panel (the lobby, or the trip
	back, takes over). Any other LeftMatch is still the match HUD's own, as before.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Catalog = require(script.Parent.Catalog)
local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Kit = require(script.Kit)
local LoadoutModel = require(script.Model.LoadoutModel)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MenuFlow = require(script.Model.MenuFlow)
local MenuSounds = require(script.MenuSounds)
local MenuTheme = require(script.MenuTheme)
local MenuTypes = require(script.MenuTypes)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Onboarding = require(script.Model.Onboarding)
local OptionalDeps = require(script.Parent.Internal.Deps)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local PlaylistModel = require(script.Model.PlaylistModel)
local ProfileModel = require(script.Model.ProfileModel)
local QueueModel = require(script.Model.QueueModel)
local QuitModel = require(script.Model.QuitModel)
local RankedModel = require(script.Model.RankedModel)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local SettingsBinding = require(script.Model.SettingsBinding)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local Backdrop = require(script.Overlays.Backdrop)
local Status = require(script.Overlays.Status)
local Transition = require(script.Overlays.Transition)

-- (2026-11-12, audit client_ui_hud#17) Credits / Home / HowToPlay / Locker / Pause / Play / Profile / Room are required on
-- their first open (ensureScreen): settings-only mode (the live game) never opens them
local Settings = require(script.Screens.Settings)

type App = MenuTypes.App
type Screen = MenuTypes.Screen
type Device = MenuTypes.Device
type Presentation = MenuFlow.Presentation
type Loadout = CombatTypes.Loadout
-- (2026-11-12, audit client_ui_hud#17) Screens/Pause's MatchInfo (that screen is required on its first open now)
type MatchInfo = {
	ModeName: string,
	MapName: string,
	Remaining: number?,
	Turf: number,
	Kills: number,
	Deaths: number,
	SpecialReady: boolean,
}

local COLOR = MenuTheme.Color

local ACTION_PAUSE = "InkMenu.Pause"
local ACTION_BACK = "InkMenu.Back"
local ACTION_TABS = "InkMenu.Tabs"
local ACTION_ADJUST = "InkMenu.Adjust"
local ACTION_NAV = "InkMenu.Navigate"
local ACTION_CANCEL = "InkMenu.CancelSearch"
local ACTION_PRIORITY = 3100 -- above InputController's gameplay bindings (3000)
-- (2026-11-06, bug fix: Settings in a match) K / gamepad Start where LobbyController's keys are not bound (a match
-- server): under the lobby's own binding (3050, which decides wherever it runs), above InputController's (3000)
local ACTION_SETTINGS_KEY = "InkMenu.SettingsKey"
local SETTINGS_KEY_PRIORITY = 3040
local LOBBY_KEYS_ACTION = "Inkwave.Lobby" -- LobbyController's ACTION_NAME (K / Start there: InputRouting "Settings")

local JOIN_COOLDOWN = 0.6 -- RequestJoinQueue: burst 3, 1 per second
local LOADOUT_COOLDOWN = 0.35 -- RequestSetLoadout: burst 5, 2 per second
local RESULTS_POLL = 0.2
local STATUS_REFRESH = 0.25
local MATCH_WIPE_MIN = 1.4 -- the GET READY wipe stays at least this long
local HISTORY_MAX = 5

export type HudPort = {
	SetVisible: (visible: boolean) -> (),
	IsResultsShowing: () -> boolean,
	GetResultsButtons: () -> { GuiButton },
}

export type Options = {
	Net: any, -- Net.Client-shaped: On(name, handler) -> Connection, Fire(name, payload)
	SettingsController: any,
	InputController: any,
	CharacterController: any?,
	CameraController: any?,
	CharacterVisualController: any?,
	AudioController: any?, -- UI cues (UiClick, UiBack, ...) on its UI bus
	RankedController: any?, -- (Chat 27B) the PLAY screen's RANKED column (Chat 22's panel + status)
	Studio: boolean?,
	-- (wave H, Chat 33) only the settings panel, opened on request (default: RotationConfig.Enabled)
	SettingsOnly: boolean?,
}

-- (wave H, Chat 33) settings-only mode: the panel sits over the designer screens (menus 40-43,
-- results 47-49) and under the ink transition (70).
local SETTINGS_ONLY_ORDERS: { [string]: number } = {
	InkMenuBackdrop = 56,
	InkMenu = 57,
	InkMenuStatus = 58,
	InkMenuTransition = 59,
}

type MenusState = {
	_options: Options,
	_connections: { any },
	_flow: MenuFlow.State,
	_presented: Presentation?,
	_mounted: boolean,
	_destroyed: boolean,
	_hud: HudPort?,
	_app: App,
	_binding: SettingsBinding.Binding,
	_history: { MenuTypes.SessionMatch },
	_lastQueueId: string?,
	_lastJoinAt: number,
	_lastLoadoutAt: number,
	_found: NetTypes.MatchFound?,
	_onboardingSeen: boolean,
	_pendingToasts: { { Text: string, Kind: string? } },
	_canvas: Kit.CanvasHandle?,
	_backdrop: Backdrop.Backdrop?,
	_status: Status.Status?,
	_transition: Transition.Transition?,
	_sounds: MenuSounds.MenuSounds?,
	_screens: { [string]: Screen },
	_current: Screen?,
	_device: Device,
	_deviceOverride: Device?,
	_keyboardNav: boolean,
	_menuBindings: boolean,
	_cancelBinding: boolean,
	_cameraMode: string?,
	_context: string?,
	_hudVisible: boolean?,
	_resultsPollAt: number,
	_statusAt: number,
	_wipeShownAt: number,
	_wipePreviewUntil: number, -- Studio preview of a wipe (dev bridge)
	_now: number,
	_bridge: BindableFunction?,
	_weaponRegistry: any,
	-- (Chat 27B) a RequestLeaveMatch awaiting its answer; (2026-11-10) Quiet: the Settings screen's LOBBY sent it (no toasts)
	_quit: { MatchId: string, SentAt: number, Quiet: boolean }?,
	_settingsOnly: boolean, -- (Chat 33) wave H: only the settings panel, on request
	_settingsOpen: boolean,
	_settingsKeys: boolean, -- (2026-11-06) InkMenu.SettingsKey is bound (settings-only mode, once mounted)
	_heldContext: string?, -- (2026-11-06) the Gameplay context the open panel holds at Menu (no LobbyController)
}

local MenuSystem = {}
MenuSystem.__index = MenuSystem

export type Menus = typeof(setmetatable({} :: MenusState, MenuSystem))

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function number(value: any): number
	return if type(value) == "number" and value == value then value else 0
end

local function localPlayer(): Player?
	return Players.LocalPlayer
end

local function currentPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return if type(phase) == "string" then phase else nil
end

local function device(self: Menus): Device
	return self._deviceOverride or self._device
end

local function isOurs(self: Menus, object: Instance): boolean
	local canvas = self._canvas
	local status = self._status
	if (canvas ~= nil and object:IsDescendantOf(canvas.Gui)) or (status ~= nil and object:IsDescendantOf(status.Canvas.Gui)) then
		return true
	end
	-- (2026-10-10) a screen drawn in a designer ScreenGui of its own names it `Gui` (SETTINGS: the designer's
	-- StarterGui.UI.SettingsScreen, Screens/Settings): selections inside it are the menu's too
	local current = self._current
	local gui = if current ~= nil then (current :: any).Gui else nil
	return typeof(gui) == "Instance" and object:IsDescendantOf(gui)
end

local function toast(self: Menus, text: string, kind: string?)
	local status = self._status
	if status ~= nil then
		status:Toast(text, kind)
	else
		table.insert(self._pendingToasts, { Text = text, Kind = kind })
	end
end

-- Menu cue -> AudioController cue (Chat 19's UI bus). MenuSounds is the fallback without it.
local AUDIO_CUES: { [string]: string } = {
	Hover = "UiHover",
	Select = "UiClick",
	Start = "UiConfirm",
	Back = "UiBack",
	Toggle = "UiToggle",
	Tick = "UiSlider",
	Error = "UiError",
	XpTick = "XpTick",
	LevelUp = "LevelUp",
}

-- (Chat 27B) The UI bus volume: UiVolume, else SfxVolume (older settings), else full.
local UI_VOLUME_KEY = "UiVolume"

local function uiVolume(settings: any, key: string): number
	local ok, value = pcall(function()
		return settings:GetValue(key)
	end)
	if ok and type(value) == "number" then
		return value
	end
	if key == UI_VOLUME_KEY then
		return uiVolume(settings, "SfxVolume")
	end
	return 1
end

local function cue(self: Menus, name: string)
	if not self._mounted then
		return
	end
	local audio = self._options.AudioController
	local mapped = AUDIO_CUES[name]
	if audio ~= nil and mapped ~= nil then
		-- false from Play only means merged / capped: never double it with the fallback.
		local ok = pcall(function()
			audio:Play(mapped)
		end)
		if ok then
			return
		end
	end
	local sounds = self._sounds
	if sounds == nil and self._status ~= nil then
		sounds = MenuSounds.new((self._status :: Status.Status).Canvas.Gui)
		self._sounds = sounds
		local settings = self._options.SettingsController;
		(sounds :: MenuSounds.MenuSounds):SetVolume(uiVolume(settings, "MasterVolume"), uiVolume(settings, UI_VOLUME_KEY))
	end
	if sounds ~= nil then
		sounds:Play(name)
	end
end

local function playlistName(id: string?): string
	if id == nil then
		return "a match"
	end
	local view = PlaylistModel.get(id, true)
	return if view ~= nil then view.Name else id
end

------------------------------------------------------------------------------------------------
-- Flow
------------------------------------------------------------------------------------------------

local apply: (self: Menus, force: boolean?) -> ()

-- (Chat 33) Settings-only mode: Open "Settings" opens the panel; Back / Close / Resume / Home close it;
-- every other flow event is ignored (nothing else ever shows).
local SETTINGS_ONLY_CLOSERS: { [string]: boolean } = { Back = true, Close = true, Resume = true, Home = true, MainMenu = true }

local function dispatchSettingsOnly(self: Menus, event: MenuFlow.Event)
	local kind = event.Kind
	if kind == "Open" then
		if event.Screen ~= "Settings" or self._settingsOpen then
			return
		end
		self._settingsOpen = true
		apply(self, false)
	elseif SETTINGS_ONLY_CLOSERS[kind] and self._settingsOpen then
		self._settingsOpen = false
		apply(self, false)
	end
end

local function dispatch(self: Menus, event: MenuFlow.Event)
	if self._settingsOnly then
		dispatchSettingsOnly(self, event)
		return
	end
	if MenuFlow.handle(self._flow, event) then
		apply(self, false)
	end
end

------------------------------------------------------------------------------------------------
-- Net handlers (connected at construction, before any UI exists)
------------------------------------------------------------------------------------------------

local function settingsFlag(self: Menus): boolean?
	if not Onboarding.hasPersistentFlag() then
		return nil
	end
	local ok, value = pcall(function()
		return self._options.SettingsController:GetValue(Onboarding.FlagKey)
	end)
	return if ok and type(value) == "boolean" then value else nil
end

local function onProfile(self: Menus, view: any)
	if type(view) ~= "table" or type(view.Level) ~= "number" or type(view.Loadout) ~= "table" then
		return
	end
	local app = self._app
	local first = app.Profile == nil
	local before = LoadoutModel.current(app.Profile)
	app.Profile = view :: PlayerTypes.ProfileView
	if LoadoutModel.onProfile(app.Equip, view.Loadout) then
		local after = LoadoutModel.current(app.Profile)
		local changed = if after.WeaponId ~= before.WeaponId
			then after.WeaponId
			elseif after.SubWeaponId ~= before.SubWeaponId then after.SubWeaponId
			else after.SpecialId
		toast(self, LoadoutModel.name(changed) .. " equipped!", "Good")
		app.EquipChanged:Fire()
	end
	if first then
		local flag = Onboarding.persistedFlag(view, settingsFlag(self))
		dispatch(self, {
			Kind = "ProfileLoaded",
			FirstTime = Onboarding.shouldShow(app.Profile, flag, self._onboardingSeen),
		})
	end
	app.ProfileChanged:Fire()
end

local function onReward(self: Menus, payload: any)
	if type(payload) ~= "table" or type(payload.Xp) ~= "number" then
		return
	end
	self._app.LastReward = payload :: NetTypes.RewardGranted
	local latest = self._history[1]
	if latest ~= nil and latest.Xp == nil then
		latest.Xp = payload.Xp
	end
	self._app.ProfileChanged:Fire()
end

local function onResults(self: Menus, results: any)
	if type(results) ~= "table" or type(results.Combatants) ~= "table" or type(results.Winner) ~= "table" then
		return
	end
	local player = localPlayer()
	local myId = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	local mine: any = nil
	for _, entry in results.Combatants do
		if type(entry) == "table" and entry.CombatantId == myId then
			mine = entry
		end
	end
	local winner = results.Winner
	local result: "Win" | "Loss" | "Draw" | "Played" | "Quit" = "Played"
	if mine == nil and self._flow.Benched then
		result = "Quit" -- (Chat 27B) the match this player quit (no results entry)
	elseif winner.Kind == "Draw" then
		result = "Draw"
	elseif mine ~= nil then
		local won = (winner.Kind == "Team" and winner.TeamId == mine.TeamId) or (winner.Kind == "Combatant" and winner.CombatantId == myId)
		if won then
			result = "Win"
		else
			result = "Loss"
		end
	end
	table.insert(self._history, 1, {
		ModeId = if type(results.ModeId) == "string" then results.ModeId else "",
		MapId = if type(results.MapId) == "string" then results.MapId else "",
		Result = result,
		Xp = nil,
		Turf = if mine ~= nil then number(mine.TurfPoints) else nil,
		Kills = if mine ~= nil then number(mine.Kills) else nil,
		Deaths = if mine ~= nil then number(mine.Deaths) else nil,
		MatchId = if type(results.MatchId) == "string" then results.MatchId else nil,
		EndedAt = ProfileModel.now(), -- (2026-10-12, live audit) server clock, like the saved rows' stamps
	})
	while #self._history > HISTORY_MAX do
		table.remove(self._history)
	end
	self._app.ProfileChanged:Fire()
end

-- Friendly text for a QueueStatus.Reason (PlaylistModel), adjusted to where the player is.
local function queueReasonText(self: Menus, reason: string?, queueId: string?): string
	if reason == "InMatch" and self._flow.Benched then
		return "You quit this match — you can queue again once it ends"
	end
	-- (Chat 27B) RankedService refuses / cancels ranked searches and says why in RankedStatus.
	if queueId ~= nil and RankedModel.isRanked(queueId) then
		local gate = RankedModel.gate(self._options.RankedController)
		if gate.Known and not gate.CanQueue then
			return gate.Text
		end
	end
	return PlaylistModel.reasonText(reason)
end

local function handleQueueOutcome(self: Menus, outcome: QueueModel.Outcome?)
	if outcome == nil then
		return
	end
	local app = self._app
	local queueId = outcome.QueueId
	if outcome.Kind == "Started" then
		if queueId ~= nil then
			app.Availability[queueId] = "Available"
		end
	elseif outcome.Kind == "Refused" then
		local reason = outcome.Reason
		local unavailable = PlaylistModel.isUnavailableReason(reason)
			or (reason == nil and not MatchPhases.IsInMatch(self._flow.Phase))
		if queueId ~= nil and unavailable then
			app.Availability[queueId] = "Unavailable"
			-- QueueStatus.Reason (Chat 27B) says why; an older server sends none.
			local why = if reason ~= nil then PlaylistModel.reasonText(reason) else "isn't available yet"
			toast(self, playlistName(queueId) .. (if reason ~= nil then ": " else " ") .. why, "Error")
		else
			toast(self, queueReasonText(self, reason, queueId), "Error")
		end
	elseif outcome.Kind == "Ended" then
		if not PlaylistModel.isSilentReason(outcome.Reason) then
			toast(self, queueReasonText(self, outcome.Reason, queueId), "Error")
		end
	elseif outcome.Kind == "Found" then
		cue(self, "Start")
	end
end

local function onQueueStatus(self: Menus, payload: any)
	-- (2026-10-20, matchmaking build; code_map/BACKEND.md §E2) settings-only (the live game): the matchmaking banner
	-- (Controllers.MatchmakingController) shows the search; these menus would add a second toast and the Start cue
	if self._settingsOnly then
		return
	end
	if type(payload) ~= "table" or type(payload.State) ~= "string" then
		return
	end
	handleQueueOutcome(self, QueueModel.onStatus(self._app.Queue, payload :: NetTypes.QueueStatus, os.clock()))
	self._app.QueueChanged:Fire()
end

local function onMatchFound(self: Menus, payload: any)
	if self._settingsOnly then
		return -- (2026-10-20, matchmaking build) the banner owns MATCH FOUND! (see onQueueStatus)
	end
	if type(payload) ~= "table" or type(payload.ModeId) ~= "string" then
		return
	end
	self._found = payload :: NetTypes.MatchFound
	QueueModel.onMatchFound(self._app.Queue, payload :: NetTypes.MatchFound)
	self._app.QueueChanged:Fire()
end

local function onLobby(self: Menus, payload: any)
	-- (2026-11-12, audit client_ui_hud#37) settings-only (the live game) has no rooms, as onQueueStatus / onMatchFound
	if self._settingsOnly then
		return
	end
	if type(payload) ~= "table" then
		return
	end
	local app = self._app
	local lobby: NetTypes.CustomLobbyUpdated? = if payload.LobbyId ~= nil then payload :: NetTypes.CustomLobbyUpdated else nil
	local was = app.GetLobby()
	local appFields: any = app
	appFields._lobby = lobby
	if was == nil and lobby ~= nil then
		toast(self, "Room " .. tostring(lobby.LobbyId) .. " is ready", "Good")
	elseif was ~= nil and lobby == nil then
		toast(self, "You left the room", nil)
	end
	app.LobbyChanged:Fire()
end

-- (2026-11-10, the Settings screen's LOBBY button) App.QuitChanged: the answer to a request quitMatch sent ("Left", or
-- "Refused" + the reason); App.MatchChanged: a fact CanQuitMatch reads changed (the match id, its phase, Deployed).
local function quitChanged(self: Menus, state: string, reason: string?)
	local signal = self._app.QuitChanged
	if signal ~= nil then
		signal:Fire(state, reason)
	end
end

local function matchChanged(self: Menus)
	local signal = self._app.MatchChanged
	if signal ~= nil then
		signal:Fire()
	end
end

-- (Chat 27B) MatchService's answer to RequestLeaveMatch rides on Notify (Kind "LeftMatch").
-- (2026-10-11) Not in settings-only mode: there the match HUD's Lobby button sent the request and shows the answer
-- on its own row (MatchHud, Models/LobbyLeave); a menu toast would repeat it over the HUD.
-- (2026-11-10, weapon inspect build D2: the Settings screen's LOBBY button) ... except the answer to a request this
-- facade sent itself (quitMatch): Ok closes the settings panel and the server's side of the leave takes over (a lobby
-- server: Deployed false, the lobby comes back; a match server: the trip back). App.QuitChanged tells the screen
-- either way, and a quiet request shows no toast. The HUD's own leave (the death screen's LOBBY) is still its own.
local function onNotify(self: Menus, payload: any)
	local reply = QuitModel.parseReply(payload)
	if reply == nil then
		return
	end
	local quit = self._quit
	if self._settingsOnly and (quit == nil or (reply.MatchId ~= nil and reply.MatchId ~= quit.MatchId)) then
		return
	end
	self._quit = nil
	local quiet = quit ~= nil and quit.Quiet
	if reply.Ok then
		cue(self, "Back")
		if not quiet then
			toast(self, "You left the match", nil)
		end
		quitChanged(self, "Left", nil)
		if self._settingsOnly then
			dispatch(self, { Kind = "Close" })
		else
			dispatch(self, { Kind = "LeftMatch" })
		end
	else
		cue(self, "Error")
		if not quiet then
			toast(self, QuitModel.reasonText(reply.Reason), "Error")
		end
		quitChanged(self, "Refused", reply.Reason or "Failed")
	end
end

------------------------------------------------------------------------------------------------
-- Commands used by the screens (App)
------------------------------------------------------------------------------------------------

--[[
	(2026-11-10, weapon inspect build D2: the Settings screen's LOBBY button) The live facts a leave reads: the running
	match's id and phase (ReplicatedStorage attributes) and the rotation's Deployed on the local player (false in the
	lobby of a lobby server; true in the round and on a match server; nil where nothing writes it). A field, so specs can
	stand in for them.
]]
function MenuSystem._matchFacts(): (any, string?, any)
	local player = localPlayer()
	local deployed: any = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.Deployed) else nil
	return ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchId), currentPhase(), deployed
end

-- The phase a quit is judged by. Settings-only never follows the flow's phase (dispatchSettingsOnly drops its events):
-- there it is the live attribute.
local function quitPhase(self: Menus, livePhase: string?): string?
	return if self._settingsOnly then livePhase else self._flow.Phase
end

-- (2026-11-10) App.CanQuitMatch: a running match the player is in and can leave (the LOBBY button shows only then).
local function canQuitMatch(self: Menus): boolean
	if self._flow.Benched then
		return false -- (the full menus) already out of this match
	end
	local matchId, livePhase, deployed = MenuSystem._matchFacts()
	return QuitModel.canLeave(matchId, quitPhase(self, livePhase), deployed)
end

-- (Chat 27B) QUIT MATCH: ask MatchService to take the player out of the running match.
-- (2026-11-10) `quiet` (the Settings screen's LOBBY button): no toasts, the button shows the state itself. Returns
-- whether the request went out, else why not ("Busy", "NoMatch", "Failed").
local function quitMatch(self: Menus, quiet: boolean?): (boolean, string?)
	if self._quit ~= nil then
		return false, "Busy"
	end
	local matchId, livePhase = MenuSystem._matchFacts()
	local phase = quitPhase(self, livePhase)
	local request = QuitModel.request(matchId, phase)
	if request == nil then
		local reason = if QuitModel.canQuit(phase) then "Failed" else "NoMatch"
		if not quiet then
			toast(self, QuitModel.reasonText(reason), "Error")
		end
		return false, reason
	end
	local ok = pcall(self._options.Net.Fire, "RequestLeaveMatch", request)
	if not ok then
		if not quiet then
			toast(self, "Couldn't reach the server", "Error")
		end
		return false, "Failed"
	end
	self._quit = { MatchId = request.MatchId, SentAt = os.clock(), Quiet = quiet == true }
	if not quiet then
		toast(self, "Leaving the match...", nil)
	end
	return true, nil
end

-- A request with no answer after QuitModel.Timeout is dropped (the player may try again); (2026-11-10) a quiet one
-- shows no toast: App.QuitChanged tells its button.
local function quitTimeout(self: Menus, now: number)
	local quit = self._quit
	if quit ~= nil and now - quit.SentAt >= QuitModel.Timeout then
		self._quit = nil
		if not quit.Quiet then
			toast(self, QuitModel.reasonText("Timeout"), "Error")
		end
		quitChanged(self, "Refused", "Timeout")
	end
end
MenuSystem._quitTimeout = quitTimeout -- specs (internal)

local function joinQueue(self: Menus, queueId: string)
	local now = os.clock()
	if now - self._lastJoinAt < JOIN_COOLDOWN then
		return
	end
	self._lastJoinAt = now
	self._lastQueueId = queueId
	local ok = pcall(self._options.Net.Fire, "RequestJoinQueue", { QueueId = queueId })
	if not ok then
		toast(self, "Matchmaking is offline right now", "Error")
		return
	end
	QueueModel.onRequest(self._app.Queue, queueId, now)
	self._app.QueueChanged:Fire()
end

local function leaveQueue(self: Menus)
	local queue = self._app.Queue
	if queue.Phase == "Idle" then
		return
	end
	pcall(self._options.Net.Fire, "RequestLeaveQueue", {})
	QueueModel.onCancel(queue, os.clock())
	self._app.QueueChanged:Fire()
end

local function requestLoadout(self: Menus, loadout: Loadout)
	local app = self._app
	local profile = app.Profile
	if profile == nil then
		toast(self, "Your profile is still loading", "Error")
		return
	end
	local clean, reason = LoadoutModel.validate(profile :: any, loadout)
	if clean == nil then
		toast(self, if reason == "NotOwned" then "You don't own that yet" else "That loadout doesn't work", "Error")
		return
	end
	local now = os.clock()
	if now - self._lastLoadoutAt < LOADOUT_COOLDOWN then
		return
	end
	self._lastLoadoutAt = now
	local ok = pcall(self._options.Net.Fire, "RequestSetLoadout", clean)
	if not ok then
		toast(self, "Couldn't reach the server", "Error")
		return
	end
	LoadoutModel.request(app.Equip, clean, now)
	app.EquipChanged:Fire()
end

local function finishOnboarding(self: Menus)
	self._onboardingSeen = true
	if Onboarding.hasPersistentFlag() then
		pcall(function()
			self._options.SettingsController:Set(Onboarding.FlagKey, true)
		end)
	end
	dispatch(self, { Kind = "OnboardingDone" })
end

local function matchInfo(self: Menus): MatchInfo
	local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)
	local mapId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MapId)
	local endsAt = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchEndsAt)
	local controller = self._options.CharacterController
	local record: Instance? = nil
	if controller ~= nil then
		local ok, found = pcall(function()
			return controller:GetRecord()
		end)
		record = if ok then found else nil
	end
	local function attribute(name: string): any
		return if record ~= nil then record:GetAttribute(name) else nil
	end
	local attrs = Keys.CombatantAttributes
	return {
		ModeName = if type(modeId) == "string" then Catalog.modeName(modeId) else "Match",
		MapName = if type(mapId) == "string" then Catalog.mapName(mapId) else "",
		Remaining = if type(endsAt) == "number" then math.max(0, endsAt - Workspace:GetServerTimeNow()) else nil,
		Turf = number(attribute(attrs.TurfPoints)),
		Kills = number(attribute(attrs.Kills)),
		Deaths = number(attribute(attrs.Deaths)),
		SpecialReady = attribute(attrs.SpecialReady) == true,
	}
end

local function weaponReady(self: Menus, weaponId: string): boolean
	local registry = self._weaponRegistry
	if registry == nil then
		registry = OptionalDeps.shared({ "Weapons", "ArchetypeRegistry" }) or false
		self._weaponRegistry = registry
	end
	if registry == false or type(registry.IsImplemented) ~= "function" then
		return true
	end
	local ok, result = pcall(registry.IsImplemented, weaponId)
	return ok and result == true
end

local function createAvatar(self: Menus, parent: Instance, cframe: CFrame): any?
	local visuals = self._options.CharacterVisualController
	local player = localPlayer()
	if visuals == nil or player == nil then
		return nil
	end
	local ok, puppet = pcall(function()
		return visuals:CreateDisplayPuppet({ CFrame = cframe, UserId = player.UserId, Parent = parent })
	end)
	if not ok then
		warn("[Menus] display puppet failed: " .. tostring(puppet))
		return nil
	end
	return puppet
end

local function back(self: Menus)
	local current = self._current
	local handleBack = if current ~= nil then current.HandleBack else nil
	if handleBack ~= nil and handleBack(current) then
		return
	end
	dispatch(self, { Kind = "Back" })
end

local function buildApp(self: Menus): App
	local options = self._options
	local player = localPlayer()
	local app: any = {
		Profile = nil,
		LastReward = nil,
		History = self._history,
		Queue = QueueModel.new(),
		Availability = {},
		Equip = LoadoutModel.newTracker(),
		Settings = self._binding,
		Studio = options.Studio == true,
		DisplayName = if player ~= nil then player.DisplayName else "Player",
		UserId = if player ~= nil then player.UserId else 0,
		ProfileChanged = Signal.new() :: CoreTypes.Signal<>,
		QueueChanged = Signal.new() :: CoreTypes.Signal<>,
		EquipChanged = Signal.new() :: CoreTypes.Signal<>,
		DeviceChanged = Signal.new() :: CoreTypes.Signal<>,
		LobbyChanged = Signal.new() :: CoreTypes.Signal<>,
		BenchChanged = Signal.new() :: CoreTypes.Signal<>, -- (Chat 28)
		QuitChanged = Signal.new() :: CoreTypes.Signal<string, string?>, -- (2026-11-10) the answer to QuitMatch's request
		MatchChanged = Signal.new() :: CoreTypes.Signal<>, -- (2026-11-10) the facts CanQuitMatch reads changed
		_lobby = nil,
	}
	app.GetDevice = function(): Device
		return device(self)
	end
	app.GetPadStyle = function(): MenuTypes.PadStyle
		return if Catalog.key("Gamepad", "Confirm") == "CROSS" then "PlayStation" else "Xbox"
	end
	app.GetPhase = function(): string?
		return self._flow.Phase
	end
	app.IsWeaponReady = function(weaponId: string): boolean
		return weaponReady(self, weaponId)
	end
	app.GetWeaponConfig = function(): any
		return OptionalDeps.config("WeaponConfig")
	end
	app.GetLoadout = function(): Loadout
		return LoadoutModel.current(app.Profile)
	end
	app.Open = function(screen: string)
		dispatch(self, { Kind = "Open", Screen = screen })
	end
	app.Back = function()
		back(self)
	end
	app.Close = function()
		if self._flow.Benched then
			toast(self, "You quit this match — you can play again once it ends", "Error")
			return
		end
		dispatch(self, { Kind = "Close" })
	end
	app.Resume = function()
		dispatch(self, { Kind = "Resume" })
	end
	app.FinishOnboarding = function()
		finishOnboarding(self)
	end
	app.JoinQueue = function(queueId: string)
		joinQueue(self, queueId)
	end
	app.LeaveQueue = function()
		leaveQueue(self)
	end
	app.RequestLoadout = function(loadout: Loadout)
		requestLoadout(self, loadout)
	end
	app.Toast = function(text: string, kind: string?)
		toast(self, text, kind)
	end
	app.Cue = function(name: string)
		cue(self, name)
	end
	app.CreateAvatar = function(parent: Instance, cframe: CFrame): any?
		return createAvatar(self, parent, cframe)
	end
	app.LobbyAction = function(payload: { [string]: any })
		local ok = pcall(options.Net.Fire, "RequestCustomLobbyAction", payload)
		if not ok then
			toast(self, "Couldn't reach the server", "Error")
		end
	end
	app.SetReady = function(ready: boolean)
		pcall(options.Net.Fire, "RequestSetReady", { Ready = ready })
	end
	app.GetLobby = function(): NetTypes.CustomLobbyUpdated?
		return app._lobby
	end
	app.QuitMatch = function(quiet: boolean?): (boolean, string?)
		return quitMatch(self, quiet)
	end
	app.CanQuitMatch = function(): boolean -- (2026-11-10) the Settings screen's LOBBY button shows only then
		return canQuitMatch(self)
	end
	app.IsQuitting = function(): boolean
		return self._quit ~= nil
	end
	app.IsBenched = function(): boolean
		return self._flow.Benched
	end
	app.GetRanked = function(): any?
		return options.RankedController
	end
	return app :: App
end

------------------------------------------------------------------------------------------------
-- Construction (UIController:Init — no Instances)
------------------------------------------------------------------------------------------------

function MenuSystem.new(options: Options): Menus
	assert(type(options) == "table", "Menus.new: options must be a table")
	assert(options.Net ~= nil and options.SettingsController ~= nil and options.InputController ~= nil, "Menus.new: Net, SettingsController and InputController are required")
	local binding = SettingsBinding.new(options.SettingsController)
	local state: MenusState = {
		_options = options,
		_connections = {},
		_flow = MenuFlow.new(os.clock()),
		_presented = nil,
		_mounted = false,
		_destroyed = false,
		_hud = nil,
		_app = nil :: any,
		_binding = binding,
		_history = {},
		_lastQueueId = nil,
		_lastJoinAt = -math.huge,
		_lastLoadoutAt = -math.huge,
		_found = nil,
		_onboardingSeen = false,
		_pendingToasts = {},
		_canvas = nil,
		_backdrop = nil,
		_status = nil,
		_transition = nil,
		_sounds = nil,
		_screens = {},
		_current = nil,
		_device = "KeyboardMouse",
		_deviceOverride = nil,
		_keyboardNav = false,
		_menuBindings = false,
		_cancelBinding = false,
		_cameraMode = nil,
		_context = nil,
		_hudVisible = nil,
		_resultsPollAt = 0,
		_statusAt = 0,
		_wipeShownAt = 0,
		_wipePreviewUntil = -math.huge,
		_now = os.clock(),
		_bridge = nil,
		_weaponRegistry = nil,
		_quit = nil,
		_settingsOnly = if options.SettingsOnly ~= nil then options.SettingsOnly == true else RotationConfig.Enabled == true,
		_settingsOpen = false,
		_settingsKeys = false,
		_heldContext = nil,
	}
	local self = setmetatable(state, MenuSystem)
	self._app = buildApp(self)

	local net = options.Net
	local function listen(name: string, handler: (any) -> ())
		local ok, connection = pcall(net.On, name, function(payload: any)
			if not self._destroyed then
				handler(payload)
			end
		end)
		if ok and connection ~= nil then
			table.insert(self._connections, connection)
		else
			warn(string.format("[Menus] could not listen to %s: %s", name, tostring(connection)))
		end
	end
	listen("PlayerDataSync", function(payload)
		onProfile(self, payload)
	end)
	listen("RewardGranted", function(payload)
		onReward(self, payload)
	end)
	listen("MatchResults", function(payload)
		onResults(self, payload)
	end)
	listen("QueueStatus", function(payload)
		onQueueStatus(self, payload)
	end)
	listen("MatchFound", function(payload)
		onMatchFound(self, payload)
	end)
	listen("CustomLobbyUpdated", function(payload)
		onLobby(self, payload)
	end)
	listen("Notify", function(payload)
		onNotify(self, payload)
	end)

	-- Match phase (the replicated attribute MatchService writes).
	local function onPhase()
		local phase = currentPhase()
		if phase == "Loading" then
			QueueModel.reset(self._app.Queue)
			self._app.QueueChanged:Fire()
		end
		dispatch(self, { Kind = "Phase", Phase = phase })
		matchChanged(self) -- (2026-11-10) the Settings screen's LOBBY button follows the phase
	end
	table.insert(
		self._connections,
		ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(onPhase)
	)
	-- (2026-11-10) ... and the match id and the rotation's Deployed (QuitModel.canLeave's other facts)
	local function onMatchFact()
		if not self._destroyed then
			matchChanged(self)
		end
	end
	table.insert(self._connections, ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchId):Connect(onMatchFact))
	local factsPlayer = localPlayer()
	if factsPlayer ~= nil then
		table.insert(self._connections, factsPlayer:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(onMatchFact))
	end
	MenuFlow.handle(self._flow, { Kind = "Phase", Phase = currentPhase() })

	-- Device.
	local input = options.InputController
	local okDevice, initial = pcall(function()
		return input:GetDevice()
	end)
	if okDevice and (initial == "KeyboardMouse" or initial == "Gamepad" or initial == "Touch") then
		self._device = initial
	end
	if input.DeviceChanged ~= nil then
		table.insert(self._connections, input.DeviceChanged:Connect(function(newDevice: any)
			if newDevice == "KeyboardMouse" or newDevice == "Gamepad" or newDevice == "Touch" then
				self._device = newDevice
				if newDevice ~= "KeyboardMouse" then
					self._keyboardNav = false
				end
				local canvas = self._canvas
				if canvas ~= nil then
					canvas:SetTouch(device(self) == "Touch")
				end
				local status = self._status
				if status ~= nil then
					status.Canvas:SetTouch(device(self) == "Touch")
				end
				self._app.DeviceChanged:Fire()
			end
		end))
	end
	table.insert(self._connections, UserInputService.GamepadConnected:Connect(function()
		Catalog.resetPadStyle()
		self._app.DeviceChanged:Fire()
	end))

	-- (wave H) Escape / Start open only the Roblox menu: no pause overlay underneath any more.
	return self
end

------------------------------------------------------------------------------------------------
-- Presentation
------------------------------------------------------------------------------------------------

local function ensureScreen(self: Menus, id: string): Screen?
	local existing = self._screens[id]
	if existing ~= nil then
		return existing
	end
	local canvas = self._canvas
	if canvas == nil then
		return nil
	end
	local app = self._app
	local parent = canvas.Canvas
	local ok, built = pcall(function(): Screen?
		-- (2026-11-12, audit client_ui_hud#17) the old screens are required here, on their first open
		if id == "Home" then
			return require(script.Screens.Home).new(app, parent)
		elseif id == "Play" then
			return require(script.Screens.Play).new(app, parent)
		elseif id == "Room" then
			return require(script.Screens.Room).new(app, parent)
		elseif id == "Locker" then
			return require(script.Screens.Locker).new(app, parent)
		elseif id == "Settings" then
			return Settings.new(app, parent)
		elseif id == "Profile" then
			return require(script.Screens.Profile).new(app, parent)
		elseif id == "Credits" then
			return require(script.Screens.Credits).new(app, parent)
		elseif id == "HowToPlay" then
			return require(script.Screens.HowToPlay).new(app, parent, function(): boolean
				return self._flow.Onboarding
			end)
		elseif id == "Pause" then
			return require(script.Screens.Pause).new(app, parent, function(): MatchInfo
				return matchInfo(self)
			end)
		end
		return nil
	end)
	if not ok or built == nil then
		warn(string.format("[Menus] screen %s failed to build: %s", id, tostring(built)))
		return nil
	end
	local screen = built :: Screen
	self._screens[id] = screen
	local okLayout, problem = pcall(function(): string?
		screen:Layout(canvas.Size, canvas.Compact)
		return nil
	end)
	if not okLayout then
		warn(string.format("[Menus] screen %s layout failed: %s", id, tostring(problem)))
	end
	return screen
end

local function showScreen(self: Menus, id: string?)
	local canvas = self._canvas
	if canvas == nil then
		return
	end
	local current = self._current
	if id == nil then
		if current ~= nil then
			current:Hide()
			self._current = nil
		end
		canvas.Gui.Enabled = false
		return
	end
	canvas.Gui.Enabled = true
	if current ~= nil and current.Id == id then
		return
	end
	if current ~= nil then
		current:Hide()
	end
	local screen = ensureScreen(self, id)
	self._current = screen
	if screen ~= nil then
		local ok, problem = pcall(function(): string?
			screen:Show()
			return nil
		end)
		if not ok then
			warn(string.format("[Menus] screen %s failed to show: %s", id, tostring(problem)))
		end
	end
end

local function transitionInfo(self: Menus, kind: string): Transition.Info
	if kind == "Boot" then
		return { Kicker = "", Title = "INKWAVE", Subtitle = "Loading your profile...", Accent = COLOR.Accent }
	elseif kind == "MatchLoading" then
		local found = self._found
		local modeAttr = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)
		local mapAttr = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MapId)
		local modeId = if type(modeAttr) == "string" and modeAttr ~= "" then modeAttr elseif found ~= nil then found.ModeId else ""
		local mapId = if type(mapAttr) == "string" and mapAttr ~= "" then mapAttr elseif found ~= nil then found.MapId else ""
		if modeId == "" then
			local playlist = PlaylistModel.get(self._lastQueueId or PlaylistModel.FeaturedId, true)
			modeId = if playlist ~= nil then playlist.ModeId else "TurfWar"
		end
		local entry = ModeCatalog.Get(modeId)
		return {
			Kicker = "GET READY!",
			Title = string.upper(if entry ~= nil then entry.DisplayName else Catalog.modeName(modeId)),
			Subtitle = Catalog.mapName(mapId),
			Accent = if entry ~= nil then entry.AccentColor else COLOR.Accent,
		}
	end
	local reward = ProfileModel.reward(self._app.LastReward)
	return {
		Kicker = "",
		Title = "BACK TO THE LOBBY",
		Subtitle = if reward ~= nil then reward.Xp .. "   " .. reward.Currency .. " coins" else "",
		Accent = COLOR.Accent,
	}
end

local function updateTransition(self: Menus, kind: string?)
	local transition = self._transition
	if transition == nil or self._now < self._wipePreviewUntil then
		return
	end
	local current = transition:GetKind()
	if kind == current then
		return
	end
	if kind == nil then
		-- The GET READY wipe stays up long enough to read (the Loading phase is short).
		if current == "MatchLoading" and self._now - self._wipeShownAt < MATCH_WIPE_MIN then
			return
		end
		transition:Hide(false)
		return
	end
	if kind == "MatchLoading" then
		self._wipeShownAt = self._now
		cue(self, "Start")
	end
	transition:Show(kind, transitionInfo(self, kind), kind == "Boot")
end

local function setContext(self: Menus, context: string)
	if self._context == context then
		return
	end
	self._context = context
	local input = self._options.InputController
	local ok, problem = pcall(function(): string?
		input:SetContext(context)
		return nil
	end)
	if not ok then
		warn("[Menus] SetContext failed: " .. tostring(problem))
	end
end

local function setLobbyCamera(self: Menus, lobby: boolean)
	local camera = self._options.CameraController
	if camera == nil then
		return
	end
	local wanted = if lobby then "Overview" else "Follow"
	if self._cameraMode == wanted or (not lobby and self._cameraMode == nil) then
		return
	end
	self._cameraMode = wanted
	pcall(function()
		camera:SetMode(wanted)
	end)
end

local function focusDefault(self: Menus)
	local current = self._current
	if current == nil then
		return
	end
	if device(self) == "Gamepad" or self._keyboardNav then
		Kit.select(current:DefaultFocus())
	elseif GuiService.SelectedObject ~= nil and isOurs(self, GuiService.SelectedObject) then
		Kit.select(nil)
	end
end

local function statusVisible(self: Menus): boolean
	local presented = self._presented
	if presented == nil then
		return false
	end
	local flow = presented.Flow
	return self._app.Queue.Phase ~= "Idle" and (flow == "Menu" or flow == "Roam" or flow == "Results")
end

local bindMenuActions: (self: Menus, enabled: boolean) -> ()
local bindCancel: (self: Menus, enabled: boolean) -> ()

local function refreshStatus(self: Menus)
	local status = self._status
	if status == nil then
		return
	end
	local visible = statusVisible(self)
	status:SetQueueVisible(visible)
	if visible then
		local cancelKey = if device(self) == "Touch" then "" else (if device(self) == "Gamepad" then "X" else "C")
		status:UpdateQueue(self._app.Queue, self._app.Studio, cancelKey)
	end
	bindCancel(self, visible and QueueModel.view(self._app.Queue, 0).CanCancel)
end

-- (2026-11-19, NewInkShot Settings build) The Settings template may ask for its backdrop: Backdrop = "Clear" (no dim: the
-- screen blurs the world itself, PLAN D18), else the pause dim as before.
local function settingsBackdrop(): any
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local screen = if playerGui ~= nil then playerGui:FindFirstChild("SettingsScreen") else nil
	return if screen ~= nil and screen:GetAttribute("Backdrop") == "Clear" then "Clear" else "Pause"
end

-- (Chat 33) The settings-only presentation: the SETTINGS screen over a dim, or nothing. The input
-- context, HUD and camera are never touched (LobbyController owns them).
local function settingsOnlyPresentation(open: boolean): Presentation
	return {
		Flow = if open then "Paused" else "Match",
		Screen = if open then "Settings" else nil,
		Backdrop = if open then settingsBackdrop() else nil,
		Transition = nil,
		InputContext = "Menu",
		HudVisible = false,
		LobbyCamera = false,
		FocusResults = false,
		Onboarding = false,
		CanGoBack = open,
		Benched = false,
	}
end

-- (2026-11-06, bug fix: Settings in a match) Whether LobbyController's keys are bound here: wherever it runs it owns K /
-- Start, the input context and the HUD; on a match server it is off, and so is its binding.
local function lobbyKeysBound(): boolean
	local ok, info = pcall(function(): any
		return ContextActionService:GetBoundActionInfo(LOBBY_KEYS_ACTION)
	end)
	return ok and type(info) == "table" and next(info) ~= nil
end

-- (2026-11-06, bug fix: Settings in a match) With no LobbyController to do it, the open panel holds a Gameplay input
-- context at Menu (gameplay input and the touch controls off, as on a lobby server) and gives it back on close, unless
-- something else changed it meanwhile. Map / Disabled / Menu are left alone.
local function holdSettingsContext(self: Menus, open: boolean)
	local input = self._options.InputController
	if open then
		if self._heldContext ~= nil or lobbyKeysBound() then
			return
		end
		local ok, context = pcall(function(): any
			return input:GetContext()
		end)
		if not ok or context ~= "Gameplay" then
			return
		end
		self._heldContext = context
		pcall(function()
			input:SetContext("Menu")
		end)
		return
	end
	local held = self._heldContext
	if held == nil then
		return
	end
	self._heldContext = nil
	pcall(function()
		if input:GetContext() == "Menu" then
			input:SetContext(held)
		end
	end)
end

local function applySettingsOnly(self: Menus, force: boolean?)
	local presentation = settingsOnlyPresentation(self._settingsOpen)
	local previous = self._presented
	if not force and MenuFlow.samePresentation(previous, presentation) then
		return
	end
	self._presented = presentation
	local backdrop = self._backdrop
	if backdrop ~= nil then
		backdrop:Set(presentation.Backdrop)
	end
	showScreen(self, presentation.Screen)
	bindMenuActions(self, presentation.Screen ~= nil)
	holdSettingsContext(self, presentation.Screen ~= nil) -- (2026-11-06) a match server: no LobbyController to do it
	refreshStatus(self)
	if presentation.Screen ~= nil and (previous == nil or previous.Screen ~= presentation.Screen) then
		focusDefault(self)
	elseif presentation.Screen == nil then
		local selected = GuiService.SelectedObject
		if selected ~= nil and isOurs(self, selected) then
			Kit.select(nil)
		end
	end
end

apply = function(self: Menus, force: boolean?)
	if not self._mounted or self._destroyed then
		return
	end
	if self._settingsOnly then
		applySettingsOnly(self, force)
		return
	end
	local presentation = MenuFlow.present(self._flow)
	local previous = self._presented
	if not force and MenuFlow.samePresentation(previous, presentation) then
		return
	end
	self._presented = presentation
	local backdrop = self._backdrop
	if backdrop ~= nil then
		backdrop:Set(presentation.Backdrop)
	end
	showScreen(self, presentation.Screen)
	updateTransition(self, presentation.Transition)
	setContext(self, presentation.InputContext)
	local hud = self._hud
	if hud ~= nil and self._hudVisible ~= presentation.HudVisible then
		self._hudVisible = presentation.HudVisible
		hud.SetVisible(presentation.HudVisible)
	end
	setLobbyCamera(self, presentation.LobbyCamera)
	bindMenuActions(self, presentation.Screen ~= nil)
	refreshStatus(self)
	if previous ~= nil and previous.Benched ~= presentation.Benched then
		local benchChanged = self._app.BenchChanged
		if benchChanged ~= nil then
			benchChanged:Fire() -- (Chat 28) e.g. Home's "Close menu" hint
		end
	end
	if presentation.Screen ~= nil and (previous == nil or previous.Screen ~= presentation.Screen) then
		focusDefault(self)
	elseif presentation.Screen == nil then
		local selected = GuiService.SelectedObject
		if selected ~= nil and isOurs(self, selected) then
			Kit.select(nil)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Input (ContextActionService; only while a menu screen is up, except P and cancel-search)
------------------------------------------------------------------------------------------------

local function typing(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil
end

local function selectedObject(): GuiObject?
	return GuiService.SelectedObject
end

-- Keyboard navigation: follow NextSelection links, else the nearest shown selectable in that
-- direction inside the current screen.
local function navigate(self: Menus, direction: Vector2)
	local current = self._current
	if current == nil then
		return
	end
	self._keyboardNav = true
	local selected = selectedObject()
	if selected == nil or not Kit.isShown(selected) or not isOurs(self, selected) then
		Kit.select(current:DefaultFocus())
		return
	end
	local linked: GuiObject? = if direction.Y < 0
		then selected.NextSelectionUp
		elseif direction.Y > 0 then selected.NextSelectionDown
		elseif direction.X < 0 then selected.NextSelectionLeft
		else selected.NextSelectionRight
	if linked ~= nil and linked ~= selected and Kit.isShown(linked) then
		Kit.navigateTo(linked)
		return
	end
	local origin = selected.AbsolutePosition + selected.AbsoluteSize / 2
	local best: GuiObject? = nil
	local bestScore = math.huge
	for _, descendant in current.Root:GetDescendants() do
		if descendant:IsA("GuiButton") and descendant ~= selected and descendant.Selectable and Kit.isShown(descendant) then
			local center = descendant.AbsolutePosition + descendant.AbsoluteSize / 2
			local delta = center - origin
			local along = delta.X * direction.X + delta.Y * direction.Y
			if along > 4 then
				local across = math.abs(delta.X * direction.Y) + math.abs(delta.Y * direction.X)
				local score = along + across * 2
				if score < bestScore then
					bestScore = score
					best = descendant
				end
			end
		end
	end
	if best ~= nil then
		Kit.navigateTo(best)
	end
end

local function onMenuAction(self: Menus, actionName: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if typing() then
		return Enum.ContextActionResult.Pass
	end
	local keyCode = input.KeyCode
	local current = self._current
	if actionName == ACTION_BACK then
		cue(self, "Back")
		back(self)
		return Enum.ContextActionResult.Sink
	elseif actionName == ACTION_TABS then
		local direction = if keyCode == Enum.KeyCode.Q or keyCode == Enum.KeyCode.ButtonL1 then -1 else 1
		local handleTab = if current ~= nil then current.HandleTab else nil
		if handleTab ~= nil and handleTab(current, direction) then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	elseif actionName == ACTION_ADJUST then
		local direction = if keyCode == Enum.KeyCode.Left or keyCode == Enum.KeyCode.DPadLeft then -1 else 1
		local selected = selectedObject()
		local handleAdjust = if current ~= nil then current.HandleAdjust else nil
		if selected ~= nil and handleAdjust ~= nil and handleAdjust(current, selected, direction) then
			return Enum.ContextActionResult.Sink
		end
		if keyCode == Enum.KeyCode.Left or keyCode == Enum.KeyCode.Right then
			navigate(self, Vector2.new(direction, 0))
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	elseif actionName == ACTION_NAV then
		if keyCode == Enum.KeyCode.Up then
			navigate(self, Vector2.new(0, -1))
		elseif keyCode == Enum.KeyCode.Down then
			navigate(self, Vector2.new(0, 1))
		else
			local selected = selectedObject()
			if selected == nil or not isOurs(self, selected) then
				self._keyboardNav = true
				if current ~= nil then
					Kit.select(current:DefaultFocus())
				end
			elseif selected:IsA("TextBox") then
				selected:CaptureFocus()
			else
				Kit.activate(selected)
			end
		end
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

bindMenuActions = function(self: Menus, enabled: boolean)
	if self._menuBindings == enabled then
		return
	end
	self._menuBindings = enabled
	if not enabled then
		for _, name in { ACTION_BACK, ACTION_TABS, ACTION_ADJUST, ACTION_NAV } do
			ContextActionService:UnbindAction(name)
		end
		self._keyboardNav = false
		return
	end
	local function handler(actionName: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		return onMenuAction(self, actionName, state, input)
	end
	ContextActionService:BindActionAtPriority(ACTION_BACK, handler, false, ACTION_PRIORITY, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	ContextActionService:BindActionAtPriority(
		ACTION_TABS,
		handler,
		false,
		ACTION_PRIORITY,
		Enum.KeyCode.Q,
		Enum.KeyCode.E,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1
	)
	ContextActionService:BindActionAtPriority(
		ACTION_ADJUST,
		handler,
		false,
		ACTION_PRIORITY,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight
	)
	ContextActionService:BindActionAtPriority(
		ACTION_NAV,
		handler,
		false,
		ACTION_PRIORITY,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Return,
		Enum.KeyCode.KeypadEnter
	)
end

bindCancel = function(self: Menus, enabled: boolean)
	if self._cancelBinding == enabled then
		return
	end
	self._cancelBinding = enabled
	if not enabled then
		ContextActionService:UnbindAction(ACTION_CANCEL)
		return
	end
	ContextActionService:BindActionAtPriority(ACTION_CANCEL, function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin or typing() then
			return Enum.ContextActionResult.Pass
		end
		cue(self, "Back")
		leaveQueue(self)
		return Enum.ContextActionResult.Sink
	end, false, ACTION_PRIORITY, Enum.KeyCode.C, Enum.KeyCode.ButtonX)
end

--[[
	(2026-11-06, bug fix: Settings in a match; reference/bugfix_2026-11-06/settings_in_match/CHANGES.md) K / gamepad Start
	for the settings panel where LobbyController's keys are not bound (a match server, where LobbyController is off). The
	lobby's rules (LobbyController openSettings / onAction): K toggles the panel (sunk); Start only opens it and passes
	on (the Roblox menu may open with it); typing passes. Wherever the lobby's binding is there (a lobby server, Studio's
	trip) it passes untouched. Returns what the binding returns (specs / DevBridge "SettingsKey" call it directly).
]]
local function settingsKeyPress(self: Menus, keyCode: Enum.KeyCode): Enum.ContextActionResult
	if typing() or self._destroyed or not self._settingsOnly or lobbyKeysBound() then
		return Enum.ContextActionResult.Pass
	end
	if keyCode == Enum.KeyCode.ButtonStart then
		dispatch(self, { Kind = "Open", Screen = "Settings" })
		return Enum.ContextActionResult.Pass
	end
	if self._settingsOpen then
		dispatch(self, { Kind = "Close" })
	else
		dispatch(self, { Kind = "Open", Screen = "Settings" })
	end
	return Enum.ContextActionResult.Sink
end

local function bindSettingsKeys(self: Menus)
	if self._settingsKeys or not self._settingsOnly then
		return
	end
	self._settingsKeys = true
	ContextActionService:BindActionAtPriority(ACTION_SETTINGS_KEY, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return settingsKeyPress(self, input.KeyCode)
	end, false, SETTINGS_KEY_PRIORITY, Enum.KeyCode.K, Enum.KeyCode.ButtonStart) -- LobbyController.InputRouting.Keys.Settings
	-- a pad's Start opens Roblox's menu: the panel waits underneath (LobbyController's MenuOpened rule)
	table.insert(self._connections, GuiService.MenuOpened:Connect(function()
		if not self._destroyed and device(self) == "Gamepad" and not self._settingsOpen and not lobbyKeysBound() then
			dispatch(self, { Kind = "Open", Screen = "Settings" })
		end
	end))
end

-- specs / tools: the pieces above (internal)
MenuSystem._settingsKeyPress = settingsKeyPress
MenuSystem._holdSettingsContext = holdSettingsContext
MenuSystem._lobbyKeysBound = lobbyKeysBound
MenuSystem.SettingsKeyAction = ACTION_SETTINGS_KEY
MenuSystem.SettingsKeyPriority = SETTINGS_KEY_PRIORITY
MenuSystem.LobbyKeysAction = LOBBY_KEYS_ACTION

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

local function stepFocus(self: Menus)
	local presentation = self._presented
	if presentation == nil then
		return
	end
	local current = self._current
	local wantsSelection = device(self) == "Gamepad" or self._keyboardNav
	if presentation.Screen ~= nil and current ~= nil then
		if wantsSelection then
			local selected = selectedObject()
			if selected == nil or not Kit.isShown(selected) or not isOurs(self, selected) then
				Kit.select(current:DefaultFocus())
			end
		end
	elseif presentation.FocusResults and device(self) == "Gamepad" then
		local hud = self._hud
		if hud ~= nil then
			local buttons = hud.GetResultsButtons()
			local selected = selectedObject()
			local first: GuiButton? = buttons[1]
			if first ~= nil and (selected == nil or table.find(buttons, selected :: any) == nil) and Kit.isShown(first) then
				Kit.select(first)
			end
		end
	end
end

-- XP ticks while the HUD results screen fills its XP bar (0.6 s .. 1.8 s after it opens,
-- ResultsScreen), then the level-up sting (Chat 19 cues XpTick / LevelUp).
local XP_TICKS = 8
local XP_FILL_START = 0.6
local XP_FILL_TIME = 1.2

local function resultsFanfare(self: Menus)
	local reward = self._app.LastReward
	if reward == nil or number(reward.Xp) <= 0 then
		return
	end
	for index = 1, XP_TICKS do
		task.delay(XP_FILL_START + (index - 1) * XP_FILL_TIME / XP_TICKS, function()
			if self._flow.ResultsShowing and not self._destroyed then
				cue(self, "XpTick")
			end
		end)
	end
	if reward.LeveledUp then
		task.delay(XP_FILL_START + XP_FILL_TIME + 0.1, function()
			if self._flow.ResultsShowing and not self._destroyed then
				cue(self, "LevelUp")
			end
		end)
	end
end

local function step(self: Menus, dt: number)
	local now = os.clock()
	self._now = now
	-- (2026-11-12, audit client_ui_hud#17) settings-only mode drops Tick (dispatchSettingsOnly): no event table each frame
	if not self._settingsOnly then
		dispatch(self, { Kind = "Tick", Now = now })
	end
	local app = self._app
	-- Timeouts.
	local outcome = QueueModel.step(app.Queue, now)
	if outcome ~= nil then
		handleQueueOutcome(self, outcome)
		app.QueueChanged:Fire()
	end
	if LoadoutModel.step(app.Equip, now) then
		toast(self, "Couldn't equip that — try again", "Error")
		app.EquipChanged:Fire()
	end
	quitTimeout(self, now) -- (2026-11-10) the Settings screen's LOBBY button hears of it too
	-- Results screen buttons (menu input + pad focus while it shows).
	local phase = if self._settingsOnly then nil else self._flow.Phase
	if phase == "Results" and now - self._resultsPollAt >= RESULTS_POLL then
		self._resultsPollAt = now
		local hud = self._hud
		local showing = false
		if hud ~= nil then
			local ok, result = pcall(hud.IsResultsShowing)
			showing = ok and result == true
		end
		local wasShowing = self._flow.ResultsShowing
		dispatch(self, { Kind = "ResultsShown", Showing = showing })
		if showing and not wasShowing then
			resultsFanfare(self)
		end
	elseif phase ~= "Results" and self._flow.ResultsShowing then
		dispatch(self, { Kind = "ResultsShown", Showing = false })
	end
	-- A GET READY wipe that waited for its minimum time.
	local presentation = self._presented
	if presentation ~= nil then
		updateTransition(self, presentation.Transition)
	end
	if now - self._statusAt >= STATUS_REFRESH then
		self._statusAt = now
		refreshStatus(self)
	end
	local current = self._current
	if current ~= nil then
		local ok, problem = pcall(function(): string?
			current:Step(dt, now)
			return nil
		end)
		if not ok then
			warn(string.format("[Menus] %s step failed: %s", current.Id, tostring(problem)))
		end
	end
	local status = self._status
	if status ~= nil then
		status:Step(dt, now)
	end
	local transition = self._transition
	if transition ~= nil then
		transition:Step(dt)
	end
	stepFocus(self)
end

------------------------------------------------------------------------------------------------
-- Mount (UIController, once the HUD exists)
------------------------------------------------------------------------------------------------

local createDevBridge: (self: Menus) -> ()

function MenuSystem.Mount(self: Menus, playerGui: Instance, hud: HudPort)
	if self._mounted then
		return
	end
	self._hud = hud
	local touch = device(self) == "Touch"

	self._backdrop = Backdrop.new(playerGui)
	local canvas = Kit.canvas(playerGui, "InkMenu", MenuTheme.DisplayOrder.Menu, Enum.ScreenInsets.CoreUISafeInsets)
	canvas:SetTouch(touch)
	canvas.Gui.Enabled = false
	self._canvas = canvas
	canvas:OnLayout(function(size: Vector2, compact: boolean)
		for id, screen in self._screens do
			local ok, problem = pcall(function(): string?
				screen:Layout(size, compact)
				return nil
			end)
			if not ok then
				warn(string.format("[Menus] %s layout failed: %s", id, tostring(problem)))
			end
		end
	end)
	local status = Status.new(playerGui, function()
		leaveQueue(self)
	end)
	status.Canvas:SetTouch(touch)
	self._status = status
	self._transition = Transition.new(playerGui)
	-- UI cues go through AudioController's UI bus; MenuSounds only stands in without it.
	if self._options.AudioController == nil then
		self._sounds = MenuSounds.new(status.Canvas.Gui)
	end
	Kit.setSoundHook(function(name: string)
		cue(self, name)
	end)

	-- Menu sounds follow the volume settings live (Master x UiVolume, like the UI bus).
	local settings = self._options.SettingsController
	local function syncVolume()
		local sounds = self._sounds
		if sounds == nil then
			return
		end
		sounds:SetVolume(uiVolume(settings, "MasterVolume"), uiVolume(settings, UI_VOLUME_KEY))
	end
	syncVolume()
	if settings.Changed ~= nil then
		table.insert(self._connections, settings.Changed:Connect(function(key: string)
			if key == "MasterVolume" or key == UI_VOLUME_KEY or key == "SfxVolume" then
				syncVolume()
			end
		end))
	end

	-- P: open / close the menu in the lobby, pause / resume in a match (not in settings-only mode).
	if not self._settingsOnly then
		ContextActionService:BindActionAtPriority(ACTION_PAUSE, function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or typing() then
				return Enum.ContextActionResult.Pass
			end
			cue(self, "Select")
			dispatch(self, { Kind = "PauseKey" })
			return Enum.ContextActionResult.Sink
		end, false, ACTION_PRIORITY, Enum.KeyCode.P)
	else
		-- over the designer screens, under the ink transition; the dim catches clicks meant for them
		for _, child in playerGui:GetChildren() do
			local order = SETTINGS_ONLY_ORDERS[child.Name]
			if order ~= nil and child:IsA("ScreenGui") then
				child.DisplayOrder = order
			end
		end
		local backdrop = self._backdrop
		bindSettingsKeys(self) -- (2026-11-06) K / Start where LobbyController's keys are not bound (a match server)
		local dim = if backdrop ~= nil then backdrop.Gui:FindFirstChild("PauseDim") else nil
		if dim ~= nil and dim:IsA("GuiObject") then
			dim.Active = true
		end
	end

	-- Mouse movement ends keyboard navigation (hover takes over the focus look).
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement and self._keyboardNav then
			self._keyboardNav = false
			local selected = selectedObject()
			if selected ~= nil and isOurs(self, selected) and device(self) ~= "Gamepad" then
				Kit.select(nil)
			end
		end
	end))

	table.insert(self._connections, RunService.RenderStepped:Connect(PerfProbe.Wrap("UIController.Menus", function(dt: number)
		step(self, dt)
	end)))

	self._mounted = true
	for _, pending in self._pendingToasts do
		status:Toast(pending.Text, pending.Kind)
	end
	table.clear(self._pendingToasts)
	apply(self, true)
	if RunService:IsStudio() then
		createDevBridge(self)
	end
end

------------------------------------------------------------------------------------------------
-- Public API (UIController)
------------------------------------------------------------------------------------------------

-- Results REMATCH: search the same playlist again (Quick Turf War by default).
function MenuSystem.Rematch(self: Menus)
	if self._settingsOnly then
		return -- (wave H) no queue: the rotation starts the next round
	end
	local queue = self._app.Queue
	local queueId = self._lastQueueId or PlaylistModel.FeaturedId
	if queue.Phase == "Idle" then
		joinQueue(self, queueId)
		toast(self, "Rematch: searching " .. playlistName(queueId), "Good")
	end
	cue(self, "Start")
	dispatch(self, { Kind = "Rematch" })
end

-- Results MAIN MENU.
function MenuSystem.MainMenu(self: Menus)
	if self._settingsOnly then
		return
	end
	cue(self, "Back")
	dispatch(self, { Kind = "MainMenu" })
end

function MenuSystem.Open(self: Menus, screen: string?)
	dispatch(self, { Kind = "Open", Screen = screen or "Home" })
end

function MenuSystem.Close(self: Menus)
	dispatch(self, { Kind = "Close" })
end

function MenuSystem.IsOpen(self: Menus): boolean
	if self._settingsOnly then
		return self._settingsOpen
	end
	local presentation = MenuFlow.present(self._flow)
	return presentation.Screen ~= nil
end

function MenuSystem.GetPresentation(self: Menus): Presentation
	return MenuFlow.present(self._flow)
end

function MenuSystem.Inspect(self: Menus): { [string]: any }
	local presentation = MenuFlow.present(self._flow)
	local app = self._app
	local profile = app.Profile
	local selected = selectedObject()
	local input = self._options.InputController
	local okContext, context = pcall(function()
		return input:GetContext()
	end)
	local canvas = self._canvas
	local status = self._status
	local availability: { [string]: string } = {}
	for id, value in app.Availability do
		availability[id] = value
	end
	return {
		Flow = presentation.Flow,
		Screen = presentation.Screen,
		Stack = table.clone(self._flow.Stack),
		PauseStack = table.clone(self._flow.PauseStack),
		Backdrop = presentation.Backdrop,
		Transition = if self._transition ~= nil then self._transition:GetKind() else nil,
		InputContext = if okContext then context else nil,
		-- (2026-11-06, bug fix: Settings in a match) this facade's K / Start binding, whether the lobby's own is bound (it
		-- decides then), and the Gameplay context the open panel holds at Menu (nil = none)
		SettingsKeys = self._settingsKeys,
		LobbyKeys = lobbyKeysBound(),
		HeldContext = self._heldContext,
		HudVisible = self._hudVisible,
		LobbyCamera = presentation.LobbyCamera,
		CameraMode = self._cameraMode,
		Phase = self._flow.Phase,
		Device = device(self),
		KeyboardNav = self._keyboardNav,
		Selected = if selected ~= nil then selected:GetFullName() else nil,
		Onboarding = self._flow.Onboarding,
		OnboardingPending = self._flow.OnboardingPending,
		Benched = self._flow.Benched, -- (Chat 27B) quit the running match
		HomeHints = (function(): { string }? -- (Chat 28) the Home hint row ("Close menu" hidden while benched)
			local home: any = self._screens.Home
			return if home ~= nil and type(home._hintTexts) == "table" then table.clone(home._hintTexts) else nil
		end)(),
		Quitting = self._quit ~= nil,
		CanQuitMatch = canQuitMatch(self), -- (2026-11-10) the Settings screen's LOBBY button shows
		RecentMatches = if profile ~= nil and profile.RecentMatches ~= nil then #profile.RecentMatches else nil,
		SchemaVersion = if profile ~= nil then profile.SchemaVersion else nil,
		Settings27B = (function(): { [string]: any }
			local values: { [string]: any } = {}
			for _, key in { "OnboardingDone", "ColorblindInks", "UiVolume" } do
				local ok, value = pcall(function()
					return self._options.SettingsController:GetValue(key)
				end)
				values[key] = if ok then value else nil
			end
			local saved = if profile ~= nil and type(profile.Settings) == "table" then profile.Settings else nil
			values.SavedOnboardingDone = if saved ~= nil then (saved :: any).OnboardingDone else nil
			return values
		end)(),
		QueuePhase = app.Queue.Phase,
		QueueReason = app.Queue.LastReason,
		QueueId = app.Queue.QueueId,
		QueuePanel = if status ~= nil then status.Panel.Visible else false,
		Availability = availability,
		EquipStatus = app.Equip.Status,
		Level = if profile ~= nil then profile.Level else nil,
		Loadout = if profile ~= nil then table.clone(profile.Loadout) else nil,
		History = #self._history,
		Toasts = if status ~= nil then status:GetToasts() else {},
		SoundVolume = if self._sounds ~= nil then self._sounds:GetVolume() else nil,
		CanvasSize = if canvas ~= nil then canvas.Size else nil,
		CanvasScale = if canvas ~= nil then canvas.Factor else nil,
		Compact = if canvas ~= nil then canvas.Compact else nil,
		Built = (function()
			local ids = {}
			for id in self._screens do
				table.insert(ids, id)
			end
			table.sort(ids)
			return ids
		end)(),
	}
end

function MenuSystem.Destroy(self: Menus)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	holdSettingsContext(self, false) -- (2026-11-06) a held Gameplay context goes back
	for _, name in { ACTION_PAUSE, ACTION_BACK, ACTION_TABS, ACTION_ADJUST, ACTION_NAV, ACTION_CANCEL, ACTION_SETTINGS_KEY } do
		ContextActionService:UnbindAction(name)
	end
	for _, screen in self._screens do
		pcall(screen.Destroy, screen)
	end
	table.clear(self._screens)
	self._binding:Destroy()
	for _, object in { self._status, self._transition, self._backdrop } :: { any } do
		if object ~= nil then
			object:Destroy()
		end
	end
	if self._canvas ~= nil then
		self._canvas:Destroy()
	end
	Kit.setSoundHook(nil)
end

------------------------------------------------------------------------------------------------
-- Studio dev bridge (playtest automation): PlayerGui.InkMenu.DevBridge
------------------------------------------------------------------------------------------------

local function findButton(self: Menus, name: string): GuiObject?
	local roots: { Instance } = {}
	local current = self._current
	if current ~= nil then
		table.insert(roots, current.Root)
	end
	local status = self._status
	if status ~= nil then
		table.insert(roots, status.Canvas.Gui)
	end
	for _, root in roots do
		for _, descendant in root:GetDescendants() do
			if descendant.Name == name and descendant:IsA("GuiObject") and Kit.isShown(descendant) then
				return descendant
			end
		end
	end
	local hud = self._hud
	if hud ~= nil then
		for _, button in hud.GetResultsButtons() do
			if button.Name == name then
				return button
			end
		end
	end
	return nil
end

createDevBridge = function(self: Menus)
	local canvas = self._canvas
	if canvas == nil then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(command: any, a: any, b: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "Inspect" then
			return self:Inspect()
		elseif command == "Dispatch" then
			if type(a) == "table" and type(a.Kind) == "string" then
				dispatch(self, a)
			end
			return self:Inspect()
		elseif command == "Open" then
			self:Open(a)
			return self:Inspect()
		elseif command == "Back" then
			back(self)
			return self:Inspect()
		elseif command == "Close" then
			self:Close()
			return self:Inspect()
		elseif command == "Press" then
			local button = findButton(self, tostring(a))
			if button == nil then
				return false
			end
			if Kit.activate(button) then
				return true
			end
			-- HUD results buttons are not Kit buttons: route them like their Activated handlers.
			if button.Name == "REMATCH" then
				self:Rematch()
				return true
			elseif button.Name == "MAIN MENU" then
				self:MainMenu()
				return true
			end
			return false
		elseif command == "Select" then
			local button = findButton(self, tostring(a))
			Kit.select(button)
			return button ~= nil
		elseif command == "Key" then
			-- Menu keys without real input: Back, TabNext, TabPrev, Left, Right, Up, Down, Enter, Pause.
			local current = self._current
			if a == "Back" then
				back(self)
			elseif a == "TabNext" or a == "TabPrev" then
				local handleTab = if current ~= nil then current.HandleTab else nil
				if handleTab ~= nil then
					handleTab(current, if a == "TabNext" then 1 else -1)
				end
			elseif a == "Left" or a == "Right" then
				local selected = selectedObject()
				local handleAdjust = if current ~= nil then current.HandleAdjust else nil
				if not (selected ~= nil and handleAdjust ~= nil and handleAdjust(current, selected, if a == "Left" then -1 else 1)) then
					navigate(self, Vector2.new(if a == "Left" then -1 else 1, 0))
				end
			elseif a == "Up" or a == "Down" then
				navigate(self, Vector2.new(0, if a == "Up" then -1 else 1))
			elseif a == "Enter" then
				Kit.activate(selectedObject())
			elseif a == "Pause" then
				dispatch(self, { Kind = "PauseKey" })
			end
			return self:Inspect()
		elseif command == "SetSetting" then
			local ok = self._binding:SetValue(tostring(a), b)
			return { Ok = ok, Value = self._binding:Value(tostring(a)) }
		elseif command == "Equip" then
			local nextLoadout = LoadoutModel.withItem(self._app.GetLoadout(), tostring(a))
			if nextLoadout ~= nil then
				requestLoadout(self, nextLoadout)
			end
			return self._app.Equip.Status
		elseif command == "JoinQueue" then
			self._lastJoinAt = -math.huge
			joinQueue(self, tostring(a))
			return self._app.Queue.Phase
		elseif command == "LeaveQueue" then
			leaveQueue(self)
			return self._app.Queue.Phase
		elseif command == "QuitMatch" then
			-- (Chat 27B) The pause overlay's QUIT MATCH (after its confirm press).
			quitMatch(self)
			return { Quitting = self._quit ~= nil, Benched = self._flow.Benched }
		elseif command == "SetViewport" then
			local size = if type(a) == "table" and type(a.X) == "number" and type(a.Y) == "number" then Vector2.new(a.X, a.Y) else nil
			local touch = type(a) == "table" and a.Touch == true
			self._deviceOverride = if touch then "Touch" else nil
			canvas:SetTouch(touch or self._device == "Touch")
			canvas:SetOverride(size)
			local status = self._status
			if status ~= nil then
				status.Canvas:SetTouch(touch or self._device == "Touch")
				status.Canvas:SetOverride(size)
			end
			self._app.DeviceChanged:Fire()
			return { Size = canvas.Size, Scale = canvas.Factor, Compact = canvas.Compact }
		elseif command == "ForceDevice" then
			self._deviceOverride = if a == "KeyboardMouse" or a == "Gamepad" or a == "Touch" then a else nil
			canvas:SetTouch(device(self) == "Touch")
			self._app.DeviceChanged:Fire()
			return device(self)
		elseif command == "SettingsKey" then
			-- (2026-11-06) what a press of K (or "Start") does on this facade ("Pass" while the lobby's keys are bound)
			return settingsKeyPress(self, if a == "Start" then Enum.KeyCode.ButtonStart else Enum.KeyCode.K).Name
		elseif command == "Toast" then
			toast(self, tostring(a), b)
			return true
		elseif command == "PreviewWipe" then
			-- Shows a wipe ("Boot" | "MatchLoading" | "ToLobby") for `b` seconds (screenshots).
			local transition = self._transition
			local kind = tostring(a)
			if transition ~= nil then
				self._wipePreviewUntil = os.clock() + (if type(b) == "number" then b else 3)
				transition:Show(kind, transitionInfo(self, kind), false)
			end
			return true
		end
		return nil
	end
	bridge.Parent = canvas.Gui
	self._bridge = bridge
end

return MenuSystem
