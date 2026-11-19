--!strict
--[[
	MatchHud — the wave H in-match HUD (Documentation/WAVE_H.md §5 Chat 34): it drives the designer's
	screens bound by UiScreens (Chat 30) from one Store fed by Bindings, and decides which screen shows:

	  GameplayHUDScreen + CombatTextScreen   while the viewer is deployed in a running round (and the HUD is
	                                         not hidden by a menu) and NOT splatted (Chat 40)
	  SplattedScreen                         while the viewer is splatted (Screens/SplattedScreen, the snapshot's
	                                         DeathScreen on the kit); RESPAWN NOW -> host.OnRespawnNow;
	                                         (2026-10-07, user request) hidden while the stage map is open, as
	                                         INKWAVE's map hides its splat screen (the map shows the respawn
	                                         countdown), and faded back when it closes
	  StageMapScreen                         while the Map action is held in a round (MapController draws the map)
	  JudgingScreen + ResultsScreen          (Chat 43) the round's end as ONE sequence (RoundEnd on
	                                         Models/ResultsTimeline; the results cues play from the same
	                                         frames): MatchPhase Ended -> the end callout ("TIME'S UP!" /
	                                         "FINISH!") on the JudgingScreen; the Results phase (RotationState
	                                         Results, or MatchPhase Results without the rotation) -> JUDGING...,
	                                         the race with the drumroll, the hit + the winner's stamp, then the
	                                         results board with the jingle, until LOBBY is pressed
	  MVPWinnerScreen, JudgingMeterScreen,   (match end build, 2026-10-09; reference/match_end) the round-end SHOW
	  Top5PlayersScreen                      instead of the judge + board when MatchEndConfig.Enabled and the
	                                         results carry a Showcase: the MVP shot, the team bars, the top-5
	                                         line-up, joined by ink wipes, on RoundEnd's clock; the 3D stage is
	                                         MatchEndShow (options.Visuals + options.Camera); LOBBY sits on the
	                                         top-5 screen. A missing module or screen = the judge + board
	  MapVotingScreen                        the map vote (RotationState Voting / Loading) unless closed; (Chat 43)
	                                         closing it (X) brings the lobby back (OnVoteClosed); the lobby's
	                                         VOTE plate reopens it while it runs (:ReopenVote)
	  LeaderboardQuestsScreen                (2026-10-10, user request) the leaderboard while Tab is held where the
	                                         round HUD may show (also splatted; not over the open stage map;
	                                         keyboard only for now): every player of the round, one section per
	                                         team (Screens/LeaderboardScreen). Its Quests panel belongs to the
	                                         weekly quests work (QuestController); MatchHud only shows the screen
	Deployed = the Player attribute Deployed / RotationState.Deployed (Chat 31); before the rotation exists:
	the viewer's record is on a team while the match is live.
	(Chat 38) Overlays on the GameplayHUDScreen clone: damage-direction arcs from DamageTaken
	(Screens/DamageArcs: one per source, toward the attacker's live position, recomputed from the camera
	every frame; (2026-10-08) they stay on screen after the hits, and fade out when the attacker is splatted)
	and the ink warning beside the crosshair's gauge (Screens/InkWarning: LOW INK / NO INK /
	RELOAD + key; a reload refused for ink — R / the reload button / a trigger pull with nothing to fire —
	shows NO INK with the error cue).
	(2026-10-06, Figma Gameplay Polishing, user request) More overlays on the GameplayHUDScreen clone:
	Screens/HudCallouts (the kill banner for the viewer's feats from Models/KillFeats: Double Splat, Revenge, …;
	the countdown of the match's last ten seconds, red from 3; "1 Minute Left!" / "30 Seconds Left!"; the
	notification pill: the special's "Press F" and every short call-out, which no longer use the toast line
	when the screen has the pill), the arrow of Screens/DamageArcs (the screen's IncomingShot.Indicator) and
	Screens/EnemyBars (health bars over enemies: aimed at, or hurt in the last seconds; (2026-10-10) and over
	teammates while they are below full health, in the team's ink). :MountMinimap puts
	MapController's corner minimap on the screen's map card.
	(Chat 40) The death flow: a splat hides the match HUD (GameplayHUDScreen with its overlays, CombatText)
	and shows only the SplattedScreen while DeathCam spectates the killer (CameraController Spectate:
	follow behind and above them, orbit fallbacks); RESPAWN NOW greys out while the countdown runs and turns green
	when it reaches 0 ((2026-10-11, respawn grace) the record's RespawnReadyAt, DeathInfo.ReadyAt; a player who doesn't
	press it is respawned at RespawnAt, PlayerConfig.Respawn.RespawnNow.AutoGrace s later, while "Auto respawn in n"
	counts it down; the timer's cover below leads that automatic respawn). RespawnFlow plays the respawn: the
	ink splatter covers (from RESPAWN NOW, or CoverLead before the timer's respawn), the swap happens under
	the cover (death screen hidden, camera cut back to the player, the HUD shown with no transition), then
	the splats clear over the HUD. (2026-10-07, user request: the respawn transition of their reference video)
	When the InkSplatterScreen has Screen.GooWipe the cover is UI/GooWipe instead: the player's ink at once with a
	glow in the middle (GooWipe.CoverLead before the timer's respawn), then a glowing hole opens onto the spawn.
	(2026-10-09, user request: the respawn as an ink splat, at 1/4 speed) When the InkSplatterScreen has
	Screen.SplatWipe the cover is UI/SplatWipe (preferred over GooWipe): five splats of the player's ink land and a
	splat-shaped hole blasts open onto the spawn (SplatWipe.CoverLead before the timer's respawn). The lobby's deploy
	splatter is unchanged.
	(2026-10-08) A screen that UiScreens has not bound when its wait runs out (a slow client boot once bound the
	designer screens ~55 s in, after the death screen's 40 s wait: it stayed off for the whole session) binds as
	soon as UiScreens has it (UiScreens.Bound / Ready, :_bindLate); a death screen bound during a splat shows that
	death. Only a UiScreens that finished without the screen turns that part of the HUD off.
	(2026-10-10, gun inspect) options.Weapon's InspectChanged (WeaponController) tells GameplayScreen when the local
	player's inspect starts or ends (:_hookInspect -> GameplayScreen:SetInspecting: the crosshair gets no squid tilt
	meanwhile; (2026-10-29, old HUD cleanup stage 8b) the "Inspect [V]" key cap it also bumped went with the Controls
	column).
	(2026-10-11, user request: "a Lobby button right above Settings ... to teleport to the lobby") The Lobby key: L
	(keyboard, read from UserInputService like Tab) or a click on the HUD's Lobby hint while the round HUD shows (not
	under the open map) sends RequestLeaveMatch at once (QUIT MATCH; (2026-10-11, user request: "should be instant once
	u pressed ... not to double click it") one press, no "Leave?" confirm; MatchService refuses it "InCombat" right after
	a hit, the rotation policy's QuitCombatLock); the Notify LeftMatch answer goes to the row's model (Models/LobbyLeave),
	which the Final HUD's L hint shows (GameplayHUDNew's LobbyText / LobbyTone). (2026-10-29, old HUD cleanup stage 8b)
	GameplayScreen's own "Lobby [L]" row went with the Controls column, and with it gameplay:SetLobby and options.Lobby.
	Ok: the rotation takes the player to the lobby (Deployed = false), where SPAWN deploys them again.
	(2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §2) Only while the bound GameplayHUDScreen has the attribute
	Redesign = true (without it the HUD is exactly as before):
	  * one HudMotion (MatchHud.HudMotion: the parts' presence timeline) goes to GameplayScreen.new as options.Motion (nil
	    without Redesign) (2026-10-28, old HUD cleanup: the V1 AbilityBar that also took it is gone)
	  * the cues (MatchHud.motionCue): the gameplay HUD appearing plays HudMotion's Intro (the 2 s match-start assembly):
	    under a transition that still covers the screen (the lobby deploy's SplatWipe / ink splatter) it waits until the
	    cover opens (SplatWipe's hole shows) or ends (at most REDESIGN.CoverWait), otherwise it starts REDESIGN.ShowDelay
	    after the show (UiScreens' fade is over). Right after the respawn's swap it plays Reland instead, from the moment
	    the respawn wipe's reveal starts (its Release waits until it has been covered for Hold: MatchHud.revealDelay).
	    The stage map and the Tab leaderboard never hide the gameplay HUD (MatchHud.wanted), so they cue nothing. A new
	    match (with the HUD hidden) or a new source clears the cue
	  * full-speed feedback to GameplayScreen (when it has the methods): OnShot per WeaponController.LocalShot, OnHit per
	    CombatFeedback on someone else (heavy: a head hit or REDESIGN.HeavyHit damage), OnSplat when the viewer splats someone
	    (CombatantEliminated); (2026-10-29, old HUD cleanup) OnGrenade (stage 8a) and its BombEvent hook (8b) went
	  * MatchHud.HudKeycaps: the key caps sink into their shadows while their keys are held
	:Inspect().Motion has the cue, the HudMotion timeline and the key caps.
	(2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md) GameplayScreen's options.Move (MatchHud.moveOption,
	live sources only): options.Movement's predicted form (squid, not admin flying) and swim speed, options.Input's sideways
	move (right +) and options.Camera's turn rate (deg/s, right +), for the crosshair rig's squid tilt.
	(2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/build/feed/CHANGES.md) Hooks the new parts
	need; each does nothing on today's template:
	  * event rows (PLAN.md D15): a teammate's SpecialReady false -> true edge (MatchHud.specialEdges, scanned when the
	    store changes) and a CTF flag banner (Notify "Banner", Data.Id Flag*) go to GameplayScreen:OnFeedEvent, which adds a
	    row on the strip feed (every KillFeed since 2026-10-29); the flag call-out stays as it is ((2026-10-28, old
	    HUD cleanup stage 4) the HUDNew / Trythis call-out went with GameplayHUDNew.flagLine: the Final HUD's announcement
	    plate shows the flags, any other template the banner's toast)
	  * the ink arc's shake (I5): a reload / trigger refused for ink (_noteRefused) and NO INK / RELOAD being raised call
	    GameplayScreen:OnRefused(now) (the crosshair rig's Refused, when it has one)
	  * the key hints' clicks: hudNewActions also gives Lobby (= L: :PressLobby) and SubWeapon (= G: the quick grenade)
	  * GameplayHUDNew:Step's info also carries LobbyText / LobbyTone (LobbyLeave.label: the L hint's state; (2026-10-29,
	    old HUD cleanup stage 8b) GameplayScreen:SetLobby, which got the same pair for its own row, went)
	(2026-10-21, DeathScreenFinal; reference/deathscreen_final/build/hud/CHANGES.md) The death screen's LOBBY
	(SplattedScreenV2's Final card; every hook does nothing on a card without one): host.RequestLeave = :RequestLeave (the
	Lobby row's request, allowed while the death screen shows; on a lobby server the respawn's splat wipe covers the way
	out, RespawnFlow "Leave", and LobbyController keeps the round on screen until it has covered: the LocalPlayer
	attribute LeaveCover); L and pad Y / TRIANGLE press it (:PressDeathLobby; Y through its own ContextActionService
	binding, passed on to the Special whenever no LOBBY is up); Step writes the row's label on the card (SetLeave) and
	LOBBY's key line (SetLobbyKey, KeyHints "DeathLobby"); DeathInfo carries LobbyLockUntil / LobbyAllowed.
	(2026-10-22, map voting; reference/map_voting/build/CONTRACT.md "Client flow", PLAN.md §16) The new vote:
	  * D1: a match server keeps its own vote (RotationStateChanged with Source "Match", from MatchVote) while it is the
	    Voting / Loading of a vote and no match phase is live (MatchHud.keepsRotation); any other rotation state is still
	    dropped there, and such a state never writes Deployed (Store)
	  * a press sends RequestMapVote { OptionId } from the new screen (its Inspect().Design "V2"), { MapId } from today's
	    (V1, the rollback) (MatchHud.votePayload); the server's answer (Notify MapVote) goes to the screen's OnVoteAnswer
	    when it has one (B11 / D19: a refused splat flies back); :ClickVote takes an option id (a MapId picks that map's
	    first option)
	  * D6: the vote over the show's last shot keeps the Top 3 stage (RoundEnd input Hold, switch RoundEnd.HoldUnderVote)
	    until the vote leaves (the next round's Intro, the vote cleared, the panel closed) or, on a lobby server, the lock
	    takes the viewer out of the round (Deployed false: the lobby view takes the camera): then the show ends as before
	  * D4: a lobby viewer (on a lobby server, a player out of the round: Deployed false) is not pulled into the round end:
	    no end callout, no results show (dismissed for them, as LOBBY does), and the vote starts closed (the lobby's Vote
	    button reopens it, :ReopenVote). One switch with the lobby's menus: LobbyController.LobbyFlow.PullLobbyIntoRoundEnd
	    (MatchHud.lobbyViewer)
	(2026-11-10, weapon inspect: the key row's Inspect pill; plan reference/weapon_inspect/PLAN.md D2 / D15 / D16, record
	reference/weapon_inspect/build/hud/CHANGES.md) The HUD's fourth key pill is `V Inspect` when the bound
	GameplayHUDScreen's KeyBar has the pill and its LastPill switch does not say "Lobby" (:LastPill, from
	GameplayHUDNew:LastPill; "Lobby" = the rollback: the row and the key exactly as before):
	  * :_hookInspect also stamps the local inspect for the pill (_inspectPill, the frame clock): every start (the pill's
	    press), whether one plays (lit), a refused press (WeaponController.InspectRefused, when the controller has it: a
	    shake with no sound). GameplayHUDNew:Step's info carries them as InspectActive / InspectStartedAt /
	    InspectRefusedAt beside LobbyText / LobbyTone; :Inspect().InspectPill shows them
	  * the Lobby key (:PressLobbyKey, what L does): beside the Inspect pill L no longer leaves a running match (the way
	    out is the Settings screen's LOBBY button): only the death screen's LOBBY and the leave after the match
	    (MatchHud.leaveAfterMatch) stay. Beside the Lobby pill, on a template without the Inspect pill and while no HUD
	    is bound yet: exactly as before (the death screen's LOBBY, else :PressLobby). The pad's Y binding for the death
	    screen is unchanged

	API (UIController uses it):
	  MatchHud.new(options) -> MatchHud
	  :SetVisible(visible)  :ShowCallout(kind, data?)  :TryRespawnNow() -> boolean
	  :IsResultsShowing() -> boolean  :GetResultsButtons() -> { GuiButton }  :Inspect() -> table
	  :SetSource(source?) (preview data; nil = live)  :Destroy()
	  (Chat 43) :ReopenVote() -> boolean   :IsVoteClosed() -> boolean
	  (2026-10-06) :MountMinimap(content?)   :GetMinimapFrame() -> GuiObject?   :PreviewPolish(args) (DevBridge)
	  (2026-10-10) :SetPreviewBoard(open) (previews: hold the leaderboard open)
	  (2026-10-11) :PressLobby() -> boolean (L / the Lobby hint's click; DevBridge)
	  (2026-11-06, live audit #2 round 2) after the match on a match server :PressLobby leaves like the show's LOBBY
	  (MatchHud.leaveAfterMatch -> MatchTripController:LeaveAfterMatch); a live match keeps RequestLeaveMatch
	  (2026-10-21) :RequestLeave() -> boolean (the death screen's host.RequestLeave)   :PressDeathLobby() -> boolean (L / Y)
	  (2026-11-10, weapon inspect) :LastPill() -> "Inspect" | "Lobby" | nil   :PressLobbyKey() -> boolean (what L does)
	Studio: the DevBridge (Preview.luau) drives it with fake data for smoke checks and screenshots.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)

local AmmoModel = require(script.Models.AmmoModel)
local Bindings = require(script.Bindings)
local CombatTextScreen = require(script.Screens.CombatTextScreen)
local DamageArcs = require(script.Screens.DamageArcs)
local DeathCam = require(script.DeathCam)
local EnemyBars = require(script.Screens.EnemyBars)
local GameplayScreen = require(script.Screens.GameplayScreen)
local GameplayHUDNew = require(script.Screens.GameplayHUDNew) -- (2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/lead/CHANGES.md)
local HudCallouts = require(script.Screens.HudCallouts)
local HudKeycaps = require(script.HudKeycaps) -- (2026-10-11, HUD redesign)
local HudMotion = require(script.HudMotion) -- (2026-10-11, HUD redesign)
local InkWarning = require(script.Screens.InkWarning)
local InkWarningModel = require(script.Models.InkWarningModel)
local JudgeScreen = require(script.Parent.Widgets.JudgeScreen)
local KeyHints = require(script.KeyHints)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding: Tab / L are rebindable)
local KillFeats = require(script.Models.KillFeats)
local LobbyLeave = require(script.Models.LobbyLeave) -- (2026-10-11)
local MapVotingScreen = require(script.Screens.MapVotingScreen)
local QuitModel = require(script.Parent.Menus.Model.QuitModel) -- (2026-10-11) the Lobby row's request / answer
local RespawnFlow = require(script.RespawnFlow)
local ResultsScreen = require(script.Screens.ResultsScreen)
local RoundEnd = require(script.RoundEnd)
local SplattedScreen = require(script.Screens.SplattedScreen)
local StageMapScreen = require(script.Screens.StageMapScreen)
local Store = require(script.Store)
local Ui = require(script.Ui)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)
local GooWipe = require(script.Parent.Parent.Parent.UI.GooWipe)
local InkSplatter = require(script.Parent.Parent.Parent.UI.InkSplatter) -- (2026-10-11, HUD redesign) is a splatter up?
local SplatWipe = require(script.Parent.Parent.Parent.UI.SplatWipe)

-- (match end build, 2026-10-09) the show's modules load guarded: a missing or broken one skips its part (the
-- round end falls back to the judge + board); it never breaks the HUD
local function optionalModule(parent: Instance, path: { string }): any
	local node: Instance? = parent
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, node :: ModuleScript)
	if not ok then
		warn("[MatchHud] " .. table.concat(path, ".") .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end
local MatchEndShow: any = optionalModule(script, { "MatchEndShow" })
local MvpWinnerScreen: any = optionalModule(script, { "Screens", "MvpWinnerScreen" })
local JudgingMeterScreen: any = optionalModule(script, { "Screens", "JudgingMeterScreen" })
local Top5PlayersScreen: any = optionalModule(script, { "Screens", "Top5PlayersScreen" })
-- (2026-10-10, user request) the Tab leaderboard, guarded the same way (a broken module: no board, the HUD runs)
local LeaderboardScreen: any = optionalModule(script, { "Screens", "LeaderboardScreen" })
-- (2026-10-22, map voting D4) LobbyController's pure LobbyFlow, read for its PullLobbyIntoRoundEnd switch (one switch for
-- the lobby's menus and this HUD; missing = D4 on)
local LobbyFlowSwitch: any = optionalModule((script.Parent :: Instance).Parent :: Instance, { "LobbyController", "LobbyFlow" })

type Store = Store.Store
type Device = KeyHints.Device
-- (2026-10-08) a screen whose wait ran out before UiScreens bound it (MatchHud._bindLate binds it later)
type LateScreen = { Name: string, Bind: (gui: ScreenGui) -> () }

local SCREENS = Keys.UiScreens
local LIVE_PHASES: { [string]: boolean } = { Intro = true, Playing = true, FinalPhase = true, Ended = true }
-- (Chat 43) the end callout waits at most this long for the results (a Results phase without rotation
-- results: spec matches with the rotation paused)
local ENDING_MAX = 6
-- (Chat 43) the round-end screens show with no UiScreens transition: RoundEnd animates every part itself
local ROUND_END_SCREENS: { [string]: boolean } = { [SCREENS.JudgingScreen] = true, [SCREENS.ResultsScreen] = true }
-- (match end build) the show's screens too: RoundEnd and their binders draw every part
local SHOW_SCREENS: { string } = {}
for _, key in { "MVPWinnerScreen", "JudgingMeterScreen", "Top5PlayersScreen" } do
	local name = (SCREENS :: any)[key]
	if type(name) == "string" then
		ROUND_END_SCREENS[name] = true
		table.insert(SHOW_SCREENS, name)
	end
end
-- (2026-10-10) the leaderboard's screen (nil while Keys has none)
local BOARD_SCREEN: string? = (SCREENS :: any).LeaderboardQuestsScreen
-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, readers = pcall(require, module)
	return if ok then readers else nil
end)()
local HISTORY_SIZE = 80
local DEATH_EVENT_WINDOW = 3 -- seconds an elimination of the viewer stays the cause of the next death
local TOAST_HOLD = 2.6
local REFUSED_SOUND_GAP = 0.8 -- (Chat 38) seconds between two "no ink" error cues
local ARC_COLOR = Color3.fromRGB(238, 42, 70) -- (Chat 38) a hit without a known attacker
-- (2026-10-11, HUD redesign; reference/hud_redesign/PLAN.md §2 "Sequences") the redesigned HUD's cues, in one table
local REDESIGN = table.freeze({
	Attribute = "Redesign", -- the GameplayHUDScreen attribute that turns all of it on
	ShowDelay = 0.35, -- s after a show with nothing over the screen: UiScreens' fade (0.18 s) is over
	CoverWait = 3, -- s an intro waits at most for a transition over the screen to open (the deploy: <= ~2 s)
	SwapWindow = 1, -- s after the respawn's swap a show is still its re-land
	HeavyHit = 60, -- damage from which a body hit is heavy too (GameplayScreen:OnHit(now, true); head hits always are)
})

export type Options = {
	UiScreens: any, -- the UiScreens controller (Chat 30)
	Net: any?, -- Net.Client: On / Fire
	Input: any?, -- InputController: GetDevice, IsDown, SetVirtualAction (+ ReloadPressed: Chat 38)
	Weapon: any?, -- WeaponController: GetReticleState, GetPredictedInk (+ SwitchSlot from Chat 32; Chat 38:
	-- GetAmmo, GetReserve, IsReloading, EmptyClicked; (2026-10-10, gun inspect) InspectChanged)
	-- (Chat 38) world positions for the damage arcs: a combatant's puppet, the local character
	Locate: ((combatantId: number) -> Vector3?)?,
	LocalPosition: (() -> Vector3?)?,
	-- (2026-10-06) a puppet's named attachment (CharacterVisualController:GetAttachment): the enemies' health bars
	Attachment: ((combatantId: number, name: string) -> Attachment?)?,
	OnRespawnNow: (() -> ())?,
	OnLobby: (() -> ())?,
	-- (2026-11-06, live audit #2 round 2) specs: stands in for MatchTripController:LeaveAfterMatch (true = taken)
	LeaveAfterMatch: (() -> boolean)?,
	-- (Chat 40) the death cam: CameraController (GetMode, SetMode(mode, instant?), SetSpectateTarget)
	Camera: any?,
	Source: Bindings.Source?, -- (Chat 40) the first source (specs: a preview folder); default the live game
	AutoStep: boolean?, -- default true (RenderStepped)
	-- (Chat 43) the round end's cues (AudioController:Play / :StopCue), played from the sequence's frames
	PlayCue: ((cue: string) -> boolean?)?,
	StopCue: ((cue: string, fade: number?) -> ())?,
	-- (Chat 43) the vote panel was closed with X: the lobby comes back (UIController.MainMenuRequested)
	OnVoteClosed: (() -> ())?,
	-- (match end build, 2026-10-09) CharacterVisualController: the show's display puppets and SetLiveHidden
	Visuals: any?,
	-- (2026-10-12, crosshair redesign) MovementController: GetForm, IsFlying, GetVelocity (the crosshair's squid tilt)
	Movement: any?,
}

type Screens = {
	Gameplay: GameplayScreen.GameplayScreen?,
	CombatText: CombatTextScreen.CombatTextScreen?,
	Splatted: SplattedScreen.DeathScreen?,
	StageMap: StageMapScreen.StageMapScreen?,
	Results: ResultsScreen.ResultsScreen?,
	Judge: JudgeScreen.JudgeScreen?, -- (Chat 43) the JudgingScreen clone
	Voting: MapVotingScreen.MapVotingScreen?,
	Arcs: DamageArcs.Overlay?, -- (Chat 38)
	InkWarning: InkWarning.Warning?, -- (Chat 38)
	Callouts: HudCallouts.HudCallouts?, -- (2026-10-06) kill banner, countdown, time call-outs, notification pill
	EnemyBars: EnemyBars.EnemyBars?, -- (2026-10-06)
	-- (match end build, 2026-10-09) the show's screens (CONTRACT.md §7)
	Mvp: any?,
	Meter: any?,
	Top5: any?,
	Leaderboard: any?, -- (2026-10-10) Screens/LeaderboardScreen: the Tab leaderboard
	GameplayNew: any?, -- (2026-10-16) the GameplayHUDNew binder (Screens/GameplayHUDNew), in the slot the 10-14 GameplayNew
	-- binder had (Inspect().GameplayNew reads it); (2026-10-28) that binder is gone
}

-- (2026-10-11, HUD redesign) the redesigned HUD's state (one field: the top level is large)
type Redesign = {
	Gui: ScreenGui?, -- the bound GameplayHUDScreen: its Redesign attribute gates everything
	Keycaps: HudKeycaps.HudKeycaps?, -- the key caps that sink while held
	Wipe: { Kind: string, StartedAt: number, Hold: number? }?, -- the respawn wipe RespawnFlow plays (os.clock)
	SwapAt: number?, -- MatchHud clock of the respawn's swap (the next show is its re-land)
	RevealDelay: number, -- s from the swap until that wipe's reveal starts
	IntroWait: number?, -- an intro waiting for the cover to open, at the latest until then (MatchHud clock)
	Cue: string?, -- the last cue and when it plays (Inspect)
	CueAt: number?,
	Hooks: { any }, -- the LocalShot connection ((2026-10-29, old HUD cleanup stage 8b) the BombEvent one went)
}

type Fields = {
	_options: Options,
	_store: Store,
	_binding: Bindings.Binding?,
	_sourceKind: string,
	_screens: Screens,
	_ready: boolean,
	_visible: boolean,
	_wanted: { [string]: boolean },
	_now: number,
	_device: Device,
	_deviceOverride: Device?,
	_localAlive: boolean?,
	_localId: number?,
	_lastDeath: { Event: CombatTypes.EliminationEvent, At: number }?,
	_dismissedResults: string?,
	_closedVote: boolean?, -- (Chat 43) the viewer closed the current vote's panel (X); a new vote clears it
	_inVote: boolean, -- (Chat 43) a vote runs (RotationState Voting / Loading with a Vote): a new one resets the screen
	_matchId: string?,
	_roundEnd: RoundEnd.RoundEnd, -- (Chat 43)
	_endingMatch: string?, -- (Chat 43) the match whose end callout began, and when (os.clock)
	_endingAt: number?,
	_roundEndWants: RoundEnd.Wants?,
	_show: any?, -- (match end build) MatchEndShow: the show's 3D stage
	_history: { string },
	_errors: { [string]: number },
	_connections: { RBXScriptConnection },
	_toast: { Text: string, Until: number }?,
	_previewMap: boolean,
	_previewBoard: boolean, -- (2026-10-10) preview only: hold the leaderboard open (no Tab there)
	_keysDevice: Device?, -- the device the splatted screen's key caps were written for
	_deathRespawnAt: number?,
	_inkModel: InkWarningModel.Model, -- (Chat 38)
	_refusedSoundAt: number,
	_deathCam: DeathCam.DeathCam, -- (Chat 40)
	_respawn: RespawnFlow.RespawnFlow, -- (Chat 40)
	_hudAllowed: boolean, -- (Chat 40) the round HUD may show (menus closed, in a running round, no results / vote)
	_instant: { [string]: boolean }, -- (Chat 40) screens the next applyScreens shows without a transition
	_deadRoot: BasePart?, -- (Chat 40) the local character's root when splatted (the respawn brings a new one)
	_frozen: boolean, -- (Chat 40, Studio DevBridge "Freeze") the HUD holds its frame for screenshots
	_feats: KillFeats.Feats, -- (2026-10-06) the viewer's splat feats for the kill banner
	_minimap: GuiObject?, -- (2026-10-06) MapController's corner minimap (UIController:MountMinimap)
	_splatWanted: boolean, -- (2026-10-07) the death screen asked to show (its SetShown)
	_splatMapOpen: boolean, -- the stage map was open at the last Step
	_splatMapHidden: boolean, -- the death screen is hidden because the stage map is open
	_deathEvent: CombatTypes.EliminationEvent?, -- (2026-10-08) the elimination of the current death (late binding)
	_lateScreens: { LateScreen }, -- (2026-10-08) screens not bound yet (a slow boot): bound when UiScreens has them
	_lateConnections: { any }, -- UiScreens.Bound / Ready while screens are late
	_lobbyLeave: LobbyLeave.Model, -- (2026-10-11) the Lobby key (L / the HUD's L hint): the request, the server's answer
	-- (2026-11-10, weapon inspect) the local gun inspect for the key row's Inspect pill, on the frame clock (_now): whether
	-- one plays, when the last one started, when a press was last refused (and why), and how many of each (Inspect)
	_inspectPill: { Active: boolean, StartedAt: number, RefusedAt: number, Starts: number, Refusals: number, Reason: string? },
	_motion: HudMotion.HudMotion, -- (2026-10-11, HUD redesign) the parts' presence timeline (GameplayScreen)
	_redesign: Redesign, -- (2026-10-11, HUD redesign) cues, key caps, feedback hooks
	-- (2026-10-19, Trythis D15) each combatant's SpecialReady as last seen (event rows on its edges), at which store Version
	_feedEvents: { Seen: { [number]: boolean }, Version: number },
	_destroyed: boolean,
	_bindThread: thread?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the screens' bind pass (Destroy cancels it)
}

local MatchHud = {}
MatchHud.__index = MatchHud

export type MatchHud = typeof(setmetatable({} :: Fields, MatchHud))

local function remember(self: MatchHud, entry: string)
	local history = self._history
	table.insert(history, entry)
	if #history > HISTORY_SIZE then
		table.remove(history, 1)
	end
end

-- (2026-11-13, audit client_ui_hud#13) On a live HUD the coins of a splat and the killer's "First Splat" / streak banner
-- come from the server's SplatPayout (sent to each earner right after the elimination; nothing for a splat that pays
-- nothing), not from the client's estimate (KillRewards with the client's own streak, KillFeats' first splat seen).
-- Previews (no server) keep the estimate; false = the estimate everywhere (rollback).
MatchHud.ServerPayout = true
-- s the killer's First Splat / streak lines wait for their SplatPayout; with none by then (a splat the server does not
-- pay) the client's lines show, as before
MatchHud.PayoutGrace = 0.5

local function serverPays(self: MatchHud): boolean
	return MatchHud.ServerPayout == true and self._sourceKind == "Live"
end

-- A SplatPayout's lines in the KillRewards shapes the feeds take: Splat / Headshot / Dominating = their lines' coins,
-- Assist = an assister's total, Lines as sent (the splat line first).
function MatchHud.payoutReward(payout: any): any
	local lines = if type(payout) == "table" and type(payout.Lines) == "table" then payout.Lines else {}
	local byKind: { [string]: number } = {}
	local sum = 0
	for _, line in lines do
		local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
		local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else ""
		byKind[kind] = (byKind[kind] or 0) + amount
		sum += amount
	end
	local total = if type(payout) == "table" and type(payout.Total) == "number" then payout.Total else sum
	return {
		Splat = byKind.Splat or 0,
		Headshot = byKind.Headshot or 0,
		Dominating = byKind.Dominating or 0,
		Assist = if type(payout) == "table" and payout.Role == "Assist" then total else 0,
		Total = total,
		Lines = lines,
	}
end

-- a feat line on the kill banner (no "Splat Streak xN" on the Final HUD: its announcement plate shows the streak)
local function featBanner(self: MatchHud, text: string, kind: string, now: number)
	local callouts = self._screens.Callouts
	local gui = self._redesign.Gui
	local finalHud = gui ~= nil and (gui :: Instance):GetAttribute("Design") == "Final"
	if callouts ~= nil and not (finalHud and kind == "Streak") then
		callouts:Banner(text, kind, now)
	end
	remember(self, "feat:" .. text)
end

-- One splat's two halves meet here in either order (SplatPayout reaches the client BEFORE CombatantEliminated: the
-- server sends it inside DamageService's Eliminated signal): key = VictimId @ ServerTime (the elimination's own).
local function splatKey(victimId: any, serverTime: any): string
	return tostring(victimId) .. "@" .. tostring(serverTime)
end

-- the killer's banners in the client's usual order (streak, then first): the server's KillerStreak / FirstSplat decide;
-- a field it leaves out (or no payout at all) keeps the client's own line (`held`)
local function splatBanners(self: MatchHud, payout: any?, held: { any }, now: number)
	local streak = if payout ~= nil then payout.KillerStreak else nil
	if type(streak) == "number" then
		if streak > 0 and streak % KillFeats.StreakStep == 0 then
			featBanner(self, "Splat Streak x" .. streak, "Streak", now)
		end
	else
		for _, line in held do
			if line.Kind == "Streak" then
				featBanner(self, line.Text, line.Kind, now)
			end
		end
	end
	local first = if payout ~= nil then payout.FirstSplat else nil
	if type(first) == "boolean" then
		if first then
			featBanner(self, "First Splat", "First", now)
		end
	else
		for _, line in held do
			if line.Kind == "First" then
				featBanner(self, line.Text, line.Kind, now)
			end
		end
	end
end

-- one half of the viewer's splat arrived: `payout` (SplatPayout) or `held` (the elimination's client First / streak
-- lines); the second half shows the banners
local function meetSplat(self: MatchHud, key: string, payout: any?, held: { any }?, now: number)
	local fields = self :: any
	local splats = fields._splats
	if splats == nil then
		splats = {}
		fields._splats = splats
	end
	local entry = splats[key]
	if entry == nil then
		splats[key] = { At = now, Payout = payout, Held = held }
		return
	end
	splats[key] = nil
	splatBanners(self, payout or entry.Payout, held or entry.Held or {}, now)
end

-- a half whose other half did not come within PayoutGrace: the payout's banners, or (no payout: a splat the server does
-- not pay) the client's own lines, as before
local function flushSplats(self: MatchHud, now: number)
	local splats = (self :: any)._splats
	if splats == nil or next(splats) == nil then
		return
	end
	for key, entry in splats do
		if now - entry.At >= MatchHud.PayoutGrace then
			splats[key] = nil
			splatBanners(self, entry.Payout, entry.Held or {}, now)
		end
	end
end

-- (2026-10-07) The InkSplatterScreen clone when it carries the respawn's goo wipe (Screen.GooWipe), else nil.
-- (2026-10-09) And which wipe: "Splat" (Screen.SplatWipe, preferred) or "Goo".
local function respawnWipeScreen(ui: any): (ScreenGui?, string?)
	if ui == nil or type(ui.Get) ~= "function" then
		return nil, nil
	end
	local ok, gui = pcall(function(): any
		return ui:Get(SCREENS.InkSplatterScreen)
	end)
	if ok and typeof(gui) == "Instance" and gui:IsA("ScreenGui") then
		if SplatWipe.Supports(gui) then
			return gui, "Splat"
		elseif GooWipe.Supports(gui) then
			return gui, "Goo"
		end
	end
	return nil, nil
end

-- (2026-10-11, HUD redesign) The bound GameplayHUDScreen has Redesign (read live: false turns it all off again).
local function redesignOn(self: MatchHud): boolean
	local gui = self._redesign.Gui
	return gui ~= nil and gui:GetAttribute(REDESIGN.Attribute) == true
end

-- (2026-10-11, HUD redesign) No cue any more: every part at rest, nothing waiting.
local function clearMotion(self: MatchHud)
	local state = self._redesign
	self._motion:Clear()
	state.IntroWait = nil
	state.SwapAt = nil
	state.Cue = nil
	state.CueAt = nil
end

--[[
	(2026-10-11, HUD redesign) Full-speed feedback on the redesigned gameplay screen: GameplayScreen[method](screen, ...)
	when the bound screen has Redesign and its GameplayScreen has the method (OnShot / OnHit / OnSplat; (2026-10-29, old
	HUD cleanup) OnGrenade and its BombEvent hook went). Errors are counted like a screen's (5, then that hook stops).
]]
local function hudFeedback(self: MatchHud, method: string, ...: any)
	local gameplay = self._screens.Gameplay
	if gameplay == nil or not redesignOn(self) then
		return
	end
	local hook = (gameplay :: any)[method]
	if type(hook) ~= "function" then
		return
	end
	local key = "Feedback." .. method
	local errors = self._errors[key] or 0
	if errors >= 5 then
		return
	end
	local ok, err = pcall(hook, gameplay, ...)
	if not ok then
		self._errors[key] = errors + 1
		warn(string.format("[MatchHud] GameplayScreen:%s error: %s", method, tostring(err)))
	end
end

function MatchHud.new(options: Options): MatchHud
	local fields: Fields = {
		_options = options,
		_store = Store.new(),
		_binding = nil,
		_sourceKind = "Live",
		_screens = {},
		_ready = false,
		_visible = true,
		_wanted = {},
		_now = 0,
		_device = "KeyboardMouse",
		_deviceOverride = nil,
		_localAlive = nil,
		_localId = nil,
		_lastDeath = nil,
		_dismissedResults = nil,
		_closedVote = nil,
		_inVote = false,
		_matchId = nil,
		_roundEnd = nil :: any, -- built below (it reads the screens through the object)
		_endingMatch = nil,
		_endingAt = nil,
		_roundEndWants = nil,
		_show = nil,
		_history = {},
		_errors = {},
		_connections = {},
		_toast = nil,
		_previewMap = false,
		_previewBoard = false,
		_keysDevice = nil,
		_deathRespawnAt = nil,
		_inkModel = InkWarningModel.new(),
		_refusedSoundAt = -math.huge,
		_deathCam = DeathCam.new({ Camera = options.Camera }),
		_respawn = nil :: any, -- built below (its callbacks need the object)
		_hudAllowed = false,
		_instant = {},
		_deadRoot = nil,
		_frozen = false,
		_feats = KillFeats.new(),
		_minimap = nil,
		_splatWanted = false,
		_splatMapOpen = false,
		_splatMapHidden = false,
		_deathEvent = nil,
		_lateScreens = {},
		_lateConnections = {},
		_lobbyLeave = LobbyLeave.new(),
		_inspectPill = { Active = false, StartedAt = -math.huge, RefusedAt = -math.huge, Starts = 0, Refusals = 0, Reason = nil },
		_motion = HudMotion.new(), -- (2026-10-11, HUD redesign)
		_redesign = {
			Gui = nil,
			Keycaps = nil,
			Wipe = nil,
			SwapAt = nil,
			RevealDelay = 0,
			IntroWait = nil,
			Cue = nil,
			CueAt = nil,
			Hooks = {},
		},
		_feedEvents = { Seen = {}, Version = -1 }, -- (2026-10-19, Trythis D15)
		_destroyed = false,
		_bindThread = nil,
	}
	local self = setmetatable(fields, MatchHud)
	self._respawn = RespawnFlow.new({
		Play = function(playOptions: { [string]: any }): RespawnFlow.Splatter?
			local ui = options.UiScreens
			-- (2026-10-11, HUD redesign) which wipe plays, and since when: its reveal times the HUD's re-land
			local redesign = self._redesign
			redesign.Wipe = nil
			if self._sourceKind ~= "Live" or ui == nil or type(ui.PlaySplatter) ~= "function" then
				return nil -- previews and specs: no transition
			end
			local hold: number? = if type(playOptions.Hold) == "number" then playOptions.Hold else nil
			-- (2026-10-07) the goo wipe of the user's reference video (the splatter on a screen without one)
			-- (2026-10-09) the splat wipe when the screen has one
			local wipeScreen, kind = respawnWipeScreen(ui)
			if wipeScreen ~= nil and kind == "Splat" then
				redesign.Wipe = { Kind = "Splat", StartedAt = os.clock(), Hold = hold }
				return SplatWipe.Play({ Color = playOptions.Color, Hold = playOptions.Hold, Screen = wipeScreen }) :: any
			elseif wipeScreen ~= nil then
				redesign.Wipe = { Kind = "Goo", StartedAt = os.clock(), Hold = hold }
				return GooWipe.Play({ Color = playOptions.Color, Hold = playOptions.Hold, Screen = wipeScreen }) :: any
			end
			redesign.Wipe = { Kind = "Splatter", StartedAt = os.clock(), Hold = hold }
			return ui:PlaySplatter(playOptions)
		end,
		CoverLead = function(): number
			local _, kind = respawnWipeScreen(options.UiScreens)
			return if kind == "Splat" then SplatWipe.CoverLead elseif kind == "Goo" then GooWipe.CoverLead else RespawnFlow.CoverLead
		end,
		Color = function(): Color3
			local entry = self._store:Local()
			return self._store:InkColor(if entry ~= nil then entry.Id else nil)
		end,
		OnSwap = function()
			self:_swapToRound()
		end,
		-- (2026-10-21, DeathScreenFinal D10) the way out after LOBBY, under the leave's cover
		OnLeave = function()
			self:_swapToLobby()
		end,
	})
	self._roundEnd = RoundEnd.new({
		Store = self._store,
		Judge = function(): JudgeScreen.JudgeScreen?
			return self._screens.Judge
		end,
		Results = function(): ResultsScreen.ResultsScreen?
			return self._screens.Results
		end,
		PlayCue = function(cue: string): boolean?
			local play = options.PlayCue
			if play == nil then
				return false
			end
			return play(cue)
		end,
		StopCue = function(cue: string, fade: number?)
			local stop = options.StopCue
			if stop ~= nil then
				stop(cue, fade)
			end
		end,
		-- (match end build, 2026-10-09) the show (reference/match_end/CONTRACT.md §6)
		Mvp = function(): any
			return self._screens.Mvp
		end,
		Meter = function(): any
			return self._screens.Meter
		end,
		Top5 = function(): any
			return self._screens.Top5
		end,
		Show = function(): any
			return self._show
		end,
		WipeScreen = function(): ScreenGui?
			local gui = respawnWipeScreen(options.UiScreens)
			return gui
		end,
		InkColor = function(): Color3
			local entry = self._store:Local()
			return self._store:InkColor(if entry ~= nil then entry.Id else nil)
		end,
		Viewport = function(): Vector2?
			local camera = Workspace.CurrentCamera
			return if camera ~= nil then camera.ViewportSize else nil
		end,
		Sound = function(): boolean
			return self._sourceKind == "Live"
		end,
	})
	-- (match end build, 2026-10-09) the show's 3D stage: display puppets, the camera, depth of field (none on
	-- a low graphics quality)
	if MatchEndShow ~= nil and options.Visuals ~= nil and options.Camera ~= nil then
		local function lowQuality(): boolean
			local ok, level = pcall(function(): any
				return UserSettings():GetService("UserGameSettings").SavedQualityLevel
			end)
			return ok and level ~= Enum.SavedQualitySetting.Automatic and (level :: EnumItem).Value <= 3
		end
		local ok, show = pcall(MatchEndShow.new, { Visuals = options.Visuals, Camera = options.Camera, LowQuality = lowQuality })
		if ok then
			self._show = show
		else
			warn("[MatchHud] MatchEndShow.new failed: " .. tostring(show))
		end
	end
	self:SetSource(options.Source)
	self._bindThread = task.spawn(function()
		self:_bindScreens()
	end)
	self:_hookInkRefusals()
	self:_hookInspect() -- (2026-10-10, gun inspect)
	self:_hookLobbyKey() -- (2026-10-11)
	self:_hookFeedback() -- (2026-10-11, HUD redesign) shots and grenade throws for the redesigned HUD
	if options.AutoStep ~= false then
		table.insert(
			self._connections,
			RunService.RenderStepped:Connect(PerfProbe.Wrap("UIController.MatchHud", function(dt: number)
				self:Step(dt)
			end))
		)
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Sources and screens
------------------------------------------------------------------------------------------------

-- nil = the live game; a Bindings source = preview data (DevBridge).
function MatchHud.SetSource(self: MatchHud, source: Bindings.Source?)
	local binding = self._binding
	if binding ~= nil then
		binding:Destroy()
		self._binding = nil
	end
	self._store:Clear()
	self._feedEvents = { Seen = {}, Version = -1 } -- (2026-10-19, Trythis D15) the new source's specials: first seen, no row
	self._localAlive = nil
	self._lastDeath = nil
	self._deathEvent = nil
	self._dismissedResults = nil
	self._closedVote = nil
	self._inVote = false
	self._matchId = nil
	-- (Chat 43) a round end in flight belongs to the old source
	self._roundEnd:Reset()
	self._endingMatch = nil
	self._endingAt = nil
	clearMotion(self) -- (2026-10-11, HUD redesign) and so does a motion cue
	local screens = self._screens
	if screens.Gameplay ~= nil then
		screens.Gameplay:Reset()
	end
	if screens.GameplayNew ~= nil then
		screens.GameplayNew:Reset() -- (2026-10-14, GameplayNew)
	end
	if screens.CombatText ~= nil then
		screens.CombatText:Reset()
	end
	if screens.Leaderboard ~= nil then
		screens.Leaderboard:Reset() -- (2026-10-10) rebuilt from the new source's roster
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Hide()
	end
	-- (Chat 40) a death in progress ends with the source (no respawn will come from it)
	self._respawn:Abort()
	self._deathCam:Stop(false)
	local chosen = source or Bindings.live(self._options.Net)
	self._sourceKind = chosen.Kind
	self._binding = Bindings.bind(self._store, chosen, function(name: string, payload: any, extra: any)
		self:_onEvent(name, payload, extra)
	end)
	self._matchId = self._store.Match.MatchId -- the bound match is not a "new" one
	remember(self, "source:" .. chosen.Kind)
end

--[[
	(2026-10-14, GameplayNew: reference/gameplay_new_live/CHANGES.md) What a click / tap on the GameplayNew HUD's buttons
	does: the same thing as its key. Slots 1-3 switch (as the touch row does), 4 = the Special (InputController's
	SpecialPressed, as Q / 4 / pad Y), Inspect / Reload the same way; Slide fires the input session's signal when
	InputConfig has it (else the movement's TrySlide); Settings opens the menu; Score-Board (and the touch BOARD button,
	InputController.BoardToggled) toggles the leaderboard, Tab still holds it.
	(2026-10-28, old HUD cleanup stage 4) Emote and Melee went with the GameplayHUDNew key rows, their last buttons.
]]
function MatchHud.gameplayNewActions(self: MatchHud): { [string]: any }
	local function fire(name: string): boolean
		local input = self._options.Input
		local signal = if input ~= nil then (input :: any)[name] else nil
		if signal ~= nil and type(signal) == "table" and type(signal.Fire) == "function" then
			signal:Fire()
			return true
		end
		return false
	end
	local function controller(name: string): any
		local folder = script.Parent.Parent -- Client.Controllers
		local module = folder:FindFirstChild(name)
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local ok, value = pcall(require, module)
		return if ok then value else nil
	end
	return {
		Slot = function(slot: number)
			self:_switchSlot(slot)
		end,
		Special = function()
			fire("SpecialPressed")
		end,
		Inspect = function()
			fire("InspectPressed")
		end,
		Reload = function()
			fire("ReloadPressed")
		end,
		Slide = function()
			if not fire("SlidePressed") then
				local movement = self._options.Movement
				if movement ~= nil and type(movement.TrySlide) == "function" then
					movement:TrySlide()
				end
			end
		end,
		Settings = function()
			local ui = controller("UIController")
			if ui ~= nil and type(ui.OpenMenu) == "function" then
				ui:OpenMenu("Settings")
			end
		end,
		Board = function()
			(self :: any)._boardToggled = not (self :: any)._boardToggled
		end,
	}
end

--[[
	(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/lead/CHANGES.md) The new HUD's clicks: GameplayNew's set
	plus Grenade (a quick throw: G pressed, then released a frame later, as a tap of G). (2026-10-28, old HUD cleanup stage 4)
	its Emote (InputController:PressEmote) went with the GameplayHUDNew key rows.
	(2026-11-03, mobile gameplay; reference/mobile_gameplay/CHANGES.md) Grenade is InputController:TapAction("SubWeapon"):
	the action held 0.1 s through the input processor, as a tap of G. Firing SubWeaponPressed / Released around the
	processor never threw: SubSpecialController keeps its aim only while IsDown("SubWeapon"), so the next frame dropped it
	before the release (the Ink Grenade icon did nothing on any device, the only grenade tap on a phone besides BOMB).
	The old signal pair stays the fallback for an input without TapAction (specs' fakes).
]]
function MatchHud.hudNewActions(self: MatchHud): { [string]: any }
	local actions = MatchHud.gameplayNewActions(self)
	local input = self._options.Input :: any
	actions.Grenade = function()
		if input ~= nil and type(input.TapAction) == "function" then
			local ok, err = pcall(input.TapAction, input, "SubWeapon")
			if ok then
				return
			end
			warn("[MatchHud] grenade tap failed: " .. tostring(err))
		end
		local pressed = if input ~= nil then input.SubWeaponPressed else nil
		local released = if input ~= nil then input.SubWeaponReleased else nil
		if pressed ~= nil and type(pressed.Fire) == "function" then
			pressed:Fire()
			task.delay(0.05, function()
				if released ~= nil and type(released.Fire) == "function" then
					released:Fire()
				end
			end)
		end
	end
	-- (2026-10-19, Trythis key hints) the hints' clicks: Lobby = what L does (the lobby-leave request, :PressLobby: refused
	-- in combat, a preview only shows the states); SubWeapon = what G does (the quick grenade, as Grenade above)
	actions.Lobby = function()
		self:PressLobby()
	end
	actions.SubWeapon = actions.Grenade
	return actions
end

function MatchHud._bindScreens(self: MatchHud)
	local ui = self._options.UiScreens
	if ui == nil then
		return
	end
	local function wait(name: string): ScreenGui?
		local ok, gui = pcall(function(): any
			return ui:WaitFor(name, 40)
		end)
		return if ok and typeof(gui) == "Instance" and gui:IsA("ScreenGui") then gui else nil
	end
	local store = self._store
	local screens = self._screens
	local function bind(name: string, gui: ScreenGui, build: (gui: ScreenGui) -> ())
		local ok, err = pcall(function(): string?
			build(gui)
			return nil
		end)
		if ok then
			remember(self, "bind:" .. name)
		else
			warn(string.format("[MatchHud] binding %s failed: %s", name, tostring(err)))
		end
	end
	local function try(name: string, build: (gui: ScreenGui) -> ())
		local gui = wait(name)
		if self._destroyed then
			return
		end
		if gui == nil then
			-- (2026-10-08) not bound yet (UiScreens may still be binding: a slow boot): it binds when UiScreens has it
			-- (:_bindLate after this pass); the screens after it keep their order
			table.insert(self._lateScreens, {
				Name = name,
				Bind = function(late: ScreenGui)
					bind(name, late, build)
				end,
			})
			remember(self, "late:" .. name)
			return
		end
		bind(name, gui, build)
	end
	try(SCREENS.GameplayHUDScreen, function(gui: ScreenGui)
		local weapon = self._options.Weapon
		-- (2026-10-11, HUD redesign) a screen with Redesign gets the shared HudMotion; without it nil (today's HUD)
		local motion: HudMotion.HudMotion? = if gui:GetAttribute(REDESIGN.Attribute) == true then self._motion else nil
		local gameplayOptions: GameplayScreen.Options = {
			Gui = gui,
			Store = store,
			PredictedInk = if weapon ~= nil and type(weapon.GetPredictedInk) == "function"
				then function(): number?
					if self._sourceKind ~= "Live" then
						return nil
					end
					local ok, value = pcall(weapon.GetPredictedInk, weapon)
					return if ok and type(value) == "number" then value else nil
				end
				else nil,
			Reticle = if weapon ~= nil and type(weapon.GetReticleState) == "function"
				then function(): CombatTypes.ReticleState?
					if self._sourceKind ~= "Live" then
						return nil
					end
					local ok, state = pcall(weapon.GetReticleState, weapon)
					return if ok and type(state) == "table" then state else nil
				end
				else nil,
			-- (2026-10-12, crosshair redesign) the local player's move state for the crosshair's squid tilt (live only)
			Move = MatchHud.moveOption(self),
			-- (2026-10-29, old HUD cleanup stage 8b) SwitchSlot / Lobby went with GameplayScreen's loadout slots and
			-- "Lobby [L]" row (the Final HUD's gun cards and L hint click hudNewActions: Slot -> :_switchSlot, Lobby ->
			-- :PressLobby)
		};
		-- (2026-10-11, HUD redesign) options.Motion (typed loosely: today's GameplayScreen.Options has no Motion)
		(gameplayOptions :: any).Motion = motion
		screens.Gameplay = GameplayScreen.new(gameplayOptions)
		-- (2026-10-16, GameplayHUDNew) the user's Figma GameplayHUDNew on a Layout = "GameplayHUDNew" template, in the slot the
		-- 10-14 GameplayNew binder had (Step / Reset / Inspect / Destroy unchanged); GameplayScreen keeps the rest of the
		-- screen. (2026-10-28, old HUD cleanup) the GameplayNew binder and its Layout = "GameplayNew" template are gone.
		local layout = gui:GetAttribute("Layout")
		if layout == "GameplayHUDNew" then
			screens.GameplayNew = GameplayHUDNew.new({
				Gui = gui,
				Store = store,
				Motion = motion,
				Actions = MatchHud.hudNewActions(self),
				Input = self._options.Input,
				-- (2026-10-21, FinalGameplayHUD D11) everyone's streak for the Final announcements (the record's Streak first)
				Feats = self._feats,
			})
			-- (D12) the HUD's coin feed shows the coins: the old "+5p" side feed stands down on this layout
			local combatText = screens.CombatText :: any
			if combatText ~= nil and type(combatText.SetPointsFeedEnabled) == "function" then
				combatText:SetPointsFeedEnabled(false)
			end
		end
		if layout == "GameplayHUDNew" then
			local input = self._options.Input
			local boardSignal = if input ~= nil then (input :: any).BoardToggled else nil
			if boardSignal ~= nil and type(boardSignal) == "table" and (self :: any)._boardHook == nil then
				local hook = boardSignal:Connect(function()
					(self :: any)._boardToggled = not (self :: any)._boardToggled
				end);
				(self :: any)._boardHook = hook
				table.insert(self._connections, hook)
			end
		end
		-- (Chat 38) the overlays drawn on the same screen; (2026-10-06) the arcs are the designer's arrow
		local root = gui:FindFirstChild("Screen") or gui
		screens.Arcs = DamageArcs.new(root, { Indicator = Ui.image(root, "IncomingShot.Indicator") })
		screens.InkWarning = InkWarning.new(root)
		-- (2026-10-06, Gameplay Polishing) the kill banner, countdown, call-outs and notification pill; the
		-- enemies' health bars (BillboardGuis next to the screen, in PlayerGui); the corner minimap on the card
		screens.Callouts = HudCallouts.new(root)
		-- (2026-10-11, HUD redesign) the key caps that sink while their keys are held, stamped on this HUD's clock
		local redesign = self._redesign
		if motion ~= nil and redesign.Keycaps == nil then
			redesign.Keycaps = HudKeycaps.new(root, {
				Clock = function(): number
					return self._now
				end,
			})
		end
		redesign.Gui = gui
		local template = Ui.gui(root, "EnemyHealthbar")
		if template ~= nil then
			screens.EnemyBars = EnemyBars.new({
				Store = store,
				Template = template,
				Parent = gui.Parent,
				Attachment = self._options.Attachment,
			})
		end
		if self._minimap ~= nil then
			(screens.Gameplay :: GameplayScreen.GameplayScreen):MountMinimap(self._minimap)
		end
	end)
	try(SCREENS.CombatTextScreen, function(gui: ScreenGui)
		local combatText = CombatTextScreen.new(gui)
		-- (2026-10-07) damage numbers follow the enemy they belong to (live sources)
		combatText:SetLocate(function(combatantId: number): Vector3?
			local locate = self._options.Locate
			if locate == nil or self._sourceKind ~= "Live" then
				return nil
			end
			return locate(combatantId)
		end)
		screens.CombatText = combatText
		-- (2026-10-16, GameplayHUDNew D12) bound after the HUD: the "+5p" side feed stands down on the new layout
		local hudGui = self._redesign.Gui
		if hudGui ~= nil and hudGui:GetAttribute("Layout") == "GameplayHUDNew" and type((combatText :: any).SetPointsFeedEnabled) == "function" then
			(combatText :: any):SetPointsFeedEnabled(false)
		end
	end)
	try(SCREENS.SplattedScreen, function(gui: ScreenGui)
		screens.Splatted = SplattedScreen.new({
			LocalColor = function(): Color3
				local entry = store:Local()
				return store:InkColor(if entry ~= nil then entry.Id else nil)
			end,
			RequestRespawnNow = function()
				local send = self._options.OnRespawnNow
				if send ~= nil and self._sourceKind == "Live" then
					send()
				end
				-- (Chat 40) the respawn splatter starts with the request (the server respawns at once)
				self._respawn:Cover("RespawnNow", self._now)
				remember(self, "respawnNow")
			end,
			SetShown = function(shown: boolean, instant: boolean?)
				self._splatWanted = shown
				-- (2026-10-07) not over the open stage map: it shows when the map closes (stepSplatGate)
				if shown and self._splatMapOpen then
					self._splatMapHidden = true
					return
				end
				self._splatMapHidden = false
				if shown then
					ui:Show(SCREENS.SplattedScreen, { Transition = "None", Sound = false })
				else
					ui:Hide(SCREENS.SplattedScreen, { Transition = if instant then "None" else "Fade", Sound = false })
				end
			end,
			IsHudVisible = function(): boolean
				-- (Chat 40) the round HUD may show (menus closed); the gameplay screen itself is hidden now
				return self._hudAllowed
			end,
			CanRespawn = function(): boolean
				return self._respawn:CanRespawnNow()
			end,
			-- (2026-10-21, DeathScreenFinal) LOBBY (SplattedScreenV2 Final TryLeave): the Lobby row's request, allowed while
			-- the death screen shows; true when it was sent
			RequestLeave = function(): boolean
				return self:RequestLeave()
			end,
			-- (2026-10-17, InkShot death screen: reference/deathscreen_inkshot/build/CHANGES.md) the killer's live
			-- record for the card's HP bar and its X (SplattedScreenV2; V1 never asks)
			KillerHealth = function(id: number): SplattedScreen.KillerHealth?
				local entry = store:Get(id)
				if entry == nil then
					return nil
				end
				return { HP = entry.HP, MaxHP = entry.MaxHP, Alive = entry.Alive, Present = entry.Present }
			end,
		}, function(): ScreenGui?
			return gui
		end)
	end)
	try(SCREENS.StageMapScreen, function(gui: ScreenGui)
		screens.StageMap = StageMapScreen.new(gui, store)
	end)
	try(SCREENS.ResultsScreen, function(gui: ScreenGui)
		screens.Results = ResultsScreen.new(gui, store, function()
			self:_lobby()
		end)
		local buttons = (screens.Results :: ResultsScreen.ResultsScreen):GetButtons()
		local first: GuiButton? = buttons[1]
		if first ~= nil then
			ui:SetDefaultSelection(SCREENS.ResultsScreen, first)
		end
	end)
	-- (Chat 43) the designer's judge: the end callout and the race, on the round-end timeline
	try(SCREENS.JudgingScreen, function(gui: ScreenGui)
		local judge = JudgeScreen.attach(gui, {
			TeamColor = function(teamId: number): Color3
				return store:TeamColor(teamId)
			end,
		})
		if judge == nil then
			warn("[MatchHud] JudgingScreen has no Screen.Judging; the round end skips the judge")
		end
		screens.Judge = judge
	end)
	-- (match end build, 2026-10-09) the show's screens: the MVP banner, the team bars, the top-5 line-up
	local mvpName: string? = (SCREENS :: any).MVPWinnerScreen
	if MvpWinnerScreen ~= nil and mvpName ~= nil then
		try(mvpName, function(gui: ScreenGui)
			screens.Mvp = MvpWinnerScreen.new(gui)
		end)
	end
	local meterName: string? = (SCREENS :: any).JudgingMeterScreen
	if JudgingMeterScreen ~= nil and meterName ~= nil then
		try(meterName, function(gui: ScreenGui)
			screens.Meter = JudgingMeterScreen.new(gui)
		end)
	end
	local top5Name: string? = (SCREENS :: any).Top5PlayersScreen
	if Top5PlayersScreen ~= nil and top5Name ~= nil then
		try(top5Name, function(gui: ScreenGui)
			local top5 = Top5PlayersScreen.new(gui, function()
				self:_lobby()
			end)
			screens.Top5 = top5
			local buttons = top5:GetButtons()
			local first: GuiButton? = buttons[1]
			if first ~= nil then
				ui:SetDefaultSelection(top5Name, first)
			end
		end)
	end
	try(SCREENS.MapVotingScreen, function(gui: ScreenGui)
		screens.Voting = MapVotingScreen.new(gui, store, function(mapId: string)
			self:_vote(mapId)
		end, function()
			self:_closeVote()
		end)
	end)
	-- (2026-10-10, user request) the Tab leaderboard (last: the screens before it keep their order)
	if LeaderboardScreen ~= nil and BOARD_SCREEN ~= nil then
		try(BOARD_SCREEN, function(gui: ScreenGui)
			screens.Leaderboard = LeaderboardScreen.new(gui, store)
		end)
	end
	self._ready = true
	remember(self, "screens:ready")
	if #self._lateScreens > 0 then
		self:_watchLate()
	end
end

------------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------------

function MatchHud._switchSlot(self: MatchHud, slot: number)
	remember(self, "slot:" .. slot)
	if self._sourceKind ~= "Live" then
		return
	end
	-- Chat 32's API when it exists, else the slot action of the input layer (touch press = key press).
	local weapon = self._options.Weapon
	if weapon ~= nil and type(weapon.SwitchSlot) == "function" then
		local ok, err = pcall(weapon.SwitchSlot, weapon, slot)
		if not ok then
			warn("[MatchHud] SwitchSlot failed: " .. tostring(err))
		end
		return
	end
	local input = self._options.Input
	local action = "Slot" .. slot
	if input ~= nil and type(input.SetVirtualAction) == "function" and KeyHints.isBound(action) then
		pcall(input.SetVirtualAction, input, action, true)
		task.delay(0.05, function()
			pcall(input.SetVirtualAction, input, action, false)
		end)
	end
end

function MatchHud._vote(self: MatchHud, id: string)
	remember(self, "vote:" .. id)
	if self._sourceKind ~= "Live" then
		return
	end
	local net = self._options.Net
	if net ~= nil then
		-- (2026-10-22, map voting) { OptionId } from the new screen, { MapId } from today's (the V1 rollback)
		local ok, err = pcall(net.Fire, "RequestMapVote", MatchHud.votePayload(self._screens.Voting, id))
		if not ok then
			warn("[MatchHud] RequestMapVote failed: " .. tostring(err))
		end
	end
end

--[[
	(2026-10-22, map voting; build/CONTRACT.md "Data contract") The RequestMapVote payload for a press on the bound vote
	screen: { OptionId = id } on the new screen (its Inspect().Design == "V2": its cards are options "<MapId>:<ModeId>"),
	else { MapId = id } (today's screen, the V1 rollback: its cards are maps, and the server still takes a MapId).
]]
function MatchHud.votePayload(screen: any, id: string): { [string]: string }
	local design: any = nil
	if screen ~= nil and type(screen.Inspect) == "function" then
		local ok, info = pcall(screen.Inspect, screen)
		design = if ok and type(info) == "table" then info.Design else nil
	end
	if design == "V2" then
		return { OptionId = id }
	end
	return { MapId = id }
end

--[[
	(Chat 38) Reloads refused for ink. WeaponController refuses R (or the touch reload button) on the client
	when the tank cannot pay for one round, and a trigger pull with nothing to fire clicks (EmptyClicked);
	neither reaches the server, so the HUD checks the weapon right after them: NO INK + the error cue.
]]
function MatchHud._noteRefused(self: MatchHud, fromTrigger: boolean)
	if self._sourceKind ~= "Live" or not MatchHud.isDeployed(self._store) then
		return
	end
	local weapon = self._options.Weapon
	if weapon == nil or type(weapon.GetAmmo) ~= "function" or type(weapon.GetReserve) ~= "function" then
		return
	end
	local ok, refused = pcall(function(): boolean
		if type(weapon.IsReloading) == "function" and weapon:IsReloading() then
			return false
		end
		local ammo, size = weapon:GetAmmo()
		if type(size) ~= "number" or size <= 0 then
			-- no magazine: the trigger clicked because the tank is empty
			return fromTrigger
		end
		return type(ammo) == "number" and ammo < size and weapon:GetReserve() < 1
	end)
	if not ok or not refused then
		return
	end
	self._inkModel:Refused(self._now)
	MatchHud._gameplayCall(self, "OnRefused", self._now) -- (2026-10-19, Trythis I5) the crosshair rig's gauge shakes
	if self._now - self._refusedSoundAt >= REFUSED_SOUND_GAP then
		self._refusedSoundAt = self._now
		UiFx.PlaySound(UiFx.Sounds.Error)
	end
	remember(self, "noInk")
end

function MatchHud._hookInkRefusals(self: MatchHud)
	local input = self._options.Input
	local pressed = if input ~= nil then (input :: any).ReloadPressed else nil
	if pressed ~= nil and type(pressed.Connect) == "function" then
		table.insert(
			self._connections,
			pressed:Connect(function()
				-- after WeaponController's own handler (it starts the reload when the tank can pay)
				task.defer(function()
					self:_noteRefused(false)
				end)
			end)
		)
	end
	local weapon = self._options.Weapon
	local clicked = if weapon ~= nil then (weapon :: any).EmptyClicked else nil
	if clicked ~= nil and type(clicked.Connect) == "function" then
		table.insert(
			self._connections,
			clicked:Connect(function()
				task.defer(function()
					-- (2026-10-19, Trythis I5) a trigger pull with nothing to fire shakes the ink arc (GameplayScreen:OnRefused;
					-- the rig ignores repeats), whether or not it also counts as refused for ink below
					if self._sourceKind == "Live" and MatchHud.isDeployed(self._store) then
						MatchHud._gameplayCall(self, "OnRefused", self._now)
					end
					self:_noteRefused(true)
				end)
			end)
		)
	end
end

--[[
	(2026-10-19, Trythis) A call into the gameplay screen when it has the method (OnRefused / OnFeedEvent): errors are
	counted like hudFeedback's (5, then that call stops), with no Redesign gate (the screen decides: today's pills add no
	event rows, a rig without Refused ignores it). Returns the method's answer (nil when it wasn't called).
]]
function MatchHud._gameplayCall(self: MatchHud, method: string, ...: any): any
	local gameplay = self._screens.Gameplay
	if gameplay == nil then
		return nil
	end
	local hook = (gameplay :: any)[method]
	if type(hook) ~= "function" then
		return nil
	end
	local key = "Gameplay." .. method
	local errors = self._errors[key] or 0
	if errors >= 5 then
		return nil
	end
	local ok, result = pcall(hook, gameplay, ...)
	if not ok then
		self._errors[key] = errors + 1
		warn(string.format("[MatchHud] GameplayScreen:%s error: %s", method, tostring(result)))
		return nil
	end
	return result
end

-- (2026-10-19, Trythis D15) The combatants on the viewer's team (the viewer aside) whose special just became ready: a
-- SpecialReady false -> true edge since the last call. `seen` keeps each combatant's last value (a first sight is no
-- edge, so joining a match never floods the feed). Pure apart from `seen`; ids in ascending order.
function MatchHud.specialEdges(store: Store, seen: { [number]: boolean }, localId: number?, localTeam: number): { number }
	local ready: { number } = {}
	for id, entry in store.Combatants do
		local isReady = entry.Present and entry.SpecialReady == true
		if seen[id] == false and isReady and localTeam > 0 and entry.TeamId == localTeam and id ~= localId then
			table.insert(ready, id)
		end
		seen[id] = isReady
	end
	table.sort(ready)
	return ready
end

-- (2026-10-19, Trythis D15) Teammates' specials becoming ready become event rows ("OKKO TIDAL SLAM READY":
-- GameplayScreen:OnFeedEvent; a screen without a strip feed adds none). Only when the store changed.
function MatchHud._stepFeedEvents(self: MatchHud)
	local store = self._store
	local state = self._feedEvents
	if state.Version == store.Version then
		return
	end
	state.Version = store.Version
	for _, id in MatchHud.specialEdges(store, state.Seen, store.Player.CombatantId, store:LocalTeam()) do
		local entry = store:Get(id)
		local added = MatchHud._gameplayCall(self, "OnFeedEvent", {
			Kind = "Special",
			CombatantId = id,
			SpecialId = if entry ~= nil then entry.SpecialId else nil,
		}, self._now)
		if added == true then
			remember(self, "event:special:" .. tostring(id))
		end
	end
end

--[[
	(2026-10-10, gun inspect) The local player's gun inspect (WeaponController.InspectChanged: true when one starts or
	restarts, false when it ends) goes to GameplayScreen:SetInspecting (no squid tilt on the crosshair meanwhile;
	(2026-10-29, old HUD cleanup stage 8b) the "Inspect [V]" key cap it also bumped went with the Controls column).
	A WeaponController without the signal (or a screen not bound yet) changes nothing.
	(2026-11-10, weapon inspect D15 / D16; reference/weapon_inspect/build/hud/CHANGES.md) It also stamps the inspect for
	the key row's Inspect pill (_inspectPill, on the frame clock; Step hands it to GameplayHUDNew): every start and restart
	(the pill's press), whether one plays (the pill is lit), and a refused press (WeaponController.InspectRefused, fired
	with the blocker's name and never for a press that is only too soon: the pill shakes, with no sound). A
	WeaponController without InspectRefused never shakes it.
]]
function MatchHud._hookInspect(self: MatchHud)
	local weapon = self._options.Weapon
	local refused = if weapon ~= nil then (weapon :: any).InspectRefused else nil
	if (type(refused) == "table" or typeof(refused) == "RBXScriptSignal") and type(refused.Connect) == "function" then
		local okRefused, refusedConnection = pcall(function(): any
			return refused:Connect(function(reason: any)
				local pill = self._inspectPill
				pill.RefusedAt = self._now
				pill.Refusals += 1
				pill.Reason = if type(reason) == "string" then reason else nil
			end)
		end)
		if okRefused and refusedConnection ~= nil then
			table.insert(self._connections, refusedConnection)
		else
			warn("[MatchHud] InspectRefused could not be connected: " .. tostring(refusedConnection))
		end
	end
	local changed = if weapon ~= nil then (weapon :: any).InspectChanged else nil
	if (type(changed) ~= "table" and typeof(changed) ~= "RBXScriptSignal") or type(changed.Connect) ~= "function" then
		return
	end
	local ok, connection = pcall(function(): any
		return changed:Connect(function(active: any)
			local pill = self._inspectPill
			pill.Active = active == true
			if active == true then
				pill.StartedAt = self._now
				pill.Starts += 1
			end
			local gameplay = self._screens.Gameplay
			if gameplay ~= nil then
				gameplay:SetInspecting(active == true)
			end
		end)
	end)
	if ok and connection ~= nil then
		table.insert(self._connections, connection)
	else
		warn("[MatchHud] InspectChanged could not be connected: " .. tostring(connection))
	end
end

--[[
	(2026-10-11, user request) L presses the Lobby key (the HUD's L hint). Read straight from UserInputService, like
	Tab: a keyboard-only InputConfig action breaks the Glyphs and CrossPlatform/Coverage specs. Not while a TextBox has
	focus (Roblox chat, the admin bar) or when a GUI took the key.
	(2026-10-15, key rebinding) The key is Shared/Input/KeyBinds' "Lobby" (L unless rebound). When the keys in force
	change, the key caps written once per device (the splatted screen's, GameplayScreen's) are written again.
	(2026-11-10, weapon inspect D2) What a press does is :PressLobbyKey: beside the key row's Inspect pill L no longer
	leaves a running match (the death screen's LOBBY and the leave after the match stay); otherwise exactly as before.
]]
function MatchHud._hookLobbyKey(self: MatchHud)
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or not KeyBinds.Matches("Lobby", input) or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			-- (2026-10-21, DeathScreenFinal D8) the death screen's LOBBY takes L first while it shows one; (2026-11-10, weapon
			-- inspect D2) then the key row's last pill decides whether L still leaves a running match (:PressLobbyKey)
			if self._sourceKind == "Live" then
				self:PressLobbyKey()
			end
		end)
	)
	table.insert(
		self._connections,
		KeyBinds.Changed:Connect(function()
			self._keysDevice = nil
			local gameplay = self._screens.Gameplay
			if gameplay ~= nil then
				gameplay:RefreshKeys() -- (2026-11-12, audit client_ui_hud#56) GameplayScreen writes its key caps again next frame
			end
		end) :: any
	)
	-- (2026-10-21, DeathScreenFinal D11) pad Y / TRIANGLE presses the death screen's LOBBY while it shows one. Y is the
	-- Special's button (InputController binds it through ContextActionService, which also marks it processed for
	-- UserInputService), so it is read through its own binding between InputController's (InputConfig.ActionPriority
	-- 3000) and the Equip frame's (3100): it sinks Y only while a LOBBY is up and passes it on otherwise.
	if self._options.AutoStep ~= false then
		local ContextActionService = game:GetService("ContextActionService")
		local action = "InkDeathLobbyPad" .. (string.gsub(tostring(self), "%W", ""))
		local sunk = false
		local ok, err = pcall(function()
			ContextActionService:BindActionAtPriority(action, function(_: string, state: Enum.UserInputState): Enum.ContextActionResult
				if state == Enum.UserInputState.Begin then
					sunk = self._sourceKind == "Live" and UserInputService:GetFocusedTextBox() == nil and self:PressDeathLobby()
				end
				local result = if sunk then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
				if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					sunk = false -- the release goes where the press went
				end
				return result
			end, false, 3075, Enum.KeyCode.ButtonY)
		end)
		if ok then
			table.insert(self._connections, {
				Disconnect = function()
					ContextActionService:UnbindAction(action)
				end,
			} :: any)
		else
			warn("[MatchHud] the death screen's pad Y could not be bound: " .. tostring(err))
		end
	end
end

-- (2026-10-11, HUD redesign) A hit the reticle pops hard for (pure): a head hit (the gold damage number), or one that
-- dealt REDESIGN.HeavyHit or more (a sniper's body shot).
function MatchHud.heavyHit(zone: string?, damage: number?): boolean
	return zone == "Head" or (type(damage) == "number" and damage >= REDESIGN.HeavyHit)
end

-- (2026-10-12, crosshair redesign) The camera's turn from yaw `from` to yaw `to` (radians; CameraController: positive =
-- turning left) over `dt` s, in degrees per second, turning RIGHT positive (pure; the step is wrapped to [-pi, pi)).
function MatchHud.turnRate(from: number, to: number, dt: number): number
	if not (dt > 0) then
		return 0
	end
	local step = (to - from + math.pi) % (2 * math.pi) - math.pi
	return -math.deg(step) / dt
end

--[[
	(2026-10-12, crosshair redesign) GameplayScreen's options.Move: the local player's move state for the crosshair rig's
	squid tilt, read once a frame; nil while the source isn't live (previews, specs), like Reticle:
	  Squid    options.Movement's predicted form is Squid (and it isn't admin flying)
	  Swim     while a squid: the horizontal speed / 30 studs/s, 0.4 .. 1 (0 otherwise)
	  Lateral  options.Input's move vector X, -1 .. 1 (camera-relative sideways, right +)
	  YawRate  options.Camera's turn in degrees per second, right + (smoothed at 12 / s; os.clock deltas: a frame under
	           0.1 ms keeps the last value, a gap over 0.5 s starts again from 0)
	Every controller call is pcall-protected; a missing controller or method reads as rest. nil without any of the three.
]]
function MatchHud.moveOption(self: MatchHud): (() -> { Squid: boolean, Swim: number, Lateral: number, YawRate: number }?)?
	local options = self._options
	local movement: any = options.Movement
	local input: any = options.Input
	local camera: any = options.Camera
	if movement == nil and input == nil and camera == nil then
		return nil
	end
	local lastYaw: number? = nil
	local lastAt = 0
	local rate = 0
	return function(): { Squid: boolean, Swim: number, Lateral: number, YawRate: number }?
		if self._sourceKind ~= "Live" then
			return nil
		end
		local squid, swim, lateral = false, 0, 0
		if movement ~= nil and type(movement.GetForm) == "function" then
			local ok, form = pcall(movement.GetForm, movement)
			squid = ok and form == "Squid"
			if squid and type(movement.IsFlying) == "function" then
				local flyOk, flying = pcall(movement.IsFlying, movement)
				squid = not (flyOk and flying == true)
			end
			if squid then
				swim = 0.4
				if type(movement.GetVelocity) == "function" then
					local velocityOk, velocity = pcall(movement.GetVelocity, movement)
					if velocityOk and typeof(velocity) == "Vector3" then
						local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
						if speed == speed then
							swim = math.clamp(speed / 30, 0.4, 1)
						end
					end
				end
			end
		end
		if input ~= nil and type(input.GetMoveVector) == "function" then
			local ok, move = pcall(input.GetMoveVector, input)
			if ok and typeof(move) == "Vector2" and move.X == move.X then
				lateral = math.clamp(move.X, -1, 1)
			end
		end
		if camera ~= nil and type(camera.GetYawPitch) == "function" then
			local ok, yaw = pcall(camera.GetYawPitch, camera)
			if ok and type(yaw) == "number" and yaw == yaw then
				local at = os.clock()
				local last = lastYaw
				local dt = at - lastAt
				if last == nil or dt > 0.5 then
					rate = 0
					lastYaw, lastAt = yaw, at
				elseif dt >= 1e-4 then
					rate += (MatchHud.turnRate(last, yaw, dt) - rate) * math.clamp(dt * 12, 0, 1)
					lastYaw, lastAt = yaw, at
				end
			end
		end
		return { Squid = squid, Swim = swim, Lateral = lateral, YawRate = rate }
	end
