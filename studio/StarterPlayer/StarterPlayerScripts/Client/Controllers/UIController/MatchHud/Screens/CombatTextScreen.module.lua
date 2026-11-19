--!strict
--[[
	CombatTextScreen — damage numbers and the points feed over the HUD (designer screen CombatTextScreen). Since
	2026-10-07 (user request) the screen is Figma "Gameplay Polishing" 538:2173; the Group 317 screen it replaced is
	parked as StarterGui.UI.Drafts.CombatTextScreen_Group317.

	  DamageNumbers   style templates (hidden): WhiteHit = a normal body hit, GoldHit = a critical hit
	                  (CombatFeedback.Zone "Head"), RedHit = the hit that splats. One number per enemy, beside it in
	                  the world (its live position through SetLocate, else the hit point; projected every frame).
	                  Every hit on that enemy adds into the number with a pop and gives it that hit's colour; the
	                  splatting hit turns it red: it holds, then shrinks away. A number without a new hit for
	                  NumberHold seconds fades out (the user's reference video 1). Blocked hits show nothing.
	                  (2026-10-28, the user: "Change the hit markers to look like this video, make sure it matches the
	                  same font as what's in the game"; reference/hit_kill_fx, record build/CHANGES.md) The "Ink" look,
	                  when the template has InkHit and DamageNumbers' Look attribute isn't "Classic": every hit draws
	                  in InkHit (red, FredokaOne like the rest of the game, a dark maroon edge and shadow, tilted like
	                  the reference's italics); the number sits left of the enemy's head (InkOffset), pops in bigger
	                  (x0.55 -> 1.35 -> 1), every hit punches it (x1.3; the splat x1.5) while it counts up to the new
	                  total (InkCount); the splatting hit holds InkKillHold, shrinks to InkKillSmall, lingers
	                  InkKillLinger and fades. Ink shards (the reference's red slashes, as ink: DamageNumbers.Spike, a
	                  long teardrop) burst out of the hit point: Shards.Body / Head / Kill = 3 / 4 / 5 of growing
	                  length, flying out and fading in 0.2-0.3 s.
	                  (2026-10-28, second pass, the user: "have it play on the right or left on the players shoulder"
	                  and "Instead of it showing 20, 20, 20 it'll show 20, 40, 60") The Ink number sits beside the
	                  enemy's shoulder (shoulderPlace: the screen-left one like the reference, or DamageNumbers' Side
	                  attribute "Right"; the other side where it would leave the screen), keeps the enemy's running
	                  total for InkHold seconds after the latest hit (a hit while it fades still adds on), and the
	                  shards burst from the enemy's chest (a headshot's from its head).
	                  (2026-10-28, live check) Every Ink spot is in the holder's pixel space: screenPoint takes off
	                  the top-bar inset AbsolutePosition leaves out (before, the numbers and shards drew 58 px low),
	                  and the digits hug the shoulder (alignNumber: right-aligned on the left side).
	                  (2026-11-06, the user: "change the damage indicator to look the exact same way as what is shown
	                  within the video": Fredoka, the video's size, the same pop up, "White = Base Damage like body
	                  shot, Yellow = Critical head shot or anything else, and Red = Death/eliminated"; reference/
	                  damage_numbers) The "Pop" look, the default now (DamageNumbers' Look attribute "Pop"; "Ink" and
	                  "Classic" stay as rollbacks): one plain FredokaOne number per enemy (PopHit, built in code), its
	                  running total written at once (no count-up, no shards), white / yellow / red by the latest hit
	                  (Pop.White / Gold / Red), a faint dark edge. It sits above the enemy's head and to the camera's
	                  right (Pop.Up / Right), sized in the world: its digits are Pop.DigitStuds tall at the enemy (bigger
	                  up close, smaller far, within Pop.MinDigit..MaxDigit), drawn over walls. It pops in at x1.2 (every
	                  later hit x1.15, the eliminating one x1.2) for Pop.PopHold, settles in Pop.PopSettle, stays
	                  Pop.Hold after the latest hit (an eliminated enemy's where it fell) and fades in Pop.Fade, rising
	                  Pop.Rise studs.
	                  (2026-11-06, the user, with Fortnite stacked-damage images: "Change the rotation of the text a
	                  little and have the damage stack on top of one another like the image") Stacked (Pop.Stack, or
	                  DamageNumbers' Stack attribute; false = the running total above): every hit its own number in its
	                  hit's colour, the newest at the enemy's shoulder (Pop.StackUp), the older ones pushed up a slot
	                  along a diagonal (Pop.StepUp / StepRight digit heights, sliding in Pop.SlideTime), Pop.StackMax at
	                  most (the oldest fades out); one timer per stack (Hold after its latest hit); every number turned
	                  Pop.Tilt degrees. This replaces the running total of 2026-10-28 ("20, 40, 60") and the video's.
	                  (2026-11-18, FinalV5; the user: "Change the damage for shooting an enemy to be the same font as everything
	                  within the frame Lucky Guy (Have the animation and color be the same as within the video)"; reference/
	                  gameplay_ui_plan PLAN.md round 3, M20, D26-D28; build reference/gameplay_ui_build/damage) The "Video" look: ONE
	                  running total per enemy in Luckiest Guy (VideoHit, built in code at the first one), at the Pop look's spot and
	                  world size (Pop.Place, DigitStuds, MinDigit..MaxDigit), upright, never stacked. Its colour follows the latest
	                  hit: a body hit pink, a headshot cream -> yellow (Video.Body / Head: a fill that ages Light -> Aged, a deeper
	                  Edge lower-left through a UIGradient, a dark Outline). Each hit writes the new total at once and pops it x1 ->
	                  Peak -> x1 about the digits' bottom-left corner while the fill flashes white; with no new hit it settles to
	                  Video.Small as the fill deepens; it holds Video.Hold after the latest hit, then fades (Video.Fade). The splat
	                  pins it where the enemy fell, in its hit colour (no red). Hits within Pop.MergeWindow (a shotgun's pellets) are
	                  one hit: one pop, cream if a headshot was in it. The switch: DamageNumbers' Look "Video" always; by itself
	                  (Look "Pop" or none) while the GameplayHUDScreen beside this screen has a VideoHuds Version (FinalV5), unless
	                  DamageNumbers' AutoVideo is false (the rollback that keeps Pop on FinalV5). "Pop", "Ink" and "Classic" are
	                  unchanged.
	                  (2026-11-18, NewInkShot Settings: DAMAGE MARKER TYPE; reference/settings_newinkshot/build/systems) the
	                  player's pick (SettingsController.Readers): Stacked (the default) = the numbers above, exactly as
	                  the template's Look / Stack give them; Static = one running total per enemy whatever Stack says
	                  (the Video look already is one); Off = no damage numbers (OnHit draws nothing).
	  PointsFeed      the coins a splat by the viewer earns (Shared/Modes/KillRewards: what the match payout adds):
	                  KillRow "+5p  Eliminated <name>" on the slime splash, BonusRow1-2 "+3p Headshot" / "+5p
	                  Dominating!" when earned. (2026-10-08, the user's reference video 3) The line decodes left to
	                  right as the splash wipes in (white letters, a few dark flickering ones ahead of them), the
	                  number flashes yellow and pops, the bonus rows pop in one after another and decode too, and
	                  the top number counts up to the total from the start; it holds and fades. A new splat starts
	                  it over. A label never reaches past the MaxRight attribute (its row's, else the feed's; feed widths
	                  from the feed's left edge; its text scales down instead), so a long name can't run into
	                  Settings, the gun list or off screen. (2026-10-08) An assist by the viewer shows
	                  "+3p  Assisting" on the KillRow (KillRewards.forAssist), no bonus rows, same animation.
	(2026-10-11, user request: animate the "+5p" list frame, plan reference/points_feed_motion/PLAN.md) The feed's
	motion is now an ink splat at 1x (FeedTimeScale), unless PointsFeed's Motion attribute is "Classic" (the
	2026-10-08 motion above, kept as the rollback):
	  in      the number stamps (x1.6 -> 1) and flashes, the splash shoots out to the right from behind it (a
	          UIGradient wipe uncovers it: never squeezed) and lands with one squash, droplets fly off its tip, the
	          name decodes as before, the bonus rows slide in one by one while they decode, the number counts up.
	  combo   a splat while it shows: the line punches, the new name decodes, the number keeps counting (a running
	          total), the old rows slide out bottom first and the new ones slide in; an assist slides "+3p Assisting"
	          in on top and pushes the rows down a slot. The hold restarts at every event.
	  hold    0.9 s after the latest event the splash dims to 60 %.
	  out     FeedSplatHold (2.4 s) after the latest event the rows slide out bottom first, then the text fades
	          and the splash dries (InkSplat.dry).
	  Reduced motion: no slides, stamps, squash or droplets; the exit is a 0.12 s fade.
	  E1: KillRow.Ink (a white splash) + KillRow.Shine are shown, tinted with the victim's ink, when OnKill /
	  OnAssist get an ink colour; otherwise the authored orange Art. E2: frame.Zoomed dims the feed to
	  FeedZoomAlpha. E3: names longer than FeedNameMax letters end in "...". Touch: frame.Device "Touch" moves the
	  feed to its TouchPosition attribute (today's spot; the PC spot would cover the grenade button on phones).
	  Rows are a pool: BonusRow1, BonusRow2 and two runtime copies (FeedRow3/4) placed on BonusRow1/2's slots.
	The authored parts are templates; numbers are pooled copies under DamageNumbers (placed in pixels).
	  CombatTextScreen.new(gui)   :SetLocate(fn?)   :OnHit(victimId?, damage, zone?, world?, blocked, killed, now)
	  :OnKill(victimId, victimName, reward, now, ink?)   :OnAssist(victimId, reward, now, ink?)   :Step(frame)
	  :Reset()   :Inspect()
	(2026-10-16, GameplayHUDNew D12: reference/gameplay_hud_new/PLAN.md §7 "Coins feed") :SetPointsFeedEnabled(enabled):
	the new HUD's own coin feed shows the coins, so MatchHud turns the "+5p" feed off while that HUD is bound (on by
	default): OnKill / OnAssist then draw nothing in PointsFeed (a feed showing goes at once); the damage numbers stay.
	Rollback without code: this module's attribute PointsFeedOnHudNew = true keeps the feed on whatever MatchHud asks.
]]

local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")

local KillRewards = require(game:GetService("ReplicatedStorage").Shared.Modes.KillRewards)
local Format = require(script.Parent.Parent.Parent.ViewModels.Format)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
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

-- (2026-10-11) Device "Touch" = the touch layout (feed at its TouchPosition); Zoomed = the viewer aims (E2)
export type FrameInfo = { Dt: number, Now: number, Camera: Camera?, Device: string?, Zoomed: boolean? }

type Style = "White" | "Gold" | "Red" | "Ink" | "Pop" | "Video"

type StyleInfo = {
	Template: GuiObject,
	Color: Color3,
	Gradient: UIGradient?,
	Width: number, -- the template's width (scale of DamageNumbers) per character of its text
}

type Number = {
	Frame: GuiObject,
	Text: TextLabel?,
	Scale: UIScale,
	Faders: { { Instance: Instance, Property: string, Base: number } },
	Height: UDim, -- the template's height
	VictimId: number?,
	World: Vector3?,
	Total: number,
	Style: Style,
	Born: number,
	LastHit: number,
	PunchAt: number,
	Killed: boolean,
	KilledAt: number,
	Offset: Vector2,
	Active: boolean,
	-- (2026-10-28, Ink look) the count up to Total: what is written, and where the running count started
	Shown: number,
	CountFrom: number,
	CountAt: number,
	Side: string, -- (2026-10-28, second pass) the shoulder it sits beside: "Left" / "Right"
	Chest: Vector3?, -- (second pass) where the enemy's chest was last seen: the number stays there once its puppet goes
	Align: Enum.TextXAlignment, -- (2026-10-28, live check) the template's label alignment (Classic keeps it)
	-- (2026-11-06) the Pop look: a PopHit copy, its colour ("White" / "Gold" / "Red"), the size its pop starts at,
	-- and what it drew last (the pop, the digits' height in px at 1080p)
	Pop: boolean,
	Tone: string,
	PopPeak: number,
	PopScale: number,
	PopDigit: number,
	-- (2026-11-06, stacking) its slot in the enemy's stack (0 = the newest), sliding between slots, its sideways jitter
	-- (digit heights) and when a full stack pushed it out
	SlotTarget: number,
	SlotFrom: number,
	SlotAt: number,
	PopJitter: number,
	DropAt: number?,
	-- (2026-11-18) the Video look: a VideoHit copy, its colour family ("Body" / "Head": the latest hit's), when its latest
	-- pop started, the fill / edge / outline colours it drew last, its fill gradient and outline label, and what Step
	-- drew (for Inspect)
	Video: boolean,
	Kind: string,
	VideoAt: number,
	Fill: Color3?,
	Edge: Color3?,
	LineColor: Color3?,
	Gradient: UIGradient?,
	Outline: TextLabel?,
	VideoWhite: number,
	VideoAge: number,
	VideoAlpha: number,
}

-- (2026-10-28, Ink look) one ink shard of a hit marker
type Shard = {
	Image: ImageLabel,
	World: Vector3?, -- the hit point (nil: the screen's centre)
	Angle: number, -- degrees: the way it flies
	Length: number, -- design px at 1080p
	Born: number,
	Life: number,
	Kind: string,
	Base: number, -- the template's ImageTransparency
	Active: boolean,
}

type Fader = { Instance: Instance, Property: string, Base: number }

type FeedRow = {
	Row: GuiObject,
	Home: UDim2,
	Points: Instance?,
	Label: Instance?,
	LabelHome: UDim2?,
	LabelText: string,
	Faders: { Fader },
	-- (2026-10-08) the decoding label: its plain text, split in graphemes, how many are drawn, and its widest box
	Text: string,
	Graphemes: { string },
	Drawn: string, -- what the label shows now ("" = not written yet)
	MaxWidth: number?, -- the label's widest box (its parent's widths): its right edge at the feed's MaxRight
	PointsColor: Color3?, -- the number's authored colour (it flashes yellow)
	Popped: boolean, -- this row's pop played (bonus rows pop as they come in)
}

-- (2026-10-11) one line of the splat motion's list (plan seconds = real seconds / FeedTimeScale)
type SplatRow = {
	Label: string,
	Amount: number,
	EnterAt: number,
	Slot: number, -- 0 = BonusRow1's slot, 1 = BonusRow2's, 2 = below them (pushed out)
	SlotFrom: number,
	MoveAt: number?,
	LeaveAt: number?,
	LeaveFor: number,
	LeaveSlide: number, -- feed widths it slides right while it leaves
	Inst: FeedRow?, -- the pooled row that draws it
}

type Splat = {
	FirstAt: number,
	LastAt: number,
	Running: number, -- every coin since the feed came in
	Seg: { At: number, From: number, To: number, Dur: number }, -- the count running now
	FlashAt: number,
	NumPunchAt: number?,
	LinePunch: { At: number, Peak: number }?,
	Shoot: { At: number, From: number, Squash: boolean },
	Undim: { At: number, From: number }?,
	Headline: { Text: string, At: number, Assist: boolean },
	Ink: Color3?,
	Rows: { SplatRow },
	Bursts: { { At: number, Kind: string, Done: boolean } },
	Exiting: boolean,
	K: number?, -- when the kill line starts to leave
}

type Feed = {
	Root: GuiObject,
	Kill: FeedRow?,
	Art: GuiObject?,
	ArtHome: { Position: UDim2, Size: UDim2 }?,
	ArtWidth: number, -- this splat's splash width (KillRow units): the authored one, longer for a long name
	Line: GuiObject?,
	LineScale: UIScale?,
	LineWidth: number, -- Line's width in KillRow units
	Bonus: { FeedRow },
	Active: boolean,
	StartedAt: number,
	From: number,
	Total: number,
	BonusCount: number,
	VictimId: number?,
	Name: string,
	Shown: number?, -- the top number currently written
	-- (2026-10-11) the ink-splat motion
	Motion: string, -- "Splat" | "Classic" (this feed's run)
	Home: UDim2, -- PointsFeed's authored position (PC and controller)
	TouchPosition: UDim2?,
	Touch: boolean,
	Zoom: number, -- 1 .. FeedZoomAlpha (E2)
	KillHome: UDim2?,
	KillScale: UIScale?,
	Ink: ImageLabel?,
	Shine: ImageLabel?,
	Images: { ImageLabel }, -- Art, Ink, Shine: drawn alike
	Wipes: { UIGradient },
	TextFaders: { Fader }, -- the kill line's words
	Slots: { { Left: number, Y: number } },
	Pool: { FeedRow },
	Used: { [FeedRow]: boolean },
	Splat: Splat?,
}

type Fields = {
	_gui: ScreenGui,
	_root: GuiObject,
	_holder: GuiObject?, -- DamageNumbers
	_styles: { [Style]: StyleInfo },
	_numbers: { Number },
	_feed: Feed?,
	_locate: ((combatantId: number) -> Vector3?)?,
	_jitter: Random,
	_now: number,
	_hits: number,
	_kills: number,
	_assists: number,
	_spray: InkSplat.Spray?, -- (2026-10-11) the feed's droplets, on a layer made at the first spray
	_feedEnabled: boolean, -- (2026-10-16) SetPointsFeedEnabled (the module's PointsFeedOnHudNew attribute overrides false)
	_feedSkipped: number, -- splats / assists the switched-off feed didn't draw
	_spike: ImageLabel?, -- (2026-10-28) the Ink look's shard picture (DamageNumbers.Spike)
	_shards: { Shard },
	_shardLast: string?,
	_shardFrom: string?, -- (2026-10-28, second pass) "Chest" / "Head" / "Hit" (the hit point: no live position)
	_popTemplate: GuiObject?, -- (2026-11-06) the Pop look's number (built in code under DamageNumbers)
	_videoTemplate: GuiObject?, -- (2026-11-18) the Video look's number (built in code under DamageNumbers at its first use)
	_destroyed: boolean?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy ran
}

local CombatTextScreen = {}
CombatTextScreen.__index = CombatTextScreen

export type CombatTextScreen = typeof(setmetatable({} :: Fields, CombatTextScreen))

CombatTextScreen.NumberPool = 8
CombatTextScreen.NumberHold = 1.0 -- s without a new hit before a number fades
CombatTextScreen.NumberFade = 0.3
CombatTextScreen.KillHold = 0.8 -- s the red number holds before it shrinks away
CombatTextScreen.KillOut = 0.25
CombatTextScreen.FeedHold = 3.4 -- s the points feed stays (from its start)
CombatTextScreen.FeedFade = 0.35
-- (2026-10-08, the user's reference video 3) the entrance
CombatTextScreen.FeedReveal = 0.2 -- s the kill line takes to decode, left to right (the splash wipes in with it)
CombatTextScreen.FeedRowStart = 0.1 -- s before the first bonus row pops in
CombatTextScreen.FeedRowGap = 0.045 -- s between the bonus rows
CombatTextScreen.FeedRowReveal = 0.12 -- s a bonus row takes to decode
CombatTextScreen.FeedCount = 0.6 -- s the top number counts up (from the start)
CombatTextScreen.FeedMaxRight = 1.2 -- default for the feed's MaxRight attribute (feed widths from its left edge)
local REVEAL_DARK = 3 -- letters ahead of the white ones, still dark (decoding)
local DARK_INKS = { Color3.fromRGB(10, 7, 18), Color3.fromRGB(64, 58, 92) } -- they flicker between these
local FLASH_COLOR = Color3.fromRGB(255, 226, 64) -- the number's flash as the line comes in
local FLASH_TIME = 0.18
-- (2026-10-11, reference/points_feed_motion/PLAN.md) the ink-splat motion; times are plan seconds at 1x
CombatTextScreen.FeedMotion = "Splat" -- PointsFeed's Motion attribute wins; "Classic" = the 2026-10-08 motion
CombatTextScreen.FeedTimeScale = 1 -- 4 = the 1/4 speed of the death screen and respawn wipe
CombatTextScreen.FeedSplatHold = 2.4 -- s after the latest event before it leaves
CombatTextScreen.FeedDimAt = 0.9 -- s after the latest event the splash dims ...
CombatTextScreen.FeedDimFor = 0.3
CombatTextScreen.FeedDim = 0.6 -- ... to this strength
CombatTextScreen.FeedComboCount = 0.45 -- s a combo's count takes
CombatTextScreen.FeedNameMax = 16 -- letters of a name before it ends in "..." (E3)
CombatTextScreen.FeedZoomAlpha = 0.35 -- the feed's strength while the viewer aims (E2)
CombatTextScreen.FeedDroplets = 6 -- off a first splash (High graphics; InkSplat.dropletCount)
local LABEL_DELAY = 0.02
local SHOOT = 0.14 -- the splash's wipe
local ROW_IN, ROW_FADE, ROW_SLIDE = 0.16, 0.06, 18 / 478 -- slide (feed widths: 18 design px of the 1x feed)
local ROW_PUSH = 0.18 -- a row moving down a slot
local OUT_GAP, OUT_ROW, OUT_SLIDE = 0.04, 0.14, 16 / 478
local COMBO_GAP, COMBO_OUT, COMBO_SLIDE = 0.03, 0.12, 14 / 478
local TEXT_OUT, DRY_DELAY = 0.08, 0.02
local REDUCED_OUT = 0.12
local SETTLED = 0.86 -- the count's punch and the droplets are over
local ZOOM_RATE = 1 / 0.12
local ART_INK = Color3.fromRGB(255, 138, 20) -- the authored splash's orange (droplets without a victim ink)
local STAMP = InkSplat.Presets.Stamp
CombatTextScreen.HeadLift = 2.6 -- studs above the enemy's position: its head
local NUMBER_OFFSET = Vector2.new(46, -16) -- px at 1080p: right of the head, like the reference
local STYLE_TEMPLATES: { [Style]: string } = { White = "WhiteHit", Gold = "GoldHit", Red = "RedHit", Ink = "InkHit" }
-- (2026-10-28) the Ink look (reference video 2)
CombatTextScreen.InkOffset = Vector2.new(-34, 6) -- px at 1080p: the number's right edge this far left of the hit point (no live position)
CombatTextScreen.InkCount = 0.08 -- s the number counts up to a new total
CombatTextScreen.InkKillHold = 0.35 -- s the splatted enemy's number holds ...
CombatTextScreen.InkKillShrink = 0.1 -- ... shrinks ...
CombatTextScreen.InkKillSmall = 0.6 -- ... to this size ...
CombatTextScreen.InkKillLinger = 0.45 -- ... lingers ...
CombatTextScreen.InkKillOut = 0.15 -- ... and fades
-- (2026-10-28, second pass) beside the shoulder, and the running total
CombatTextScreen.InkHold = 2.0 -- s an enemy's number keeps its running total after the latest hit, then fades (NumberFade)
CombatTextScreen.ShoulderLift = 0.6 -- studs above the puppet's Chest attachment: the top of the shoulders (a kid puppet: arm top 0.38, torso top 0.71)
CombatTextScreen.ShoulderOut = 1.2 -- studs out from the body's middle, along the camera's right: the upper arm's outer edge (a kid puppet: 1.05-1.32)
CombatTextScreen.InkGap = 4 -- px at 1080p between the shoulder and the number's edge
CombatTextScreen.HeadCentre = 1.1 -- studs above the Chest attachment: the head's centre (a kid puppet: 1.10), where a headshot's shards burst
CombatTextScreen.ShardPool = 24
CombatTextScreen.Shards = table.freeze({
	Body = table.freeze({ Count = 3, Length = { 30, 36 }, Life = 0.2 }),
	Head = table.freeze({ Count = 4, Length = { 40, 48 }, Life = 0.24 }),
	Kill = table.freeze({ Count = 5, Length = { 60, 74 }, Life = 0.3 }),
})
local SHARD_START = 7 -- design px from the hit point where a shard's point starts
local SHARD_TRAVEL = 0.55 -- of its length it flies out ...
local SHARD_OUT = 0.12 -- ... in this many s
local SHARD_FADE = 0.1 -- s it fades at the end of its life
local SHARD_ASPECT = 40 / 128 -- the spike picture's height / width
-- (2026-11-06, the user's reference video 4; reference/damage_numbers, measured frame by frame) the Pop look
CombatTextScreen.Pop = {
	White = Color3.fromRGB(229, 229, 229), -- a body hit (the video's #E5E5E5)
	Gold = Color3.fromRGB(253, 192, 42), -- a critical hit: a headshot (the video's #FDC02A)
	Red = Color3.fromRGB(255, 59, 59), -- the hit that eliminates (the user's pick: the video keeps those white)
	Stroke = Color3.new(0, 0, 0), -- the faint dark edge round the digits
	StrokeTransparency = 0.75, -- the video's edge is only ~10 % darker than what's behind it
	StrokePerSize = 0.02, -- the edge's thickness per px of text size
	DigitStuds = 1.5, -- the digits' height in the world at the enemy (the video: 0.95-1.0; 2026-11-07, the user: "Make the
	-- text a little bit bigger so a player can see it easier": x1.3, then "still a little small ... match the same size"
	-- as the video: x1.5, ~38 px at 1080p 25 studs off in first person, the video's mid-range size)
	DigitRatio = 0.63, -- FredokaOne's digit height / TextSize in Roblox (measured live: 63 px at TextSize 100; TextSize is the line height, 1.21 em)
	MinDigit = 30, -- px at 1080p the digits never go under, far away (the video's far numbers: 26-31 px) ...
	MaxDigit = 74, -- ... nor over, right up close (the video's biggest: 74 px; 150 let a close stack run off the screen)
	Right = 1.8, -- studs to the camera's right of the enemy's head centre ...
	Up = 1.5, -- ... and above it (the video: 1.1-2.5 right, 0.9-1.7 up)
	-- (2026-11-07, the user: "change the position of the damage to be show right above the players/enemies shoulder")
	-- "Shoulder": the (newest) number's bottom-left corner sits ShoulderGap studs above the top of the enemy's
	-- screen-right shoulder (CombatTextScreen.ShoulderLift above its Chest), ShoulderIn studs out from its middle (clear
	-- of the head, so it never covers a headshot); "AboveRight" = the spot above (Right / Up, StackUp when stacked)
	Place = "Shoulder",
	ShoulderIn = 0.6,
	ShoulderGap = 0.1,
	FadeIn = 0.05, -- s the first hit's number takes to show fully
	First = 1.2, -- the pop's size: the first hit (the video: x1.20) ...
	Hit = 1.15, -- ... a later hit (x1.12-1.15) ...
	Kill = 1.2, -- ... the eliminating hit
	PopHold = 0.09, -- s the pop stays big ...
	PopSettle = 0.07, -- ... and takes to settle (the video: big for ~0.1 s, settled by ~0.18 s)
	Hold = 2.4, -- s a number stays after the latest hit (the video: ~2.4 s, an eliminated enemy's too) ...
	Fade = 0.3, -- ... then fades out in (the video: ~0.3 s) ...
	Rise = 1, -- ... rising this many studs
	-- (2026-11-06, stacking: the user's Fortnite images) every hit its own number; DamageNumbers' Stack attribute wins
	Stack = true, -- false = one running total per enemy (the video)
	StackMax = 3, -- numbers in one enemy's stack (another: the oldest fades out in DropFade; 2026-11-07, the user: "limited
	-- to 3 or 4 ... Right now it goes on infinity, and it over boards the players screen": 5 -> 3)
	MergeWindow = 0.06, -- s: hits on one enemy this close together (a shotgun's pellets) add into one number
	StackUp = -0.6, -- studs above the head centre the newest number sits (the shoulder, like the image) ...
	StepUp = 1.15, -- ... each older one this many digit heights higher (2026-11-07: 1.35 -> 1.15, a tighter column) ...
	StepRight = 0.55, -- ... and this many to the right (the image's diagonal)
	Jitter = 0.08, -- digit heights a number may sit off that line, left or right
	SlideTime = 0.08, -- s a number takes to move up a slot
	DropFade = 0.12,
	Tilt = -8, -- degrees each number is turned (counter-clockwise: rising to the right along the stack)
	Pool = 24, -- Pop numbers at most at once (every enemy's stack)
}
local POP_BASE = 100 -- the Pop number's TextSize: its HudPop UIScale sizes it (TextSize stops at 100)
local POP_PAD = 6 -- px at POP_BASE either side of the digits: room for the edge
-- (2026-11-18, FinalV5 round 3: the user's reference video measured frame by frame, 2:01.4-2:35; reference/gameplay_ui_plan
-- PLAN.md "Round 3" point 3, M20, D26-D28; build reference/gameplay_ui_build/damage) the Video look. Where it sits and how
-- big (Pop.Place / ShoulderIn / ShoulderGap / Right / Up, Pop.DigitStuds / MinDigit / MaxDigit) and the merge window
-- (Pop.MergeWindow) are the Pop look's
CombatTextScreen.Video = {
	Font = "rbxasset://fonts/families/LuckiestGuy.json",
	-- LuckiestGuy in Roblox, measured 2026-11-18 at TextSize 100: a digit 71-75 px tall (FredokaOne's 61-62 in the same
	-- capture), the row from 4.4 px above the line's top to 71.6 px below it; TextSize is this face's hhea line (1 em).
	-- DigitRatio = a total's digit height / TextSize (2-3 digits span 0.72-0.75); DigitBottom = their bottom below the
	-- line's top, per TextSize
	DigitRatio = 0.73,
	DigitBottom = 0.71,
	-- the colours (the video: body hits pink, headshots cream -> yellow; PLAN.md round 3): the fill (Light, aging to
	-- Aged), the deeper Edge lower-left, the Outline
	Body = {
		Light = Color3.fromHex("#FFDCEB"),
		Aged = Color3.fromHex("#F25A8A"),
		Edge = Color3.fromHex("#D8336A"),
		Outline = Color3.fromHex("#3A1519"),
	},
	Head = {
		Light = Color3.fromHex("#FFF8E0"),
		Aged = Color3.fromHex("#F7E07A"),
		Edge = Color3.fromHex("#E8B83A"),
		Outline = Color3.fromHex("#3A2A14"),
	},
	Rotation = 135, -- the fill's UIGradient runs from the top-right to the lower-left (the plan's CSS 225deg)
	EdgeFrom = 0.42, -- the fill keeps its colour to here, then deepens to the Edge
	EdgeFlash = 0.6, -- the share of the white flash the Edge takes
	StrokePerDigit = 0.08, -- the Outline's thickness per px of digit height (3 px on a 38 px total)
	-- a hit: the new total at once; x1 -> Peak in PopUp (Quad Out), back to x1 in PopBack (Quad Out), about the digits'
	-- bottom-left corner; the fill white for White s, back in WhiteOut (Quad Out)
	Peak = 1.25,
	PopUp = 0.03,
	PopBack = 0.12,
	White = 0.05,
	WhiteOut = 0.08,
	-- no new hit: from SettleAt it shrinks to Small in Settle (Quad Out); from AgeAt the fill moves to Aged in Age (Linear)
	SettleAt = 0.15,
	Settle = 0.25,
	Small = 0.65,
	AgeAt = 0.12,
	Age = 0.35,
	-- its life: Hold s after the latest hit (an eliminated enemy's where it fell), then Fade (Quad Out)
	Hold = 1.5,
	Fade = 0.2,
	Pool = 12, -- Video numbers at most at once (one per enemy)
}
-- (2026-11-18) the GameplayHUDScreen Versions that bring the Video look by themselves (lookOf)
CombatTextScreen.VideoHuds = { FinalV5 = true } :: { [string]: boolean }
local WHITE = Color3.new(1, 1, 1)

-- Width of a one-line FredokaOne text (any unit; only ratios are used). (2026-11-18) `font`: another face (the Video
-- look's LuckiestGuy); px at TextSize 100 = POP_BASE.
local function textWidth(text: string, font: Enum.Font?): number
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, font or Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	return if ok and bounds.X > 0 then bounds.X else math.max(#text, 1) * 55
end

local function fadersOf(root: Instance): { Fader }
	local list: { Fader } = {}
	local function add(item: Instance)
		if item:IsA("TextLabel") then
			table.insert(list, { Instance = item, Property = "TextTransparency", Base = item.TextTransparency })
		elseif item:IsA("ImageLabel") then
			table.insert(list, { Instance = item, Property = "ImageTransparency", Base = item.ImageTransparency })
		elseif item:IsA("UIStroke") then
			table.insert(list, { Instance = item, Property = "Transparency", Base = item.Transparency })
		end
	end
	add(root)
	for _, item in root:GetDescendants() do
		add(item)
	end
	return list
end

-- 0 = as authored, 1 = gone.
local function fade(faders: { Fader }, amount: number)
	local k = math.clamp(amount, 0, 1)
	for _, fader in faders do
		(fader.Instance :: any)[fader.Property] = fader.Base + (1 - fader.Base) * k
	end
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function escapeRich(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function graphemesOf(text: string): { string }
	local list: { string } = {}
	for first, last in utf8.graphemes(text) do
		table.insert(list, string.sub(text, first, last))
	end
	return list
end

-- `node`'s left edge and width in `root` widths (scale sizes; anchors honoured).
local function spanIn(root: Instance, node: Instance): (number, number)
	local chain: { GuiObject } = {}
	local current: Instance? = node
	while current ~= nil and current ~= root do
		if current:IsA("GuiObject") then
			table.insert(chain, 1, current)
		end
		current = current.Parent
	end
	local left, width = 0, 1
	for _, item in chain do
		local w = item.Size.X.Scale * width
		left += item.Position.X.Scale * width - w * item.AnchorPoint.X
		width = w
	end
	return left, width
end

--[[
	(2026-10-08, the user's reference video 3) Draws a row's label decoding: `shown` letters in their authored white,
	the next REVEAL_DARK dark (flickering with `tick`), the rest not drawn. The whole text stays laid out (only
	MaxVisibleGraphemes changes), so the scaled text keeps its size while it decodes. `shown` >= the length = done.
]]
local function drawLabel(row: FeedRow, shown: number, tick: number)
	local label = row.Label
	if label == nil then
		return
	end
	local count = #row.Graphemes
	local done = shown >= count
	local key = if done then "done" else string.format("%d|%d", shown, tick % 2)
	if key == row.Drawn then
		return
	end
	row.Drawn = key
	local visible = if done then -1 else math.min(shown + REVEAL_DARK, count)
	local plain = escapeRich(row.Text)
	for _, child in label:GetChildren() do
		if not child:IsA("TextLabel") then
			continue
		end
		child.RichText = true
		if child.Name == "Text" and not done then
			local parts = table.create(count)
			for index, grapheme in row.Graphemes do
				local text = escapeRich(grapheme)
				if index > shown and index <= shown + REVEAL_DARK then
					local ink = DARK_INKS[((index + tick) % 2) + 1]
					text = string.format('<font color="#%s">%s</font>', ink:ToHex(), text)
				end
				parts[index] = text
			end
			child.Text = table.concat(parts)
		else
			child.Text = plain
		end
		child.MaxVisibleGraphemes = visible
	end
end

-- Sets a row's label text (plain; drawn hidden until it decodes).
local function setRowText(row: FeedRow, text: string)
	row.Text = text
	row.Graphemes = graphemesOf(text)
	row.Drawn = ""
	drawLabel(row, 0, 0)
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

local function feedRow(row: GuiObject?): FeedRow?
	if row == nil then
		return nil
	end
	local points = Ui.find(row, "Points") or Ui.find(row, "Line.Points")
	local label = Ui.gui(row, "Label") or Ui.gui(row, "Line.Label")
	local text = Ui.getText(label)
	local pointsText = Ui.textLabel(points)
	-- (2026-10-08) the label's widest box: its right edge at the feed's MaxRight (feed widths from its left edge)
	local maxWidth: number? = nil
	local feedRoot = row.Parent
	if label ~= nil and feedRoot ~= nil and label.Parent ~= nil then
		-- a row's own MaxRight (a row level with something on the right) wins over the feed's
		local maxRight = row:GetAttribute("MaxRight") or feedRoot:GetAttribute("MaxRight")
		local limit = if type(maxRight) == "number" then maxRight else CombatTextScreen.FeedMaxRight
		local parentLeft, parentWidth = spanIn(feedRoot, label.Parent :: Instance)
		local labelLeft = label.Position.X.Scale - label.Size.X.Scale * label.AnchorPoint.X
		if parentWidth > 0 then
			maxWidth = math.max(label.Size.X.Scale, (limit - parentLeft) / parentWidth - labelLeft)
		end
	end
	return {
		Row = row,
		Home = row.Position,
		Points = points,
		Label = label,
		LabelHome = if label ~= nil then label.Size else nil,
		LabelText = text,
		Faders = fadersOf(row),
		Text = text,
		Graphemes = graphemesOf(text),
		Drawn = "",
		MaxWidth = maxWidth,
		PointsColor = if pointsText ~= nil then pointsText.TextColor3 else nil,
		Popped = false,
	}
end

-- (2026-11-06) the Pop look's number, built in code (hidden; numbers are copies of it): a plain FredokaOne label with a
-- faint dark edge, centred on its spot, sized by its HudPop UIScale
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) RUNTIME marks everything this binder makes on the screen
-- (Destroy removes them); ownScale is Ui.scaleOf that marks a scale it had to add
local RUNTIME = "CombatTextRuntime"
local function mark(instance: any): any
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function ownScale(object: Instance, name: string): UIScale
	local had = object:FindFirstChild(name)
	local scale = Ui.scaleOf(object, name)
	if had == nil then
		mark(scale)
	end
	return scale
end

local function popTemplate(holder: GuiObject, zIndex: number): GuiObject
	local existing = holder:FindFirstChild("PopHit")
	if existing ~= nil and existing:IsA("GuiObject") then
		existing.Visible = false
		return existing
	end
	local pop = CombatTextScreen.Pop
	local frame = Instance.new("Frame")
	frame.Name = "PopHit"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(POP_BASE * 1.3, POP_BASE * 1.25)
	frame.ZIndex = zIndex
	frame.Visible = false
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.TextSize = POP_BASE
	label.TextColor3 = pop.White
	label.Text = "0"
	label.AutoLocalize = false
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.ZIndex = zIndex
	label.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = pop.Stroke
	stroke.Transparency = pop.StrokeTransparency
	stroke.Thickness = POP_BASE * pop.StrokePerSize
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Name = "HudPop"
	scale.Parent = frame
	mark(frame)
	frame.Parent = holder
	return frame
end

-- (2026-11-18) the Video look's number, built in code at its first use (hidden; numbers are copies of it): the text's
-- line box at POP_BASE (TextSize 100) as wide as the digits. "Outline" = the digits' dark outline (a UIStroke round
-- invisible text: a stroke on the fill's own label would take the fill's gradient), "Text" over it = the fill (white
-- text through the UIGradient "Fill"); its HudPop UIScale sizes both (the outline too)
local function videoTemplate(holder: GuiObject, zIndex: number): GuiObject
	local existing = holder:FindFirstChild("VideoHit")
	if existing ~= nil and existing:IsA("GuiObject") then
		existing.Visible = false
		return existing
	end
	local video = CombatTextScreen.Video
	local frame = Instance.new("Frame")
	frame.Name = "VideoHit"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(POP_BASE, POP_BASE)
	frame.ZIndex = zIndex
	frame.Visible = false
	local function label(name: string, z: number): TextLabel
		local text = Instance.new("TextLabel")
		text.Name = name
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5)
		text.Size = UDim2.fromScale(1, 1)
		text.FontFace = Font.new(video.Font)
		text.TextSize = POP_BASE
		text.Text = "0"
		text.AutoLocalize = false
		text.TextXAlignment = Enum.TextXAlignment.Center
		text.TextYAlignment = Enum.TextYAlignment.Center
		text.ZIndex = z
		text.Parent = frame
		return text
	end
	local outline = label("Outline", zIndex)
	outline.TextColor3 = video.Body.Outline
	outline.TextTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = video.Body.Outline
	stroke.Thickness = video.StrokePerDigit * video.DigitRatio * POP_BASE
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = outline
	local text = label("Text", zIndex + 1)
	text.TextColor3 = WHITE
	local fill = Instance.new("UIGradient")
	fill.Name = "Fill"
	fill.Rotation = video.Rotation
	fill.Color = ColorSequence.new(video.Body.Light, video.Body.Edge)
	fill.Parent = text
	local scale = Instance.new("UIScale")
	scale.Name = "HudPop"
	scale.Parent = frame
	mark(frame)
	frame.Parent = holder
	return frame
end

function CombatTextScreen.new(gui: ScreenGui): CombatTextScreen
	local root = Ui.gui(gui, "Screen") or (Instance.new("Frame") :: GuiObject)
	local holder = Ui.gui(root, "DamageNumbers")
	local styles: { [Style]: StyleInfo } = {}
	for style, name in STYLE_TEMPLATES do
		local template = Ui.gui(holder, name)
		if template ~= nil then
			template.Visible = false
			local text = Ui.textLabel(template)
			local authored = Ui.getText(template)
			styles[style :: Style] = {
				Template = template,
				Color = if text ~= nil then text.TextColor3 else Color3.new(1, 1, 1),
				Gradient = if text ~= nil then text:FindFirstChildOfClass("UIGradient") else nil,
				Width = template.Size.X.Scale / math.max(#authored, 1),
			}
		end
	end
	-- a screen with only some styles: the others borrow one
	local fallback = styles.White or styles.Gold or styles.Red
	if fallback ~= nil then
		styles.White = styles.White or fallback
		styles.Gold = styles.Gold or styles.White
		styles.Red = styles.Red or styles.White
	end
	-- (2026-10-28) the Ink look's shard picture (hidden template)
	local spikeNode = if holder ~= nil then holder:FindFirstChild("Spike") else nil
	local spike = if spikeNode ~= nil and spikeNode:IsA("ImageLabel") then spikeNode else nil
	if spike ~= nil then
		spike.Visible = false
	end
	local self = setmetatable({
		_gui = gui,
		_root = root,
		_holder = holder,
		_styles = styles,
		_numbers = {},
		_feed = nil,
		_locate = nil,
		_jitter = Random.new(34),
		_now = 0,
		_hits = 0,
		_kills = 0,
		_assists = 0,
		_feedEnabled = true,
		_feedSkipped = 0,
		_spike = spike,
		_shards = {},
		_shardLast = nil,
		_shardFrom = nil,
		_popTemplate = if holder ~= nil
			then popTemplate(holder, if styles.White ~= nil then styles.White.Template.ZIndex else 1)
			else nil,
		_videoTemplate = nil, -- (2026-11-18) built at the Video look's first number
	} :: Fields, CombatTextScreen)

	local feedRoot = Ui.gui(root, "PointsFeed")
	if feedRoot ~= nil then
		local killRow = Ui.gui(feedRoot, "KillRow")
		local art = Ui.gui(killRow, "Art")
		local line = Ui.gui(killRow, "Line")
		local bonus: { FeedRow } = {}
		for index = 1, 4 do
			local row = feedRow(Ui.gui(feedRoot, "BonusRow" .. index))
			if row ~= nil then
				table.insert(bonus, row)
			end
		end
		self._feed = {
			Root = feedRoot,
			Kill = feedRow(killRow),
			Art = art,
			ArtHome = if art ~= nil then { Position = art.Position, Size = art.Size } else nil,
			ArtWidth = if art ~= nil then art.Size.X.Scale else 0,
			Line = line,
			LineScale = nil, -- (2026-10-08) no slam: the line decodes in place (reference video 3)
			LineWidth = if line ~= nil then line.Size.X.Scale else 1,
			Bonus = bonus,
			Active = false,
			StartedAt = -math.huge,
			From = 0,
			Total = 0,
			BonusCount = 0,
			VictimId = nil,
			Name = "",
			Shown = nil,
			Motion = CombatTextScreen.FeedMotion,
			Home = feedRoot.Position,
			TouchPosition = nil,
			Touch = false,
			Zoom = 1,
			KillHome = if killRow ~= nil then killRow.Position else nil,
			KillScale = if killRow ~= nil then ownScale(killRow, "FeedPunch") else nil,
			Ink = nil,
			Shine = nil,
			Images = {},
			Wipes = {},
			TextFaders = if line ~= nil then fadersOf(line) else {},
			Slots = {},
			Pool = {},
			Used = {},
			Splat = nil,
		}
		local feed = self._feed :: Feed
		local touch = feedRoot:GetAttribute("TouchPosition")
		feed.TouchPosition = if typeof(touch) == "UDim2" then touch else nil
		-- (2026-10-11) the splash pictures: the authored Art, and (E1) the white Ink + its Shine when the template has them
		local ink, shine = Ui.gui(killRow, "Ink"), Ui.gui(killRow, "Shine")
		feed.Ink = if ink ~= nil and ink:IsA("ImageLabel") then ink else nil
		feed.Shine = if shine ~= nil and shine:IsA("ImageLabel") then shine else nil
		for _, image in { art, feed.Ink, feed.Shine } do
			if image ~= nil and image:IsA("ImageLabel") then
				table.insert(feed.Images, image)
				local wipe = image:FindFirstChild("FeedWipe")
				if wipe == nil or not wipe:IsA("UIGradient") then
					local made = Instance.new("UIGradient")
					made.Name = "FeedWipe"
					made.Archivable = false
					made.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.497, 0),
						NumberSequenceKeypoint.new(0.503, 1),
						NumberSequenceKeypoint.new(1, 1),
					})
					mark(made)
					made.Parent = image
					wipe = made
				end
				(wipe :: UIGradient).Enabled = false
				table.insert(feed.Wipes, wipe :: UIGradient)
			end
		end
		if feed.Ink ~= nil then
			(feed.Ink :: ImageLabel).Visible = false
		end
		if feed.Shine ~= nil then
			(feed.Shine :: ImageLabel).Visible = false
		end
		-- the list's slots (BonusRow1 / BonusRow2: left edge + centre height) and its pool of four rows
		for index = 1, 2 do
			local row = bonus[index]
			if row ~= nil then
				local r = row.Row
				table.insert(feed.Slots, { Left = r.Position.X.Scale - r.Size.X.Scale / 2, Y = r.Position.Y.Scale })
				table.insert(feed.Pool, row)
			end
		end
		local first = bonus[1]
		if first ~= nil then
			for index = #feed.Pool + 1, 4 do
				local copy = first.Row:Clone()
				copy.Name = "FeedRow" .. index
				copy.Archivable = false
				copy:SetAttribute("MaxRight", nil)
				copy.Visible = false
				mark(copy)
				copy.Parent = feedRoot
				local row = feedRow(copy)
				if row ~= nil then
					table.insert(feed.Pool, row)
				end
			end
		end
		feedRoot.Visible = false
	end
	return self
end

-- (Live sources) where an enemy is: numbers follow it; nil = they stay at the hit point.
function CombatTextScreen.SetLocate(self: CombatTextScreen, locate: ((combatantId: number) -> Vector3?)?)
	self._locate = locate
end

------------------------------------------------------------------------------------------------
-- Damage numbers
------------------------------------------------------------------------------------------------

local function applyStyle(self: CombatTextScreen, number: Number, style: Style)
	local info = self._styles[style]
	number.Style = style
	local text = number.Text
	if info == nil or text == nil then
		return
	end
	text.TextColor3 = info.Color
	local old = text:FindFirstChildOfClass("UIGradient")
	if old ~= nil then
		old:Destroy()
	end
	if info.Gradient ~= nil then
		info.Gradient:Clone().Parent = text
	end
end

local function newNumber(self: CombatTextScreen, pop: boolean?, video: boolean?): Number?
	local info = self._styles.White
	local holder = self._holder
	-- (2026-11-18) a Video look number copies VideoHit (built at the first one)
	if video and self._videoTemplate == nil and holder ~= nil then
		self._videoTemplate = videoTemplate(holder :: GuiObject, if info ~= nil then info.Template.ZIndex else 1)
	end
	-- (2026-11-06) a Pop look number copies PopHit
	local source: GuiObject? = if video then self._videoTemplate
		elseif pop then self._popTemplate
		elseif info ~= nil then info.Template
		else nil
	if source == nil or holder == nil then
		return nil
	end
	local frame = (source :: GuiObject):Clone()
	frame.Name = "Number" .. (#self._numbers + 1)
	frame.Visible = false
	mark(frame)
	frame.Parent = holder
	local label = Ui.textLabel(frame)
	local number: Number = {
		Frame = frame,
		Text = label,
		Scale = ownScale(frame, "HudPop"),
		Faders = fadersOf(frame),
		Height = frame.Size.Y,
		VictimId = nil,
		World = nil,
		Total = 0,
		Style = "White",
		Born = 0,
		LastHit = 0,
		PunchAt = -math.huge,
		Killed = false,
		KilledAt = 0,
		Offset = Vector2.zero,
		Active = false,
		Shown = 0,
		CountFrom = 0,
		CountAt = -math.huge,
		Side = "Left",
		Chest = nil,
		Align = if label ~= nil then label.TextXAlignment else Enum.TextXAlignment.Center,
		Pop = pop == true,
		Tone = "White",
		PopPeak = 1,
		PopScale = 1,
		PopDigit = 0,
		SlotTarget = 0,
		SlotFrom = 0,
		SlotAt = -math.huge,
		PopJitter = 0,
		DropAt = nil,
		Video = video == true,
		Kind = "Body",
		VideoAt = -math.huge,
		Fill = nil,
		Edge = nil,
		LineColor = nil,
		Gradient = if video then frame:FindFirstChild("Fill", true) :: UIGradient? else nil,
		Outline = if video then frame:FindFirstChild("Outline") :: TextLabel? else nil,
		VideoWhite = 0,
		VideoAge = 0,
		VideoAlpha = 1,
	}
	table.insert(self._numbers, number)
	return number
end

local function takeNumber(self: CombatTextScreen, victimId: number?, hold: number, pop: boolean?, video: boolean?): (Number?, boolean)
	-- the enemy's number while it still counts: not splatted, and its latest hit less than `hold` ago (Classic:
	-- NumberHold, so not fading; (2026-10-28, second pass) the Ink look: InkHold plus the fade, so a hit while it fades
	-- still adds on). (2026-11-06) Pop look numbers (PopHit copies) and template numbers are pooled apart.
	local wantPop = pop == true
	local wantVideo = video == true -- (2026-11-18) Video look numbers (VideoHit copies): a pool of their own
	if victimId ~= nil then
		for _, number in self._numbers do
			if number.Active and number.Pop == wantPop and number.Video == wantVideo and number.VictimId == victimId and not number.Killed
				and self._now - number.LastHit < hold then
				return number, false
			end
		end
	end
	local oldest: Number? = nil
	local count = 0
	for _, number in self._numbers do
		if number.Pop ~= wantPop or number.Video ~= wantVideo then
			continue
		end
		count += 1
		if not number.Active then
			return number, true
		end
		if oldest == nil or number.LastHit < (oldest :: Number).LastHit then
			oldest = number
		end
	end
	if count < (if wantVideo then CombatTextScreen.Video.Pool elseif wantPop then CombatTextScreen.Pop.Pool else CombatTextScreen.NumberPool) then
		return newNumber(self, wantPop, wantVideo), true
	end
	return oldest, true -- every copy is busy: reuse the oldest
end

-- (2026-11-06) a Pop number's text (its frame fits the digits at POP_BASE) and colour
local function setPopText(number: Number, text: string, color: Color3)
	local label = number.Text
	if label == nil then
		return
	end
	if label.Text ~= text then
		label.Text = text
		number.Frame.Size = UDim2.fromOffset(textWidth(text) + POP_PAD * 2, POP_BASE * 1.25)
	end
	if label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end

-- (2026-11-18) a Video number's text: both labels; its frame is the line box at POP_BASE, as wide as the LuckiestGuy digits
local function setVideoText(number: Number, text: string)
	local label = number.Text
	if label == nil or label.Text == text then
		return
	end
	label.Text = text
	if number.Outline ~= nil then
		(number.Outline :: TextLabel).Text = text
	end
	number.Frame.Size = UDim2.fromOffset(textWidth(text, Enum.Font.LuckiestGuy) + POP_PAD * 2, POP_BASE)
end

local function setNumberText(self: CombatTextScreen, number: Number, text: string)
	Ui.setText(number.Frame, text)
	local info = self._styles[number.Style] or self._styles.White
	if info ~= nil then
		number.Frame.Size = UDim2.new(info.Width * math.max(#text, 2), 0, number.Height.Scale, number.Height.Offset)
	end
end

-- (2026-10-28, live check) a number's digits flush against one edge of its frame (Text and Shadow). The frame is a
-- little wider than the digits (Width per character), so an Ink number beside the screen-left shoulder goes
-- right-aligned: a short total no longer floats away from the shoulder
local function alignNumber(number: Number, alignment: Enum.TextXAlignment)
	local text = number.Text
	if text == nil or text.TextXAlignment == alignment then
		return
	end
	for _, label in number.Frame:GetDescendants() do
		if label:IsA("TextLabel") then
			label.TextXAlignment = alignment
		end
	end
end

-- (2026-10-28) the numbers' look: "Ink" (reference video 2) when the template has InkHit and DamageNumbers' Look
-- attribute isn't "Classic"; else "Classic" (the 2026-10-07 white / gold / red)
-- (2026-11-06) "Pop" (reference video 4) is the default: the Look attribute "Pop" or none; "Ink" (the 2026-10-28 look)
-- and "Classic" stay as rollbacks
-- (2026-11-06) the Pop look stacks every hit (DamageNumbers' Stack attribute, else Pop.Stack)
-- (2026-11-18, NewInkShot Settings: DAMAGE MARKER TYPE) the player's pick: "Stacked" (today's numbers), "Static" (one
-- running total per enemy) or "Off" (none); "Stacked" when it can't be read
local function markerType(): string
	local value = if SettingsReaders ~= nil then SettingsReaders.value("DamageMarkerType", "Stacked") else "Stacked"
	return if value == "Static" or value == "Off" then value else "Stacked"
end

local function stackedOf(self: CombatTextScreen): boolean
	if markerType() == "Static" then
		return false -- (2026-11-18) DAMAGE MARKER TYPE STATIC: one running total per enemy
	end
	local holder = self._holder
	local value = if holder ~= nil then holder:GetAttribute("Stack") else nil
	if value == nil then
		return CombatTextScreen.Pop.Stack == true
	end
	return value == true
end

-- (2026-11-18, FinalV5) the Version of the GameplayHUDScreen beside this screen (both are UiScreens' copies in PlayerGui;
-- a spec's host folder may hold one), else nil
local function hudVersion(self: CombatTextScreen): any
	local parent = self._gui.Parent
	local hud = if parent ~= nil then parent:FindFirstChild("GameplayHUDScreen") else nil
	return if hud ~= nil and hud:IsA("ScreenGui") then hud:GetAttribute("Version") else nil
end

local function lookOf(self: CombatTextScreen): string
	local holder = self._holder
	local look = if holder ~= nil then holder:GetAttribute("Look") else nil
	if look == "Classic" then
		return "Classic"
	end
	if look == "Ink" and self._styles.Ink ~= nil then
		return "Ink"
	end
	-- (2026-11-18) "Video": the Look attribute "Video"; or by itself (Look "Pop" or none) while the HUD beside this screen
	-- has a VideoHuds Version (FinalV5), unless DamageNumbers' AutoVideo is false (the rollback: Pop on FinalV5 too)
	if holder ~= nil then
		if look == "Video" then
			return "Video"
		end
		local version = hudVersion(self)
		if (look == nil or look == "Pop") and holder:GetAttribute("AutoVideo") ~= false and type(version) == "string"
			and CombatTextScreen.VideoHuds[version] == true then
			return "Video"
		end
	end
	if self._popTemplate ~= nil then
		return "Pop"
	end
	return if self._styles.Ink ~= nil then "Ink" else "Classic"
end

-- (2026-10-28, second pass) the shoulder the Ink numbers take: DamageNumbers' Side attribute "Right", else "Left" (the
-- reference video's side)
local function sideOf(self: CombatTextScreen): string
	local holder = self._holder
	return if holder ~= nil and holder:GetAttribute("Side") == "Right" then "Right" else "Left"
end

-- (2026-10-28) a free shard (a copy of DamageNumbers.Spike), else the oldest once the pool is full
local function takeShard(self: CombatTextScreen): Shard?
	for _, shard in self._shards do
		if not shard.Active then
			return shard
		end
	end
	local template, holder = self._spike, self._holder
	if template == nil or holder == nil then
		return nil
	end
	if #self._shards >= CombatTextScreen.ShardPool then
		local oldest: Shard? = nil
		for _, shard in self._shards do
			if oldest == nil or shard.Born < (oldest :: Shard).Born then
				oldest = shard
			end
		end
		return oldest
	end
	local image = (template :: ImageLabel):Clone()
	image.Name = "Shard" .. (#self._shards + 1)
	image.Archivable = false
	image.Visible = false
	mark(image)
	image.Parent = holder
	local shard: Shard = {
		Image = image,
		World = nil,
		Angle = 0,
		Length = 0,
		Born = 0,
		Life = 0,
		Kind = "Body",
		Base = (template :: ImageLabel).ImageTransparency,
		Active = false,
	}
	table.insert(self._shards, shard)
	return shard
end

-- (2026-10-28) a hit marker: Shards[kind].Count shards out of the hit point, evenly round with a little jitter
local function spawnShards(self: CombatTextScreen, world: Vector3?, kind: string, now: number)
	local spec = (CombatTextScreen.Shards :: any)[kind] or CombatTextScreen.Shards.Body
	local base = self._jitter:NextNumber(0, 360)
	for index = 1, spec.Count do
		local shard = takeShard(self)
		if shard == nil then
			return
		end
		shard.Active = true
		shard.World = world
		shard.Angle = base + (index - 1) * 360 / spec.Count + self._jitter:NextNumber(-16, 16)
		shard.Length = self._jitter:NextNumber(spec.Length[1], spec.Length[2])
		shard.Born = now
		shard.Life = spec.Life
		shard.Kind = kind
	end
	self._shardLast = kind
end

-- (2026-10-28, second pass) where a hit marker's shards burst: the enemy's chest (its Chest attachment, SetLocate), a
-- headshot's at its head (HeadCentre above); without a live position the hit point (CombatFeedback's: the victim's feet)
local function shardOrigin(self: CombatTextScreen, victimId: number?, kind: string, world: Vector3?): Vector3?
	local locate = self._locate
	if locate ~= nil and victimId ~= nil then
		local ok, chest = pcall(locate, victimId :: number)
		if ok and typeof(chest) == "Vector3" then
			self._shardFrom = if kind == "Head" then "Head" else "Chest"
			return if kind == "Head" then chest + Vector3.new(0, CombatTextScreen.HeadCentre, 0) else chest
		end
	end
	self._shardFrom = "Hit"
	return world
end

--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
	`killed` = the hit that splats (red). `world` = the hit point (used when the enemy can't be located).
	(2026-10-28) The Ink look: every hit red (InkHit), and ink shards out of `world` (lookOf). (Second pass) It keeps the
	enemy's running total for InkHold s after the latest hit; the shards burst from the enemy's chest (shardOrigin).
]]
function CombatTextScreen.OnHit(self: CombatTextScreen, victimId: number?, damage: number, zone: string?, world: Vector3?, blocked: boolean, killed: boolean, now: number)
	if blocked or damage ~= damage or damage <= 0 then
		return
	end
	if markerType() == "Off" then
		return -- (2026-11-18, NewInkShot Settings) DAMAGE MARKER TYPE OFF: no damage numbers
	end
	self._now = now
	local look = lookOf(self)
	local hold = if look == "Video" then CombatTextScreen.Video.Hold + CombatTextScreen.Video.Fade
		elseif look == "Pop" then CombatTextScreen.Pop.Hold + CombatTextScreen.Pop.Fade
		elseif look == "Ink" then CombatTextScreen.InkHold + CombatTextScreen.NumberFade
		else CombatTextScreen.NumberHold
	-- (2026-11-06) stacked: every hit a number of its own; (2026-11-07) hits on one enemy within Pop.MergeWindow (a
	-- shotgun's pellets, a burst) add into its newest number instead
	local stack = look == "Pop" and stackedOf(self)
	local number: Number?, fresh = nil, true
	if stack and victimId ~= nil then
		for _, other in self._numbers do
			if other.Active and other.Pop and other.VictimId == victimId and not other.Killed and other.DropAt == nil
				and now - other.Born < CombatTextScreen.Pop.MergeWindow
				and (number == nil or other.Born > (number :: Number).Born) then
				number, fresh = other, false
			end
		end
	end
	if number == nil then
		number, fresh = takeNumber(self, if stack then nil else victimId, hold, look == "Pop", look == "Video")
	end
	if number == nil then
		return
	end
	self._hits += 1
	if fresh then
		number.Active = true
		number.VictimId = victimId
		number.Total = 0
		number.Shown = 0
		number.Born = now
		number.Killed = false
		number.Offset = Vector2.new(self._jitter:NextNumber(-6, 6), self._jitter:NextNumber(-6, 6))
		number.Side = sideOf(self)
		number.Chest = nil
		number.Frame.Visible = false -- placed by the next Step
		fade(number.Faders, 0)
	end
	number.World = world or number.World
	number.CountFrom = number.Shown -- (2026-10-28) the Ink look counts up from what it shows
	number.CountAt = now
	number.Total += damage
	number.LastHit = now
	number.PunchAt = if fresh then -math.huge else now
	if killed then
		number.Killed = true
		number.KilledAt = now
		number.PunchAt = now
	end
	if look == "Video" then
		-- (2026-11-18) the new total at once; the hit's colour family and a pop with a white flash, unless it lands within
		-- Pop.MergeWindow of the latest pop (a shotgun's pellets: one hit, cream if any was a headshot); the eliminating hit
		-- pins the number where the enemy was, in its hit colour (no red)
		number.Style = "Video"
		local kind = if zone == "Head" then "Head" else "Body"
		if fresh or now - number.VideoAt >= CombatTextScreen.Pop.MergeWindow then
			number.VideoAt = now
			number.Kind = kind
		elseif kind == "Head" then
			number.Kind = "Head"
		end
		if fresh then
			number.Fill, number.Edge, number.LineColor = nil, nil, nil
		end
		setVideoText(number, Format.thousands(math.floor(number.Total + 0.5)))
		number.Shown = number.Total
		local locate = self._locate
		if killed and locate ~= nil and victimId ~= nil then
			local ok, chest = pcall(locate, victimId :: number)
			if ok and typeof(chest) == "Vector3" then
				number.Chest = chest
			end
		end
		return
	end
	if look == "Pop" then
		-- (2026-11-06) the new total at once in the hit's colour, with a pop; the eliminating hit pins the number where
		-- the enemy was (its puppet may fly off or respawn)
		local pop = CombatTextScreen.Pop
		number.Style = "Pop"
		local tone = if killed then "Red" elseif zone == "Head" then "Gold" else "White"
		if stack and not fresh and number.Tone == "Gold" and tone == "White" then
			tone = "Gold" -- a merged blast with a headshot in it stays yellow
		end
		number.Tone = tone
		number.PopPeak = if fresh then pop.First elseif killed then pop.Kill else pop.Hit
		number.PunchAt = now
		setPopText(number, Format.thousands(math.floor(number.Total + 0.5)), (pop :: any)[number.Tone])
		number.Shown = number.Total
		if fresh then
			number.SlotTarget, number.SlotFrom, number.SlotAt = 0, 0, -math.huge
			number.DropAt = nil
			number.PopJitter = if stack then self._jitter:NextNumber(-pop.Jitter, pop.Jitter) else 0
		end
		-- (2026-11-06, stacking) the enemy's earlier numbers: one stack, one timer, StackMax at most (the oldest goes)
		local group: { Number } = {}
		if stack and victimId ~= nil then
			for _, other in self._numbers do
				if other ~= number and other.Active and other.Pop and other.VictimId == victimId and not other.Killed
					and other.DropAt == nil then
					table.insert(group, other)
				end
			end
			table.sort(group, function(a: Number, b: Number): boolean
				return a.Born > b.Born
			end)
			for index, other in group do
				other.LastHit = now
				if killed then
					other.Killed = true
					other.KilledAt = now
				end
				if index >= pop.StackMax then
					other.DropAt = now
				end
			end
		end
		local locate = self._locate
		if killed and locate ~= nil and victimId ~= nil then
			local ok, chest = pcall(locate, victimId :: number)
			if ok and typeof(chest) == "Vector3" then
				number.Chest = chest
				for _, other in group do
					other.Chest = chest -- the whole stack stays where the enemy fell
				end
			end
		end
		return
	end
	if look == "Ink" then
		-- (2026-10-28) every hit red; the count up and the text are Step's; the hit marker's shards
		applyStyle(self, number, "Ink")
		if fresh then
			setNumberText(self, number, "0")
		end
		local kind = if killed then "Kill" elseif zone == "Head" then "Head" else "Body"
		local origin = shardOrigin(self, victimId, kind, world)
		spawnShards(self, origin, kind, now)
		if killed and self._shardFrom == "Chest" then
			number.Chest = origin -- (live check) the splat's spot: its number stays here whatever the puppet does next
		end
		return
	end
	applyStyle(self, number, if killed then "Red" elseif zone == "Head" then "Gold" else "White")
	setNumberText(self, number, Format.thousands(math.floor(number.Total + 0.5)))
	number.Shown = number.Total
end

-- (2026-10-28, live check) the top-left inset GuiObject.AbsolutePosition leaves out, even in an IgnoreGuiInset
-- ScreenGui (the top bar: 0, 58 in Studio Play and on desktop; 0, 0 in Edit); a spec may swap it
function CombatTextScreen.guiInset(): Vector2
	return (GuiService:GetGuiInset())
end

-- (2026-10-28) a world point on screen, else nil; without a point, the screen's centre. (Live check) In the holder's
-- pixel space: WorldToViewportPoint counts from the window's top, so the inset comes off (without it every Ink number
-- and shard drew the inset's height below its spot)
local function screenPoint(world: Vector3?, camera: Camera?): Vector2?
	if camera == nil then
		return nil
	end
	local inset = CombatTextScreen.guiInset()
	if world == nil then
		return camera.ViewportSize / 2 - inset
	end
	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y) - inset
	end
	return nil
end

--[[
	(2026-10-28, second pass; the user: "have it play on the right or left on the players shoulder (See Video)") Where
	an Ink number goes beside an enemy. `chest` = its Chest attachment (world), `width` = the number's drawn width (px),
	`k` = px per 1080p px. The shoulders are ShoulderLift studs above the chest and ShoulderOut studs out along the
	camera's right (flattened), so the spot follows the enemy's size on screen at any range. Side "Left" (the
	reference): the number's right edge InkGap px left of the screen-left shoulder, centred on the shoulder line;
	"Right": its left edge InkGap px right of the other shoulder. Where that box would leave the screen (or its
	shoulder is off it) the other side is used. Returns the box's centre (in the holder's px like screenPoint: the
	viewport less the GUI inset) and the side used; nil when neither shoulder is on screen.
]]
function CombatTextScreen.shoulderPlace(camera: Camera, chest: Vector3, side: string, width: number, k: number): (Vector2?, string)
	local across = camera.CFrame.RightVector
	across = Vector3.new(across.X, 0, across.Z)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	local line = chest + Vector3.new(0, CombatTextScreen.ShoulderLift, 0)
	local gap = CombatTextScreen.InkGap * k
	local view = camera.ViewportSize
	local inset = CombatTextScreen.guiInset() -- the screen's edges in screenPoint's space
	local function box(which: string): Vector2?
		local sign = if which == "Right" then 1 else -1
		local point = screenPoint(line + across * (sign * CombatTextScreen.ShoulderOut), camera)
		if point == nil then
			return nil
		end
		return Vector2.new((point :: Vector2).X + sign * (gap + width / 2), (point :: Vector2).Y)
	end
	local function fits(centre: Vector2?): boolean
		if centre == nil then
			return false
		end
		local x = (centre :: Vector2).X
		return x - width / 2 >= -inset.X and x + width / 2 <= view.X - inset.X
	end
	local first = if side == "Right" then "Right" else "Left"
	local second = if first == "Right" then "Left" else "Right"
	local a, b = box(first), box(second)
	if fits(a) or (a ~= nil and not fits(b)) then
		return a, first
	end
	if b ~= nil then
		return b, second
	end
	return nil, first
end

--[[
	(2026-10-28) The Ink look's number (reference video 2): it pops in (x0.55 -> 1.35 -> 1) and every later hit punches it
	(x1.3, the splatting one x1.5) while it counts up to the new total in InkCount. The splatting hit: it holds
	InkKillHold, shrinks to InkKillSmall in InkKillShrink, lingers InkKillLinger and fades in InkKillOut.
	(Second pass) It sits beside the enemy's shoulder (shoulderPlace, the side from DamageNumbers' Side), its edge
	pinned as it pops; without a live position (a preview, a spec) left of the hit point (InkOffset). Without a new
	hit for InkHold it fades (NumberFade).
]]
local function stepInkNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local chest: Vector3? = nil
	local locate = self._locate
	-- (2026-10-28, live check) a splatted enemy's number stays where the splat landed (OnHit pins number.Chest): its
	-- puppet may move on (a frozen live check showed the number following the bot to its respawn)
	if locate ~= nil and number.VictimId ~= nil and not (number.Killed and number.Chest ~= nil) then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			chest = position
			number.Chest = position
		end
	end
	-- the splatted enemy's puppet goes (or it can't be found for a moment): stay where its chest was last seen
	chest = chest or number.Chest
	local cu = math.clamp((now - number.CountAt) / CombatTextScreen.InkCount, 0, 1)
	local shown = math.floor(number.CountFrom + (number.Total - number.CountFrom) * easeOut(cu) + 0.5)
	if shown ~= number.Shown or Ui.getText(number.Frame) == "0" then
		number.Shown = shown
		setNumberText(self, number, Format.thousands(shown))
	end
	local alpha, scale, rise = 1, 1, 0
	local age = now - number.Born
	if age < 0.06 then
		scale = 0.55 + (1.35 - 0.55) * (age / 0.06)
	elseif age < 0.18 then
		scale = 1.35 - 0.35 * easeOut((age - 0.06) / 0.12)
	end
	local punch = now - number.PunchAt
	local strength = if number.Killed then 0.5 else 0.3
	if punch >= 0 and punch < 0.14 then
		local u = 1 - punch / 0.14
		scale = math.max(scale, 1 + strength * u * u)
	end
	if number.Killed then
		local after = now - number.KilledAt - CombatTextScreen.InkKillHold
		if after > 0 then
			local shrink = math.clamp(after / CombatTextScreen.InkKillShrink, 0, 1)
			scale *= 1 + (CombatTextScreen.InkKillSmall - 1) * easeOut(shrink)
			local outAt = CombatTextScreen.InkKillShrink + CombatTextScreen.InkKillLinger
			if after > outAt then
				local u = (after - outAt) / CombatTextScreen.InkKillOut
				if u >= 1 then
					number.Active = false
					number.Frame.Visible = false
					return
				end
				alpha = 1 - u
			end
		end
	else
		local idle = now - number.LastHit - CombatTextScreen.InkHold
		if idle > 0 then
			local u = idle / CombatTextScreen.NumberFade
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			alpha = 1 - u
			rise = 14 * u
		end
	end
	local holder = self._holder
	if holder == nil or camera == nil then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local size = if UiFx.IsReducedMotion() then 1 else scale
	local width = (holder :: GuiObject).AbsoluteSize.X * number.Frame.Size.X.Scale * size -- as drawn: the edge stays put
	local centre: Vector2? = nil
	if chest ~= nil then
		local placed, side = CombatTextScreen.shoulderPlace(camera :: Camera, chest :: Vector3, sideOf(self), width, k)
		centre = placed
		number.Side = side
	else
		local point = screenPoint(number.World, camera)
		if point ~= nil then
			centre = (point :: Vector2) + CombatTextScreen.InkOffset * k - Vector2.new(width / 2, 0)
		end
		number.Side = "Left"
	end
	-- (live check) the digits hug the shoulder (the inner edge)
	alignNumber(number, if number.Side == "Right" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right)
	if centre == nil then
		number.Frame.Visible = false
		return
	end
	local at = (centre :: Vector2) - (holder :: GuiObject).AbsolutePosition + (number.Offset - Vector2.new(0, rise)) * k
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Visible = true
	number.Scale.Scale = size
	fade(number.Faders, 1 - alpha)
end

-- (2026-10-28) the shards: out of their hit point (re-projected every frame), growing, then fading at the end
local function stepShards(self: CombatTextScreen, camera: Camera?, now: number)
	local holder = self._holder
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local reduced = UiFx.IsReducedMotion()
	for _, shard in self._shards do
		if shard.Active then
			local image = shard.Image
			local age = now - shard.Born
			if age >= shard.Life then
				shard.Active = false
				image.Visible = false
				continue
			end
			local point = if age >= 0 then screenPoint(shard.World, camera) else nil
			if point == nil or holder == nil then
				image.Visible = false
				continue
			end
			local fly = if reduced then 1 else easeOut(math.clamp(age / SHARD_OUT, 0, 1))
			local grow = if reduced then 1 else 0.5 + 0.5 * math.clamp(age / 0.05, 0, 1)
			local length = shard.Length * grow
			local r = SHARD_START + shard.Length * SHARD_TRAVEL * fly
			local rad = math.rad(shard.Angle)
			local centre = (point :: Vector2) + Vector2.new(math.cos(rad), math.sin(rad)) * (r + length / 2) * k
			local at = centre - (holder :: GuiObject).AbsolutePosition
			image.Position = UDim2.fromOffset(at.X, at.Y)
			image.Size = UDim2.fromOffset(length * k, length * SHARD_ASPECT * k)
			image.Rotation = shard.Angle
			local fadeAt = shard.Life - SHARD_FADE
			local alpha = if age > fadeAt then 1 - (age - fadeAt) / SHARD_FADE else 1
			image.ImageTransparency = shard.Base + (1 - shard.Base) * (1 - alpha)
			image.Visible = true
		end
	end
end

--[[
	(2026-11-06, reference/damage_numbers) The Pop look's number: above the enemy's head and to the camera's right
	(Pop.Up / Right), following it (SetLocate) until the eliminating hit pins it, else above the hit point; sized in the
	world (Pop.DigitStuds tall at its depth, within MinDigit..MaxDigit px at 1080p) and drawn over walls; its pop
	(PopPeak for PopHold, settling in PopSettle); Hold after the latest hit, then Fade while it Rises.
]]
local function stepPopNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local pop = CombatTextScreen.Pop
	local chest: Vector3? = nil
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil and not (number.Killed and number.Chest ~= nil) then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			chest = position
			number.Chest = position
		end
	end
	chest = chest or number.Chest
	local head: Vector3? = nil
	if chest ~= nil then
		head = (chest :: Vector3) + Vector3.new(0, CombatTextScreen.HeadCentre, 0)
	elseif number.World ~= nil then
		head = (number.World :: Vector3) + Vector3.new(0, CombatTextScreen.HeadLift, 0)
	end
	local reduced = UiFx.IsReducedMotion()
	local alpha, rise = 1, 0
	local age = now - number.Born
	if age < pop.FadeIn then
		alpha = math.clamp(0.5 + 0.5 * age / pop.FadeIn, 0, 1)
	end
	local idle = now - number.LastHit - pop.Hold
	if idle > 0 then
		local u = idle / pop.Fade
		if u >= 1 then
			number.Active = false
			number.Frame.Visible = false
			return
		end
		alpha *= 1 - u
		rise = if reduced then 0 else pop.Rise * u
	end
	if number.DropAt ~= nil then
		-- (2026-11-06) pushed out of a full stack
		local u = (now - (number.DropAt :: number)) / pop.DropFade
		if u >= 1 then
			number.Active = false
			number.Frame.Visible = false
			return
		end
		alpha *= 1 - u
	end
	local holder = self._holder
	if head == nil or camera == nil or holder == nil then
		number.Frame.Visible = false
		return
	end
	local cam = camera :: Camera
	local across = cam.CFrame.RightVector
	across = Vector3.new(across.X, 0, across.Z)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	local stacked = stackedOf(self)
	local onShoulder = pop.Place == "Shoulder"
	local anchor = if onShoulder
		then (head :: Vector3)
			+ Vector3.new(0, CombatTextScreen.ShoulderLift - CombatTextScreen.HeadCentre + pop.ShoulderGap + rise, 0)
			+ across * pop.ShoulderIn
		else (head :: Vector3) + Vector3.new(0, (if stacked then pop.StackUp else pop.Up) + rise, 0) + across * pop.Right
	local projected = cam:WorldToViewportPoint(anchor)
	if projected.Z <= 0.05 then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local perStud = cam.ViewportSize.Y / (2 * projected.Z * math.tan(math.rad(cam.FieldOfView) / 2))
	local digit = math.clamp(pop.DigitStuds * perStud, pop.MinDigit * k, pop.MaxDigit * k)
	local scale = 1
	local since = now - number.PunchAt
	if not reduced and since >= 0 and since < pop.PopHold + pop.PopSettle then
		if since < pop.PopHold then
			scale = number.PopPeak
		else
			local u = (since - pop.PopHold) / pop.PopSettle
			scale = number.PopPeak + (1 - number.PopPeak) * (1 - (1 - u) * (1 - u))
		end
	end
	number.PopScale = scale
	number.PopDigit = digit / k
	-- (2026-11-06, stacking) its slot: how many of the same stack came after it, eased up the diagonal
	local slot = 0
	if stacked and number.VictimId ~= nil then
		for _, other in self._numbers do
			if other ~= number and other.Active and other.Pop and other.VictimId == number.VictimId
				and other.Killed == number.Killed and other.DropAt == nil and other.Born > number.Born then
				slot += 1
			end
		end
	end
	local function slotShown(): number
		local u = if reduced then 1 else math.clamp((now - number.SlotAt) / pop.SlideTime, 0, 1)
		return number.SlotFrom + (number.SlotTarget - number.SlotFrom) * easeOut(u)
	end
	if slot ~= number.SlotTarget then
		number.SlotFrom = slotShown()
		number.SlotTarget = slot
		number.SlotAt = now
	end
	local shownSlot = slotShown()
	local stackOffset = Vector2.new((number.PopJitter + shownSlot * pop.StepRight) * digit, -shownSlot * pop.StepUp * digit)
	if onShoulder then
		-- (2026-11-07) the spot is the digits' bottom-left corner: the centre is half the digits' width right, half up
		local size = digit / pop.DigitRatio / POP_BASE
		local halfWidth = math.max(number.Frame.Size.X.Offset - POP_PAD * 2, 0) * size / 2
		stackOffset += Vector2.new(halfWidth, -digit * 0.55)
	end
	local at = Vector2.new(projected.X, projected.Y) - CombatTextScreen.guiInset() - (holder :: GuiObject).AbsolutePosition + stackOffset
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Rotation = if stacked then pop.Tilt else 0
	number.Scale.Scale = digit / pop.DigitRatio / POP_BASE * scale
	number.Frame.Visible = true
	fade(number.Faders, 1 - alpha)
end

-- (2026-11-18) Quad Out
local function quadOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v
end

--[[
	(2026-11-18, FinalV5) The Video look's number: at the Pop look's spot (Pop.Place "Shoulder": the digits' bottom-left
	corner just above the enemy's screen-right shoulder; else above-right of its head), following the enemy (SetLocate)
	until the splat pins it, else above the hit point; sized in the world like Pop (Pop.DigitStuds within MinDigit..
	MaxDigit px at 1080p, through Video.DigitRatio). From its latest pop: x1 -> Peak in PopUp, back in PopBack (Quad Out),
	settling to Small from SettleAt in Settle (Quad Out), all about the digits' bottom-left corner; the fill white for
	White, back in WhiteOut (Quad Out), aging Light -> Aged from AgeAt in Age (Linear); the Edge takes EdgeFlash of the
	flash; the Outline its family's. Hold after the latest hit, then Fade (Quad Out).
]]
local function stepVideoNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local pop = CombatTextScreen.Pop
	local video = CombatTextScreen.Video
	local chest: Vector3? = nil
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil and not (number.Killed and number.Chest ~= nil) then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			chest = position
			number.Chest = position
		end
	end
	chest = chest or number.Chest
	local head: Vector3? = nil
	if chest ~= nil then
		head = (chest :: Vector3) + Vector3.new(0, CombatTextScreen.HeadCentre, 0)
	elseif number.World ~= nil then
		head = (number.World :: Vector3) + Vector3.new(0, CombatTextScreen.HeadLift, 0)
	end
	local alpha = 1
	local idle = now - number.LastHit - video.Hold
	if idle > 0 then
		local u = idle / video.Fade
		if u >= 1 then
			number.Active = false
			number.Frame.Visible = false
			return
		end
		alpha = 1 - quadOut(u)
	end
	local holder = self._holder
	if head == nil or camera == nil or holder == nil then
		number.Frame.Visible = false
		return
	end
	local cam = camera :: Camera
	local across = cam.CFrame.RightVector
	across = Vector3.new(across.X, 0, across.Z)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	local anchor = if pop.Place == "Shoulder"
		then (head :: Vector3)
			+ Vector3.new(0, CombatTextScreen.ShoulderLift - CombatTextScreen.HeadCentre + pop.ShoulderGap, 0)
			+ across * pop.ShoulderIn
		else (head :: Vector3) + Vector3.new(0, pop.Up, 0) + across * pop.Right
	local projected = cam:WorldToViewportPoint(anchor)
	if projected.Z <= 0.05 then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local perStud = cam.ViewportSize.Y / (2 * projected.Z * math.tan(math.rad(cam.FieldOfView) / 2))
	local digit = math.clamp(pop.DigitStuds * perStud, pop.MinDigit * k, pop.MaxDigit * k)
	-- the latest pop: its size and colours
	local t = now - number.VideoAt
	local size = 1
	if not UiFx.IsReducedMotion() then
		if t < video.PopUp then
			size = 1 + (video.Peak - 1) * quadOut(t / video.PopUp)
		elseif t < video.PopUp + video.PopBack then
			size = video.Peak + (1 - video.Peak) * quadOut((t - video.PopUp) / video.PopBack)
		end
		if t > video.SettleAt then
			size *= 1 + (video.Small - 1) * quadOut((t - video.SettleAt) / video.Settle)
		end
	end
	local white = if t < video.White then 1 else 1 - quadOut((t - video.White) / video.WhiteOut)
	local age = math.clamp((t - video.AgeAt) / video.Age, 0, 1)
	local tone = if number.Kind == "Head" then video.Head else video.Body
	local fill = tone.Light:Lerp(tone.Aged, age):Lerp(WHITE, white)
	local edge = tone.Edge:Lerp(WHITE, white * video.EdgeFlash)
	local gradient = number.Gradient
	if gradient ~= nil and (fill ~= number.Fill or edge ~= number.Edge) then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, fill),
			ColorSequenceKeypoint.new(video.EdgeFrom, fill),
			ColorSequenceKeypoint.new(1, edge),
		})
	end
	number.Fill, number.Edge = fill, edge
	local outline = number.Outline
	if outline ~= nil and number.LineColor ~= tone.Outline then
		number.LineColor = tone.Outline
		outline.TextColor3 = tone.Outline
		local stroke = outline:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = tone.Outline
		end
	end
	-- the frame (the digits' line box) is centred on its spot so the digits' bottom-left corner stays on the anchor
	local scale = digit / video.DigitRatio / POP_BASE * size
	local corner = Vector2.new(number.Frame.Size.X.Offset / 2 - POP_PAD, -(video.DigitBottom - 0.5) * POP_BASE) * scale
	local at = Vector2.new(projected.X, projected.Y) - CombatTextScreen.guiInset() - (holder :: GuiObject).AbsolutePosition + corner
	number.Frame.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y)) -- an Offset is whole px: rounded, not cut
	number.Frame.Rotation = 0
	number.Scale.Scale = scale
	number.Frame.Visible = true
	fade(number.Faders, 1 - alpha)
	number.PopScale = size
	number.PopDigit = digit / k
	number.VideoWhite, number.VideoAge, number.VideoAlpha = white, age, alpha
end

local function stepNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	if number.Video then
		stepVideoNumber(self, number, camera, now) -- (2026-11-18)
		return
	end
	if number.Pop then
		stepPopNumber(self, number, camera, now) -- (2026-11-06)
		return
	end
	if number.Style == "Ink" then
		stepInkNumber(self, number, camera, now) -- (2026-10-28)
		return
	end
	local world = number.World
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			world = position + Vector3.new(0, CombatTextScreen.HeadLift, 0)
		end
	end
	local alpha, scale, rise = 1, 1, 0
	local age = now - number.Born
	if age < 0.08 then
		scale = 0.5 + (1.18 - 0.5) * (age / 0.08)
	elseif age < 0.18 then
		scale = 1.18 - 0.18 * ((age - 0.08) / 0.1)
	end
	local punch = now - number.PunchAt
	local strength = if number.Killed then 0.35 else 0.22
	if punch >= 0 and punch < 0.14 then
		local u = 1 - punch / 0.14
		scale = math.max(scale, 1 + strength * u * u)
	end
	if number.Killed then
		local after = now - number.KilledAt - CombatTextScreen.KillHold
		if after > 0 then
			local u = after / CombatTextScreen.KillOut
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			scale *= 1 - 0.75 * u
			alpha = 1 - u
		end
	else
		local idle = now - number.LastHit - CombatTextScreen.NumberHold
		if idle > 0 then
			local u = idle / CombatTextScreen.NumberFade
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			alpha = 1 - u
			rise = 14 * u
		end
	end
	local holder = self._holder
	local point: Vector2? = nil
	if world ~= nil and camera ~= nil then
		local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
		if onScreen and projected.Z > 0 then
			point = Vector2.new(projected.X, projected.Y)
		end
	elseif camera ~= nil then
		point = camera.ViewportSize / 2 + Vector2.new(70, -40)
	end
	if point == nil or holder == nil then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	-- (2026-11-12, audit client_ui_hud#41) the top-bar inset off, as screenPoint (Ink) and the Pop look take it: the
	-- viewport point counts the top bar, AbsolutePosition doesn't (the Classic rollback drew one top-bar height low)
	local at = (point :: Vector2) - CombatTextScreen.guiInset() - holder.AbsolutePosition + (NUMBER_OFFSET + number.Offset - Vector2.new(0, rise)) * k
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Visible = true
	number.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	alignNumber(number, number.Align) -- (2026-10-28, live check) the template's, should an Ink number have changed it
	fade(number.Faders, 1 - alpha)
end

------------------------------------------------------------------------------------------------
-- Points feed
------------------------------------------------------------------------------------------------

local function fitLabel(row: FeedRow, text: string): number
	local label = row.Label
	local home = row.LabelHome
	setRowText(row, text)
	if label == nil or home == nil or row.LabelText == "" then
		return 0
	end
	local ratio = math.clamp(textWidth(text) / textWidth(row.LabelText), 0.25, 2.5)
	-- (2026-10-08) never past the feed's MaxRight: a longer text scales down in the box instead
	local width = math.min(home.X.Scale * ratio, row.MaxWidth or math.huge)
	-- left-aligned labels keep their left edge
	local left = label.Position.X.Scale - label.Size.X.Scale / 2
	label.Size = UDim2.new(width, home.X.Offset, home.Y.Scale, home.Y.Offset)
	label.Position = UDim2.new(left + width / 2, label.Position.X.Offset, label.Position.Y.Scale, label.Position.Y.Offset)
	return width - home.X.Scale
end

local function pointsText(amount: number): string
	return "+" .. Format.thousands(math.max(0, math.floor(amount + 0.5))) .. "p"
end


------------------------------------------------------------------------------------------------
-- Points feed: the ink-splat motion (2026-10-11)
------------------------------------------------------------------------------------------------

local function timeScale(): number
	local scale = CombatTextScreen.FeedTimeScale
	return if type(scale) == "number" and scale > 0 then scale else 1
end

-- InkSplat's curves run at the kit's TimeScale: plan seconds -> its clock (the feed plays at 1x)
local function kit(planSeconds: number): number
	return planSeconds * InkSplat.TimeScale
end

local function outCubic(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function outQuart(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v * v
end

local function inQuad(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v
end

local function outQuad(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v
end

local function motionOf(feed: Feed): string
	local motion = feed.Root:GetAttribute("Motion")
	return if motion == "Classic" then "Classic" else CombatTextScreen.FeedMotion
end

-- (E3) a name longer than FeedNameMax letters ends in "..."
function CombatTextScreen.cutName(name: string): string
	local list = graphemesOf(name)
	local max = CombatTextScreen.FeedNameMax
	if #list <= max then
		return name
	end
	return table.concat(list, "", 1, max) .. "\u{2026}"
end

local function segValue(splat: Splat, t: number): number
	local seg = splat.Seg
	local u = if seg.Dur > 0 then (t - seg.At) / seg.Dur else 1
	return math.floor(seg.From + (seg.To - seg.From) * outQuad(u) + 0.5)
end

-- the splash's strength: full, then dimmed after FeedDimAt; a new event brings it back over 0.08 s
local function dimOf(splat: Splat, t: number): number
	local tau = t - splat.LastAt
	local base = if tau < CombatTextScreen.FeedDimAt
		then 1
		else 1 + (CombatTextScreen.FeedDim - 1) * outCubic((tau - CombatTextScreen.FeedDimAt) / CombatTextScreen.FeedDimFor)
	local undim = splat.Undim
	if undim ~= nil and t >= undim.At and t < undim.At + 0.08 then
		base = undim.From + (1 - undim.From) * ((t - undim.At) / 0.08)
	end
	return base
end

local function rowSlot(row: SplatRow, t: number): number
	local at = row.MoveAt
	if at == nil then
		return row.Slot
	end
	if t < at then
		return row.SlotFrom
	end
	return row.SlotFrom + (row.Slot - row.SlotFrom) * outCubic((t - at) / ROW_PUSH)
end

-- a slot's left edge and centre height (feed scale); past slot 1 the step repeats (a row pushed out)
local function slotAt(feed: Feed, slot: number): (number, number)
	local a = feed.Slots[1]
	local b = feed.Slots[2] or a
	if a == nil then
		return 0, 0.5
	end
	if slot <= 1 then
		local u = math.max(0, slot)
		return a.Left + (b.Left - a.Left) * u, a.Y + (b.Y - a.Y) * u
	end
	return b.Left, b.Y + (slot - 1) * (b.Y - a.Y)
end

local function releaseRow(feed: Feed, row: SplatRow)
	local inst = row.Inst
	if inst ~= nil then
		feed.Used[inst] = nil
		inst.Row.Visible = false
		row.Inst = nil
	end
end

local function releaseAll(feed: Feed)
	local splat = feed.Splat
	if splat ~= nil then
		for _, row in splat.Rows do
			releaseRow(feed, row)
		end
		table.clear(splat.Rows)
	end
	for _, inst in feed.Pool do
		feed.Used[inst] = nil
		inst.Row.Visible = false
	end
end

-- a free pooled row (the slot's own template row first); when all four are busy, the oldest leaving row's
local function takeRow(feed: Feed, splat: Splat, slot: number): FeedRow?
	local own = feed.Pool[slot + 1]
	if own ~= nil and not feed.Used[own] then
		return own
	end
	for _, inst in feed.Pool do
		if not feed.Used[inst] then
			return inst
		end
	end
	for _, row in splat.Rows do
		if row.LeaveAt ~= nil and row.Inst ~= nil then
			local inst = row.Inst :: FeedRow
			releaseRow(feed, row)
			return inst
		end
	end
	return nil
end

local function addRow(feed: Feed, splat: Splat, label: string, amount: number, enterAt: number, slot: number)
	local row: SplatRow = {
		Label = label,
		Amount = amount,
		EnterAt = enterAt,
		Slot = slot,
		SlotFrom = slot,
		MoveAt = nil,
		LeaveAt = nil,
		LeaveFor = OUT_ROW,
		LeaveSlide = OUT_SLIDE,
		Inst = nil,
	}
	local inst = takeRow(feed, splat, slot)
	if inst ~= nil then
		feed.Used[inst] = true
		row.Inst = inst
		Ui.setText(inst.Points, pointsText(amount))
		fitLabel(inst, label)
		fade(inst.Faders, 1)
		local scale = ownScale(inst.Points :: Instance, "HudPop")
		scale.Scale = 1
		inst.Row.Visible = true
	end
	table.insert(splat.Rows, row)
end

local function leave(row: SplatRow, at: number, seconds: number, slide: number)
	row.LeaveAt = at
	row.LeaveFor = seconds
	row.LeaveSlide = slide
end

-- live rows (not leaving), bottom first
local function liveRows(splat: Splat): { SplatRow }
	local list: { SplatRow } = {}
	for _, row in splat.Rows do
		if row.LeaveAt == nil then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a: SplatRow, b: SplatRow): boolean
		return a.Slot > b.Slot
	end)
	return list
end

local function setHeadline(feed: Feed, splat: Splat, text: string, at: number, assist: boolean)
	splat.Headline = { Text = text, At = at, Assist = assist }
	local kill = feed.Kill
	if kill ~= nil then
		local grow = fitLabel(kill, text)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
	end
end

-- (E1) the victim's ink on the white splash; without one, the authored orange Art
local function setInk(feed: Feed, ink: Color3?)
	local tinted = ink ~= nil and feed.Ink ~= nil
	if feed.Art ~= nil then
		(feed.Art :: GuiObject).Visible = not tinted
	end
	if feed.Ink ~= nil then
		local image = feed.Ink :: ImageLabel
		image.Visible = tinted
		if ink ~= nil then
			image.ImageColor3 = ink
		end
	end
	if feed.Shine ~= nil then
		(feed.Shine :: ImageLabel).Visible = tinted
	end
end

-- puts back what the splat motion moved (before a Classic run)
local function resetSplatLook(feed: Feed)
	releaseAll(feed)
	feed.Splat = nil
	if feed.KillScale ~= nil then
		(feed.KillScale :: UIScale).Scale = 1
	end
	if feed.Kill ~= nil and feed.KillHome ~= nil then
		feed.Kill.Row.Position = feed.KillHome :: UDim2
	end
	for _, wipe in feed.Wipes do
		wipe.Enabled = false
	end
	setInk(feed, nil)
	local home = feed.ArtHome
	for _, image in feed.Images do
		image.ImageTransparency = 0
		if home ~= nil then
			image.Size = home.Size
			image.Position = home.Position
		end
	end
	for index, inst in feed.Pool do
		if index > 2 then
			inst.Row.Visible = false
		end
	end
end

local function bonusLines(reward: KillRewards.Reward): { { Label: string, Amount: number } }
	local list = {}
	for index, line in reward.Lines do
		if index > 1 then
			table.insert(list, { Label = line.Label, Amount = line.Amount })
		end
	end
	return list
end

local function splatEvent(
	feed: Feed,
	assist: boolean,
	headline: string,
	from: number,
	total: number,
	lines: { { Label: string, Amount: number } },
	now: number,
	ink: Color3?
)
	local t = now / timeScale()
	local splat = feed.Splat
	local kill = feed.Kill
	if splat == nil or not feed.Active or t >= splat.LastAt + CombatTextScreen.FeedSplatHold then
		-- a fresh feed
		releaseAll(feed)
		local fresh: Splat = {
			FirstAt = t,
			LastAt = t,
			Running = total,
			Seg = { At = t + 0.04, From = from, To = total, Dur = CombatTextScreen.FeedCount },
			FlashAt = t,
			NumPunchAt = if total > from then t + 0.04 + CombatTextScreen.FeedCount else nil,
			LinePunch = nil,
			Shoot = { At = t, From = 0, Squash = true },
			Undim = nil,
			Headline = { Text = headline, At = t + LABEL_DELAY, Assist = assist },
			Ink = ink,
			Rows = {},
			Bursts = { { At = t + 0.1, Kind = "Enter", Done = false } },
			Exiting = false,
			K = nil,
		}
		feed.Splat = fresh
		setHeadline(feed, fresh, headline, t + LABEL_DELAY, assist)
		setInk(feed, ink)
		if kill ~= nil then
			Ui.setText(kill.Points, pointsText(from))
			fade(feed.TextFaders, 1)
		end
		feed.Shown = from
		for index, line in lines do
			addRow(feed, fresh, line.Label, line.Amount, t + CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (index - 1), index - 1)
		end
		feed.Total = total
		feed.Active = true
		feed.Root.Visible = true
		return
	end
	-- a combo: the feed keeps going
	local shown = segValue(splat, t)
	splat.Undim = { At = t, From = dimOf(splat, t) }
	splat.Running += total
	splat.LastAt = t
	splat.FlashAt = t
	splat.Seg = { At = t, From = shown, To = splat.Running, Dur = CombatTextScreen.FeedComboCount }
	splat.NumPunchAt = t + CombatTextScreen.FeedComboCount
	if not assist then
		setHeadline(feed, splat, headline, t, false)
		splat.LinePunch = { At = t, Peak = 1.1 }
		splat.Shoot = { At = t, From = 0.7, Squash = false }
		table.insert(splat.Bursts, { At = t + 0.06, Kind = "Combo", Done = false })
		splat.Ink = ink or splat.Ink
		setInk(feed, splat.Ink)
		for rank, row in liveRows(splat) do
			if row.EnterAt > t then
				releaseRow(feed, row)
				leave(row, t, 0, 0)
			else
				leave(row, t + COMBO_GAP * (rank - 1), COMBO_OUT, COMBO_SLIDE)
			end
		end
		for index, line in lines do
			addRow(feed, splat, line.Label, line.Amount, t + CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (index - 1), index - 1)
		end
	else
		splat.LinePunch = { At = t, Peak = 1.05 }
		if not splat.Headline.Assist then
			-- "+3p Assisting" slides in on top; the rows under it move down a slot (past the second: out)
			for _, row in liveRows(splat) do
				row.SlotFrom = rowSlot(row, t)
				row.Slot += 1
				row.MoveAt = t
				if row.Slot >= 2 then
					leave(row, t, OUT_ROW, OUT_SLIDE)
				end
			end
			addRow(feed, splat, KillRewards.Labels.Assist, total, t + 0.02, 0)
		end
	end
	feed.Total = splat.Running
end

local function launch(self: CombatTextScreen, feed: Feed, splat: Splat, kind: string, t: number)
	if UiFx.IsReducedMotion() then
		return
	end
	local image = if feed.Ink ~= nil and (feed.Ink :: ImageLabel).Visible then feed.Ink else feed.Art
	if image == nil then
		return
	end
	local spray = self._spray
	if spray == nil then
		local layer = InkSplat.layer(self._root, "FeedDrops", feed.Root.ZIndex + 1)
		spray = InkSplat.Spray.new(layer)
		self._spray = spray
	end
	local layer = self._root:FindFirstChild("FeedDrops") :: GuiObject?
	if layer == nil then
		return
	end
	local origin = (layer :: GuiObject).AbsolutePosition
	local position, size = (image :: GuiObject).AbsolutePosition, (image :: GuiObject).AbsoluteSize
	local pixel = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local color = splat.Ink or ART_INK
	local centreY = position.Y + size.Y / 2 - origin.Y
	local tip = Vector2.new(position.X + size.X * 0.985 - origin.X, centreY)
	local radius = 34 * pixel
	local clock = kit(t)
	local count = if kind == "Enter" then CombatTextScreen.FeedDroplets else 3;
	(spray :: InkSplat.Spray):Launch(clock, tip, radius, color, {
		Count = if kind == "Enter" then math.max(1, count - 2) else count,
		Direction = 0,
		Arc = math.rad(110),
		Start = 0,
		Distance = { 0.35, 1 },
		Size = { 6, 10 },
	})
	if kind == "Enter" then
		local tail = Vector2.new(position.X + 26 * pixel - origin.X, centreY);
		(spray :: InkSplat.Spray):Launch(clock, tail, radius, color, {
			Count = 2,
			Direction = math.pi,
			Arc = math.rad(70),
			Start = 0,
			Distance = { 0.35, 0.9 },
			Size = { 6, 9 },
		})
	end
end

local function hideSplat(feed: Feed)
	releaseAll(feed)
	feed.Splat = nil
	feed.Active = false
	feed.Root.Visible = false
end

local function stepSplat(self: CombatTextScreen, feed: Feed, now: number)
	local splat = feed.Splat
	if not feed.Active or splat == nil then
		return
	end
	local s = splat :: Splat
	local t = now / timeScale()
	local reduced = UiFx.IsReducedMotion()
	local exitStart = s.LastAt + CombatTextScreen.FeedSplatHold
	if t >= exitStart and not s.Exiting then
		s.Exiting = true
		local live = liveRows(s)
		for rank, row in live do
			leave(row, exitStart + OUT_GAP * (rank - 1), OUT_ROW, OUT_SLIDE)
		end
		s.K = exitStart + OUT_GAP * #live
	end
	local k = s.K or math.huge
	local endAt = if reduced then exitStart + REDUCED_OUT else k + DRY_DELAY + InkSplat.dryEnd() / InkSplat.TimeScale
	if t >= endAt then
		hideSplat(feed)
		return
	end
	-- the feed's strength: E2's zoom dim, and reduced motion's fade out
	local m = feed.Zoom
	if reduced and t >= exitStart then
		m *= 1 - math.clamp((t - exitStart) / REDUCED_OUT, 0, 1)
	end
	local kill = feed.Kill
	-- the kill line's words
	local textIn = if reduced then 1 else math.clamp((t - s.FirstAt) / 0.04, 0, 1)
	local textOut = if reduced or t < k then 0 else math.clamp((t - k) / TEXT_OUT, 0, 1)
	local textAlpha = math.min(textIn, 1 - textOut) * m
	fade(feed.TextFaders, 1 - textAlpha)
	if kill ~= nil then
		local value = if reduced then s.Seg.To else segValue(s, t)
		if value ~= feed.Shown then
			feed.Shown = value
			Ui.setText(kill.Points, pointsText(value))
		end
		local points = kill.Points
		if kill.PointsColor ~= nil then
			local flash = if reduced then 1 else math.clamp((t - s.FlashAt) / FLASH_TIME, 0, 1)
			Ui.setTextColor(points, if flash >= 1 then kill.PointsColor :: Color3 else FLASH_COLOR:Lerp(kill.PointsColor :: Color3, flash))
		end
		if points ~= nil and points:IsA("GuiObject") then
			local scale = 1
			if not reduced then
				scale = InkSplat.land(kit(t - s.FirstAt), STAMP).Scale
				if s.NumPunchAt ~= nil then
					scale *= InkSplat.punch(kit(t - (s.NumPunchAt :: number)), 1.12)
				end
			end
			ownScale(points, "HudPop").Scale = scale
		end
		local u = if reduced then 1 else math.clamp((t - s.Headline.At) / CombatTextScreen.FeedReveal, 0, 1)
		drawLabel(kill, if u >= 1 then math.huge else math.floor(#kill.Graphemes * u), math.floor(math.max(0, t - s.Headline.At) * 30))
		-- the line punches around its number end
		local punch = 1
		local linePunch = s.LinePunch
		if linePunch ~= nil and not reduced then
			punch = InkSplat.punch(kit(t - linePunch.At), linePunch.Peak)
		end
		if feed.KillScale ~= nil and feed.KillHome ~= nil then
			(feed.KillScale :: UIScale).Scale = punch
			local home = feed.KillHome :: UDim2
			local shift = (punch - 1) * kill.Row.Size.X.Scale / 2
			kill.Row.Position = UDim2.new(home.X.Scale + shift, home.X.Offset, home.Y.Scale, home.Y.Offset)
		end
	end
	-- the splash: uncovered left to right, one squash on landing, dimmed while it holds, dried at the exit
	local home = feed.ArtHome
	if home ~= nil then
		local shoot = s.Shoot
		local reveal = if reduced then 1 else shoot.From + (1 - shoot.From) * outQuart((t - shoot.At) / SHOOT)
		local sx, sy = 1, 1
		if shoot.Squash and not reduced then
			local ts = t - shoot.At
			sy = if ts < 0.09 then 0.55 + (1.08 - 0.55) * outQuart(ts / 0.09) else 1.08 + (1 - 1.08) * outCubic((ts - 0.09) / 0.15)
			sx = if ts < SHOOT then 1 + 0.04 * outQuart(ts / SHOOT) else 1.04 - 0.04 * outCubic((ts - SHOOT) / 0.1)
		end
		local dryScale, dryAlpha = 1, 1
		if not reduced and t >= k + DRY_DELAY then
			local pose = InkSplat.dry(kit(t - k - DRY_DELAY))
			dryScale, dryAlpha = pose.Scale, pose.Alpha
		end
		local alpha = textIn * dimOf(s, t) * dryAlpha * m
		local left = home.Position.X.Scale - home.Size.X.Scale / 2
		local width = feed.ArtWidth * sx * dryScale
		local size = UDim2.new(width, 0, home.Size.Y.Scale * sy * dryScale, home.Size.Y.Offset)
		local position = UDim2.new(left + width / 2, 0, home.Position.Y.Scale, home.Position.Y.Offset)
		for _, image in feed.Images do
			image.Size = size
			image.Position = position
			image.ImageTransparency = 1 - alpha
		end
		for _, wipe in feed.Wipes do
			wipe.Enabled = reveal < 1
			if reveal < 1 then
				wipe.Offset = Vector2.new(math.clamp(reveal, 0, 1) - 0.5, 0)
			end
		end
	end
	-- the list: rows slide in while they decode, move down a slot, slide out
	for index = #s.Rows, 1, -1 do
		local row = s.Rows[index]
		local inst = row.Inst
		if row.LeaveAt ~= nil and t >= (row.LeaveAt :: number) + row.LeaveFor then
			releaseRow(feed, row)
			table.remove(s.Rows, index)
			continue
		end
		if inst == nil then
			continue
		end
		local r = inst :: FeedRow
		if t < row.EnterAt and not reduced then
			fade(r.Faders, 1)
			continue
		end
		local ti = math.max(0, t - row.EnterAt)
		local lu = if row.LeaveAt ~= nil and t >= (row.LeaveAt :: number) then inQuad((t - (row.LeaveAt :: number)) / math.max(row.LeaveFor, 1e-3)) else 0
		local slideIn = if reduced then 0 else -ROW_SLIDE * (1 - outCubic(ti / ROW_IN))
		local alphaIn = if reduced then 1 else math.clamp(ti / ROW_FADE, 0, 1)
		local slotLeft, slotY = slotAt(feed, if reduced then row.Slot else rowSlot(row, t))
		local x = slotLeft + r.Row.Size.X.Scale / 2 + slideIn + (if reduced then 0 else row.LeaveSlide * lu)
		r.Row.Position = UDim2.new(x, 0, slotY, 0)
		local alpha = alphaIn * (1 - lu) * m
		if reduced then
			-- rows a combo replaced go at once; at the exit they fade with the line (m)
			alpha = if row.LeaveAt ~= nil and (row.LeaveAt :: number) < exitStart then 0 else m
		end
		fade(r.Faders, 1 - alpha)
		local u = if reduced then 1 else math.clamp(ti / CombatTextScreen.FeedRowReveal, 0, 1)
		drawLabel(r, if u >= 1 then math.huge else math.floor(#r.Graphemes * u), math.floor(ti * 30))
		local points = r.Points
		if points ~= nil and points:IsA("GuiObject") then
			ownScale(points, "HudPop").Scale = if reduced then 1 else InkSplat.land(kit(ti), STAMP, 1, 1.45).Scale
		end
	end
	-- droplets off the splash
	for _, burst in s.Bursts do
		if not burst.Done and t >= burst.At then
			burst.Done = true
			launch(self, feed, s, burst.Kind, t)
		end
	end
end

-- where the feed sits (touch layout) and how strong it is (E2: while the viewer aims)
local function stepLayout(feed: Feed, frame: FrameInfo)
	local touch = frame.Device == "Touch" and feed.TouchPosition ~= nil
	if touch ~= feed.Touch then
		feed.Touch = touch
		feed.Root.Position = if touch then feed.TouchPosition :: UDim2 else feed.Home
	end
	local target = if frame.Zoomed == true then CombatTextScreen.FeedZoomAlpha else 1
	local dt = if type(frame.Dt) == "number" and frame.Dt > 0 then frame.Dt else 1 / 60
	if UiFx.IsReducedMotion() then
		feed.Zoom = target
	elseif feed.Zoom < target then
		feed.Zoom = math.min(target, feed.Zoom + dt * ZOOM_RATE)
	elseif feed.Zoom > target then
		feed.Zoom = math.max(target, feed.Zoom - dt * ZOOM_RATE)
	end
end

local function splatPhase(feed: Feed): string
	local splat = feed.Splat
	if not feed.Active or splat == nil then
		return "Hidden"
	end
	return "Shown"
end

-- (2026-10-16) Whether the points feed draws: on unless switched off, and always with the module's
-- PointsFeedOnHudNew = true (the rollback).
local function feedOn(self: CombatTextScreen): boolean
	return self._feedEnabled or script:GetAttribute("PointsFeedOnHudNew") == true
end

-- (2026-10-16, GameplayHUDNew D12) The "+5p" points feed on or off (on by default). Off: a feed showing goes at once
-- and OnKill / OnAssist draw nothing there; the damage numbers are untouched.
function CombatTextScreen.SetPointsFeedEnabled(self: CombatTextScreen, enabled: boolean)
	self._feedEnabled = enabled ~= false
	local feed = self._feed
	if feed ~= nil and not feedOn(self) then
		releaseAll(feed)
		feed.Splat = nil
		feed.Active = false
		feed.Root.Visible = false
	end
end

--[[
	The viewer splatted `victimName`: the feed shows what the splat earns (KillRewards.forSplat). A second report
	of the same splat (CombatFeedback.Killed, then CombatantEliminated) within 0.6 s is ignored. (2026-10-11) `ink` =
	the victim's ink (E1: the splash in it); the splat motion keeps a showing feed going (combo).
]]
function CombatTextScreen.OnKill(self: CombatTextScreen, victimId: number, victimName: string, reward: KillRewards.Reward, now: number, ink: Color3?)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if not feedOn(self) then
		self._feedSkipped += 1 -- (2026-10-16) the new HUD's coin feed shows it
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._kills += 1
	if not feed.Active then
		feed.Motion = motionOf(feed)
	end
	if feed.Motion ~= "Classic" then
		feed.VictimId = victimId
		feed.Name = victimName
		feed.StartedAt = now
		feed.From = reward.Splat
		splatEvent(feed, false, KillRewards.Labels.Splat .. " " .. CombatTextScreen.cutName(victimName), reward.Splat, reward.Total, bonusLines(reward), now, ink)
		return
	end
	resetSplatLook(feed)
	feed.Active = true
	feed.StartedAt = now
	feed.VictimId = victimId
	feed.Name = victimName
	feed.From = reward.Splat
	feed.Total = reward.Total
	feed.Shown = nil
	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Splat))
		kill.Popped = false
		local grow = fitLabel(kill, KillRewards.Labels.Splat .. " " .. victimName)
		-- the splash grows with the line (its left edge stays; drawn by stepFeed)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
	end
	local count = 0
	for index, row in feed.Bonus do
		local line = reward.Lines[index + 1]
		row.Row.Visible = line ~= nil
		if line ~= nil then
			count += 1
			Ui.setText(row.Points, pointsText(line.Amount))
			fitLabel(row, line.Label)
			fade(row.Faders, 1)
			row.Popped = false
			row.Row.Position = row.Home
		end
	end
	feed.BonusCount = count
	if kill ~= nil then
		fade(kill.Faders, 1)
	end
	feed.Root.Visible = true
end

--[[
	(2026-10-08, user request: coins for "Assisting") The viewer assisted the splat of `victimId`: the feed shows
	what the assist earns (KillRewards.forAssist) as "+3p  Assisting" on the KillRow, without bonus rows, with the
	splat's animation. A splat or another assist after it starts the feed over; a second report of the same assist
	within 0.6 s is ignored.
]]
function CombatTextScreen.OnAssist(self: CombatTextScreen, victimId: number, reward: KillRewards.AssistReward, now: number, ink: Color3?)
	local feed = self._feed
	self._now = now
	if feed == nil then
		return
	end
	if not feedOn(self) then
		self._feedSkipped += 1 -- (2026-10-16) the new HUD's coin feed shows it
		return
	end
	if feed.Active and feed.VictimId == victimId and now - feed.StartedAt < 0.6 then
		return
	end
	self._assists += 1
	if not feed.Active then
		feed.Motion = motionOf(feed)
	end
	if feed.Motion ~= "Classic" then
		feed.VictimId = victimId
		feed.StartedAt = now
		feed.From = reward.Total
		splatEvent(feed, true, KillRewards.Labels.Assist, reward.Total, reward.Total, {}, now, ink)
		return
	end
	resetSplatLook(feed)
	feed.Active = true
	feed.StartedAt = now
	feed.VictimId = victimId
	feed.Name = ""
	feed.From = reward.Total
	feed.Total = reward.Total
	feed.Shown = nil
	local kill = feed.Kill
	if kill ~= nil then
		Ui.setText(kill.Points, pointsText(reward.Total))
		kill.Popped = false
		local grow = fitLabel(kill, KillRewards.Labels.Assist)
		local home = feed.ArtHome
		if home ~= nil then
			feed.ArtWidth = home.Size.X.Scale + math.max(0, grow) * feed.LineWidth
		end
		fade(kill.Faders, 1)
	end
	for _, row in feed.Bonus do
		row.Row.Visible = false
	end
	feed.BonusCount = 0
	feed.Root.Visible = true
end

local function stepFeed(self: CombatTextScreen, feed: Feed, now: number)
	if not feed.Active then
		return
	end
	local t = now - feed.StartedAt
	local reduced = UiFx.IsReducedMotion()
	local outAt = CombatTextScreen.FeedHold
	if t >= outAt + CombatTextScreen.FeedFade then
		feed.Active = false
		feed.Root.Visible = false
		return
	end
	local out = if t > outAt then (t - outAt) / CombatTextScreen.FeedFade else 0
	local reveal = CombatTextScreen.FeedReveal
	local tick = math.floor(t * 30) -- the decoding letters' flicker
	-- (2026-10-08, the user's reference video 3) the splash wipes in from the left while the line decodes
	local kill = feed.Kill
	local art, home = feed.Art, feed.ArtHome
	if art ~= nil and home ~= nil and t < reveal + 0.1 then
		-- a share of the splash's width, its left edge where the designer put it
		local share = if reduced then 1 else 0.08 + 0.92 * easeOut(t / reveal)
		local width = feed.ArtWidth * share
		local left = home.Position.X.Scale - home.Size.X.Scale / 2
		art.Size = UDim2.new(width, 0, home.Size.Y.Scale, home.Size.Y.Offset)
		art.Position = UDim2.new(left + width / 2, 0, home.Position.Y.Scale, home.Position.Y.Offset)
	end
	if kill ~= nil then
		-- the kill row is there at once (no slam): its label decodes left to right
		local appear = if reduced then 1 else math.clamp(t / 0.04, 0, 1)
		fade(kill.Faders, math.max(1 - appear, out))
		local u = if reduced then 1 else math.clamp(t / reveal, 0, 1)
		drawLabel(kill, if u >= 1 then math.huge else math.floor(#kill.Graphemes * u), tick)
		-- the number flashes yellow and pops as the line comes in
		local points = kill.Points
		if not kill.Popped then
			kill.Popped = true
			if points ~= nil and points:IsA("GuiObject") and not reduced then
				Ui.pop(points, 1.35, 0.25)
			end
		end
		if kill.PointsColor ~= nil then
			local flash = if reduced then 1 else math.clamp(t / FLASH_TIME, 0, 1)
			Ui.setTextColor(points, if flash >= 1 then kill.PointsColor :: Color3 else FLASH_COLOR:Lerp(kill.PointsColor :: Color3, flash))
		end
	end
	-- the bonus rows pop in one after another, decoding too
	local shownRows = 0
	for _, row in feed.Bonus do
		if not row.Row.Visible then
			continue
		end
		shownRows += 1
		local start = CombatTextScreen.FeedRowStart + CombatTextScreen.FeedRowGap * (shownRows - 1)
		local appear = if reduced then 1 elseif t >= start then math.clamp((t - start) / 0.05, 0, 1) else 0
		fade(row.Faders, math.max(1 - appear, out))
		local u = if reduced then 1 else math.clamp((t - start) / CombatTextScreen.FeedRowReveal, 0, 1)
		drawLabel(row, if u >= 1 then math.huge else math.floor(#row.Graphemes * u), tick)
		if t >= start and not row.Popped then
			row.Popped = true
			local points = row.Points
			if points ~= nil and points:IsA("GuiObject") and not reduced then
				Ui.pop(points, 1.3, 0.2)
			end
		end
	end
	-- the top number counts up to the total from the start
	if kill ~= nil and feed.Total > feed.From then
		local u = if reduced then 1 else math.clamp((t - 0.04) / CombatTextScreen.FeedCount, 0, 1)
		local eased = 1 - (1 - u) * (1 - u)
		local value = math.floor(feed.From + (feed.Total - feed.From) * eased + 0.5)
		if value ~= feed.Shown then
			feed.Shown = value
			Ui.setText(kill.Points, pointsText(value))
			if u >= 1 and kill.Points ~= nil and (kill.Points :: Instance):IsA("GuiObject") and not reduced then
				Ui.pop(kill.Points :: GuiObject, 1.25, 0.2)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function CombatTextScreen.Step(self: CombatTextScreen, frame: FrameInfo)
	local now = frame.Now
	self._now = now
	for _, number in self._numbers do
		if number.Active then
			stepNumber(self, number, frame.Camera, now)
		end
	end
	stepShards(self, frame.Camera, now) -- (2026-10-28)
	local feed = self._feed
	if feed ~= nil then
		stepLayout(feed, frame)
		if feed.Motion == "Classic" then
			stepFeed(self, feed, now)
		else
			stepSplat(self, feed, now)
		end
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Step(kit(now / timeScale()))
	end
end

function CombatTextScreen.Reset(self: CombatTextScreen)
	for _, number in self._numbers do
		number.Active = false
		number.Frame.Visible = false
	end
	for _, shard in self._shards do
		shard.Active = false
		shard.Image.Visible = false
	end
	local feed = self._feed
	if feed ~= nil then
		releaseAll(feed)
		feed.Splat = nil
		feed.Active = false
		feed.Root.Visible = false
	end
	local spray = self._spray
	if spray ~= nil then
		spray:Clear()
	end
end

function CombatTextScreen.Inspect(self: CombatTextScreen): { [string]: any }
	local numbers: { string } = {}
	local active = 0
	for _, number in self._numbers do
		if number.Active then
			active += 1
			-- (2026-10-28) the total (the Ink look's label counts up to it over a few frames)
			table.insert(numbers, Format.thousands(math.floor(number.Total + 0.5)) .. ":" .. (if number.Video then "Video" .. number.Kind elseif number.Pop then "Pop" .. number.Tone else number.Style))
		end
	end
	local shards, scales = 0, {}
	for _, shard in self._shards do
		if shard.Active then
			shards += 1
		end
	end
	local sides: { string } = {} -- (2026-10-28, second pass)
	local digits: { number } = {} -- (2026-11-06) the Pop numbers' digit height, px at 1080p
	local slots: { string } = {} -- (2026-11-06, stacking) "<damage>:<tone>@<slot>"
	local videos: { { [string]: any } } = {} -- (2026-11-18) the Video look's numbers: what Step drew last
	for _, number in self._numbers do
		if number.Active then
			table.insert(scales, math.round((if number.Pop or number.Video then number.PopScale else number.Scale.Scale) * 1000) / 1000)
			table.insert(sides, number.Side)
			if number.Pop then
				table.insert(digits, math.round(number.PopDigit * 10) / 10)
				table.insert(slots, Format.thousands(math.floor(number.Total + 0.5)) .. ":" .. number.Tone .. "@" .. number.SlotTarget)
			end
			if number.Video then
				table.insert(videos, {
					Total = math.floor(number.Total + 0.5),
					Text = if number.Text ~= nil then (number.Text :: TextLabel).Text else "",
					Kind = number.Kind,
					Scale = math.round(number.PopScale * 1000) / 1000,
					Digit = math.round(number.PopDigit * 10) / 10,
					White = math.round(number.VideoWhite * 1000) / 1000,
					Age = math.round(number.VideoAge * 1000) / 1000,
					Alpha = math.round(number.VideoAlpha * 1000) / 1000,
					Fill = if number.Fill ~= nil then (number.Fill :: Color3):ToHex() else nil,
					Edge = if number.Edge ~= nil then (number.Edge :: Color3):ToHex() else nil,
					Outline = if number.LineColor ~= nil then (number.LineColor :: Color3):ToHex() else nil,
					Killed = number.Killed,
					Pinned = number.Killed and number.Chest ~= nil,
				})
			end
		end
	end
	local feed = self._feed
	local bonus: { string } = {}
	local splat = if feed ~= nil then feed.Splat else nil
	if feed ~= nil and feed.Motion ~= "Classic" then
		-- (2026-10-11) the list's live rows, top slot first
		if splat ~= nil then
			local live = liveRows(splat)
			for index = #live, 1, -1 do
				local row = live[index]
				table.insert(bonus, pointsText(row.Amount) .. " " .. row.Label)
			end
		end
	elseif feed ~= nil then
		for _, row in feed.Bonus do
			if row.Row.Visible then
				table.insert(bonus, Ui.getText(row.Points) .. " " .. row.Text)
			end
		end
	end
	local now = self._now / timeScale()
	local phase = "Hidden"
	if feed ~= nil and feed.Active then
		if feed.Motion == "Classic" or splat == nil then
			phase = "Classic"
		else
			local s = splat :: Splat
			phase = if now < s.LastAt + SETTLED then (if s.LastAt == s.FirstAt then "In" else "Combo")
				elseif now < s.LastAt + CombatTextScreen.FeedSplatHold then "Hold"
				else "Out"
		end
	end
	return {
		Hits = self._hits,
		Kills = self._kills,
		Assists = self._assists,
		ActiveNumbers = active,
		Numbers = numbers,
		-- (2026-10-28) the Ink look and its hit markers
		Look = lookOf(self),
		NumberScales = scales,
		Shards = shards,
		ShardLast = self._shardLast,
		Spike = self._spike ~= nil,
		-- (2026-10-28, second pass) the shoulder each number sits beside, where the latest shards burst from
		NumberSides = sides,
		PopDigits = digits, -- (2026-11-06)
		PopSlots = slots,
		VideoNumbers = videos, -- (2026-11-18)
		HudVersion = hudVersion(self),
		Stacked = lookOf(self) ~= "Video" and stackedOf(self),
		MarkerType = markerType(), -- (2026-11-18, NewInkShot Settings) DAMAGE MARKER TYPE
		ShardFrom = self._shardFrom,
		FeedShown = feed ~= nil and feed.Root.Visible,
		FeedPoints = if feed ~= nil and feed.Kill ~= nil then Ui.getText((feed.Kill :: FeedRow).Points) else nil,
		FeedLabel = if feed ~= nil and feed.Kill ~= nil then (feed.Kill :: FeedRow).Text else nil,
		-- (2026-10-08) how far the kill line has decoded (-1 = all of it) and where its label ends (feed widths)
		FeedReveal = if feed ~= nil and feed.Kill ~= nil and (feed.Kill :: FeedRow).Label ~= nil
			then (Ui.textLabel((feed.Kill :: FeedRow).Label) :: TextLabel).MaxVisibleGraphemes
			else nil,
		FeedBonus = bonus,
		FeedTotal = if feed ~= nil then feed.Total else nil,
		-- (2026-10-11) the splat motion
		FeedMotion = if feed ~= nil then feed.Motion else nil,
		FeedPhase = phase,
		FeedRunning = if splat ~= nil then splat.Running else nil,
		FeedDim = if splat ~= nil then dimOf(splat, now) else nil,
		FeedInk = if splat ~= nil and splat.Ink ~= nil then (splat.Ink :: Color3):ToHex() else nil,
		FeedTinted = feed ~= nil and feed.Ink ~= nil and (feed.Ink :: ImageLabel).Visible,
		FeedTouch = feed ~= nil and feed.Touch,
		FeedZoom = if feed ~= nil then feed.Zoom else nil,
		FeedDroplets = if self._spray ~= nil then (self._spray :: InkSplat.Spray):Count() else 0,
		-- (2026-10-16) the points feed's switch (with the rollback attribute) and what it skipped
		FeedEnabled = feedOn(self),
		FeedSkipped = self._feedSkipped,
	}
end

-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) teardown (MatchHud:Destroy): every number, shard and pool row
-- this binder made goes, with the PopHit template, the FeedWipe gradients, the scales it added and the feed's
-- droplet layer, so a later bind on the same ScreenGui starts from the template (no second set of rows). It had no
-- Destroy before.
function CombatTextScreen.Destroy(self: CombatTextScreen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	pcall(CombatTextScreen.Reset, self)
	local spray: any = self._spray
	self._spray = nil
	if spray ~= nil then
		pcall(function()
			spray:Destroy()
		end)
	end
	local drops = self._root:FindFirstChild("FeedDrops")
	if drops ~= nil and drops:GetAttribute("InkSplatFx") == true then
		drops:Destroy()
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
	table.clear(self._numbers)
	table.clear(self._shards)
	self._feed = nil
	self._popTemplate = nil
	self._videoTemplate = nil
	self._locate = nil
end

return CombatTextScreen
