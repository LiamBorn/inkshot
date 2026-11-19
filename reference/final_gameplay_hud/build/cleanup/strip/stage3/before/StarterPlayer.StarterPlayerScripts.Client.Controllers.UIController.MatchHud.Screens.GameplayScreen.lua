--!strict
--[[
	GameplayScreen — drives the designer's GameplayHUDScreen while the player is deployed in a round
	(Documentation/WAVE_H.md §1, §5 Chat 34). Since 2026-10-05 (user request) that screen is Figma Group 356
	(the splat HUD); the Group 353 and Group 307 screens it replaced are kept in StarterGui.UI.Drafts:

	  ModeLabel        mode name ("TEAM DEATHMATCH")
	  Top.GoalLabel    the goal ("First to 100!", as written); a screen without one gets a runtime copy of
	                   the mode text under the mode name (upper case, yellow)
	  Top.TopBar       the viewer's team left / the other right, the plates in the match palette's inks
	                   (grey or white art coloured with UiFx.Gradient; the colour-blind remap rewrites those
	                   inks on this client), score pops (the whole box, 2026-10-05), the leader's glow, a slow jelly
	                   wiggle (2026-10-08) and a wiggle kick with each point; Timer m:ss (yellow in the last
	                   minute, red pulses in the last ten seconds) from RotationState.RoundEndsAt / MatchEndsAt
	  Top.Roster       the TOP-10 KILL BAR (KillBarModel; 2026-10-08: the cards wiggle slowly, and a card pops and
	                   kicks its wiggle when its player scores, like a team's score box): the ten slot frames are cards that move to their
	                   rank's slot (smooth reorder), avatar headshot (AvatarUserId, else the record UserId,
	                   else initials), badge in the team ink, kills below, the viewer's number yellow, a cross
	                   while splatted; slot 10 shows the viewer with the real rank when outside the top 10
	  (TeamColors)     the screen's attribute: false keeps the plates and badges in their authored colours
	  (AmmoCount)      the screen's attribute (2026-10-07): false shows no ammo count ("RELOADING" still shows)
	  KillFeed         rows cloned from Kill1: killer (team ink), the icon of what made the kill (the weapon's
	                   model, else a pictogram: specials, bombs without a model, the sea's skull), victim; a
	                   splat nobody caused names its cause in grey ("The sea"); no headshot marks (Chat 42);
	                   newest on top, slide in / out, the viewer's lines outlined
	  Crosshair        reticle (enemy-hover tint, bloom), ammo "28 | 90" + reload bar (runtime copies of the
	                   Points text), "+Np" score pop
	  InkTank          the ink tank's fill (InkTank.Bar.Fill, or Crosshair.InkTank.Fill): predicted ink,
	                   low-ink pulse
	  Loadout          Item1-3 = Primary / Secondary / Utility (weapon model icons, active slot raised,
	                   click / tap = switch slot), SpecialBtn when the screen has one (charge colour, ready
	                   glow + drips + shine, key cap), HealthBar (smooth, damage ghost + flash, HP number)
	  Controls/Actions key hints per device (Settings, Reload, Map); Emote / Slide and Scoreboard
	                   are hidden (not implemented); no key hints on touch, where the loadout moves to the
	                   bottom centre (clear of the move stick)
	                   (2026-10-10, gun inspect) "Inspect [V]" right under Settings (the template's InspectKey sits
	                   in the Slide row's slot), shown where Inspect has a key (V, the d-pad's down on a pad); its
	                   key cap bumps when an inspect starts (:SetInspecting, MatchHud from
	                   WeaponController.InspectChanged)
	                   (2026-10-11, user request) "Lobby [L]" right above Settings (Controls.LobbyKey, in the Emote
	                   row's slot), keyboard only: MatchHud reads L (and options.Lobby gets a click on the row's Hit
	                   button) and writes the row's state with :SetLobby ("Leaving...", "In combat" red; one press
	                   leaves since 2026-10-11: no "Leave?" any more)
	Everything is read from the Store each frame and written only when it changed.
	(Group 356) Killstreak.Bar.Fill is the special's charge ("Ready (F)" when full); the health bar may sit at
	the root (HealthBar); fills may be centre-anchored (they still grow from the bottom / left); an authored
	Crosshair.AmmoSlot places the ammo text; the slots' key caps show the slot keys; a goal written in
	capitals stays in capitals; text copies of the gradient "+Np" label are plain.
	(2026-10-06, Figma Gameplay Polishing, user request) The screen's extra pieces:
	  Minimap          the map card (bottom left): the corner minimap (MapController's MinimapView, mounted with
	                   :MountMinimap) on its MapScreen, filling the screen's rounded MapClip (the whole map,
	                   user request) when the card has one; Keycap.Key = the key that holds the map (the
	                   designer's TAB while Tab is bound to Map, else the Map key; hidden on touch, where the card
	                   itself is the MAP button: MobileController)
	  KillBanner, Countdown, Callout, SpecialPrompt   hidden here, driven by Screens/HudCallouts (MatchHud)
	  EnemyHealthbar, IncomingShot                    looks only (hidden): Screens/EnemyBars copies the bar over
	                                                  enemies, Screens/DamageArcs the arrow around the crosshair
	  Device layouts   a part of the screen with a "TouchPosition" (UDim2) attribute moves there on touch (and
	                   takes "TouchSize" when set), back to its authored place on PC / pad
	(2026-10-06, user request: Settings, 1, 2, 3 and Reload aligned on the right) The weapon slots' key caps keep
	their authored place and size while their slot grows (active 1.1) or shrinks (0.94) and under UiFx's hover
	scale, so the K, 1, 2, 3 and R caps stay one straight column.
(2026-10-07, user request) The killstreak meter is gone from the screen (the ability slots, Screens/AbilityBar, show
the special's charge; a screen that still has one is still driven), and the live screen's AmmoCount is false: the
ink bar beside the reticle is the only ammo gauge.
(2026-10-08, user request: "Make the kill feed pills slide in smoother") The pills slide on critically damped springs
(_stepFeed, feedSpring): in from past the screen's edge starting from rest, down a slot keeping their speed, out to
the right; no TweenService.
(2026-10-08, user request, Figma GameplayPolishing2.0) KillFeed rows are the design's pills (Kill1 FeedStyle
"Polishing2"): killer, the gun's white sketch (as on the weapon bar) and victim centred as one group, both names
in full team ink. WeaponPanel = every gun listed (Slot1-3: sketch + key; user request with a reference image), the
one in hand white with the dark plate behind it and its name underneath, the others faded and smaller; KeyBar = "Grenade G" / "Leaderboard TAB" (KeyHints SubWeapon / Scoreboard): PC / console, where they
replace the slot column and the Actions hint row; touch keeps the tappable slot row.
(2026-10-09, user request: gooey splats become ink splats, everything at 1/4 speed; reference/ui_motion/PLAN.md §4.5)
The screen's motion is "Splat" (InkSplat; the screen attribute MotionStyle = "Goo" brings back the bump and the
springy wiggle kick): a team's point punches its whole score box (x1.12), ink of the team's colour bursts behind it,
droplets fly off and the number stamps; a player's kill punches their kill-bar card (x1.18) with droplets in their
ink. Nothing wiggles. Reduced motion: no punch, burst or droplets.
(2026-10-12, user request: crosshair redesign; reference/crosshair_redesign/PLAN.md) Screens/CrosshairRig draws the
crosshair: one per weapon class (CrosshairConfig), the horizontal ink gauge under it (fed by the vertical InkTank's
numbers: magazine / ink share, reload rise, low pulse, fade) and the squid tilt (options.Move). The old Reticle and InkTank
are hidden but still computed; the Crosshair attribute CrosshairStyle = "Classic" keeps them (no rig). A rig that errors
is dropped for the old ones (rigCall).
(2026-10-16, user requests: GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7, D25 / D26) Kill feed colours
(GameplayScreen.FeedLook): the viewer's splat is a gold pill, the viewer being splatted a red one (both pop x1.08),
every other row the template's dark pill; it replaces the yellow outline (KillFeed attribute FeedColors = false brings
it back). On a Layout = "GameplayHUDNew" screen the feed keeps 5 rows for 8 s. The enemy-ink border gains the hit goo,
the drips' ooze, the breathing and the dropping ink (GameplayScreen.HitInk; MatchHud calls :OnDamaged with the
DamageTaken hit; EnemyInkBorder attributes HitGoo / InkDrops = false switch them off). Either child that errors is
dropped (hitCall), the rest of the screen runs on.
(2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K1-K6, D12-D16;
reference/gameplay_hud_trythis/build/feed/CHANGES.md) Only where the template asks for it, so today's HUD is unchanged:
  * Screen.KillFeed FeedStyle = "Strip": the kill feed is the Figma strips (child GameplayScreen.StripFeed): rows built in
    code (no Kill1 template), right edge x 1889.7, the newest row's top y 217, 33.6 tall, 38.4 apart, 5 rows for 8 s, plus
    KillFeed's LeadInset (GameplayHUDNew, D7); gold / red rows for the viewer's splat / splat (D12); event rows from
    :OnFeedEvent (MatchHud: teammates' specials becoming ready, CTF flag banners; D15). A strip feed that errors is dropped.
  * :OnRefused(now) (MatchHud: a reload / trigger refused for ink, or NO INK / RELOAD raised) calls the crosshair rig's
    Refused(now) when the rig has one (the ink arc's shake, I5).
  * Screen.Minimap MapStyle = "Round": the aim area's landing no longer poses or shines the map card (GameplayHUDNew moves
    the round map); :MountMinimap into MapScreen.MapClip is unchanged.
  * ScreenGui Design = "Trythis": no KeyBar pose and no old "Grenade" key motion (GameplayHUDNew animates the new key
    hints); KeyBar's Visible (touch, the open map) is unchanged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Icons = require(script.Parent.Parent.Parent.UI.Icons)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local TimerModel = require(script.Parent.Parent.Parent.ViewModels.TimerModel)
local AmmoModel = require(script.Parent.Parent.Models.AmmoModel)
local FeedModel = require(script.Parent.Parent.Models.FeedModel)
local InkWarningModel = require(script.Parent.Parent.Models.InkWarningModel)
local KeyHints = require(script.Parent.Parent.KeyHints)
local KillBarModel = require(script.Parent.Parent.Models.KillBarModel)
local Store = require(script.Parent.Parent.Store)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local HudMotion = require(script.Parent.Parent.HudMotion)
local CrosshairRig = require(script.Parent.CrosshairRig) -- (2026-10-12, crosshair redesign)
local WeaponIcon = require(script.Parent.Parent.WeaponIcon)
local FeedLook = require(script.FeedLook) -- (2026-10-16, GameplayHUDNew D25) the gold / red feed pills
local HitInk = require(script.HitInk) -- (2026-10-16, GameplayHUDNew D26) the hit goo and the dropping ink
local StripFeed = require(script.StripFeed) -- (2026-10-19, Trythis K1-K6) the strip kill feed (KillFeed FeedStyle = "Strip")
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

type Store = Store.Store
type Combatant = Store.Combatant
type Device = KeyHints.Device

local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 226, 64)
local RED = Color3.fromRGB(238, 42, 70)
local NEUTRAL = Color3.fromRGB(150, 148, 168)
-- (2026-10-09, user request: "when the health bar goes down please make the colors look a bit better. Right now when
-- it gets to the orange part it looks a bit off") The health fill's colour by health left: close, vivid stops, so a
-- blend between two of them never turns muddy (the old green -> yellow -> red ramp went salmon around 35 %).
local HEALTH_STOPS: { { At: number, Color: Color3 } } = {
	{ At = 0, Color = Color3.fromRGB(226, 40, 66) }, -- red
	{ At = 0.2, Color = Color3.fromRGB(244, 78, 52) }, -- red-orange
	{ At = 0.4, Color = Color3.fromRGB(255, 150, 44) }, -- orange
	{ At = 0.6, Color = Color3.fromRGB(250, 214, 64) }, -- yellow
	{ At = 0.8, Color = Color3.fromRGB(170, 232, 84) }, -- lime
	{ At = 1, Color = Color3.fromRGB(96, 226, 118) }, -- green
}
local HEALTH_PULSE = 0.1 -- (2026-10-09) at low health the fill brightens 0 .. 2 x this (was 25 .. 50 % white: pink)
local OUTLINE = Color3.fromRGB(10, 7, 18)

local BAR_REFRESH = 0.2 -- seconds between kill-bar rankings (cheap, but not every frame)
local ITEM_ICON_SIZE = Vector2.new(1.45, 1.45) -- weapon model over the loadout slot's well
-- (2026-10-08, user request: the weapon bar's guns as white sketches) the selected gun white, the others faded
local ITEM_IDLE_COLOR = Color3.fromRGB(150, 150, 162)
local ITEM_IDLE_TRANSPARENCY = 0.35
local FEED_ICON_SIZE = Vector2.new(1, 1.15)
local FEED_PICTOGRAM_SCALE = 1.1 -- of the weapon slot's height (Chat 42: pictograms for kills without a model)
local FEED_FALLBACK_ICON = "Skull"
local FEED_CAUSE = Color3.fromRGB(196, 196, 206) -- (Chat 42) the cause of a splat nobody caused ("The sea")
-- (2026-10-08, GameplayPolishing2.0) a feed pill centres killer, gun and victim as one group inside FEED_SPAN of the
-- row (clear of its round ends), FEED_SPACE apart; FEED_TEXT_PAD leaves room for a name's outline
local FEED_SPAN = 0.92
local FEED_SPACE = 0.012
local FEED_TEXT_PAD = 0.008
local PANEL_ICON_SIZE = Vector2.new(1, 1) -- (2026-10-08) a gun fills its slot's Gun box on the plate
local PANEL_POP_FROM = 0.8 -- (2026-10-08) the name pops in from this scale when the gun changes
local PANEL_POP_TIME = 0.22 -- (2026-10-08) the name's pop, and a gun growing to / shrinking from the hand
local PANEL_IDLE_SCALE = 0.85 -- (2026-10-08) the guns not in hand, a little smaller than the one in hand
local PANEL_SLIDE_TIME = 0.2 -- (2026-10-08) the plate sliding to the gun in hand
local MOVE_TIME = 0.35 -- kill-bar card reorder
-- (2026-10-08, user request: "Make the kill feed pills slide in smoother") The pills move on critically damped
-- springs, stepped every frame (no TweenService restarts): a new pill glides in from past the screen's edge starting
-- from rest and settles without a bounce, the others glide down a slot keeping their speed when another kill comes
-- in mid-move, and a pill that leaves eases out to the right, then speeds off the screen.
local FEED_SPRING = 14 -- 1/s: the springs' rate (a new pill settles in about 0.45 s)
local FEED_ENTER_FROM = 1.1 -- feed widths right of its place: past the screen's edge
local FEED_EXIT_TO = 1.6 -- a leaving pill heads here (feed widths) ...
local FEED_EXIT_HIDE = 1.1 -- ... and is hidden once past the screen's edge
local POINTS_HOLD = 1.1
local GHOST_DELAY = 0.35
local HEALTH_GHOST = Color3.fromRGB(236, 233, 228) -- (2026-10-07) the lost health, as on the enemies' bars
local HEALTH_FLASH_TIME = 0.45 -- (2026-10-07) seconds the hit line takes to fade
local INK_LOW = InkWarningModel.LowFraction -- (Chat 38) the gauge pulses red with the LOW INK message
-- (2026-10-06, Gameplay Polishing) parts other modules show (HudCallouts) or copy (EnemyBars, DamageArcs)
local RUNTIME_PARTS = { "KillBanner", "Countdown", "Callout", "SpecialPrompt", "EnemyHealthbar", "IncomingShot" }
local MINIMAP_INSET = Vector2.new(0.9, 0.94) -- the minimap inside the card's screen (clear of its round corners)

export type FrameInfo = {
	Dt: number,
	Now: number,
	ServerNow: number,
	Device: Device,
	Camera: Camera?,
}

export type Options = {
	Gui: ScreenGui,
	Store: Store,
	SwitchSlot: ((slot: number) -> ())?,
	PredictedInk: (() -> number?)?,
	Reticle: (() -> CombatTypes.ReticleState?)?,
	-- (2026-10-12, crosshair redesign) the local player's move state for the rig's squid tilt (MatchHud; nil: no tilt)
	Move: (() -> { Squid: boolean, Swim: number, Lateral: number, YawRate: number }?)?,
	Lobby: (() -> ())?, -- (2026-10-11) a click on the "Lobby [L]" row (= a press of L)
	Motion: HudMotion.HudMotion?, -- (2026-10-11, HUD redesign) MatchHud's presence timeline (match start / respawn)
}

type Card = {
	Frame: GuiObject,
	Home: UDim2,
	Blob: ImageLabel?,
	Drip: ImageLabel?,
	Photo: ImageLabel?,
	Initials: TextLabel?,
	Dead: GuiObject?,
	Rank: GuiObject?,
	Score: GuiObject?,
	Scale: UIScale,
	Id: number?,
	Key: string, -- what the card shows (redraw when it changes)
	BaseRotation: number, -- (2026-10-08) the authored tilt the wiggle swings around
	ShownId: number?, -- the participant and kills the card last showed (a kill more = a pop)
	ShownKills: number?,
	KickAt: number, -- when its last point kicked the wiggle
	PunchAt: number, -- (2026-10-09) Splat motion: when its player's last kill punched it
	SprayedAt: number, -- when its droplets were last thrown
	Color: Color3?, -- its player's ink (the droplets)
}

type FeedRow = {
	Frame: GuiObject,
	Killer: GuiObject?,
	Victim: GuiObject?,
	Weapon: ImageLabel?,
	Pictogram: Frame?, -- (Chat 42) square holder of the UI/Icons pictogram (shown when there is no model)
	PictogramIcon: Frame?, -- the Icons frame inside it
	Outline: UIStroke?,
	ItemId: number?,
	Index: number,
	Drawn: string, -- (Chat 42) what the row shows: "killer > icon > victim" (Inspect)
	Polished: boolean, -- (2026-10-08) a GameplayPolishing2.0 pill (template FeedStyle "Polishing2"): fitRow centres it
	WeaponWidth: number, -- (2026-10-08) the pill's gun slot width (the template Weapon's X scale)
	FitKiller: string, -- (2026-10-08) the names and pixel size the pill was last fitted to
	FitVictim: string,
	FitSize: Vector2,
	-- (2026-10-08) the slide springs: SlideX = feed widths right of its place, SlideY = its Position.Y.Scale
	SlideX: number,
	SlideVX: number,
	SlideY: number,
	SlideVY: number,
	TargetY: number,
	Leaving: boolean, -- sliding out to the right (hidden past the screen's edge)
	-- (2026-10-16, D25) the pill's look (FeedLook), when its item arrived (the pop), whether the viewer is in it (FeedModel
	-- Mine: the "Off" look's yellow outline) and the template look it gives back
	Look: FeedLook.Kind,
	LookAt: number,
	LookMine: boolean,
	LookBase: FeedLook.Base,
}

-- (2026-10-08) a gun on the plate's list (WeaponPanel.Slot1-3)
type PanelSlot = {
	Frame: GuiObject,
	Gun: GuiObject?,
	Key: GuiObject?,
	Scale: UIScale?, -- on Gun: full size in hand, PANEL_IDLE_SCALE otherwise
	WeaponKey: string,
	StateKey: string,
}

type Item = {
	Button: GuiButton,
	Blob: ImageLabel?,
	Weapon: ImageLabel?,
	Well: GuiObject?,
	BaseSize: UDim2, -- the authored size (the active slot grows from it; the button's UIScale is UiFx's)
	WeaponKey: string,
	StateKey: string,
	Keycap: GuiObject?, -- (2026-10-06) pinned to its authored place while the slot grows (one column of keys)
	KeycapHome: { Position: UDim2, Size: UDim2 }?,
}

-- (2026-10-06) a part that moves on touch ("TouchPosition" / "TouchSize" attributes)
type DeviceLayout = {
	Frame: GuiObject,
	Position: UDim2,
	Size: UDim2,
	TouchPosition: UDim2,
	TouchSize: UDim2,
}

type Side = {
	Box: GuiObject?,
	Blob: ImageLabel?,
	Drips: { ImageLabel },
	Glow: ImageLabel?,
	Score: GuiObject?,
	TeamId: number,
	Color: Color3?,
	Value: number?,
	BaseRotation: number, -- (2026-10-08) the authored tilt the wiggle swings around
	KickAt: number, -- when the team's last point kicked the wiggle
	ScoredAt: number, -- (2026-10-09) Splat motion: when the team's last point punched the box
	SprayedAt: number, -- when its droplets were last thrown
	Burst: ImageLabel?, -- ink bursting behind the box (runtime)
}

type Fields = {
		_gui: ScreenGui,
		_store: Store,
		_options: Options,
		_root: Instance,
		_connections: { RBXScriptConnection },
		_teamColors: boolean,
		-- (2026-10-11, HUD redesign) the screen's Redesign attribute (read once at bind), MatchHud's HudMotion (nil
		-- without Redesign; _motion stays the MotionStyle string) and the top bar / kill bar / kill feed's redesign state
		-- (nil without Redesign)
		_redesign: boolean,
		_hudMotion: HudMotion.HudMotion?,
		_rdTop: any,
		_ammoCount: boolean, -- (2026-10-07) the screen's AmmoCount attribute
		_mode: GuiObject?,
		_goal: GuiObject?,
		_goalUpper: boolean,
		_toast: GuiObject?,
		_toastText: string?,
		_modeKey: string,
		_left: Side,
		_right: Side,
		_timer: GuiObject?,
		_timerKey: string,
		_timerColor: Color3?,
		_cards: { Card },
		_slotHomes: { UDim2 },
		_barAt: number,
		_barVersion: number,
		_barSignature: string,
		_barView: KillBarModel.View?,
		_feedFrame: GuiObject?,
		_feedTemplate: GuiObject?,
		_feed: FeedModel.Queue,
		_rows: { FeedRow },
		_rowStep: number,
		_rowHome: UDim2, -- (2026-10-08) the template row's position: slot 0, the others _rowStep under it
		_reticle: ImageLabel?,
		_rig: any, -- (2026-10-12, crosshair redesign) CrosshairRig.Rig, nil on a "Classic" crosshair (the old reticle + tank)
		_inkFill: GuiObject?,
		_inkShown: number,
		_inkFillHeight: UDim,
		-- (2026-10-07, user request) the gauge beside the reticle: shown while the gun is used, hidden after
		-- TANK_IDLE seconds without a shot or a reload
		_tank: GuiObject?,
		_tankUsedAt: number,
		_tankLast: number?, -- the last level read (ammo, or ink without a magazine)
		_tankSlot: number?,
		_tankShow: number, -- 0 hidden .. 1 shown
		-- (2026-10-08, user request) the refill: the gauge stays until full, a reload rises to the Ready line (when
		-- the gun can fire again) then tops off; bubbles rise in the ink
		_tankFull: boolean,
		_tankReloadFrom: number?, -- the fill a running reload started from
		_tankReloadEnded: number, -- when the last reload ended (the rounds may land a moment later)
		_bubbles: { { Frame: Frame, Born: number, Life: number, X: number, Size: number } },
		_bubbleAt: number,
		_tankRefilling: boolean, -- (2026-10-08) a reload runs, or the tank (no magazine) is regenerating
		_tankLooks: { { Object: Instance, Property: string, Base: number } }, -- (2026-10-07) faded together
		-- (2026-10-07, user request) the gooey border in the enemy's ink while standing in enemy ink
		_enemyBorder: GuiObject?,
		_enemyLooks: { { Object: Instance, Property: string, Base: number } },
		_enemyTinted: { ImageLabel },
		_enemyShow: number,
		_enemyHome: UDim2?,
		_rdAim: any, -- (2026-10-11, HUD redesign) the aim area / bottom row's state (GameplayScreen._buildAim)
		_ammo: GuiObject?,
		_reloadBar: Frame?,
		_reloadFill: Frame?,
		_reloadSeenAt: number?,
		_points: GuiObject?,
		_pointsUntil: number,
		_items: { Item },
		_special: GuiButton?,
		_specialKey: string,
		_specialShine: UiFx.Shine?,
		_health: GuiObject?,
		_healthFill: GuiObject?,
		_healthGhost: Frame?,
		-- (2026-10-07, user request) the enemy bars' hit effect on the player's bar: the line at the fill's edge
		_healthFlash: GuiObject?,
		_healthFlashLooks: { { Object: GuiObject, Base: number } },
		_healthGlow: GuiObject?,
		_healthFlashAt: number,
		_healthText: GuiObject?,
		_hpShown: number,
		_ghostWidth: number,
		_ghostHoldUntil: number,
		_flashUntil: number,
		_lastHp: number?,
		_controls: GuiObject?,
		_actions: GuiObject?,
		_loadout: GuiObject?,
		_loadoutHome: { Position: UDim2, Anchor: Vector2 }?,
		-- (2026-10-08, user requests, GameplayPolishing2.0) the guns on the dark plate (every slot; the plate and the
		-- name on the one in hand), and the Grenade / Leaderboard key bar (PC / console; touch keeps the slot row)
		_panel: GuiObject?,
		_panelSlots: { PanelSlot },
		_panelHighlight: GuiObject?,
		_panelName: GuiObject?,
		_panelKey: string,
		_panelWeapon: string?,
		_panelActive: number?,
		_panelPops: { UIScale },
		_keyBar: GuiObject?,
		-- (2026-10-10, gun inspect) the "Inspect [V]" row under Settings and its key cap; whether the local player
		-- inspects (:SetInspecting), the last key-cap bump (os.clock) and how many there were (inspection / specs)
		_inspectRow: GuiObject?,
		_inspectCap: GuiObject?,
		_inspecting: boolean,
		_inspectBumpAt: number,
		_inspectBumps: number,
		-- (2026-10-11) the "Lobby [L]" row above Settings, its key cap and label, and what :SetLobby last wrote
		_lobbyRow: GuiObject?,
		_lobbyCap: GuiObject?,
		_lobbyLabel: GuiObject?,
		_lobbyText: string,
		_lobbyTone: string,
		_device: Device?,
		_mapOpen: boolean,
		_now: number,
		_killFill: GuiObject?,
		_killLabel: GuiObject?,
		_killShown: number,
		_killText: string,
		_killReady: boolean,
		_loadoutColumn: { [string]: any }?,
		_deviceLayouts: { DeviceLayout },
		_minimap: GuiObject?,
		_minimapKey: GuiObject?,
		_minimapLabel: GuiObject?,
		_minimapLabelHome: UDim2?,
		_minimapContent: GuiObject?,
		_motion: string, -- (2026-10-09) "Splat" | "Goo" (the screen's MotionStyle attribute)
		_spray: InkSplat.Spray?, -- (2026-10-09) the score boxes' and cards' droplets
		_hitInk: HitInk.HitInk?, -- (2026-10-16, D26) the hit goo / drops on EnemyInkBorder (nil: no border, or it errored)
		-- (2026-10-19, Trythis) the strip feed (nil without KillFeed FeedStyle = "Strip", or after 5 errors) and its errors,
		-- when a refused trigger last reached the rig (:OnRefused), when each feed event last made a row (:OnFeedEvent)
		_strip: any,
		_stripErrors: number,
		_refusedAt: number,
		_feedEvents: { [string]: number },
}

local GameplayScreen = {}

-- (2026-10-05) the score box pop when a team scores: peak scale and total seconds (up and back)
GameplayScreen.ScoreBump = 1.1
GameplayScreen.ScoreBumpTime = 0.19
-- (2026-10-08, user request) a player's kill-bar card pops the same way when they score (a little more: it's small)
GameplayScreen.CardBump = 1.2
GameplayScreen.CardBumpTime = 0.22
-- (2026-10-10, gun inspect) the "Inspect [V]" key cap's pop when an inspect starts: the score box's bump
GameplayScreen.InspectBump = 1.1
GameplayScreen.InspectBumpTime = 0.19
-- (2026-10-08, user request: "more tween wiggle") the score boxes and the cards sway slowly (degrees, Hz, each one
-- out of step with its neighbours); a point kicks a springy wiggle that dies away
-- (2026-10-08, user request: no constant wiggle) no idle sway: boxes and cards only wiggle (and pop) on a point
GameplayScreen.WiggleIdle = 0 -- score boxes
GameplayScreen.WiggleCardIdle = 0
GameplayScreen.WiggleIdleHz = 0.55
GameplayScreen.WiggleKick = 10
GameplayScreen.WiggleKickHz = 4.5
GameplayScreen.WiggleKickDecay = 0.18 -- s
GameplayScreen.WiggleKickTime = 0.9 -- s (by then it's under a tenth of a degree)
-- (2026-10-09) Splat motion (InkSplat, 1/4 speed): a point punches the score box, a kill the player's card
GameplayScreen.ScorePunch = 1.12
GameplayScreen.CardPunch = 1.18
-- (2026-10-16, GameplayHUDNew §7) the kill feed on that layout: 5 rows, each for 8 s (other layouts keep 4 / 5 rows, 6 s)
GameplayScreen.HudNewLayout = "GameplayHUDNew"
GameplayScreen.HudNewFeedRows = 5
GameplayScreen.HudNewFeedLifetime = 8
GameplayScreen.ScoreDroplets = 6
GameplayScreen.CardDroplets = 4
GameplayScreen.__index = GameplayScreen
local ENEMY_BORDER_IN = 0.22 -- (2026-10-07) seconds
local ENEMY_BORDER_OUT = 0.5
local ENEMY_BORDER_FALLBACK = Color3.fromRGB(224, 0, 208)
local BUBBLE_COUNT = 3 -- (2026-10-08; user request: fewer) at most this many bubbles in the gauge's ink at once
local BUBBLE_GAP_REFILL = 0.22 -- seconds between bubbles while it refills
local BUBBLE_SIZE_MIN = 0.38 -- (2026-10-08, user requests: bigger, then a bit smaller and softer) of the fill's width
local BUBBLE_SIZE_MAX = 0.62
local BUBBLE_OPACITY = 0.5
local TANK_FADE_IN = 0.18 -- (2026-10-07) seconds
local TANK_FADE_OUT = 0.45
GameplayScreen.TankReadyLine = 0.82 -- (2026-10-08) the gauge's Ready line: a reload's rise reaches it as the gun can fire
GameplayScreen.TankIdle = 2 -- (2026-10-07, user request) seconds after the last shot or reload the gauge stays up

export type GameplayScreen = typeof(setmetatable({} :: Fields, GameplayScreen))

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function tween(instance: Instance, seconds: number, goals: { [string]: any }, style: Enum.EasingStyle?)
	UiFx.Tween(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goals)
end

-- White art in a colour (UiFx's light-to-dark shade).
local function paint(image: ImageLabel?, color: Color3)
	if image ~= nil then
		UiFx.Gradient(image, color, { Amount = 0.18 })
	end
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

-- A copy of a designer text frame (Frame { Shadow, Text }) next to it, renamed.
local function copyText(source: GuiObject?, name: string, parent: Instance?): GuiObject?
	if source == nil then
		return nil
	end
	local copy = source:Clone()
	copy.Name = name
	-- (Group 356) a copy is plain text: the source's colour gradient (the "+Np" pop's) is not copied
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("UIGradient") then
			descendant:Destroy()
		end
	end
	copy.Parent = parent or source.Parent
	return copy
end

-- (2026-10-08) The wiggle in degrees at `now`: a slow sway of `idle` degrees (default WiggleIdle) shifted by
-- `phase`, plus the springy kick of a point `kickAge` seconds ago (none once WiggleKickTime has passed).
function GameplayScreen.wiggleAngle(now: number, phase: number, kickAge: number, idle: number?): number
	local angle = (idle or GameplayScreen.WiggleIdle) * math.sin(now * GameplayScreen.WiggleIdleHz * 2 * math.pi + phase)
	if kickAge >= 0 and kickAge < GameplayScreen.WiggleKickTime then
		angle += GameplayScreen.WiggleKick
			* math.exp(-kickAge / GameplayScreen.WiggleKickDecay)
			* math.sin(kickAge * GameplayScreen.WiggleKickHz * 2 * math.pi)
	end
	return angle
end

local function sideOf(box: Instance?): Side
	local drips: { ImageLabel } = {}
	if box ~= nil then
		for _, child in box:GetChildren() do
			if child:IsA("ImageLabel") and string.sub(child.Name, 1, 4) == "Drip" then
				table.insert(drips, child)
			end
		end
	end
	return {
		Box = if box ~= nil and box:IsA("GuiObject") then box else nil,
		Blob = Ui.image(box, "Blob"),
		Drips = drips,
		Glow = Ui.image(box, "Glow"),
		Score = Ui.gui(box, "Score"),
		TeamId = 0,
		Color = nil,
		Value = nil,
		BaseRotation = if box ~= nil and box:IsA("GuiObject") then box.Rotation else 0,
		KickAt = -math.huge,
		ScoredAt = -math.huge,
		SprayedAt = -math.huge,
		Burst = nil,
	}
end

-- (2026-10-09) Splat motion: the ink that bursts behind a score box (a white splat under its art, tinted per point).
local function addBurst(side: Side, art: string)
	local box = side.Box
	if box == nil then
		return
	end
	local lowest = math.huge
	for _, child in box:GetChildren() do
		if child:IsA("GuiObject") then
			lowest = math.min(lowest, child.ZIndex)
		end
	end
	local burst = Instance.new("ImageLabel")
	burst.Name = "InkBurst"
	burst.Archivable = false
	burst.BackgroundTransparency = 1
	burst.Image = art
	burst.ImageTransparency = 1
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = UDim2.fromScale(0.5, 0.5)
	burst.Size = UDim2.fromScale(1.3, 1.3)
	burst.ZIndex = if lowest < math.huge then lowest - 1 else 0
	burst.Visible = false
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.DominantAxis = Enum.DominantAxis.Width
	square.Parent = burst
	burst:SetAttribute("InkSplatFx", true)
	burst.Parent = box
	side.Burst = burst
end

-- The weapon of slot 1-3 (wave H Weapon* attributes; before Chat 32: primary = WeaponId, utility = SubWeaponId).
-- (2026-10-06) Tab holds the map on keyboards (InputConfig's Map action): the card shows the designer's "TAB".
-- (2026-10-10, user request: the map stays on M only, Tab holds the leaderboard) InputConfig's Map is M again, so
-- this is false and the card shows the Map key ("M").
local function mapOnTab(): boolean
	for _, action in InputConfig.Actions do
		if action.Name == "Map" then
			return table.find(action.Keys, Enum.KeyCode.Tab) ~= nil
		end
	end
	return false
end
local MAP_ON_TAB = mapOnTab()

-- The minimap card's key cap: "TAB" on keyboards while Tab holds the map, else the Map key ("M"; "" on touch).
function GameplayScreen.mapKeyText(device: Device): string
	if device == "KeyboardMouse" and MAP_ON_TAB then
		return "TAB"
	end
	return KeyHints.text("Map", device)
end

function GameplayScreen.slotWeapon(entry: Combatant, slot: number): string?
	local id = entry.Weapons[slot]
	if id ~= nil and id ~= "" then
		return id
	end
	if next(entry.Weapons) ~= nil then
		return nil -- the record has slots: this one is empty
	end
	if slot == 1 then
		return if entry.WeaponId ~= "" then entry.WeaponId else nil
	elseif slot == 3 then
		return if entry.SubWeaponId ~= "" then entry.SubWeaponId else nil
	end
	return nil
end

local weaponConfig: any = nil

-- InkPerRound of a weapon (Chat 32's WeaponConfig fields, flat or in an Ammo / Magazine block).
function GameplayScreen.inkPerRound(weaponId: string?): number?
	if weaponId == nil or weaponId == "" then
		return nil
	end
	if weaponConfig == nil then
		local ok, loaded = pcall(function(): any
			return require(ReplicatedStorage.Shared.Config.WeaponConfig) :: any
		end)
		weaponConfig = if ok and type(loaded) == "table" then loaded else false
	end
	local config = weaponConfig
	if type(config) ~= "table" then
		return nil
	end
	local weapons = if type(config.Weapons) == "table" then config.Weapons else config
	local entry = weapons[weaponId]
	if type(entry) ~= "table" then
		return nil
	end
	for _, block in { entry, entry.Ammo, entry.Magazine } do
		if type(block) == "table" and type(block.InkPerRound) == "number" and block.InkPerRound > 0 then
			return block.InkPerRound
		end
	end
	return nil
end

-- The round's goal ("First to 100!") from the replicated limit or the rotation's mode settings.
function GameplayScreen.goalText(modeId: string?, replicatedLimit: number?): string?
	local limit = replicatedLimit
	if limit == nil and modeId ~= nil then
		local settings = RotationConfig.Modes[modeId]
		limit = if settings ~= nil then settings.ScoreLimit else nil
	end
	if limit == nil or limit <= 0 then
		return nil
	end
	return "First to " .. Format.thousands(limit) .. "!"
end

-- (2026-10-09) The HP number's box in the health bar (scale of the bar): was 0.16 x 1.15, taller than the bar.
GameplayScreen.HealthTextSize = Vector2.new(0.13, 0.86) -- (2026-10-10) a little bigger again (was 0.11 x 0.72)
-- (2026-10-10, user request: "make it a little transparent, and remove the stroke") the HP number: plain white digits,
-- a little see-through, no outline and no drop shadow
GameplayScreen.HealthTextTransparency = 0.25
GameplayScreen.HealthPulse = HEALTH_PULSE

function GameplayScreen.healthColor(fraction: number): Color3
	-- (2026-10-09) blends the two HEALTH_STOPS around `fraction`
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	for index = 2, #HEALTH_STOPS do
		local below, above = HEALTH_STOPS[index - 1], HEALTH_STOPS[index]
		if f <= above.At then
			return below.Color:Lerp(above.Color, (f - below.At) / (above.At - below.At))
		end
	end
	return HEALTH_STOPS[#HEALTH_STOPS].Color
end

local function initialsOf(name: string): string
	local first = string.match(name, "%a") or string.sub(name, 1, 1)
	return string.upper(first or "?")
end

-- (user request 2026-10-04) The kill bar's faces and the slots' guns sit straight on their ink blob: the
-- authored well's fill and outline (the round plate behind them) are hidden; the well still holds the content.
local function clearPlate(well: GuiObject?)
	if well == nil then
		return
	end
	well.BackgroundTransparency = 1
	local stroke = well:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Enabled = false
	end
end

------------------------------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------------------------------

local function buildCard(frame: GuiObject): Card
	local well = Ui.gui(frame, "Well")
	clearPlate(well)
	local photo = Ui.image(frame, "Weapon")
	if photo ~= nil and well ~= nil then
		-- The slot's weapon art becomes the avatar headshot, filling the dark well (a circle).
		photo.Position = well.Position
		photo.Size = well.Size
		photo.AnchorPoint = well.AnchorPoint
		photo.ScaleType = Enum.ScaleType.Crop
		photo.Image = ""
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = photo
	end
	local initials: TextLabel? = nil
	local rankText = Ui.textLabel(Ui.find(frame, "Rank"))
	if well ~= nil and rankText ~= nil then
		local label = rankText:Clone()
		label.Name = "Initials"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.62, 0.62)
		label.ZIndex = well.ZIndex + 1
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = ""
		label.Visible = false
		label.Parent = well
		initials = label
	end
	local dead = Ui.gui(frame, "Dead")
	if dead ~= nil then
		dead.Visible = false
		dead.ZIndex = 6
	end
	return {
		Frame = frame,
		Home = frame.Position,
		Blob = Ui.image(frame, "Blob"),
		Drip = Ui.image(frame, "Drip"),
		Photo = photo,
		Initials = initials,
		Dead = dead,
		Rank = Ui.gui(frame, "Rank"),
		Score = Ui.gui(frame, "Score"),
		Scale = Ui.scaleOf(frame, "HudCard"),
		Id = nil,
		Key = "",
		BaseRotation = frame.Rotation,
		ShownId = nil,
		ShownKills = nil,
		KickAt = -math.huge,
		PunchAt = -math.huge,
		SprayedAt = -math.huge,
		Color = nil,
	}
end

-- (Chat 42) The colour a feed row shows behind its icon: the designer's row (Group 353: its Band) is white
-- art darkened by a UIGradient (a pictogram's holes take this ink, so they read as holes).
local function rowInk(row: GuiObject): Color3
	local band = row:FindFirstChild("Band")
	local frame = if band ~= nil and band:IsA("GuiObject") then band else row
	local base = frame.BackgroundColor3
	local gradient = frame:FindFirstChildOfClass("UIGradient")
	if gradient == nil then
		return base
	end
	local keypoints = gradient.Color.Keypoints
	local middle = keypoints[1].Value:Lerp(keypoints[#keypoints].Value, 0.5)
	return Color3.new(base.R * middle.R, base.G * middle.G, base.B * middle.B)
end

local function buildFeedRow(template: GuiObject, index: number): FeedRow
	local frame = template:Clone()
	frame.Name = "Line" .. index
	frame.Visible = false
	local weapon = Ui.image(frame, "Weapon")
	if weapon ~= nil then
		-- the authored icon is a placeholder, hidden before the screen's first fade records its transparencies
		-- (UiScreens Transitions write the recorded values back when a fade ends)
		weapon.ImageTransparency = 1
	end
	-- Wider weapon slot for the model (guns are long), names hugging it from both sides. (2026-10-08) A
	-- GameplayPolishing2.0 pill keeps its authored slots: fitRow lays the group out when it is drawn.
	local polished = template:GetAttribute("FeedStyle") == "Polishing2"
	local killer = Ui.gui(frame, "Killer")
	local victim = Ui.gui(frame, "Victim")
	if weapon ~= nil and not polished then
		weapon.Position = UDim2.fromScale(0.375, weapon.Position.Y.Scale)
		weapon.Size = UDim2.fromScale(0.2, weapon.Size.Y.Scale)
	end
	if killer ~= nil and not polished then
		killer.Position = UDim2.fromScale(0.03, killer.Position.Y.Scale)
		killer.Size = UDim2.fromScale(0.335, killer.Size.Y.Scale)
	end
	if victim ~= nil then
		if not polished then
			victim.Position = UDim2.fromScale(0.64, victim.Position.Y.Scale)
			victim.Size = UDim2.fromScale(0.33, victim.Size.Y.Scale)
		end
		for _, label in victim:GetChildren() do
			if label:IsA("TextLabel") then
				label.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	end
	-- (Chat 42) No headshot mark: the row says who, with what, whom. What made the kill is the weapon's
	-- model (WeaponIcon) or, without one (specials, the sea, retired weapons), a white UI/Icons pictogram
	-- centred in the same slot: a square holder (Icons.set rebuilds only the inner icon's children) a little
	-- taller than the slot, like the models; its holes (eyes, cut-outs) take the row's own dark ink.
	local pictogram: Frame? = nil
	local pictogramIcon: Frame? = nil
	if weapon ~= nil then
		local holder = Instance.new("Frame")
		holder.Name = "Pictogram"
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.Size = UDim2.fromScale(1, FEED_PICTOGRAM_SCALE)
		holder.ZIndex = weapon.ZIndex + 1
		holder.Visible = false
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.Parent = holder
		pictogramIcon = Icons.create(holder, FEED_FALLBACK_ICON, WHITE, rowInk(frame), { ZIndex = holder.ZIndex })
		holder.Parent = weapon
		pictogram = holder
	end
	local outline = Ui.find(frame, "Outline")
	local stroke = if outline ~= nil then outline:FindFirstChildOfClass("UIStroke") else nil
	return {
		Frame = frame,
		Killer = killer,
		Victim = victim,
		Weapon = weapon,
		Pictogram = pictogram,
		PictogramIcon = pictogramIcon,
		Outline = stroke,
		ItemId = nil,
		Index = index,
		Drawn = "",
		Polished = polished,
		WeaponWidth = if weapon ~= nil then weapon.Size.X.Scale else 0,
		FitKiller = "",
		FitVictim = "",
		FitSize = Vector2.zero,
		SlideX = 0,
		SlideVX = 0,
		SlideY = frame.Position.Y.Scale,
		SlideVY = 0,
		TargetY = frame.Position.Y.Scale,
		Leaving = false,
		Look = "Normal",
		LookAt = -math.huge,
		LookMine = false,
		LookBase = FeedLook.capture(frame, polished), -- (2026-10-16, D25) before any row is drawn: the template's look
	}
end

function GameplayScreen.new(options: Options): GameplayScreen
	local gui = options.Gui
	local root = gui:FindFirstChild("Screen") or gui
	local redesign = gui:GetAttribute("Redesign") == true -- (2026-10-11, HUD redesign) read once, at bind
	-- (2026-10-19, Trythis K1-K6) Screen.KillFeed FeedStyle = "Strip": rows built in code (StripFeed), 5 for 8 s
	local stripFeed = StripFeed.enabled(Ui.gui(root, "KillFeed"))
	local fields: Fields = {
		_gui = gui,
		_store = options.Store,
		_options = options,
		_root = root,
		_connections = {},
		_teamColors = gui:GetAttribute("TeamColors") ~= false,
		_redesign = redesign,
		_hudMotion = if redesign then options.Motion else nil,
		_rdTop = if redesign then GameplayScreen._rdNew() else nil,
		_ammoCount = gui:GetAttribute("AmmoCount") ~= false,
		_mode = Ui.gui(root, "ModeLabel.Mode"),
		_goal = Ui.gui(root, "Top.GoalLabel.Goal"),
		_goalUpper = false,
		_toast = nil,
		_toastText = nil,
		_modeKey = "",
		_left = sideOf(Ui.find(root, "Top.TopBar.LimeScore")),
		_right = sideOf(Ui.find(root, "Top.TopBar.MagentaScore")),
		_timer = Ui.gui(root, "Top.TopBar.Timer.Time"),
		_timerKey = "",
		_timerColor = nil,
		_cards = {},
		_slotHomes = {},
		_barAt = -math.huge,
		_barVersion = -1,
		_barSignature = "",
		_barView = nil,
		_feedFrame = Ui.gui(root, "KillFeed"),
		_feedTemplate = Ui.gui(root, "KillFeed.Kill1"),
		-- (2026-10-11) R5: 4 rows; (2026-10-16, GameplayHUDNew §7) that layout's feed: 5 rows for 8 s
		_feed = if stripFeed
			then FeedModel.new(StripFeed.Rows, StripFeed.Life)
			elseif gui:GetAttribute("Layout") == GameplayScreen.HudNewLayout
			then FeedModel.new(GameplayScreen.HudNewFeedRows, GameplayScreen.HudNewFeedLifetime)
			else FeedModel.new(if redesign then GameplayScreen.RedesignFeedRows else nil),
		_rows = {},
		_rowStep = 0.547,
		_rowHome = UDim2.new(),
		_reticle = Ui.image(root, "Crosshair.Reticle"),
		_rig = nil,
		_inkFill = Ui.gui(root, "Crosshair.InkTank.Fill") or Ui.gui(root, "InkTank.Bar.Fill"),
		_inkShown = -1,
		_inkFillHeight = UDim.new(0.565, 0),
		_tank = nil,
		_tankUsedAt = -math.huge,
		_tankLast = nil,
		_tankSlot = nil,
		_tankShow = 0,
		_tankFull = true,
		_tankReloadFrom = nil,
		_tankReloadEnded = -math.huge,
		_bubbles = {},
		_bubbleAt = 0,
		_tankRefilling = false,
		_tankLooks = {},
		_enemyBorder = nil,
		_enemyLooks = {},
		_enemyTinted = {},
		_enemyShow = 0,
		_enemyHome = nil,
		_rdAim = nil,
		_ammo = nil,
		_reloadBar = nil,
		_reloadFill = nil,
		_reloadSeenAt = nil,
		_points = Ui.gui(root, "Crosshair.Points"),
		_pointsUntil = 0,
		_items = {},
		_special = nil,
		_specialKey = "",
		_specialShine = nil,
		_health = Ui.gui(root, "Loadout.HealthBar") or Ui.gui(root, "HealthBar"),
		_healthFill = Ui.gui(root, "Loadout.HealthBar.Fill") or Ui.gui(root, "HealthBar.Fill"),
		_healthGhost = nil,
		_healthFlash = nil,
		_healthFlashLooks = {},
		_healthGlow = nil,
		_healthFlashAt = -math.huge,
		_healthText = nil,
		_hpShown = -1,
		_ghostWidth = 1,
		_ghostHoldUntil = 0,
		_flashUntil = 0,
		_lastHp = nil,
		_controls = Ui.gui(root, "Controls"),
		_actions = Ui.gui(root, "Actions"),
		_loadout = Ui.gui(root, "Loadout"),
		_loadoutHome = nil,
		_panel = Ui.gui(root, "WeaponPanel"),
		_panelSlots = {},
		_panelHighlight = Ui.gui(root, "WeaponPanel.Highlight"),
		_panelName = Ui.gui(root, "WeaponPanel.Highlight.GunName"),
		_panelKey = "",
		_panelWeapon = nil,
		_panelActive = nil,
		_panelPops = {},
		_keyBar = Ui.gui(root, "KeyBar"),
		_inspectRow = Ui.gui(root, "Controls.InspectKey"), -- (2026-10-10, gun inspect)
		_inspectCap = Ui.gui(root, "Controls.InspectKey.Keycap"),
		_inspecting = false,
		_inspectBumpAt = -math.huge,
		_inspectBumps = 0,
		_lobbyRow = Ui.gui(root, "Controls.LobbyKey"), -- (2026-10-11)
		_lobbyCap = Ui.gui(root, "Controls.LobbyKey.Keycap"),
		_lobbyLabel = Ui.gui(root, "Controls.LobbyKey.Label"),
		_lobbyText = "",
		_lobbyTone = "Idle",
		_device = nil,
		_mapOpen = false,
		_now = 0,
		_killFill = Ui.gui(root, "Killstreak.Bar.Fill"),
		_killLabel = Ui.gui(root, "Killstreak.Label"),
		_killShown = -1,
		_killText = "",
		_killReady = false,
		_loadoutColumn = nil,
		_deviceLayouts = {},
		_minimap = Ui.gui(root, "Minimap"),
		_minimapKey = Ui.gui(root, "Minimap.Keycap"),
		_minimapLabel = Ui.gui(root, "Minimap.Pill.Label"),
		_minimapLabelHome = nil,
		_minimapContent = nil,
		-- (2026-10-11, HUD redesign) the redesigned HUD is the ink-splat motion language: Goo only without Redesign
		_motion = if gui:GetAttribute("MotionStyle") == "Goo" and not redesign then "Goo" else "Splat",
		_spray = nil,
		_hitInk = nil,
		_strip = nil, -- (2026-10-19, Trythis) built with the feed rows below
		_stripErrors = 0,
		_refusedAt = -math.huge,
		_feedEvents = {},
	}
	local self = setmetatable(fields, GameplayScreen)
	-- (2026-10-09) Splat motion: the bursts behind the score boxes and the droplet layer
	if self._motion == "Splat" then
		addBurst(self._left, InkSplat.Art.Splats[2])
		addBurst(self._right, InkSplat.Art.Splats[4])
		self._spray = InkSplat.Spray.new(InkSplat.layer(root, "InkFx", 15))
	end
	local mapLabel = self._minimapLabel
	if mapLabel ~= nil then
		self._minimapLabelHome = mapLabel.Position
	end
	-- (2026-10-06, Gameplay Polishing) the parts other modules drive start hidden; parts with a touch place
	for _, name in RUNTIME_PARTS do
		local part = Ui.gui(root, name)
		if part ~= nil then
			part.Visible = false
		end
	end
	for _, child in root:GetChildren() do
		local touchPosition = child:GetAttribute("TouchPosition")
		if child:IsA("GuiObject") and typeof(touchPosition) == "UDim2" then
			local touchSize = child:GetAttribute("TouchSize")
			table.insert(self._deviceLayouts, {
				Frame = child,
				Position = child.Position,
				Size = child.Size,
				TouchPosition = touchPosition,
				TouchSize = if typeof(touchSize) == "UDim2" then touchSize else child.Size,
			})
		end
	end

	-- Goal text: the designer's GoalLabel, else a copy of the mode text under the mode name.
	local mode = self._mode
	-- (Group 356) a designer goal written in capitals ("FIRST TO 200!") shows the goal in capitals
	local authoredGoal = Ui.getText(self._goal)
	if string.find(authoredGoal, "%a") ~= nil and string.upper(authoredGoal) == authoredGoal then
		self._goalUpper = true
	end
	Ui.setText(self._goal, "")
	if mode ~= nil then
		local goal = if self._goal == nil then copyText(mode, "Goal") else nil
		if goal ~= nil then
			goal.Position = UDim2.new(mode.Position.X.Scale, mode.Position.X.Offset, mode.Position.Y.Scale + 1.02, 0)
			goal.Size = UDim2.new(mode.Size.X.Scale * 0.8, 0, mode.Size.Y.Scale * 0.72, 0)
			Ui.setTextColor(goal, YELLOW)
			Ui.setText(goal, "")
			self._goal = goal
			self._goalUpper = true
		end
		-- Short call-outs (UIController:ShowCallout) under the kill bar, in the mode label's style.
		local toast = copyText(mode, "Toast", root)
		if toast ~= nil then
			-- (Group 356) an authored ToastSlot (under the kill bar) places the call-outs
			local toastSlot = Ui.gui(root, "ToastSlot")
			toast.AnchorPoint = if toastSlot ~= nil then toastSlot.AnchorPoint else Vector2.new(0.5, 0)
			toast.Position = if toastSlot ~= nil then toastSlot.Position else UDim2.fromScale(0.5, 0.33)
			toast.Size = if toastSlot ~= nil then toastSlot.Size else UDim2.fromScale(0.42, 0.042)
			toast.Visible = false
			for _, label in toast:GetChildren() do
				if label:IsA("TextLabel") then
					label.TextXAlignment = Enum.TextXAlignment.Center
				end
			end
			self._toast = toast
		end
	end

	-- Kill bar cards (slot order: LimePlayer1..5 then MagentaPlayer1..5 = ranks 1..10).
	local roster = Ui.find(root, "Top.Roster")
	for _, prefix in { "LimePlayer", "MagentaPlayer" } do
		for index = 1, 5 do
			local frame = Ui.gui(roster, prefix .. index)
			if frame ~= nil then
				local card = buildCard(frame)
				table.insert(self._cards, card)
				table.insert(self._slotHomes, card.Home)
				frame.Visible = false
			end
		end
	end

	-- Kill feed rows (the two authored lines are the look; runtime copies of Kill1 are shown).
	local feedFrame = self._feedFrame
	local template = self._feedTemplate
	if feedFrame ~= nil and template ~= nil and not stripFeed then
		self._rowHome = template.Position
		local second = Ui.gui(feedFrame, "Kill2")
		if second ~= nil then
			self._rowStep = second.Position.Y.Scale - template.Position.Y.Scale
			second.Visible = false
		end
		template.Visible = false
		for index = 1, self._feed.MaxItems + 1 do
			local row = buildFeedRow(template, index)
			row.Frame.Parent = feedFrame
			table.insert(self._rows, row)
		end
	end
	-- (2026-10-19, Trythis K1-K6) the strip feed: its rows are built in code; one that can't be built leaves no rows
	if feedFrame ~= nil and stripFeed then
		local ok, built = pcall(StripFeed.new, { Feed = feedFrame, Gui = gui, Store = self._store, Root = root })
		if ok then
			self._strip = built
		else
			warn("[GameplayScreen] the strip kill feed could not be built: " .. tostring(built))
		end
	end
	-- (2026-10-11, HUD redesign) the top's runtime parts: the cards' rings, the clock's heat, the shines
	if self._rdTop ~= nil then
		GameplayScreen._rdBind(self)
	end

	-- Crosshair: ink fill height, ammo text + reload bar (copies of the Points text style), points.
	local fill = self._inkFill
	if fill ~= nil then
		self._inkFillHeight = fill.Size.Y
		local tank = fill.Parent
		if tank ~= nil and tank:IsA("GuiObject") then
			self._tank = tank
			tank.Visible = false -- (2026-10-07) shown while the gun is used
			-- (2026-10-07, user request) it fades in and out: every transparency of the gauge, from its designed value
			for _, part in { tank :: Instance, table.unpack(tank:GetDescendants()) } do
				if part:IsA("GuiObject") then
					table.insert(self._tankLooks, { Object = part, Property = "BackgroundTransparency", Base = part.BackgroundTransparency })
					if part:IsA("ImageLabel") or part:IsA("ImageButton") then
						table.insert(self._tankLooks, { Object = part, Property = "ImageTransparency", Base = (part :: any).ImageTransparency })
					end
				elseif part:IsA("UIStroke") then
					table.insert(self._tankLooks, { Object = part, Property = "Transparency", Base = part.Transparency })
				end
			end
		end
	end
	-- (2026-10-12, crosshair redesign) The crosshair is CrosshairRig's (a crosshair per weapon class, the ink gauge under
	-- it, the squid tilt) unless the Crosshair box says CrosshairStyle = "Classic". The old reticle and the vertical tank
	-- stay hidden: their numbers still run (the bloom, the gauge's share and fade feed the rig). A rig that can't be built
	-- leaves the classic crosshair.
	local rigHolder = Ui.gui(root, "Crosshair")
	if rigHolder ~= nil and rigHolder:GetAttribute("CrosshairStyle") ~= "Classic" then
		local ok, rig = pcall(CrosshairRig.new, rigHolder)
		if ok and rig ~= nil then
			self._rig = rig
			if self._reticle ~= nil then
				(self._reticle :: ImageLabel).Visible = false
			end
		else
			warn("[GameplayScreen] CrosshairRig could not be built, the classic crosshair stays: " .. tostring(rig))
		end
	end
	-- (2026-10-07, user request) Screen.EnemyInkBorder: the death screen's gooey border, shown in the enemy's ink
	-- while the player stands in enemy ink (an extra "taking damage" cue). White art painted with the ink; its
	-- "NoTint" Shine layers stay white.
	local enemyBorder = Ui.gui(root, "EnemyInkBorder")
	if enemyBorder ~= nil then
		self._enemyBorder = enemyBorder
		self._enemyHome = enemyBorder.Size
		enemyBorder.Visible = false
		for _, part in enemyBorder:GetDescendants() do
			if part:IsA("ImageLabel") then
				table.insert(self._enemyLooks, { Object = part, Property = "ImageTransparency", Base = part.ImageTransparency })
				if part:GetAttribute("NoTint") ~= true then
					table.insert(self._enemyTinted, part)
				end
			end
		end
		-- (2026-10-16, D26) the hit goo, the drips' ooze and the dropping ink: a runtime copy of the border over it and a
		-- drops layer over that (HitInk); one that can't be built leaves the border as it was
		local ok, hitInk = pcall(HitInk.new, enemyBorder)
		if ok then
			self._hitInk = hitInk
		else
			warn("[GameplayScreen] HitInk could not be built, the enemy-ink border stays as it was: " .. tostring(hitInk))
		end
	end
	local crosshair = Ui.gui(root, "Crosshair")
	local pointsLabel = Ui.gui(root, "Crosshair.Points.Label")
	if crosshair ~= nil and pointsLabel ~= nil then
		-- (Group 356) an authored Crosshair.AmmoSlot (centre-anchored) places the ammo text, the reload bar under it
		local slot = Ui.gui(crosshair, "AmmoSlot")
		local ammo = copyText(pointsLabel, "Ammo", crosshair)
		if ammo ~= nil then
			ammo.AnchorPoint = Vector2.new(0.5, 0.5)
			ammo.Position = if slot ~= nil then slot.Position else UDim2.fromScale(0.5, 0.86)
			ammo.Size = if slot ~= nil then slot.Size else UDim2.fromScale(0.62, 0.15)
			ammo.Visible = false
			Ui.setTextColor(ammo, WHITE)
			self._ammo = ammo
		end
		local bar = Instance.new("Frame")
		bar.Name = "ReloadBar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = if slot ~= nil then slot.Position + UDim2.fromScale(0, slot.Size.Y.Scale * 0.75) else UDim2.fromScale(0.5, 0.965)
		bar.Size = UDim2.fromScale(0.42, 0.034)
		bar.BackgroundColor3 = OUTLINE
		bar.BorderSizePixel = 0
		bar.Visible = false
		bar.ZIndex = 3
		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UDim.new(0.5, 0)
		barCorner.Parent = bar
		local barFill = Instance.new("Frame")
		barFill.Name = "Fill"
		barFill.BackgroundColor3 = WHITE
		barFill.BorderSizePixel = 0
		barFill.Size = UDim2.fromScale(0, 1)
		barFill.ZIndex = 4
		barCorner:Clone().Parent = barFill
		barFill.Parent = bar
		bar.Parent = crosshair
		self._reloadBar = bar
		self._reloadFill = barFill
	end
	local points = self._points
	if points ~= nil then
		points.Visible = false
	end

	-- Loadout: weapon slots, special, health.
	for slot = 1, 3 do
		local button = Ui.find(root, "Loadout.Item" .. slot .. "Btn")
		if button ~= nil and button:IsA("GuiButton") then
			button.Selectable = false -- pads switch with LB / RB, never by GUI selection
			-- Grow about the centre (the authored anchor is the top-left corner).
			local size = button.Size
			local anchor = button.AnchorPoint
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Position = button.Position
				+ UDim2.new(size.X.Scale * (0.5 - anchor.X), size.X.Offset * (0.5 - anchor.X), size.Y.Scale * (0.5 - anchor.Y), size.Y.Offset * (0.5 - anchor.Y))
			local item: Item = {
				Button = button,
				Blob = Ui.image(button, "Blob"),
				Weapon = Ui.image(button, "Weapon"),
				Well = Ui.gui(button, "Well"),
				BaseSize = size,
				WeaponKey = "?",
				StateKey = "",
				Keycap = Ui.gui(button, "Keycap"),
				KeycapHome = nil,
			}
			local keycap = item.Keycap
			if keycap ~= nil then
				item.KeycapHome = { Position = keycap.Position, Size = keycap.Size }
			end
			clearPlate(item.Well)
			if item.Weapon ~= nil then
				-- the authored art is a placeholder (the model shows), hidden before the screen's first fade
				-- records its transparencies (as the feed rows' icons)
				(item.Weapon :: ImageLabel).ImageTransparency = 1
			end
			table.insert(self._items, item)
			local handle = UiFx.Button(button, { HoverSound = false })
			table.insert(
				self._connections,
				(handle.Activated :: any):Connect(function()
					local switch = self._options.SwitchSlot
					if switch ~= nil then
						switch(slot)
					end
				end)
			)
		end
	end
	local special = Ui.find(root, "Loadout.SpecialBtn")
	if special ~= nil and special:IsA("GuiButton") then
		special.Selectable = false
		self._special = special
	end
	local health = self._health
	local healthFill = self._healthFill
	if health ~= nil and healthFill ~= nil then
		healthFill.ZIndex = 3
		local ghost = Instance.new("Frame")
		ghost.Name = "Ghost"
		ghost.BorderSizePixel = 0
		ghost.BackgroundColor3 = HEALTH_GHOST -- (2026-10-07) the enemy bars' near-white lost health
		ghost.BackgroundTransparency = 0.05
		ghost.Size = healthFill.Size
		ghost.Position = healthFill.Position
		ghost.AnchorPoint = healthFill.AnchorPoint
		ghost.ZIndex = 2
		local fillCorner = healthFill:FindFirstChildOfClass("UICorner")
		if fillCorner ~= nil then
			fillCorner:Clone().Parent = ghost
		end
		ghost.Parent = health
		self._healthGhost = ghost
		-- (2026-10-07) HealthBar.Flash (Core + Glow, a copy of the enemy bar's): the hit line, faded by _stepHealth
		local flash = Ui.gui(health, "Flash")
		if flash ~= nil then
			self._healthFlash = flash
			self._healthGlow = Ui.gui(flash, "Glow")
			flash.Visible = false
			flash.ZIndex = 4
			for _, part in { flash :: Instance, table.unpack(flash:GetDescendants()) } do
				if part:IsA("GuiObject") and part.BackgroundTransparency < 1 then
					table.insert(self._healthFlashLooks, { Object = part, Base = part.BackgroundTransparency })
				end
			end
		end
		-- (Group 353 has no slot numbers: the HP number then copies the crosshair's Points text)
		local slotText = Ui.gui(root, "Loadout.Item1Btn.Slot") or Ui.gui(root, "Crosshair.Points.Label")
		local value = copyText(slotText, "Value", health)
		if value ~= nil then
			Ui.setTextColor(value, WHITE)
			value.AnchorPoint = Vector2.new(1, 0.5)
			-- (2026-10-09, user request: "Make the text smaller in the health bar") inside the bar, not over it
			value.Position = UDim2.fromScale(0.975, 0.5)
			value.Size = UDim2.fromScale(GameplayScreen.HealthTextSize.X, GameplayScreen.HealthTextSize.Y)
			value.ZIndex = 5
			for _, label in value:GetChildren() do
				if label:IsA("TextLabel") then
					label.TextXAlignment = Enum.TextXAlignment.Right
					label.ZIndex = 5 + (if label.Name == "Text" then 1 else 0)
					-- (2026-10-10) no outline, no shadow copy; the digits a little see-through
					for _, stroke in label:GetChildren() do
						if stroke:IsA("UIStroke") then
							stroke.Enabled = false
						end
					end
					if label.Name == "Shadow" then
						label.Visible = false
					else
						label.TextTransparency = GameplayScreen.HealthTextTransparency
					end
				end
			end
			self._healthText = value
		end
	end
	local loadout = self._loadout
	if loadout ~= nil then
		self._loadoutHome = { Position = loadout.Position, Anchor = loadout.AnchorPoint }
	end
	-- (Group 356) a column loadout (slots stacked, taller than wide) is laid out as a row on touch (_layoutLoadout)
	local loadoutRatio = if loadout ~= nil then loadout:FindFirstChildOfClass("UIAspectRatioConstraint") else nil
	if loadout ~= nil and loadoutRatio ~= nil and loadoutRatio.AspectRatio < 1 and #self._items > 1 then
		local count = #self._items
		local first = self._items[1].BaseSize
		local homes = {}
		for _, item in self._items do
			table.insert(homes, { Position = item.Button.Position, Size = item.BaseSize })
		end
		local size = loadout.Size
		local grow = 1.25 -- thumbs: the row's slots are a little larger than the column's
		self._loadoutColumn = {
			Size = size,
			Aspect = loadoutRatio.AspectRatio,
			Items = homes,
			RowSize = UDim2.fromScale(count * first.X.Scale * size.X.Scale * grow, first.Y.Scale * size.Y.Scale * grow),
			RowAspect = count * first.X.Scale * loadoutRatio.AspectRatio / math.max(first.Y.Scale, 1e-6),
		}
	end

	-- (2026-10-08) the plate's list: Slot1-3 (each gun scales in its own UIScale); the name pops when the gun
	-- changes; no sample name before the first gun
	local panel = self._panel
	if panel ~= nil then
		for index = 1, 3 do
			local frame = Ui.gui(panel, "Slot" .. index)
			if frame == nil then
				break
			end
			local gun = Ui.gui(frame, "Gun")
			table.insert(self._panelSlots, {
				Frame = frame,
				Gun = gun,
				Key = Ui.gui(frame, "Key"),
				Scale = if gun ~= nil then Ui.scaleOf(gun, "SlotScale") else nil,
				WeaponKey = "",
				StateKey = "",
			})
		end
	end
	if self._panelName ~= nil then
		table.insert(self._panelPops, Ui.scaleOf(self._panelName :: GuiObject, "PanelPop"))
	end
	Ui.setText(self._panelName, "")

	-- Hints the game does not have yet (Group 356: quick melee as well). (2026-10-10, gun inspect) Inspect is no
	-- longer one of them: hidden until the first frame knows the device (_stepDevice shows it where it has a key).
	for _, path in { "Controls.EmoteKey", "Controls.SlideKey", "Actions.ScoreboardKey", "Actions.QuickMeleeKey" } do
		local hint = Ui.gui(root, path)
		if hint ~= nil then
			hint.Visible = false
		end
	end
	if self._inspectRow ~= nil then
		(self._inspectRow :: GuiObject).Visible = false
	end
	-- (2026-10-11) "Lobby [L]": hidden until the first frame knows the device (_stepDevice); a click on the row's Hit
	-- button is a press of L
	if self._lobbyRow ~= nil then
		(self._lobbyRow :: GuiObject).Visible = false
		local hit = Ui.find(self._lobbyRow, "Hit")
		if hit ~= nil and hit:IsA("GuiButton") then
			table.insert(self._connections, hit.Activated:Connect(function()
				local lobby = self._options.Lobby
				if lobby ~= nil then
					lobby()
				end
			end))
		end
	end
	-- (Group 356) "Ready (F)" shows only when the special is full
	local killLabel = self._killLabel
	if killLabel ~= nil then
		killLabel.Visible = false
	end
	-- (2026-10-11, HUD redesign) the aim area and the bottom row on a Redesign screen (GameplayScreen._buildAim)
	self._rdAim = GameplayScreen._buildAim(self)
	return self
end

------------------------------------------------------------------------------------------------
-- Parts
------------------------------------------------------------------------------------------------

function GameplayScreen._stepMode(self: GameplayScreen)
	local match = self._store.Match
	local rotation = self._store.Rotation
	local modeId = match.ModeId or (if rotation ~= nil then rotation.ModeId else nil)
	local goal = GameplayScreen.goalText(modeId, match.ScoreLimit)
	local key = tostring(modeId) .. "|" .. tostring(goal)
	if key == self._modeKey then
		return
	end
	self._modeKey = key
	Ui.setText(self._mode, string.upper(Catalog.modeName(modeId)))
	Ui.setText(self._goal, if goal == nil then "" elseif self._goalUpper then string.upper(goal) else goal)
end

local function stepSide(side: Side, teamId: number, store: Store, leading: boolean, tint: boolean, now: number, splat: boolean)
	if side.Box == nil then
		return
	end
	local color = store:TeamColor(teamId)
	if side.TeamId ~= teamId or side.Color ~= color then
		side.TeamId = teamId
		side.Color = color
		if tint then
			paint(side.Blob, lighten(color, 0.08))
			for _, drip in side.Drips do
				paint(drip, color)
			end
			if side.Glow ~= nil then
				side.Glow.ImageColor3 = color
			end
		end
	end
	local score = store.Match.TeamScores[teamId] or 0
	if side.Value ~= score then
		local first = side.Value == nil
		side.Value = score
		Ui.setText(side.Score, Format.thousands(score))
		if not first then
			if splat then
				side.ScoredAt = now -- (2026-10-09) the punch, the burst and the droplets (_stepSplats)
			else
				-- (2026-10-05) a point: the team's whole score box (splat, droplets, number) pops, ×1.10 and straight
				-- back in ≈0.19 s like the user's reference video (the number used to pop on its own)
				Ui.bump(side.Box :: GuiObject, GameplayScreen.ScoreBump, GameplayScreen.ScoreBumpTime)
				side.KickAt = now -- (2026-10-08) and wiggles
			end
		end
	end
	if side.Glow ~= nil then
		local target = if leading then 0.25 else 0.7
		if math.abs(side.Glow.ImageTransparency - target) > 0.01 then
			tween(side.Glow, 0.4, { ImageTransparency = target })
		end
	end
end

function GameplayScreen._stepScores(self: GameplayScreen, now: number)
	local store = self._store
	local mine = store:LocalTeam()
	local leftId = if mine == 2 then 2 else 1
	local rightId = if leftId == 1 then 2 else 1
	local leftScore = store.Match.TeamScores[leftId] or 0
	local rightScore = store.Match.TeamScores[rightId] or 0
	local splat = self._motion == "Splat"
	stepSide(self._left, leftId, store, leftScore > rightScore, self._teamColors, now, splat)
	stepSide(self._right, rightId, store, rightScore > leftScore, self._teamColors, now, splat)
end

-- Seconds left in the round (nil = no clock).
function GameplayScreen.remaining(store: Store, serverNow: number): number?
	local rotation = store.Rotation
	local endsAt: number? = nil
	if rotation ~= nil and rotation.Phase == "Round" and type(rotation.RoundEndsAt) == "number" then
		endsAt = rotation.RoundEndsAt
	end
	local match = store.Match
	if endsAt == nil then
		local phase = match.Phase
		if phase == "Playing" or phase == "FinalPhase" then
			endsAt = match.MatchEndsAt or match.PhaseEndsAt
		elseif phase == "Intro" then
			endsAt = match.MatchEndsAt
		elseif phase == "Ended" or phase == "Results" then
			return 0
		end
	end
	if endsAt == nil then
		return nil
	end
	return math.max(0, endsAt - serverNow)
end

function GameplayScreen._stepTimer(self: GameplayScreen, frame: FrameInfo)
	local timer = self._timer
	if timer == nil then
		return
	end
	local remaining = GameplayScreen.remaining(self._store, frame.ServerNow)
	local text = if remaining ~= nil then TimerModel.format(remaining) else "--:--"
	if self._store.Match.Overtime then
		text = "+" .. text
	end
	if text ~= self._timerKey then
		local style = if remaining ~= nil then TimerModel.style(remaining, nil) else "Normal"
		self._timerKey = text
		Ui.setText(timer, text)
		local color = if style == "FinalTen" then RED elseif style == "LastMinute" then YELLOW else WHITE
		-- (2026-10-11, HUD redesign) R7: pink from 3 s (the clock's splat is red by then)
		if self._rdTop ~= nil and remaining ~= nil and remaining > 0 and TimerModel.wholeSeconds(remaining) <= 3 then
			color = GameplayScreen.ClockPink
		end
		if color ~= self._timerColor then
			self._timerColor = color
			Ui.setTextColor(timer, color)
		end
		-- (2026-10-11, HUD redesign) with Redesign the number stamps as each second begins (_stepRedesignTop)
		if style == "FinalTen" and remaining ~= nil and remaining > 0 and self._rdTop == nil then
			Ui.pop(timer, 1.35, 0.32)
		end
	end
end

-- The kill bar participants (present combatants on a team).
function GameplayScreen.barEntries(store: Store): { KillBarModel.Entry }
	local entries: { KillBarModel.Entry } = {}
	for _, entry in store:Participants() do
		table.insert(entries, {
			Id = entry.Id,
			Name = store:Name(entry.Id),
			TeamId = entry.TeamId,
			Kills = entry.Kills,
			Deaths = entry.Deaths,
			Assists = entry.Assists,
		})
	end
	return entries
end

local function drawCard(
	card: Card,
	slot: KillBarModel.Slot,
	store: Store,
	tint: boolean,
	now: number,
	splat: boolean?,
	redesign: boolean? -- (2026-10-11, HUD redesign) the blob's paint, the photo's grey and the X are _stepRedesignTop's
)
	local entry = store:Get(slot.Entry.Id)
	if entry == nil then
		return
	end
	-- (2026-10-08, user request) the player scored: their card pops like a team's score box, and wiggles
	local shownKills = card.ShownKills
	if card.ShownId == entry.Id and shownKills ~= nil and entry.Kills > shownKills then
		if splat then
			card.PunchAt = now -- (2026-10-09) the punch and the droplets (_stepSplats)
		else
			Ui.bump(card.Frame, GameplayScreen.CardBump, GameplayScreen.CardBumpTime, "HudCard")
			card.KickAt = now
		end
	end
	card.ShownId = entry.Id
	card.ShownKills = entry.Kills
	local avatar = if entry.AvatarUserId > 0 then entry.AvatarUserId elseif entry.UserId > 0 then entry.UserId else 0
	local color = store:TeamColor(entry.TeamId)
	card.Color = color
	local key = table.concat({
		tostring(slot.Rank),
		tostring(entry.Kills),
		tostring(entry.TeamId),
		color:ToHex(),
		tostring(avatar),
		entry.Name,
		if slot.IsLocal then "L" else "",
		if entry.Alive then "A" else "D",
	}, "|")
	if key == card.Key then
		return
	end
	card.Key = key
	if tint then
		if not redesign then
			paint(card.Blob, lighten(color, 0.1))
		end
		paint(card.Drip, color)
	end
	Ui.setText(card.Rank, KillBarModel.rankText(slot.Rank))
	Ui.setText(card.Score, tostring(math.floor(entry.Kills)))
	Ui.setTextColor(card.Score, if slot.IsLocal then YELLOW else WHITE)
	Ui.setTextColor(card.Rank, if slot.IsLocal then YELLOW else WHITE)
	local photo = card.Photo
	local initials = card.Initials
	if photo ~= nil then
		photo.Image = if avatar > 0 then Ui.headshot(avatar) else ""
		photo.Visible = avatar > 0
		if not redesign then
			photo.ImageColor3 = if entry.Alive then WHITE else Color3.fromRGB(110, 110, 120)
		end
	end
	if initials ~= nil then
		initials.Visible = avatar <= 0
		initials.Text = initialsOf(store:Name(entry.Id))
		initials.TextColor3 = lighten(color, 0.35)
	end
	if card.Dead ~= nil and not redesign then
		(card.Dead :: GuiObject).Visible = not entry.Alive
	end
end

function GameplayScreen._stepBar(self: GameplayScreen, frame: FrameInfo)
	if #self._slotHomes == 0 then
		return -- (2026-10-14, GameplayNew) no Top.Roster cards: Screens/GameplayNew draws the Ally / Enemy cards
	end
	local store = self._store
	local version = store.RosterVersion * 4096 + store.ColorVersion
	if version == self._barVersion or frame.Now - self._barAt < BAR_REFRESH then
		return
	end
	self._barAt = frame.Now
	self._barVersion = version
	local view = KillBarModel.rank(GameplayScreen.barEntries(store), store.Player.CombatantId)
	self._barView = view
	local signature = KillBarModel.signature(view)
	local colorKey = tostring(store.ColorVersion)
	local fullKey = signature .. "#" .. colorKey
	if fullKey == self._barSignature then
		-- Same ranking: only per-card details (alive state, avatar) may have changed.
		for index, slot in view.Slots do
			local card = self._cards[index]
			for _, candidate in self._cards do
				if candidate.Id == slot.Entry.Id then
					card = candidate
					break
				end
			end
			if card ~= nil then
				drawCard(card, slot, store, self._teamColors, frame.Now, self._motion == "Splat", self._rdTop ~= nil)
			end
		end
		return
	end
	self._barSignature = fullKey
	local wanted: { [number]: number } = {} -- id -> slot index
	for index, slot in view.Slots do
		wanted[slot.Entry.Id] = index
	end
	local free: { Card } = {}
	for _, card in self._cards do
		if card.Id == nil or wanted[card.Id :: number] == nil then
			card.Id = nil
			table.insert(free, card)
		end
	end
	-- Fewer than ten participants: the used slots are centred under the scores.
	local used = #view.Slots
	local homes = self._slotHomes
	local shift = 0
	if used < #homes and #homes >= 2 then
		shift = (#homes - used) * (homes[2].X.Scale - homes[1].X.Scale) / 2
	end
	for index, slot in view.Slots do
		local home = homes[index] + UDim2.fromScale(shift, 0)
		local card: Card? = nil
		for _, candidate in self._cards do
			if candidate.Id == slot.Entry.Id then
				card = candidate
				break
			end
		end
		if card ~= nil then
			if card.Frame.Position ~= home then
				tween(card.Frame, MOVE_TIME, { Position = home }, Enum.EasingStyle.Quint)
			end
		else
			card = table.remove(free, 1)
			if card ~= nil then
				card.Id = slot.Entry.Id
				card.Key = ""
				card.Frame.Position = home
				card.Frame.Visible = true
				-- (2026-10-11, HUD redesign) with Redesign it lands on its own (_stepRedesignTop: a Dot, no tween)
				if self._rdTop == nil and not UiFx.IsReducedMotion() then
					card.Scale.Scale = 0.55
					tween(card.Scale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
				end
			end
		end
		if card ~= nil then
			drawCard(card, slot, store, self._teamColors, frame.Now, self._motion == "Splat", self._rdTop ~= nil)
		end
	end
	for _, card in free do
		card.Frame.Visible = false
		card.Key = ""
	end
end

-- (2026-10-09) Splat motion (InkSplat): a team's point punches its score box with ink bursting behind it and droplets
-- flying off, and stamps its number; a player's kill punches their card with droplets in their ink.
function GameplayScreen._stepSplats(self: GameplayScreen, frame: FrameInfo)
	if self._motion ~= "Splat" then
		return
	end
	local now = frame.Now
	local reduced = UiFx.IsReducedMotion()
	local spray = self._spray
	local layer = if spray ~= nil then self._root:FindFirstChild("InkFx") else nil
	local origin = if layer ~= nil and layer:IsA("GuiObject") then layer.AbsolutePosition else Vector2.zero
	local punchEnd = InkSplat.punchEnd()
	for _, side in { self._left, self._right } do
		local box = side.Box
		if box == nil then
			continue
		end
		local age = now - side.ScoredAt
		local active = age >= 0 and age < math.max(punchEnd, InkSplat.burstEnd(), InkSplat.landEnd(InkSplat.Presets.Stamp))
		if active or side.SprayedAt ~= -math.huge then
			Ui.scaleOf(box, "HudPop").Scale = InkSplat.punch(age, GameplayScreen.ScorePunch, reduced)
			local burst = side.Burst
			if burst ~= nil then
				local pose = InkSplat.burst(age, reduced)
				burst.Visible = pose.Alpha > 0.002
				burst.ImageColor3 = side.Color or burst.ImageColor3
				burst.ImageTransparency = 1 - pose.Alpha
				Ui.scaleOf(burst, "InkScale").Scale = math.max(pose.Scale, 0.001)
			end
			local score = side.Score
			if score ~= nil then
				local stamp = InkSplat.Presets.Stamp
				Ui.scaleOf(score, "HudStamp").Scale = if age >= 0 and age < InkSplat.landEnd(stamp)
					then math.max(InkSplat.land(age, stamp, 1, 1.5, reduced).Scale, 0.001)
					else 1
			end
			if not active then
				side.SprayedAt = -math.huge -- settled: nothing to write until the next point
			end
		end
		if active and spray ~= nil and side.SprayedAt < side.ScoredAt then
			side.SprayedAt = side.ScoredAt
			local centre = box.AbsolutePosition + box.AbsoluteSize / 2 - origin
			spray:Launch(now, centre, box.AbsoluteSize.X * 0.45, side.Color or Color3.new(1, 1, 1), {
				Count = GameplayScreen.ScoreDroplets,
				Distance = { 0.15, 0.55 },
				Size = { 10, 22 },
			}, reduced)
		end
	end
	for _, card in self._cards do
		local age = now - card.PunchAt
		if age >= 0 and age < punchEnd + 0.1 then
			-- (2026-10-11, HUD redesign) with Redesign the punch is multiplied into the card's scale (_stepRedesignTop)
			if self._rdTop == nil then
				card.Scale.Scale = InkSplat.punch(age, GameplayScreen.CardPunch, reduced)
			end
			if spray ~= nil and card.SprayedAt < card.PunchAt and card.Frame.Visible then
				card.SprayedAt = card.PunchAt
				local frame = card.Frame
				local centre = frame.AbsolutePosition + frame.AbsoluteSize / 2 - origin
				spray:Launch(now, centre, frame.AbsoluteSize.X * 0.45, card.Color or Color3.new(1, 1, 1), {
					Count = GameplayScreen.CardDroplets,
					Distance = { 0.1, 0.45 },
					Size = { 8, 16 },
				}, reduced)
			end
		end
	end
	if spray ~= nil then
		spray:Step(now)
	end
end

-- (2026-10-08, user request: "more tween wiggle") the score boxes and the shown cards sway around their authored
-- tilt, each out of step with its neighbours; a point's kick swings wide and dies away. Still with reduced motion.
function GameplayScreen._stepWiggle(self: GameplayScreen, frame: FrameInfo)
	local reduced = UiFx.IsReducedMotion()
	local now = frame.Now
	for index, side in { self._left, self._right } do
		local box = side.Box
		if box ~= nil then
			local angle = if reduced then 0 else GameplayScreen.wiggleAngle(now, (index - 1) * 2.1, now - side.KickAt)
			-- (2026-10-11, HUD redesign) plus the match-start landing's turn
			box.Rotation = side.BaseRotation + angle + GameplayScreen._rdTurn(self, if index == 1 then "ScoreL" else "ScoreR", now)
		end
	end
	for index, card in self._cards do
		if card.Frame.Visible then
			local angle = if reduced
				then 0
				else GameplayScreen.wiggleAngle(now, index * 0.9, now - card.KickAt, GameplayScreen.WiggleCardIdle)
			card.Frame.Rotation = card.BaseRotation + angle + GameplayScreen._rdCardTurn(self, card, now)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Redesign: top bar, kill bar, kill feed
------------------------------------------------------------------------------------------------

--[[
	(2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §1 R3 / R5 / R7 and §2; the user's decisions D3, D4, D7,
	D9, D10, D12) With the screen's Redesign attribute (read once at bind; without it self._rdTop is nil and none of
	this runs):
	  * R3a  A splatted player's whole card greys: its blob's paint mixes toward CardGrey (by CardGreyMix) in
	         CardGreyIn s, its gloss dims to half, its photo greys; the X stamps in (from x DeadStampFrom) and
	         DeadDroplets droplets fly off in the splatter's ink. Back in: the X dries away, the colour returns in
	         CardGreyOut s and the card punches x BackPunch. What changed while the HUD was hidden shows at once.
	  * R3b  The viewer's card shows its YouRing / YouRingEdge and sits at x YouScale: the base of everything its
	         HudCard UIScale gets (landings, kill punches, the back-in punch), so it is never lost.
	  * A lead change (a tie is no leader) sweeps one shine across the new leader's score splat LeadShineDelay s
	    after the point.
	  * R7   The clock warms up: a red copy of the timer splat ("Heat") fades in over the last 30 s and is red in the
	         last 10 (clockHeat), where the number stamps as each second begins (clockStamp) and is ClockPink from
	         3 s; 1:00 and 0:30 punch the clock x ClockPunch.
	  * R5   The kill feed keeps RedesignFeedRows rows; a new row gets one shine FeedShineDelay s after it arrives.
	  * Presence (D10): MatchHud's HudMotion (options.Motion) lands the timer, the scores, the goal and mode labels,
	    the kill-bar cards (Card1..10 = slots 1..10) and the feed at match start. The pose's scale goes into the
	    part's one UIScale (HudPop on the score boxes, HudCard on the cards, else "HudMotion"), multiplied with the
	    part's own reactions; its turn is added to the authored Rotation (the score boxes' and the cards' in
	    _stepWiggle). Written while a part moves, then once at rest. Not the mode label on touch: MobileController
	    lays the MAP button out under the label's live rect.
	Everything is stepped here from Step (frame.Now; no TweenService), decoration at the InkSplat kit's speed (D9).
	Reduced motion: no stamps, punches, landings, droplets, shines or clock flashes (the greys and the heat show).
	With Redesign this section owns the cards' HudCard scale, their X and their blob / gloss / photo colours
	(drawCard, _stepBar and _stepSplats leave those alone).
]]

GameplayScreen.RedesignFeedRows = 4 -- (R5, D7) the kill feed's rows (FeedModel.MaxItems = 5 without Redesign)
GameplayScreen.CardGrey = Color3.fromRGB(118, 116, 132) -- (R3a) the ink a splatted player's card turns
GameplayScreen.CardGreyMix = 0.9
GameplayScreen.CardGreyIn = 0.25 -- s: a card greys ...
GameplayScreen.CardGreyOut = 0.3 -- s: ... and gets its colour back
GameplayScreen.DeadStampFrom = 1.8 -- (R3a) the X stamps in from this scale
GameplayScreen.DeadDroplets = 4
GameplayScreen.BackPunch = 1.14 -- (R3a) back in
GameplayScreen.YouScale = 1.08 -- (R3b, D4) the viewer's card
GameplayScreen.LeadShineDelay = 0.3 -- s after the point
GameplayScreen.LeadShine = { Duration = 0.7, Width = 0.18, Strength = 0.7 }
GameplayScreen.FeedShineDelay = 0.12 -- s after the row arrived
GameplayScreen.FeedShine = { Duration = 0.55, Width = 0.2, Strength = 0.55 }
GameplayScreen.ClockPink = Color3.fromRGB(255, 120, 130) -- (R7) the number from 3 s
GameplayScreen.ClockStampFrom = 1.4
GameplayScreen.ClockPunch = 1.1
GameplayScreen.ClockMarks = { 60, 30 } -- 1:00 and 0:30 punch the clock
local HEAT_OPACITY = 0.9 -- (R7) the red copy's opacity at full heat
local DEAD_PHOTO = Color3.fromRGB(110, 110, 120) -- the photo under the X (drawCard's grey without Redesign)
local GLOSS_DIM = 0.5 -- a grey card's gloss shows as at half its strength
local DEAD_DROPLET_DELAY = 0.05 -- s after the splat
local SPLATTER_MEMORY = 3 -- s a feed event names the splatter of a splat seen on the victim's card
local RESYNC_GAP = 1 -- s without a frame (the HUD was hidden): what changed meanwhile shows at once
local REST_POSE: HudMotion.Pose = { Scale = 1, Rotation = 0, Shown = true, Busy = false }
local CARD_KEYS: { string } = {} -- HudMotion's kill-bar keys by slot ("Card1" .. "Card10")
for slot = 1, 10 do
	CARD_KEYS[slot] = "Card" .. slot
end

-- A kill-bar card's redesign state (one per card frame; it follows the participant the card shows).
type RdCard = {
	Rings: { GuiObject }, -- YouRing, YouRingEdge (the template's; hidden but on the viewer's card)
	Gloss: ImageLabel?,
	GlossColor: Color3, -- the gloss's authored tint
	XBase: number, -- the X's authored ImageTransparency
	Id: number?, -- the participant the state follows (nil: the card is free)
	Alive: boolean,
	Grey: number, -- 0 team ink .. 1 grey
	GreyFrom: number,
	GreyTo: number,
	GreyAt: number,
	GreyTime: number,
	DeadAt: number, -- splatted: the X stamps in
	BackAt: number, -- back in: the X dries away, the card punches
	AppearAt: number, -- a participant newly on the card: it lands (a Dot)
	Slot: number?, -- its kill-bar slot (Card1..10)
	Local: boolean, -- the viewer's card
	Ringed: boolean?, -- the rings as last written
	PaintInk: Color3?, -- the blob's paint as last written: the ink and the grey step (1/64)
	PaintGrey: number,
	PhotoGrey: number, -- the photo's and the gloss's grey (and the gloss's ink) as last written
	PhotoInk: Color3?,
	Scale: number, -- HudCard as last written
	XShown: boolean, -- the X as last written
	XScale: number,
	XFade: number,
}

-- The top's redesign state (self._rdTop).
type RdTop = {
	Cards: { [Card]: RdCard },
	View: KillBarModel.View?, -- the bar view the slots were read from
	Splatters: { [number]: { Team: number, HasKiller: boolean, At: number } }, -- victim id -> the feed's splatter
	SteppedAt: number, -- the last frame
	LeadTeam: number?, -- the leading team last seen (0: a tie; nil: not seen yet)
	LeadShines: { [Side]: HudMotion.Shine },
	LeadPlays: number,
	LeadSide: string?,
	Timer: GuiObject?, -- Top.TopBar.Timer
	TimerRotation: number,
	Heat: ImageLabel?, -- the red copy of the timer's splat
	HeatValue: number,
	HeatWritten: number,
	ClockWhole: number?, -- the whole seconds shown last frame
	ClockPunchAt: number,
	StampWritten: number,
	Goal: GuiObject?, -- Top.GoalLabel
	GoalRotation: number,
	Mode: GuiObject?, -- ModeLabel
	ModeRotation: number,
	Feed: GuiObject?, -- KillFeed
	FeedRotation: number,
	RowShines: { [FeedRow]: HudMotion.Shine },
	RowShineAt: { [FeedRow]: number }, -- rows that got an item: when their shine starts
	RowShinePlays: number,
	Posed: { [string]: boolean }, -- presence keys that moved last frame
}

-- (R7) How red the clock's splat is with `remaining` seconds left (0 .. 1; the Heat copy shows it x0.9): warming
-- over the last 30 s, red in the last 10 with a flash as each second begins (none when `steady`). Pure.
function GameplayScreen.clockHeat(remaining: number?, steady: boolean?): number
	if remaining == nil or remaining ~= remaining or remaining > 30 then
		return 0
	end
	if remaining > 10 then
		return 0.25 * (1 - (remaining - 10) / 20)
	end
	local flash = 0
	if remaining > 0 and not steady then
		flash = math.max(0, 1 - (TimerModel.wholeSeconds(remaining) - remaining) / 0.3)
	end
	return 0.55 + 0.15 * flash
end

-- (R7) The clock number's scale with `remaining` seconds left: it stamps (from x ClockStampFrom) as each of the last
-- ten seconds begins; 1 otherwise. Pure.
function GameplayScreen.clockStamp(remaining: number?): number
	if remaining == nil or remaining ~= remaining or remaining <= 0 or remaining > 10 then
		return 1
	end
	return HudMotion.stamp(TimerModel.wholeSeconds(remaining) - remaining, GameplayScreen.ClockStampFrom)
end

-- (R3a) A card's ink: its player's team ink (lightened, as the card's paint is) mixed toward CardGrey as it greys. Pure.
function GameplayScreen.cardInk(ink: Color3, grey: number): Color3
	return lighten(ink, 0.1):Lerp(GameplayScreen.CardGrey, GameplayScreen.CardGreyMix * math.clamp(grey, 0, 1))
end

-- (R3a) How grey a card is `age` s into a change from `from` to `to` that takes `length` s (linear). Pure.
function GameplayScreen.cardGrey(from: number, to: number, age: number, length: number): number
	local u = if length > 0 then math.clamp(age / length, 0, 1) else 1
	return from + (to - from) * u
end

-- (lead change) The leading team of the two shown scores (0: a tie). Pure.
function GameplayScreen.leaderOf(leftTeam: number, leftScore: number, rightTeam: number, rightScore: number): number
	return if leftScore > rightScore then leftTeam elseif rightScore > leftScore then rightTeam else 0
end

-- The presence pose of `key` (at rest without MatchHud's HudMotion).
local function poseOf(self: GameplayScreen, key: string, now: number): HudMotion.Pose
	local motion = self._hudMotion
	if motion == nil then
		return REST_POSE
	end
	return motion:Pose(key, now)
end

-- The one UIScale of a part that has no named one: "HudMotion" (made once, not archived).
local function motionScale(part: GuiObject): UIScale
	local existing = part:FindFirstChild("HudMotion")
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Ui.scaleOf(part, "HudMotion")
	scale.Archivable = false
	return scale
end

-- A section at its presence pose (Goal, Mode, Feed): scale and turn on its authored tilt, written while it moves and
-- once more at rest. `hold`: kept at rest.
local function poseFrame(self: GameplayScreen, rd: RdTop, key: string, part: GuiObject?, rotation: number, now: number, hold: boolean)
	if part == nil then
		return
	end
	local pose = if hold then REST_POSE else poseOf(self, key, now)
	if not pose.Busy and not rd.Posed[key] then
		return
	end
	rd.Posed[key] = pose.Busy
	motionScale(part).Scale = pose.Scale
	part.Rotation = rotation + pose.Rotation
end

-- (R7) The clock: its heat, the stamp of its number in the last ten seconds, its landing and the minute marks' punch.
local function stepClock(self: GameplayScreen, rd: RdTop, frame: FrameInfo, reduced: boolean)
	local now = frame.Now
	local remaining = GameplayScreen.remaining(self._store, frame.ServerNow)
	-- 1:00 and 0:30: the shown second crosses the mark while the clock runs (a jump, e.g. a new round, doesn't punch)
	local whole = if remaining ~= nil then TimerModel.wholeSeconds(remaining) else nil
	local last = rd.ClockWhole
	rd.ClockWhole = whole
	if whole ~= nil and last ~= nil and whole < last and last - whole <= 2 then
		for _, mark in GameplayScreen.ClockMarks do
			if last > mark and whole <= mark then
				rd.ClockPunchAt = now
			end
		end
	end
	-- the red copy of the splat (its transparency written only when the heat changes: screen fades restore theirs)
	local heat = GameplayScreen.clockHeat(remaining, reduced)
	rd.HeatValue = heat
	local image = rd.Heat
	if image ~= nil then
		local value = 1 - heat * HEAT_OPACITY
		if math.abs(value - rd.HeatWritten) > 1e-3 then
			rd.HeatWritten = value
			image.ImageTransparency = value
			image.Visible = heat > 0
		end
	end
	-- the number stamps as each of the last ten seconds begins (its HudPop; today's Back pop is off with Redesign)
	local number = self._timer
	if number ~= nil then
		local stamp = if reduced then 1 else GameplayScreen.clockStamp(remaining)
		if stamp ~= rd.StampWritten then
			rd.StampWritten = stamp
			Ui.scaleOf(number, "HudPop").Scale = stamp
		end
	end
	-- the clock's box: its landing (Timer) times the minute marks' punch (kit speed)
	local timer = rd.Timer
	if timer ~= nil then
		local pose = poseOf(self, "Timer", now)
		local age = now - rd.ClockPunchAt
		local punching = age >= 0 and age < InkSplat.punchEnd()
		if pose.Busy or punching or rd.Posed.Timer then
			rd.Posed.Timer = pose.Busy or punching
			motionScale(timer).Scale = pose.Scale * InkSplat.punch(age, GameplayScreen.ClockPunch, reduced)
			timer.Rotation = rd.TimerRotation + pose.Rotation
		end
	end
end

-- The score boxes' landing (times a point's punch, in their HudPop; _stepSplats writes the punch alone outside it)
-- and a lead change's shine.
local function poseBox(self: GameplayScreen, rd: RdTop, side: Side, key: string, now: number, reduced: boolean)
	local box = side.Box
	if box == nil then
		return
	end
	local pose = poseOf(self, key, now)
	if pose.Busy or rd.Posed[key] then
		rd.Posed[key] = pose.Busy
		Ui.scaleOf(box, "HudPop").Scale = pose.Scale * InkSplat.punch(now - side.ScoredAt, GameplayScreen.ScorePunch, reduced)
	end
end

local function stepScores(self: GameplayScreen, rd: RdTop, now: number, reduced: boolean, resync: boolean)
	local left, right = self._left, self._right
	poseBox(self, rd, left, "ScoreL", now, reduced)
	poseBox(self, rd, right, "ScoreR", now, reduced)
	local leftScore, rightScore = left.Value, right.Value
	if leftScore ~= nil and rightScore ~= nil then
		local leader = GameplayScreen.leaderOf(left.TeamId, leftScore, right.TeamId, rightScore)
		local last = rd.LeadTeam
		rd.LeadTeam = leader
		if last ~= nil and leader ~= 0 and leader ~= last and not resync and not reduced then
			local side = if leader == left.TeamId then left else right
			local shine = rd.LeadShines[side]
			if shine ~= nil then
				shine:Play(now + GameplayScreen.LeadShineDelay)
				rd.LeadPlays += 1
				rd.LeadSide = if side == left then "Left" else "Right"
			end
		end
	end
	for _, shine in rd.LeadShines do
		shine:Step(now)
	end
end

-- (R3a) A splatted player's card throws DeadDroplets droplets in the splatter's ink: the team of the feed event's
-- splatter (the cause's grey when nobody splatted them); before the event arrives, the other team's ink.
local function splatDroplets(self: GameplayScreen, rd: RdTop, card: Card, entry: Combatant?, now: number, reduced: boolean)
	local spray = self._spray
	if spray == nil or reduced or entry == nil then
		return
	end
	local store = self._store
	local ink = NEUTRAL
	local record = rd.Splatters[entry.Id]
	if record ~= nil and math.abs(now - record.At) <= SPLATTER_MEMORY then
		ink = if record.HasKiller and record.Team > 0 then store:TeamColor(record.Team) else FEED_CAUSE
	elseif entry.TeamId == 1 or entry.TeamId == 2 then
		ink = store:TeamColor(if entry.TeamId == 1 then 2 else 1)
	end
	local layer = self._root:FindFirstChild("InkFx")
	local origin = if layer ~= nil and layer:IsA("GuiObject") then layer.AbsolutePosition else Vector2.zero
	local frame = card.Frame
	local centre = frame.AbsolutePosition + frame.AbsoluteSize / 2 - origin
	spray:Launch(now + DEAD_DROPLET_DELAY, centre, frame.AbsoluteSize.X * 0.4, ink, {
		Count = GameplayScreen.DeadDroplets,
		Distance = { 0.1, 0.5 },
		Size = { 7, 14 },
	}, reduced)
end

-- (R3a) A card's colours at `grey`: the blob's paint (team ink toward grey), the gloss dimmed (tinted toward the
-- blob: what half its strength shows) and the photo greyed. Colours only: screen fades restore transparencies.
local function paintCard(self: GameplayScreen, card: Card, state: RdCard, grey: number)
	local ink = card.Color
	local blob = if ink ~= nil then GameplayScreen.cardInk(ink, grey) else GameplayScreen.CardGrey
	if self._teamColors and ink ~= nil then
		local step = math.floor(grey * 64 + 0.5)
		if ink ~= state.PaintInk or step ~= state.PaintGrey then
			state.PaintInk = ink
			state.PaintGrey = step
			paint(card.Blob, blob)
		end
	end
	if grey ~= state.PhotoGrey or ink ~= state.PhotoInk then
		state.PhotoGrey = grey
		state.PhotoInk = ink
		local gloss = state.Gloss
		if gloss ~= nil then
			gloss.ImageColor3 = state.GlossColor:Lerp(blob, GLOSS_DIM * grey)
		end
		local photo = card.Photo
		if photo ~= nil then
			photo.ImageColor3 = WHITE:Lerp(DEAD_PHOTO, grey)
		end
	end
end

-- (R3a) The X over a splatted player's photo: it stamps in (from x DeadStampFrom) and sits; when they're back in it
-- dries away (InkSplat.dry: smaller while it fades), then hides with its authored transparency back.
local function stepX(card: Card, state: RdCard, alive: boolean, now: number, reduced: boolean)
	local x = card.Dead
	if x == nil then
		return
	end
	local shown, scale, fade = false, 1, 0
	if not alive then
		shown = true
		local age = now - state.DeadAt
		if not reduced and age >= 0 and age < HudMotion.stampEnd() then
			scale = HudMotion.stamp(age, GameplayScreen.DeadStampFrom)
		end
	else
		local age = now - state.BackAt
		if age >= 0 and age < InkSplat.dryEnd(reduced) then
			local pose = InkSplat.dry(age, reduced)
			shown, scale, fade = true, pose.Scale, 1 - pose.Alpha
		end
	end
	local appeared = shown and not state.XShown
	if shown ~= state.XShown then
		state.XShown = shown
		x.Visible = shown
	end
	if scale ~= state.XScale or appeared then
		state.XScale = scale
		motionScale(x).Scale = scale
	end
	if (fade ~= state.XFade or appeared) and (x:IsA("ImageLabel") or x:IsA("ImageButton")) then
		state.XFade = fade
		local image: any = x
		image.ImageTransparency = state.XBase + (1 - state.XBase) * fade
	end
end

-- The kill-bar cards: which slot each shows (Card1..10) and the viewer's; per card its grey (R3a), its X, its rings
-- (R3b) and its HudCard scale = the viewer's x1.08 times the landing (match start, else a new card's Dot), the kill
-- punch and the back-in punch.
local function stepCards(self: GameplayScreen, rd: RdTop, now: number, reduced: boolean, resync: boolean)
	local store = self._store
	local view = self._barView
	if view ~= rd.View then
		rd.View = view
		for _, state in rd.Cards do
			state.Slot = nil
			state.Local = false
		end
		if view ~= nil then
			for index, slot in view.Slots do
				for _, card in self._cards do
					if card.Id == slot.Entry.Id then
						local state = rd.Cards[card]
						if state ~= nil then
							state.Slot = index
							state.Local = slot.IsLocal
						end
						break
					end
				end
			end
		end
	end
	local dot = InkSplat.Presets.Dot
	local dotEnd = InkSplat.landEnd(dot)
	for _, card in self._cards do
		local state = rd.Cards[card]
		if state == nil then
			continue
		end
		local id = card.Id
		if id == nil or not card.Frame.Visible then
			state.Id = nil -- a free card: whoever comes next lands fresh
			continue
		end
		local entry = store:Get(id)
		local alive = entry == nil or entry.Alive
		if state.Id ~= id then
			-- a participant newly on this card: it lands; their state shows at once
			state.Id = id
			state.Alive = alive
			state.AppearAt = now
			state.DeadAt, state.BackAt = -math.huge, -math.huge
			local grey = if alive then 0 else 1
			state.Grey, state.GreyFrom, state.GreyTo, state.GreyAt = grey, grey, grey, -math.huge
		elseif alive ~= state.Alive then
			state.Alive = alive
			local target = if alive then 0 else 1
			if resync then
				state.Grey, state.GreyFrom, state.GreyTo, state.GreyAt = target, target, target, -math.huge
				state.DeadAt, state.BackAt = -math.huge, -math.huge
			elseif not alive then
				state.GreyFrom, state.GreyTo, state.GreyAt, state.GreyTime = state.Grey, 1, now, GameplayScreen.CardGreyIn
				state.DeadAt, state.BackAt = now, -math.huge
				splatDroplets(self, rd, card, entry, now, reduced)
			else
				state.GreyFrom, state.GreyTo, state.GreyAt, state.GreyTime = state.Grey, 0, now, GameplayScreen.CardGreyOut
				state.DeadAt, state.BackAt = -math.huge, now
			end
		end
		local grey = GameplayScreen.cardGrey(state.GreyFrom, state.GreyTo, now - state.GreyAt, state.GreyTime)
		state.Grey = grey
		paintCard(self, card, state, grey)
		stepX(card, state, alive, now, reduced)
		if state.Ringed ~= state.Local then
			state.Ringed = state.Local
			for _, ring in state.Rings do
				ring.Visible = state.Local
			end
		end
		local slotKey = if state.Slot ~= nil then CARD_KEYS[state.Slot] else nil
		local pose = if slotKey ~= nil then poseOf(self, slotKey, now) else REST_POSE
		local appear = 1
		local appearAge = now - state.AppearAt
		if not pose.Busy and appearAge >= 0 and appearAge < dotEnd then
			appear = InkSplat.land(appearAge, dot, 1, nil, reduced).Scale
		end
		local scale = (if state.Local then GameplayScreen.YouScale else 1)
			* pose.Scale
			* appear
			* InkSplat.punch(now - card.PunchAt, GameplayScreen.CardPunch, reduced)
			* InkSplat.punch(now - state.BackAt, GameplayScreen.BackPunch, reduced)
		scale = math.max(scale, 0.001)
		if scale ~= state.Scale then
			state.Scale = scale
			card.Scale.Scale = scale
		end
	end
end

-- (R5) The feed's landing and its rows' shines (a row that got an item plays its one shine).
local function stepFeedShines(self: GameplayScreen, rd: RdTop, now: number, reduced: boolean)
	if self._strip == nil then -- (2026-10-19, Trythis) strips have their own entrance (K1): the feed box holds still
		poseFrame(self, rd, "Feed", rd.Feed, rd.FeedRotation, now, false)
	end
	for row, at in rd.RowShineAt do
		local shine = rd.RowShines[row]
		if shine ~= nil and not reduced then
			shine:Play(at)
			rd.RowShinePlays += 1
		end
	end
	table.clear(rd.RowShineAt)
	for _, shine in rd.RowShines do
		shine:Step(now)
	end
end

-- The state (new(), before the parts are built).
function GameplayScreen._rdNew(): any
	local rd: RdTop = {
		Cards = {},
		View = nil,
		Splatters = {},
		SteppedAt = -math.huge,
		LeadTeam = nil,
		LeadShines = {},
		LeadPlays = 0,
		LeadSide = nil,
		Timer = nil,
		TimerRotation = 0,
		Heat = nil,
		HeatValue = 0,
		HeatWritten = -1,
		ClockWhole = nil,
		ClockPunchAt = -math.huge,
		StampWritten = 1,
		Goal = nil,
		GoalRotation = 0,
		Mode = nil,
		ModeRotation = 0,
		Feed = nil,
		FeedRotation = 0,
		RowShines = {},
		RowShineAt = {},
		RowShinePlays = 0,
		Posed = {},
	}
	return rd
end

-- The parts (new(), once the cards and the feed rows are built): each card's rings, gloss and X, the clock's box and
-- the red copy of its splat, the labels, the score splats' and the feed rows' shines.
function GameplayScreen._rdBind(self: GameplayScreen)
	local rd: RdTop = self._rdTop
	local root = self._root
	for _, card in self._cards do
		local rings: { GuiObject } = {}
		for _, name in { "YouRing", "YouRingEdge" } do
			local ring = card.Frame:FindFirstChild(name, true)
			if ring ~= nil and ring:IsA("GuiObject") then
				ring.Visible = false
				table.insert(rings, ring)
			end
		end
		local gloss = Ui.image(card.Frame, "Gloss")
		local x = card.Dead
		rd.Cards[card] = {
			Rings = rings,
			Gloss = gloss,
			GlossColor = if gloss ~= nil then gloss.ImageColor3 else WHITE,
			XBase = if x ~= nil and (x:IsA("ImageLabel") or x:IsA("ImageButton")) then (x :: any).ImageTransparency else 0,
			Id = nil,
			Alive = true,
			Grey = 0,
			GreyFrom = 0,
			GreyTo = 0,
			GreyAt = -math.huge,
			GreyTime = 0,
			DeadAt = -math.huge,
			BackAt = -math.huge,
			AppearAt = -math.huge,
			Slot = nil,
			Local = false,
			Ringed = nil,
			PaintInk = nil,
			PaintGrey = -1,
			PhotoGrey = -1,
			PhotoInk = nil,
			Scale = -1,
			XShown = false,
			XScale = 1,
			XFade = 0,
		}
	end
	local timer = Ui.gui(root, "Top.TopBar.Timer")
	if timer ~= nil then
		rd.Timer = timer
		rd.TimerRotation = timer.Rotation
		-- (R7) the heat: a copy of the splat in RED over it, see-through until the last 30 s
		local splat = Ui.image(timer, "Splat")
		if splat ~= nil then
			local heat = Instance.new("ImageLabel")
			heat.Name = "Heat"
			heat.Archivable = false
			heat.BackgroundTransparency = 1
			heat.BorderSizePixel = 0
			heat.AnchorPoint = Vector2.new(0.5, 0.5)
			heat.Position = UDim2.fromScale(0.5, 0.5)
			heat.Size = UDim2.fromScale(1, 1)
			heat.Image = splat.Image
			heat.ImageRectOffset = splat.ImageRectOffset
			heat.ImageRectSize = splat.ImageRectSize
			heat.ScaleType = splat.ScaleType
			heat.SliceCenter = splat.SliceCenter
			heat.SliceScale = splat.SliceScale
			heat.TileSize = splat.TileSize
			heat.ResampleMode = splat.ResampleMode
			heat.ImageColor3 = RED
			heat.ImageTransparency = 1
			heat.ZIndex = splat.ZIndex
			heat.Active = false
			heat.Visible = false
			heat.Parent = splat
			rd.Heat = heat
		end
	end
	local goal = Ui.gui(root, "Top.GoalLabel")
	if goal ~= nil then
		rd.Goal = goal
		rd.GoalRotation = goal.Rotation
	end
	local mode = Ui.gui(root, "ModeLabel")
	if mode ~= nil then
		rd.Mode = mode
		rd.ModeRotation = mode.Rotation
	end
	local feed = self._feedFrame
	if feed ~= nil then
		rd.Feed = feed
		rd.FeedRotation = feed.Rotation
	end
	-- a lead change's shine on each score splat
	for _, side in { self._left, self._right } do
		local blob = side.Blob
		if blob ~= nil then
			rd.LeadShines[side] = HudMotion.Shine.new(blob, GameplayScreen.LeadShine)
		end
	end
	-- (R5) each feed row's shine: a white copy of its Shine art, rounded like it
	for _, row in self._rows do
		local art = Ui.image(row.Frame, "Shine")
		if art ~= nil then
			rd.RowShines[row] = HudMotion.Shine.new(art, GameplayScreen.FeedShine)
			local corner = art:FindFirstChildOfClass("UICorner")
			local overlay = art:FindFirstChild("HudShine")
			if corner ~= nil and overlay ~= nil then
				local rounded = corner:Clone()
				rounded.Archivable = false
				rounded.Parent = overlay
			end
		end
	end
end

-- One frame of the top's redesign (Step, right after the feed's springs).
function GameplayScreen._stepRedesignTop(self: GameplayScreen, frame: FrameInfo)
	local rd: RdTop? = self._rdTop
	if rd == nil then
		return
	end
	local now = frame.Now
	local reduced = UiFx.IsReducedMotion()
	local resync = now - rd.SteppedAt > RESYNC_GAP
	rd.SteppedAt = now
	stepClock(self, rd, frame, reduced)
	stepScores(self, rd, now, reduced, resync)
	poseFrame(self, rd, "Goal", rd.Goal, rd.GoalRotation, now, false)
	poseFrame(self, rd, "Mode", rd.Mode, rd.ModeRotation, now, frame.Device == "Touch")
	stepCards(self, rd, now, reduced, resync)
	stepFeedShines(self, rd, now, reduced)
end

-- (_stepWiggle) The landing's turn on a score box ("ScoreL" / "ScoreR"): 0 without Redesign or a landing.
function GameplayScreen._rdTurn(self: GameplayScreen, key: string, now: number): number
	if self._rdTop == nil then
		return 0
	end
	return poseOf(self, key, now).Rotation
end

-- (_stepWiggle) The landing's turn on a kill-bar card (its slot's Card key): 0 without Redesign or a landing.
function GameplayScreen._rdCardTurn(self: GameplayScreen, card: Card, now: number): number
	local rd: RdTop? = self._rdTop
	if rd == nil or self._hudMotion == nil then
		return 0
	end
	local state = rd.Cards[card]
	local slotKey = if state ~= nil and state.Slot ~= nil then CARD_KEYS[state.Slot] else nil
	return if slotKey ~= nil then poseOf(self, slotKey, now).Rotation else 0
end

-- (Reset) A new round: no lead, clock marks or splatters remembered, no feed shine pending.
function GameplayScreen._rdReset(self: GameplayScreen)
	local rd: RdTop? = self._rdTop
	if rd == nil then
		return
	end
	rd.LeadTeam = nil
	rd.ClockWhole = nil
	rd.ClockPunchAt = -math.huge
	table.clear(rd.Splatters)
	table.clear(rd.RowShineAt)
end

-- (Inspect) The top's redesign state: the shown cards in slot order (frame name, id, slot, the viewer's, ring, grey,
-- X, HudCard scale), the feed's rows, the lead shines so far, the clock's heat / stamp / last punch, feed shines so far.
function GameplayScreen._rdInspect(self: GameplayScreen): { [string]: any }?
	local rd: RdTop? = self._rdTop
	if rd == nil then
		return nil
	end
	local cards: { { [string]: any } } = {}
	for _, card in self._cards do
		local state = rd.Cards[card]
		if state ~= nil and card.Id ~= nil and card.Frame.Visible then
			table.insert(cards, {
				Name = card.Frame.Name,
				Id = card.Id,
				Slot = state.Slot,
				Local = state.Local,
				Ring = state.Ringed == true,
				Grey = state.Grey,
				Dead = state.XShown,
				Scale = card.Scale.Scale,
			})
		end
	end
	table.sort(cards, function(a: { [string]: any }, b: { [string]: any }): boolean
		return (a.Slot or math.huge) < (b.Slot or math.huge)
	end)
	return {
		Cards = cards,
		FeedRows = self._feed.MaxItems,
		LeadShines = rd.LeadPlays,
		LeadSide = rd.LeadSide,
		Heat = rd.HeatValue,
		ClockStamp = rd.StampWritten,
		ClockPunchAt = rd.ClockPunchAt,
		FeedShines = rd.RowShinePlays,
	}
end

-- (Destroy) The runtime parts go; nothing runs after.
function GameplayScreen._rdDestroy(self: GameplayScreen)
	local rd: RdTop? = self._rdTop
	if rd == nil then
		return
	end
	self._rdTop = nil
	for _, shine in rd.LeadShines do
		shine:Destroy()
	end
	for _, shine in rd.RowShines do
		shine:Destroy()
	end
	local heat = rd.Heat
	if heat ~= nil then
		heat:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Kill feed
------------------------------------------------------------------------------------------------

function GameplayScreen.OnElimination(self: GameplayScreen, event: CombatTypes.EliminationEvent, now: number)
	local store = self._store
	local line = FeedModel.describe(event, {
		Name = function(id: number): string
			return store:Name(id)
		end,
		Team = function(id: number): number
			return store:TeamOf(id)
		end,
	}, store.Player.CombatantId)
	if line == nil then
		return
	end
	-- (2026-10-11, HUD redesign) who splatted whom: the splatted player's card throws droplets in the splatter's ink
	if self._rdTop ~= nil then
		self._rdTop.Splatters[line.VictimId] = { Team = line.KillerTeam, HasKiller = line.HasKiller, At = now }
	end
	self._feed:Push(line, now)
	self:_layoutFeed(true, now)
end

-- (2026-10-19, Trythis) A call into the strip feed (nil without one). One that errors 5 times is dropped: the screen runs
-- on without feed rows (MatchHud would otherwise stop the whole screen after 5 errors).
function GameplayScreen._stripCall(self: GameplayScreen, method: string, ...: any): any
	local strip = self._strip
	if strip == nil then
		return nil
	end
	local ok, result = pcall(strip[method], strip, ...)
	if ok then
		return result
	end
	self._stripErrors += 1
	warn(string.format("[GameplayScreen] StripFeed:%s failed (%d): %s", method, self._stripErrors, tostring(result)))
	if self._stripErrors >= 5 then
		self._strip = nil
		pcall(function()
			strip:Destroy()
		end)
	end
	return nil
end

--[[
	(2026-10-19, user request: Trythis D15) An event row on a strip feed, from MatchHud: a teammate's special became ready
	({ Kind = "Special", CombatantId, SpecialId }) or a CTF flag banner ({ Kind = "Flag", Id, CombatantId?, TeamId?,
	FlagTeamId? }). FeedModel.eventLine words it ("OKKO" + "TIDAL SLAM READY", "FROND" + "TOOK YOUR FLAG"); the same
	event (its Key) again within FeedEventRepeat s makes no second row. It shares the kills' queue (5 rows, 8 s each).
	Returns whether a row was added: never on today's pills (no event rows there).
]]
GameplayScreen.FeedEventRepeat = 2
function GameplayScreen.OnFeedEvent(self: GameplayScreen, event: { [string]: any }, now: number): boolean
	if self._strip == nil or type(event) ~= "table" then
		return false
	end
	local store = self._store
	local line = FeedModel.eventLine(event, {
		Name = function(id: number): string
			return store:Name(id)
		end,
		Team = function(id: number): number
			return store:TeamOf(id)
		end,
		TeamName = function(teamId: number): string
			return store:TeamName(teamId)
		end,
	}, store:LocalTeam())
	local info = if line ~= nil then line.Event else nil
	if line == nil or info == nil then
		return false
	end
	local last = self._feedEvents[info.Key]
	if last ~= nil and now - last >= 0 and now - last < GameplayScreen.FeedEventRepeat then
		return false
	end
	self._feedEvents[info.Key] = now
	self._feed:Push(line, now)
	self:_layoutFeed(true, now)
	return true
end

local function rowFor(self: GameplayScreen, itemId: number): FeedRow?
	for _, row in self._rows do
		if row.ItemId == itemId then
			return row
		end
	end
	return nil
end

-- (2026-10-08, GameplayPolishing2.0) Where a pill's group goes, in the row's width: from the names' widths (as
-- measured) and the gun slot's, the group's left edge and the names' box widths. Names too long for FEED_SPAN share
-- it: a short one keeps its width, the other gets the rest (or half each). Pure.
function GameplayScreen.feedGroup(killerWidth: number, victimWidth: number, weaponWidth: number): (number, number, number)
	local space = math.max(FEED_SPAN - weaponWidth - 2 * FEED_SPACE, 0.1)
	if killerWidth + victimWidth > space then
		local half = space / 2
		if killerWidth <= half then
			victimWidth = space - killerWidth
		elseif victimWidth <= half then
			killerWidth = space - victimWidth
		else
			killerWidth, victimWidth = half, half
		end
	end
	return 0.5 - (killerWidth + victimWidth + weaponWidth + 2 * FEED_SPACE) / 2, killerWidth, victimWidth
end

-- (2026-10-08) A pill's names and gun as one group centred in the pill, as in the design: each name's box shrinks
-- to its text (measured as drawn: TextBounds at the row's height), the gun's slot between them (feedGroup). Not on
-- screen yet (no TextBounds): the boxes stay as they are and the next frame tries again; fitted again when a name
-- or the row's size changes.
local function fitRow(row: FeedRow)
	local killer, victim, weapon = row.Killer, row.Victim, row.Weapon
	local killerText, victimText = Ui.textLabel(killer), Ui.textLabel(victim)
	if killer == nil or victim == nil or weapon == nil or killerText == nil or victimText == nil then
		return
	end
	local size = row.Frame.AbsoluteSize
	if size.X <= 0 or (row.FitSize == size and row.FitKiller == killerText.Text and row.FitVictim == victimText.Text) then
		return
	end
	local space = math.max(FEED_SPAN - row.WeaponWidth - 2 * FEED_SPACE, 0.1)
	local sizes = { killer.Size, victim.Size }
	local widths = {}
	for index, box in { killer, victim } do
		local label = if index == 1 then killerText else victimText
		box.Size = UDim2.fromScale(space, box.Size.Y.Scale) -- measured at its widest
		local bounds = label.TextBounds.X
		if bounds <= 0 and label.Text ~= "" then
			killer.Size, victim.Size = sizes[1], sizes[2]
			return
		end
		widths[index] = if label.Text == "" then 0 else bounds / size.X + FEED_TEXT_PAD
	end
	local left, killerWidth, victimWidth = GameplayScreen.feedGroup(widths[1], widths[2], row.WeaponWidth)
	killer.Position = UDim2.fromScale(left + killerWidth / 2, killer.Position.Y.Scale)
	killer.Size = UDim2.fromScale(killerWidth, killer.Size.Y.Scale)
	local gunLeft = left + killerWidth + FEED_SPACE
	weapon.Position = UDim2.fromScale(gunLeft + row.WeaponWidth / 2, weapon.Position.Y.Scale)
	local victimLeft = gunLeft + row.WeaponWidth + FEED_SPACE
	victim.Position = UDim2.fromScale(victimLeft + victimWidth / 2, victim.Position.Y.Scale)
	victim.Size = UDim2.fromScale(victimWidth, victim.Size.Y.Scale)
	row.FitKiller = killerText.Text
	row.FitVictim = victimText.Text
	row.FitSize = size
end

local function drawRow(self: GameplayScreen, row: FeedRow, item: FeedModel.Item)
	local store = self._store
	-- (2026-10-16, D25) the pill's look first (a pictogram's holes take the pill's ink): gold for the viewer's splat, red
	-- for the viewer splatted, else the template's dark pill (with its edge, glow and the names' outlines)
	local kind = FeedLook.kindOf(item, store.Player.CombatantId, FeedLook.enabled(self._feedFrame))
	row.Look, row.LookMine = kind, item.Mine
	FeedLook.apply(row.Frame, row.LookBase, kind, item.Mine)
	local iconColor, iconTransparency = FeedLook.iconColor(kind)
	Ui.setText(row.Killer, item.KillerName)
	Ui.setText(row.Victim, item.VictimName)
	-- A killer in their team's ink; a cause ("The sea") in neutral grey.
	Ui.setTextColor(row.Killer, if item.HasKiller then lighten(store:TeamColor(item.KillerTeam), 0.25) else FEED_CAUSE)
	-- (2026-10-08) a pill shows the victim in their full team ink, as the design does
	local victimInk = lighten(store:TeamColor(item.VictimTeam), 0.25)
	Ui.setTextColor(row.Victim, if row.Polished then victimInk else victimInk:Lerp(Color3.fromRGB(150, 150, 160), 0.35))
	local names = FeedLook.nameColor(kind) -- (2026-10-16) dark on the gold pill, white on the red one
	if names ~= nil then
		Ui.setTextColor(row.Killer, names)
		Ui.setTextColor(row.Victim, names)
	end
	local killer = row.Killer
	if killer ~= nil then
		for _, label in killer:GetChildren() do
			if label:IsA("TextLabel") then
				label.TextXAlignment = Enum.TextXAlignment.Right
			end
		end
	end
	-- What made the kill: the weapon's model when it has one, else its pictogram (never an empty slot).
	local iconKey = "[" .. item.Pictogram .. "]"
	local weapon = row.Weapon
	if weapon ~= nil then
		-- (2026-10-08) a pill draws the gun as the weapon bar does: its white sketch
		local shown = item.ModelId ~= nil and WeaponIcon.Set(weapon, item.ModelId, FEED_ICON_SIZE, if row.Polished then "Sketch" else nil)
		if not shown then
			WeaponIcon.Clear(weapon)
		else
			WeaponIcon.SetTint(weapon, iconColor, iconTransparency) -- (2026-10-16) the sketch dark on the gold pill
		end
		weapon.ImageTransparency = 1 -- the authored icon is a placeholder; the model or the pictogram shows
		weapon.Visible = true
		local pictogram = row.Pictogram
		local icon = row.PictogramIcon
		if pictogram ~= nil and icon ~= nil then
			if not shown then
				Icons.set(icon, item.Pictogram, iconColor, rowInk(row.Frame))
			end
			pictogram.Visible = not shown
		end
		if shown then
			iconKey = item.ModelId :: string
		end
	end
	row.Drawn = string.format("%s > %s > %s", item.KillerName, iconKey, item.VictimName)
	-- (the edge, Outline's stroke: FeedLook.apply above; with FeedColors = false the viewer's rows outlined yellow again)
	if row.Polished then
		fitRow(row)
	end
end

-- (2026-10-08) Pills drawn before they were on screen, or resized, are fitted again (cheap when nothing changed).
function GameplayScreen._fitFeed(self: GameplayScreen)
	for _, row in self._rows do
		if row.Polished and row.ItemId ~= nil then
			fitRow(row)
		end
	end
end

-- (2026-10-08) One step of a critically damped spring toward `target`: exact for any dt (no overshoot, the velocity
-- carries over when the target changes). Returns the new value and velocity.
function GameplayScreen.feedSpring(x: number, v: number, target: number, rate: number, dt: number): (number, number)
	local delta = x - target
	local decay = math.exp(-rate * dt)
	local push = (v + rate * delta) * dt
	return target + (delta + push) * decay, (v - rate * push) * decay
end

-- (2026-10-08) A pill at its springs' place.
local function placeRow(self: GameplayScreen, row: FeedRow)
	local home = self._rowHome
	local position = UDim2.new(home.X.Scale + row.SlideX, home.X.Offset, row.SlideY, home.Y.Offset)
	if row.Frame.Position ~= position then
		row.Frame.Position = position
	end
end

function GameplayScreen._layoutFeed(self: GameplayScreen, animate: boolean, now: number?)
	-- (2026-10-19, Trythis) a strip feed lays out its own rows (they leave at `now`)
	if self._strip ~= nil then
		GameplayScreen._stripCall(self, "Layout", self._feed:GetItems(), now or self._now, animate)
		return
	end
	local items = self._feed:GetItems()
	local count = #items
	local used: { [FeedRow]: boolean } = {}
	local reduced = UiFx.IsReducedMotion()
	for order = count, 1, -1 do
		local item = items[order]
		local slot = count - order -- 0 = newest on top
		local targetY = self._rowHome.Y.Scale + slot * self._rowStep
		local row = rowFor(self, item.Id)
		if row == nil then
			-- a free row (2026-10-08: a hidden one first, so a pill still sliding out keeps sliding)
			for pass = 1, 2 do
				for _, candidate in self._rows do
					if candidate.ItemId == nil and not used[candidate] and (pass == 2 or not candidate.Frame.Visible) then
						row = candidate
						break
					end
				end
				if row ~= nil then
					break
				end
			end
			if row == nil then
				continue
			end
			local fresh = row :: FeedRow
			fresh.ItemId = item.Id
			drawRow(self, fresh, item)
			fresh.LookAt = if animate then item.CreatedAt else -math.huge -- (2026-10-16) the gold / red pop
			fresh.Frame.Visible = true
			-- (2026-10-08) it glides in from past the screen's edge, starting from rest, at its slot
			fresh.Leaving = false
			fresh.TargetY = targetY
			fresh.SlideY, fresh.SlideVY = targetY, 0
			fresh.SlideX = if animate and not reduced then FEED_ENTER_FROM else 0
			fresh.SlideVX = 0
			placeRow(self, fresh)
			-- (2026-10-11, HUD redesign) R5: one shine across it, FeedShineDelay s after it arrived (_stepRedesignTop)
			if animate and self._rdTop ~= nil then
				self._rdTop.RowShineAt[fresh] = item.CreatedAt + GameplayScreen.FeedShineDelay
			end
		else
			local moving = row :: FeedRow
			moving.TargetY = targetY -- (2026-10-08) _stepFeed glides it there, keeping its speed
			if reduced then
				moving.SlideY, moving.SlideVY = targetY, 0
				placeRow(self, moving)
			end
		end
		used[row :: FeedRow] = true
	end
	for _, row in self._rows do
		if not used[row] and row.ItemId ~= nil then
			row.ItemId = nil
			if reduced then
				row.Frame.Visible = false
				row.Leaving = false
			else
				row.Leaving = true -- (2026-10-08) eases out to the right; _stepFeed hides it past the edge
			end
		end
	end
end

-- (2026-10-08) The pills' slide springs, every frame: in to their place (or out to the right), down to their slot.
function GameplayScreen._stepFeed(self: GameplayScreen, frame: FrameInfo)
	local dt = math.max(frame.Dt, 0)
	if dt <= 0 then
		return
	end
	for _, row in self._rows do
		if not row.Frame.Visible then
			continue
		end
		local targetX = if row.Leaving then FEED_EXIT_TO else 0
		if row.SlideX ~= targetX or row.SlideVX ~= 0 then
			row.SlideX, row.SlideVX = GameplayScreen.feedSpring(row.SlideX, row.SlideVX, targetX, FEED_SPRING, dt)
			if math.abs(row.SlideX - targetX) < 1e-4 and math.abs(row.SlideVX) < 1e-3 then
				row.SlideX, row.SlideVX = targetX, 0
			end
		end
		if row.SlideY ~= row.TargetY or row.SlideVY ~= 0 then
			row.SlideY, row.SlideVY = GameplayScreen.feedSpring(row.SlideY, row.SlideVY, row.TargetY, FEED_SPRING, dt)
			if math.abs(row.SlideY - row.TargetY) < 1e-5 and math.abs(row.SlideVY) < 1e-4 then
				row.SlideY, row.SlideVY = row.TargetY, 0
			end
		end
		if row.Leaving and row.SlideX >= FEED_EXIT_HIDE then
			row.Leaving = false
			row.Frame.Visible = false
			continue
		end
		placeRow(self, row)
	end
end

------------------------------------------------------------------------------------------------
-- Crosshair, loadout, health
------------------------------------------------------------------------------------------------

-- (2026-10-12, crosshair redesign) A call into the crosshair rig (nil without one). A rig that errors is dropped and the
-- classic reticle and tank come back: one bad rig frame must not stop the screen (MatchHud stops it after 5 errors).
local function rigCall(self: GameplayScreen, method: string, ...: any): any
	local rig = self._rig
	if rig == nil then
		return nil
	end
	local ok, result = pcall(rig[method], rig, ...)
	if ok then
		return result
	end
	warn(string.format("[GameplayScreen] CrosshairRig:%s failed, back to the classic crosshair: %s", method, tostring(result)))
	self._rig = nil
	pcall(function()
		rig:Destroy()
	end)
	if self._reticle ~= nil then
		(self._reticle :: ImageLabel).Visible = true
	end
	return nil
end

--[[
	(2026-10-19, Trythis: the ink arc, PLAN.md §5 I5) A refused trigger, from MatchHud: a reload or a trigger pull refused
	for ink (_noteRefused), and the NO INK / RELOAD warning being raised. The crosshair rig shakes its gauge when it can
	(rig:Refused(now), the arc's; a rig without it ignores this). The same moment reported twice (the refusal and the
	warning it raises a frame later) reaches the rig once (RefusedRepeat s). Returns whether the rig got it.
]]
GameplayScreen.RefusedRepeat = 0.1
function GameplayScreen.OnRefused(self: GameplayScreen, now: number): boolean
	local rig = self._rig
	if not (rig and rig.Refused) then
		return false
	end
	if now - self._refusedAt >= 0 and now - self._refusedAt < GameplayScreen.RefusedRepeat then
		return false
	end
	self._refusedAt = now
	local ok, err = pcall(rig.Refused, rig, now)
	if not ok then
		warn("[GameplayScreen] CrosshairRig:Refused failed: " .. tostring(err))
	end
	return ok
end

-- (2026-10-12) a finite number, else nil (the rig's inputs)
local function finite(value: any): number?
	return if type(value) == "number" and value == value and value > -math.huge and value < math.huge then value else nil
end

-- (2026-10-07, user request) The gauge fades in when the gun is used and fades out TANK_IDLE seconds after the last
-- shot or reload. The transparencies are written whenever they differ from the fade's, so a screen transition that
-- restores the ones it recorded can't leave the gauge stuck half-faded.
function GameplayScreen._stepTank(self: GameplayScreen, frame: FrameInfo)
	local tank = self._tank
	if tank == nil then
		return
	end
	-- (2026-10-08) it stays while the gun is not full again (refilling), then TankIdle more
	if not self._tankFull then
		self._tankUsedAt = math.max(self._tankUsedAt, frame.Now - GameplayScreen.TankIdle + 0.5)
	end
	local want = if frame.Now - self._tankUsedAt < GameplayScreen.TankIdle then 1 else 0
	local show = self._tankShow
	if show < want then
		show = math.min(want, show + frame.Dt / TANK_FADE_IN)
	elseif show > want then
		show = math.max(want, show - frame.Dt / TANK_FADE_OUT)
	end
	self._tankShow = show
	-- (2026-10-12, crosshair redesign) a rig screen: the rig's gauge fades with this; the vertical tank stays hidden (no
	-- bubbles: the new gauge is an 8 px bar)
	if self._rig ~= nil then
		rigCall(self, "SetGaugeAlpha", show)
		if tank.Visible then
			tank.Visible = false
		end
		return
	end
	local visible = show > 0.001
	if tank.Visible ~= visible then
		tank.Visible = visible
	end
	if not visible then
		return
	end
	local alpha = show * show * (3 - 2 * show) -- smoothstep
	for _, look in self._tankLooks do
		local value = 1 - (1 - look.Base) * alpha
		local object = look.Object :: any
		if math.abs(object[look.Property] - value) > 1e-3 then
			object[look.Property] = value
		end
	end
	GameplayScreen._stepBubbles(self, frame, alpha)
end

-- (2026-10-08, user requests) Bubbles rising in the ink while it refills (a reload, or the tank regenerating) only. Small white
-- circles inside the fill (clipped to it) that rise from the bottom and fade near the surface.
function GameplayScreen._stepBubbles(self: GameplayScreen, frame: FrameInfo, alpha: number)
	local fill = self._inkFill
	if fill == nil then
		return
	end
	if #self._bubbles == 0 then
		fill.ClipsDescendants = true
		for index = 1, BUBBLE_COUNT do
			local bubble = Instance.new("Frame")
			bubble.Name = "Bubble" .. index
			bubble.AnchorPoint = Vector2.new(0.5, 0.5)
			bubble.BackgroundColor3 = Color3.new(1, 1, 1)
			bubble.BackgroundTransparency = 1
			bubble.BorderSizePixel = 0
			bubble.ZIndex = fill.ZIndex + 1
			bubble.Visible = false
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = bubble
			-- softer: the rim fades out (a white core, see-through edges)
			local soft = Instance.new("UIGradient")
			soft.Rotation = 90
			soft.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.45, 0.05), NumberSequenceKeypoint.new(0.55, 0.05), NumberSequenceKeypoint.new(1, 0.75) })
			soft.Parent = bubble
			bubble.Parent = fill
			table.insert(self._bubbles, { Frame = bubble, Born = -math.huge, Life = 1, X = 0.5, Size = 0.4 })
		end
	end
	-- (2026-10-08, user request) bubbles only while the ink refills (a reload, the tank regenerating), never while shooting
	if self._tankRefilling and alpha > 0.05 and frame.Now - self._bubbleAt >= BUBBLE_GAP_REFILL and not UiFx.IsReducedMotion() then
		for _, bubble in self._bubbles do
			if frame.Now - bubble.Born >= bubble.Life then
				self._bubbleAt = frame.Now
				bubble.Born = frame.Now
				bubble.Life = 0.55 + math.random() * 0.45
				bubble.X = 0.25 + math.random() * 0.5
				bubble.Size = BUBBLE_SIZE_MIN + math.random() * (BUBBLE_SIZE_MAX - BUBBLE_SIZE_MIN)
				break
			end
		end
	end
	for _, bubble in self._bubbles do
		local age = (frame.Now - bubble.Born) / bubble.Life
		local live = age >= 0 and age < 1 and alpha > 0.01
		if bubble.Frame.Visible ~= live then
			bubble.Frame.Visible = live
		end
		if live then
			local wobble = math.sin((frame.Now - bubble.Born) * 14 + bubble.X * 20) * 0.08
			bubble.Frame.Position = UDim2.fromScale(bubble.X + wobble, 1.05 - age * 1.0)
			-- round: sized in pixels from the fill's width (a width-only scale size would be 0 tall)
			local px = math.max(2, math.floor(bubble.Size * (0.8 + 0.2 * age) * fill.AbsoluteSize.X + 0.5))
			bubble.Frame.Size = UDim2.fromOffset(px, px)
			local fadeIn = math.clamp(age / 0.15, 0, 1)
			local fadeOut = math.clamp((1 - age) / 0.25, 0, 1)
			bubble.Frame.BackgroundTransparency = 1 - BUBBLE_OPACITY * fadeIn * fadeOut * alpha
		end
	end
end

-- True while the combatant stands (or swims) in enemy ink.
function GameplayScreen.onEnemyInk(entry: Combatant?): boolean
	return entry ~= nil and entry.Alive ~= false and (entry.State == CharacterState.Id.KidEnemyInk or entry.State == CharacterState.Id.SquidEnemyInk)
end

-- (2026-10-07, user request) The enemy-ink border: it oozes in (fade + a slight squeeze from outside the screen)
-- while the player is in enemy ink, breathes gently while they stay, and fades out once they leave.
function GameplayScreen._stepEnemyBorder(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local border = self._enemyBorder
	if border == nil then
		return
	end
	if self._rdAim ~= nil and self._rdAim.On then
		GameplayScreen._aimBorder(self, frame, entry) -- (2026-10-11, HUD redesign) lands from the edges, then sits still
		return
	end
	local want = if GameplayScreen.onEnemyInk(entry) and not self._mapOpen then 1 else 0
	local show = self._enemyShow
	if show < want then
		show = math.min(want, show + frame.Dt / ENEMY_BORDER_IN)
	elseif show > want then
		show = math.max(want, show - frame.Dt / ENEMY_BORDER_OUT)
	end
	self._enemyShow = show
	local visible = show > 0.001
	if border.Visible ~= visible then
		border.Visible = visible
	end
	if not visible then
		return
	end
	local alpha = show * show * (3 - 2 * show) -- smoothstep
	-- the enemy team's ink (the other team; the design's magenta without teams)
	local store = self._store
	local mine = store:LocalTeam()
	local ink = if mine == 1 or mine == 2 then store:TeamColor(if mine == 1 then 2 else 1) else ENEMY_BORDER_FALLBACK
	for _, image in self._enemyTinted do
		if image.ImageColor3 ~= ink then
			image.ImageColor3 = ink
		end
	end
	for _, look in self._enemyLooks do
		local value = 1 - (1 - look.Base) * alpha
		local object = look.Object :: any
		if math.abs(object[look.Property] - value) > 1e-3 then
			object[look.Property] = value
		end
	end
	-- it squeezes in from just outside the screen, then breathes (no motion with reduced motion on)
	local home = self._enemyHome :: UDim2
	local grow = (1 - alpha) * 0.05
	if want == 1 and not UiFx.IsReducedMotion() then
		grow += 0.006 * math.sin(frame.Now * 4)
	end
	local squeeze = GameplayScreen._hitSqueeze(self, frame.Now) -- (2026-10-16, D26) a hit squeezes it in (x0.97)
	local size = UDim2.new((home.X.Scale + grow) * squeeze, home.X.Offset, (home.Y.Scale + grow * 1.6) * squeeze, home.Y.Offset)
	if border.Size ~= size then
		border.Size = size
	end
end

function GameplayScreen._stepCrosshair(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local store = self._store
	local reticle = self._reticle
	local getReticle = self._options.Reticle
	-- (2026-10-12, crosshair redesign) one read of the weapon's reticle state a frame: the old reticle's and the rig's
	local state = if getReticle ~= nil and (reticle ~= nil or self._rig ~= nil) then getReticle() else nil
	if reticle ~= nil then
		local hostile = state ~= nil and state.TargetHostile == true
		local color = if hostile then Color3.fromRGB(255, 76, 86) else WHITE
		if reticle.ImageColor3 ~= color then
			reticle.ImageColor3 = color
		end
		local spread = if state ~= nil and type(state.Spread) == "number" then state.Spread else 0
		local scale = 1 + math.clamp(spread / 12, 0, 0.6)
		local reticleScale = Ui.scaleOf(reticle, "HudBloom")
		local aim = self._rdAim
		if aim ~= nil and aim.On then
			-- (2026-10-11, HUD redesign) the bloom on its own: _stepAim multiplies the kicks and the entrance into HudBloom
			aim.Bloom += (scale - aim.Bloom) * math.clamp(frame.Dt * 14, 0, 1)
		else
			reticleScale.Scale += (scale - reticleScale.Scale) * math.clamp(frame.Dt * 14, 0, 1)
		end
	end
	-- (2026-10-12, crosshair redesign) the rig, once a frame: the gun in hand picks its class; the raw spread (the rig takes
	-- off the gun's first-shot cone), charge, zoom and target; the squid tilt from MatchHud's options.Move (never while
	-- splatted, in a Super Jump, with the map open or during an inspect); the reload and the rounds
	if self._rig ~= nil then
		local move: any = nil
		local getMove = self._options.Move
		if getMove ~= nil then
			local ok, value = pcall(getMove)
			if ok and type(value) == "table" then
				move = value
			end
		end
		local free = not self._mapOpen
			and not self._inspecting
			and (entry == nil or (entry.Alive ~= false and entry.State ~= CharacterState.Id.SuperJumpCharge and entry.State ~= CharacterState.Id.SuperJumpTravel))
		local squid = free and move ~= nil and move.Squid == true
		rigCall(self, "Step", frame.Now, frame.Dt, {
			WeaponId = if entry ~= nil then GameplayScreen.slotWeapon(entry, entry.ActiveSlot or 1) else nil,
			Spread = if state ~= nil then finite(state.Spread) else nil,
			Charge = if state ~= nil then finite(state.Charge) else nil,
			Zoom = if state ~= nil then finite(state.Zoom) else nil,
			Hostile = state ~= nil and state.TargetHostile == true,
			Squid = squid,
			Swim = if squid then finite(move.Swim) or 0 else 0,
			Lateral = if move ~= nil then finite(move.Lateral) or 0 else 0,
			YawRate = if move ~= nil then finite(move.YawRate) or 0 else 0,
			Reloading = entry ~= nil and entry.Reloading == true,
			Ammo = if entry ~= nil then entry.Ammo else nil,
			Reduced = UiFx.IsReducedMotion(),
		})
	end
	-- The gauge beside the reticle. (2026-10-07, user request) A gun with a magazine fires from the magazine (the
	-- ink tank only pays when a reload completes), so the gauge shows the rounds left in it (draining per shot,
	-- refilling with the reload's progress); a slot without a magazine shows the ink tank (predicted ink when the
	-- weapon controller has it: smoother than the 10 Hz attribute). It shows while the gun is used and hides
	-- TANK_IDLE seconds after the last shot or reload.
	local fill = self._inkFill
	if fill ~= nil and entry ~= nil then
		local predicted = self._options.PredictedInk
		local ink = entry.Ink
		if predicted ~= nil then
			local value = predicted()
			if type(value) == "number" and value == value then
				ink = value
			end
		end
		local magSize = entry.MagSize
		local magazine = type(magSize) == "number" and magSize > 0 and type(entry.Ammo) == "number"
		local fraction, level
		if magazine then
			level = entry.Ammo :: number
			fraction = Ui.clamp01(level / (magSize :: number))
			self._tankFull = level >= (magSize :: number) and not entry.Reloading
			if entry.Reloading then
				-- (2026-10-08) a reload rises from where the magazine was to the Ready line, reached when the reload
				-- completes (the gun fires again); the rounds then land and the fill tops off to full
				local from = self._tankReloadFrom
				if from == nil then
					from = fraction
					self._tankReloadFrom = from
				end
				local progress = AmmoModel.reloadProgress(self._reloadSeenAt, entry.ReloadEndsAt, frame.ServerNow)
				if progress ~= nil then
					fraction = from + (GameplayScreen.TankReadyLine - from) * Ui.clamp01(progress)
				else
					fraction = from
				end
			else
				if self._tankReloadFrom ~= nil then
					self._tankReloadEnded = frame.Now
				end
				self._tankReloadFrom = nil
				-- the reload flag can clear a moment before the new round count arrives: no dip back down
				if frame.Now - self._tankReloadEnded < 0.4 and fraction < GameplayScreen.TankReadyLine then
					fraction = GameplayScreen.TankReadyLine
					self._tankFull = false
				end
			end
		else
			level = ink
			fraction = Ui.clamp01(ink / math.max(entry.MaxInk, 1))
			self._tankFull = fraction >= 0.999
		end
		local slot = entry.ActiveSlot or 1
		local last = self._tankLast
		if slot ~= self._tankSlot then
			self._tankSlot = slot
		elseif last ~= nil and level < last - 1e-3 then
			self._tankUsedAt = frame.Now -- a shot (rounds or ink went down)
			-- (2026-10-08) no bubbles while shooting: any still rising from a refill go at once
			for _, bubble in self._bubbles do
				bubble.Born = -math.huge
				bubble.Frame.Visible = false
			end
		end
		if entry.Reloading then
			self._tankUsedAt = frame.Now
		end
		-- (2026-10-08) refilling: a reload, or a tank without a magazine going back up (never a shot)
		self._tankRefilling = entry.Reloading or (not magazine and last ~= nil and level > last + 1e-4)
		self._tankLast = level
		GameplayScreen._stepTank(self, frame)
		local shown = if self._inkShown < 0 then fraction else self._inkShown + (fraction - self._inkShown) * math.clamp(frame.Dt * 12, 0, 1)
		if math.abs(shown - self._inkShown) > 1e-4 then
			self._inkShown = shown
			local height = self._inkFillHeight
			fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, height.Offset)
			-- (Group 356) it stands on the tank's bottom whatever its AnchorPoint (centre-anchored there)
			local anchorY = fill.AnchorPoint.Y
			if anchorY < 1 then
				fill.Position = UDim2.new(fill.Position.X.Scale, fill.Position.X.Offset, 1 - shown * (1 - anchorY), 0)
			end
		end
		local inkColor = store:InkColor(entry.Id)
		local low = if magazine then not entry.Reloading and AmmoModel.isLow(entry.Ammo, entry.MagSize) else fraction <= INK_LOW
		if self._rig ~= nil then
			-- (2026-10-12, crosshair redesign) the eased share, the low pulse; (user request) filled with the team's ink
			rigCall(self, "SetGauge", self._inkShown, low, inkColor)
		end
		local tint = if low then inkColor:Lerp(RED, 0.5 + 0.5 * math.sin(frame.Now * 9)) else inkColor
		if fill.BackgroundColor3 ~= tint then
			fill.BackgroundColor3 = tint
		end
	end
	-- Ammo "28 | 90" and the reload bar.
	local ammo = self._ammo
	if ammo ~= nil and entry ~= nil then
		local active = entry.ActiveSlot or 1
		local weaponId = GameplayScreen.slotWeapon(entry, active)
		local reserve = AmmoModel.reserve(entry.Ink, GameplayScreen.inkPerRound(weaponId))
		-- (2026-10-07, user request) AmmoCount false: no count (the ink bar beside the reticle shows what is left)
		local text = if self._ammoCount then AmmoModel.text(entry.Ammo, entry.MagSize, reserve) else nil
		-- (2026-10-12, user request) no "RELOADING" under the crosshair, nor its bar: the ink gauge shows the refill
		local reloading = entry.Reloading
		ammo.Visible = text ~= nil
		if text ~= nil then
			Ui.setText(ammo, text)
			Ui.setTextColor(ammo, if not reloading and AmmoModel.isLow(entry.Ammo, entry.MagSize) then RED else WHITE)
		end
		local bar, barFill = self._reloadBar, self._reloadFill
		if reloading and self._reloadSeenAt == nil then
			self._reloadSeenAt = frame.ServerNow
			if self._rdAim ~= nil and self._rdAim.On then
				self._rdAim.ReloadAt = frame.Now -- (2026-10-11, HUD redesign) "RELOADING" stamps in (_stepAim)
			end
		elseif not reloading then
			self._reloadSeenAt = nil
		end
		local progress = if reloading then AmmoModel.reloadProgress(self._reloadSeenAt, entry.ReloadEndsAt, frame.ServerNow) else nil
		if bar ~= nil and barFill ~= nil then
			bar.Visible = false -- (2026-10-12, user request) the ink gauge shows a reload's progress
			if progress ~= nil then
				barFill.Size = UDim2.fromScale(progress, 1)
				barFill.BackgroundColor3 = store:InkColor(entry.Id)
			end
		end
	end
	local points = self._points
	if points ~= nil and points.Visible and frame.Now >= self._pointsUntil then
		points.Visible = false
	end
end

-- While the stage map is open the map is the focus: the top cluster, crosshair, ink tank and hints step aside (the
-- loadout and health stay). (2026-10-06, Figma "Teleporting") As on INKWAVE's map the kill feed stays; the killstreak
-- meter (it ran under the map's title), the minimap card (the whole stage is on screen) and, on touch, the loadout
-- row (where the map's key bar is) step aside too.
function GameplayScreen.SetMapOpen(self: GameplayScreen, open: boolean)
	if self._mapOpen == open then
		return
	end
	self._mapOpen = open
	for _, path in { "ModeLabel", "Top", "Crosshair", "InkTank", "Killstreak", "Minimap" } do
		local part = Ui.gui(self._root, path)
		if part ~= nil then
			part.Visible = not open
		end
	end
	self:_showParts()
	if self._toast ~= nil and open then
		(self._toast :: GuiObject).Visible = false
		self._toastText = nil
	end
end

-- A short line under the kill bar (nil hides it).
function GameplayScreen.SetToast(self: GameplayScreen, text: string?)
	local toast = self._toast
	if self._mapOpen then
		text = nil
	end
	if toast == nil or text == self._toastText then
		return
	end
	self._toastText = text
	toast.Visible = text ~= nil
	if text ~= nil then
		Ui.setText(toast, string.upper(text))
		Ui.pop(toast, 1.2, 0.3)
	end
end

--[[
	(2026-10-10, gun inspect) The local player's gun inspect started (true; a restart too) or ended (false): MatchHud
	calls this from WeaponController.InspectChanged. A start bumps the "Inspect [V]" key cap, x InspectBump and back in
	InspectBumpTime (Ui.bump, the score boxes' pop; none with reduced motion); the same start reported twice within one
	bump bumps once. Nothing else on the HUD changes (the user's reference video).
]]
function GameplayScreen.SetInspecting(self: GameplayScreen, active: boolean)
	local was = self._inspecting
	self._inspecting = active == true
	if active ~= true then
		return
	end
	local now = os.clock()
	if was and now - self._inspectBumpAt < GameplayScreen.InspectBumpTime then
		return
	end
	self._inspectBumpAt = now
	self._inspectBumps += 1
	local cap = self._inspectCap
	if cap ~= nil then
		Ui.bump(cap, GameplayScreen.InspectBump, GameplayScreen.InspectBumpTime)
	end
end

--[[
	(2026-10-11, user request) The "Lobby [L]" row's state (MatchHud, Models/LobbyLeave): its label and tone ("Idle"
	white, "Busy" white: the request is out, "Refused" red). Its key cap bumps when the row turns Busy (the press:
	(2026-10-11, user request "should be instant once u pressed") one press leaves, the "Armed" yellow "Leave?" is gone)
	or Refused. A screen without the row ignores it.
]]
function GameplayScreen.SetLobby(self: GameplayScreen, text: string, tone: string)
	local label = self._lobbyLabel
	if label == nil or (text == self._lobbyText and tone == self._lobbyTone) then
		return
	end
	local toneChanged = tone ~= self._lobbyTone
	self._lobbyText = text
	self._lobbyTone = tone
	Ui.setText(label, text)
	Ui.setTextColor(label, if tone == "Refused" then RED else WHITE)
	local cap = self._lobbyCap
	if cap ~= nil and toneChanged and (tone == "Busy" or tone == "Refused") then
		Ui.bump(cap, GameplayScreen.InspectBump, GameplayScreen.InspectBumpTime)
	end
end

-- (2026-10-06) The corner minimap (MapController's MinimapView root) on the map card's screen; nil unmounts it.
function GameplayScreen.MountMinimap(self: GameplayScreen, content: GuiObject?)
	local previous = self._minimapContent
	if previous ~= nil and previous ~= content and previous.Parent ~= nil then
		previous.Parent = nil
	end
	self._minimapContent = content
	local card = self._minimap
	if content == nil or card == nil then
		return
	end
	-- the screen's rounded clip (a CanvasGroup): the whole map over the whole screen; else inset on the screen
	local clip = Ui.gui(card, "MapScreen.MapClip")
	local holder = clip or Ui.gui(card, "MapScreen") or card
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = if clip ~= nil then UDim2.fromScale(1, 1) else UDim2.fromScale(MINIMAP_INSET.X, MINIMAP_INSET.Y)
	content:SetAttribute("Fill", clip ~= nil)
	content.ZIndex = 1
	content.Parent = holder
end

-- (2026-10-06) The map card (nil when the screen has none).
function GameplayScreen.GetMinimapFrame(self: GameplayScreen): GuiObject?
	return self._minimap
end

-- "+Np" by the crosshair when the viewer's score grows.
function GameplayScreen.ShowPoints(self: GameplayScreen, gain: number, now: number)
	local points = self._points
	if points == nil or gain <= 0 then
		return
	end
	Ui.setText(Ui.find(points, "Label"), "+" .. Format.thousands(gain) .. "p")
	points.Visible = true
	self._pointsUntil = now + POINTS_HOLD
	Ui.pop(points, 1.5, 0.3)
end

function GameplayScreen._stepItems(self: GameplayScreen, entry: Combatant?)
	local store = self._store
	local color = if entry ~= nil then store:InkColor(entry.Id) else NEUTRAL
	local active = if entry ~= nil then (entry.ActiveSlot or 1) else 1
	for slot, item in self._items do
		local weaponId = if entry ~= nil then GameplayScreen.slotWeapon(entry, slot) else nil
		local key = tostring(weaponId)
		if key ~= item.WeaponKey then
			item.WeaponKey = key
			-- The model fills the dark well (and a little past it); the authored art is a placeholder.
			-- (2026-10-08) drawn as a sketch: the gun's flat white silhouette
			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				WeaponIcon.Set(holder, weaponId, ITEM_ICON_SIZE, "Sketch")
			end
			if item.Weapon ~= nil then
				(item.Weapon :: ImageLabel).ImageTransparency = 1
			end
		end
		local isActive = slot == active and weaponId ~= nil
		local stateKey = string.format("%s|%s|%s", tostring(isActive), tostring(weaponId ~= nil), color:ToHex())
		if item.StateKey ~= stateKey then
			item.StateKey = stateKey
			paint(item.Blob, if isActive then lighten(color, 0.1) elseif weaponId ~= nil then Color3.fromRGB(196, 194, 210) else Color3.fromRGB(110, 108, 124))
			local grow = if isActive then 1.1 else 0.94
			local base = item.BaseSize
			tween(
				item.Button,
				0.18,
				{ Size = UDim2.new(base.X.Scale * grow, base.X.Offset * grow, base.Y.Scale * grow, base.Y.Offset * grow) },
				Enum.EasingStyle.Back
			)
			local holder: GuiObject? = item.Well or item.Weapon
			if holder ~= nil then
				-- (2026-10-08) selected: white; not selected: faded out
				if self._rdAim ~= nil and self._rdAim.On then
					GameplayScreen._aimGunTint(holder, isActive) -- (2026-10-11, HUD redesign) R3c: white at 62 %, darker shadow
				else
					WeaponIcon.SetTint(holder, if isActive then WHITE else ITEM_IDLE_COLOR, if isActive then 0 else ITEM_IDLE_TRANSPARENCY)
				end
			end
		end
	end
end

-- (2026-10-08, user requests, GameplayPolishing2.0 + the user's reference image) The guns on the dark plate (PC /
-- console; touch keeps the slot row): every slot's gun as a white sketch with its key on the right, as the weapon bar
-- listed them. The one in hand is white at full size, with the plate behind it and its name underneath; the others
-- are faded (the weapon bar's idle look) and a little smaller. Switching guns slides the plate over, grows the new
-- gun and pops its name.
function GameplayScreen._stepPanel(self: GameplayScreen, entry: Combatant?)
	if self._panel == nil then
		return
	end
	local active = if entry ~= nil then (entry.ActiveSlot or 1) else 1
	local motion = not UiFx.IsReducedMotion()
	local inHand: string? = nil
	for index, slot in self._panelSlots do
		local weaponId = if entry ~= nil then GameplayScreen.slotWeapon(entry, index) else nil
		local weaponKey = tostring(weaponId)
		if weaponKey ~= slot.WeaponKey then
			slot.WeaponKey = weaponKey
			slot.StateKey = ""
			if slot.Gun ~= nil then
				WeaponIcon.Set(slot.Gun :: GuiObject, weaponId, PANEL_ICON_SIZE, "Sketch")
			end
			slot.Frame.Visible = weaponId ~= nil
		end
		local isActive = index == active and weaponId ~= nil
		if isActive then
			inHand = weaponId
		end
		local state = if isActive then "hand" else "idle"
		if slot.StateKey ~= state then
			local first = slot.StateKey == ""
			slot.StateKey = state
			if slot.Gun ~= nil then
				if self._rdAim ~= nil and self._rdAim.On then
					GameplayScreen._aimGunTint(slot.Gun :: GuiObject, isActive) -- (2026-10-11, HUD redesign) R3c
				else
					WeaponIcon.SetTint(
						slot.Gun :: GuiObject,
						if isActive then WHITE else ITEM_IDLE_COLOR,
						if isActive then 0 else ITEM_IDLE_TRANSPARENCY
					)
				end
			end
			local scale = slot.Scale
			if scale ~= nil then
				local goal = if isActive then 1 else PANEL_IDLE_SCALE
				if first or not motion then
					scale.Scale = goal
				else
					tween(scale, PANEL_POP_TIME, { Scale = goal }, Enum.EasingStyle.Back)
				end
			end
		end
	end
	-- the plate and the name follow the gun in hand
	local key = tostring(inHand) .. "|" .. active
	if key == self._panelKey then
		return
	end
	local first = self._panelKey == ""
	self._panelKey = key
	self._panelWeapon = inHand
	self._panelActive = if inHand ~= nil then active else nil
	Ui.setText(self._panelName, if inHand ~= nil then Catalog.weapon(inHand).Name else "")
	local highlight = self._panelHighlight
	local target = self._panelSlots[active]
	if highlight ~= nil then
		highlight.Visible = inHand ~= nil
		if target ~= nil then
			if first or not motion then
				highlight.Position = target.Frame.Position
			else
				tween(highlight, PANEL_SLIDE_TIME, { Position = target.Frame.Position }, Enum.EasingStyle.Quint)
			end
		end
	end
	if self._rdAim ~= nil and self._rdAim.On then
		if not first and inHand ~= nil then
			GameplayScreen._aimSwitch(self, active) -- (2026-10-11, HUD redesign) the plate's shine, the name's stamp, the key's flash
		end
	elseif not first and inHand ~= nil and motion then
		for _, pop in self._panelPops do
			pop.Scale = PANEL_POP_FROM
			tween(pop, PANEL_POP_TIME, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

-- (2026-10-06) The slots' key caps where the designer put them, whatever the slot's grow (active / idle tween)
-- or UiFx's hover scale: the caps line up with Settings' and Reload's on the right.
function GameplayScreen._pinKeycaps(self: GameplayScreen)
	for _, item in self._items do
		local keycap, home = item.Keycap, item.KeycapHome
		if keycap == nil or home == nil then
			continue
		end
		local base, size = item.BaseSize, item.Button.Size
		local gx = if base.X.Scale > 0 then size.X.Scale / base.X.Scale else 1
		local gy = if base.Y.Scale > 0 then size.Y.Scale / base.Y.Scale else 1
		for _, child in item.Button:GetChildren() do
			if child:IsA("UIScale") then
				gx *= child.Scale
				gy *= child.Scale
			end
		end
		if gx <= 0 or gy <= 0 then
			continue
		end
		local p, s = home.Position, home.Size
		local position = UDim2.new(0.5 + (p.X.Scale - 0.5) / gx, p.X.Offset / gx, 0.5 + (p.Y.Scale - 0.5) / gy, p.Y.Offset / gy)
		local scaled = UDim2.new(s.X.Scale / gx, s.X.Offset / gx, s.Y.Scale / gy, s.Y.Offset / gy)
		if keycap.Position ~= position then
			keycap.Position = position
		end
		if keycap.Size ~= scaled then
			keycap.Size = scaled
		end
	end
end

function GameplayScreen._stepSpecial(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local special = self._special
	if special == nil or entry == nil then
		return
	end
	local store = self._store
	local color = store:InkColor(entry.Id)
	local ready = entry.SpecialReady
	local charge = if ready then 1 else entry.SpecialCharge
	local blob = Ui.image(special, "Blob")
	local glow = Ui.image(special, "Glow")
	local icon = Ui.image(special, "Icon")
	local key = string.format("%s|%d|%s", color:ToHex(), math.floor(charge * 20), tostring(ready))
	if key ~= self._specialKey then
		local wasReady = string.sub(self._specialKey, -4) == "true"
		self._specialKey = key
		paint(blob, Color3.fromRGB(120, 118, 136):Lerp(lighten(color, 0.08), charge))
		if icon ~= nil then
			icon.ImageTransparency = if ready then 0 else 0.45
		end
		local drips = UiFx.Drips(special)
		if ready and not wasReady then
			if drips ~= nil then
				drips:Extend()
			end
			if self._specialShine == nil and blob ~= nil then
				self._specialShine = UiFx.Shine(blob :: ImageLabel, { Period = 2.4, Strength = 0.45 })
			end
		elseif not ready and wasReady then
			if drips ~= nil then
				drips:Rest()
			end
			local shine = self._specialShine
			if shine ~= nil then
				shine:Destroy()
				self._specialShine = nil
			end
		end
	end
	if glow ~= nil then
		glow.ImageColor3 = color
		glow.ImageTransparency = if ready then 0.25 + 0.2 * math.sin(frame.Now * 5) else 1 - 0.4 * charge
	end
end

-- (Group 356) The killstreak bar is the special's charge, filling from the bottom (smoothly); when it is full
-- "Ready (<key>)" pops up (the special's key on this device, "Ready!" on touch) and the fill pulses.
function GameplayScreen._stepKillstreak(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local fill = self._killFill
	if fill == nil or entry == nil then
		return
	end
	local ready = entry.SpecialReady
	local charge = if ready then 1 else Ui.clamp01(entry.SpecialCharge)
	local previous = self._killShown
	local shown = if previous < 0 then charge else previous + (charge - previous) * math.clamp(frame.Dt * 8, 0, 1)
	if math.abs(shown - charge) < 1e-3 then
		shown = charge
	end
	if shown ~= previous then
		self._killShown = shown
		local anchorY = fill.AnchorPoint.Y
		fill.Size = UDim2.new(fill.Size.X.Scale, fill.Size.X.Offset, shown, 0)
		fill.Position = UDim2.new(fill.Position.X.Scale, fill.Position.X.Offset, 1 - shown * (1 - anchorY), 0)
		fill.Visible = shown > 0.01
	end
	local tint = if ready then WHITE:Lerp(Color3.fromRGB(255, 236, 190), 0.5 + 0.5 * math.sin(frame.Now * 6)) else WHITE
	if fill.BackgroundColor3 ~= tint then
		fill.BackgroundColor3 = tint
	end
	local label = self._killLabel
	if label == nil then
		return
	end
	if ready ~= self._killReady then
		self._killReady = ready
		label.Visible = ready
		if ready then
			Ui.pop(label, 1.45, 0.35)
		end
	end
	local key = KeyHints.text("Special", frame.Device)
	local text = if key ~= "" then "Ready (" .. key .. ")" else "Ready!"
	if ready and text ~= self._killText then
		self._killText = text
		Ui.setText(label, text)
	end
end

function GameplayScreen._stepHealth(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local fill = self._healthFill
	if fill == nil or entry == nil then
		return
	end
	local fraction = Ui.clamp01(entry.HP / math.max(entry.MaxHP, 1))
	local last = self._lastHp
	if last ~= nil and entry.HP < last then
		-- Damage: the ghost keeps the old width a moment (near-white, as on the enemies' bars), and the line at the
		-- fill's edge flashes (2026-10-07: the enemy bars' effect; a bar without a Flash keeps the old white flash)
		self._ghostHoldUntil = frame.Now + GHOST_DELAY
		if self._healthFlash ~= nil then
			self._healthFlashAt = frame.Now
		else
			self._flashUntil = frame.Now + 0.12
			Ui.pop(fill, 1.04, 0.2)
		end
	end
	local aim = self._rdAim
	if aim ~= nil and aim.On then
		GameplayScreen._aimHealthChange(self, frame.Now, entry, last) -- (2026-10-11, HUD redesign) the HP number's flash, a heal's shine
	end
	self._lastHp = entry.HP
	local previous = self._hpShown
	local shown = if previous < 0 then fraction else previous + (fraction - previous) * math.clamp(frame.Dt * 16, 0, 1)
	if math.abs(shown - fraction) < 1e-3 then
		shown = fraction
	end
	self._hpShown = shown
	-- (2026-10-11, HUD redesign) the match start / respawn pours the fill in from empty (HudMotion Pour "Health"); 1 on
	-- any other screen
	local pour = if aim ~= nil and aim.On then GameplayScreen._aimPour(self, frame.Now) else 1
	local poured = aim ~= nil and pour ~= aim.FillPour
	if poured then
		aim.FillPour = pour
	end
	local size = fill.Size
	if shown ~= previous or poured then
		fill.Size = UDim2.new(shown * pour, 0, size.Y.Scale, size.Y.Offset)
		-- (Group 356) it grows from the bar's left edge whatever its AnchorPoint (centre-anchored there)
		if fill.AnchorPoint.X > 0 then
			fill.Position = UDim2.new(shown * pour * fill.AnchorPoint.X, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
		end
	end
	local low = fraction <= 0.3
	local base = GameplayScreen.healthColor(fraction)
	if frame.Now < self._flashUntil then
		base = WHITE
	elseif low then
		base = base:Lerp(WHITE, HEALTH_PULSE + HEALTH_PULSE * math.sin(frame.Now * 8)) -- (2026-10-09) a gentle glow
	end
	if fill.BackgroundColor3 ~= base then
		fill.BackgroundColor3 = base
	end
	local ghost = self._healthGhost
	if ghost ~= nil then
		local width = self._ghostWidth
		if frame.Now >= self._ghostHoldUntil then
			width += (shown - width) * math.clamp(frame.Dt * 6, 0, 1)
			if math.abs(width - shown) < 1e-3 then
				width = shown
			end
		end
		width = math.max(width, shown)
		if width ~= self._ghostWidth or shown ~= previous or poured then
			self._ghostWidth = width
			ghost.Size = UDim2.new(width * pour, 0, size.Y.Scale, size.Y.Offset)
			if ghost.AnchorPoint.X > 0 then
				ghost.Position = UDim2.new(width * pour * ghost.AnchorPoint.X, 0, ghost.Position.Y.Scale, ghost.Position.Y.Offset)
			end
		end
	end
	-- (2026-10-07) the hit line: at the fill's edge, bright at the hit, fading out; its glow in the bar's colour
	local flash = self._healthFlash
	if flash ~= nil then
		local age = frame.Now - self._healthFlashAt
		local alpha = if age >= 0 and age < HEALTH_FLASH_TIME then 1 - age / HEALTH_FLASH_TIME else 0
		alpha = alpha * alpha * (3 - 2 * alpha)
		local visible = alpha > 0.01
		if flash.Visible ~= visible then
			flash.Visible = visible
		end
		if visible then
			local position = UDim2.new(shown * pour, 0, flash.Position.Y.Scale, flash.Position.Y.Offset)
			if flash.Position ~= position then
				flash.Position = position
			end
			local glow = self._healthGlow
			if glow ~= nil then
				local tint = GameplayScreen.healthColor(fraction):Lerp(WHITE, 0.45)
				if glow.BackgroundColor3 ~= tint then
					glow.BackgroundColor3 = tint
				end
			end
			for _, look in self._healthFlashLooks do
				look.Object.BackgroundTransparency = 1 - (1 - look.Base) * alpha
			end
		end
	end
	Ui.setText(self._healthText, tostring(math.max(0, math.ceil(entry.HP * pour)))) -- (2026-10-11) counts up with a pour
end

function GameplayScreen._stepDevice(self: GameplayScreen, device: Device)
	if device == self._device then
		return
	end
	self._device = device
	local touch = device == "Touch"
	self:_showParts()
	local root = self._root
	-- (2026-10-08) the key bar: Grenade = the sub weapon's key (G), Leaderboard = the scoreboard's (TAB; (2026-10-10)
	-- keyboard only for now: no key on a pad, where the Leaderboard shortcut hides)
	for _, pair in {
		{ "Controls.LobbyKey", "Lobby" }, -- (2026-10-11) L; keyboard only
		{ "Controls.SettingsKey", "Settings" },
		{ "Controls.InspectKey", "Inspect" }, -- (2026-10-10, gun inspect) V; the d-pad's down on a pad
		{ "Actions.ReloadKey", "Reload" },
		{ "Actions.MapKey", "Map" },
		{ "KeyBar.GrenadeShortcut.GrenadeKey", "SubWeapon" },
		{ "KeyBar.LeaderboardShortcut.LeaderboardKey", "Scoreboard" },
	} do
		local key = Ui.find(root, pair[1] .. ".Keycap.Key")
		if key ~= nil and key:IsA("TextLabel") then
			key.Text = KeyHints.text(pair[2], device)
		end
	end
	-- (2026-10-10) the Leaderboard shortcut only where it has a key (keyboard: TAB)
	local boardShortcut = Ui.gui(root, "KeyBar.LeaderboardShortcut")
	if boardShortcut ~= nil then
		boardShortcut.Visible = KeyHints.text("Scoreboard", device) ~= ""
	end
	-- (2026-10-10, gun inspect) "Inspect [V]" only where Inspect has a key (none on touch: MobileController's INSPECT
	-- button; none before InputConfig binds the action)
	local inspectRow = self._inspectRow
	if inspectRow ~= nil then
		inspectRow.Visible = KeyHints.text("Inspect", device) ~= ""
	end
	-- (2026-10-11) "Lobby [L]" only where it has a key (keyboard)
	local lobbyRow = self._lobbyRow
	if lobbyRow ~= nil then
		lobbyRow.Visible = KeyHints.text("Lobby", device) ~= ""
	end
	local specialKey = Ui.find(root, "Loadout.SpecialBtn.Keycap")
	if specialKey ~= nil and specialKey:IsA("GuiObject") then
		specialKey.Visible = not touch
		local text = specialKey:FindFirstChild("Key")
		if text ~= nil and text:IsA("TextLabel") then
			text.Text = KeyHints.text("Special", device)
		end
	end
	-- (Group 356) the weapon slots' key caps: the slot keys ("1" - "3" on keyboard), hidden where there are none
	for slot = 1, 3 do
		local cap = Ui.find(root, "Loadout.Item" .. slot .. "Btn.Keycap")
		if cap ~= nil and cap:IsA("GuiObject") then
			local key = KeyHints.text("Slot" .. slot, device)
			cap.Visible = key ~= ""
			local label = cap:FindFirstChild("Key")
			if key ~= "" and label ~= nil and label:IsA("TextLabel") then
				label.Text = key
			end
		end
	end
	-- (2026-10-08) the plate's list: each gun's slot key ("1" - "3" on keyboard), hidden where there is none
	for index, slot in self._panelSlots do
		local key = KeyHints.text("Slot" .. index, device)
		if slot.Key ~= nil then
			(slot.Key :: GuiObject).Visible = key ~= ""
			if key ~= "" then
				Ui.setText(slot.Key, key)
			end
		end
	end
	-- (2026-10-06) parts with a touch place (the map card top left, the special's bar back down, the prompt
	-- above the loadout row) and the map card's key cap
	for _, layout in self._deviceLayouts do
		layout.Frame.Position = if touch then layout.TouchPosition else layout.Position
		layout.Frame.Size = if touch then layout.TouchSize else layout.Size
	end
	local mapKey = self._minimapKey
	if mapKey ~= nil then
		local text = GameplayScreen.mapKeyText(device)
		mapKey.Visible = text ~= ""
		local label = mapKey:FindFirstChild("Key")
		if text ~= "" and label ~= nil and label:IsA("TextLabel") then
			label.Text = text
		end
		-- no key cap (touch, where the card itself is the MAP button): "MAP" centres in its pill
		local mapLabel, home = self._minimapLabel, self._minimapLabelHome
		if mapLabel ~= nil and home ~= nil then
			mapLabel.Position = if text == "" then UDim2.new(0.5, 0, home.Y.Scale, home.Y.Offset) else home
		end
	end
	-- Touch: the loadout sits bottom-centre, away from the move stick (left half) and the action buttons.
	local loadout = self._loadout
	local home = self._loadoutHome
	if loadout ~= nil and home ~= nil then
		if touch then
			loadout.AnchorPoint = Vector2.new(0.5, 1)
			loadout.Position = UDim2.fromScale(0.5, 0.99)
		else
			loadout.AnchorPoint = home.Anchor
			loadout.Position = home.Position
		end
	end
	self:_layoutLoadout(touch)
end

-- (2026-10-08) Which right-hand parts show. PC / console: the Settings hint, the gun in hand on its plate and the
-- Grenade / Leaderboard bar (the open map hides the hint and the bar; the plate stays, as the slot column did).
-- Touch: the tappable slot row (hidden under the open map: its key bar sits there). A HUD without the plate (older
-- templates) keeps its slot column, and its old hint row while it has no key bar.
function GameplayScreen._showParts(self: GameplayScreen)
	local touch = self._device == "Touch"
	local open = self._mapOpen
	local panel = self._panel
	if self._controls ~= nil then
		(self._controls :: GuiObject).Visible = not touch and not open
	end
	if self._actions ~= nil then
		(self._actions :: GuiObject).Visible = not touch and not open and self._keyBar == nil
	end
	if self._keyBar ~= nil then
		(self._keyBar :: GuiObject).Visible = not touch and not open
	end
	if panel ~= nil then
		panel.Visible = not touch
	end
	if self._loadout ~= nil then
		(self._loadout :: GuiObject).Visible = if panel ~= nil then touch and not open else not (touch and open)
	end
	if self._rdAim ~= nil and self._rdAim.On then
		GameplayScreen._aimScrims(self) -- (2026-10-11, HUD redesign) the scrims step aside under the open map
	end
end

-- (Group 356) A column loadout (the slots stacked, taller than wide) becomes a row of its slots on touch, at the
-- bottom centre between the move stick and the buttons (a column there would cover the player); back on PC / pad.
function GameplayScreen._layoutLoadout(self: GameplayScreen, touch: boolean)
	local column = self._loadoutColumn
	local loadout = self._loadout
	if column == nil or loadout == nil then
		return
	end
	local ratio = loadout:FindFirstChildOfClass("UIAspectRatioConstraint")
	loadout.Size = if touch then column.RowSize else column.Size
	if ratio ~= nil then
		ratio.AspectRatio = if touch then column.RowAspect else column.Aspect
	end
	local count = #self._items
	for index, item in self._items do
		local home = column.Items[index]
		if home ~= nil then
			item.Button.Position = if touch then UDim2.fromScale((index - 0.5) / count, 0.5) else home.Position
			item.BaseSize = if touch then UDim2.fromScale(1 / count, 1) else home.Size
			item.Button.Size = item.BaseSize
			item.StateKey = "" -- the active slot grows again from its new size
		end
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, HUD redesign) The aim area and the bottom row
------------------------------------------------------------------------------------------------

--[[
	(2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §1 R1 / R3c / R3d / R6 and §2) Only on a
	screen whose ScreenGui has Redesign = true; any other screen behaves exactly as before. Feedback you act on plays in
	real time, decoration on the InkSplat kit through HudMotion (D9):
	  Crosshair       :OnShot kicks the reticle x1.07 (0.09 s); :OnHit pops it x1.16 (0.16 s; a heavy hit x1.22) with a
	                  white flash; :OnSplat pops it x1.26 (0.3 s) and flashes it red (0.42 s). One UIScale (HudBloom) =
	                  the spread's bloom x the kick x the reticle's entrance (Pose "Reticle"); the gauge (InkTank) stays
	                  hidden until the reticle is in. The flash is a runtime copy of the reticle image (HudFlash).
	  AmmoSlot        "RELOADING" stamps in from x1.3 when a reload starts
	  EnemyInkBorder  lands from the edges (x1.3 -> x1, quartic ease-out over 0.16 x the kit's TimeScale; fades in in
	                  0.12 s), then sits still; leaving, it fades out in 0.6 s while growing to x1.05; same tint
	  HealthBar       a hit: the HP number flashes red, opaque, x1.12 easing back in 0.3 s; healing 10 % or more: one
	                  shine along the fill; at 30 % or less (R6) the number pulses (x1 .. x1.06) pink-red, opaque, and
	                  Overlays.LowHealthEdge pulses at the screen's edges, deeper as health drops (hidden above 30 % and
	                  while splatted); the match start / respawn lands the bar (Pose "Health") and pours the fill in
	                  from empty, the number counting up with it (Pour "Health", in _stepHealth)
	  WeaponPanel     (R3c, and the touch slot row) guns not in hand white at 62 % over a darker shadow; a switch: one
	                  shine across Highlight.Plate, the name stamps (x1.3 on PanelPop), the slot's key flashes yellow
	                  back to white in 0.5 s; it lands and slides in from the right (Pose / Slide "Weapons")
	  KeyBar          (R3d) "Grenade" greys out (its text toward (190, 186, 204), label + key cap toward 42 %) in 0.25 s
	                  while the ink can't pay for the utility, and comes back in 0.25 s with a punch (x1.14);
	                  :OnGrenade punches it (x1.12); Pose "KeyBar"
	  Controls        (R1) a row's Pill keeps covering its label: when the text needs more room (Lobby's "Leaving...")
	                  the pill's left end moves out to 14 px left of the text, never in past the authored pill; its right
	                  end stays. The shown rows land top to bottom (Pose "Key1" .. "Key3", on the rows, never the caps)
	  Minimap         Pose "Map" on the card; "MapPill" on its MAP pill and key cap (scaled as one group about the pill's
	                  centre); one shine across the card (above the map, under the pill) 0.5 s into its landing
	  Overlays        the scrims (TopScrim / BottomScrim) step aside while the stage map is open
	Reduced motion: no scale / slide motion and no shines (the colours and the edges' still glow stay). The HP number's
	and the grenade's transparencies are written only while no UiScreens fade runs on the screen (a fade writes back
	what it recorded when it ends; the next frame corrects it); the low-health edges are rewritten every frame they show.
	MatchHud (helper C) calls :OnShot / :OnHit / :OnSplat / :OnGrenade.
]]

local AIM_SHOT_KICK, AIM_SHOT_TIME = 0.07, 0.09 -- real s: feedback plays at full speed (D9)
local AIM_HIT_KICK, AIM_HEAVY_KICK, AIM_HIT_TIME = 0.16, 0.22, 0.16
local AIM_SPLAT_KICK, AIM_SPLAT_TIME, AIM_SPLAT_FLASH = 0.26, 0.3, 0.42
local AIM_FLASH, AIM_HEAVY_FLASH = 0.5, 0.65 -- the flash copy's opacity at the hit
local AIM_FLASH_SIZE = 84 / 72 -- the flash copy is a little bigger than the reticle (the preview's glow)
local AIM_SPLAT_TINT = RED:Lerp(WHITE, 0.2) -- the reticle itself while a splat flashes
local AIM_STAMP_FROM = 1.3 -- "RELOADING" and the gun's name stamp in from this
local BORDER_FROM, BORDER_LAND, BORDER_FADE_IN = 1.3, 0.16, 0.12 -- BORDER_LAND in plan s (x InkSplat.TimeScale)
local BORDER_FADE_OUT, BORDER_GROW = 0.6, 0.05
local HP_FLASH_TIME, HP_FLASH_POP = 0.3, 0.12
local HP_LOW, HP_LOW_PULSE, HP_LOW_RATE = 0.3, 0.06, 7.5 -- (R6) health share, extra scale, rad / s
local HP_LOW_TINT = Color3.fromRGB(255, 150, 160)
local HEAL_SHINE_AT, HEAL_SHINE_TIME, HEAL_QUIET = 0.1, 0.6, 0.6 -- of MaxHP; s; s without a rise end a heal
-- (R6) the edges' opacity at the screen's edge: EDGE_BASE at 30 % health, + EDGE_DEEP toward 0 %; each band's
-- UIGradient (0.45 at the edge) lets EDGE_RAMP through
local EDGE_BASE, EDGE_DEEP, EDGE_RAMP = 0.32, 0.22, 0.55
local GUN_IDLE_TRANSPARENCY, GUN_IDLE_SHADOW = 0.38, 0.5 -- (R3c) white at 62 %, its dark copy at 50 %
local SWITCH_SHINE_DELAY, KEY_FLASH_TIME = 0.05, 0.5
local GRENADE_GREY = Color3.fromRGB(190, 186, 204)
local GRENADE_DIM, GRENADE_FADE, GRENADE_BACK, GRENADE_THROW = 0.42, 0.25, 1.14, 1.12
local PILL_PAD = 14 -- (R1) design px between a pill's left end and its label's text
local MAP_SHINE_AT = 0.5 -- s into the card's landing
local AIM_REST: HudMotion.Pose = { Scale = 1, Rotation = 0, Shown = true, Busy = false }

type AimPart = { Part: GuiObject, Scale: UIScale, Rotation: number } -- a part, its one UIScale, its authored tilt
type AimLook = { Object: Instance, Property: string, Base: number }
type AimRow = {
	Row: GuiObject,
	Order: number, -- its authored height (rows land top to bottom)
	Part: AimPart,
	Pill: GuiObject?,
	PillPosition: UDim2,
	PillSize: UDim2,
	Outline: GuiObject?,
	OutlineSize: UDim2,
	Label: TextLabel?,
	DesignWidth: number, -- the row's width in design px
	Left: number?, -- the pill's left end as drawn (row widths; nil = authored)
}
type FrameShine = { Frame: Frame, Gradient: UIGradient, StartedAt: number?, Duration: number }
type Aim = {
	On: boolean,
	Parts: { [string]: AimPart? },
	-- crosshair
	Bloom: number,
	ShotAt: number,
	HitAt: number,
	HitHeavy: boolean,
	SplatAt: number,
	Flash: ImageLabel?,
	ReloadAt: number,
	-- enemy-ink border
	BorderIn: boolean,
	BorderAt: number,
	BorderFromScale: number,
	BorderFromAlpha: number,
	BorderScale: number,
	BorderAlpha: number,
	-- health
	FillPour: number,
	HpHitAt: number,
	WasAlive: boolean,
	HealBase: number?,
	HealShone: boolean,
	HealRiseAt: number,
	HealShine: FrameShine?,
	Edge: GuiObject?,
	EdgeBands: { GuiObject },
	EdgeAlpha: number,
	-- weapon panel
	PanelHome: UDim2?,
	SwitchAt: number,
	SwitchSlot: number?,
	PlateShine: HudMotion.Shine?,
	-- key bar
	GrenadeKey: GuiObject?,
	GrenadeText: TextLabel?,
	GrenadeLooks: { AimLook },
	GrenadeOk: boolean?,
	GrenadeAt: number,
	GrenadeFrom: number,
	GrenadeThrowAt: number,
	GrenadeVisibility: number,
	-- key column
	Rows: { AimRow },
	-- minimap
	CapHome: UDim2?,
	CapDelta: UDim2?, -- from the MAP pill's centre to its key cap's
	CapMoved: boolean?, -- (merge) the pill moved last frame (its cap's Position is ours until it rests)
	MapShine: HudMotion.Shine?,
	MapShineHolder: ImageLabel?,
	MapShineArmed: boolean,
	-- overlays
	Scrims: { GuiObject },
}

-- The match HUD's presence timeline (HudMotion: MatchHud makes it, options.Motion brings it), nil when the screen has
-- none: every part then rests.
local function presenceOf(self: GameplayScreen): HudMotion.HudMotion?
	local motion = (self :: any)._hudMotion -- (merge) A1 named the instance _hudMotion (_motion is the MotionStyle string)
	if type(motion) ~= "table" then
		motion = (self._options :: any).Motion
	end
	return if type(motion) == "table" then motion :: HudMotion.HudMotion else nil
end

local function poseOf(motion: HudMotion.HudMotion?, key: string, now: number): HudMotion.Pose
	if motion == nil then
		return AIM_REST
	end
	return motion:Pose(key, now)
end

local transitions: any = nil

-- True while a UiScreens transition runs on the screen: it owns the transparencies until it ends.
local function fading(gui: Instance): boolean
	if transitions == nil then
		local ok, loaded = pcall(function(): any
			return require(script.Parent.Parent.Parent.Parent.UiScreens.Transitions) :: any
		end)
		transitions = if ok and type(loaded) == "table" then loaded else false
	end
	return type(transitions) == "table" and transitions.IsRunning(gui) == true
end

-- A part's one UIScale: its existing `name` one (shared with the code that already drives it), else a new "HudMotion"
-- one (not saved with the screen).
local function aimPart(part: GuiObject?, name: string?): AimPart?
	if part == nil then
		return nil
	end
	local scaleName = name or "HudMotion"
	local existed = part:FindFirstChild(scaleName) ~= nil
	local scale = Ui.scaleOf(part, scaleName)
	if not existed then
		scale.Archivable = false
	end
	return { Part = part, Scale = scale, Rotation = part.Rotation }
end

-- A pose on a part: the scale on its UIScale, the turn added to its authored tilt (written only when changed).
local function setPose(part: AimPart?, scale: number, rotation: number)
	if part == nil then
		return
	end
	if part.Scale.Scale ~= scale then
		part.Scale.Scale = scale
	end
	local angle = part.Rotation + rotation
	if part.Part.Rotation ~= angle then
		part.Part.Rotation = angle
	end
end

-- A stamp `age` s after it started (HudMotion.stamp from `from`), at its full start size on its first frame; 1 outside
-- it and with reduced motion.
local function stampAt(age: number, from: number, reduced: boolean): number
	if reduced or age < 0 or age >= HudMotion.stampEnd() then
		return 1
	end
	return HudMotion.stamp(math.max(age, 1e-4), from)
end

-- Screen px per design px (UiScale's factor: the smaller of width / DesignWidth, height / DesignHeight); 1 while the
-- screen isn't laid out.
local function designPixel(self: GameplayScreen): number
	local root = self._root
	local size = if root:IsA("GuiObject") then root.AbsoluteSize else self._gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	local width, height = self._gui:GetAttribute("DesignWidth"), self._gui:GetAttribute("DesignHeight")
	return math.min(
		size.X / (if type(width) == "number" and width > 0 then width else 1920),
		size.Y / (if type(height) == "number" and height > 0 then height else 1080)
	)
end

-- A part's width in design px: its Scale widths up to the screen's root (DesignWidth wide; the design is Scale-only).
local function designWidthOf(self: GameplayScreen, part: GuiObject): number
	local width = 1
	local node: Instance? = part
	while node ~= nil and node ~= self._root and node:IsA("GuiObject") do
		width *= node.Size.X.Scale
		node = node.Parent
	end
	local design = self._gui:GetAttribute("DesignWidth")
	return width * (if type(design) == "number" and design > 0 then design else 1920)
end

-- Where a label's text starts on screen (px), nil while it isn't laid out.
local function textLeftOf(label: TextLabel): number?
	local bounds, width = label.TextBounds.X, label.AbsoluteSize.X
	if bounds <= 0 or width <= 0 then
		return nil
	end
	local x = label.AbsolutePosition.X
	if label.TextXAlignment == Enum.TextXAlignment.Right then
		return x + width - bounds
	elseif label.TextXAlignment == Enum.TextXAlignment.Center then
		return x + (width - bounds) / 2
	end
	return x
end

-- Every visible transparency under `root` with its designed value (the grenade's label and key cap fade together).
local function looksOf(root: Instance): { AimLook }
	local looks: { AimLook } = {}
	local function add(object: Instance, property: string, value: number)
		if value < 1 then
			table.insert(looks, { Object = object, Property = property, Base = value })
		end
	end
	for _, item in root:GetDescendants() do
		if item:IsA("GuiObject") then
			add(item, "BackgroundTransparency", item.BackgroundTransparency)
			if item:IsA("TextLabel") or item:IsA("TextButton") then
				add(item, "TextTransparency", (item :: any).TextTransparency)
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
				add(item, "ImageTransparency", (item :: any).ImageTransparency)
			end
		elseif item:IsA("UIStroke") then
			add(item, "Transparency", item.Transparency)
		elseif item.ClassName == "UIShadow" then
			local ok, value = pcall(function(): any
				return (item :: any).Transparency
			end)
			if ok and type(value) == "number" then
				add(item, "Transparency", value)
			end
		end
	end
	return looks
end

-- (the health fill is a Frame; HudMotion.Shine needs an image) A white band sweeping once along a frame, inside its
-- round corners, stepped every frame; not saved with the screen.
local function frameShine(target: GuiObject, width: number, strength: number, duration: number): FrameShine
	local band = Instance.new("Frame")
	band.Name = "HudShine"
	band.Archivable = false
	band.BackgroundColor3 = WHITE
	band.BackgroundTransparency = 0
	band.BorderSizePixel = 0
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.fromScale(1, 1)
	band.ZIndex = target.ZIndex
	band.Active = false
	band.Visible = false
	band:SetAttribute("InkSplatFx", true)
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		corner:Clone().Parent = band
	end
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - width, 1),
		NumberSequenceKeypoint.new(0.5, 1 - strength),
		NumberSequenceKeypoint.new(0.5 + width, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = band
	band.Parent = target
	return { Frame = band, Gradient = gradient, StartedAt = nil, Duration = duration }
end

local function playFrameShine(shine: FrameShine, now: number)
	if not UiFx.IsReducedMotion() then
		shine.StartedAt = now
	end
end

local function stepFrameShine(shine: FrameShine, now: number)
	local started = shine.StartedAt
	local band = shine.Frame
	if started == nil or now < started or now - started >= shine.Duration then
		if band.Visible then
			band.Visible = false
		end
		if started ~= nil and now - started >= shine.Duration then
			shine.StartedAt = nil
		end
		return
	end
	local u = (now - started) / shine.Duration
	u = -(math.cos(math.pi * u) - 1) / 2 -- in-out sine, as HudMotion.Shine
	band.Visible = true
	shine.Gradient.Offset = Vector2.new(-1 + 2 * u, 0)
end

local subCosts: { [string]: number } = {} -- (R3d) Catalog.subInkCost per utility id (read once)

-- (R3d) Whether the local player's ink pays for their utility (InkCost 50, half the tank); a loadout without one: yes.
local function grenadeReady(self: GameplayScreen, entry: Combatant): boolean
	local sub = GameplayScreen.slotWeapon(entry, 3)
	if sub == nil then
		return true
	end
	local cost = subCosts[sub]
	if cost == nil then
		cost = Catalog.subInkCost(sub)
		subCosts[sub] = cost
	end
	local ink = entry.Ink
	local predicted = self._options.PredictedInk
	if predicted ~= nil then
		local value = predicted()
		if type(value) == "number" and value == value then
			ink = value
		end
	end
	return GameplayScreen.grenadeAffordable(ink, cost)
end

-- (R1) A pill keeps covering its row's label (measured at rest: TextBounds as drawn, the row's own scale at 1).
local function fitPill(row: AimRow)
	local pill, label = row.Pill, row.Label
	if pill == nil or label == nil then
		return
	end
	local frame = row.Row
	local width = frame.AbsoluteSize.X
	local textLeft = textLeftOf(label)
	if width <= 0 or textLeft == nil then
		return
	end
	local home, size = row.PillPosition, row.PillSize
	local anchor = pill.AnchorPoint.X
	local homeWidth = size.X.Scale + size.X.Offset / width
	local homeLeft = home.X.Scale + home.X.Offset / width - anchor * homeWidth
	local left = GameplayScreen.pillLeft((textLeft - frame.AbsolutePosition.X) / width, PILL_PAD / math.max(row.DesignWidth, 1), homeLeft)
	if math.abs(left - (row.Left or homeLeft)) < 0.5 / width then
		return -- under half a pixel: as it is
	end
	row.Left = left
	local outline = row.Outline
	if left >= homeLeft then
		pill.Position, pill.Size = home, size
		if outline ~= nil then
			outline.Size = row.OutlineSize
		end
		return
	end
	local grown = homeLeft + homeWidth - left -- the right end stays
	pill.Size = UDim2.new(grown, 0, size.Y.Scale, size.Y.Offset)
	pill.Position = UDim2.new(left + anchor * grown, 0, home.Y.Scale, home.Y.Offset)
	if outline ~= nil then
		-- the faint inner outline keeps its inset in px
		local inset = row.OutlineSize
		outline.Size = UDim2.new(1 - (1 - inset.X.Scale) * homeWidth / grown, inset.X.Offset, inset.Y.Scale, inset.Y.Offset)
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, HUD redesign) Pure maths (specs sample any instant)
------------------------------------------------------------------------------------------------

-- The reticle at `now` (MatchHud's clock) after the last shot / hit / splat: its kick (scale), the flash copy's
-- opacity (0..1) and how red it is (0..1, a splat).
function GameplayScreen.reticleKick(now: number, shotAt: number, hitAt: number, heavy: boolean, splatAt: number): (number, number, number)
	local hitAge, splatAge = now - hitAt, now - splatAt
	local scale = HudMotion.kick(now - shotAt, AIM_SHOT_KICK, AIM_SHOT_TIME)
	scale = math.max(scale, HudMotion.kick(hitAge, if heavy then AIM_HEAVY_KICK else AIM_HIT_KICK, AIM_HIT_TIME))
	scale = math.max(scale, HudMotion.kick(splatAge, AIM_SPLAT_KICK, AIM_SPLAT_TIME))
	local flash, red = 0, 0
	if hitAge >= 0 and hitAge < AIM_HIT_TIME then
		flash = (1 - hitAge / AIM_HIT_TIME) * (if heavy then AIM_HEAVY_FLASH else AIM_FLASH)
	end
	if splatAge >= 0 and splatAge < AIM_SPLAT_FLASH then
		red = 1 - splatAge / AIM_SPLAT_FLASH
		flash = math.max(flash, red * AIM_FLASH)
	end
	return scale, flash, red
end

-- The enemy-ink border `age` s into a move that started from (fromScale, fromAlpha): (scale of its size, alpha).
-- Entering: to x1 on a quartic ease-out (0.16 plan s at the kit's speed), alpha to 1 in 0.12 s. Leaving: alpha to 0 in
-- 0.6 s while it grows by 5 %. Reduced motion: fades only.
function GameplayScreen.enemyBorderPose(age: number, entering: boolean, fromScale: number, fromAlpha: number, reduced: boolean?): (number, number)
	local t = math.max(age, 0)
	if entering then
		local u = math.clamp(t / (BORDER_LAND * InkSplat.TimeScale), 0, 1)
		local scale = if reduced or u >= 1 then 1 else fromScale + (1 - fromScale) * (1 - (1 - u) ^ 4)
		return scale, fromAlpha + (1 - fromAlpha) * math.clamp(t / BORDER_FADE_IN, 0, 1)
	end
	local d = math.clamp(t / BORDER_FADE_OUT, 0, 1)
	return if reduced then fromScale else fromScale * (1 + BORDER_GROW * d), fromAlpha * (1 - d)
end

-- The HP number `hitAge` s after the last hit, at `fraction` health: (colour, scale, text transparency). A hit flashes
-- it red -> white and x1.12 -> x1 in 0.3 s, opaque; at 30 % or less it pulses x1 .. x1.06 at 7.5 rad / s, half-way to
-- pink-red, opaque; at rest it keeps the user's look (white, HealthTextTransparency). Reduced motion: no scale.
function GameplayScreen.hpNumberLook(hitAge: number, fraction: number, alive: boolean, now: number, reduced: boolean?): (Color3, number, number)
	local color, scale, transparency = WHITE, 1, GameplayScreen.HealthTextTransparency
	if hitAge >= 0 and hitAge < HP_FLASH_TIME then
		local u = hitAge / HP_FLASH_TIME
		color = RED:Lerp(WHITE, u)
		scale = 1 + HP_FLASH_POP * (1 - u)
		transparency = 0
	end
	if alive and fraction > 0 and fraction <= HP_LOW then
		local pulse = if reduced then 0.5 else 0.5 + 0.5 * math.sin(now * HP_LOW_RATE)
		scale *= 1 + HP_LOW_PULSE * pulse
		color = color:Lerp(HP_LOW_TINT, 0.5)
		transparency = 0
	end
	return color, if reduced then 1 else scale, transparency
end

-- (R6) The low-health edges' opacity at the screen's edge for `fraction` health (0 = hidden: above 30 %, or none
-- left). Deeper as it drops; a pulse at 7.5 rad / s (reduced motion: its middle, still).
function GameplayScreen.lowHealthAlpha(fraction: number, now: number, reduced: boolean?): number
	if not (fraction > 0 and fraction <= HP_LOW) then
		return 0
	end
	local depth = (HP_LOW - fraction) / HP_LOW
	local pulse = if reduced then 0.5 else 0.5 + 0.5 * math.sin(now * HP_LOW_RATE)
	return (EDGE_BASE + EDGE_DEEP * depth) * (0.75 + 0.25 * pulse)
end

-- (R6) An edge band's BackgroundTransparency for that opacity (its UIGradient lets EDGE_RAMP through at the edge).
function GameplayScreen.edgeTransparency(alpha: number): number
	return math.clamp(1 - alpha / EDGE_RAMP, 0, 1)
end

-- (R3d) Whether `ink` pays for a utility costing `cost` (unknown values: yes).
function GameplayScreen.grenadeAffordable(ink: number?, cost: number?): boolean
	if type(ink) ~= "number" or type(cost) ~= "number" or ink ~= ink or cost ~= cost then
		return true
	end
	return ink >= cost - 1e-6
end

-- (R3d) "Grenade" `changeAge` s after it became (un)affordable from visibility `from`, `throwAge` s after a throw:
-- (visibility 0.42 .. 1, how grey its text is 0..1, scale). Back to affordable it punches x1.14, a throw x1.12 (kit time).
function GameplayScreen.grenadeLook(ok: boolean, from: number, changeAge: number, throwAge: number, reduced: boolean?): (number, number, number)
	local target = if ok then 1 else GRENADE_DIM
	local u = if changeAge ~= changeAge then 1 else math.clamp(changeAge / GRENADE_FADE, 0, 1)
	local visibility = if u >= 1 then target else from + (target - from) * u
	local grey = math.clamp((1 - visibility) / (1 - GRENADE_DIM), 0, 1)
	local scale = 1
	if not reduced then
		if ok then
			scale *= HudMotion.punch(changeAge, GRENADE_BACK)
		end
		scale *= HudMotion.punch(throwAge, GRENADE_THROW)
	end
	return visibility, grey, scale
end

-- (R1) A pill's left end (in widths of its row) for a label whose text starts at `textLeft`: the authored `home`, or
-- further left so the text keeps `pad` of room (never in past the authored pill).
function GameplayScreen.pillLeft(textLeft: number?, pad: number, home: number): number
	if textLeft == nil or textLeft ~= textLeft then
		return home
	end
	return math.min(home, textLeft - pad)
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, HUD redesign) Build, step and the MatchHud signals
------------------------------------------------------------------------------------------------

-- The aim area / bottom row's state (GameplayScreen.new's last step): its parts' UIScales, the flash copy, the shines.
function GameplayScreen._buildAim(self: GameplayScreen): any
	local gui = self._gui
	local aim: Aim = {
		On = (self :: any)._redesign == true or gui:GetAttribute("Redesign") == true,
		Parts = {},
		Bloom = 1,
		ShotAt = -math.huge,
		HitAt = -math.huge,
		HitHeavy = false,
		SplatAt = -math.huge,
		Flash = nil,
		ReloadAt = -math.huge,
		BorderIn = false,
		BorderAt = -math.huge,
		BorderFromScale = 1,
		BorderFromAlpha = 0,
		BorderScale = 1,
		BorderAlpha = 0,
		FillPour = 1,
		HpHitAt = -math.huge,
		WasAlive = false,
		HealBase = nil,
		HealShone = false,
		HealRiseAt = -math.huge,
		HealShine = nil,
		Edge = nil,
		EdgeBands = {},
		EdgeAlpha = 0,
		PanelHome = nil,
		SwitchAt = -math.huge,
		SwitchSlot = nil,
		PlateShine = nil,
		GrenadeKey = nil,
		GrenadeText = nil,
		GrenadeLooks = {},
		GrenadeOk = nil,
		GrenadeAt = -math.huge,
		GrenadeFrom = 1,
		GrenadeThrowAt = -math.huge,
		GrenadeVisibility = 1,
		Rows = {},
		CapHome = nil,
		CapDelta = nil,
		MapShine = nil,
		MapShineHolder = nil,
		MapShineArmed = true,
		Scrims = {},
	}
	if not aim.On then
		return aim
	end
	local root = self._root
	-- the crosshair: HudBloom carries the bloom x the kick x the entrance; the flash is a copy of the reticle on it
	local reticle = self._reticle
	if reticle ~= nil then
		aim.Bloom = Ui.scaleOf(reticle, "HudBloom").Scale
		local flash = Instance.new("ImageLabel")
		flash.Name = "HudFlash"
		flash.Archivable = false
		flash.BackgroundTransparency = 1
		flash.Image = reticle.Image
		flash.ImageRectOffset = reticle.ImageRectOffset
		flash.ImageRectSize = reticle.ImageRectSize
		flash.ScaleType = reticle.ScaleType
		flash.ImageColor3 = WHITE
		flash.ImageTransparency = 1
		flash.AnchorPoint = Vector2.new(0.5, 0.5)
		flash.Position = UDim2.fromScale(0.5, 0.5)
		flash.Size = UDim2.fromScale(AIM_FLASH_SIZE, AIM_FLASH_SIZE)
		flash.ZIndex = reticle.ZIndex
		flash.Active = false
		flash.Visible = false
		flash:SetAttribute("InkSplatFx", true)
		flash.Parent = reticle
		aim.Flash = flash
	end
	aim.Parts.Ammo = aimPart(self._ammo)
	-- the health bar, its number, the heal's shine, the low-health edges (Overlays: next to Screen, not under it)
	aim.Parts.Health = aimPart(self._health)
	aim.Parts.HpNumber = aimPart(self._healthText)
	local fill = self._healthFill
	if fill ~= nil then
		aim.HealShine = frameShine(fill, 0.1, 0.75, HEAL_SHINE_TIME)
	end
	local overlays = gui:FindFirstChild("Overlays")
	local edge = Ui.gui(overlays, "LowHealthEdge")
	if edge ~= nil then
		edge.Visible = false
		aim.Edge = edge
		for _, band in edge:GetChildren() do
			if band:IsA("GuiObject") then
				table.insert(aim.EdgeBands, band)
			end
		end
	end
	for _, name in { "TopScrim", "BottomScrim" } do
		local scrim = Ui.gui(overlays, name)
		if scrim ~= nil then
			table.insert(aim.Scrims, scrim)
		end
	end
	-- the weapon panel and its plate's shine
	local panel = self._panel
	if panel ~= nil then
		aim.Parts.Weapons = aimPart(panel)
		aim.PanelHome = panel.Position
	end
	local plate = Ui.image(self._panelHighlight, "Plate")
	if plate ~= nil then
		aim.PlateShine = HudMotion.Shine.new(plate, { Duration = 0.45, Width = 0.22, Strength = 0.35 })
	end
	-- the key bar and "Grenade" (its label and key cap fade together)
	-- (2026-10-19, Trythis) on the Trythis template (ScreenGui Design = "Trythis") GameplayHUDNew moves the new key hints
	-- itself: no KeyBar pose part here (a second UIScale would stack on its pops) and no old Grenade key
	if gui:GetAttribute("Design") ~= "Trythis" then
		aim.Parts.KeyBar = aimPart(self._keyBar)
		local grenadeKey = Ui.gui(root, "KeyBar.GrenadeShortcut.GrenadeKey")
		if grenadeKey ~= nil then
			aim.GrenadeKey = grenadeKey
			aim.Parts.Grenade = aimPart(grenadeKey)
			aim.GrenadeText = Ui.textLabel(Ui.find(grenadeKey, "Label"))
			aim.GrenadeLooks = looksOf(grenadeKey)
		end
	end
	-- the key column's rows (a row = a frame with a Keycap), top to bottom
	local controls = self._controls
	if controls ~= nil then
		for _, child in controls:GetChildren() do
			if not child:IsA("GuiObject") or child:FindFirstChild("Keycap") == nil then
				continue
			end
			local row = child :: GuiObject
			local pill = Ui.gui(row, "Pill")
			local outline = Ui.gui(pill, "Outline")
			table.insert(aim.Rows, {
				Row = row,
				Order = row.Position.Y.Scale,
				Part = aimPart(row) :: AimPart,
				Pill = pill,
				PillPosition = if pill ~= nil then pill.Position else UDim2.new(),
				PillSize = if pill ~= nil then pill.Size else UDim2.new(),
				Outline = outline,
				OutlineSize = if outline ~= nil then outline.Size else UDim2.new(),
				Label = Ui.textLabel(Ui.find(row, "Label")),
				DesignWidth = designWidthOf(self, row),
				Left = nil,
			})
		end
		table.sort(aim.Rows, function(a: AimRow, b: AimRow): boolean
			return a.Order < b.Order
		end)
	end
	-- the map card, its MAP pill + key cap, and the card's shine (a see-through copy of the card above the map screen
	-- and its gloss, under the pill, carries it: on the card itself the map would cover it)
	local minimap = self._minimap
	-- (2026-10-19, Trythis) a round map (Minimap MapStyle = "Round") is moved by GameplayHUDNew: no pose parts, no shine
	if minimap ~= nil and minimap:GetAttribute("MapStyle") ~= "Round" then
		aim.Parts.Map = aimPart(minimap)
		local pill = Ui.gui(minimap, "Pill")
		local cap = Ui.gui(minimap, "Keycap")
		aim.Parts.MapPill = aimPart(pill)
		aim.Parts.MapCap = aimPart(cap)
		if pill ~= nil and cap ~= nil then
			local function centre(part: GuiObject): UDim2
				local p, s, a = part.Position, part.Size, part.AnchorPoint
				return UDim2.new(
					p.X.Scale + (0.5 - a.X) * s.X.Scale,
					p.X.Offset + (0.5 - a.X) * s.X.Offset,
					p.Y.Scale + (0.5 - a.Y) * s.Y.Scale,
					p.Y.Offset + (0.5 - a.Y) * s.Y.Offset
				)
			end
			aim.CapHome = cap.Position
			aim.CapDelta = centre(cap) - centre(pill)
		end
		local card = Ui.image(minimap, "Card")
		if card ~= nil then
			local gloss = Ui.gui(minimap, "Gloss")
			local holder = Instance.new("ImageLabel")
			holder.Name = "CardShine"
			holder.Archivable = false
			holder.BackgroundTransparency = 1
			holder.Image = card.Image
			holder.ImageRectOffset = card.ImageRectOffset
			holder.ImageRectSize = card.ImageRectSize
			holder.ImageTransparency = 1 -- only its shine shows
			holder.ScaleType = card.ScaleType
			holder.SliceCenter = card.SliceCenter
			holder.SliceScale = card.SliceScale
			holder.AnchorPoint = card.AnchorPoint
			holder.Position = card.Position
			holder.Size = card.Size
			holder.Rotation = card.Rotation
			holder.ZIndex = if gloss ~= nil then gloss.ZIndex else card.ZIndex + 2
			holder.Active = false
			holder:SetAttribute("InkSplatFx", true)
			holder.Parent = minimap
			aim.MapShineHolder = holder
			aim.MapShine = HudMotion.Shine.new(holder, { Duration = 0.7, Width = 0.25, Strength = 0.6 })
		end
	end
	return aim
end

local function stepAimCrosshair(self: GameplayScreen, aim: Aim, now: number, reduced: boolean, still: boolean, motion: HudMotion.HudMotion?)
	local reticle = self._reticle
	if reticle ~= nil then
		local pose = poseOf(motion, "Reticle", now)
		local kick, flash, red = GameplayScreen.reticleKick(now, aim.ShotAt, aim.HitAt, aim.HitHeavy, aim.SplatAt)
		local value = aim.Bloom * (if reduced then 1 else kick) * pose.Scale
		local bloom = Ui.scaleOf(reticle, "HudBloom")
		if bloom.Scale ~= value then
			bloom.Scale = value
		end
		if red > 0 then
			-- _stepCrosshair wrote this frame's colour (white / the hostile red); a splat tints it toward red
			reticle.ImageColor3 = reticle.ImageColor3:Lerp(AIM_SPLAT_TINT, red)
		end
		-- (2026-10-12, crosshair redesign) the rig takes the same entrance pose, kick and splat red
		if self._rig ~= nil then
			rigCall(self, "SetPose", pose.Scale, pose.Shown, if reduced then 1 else kick, red)
		end
		local overlay = aim.Flash
		if overlay ~= nil then
			local shown = flash > 0.01 and pose.Shown and not still
			if overlay.Visible ~= shown then
				overlay.Visible = shown
			end
			if shown then
				local color = if red > 0 then RED else WHITE
				if overlay.ImageColor3 ~= color then
					overlay.ImageColor3 = color
				end
				overlay.ImageTransparency = 1 - flash
			end
		end
		-- the gauge waits for the reticle
		local tank = self._tank
		if not pose.Shown and tank ~= nil and tank.Visible then
			tank.Visible = false
		end
	end
	-- "RELOADING" stamps in
	local ammo = aim.Parts.Ammo
	if ammo ~= nil then
		setPose(ammo, stampAt(now - aim.ReloadAt, AIM_STAMP_FROM, reduced), 0)
	end
end

local function stepAimHealth(self: GameplayScreen, aim: Aim, now: number, entry: Combatant?, reduced: boolean, still: boolean, motion: HudMotion.HudMotion?)
	local pose = poseOf(motion, "Health", now)
	setPose(aim.Parts.Health, pose.Scale, pose.Rotation)
	local fraction, alive = 1, false
	if entry ~= nil then
		fraction = Ui.clamp01(entry.HP / math.max(entry.MaxHP, 1))
		alive = entry.Alive ~= false and entry.HP > 0
	end
	-- the HP number: a hit's red flash and pop, the low-health pulse
	local number = self._healthText
	if number ~= nil and entry ~= nil then
		local color, scale, transparency = GameplayScreen.hpNumberLook(now - aim.HpHitAt, fraction, alive, now, reduced)
		Ui.setTextColor(number, color)
		setPose(aim.Parts.HpNumber, scale, 0)
		local label = Ui.textLabel(number)
		if label ~= nil and not still and label.TextTransparency ~= transparency then
			label.TextTransparency = transparency
		end
	end
	-- (R6) the red edges: written every frame they show (a fade's write-back never leaves them stale)
	local edge = aim.Edge
	if edge ~= nil then
		local alpha = if alive then GameplayScreen.lowHealthAlpha(fraction, now, reduced) else 0
		aim.EdgeAlpha = alpha
		local shown = alpha > 0
		if edge.Visible ~= shown then
			edge.Visible = shown
		end
		if shown then
			local value = GameplayScreen.edgeTransparency(alpha)
			for _, band in aim.EdgeBands do
				band.BackgroundTransparency = value
			end
		end
	end
	local shine = aim.HealShine
	if shine ~= nil then
		stepFrameShine(shine, now)
	end
end

local function stepAimPanel(self: GameplayScreen, aim: Aim, now: number, reduced: boolean, motion: HudMotion.HudMotion?)
	local panel = self._panel
	if panel == nil then
		return
	end
	local pose = poseOf(motion, "Weapons", now)
	setPose(aim.Parts.Weapons, pose.Scale, pose.Rotation)
	local home = aim.PanelHome
	if home ~= nil then
		local slide = if motion ~= nil and not reduced then motion:Slide("Weapons", now) else 0
		local position = if slide > 0 then home + UDim2.fromOffset(math.round(slide * designPixel(self)), 0) else home
		if panel.Position ~= position then
			panel.Position = position
		end
	end
	-- a switch: the name stamps, the new slot's key flashes yellow, the plate shines
	local age = now - aim.SwitchAt
	local stamp = stampAt(age, AIM_STAMP_FROM, reduced)
	for _, pop in self._panelPops do
		if pop.Scale ~= stamp then
			pop.Scale = stamp
		end
	end
	local index = aim.SwitchSlot
	if index ~= nil then
		local slot = self._panelSlots[index]
		local key = if slot ~= nil then slot.Key else nil
		if age < KEY_FLASH_TIME then
			Ui.setTextColor(key, YELLOW:Lerp(WHITE, math.clamp(age / KEY_FLASH_TIME, 0, 1)))
		else
			Ui.setTextColor(key, WHITE)
			aim.SwitchSlot = nil
		end
	end
	local shine = aim.PlateShine
	if shine ~= nil then
		shine:Step(now)
	end
end

local function stepAimKeyBar(self: GameplayScreen, aim: Aim, now: number, entry: Combatant?, reduced: boolean, still: boolean, motion: HudMotion.HudMotion?)
	if self._gui:GetAttribute("Design") == "Trythis" then
		return -- (2026-10-19, Trythis) the key hints' motion is GameplayHUDNew's (H1-H6); KeyBar.Visible stays _showParts'
	end
	local pose = poseOf(motion, "KeyBar", now)
	setPose(aim.Parts.KeyBar, pose.Scale, pose.Rotation)
	if aim.GrenadeKey == nil then
		return
	end
	local ok = if entry ~= nil then grenadeReady(self, entry) else (aim.GrenadeOk ~= false)
	if aim.GrenadeOk == nil then
		aim.GrenadeOk = ok -- the first frame: as it is, no motion
		aim.GrenadeFrom = if ok then 1 else GRENADE_DIM
		aim.GrenadeAt = -math.huge
	elseif ok ~= aim.GrenadeOk then
		aim.GrenadeOk = ok
		aim.GrenadeFrom = aim.GrenadeVisibility
		aim.GrenadeAt = now
	end
	local visibility, grey, scale = GameplayScreen.grenadeLook(ok, aim.GrenadeFrom, now - aim.GrenadeAt, now - aim.GrenadeThrowAt, reduced)
	aim.GrenadeVisibility = visibility
	setPose(aim.Parts.Grenade, scale, 0)
	local text = aim.GrenadeText
	if text ~= nil then
		local color = if grey <= 0 then WHITE elseif grey >= 1 then GRENADE_GREY else WHITE:Lerp(GRENADE_GREY, grey)
		if text.TextColor3 ~= color then
			text.TextColor3 = color
		end
	end
	if not still then
		for _, look in aim.GrenadeLooks do
			local value = 1 - (1 - look.Base) * visibility
			local object = look.Object :: any
			if math.abs(object[look.Property] - value) > 1e-3 then
				object[look.Property] = value
			end
		end
	end
end

local function stepAimRows(aim: Aim, now: number, motion: HudMotion.HudMotion?)
	local order = 0
	for _, row in aim.Rows do
		if row.Row.Visible then
			order += 1
			local pose = poseOf(motion, "Key" .. order, now)
			setPose(row.Part, pose.Scale, pose.Rotation)
			if pose.Scale == 1 and pose.Rotation == 0 then
				fitPill(row)
			end
		else
			setPose(row.Part, 1, 0)
		end
	end
end

local function stepAimMinimap(self: GameplayScreen, aim: Aim, now: number, motion: HudMotion.HudMotion?)
	local minimap = self._minimap
	if minimap == nil or minimap:GetAttribute("MapStyle") == "Round" then
		return -- (2026-10-19, Trythis) a round map's motion is GameplayHUDNew's (P1 / P7)
	end
	-- (merge) on touch the card holds still: MobileController measures it every 0.2 s to place the MAP / Settings
	-- buttons, which would jump with a landing (A1 holds ModeLabel still for the same reason)
	local touch = self._device == "Touch"
	local pose = if touch then AIM_REST else poseOf(motion, "Map", now)
	setPose(aim.Parts.Map, pose.Scale, pose.Rotation)
	-- the MAP pill stamps with its key cap as one group (about the pill's centre)
	local pill = if touch then AIM_REST else poseOf(motion, "MapPill", now)
	setPose(aim.Parts.MapPill, pill.Scale, 0)
	local cap = aim.Parts.MapCap
	setPose(cap, pill.Scale, 0)
	local home, delta = aim.CapHome, aim.CapDelta
	-- (merge) the cap's Position is only written while the pill moves (and once when it comes to rest): at rest it
	-- belongs to HudKeycaps, which sinks the cap while M is held
	local capMoving = pill.Busy or aim.CapMoved == true
	aim.CapMoved = pill.Busy
	if capMoving and cap ~= nil and home ~= nil and delta ~= nil then
		local k = pill.Scale - 1
		local position = home + UDim2.new(delta.X.Scale * k, delta.X.Offset * k, delta.Y.Scale * k, delta.Y.Offset * k)
		if cap.Part.Position ~= position then
			cap.Part.Position = position
		end
	end
	-- one shine across the card, 0.5 s into its landing (once per landing)
	local since = if motion ~= nil then motion:Since("Map", now) else nil
	local shine = aim.MapShine
	if since == nil or since < MAP_SHINE_AT then
		aim.MapShineArmed = true
	elseif aim.MapShineArmed then
		aim.MapShineArmed = false
		if shine ~= nil then
			shine:Play(now - (since - MAP_SHINE_AT))
		end
	end
	if shine ~= nil then
		shine:Step(now)
	end
end

-- (2026-10-11, HUD redesign) Every frame after _stepHealth: the motion of the aim area and the bottom row.
function GameplayScreen._stepAim(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local aim = self._rdAim :: Aim?
	if aim == nil or not aim.On then
		return
	end
	local now = frame.Now
	local reduced = UiFx.IsReducedMotion()
	local still = fading(self._gui) -- a UiScreens fade owns the transparencies this frame
	local motion = presenceOf(self)
	stepAimCrosshair(self, aim, now, reduced, still, motion)
	stepAimHealth(self, aim, now, entry, reduced, still, motion)
	stepAimPanel(self, aim, now, reduced, motion)
	stepAimKeyBar(self, aim, now, entry, reduced, still, motion)
	stepAimRows(aim, now, motion)
	stepAimMinimap(self, aim, now, motion)
end

-- (2026-10-11, HUD redesign) The enemy-ink border on a Redesign screen (_stepEnemyBorder): it lands from the edges
-- (x1.3 -> x1, fading in) and sits still; leaving, it fades out while growing a little. Re-entering mid-fade lands from
-- where it is. The tint and the per-image fade are the 2026-10-07 ones.
function GameplayScreen._aimBorder(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	local border = self._enemyBorder
	local aim = self._rdAim :: Aim
	if border == nil then
		return
	end
	local now = frame.Now
	local reduced = UiFx.IsReducedMotion()
	local want = GameplayScreen.onEnemyInk(entry) and not self._mapOpen
	if want ~= aim.BorderIn then
		local scale, alpha = GameplayScreen.enemyBorderPose(now - aim.BorderAt, aim.BorderIn, aim.BorderFromScale, aim.BorderFromAlpha, reduced)
		if want and alpha <= 0.001 then
			scale = if reduced then 1 else BORDER_FROM -- a fresh landing, from outside the screen
		end
		aim.BorderIn = want
		aim.BorderAt = now - frame.Dt -- the change happened during the frame that just ran: it starts at once
		aim.BorderFromScale, aim.BorderFromAlpha = scale, alpha
	end
	local scale, alpha = GameplayScreen.enemyBorderPose(now - aim.BorderAt, aim.BorderIn, aim.BorderFromScale, aim.BorderFromAlpha, reduced)
	aim.BorderScale, aim.BorderAlpha = scale, alpha
	local visible = alpha > 0.001
	if border.Visible ~= visible then
		border.Visible = visible
	end
	if not visible then
		return
	end
	-- the enemy team's ink (the other team; the design's magenta without teams)
	local store = self._store
	local mine = store:LocalTeam()
	local ink = if mine == 1 or mine == 2 then store:TeamColor(if mine == 1 then 2 else 1) else ENEMY_BORDER_FALLBACK
	for _, image in self._enemyTinted do
		if image.ImageColor3 ~= ink then
			image.ImageColor3 = ink
		end
	end
	for _, look in self._enemyLooks do
		local value = 1 - (1 - look.Base) * alpha
		local object = look.Object :: any
		if math.abs(object[look.Property] - value) > 1e-3 then
			object[look.Property] = value
		end
	end
	-- (2026-10-16, GameplayHUDNew D26) it breathes (+-0.6 %) while the viewer stays in the ink and squeezes in on a hit
	scale *= GameplayScreen._hitPulse(self, now, aim.BorderIn, reduced)
	local home = self._enemyHome :: UDim2
	local size = UDim2.new(home.X.Scale * scale, home.X.Offset * scale, home.Y.Scale * scale, home.Y.Offset * scale)
	if border.Size ~= size then
		border.Size = size
	end
end

-- (2026-10-11, HUD redesign) _stepHealth's news, before it stores this frame's HP: a hit flashes the number; a rise of
-- 10 % of MaxHP or more within one heal (rises less than HEAL_QUIET s apart) plays one shine along the fill. Not on the
-- first frame, while splatted, or on the respawn's refill (the pour shows that).
function GameplayScreen._aimHealthChange(self: GameplayScreen, now: number, entry: Combatant, last: number?)
	local aim = self._rdAim :: Aim
	local hp = entry.HP
	local alive = entry.Alive ~= false and hp > 0
	if last == nil or not alive or not aim.WasAlive then
		aim.HealBase, aim.HealShone = nil, false
	elseif hp < last then
		aim.HpHitAt = now
		aim.HealBase, aim.HealShone = nil, false
	elseif hp > last then
		if aim.HealBase == nil or now - aim.HealRiseAt > HEAL_QUIET then
			aim.HealBase, aim.HealShone = last, false
		end
		aim.HealRiseAt = now
		if not aim.HealShone and (hp - (aim.HealBase :: number)) / math.max(entry.MaxHP, 1) >= HEAL_SHINE_AT - 1e-6 then
			aim.HealShone = true
			local shine = aim.HealShine
			if shine ~= nil then
				playFrameShine(shine, now)
			end
		end
	end
	aim.WasAlive = alive
end

-- (2026-10-11, HUD redesign) How full the health fill is poured (HudMotion Pour "Health"; 1 without a timeline).
function GameplayScreen._aimPour(self: GameplayScreen, now: number): number
	local motion = presenceOf(self)
	if motion == nil or UiFx.IsReducedMotion() then
		return 1
	end
	return motion:Pour("Health", now)
end

-- (2026-10-11, HUD redesign) R3c: a gun in hand white; the others white at 62 % over a darker shadow copy.
function GameplayScreen._aimGunTint(holder: GuiObject, active: boolean)
	WeaponIcon.SetTint(holder, WHITE, if active then 0 else GUN_IDLE_TRANSPARENCY)
	if not active then
		local shadow = holder:FindFirstChild("WeaponShadow")
		if shadow ~= nil and shadow:IsA("ViewportFrame") then
			shadow.ImageTransparency = GUN_IDLE_SHADOW
		end
	end
end

-- (2026-10-11, HUD redesign) The gun in hand changed to slot `index` (_stepPanel): the plate shines, the name stamps and
-- the slot's key flashes (stepped by _stepAim).
function GameplayScreen._aimSwitch(self: GameplayScreen, index: number)
	local aim = self._rdAim :: Aim
	local now = self._now
	local previous = aim.SwitchSlot
	if previous ~= nil and previous ~= index then
		local slot = self._panelSlots[previous]
		Ui.setTextColor(if slot ~= nil then slot.Key else nil, WHITE)
	end
	aim.SwitchAt = now
	aim.SwitchSlot = index
	local shine = aim.PlateShine
	if shine ~= nil then
		shine:Play(now + SWITCH_SHINE_DELAY)
	end
end

-- (2026-10-11, HUD redesign) The scrims behind the top bar and the bottom row step aside while the stage map is open.
function GameplayScreen._aimScrims(self: GameplayScreen)
	local aim = self._rdAim :: Aim
	for _, scrim in aim.Scrims do
		if scrim.Visible == self._mapOpen then
			scrim.Visible = not self._mapOpen
		end
	end
end

-- (2026-10-11, HUD redesign) A new round: no reaction carries over.
function GameplayScreen._aimReset(self: GameplayScreen)
	local aim = self._rdAim :: Aim?
	if aim == nil or not aim.On then
		return
	end
	aim.ShotAt, aim.HitAt, aim.SplatAt, aim.ReloadAt = -math.huge, -math.huge, -math.huge, -math.huge
	aim.HitHeavy = false
	aim.BorderIn, aim.BorderAt, aim.BorderFromScale, aim.BorderFromAlpha = false, -math.huge, 1, 0
	aim.BorderScale, aim.BorderAlpha = 1, 0
	aim.HpHitAt, aim.WasAlive, aim.HealBase, aim.HealShone = -math.huge, false, nil, false
	aim.GrenadeOk, aim.GrenadeAt, aim.GrenadeThrowAt = nil, -math.huge, -math.huge
	local index = aim.SwitchSlot
	if index ~= nil then
		local slot = self._panelSlots[index]
		Ui.setTextColor(if slot ~= nil then slot.Key else nil, WHITE)
	end
	aim.SwitchAt, aim.SwitchSlot = -math.huge, nil
	if aim.Flash ~= nil then
		(aim.Flash :: ImageLabel).Visible = false
	end
	local edge = aim.Edge
	if edge ~= nil then
		edge.Visible = false
	end
	aim.EdgeAlpha = 0
	-- a running sweep ends
	if aim.PlateShine ~= nil then
		(aim.PlateShine :: HudMotion.Shine):Step(math.huge)
	end
	if aim.MapShine ~= nil then
		(aim.MapShine :: HudMotion.Shine):Step(math.huge)
	end
	local heal = aim.HealShine
	if heal ~= nil then
		heal.StartedAt = nil
		heal.Frame.Visible = false
	end
end

-- (2026-10-11, HUD redesign) The runtime copies go with the screen.
function GameplayScreen._aimDestroy(self: GameplayScreen)
	local aim = self._rdAim :: Aim?
	if aim == nil or not aim.On then
		return
	end
	if aim.PlateShine ~= nil then
		(aim.PlateShine :: HudMotion.Shine):Destroy()
	end
	if aim.MapShine ~= nil then
		(aim.MapShine :: HudMotion.Shine):Destroy()
	end
	if aim.HealShine ~= nil then
		(aim.HealShine :: FrameShine).Frame:Destroy()
	end
	if aim.Flash ~= nil then
		(aim.Flash :: ImageLabel):Destroy()
	end
	if aim.MapShineHolder ~= nil then
		(aim.MapShineHolder :: ImageLabel):Destroy()
	end
	aim.PlateShine, aim.MapShine, aim.HealShine, aim.Flash, aim.MapShineHolder = nil, nil, nil, nil, nil
end

-- (2026-10-11, HUD redesign) What the aim area / bottom row shows (Inspect().RedesignAim; nil on other screens).
function GameplayScreen._aimInspect(self: GameplayScreen): { [string]: any }?
	local aim = self._rdAim :: Aim?
	if aim == nil or not aim.On then
		return nil
	end
	local reticle = self._reticle
	local bloom = if reticle ~= nil then reticle:FindFirstChild("HudBloom") else nil
	local flash = aim.Flash
	local pills: { [string]: any } = {}
	local keys: { string } = {}
	for _, row in aim.Rows do
		if row.Row.Visible then
			table.insert(keys, row.Row.Name)
		end
		local pill = row.Pill
		if pill ~= nil then
			pills[row.Row.Name] = { Left = row.Left, Width = pill.Size.X.Scale, Authored = pill.Size == row.PillSize }
		end
	end
	local grenade = aim.Parts.Grenade
	local slot = if aim.SwitchSlot ~= nil then self._panelSlots[aim.SwitchSlot :: number] else nil
	local keyText = Ui.textLabel(if slot ~= nil then slot.Key else nil)
	return {
		ReticleScale = if bloom ~= nil and bloom:IsA("UIScale") then bloom.Scale else 1,
		Bloom = aim.Bloom,
		ReticleColor = if reticle ~= nil then reticle.ImageColor3 else nil,
		Flash = if flash ~= nil and flash.Visible then 1 - flash.ImageTransparency else 0,
		FlashColor = if flash ~= nil then flash.ImageColor3 else nil,
		ReloadStamp = if aim.Parts.Ammo ~= nil then (aim.Parts.Ammo :: AimPart).Scale.Scale else 1,
		Border = { In = aim.BorderIn, Scale = aim.BorderScale, Alpha = aim.BorderAlpha },
		LowHealthEdge = { Shown = aim.Edge ~= nil and (aim.Edge :: GuiObject).Visible, Alpha = aim.EdgeAlpha },
		Grenade = {
			Ok = aim.GrenadeOk,
			Visibility = aim.GrenadeVisibility,
			Scale = if grenade ~= nil then grenade.Scale.Scale else 1,
			Color = if aim.GrenadeText ~= nil then (aim.GrenadeText :: TextLabel).TextColor3 else nil,
		},
		NameStamp = if self._panelPops[1] ~= nil then self._panelPops[1].Scale else 1,
		PlateShine = aim.PlateShine ~= nil and (aim.PlateShine :: HudMotion.Shine):IsPlaying(self._now),
		KeyFlash = if keyText ~= nil then keyText.TextColor3 else nil,
		Keys = keys, -- the shown key-column rows, top to bottom (Key1, Key2, ...)
		Pills = pills,
		MapShine = aim.MapShine ~= nil and (aim.MapShine :: HudMotion.Shine):IsPlaying(self._now),
	}
end

-- (2026-10-11, HUD redesign) The local player fired a shot (MatchHud): the reticle kicks x1.07. Redesign screens only.
function GameplayScreen.OnShot(self: GameplayScreen, now: number)
	local aim = self._rdAim :: Aim?
	if aim ~= nil and aim.On then
		aim.ShotAt = now
	end
	if self._rig ~= nil then
		rigCall(self, "Shot", now) -- (2026-10-12, crosshair redesign) the class's kick, on every screen with a rig
	end
end

-- (2026-10-11, HUD redesign) The local player's shot hit an enemy (MatchHud; `heavy` = a head hit): the reticle pops
-- x1.16 (x1.22) with a white flash.
function GameplayScreen.OnHit(self: GameplayScreen, now: number, heavy: boolean?)
	local aim = self._rdAim :: Aim?
	if aim ~= nil and aim.On then
		aim.HitAt = now
		aim.HitHeavy = heavy == true
	end
	if self._rig ~= nil then
		rigCall(self, "Hit", now, if heavy == true then "head" else "hit") -- (2026-10-12) hit-marker ticks (gold: heavy)
	end
end

-- (2026-10-11, HUD redesign) The local player splatted someone (MatchHud): the reticle flashes red and pops x1.26.
function GameplayScreen.OnSplat(self: GameplayScreen, now: number)
	local aim = self._rdAim :: Aim?
	if aim ~= nil and aim.On then
		aim.SplatAt = now
	end
	if self._rig ~= nil then
		rigCall(self, "Hit", now, "kill") -- (2026-10-12, crosshair redesign) the red splat ticks
	end
end

-- (2026-10-11, HUD redesign) The local player threw their grenade (MatchHud): "Grenade" on the key bar punches x1.12.
function GameplayScreen.OnGrenade(self: GameplayScreen, now: number)
	local aim = self._rdAim :: Aim?
	if aim ~= nil and aim.On then
		aim.GrenadeThrowAt = now
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-16, GameplayHUDNew D25 / D26) The feed pills' looks; the hit goo and the dropping ink
------------------------------------------------------------------------------------------------

-- A call into the HitInk child (nil without one). One that errors is dropped, so the border goes on as before (one bad
-- frame must not stop the screen: MatchHud stops it after 5 errors).
local function hitCall(self: GameplayScreen, method: string, ...: any): any
	local hitInk = self._hitInk
	if hitInk == nil then
		return nil
	end
	local ok, result = pcall((hitInk :: any)[method], hitInk, ...)
	if ok then
		return result
	end
	warn(string.format("[GameplayScreen] HitInk:%s failed, the enemy-ink border goes on without it: %s", method, tostring(result)))
	self._hitInk = nil
	pcall(function()
		(hitInk :: any):Destroy()
	end)
	return nil
end

-- The enemy team's ink (the other team; the design's magenta without teams), as the in-ink border is tinted.
local function enemyInk(self: GameplayScreen): Color3
	local store = self._store
	local mine = store:LocalTeam()
	return if mine == 1 or mine == 2 then store:TeamColor(if mine == 1 then 2 else 1) else ENEMY_BORDER_FALLBACK
end

-- The Redesign border's breath x squeeze (1 without HitInk).
function GameplayScreen._hitPulse(self: GameplayScreen, now: number, inInk: boolean, reduced: boolean): number
	local scale = hitCall(self, "Pulse", now, inInk, reduced)
	return if type(scale) == "number" then scale else 1
end

-- The classic border's squeeze (it breathes on its own; 1 without HitInk).
function GameplayScreen._hitSqueeze(self: GameplayScreen, now: number): number
	local scale = hitCall(self, "Squeeze", now, UiFx.IsReducedMotion())
	return if type(scale) == "number" then scale else 1
end

-- (2026-10-16, D26) A shot hit the viewer (MatchHud, from DamageTaken: the attacker, where the shot came from, the
-- damage): the enemy-ink goo splashes in on the screen edge facing the shooter (the damage arcs' angle), in their ink, and
-- drops run off it. Nothing for a hit without an attacker, while the map is open, or without a camera.
function GameplayScreen.OnDamaged(self: GameplayScreen, attackerId: number?, source: Vector3?, amount: number, now: number)
	if self._hitInk == nil or attackerId == nil or typeof(source) ~= "Vector3" or self._mapOpen then
		return
	end
	if type(amount) ~= "number" or not (amount > 0) then
		return
	end
	local angle = HitInk.angleOf(workspace.CurrentCamera, source :: Vector3)
	if angle == nil then
		return
	end
	hitCall(self, "Hit", now, angle, amount, self._store:InkColor(attackerId), UiFx.IsReducedMotion())
end

-- (2026-10-16, D26) The hit goo, the drips' ooze and the drops, every frame after the border.
function GameplayScreen._stepHitInk(self: GameplayScreen, frame: FrameInfo, entry: Combatant?)
	if self._hitInk == nil then
		return
	end
	local border = self._enemyBorder
	local aim = self._rdAim
	local alpha = 0
	if border ~= nil and border.Visible then
		if aim ~= nil and aim.On then
			alpha = aim.BorderAlpha
		else
			local show = self._enemyShow
			alpha = show * show * (3 - 2 * show)
		end
	end
	hitCall(self, "Step", {
		Now = frame.Now,
		InInk = GameplayScreen.onEnemyInk(entry),
		BorderAlpha = alpha,
		MapOpen = self._mapOpen,
		Reduced = UiFx.IsReducedMotion(),
		Ink = enemyInk(self),
	})
end

-- (2026-10-16, D25) The gold / red pills' pop, and every shown pill's edge / glow transparencies again when no UiScreens
-- fade runs (a fade gives back the ones it recorded).
function GameplayScreen._stepFeedLooks(self: GameplayScreen, frame: FrameInfo)
	local reduced = UiFx.IsReducedMotion()
	local still = fading(self._gui)
	for _, row in self._rows do
		local visible = row.Frame.Visible
		local pop = row.LookBase.Pop
		local scale = if visible then FeedLook.pop(frame.Now - row.LookAt, row.Look, reduced) else 1
		if pop.Scale ~= scale then
			pop.Scale = scale
		end
		if visible and not still then
			FeedLook.hold(row.LookBase, row.Look, row.LookMine)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Frame loop and inspection
------------------------------------------------------------------------------------------------

function GameplayScreen.Step(self: GameplayScreen, frame: FrameInfo)
	self._now = frame.Now
	local store = self._store
	local entry = store:Local()
	self:_stepDevice(frame.Device)
	self:_stepMode()
	self:_stepScores(frame.Now)
	self:_stepTimer(frame)
	self:_stepBar(frame)
	self:_stepSplats(frame) -- (2026-10-09)
	self:_stepWiggle(frame)
	if #self._feed:Step(frame.Now) > 0 then
		self:_layoutFeed(true)
	end
	self:_fitFeed()
	self:_stepFeed(frame) -- (2026-10-08) the pills' slide springs
	if self._strip ~= nil then
		GameplayScreen._stripCall(self, "Step", frame.Now, frame.Dt, fading(self._gui), self._mapOpen) -- (2026-10-19, Trythis)
	end
	self:_stepFeedLooks(frame) -- (2026-10-16, D25) the gold / red pills' pop
	self:_stepRedesignTop(frame) -- (2026-10-11, HUD redesign) top bar, kill bar, kill feed
	self:_stepCrosshair(frame, entry)
	self:_stepEnemyBorder(frame, entry)
	self:_stepHitInk(frame, entry) -- (2026-10-16, D26) the hit goo and the dropping ink
	self:_stepItems(entry)
	self:_stepPanel(entry)
	self:_pinKeycaps()
	self:_stepSpecial(frame, entry)
	self:_stepKillstreak(frame, entry)
	self:_stepHealth(frame, entry)
	self:_stepAim(frame, entry) -- (2026-10-11, HUD redesign) the aim area and the bottom row (Redesign screens)
	if self._rig ~= nil then
		rigCall(self, "Render", frame.Now, fading(self._gui)) -- (2026-10-12, crosshair redesign) a fade owns the transparencies
	end
end

-- A new round: the feed and the bar start over.
function GameplayScreen.Reset(self: GameplayScreen)
	if self._spray ~= nil then
		(self._spray :: InkSplat.Spray):Clear() -- (2026-10-09)
	end
	self._feed:Clear()
	self:_layoutFeed(false)
	table.clear(self._feedEvents) -- (2026-10-19, Trythis) a new round's events are new
	self._barSignature = ""
	self._barVersion = -1
	if self._rdTop ~= nil then
		GameplayScreen._rdReset(self) -- (2026-10-11, HUD redesign)
	end
	self._lastHp = nil
	self._hpShown = -1
	self._inkShown = -1
	self._tankUsedAt = -math.huge
	self._tankLast = nil
	self._tankShow = 0
	self._tankFull = true
	self._tankReloadFrom = nil
	self._enemyShow = 0
	if self._enemyBorder ~= nil then
		(self._enemyBorder :: GuiObject).Visible = false
	end
	hitCall(self, "Clear") -- (2026-10-16, D26) no hit goo or drops left over
	GameplayScreen._aimReset(self) -- (2026-10-11, HUD redesign)
	if self._rig ~= nil then
		rigCall(self, "Reset") -- (2026-10-12, crosshair redesign)
	end
	if self._tank ~= nil then
		(self._tank :: GuiObject).Visible = false
	end
	self._killShown = -1
end

export type Inspection = {
	Mode: string,
	Goal: string,
	Left: { Team: number, Score: string },
	Right: { Team: number, Score: string },
	Timer: string,
	Bar: { { Rank: string, Kills: string, Id: number?, Local: boolean, Avatar: string, Visible: boolean } },
	LocalRank: number?,
	Feed: { string },
	Ammo: string?,
	Ink: number,
	InkTankShown: boolean, -- (2026-10-07) the gauge beside the reticle is up (the gun was used lately); (2026-10-12) the rig's gauge on a rig screen
	EnemyInkBorder: boolean, -- (2026-10-07) the enemy-ink border shows
	RedesignAim: { [string]: any }?, -- (2026-10-11, HUD redesign) the aim area / bottom row's motion (nil: not a Redesign screen)
	Crosshair: { [string]: any }?, -- (2026-10-12, crosshair redesign) CrosshairRig:Inspect() (nil: a Classic crosshair)
	Hp: string,
	HpFill: number,
	HpGhost: number, -- (2026-10-07) the lost health still shown near-white
	HpFlash: boolean, -- (2026-10-07) the hit line is showing
	Items: { string },
	ActiveSlot: number?,
	SpecialReady: boolean,
	Killstreak: number,
	KillstreakText: string?,
	Hints: { [string]: string },
	-- (2026-10-08) the plate (nil: the HUD has none): the gun in hand, its name, the listed guns, the slot the plate
	-- highlights, the keys shown; and whether the slot column / row shows
	Panel: { Weapon: string?, Name: string, Shown: boolean, Slots: { string }, Active: number?, Keys: { string } }?,
	LoadoutShown: boolean,
	MapKey: string?, -- (2026-10-06) the map card's key cap as shown (nil when hidden)
	MinimapMounted: boolean,
	Inspecting: boolean, -- (2026-10-10, gun inspect) the last :SetInspecting
	InspectBumps: number, -- (2026-10-10, gun inspect) key-cap bumps so far
	Lobby: { Text: string, Tone: string }, -- (2026-10-11) the "Lobby [L]" row's label and tone as last written
	-- (2026-10-11, HUD redesign) the top's redesign state (_rdInspect; nil without Redesign)
	RedesignTop: { [string]: any }?,
	FeedLooks: { string }, -- (2026-10-16, D25) each feed item's pill, oldest first: "Normal" | "Mine" | "Died" | "Off"
	HitInk: { [string]: any }?, -- (2026-10-16, D26) HitInk:Inspect() (nil: no enemy-ink border)
	StripFeed: { [string]: any }?, -- (2026-10-19, Trythis) StripFeed:Inspect() (nil: no strip feed); FeedLooks adds "Event"
}

function GameplayScreen.Inspect(self: GameplayScreen): Inspection
	local bar = {}
	local view = self._barView
	if view ~= nil then
		for _, slot in view.Slots do
			for _, card in self._cards do
				if card.Id == slot.Entry.Id then
					local photo = card.Photo
					local score = Ui.textLabel(card.Score)
					table.insert(bar, {
						Rank = Ui.getText(card.Rank),
						Kills = Ui.getText(card.Score),
						Id = card.Id,
						Local = score ~= nil and score.TextColor3 == YELLOW,
						Avatar = if photo ~= nil and photo.Visible then photo.Image else "",
						Visible = card.Frame.Visible,
					})
					break
				end
			end
		end
	end
	-- (Chat 42) What each row SHOWS, oldest first: "killer > icon > victim" (icon = the model's id, or the
	-- pictogram in brackets: "[TidalSlam]", "[Skull]").
	local feed: { string } = {}
	local feedLooks: { string } = {} -- (2026-10-16, D25)
	-- (2026-10-19, Trythis) a strip feed: what its rows show ("killer > icon > victim", or "player WORDS" for an event)
	local stripView: { [string]: any }? = if self._strip ~= nil then GameplayScreen._stripCall(self, "Inspect") else nil
	local stripRows: { [number]: { [string]: any } } = {}
	if stripView ~= nil then
		for _, view in stripView.Rows do
			if view.ItemId ~= nil then
				stripRows[view.ItemId] = view
			end
		end
	end
	for _, item in self._feed:GetItems() do
		local strip = stripRows[item.Id]
		if strip ~= nil then
			table.insert(feed, strip.Drawn)
			table.insert(feedLooks, strip.Look)
			continue
		end
		local row = rowFor(self, item.Id)
		table.insert(feed, if row ~= nil and row.Drawn ~= "" then row.Drawn else string.format("%s > ? > %s", item.KillerName, item.VictimName))
		table.insert(feedLooks, if row ~= nil then row.Look else "?")
	end
	local hints: { [string]: string } = {}
	local function shown(node: GuiObject): boolean -- (2026-10-08) every frame up to the screen's root is visible
		local current: Instance? = node
		while current ~= nil and current ~= self._root do
			if current:IsA("GuiObject") and not current.Visible then
				return false
			end
			current = current.Parent
		end
		return true
	end
	for _, path in {
		"Controls.LobbyKey", -- (2026-10-11)
		"Controls.SettingsKey",
		"Controls.InspectKey", -- (2026-10-10, gun inspect)
		"Actions.ReloadKey",
		"Actions.MapKey",
		"Actions.ScoreboardKey",
		"Controls.EmoteKey",
		"KeyBar.GrenadeShortcut.GrenadeKey",
		"KeyBar.LeaderboardShortcut.LeaderboardKey",
	} do
		local hint = Ui.gui(self._root, path)
		local key = Ui.find(self._root, path .. ".Keycap.Key")
		hints[path] = if hint ~= nil and shown(hint) and key ~= nil and key:IsA("TextLabel") then key.Text else "(hidden)"
	end
	local panel = self._panel
	local panelView = nil
	if panel ~= nil then
		local slots: { string } = {}
		local keys: { string } = {}
		for _, slot in self._panelSlots do
			table.insert(slots, if slot.Frame.Visible then slot.WeaponKey else "(hidden)")
			table.insert(keys, if slot.Key ~= nil and (slot.Key :: GuiObject).Visible then Ui.getText(slot.Key) else "(hidden)")
		end
		panelView = {
			Weapon = self._panelWeapon,
			Name = Ui.getText(self._panelName),
			Shown = shown(panel),
			Slots = slots,
			Active = self._panelActive,
			Keys = keys,
		}
	end
	local items: { string } = {}
	for _, item in self._items do
		table.insert(items, item.WeaponKey)
	end
	-- (2026-10-12, crosshair redesign) the rig's view; on a rig screen "the gauge is up" is the rig's gauge
	local crosshairView: { [string]: any }? = if self._rig ~= nil then rigCall(self, "Inspect") else nil
	local gauge = if type(crosshairView) == "table" then crosshairView.Gauge else nil
	local entry = self._store:Local()
	return {
		Mode = Ui.getText(self._mode),
		Goal = Ui.getText(self._goal),
		Left = { Team = self._left.TeamId, Score = Ui.getText(self._left.Score) },
		Right = { Team = self._right.TeamId, Score = Ui.getText(self._right.Score) },
		Timer = Ui.getText(self._timer),
		Bar = bar :: any,
		LocalRank = if self._barView ~= nil then (self._barView :: KillBarModel.View).LocalRank else nil,
		Feed = feed,
		Ammo = if self._ammo ~= nil and (self._ammo :: GuiObject).Visible then Ui.getText(self._ammo) else nil,
		Ink = self._inkShown,
		-- (2026-10-07) the vertical tank; (2026-10-12) on a rig screen the rig's gauge
		InkTankShown = if self._rig ~= nil
			then type(gauge) == "table" and gauge.Shown == true
			else self._tank ~= nil and (self._tank :: GuiObject).Visible,
		EnemyInkBorder = self._enemyBorder ~= nil and (self._enemyBorder :: GuiObject).Visible, -- (2026-10-07)
		RedesignAim = GameplayScreen._aimInspect(self), -- (2026-10-11, HUD redesign)
		Crosshair = crosshairView, -- (2026-10-12, crosshair redesign)
		Hp = Ui.getText(self._healthText),
		HpFill = self._hpShown,
		HpGhost = self._ghostWidth, -- (2026-10-07)
		HpFlash = self._healthFlash ~= nil and (self._healthFlash :: GuiObject).Visible,
		Items = items,
		ActiveSlot = if entry ~= nil then entry.ActiveSlot else nil,
		SpecialReady = entry ~= nil and entry.SpecialReady,
		Killstreak = self._killShown,
		KillstreakText = if self._killLabel ~= nil and (self._killLabel :: GuiObject).Visible then Ui.getText(self._killLabel) else nil,
		Hints = hints,
		Panel = panelView,
		LoadoutShown = self._loadout ~= nil and shown(self._loadout :: GuiObject),
		MapKey = if self._minimapKey ~= nil and (self._minimapKey :: GuiObject).Visible
			then Ui.getText(Ui.find(self._minimapKey, "Key"))
			else nil,
		MinimapMounted = self._minimapContent ~= nil and self._minimap ~= nil
			and (self._minimapContent :: GuiObject):IsDescendantOf(self._minimap :: GuiObject),
		Inspecting = self._inspecting, -- (2026-10-10, gun inspect)
		InspectBumps = self._inspectBumps,
		Lobby = { Text = Ui.getText(self._lobbyLabel), Tone = self._lobbyTone }, -- (2026-10-11)
		RedesignTop = GameplayScreen._rdInspect(self), -- (2026-10-11, HUD redesign)
		FeedLooks = feedLooks, -- (2026-10-16, D25)
		HitInk = hitCall(self, "Inspect"), -- (2026-10-16, D26)
		StripFeed = stripView, -- (2026-10-19, Trythis) the strip rows (design px), the inset, the font (nil: today's pills)
	}
end

function GameplayScreen.Destroy(self: GameplayScreen)
	-- (2026-10-06) the minimap belongs to MapController: never destroyed with the screen
	local content = self._minimapContent
	if content ~= nil and self._minimap ~= nil and content:IsDescendantOf(self._minimap :: GuiObject) then
		content.Parent = nil
	end
	self._minimapContent = nil
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	local shine = self._specialShine
	if shine ~= nil then
		shine:Destroy()
		self._specialShine = nil
	end
	GameplayScreen._aimDestroy(self) -- (2026-10-11, HUD redesign)
	local rig = self._rig
	if rig ~= nil then
		self._rig = nil
		pcall(function()
			rig:Destroy() -- (2026-10-12, crosshair redesign) its runtime frame goes with the screen
		end)
	end
	if self._spray ~= nil then
		(self._spray :: InkSplat.Spray):Destroy() -- (2026-10-09)
		self._spray = nil
	end
	if self._rdTop ~= nil then
		GameplayScreen._rdDestroy(self) -- (2026-10-11, HUD redesign)
	end
	hitCall(self, "Destroy") -- (2026-10-16, D26) the hit copy and the drops layer go with the screen
	self._hitInk = nil
	local strip = self._strip
	if strip ~= nil then
		self._strip = nil
		pcall(function()
			strip:Destroy() -- (2026-10-19, Trythis) the strip rows go with the screen
		end)
	end
end

return GameplayScreen