end

--[[
	(2026-10-11, HUD redesign) The viewer's own shots for the redesigned HUD's full-speed feedback (hudFeedback checks the
	Redesign screen and the method):
	  WeaponController.LocalShot (every predicted shot, the frame the trigger fires it; always the local player's, so a
	  preview's HUD kicks too)                                                    -> GameplayScreen:OnShot(now)
	Hits (CombatFeedback) and splats (CombatantEliminated) come through _onEvent. A controller without the signal hooks
	nothing. (2026-10-29, old HUD cleanup stage 8b) the BombEvent hook (the viewer's grenade throw -> :OnGrenade, the V1
	Grenade key's punch) and its pure test (MatchHud.grenadeThrown) went: :OnGrenade went in stage 8a, so it fed nothing.
]]
function MatchHud._hookFeedback(self: MatchHud)
	local hooks = self._redesign.Hooks
	local weapon = self._options.Weapon
	local shot = if weapon ~= nil then (weapon :: any).LocalShot else nil
	if (type(shot) == "table" or typeof(shot) == "RBXScriptSignal") and type(shot.Connect) == "function" then
		local ok, connection = pcall(function(): any
			return shot:Connect(function()
				hudFeedback(self, "OnShot", self._now)
			end)
		end)
		if ok and connection ~= nil then
			table.insert(hooks, connection)
		else
			warn("[MatchHud] LocalShot could not be connected: " .. tostring(connection))
		end
	end
end

--[[
	(2026-10-11) A press of the Lobby key (L, or a click on the HUD's Lobby hint; GameplayScreen's "Lobby [L]" row until
	2026-10-29): only while the round HUD shows and the stage map is closed. (2026-10-11, user request: "should be
	instant once u pressed ... not to double click it") One press sends RequestLeaveMatch { MatchId } (live only; a
	preview just shows the states): no confirm step. A press while a request is out does nothing; one the row's model
	turns down itself (no running match, the rate budget spent) plays the error sound. Returns whether the press counted.
]]
--[[
	(2026-11-06, live audit #2 round 2; reference/live_audit_2026-11-06/fixes/lobby_button/CHANGES.md) The HUD's own leave
	once the match is over. On a live match server RequestLeaveMatch is refused then (MatchOver; this row does not even
	send it), so L did nothing there. The press now goes where the show's LOBBY goes: MatchTripController:LeaveAfterMatch
	(RETURNING TO LOBBY + RequestMapVote "Lobby" on a Duel, the vote's leave on an arcade vote server). It decides; false
	= not taken and the press goes on as before (a live match keeps RequestLeaveMatch and its lock; a lobby server and
	Studio's trip, where LobbyController runs, are unchanged). Live presses only. `hook` (options.LeaveAfterMatch, specs)
	stands in for MatchTripController, which is looked up at the press, never at load (it requires UiScreens).
]]
function MatchHud.leaveAfterMatch(sourceKind: string?, hook: (() -> boolean)?): boolean
	if sourceKind ~= "Live" then
		return false
	end
	local leave = hook
	if leave == nil then
		local trip: any = optionalModule((script.Parent :: Instance).Parent :: Instance, { "MatchTripController" })
		if type(trip) ~= "table" or type(trip.LeaveAfterMatch) ~= "function" then
			return false
		end
		leave = function(): boolean
			return trip:LeaveAfterMatch()
		end
	end
	local ok, taken = pcall(leave :: () -> boolean)
	if not ok then
		warn("[MatchHud] the leave after the match failed: " .. tostring(taken))
		return false
	end
	return taken == true
end

function MatchHud.PressLobby(self: MatchHud): boolean
	-- (2026-11-06, live audit #2 round 2) after the match on a match server: leave like the show's LOBBY (any screen)
	if MatchHud.leaveAfterMatch(self._sourceKind, self._options.LeaveAfterMatch) then
		remember(self, "lobby:afterMatch")
		return true
	end
	if self._wanted[SCREENS.GameplayHUDScreen] ~= true or self._wanted[SCREENS.StageMapScreen] == true then
		return false
	end
	local store = self._store
	local live = self._sourceKind == "Live"
	local matchId = if live then ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchId) else nil
	if matchId == nil then
		matchId = store.Match.MatchId
	end
	local leave = self._lobbyLeave
	local request = leave:Press(self._now, matchId, store.Match.Phase)
	if request == nil then
		if leave.Stage == "Refused" then
			UiFx.PlaySound(UiFx.Sounds.Error)
			remember(self, "lobby:refused:" .. tostring(leave.Reason))
		end
		return true
	end
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	remember(self, "lobby:send")
	local net = self._options.Net
	if live and net ~= nil then
		local ok, err = pcall(net.Fire, "RequestLeaveMatch", request)
		if not ok then
			warn("[MatchHud] RequestLeaveMatch failed: " .. tostring(err))
			leave:Reply({ MatchId = request.MatchId, Ok = false, Reason = "Failed" }, self._now)
		end
	end
	return true
end

-- (2026-10-21, DeathScreenFinal) A match server (ReplicatedStorage ServerRole "Match", set by Server.Bootstrap): no
-- rotation runs there, so a leave has no combat lock, and the teleport's own screen covers the way out.
function MatchHud.isMatchServer(): boolean
	local attributes = (Keys :: any).MatchmakingAttributes
	local name = if type(attributes) == "table" and type(attributes.ServerRole) == "string" then attributes.ServerRole else "ServerRole"
	return ReplicatedStorage:GetAttribute(name) == "Match"
end

--[[
	(2026-10-22, map voting D1; reference/map_voting/build/CONTRACT.md "Match servers") Whether the store's rotation state
	stands on this client (`matchServer` = MatchHud.isMatchServer()). A lobby server: always. A match server runs no
	rotation, so a state kept from the lobby (the Studio matchmaking trip keeps the client) goes, except the match server's
	own next-match vote (MatchVote: Source "Match", Phase Voting / Loading with a Vote) while no match phase is live: the
	next match's Intro ends it, whether MatchVote cleared it or not. Pure.
]]
function MatchHud.keepsRotation(store: Store, matchServer: boolean): boolean
	local rotation = store.Rotation
	if rotation == nil or not matchServer then
		return true
	end
	if (rotation :: any).Source ~= "Match" or rotation.Vote == nil then
		return false
	end
	if rotation.Phase ~= "Voting" and rotation.Phase ~= "Loading" then
		return false
	end
	local phase = store.Match.Phase
	return phase == nil or LIVE_PHASES[phase] ~= true
end

--[[
	(2026-10-22, map voting D4; PLAN.md §16) A lobby viewer: on a lobby server, a player the rotation counts out of the
	round (Deployed false: browsing the lobby, or joined during the round's end). The round end is not theirs: no end
	callout, no results show, and their vote starts closed (the lobby's Vote button reopens it). Nobody on a match server
	(no lobby there); LobbyController.LobbyFlow.PullLobbyIntoRoundEnd = true pulls everyone in, as before. Pure.
]]
function MatchHud.lobbyViewer(store: Store, matchServer: boolean): boolean
	if matchServer or (LobbyFlowSwitch ~= nil and LobbyFlowSwitch.PullLobbyIntoRoundEnd == true) then
		return false
	end
	return store.Player.Deployed == false
end

--[[
	(2026-10-21, DeathScreenFinal D9; PLAN §5.2) When the death screen's LOBBY lights up (server time), or nil (at once).
	The server refuses a leave within the round's QuitCombatLock of the last hit (MatchMachine._inCombat), and a splat by a
	gun, grenade or special is a hit (`sourceKind` nil, no elimination message yet, counts as one); the sea, a kill volume
	or an admin ("Environment" / "System") is not. A match server sets no lock. Pure.
]]
function MatchHud.leaveLock(sourceKind: string?, diedAt: number, lock: number?, matchServer: boolean): number?
	if matchServer or lock == nil or lock <= 0 then
		return nil
	end
	if sourceKind == nil or sourceKind == "Weapon" or sourceKind == "Bomb" or sourceKind == "Special" then
		return diedAt + lock
	end
	return nil
end

-- (2026-10-21, DeathScreenFinal E2) The round's leave lock: RotationService publishes its QuitCombatLock while its policy
-- is on (0 when off); without the attribute, the rotation's 5 s.
local function quitCombatLock(): number
	local value = ReplicatedStorage:GetAttribute("QuitCombatLock")
	return if type(value) == "number" and value == value and value >= 0 then value else 5
end

-- (2026-10-21, DeathScreenFinal D10) The lobby waits for the leave's cover: from the press (`start`) until that cover has
-- covered (RespawnFlow:LeaveHolds), the LocalPlayer attribute LeaveCover holds the os.clock() time the hold lapses at
-- the latest (RespawnFlow.LeaveHold); LobbyController keeps the round on screen until it goes. Live only.
local function syncLeaveHold(self: MatchHud, start: boolean?)
	local player = if self._sourceKind == "Live" then Players.LocalPlayer else nil
	if player == nil then
		return
	end
	if start then
		player:SetAttribute("LeaveCover", os.clock() + RespawnFlow.LeaveHold)
	elseif not self._respawn:LeaveHolds() and player:GetAttribute("LeaveCover") ~= nil then
		player:SetAttribute("LeaveCover", nil)
	end
end

--[[
	(2026-10-21, DeathScreenFinal D8-D10; reference/deathscreen_final/build/hud/CHANGES.md) host.RequestLeave: the death
	screen's LOBBY (SplattedScreenV2 Final TryLeave, from its click / tap or from L / pad Y through :PressDeathLobby). The
	Lobby row's own request (LobbyLeave:Press with the MatchId and phase, as :PressLobby), allowed while the death screen
	shows, not under the open stage map and not once a respawn's cover has started. Sent: RequestLeaveMatch (live; the
	card plays the cues) and the way out (D10): on a lobby server the respawn's splat wipe covers in the player's ink
	(RespawnFlow "Leave"; the lobby swaps in under it, :_swapToLobby); on a match server the teleport's screen covers it.
	Returns whether it was sent; a refusal shows on the card (the row's label, SetLeave).
]]
function MatchHud.RequestLeave(self: MatchHud): boolean
	local splatted = self._screens.Splatted
	local flow = self._respawn
	if splatted == nil or not splatted:IsShowing() or self._wanted[SCREENS.StageMapScreen] == true or flow:GetPhase() ~= "Dead" then
		return false
	end
	local store = self._store
	local live = self._sourceKind == "Live"
	local matchId = if live then ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchId) else nil
	if matchId == nil then
		matchId = store.Match.MatchId
	end
	local leave = self._lobbyLeave
	local request = leave:Press(self._now, matchId, store.Match.Phase)
	if request == nil then
		remember(self, "leave:refused:" .. tostring(leave.Reason))
		return false
	end
	remember(self, "leave:send")
	local net = self._options.Net
	if live and net ~= nil then
		local ok, err = pcall(net.Fire, "RequestLeaveMatch", request)
		if not ok then
			warn("[MatchHud] RequestLeaveMatch failed: " .. tostring(err))
			leave:Reply({ MatchId = request.MatchId, Ok = false, Reason = "Failed" }, self._now)
			return false
		end
	end
	if not MatchHud.isMatchServer() and flow:Cover("Leave", self._now) then
		syncLeaveHold(self, true)
	end
	return true
end

--[[
	(2026-10-21, DeathScreenFinal D8 / D11) L or pad Y / TRIANGLE while the death screen shows its LOBBY (the Final card,
	not under the open stage map, no menu over the HUD): the card's TryLeave, which answers a locked LOBBY itself (a
	shake, IN COMBAT) or asks :RequestLeave. Returns whether the death screen took the press (also when the card turned
	it down); false = no LOBBY up (a card without one, Hidden, the map open), so the key does what it did before.
]]
function MatchHud.PressDeathLobby(self: MatchHud): boolean
	local splatted = self._screens.Splatted :: any
	if splatted == nil or not self._hudAllowed or self._wanted[SCREENS.StageMapScreen] == true then
		return false
	end
	if type(splatted.TryLeave) ~= "function" or not splatted:IsShowing() then
		return false
	end
	local view = splatted:Inspect()
	local lobby = if type(view) == "table" then view.Lobby else nil
	if type(lobby) ~= "table" or lobby.State == nil or lobby.State == "Hidden" then
		return false
	end
	splatted:TryLeave(self._now)
	remember(self, "leave:key")
	return true
end

--[[
	(2026-11-10, weapon inspect D2) The last pill of the bound HUD's key row: "Inspect" or "Lobby" (GameplayHUDNew:LastPill:
	the KeyBar's LastPill switch on the bound GameplayHUDScreen, read when it bound; "Lobby" on a template without the
	Inspect pill), nil while no HUD with the key row is bound.
]]
function MatchHud.LastPill(self: MatchHud): string?
	local hudNew = self._screens.GameplayNew :: any
	if hudNew == nil or type(hudNew.LastPill) ~= "function" then
		return nil
	end
	local ok, pill = pcall(hudNew.LastPill, hudNew)
	return if ok and type(pill) == "string" then pill else nil
end

--[[
	(2026-11-10, weapon inspect D2; reference/weapon_inspect/build/hud/CHANGES.md) What the Lobby key (L) does; the key
	itself is read on live sources only (:_hookLobbyKey). Returns whether the press was taken.
	  * Any row but the Inspect pill's (LastPill "Lobby": the switch's rollback; a template without the Inspect pill; no
	    HUD bound yet): exactly as before 2026-11-10. The death screen's LOBBY takes L first while it shows one
	    (DeathScreenFinal D8), else :PressLobby, the one-press leave
	  * The Inspect pill's row: L no longer leaves a running match. Nothing on the HUD names the key any more, and a
	    one-press leave nobody can see is a trap; the way out is the Settings screen's LOBBY button. The death screen's
	    LOBBY still takes L, and after the match L still leaves like the show's LOBBY (MatchHud.leaveAfterMatch, what
	    :PressLobby asks first)
]]
function MatchHud.PressLobbyKey(self: MatchHud): boolean
	if self:LastPill() ~= "Inspect" then
		if not self:PressDeathLobby() then
			return self:PressLobby()
		end
		return true
	end
	if self:PressDeathLobby() then
		return true
	end
	if MatchHud.leaveAfterMatch(self._sourceKind, self._options.LeaveAfterMatch) then
		remember(self, "lobby:afterMatch")
		return true
	end
	return false
end

-- (Chat 38) The ink warning's inputs: the predicted weapon state when live, else the record (previews).
function MatchHud._inkInput(self: MatchHud, entry: Store.Combatant?): InkWarningModel.Input
	local store = self._store
	if entry == nil then
		return { Alive = false, Reloading = false, Now = self._now }
	end
	local input: InkWarningModel.Input = {
		Alive = entry.Alive,
		Ink = entry.Ink,
		MaxInk = entry.MaxInk,
		Ammo = entry.Ammo,
		MagSize = entry.MagSize,
		Reserve = nil,
		Reloading = entry.Reloading,
		Now = self._now,
	}
	local weapon = self._options.Weapon
	if self._sourceKind == "Live" and weapon ~= nil and type(weapon.GetAmmo) == "function" then
		pcall(function()
			local ink = weapon:GetPredictedInk()
			if type(ink) == "number" then
				input.Ink = ink
			end
			local ammo, size = weapon:GetAmmo()
			if type(size) == "number" and size > 0 then
				input.Ammo = ammo
				input.MagSize = size
				input.Reserve = weapon:GetReserve()
				input.Reloading = weapon:IsReloading()
			elseif type(size) == "number" then
				input.MagSize = 0 -- the active slot fires from the tank
			end
		end)
	else
		local weaponId = GameplayScreen.slotWeapon(entry, entry.ActiveSlot or 1)
		input.Reserve = AmmoModel.reserve(entry.Ink, GameplayScreen.inkPerRound(weaponId))
	end
	if store.Player.CombatantId == nil then
		input.Alive = false
	end
	return input
end

function MatchHud._lobby(self: MatchHud)
	local results = self._store.Results
	self._dismissedResults = if results ~= nil then results.MatchId else nil
	remember(self, "lobby")
	local callback = self._options.OnLobby
	if callback ~= nil then
		callback()
	end
end

-- (Chat 43) The vote panel's X: the panel goes for this vote (the vote itself stands) and the lobby comes
-- back under it (LobbyController shows the lobby with its VOTE plate, which reopens the panel).
function MatchHud._closeVote(self: MatchHud)
	self._closedVote = true
	remember(self, "vote:closed")
	local callback = self._options.OnVoteClosed
	if callback ~= nil then
		local ok, err = pcall(function(): string?
			callback()
			return nil
		end)
		if not ok then
			warn("[MatchHud] OnVoteClosed failed: " .. tostring(err))
		end
	end
end

--[[
	(2026-10-22, map voting B11 / D19; build/CONTRACT.md) The server's answer to a RequestMapVote (RotationService, or
	MatchVote on a match server): Notify { Kind = "MapVote", Data = { Ok, Reason?, OptionId?, MapId? } } (Store.VoteAnswer).
	It goes to the vote screen's OnVoteAnswer (the new screen flies a refused splat back with the error cue); today's
	screen has none and keeps its silent 2 s revert.
]]
function MatchHud._voteAnswer(self: MatchHud, answer: { [string]: any })
	remember(self, "vote:answer:" .. (if answer.Ok == true then "ok" else tostring(answer.Reason)))
	local voting: any = self._screens.Voting
	if voting ~= nil and type(voting.OnVoteAnswer) == "function" then
		local ok, err = pcall(voting.OnVoteAnswer, voting, answer)
		if not ok then
			warn("[MatchHud] MapVotingScreen:OnVoteAnswer error: " .. tostring(err))
		end
	end
end

-- (Chat 43) Whether a vote is open for ballots (RotationState Voting, no winner yet).
function MatchHud.voteOpen(store: Store): boolean
	local rotation = store.Rotation
	local vote = if rotation ~= nil then rotation.Vote else nil
	return rotation ~= nil and rotation.Phase == "Voting" and vote ~= nil and vote.WinnerMapId == nil and (vote :: any).WinnerOptionId == nil
end

-- (Chat 43) Shows the closed vote panel again (the lobby's VOTE plate); false when no vote is open.
function MatchHud.ReopenVote(self: MatchHud): boolean
	if not MatchHud.voteOpen(self._store) then
		return false
	end
	if self._closedVote then
		self._closedVote = nil
		remember(self, "vote:reopened")
	end
	return true
end

function MatchHud.IsVoteClosed(self: MatchHud): boolean
	return self._closedVote == true
end

------------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------------

-- (2026-10-17, InkShot death screen) The skin on the killer's slot that holds the killing item (the card's gun
-- picture), the way the server picks the gun for the match-end showcase (MatchMachine.skinOf); nil = the default look.
local function killerSkinOf(entry: Store.Combatant, event: CombatTypes.EliminationEvent?): string?
	if event == nil then
		return nil
	end
	local item = if event.SourceKind == "Bomb" then event.SubWeaponId else event.WeaponId
	if item == nil or item == "" then
		return nil
	end
	for slot, id in entry.Weapons do
		if id == item then
			local skin = entry.Skins[slot]
			return if skin ~= nil and skin ~= "" then skin else nil
		end
	end
	return nil
end

local function deathInfo(self: MatchHud, event: CombatTypes.EliminationEvent?): SplattedScreen.DeathInfo
	local store = self._store
	local entry = store:Local()
	local killerId = if event ~= nil then event.KillerId else nil
	local killerName: string? = nil
	local killerUserId: number? = nil
	local killerSkin: string? = nil
	if killerId ~= nil and killerId ~= store.Player.CombatantId then
		-- (Chat 42) the name the server put in the event first: the killer's record may already be gone
		local fromEvent = if event ~= nil then event.KillerName else nil
		killerName = if type(fromEvent) == "string" and fromEvent ~= "" then fromEvent else store:Name(killerId)
		-- (2026-10-06) the killer's avatar for the death screen's headshot (bots wear an AvatarUserId)
		local killer = store:Get(killerId)
		if killer ~= nil then
			killerUserId = if killer.AvatarUserId > 0 then killer.AvatarUserId elseif killer.UserId > 0 then killer.UserId else nil
			killerSkin = killerSkinOf(killer, event) -- (2026-10-17)
		end
	end
	local color: Color3
	if killerId ~= nil then
		color = store:InkColor(killerId)
	else
		local team = store:LocalTeam()
		color = store:TeamColor(if team == 1 then 2 else 1)
	end
	-- (2026-10-21, DeathScreenFinal D9) the card's LOBBY: when it lights up, and whether a leave is possible here at all
	local diedAt = if event ~= nil and type(event.ServerTime) == "number" then event.ServerTime else Workspace:GetServerTimeNow()
	local matchId = if self._sourceKind == "Live" then ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchId) else nil
	return {
		KillerName = killerName,
		WeaponId = if event ~= nil then event.WeaponId else nil,
		SubWeaponId = if event ~= nil then event.SubWeaponId else nil,
		SpecialId = if event ~= nil then event.SpecialId else nil,
		SourceKind = if event ~= nil then event.SourceKind else nil,
		Color = color,
		RespawnAt = if entry ~= nil then entry.RespawnAt else nil,
		ReadyAt = if entry ~= nil then entry.RespawnReadyAt else nil, -- (2026-10-11) the countdown's 0 (RESPAWN NOW)
		DiedAt = diedAt,
		KillerUserId = killerUserId,
		KillerId = if killerName ~= nil then killerId else nil, -- (2026-10-17) the InkShot card's HP bar
		KillerSkin = killerSkin,
		LobbyLockUntil = MatchHud.leaveLock(if event ~= nil then event.SourceKind else nil, diedAt, quitCombatLock(), MatchHud.isMatchServer()),
		LobbyAllowed = QuitModel.request(if matchId ~= nil then matchId else store.Match.MatchId, store.Match.Phase) ~= nil,
		-- (2026-11-14, round 6 item 0) the round's lock end as the server counts it, also on a match server (a queued leave's
		-- retry after "InCombat"; the card's LeaveQueue)
		LeaveLockAt = diedAt + quitCombatLock(),
	}
