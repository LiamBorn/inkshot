--!strict
--[[
	SplattedScreen — the splatted (death) screen on the designer's SplattedScreen (Figma "Splatoon UI"
	Group 310), animated like INKWAVE (src/fx/screenfx.js _simFlood / _startReveal, src/ui/hud.js
	showSplatted). The snapshot's DeathScreen widget (Chat 29), moved onto the wave H kit by Chat 34: it
	drives the UiScreens clone of the screen IN PLACE (stripped of scripts, scaled by UiScale, shown and
	hidden through UiScreens by the host's SetShown) instead of cloning the template into its own guis.

	* Flood (Screen.InkBorder, tinted with the KILLER's ink): the ink rushes in from every edge and covers
	  the screen in 0.24 s, holds to 0.5 s, then recedes into the goo frame (the frame grows out of a closed
	  window at the centre while solid ink panels keep the outside covered).
	* Drips (InkBorder.Drips): they ooze out from behind the frame's top edge and keep lengthening until the
	  respawn. A drip with the attributes PixelSize (Vector2, the image's pixel size), StretchFrom and
	  StretchTo (pixel rows of its stem) grows by stretching only that stem, so its drop keeps its shape.
	* Card (SplatBanner): springs in at 0.15 s (0.6 s from 40 % scale, -8 deg, transparent); the weapon disc
	  pops at 0.3 s and shows the killer's weapon model (MatchHud/WeaponIcon; a pictogram for weapons
	  without a model); the name and weapon come from the elimination; the splat and the badge take the
	  killer's ink; the badge counts the respawn down with a bump each second.
	* RESPAWN NOW (SplatBanner.RespawnPrompt; Chat 40): GREYED OUT with the countdown ("RESPAWN IN 4") until
	  the countdown ends ((2026-10-11) the ready time; it was PlayerConfig.Respawn.RespawnNow.MinDelay = 2.5 s after
	  the splat), then GREEN "RESPAWN NOW" with a pop and the ready cue; the bar fills toward the ready time. A
	  click / tap (UiFx handle; an early click gets the error cue) or the Jump input (Space / gamepad A, the key
	  cap; TryRespawnNow) calls host.RequestRespawnNow while host.CanRespawn allows it (MatchHud sends the
	  RequestRespawnNow message — MatchService decides — and starts the respawn splatter). The screen frees the
	  cursor while shown (ScreenPolicy).
	* The respawn itself is MatchHud's RespawnFlow (Chat 40): the ink splatter covers this screen, which is
	  then hidden at once under the cover (Hide(true)); the old own-ink reveal is retired.
	* "Hold [key] to plan a Super Jump" (Screen.SuperJumpHint) under the card from 1.2 s.
	Without the screen (no designer templates) there is no splatted screen (warned once); the rest of the
	HUD keeps working. Owners: Chat 14 / 29 (widget), Chat 34 (kit hosting), Chat 40 (RESPAWN NOW states).
	(2026-10-06, user request: Figma "DeathScreen" is the live SplattedScreen; Group 310 is parked in Drafts and
	still drivable) The screen's layout is read from its parts:
	  * Screen.Border (instead of InkBorder): the slime border tiles, WHITE art painted with the killer's ink
	    (each tile's "Shine" child, attribute NoTint, stays white); the border's "BaseShade" attribute gives the
	    flood panels its outer tone. No drips of their own (they are in the art).
	  * Screen.SplatCard (instead of SplatBanner): KillerName; SplattedBy; Splat and Droplet (attribute InkTint:
	    painted with the killer's ink, their Shine children stay white); AvatarWell.AvatarClip.Photo shows the
	    killer's avatar headshot (DeathInfo.KillerUserId; the Glyph person icon without one); Countdown.Well
	    .Seconds counts the respawn down; RespawnLabel + the countdown are RESPAWN NOW: "Respawn" (dimmed) until
	    the countdown ends, then green "Respawn Now" with a pop, the ready cue and the Jump key on a key cap (a copy of the
	    hint's TabKey) at the countdown's corner; a click / tap on the countdown or the Jump input respawns;
	    "Respawning..." once asked.
	  * Screen.SuperJumpHint: Pill.Outline.HoldLabel ("Hold" / "Tap") and TabKey.Keycap.Key.
	(2026-10-07, user request: "make the gooey border have a tween effect like the video reference") The
	Deathscreen layout's goo (gooScale): the screen is covered in the killer's ink at once, a hole pops open just
	after it and grows into the frame with a little overshoot, then, while the countdown runs, the frame slowly
	closes in and wobbles. Its drips (Screen.Border.Drips: the art's own drips, cut out of the top tiles, each a
	tint picture and a white Shine picture with the attributes PixelSize / StretchFrom / StretchTo / DH / Grow /
	Start) hang as drawn, then from Start stretch by Grow design px until the respawn: their stems lengthen and the
	drops keep their shape (gooDripLength).
	(2026-10-08, user request: "when a user gets killed tween/animate the spectating UI") The Deathscreen layout's card
	comes in part by part as the goo opens, instead of springing in as one block (cardMotion, ENTRANCE): the jelly
	splat lands with a wobble, the killer's name slams down onto it, the droplet flicks out of it, "SPLATTED BY"
	drops in swinging, the avatar well rolls in from the left and the countdown from the right, "Respawn" rises
	under the countdown, then the Super Jump hint slides up. Once in, the card idles: the splat breathes, the name
	and the tag sway, the wells bob. Reduced motion: the same stagger as plain fades. Group 310 is unchanged.
(2026-10-09, user request: every gooey splat becomes an ink splat, everything at 1/4 speed; reference/ui_motion/
PLAN.md §4.1) The Deathscreen layout's motion is "Splat" (InkSplat; the screen attribute MotionStyle = "Goo" brings
back the goo above): one huge splat of the killer's ink hits the whole screen and blows off, the border slams in
from the edges (x1.30 -> x1, no creep, no wobble), droplets fly in from it and stick to the glass, and the card
lands part by part (the splat lands and throws droplets, the name and SPLATTED BY stamp, the droplet pops, the
wells land, the number stamps, "Respawn" rises, the hint lands) and then nothing moves. The border's drips drip for
real (user: "the drops should be actually dropping", dripCycle): each one's stem stretches as its drop gets heavy,
the drop lets go and falls down the screen, the stem snaps back and a new drop swells at its tip, on the drip's own
rhythm (its tint and Shine pictures share it). The countdown stamps each second; RESPAWN NOW's ready pop is a punch
with a few green droplets. Reduced motion: fades, no droplets, the drips hang as drawn.
(2026-10-11, user request: "it should auto respawn you when you didn't click respawn after the timer reached 0
seconds ... after 5 seconds") The countdown counts to the READY time (DeathInfo.ReadyAt, the record's RespawnReadyAt;
"GO" at 0) and RESPAWN NOW turns ready exactly then (the server allows it from then: MatchService RespawnNowRules).
A player who doesn't press it is respawned automatically at RespawnAt, PlayerConfig.Respawn.RespawnNow.AutoGrace s
later: meanwhile a small "Auto respawn in 5" line under "Respawn Now" counts that down (SplatCard.AutoRespawn, made
by the binder in the label's font and outline; autoRespawnText). Chat 40's early window (MinDelay) is gone. Without
a ReadyAt (an older server, a preview without one) the ready time is RespawnAt, as for bots: no grace, no button.
(2026-10-12, user: "Full death animation playing" in the published game) A player whose Roblox settings have Reduce
Motion on (GuiService.ReducedMotionEnabled, UiFx.IsReducedMotion) got the reduced version: no hit, no dripping drips,
no droplets, the card only faded in. The screen attribute FullMotion = true plays the full animation anyway
(reducedFor); FullMotion = false honours the setting again (rollback).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Create = require(script.Parent.Parent.Parent.UI.Create)
local Easing = require(script.Parent.Parent.Parent.ViewModels.Easing)
local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local Icons = require(script.Parent.Parent.Parent.UI.Icons)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local WeaponIcon = require(script.Parent.Parent.WeaponIcon)

-- What the screen needs from its owner (MatchHud; specs pass their own).
export type Host = {
	LocalColor: () -> Color3, -- the player's own ink (the progress bar)
	RequestRespawnNow: (() -> ())?, -- nil: RESPAWN NOW sends nothing
	-- show / hide the screen (default: the gui's Enabled); `instant`: no transition (under the respawn cover)
	SetShown: ((shown: boolean, instant: boolean?) -> ())?,
	IsHudVisible: (() -> boolean)?, -- false while the HUD is hidden (menus): the screen hides too
	CanRespawn: (() -> boolean)?, -- (Chat 40) false once the respawn transition is under way
}

export type FrameInfo = { Now: number, ServerNow: number }

local COLOR = Theme.Color
local TIME = Theme.Time
local WHITE = Color3.new(1, 1, 1)
local DESIGN_W, DESIGN_H = 1920, 1080

local OFF_SCREEN = 2 -- goo-frame scale at which the frame lies entirely outside the screen
local BASE_SHADE = 204 / 255 -- the template ink's base grey (border edges): the solid panels match it
local FEATHER = 0.035 -- screen fraction over which the solid panels fade into the scaled frame's edge
local DISC_BG = Color3.fromRGB(232, 232, 232) -- the weapon disc face (icon holes)
local WAITING_FACE = Color3.fromRGB(150, 150, 150) -- RESPAWN NOW face before it arms (greyed out)
local READY_FACE = Color3.fromRGB(64, 220, 96) -- (Chat 40) RESPAWN NOW is usable: green
local WAITING_DIM = 0.25 -- the greyed-out button's extra transparency (the countdown stays readable)
local READY_SOUND = "SpecialReady" -- (Chat 40) AudioConfig cue (sparkle) when the button turns green
local READY_POP_TIME = 0.35 -- the button pops (1.14 -> 1) as it turns green
local CARD_IN, CARD_TIME = 0.15, 0.6 -- INKWAVE iw-spl-in
local DISC_IN, DISC_TIME = 0.3, 0.55 -- INKWAVE iw-pop
local PROMPT_IN, PROMPT_TIME = 0.45, 0.45
local HINT_IN, HINT_TIME = 1.2, 0.5 -- INKWAVE iw-in-up, delay 1.2 s
local BUMP_TIME = 0.32 -- INKWAVE BUMP (countdown number 1.5 -> 1)
local PRESS_TIME = 0.3
local PENDING_TIMEOUT = 2 -- an unanswered RESPAWN NOW re-arms after this long
-- (2026-10-11, respawn grace) the "Auto respawn in n" line: under "Respawn Now" (card scale units, clear of the Super
-- Jump hint), its outline, and its fade-in once the button turns ready
local AUTO_LINE_Y, AUTO_LINE_W, AUTO_LINE_H = 1.05, 0.32, 0.1
local AUTO_LINE_STROKE = 2.5
local AUTO_LINE_IN = 0.3
-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length.
local DRIP_SPEED = 0.38 -- authored lengths per second
local DRIP_MIN_SPEED, DRIP_MAX_SPEED = 22, 90 -- design px per second
local DRIP_MAX_STRETCH = 2.8 -- longest drip = this many authored lengths
local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)
-- (2026-10-07) The Deathscreen layout's goo (the user's reference video): covered, a hole pops open and grows into
-- the frame (overshooting a little), settles, then the frame creeps in and wobbles until the respawn.
local GOO_HOLD = 0.08 -- s fully covered
local GOO_POP, GOO_POP_SIZE = 0.05, 0.33 -- the hole pops to a third of the frame
local GOO_OPEN, GOO_OVERSHOOT = 0.35, 1.03 -- then grows a little past the frame
local GOO_SETTLE = 0.2 -- and settles on it
local GOO_CREEP = 0.05 -- the frame closes in by this much by the respawn
local GOO_WOBBLE, GOO_WOBBLE_HZ = 0.004, 1.3 -- the frame's slow jelly wobble
local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
-- (2026-10-08) The Deathscreen card's entrance, part by part (seconds after the splat; the goo opens 0.08-0.43 s):
-- At = start, Time = length. Roles: Splat (the jelly splat, its outline and glosses, moved as one group), Name,
-- Droplet, Tag ("SPLATTED BY"), Avatar, Countdown, Label ("Respawn"), Hint (the Super Jump hint), Card (other parts).
local ENTRANCE: { [string]: { At: number, Time: number } } = {
	Splat = { At = 0.18, Time = 0.6 }, -- lands: 0 -> 1 with a jelly wobble, turning -14 -> 0 deg
	Name = { At = 0.3, Time = 0.42 }, -- slams down from 1.9x
	Tag = { At = 0.4, Time = 0.5 }, -- drops in from above, swinging
	Droplet = { At = 0.42, Time = 0.45 }, -- flicks out of the splat to its spot
	Avatar = { At = 0.5, Time = 0.55 }, -- rolls in from the left
	Countdown = { At = 0.6, Time = 0.55 }, -- rolls in from the right
	Label = { At = 0.78, Time = 0.4 }, -- rises under the countdown
	Hint = { At = 1.0, Time = 0.5 }, -- slides up
	Card = { At = 0.18, Time = 0.45 }, -- any other card part: fades in with the splat
}
local IDLE_RAMP = 0.6 -- s after its entrance over which a part's idle motion fades in (no jump)
local SPLAT_PARTS = { Splat = true, SplatOutline = true, LeftGloss = true, BottomGloss = true, TopGloss = true }
local CARD_ROLES = { KillerName = "Name", Droplet = "Droplet", SplattedBy = "Tag", AvatarWell = "Avatar", Countdown = "Countdown" }
-- (2026-10-09) The Deathscreen layout's "Splat" motion (the default; MotionStyle = "Goo" keeps the goo above). Times
-- are PLAN seconds (reference/ui_motion/PLAN.md §4.1), played InkSplat.TimeScale times slower.
local SPLAT_HIT_LAND, SPLAT_HIT_BLOW, SPLAT_HIT_GROW, SPLAT_HIT_ALPHA = 0.07, 0.25, 0.35, 0.96 -- hits the screen, blows off
local SPLAT_HIT_VALLEY = 0.217 -- the hit's art (Splat1): its narrowest valley, of its picture (it covers the corners)
local SPLAT_BORDER_AT, SPLAT_BORDER_TIME, SPLAT_BORDER_FROM = 0.02, 0.14, 1.3 -- the border slams in from the edges
local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = 0.1, 16 -- droplets fly in from the border and stick to the glass
local SPLAT_CARD_DROPS_AT = 0.2 -- the card's splat throws its droplets
local SPLAT_ENTRANCE: { [string]: number } = {
	Splat = 0.18, -- lands (InkSplat Splat), turning -24 -> 0 deg
	Name = 0.28, -- stamps from x1.9
	Tag = 0.36, -- stamps
	Droplet = 0.4, -- pops onto its spot (Dot)
	Avatar = 0.44, -- lands (a Panel turning 8 deg)
	Countdown = 0.5, -- lands; its number stamps with it
	Label = 0.66, -- rises
	Hint = 0.85, -- lands (Panel)
	Card = 0.18, -- any other card part: fades in with the splat
}
local SPLAT_LABEL_RISE = 0.25
local SPLAT_WELL: InkSplat.Preset = { From = 0.6, Peak = 1.04, Hit = 0.1, Settle = 0.14, Turn = 8 }
local READY_GREEN = Color3.fromRGB(88, 232, 110) -- RESPAWN NOW's ready droplets
-- (2026-10-09, user: "the drops should be actually dropping") Splat style: each border drip drips for real, on its
-- own rhythm (REAL seconds): its stem stretches as the drop gets heavy, the drop lets go and falls down the screen,
-- the stem snaps back (shorter than drawn) and a new drop swells at its tip; then it rests and drips again.
local DRIP_STRETCH_TIME = { 1.3, 2.1 }
local DRIP_STRETCH = { 0.45, 0.9 } -- extra lengths the stem stretches by before the drop lets go
local DRIP_SNAP, DRIP_SNAP_TO = 0.14, 0.82
local DRIP_REFORM = 0.6 -- the new drop swells (x0.2 -> x1) while the stem returns to its drawn length
local DRIP_REST = { 0.3, 1.1 }
local DROP_SPEED, DROP_GRAVITY = 0.05, 1.3 -- screen heights per s as it lets go / per s^2

export type RespawnNowRules = { Enabled: boolean, MinRemaining: number, AutoGrace: number? }

local RESPAWN_NOW: RespawnNowRules = PlayerConfig.Respawn.RespawnNow

-- (2026-10-12) Reduced motion for this screen: Roblox's Reduce Motion setting, unless the screen's FullMotion attribute
-- (View.FullMotion) asks for the full animation.
local function reducedFor(view: any): boolean
	return UiFx.IsReducedMotion() and not (view ~= nil and view.FullMotion == true)
end

export type DeathInfo = {
	KillerName: string?,
	WeaponId: string?,
	SubWeaponId: string?,
	SpecialId: string?,
	SourceKind: string?,
	Color: Color3,
	RespawnAt: number?, -- server time (the automatic respawn)
	ReadyAt: number?, -- (2026-10-11) server time the countdown ends and RESPAWN NOW turns ready (nil: = RespawnAt)
	DiedAt: number, -- server time
	KillerUserId: number?, -- (2026-10-06) the killer's avatar (headshot on the Deathscreen layout's AvatarWell)
}

export type RespawnNowState = "Hidden" | "Waiting" | "Ready"

type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }

type Drip = {
	Image: ImageLabel,
	Ratio: UIAspectRatioConstraint?,
	RestRatio: number,
	RestSize: UDim2,
	Anchor: Vector2,
	Length: number, -- authored length, design px
	Speed: number, -- design px per second
	Start: number, -- seconds after the splat
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number, -- last applied length factor (-1 = never)
	RestPosition: UDim2,
	Grow: number?, -- (2026-10-07) Deathscreen drips: design px they stretch by until the respawn (hang as drawn first)
	Bulb: number, -- (2026-10-09) last applied size of its tip drop (1 = as drawn)
	Key: number, -- (2026-10-09) 0..1 from its name (a tint picture and its Shine share it): the drip's own rhythm
	Fall: ImageLabel?, -- (2026-10-09) its drop once it lets go: a round droplet that falls (Splat style)
	FallRatio: UIAspectRatioConstraint?, -- the falling drop's shape (it stretches as it speeds up)
	FallAspect: number,
}

type View = {
	Gui: ScreenGui,
	Frame: GuiObject,
	FloodScale: UIScale,
	Images: { ImageLabel },
	Drips: { Drip },
	Panels: { Frame }, -- top, bottom, left, right
	Feathers: { UIGradient }, -- the panels' soft inner edges
	Banner: GuiObject?,
	BannerScale: UIScale?,
	BannerParts: { GuiObject },
	Splat: ImageLabel?,
	Disc: GuiObject?,
	DiscScale: UIScale?,
	Icon: Frame?,
	IconHolder: GuiObject?,
	Tag: GuiObject?,
	Name: GuiObject?,
	Weapon: GuiObject?,
	Badge: ImageLabel?,
	Count: GuiObject?,
	CountScale: UIScale?,
	Prompt: GuiObject?,
	PromptScale: UIScale?,
	Button: GuiButton?,
	ButtonFace: GuiObject?,
	ButtonLabel: GuiObject?,
	Bar: GuiObject?,
	Fill: GuiObject?,
	FillHeight: UDim,
	KeyCap: GuiObject?,
	KeyText: TextLabel?,
	Hint: GuiObject,
	HintScale: UIScale,
	HintPrefix: TextLabel?,
	HintKeyCap: GuiObject?,
	HintKey: TextLabel?,
	Fades: { [Instance]: number }, -- last Fade.apply value per root (skips unchanged frames)
	-- (2026-10-06) the Deathscreen layout
	Layout: string, -- "Group310" | "Deathscreen"
	BaseShade: number, -- the border's outer tone (the flood panels' colour = ink * BaseShade)
	Tinted: { ImageLabel }, -- card art painted with the killer's ink (InkTint)
	Photo: ImageLabel?, -- the killer's headshot
	Glyph: GuiObject?, -- the person icon shown without a headshot
	RespawnLabel: GuiObject?, -- "Respawn" / "Respawn Now" / "Respawning..."
	RespawnLabelScale: UIScale?,
	AutoLabel: TextLabel?, -- (2026-10-11) "Auto respawn in n" under the label (Deathscreen layout)
	-- (2026-10-08) the Deathscreen card's entrance: each part's role and authored place
	Entrance: { EntrancePart },
	SplatCentre: Vector2, -- the splat's authored centre (card scale units): the splat group turns and scales about it
	CardAspect: number, -- the card's width / height (turning the splat group keeps its shape)
	HintHome: UDim2,
	-- (2026-10-09) the Deathscreen layout's Splat motion
	Motion: string, -- "Splat" (default) | "Goo" (the screen's MotionStyle attribute)
	FullMotion: boolean, -- (2026-10-12) the screen's FullMotion attribute: the full animation even with Reduce Motion on
	Hit: ImageLabel?, -- the killer's ink hitting the whole screen
	Fx: Frame?, -- droplets (on the glass, the card splat's, RESPAWN NOW's), between the border and the card
	Spray: InkSplat.Spray?,
	Launched: { [string]: boolean }, -- the sprays thrown in this death
}

-- (2026-10-08) One part of the Deathscreen card's entrance.
export type EntrancePart = {
	Part: GuiObject,
	Role: string,
	Home: UDim2,
	HomeRotation: number,
	Scale: UIScale?, -- nil: the part keeps its own scale (RespawnLabel's ready pop)
}

-- (2026-10-08) A card part's motion `t` s after the splat (cardMotion): Scale (UIScale), X / Y (offset in its
-- parent's scale units), Rotation (degrees added to its authored rotation), Alpha (0 hidden .. 1 shown) and Travel
-- (the droplet: 0 = at the splat's centre, 1 = its spot).
export type Motion = { Scale: number, X: number, Y: number, Rotation: number, Alpha: number, Travel: number }

export type Inspection = {
	Built: boolean,
	Flood: number, -- goo-frame scale (0 = fully flooded, 1 = the authored frame)
	RespawnNow: RespawnNowState,
	Pending: boolean,
	Count: string,
	InkColor: Color3?,
	Visible: boolean,
	Drip: number?, -- length factor of the first drip (1 = authored length)
	ButtonText: string, -- (Chat 40) "RESPAWN IN 3" / "RESPAWN NOW" / "RESPAWNING..."
	ButtonFace: string?, -- (Chat 40) the face colour as hex ("40dc60" = green, "969696" = grey)
	ReadyAt: number?, -- (Chat 40) animation time the button turned green (nil: not yet in this death)
	Layout: string?, -- (2026-10-06) "Group310" | "Deathscreen"
	Avatar: string?, -- (2026-10-06) the headshot shown on the AvatarWell ("" = the person icon)
	Entered: boolean?, -- (2026-10-08) the Deathscreen card's entrance has finished (nil: Group 310 / no screen)
	Motion: string?, -- (2026-10-09) "Splat" | "Goo" (the Deathscreen layout)
	Hit: number?, -- (2026-10-09) the hit's opacity (0 = gone)
	Falling: number?, -- (2026-10-09) border drops falling right now
	Droplets: number?, -- (2026-10-09) droplets in the air or sitting
	AutoText: string?, -- (2026-10-11) the "Auto respawn in n" line ("" while hidden; nil: no such line, Group 310)
}

export type DeathScreen = {
	Show: (self: DeathScreen, info: DeathInfo, now: number) -> (),
	Update: (self: DeathScreen, info: DeathInfo) -> (),
	Hide: (self: DeathScreen, instant: boolean?) -> (),
	IsShowing: (self: DeathScreen) -> boolean,
	GetTint: (self: DeathScreen) -> number,
	GetHeadline: (self: DeathScreen) -> string,
	SetHintKey: (self: DeathScreen, key: string) -> (),
	SetRespawnKey: (self: DeathScreen, key: string) -> (),
	TryRespawnNow: (self: DeathScreen, now: number?) -> boolean,
	WantsCursor: (self: DeathScreen) -> boolean,
	Inspect: (self: DeathScreen) -> Inspection,
	Step: (self: DeathScreen, frame: FrameInfo) -> (),
	Destroy: (self: DeathScreen) -> (),
	_host: Host,
	_source: () -> ScreenGui?,
	_view: View?,
	_warned: boolean,
	_shown: boolean,
	_connections: { RBXScriptConnection },
	_info: DeathInfo?,
	_headline: string,
	_shownAt: number,
	_lastNow: number,
	_tint: number,
	_flood: number,
	_inkColor: Color3?,
	_countText: string,
	_countShown: boolean,
	_bumpAt: number,
	_pendingAt: number?,
	_pressedAt: number,
	_respawnState: RespawnNowState,
	_readyAt: number?, -- (Chat 40) when the button turned green in this death
	_buttonText: string,
	_buttonFace: Color3?,
	_hintKey: string,
	_respawnKey: string,
	_promptShown: boolean,
	_autoText: string, -- (2026-10-11) the "Auto respawn in n" line shown ("" = none)
}

local DeathScreenModule = {}

------------------------------------------------------------------------------------------------
-- Pure timeline (unit-tested by Tests/Hud/SplattedScreen.spec)
------------------------------------------------------------------------------------------------

-- Goo-frame scale `t` seconds after the splat: OFF_SCREEN -> 0 (flooded), hold, -> 1 (the frame).
function DeathScreenModule.floodScale(t: number): number
	if t < TIME.FloodSurge then
		return Easing.lerp(OFF_SCREEN, 0, Easing.inOutSine(t / TIME.FloodSurge))
	elseif t < TIME.FloodHold then
		return 0
	end
	return Easing.outCubic((t - TIME.FloodHold) / TIME.FloodRecede)
end

-- (2026-10-07) The Deathscreen layout's goo-frame scale `t` seconds after the splat (0 = covered, 1 = the frame);
-- `total` = seconds from the splat to the respawn (the creep ends there).
function DeathScreenModule.gooScale(t: number, total: number): number
	if t < GOO_HOLD then
		return 0
	end
	local u = t - GOO_HOLD
	if u < GOO_POP then
		return GOO_POP_SIZE * Easing.outQuad(u / GOO_POP)
	end
	u -= GOO_POP
	if u < GOO_OPEN then
		return Easing.lerp(GOO_POP_SIZE, GOO_OVERSHOOT, Easing.outQuad(u / GOO_OPEN))
	end
	u -= GOO_OPEN
	if u < GOO_SETTLE then
		return Easing.lerp(GOO_OVERSHOOT, 1, Easing.inOutSine(u / GOO_SETTLE))
	end
	u -= GOO_SETTLE
	local settled = GOO_HOLD + GOO_POP + GOO_OPEN + GOO_SETTLE
	local creep = GOO_CREEP * Easing.inOutSine(math.clamp(u / math.max(0.5, total - settled), 0, 1))
	local wobble = GOO_WOBBLE * math.sin(u * GOO_WOBBLE_HZ * 2 * math.pi) * math.clamp(u / 0.6, 0, 1)
	return 1 - creep + wobble
end

-- (2026-10-08) A damped jelly spring 0 -> 1 over p in [0, 1]: overshoots to ~1.18, dips, settles (exactly 1 at 1).
local function jelly(p: number): number
	if p >= 1 then
		return 1
	end
	return 1 - math.exp(-6 * p) * math.cos(11 * p)
end

-- (2026-10-08) The Deathscreen card part `role`'s motion `t` seconds after the splat: its entrance (ENTRANCE), then
-- a small idle motion ramped in over IDLE_RAMP. `reduced` (reduced motion): no movement, only the staggered fades.
-- (2026-10-09) The "Goo" motion (MotionStyle = "Goo"); cardMotion picks it or the Splat one.
local function cardMotionGoo(role: string, t: number, reduced: boolean?): Motion
	local timing = ENTRANCE[role] or ENTRANCE.Card
	local p = Easing.progress(t, timing.At, timing.Time)
	local motion: Motion = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = math.clamp(p * 3, 0, 1), Travel = 1 }
	if role == "Splat" or role == "Droplet" then
		motion.Alpha = math.clamp(p * 4, 0, 1)
	elseif role == "Label" then
		motion.Alpha = math.clamp(p * 2.5, 0, 1)
	elseif role == "Hint" then
		motion.Alpha = math.clamp(p * 2, 0, 1)
	end
	if reduced then
		return motion
	end
	local rest = 1 - Easing.outCubic(p)
	if role == "Splat" then
		motion.Scale = jelly(p)
		motion.Rotation = -14 * rest
	elseif role == "Name" then
		motion.Scale = Easing.lerp(1.9, 1, Easing.outBack(p, 1.7)) -- dips a little under 1: the slam squashes
		motion.Rotation = 6 * rest
	elseif role == "Droplet" then
		local fly = Easing.outBack(p, 2)
		motion.Travel = fly
		motion.Scale = Easing.lerp(0.2, 1, fly)
	elseif role == "Tag" then
		motion.Y = -0.18 * (1 - Easing.outBack(p, 2.2))
		motion.Rotation = -16 * (1 - Easing.outBack(p, 2.6))
	elseif role == "Avatar" or role == "Countdown" then
		local side = if role == "Avatar" then -1 else 1
		motion.X = side * 0.14 * (1 - Easing.outBack(p, 1.6))
		motion.Rotation = side * 150 * rest -- rolls in
		motion.Scale = Easing.lerp(0.55, 1, Easing.outBack(p, 2))
	elseif role == "Label" then
		motion.Y = 0.08 * rest
	elseif role == "Hint" then
		local rise = Easing.outBack(p, 1.6)
		motion.Y = 0.05 * (1 - rise)
		motion.Scale = Easing.lerp(0.9, 1, rise)
	end
	-- idle (the label bobs with the countdown it sits under)
	local idleTiming = if role == "Label" then ENTRANCE.Countdown else timing
	local ramp = math.clamp((t - idleTiming.At - idleTiming.Time) / IDLE_RAMP, 0, 1)
	if ramp > 0 then
		local turn = 2 * math.pi * t
		if role == "Splat" then
			motion.Scale *= 1 + 0.02 * ramp * math.sin(turn * 0.9)
		elseif role == "Name" then
			motion.Rotation += 1.2 * ramp * math.sin(turn * 0.45)
		elseif role == "Tag" then
			motion.Rotation += 1.5 * ramp * math.sin(turn * 0.6 + 1)
		elseif role == "Droplet" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.9 + 0.5)
		elseif role == "Avatar" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.7)
		elseif role == "Countdown" or role == "Label" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.7 + math.pi)
		end
	end
	return motion
end

-- (2026-10-09) The preset a Splat-motion card part lands with.
local function splatPreset(role: string): InkSplat.Preset
	local presets = InkSplat.Presets
	if role == "Name" or role == "Tag" then
		return presets.Stamp
	elseif role == "Droplet" then
		return presets.Dot
	elseif role == "Avatar" or role == "Countdown" then
		return SPLAT_WELL
	elseif role == "Hint" then
		return presets.Panel
	end
	return presets.Splat
end

-- (2026-10-09) The Deathscreen card part `role`'s Splat motion `t` seconds after the splat (InkSplat, at its speed):
-- the splat lands turning in, the name (from x1.9) and the tag stamp, the droplet pops onto its spot, the wells land,
-- "Respawn" rises, the hint lands. No idle motion: ink sits still once it has landed. Reduced motion: fades.
local function cardMotionSplat(role: string, t: number, reduced: boolean?): Motion
	local at = InkSplat.scaled(SPLAT_ENTRANCE[role] or SPLAT_ENTRANCE.Card)
	local u = t - at
	local motion: Motion = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = 1, Travel = 1 }
	if role == "Label" then
		local k = math.clamp(u / InkSplat.scaled(SPLAT_LABEL_RISE), 0, 1)
		if reduced then
			motion.Alpha = InkSplat.land(u, InkSplat.Presets.Panel, 1, nil, true).Alpha
		else
			local rise = 1 - (1 - k) ^ 3
			motion.Y = 0.08 * (1 - rise)
			motion.Alpha = if u <= 0 then 0 else rise
		end
		return motion
	end
	local sign = if role == "Tag" or role == "Countdown" then -1 else 1
	local from = if role == "Name" then 1.9 else nil
	local pose = InkSplat.land(u, splatPreset(role), sign, from, reduced)
	motion.Alpha = pose.Alpha
	if role ~= "Card" then
		motion.Scale = pose.Scale
		motion.Rotation = pose.Rotation
	end
	return motion
