--!strict
--[[
	MenuTypes — the contract between the menu facade (Menus/init) and its screens and overlays.

	A screen is built lazily the first time it is shown, inside the menu canvas. The facade owns
	navigation (MenuFlow); screens only call the App callbacks. Every screen must provide a focus
	target while shown, so gamepad selection is never lost.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local QueueModel = require(script.Parent.Model.QueueModel)
local SettingsBinding = require(script.Parent.Model.SettingsBinding)
local PlaylistModel = require(script.Parent.Model.PlaylistModel)
local LoadoutModel = require(script.Parent.Model.LoadoutModel)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
export type PadStyle = "Xbox" | "PlayStation"

-- One finished match of this session (merged with ProfileView.RecentMatches by MatchId, Chat 27B).
export type SessionMatch = {
	ModeId: string,
	MapId: string,
	Result: "Win" | "Loss" | "Draw" | "Played" | "Quit", -- Quit (Chat 27B): QUIT MATCH, no results entry
	Xp: number?,
	Turf: number?,
	Kills: number?,
	Deaths: number?,
	MatchId: string?, -- (Chat 27B) MatchResults.MatchId
	EndedAt: number?, -- (Chat 27B) when the results arrived; (2026-10-12) the server clock (ProfileModel.now()), not os.time()
}

-- Everything the screens read (kept current by the facade) and can ask for.
export type App = {
	-- State
	Profile: PlayerTypes.ProfileView?,
	LastReward: NetTypes.RewardGranted?,
	History: { SessionMatch }, -- newest first
	Queue: QueueModel.Queue,
	Availability: { [string]: PlaylistModel.Availability },
	Equip: LoadoutModel.EquipTracker,
	Settings: SettingsBinding.Binding,
	Studio: boolean,
	DisplayName: string,
	UserId: number,

	-- Signals screens may listen to (fired by the facade)
	ProfileChanged: CoreTypes.Signal<>,
	QueueChanged: CoreTypes.Signal<>,
	EquipChanged: CoreTypes.Signal<>,
	DeviceChanged: CoreTypes.Signal<>,

	-- Queries
	GetDevice: () -> Device,
	GetPadStyle: () -> PadStyle,
	GetPhase: () -> string?,
	IsWeaponReady: (weaponId: string) -> boolean,
	GetWeaponConfig: () -> any,
	GetLoadout: () -> CombatTypes.Loadout,

	-- Commands
	Open: (screen: string) -> (),
	Back: () -> (),
	Close: () -> (), -- close the menu (practice in the lobby / back to the match)
	Resume: () -> (),
	FinishOnboarding: () -> (),
	JoinQueue: (queueId: string) -> (),
	LeaveQueue: () -> (),
	RequestLoadout: (loadout: CombatTypes.Loadout) -> (),
	Toast: (text: string, kind: string?) -> (),
	Cue: (name: string) -> (),
	CreateAvatar: (parent: Instance, cframe: CFrame) -> any?, -- CharacterVisualController display puppet
	LobbyAction: (payload: { [string]: any }) -> (),
	SetReady: (ready: boolean) -> (),
	GetLobby: () -> NetTypes.CustomLobbyUpdated?,
	LobbyChanged: CoreTypes.Signal<>,
	-- (Chat 27B) QUIT MATCH on the pause overlay: RequestLeaveMatch; the flow follows the answer.
	-- (2026-11-10, the Settings screen's LOBBY button) `quiet`: no toasts, the caller shows the state itself. Returns
	-- whether the request went out, else why not ("Busy", "NoMatch", "Failed").
	QuitMatch: (quiet: boolean?) -> (boolean, string?),
	IsQuitting: () -> boolean, -- a quit request is waiting for the server
	-- (2026-11-10) a running match this player is in and can leave (QuitModel.canLeave on the live facts)
	CanQuitMatch: (() -> boolean)?,
	-- (2026-11-10) the answer to QuitMatch's request: "Left", or "Refused" with the reason (the server's, or "Timeout")
	QuitChanged: CoreTypes.Signal<string, string?>?,
	MatchChanged: CoreTypes.Signal<>?, -- (2026-11-10) the facts CanQuitMatch reads changed (match id, phase, Deployed)
	IsBenched: () -> boolean, -- quit the running match: PRACTICE / queueing wait for its end
	BenchChanged: CoreTypes.Signal<>?, -- (Chat 28) IsBenched() changed (fired by the facade)
	GetRanked: () -> any?, -- (Chat 27B) RankedController (Chat 22) when available
}

export type Screen = {
	Id: string,
	Root: Frame,
	-- Called each time the screen becomes the visible one (refresh data, reset sub-state).
	Show: (self: any) -> (),
	Hide: (self: any) -> (),
	-- The canvas size changed (design px); `compact` = short (touch / phone) canvas.
	Layout: (self: any, size: Vector2, compact: boolean) -> (),
	-- Per-frame animation while visible.
	Step: (self: any, dt: number, now: number) -> (),
	-- The object gamepad selection starts on (and falls back to).
	DefaultFocus: (self: any) -> GuiObject?,
	-- Screen-internal back (close a sub-panel); return true when handled.
	HandleBack: ((self: any) -> boolean)?,
	-- Left / right on a focused adjustable row (sliders, choices); return true when handled.
	HandleAdjust: ((self: any, object: GuiObject, direction: number) -> boolean)?,
	-- Shoulder buttons / Q E: previous / next tab; return true when handled.
	HandleTab: ((self: any, direction: number) -> boolean)?,
	Destroy: (self: any) -> (),
}

export type ScreenModule = {
	new: (app: App, parent: Frame) -> Screen,
}

return {}