end

-- (Chat 40) The local character's root (the camera's subject; a respawn brings a new one).
local function localRoot(): BasePart?
	local player = Players.LocalPlayer
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- Where the viewer was splatted: the elimination's position, else the character, else the camera focus.
local function deathSpot(self: MatchHud, event: CombatTypes.EliminationEvent?): Vector3?
	if event ~= nil and typeof(event.Position) == "Vector3" then
		return event.Position
	end
	local localPosition = self._options.LocalPosition
	if localPosition ~= nil then
		local ok, position = pcall(localPosition)
		if ok and typeof(position) == "Vector3" then
			return position
		end
	end
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.Focus.Position else nil
end

--[[
	A splat of the viewer (the record's Alive and the elimination message may arrive in either order: the
	second one refines the first). (Chat 40) A new death hides the HUD (RespawnFlow Dead) and starts the
	death cam on the killer.
]]
local function showDeath(self: MatchHud, event: CombatTypes.EliminationEvent?)
	local store = self._store
	local entry = store:Local()
	local flow = self._respawn
	local fresh = not flow:HidesHud()
	if fresh then
		flow:Died(self._now, entry ~= nil and not entry.Alive)
		self._deadRoot = localRoot()
		self._deathEvent = event
	elseif event ~= nil then
		self._deathEvent = event -- (2026-10-08) the message came after the record (late binding shows it)
	end
	local info = deathInfo(self, event)
	self._deathRespawnAt = info.RespawnAt
	local splatted = self._screens.Splatted
	if splatted ~= nil then
		if not fresh and splatted:IsShowing() then
			splatted:Update(info)
		else
			splatted:Show(info, self._now)
			remember(self, "death:" .. (info.KillerName or "?"))
		end
	end
	if self._sourceKind == "Live" then
		local spot = deathSpot(self, event)
		if spot ~= nil then
			self._deathCam:Start(spot, if event ~= nil then event.KillerId else nil, store.Player.CombatantId)
		end
	end