end

-- The Deathscreen card part `role`'s motion `t` seconds after the splat. `style`: "Goo" (MotionStyle = "Goo", the
-- 2026-10-08 entrance and idle) or "Splat" (default, 2026-10-09).
function DeathScreenModule.cardMotion(role: string, t: number, reduced: boolean?, style: string?): Motion
	if style == "Goo" then
		return cardMotionGoo(role, t, reduced)
	end
	return cardMotionSplat(role, t, reduced)
end

-- (2026-10-08) Seconds after the splat when the whole Deathscreen entrance has finished (the hint is last).
-- (2026-10-09) For `style` (default "Splat"; "Goo": the 2026-10-08 timings).
function DeathScreenModule.entranceEnd(style: string?): number
	local last = 0
	if style == "Goo" then
		for _, timing in ENTRANCE do
			last = math.max(last, timing.At + timing.Time)
		end
		return last
	end
	for role, at in SPLAT_ENTRANCE do
		local preset = splatPreset(role)
		last = math.max(last, at + (if role == "Label" then SPLAT_LABEL_RISE else preset.Hit + preset.Settle))
	end
	return InkSplat.scaled(last)
end

-- (2026-10-09) The Deathscreen border's scale `t` seconds after the splat (Splat motion): it slams in from the
-- edges, x1.30 -> x1 with a quartic ease-out and no overshoot (an overshoot inward would open gaps at the edges).
function DeathScreenModule.splatFrame(t: number, reduced: boolean?): number
	if reduced then
		return 1
	end
	local tp = t / InkSplat.TimeScale - SPLAT_BORDER_AT
	if tp <= 0 then
		return SPLAT_BORDER_FROM
	elseif tp >= SPLAT_BORDER_TIME then
		return 1
	end
	return SPLAT_BORDER_FROM + (1 - SPLAT_BORDER_FROM) * (1 - (1 - tp / SPLAT_BORDER_TIME) ^ 4)