end

-- (Chat 40) The death is over without a respawn (left the round, results): screen, splatter and camera go.
local function endDeath(self: MatchHud)
	local flow = self._respawn
	if flow:GetPhase() ~= "Idle" then
		flow:Abort()
		remember(self, "deathEnded")
	end
	local splatted = self._screens.Splatted
	if splatted ~= nil and splatted:IsShowing() then
		splatted:Hide()
	end
	self._deathCam:Stop(false)
end

--[[
	(Chat 40) RespawnFlow's swap, under the splatter's cover: the death screen goes at once, the camera cuts
	back to the player, and the match HUD comes back with no transition (it is there when the splats clear).
]]
function MatchHud._swapToRound(self: MatchHud)
	local splatted = self._screens.Splatted
	if splatted ~= nil then
		splatted:Hide(true)
	end
	self._deathCam:Stop(true)
	self._instant[SCREENS.GameplayHUDScreen] = true
	self._instant[SCREENS.CombatTextScreen] = true
	-- (2026-10-11, HUD redesign) the HUD that shows now re-lands once the wipe's reveal starts (RespawnFlow releases the
	-- wipe right after this; MatchHud.revealDelay)
	local redesign = self._redesign
	local wipe = redesign.Wipe
	redesign.SwapAt = self._now
	redesign.RevealDelay = if wipe ~= nil then MatchHud.revealDelay(wipe.Kind, os.clock() - wipe.StartedAt, wipe.Hold) else 0
	redesign.Wipe = nil
	remember(self, "respawn")