end

-- (2026-10-09) The killer's ink hitting the whole screen `t` seconds after the splat: (scale, opacity). It lands
-- over the screen (x0.25 -> x1), then blows off (spreading by SPLAT_HIT_GROW while it fades). Reduced: a soft fade.
function DeathScreenModule.splatHit(t: number, reduced: boolean?): (number, number)
	local tp = t / InkSplat.TimeScale
	if tp < 0 then
		return 0.25, 0
	end
	if reduced then
		return 1, 0.6 * (1 - math.clamp(tp / (SPLAT_HIT_LAND + SPLAT_HIT_BLOW), 0, 1))
	end
	if tp < SPLAT_HIT_LAND then
		local u = 1 - (1 - tp / SPLAT_HIT_LAND) ^ 4
		return 0.25 + 0.75 * u, SPLAT_HIT_ALPHA * math.clamp(tp / 0.02, 0, 1)
	end
	local u = math.clamp((tp - SPLAT_HIT_LAND) / SPLAT_HIT_BLOW, 0, 1)
	return 1 + SPLAT_HIT_GROW * (1 - (1 - u) ^ 3), SPLAT_HIT_ALPHA * (1 - u * u)
end

local function rangeOf(range: { number }, key: number, salt: number): number
	local x = math.sin(key * 1000 * 12.9898 + salt * 78.233) * 43758.5453
	return range[1] + (range[2] - range[1]) * (x - math.floor(x))
end

-- (2026-10-09, user: "the drops should be actually dropping") A Deathscreen drip's Splat cycle `t` real seconds after
-- the splat (it starts at `start`; `key` 0..1 gives each drip its own rhythm). Returns its length factor (1 = as
-- drawn), its tip drop's size (0 = it just let go, 1 = a full drop), the seconds since its last drop let go (nil:
-- none yet) and how long the drip was when it let go.
function DeathScreenModule.dripCycle(t: number, start: number, key: number): (number, number, number?, number)
	local stretchTime = rangeOf(DRIP_STRETCH_TIME, key, 11)
	local reach = 1 + rangeOf(DRIP_STRETCH, key, 12)
	local rest = rangeOf(DRIP_REST, key, 13)
	local cycle = stretchTime + DRIP_SNAP + DRIP_REFORM + rest
	local since = t - start
	if since <= 0 then
		return 1, 1, nil, reach
	end
	local turns = math.floor(since / cycle)
	local p = since - turns * cycle
	local fallAge: number? = if p >= stretchTime then p - stretchTime elseif turns > 0 then p + cycle - stretchTime else nil
	if p < stretchTime then
		return 1 + (reach - 1) * (p / stretchTime) ^ 1.7, 1, fallAge, reach -- heavier and heavier: slow, then faster
	end
	p -= stretchTime
	if p < DRIP_SNAP then
		local u = p / DRIP_SNAP
		return reach + (DRIP_SNAP_TO - reach) * (1 - (1 - u) ^ 2), 0, fallAge, reach
	end
	p -= DRIP_SNAP
	if p < DRIP_REFORM then
		local u = 1 - (1 - p / DRIP_REFORM) ^ 3
		return DRIP_SNAP_TO + (1 - DRIP_SNAP_TO) * u, 0.2 + 0.8 * u, fallAge, reach
	end
	return 1, 1, fallAge, reach
end

-- (2026-10-09) How far (screen heights) a let-go drop has fallen `age` seconds later, and its speed.
function DeathScreenModule.dropFall(age: number): (number, number)
	return DROP_SPEED * age + 0.5 * DROP_GRAVITY * age * age, DROP_SPEED + DROP_GRAVITY * age
end

-- (2026-10-07) A Deathscreen drip's length factor (1 = as drawn): from `start` it stretches steadily by `grow` design
-- px until the respawn (`total` s after the splat); `length` = its picture's design height.
function DeathScreenModule.gooDripLength(t: number, start: number, total: number, grow: number, length: number): number
	if length <= 0 or grow <= 0 then
		return 1
	end
	local u = math.clamp((t - start) / math.max(0.5, total - start), 0, 1)
	return 1 + grow * u / length
end

-- Drip length as a factor of its authored length, `t` seconds after the splat (0 = hidden).
function DeathScreenModule.dripLength(t: number, start: number, speed: number, length: number, maxStretch: number): number
	if length <= 0 then
		return 0
	end
	return math.clamp(speed * (t - start) / length, 0, maxStretch)
end

-- (2026-10-11, respawn grace) Server time the countdown ends and RESPAWN NOW turns ready: DeathInfo.ReadyAt (the
-- record's RespawnReadyAt), else RespawnAt (no grace: an older server, a preview without one); nil without a pending
-- respawn.
function DeathScreenModule.readyTime(info: DeathInfo?): number?
	if info == nil or info.RespawnAt == nil then
		return nil
	end
	local respawnAt = info.RespawnAt :: number
	local readyAt = info.ReadyAt
	if readyAt == nil or readyAt ~= readyAt or readyAt > respawnAt then
		return respawnAt
	end
	return readyAt
end

-- What RESPAWN NOW shows for `info` at server time `serverNow` (the server decides on its own). (2026-10-11) Waiting
-- while the countdown runs, Ready from its end (the ready time) until the automatic respawn's last MinRemaining s.
function DeathScreenModule.respawnNowState(info: DeathInfo?, serverNow: number, rules: RespawnNowRules?): RespawnNowState
	local config = rules or RESPAWN_NOW
	local readyAt = DeathScreenModule.readyTime(info)
	if info == nil or not config.Enabled or readyAt == nil then
		return "Hidden"
	end
	if (info.RespawnAt :: number) - serverNow <= config.MinRemaining then
		return "Hidden" -- the automatic respawn is about to happen anyway
	end
	if serverNow < readyAt then
		return "Waiting"
	end
	return "Ready"
end

--[[
	(2026-10-11, respawn grace) The line under "Respawn Now" while the player may respawn: "Auto respawn in 5" counting
	down to the automatic respawn (RespawnAt). "" before the countdown ends, without a grace (bots, RESPAWN NOW off),
	once the respawn is asked for or under way (`pending`), and whenever the button isn't usable.
]]
function DeathScreenModule.autoRespawnText(info: DeathInfo?, serverNow: number, state: RespawnNowState, pending: boolean): string
	local readyAt = DeathScreenModule.readyTime(info)
	if info == nil or readyAt == nil or pending or state ~= "Ready" or serverNow < readyAt then
		return ""
	end
	local respawnAt = info.RespawnAt :: number
	local left = respawnAt - serverNow
	if respawnAt - readyAt < 0.5 or left <= 0 then
		return ""
	end
	return string.format("Auto respawn in %d", math.max(1, math.ceil(left)))
end

-- (Chat 40) The button's words: the automatic respawn's countdown while greyed out ("RESPAWN IN 3").
function DeathScreenModule.buttonText(state: RespawnNowState, pending: boolean, remaining: number): string
	if pending then
		return "RESPAWNING..."
	elseif state == "Waiting" then
		return string.format("RESPAWN IN %d", math.max(1, math.ceil(remaining)))
	end
	return "RESPAWN NOW"
end

-- (2026-10-06) The Deathscreen layout's label under the countdown: the countdown already shows the seconds.
function DeathScreenModule.respawnLabelText(state: RespawnNowState, pending: boolean): string
	if pending then
		return "Respawning..."
	elseif state == "Ready" then
		return "Respawn Now"
	end
	return "Respawn"
end

-- (Chat 40) The button's face: grey while it waits, green once usable.
function DeathScreenModule.buttonFace(state: RespawnNowState): Color3
	return if state == "Ready" then READY_FACE else WAITING_FACE
end

-- (name line, weapon line, pictogram)
function DeathScreenModule.headlineFor(info: DeathInfo): (string, string, string)
	if info.KillerName ~= nil and info.KillerName ~= "" then
		if info.SpecialId ~= nil and info.SpecialId ~= "" then
			return info.KillerName, Catalog.specialName(info.SpecialId), Icons.forSpecial(info.SpecialId)
		elseif info.SubWeaponId ~= nil and info.SubWeaponId ~= "" and info.SourceKind == "Bomb" then
			return info.KillerName, Catalog.subName(info.SubWeaponId), "Bomb"
		elseif info.SourceKind == "Environment" then
			-- (Chat 42) a sea / fall splat credited to the last attacker: no weapon did it (was a blank weapon
			-- line and the Shooter pictogram); the kill feed shows the same skull
			return info.KillerName, "The sea", "Skull"
		end
		return info.KillerName, Catalog.weapon(info.WeaponId).Name, Icons.forWeapon(info.WeaponId)
	end
	if info.SourceKind == "EnemyInk" then
		return "Enemy ink", "", "Droplet"
	elseif info.SourceKind == "Environment" then
		return "The sea", "", "Skull"
	end
	return "Splatted!", "", "Skull"
end

------------------------------------------------------------------------------------------------
-- Template plumbing
------------------------------------------------------------------------------------------------

local function uiScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = parent
	return scale
end

local function setTexts(container: Instance?, text: string)
	if container == nil then
		return
	end
	if container:IsA("TextLabel") then
		container.Text = text
	elseif container:IsA("TextButton") then
		container.Text = text
	end
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.Text = text
		end
	end
end

local function guiChild(parent: Instance?, name: string, recursive: boolean?): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name, recursive == true) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function imageChild(parent: Instance?, name: string): ImageLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

-- A solid flood panel outside the scaled frame; its gradient fades it into the frame's edge
-- (`rotation` points from the screen edge toward the centre).
local function panel(parent: Instance, name: string, anchor: Vector2, position: UDim2, z: number, rotation: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = COLOR.BravoFallback
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = UDim2.fromScale(0, 0)
	frame.ZIndex = z
	frame.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = frame
	frame.Parent = parent
	return frame, gradient
end

local function label(parent: Instance, name: string, text: string, size: UDim2, z: number, color: Color3): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = name
	textLabel.BackgroundTransparency = 1
	textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	textLabel.Position = UDim2.fromScale(0.5, 0.5)
	textLabel.Size = size
	textLabel.FontFace = Theme.Font.Display
	textLabel.TextScaled = true
	textLabel.TextColor3 = color
	textLabel.Text = text
	textLabel.ZIndex = z
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 100
	limit.Parent = textLabel
	textLabel.Parent = parent
	return textLabel
end

-- Fallback when the template has no RespawnButton.KeyCap (the authored one is preferred).
local function buildKeyCap(button: Instance): (GuiObject, TextLabel)
	local cap = Instance.new("Frame")
	cap.Name = "KeyCap"
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = COLOR.Ink
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.96, 0.06)
	cap.Size = UDim2.fromScale(0.2, 0.46)
	cap.Rotation = 6
	cap.ZIndex = 30
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = cap
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.White
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke:SetAttribute("BaseThickness", 3)
	stroke.Parent = cap
	local key = label(cap, "Key", "", UDim2.fromScale(0.82, 0.62), 31, COLOR.White)
	cap.Parent = button
	return cap, key
end

-- Fallback when the template has no Screen.SuperJumpHint.
local function buildHint(screen: Instance): GuiObject
	local hint = Instance.new("Frame")
	hint.Name = "SuperJumpHint"
	hint.BorderSizePixel = 0
	hint.BackgroundColor3 = COLOR.Ink
	hint.BackgroundTransparency = 0.1
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.fromScale(0.5, 1 - 14 / DESIGN_H)
	hint.Size = UDim2.fromScale(560 / DESIGN_W, 46 / DESIGN_H)
	hint.ZIndex = 80
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 560 / 46
	ratio.Parent = hint
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = hint
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.015, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hint
	local prefix = label(hint, "Prefix", "Hold", UDim2.fromScale(0.1, 0.56), 81, COLOR.White)
	prefix.LayoutOrder = 1
	local cap = Instance.new("Frame")
	cap.Name = "KeyCap"
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = COLOR.White
	cap.Size = UDim2.fromScale(0.11, 0.66)
	cap.LayoutOrder = 2
	cap.ZIndex = 81
	local capCorner = Instance.new("UICorner")
	capCorner.CornerRadius = UDim.new(0.25, 0)
	capCorner.Parent = cap
	label(cap, "Key", "TAB", UDim2.fromScale(0.8, 0.7), 82, COLOR.Ink)
	cap.Parent = hint
	local suffix = label(hint, "Suffix", "to plan a Super Jump", UDim2.fromScale(0.55, 0.56), 81, COLOR.White)
	suffix.LayoutOrder = 3
	hint.Parent = screen
	return hint
end

local function hashUnit(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Splits a drip into a fixed top, a stretchable stem and a fixed drop (same image, ImageRect parts).
local function splitDrip(image: ImageLabel): DripParts?
	local size = image:GetAttribute("PixelSize")
	local from = image:GetAttribute("StretchFrom")
	local to = image:GetAttribute("StretchTo")
	if typeof(size) ~= "Vector2" or type(from) ~= "number" or type(to) ~= "number" then
		return nil
	end
	local width, rows = math.floor(size.X), math.floor(size.Y)
	if width <= 0 or rows <= 0 or from < 0 or to <= from or to > rows then
		return nil
	end
	local function part(name: string, offset: number, height: number): ImageLabel
		local piece = Instance.new("ImageLabel")
		piece.Name = name
		piece.BackgroundTransparency = 1
		piece.Image = image.Image
		piece.ImageColor3 = image.ImageColor3
		piece.ImageRectOffset = Vector2.new(0, offset)
		piece.ImageRectSize = Vector2.new(width, height)
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.ZIndex = image.ZIndex
		if image:GetAttribute("NoTint") == true then
			piece:SetAttribute("NoTint", true) -- (2026-10-07) a drip's Shine stays white
		end
		piece.Parent = image
		return piece
	end
	local parts: DripParts = {
		Top = part("InkTop", 0, math.max(from, 1)),
		Stem = part("InkStem", from, to - from),
		Bottom = part("InkDrop", to, rows - to),
		Rows = rows,
		From = from,
		To = to,
	}
	parts.Top.Visible = from > 0
	image.ImageTransparency = 1
	return parts
end

local function collectDrips(frame: GuiObject): { Drip }
	local drips: { Drip } = {}
	local folder = frame:FindFirstChild("Drips")
	if folder == nil then
		return drips
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	for index, image in list do
		if not image:IsA("ImageLabel") then
			continue
		end
		local ratio = image:FindFirstChildOfClass("UIAspectRatioConstraint")
		local designHeight = image:GetAttribute("DH")
		local length = if type(designHeight) == "number" then designHeight else image.Size.Y.Scale * DESIGN_H + image.Size.Y.Offset
		-- (2026-10-07) a Deathscreen drip (attribute Grow) has no aspect constraint: it stretches with the screen like
		-- the border tiles it was cut from
		local grow = image:GetAttribute("Grow")
		local start = image:GetAttribute("Start")
		local growing = type(grow) == "number" and grow > 0
		local parts = if ratio ~= nil or growing then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))
		-- (2026-10-09) the drip's own rhythm from its name (a tint picture and its "…Shine" share it), and a copy of
		-- its drop that lets go and falls (Splat motion)
		local base = string.gsub(image.Name, "Shine$", "")
		local code = 0
		for position = 1, #base do
			code = (code * 31 + string.byte(base, position)) % 1000003
		end
		table.insert(drips, {
			Image = image,
			Ratio = ratio,
			RestRatio = if ratio ~= nil then ratio.AspectRatio else 1,
			RestSize = image.Size,
			Anchor = image.AnchorPoint,
			Length = length,
			Speed = speed,
			Start = if type(start) == "number" then start else TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if growing
				then 1 + (grow :: number) / math.max(length, 1)
				elseif parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1)))
				else 1,
			Parts = parts,
			Shown = -1,
			RestPosition = image.Position,
			Grow = if growing then grow :: number else nil,
			Bulb = 1,
			Key = code / 1000003,
			Fall = nil,
			FallRatio = nil,
			FallAspect = 1,
		})
	end
	return drips