end

--[[
	(2026-10-21, DeathScreenFinal D10) RespawnFlow's way out after LOBBY, under the leave's cover: the death screen goes
	at once and the death cam stops with a cut; the lobby (LobbyController) swaps in under the same cover, which then
	opens on it.
]]
function MatchHud._swapToLobby(self: MatchHud)
	local splatted = self._screens.Splatted
	if splatted ~= nil then
		splatted:Hide(true)
	end
	self._deathCam:Stop(true)
	self._redesign.Wipe = nil
	remember(self, "leave:swap")
end

-- (2026-10-08) A death screen bound during a splat (a slow boot) shows that death: the splat came before there
-- was a screen to show it on.
local function catchUpDeath(self: MatchHud)
	local splatted = self._screens.Splatted
	if splatted == nil or splatted:IsShowing() or self._respawn:GetPhase() ~= "Dead" then
		return
	end
	local info = deathInfo(self, self._deathEvent)
	self._deathRespawnAt = info.RespawnAt
	splatted:Show(info, self._now)
	remember(self, "death:late:" .. (info.KillerName or "?"))
end

--[[
	(2026-10-08) Binds the screens whose wait in _bindScreens ran out, once UiScreens has them (a slow client boot
	bound the designer screens ~55 s in, after the death screen's 40 s wait). Called after the first pass and on
	UiScreens.Bound / Ready; a UiScreens that is ready without a screen turns that part of the HUD off.
]]
function MatchHud._bindLate(self: MatchHud)
	local ui = self._options.UiScreens
	local late = self._lateScreens
	if ui == nil or self._destroyed or #late == 0 then
		return
	end
	local okReady, isReady = pcall(function(): any
		return ui:IsReady()
	end)
	local ready = okReady and isReady == true
	local index = 1
	while index <= #late do
		local screen = late[index]
		local ok, found = pcall(function(): any
			return ui:Get(screen.Name)
		end)
		if ok and typeof(found) == "Instance" and found:IsA("ScreenGui") then
			table.remove(late, index)
			screen.Bind(found)
			if screen.Name == SCREENS.SplattedScreen then
				catchUpDeath(self)
			end
		elseif ready then
			table.remove(late, index)
			warn("[MatchHud] " .. screen.Name .. " is not available; that part of the HUD is off")
		else
			index += 1
		end
	end
	if #late == 0 then
		for _, connection in self._lateConnections do
			connection:Disconnect()
		end
		table.clear(self._lateConnections)
	end
end

-- (2026-10-08) The late screens bind on UiScreens.Bound (one screen bound) and Ready (all bound), or now.
function MatchHud._watchLate(self: MatchHud)
	local ui = self._options.UiScreens
	for _, key in { "Bound", "Ready" } do
		local signal = ui[key]
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(self._lateConnections, signal:Connect(function()
				self:_bindLate()
			end))
		end
	end
	self:_bindLate()
	for _, screen in self._lateScreens do
		warn("[MatchHud] " .. screen.Name .. " is not bound yet (UiScreens is still binding); it binds when it appears")
	end
end

local function toastFor(kind: string, payload: { [string]: any }): string?
	local data: { [string]: any } = if type(payload.Data) == "table" then payload.Data else {}
	if kind == "Callout" then
		local id = data.Id
		if id == "Go" then
			return "GO!"
		elseif id == "OneMinuteLeft" then
			return "1 MINUTE LEFT!"
		elseif id == "Overtime" then
			return "OVERTIME!"
		end
		-- (Chat 43) TimesUp / Finish: the round end's callout on the JudgingScreen (RoundEnd), no toast
		return nil
	end
	if kind == "Banner" or kind == "Toast" then
		local text = payload.Text or data.Text
		return if type(text) == "string" and text ~= "" then text else nil
	end
	return nil
end

-- A new match: the feed, the kill bar and the results flags start over (noticed at the message, so the
-- match's first eliminations are not cleared afterwards).
local function noteMatch(self: MatchHud, matchId: string?)
	if matchId == self._matchId then
		return
	end
	self._matchId = matchId
	table.clear(self._errors) -- (2026-11-12, audit client_ui_hud#2) a new match: every screen and hook gets its 5 tries back
	self._feedEvents = { Seen = {}, Version = -1 } -- (2026-10-19, Trythis D15) the new match's specials: first seen, no row
	local gameplay = self._screens.Gameplay
	if gameplay ~= nil then
		gameplay:Reset()
	end
	-- (2026-10-06) the feats, the banner and the time call-outs start over
	self._feats:Reset()
	-- (2026-11-12, audit client_ui_hud#14) and the enemy bars' per-combatant memory (the store drops the old match's leavers)
	local bars = self._screens.EnemyBars
	if bars ~= nil then
		bars:Reset()
	end
	local callouts = self._screens.Callouts
	if callouts ~= nil then
		callouts:Reset()
	end
	-- (2026-10-11, HUD redesign) the old match's motion cue goes (one playing on the shown HUD finishes: it is this show's)
	if self._wanted[SCREENS.GameplayHUDScreen] ~= true then
		clearMotion(self)
	end
	remember(self, "match:" .. tostring(matchId))
end

function MatchHud._onEvent(self: MatchHud, name: string, payload: any, extra: any)
	local store = self._store
	local screens = self._screens
	local localId = store.Player.CombatantId
	local now = self._now
	-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/CHANGES.md) every event also reaches the HUD
	-- binder (GameplayHUDNew:OnEvent -> Final: everyone's streaks, flag lines, the top 10's sprays); others ignore it
	local hudEvents = screens.GameplayNew :: any
	if hudEvents ~= nil and type(hudEvents.OnEvent) == "function" then
		local okEvent, errEvent = pcall(hudEvents.OnEvent, hudEvents, name, payload, now, extra)
		if not okEvent then
			warn("[MatchHud] GameplayNew:OnEvent " .. tostring(name) .. ": " .. tostring(errEvent))
		end
	end
	if name == "MatchStateChanged" then
		noteMatch(self, store.Match.MatchId)
	elseif name == "CombatFeedback" then
		local feedback = payload :: NetTypes.CombatFeedback
		local damage = if type(feedback.Damage) == "number" then feedback.Damage else feedback.Amount
		local world = if typeof(feedback.Position) == "Vector3" then feedback.Position else nil
		-- (2026-10-06) the viewer's hit shows the victim's health bar at once
		if screens.EnemyBars ~= nil and type(feedback.VictimId) == "number" then
			screens.EnemyBars:OnHit(feedback.VictimId, now)
		end
		if screens.CombatText ~= nil then
			-- (2026-10-07, Gameplay Polishing) one number per enemy: white body hits, gold head hits, red on the splat
			screens.CombatText:OnHit(feedback.VictimId, damage, feedback.Zone, world, feedback.Blocked == true, feedback.Killed == true, now)
		end
		-- (2026-10-11, HUD redesign) a confirmed hit on someone else pops the reticle at full speed (heavy: a head hit,
		-- or a big one: MatchHud.heavyHit)
		if feedback.Blocked ~= true and feedback.VictimId ~= localId then
			hudFeedback(self, "OnHit", now, MatchHud.heavyHit(feedback.Zone, damage))
		end
	elseif name == "CombatantEliminated" then
		local event = payload :: CombatTypes.EliminationEvent
		if screens.Gameplay ~= nil then
			screens.Gameplay:OnElimination(event, now)
		end
		if localId ~= nil and event.VictimId == localId then
			self._lastDeath = { Event = event, At = now }
			showDeath(self, event)
		end
		remember(self, string.format("kill:%s>%s%s", tostring(event.KillerId), tostring(event.VictimId), if event.Headshot then ":HS" else ""))
		-- (2026-10-11, HUD redesign) the viewer's splat flashes the reticle at full speed
		if localId ~= nil and event.KillerId == localId and event.VictimId ~= localId then
			hudFeedback(self, "OnSplat", now)
		end
		-- (2026-10-06) the viewer's feats (Double Splat, Revenge, …) on the kill banner
		local lines = self._feats:OnElimination(event :: any, localId, now)
		local callouts = screens.Callouts
		-- (2026-10-21, FinalGameplayHUD D10) on the Final HUD the announcement plate shows the streak: no "Splat Streak xN"
		local finalHud = self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final"
		-- (2026-11-13, audit client_ui_hud#13) on a live HUD the server's SplatPayout decides the first splat and the streak:
		-- the client's lines meet it (meetSplat)
		local paid = serverPays(self)
		local held: { any } = {}
		for _, line in lines do
			if paid and (line.Kind == "First" or line.Kind == "Streak") then
				table.insert(held, line)
				continue
			end
			if callouts ~= nil and not (finalHud and line.Kind == "Streak") then
				callouts:Banner(line.Text, line.Kind, now)
			end
			remember(self, "feat:" .. line.Text)
		end
		if paid and localId ~= nil and event.KillerId == localId and event.VictimId ~= localId then
			meetSplat(self, splatKey(event.VictimId, event.ServerTime), nil, held, now)
		end
		-- (2026-10-07, Gameplay Polishing) the points feed: the coins the viewer's splat earns (KillRewards, what the
		-- match payout adds): the splat, a head-hit finish, the splat that makes the streak Dominating
		-- (2026-10-16, GameplayHUDNew D12) the same coins on the HUD's own coin feed (screens.GameplayNew:OnReward)
		local coinFeed = screens.GameplayNew :: any
		local hasCoinFeed = coinFeed ~= nil and type(coinFeed.OnReward) == "function"
		if paid then
			-- (2026-11-13, audit client_ui_hud#13) the coins come with the server's SplatPayout (below)
		elseif localId ~= nil and event.KillerId == localId and event.VictimId ~= localId and (screens.CombatText ~= nil or hasCoinFeed) then
			local victimName = if type(event.VictimName) == "string" and event.VictimName ~= "" then event.VictimName else store:Name(event.VictimId)
			local reward = KillRewards.forSplat(event.Headshot == true, self._feats:Streak(localId), store.Match.ModeId)
			-- (2026-10-11, points feed E1) the splash in the victim's ink
			if screens.CombatText ~= nil then
				screens.CombatText:OnKill(event.VictimId, victimName, reward, now, store:InkColor(event.VictimId))
			end
			if hasCoinFeed then
				coinFeed:OnReward(reward.Lines, now)
			end
			remember(self, string.format("coins:+%d", reward.Total))
		elseif KillRewards.isAssist(event, localId) and (screens.CombatText ~= nil or hasCoinFeed) then
			-- (2026-10-08, user request: coins for "Assisting") the viewer helped with someone else's splat: the feed
			-- shows the assist's coins (KillRewards.forAssist, what the payout adds per Assists stat)
			local reward = KillRewards.forAssist(store.Match.ModeId)
			if screens.CombatText ~= nil then
				screens.CombatText:OnAssist(event.VictimId, reward, now, store:InkColor(event.VictimId))
			end
			if hasCoinFeed then
				coinFeed:OnReward(reward.Lines, now)
			end
			remember(self, string.format("coins:+%d assist", reward.Total))
		end
	elseif name == "SplatPayout" then
		-- (2026-11-13, audit client_ui_hud#13) the server's payout of one splat to this player (Role "Killer", or "Assist"
		-- for each assister): the points feed, the coin feed and the killer's First Splat / streak banners, on a live HUD
		local payout = payload :: any
		if serverPays(self) and localId ~= nil and (payout.Role == "Killer" or payout.Role == "Assist") then
			local victimId = payout.VictimId :: number
			local reward = MatchHud.payoutReward(payout)
			local coinFeed = screens.GameplayNew :: any
			local hasCoinFeed = coinFeed ~= nil and type(coinFeed.OnReward) == "function"
			local ink = store:InkColor(victimId)
			if payout.Role == "Killer" then
				-- the banners when the elimination's half meets this one (either order)
				meetSplat(self, splatKey(victimId, payout.ServerTime), payout, nil, now)
				if screens.CombatText ~= nil then
					screens.CombatText:OnKill(victimId, store:Name(victimId), reward, now, ink)
				end
				if hasCoinFeed then
					coinFeed:OnReward(reward.Lines, now)
				end
				remember(self, string.format("coins:+%d", reward.Total))
			else
				if screens.CombatText ~= nil then
					screens.CombatText:OnAssist(victimId, reward, now, ink)
				end
				if hasCoinFeed then
					coinFeed:OnReward(reward.Lines, now)
				end
				remember(self, string.format("coins:+%d assist", reward.Total))
			end
		end
	elseif name == "MatchScoreUpdated" then
		-- (2026-10-10, user request) no "+Np" pop by the crosshair when the viewer's score grows (a splat showed "+1p"
		-- next to the enemy): the points feed at the side (CombatText OnKill / OnAssist) is the only "+..." shown.
		-- The team scores still reach the store through Bindings.
	elseif name == "DamageTaken" then
		-- (Chat 38) a damage-direction arc toward the source: the attacker's live position, else the hit's
		local taken = payload :: NetTypes.DamageTaken
		local arcs = screens.Arcs
		local attacker: number? = if type(taken.AttackerId) == "number" and taken.AttackerId ~= localId then taken.AttackerId else nil
		local source: Vector3? = nil
		local locate = self._options.Locate
		if attacker ~= nil and locate ~= nil and self._sourceKind == "Live" then
			local ok, position = pcall(locate, attacker)
			source = if ok and typeof(position) == "Vector3" then position else nil
		end
		if source == nil and typeof(taken.SourcePosition) == "Vector3" then
			source = taken.SourcePosition
		end
		if arcs ~= nil and source ~= nil and taken.Amount > 0 then
			local color = if attacker ~= nil then store:InkColor(attacker) else ARC_COLOR
			arcs:OnDamage(attacker, source :: Vector3, color, taken.Amount, now)
			remember(self, string.format("hurt:%s:%d", tostring(attacker), math.floor(taken.Amount + 0.5)))
		end
		-- (2026-10-16, GameplayHUDNew D26) the enemy-ink goo splashes in on the edge facing the shooter (GameplayScreen)
		local gameplay = screens.Gameplay
		if gameplay ~= nil and source ~= nil and taken.Amount > 0 and type((gameplay :: any).OnDamaged) == "function" then
			local ok, err = pcall((gameplay :: any).OnDamaged, gameplay, attacker, source :: Vector3, taken.Amount, now)
			if not ok then
				warn("[MatchHud] GameplayScreen:OnDamaged error: " .. tostring(err))
			end
		end
	elseif name == "MatchResults" then
		remember(self, "results:" .. tostring(payload.MatchId))
		self._roundEnd:NoteResults() -- (Chat 43) a reward already in the store is a previous round's
	elseif name == "RotationStateChanged" then
		remember(self, "rotation:" .. tostring(payload.Phase))
	elseif name == "Notify" then
		-- (2026-10-11) MatchService's answer to the Lobby row's RequestLeaveMatch
		local reply = QuitModel.parseReply(payload)
		if reply ~= nil then
			local leave = self._lobbyLeave
			local waiting = leave.Stage == "Sending"
			leave:Reply(reply, now)
			if waiting and leave.Stage == "Refused" then
				UiFx.PlaySound(UiFx.Sounds.Error)
			end
			remember(self, "lobby:" .. (if reply.Ok then "left" else tostring(reply.Reason)))
			return
		end
		local data = if type(payload.Data) == "table" then payload.Data else {}
		-- (2026-10-22, map voting B11 / D19) the server's answer to RequestMapVote (Bindings put it in the store: `extra`)
		if payload.Kind == "MapVote" then
			self:_voteAnswer(if type(extra) == "table" then extra else data)
			return
		end
		if payload.Kind == "Callout" and (data.Id == "TimesUp" or data.Id == "Finish") then
			-- (Chat 43) the round's end: the callout stage starts with the message that plays the sting
			self:_beginEnding(if data.Id == "Finish" then "Finish" else "TimesUp")
		end
		local callouts = screens.Callouts
		if payload.Kind == "Callout" and data.Id == "OneMinuteLeft" and callouts ~= nil and callouts:HasCallout() then
			-- (2026-10-06) the designer's "1 Minute Left!" call-out (once: the timer may have shown it already)
			callouts:TimeCallout(60, now)
			remember(self, "callout:60")
			return
		end
		-- (2026-10-19, Trythis D15) a CTF flag banner is an event row too (strip feeds only); the call-out below stays
		if payload.Kind == "Banner" and type(data.Id) == "string" and string.sub(data.Id, 1, 4) == "Flag" then
			local added = MatchHud._gameplayCall(self, "OnFeedEvent", {
				Kind = "Flag",
				Id = data.Id,
				CombatantId = tonumber(data.CombatantId),
				TeamId = tonumber(data.TeamId),
				FlagTeamId = tonumber(data.FlagTeamId),
			}, now)
			if added == true then
				remember(self, "event:" .. data.Id)
			end
		end
		-- (2026-10-21, FinalGameplayHUD N9) on the Final HUD a flag event is a line on the announcement plate (OnEvent,
		-- above): no TeamCallout and no toast. (2026-10-28, old HUD cleanup stage 4) the HUDNew / Trythis call-out ("<Ink>
		-- Took Your Flag!" in that team's ink: GameplayHUDNew.flagLine, D20) is gone: other templates show the banner's toast
		if payload.Kind == "Banner" and type(data.Id) == "string" and string.sub(data.Id, 1, 4) == "Flag" and self._redesign.Gui ~= nil and (self._redesign.Gui :: Instance):GetAttribute("Design") == "Final" then
			remember(self, "flag:" .. tostring(data.Id))
			return
		end
		local text = toastFor(payload.Kind, payload)
		if text ~= nil then
			self:ShowCallout("Toast", { Text = text })
		end
	end
end

-- (Chat 43) The end callout of the current match starts now (the TimesUp / Finish callout, or the first
-- frame of MatchPhase Ended when the phase came first).
function MatchHud._beginEnding(self: MatchHud, kind: ("TimesUp" | "Finish")?)
	local matchId = self._store.Match.MatchId
	if self._endingMatch ~= matchId or self._endingAt == nil then
		self._endingMatch = matchId
		self._endingAt = os.clock()
		remember(self, "ending:" .. (kind or "phase"))
	end
	if kind ~= nil then
		self._roundEnd:BeginEnding(kind, matchId)
	end
end

------------------------------------------------------------------------------------------------
-- Visibility policy and the frame loop
------------------------------------------------------------------------------------------------

-- The viewer takes part in the running round.
function MatchHud.isDeployed(store: Store): boolean
	local entry = store:Local()
	local deployed = store.Player.Deployed
	if deployed ~= nil then
		return deployed and entry ~= nil
	end
	local phase = store.Match.Phase
	return entry ~= nil and entry.TeamId > 0 and phase ~= nil and LIVE_PHASES[phase] == true
end

-- (Chat 43) `closedVote`: true = the viewer closed the current vote's panel (X); a number (older callers) =
-- closed for the vote with that EndsAt.
export type ClosedVote = boolean | number

-- (allowed, showResults, showVote): the round HUD may show at all (menus closed, deployed in a running
-- round, no results / vote), the results, the vote.
local function layers(store: Store, visible: boolean, dismissedResults: string?, closedVote: ClosedVote?): (boolean, boolean, boolean)
	local rotation = store.Rotation
	local rotationPhase = if rotation ~= nil then rotation.Phase else nil
	local phase = store.Match.Phase
	local results = store.Results
	local resultsPhase = if rotationPhase ~= nil then rotationPhase == "Results" else phase == "Results"
	-- (Chat 43) only this round's results: a previous round's never show again (two rounds in a row)
	local current = results ~= nil and (store.Match.MatchId == nil or results.MatchId == store.Match.MatchId)
	local showResults = results ~= nil and current and resultsPhase and dismissedResults ~= results.MatchId
	local vote = if rotation ~= nil then rotation.Vote else nil
	local closed = closedVote == true or (type(closedVote) == "number" and vote ~= nil and closedVote == vote.EndsAt)
	local showVote = vote ~= nil and (rotationPhase == "Voting" or rotationPhase == "Loading") and not closed
	local inRound = MatchHud.isDeployed(store)
		and (rotationPhase == nil or rotationPhase == "Round")
		and (phase == nil or LIVE_PHASES[phase] == true)
	return visible and inRound and not showResults and not showVote, showResults, showVote
end

-- (Chat 43) The results and the vote layers alone: (showResults, showVote).
function MatchHud.resultsLayers(store: Store, dismissedResults: string?, closedVote: ClosedVote?): (boolean, boolean)
	local _, showResults, showVote = layers(store, true, dismissedResults, closedVote)
	return showResults, showVote
end

-- (Chat 40) The round HUD may show at all (the death screen follows it; menus hide both).
function MatchHud.hudAllowed(store: Store, visible: boolean, dismissedResults: string?, closedVote: ClosedVote?): boolean
	return (layers(store, visible, dismissedResults, closedVote))
end

--[[
	(Chat 43) The end callout may show: the round ended (MatchPhase Ended, or Results while the rotation has
	not switched to its Results yet) at most ENDING_MAX seconds ago (`age`, since the callout), in a rotation
	round or without a rotation.
]]
function MatchHud.endingWanted(store: Store, age: number?): boolean
	if age == nil or age > ENDING_MAX then
		return false
	end
	local phase = store.Match.Phase
	if phase ~= "Ended" and phase ~= "Results" then
		return false
	end
	local rotation = store.Rotation
	local rotationPhase = if rotation ~= nil then rotation.Phase else nil
	return rotationPhase == nil or rotationPhase == "Round"
end

--[[
	Which designer screens should show now (pure policy over the store; `mapHeld` = the Map action).
	(Chat 40) `splatted`: the death screen is up (RespawnFlow until the swap) — the GameplayHUDScreen and the
	CombatTextScreen hide, only the death screen shows (the stage map can still be held open).
	(Chat 43) `roundEnd`: what the round-end sequence shows (RoundEnd:Step): the JudgingScreen (the end
	callout, the judge) and when the results board is up; without it the results show as soon as they may.
	(2026-10-10) `boardHeld`: Tab is held: the leaderboard shows wherever the round HUD may (also splatted), but not
	over the open stage map.
]]
function MatchHud.wanted(
	store: Store,
	visible: boolean,
	mapHeld: boolean,
	dismissedResults: string?,
	closedVote: ClosedVote?,
	splatted: boolean?,
	roundEnd: RoundEnd.Wants?,
	boardHeld: boolean?
): { [string]: boolean }
	local allowed, showResults, showVote = layers(store, visible, dismissedResults, closedVote)
	local hud = allowed and splatted ~= true
	local board = if roundEnd ~= nil then roundEnd.Board else true
	local wanted = {
		[SCREENS.GameplayHUDScreen] = hud,
		[SCREENS.CombatTextScreen] = hud,
		[SCREENS.StageMapScreen] = allowed and mapHeld,
		[SCREENS.JudgingScreen] = roundEnd ~= nil and roundEnd.Judge and not showVote,
		[SCREENS.ResultsScreen] = board and showResults and not showVote,
		[SCREENS.MapVotingScreen] = showVote,
	}
	-- (match end build, 2026-10-09) the show's screens, as RoundEnd wants them while the results show
	local inResults = showResults and not showVote
	local keys: { [string]: string } = { MVPWinnerScreen = "Mvp", JudgingMeterScreen = "Meter", Top5PlayersScreen = "Top5" }
	for key, want in keys do
		local name = (SCREENS :: any)[key]
		if type(name) == "string" then
			wanted[name] = inResults and roundEnd ~= nil and (roundEnd :: any)[want] == true
		end
	end
	if BOARD_SCREEN ~= nil then
		wanted[BOARD_SCREEN :: string] = allowed and boardHeld == true and not mapHeld
	end
	return wanted
end

-- (2026-10-11, points feed E2) whether the viewer aims: the weapon in hand is zoomed
local function viewerZoomed(self: MatchHud): boolean
	local weapon = self._options.Weapon
	if weapon == nil or type(weapon.GetWeapon) ~= "function" then
		return false
	end
	local ok, current = pcall(weapon.GetWeapon, weapon)
	if not ok or current == nil or type(current.IsZoomed) ~= "function" then
		return false
	end
	local zoomedOk, zoomed = pcall(current.IsZoomed, current)
	return zoomedOk and zoomed == true
end

function MatchHud._readDevice(self: MatchHud): Device
	local override: Device? = self._deviceOverride
	if override ~= nil then
		return override
	end
	local input = self._options.Input
	if input ~= nil and type(input.GetDevice) == "function" then
		local ok, device = pcall(input.GetDevice, input)
		if ok and (device == "KeyboardMouse" or device == "Gamepad" or device == "Touch") then
			return device :: Device
		end
	end
	return "KeyboardMouse"
end

local function mapHeld(self: MatchHud): boolean
	if self._sourceKind ~= "Live" then
		return self._previewMap
	end
	local input = self._options.Input
	if input ~= nil and type(input.IsDown) == "function" then
		local ok, down = pcall(input.IsDown, input, "Map")
		return ok and down == true
	end
	return false
end

--[[
	(2026-10-10, user request: "To open this click Tab"; hold to show, keyboard only for now) Tab is read straight from
	UserInputService, like the admin bar's "\": a keyboard-only InputConfig action breaks the Glyphs and
	CrossPlatform/Coverage specs (every action needs a pad and a touch input). Not while a TextBox has focus (Roblox
	chat, the admin bar's own Tab completion). A "Scoreboard" action bound later in InputConfig takes over.
	(2026-10-15, key rebinding) The key is Shared/Input/KeyBinds' "Leaderboard" (Tab unless rebound).
]]
-- (2026-11-18, NewInkShot Settings: TOGGLE MATCH INFO) The Match Info key is down: the "Scoreboard" input action once
-- InputConfig binds one, else KeyBinds' "Leaderboard" (Tab unless rebound; never while a TextBox has focus).
local function boardKeyDown(self: MatchHud): boolean
	if KeyHints.isBound("Scoreboard") then
		local input = self._options.Input
		if input ~= nil and type(input.IsDown) == "function" then
			local ok, down = pcall(input.IsDown, input, "Scoreboard")
			return ok and down == true
		end
		return false
	end
	return KeyBinds.IsHeld("Leaderboard") and UserInputService:GetFocusedTextBox() == nil
end

--[[
	(2026-11-18, NewInkShot Settings: TOGGLE MATCH INFO; reference/settings_newinkshot/build/systems/CHANGES.md) One frame
	of the board's key, pure: `toggles` = the player's ToggleMatchInfo, `down` / `wasDown` = the key now and the frame
	before, `latched` = the key's latch so far. Off (the default): no latch, the board shows while the key is held, as
	before. On: each press flips the latch and the board shows while it is set. Returns (latch, shown by the key).
]]
function MatchHud.boardKeyStep(toggles: boolean, down: boolean, wasDown: boolean, latched: boolean): (boolean, boolean)
	if not toggles then
		return false, down
	end
	if down and not wasDown then
		latched = not latched
	end
	return latched, latched
end

local function boardHeld(self: MatchHud): boolean
	if self._sourceKind ~= "Live" then
		return self._previewBoard or (self :: any)._boardToggled == true
	end
	-- (2026-11-18) the key: held (as before) or, with TOGGLE MATCH INFO on, a press latches the board open / closed. The
	-- latch is the key's own (a splat clears the click toggle below, not this one); it clears while the round HUD may not
	-- show (the last frame's _hudAllowed: results, the vote, the lobby, a menu).
	local state = self :: any
	local down = boardKeyDown(self)
	local toggles = SettingsReaders ~= nil and SettingsReaders.flag("ToggleMatchInfo", false) == true
	local carried = state._boardKeyLatch == true and self._hudAllowed == true
	local latched, keyShown = MatchHud.boardKeyStep(toggles, down, state._boardKeyWas == true, carried)
	state._boardKeyWas = down
	state._boardKeyLatch = latched
	-- (2026-10-14, GameplayNew) a click on Score-Board / the touch BOARD button toggles the board open
	if state._boardToggled then
		return true
	end
	return keyShown
end

--[[
	(2026-10-07, user request) The death screen steps aside while the stage map is open (INKWAVE's map hides its
	splat screen; the map shows the respawn countdown instead) and comes back when it closes. Given whether the death
	screen asked to show (its SetShown), whether the map hides it now and whether the map is open: what to do ("Hide",
	"Show" or nil) and whether the map hides it afterwards. Pure.
]]
function MatchHud.splatGate(asked: boolean, hiddenByMap: boolean, mapOpen: boolean): (string?, boolean)
	if not asked then
		return nil, false
	end
	if mapOpen and not hiddenByMap then
		return "Hide", true
	elseif not mapOpen and hiddenByMap then
		return "Show", false
	end
	return nil, hiddenByMap
end

export type MotionCue = "Intro" | "Reland"

--[[
	(2026-10-11, HUD redesign) The motion cue when the gameplay HUD's wanted state goes from `wasShown` to `shown` (pure):
	only with a Redesign screen and only as it appears. Right after the respawn's swap (`swapped`, or RespawnFlow's phase
	`respawnPhase` "Clearing": the HUD comes back under the respawn wipe) it is "Reland" (the player's own parts land
	again); any other appearance (a deploy from the lobby, a match starting, back from the results or the map vote) is
	"Intro" (the match-start assembly). The stage map and the Tab leaderboard never hide the gameplay HUD
	(MatchHud.wanted), so they never reach here.
]]
function MatchHud.motionCue(wasShown: boolean, shown: boolean, respawnPhase: string?, redesign: boolean?, swapped: boolean?): MotionCue?
	if redesign ~= true or wasShown or not shown then
		return nil
	end
	if swapped == true or respawnPhase == "Clearing" then
		return "Reland"
	end
	return "Intro"
end

-- (2026-10-11, HUD redesign) What covers the screen (pure): "Clear" (no transition plays), "Revealing" (it opens:
-- SplatWipe's hole shows) or "Covered".
function MatchHud.coverState(playing: boolean, revealing: boolean): string
	if not playing then
		return "Clear"
	end
	return if revealing then "Revealing" else "Covered"
end

--[[
	(2026-10-11, HUD redesign) When an intro starts (pure; MatchHud clock), nil = not yet: under a cover that is still
	closed it waits; while the cover opens it starts at once; with nothing over the screen it starts REDESIGN.ShowDelay
	after the show (UiScreens' fade is over by then), or at once when it was `waiting` for a cover that has gone.
]]
function MatchHud.introStart(cover: string, now: number, waiting: boolean?): number?
	if cover == "Covered" then
		return nil
	elseif cover == "Revealing" or waiting == true then
		return now
	end
	return now + REDESIGN.ShowDelay
end

--[[
	(2026-10-11, HUD redesign) Seconds from the respawn's swap until its wipe's reveal starts (pure). RespawnFlow releases
	the wipe right after the swap; each wipe opens at max(release, covered + Hold): SplatWipe covered at coverTime(),
	GooWipe at Close, the ink splatter (UiScreens:PlaySplatter, five splats) at its timeline's InEnd. `elapsed` = s the
	wipe has played, `hold` = the Hold it was given (nil: its default). No wipe (`kind` nil): at once.
]]
function MatchHud.revealDelay(kind: string?, elapsed: number, hold: number?): number
	local covered: number
	local defaultHold: number
	if kind == "Splat" then
		covered, defaultHold = SplatWipe.coverTime(), SplatWipe.Hold
	elseif kind == "Goo" then
		covered, defaultHold = GooWipe.Close, GooWipe.Hold
	elseif kind == "Splatter" then
		local timing = InkSplatter.Timeline.Defaults
		covered, defaultHold = 4 * timing.Stagger + timing.SplatIn, timing.Hold
	else
		return 0
	end
	return math.max(0, covered + (hold or defaultHold) - elapsed)
end

-- (2026-10-11, HUD redesign) The re-land's start (pure): the reveal (the swap at `swapAt` + `revealDelay`), never in
-- the past of a show that came later.
function MatchHud.relandAt(swapAt: number, revealDelay: number, now: number): number
	return math.max(now, swapAt + revealDelay)
end

-- (2026-10-07) Fades the death screen out as the stage map opens and back in as it closes (MatchHud.splatGate).
local function stepSplatGate(self: MatchHud, mapOpen: boolean)
	if mapOpen == self._splatMapOpen then
		return
	end
	self._splatMapOpen = mapOpen
	local ui = self._options.UiScreens
	if ui == nil then
		return
	end
	local action, hidden = MatchHud.splatGate(self._splatWanted, self._splatMapHidden, mapOpen)
	self._splatMapHidden = hidden
	if action == "Hide" then
		ui:Hide(SCREENS.SplattedScreen, { Transition = "Fade", Sound = false })
	elseif action == "Show" then
		ui:Show(SCREENS.SplattedScreen, { Transition = "Fade", Sound = false })
	end
end

local function applyScreens(self: MatchHud, wanted: { [string]: boolean })
	local ui = self._options.UiScreens
	local instant = self._instant
	for name, want in wanted do
		local before = self._wanted[name] == true
		if want ~= before then
			self._wanted[name] = want
			if ui ~= nil then
				if want then
					local select: GuiObject? = nil
					local voting = self._screens.Voting
					if name == SCREENS.MapVotingScreen and voting ~= nil then
						select = voting:GetDefaultSelection()
					end
					if ROUND_END_SCREENS[name] then
						-- (Chat 43) RoundEnd animates every part (and plays the sounds) itself
						ui:Show(name, { Transition = "None", Sound = false })
					else
						-- (Chat 40) the HUD after a respawn: at once, under the splatter's cover
						ui:Show(name, { Select = select, Transition = if instant[name] then "None" else nil })
					end
				else
					ui:Hide(name)
				end
			end
			remember(self, (if want then "show:" else "hide:") .. name .. (if want and instant[name] then ":instant" else ""))
		end
	end
	table.clear(instant)
end

-- (Chat 40) The respawned character is in the world (the camera can follow it).
local function characterReady(self: MatchHud): boolean
	local root = localRoot()
	return root ~= nil and root ~= self._deadRoot and root:IsDescendantOf(Workspace)
end

local function stepDeath(self: MatchHud, serverNow: number)
	local store = self._store
	local splatted = self._screens.Splatted
	local entry = store:Local()
	local id = store.Player.CombatantId
	if id ~= self._localId then
		self._localId = id
		self._localAlive = nil
	end
	-- (Chat 40) a death only counts in a live match phase: a reset's re-spawn or the map change at the end
	-- (Results / Resetting / Lobby) also turns the record dead for a moment, which is no splat
	local matchPhase = store.Match.Phase
	local livePhase = matchPhase == nil or LIVE_PHASES[matchPhase] == true
	if entry == nil or not MatchHud.isDeployed(store) or not livePhase then
		if livePhase and self._respawn:IsLeaving() then
			-- (2026-10-21, DeathScreenFinal D10) out of the round under the leave's cover: the lobby swaps in once it covers
			self._respawn:Step({
				Now = self._now,
				ServerNow = serverNow,
				Alive = false,
				RespawnAt = nil,
				LivePhase = false,
				CharacterReady = false,
				Left = true,
			})
			return
		end
		endDeath(self)
		self._localAlive = nil
		return
	end
	local alive = entry.Alive
	local was = self._localAlive
	self._localAlive = alive
	if was == true and not alive then
		local arcs = self._screens.Arcs
		if arcs ~= nil then
			arcs:Clear() -- (Chat 38) a new life starts without old arcs
		end
		local recent = self._lastDeath
		local event = if recent ~= nil and self._now - recent.At < DEATH_EVENT_WINDOW then recent.Event else nil
		showDeath(self, event)
	elseif not alive and splatted ~= nil and splatted:IsShowing() and entry.RespawnAt ~= self._deathRespawnAt then
		-- keep the respawn time current (RespawnAt may arrive after Alive)
		self._deathRespawnAt = entry.RespawnAt
		local recent = self._lastDeath
		splatted:Update(deathInfo(self, if recent ~= nil then recent.Event else nil))
	end
	-- (Chat 40) the death cam keeps its target, the respawn flow moves on (cover, swap, clear)
	local flow = self._respawn
	if flow:GetPhase() == "Idle" then
		return
	end
	self._deathCam:Step(store, self._now)
	flow:Step({
		Now = self._now,
		ServerNow = serverNow,
		Alive = alive,
		RespawnAt = entry.RespawnAt,
		LivePhase = matchPhase == nil or matchPhase == "Playing" or matchPhase == "FinalPhase",
		CharacterReady = self._sourceKind ~= "Live" or characterReady(self),
		-- (2026-10-21, DeathScreenFinal) the leave's answer (RespawnFlow "Leave"): no request out and no Ok = refused
		LeaveRefused = self._lobbyLeave.Stage ~= "Sending" and self._lobbyLeave.Stage ~= "Left",
		-- (2026-11-14, round 6 item 0) the card holds the respawn while a leave is queued or out (its LeaveQueue): the timer's
		-- cover waits, so the press is not lost under it
		HoldTimer = splatted ~= nil and type((splatted :: any).HoldsRespawn) == "function" and (splatted :: any):HoldsRespawn(),
	})
end

local function stepScreen(self: MatchHud, name: string, body: () -> ())
	local errors = self._errors[name] or 0
	if errors >= 5 then
		return
	end
	-- (2026-11-12, audit client_ui_hud#1) the body itself: no wrapper closure per call (about 13 screens a frame)
	local ok, err = pcall(body)
	if not ok then
		self._errors[name] = errors + 1
		warn(string.format("[MatchHud] %s error: %s", name, tostring(err)))
	end
end

--[[
	(2026-10-11, HUD redesign) What the transition layer shows now: (playing, revealing). playing = a SplatWipe, GooWipe
	or ink splatter is up on the InkSplatterScreen (the lobby deploy's, or a respawn's); revealing = SplatWipe's hole is
	open (its reveal is the only time it draws Screen.SplatWipe.Hole). GooWipe and the splatter show no reveal: they
	count as covering until they are done.
]]
local function readCover(self: MatchHud): (boolean, boolean)
	local splat = SplatWipe.IsPlaying()
	if not splat and not GooWipe.IsPlaying() and not InkSplatter.IsPlaying() then
		return false, false
	end
	if not splat then
		return true, false
	end
	local gui = respawnWipeScreen(self._options.UiScreens)
	if gui == nil or not gui.Enabled then
		return true, false
	end
	local root = gui:FindFirstChild("Screen")
	local wipe = if root ~= nil then root:FindFirstChild("SplatWipe") else nil
	local hole = if wipe ~= nil then wipe:FindFirstChild("Hole") else nil
	if wipe == nil or hole == nil or not wipe:IsA("GuiObject") or not hole:IsA("GuiObject") then
		return true, false
	end
	return true, (wipe :: GuiObject).Visible and (hole :: GuiObject).Visible
end

local function noteCue(self: MatchHud, cue: string, at: number)
	local state = self._redesign
	state.Cue = cue
	state.CueAt = at
	remember(self, "motion:" .. cue)
end

--[[
	(2026-10-11, HUD redesign) Once a frame, after the screens were applied (before the screens step, so a part that must
	wait is hidden from its first frame): the gameplay HUD appearing cues HudMotion (MatchHud.motionCue); an intro under
	a closed cover waits for it to open (MatchHud.introStart; until REDESIGN.CoverWait at the latest: the provisional
	Intro keeps every part hidden until then); the key caps follow their keys while the redesigned HUD shows.
]]
local function stepRedesign(self: MatchHud, wasShown: boolean, shown: boolean, device: Device)
	local state = self._redesign
	local now = self._now
	local keycaps = state.Keycaps
	if not redesignOn(self) then
		-- today's HUD (or Redesign turned off): no cue may keep a part waiting, no cap stays down
		if state.IntroWait ~= nil or self._motion:Busy(now) then
			clearMotion(self)
		end
		if keycaps ~= nil then
			keycaps:Rest()
		end
		return
	end
	local swapAt = state.SwapAt
	local swapped = swapAt ~= nil and now - swapAt <= REDESIGN.SwapWindow
	local cue = MatchHud.motionCue(wasShown, shown, self._respawn:GetPhase(), true, swapped)
	if cue == "Reland" then
		local at = MatchHud.relandAt(if swapAt ~= nil then swapAt else now, state.RevealDelay, now)
		self._motion:Reland(at)
		state.SwapAt = nil
		state.IntroWait = nil
		noteCue(self, "Reland", at)
	elseif cue == "Intro" then
		local playing, revealing = readCover(self)
		local at = MatchHud.introStart(MatchHud.coverState(playing, revealing), now, false)
		if at ~= nil then
			state.IntroWait = nil
			self._motion:Intro(at)
			noteCue(self, "Intro", at)
		else
			-- under the deploy's cover: every part hidden until it opens (CoverWait at the latest)
			local latest = now + REDESIGN.CoverWait
			state.IntroWait = latest
			self._motion:Intro(latest)
			noteCue(self, "Intro:Covered", latest)
		end
	elseif state.IntroWait ~= nil then
		local latest = state.IntroWait :: number
		if not shown or now >= latest then
			state.IntroWait = nil -- hidden again (a new show cues afresh), or it started on its own
		else
			local playing, revealing = readCover(self)
			local at = MatchHud.introStart(MatchHud.coverState(playing, revealing), now, true)
			if at ~= nil then
				state.IntroWait = nil
				self._motion:Intro(at)
				noteCue(self, "Intro:Uncovered", at)
			end
		end
	end
	if keycaps ~= nil then
		if shown then
			keycaps:Step(now, device)
		else
			keycaps:Rest()
		end
	end
end

function MatchHud.Step(self: MatchHud, rawDt: number)
	if self._destroyed or self._frozen then
		return
	end
	local realDt = if rawDt == rawDt then math.max(0, rawDt) else 0
	local dt = math.min(realDt, 0.25)
	self._now += dt
	local store = self._store
	noteMatch(self, store.Match.MatchId)
	flushSplats(self, self._now) -- (2026-11-13, audit client_ui_hud#13) a splat half left alone
	-- (2026-10-21, FinalGameplayHUD playtest) a match server runs no rotation (RotationService is off there), so a
	-- rotation state this client kept from the lobby (Studio's matchmaking trip keeps the same client; its last phase was
	-- "Loading") must not gate the round HUD, the clock or the vote: the HUD never showed after a join without this
	-- (2026-10-22, map voting D1) except the match server's own vote (MatchVote, Source "Match"): MatchHud.keepsRotation
	local matchServer = MatchHud.isMatchServer()
	if store.Rotation ~= nil and not MatchHud.keepsRotation(store, matchServer) then
		store.Rotation = nil
		store.RotationAt = nil
		store.Version += 1
		remember(self, "rotation:cleared:MatchServer")
	end
	-- (2026-10-22, map voting D4) a lobby viewer is not pulled into the round end (MatchHud.lobbyViewer)
	local lobbyViewer = MatchHud.lobbyViewer(store, matchServer)
	-- (Chat 43) a vote is one cycle from Voting to the next round (an early lock moving EndsAt is the same
	-- vote): a new one resets the screen and forgets an X of the last one
	local rotation = store.Rotation
	local vote = if rotation ~= nil then rotation.Vote else nil
	local inVote = vote ~= nil and rotation ~= nil and (rotation.Phase == "Voting" or rotation.Phase == "Loading")
	if inVote ~= self._inVote then
		self._inVote = inVote
		if inVote then
			-- (2026-10-22, map voting D4) a lobby viewer's vote starts closed: the lobby's Vote button opens it (:ReopenVote)
			self._closedVote = if lobbyViewer then true else nil
			local voting = self._screens.Voting
			if voting ~= nil then
				voting:Reset()
			end
			remember(self, "vote:new")
			if lobbyViewer then
				remember(self, "vote:lobby")
			end
		end
	end
	local device: Device = self:_readDevice()
	if device ~= self._device then
		self._device = device
		remember(self, "device:" .. device)
	end
	local splatted = self._screens.Splatted
	if splatted ~= nil and self._keysDevice ~= device then
		self._keysDevice = device
		splatted:SetRespawnKey(KeyHints.text("Jump", device))
		splatted:SetHintKey(GameplayScreen.mapKeyText(device)) -- (2026-10-06) TAB on keyboards, like the HUD's map card
		-- (2026-10-21, DeathScreenFinal D5 / D11) LOBBY's key line: L (or its rebound key), Y / TRIANGLE, none on touch
		local setLobbyKey = (splatted :: any).SetLobbyKey
		if type(setLobbyKey) == "function" then
			setLobbyKey(splatted, KeyHints.text("DeathLobby", device))
		end
	end
	-- (Chat 40) deaths first: a splat hides the HUD in the same frame, a respawn swap shows it at once
	local serverNow = Workspace:GetServerTimeNow()
	stepDeath(self, serverNow)
	syncLeaveHold(self) -- (2026-10-21, DeathScreenFinal D10) the lobby waits for the leave's cover
	-- (Chat 43) the round end: the end callout from MatchPhase Ended, then the results sequence; the screens
	-- are drawn and the cues played here, on one clock (the real frame time; a frozen HUD pauses it)
	if store.Match.Phase == "Ended" and (self._endingMatch ~= store.Match.MatchId or self._endingAt == nil) then
		self:_beginEnding(nil)
	end
	local endingAge = if self._endingMatch == store.Match.MatchId and self._endingAt ~= nil
		then os.clock() - (self._endingAt :: number)
		else nil
	-- (2026-10-22, map voting D4) a lobby viewer's results are dismissed for them (as LOBBY does, without asking for the
	-- lobby: their menus never closed), so the show never starts there
	local results = store.Results
	if lobbyViewer and results ~= nil and self._dismissedResults ~= results.MatchId and (MatchHud.resultsLayers(store, nil, nil)) then
		self._dismissedResults = results.MatchId
		remember(self, "results:lobby")
	end
	local showResults, showVote = MatchHud.resultsLayers(store, self._dismissedResults, self._closedVote)
	if self._ready then
		stepScreen(self, "RoundEnd", function()
			self._roundEndWants = self._roundEnd:Step({
				Dt = realDt,
				-- (2026-10-22, map voting D4) no end callout for a lobby viewer
				Ending = MatchHud.endingWanted(store, endingAge) and not showResults and not showVote and not lobbyViewer,
				EndingAge = endingAge,
				Results = showResults and not showVote,
				-- (2026-10-22, map voting D6) the vote over the show's last shot: RoundEnd holds the stage until the vote leaves
				-- (or, on a lobby server, the lock takes the viewer out of the round: the lobby view takes the camera then)
				Hold = showVote and not lobbyViewer,
				Device = device,
			})
		end)
	end
	local wanted = MatchHud.wanted(
		store,
		self._visible,
		mapHeld(self),
		self._dismissedResults,
		self._closedVote,
		self._respawn:HidesHud(),
		self._roundEndWants or { Judge = false, Board = showResults },
		boardHeld(self)
	)
	self._hudAllowed = MatchHud.hudAllowed(store, self._visible, self._dismissedResults, self._closedVote)
	local hudWasShown = self._wanted[SCREENS.GameplayHUDScreen] == true -- (2026-10-11, HUD redesign)
	if self._ready then
		applyScreens(self, wanted)
		stepSplatGate(self, wanted[SCREENS.StageMapScreen] == true)
	end
	-- (2026-10-11, HUD redesign) the motion cues and the key caps (before the screens step: no frame at rest first)
	stepScreen(self, "Motion", function()
		stepRedesign(self, hudWasShown, self._wanted[SCREENS.GameplayHUDScreen] == true, device)
	end)
	local frame: GameplayScreen.FrameInfo = {
		Dt = dt,
		Now = self._now,
		ServerNow = serverNow,
		Device = device,
		Camera = Workspace.CurrentCamera,
	}
	local screens = self._screens
	local gameplay = screens.Gameplay
	-- (2026-10-11) the Lobby row: timeouts; a row that went away (HUD hidden) starts over unless a request is out
	local leave = self._lobbyLeave
	leave:Step(self._now)
	-- (2026-10-21, DeathScreenFinal) while splatted the row's model is the death screen's LOBBY: it keeps its answer
	if not wanted[SCREENS.GameplayHUDScreen] and not self._respawn:HidesHud() and leave.Stage ~= "Sending" then
		leave:Reset()
	end
	-- (2026-10-19, Trythis D15) event rows: teammates' specials becoming ready (GameplayScreen:OnFeedEvent; strip feeds only)
	if gameplay ~= nil then
		stepScreen(self, "FeedEvents", function()
			MatchHud._stepFeedEvents(self)
		end)
	end
	if gameplay ~= nil and wanted[SCREENS.GameplayHUDScreen] then
		stepScreen(self, "Gameplay", function()
			gameplay:SetMapOpen(wanted[SCREENS.StageMapScreen] == true)
			gameplay:Step(frame)
			-- (2026-10-06) a screen with the notification pill shows the call-outs there instead
			local toast = self._toast
			local pill = screens.Callouts ~= nil and (screens.Callouts :: HudCallouts.HudCallouts):HasPrompt()
			gameplay:SetToast(if toast ~= nil and self._now < toast.Until and not pill then toast.Text else nil)
		end)
	end
	-- (2026-10-14, GameplayNew) the Figma HUD's parts, after GameplayScreen (it hides the old mode label GameplayScreen
	-- writes); the leaderboard toggled by a Score-Board click / the touch BOARD button closes when the HUD goes
	local gameplayNew = screens.GameplayNew
	if gameplayNew ~= nil and wanted[SCREENS.GameplayHUDScreen] then
		stepScreen(self, "GameplayNew", function()
			-- (2026-10-19, Trythis key hints) the Lobby key's state (its model's label and tone): the L hint shakes red
			-- on "Refused" and pops on "Busy" (binders without the hints ignore it)
			local lobbyText, lobbyTone = LobbyLeave.label(leave)
			gameplayNew:Step(frame, {
				Visible = true,
				MapOpen = wanted[SCREENS.StageMapScreen] == true,
				BoardOpen = boardHeld(self),
				LobbyText = lobbyText,
				LobbyTone = lobbyTone,
				-- (2026-11-10, weapon inspect) the key row's Inspect pill: lit while the local inspect plays, pressed when one
				-- starts, shaken when a press is refused (:_hookInspect's stamps, on this frame clock)
				InspectActive = self._inspectPill.Active,
				InspectStartedAt = self._inspectPill.StartedAt,
				InspectRefusedAt = self._inspectPill.RefusedAt,
			})
		end)
	elseif (self :: any)._boardToggled and not wanted[SCREENS.GameplayHUDScreen] then
		(self :: any)._boardToggled = false
	end
	-- (Chat 38) damage arcs and the ink warning: only with the gameplay HUD; the stage map hides them
	local hudOn = wanted[SCREENS.GameplayHUDScreen] == true
	local mapOpen = wanted[SCREENS.StageMapScreen] == true
	local arcs = screens.Arcs
	if arcs ~= nil then
		stepScreen(self, "Arcs", function()
			if not hudOn then
				arcs:Clear()
				return
			end
			local live = self._sourceKind == "Live"
			local origin: Vector3? = nil
			local localPosition = self._options.LocalPosition
			if live and localPosition ~= nil then
				local ok, position = pcall(localPosition)
				origin = if ok and typeof(position) == "Vector3" then position else nil
			end
			arcs:SetVisible(not mapOpen)
			arcs:Step({
				Now = self._now,
				Dt = dt,
				Camera = Workspace.CurrentCamera,
				Origin = origin,
				Locate = if live then self._options.Locate else nil,
				-- (2026-10-08) an attacker splatted is no threat any more: their arrow fades out
				Alive = if live
					then function(combatantId: number): boolean?
						local attacker = store:Get(combatantId)
						return if attacker ~= nil then attacker.Alive else nil
					end
					else nil,
			})
		end)
	end
	-- (2026-10-06, Gameplay Polishing) the banner, countdown, call-outs and pill; the enemies' health bars
	local callouts = screens.Callouts
	if callouts ~= nil then
		stepScreen(self, "Callouts", function()
			local entry = store:Local()
			local phase = store.Match.Phase
			local remaining = GameplayScreen.remaining(store, serverNow)
			callouts:Step(frame, {
				Visible = hudOn and not mapOpen,
				Remaining = remaining,
				Live = phase == "Playing" or phase == "FinalPhase" or (phase == nil and remaining ~= nil),
				Overtime = store.Match.Overtime,
				SpecialReady = entry ~= nil and entry.SpecialReady,
				SpecialKey = KeyHints.text("Special", device),
			})
		end)
	end
	local bars = screens.EnemyBars
	if bars ~= nil then
		stepScreen(self, "EnemyBars", function()
			if not hudOn or mapOpen or self._sourceKind ~= "Live" then
				bars:Hide()
				return
			end
			local aiming = false
			local weapon = self._options.Weapon
			if weapon ~= nil and type(weapon.GetReticleState) == "function" then
				local ok, state = pcall(weapon.GetReticleState, weapon)
				aiming = ok and type(state) == "table" and state.TargetHostile == true
			end
			bars:Step({ Now = self._now, Dt = dt, Camera = Workspace.CurrentCamera, Aiming = aiming })
		end)
	end
	local warning = screens.InkWarning
	if warning ~= nil then
		stepScreen(self, "InkWarning", function()
			if not hudOn then
				warning:SetVisible(false)
				return
			end
			warning:SetVisible(not mapOpen)
			local model = self._inkModel
			local kind: InkWarningModel.Kind = model.Update(model, self:_inkInput(store:Local()))
			warning:Show(kind, { Now = self._now, Device = device })
			-- (2026-10-19, Trythis I5) NO INK / RELOAD raised this frame: the crosshair rig's gauge shakes (GameplayScreen:OnRefused)
			if (kind == "NoInk" or kind == "Reload") and model.Since == self._now then
				MatchHud._gameplayCall(self, "OnRefused", self._now)
			end
		end)
	end
	local combatText = screens.CombatText
	if combatText ~= nil then
		stepScreen(self, "CombatText", function()
			-- (2026-10-11, points feed) Device places the feed (touch: its TouchPosition); Zoomed dims it (E2)
			combatText:Step({ Dt = frame.Dt, Now = frame.Now, Camera = frame.Camera, Device = frame.Device, Zoomed = viewerZoomed(self) })
		end)
	end
	if splatted ~= nil then
		stepScreen(self, "Splatted", function()
			-- (2026-10-21, DeathScreenFinal) LOBBY's state on the card while it shows: the Lobby row's model
			local setLeave = (splatted :: any).SetLeave
			if type(setLeave) == "function" and splatted:IsShowing() then
				local text, tone = LobbyLeave.label(leave)
				-- (2026-11-14, round 6 item 0) + the row's reason: a queued leave tries once more after a server "InCombat"
				setLeave(splatted, if tone == "Idle" then nil else text, if tone == "Busy" then "busy" elseif tone == "Refused" then "refused" else nil, if tone == "Refused" then leave.Reason else nil)
			end
			splatted:Step(frame)
		end)
	end
	local stageMap = screens.StageMap
	if stageMap ~= nil and wanted[SCREENS.StageMapScreen] then
		stepScreen(self, "StageMap", function()
			stageMap:Step(frame)
		end)
	end
	-- (2026-10-10) the Tab leaderboard: rebuilt on roster changes also while hidden, so it opens complete
	local board = screens.Leaderboard
	if board ~= nil then
		stepScreen(self, "Leaderboard", function()
			board:Step(BOARD_SCREEN ~= nil and wanted[BOARD_SCREEN :: string] == true)
		end)
	end
	-- (the results board is drawn by RoundEnd above)
	local voting = screens.Voting
	if voting ~= nil and wanted[SCREENS.MapVotingScreen] then
		stepScreen(self, "Voting", function()
			voting:Step(frame)
		end)
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function MatchHud.SetVisible(self: MatchHud, visible: boolean)
	if self._visible ~= visible then
		self._visible = visible
		remember(self, if visible then "visible" else "hidden")
	end
end

--[[
	UIController:ShowCallout: kinds with words show a short line under the kill bar ("Toast", "Banner",
	"Prompt" with Data.Text, the match call-outs GO! / 1 MINUTE LEFT! / TIME'S UP! / OVERTIME!); other
	kinds are ignored (the wave H HUD has no big call-out banners).
]]
function MatchHud.ShowCallout(self: MatchHud, kind: string, data: { [string]: any }?)
	local info: { [string]: any } = data or {}
	local text: string? = if type(info.Text) == "string" and info.Text ~= "" then info.Text else nil
	if text == nil then
		local named: { [string]: string } = {
			Go = "GO!",
			OneMinute = "1 MINUTE LEFT!",
			TimesUp = "TIME'S UP!",
			Overtime = "OVERTIME!",
			Finish = "FINISH!",
		}
		text = named[kind]
	end
	if text == nil then
		return
	end
	local hold = if type(info.Duration) == "number" then info.Duration else TOAST_HOLD
	local callouts = self._screens.Callouts
	if kind == "OneMinute" and type(info.Text) ~= "string" and callouts ~= nil and callouts:HasCallout() then
		-- (2026-10-06) the designer's "1 Minute Left!" call-out
		callouts:TimeCallout(60, self._now)
		remember(self, "callout:60")
		return
	end
	self._toast = { Text = text, Until = self._now + hold }
	if callouts ~= nil and callouts:HasPrompt() then
		-- (2026-10-06) the notification pill (the toast line stays empty)
		callouts:Notify(text, self._now, hold)
	end
	remember(self, "toast:" .. text)
end

-- (2026-10-06) MapController's corner minimap on the screen's map card (nil unmounts it).
function MatchHud.MountMinimap(self: MatchHud, content: GuiObject?)
	self._minimap = content
	local gameplay = self._screens.Gameplay
	if gameplay ~= nil then
		gameplay:MountMinimap(content)
	end
end

-- (2026-10-06) The screen's map card (the touch MAP target), nil before the screens bind.
function MatchHud.GetMinimapFrame(self: MatchHud): GuiObject?
	local gameplay = self._screens.Gameplay
	return if gameplay ~= nil then gameplay:GetMinimapFrame() else nil
end

-- (2026-10-06, Studio DevBridge "Polish") shows the polish pieces with preview words:
-- { Banner = text?, Kind = string?, Notify = text?, TimeCallout = 60 | 30? }
function MatchHud.PreviewPolish(self: MatchHud, args: { [string]: any }): boolean
	local callouts = self._screens.Callouts
	if callouts == nil then
		return false
	end
	if type(args.Banner) == "string" then
		callouts:Banner(args.Banner, if type(args.Kind) == "string" then args.Kind else nil, self._now)
	end
	if type(args.Notify) == "string" then
		callouts:Notify(args.Notify, self._now, if type(args.Hold) == "number" then args.Hold else nil)
	end
	if type(args.TimeCallout) == "number" then
		callouts:Reset()
		callouts:TimeCallout(args.TimeCallout, self._now)
	end
	return true
end

-- RESPAWN NOW from the Jump input (Space / gamepad A): only while the death screen offers it.
function MatchHud.TryRespawnNow(self: MatchHud): boolean
	local splatted = self._screens.Splatted
	if splatted == nil or not self._hudAllowed or not self._respawn:CanRespawnNow() then
		return false
	end
	return splatted:TryRespawnNow(self._now)
end

function MatchHud.IsResultsShowing(self: MatchHud): boolean
	if self._wanted[SCREENS.ResultsScreen] == true then
		return true
	end
	-- (match end build) the show's screens are the results too
	for _, name in SHOW_SCREENS do
		if self._wanted[name] == true then
			return true
		end
	end
	return false
end

function MatchHud.GetResultsButtons(self: MatchHud): { GuiButton }
	-- (match end build) LOBBY sits on the top-5 screen during the show
	local top5 = self._screens.Top5
	local top5Name: string? = (SCREENS :: any).Top5PlayersScreen
	if top5 ~= nil and top5Name ~= nil and self._wanted[top5Name] == true then
		return top5:GetButtons()
	end
	local results = self._screens.Results
	return if results ~= nil then results:GetButtons() else {}
end

function MatchHud.GetStore(self: MatchHud): Store
	return self._store
end

function MatchHud.SetDeviceOverride(self: MatchHud, device: Device?)
	self._deviceOverride = device
end

-- Preview only: hold the map open (no Map input there).
function MatchHud.SetPreviewMap(self: MatchHud, open: boolean)
	self._previewMap = open
end

-- (2026-10-10) Preview only: hold the leaderboard open (no Tab there).
function MatchHud.SetPreviewBoard(self: MatchHud, open: boolean)
	self._previewBoard = open
end

-- (Chat 40, Studio DevBridge "Freeze") Holds the HUD's frame (no Step) so a slow screen capture shows a
-- moment of the live game; the camera keeps running. Unfreezing resumes where the game is by then.
function MatchHud.SetFrozen(self: MatchHud, frozen: boolean)
	if self._frozen ~= frozen then
		self._frozen = frozen
		remember(self, if frozen then "frozen" else "unfrozen")
	end
end

-- (Chat 38, Studio DevBridge) a click on the vote card of `id`, like the mouse / tap / gamepad A. (2026-10-22, map
-- voting) `id` is an option id ("TidewaterPlaza:TeamDeathmatch") on the new screen, a MapId on today's (V1); a MapId the
-- new screen has no card for picks the first option on that map (MatchHud.voteOptionFor).
function MatchHud.ClickVote(self: MatchHud, id: string): boolean
	local voting = self._screens.Voting
	if voting == nil or self._wanted[SCREENS.MapVotingScreen] ~= true then
		return false
	end
	if voting:Click(id) then
		return true
	end
	local optionId = MatchHud.voteOptionFor(self._store, id)
	return optionId ~= nil and optionId ~= id and voting:Click(optionId)
end

-- (2026-10-22, map voting) The id of the vote's first option on map `mapId` (nil: none, or options without ids). Pure.
function MatchHud.voteOptionFor(store: Store, mapId: string): string?
	local rotation = store.Rotation
	local vote: any = if rotation ~= nil then rotation.Vote else nil
	if vote == nil or type(vote.Options) ~= "table" then
		return nil
	end
	for _, option in vote.Options do
		if type(option) == "table" and option.MapId == mapId and type(option.Id) == "string" then
			return option.Id
		end
	end
	return nil
end

function MatchHud.Inspect(self: MatchHud): { [string]: any }
	local screens = self._screens
	local shown: { string } = {}
	for name, want in self._wanted do
		if want then
			table.insert(shown, name)
		end
	end
	table.sort(shown)
	local store = self._store
	local splatted = screens.Splatted
	local late: { string } = {}
	for _, screen in self._lateScreens do
		table.insert(late, screen.Name)
	end
	return {
		Ready = self._ready,
		LateScreens = late, -- (2026-10-08) screens waiting for UiScreens to bind them
		Source = self._sourceKind,
		Visible = self._visible,
		Shown = shown,
		Deployed = MatchHud.isDeployed(store),
		Phase = store.Match.Phase,
		Rotation = if store.Rotation ~= nil then (store.Rotation :: NetTypes.RotationState).Phase else nil,
		LocalId = store.Player.CombatantId,
		Device = self._device,
		Gameplay = if screens.Gameplay ~= nil then screens.Gameplay:Inspect() else nil,
		GameplayNew = if screens.GameplayNew ~= nil then screens.GameplayNew:Inspect() else nil, -- (2026-10-14)
		CombatText = if screens.CombatText ~= nil then screens.CombatText:Inspect() else nil,
		Splatted = if splatted ~= nil then { Showing = splatted:IsShowing(), Headline = splatted:GetHeadline(), View = splatted:Inspect() } else nil,
		StageMap = if screens.StageMap ~= nil then screens.StageMap:Inspect() else nil,
		Results = if screens.Results ~= nil then screens.Results:Inspect() else nil,
		Judge = if screens.Judge ~= nil then (screens.Judge :: JudgeScreen.JudgeScreen):Inspect() else nil, -- (Chat 43)
		RoundEnd = self._roundEnd:Inspect(), -- (Chat 43) the sequence: stage, T, cues fired, beat log with clocks
		-- (match end build) the show's screens and 3D stage
		MatchEnd = {
			Mvp = if screens.Mvp ~= nil then screens.Mvp:Inspect() else nil,
			Meter = if screens.Meter ~= nil then screens.Meter:Inspect() else nil,
			Top5 = if screens.Top5 ~= nil then screens.Top5:Inspect() else nil,
			Stage = if self._show ~= nil then self._show:Inspect() else nil,
		},
		Leaderboard = if screens.Leaderboard ~= nil then screens.Leaderboard:Inspect() else nil, -- (2026-10-10)
		-- (2026-10-11) the "Lobby [L]" row's model
		Lobby = {
			Stage = self._lobbyLeave.Stage,
			Reason = self._lobbyLeave.Reason,
			Sent = self._lobbyLeave.Sent,
			Leaving = self._respawn:IsLeaving(), -- (2026-10-21, DeathScreenFinal) the death screen's leave cover is up
		},
		-- (2026-11-10, weapon inspect) the key row's last pill (what L does follows it) and the local inspect as stamped for
		-- the Inspect pill
		InspectPill = {
			LastPill = self:LastPill(),
			Active = self._inspectPill.Active,
			Starts = self._inspectPill.Starts,
			Refusals = self._inspectPill.Refusals,
			Reason = self._inspectPill.Reason,
		},
		-- (2026-10-11, HUD redesign) the cue, the HudMotion timeline and the key caps
		Motion = {
			Redesign = redesignOn(self),
			Cue = self._redesign.Cue, -- "Intro" | "Intro:Covered" | "Intro:Uncovered" | "Reland"
			CueAt = self._redesign.CueAt, -- MatchHud clock (Now)
			Now = self._now,
			Waiting = self._redesign.IntroWait ~= nil, -- an intro waits for the cover to open
			RevealDelay = self._redesign.RevealDelay,
			Busy = self._motion:Busy(self._now),
			Timeline = self._motion:Inspect(),
			Keycaps = if self._redesign.Keycaps ~= nil then (self._redesign.Keycaps :: HudKeycaps.HudKeycaps):Inspect() else nil,
		},
		VoteClosed = self._closedVote == true, -- (Chat 43)
		-- (2026-10-22, map voting) a lobby viewer (D4), the match server's vote kept (D1), the server's last answer (B11)
		LobbyViewer = MatchHud.lobbyViewer(store, MatchHud.isMatchServer()),
		MatchVote = store.Rotation ~= nil and (store.Rotation :: any).Source == "Match",
		VoteAnswer = if store.VoteAnswer ~= nil then table.clone(store.VoteAnswer :: any) else nil,
		Voting = if screens.Voting ~= nil then screens.Voting:Inspect() else nil,
		Arcs = if screens.Arcs ~= nil then screens.Arcs:Inspect() else nil, -- (Chat 38)
		Polish = if screens.Callouts ~= nil then screens.Callouts:Inspect() else nil, -- (2026-10-06)
		EnemyBars = if screens.EnemyBars ~= nil then screens.EnemyBars:Inspect() else nil,
		InkWarning = if screens.InkWarning ~= nil then screens.InkWarning:Inspect() else nil,
		-- (Chat 40) the death flow
		HudAllowed = self._hudAllowed,
		BoardKeyLatch = (self :: any)._boardKeyLatch == true, -- (2026-11-18, NewInkShot Settings) TOGGLE MATCH INFO's latch
		HudHidden = self._respawn:HidesHud(),
		Respawn = self._respawn:Inspect(),
		DeathCam = self._deathCam:Inspect(),
		Toast = if self._toast ~= nil and self._now < (self._toast :: any).Until then (self._toast :: any).Text else nil,
		History = table.clone(self._history),
		Errors = table.clone(self._errors),
	}
end

function MatchHud.Destroy(self: MatchHud)
	if self._destroyed then
		return
	end
	self._destroyed = true
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) a bind pass still waiting for its screens stops here (it bound
	-- nothing after Destroy, but went on waiting up to 40 s per screen)
	local bindThread = self._bindThread
	self._bindThread = nil
	if bindThread ~= nil and bindThread ~= coroutine.running() and coroutine.status(bindThread) == "suspended" then
		pcall(task.cancel, bindThread)
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, connection in self._lateConnections do
		connection:Disconnect()
	end
	table.clear(self._lateConnections)
	table.clear(self._lateScreens)
	-- (2026-10-11, HUD redesign) the feedback hooks and the key caps (back at rest)
	local redesign = self._redesign
	for _, hook in redesign.Hooks do
		pcall(function()
			hook:Disconnect()
		end)
	end
	table.clear(redesign.Hooks)
	if redesign.Keycaps ~= nil then
		(redesign.Keycaps :: HudKeycaps.HudKeycaps):Destroy()
		redesign.Keycaps = nil
	end
	self._respawn:Abort()
	self._deathCam:Stop(false)
	self._roundEnd:Reset() -- (Chat 43)
	local binding = self._binding
	if binding ~= nil then
		binding:Destroy()
		self._binding = nil
	end
	local ui = self._options.UiScreens
	for name, want in self._wanted do
		if want and ui ~= nil then
			ui:Hide(name, { Sound = false })
		end
	end
	local screens = self._screens
	for _, screen in { screens.Gameplay, screens.GameplayNew, screens.Results, screens.Voting, screens.Mvp, screens.Meter, screens.Top5, screens.Leaderboard } :: { any } do
		if screen ~= nil then
			screen:Destroy()
		end
	end
	if screens.Splatted ~= nil then
		screens.Splatted:Destroy()
	end
	if screens.Judge ~= nil then
		(screens.Judge :: JudgeScreen.JudgeScreen):Destroy() -- (Chat 43) the attached clone stays (UiScreens owns it)
	end
	if screens.Arcs ~= nil then
		screens.Arcs:Destroy()
	end
	if screens.InkWarning ~= nil then
		screens.InkWarning:Destroy()
	end
	if screens.Callouts ~= nil then
		screens.Callouts:Destroy()
	end
	if screens.EnemyBars ~= nil then
		screens.EnemyBars:Destroy()
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the combat text, the stage map and the show's 3D stage go too
	for _, screen in { screens.CombatText, screens.StageMap } :: { any } do
		if screen ~= nil and type(screen.Destroy) == "function" then
			screen:Destroy()
		end
	end
	local show: any = self._show
	self._show = nil
	if show ~= nil and type(show.Destroy) == "function" then
		show:Destroy()
	end
end

return MatchHud