end

-- (2026-10-09) Each Deathscreen drip's let-go drop: a round droplet in the card's own droplet art (its tint picture
-- for a tint drip, its white highlight for a drip's Shine), so a falling drop is round, not a cut-off slice.
local FALL_WIDTH = 0.9 -- of the drip picture's width (its bulb is 0.6-0.85 of it; the droplet art fills ~93 %)
local function makeFalls(drips: { Drip }, droplet: ImageLabel?)
	if droplet == nil then
		return
	end
	local shine = droplet:FindFirstChild("Shine")
	local constraint = droplet:FindFirstChildOfClass("UIAspectRatioConstraint")
	local aspect = if constraint ~= nil and constraint.AspectRatio > 0 then constraint.AspectRatio else 29 / 30
	for _, drip in drips do
		if drip.Grow == nil or drip.Parts == nil then
			continue
		end
		local noTint = drip.Image:GetAttribute("NoTint") == true
		local art = if noTint then (if shine ~= nil and shine:IsA("ImageLabel") then shine else nil) else droplet
		if art == nil then
			continue
		end
		local piece = Instance.new("ImageLabel")
		piece.Name = drip.Image.Name .. "Fall"
		piece.Archivable = false
		piece.BackgroundTransparency = 1
		piece.Image = art.Image
		piece.ImageRectOffset = art.ImageRectOffset
		piece.ImageRectSize = art.ImageRectSize
		piece.ImageColor3 = if noTint then art.ImageColor3 else drip.Image.ImageColor3
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.AnchorPoint = Vector2.new(0.5, 0)
		piece.ZIndex = drip.Image.ZIndex
		piece.Visible = false
		piece:SetAttribute("FallOf", drip.Image.Name) -- (not a drip of its own)
		if noTint then
			piece:SetAttribute("NoTint", true)
		end
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = aspect
		ratio.DominantAxis = Enum.DominantAxis.Width
		ratio.Parent = piece
		piece.Parent = drip.Image.Parent
		drip.Fall = piece
		drip.FallRatio = ratio
		drip.FallAspect = aspect
	end
end

-- Length factor g: below 1 the drip slides up behind the frame; above 1 its stem stretches. (2026-10-09) `bulb`: the
-- size of its tip drop (default 1; 0 = it just let go), grown from the drop's top.
local function placeDrip(drip: Drip, g: number, bulb: number?)
	local tip = bulb or 1
	if math.abs(g - drip.Shown) < 1e-4 and math.abs(tip - drip.Bulb) < 1e-4 then
		return
	end
	drip.Shown = g
	drip.Bulb = tip
	local image = drip.Image
	image.Visible = g > 0
	if g <= 0 then
		return
	end
	local stretch = math.max(g, 1)
	image.AnchorPoint = Vector2.new(drip.Anchor.X, drip.Anchor.Y + math.max(0, 1 - g))
	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)
	-- (2026-10-07) its top stays put: a centre-anchored drip moves down by half of what it grew
	local grown = (stretch - 1) * drip.Anchor.Y
	local home = drip.RestPosition
	image.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + rest.Y.Scale * grown, home.Y.Offset + rest.Y.Offset * grown)
	if drip.Ratio ~= nil then
		(drip.Ratio :: UIAspectRatioConstraint).AspectRatio = drip.RestRatio / stretch
	end
	local parts = drip.Parts
	if parts ~= nil then
		local total = parts.Rows * stretch
		local top = parts.From / total
		local bottom = (parts.Rows - parts.To) / total
		parts.Top.Size = UDim2.new(1, 0, top, 1)
		parts.Stem.Position = UDim2.fromScale(0, top)
		parts.Stem.Size = UDim2.new(1, 0, 1 - top - bottom, 1)
		parts.Bottom.Position = UDim2.fromScale((1 - tip) / 2, 1 - bottom)
		parts.Bottom.Size = UDim2.fromScale(tip, bottom * tip)
		parts.Bottom.Visible = tip > 0.01
	end
end

-- (2026-10-09) A drip's let-go drop (Splat motion), `fallAge` s after it let go from a drip `reach` drawn lengths long:
-- it falls from where it hung (the drip's top stays put), stretching a little as it speeds up; gone below the screen.
local function placeFall(drip: Drip, fallAge: number?, reach: number): boolean
	local fall = drip.Fall
	local parts = drip.Parts
	if fall == nil or parts == nil then
		return false
	end
	if fallAge == nil then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local rest = drip.RestSize
	local home = drip.RestPosition
	local top = home.Y.Scale - drip.Anchor.Y * rest.Y.Scale
	local drop = rest.Y.Scale * (parts.Rows - parts.To) / parts.Rows
	local fallen, speed = DeathScreenModule.dropFall(fallAge)
	local y = top + rest.Y.Scale * reach - drop + fallen
	if y > 1.05 then
		if fall.Visible then
			fall.Visible = false
		end
		return false
	end
	local k = math.min(1, speed / 1.2)
	fall.Position = UDim2.fromScale(home.X.Scale + (0.5 - drip.Anchor.X) * rest.X.Scale, y)
	local width = rest.X.Scale * FALL_WIDTH * (1 - 0.12 * k)
	fall.Size = UDim2.fromScale(width, width)
	local ratio = drip.FallRatio
	if ratio ~= nil then
		ratio.AspectRatio = drip.FallAspect / (1 + 0.5 * k) -- it stretches as it speeds up
	end
	if not fall.Visible then
		fall.Visible = true
	end
	return true
end

local function build(gui: ScreenGui): View?
	local screen = gui:FindFirstChild("Screen")
	-- (2026-10-06) Group 310's InkBorder, or the Deathscreen layout's Border tiles
	local frame = guiChild(screen, "InkBorder") or guiChild(screen, "Border")
	if screen == nil or frame == nil then
		return nil
	end
	local cardScreen = screen :: Instance

	-- Ink
	frame.AnchorPoint = Vector2.new(0.5, 0.5) -- the flood scales the frame about the screen centre
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local drips = collectDrips(frame)
	makeFalls(drips, imageChild(screen:FindFirstChild("SplatCard"), "Droplet")) -- (2026-10-09)
	local images: { ImageLabel } = {}
	for _, descendant in frame:GetDescendants() do
		-- (2026-10-06) a "NoTint" picture (the Deathscreen border's Shine layers) keeps its own colours
		if descendant:IsA("ImageLabel") and descendant:GetAttribute("NoTint") ~= true then
			table.insert(images, descendant)
		end
	end
	local shadeAttribute = frame:GetAttribute("BaseShade")
	local baseShade = if type(shadeAttribute) == "number" then shadeAttribute else BASE_SHADE
	local z = frame.ZIndex + 1 -- above the ink border, below the card (same gui)
	local panels: { Frame } = {}
	local feathers: { UIGradient } = {}
	local floodPanels: { { Name: string, Anchor: Vector2, Position: UDim2, Rotation: number } } = {
		{ Name = "FloodTop", Anchor = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Rotation = 90 },
		{ Name = "FloodBottom", Anchor = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Rotation = 270 },
		{ Name = "FloodLeft", Anchor = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Rotation = 0 },
		{ Name = "FloodRight", Anchor = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Rotation = 180 },
	}
	for _, spec in floodPanels do
		local made, gradient = panel(screen, spec.Name, spec.Anchor, spec.Position, z, spec.Rotation)
		table.insert(panels, made)
		table.insert(feathers, gradient)
	end

	-- Card (2026-10-06: Group 310's SplatBanner, or the Deathscreen layout's SplatCard)
	local banner = guiChild(cardScreen, "SplatBanner") or guiChild(cardScreen, "SplatCard")
	local deathscreen = banner ~= nil and banner.Name == "SplatCard"
	local prompt = guiChild(cardScreen, "RespawnPrompt", true)
	local respawnLabel = if deathscreen then guiChild(banner, "RespawnLabel") else nil
	local bannerParts: { GuiObject } = {}
	if banner ~= nil then
		for _, piece in banner:GetChildren() do
			-- the RESPAWN NOW parts fade on their own (stepPrompt)
			if piece:IsA("GuiObject") and piece ~= prompt and piece ~= respawnLabel then
				table.insert(bannerParts, piece)
			end
		end
	end
	local disc = guiChild(banner, "WeaponIcon")
	local iconHolder = guiChild(disc, "Icon")
	local icon: Frame? = nil
	if iconHolder ~= nil then
		icon = iconHolder:FindFirstChild("Pictogram") :: Frame?
		if icon == nil then
			icon = Icons.create(iconHolder, "Squid", COLOR.Ink, DISC_BG)
			;(icon :: Frame).Name = "Pictogram"
		end
	end
	local badge = imageChild(banner, "Badge")
	local count = guiChild(badge, "Count")
	local buttonInstance = if prompt ~= nil then prompt:FindFirstChild("RespawnButton") else nil
	local button: GuiButton? = if buttonInstance ~= nil and buttonInstance:IsA("GuiButton") then buttonInstance else nil
	-- (2026-10-06) Deathscreen: the countdown well counts down; the countdown and its label are RESPAWN NOW (an
	-- invisible press area over both)
	local countdown = if deathscreen then guiChild(banner, "Countdown") else nil
	if countdown ~= nil then
		count = guiChild(guiChild(countdown, "Well"), "Seconds") or count
		local hit = Instance.new("TextButton")
		hit.Name = "RespawnButton"
		hit.BackgroundTransparency = 1
		hit.BorderSizePixel = 0
		hit.Text = ""
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		-- the well (150 x 150) and the label under it (236 x 63.5, centred 97.5 lower): one box in the well's scale
		hit.Position = UDim2.fromScale(0.5, 0.681)
		hit.Size = UDim2.fromScale(1.573, 1.362)
		hit.ZIndex = 40
		hit.Parent = countdown
		button = hit
	end
	local bar = guiChild(prompt, "ProgressBar")
	local fill = guiChild(bar, "Fill")
	local keyCap: GuiObject? = nil
	local keyText: TextLabel? = nil
	if button ~= nil then
		button.AutoButtonColor = false
		button.Selectable = false -- gamepads press A (Jump) instead of selecting it
		local legacy = button:FindFirstChild("PressScale")
		if legacy ~= nil then
			legacy:Destroy() -- UiFx's UiFxScale drives the button's hover / press scale
		end
		keyCap = guiChild(button, "KeyCap")
		keyText = textChild(keyCap, "Key")
		if countdown ~= nil and (keyCap == nil or keyText == nil) then
			-- (2026-10-06) Deathscreen: the hint's key cap, copied onto the countdown's corner
			local tab = cardScreen:FindFirstChild("SuperJumpHint")
			local source = if tab ~= nil then tab:FindFirstChild("TabKey", true) else nil
			if source ~= nil and source:IsA("GuiObject") then
				local copy = source:Clone()
				copy.Name = "RespawnKey"
				copy.AnchorPoint = Vector2.new(0.5, 0.5)
				copy.Position = UDim2.fromScale(0.88, 0.12)
				copy.Size = UDim2.fromScale(0.42, 0.24)
				copy.Rotation = 8
				copy.ZIndex = 41
				copy.Visible = false
				copy.Parent = countdown
				keyCap = copy
				local key = copy:FindFirstChild("Key", true)
				keyText = if key ~= nil and key:IsA("TextLabel") then key else nil
			end
		end
		if keyCap == nil or keyText == nil then
			keyCap, keyText = buildKeyCap(button)
		end
	end
	local hint = guiChild(cardScreen, "SuperJumpHint") or buildHint(cardScreen)
	-- (2026-10-06) the Deathscreen hint: Pill.Outline.HoldLabel and TabKey.Keycap.Key
	local hintCap = guiChild(hint, "KeyCap") or guiChild(hint, "Keycap", true)
	local hintPrefix = textChild(hint, "Prefix")
	if hintPrefix == nil then
		local hold = hint:FindFirstChild("HoldLabel", true)
		hintPrefix = if hold ~= nil and hold:IsA("TextLabel") then hold else nil
	end
	-- (2026-10-06) Deathscreen: card art painted with the killer's ink, the killer's headshot
	local tinted: { ImageLabel } = {}
	if banner ~= nil then
		for _, descendant in banner:GetDescendants() do
			if descendant:IsA("ImageLabel") and descendant:GetAttribute("InkTint") == true then
				table.insert(tinted, descendant)
			end
		end
	end
	local avatarClip = guiChild(guiChild(banner, "AvatarWell"), "AvatarClip")
	-- (2026-10-08) Deathscreen: the card's parts and their authored places for the entrance
	local entrance: { EntrancePart } = {}
	local splatCentre = Vector2.new(0.5, 0.5)
	local cardAspect = 1
	if deathscreen and banner ~= nil then
		local splat = imageChild(banner, "Splat")
		if splat ~= nil then
			splatCentre = Vector2.new(splat.Position.X.Scale, splat.Position.Y.Scale)
		end
		local aspect = banner:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect ~= nil and aspect.AspectRatio > 0 then
			cardAspect = aspect.AspectRatio
		elseif banner.AbsoluteSize.X > 0 and banner.AbsoluteSize.Y > 0 then
			cardAspect = banner.AbsoluteSize.X / banner.AbsoluteSize.Y
		end
		for _, piece in banner:GetChildren() do
			if piece:IsA("GuiObject") and piece ~= prompt then
				local role = if piece == respawnLabel then "Label" elseif SPLAT_PARTS[piece.Name] then "Splat" else CARD_ROLES[piece.Name] or "Card"
				table.insert(entrance, {
					Part = piece,
					Role = role,
					Home = piece.Position,
					HomeRotation = piece.Rotation,
					Scale = if role == "Label" then nil else uiScale(piece, "EnterScale"),
				})
			end
		end
	end

	-- (2026-10-11, respawn grace) Deathscreen: the "Auto respawn in n" line under "Respawn Now", in the label's font
	-- with a black outline, smaller and white; made after the entrance list, so stepPrompt alone shows and fades it
	local autoLabel: TextLabel? = nil
	if deathscreen and banner ~= nil and respawnLabel ~= nil and respawnLabel:IsA("TextLabel") then
		local old = banner:FindFirstChild("AutoRespawn")
		if old ~= nil then
			old:Destroy() -- (a screen built twice keeps one line)
		end
		local made = Instance.new("TextLabel")
		made.Name = "AutoRespawn"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(respawnLabel.Position.X.Scale, AUTO_LINE_Y)
		made.Size = UDim2.fromScale(AUTO_LINE_W, AUTO_LINE_H)
		made.FontFace = respawnLabel.FontFace
		made.TextScaled = true
		made.TextColor3 = WHITE
		made.Text = ""
		made.ZIndex = respawnLabel.ZIndex
		made.Visible = false
		local outline = Instance.new("UIStroke")
		outline.Color = Color3.new(0, 0, 0)
		outline.Thickness = AUTO_LINE_STROKE
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		outline.Parent = made
		made.Parent = banner
		autoLabel = made
	end

	-- (2026-10-09) the Splat motion's runtime parts: the hit over everything, the droplets between the border and
	-- the card (where the flood panels sit)
	local motionStyle = if gui:GetAttribute("MotionStyle") == "Goo" then "Goo" else "Splat"
	local fullMotion = gui:GetAttribute("FullMotion") == true -- (2026-10-12)
	local hit: ImageLabel? = nil
	local fx: Frame? = nil
	if deathscreen and motionStyle == "Splat" then
		local made = Instance.new("ImageLabel")
		made.Name = "InkHit"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.Image = InkSplat.Art.Splats[1]
		made.ImageTransparency = 1
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.ZIndex = 1000
		made.Visible = false
		made.Parent = cardScreen
		hit = made
		fx = InkSplat.layer(cardScreen, "InkFx", z)
	end

	local view: View = {
		Gui = gui,
		Frame = frame,
		FloodScale = uiScale(frame, "FloodScale"),
		Images = images,
		Drips = drips,
		Panels = panels,
		Feathers = feathers,
		Banner = banner,
		BannerScale = if banner ~= nil then uiScale(banner, "CardScale") else nil,
		BannerParts = bannerParts,
		Splat = imageChild(banner, "Splat"),
		Disc = disc,
		DiscScale = if disc ~= nil then uiScale(disc, "PopScale") else nil,
		Icon = icon,
		IconHolder = iconHolder,
		Tag = guiChild(banner, "SplattedBy"),
		Name = guiChild(banner, "PlayerName") or guiChild(banner, "KillerName"),
		Weapon = guiChild(banner, "WeaponName"),
		Badge = badge,
		Count = count,
		CountScale = if count ~= nil then uiScale(count, "BumpScale") else nil,
		Prompt = prompt,
		PromptScale = if prompt ~= nil then uiScale(prompt, "PromptScale") else nil,
		Button = button,
		ButtonFace = guiChild(button, "Face"),
		ButtonLabel = guiChild(button, "Label"),
		Bar = bar,
		Fill = fill,
		FillHeight = if fill ~= nil then fill.Size.Y else UDim.new(1, 0),
		KeyCap = keyCap,
		KeyText = keyText,
		Hint = hint,
		HintScale = uiScale(hint, "HintScale"),
		HintPrefix = hintPrefix,
		HintKeyCap = hintCap,
		HintKey = textChild(hintCap, "Key"),
		Fades = {},
		Layout = if deathscreen then "Deathscreen" else "Group310",
		BaseShade = baseShade,
		Tinted = tinted,
		Photo = imageChild(avatarClip, "Photo"),
		Glyph = guiChild(avatarClip, "Glyph"),
		RespawnLabel = respawnLabel,
		RespawnLabelScale = if respawnLabel ~= nil then uiScale(respawnLabel, "PromptScale") else nil,
		AutoLabel = autoLabel,
		Entrance = entrance,
		SplatCentre = splatCentre,
		CardAspect = cardAspect,
		HintHome = hint.Position,
		Motion = motionStyle,
		FullMotion = fullMotion,
		Hit = hit,
		Fx = fx,
		Spray = if fx ~= nil then InkSplat.Spray.new(fx) else nil,
		Launched = {},
	}
	for _, part in bannerParts do
		Fade.capture(part)
	end
	for _, part in { bar, button, hint, respawnLabel, autoLabel } :: { GuiObject? } do
		if part ~= nil then
			Fade.capture(part)
		end
	end
	return view
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

local function fade(view: View, root: GuiObject, amount: number)
	if view.Fades[root] == amount then
		return
	end
	view.Fades[root] = amount
	Fade.apply(root, amount)
end

local function setFlood(view: View, scale: number)
	view.FloodScale.Scale = math.max(scale, 0.0005)
	local band = 0.5 - 0.5 * scale -- uncovered strip outside the frame on each side (screen fraction)
	local show = band > 0.0005
	for _, frame in view.Panels do
		if frame.Visible ~= show then
			frame.Visible = show
		end
	end
	if show then
		-- The panels reach a little into the frame and fade there, so its edge never shows.
		local middle = math.max(scale, 0)
		-- (2026-10-07) the Deathscreen frame is thin: the feather shrinks with it, so it never hazes the hole
		local feather = if view.Layout == "Deathscreen" then GOO_FEATHER * middle else FEATHER
		local depth = band + math.min(feather, band * 1.5)
		view.Panels[1].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[2].Size = UDim2.new(1, 0, depth, 2)
		view.Panels[3].Size = UDim2.new(depth, 2, middle, 2)
		view.Panels[4].Size = UDim2.new(depth, 2, middle, 2)
		local solid = math.clamp(band / depth, 0.001, 0.999)
		local fadeOut = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(solid, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		for _, gradient in view.Feathers do
			gradient.Transparency = fadeOut
		end
	end
end

-- (2026-10-09) Splat motion: the hit, the drips' cycles and let-go drops, and the droplets, `t` s after the splat.
local function stepSplat(self: DeathScreen, view: View, t: number, now: number, reduced: boolean)
	local ink = self._inkColor or WHITE
	local hit = view.Hit
	if hit ~= nil then
		local scale, alpha = DeathScreenModule.splatHit(t, reduced)
		local shown = alpha > 0.002
		if hit.Visible ~= shown then
			hit.Visible = shown
		end
		if shown then
			local size = view.Gui.AbsoluteSize
			local side = math.sqrt(size.X * size.X + size.Y * size.Y) / 2 / SPLAT_HIT_VALLEY * 1.04 * scale
			hit.Size = UDim2.fromOffset(side, side)
			hit.ImageColor3 = ink
			hit.ImageTransparency = 1 - alpha
		end
	end
	for _, drip in view.Drips do
		if reduced or drip.Grow == nil or drip.Parts == nil then
			placeDrip(drip, 1)
			placeFall(drip, nil, 1)
		else
			local length, bulb, fallAge, reach = DeathScreenModule.dripCycle(t, drip.Start, drip.Key)
			placeDrip(drip, length, bulb)
			placeFall(drip, fallAge, reach)
		end
	end
	local spray, fx = view.Spray, view.Fx
	if spray == nil or fx == nil then
		return
	end
	local origin = fx.AbsolutePosition
	local size = fx.AbsoluteSize
	local launched = view.Launched
	if not launched.Glass and t >= InkSplat.scaled(SPLAT_GLASS_AT) and size.X > 0 then
		launched.Glass = true
		local across = size.X * 0.415
		spray:Launch(now, size / 2, across, ink, {
			Count = SPLAT_GLASS_COUNT,
			Start = 1,
			Distance = { -0.06, -0.17 },
			Size = { 12, 30 },
			Squash = size.Y * 0.37 / across,
			Hold = 99, -- they stick to the glass until the respawn
			Drag = 16,
		}, reduced)
	end
	local splat = view.Splat
	if not launched.Card and t >= InkSplat.scaled(SPLAT_CARD_DROPS_AT) and splat ~= nil then
		launched.Card = true
		local centre = splat.AbsolutePosition + splat.AbsoluteSize / 2 - origin
		spray:Launch(now, centre, splat.AbsoluteSize.X * 0.42, ink, { Count = 8, Distance = { 0.12, 0.5 }, Size = { 12, 26 }, Hold = 0.45 }, reduced)
	end
	local label = view.RespawnLabel
	if self._readyAt ~= nil and not launched.Ready and label ~= nil then
		launched.Ready = true
		local centre = label.AbsolutePosition + label.AbsoluteSize / 2 - origin
		spray:Launch(now, centre, label.AbsoluteSize.X * 0.4, READY_GREEN, {
			Count = 4,
			Arc = math.pi,
			Direction = -math.pi / 2,
			Distance = { 0.1, 0.4 },
			Size = { 10, 18 },
			Hold = 0.3,
		}, reduced)
	end
	spray:Step(now)
end

-- (2026-10-09) Clears the Splat motion's runtime parts (a new death starts them over; the screen hides).
local function resetSplat(view: View)
	if view.Hit ~= nil then
		(view.Hit :: ImageLabel).Visible = false
	end
	if view.Spray ~= nil then
		(view.Spray :: InkSplat.Spray):Clear()
	end
	table.clear(view.Launched)
	for _, drip in view.Drips do
		placeFall(drip, nil, 1)
	end
end

-- (2026-10-09) Border drops falling right now (Inspect).
local function fallingCount(view: View): number
	local count = 0
	for _, drip in view.Drips do
		if drip.Fall ~= nil and (drip.Fall :: ImageLabel).Visible then
			count += 1
		end
	end
	return count
end

local function paint(view: View, ink: Color3)
	for _, image in view.Images do
		image.ImageColor3 = ink
	end
	local shade = view.BaseShade
	local base = Color3.new(ink.R * shade, ink.G * shade, ink.B * shade)
	for _, frame in view.Panels do
		frame.BackgroundColor3 = base
	end
end

local function applyInfo(self: DeathScreen, info: DeathInfo)
	local nameLine, weaponLine, iconName = DeathScreenModule.headlineFor(info)
	self._headline = nameLine
	local view = self._view
	if view == nil then
		return
	end
	local ink = info.Color
	paint(view, ink)
	self._inkColor = ink
	setTexts(view.Name, nameLine)
	setTexts(view.Weapon, weaponLine)
	if view.Weapon ~= nil then
		view.Weapon.Visible = weaponLine ~= ""
	end
	if view.Tag ~= nil then
		view.Tag.Visible = nameLine ~= "Splatted!"
	end
	if view.Splat ~= nil and view.Splat:GetAttribute("InkTint") ~= true then
		view.Splat.ImageColor3 = ink:Lerp(WHITE, 0.12)
	end
	for _, image in view.Tinted do
		image.ImageColor3 = ink -- (2026-10-06) white art: exactly the killer's ink
	end
	local photo = view.Photo
	if photo ~= nil then
		local userId = info.KillerUserId
		local headshot = if type(userId) == "number" and userId > 0
			then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(userId))
			else ""
		photo.Image = headshot
		photo.Visible = headshot ~= ""
		if view.Glyph ~= nil then
			(view.Glyph :: GuiObject).Visible = headshot == ""
		end
	end
	if view.Badge ~= nil then
		view.Badge.ImageColor3 = ink
	end
	local disc = view.Disc
	local holder = view.IconHolder
	local modelWeapon = if info.SourceKind == "Bomb" then info.SubWeaponId else info.WeaponId
	local hasModel = holder ~= nil
		and info.KillerName ~= nil
		and (info.SpecialId == nil or info.SpecialId == "")
		and WeaponIcon.Set(holder :: GuiObject, modelWeapon, Vector2.new(1.55, 1.55))
	if not hasModel and holder ~= nil then
		WeaponIcon.Clear(holder :: GuiObject)
	end
	if view.Icon ~= nil and disc ~= nil then
		-- Icons.set rebuilds the pictogram: re-record the disc's authored transparency around it.
		Fade.apply(disc, 0)
		Icons.set(view.Icon :: Frame, iconName, Create.shade(ink, 0.45), DISC_BG) -- a dark shade of the killer's ink
		;(view.Icon :: Frame).Visible = not hasModel
		Fade.capture(disc)
		view.Fades[disc] = nil
	end
end

-- Shows / hides the screen through the host (UiScreens) only when that changes.
local function setShown(self: DeathScreen, shown: boolean, instant: boolean?)
	if self._shown == shown then
		return
	end
	self._shown = shown
	local setter = self._host.SetShown
	if setter ~= nil then
		setter(shown, instant)
	else
		local view = self._view
		if view ~= nil then
			view.Gui.Enabled = shown
		end
	end
end

local function ensureView(self: DeathScreen): View?
	if self._view ~= nil then
		return self._view
	end
	local gui = self._source()
	if gui == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreen: the designer's SplattedScreen is not bound; the splatted screen is off")
		end
		return nil
	end
	local ok, built = pcall(build, gui)
	if not ok or built == nil then
		if not self._warned then
			self._warned = true
			warn("[MatchHud] SplattedScreen: the screen could not be used: " .. tostring(built))
		end
		return nil
	end
	local view = built :: View
	self._view = view
	local button = view.Button
	if button ~= nil then
		-- (Chat 40) the press cue depends on the state: confirm when it respawns, the error cue while greyed out
		local handle = UiFx.Button(button, { Sound = false, HoverSound = false })
		table.insert(
			self._connections,
			(handle.Activated :: any):Connect(function()
				if self:TryRespawnNow(nil) then
					UiFx.PlaySound(UiFx.Sounds.Confirm)
				elseif self._info ~= nil and self._respawnState == "Waiting" then
					UiFx.PlaySound(UiFx.Sounds.Error)
				end
			end)
		)
	end
	self:SetHintKey(self._hintKey)
	self:SetRespawnKey(self._respawnKey)
	return view
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

-- `source` returns the screen to drive in place (MatchHud: the UiScreens clone; specs: a detached copy).
function DeathScreenModule.new(host: Host, source: () -> ScreenGui?): DeathScreen
	local self: DeathScreen = {
		Show = DeathScreenModule.Show,
		Update = DeathScreenModule.Update,
		Hide = DeathScreenModule.Hide,
		IsShowing = function(self: DeathScreen): boolean
			return self._info ~= nil
		end,
		GetTint = function(self: DeathScreen): number
			return self._tint
		end,
		GetHeadline = function(self: DeathScreen): string
			return self._headline
		end,
		SetHintKey = DeathScreenModule.SetHintKey,
		SetRespawnKey = DeathScreenModule.SetRespawnKey,
		TryRespawnNow = DeathScreenModule.TryRespawnNow,
		WantsCursor = function(self: DeathScreen): boolean
			return self._promptShown
		end,
		Inspect = DeathScreenModule.Inspect,
		Step = DeathScreenModule.Step,
		Destroy = DeathScreenModule.Destroy,
		_host = host,
		_source = source,
		_view = nil,
		_warned = false,
		_shown = false,
		_connections = {},
		_info = nil,
		_headline = "",
		_shownAt = -math.huge,
		_lastNow = 0,
		_tint = 0,
		_flood = OFF_SCREEN,
		_inkColor = nil,
		_countText = "",
		_countShown = false,
		_bumpAt = -math.huge,
		_pendingAt = nil,
		_pressedAt = -math.huge,
		_respawnState = "Hidden",
		_readyAt = nil,
		_buttonText = "",
		_buttonFace = nil,
		_hintKey = Catalog.key("KeyboardMouse", "Map"),
		_respawnKey = Catalog.key("KeyboardMouse", "Jump"),
		_promptShown = false,
		_autoText = "",
	}
	ensureView(self)
	return self
end

function DeathScreenModule.Show(self: DeathScreen, info: DeathInfo, now: number)
	self._info = info
	self._shownAt = now
	self._lastNow = now
	self._pendingAt = nil
	self._pressedAt = -math.huge
	self._countShown = false
	self._countText = ""
	self._bumpAt = -math.huge
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._readyAt = nil
	self._promptShown = false
	self._autoText = ""
	local view = ensureView(self)
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		if view.AutoLabel ~= nil then
			(view.AutoLabel :: TextLabel).Visible = false -- (2026-10-11) until this death's countdown ends
		end
		for _, drip in view.Drips do
			placeDrip(drip, 0)
		end
		resetSplat(view) -- (2026-10-09)
		table.clear(view.Fades)
	end
	applyInfo(self, info)
end

function DeathScreenModule.Update(self: DeathScreen, info: DeathInfo)
	if self._info == nil then
		return
	end
	self._info = info
	applyInfo(self, info)
end

-- Gone (`instant`: no fade — the respawn splatter covers the swap, so nothing may linger behind it).
function DeathScreenModule.Hide(self: DeathScreen, instant: boolean?)
	self._info = nil
	self._pendingAt = nil
	self._tint = 0
	self._flood = OFF_SCREEN
	self._respawnState = "Hidden"
	self._readyAt = nil
	self._promptShown = false
	self._autoText = ""
	setShown(self, false, instant)
	local view = self._view
	if view ~= nil then
		setFlood(view, OFF_SCREEN)
		resetSplat(view) -- (2026-10-09)
	end
end

function DeathScreenModule.SetHintKey(self: DeathScreen, key: string)
	self._hintKey = key
	local view = self._view
	if view == nil then
		return
	end
	-- Touch has no key: the map opens from the MAP button.
	if view.HintKey ~= nil then
		(view.HintKey :: TextLabel).Text = if key ~= "" then key else "MAP"
	end
	if view.HintPrefix ~= nil then
		(view.HintPrefix :: TextLabel).Text = if key ~= "" then "Hold" else "Tap"
	end
end

function DeathScreenModule.SetRespawnKey(self: DeathScreen, key: string)
	self._respawnKey = key
	local view = self._view
	if view == nil then
		return
	end
	if view.KeyText ~= nil then
		(view.KeyText :: TextLabel).Text = key
	end
	if view.KeyCap ~= nil then
		(view.KeyCap :: GuiObject).Visible = key ~= "" and (view.Layout ~= "Deathscreen" or self._respawnState == "Ready")
	end
end

-- RESPAWN NOW (button, tap, or the Jump input through MatchHud:TryRespawnNow): true when a request left.
function DeathScreenModule.TryRespawnNow(self: DeathScreen, now: number?): boolean
	if self._info == nil or self._respawnState ~= "Ready" then
		return false
	end
	local at = now or self._lastNow
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and at - pendingAt < PENDING_TIMEOUT then
		return false
	end
	local request = self._host.RequestRespawnNow
	if request == nil then
		return false
	end
	local canRespawn = self._host.CanRespawn
	if canRespawn ~= nil and not canRespawn() then
		return false -- the respawn transition is already under way
	end
	self._pendingAt = at
	self._pressedAt = at
	local ok, err = pcall(function()
		request()
	end)
	if not ok then
		warn("[UIController] RESPAWN NOW request failed: " .. tostring(err))
	end
	return true
end

function DeathScreenModule.Inspect(self: DeathScreen): Inspection
	local view = self._view
	local firstDrip = if view ~= nil then view.Drips[1] else nil
	return {
		Built = view ~= nil,
		Flood = self._flood,
		RespawnNow = self._respawnState,
		Pending = self._pendingAt ~= nil,
		Count = self._countText,
		InkColor = self._inkColor,
		Visible = view ~= nil and self._shown,
		Drip = if firstDrip ~= nil then math.max(firstDrip.Shown, 0) else nil,
		ButtonText = self._buttonText,
		ButtonFace = if self._buttonFace ~= nil then (self._buttonFace :: Color3):ToHex() else nil,
		ReadyAt = self._readyAt,
		Layout = if view ~= nil then view.Layout else nil,
		Avatar = if view ~= nil and view.Photo ~= nil then (view.Photo :: ImageLabel).Image else nil,
		Entered = if view ~= nil and #view.Entrance > 0
			then self._lastNow - self._shownAt >= DeathScreenModule.entranceEnd(view.Motion)
			else nil,
		Motion = if view ~= nil and view.Layout == "Deathscreen" then view.Motion else nil,
		Hit = if view ~= nil and view.Hit ~= nil and (view.Hit :: ImageLabel).Visible
			then 1 - (view.Hit :: ImageLabel).ImageTransparency
			else (if view ~= nil and view.Hit ~= nil then 0 else nil),
		Falling = if view ~= nil and view.Layout == "Deathscreen" then fallingCount(view) else nil,
		Droplets = if view ~= nil and view.Spray ~= nil then (view.Spray :: InkSplat.Spray):Count() else nil,
		AutoText = if view ~= nil and view.AutoLabel ~= nil then self._autoText else nil,
	}
end

-- `respawning`: the request left or the respawn transition runs (the button says so and takes no presses).
local function stepPrompt(
	self: DeathScreen,
	view: View,
	state: RespawnNowState,
	respawning: boolean,
	t: number,
	now: number,
	remaining: number,
	progress: number,
	autoText: string -- (2026-10-11) the "Auto respawn in n" line ("" = hidden)
)
	local prompt = view.Prompt
	local shown = state ~= "Hidden"
	self._promptShown = shown
	local label = view.RespawnLabel
	if view.Layout == "Deathscreen" and label ~= nil then
		-- (2026-10-06) the label under the countdown: "Respawn" (dimmed) while waiting, green "Respawn Now" once
		-- usable (pop, ready cue, the Jump key's cap), "Respawning..." once asked; it fades in with the card
		local text = DeathScreenModule.respawnLabelText(state, respawning)
		if text ~= self._buttonText then
			self._buttonText = text
			setTexts(label, text)
		end
		local usable = state == "Ready" or respawning
		local face = DeathScreenModule.buttonFace(if respawning then "Ready" else state)
		self._buttonFace = face
		local colour = if usable then face else WHITE
		local press = Easing.progress(now, self._pressedAt, PRESS_TIME)
		if press < 1 then
			colour = colour:Lerp(WHITE, 0.6 * (1 - press))
		end
		local textLabel = if label:IsA("TextLabel") then label else label:FindFirstChild("Text")
		if textLabel ~= nil and textLabel:IsA("TextLabel") and textLabel.TextColor3 ~= colour then
			textLabel.TextColor3 = colour
		end
		-- (2026-10-08) it rises in with the card's entrance (stepEntrance places it)
		local reduced = reducedFor(view)
		local cardAmount = 1 - DeathScreenModule.cardMotion("Label", t, reduced, view.Motion).Alpha
		local dim = if state == "Waiting" and not respawning then WAITING_DIM else 0
		fade(view, label, 1 - (1 - cardAmount) * (1 - dim))
		local pop = 1
		local readyAt = self._readyAt
		if readyAt ~= nil then
			if view.Motion == "Splat" then
				pop = InkSplat.punch(now - readyAt, 1.12, reduced) -- (2026-10-09) a punch (stepSplat throws droplets)
			else
				local k = Easing.progress(now, readyAt, READY_POP_TIME)
				if k < 1 then
					pop = Easing.lerp(1.14, 1, Easing.outBack(k, 2.2))
				end
			end
		end
		if view.RespawnLabelScale ~= nil then
			view.RespawnLabelScale.Scale = pop
		end
		-- (2026-10-11, respawn grace) "Auto respawn in n" under the label while the button is ready: it fades in as the
		-- button turns green and goes once the respawn is asked for or the timer's cover starts
		local auto = view.AutoLabel
		self._autoText = if auto ~= nil then autoText else ""
		if auto ~= nil then
			local showAuto = autoText ~= ""
			if auto.Visible ~= showAuto then
				auto.Visible = showAuto
			end
			if showAuto then
				if auto.Text ~= autoText then
					auto.Text = autoText
				end
				local appear = if readyAt ~= nil then Easing.progress(now, readyAt, AUTO_LINE_IN) else 1
				fade(view, auto, 1 - (1 - cardAmount) * appear)
			end
		end
		if view.Button ~= nil then
			(view.Button :: GuiButton).Active = state == "Ready" and not respawning
		end
		if view.KeyCap ~= nil then
			local capVisible = self._respawnKey ~= "" and state == "Ready" and not respawning
			if (view.KeyCap :: GuiObject).Visible ~= capVisible then
				(view.KeyCap :: GuiObject).Visible = capVisible
			end
		end
		return
	end
	if prompt == nil then
		return
	end
	prompt.Visible = shown
	if not shown then
		return
	end
	local p = Easing.progress(t, PROMPT_IN, PROMPT_TIME)
	-- (Chat 40) a pop as the button turns green
	local pop = 1
	local readyAt = self._readyAt
	if readyAt ~= nil then
		local k = Easing.progress(now, readyAt, READY_POP_TIME)
		if k < 1 then
			pop = Easing.lerp(1.14, 1, Easing.outBack(k, 2.2))
		end
	end
	if view.PromptScale ~= nil then
		view.PromptScale.Scale = math.max(0.001, Easing.lerp(0.6, 1, Easing.outBack(p, 2)) * pop)
	end
	local appear = 1 - math.clamp(p * 2.5, 0, 1)
	if view.Bar ~= nil then
		fade(view, view.Bar :: GuiObject, appear)
	end
	local face = DeathScreenModule.buttonFace(if respawning then "Ready" else state)
	if view.Fill ~= nil then
		local fill = view.Fill :: GuiObject
		fill.Size = UDim2.new(math.clamp(progress, 0, 1), 0, view.FillHeight.Scale, view.FillHeight.Offset)
		fill.BackgroundColor3 = face:Lerp(WHITE, 0.15)
	end
	self._buttonFace = face
	local button = view.Button
	if button == nil then
		return
	end
	local dim = if state == "Waiting" and not respawning then WAITING_DIM else 0
	fade(view, button, 1 - (1 - appear) * (1 - dim))
	button.Active = state == "Ready" and not respawning
	local text = DeathScreenModule.buttonText(state, respawning, remaining)
	if text ~= self._buttonText then
		self._buttonText = text
		setTexts(view.ButtonLabel, text)
	end
	-- The press bounce: the face flashes white for PRESS_TIME (UiFx scales the button itself).
	local color = face
	local press = Easing.progress(now, self._pressedAt, PRESS_TIME)
	if press < 1 then
		color = color:Lerp(WHITE, 0.6 * (1 - press))
	end
	if view.ButtonFace ~= nil then
		(view.ButtonFace :: GuiObject).BackgroundColor3 = color
	end
end

-- (2026-10-08) The Deathscreen card part by part (cardMotion): places, turns, scales and fades each part from its
-- authored place; the splat group turns and scales about the splat's centre, the droplet flies out of it.
local function stepEntrance(view: View, t: number, reduced: boolean)
	local centre = view.SplatCentre
	local aspect = view.CardAspect
	for _, item in view.Entrance do
		local motion = DeathScreenModule.cardMotion(item.Role, t, reduced, view.Motion)
		local part = item.Part
		local home = item.Home
		local x, y = home.X.Scale, home.Y.Scale
		local rotation = item.HomeRotation + motion.Rotation
		if item.Role == "Splat" then
			-- the group's offset from the splat's centre, scaled and turned in pixel space (the card's aspect)
			local ox, oy = (x - centre.X) * motion.Scale * aspect, (y - centre.Y) * motion.Scale
			local angle = math.rad(motion.Rotation)
			local cos, sin = math.cos(angle), math.sin(angle)
			x = centre.X + (ox * cos - oy * sin) / aspect
			y = centre.Y + ox * sin + oy * cos
		elseif item.Role == "Droplet" then
			x = centre.X + (x - centre.X) * motion.Travel
			y = centre.Y + (y - centre.Y) * motion.Travel
		end
		local position = UDim2.new(x + motion.X, home.X.Offset, y + motion.Y, home.Y.Offset)
		if part.Position ~= position then
			part.Position = position
		end
		if part.Rotation ~= rotation then
			part.Rotation = rotation
		end
		local scale = item.Scale
		if scale ~= nil then
			scale.Scale = math.max(0.001, motion.Scale)
		end
		if item.Role ~= "Label" then -- (stepPrompt fades the label with its waiting dim)
			fade(view, part, 1 - motion.Alpha)
		end
	end
end

function DeathScreenModule.Step(self: DeathScreen, frame: FrameInfo)
	local info = self._info
	local view = self._view
	if info == nil then
		setShown(self, false)
		return
	end
	local now = frame.Now
	self._lastNow = now
	local t = now - self._shownAt
	self._tint = Easing.progress(t, 0, 0.3)
	-- Shown while the HUD is visible (menus hide it).
	local hudVisible = self._host.IsHudVisible
	local visible = hudVisible == nil or hudVisible()

	-- RESPAWN NOW from the server clock (the button shows it; the server decides).
	local state: RespawnNowState = DeathScreenModule.respawnNowState(info, frame.ServerNow)
	local previous = self._respawnState
	self._respawnState = state
	if state == "Ready" and previous == "Waiting" and self._readyAt == nil then
		self._readyAt = now -- (Chat 40) it just turned green: pop + the ready cue
		if visible and view ~= nil then
			UiFx.PlaySound(READY_SOUND)
		end
	end
	local pendingAt = self._pendingAt
	if pendingAt ~= nil and now - pendingAt >= PENDING_TIMEOUT then
		self._pendingAt = nil
	end
	local canRespawn = self._host.CanRespawn
	local respawning = self._pendingAt ~= nil or (canRespawn ~= nil and not canRespawn())
	if respawning and state == "Hidden" and self._promptShown then
		-- the timer ran into its last moments (or the server cleared it) under the incoming splats: the button
		-- stays up as RESPAWNING... instead of vanishing mid-transition
		state = "Ready"
		self._respawnState = state
	end

	-- Countdown (same clock as the respawn timer). (2026-10-11, respawn grace) It counts to the ready time: at 0 RESPAWN
	-- NOW turns ready, and the automatic respawn (RespawnAt) comes AutoGrace s later for a player.
	local total = PlayerConfig.Respawn.Time
	local target = DeathScreenModule.readyTime(info)
	if target ~= nil then
		total = math.max(0.5, target - info.DiedAt)
	else
		target = info.DiedAt + total
	end
	local remaining = math.max(0, (target :: number) - frame.ServerNow)
	local whole = math.ceil(remaining)
	local countText = if whole > 0 then tostring(whole) else "GO"

	-- (2026-10-07) the Deathscreen layout's goo timeline (the reference video); Group 310 keeps INKWAVE's flood
	-- (2026-10-09) the Deathscreen layout's Splat motion: the border slams in from the edges
	local reduced = reducedFor(view)
	local splatStyle = view ~= nil and view.Layout == "Deathscreen" and view.Motion == "Splat"
	local scale = if view ~= nil and view.Layout == "Deathscreen"
		then (if splatStyle then DeathScreenModule.splatFrame(t, reduced) else DeathScreenModule.gooScale(t, total))
		else DeathScreenModule.floodScale(t)
	self._flood = scale
	if view == nil then
		self._countText = countText
		self._promptShown = false
		return
	end

	setShown(self, visible)
	setFlood(view, scale)
	if splatStyle then
		stepSplat(self, view, t, now, reduced)
	else
		for _, drip in view.Drips do
			local grow = drip.Grow
			placeDrip(drip, if grow ~= nil
				then DeathScreenModule.gooDripLength(t, drip.Start, total, grow, drip.Length)
				else DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
		end
	end

	-- Card: spring in (2026-10-08: the Deathscreen card comes in part by part)
	local cardIn = Easing.progress(t, CARD_IN, CARD_TIME)
	local banner = view.Banner
	if banner ~= nil and #view.Entrance > 0 then
		banner.Visible = t > (if view.Motion == "Goo" then ENTRANCE.Splat.At else InkSplat.scaled(SPLAT_ENTRANCE.Splat))
		if view.BannerScale ~= nil then
			view.BannerScale.Scale = 1
		end
		banner.Rotation = 0
		stepEntrance(view, t, reduced)
	elseif banner ~= nil then
		banner.Visible = cardIn > 0
		local spring = Easing.outBack(cardIn, 2.4)
		if view.BannerScale ~= nil then
			view.BannerScale.Scale = math.max(0.001, Easing.lerp(0.4, 1, spring))
		end
		banner.Rotation = Easing.lerp(-8, 0, spring)
		local amount = 1 - math.clamp(cardIn * 2.5, 0, 1)
		for _, part in view.BannerParts do
			fade(view, part, amount)
		end
	end
	if view.DiscScale ~= nil then
		view.DiscScale.Scale = math.max(0.001, Easing.lerp(0.5, 1, Easing.outBack(Easing.progress(t, DISC_IN, DISC_TIME), 2.4)))
	end
	if countText ~= self._countText then
		self._countText = countText
		setTexts(view.Count, countText)
		if self._countShown then
			self._bumpAt = now
		end
		self._countShown = true
	end
	if view.CountScale ~= nil then
		if splatStyle then
			-- (2026-10-09) each second the number stamps (the first one with its well's landing)
			local stampAt = math.max(self._bumpAt, self._shownAt + InkSplat.scaled(SPLAT_ENTRANCE.Countdown))
			local stamp = InkSplat.Presets.Stamp
			view.CountScale.Scale = if now - stampAt < InkSplat.landEnd(stamp)
				then math.max(0.001, InkSplat.land(now - stampAt, stamp, 1, 1.45, reduced).Scale)
				else 1
		else
			local p = Easing.progress(now, self._bumpAt, BUMP_TIME)
			view.CountScale.Scale = if p < 1 then Easing.lerp(1.5, 1, Easing.outBack(p, 2.2)) else 1
		end
	end

	stepPrompt(
		self,
		view,
		state,
		respawning,
		t,
		now,
		remaining,
		1 - remaining / total,
		DeathScreenModule.autoRespawnText(info, frame.ServerNow, state, respawning)
	)

	-- Super Jump hint (2026-10-08: on the Deathscreen it slides up after the card)
	local hintIn = Easing.progress(t, HINT_IN, HINT_TIME)
	local hint = view.Hint
	if view.Layout == "Deathscreen" then
		local motion = DeathScreenModule.cardMotion("Hint", t, reduced, view.Motion)
		hint.Visible = motion.Alpha > 0
		if hint.Visible then
			local home = view.HintHome
			hint.Position = UDim2.new(home.X.Scale + motion.X, home.X.Offset, home.Y.Scale + motion.Y, home.Y.Offset)
			view.HintScale.Scale = math.max(0.001, motion.Scale)
			fade(view, hint, 1 - motion.Alpha)
		end
	else
		hint.Visible = hintIn > 0
	end
	if hint.Visible and view.Layout ~= "Deathscreen" then
		view.HintScale.Scale = Easing.lerp(0.94, 1, Easing.outBack(hintIn, 1.6))
		fade(view, hint, 1 - math.clamp(hintIn * 2, 0, 1))
	end
end

function DeathScreenModule.Destroy(self: DeathScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	setShown(self, false)
	local view = self._view
	if view ~= nil then
		if view.Spray ~= nil then
			(view.Spray :: InkSplat.Spray):Destroy() -- (2026-10-09)
		end
		Fade.forget(view.Gui)
		self._view = nil
	end
	self._info = nil
	self._promptShown = false
end

return DeathScreenModule

