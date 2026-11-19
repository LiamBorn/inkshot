--!strict
--[[
	HudCallouts — the Figma "Gameplay Polishing" pieces of the GameplayHUDScreen (user request 2026-10-06), on
	the screen's runtime clone, driven by MatchHud. Every part is optional (a screen without it skips it), and
	everything moves with the frame clock (UIScale / Position / Rotation, no tweens and no transparency: the
	screen transitions restore transparencies, and specs step a fake clock):

	  Screen.KillBanner      the "important feed" (Models/KillFeats: Double Splat, Revenge, …): one line at a
	                         time in the green jelly: it pops in with a wobble, holds, then shrinks away. A new
	                         chain line (Double -> Triple) takes over the one showing or waiting
	  Screen.Countdown       the match's last 10 seconds: 10 … 1 in the ring, each second popping in; green,
	                         turning red from 3 (the ring tinted, the number recoloured)
	  Screen.Callout         "1 Minute Left!" / "30 Seconds Left!" when the time left crosses 60 s / 30 s (or
	                         the server's OneMinuteLeft call-out): slides in from the right, holds, slides out.
	                         (2026-10-06, user request) It shares the kill banner's slot under the leaderboard and
	                         comes first: the banner line showing gives way at once (one that only just popped in
	                         shows again afterwards), and no banner line starts until the call-out has gone; lines
	                         waiting behind it don't go stale meanwhile
	  Screen.SpecialPrompt   the small notifications: "Special Ability! Press F" when the special becomes ready
	                         (the device's key; "Special Ability Ready!" on touch) and the HUD's short call-outs
	                         (GO!, OVERTIME!, Toast / Banner texts), one at a time; the pill fits the words
	Hidden while the HUD is (Visible = false: the map, a menu, splatted); the time call-outs only fire while the
	round runs (Live), never in overtime.

		HudCallouts.new(screenRoot) -> HudCallouts?          nil when the screen has none of the parts
		:Banner(text, kind?, now)    :Notify(text, now, hold?, priority?)    :TimeCallout(seconds, now)
		:Step(frame, state)          state: { Visible, Remaining?, Live, Overtime, SpecialReady, SpecialKey }
		:HasBanner() / :HasCallout() / :HasPrompt()    :Reset()    :Inspect()    :Destroy()
	(2026-10-09, user request: gooey splats become ink splats, everything at 1/4 speed; reference/ui_motion/PLAN.md
	§4.5) The kill banner's motion is "Splat" (InkSplat; the screen attribute MotionStyle = "Goo" brings back the jelly
	pop above): it lands as a splat turning into its tilt and throws droplets, the title stamps, it holds STILL (no
	float, no squash), then dries out (a little smaller, fading; UI/Fade). A chain take-over punches it, throws new
	droplets and stamps the title again. The countdown, call-outs and prompt are unchanged. Reduced motion: fades.
	(weekly quests, client helper 2026-10-10; reference/quests/PLAN.md §5.1, CONTRACT.md §6) Screen.Callout also shows
	"QUEST COMPLETE!" for the viewer's own completed quest, with the quest's text under the pill (QuestText) and the
	reward counting up as its coins land on a gold tag at the pill's corner (QuestReward, "+500 Coins"); both built
	here, hidden until then. It starts when the eruption does (QuestController.QuestEvents.Started: FXController's
	QuestBurst, so after a respawn too), counts with QuestEvents.Counted and stays until the coins are in (Finished) plus
	a moment (at least QuestHold, at most QUEST_MAX). It takes the slot like the time call-outs (the kill banner waits);
	a time call-out cuts in and the quest call-out comes back after it. Several queue. A screen without the call-out
	shows "QUEST COMPLETE! +500 Coins" in the notification pill instead. Eruptions from the lobby puppet have no HUD.
	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) While QuestController's QuestToast is bound
	(QuestEvents.hasBanner: the "Quest Completed" banner on its own screen) none of this is queued: the banner shows it.
		:QuestComplete(info, now)   info { Key, Text, Amount, Kind }   :QuestCount(key, counted, now)   :QuestDone(key, now)
	(2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §2; gated on the screen's Redesign = true attribute, read
	when it binds: without it everything above is unchanged) The call-out, the countdown and the notification pill move
	on the InkSplat kit like the kill banner (decoration: the kit's 1/4 speed; the preview's drawCallout /
	drawCountdown / drawPrompt, reference/hud_redesign/preview/src/hud.js):
	  Callout        a Panel landing where it sits (x0.6 -> x1.04 -> x1, turning in 4 degrees, fading in; no slide), its
	                 words stamping in from x1.5 just after (0.16 s); it holds CalloutHold once landed, then dries (x0.85
	                 while fading). The slot sharing above is unchanged; the slot is held longer (0.96 s in, 0.64 s out)
	  Countdown      a Panel landing when it first appears; every second the number stamps from x1.45 and the whole
	                 ring punches x1.1; red from 3 as today (the ring's tint), the number in the damage numbers' red
	                 gradient
	  SpecialPrompt  a Panel landing; it dries away (a line cut short by a more important one clears in PROMPT_OUT);
	                 while it shows the special's prompt a soft shine sweeps the pill every 2 s (a native band: a white
	                 rounded frame under a moving UIGradient, Archivable = false)
	Like the banner they fade (UI/Fade) as they land and dry, writing only when the amount changes; a part writes its
	look again whenever it shows after being hidden (a screen transition may have written it back meanwhile). One
	UIScale per part: PolishScale (call-out, countdown, its number and ring, pill), SlamScale (the call-out's words).
	Reduced motion: fades only. The looks are pure (specs): HudCallouts.calloutLook / countdownLook / promptLook /
	promptShine.
	(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/PLAN.md M12 / M13, D20; the preview's hud.js at 1x speed)
	Feature-detected per part, so the parked templates keep everything above:
	  Countdown  the new look when Countdown's RingTint attribute is a Color3 (that tint), or when the ScreenGui's Layout
	             is "GameplayHUDNew" and RingTint isn't false (the clock's red #ff4b4b). The ring (white art) wears the
	             tint the whole time it counts; the box stamps on (Stamp at half speed); every second the number stamps
	             from x1.6 and the box pulses x1.08; the number turns pale red (#ffd0d0) from 3; at 0 the box grows x1.5
	             while it fades (0.5 s) and a white ink ring bursts out of it with droplets. Its number is "Number" (or
	             the Figma import's "Count").
	  Callout    the new look when Callout has Team and Rest (text labels or designer text frames) and no Label: one
	             line centred on the frame, laid out from the words' text bounds (TextService, the FredokaOne line at
	             the labels' height). :TeamCallout(word, ink, rest, now) ("Magenta" + "Took Your Flag!"): the team word
	             in that ink (its UIGradient light -> ink -> dark, its Shadow a dark ink) stamps in over a translucent
	             slime blob (Callout.Blob if the template has one, else a tinted InkSplat splat) with droplets, the rest
	             slides in 70 px; it holds CalloutHold (from its start) and drips away (falls 26 px while it fades,
	             0.45 s). The other call-outs (1 Minute Left!, QUEST COMPLETE!) show in Rest alone, centred.
	  HudCallouts.inkName(teamId, palette?) -> string   the palette's ink name ("Magenta"); TeamConfig has no helper.
	  The match HUD's Store:TeamName(teamId) already reads the team folder's DisplayName (the same name).
	(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/announce/CHANGES.md; PLAN §7, D10 / D14 / D23) On a
	Design = "Final" template (read when it binds) the announcement plate (GameplayHUDNew.Final.Announce, lane A) shares
	this spot: the plate, the call-out, the kill banner and the countdown ring show one at a time, through attributes on
	the Screen frame: this module writes SpotCallout / SpotBanner / SpotCountdown, Announce writes SpotPlate /
	SpotPlateFlag. Without Design = "Final" nothing below applies.
	  - no SpecialPrompt pill: the special's prompt is Announce's lane B; the other notifications (GO!, OVERTIME!, Toast /
	    Banner texts) show in the call-out like the time call-outs (Rest alone, centred)
	  - :TeamCallout shows nothing (the plate shows the CTF flag lines); :Banner skips "Splat Streak xN" (D10)
	  - a kill-banner line never starts while a plate is up or the countdown runs, and gives way when a flag plate
	    comes in or the countdown starts (one that only just popped in shows again after the plate); the wait behind a
	    plate doesn't count toward going stale
	  - a call-out waits while a flag plate is up (any other plate gives way to it); a quest call-out waits for any plate
	  - the countdown ring waits while a plate, a call-out or a kill-banner line is up, and lands again after
	  - (2026-10-22, the user: the announcement takes the kill banner's look, in one stack) while the announcement stack
	    is bound (the Screen frame's AnnounceStack attribute) a kill-banner line goes to it, appended to the
	    AnnounceStackInbox attribute ("kind \t now \t text", one a line), instead of showing here
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig) -- (2026-10-16) inkName
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local HudMotion = require(script.Parent.Parent.HudMotion) -- (2026-10-11, HUD redesign) the stamp / punch curves

-- (weekly quests) QuestController.QuestEvents, when there (the eruption's call-out moments); optional
local QuestEvents: any = (function(): any
	local controllers = script.Parent.Parent.Parent.Parent
	local unit = if controllers ~= nil then controllers:FindFirstChild("QuestController") else nil
	local module = if unit ~= nil then unit:FindFirstChild("QuestEvents") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end)()

export type FrameInfo = {
	Now: number,
	Dt: number,
	[string]: any,
}

export type State = {
	Visible: boolean, -- the gameplay HUD shows (no map, menu or death screen)
	Remaining: number?, -- seconds left in the round (GameplayScreen.remaining)
	Live: boolean, -- the round runs (Playing / FinalPhase)
	Overtime: boolean,
	SpecialReady: boolean,
	SpecialKey: string, -- the special's key on this device ("" on touch)
}

type Item = {
	Text: string,
	Kind: string,
	Hold: number,
	Priority: number,
	At: number, -- queued at
}

-- (weekly quests) a completed quest's call-out
type QuestItem = {
	Key: string,
	Text: string,
	Amount: number,
	Kind: string,
	Counted: number, -- coins landed so far
	DoneAt: number?, -- every coin in
	At: number, -- queued at
}

type Showing = {
	Text: string,
	Kind: string,
	Started: number,
	Ends: number, -- the hold ends (then the way out)
	Priority: number,
	PunchAt: number?, -- (2026-10-08) a chain line took over: the banner punches and the title slams again
	Cut: boolean?, -- (2026-10-09) a time call-out took the slot: it clears quickly (BANNER_OUT); (2026-10-11, HUD
	-- redesign) a notification cut short by a more important one: it clears in PROMPT_OUT
	-- (2026-10-16, GameplayHUDNew) a team call-out's word, its ink and the rest of the line
	Word: string?,
	Ink: Color3?,
	Rest: string?,
}

local HudCallouts = {}
HudCallouts.__index = HudCallouts

HudCallouts.BannerHold = 1.55 -- seconds the banner stays (after its pop in)
HudCallouts.CountdownFrom = 10
HudCallouts.RedFrom = 3 -- the countdown turns red from this second (user request: "3 seconds left")
HudCallouts.CalloutHold = 2.6
HudCallouts.PromptHold = 2.4
HudCallouts.SpecialHold = 3.2
HudCallouts.Marks = table.freeze({ 60, 30 }) -- seconds left with a call-out
HudCallouts.MarkText = table.freeze({ [60] = "1 Minute Left!", [30] = "30 Seconds Left!" } :: { [number]: string })
-- (weekly quests, 2026-10-10)
HudCallouts.QuestTitle = "QUEST COMPLETE!"
HudCallouts.QuestHold = 2.6 -- seconds the quest call-out holds at least (after its slide in)

local BANNER_IN = 0.36 -- (2026-10-08) the pop in
local BANNER_OUT = 0.24 -- the lift away
local BANNER_RISE = 0.04 -- of the screen's height: it rises into place from this far below
local BANNER_LIFT = 0.03 -- and leaves this far up
local TITLE_DELAY = 0.07 -- the title slams in this long after the banner starts
local TITLE_SLAM = 0.24
local PUNCH_TIME = 0.32 -- a chain take-over's punch
local BANNER_GAP = 0.08
local BANNER_STALE = 3 -- a line still waiting after this long is dropped
local BANNER_QUEUE = 4
local BANNER_REPLAY = 0.6 -- a line cut by a time call-out this soon after its pop in shows again afterwards
local CALLOUT_IN = 0.38
local CALLOUT_OUT = 0.3
local CALLOUT_SLIDE = 0.45 -- of the call-out's own width
local MARK_LATE = 3 -- a mark crossed more than this long ago (a late join) is skipped
local PROMPT_IN = 0.24
local PROMPT_OUT = 0.18
local PROMPT_MIN = 0.7 -- a notification shows at least this long before a more important one cuts in
local PROMPT_QUEUE = 4
local NUMBER_POP = 0.32
local RING_PULSE = 0.4
local GREEN_RING = Color3.new(1, 1, 1) -- the ring picture's own green
local RED_RING = Color3.fromRGB(255, 46, 89) -- times the picture's pale green: about the HUD's red
local RED = Color3.fromRGB(238, 42, 70) -- the HUD's red (the timer's last ten seconds)
local SPECIAL_KIND = "Special"
local PROMPT_FONT = Enum.Font.FredokaOne
-- (2026-10-09) the banner's Splat motion (InkSplat, 1/4 speed; PLAN seconds)
local BANNER_LAND: InkSplat.Preset = { From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 18 }
local BANNER_TITLE_AT = 0.06 -- the title stamps this long after the banner starts
local BANNER_DROPS_AT = 0.03 -- the droplets fly as it hits
local BANNER_INK = Color3.fromRGB(158, 232, 32) -- the slash art's green (the KillBanner's InkColor attribute wins)
-- (weekly quests, 2026-10-10) the quest call-out
local QUEST_AFTER = 0.7 -- it stays this long after the last coin is in
local QUEST_MAX = 5.5 -- seconds it shows at most
local QUEST_STALE = 8 -- a quest call-out still waiting this long after its coins landed is dropped
local QUEST_QUEUE = 4
local QUEST_GOLD = Color3.fromRGB(255, 212, 70)
local QUEST_INK = Color3.fromRGB(10, 7, 18)
local QUEST_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
-- (2026-10-11, HUD redesign) the call-out, countdown and pill on the kit; "plan s" are the kit's 1x seconds (x TimeScale)
local PANEL = InkSplat.Presets.Panel -- frames that hold things land as Panels (x0.6 -> x1.04 -> x1)
local HIDDEN = 0.001
local CALLOUT_STAMP_AT = 0.04 -- plan s: the call-out's words stamp this long after it starts landing (0.16 s)
local CALLOUT_STAMP_FROM = 1.5 -- from this big
local COUNTDOWN_STAMP_FROM = 1.45 -- each second's number stamps down from this
local COUNTDOWN_PUNCH = 1.1 -- and the whole ring punches to this (the kit's punch)
local SHINE_START = 0.6 -- s: the special prompt's first shine this long after the pill starts landing
local SHINE_PERIOD = 2.0 -- then one every this
local SHINE_SWEEP = 0.6 -- each crossing the pill in this (in-out sine), from 2 band widths left of it to 2 past it
local SHINE_WIDTH = 0.12 -- the band's half width (of the pill's width)
local SHINE_STRENGTH = 0.28
local SHINE_TILT = 10 -- degrees the band leans on screen
local SHINE_ASPECT = 50 / 425 -- the designer's pill (height / width) while it isn't drawn yet
local WHITE = Color3.new(1, 1, 1)
-- the damage numbers' red (CombatTextScreen's RedHit template), top to bottom
local RED_TEXT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(253, 182, 186)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(251, 71, 84)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 15, 35)),
})
-- (2026-10-16, GameplayHUDNew; the preview's hud.js, real seconds at 1x) the countdown
HudCallouts.RingTint = Color3.fromHex("#ff4b4b") -- the clock's red: the ring while it counts (Countdown.RingTint wins)
HudCallouts.HotNumber = Color3.fromHex("#ffd0d0") -- the number from RedFrom (the preview's "hot")
local NEW_LAYOUT = "GameplayHUDNew" -- the ScreenGui's Layout attribute on the new HUD
local NEW_LAND_SPEED = 2 -- the box stamps on at half speed (Stamp, ts 2)
local NEW_NUMBER_STAMP = 0.5 -- s each second's number stamps (Stamp at 1x) ...
local NEW_PULSE, NEW_PULSE_DECAY = 0.08, 7 -- ... and the box pulses x(1 + 0.08 e^(-7 s))
local NEW_BURST = 0.5 -- s at 0: the box grows to x1.5 while it fades
local NEW_BURST_GROW = 0.5
local NEW_RING_SIZE = 220 / 175 -- the white ink ring's size (of the box) ...
local NEW_RING_WIDTH = 8 / 175 -- ... and its line (of the box's height)
local NEW_RING_SPEED = 1.2 -- the ring bursts at InkSplat.burst x1.2 (real seconds)
local NEW_BURST_DROPS = 10 -- white droplets, from 120 / 175 of the box
-- the call-out
HudCallouts.CalloutDrip = 0.45 -- s it drips away
local NEW_CALLOUT_H = 91 -- design px: the Figma call-out's height (its 666 x 91 frame); px below are 1080p design px
local NEW_FADE_IN = 0.05
local NEW_REST_AT, NEW_REST_IN, NEW_REST_SLIDE = 0.06, 0.3, 70 -- the rest slides in 70 px from 0.06 s, in 0.3 s
local NEW_DRIP_FALL = 26 -- px it falls while it drips away
local NEW_BLOB_ALPHA, NEW_BLOB_TIME = 0.42, 0.9 -- the translucent slime blob behind the team word
local NEW_BLOB_W, NEW_BLOB_H = 140, 77 -- px (radius 70, squashed to 0.55)
local NEW_DROPS_AT, NEW_DROPS_RADIUS = 0.03, 80 -- droplets off the blob (px from its middle)
local NEW_GRADIENT_LIGHT, NEW_GRADIENT_DARK = 0.42, 0.12 -- the team word: ink lightened -> ink -> darkened
local NEW_SHADOW_DARK = 0.55 -- its Shadow copy: the ink this much darker
local NEW_REDUCED_FADE = 0.12
local BLACK = Color3.new(0, 0, 0)

type Fields = {
	_root: Instance,
	_banner: GuiObject?,
	_bannerTitle: GuiObject?,
	_bannerHome: { Rotation: number, Position: UDim2, SlashSize: UDim2? },
	_bannerSlash: GuiObject?, -- (2026-10-08) the banner's art: squash and stretch
	_bannerQueue: { Item },
	_bannerShowing: Showing?,
	_bannerFreeAt: number,
	_countdown: GuiObject?,
	_ring: ImageLabel?,
	_number: GuiObject?,
	_numberColor: Color3,
	_countdownValue: number?,
	_countdownAt: number,
	_countdownEntered: number, -- when the countdown appeared (its ring grows in)
	_callout: GuiObject?,
	_calloutLabel: GuiObject?,
	_calloutHome: UDim2,
	_calloutShowing: Showing?,
	_calloutFreeAt: number, -- (2026-10-06) the banner's slot is the call-out's until then
	_marksShown: { [number]: boolean },
	_lastRemaining: number?,
	_prompt: GuiObject?,
	_promptPill: GuiObject?,
	_promptLabel: GuiObject?,
	_promptHome: { Pill: UDim2, Label: UDim2, Ratio: number, DesignWidth: number },
	_promptQueue: { Item },
	_promptShowing: Showing?,
	_specialWas: boolean?,
	_visible: boolean,
	_now: number,
	_motion: string, -- (2026-10-09) "Splat" | "Goo" (the screen's MotionStyle attribute)
	_bannerSpray: InkSplat.Spray?,
	_bannerSprayedAt: number,
	_bannerFade: number, -- the banner's last Fade.apply amount (-1: not applied)
	_bannerInk: Color3,
	-- (weekly quests, 2026-10-10)
	_questQueue: { QuestItem },
	_questShowing: QuestItem?,
	_questInbox: { { [string]: any } },
	_questText: TextLabel?,
	_questReward: TextLabel?,
	_questConnections: { any },
	_questShown: string, -- the reward tag's words shown
	-- (2026-10-11, HUD redesign)
	_redesign: boolean, -- the screen's Redesign attribute when it bound
	_turns: { [GuiObject]: number }, -- the call-out's, countdown's and pill's authored Rotation
	_fades: { [GuiObject]: number }, -- the Fade amount last written per part (nil: write the next one)
	_redGradient: UIGradient?, -- the countdown number's red (enabled from 3)
	_shine: Frame?, -- the pill's shine band
	_shineGradient: UIGradient?,
	-- (2026-10-16, GameplayHUDNew)
	_newCountdown: boolean, -- the countdown's new look (RingTint / Layout)
	_ringTint: Color3,
	_burstAt: number?, -- the countdown hit 0: the box bursts from here
	_burstRing: Frame?, -- the white ink ring (runtime, Archivable = false)
	_newCallout: boolean, -- Callout has Team + Rest and no Label
	_calloutTeam: GuiObject?,
	_calloutRest: GuiObject?,
	_teamHome: { Position: UDim2, Size: UDim2, Rotation: number, Align: Enum.TextXAlignment },
	_restHome: { Position: UDim2, Size: UDim2, Align: Enum.TextXAlignment },
	_teamGradient: UIGradient?,
	_teamGradientColor: ColorSequence?, -- its authored colours
	_teamShadowColor: Color3?,
	_blob: ImageLabel?,
	_blobMade: boolean, -- the blob is ours (destroyed with us)
	_blobHome: UDim2,
	_calloutAspect: number, -- the call-out's width / height
	_calloutSprayed: number, -- the showing call-out's droplets went (its Started)
	_quickSpray: InkSplat.Spray?, -- droplets at 1x (stepped on now x TimeScale)
	_line: { Team: UDim2, Rest: UDim2, BlobX: number }?, -- the showing line's layout
	_captured: { GuiObject }, -- parts this module captured for Fade (forgotten on Destroy)
	-- (2026-10-21, FinalGameplayHUD)
	_final: boolean, -- the screen's Design is "Final" (read when it bound): the plate shares the spot, no pill
	_calloutPending: Showing?, -- a call-out waiting for a flag plate to go
	_countdownHeld: boolean, -- the ring waited for the spot (it lands again when it comes back)
	_plateFreeAt: number, -- the last frame a plate was up (the banner's wait behind it doesn't go stale)
}

export type HudCallouts = typeof(setmetatable({} :: Fields, HudCallouts))

-- (2026-10-11, HUD redesign) A part's look at one instant (the pure looks below)
export type Look = {
	Scale: number, -- the part's PolishScale
	Rotation: number, -- degrees added to its authored Rotation
	Alpha: number, -- 0 hidden .. 1 shown (UI/Fade)
	Inner: number, -- its words' / number's own scale (the call-out's Label, the countdown's Number); 1 for the pill
}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function easeOutBack(t: number, overshoot: number?): number
	local c1 = overshoot or 1.70158
	local c3 = c1 + 1
	local u = t - 1
	return 1 + c3 * u * u * u + c1 * u * u
end

local function easeOutCubic(t: number): number
	local u = 1 - t
	return 1 - u * u * u
end

local function easeInCubic(t: number): number
	return t * t * t
end

local function setVisible(gui: GuiObject?, visible: boolean)
	if gui ~= nil and gui.Visible ~= visible then
		gui.Visible = visible
	end
end

local function setScale(gui: GuiObject?, value: number)
	if gui ~= nil then
		local scale = Ui.scaleOf(gui, "PolishScale")
		if math.abs(scale.Scale - value) > 1e-4 then
			scale.Scale = value
		end
	end
end

-- (weekly quests) Thousands commas: 1500 -> "1,500".
local function commas(n: number): string
	local text = tostring(math.floor(n))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (sign or "") .. out
end

-- (weekly quests) The reward tag: "+500 Coins" (the coins landed so far).
function HudCallouts.questRewardText(counted: number, kind: string?): string
	local word = if kind == nil or kind == "Coins" then "Coins" elseif kind == "Xp" then "XP" else kind
	return "+" .. commas(math.max(0, counted)) .. " " .. word
end

-- (weekly quests) A label of the quest call-out, built under Screen.Callout (hidden until a quest shows).
local function questLabel(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3, stroke: number, rotation: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = size
	label.Rotation = rotation
	label.BackgroundTransparency = 1
	label.FontFace = QUEST_FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = ""
	label.ZIndex = 4
	label.Visible = false
	local line = Instance.new("UIStroke")
	line.Color = QUEST_INK
	line.Thickness = stroke
	line.LineJoinMode = Enum.LineJoinMode.Round
	line:SetAttribute("BaseThickness", stroke) -- UiScale scales it with the screen
	line.Parent = label
	label.Parent = parent
	return label
end

-- The width of `text` in FredokaOne at 100 px (for the prompt pill's fit).
local function textWidth(text: string): number
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, PROMPT_FONT, Vector2.new(100000, 1000))
	end)
	return if ok then size.X else 50 * #text
end

------------------------------------------------------------------------------------------------
-- (2026-10-16, GameplayHUDNew) the ink name, the call-out's line and the new looks (pure)
------------------------------------------------------------------------------------------------

-- The ink name of team `teamId` (1 or 2) in `palette`: a TeamConfig palette, its Id ("LimeMagenta"), or the team's
-- ink colour (the palette whose ink for that team it is); default TeamConfig.DefaultPaletteId. "" when unknown.
function HudCallouts.inkName(teamId: number, palette: (TeamConfig.Palette | string | Color3)?): string
	local found: TeamConfig.Palette? = nil
	if type(palette) == "table" then
		found = palette :: TeamConfig.Palette
	else
		local id = if type(palette) == "string" then palette else TeamConfig.DefaultPaletteId
		for _, entry in TeamConfig.Palettes do
			if typeof(palette) == "Color3" then
				local ink = entry.Colors[teamId]
				if ink ~= nil and ink:ToHex() == (palette :: Color3):ToHex() then
					found = entry
					break
				end
			elseif entry.Id == id then
				found = entry
				break
			end
		end
		if found == nil and typeof(palette) == "Color3" then
			local blind = TeamConfig.ColorblindPalette
			local ink = blind.Colors[teamId]
			if ink ~= nil and ink:ToHex() == (palette :: Color3):ToHex() then
				found = blind
			end
		end
	end
	if found == nil then
		return ""
	end
	return (found :: TeamConfig.Palette).Names[teamId] or ""
end

-- The team word's colours: the ink lightened at the top, the ink, a little darker at the bottom (UIGradient at 90).
function HudCallouts.inkGradient(ink: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, ink:Lerp(WHITE, NEW_GRADIENT_LIGHT)),
		ColorSequenceKeypoint.new(0.5, ink),
		ColorSequenceKeypoint.new(1, ink:Lerp(BLACK, NEW_GRADIENT_DARK)),
	})
end

-- FredokaOne's line height per point of text size (TextService; ~1.2 on Roblox).
local lineFactor: number? = nil
local function lineHeight(): number
	if lineFactor == nil then
		local ok, size = pcall(function(): Vector2
			return TextService:GetTextSize("Hg", 100, PROMPT_FONT, Vector2.new(100000, 1000))
		end)
		lineFactor = if ok and size.Y > 0 then size.Y / 100 else 1
	end
	return lineFactor :: number
end

export type CalloutLine = {
	TeamRight: number, -- the team word's right edge (the call-out's width units: 0 = its left edge, 1 = its right)
	RestLeft: number, -- where the rest of the line starts
	TeamWidth: number,
	RestWidth: number,
	TeamCentre: number, -- the team word's middle (the blob, the droplets)
}

-- The call-out's one line, centred on the frame, in its width units: `word` (may be "") then " " .. `rest`, both drawn
-- `height` high (the labels' share of the frame's height) on a frame `aspect` (width / height) wide. The widths are the
-- FredokaOne line at that height (what the labels' TextBounds read once drawn).
function HudCallouts.calloutLine(word: string, rest: string, height: number, aspect: number): CalloutLine
	local perPoint = height / math.max(aspect, 1e-3) / lineHeight() / 100 -- width units per TextService px at 100
	local teamWidth = if word ~= "" then textWidth(word) * perPoint else 0
	local space = if word ~= "" and rest ~= "" then textWidth(" ") * perPoint else 0
	local restWidth = if rest ~= "" then textWidth(rest) * perPoint else 0
	local left = 0.5 - (teamWidth + space + restWidth) / 2
	return {
		TeamRight = left + teamWidth,
		RestLeft = left + teamWidth + space,
		TeamWidth = teamWidth,
		RestWidth = restWidth,
		TeamCentre = left + teamWidth / 2,
	}
end

export type NewCalloutLook = {
	Alpha: number, -- the whole line (0 hidden .. 1 shown)
	Fall: number, -- design px it has fallen (dripping away)
	TeamScale: number, -- the team word's stamp
	TeamRotation: number, -- degrees added to its authored turn
	RestSlide: number, -- design px the rest still sits to the right
	RestAlpha: number, -- of the line's alpha
	BlobScale: number, -- the slime blob behind the team word
	BlobAlpha: number, -- 0 .. NEW_BLOB_ALPHA
}

-- The new call-out `age` s after it starts and `outAge` s into its drip (nil: holding). Reduced motion: fades only.
function HudCallouts.newCalloutLook(age: number, outAge: number?, reduced: boolean?): NewCalloutLook
	local alpha, fall = 1, 0
	local teamScale, teamRotation, restSlide, restAlpha = 1, 0, 0, 1
	local blobScale, blobAlpha = 1, 0
	if reduced then
		alpha = math.clamp(age / NEW_REDUCED_FADE, 0, 1)
	else
		alpha = math.min(1, math.max(age, 0) / NEW_FADE_IN)
		-- the team word: the kit's Stamp at 1x (x1.6 -> x0.96 -> 1, turning in 6 degrees)
		local stamp = InkSplat.land(age * InkSplat.TimeScale, InkSplat.Presets.Stamp, 1)
		teamScale = if age <= 0 then InkSplat.Presets.Stamp.From else stamp.Scale
		teamRotation = stamp.Rotation
		local slide = easeOutCubic(clamp01((age - NEW_REST_AT) / NEW_REST_IN))
		restSlide = NEW_REST_SLIDE * (1 - slide)
		restAlpha = slide
		-- the slime blob splats out (x0.25 -> x1.08 -> 1) and fades
		if age >= 0 and age < NEW_BLOB_TIME then
			blobScale = if age < 0.1
				then 0.25 + (1.08 - 0.25) * (1 - (1 - age / 0.1) ^ 4)
				else 1.08 + (1 - 1.08) * easeOutCubic(clamp01((age - 0.1) / 0.15))
			local a = if age < 0.04 then age / 0.04 else 1 - clamp01((age - NEW_BLOB_TIME * 0.45) / (NEW_BLOB_TIME * 0.55))
			blobAlpha = NEW_BLOB_ALPHA * a
		end
	end
	if outAge ~= nil and outAge > 0 then
		local k = clamp01(outAge / HudCallouts.CalloutDrip)
		alpha *= 1 - k
		if not reduced then
			fall = NEW_DRIP_FALL * k * k
		end
	end
	return {
		Alpha = alpha,
		Fall = fall,
		TeamScale = math.max(teamScale, HIDDEN),
		TeamRotation = teamRotation,
		RestSlide = restSlide,
		RestAlpha = restAlpha,
		BlobScale = blobScale,
		BlobAlpha = blobAlpha,
	}
end

export type NewCountdownLook = {
	Scale: number, -- the box (ring + number)
	Rotation: number,
	Alpha: number,
	Number: number, -- the number's own stamp
}

-- The new countdown `landAge` s after it first showed, `secondAge` s into its current second; `burstAge` s after it hit 0
-- (nil: counting). Reduced motion: fades only.
function HudCallouts.newCountdownLook(landAge: number, secondAge: number, burstAge: number?, reduced: boolean?): NewCountdownLook
	if burstAge ~= nil then
		local u = clamp01(burstAge / NEW_BURST)
		return { Scale = if reduced then 1 else 1 + NEW_BURST_GROW * u, Rotation = 0, Alpha = 1 - u, Number = 1 }
	end
	if reduced then
		return { Scale = 1, Rotation = 0, Alpha = math.clamp(landAge / NEW_REDUCED_FADE, 0, 1), Number = 1 }
	end
	local stamp = InkSplat.Presets.Stamp
	local land = InkSplat.land(landAge * InkSplat.TimeScale / NEW_LAND_SPEED, stamp, 1)
	local landScale = if landAge <= 0 then stamp.From else land.Scale
	local pulse = 1 + NEW_PULSE * math.exp(-math.max(secondAge, 0) * NEW_PULSE_DECAY)
	local number = 1
	if secondAge >= 0 and secondAge < NEW_NUMBER_STAMP then
		number = if secondAge == 0 then stamp.From else InkSplat.land(secondAge * InkSplat.TimeScale, stamp, 1).Scale
	end
	return {
		Scale = math.max(landScale * pulse, HIDDEN),
		Rotation = land.Rotation,
		Alpha = land.Alpha,
		Number = math.max(number, HIDDEN),
	}
end

------------------------------------------------------------------------------------------------
-- (2026-10-11, HUD redesign) the looks on the kit (pure) and their timing
------------------------------------------------------------------------------------------------

-- A stamp `age` s after it starts (HudMotion.stamp, the kit's Stamp from `from`): on its very first frame it is already
-- at `from` (never one frame at rest first); 1 outside it.
local function stamped(age: number, from: number): number
	if age < 0 or age >= HudMotion.stampEnd() then
		return 1
	end
	return if age == 0 then from else HudMotion.stamp(age, from)
end

-- The call-out `age` s after it starts: a Panel landing, its words stamping in from x1.5 just after (hidden before),
-- and `outAge` s after its hold ended (nil: holding) drying (x0.85 while fading). Reduced motion: fades only.
function HudCallouts.calloutLook(age: number, outAge: number?, reduced: boolean?): Look
	local land = InkSplat.land(age, PANEL, 1, nil, reduced)
	local scale, alpha = land.Scale, land.Alpha
	if outAge ~= nil and outAge > 0 then
		local dry = InkSplat.dry(outAge, reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	local inner = 1
	if not reduced then
		local stampAge = age - InkSplat.scaled(CALLOUT_STAMP_AT)
		inner = if stampAge < 0 then HIDDEN else stamped(stampAge, CALLOUT_STAMP_FROM)
	end
	return { Scale = math.max(scale, HIDDEN), Rotation = land.Rotation, Alpha = alpha, Inner = inner }
end

-- The countdown `landAge` s after it first showed (a Panel landing) and `secondAge` s into its current second: the
-- whole ring punches x1.1 (Scale) and the number stamps from x1.45 (Inner). Reduced motion: fades in only.
function HudCallouts.countdownLook(landAge: number, secondAge: number, reduced: boolean?): Look
	local land = InkSplat.land(landAge, PANEL, 1, nil, reduced)
	local punch = if reduced then 1 else HudMotion.punch(secondAge, COUNTDOWN_PUNCH)
	local number = if reduced then 1 else stamped(secondAge, COUNTDOWN_STAMP_FROM)
	return { Scale = math.max(land.Scale * punch, HIDDEN), Rotation = land.Rotation, Alpha = land.Alpha, Inner = number }
end

-- The notification pill `age` s after it starts: a Panel landing, and `outAge` s after its hold ended drying (a line
-- `cut` short by a more important one dries in PROMPT_OUT). Reduced motion: fades only.
function HudCallouts.promptLook(age: number, outAge: number?, cut: boolean?, reduced: boolean?): Look
	local land = InkSplat.land(age, PANEL, 1, nil, reduced)
	local scale, alpha = land.Scale, land.Alpha
	if outAge ~= nil and outAge > 0 then
		local dry = InkSplat.dry(outAge * (if cut then InkSplat.dryEnd() / PROMPT_OUT else 1), reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	return { Scale = math.max(scale, HIDDEN), Rotation = land.Rotation, Alpha = alpha, Inner = 1 }
end

-- The special prompt's shine `age` s after the pill starts: where the band's middle is across the pill (0 its left
-- edge, 1 its right; nil: no sweep now). The first sweep SHINE_START in, then one every SHINE_PERIOD.
function HudCallouts.promptShine(age: number): number?
	local since = age - SHINE_START
	if since < 0 then
		return nil
	end
	local into = since % SHINE_PERIOD
	if into >= SHINE_SWEEP then
		return nil
	end
	local u = into / SHINE_SWEEP
	u = -(math.cos(math.pi * u) - 1) / 2 -- in-out sine
	return -2 * SHINE_WIDTH + (1 + 4 * SHINE_WIDTH) * u
end

-- The call-out's way in / out: the Panel landing and the kit's drying, else today's slide.
local function calloutIn(self: HudCallouts): number
	if self._newCallout then
		return 0 -- (2026-10-16, GameplayHUDNew) the hold counts from its start (the preview's 2.6 s)
	end
	return if self._redesign then InkSplat.landEnd(PANEL) else CALLOUT_IN
end

local function calloutOut(self: HudCallouts): number
	if self._newCallout then
		return HudCallouts.CalloutDrip
	end
	return if self._redesign then InkSplat.dryEnd() else CALLOUT_OUT
end

-- A quest call-out shows QUEST_MAX at most, plus however much longer the landing takes than the slide.
local function questMax(self: HudCallouts): number
	return QUEST_MAX + (calloutIn(self) - CALLOUT_IN)
end

-- The pill's way in / out: the Panel landing and the kit's drying (a cut line: PROMPT_OUT), else today's pop.
local function promptIn(self: HudCallouts): number
	return if self._redesign then InkSplat.landEnd(PANEL) else PROMPT_IN
end

local function promptOut(self: HudCallouts, showing: Showing?): number
	if not self._redesign or (showing ~= nil and showing.Cut) then
		return PROMPT_OUT
	end
	return InkSplat.dryEnd()
end

local function setRotation(gui: GuiObject?, value: number)
	if gui ~= nil and math.abs(gui.Rotation - value) > 1e-3 then
		gui.Rotation = value
	end
end

local function setNamedScale(gui: GuiObject?, name: string, value: number)
	if gui ~= nil then
		local scale = Ui.scaleOf(gui, name)
		if math.abs(scale.Scale - value) > 1e-4 then
			scale.Scale = value
		end
	end
end

-- Fades `part` to `alpha` from its captured look (UI/Fade), writing only when it changes. A part shows again after it
-- was hidden with a fresh write (a screen transition may have written its look back meanwhile).
local function fadeTo(self: HudCallouts, part: GuiObject, alpha: number)
	local amount = math.clamp(1 - alpha, 0, 1)
	local last = self._fades[part]
	if last == nil or math.abs(amount - last) > 1e-3 then
		self._fades[part] = amount
		Fade.apply(part, amount)
	end
end

-- Hides a part (the redesign writes its fade again when it shows).
local function hidePart(self: HudCallouts, part: GuiObject?)
	setVisible(part, false)
	if part ~= nil and self._redesign then
		self._fades[part] = nil
	end
end

-- The parts the redesign drives: their authored turn, the countdown number's red gradient, the pill's shine band
-- (runtime, Archivable = false), and their Fade looks (captured last, so the band fades with its pill).
local function setUpRedesign(self: HudCallouts)
	for _, part in { self._callout, self._countdown, self._prompt } do
		if part ~= nil then
			self._turns[part] = part.Rotation
		end
	end
	local text = Ui.textLabel(self._number)
	if text ~= nil and text:FindFirstChildOfClass("UIGradient") == nil then
		local gradient = Instance.new("UIGradient")
		gradient.Name = "RedGradient"
		gradient.Archivable = false
		gradient.Color = RED_TEXT
		gradient.Rotation = 90
		gradient.Enabled = false
		gradient.Parent = text
		self._redGradient = gradient
	end
	local pill = self._promptPill
	if pill ~= nil then
		local shine = Instance.new("Frame")
		shine.Name = "HudShine"
		shine.Archivable = false
		shine.BackgroundColor3 = WHITE
		shine.BackgroundTransparency = 0
		shine.BorderSizePixel = 0
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(0.5, 0.5)
		shine.Size = UDim2.fromScale(1, 1)
		shine.ZIndex = pill.ZIndex
		shine.Active = false
		shine.Selectable = false
		shine.Visible = false
		shine:SetAttribute("InkSplatFx", true)
		local round = pill:FindFirstChildOfClass("UICorner")
		local corner = Instance.new("UICorner")
		corner.CornerRadius = if round ~= nil then round.CornerRadius else UDim.new(0.5, 0)
		corner.Archivable = false
		corner.Parent = shine
		local band = Instance.new("UIGradient")
		band.Archivable = false
		band.Color = ColorSequence.new(WHITE)
		band.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5 - SHINE_WIDTH, 1),
			NumberSequenceKeypoint.new(0.5, 1 - SHINE_STRENGTH),
			NumberSequenceKeypoint.new(0.5 + SHINE_WIDTH, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		band.Offset = Vector2.new(-1, 0)
		band.Parent = shine
		shine.Parent = pill
		self._shine = shine
		self._shineGradient = band
	end
	for _, part in { self._callout, self._countdown, self._prompt } do
		if part ~= nil then
			Fade.capture(part)
		end
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-16, GameplayHUDNew) the new countdown and call-out: set-up and the call-out's line
------------------------------------------------------------------------------------------------

-- The text labels a word is drawn with: the label itself, or a designer text frame's Text + Shadow.
local function textLabelsOf(node: Instance?): { TextLabel }
	local labels: { TextLabel } = {}
	if node == nil then
		return labels
	end
	if node:IsA("TextLabel") then
		table.insert(labels, node)
	end
	for _, name in { "Text", "Shadow" } do
		local child = node:FindFirstChild(name)
		if child ~= nil and child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	return labels
end

local function setAlign(node: Instance?, align: Enum.TextXAlignment)
	for _, label in textLabelsOf(node) do
		if label.TextXAlignment ~= align then
			label.TextXAlignment = align
		end
	end
end

-- The shadow copy of a designer text frame (Frame { Shadow, Text }), if any.
local function shadowOf(node: Instance?): TextLabel?
	local shadow = if node ~= nil then node:FindFirstChild("Shadow") else nil
	return if shadow ~= nil and shadow:IsA("TextLabel") then shadow else nil
end

-- The new countdown's tint: Countdown.RingTint (a Color3; false = the old look), else the clock's red on the new layout.
local function newCountdownTint(countdown: GuiObject?, gui: Instance?): Color3?
	if countdown == nil then
		return nil
	end
	local tint = countdown:GetAttribute("RingTint")
	if typeof(tint) == "Color3" then
		return tint
	end
	if tint ~= false and gui ~= nil and gui:GetAttribute("Layout") == NEW_LAYOUT then
		return HudCallouts.RingTint
	end
	return nil
end

local function capture(self: HudCallouts, part: GuiObject)
	if table.find(self._captured, part) == nil then
		Fade.capture(part)
		table.insert(self._captured, part)
	end
end

-- The parts of the new look: the ring's tint, the countdown's white ink ring (runtime), the call-out's words and their
-- homes, the team word's gradient, the slime blob, the 1x droplets.
local function setUpNew(self: HudCallouts, gui: Instance?)
	local root = self._root
	local countdown = self._countdown
	local tint = newCountdownTint(countdown, gui)
	if countdown ~= nil and tint ~= nil then
		self._newCountdown = true
		self._ringTint = tint
		if self._ring ~= nil then
			(self._ring :: ImageLabel).ImageColor3 = tint
		end
		if self._turns[countdown] == nil then
			self._turns[countdown] = countdown.Rotation
		end
		capture(self, countdown)
		local ring = Instance.new("Frame")
		ring.Name = "CountdownBurst"
		ring.Archivable = false
		ring.BackgroundTransparency = 1
		ring.BorderSizePixel = 0
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = countdown.Position
		ring.Size = UDim2.fromScale(countdown.Size.X.Scale * NEW_RING_SIZE, countdown.Size.Y.Scale * NEW_RING_SIZE)
		ring.ZIndex = countdown.ZIndex + 1
		ring.Active = false
		ring.Visible = false
		ring:SetAttribute("InkSplatFx", true)
		local aspect = countdown:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect ~= nil then
			local copy = Instance.new("UIAspectRatioConstraint")
			copy.AspectRatio = aspect.AspectRatio
			copy.Parent = ring
		end
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local line = Instance.new("UIStroke")
		line.Color = WHITE
		line.Thickness = 8
		line.Transparency = 1
		line.Parent = ring
		ring.Parent = countdown.Parent or root
		self._burstRing = ring
	end
	local callout = self._callout
	local team, rest = Ui.gui(callout, "Team"), Ui.gui(callout, "Rest")
	if callout ~= nil and team ~= nil and rest ~= nil and self._calloutLabel == nil then
		self._newCallout = true
		self._calloutTeam = team
		self._calloutRest = rest
		local teamText = Ui.textLabel(team)
		local restText = Ui.textLabel(rest)
		self._teamHome = {
			Position = team.Position,
			Size = team.Size,
			Rotation = team.Rotation,
			Align = if teamText ~= nil then teamText.TextXAlignment else Enum.TextXAlignment.Right,
		}
		self._restHome = {
			Position = rest.Position,
			Size = rest.Size,
			Align = if restText ~= nil then restText.TextXAlignment else Enum.TextXAlignment.Left,
		}
		local gradient = if teamText ~= nil then teamText:FindFirstChildOfClass("UIGradient") else nil
		self._teamGradient = gradient
		self._teamGradientColor = if gradient ~= nil then gradient.Color else nil
		local shadow = shadowOf(team)
		self._teamShadowColor = if shadow ~= nil then shadow.TextColor3 else nil
		local aspect = callout:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect ~= nil and aspect.AspectRatio > 0 then
			self._calloutAspect = aspect.AspectRatio
		elseif callout.AbsoluteSize.X > 1 and callout.AbsoluteSize.Y > 1 then
			self._calloutAspect = callout.AbsoluteSize.X / callout.AbsoluteSize.Y
		end
		capture(self, callout) -- (the redesign's capture may have done it: the same looks)
		-- the slime blob behind the team word: the template's Callout.Blob, else a tinted InkSplat splat (runtime)
		local blobHome = UDim2.fromScale(NEW_BLOB_W / NEW_CALLOUT_H / self._calloutAspect, NEW_BLOB_H / NEW_CALLOUT_H)
		local blob = callout:FindFirstChild("Blob")
		if blob ~= nil and blob:IsA("ImageLabel") then
			self._blob = blob
			self._blobHome = blob.Size
		else
			local made = Instance.new("ImageLabel")
			made.Name = "Blob"
			made.Archivable = false
			made.BackgroundTransparency = 1
			made.BorderSizePixel = 0
			made.Image = InkSplat.Art.Splats[2]
			made.ScaleType = Enum.ScaleType.Stretch
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Position = UDim2.fromScale(0.5, 0.5)
			made.Size = blobHome
			made.ImageTransparency = 1
			made.ZIndex = math.max(0, math.min(team.ZIndex, rest.ZIndex) - 1)
			made.Active = false
			made.Visible = false
			made:SetAttribute("InkSplatFx", true)
			made.Parent = callout
			self._blob = made
			self._blobMade = true
			self._blobHome = blobHome
		end
	end
	if self._newCallout or self._newCountdown then
		self._quickSpray = InkSplat.Spray.new(InkSplat.layer(root, "InkFx", 15))
	end
end

-- Lays the call-out's one line out: `word` (may be "") in its ink, then `rest`, centred on the frame.
local function layoutCallout(self: HudCallouts, word: string, ink: Color3?, rest: string)
	local team, restNode = self._calloutTeam, self._calloutRest
	if team == nil or restNode == nil then
		return
	end
	local teamHome, restHome = self._teamHome, self._restHome
	local height = if teamHome.Size.Y.Scale > 0 then teamHome.Size.Y.Scale else restHome.Size.Y.Scale
	local line = HudCallouts.calloutLine(word, rest, height, self._calloutAspect)
	Ui.setText(restNode, rest)
	local restWidth = math.max(restHome.Size.X.Scale, line.RestWidth * 1.15)
	local restSize = UDim2.new(restWidth, 0, restHome.Size.Y.Scale, restHome.Size.Y.Offset)
	local restX: number
	if word == "" then
		-- a call-out without a team: the words alone, centred
		setAlign(restNode, Enum.TextXAlignment.Center)
		restX = 0.5 + restWidth * (restNode.AnchorPoint.X - 0.5)
	else
		setAlign(restNode, restHome.Align)
		restX = line.RestLeft + restWidth * restNode.AnchorPoint.X
	end
	restNode.Size = restSize
	local restPosition = UDim2.new(restX, 0, restHome.Position.Y.Scale, restHome.Position.Y.Offset)
	restNode.Position = restPosition
	local teamPosition = teamHome.Position
	if word ~= "" then
		Ui.setText(team, word)
		local teamWidth = math.max(teamHome.Size.X.Scale, line.TeamWidth * 1.15)
		team.Size = UDim2.new(teamWidth, 0, teamHome.Size.Y.Scale, teamHome.Size.Y.Offset)
		setAlign(team, teamHome.Align)
		local teamX = line.TeamRight - teamWidth * (1 - team.AnchorPoint.X)
		teamPosition = UDim2.new(teamX, 0, teamHome.Position.Y.Scale, teamHome.Position.Y.Offset)
		team.Position = teamPosition
		local color = ink or WHITE
		local gradient = self._teamGradient
		if gradient ~= nil then
			gradient.Color = HudCallouts.inkGradient(color)
		else
			Ui.setTextColor(team, color)
		end
		local shadow = shadowOf(team)
		if shadow ~= nil then
			shadow.TextColor3 = color:Lerp(BLACK, NEW_SHADOW_DARK)
		end
	end
	setVisible(team, word ~= "")
	self._line = { Team = teamPosition, Rest = restPosition, BlobX = line.TeamCentre }
end

-- Writes a call-out's words: the new line (Team + Rest), else the Label.
local function writeCallout(self: HudCallouts, showing: Showing)
	if self._newCallout then
		local word = showing.Word or ""
		layoutCallout(self, word, showing.Ink, if word ~= "" then showing.Rest or "" else showing.Text)
	else
		Ui.setText(self._calloutLabel, showing.Text)
	end
end

-- (2026-10-21, FinalGameplayHUD) The shared spot's attributes on the Screen frame (Announce writes SpotPlate*).
local function plateUp(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlate") == true
end

local function plateFlag(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlateFlag") == true
end

-- (2026-10-22) The announcement stack draws the kill-banner lines (GameplayHUDNew.Final.Announce sets AnnounceStack on
-- the Screen frame while it is bound): a line goes to its inbox ("kind \t now \t text", one a line). False without it.
local function handOff(self: HudCallouts, text: string, kind: string, now: number): boolean
	local root = self._root
	if not self._final or root:GetAttribute("AnnounceStack") ~= true then
		return false
	end
	local entry = string.format("%s\t%.3f\t%s", kind, now, (string.gsub(text, "[\t\n]", " ")))
	local inbox = root:GetAttribute("AnnounceStackInbox")
	root:SetAttribute("AnnounceStackInbox", if type(inbox) == "string" and inbox ~= "" then inbox .. "\n" .. entry else entry)
	return true
end

local function setSpot(self: HudCallouts, name: string, value: boolean)
	if self._root:GetAttribute(name) ~= value then
		self._root:SetAttribute(name, value)
	end
end

-- What this module holds of the spot: a call-out (showing, or waiting for a flag plate), a kill-banner line, the
-- last-10-s countdown.
local function writeSpot(self: HudCallouts)
	if not self._final then
		return
	end
	setSpot(self, "SpotCallout", self._calloutShowing ~= nil or self._calloutPending ~= nil)
	setSpot(self, "SpotBanner", self._bannerShowing ~= nil)
	setSpot(self, "SpotCountdown", self._countdownValue ~= nil)
end

function HudCallouts.new(screenRoot: Instance): HudCallouts?
	local banner = Ui.gui(screenRoot, "KillBanner")
	local countdown = Ui.gui(screenRoot, "Countdown")
	local callout = Ui.gui(screenRoot, "Callout")
	local prompt = Ui.gui(screenRoot, "SpecialPrompt")
	if banner == nil and countdown == nil and callout == nil and prompt == nil then
		return nil
	end
	local promptPill = Ui.gui(prompt, "Pill")
	local promptLabel = Ui.gui(prompt, "Label")
	local designText = Ui.getText(promptLabel)
	local number = Ui.gui(countdown, "Number") or Ui.gui(countdown, "Count") -- (2026-10-16) the Figma import's name
	local numberLabel = Ui.textLabel(number)
	local fields: Fields = {
		_root = screenRoot,
		_banner = banner,
		_bannerTitle = Ui.gui(banner, "Title"),
		_bannerHome = {
			Rotation = if banner ~= nil then banner.Rotation else 0,
			Position = if banner ~= nil then banner.Position else UDim2.new(),
			SlashSize = if banner ~= nil and Ui.gui(banner, "Slash") ~= nil then (Ui.gui(banner, "Slash") :: GuiObject).Size else nil,
		},
		_bannerSlash = Ui.gui(banner, "Slash"),
		_bannerQueue = {},
		_bannerShowing = nil,
		_bannerFreeAt = -math.huge,
		_countdown = countdown,
		_ring = Ui.image(countdown, "Ring"),
		_number = number,
		_numberColor = if numberLabel ~= nil then numberLabel.TextColor3 else Color3.new(1, 1, 1),
		_countdownValue = nil,
		_countdownAt = -math.huge,
		_countdownEntered = -math.huge,
		_callout = callout,
		_calloutLabel = Ui.gui(callout, "Label"),
		_calloutHome = if callout ~= nil then callout.Position else UDim2.new(),
		_calloutShowing = nil,
		_calloutFreeAt = -math.huge,
		_marksShown = {},
		_lastRemaining = nil,
		_prompt = prompt,
		_promptPill = promptPill,
		_promptLabel = promptLabel,
		_promptHome = {
			Pill = if promptPill ~= nil then promptPill.Size else UDim2.new(),
			Label = if promptLabel ~= nil then promptLabel.Size else UDim2.new(),
			-- the share of the pill the words take (the rest is padding)
			Ratio = if promptPill ~= nil and promptLabel ~= nil and promptPill.Size.X.Scale > 0
				then math.clamp(promptLabel.Size.X.Scale / promptPill.Size.X.Scale, 0.3, 0.95)
				else 0.9,
			DesignWidth = textWidth(if designText ~= "" then designText else "Special Ability! Press F"),
		},
		_promptQueue = {},
		_promptShowing = nil,
		_specialWas = nil,
		_visible = false,
		_now = 0,
		_motion = "Splat",
		_bannerSpray = nil,
		_bannerSprayedAt = -math.huge,
		_bannerFade = -1,
		_bannerInk = BANNER_INK,
		_questQueue = {},
		_questShowing = nil,
		_questInbox = {},
		_questText = nil,
		_questReward = nil,
		_questConnections = {},
		_questShown = "",
		_redesign = false,
		_turns = {},
		_fades = {},
		_redGradient = nil,
		_shine = nil,
		_shineGradient = nil,
		_newCountdown = false,
		_ringTint = HudCallouts.RingTint,
		_burstAt = nil,
		_burstRing = nil,
		_newCallout = false,
		_calloutTeam = nil,
		_calloutRest = nil,
		_teamHome = { Position = UDim2.new(), Size = UDim2.new(), Rotation = 0, Align = Enum.TextXAlignment.Right },
		_restHome = { Position = UDim2.new(), Size = UDim2.new(), Align = Enum.TextXAlignment.Left },
		_teamGradient = nil,
		_teamGradientColor = nil,
		_teamShadowColor = nil,
		_blob = nil,
		_blobMade = false,
		_blobHome = UDim2.new(),
		_calloutAspect = 666 / 91,
		_calloutSprayed = -math.huge,
		_quickSpray = nil,
		_line = nil,
		_captured = {},
		_final = false,
		_calloutPending = nil,
		_countdownHeld = false,
		_plateFreeAt = -math.huge,
	}
	local self = setmetatable(fields, HudCallouts)
	-- (weekly quests, 2026-10-10) the quest call-out's lines under / on the call-out's pill, and its moments
	if callout ~= nil then
		local text = callout:FindFirstChild("QuestText")
		local reward = callout:FindFirstChild("QuestReward")
		self._questText = if text ~= nil and text:IsA("TextLabel") then text
			else questLabel(callout, "QuestText", UDim2.fromScale(0.5, 1.13), UDim2.fromScale(1.15, 0.36), Color3.new(1, 1, 1), 3, 0)
		self._questReward = if reward ~= nil and reward:IsA("TextLabel") then reward
			else questLabel(callout, "QuestReward", UDim2.fromScale(0.93, 0.02), UDim2.fromScale(0.45, 0.46), QUEST_GOLD, 4, -6)
		setVisible(self._questText, false)
		setVisible(self._questReward, false)
	end
	local events = QuestEvents
	if events ~= nil then
		local inbox = self._questInbox
		table.insert(self._questConnections, events.Started:Connect(function(info: any)
			-- (2026-10-11, quest banner) the "Quest Completed" banner (QuestController.QuestToast) shows it instead
			local banner = type(events.hasBanner) == "function" and events.hasBanner() == true
			if type(info) == "table" and info.Lobby ~= true and not banner then
				table.insert(inbox, { Kind = "Start", Info = info })
			end
		end))
		table.insert(self._questConnections, events.Counted:Connect(function(key: string, counted: number)
			table.insert(inbox, { Kind = "Count", Key = key, Counted = counted })
		end))
		table.insert(self._questConnections, events.Finished:Connect(function(key: string)
			table.insert(inbox, { Kind = "Done", Key = key })
		end))
	end
	-- (2026-10-09) the banner's Splat motion: droplets on the HUD's ink layer, the banner fades as it dries
	local gui = if screenRoot:IsA("ScreenGui") then screenRoot else screenRoot:FindFirstAncestorOfClass("ScreenGui")
	if gui ~= nil and gui:GetAttribute("MotionStyle") == "Goo" then
		self._motion = "Goo"
	end
	if banner ~= nil and self._motion == "Splat" then
		local ink = banner:GetAttribute("InkColor")
		if typeof(ink) == "Color3" then
			self._bannerInk = ink
		end
		Fade.capture(banner)
		self._bannerSpray = InkSplat.Spray.new(InkSplat.layer(screenRoot, "InkFx", 15))
	end
	-- (2026-10-11, HUD redesign) the call-out, countdown and pill on the kit (the screen's Redesign attribute)
	if gui ~= nil and gui:GetAttribute("Redesign") == true then
		self._redesign = true
		setUpRedesign(self)
	end
	-- (2026-10-16, GameplayHUDNew) the new countdown and call-out, each detected on its own part
	setUpNew(self, gui)
	-- (2026-10-21, FinalGameplayHUD) the Final template: the announcement plate shares the spot, no pill (lane B)
	self._final = gui ~= nil and gui:GetAttribute("Design") == "Final"
	for _, part in { banner, countdown, callout, prompt } do
		setVisible(part, false)
	end
	return self
end

function HudCallouts.HasBanner(self: HudCallouts): boolean
	return self._banner ~= nil
end

function HudCallouts.HasCallout(self: HudCallouts): boolean
	return self._callout ~= nil
end

function HudCallouts.HasPrompt(self: HudCallouts): boolean
	-- (2026-10-21, FinalGameplayHUD) on Final the call-out shows the notifications
	return self._prompt ~= nil or (self._final and self._callout ~= nil)
end

------------------------------------------------------------------------------------------------
-- Kill banner
------------------------------------------------------------------------------------------------

-- (2026-10-09) The banner's way in / out: the Splat motion's landing and drying (1/4 speed), else the 2026-10-08 pop.
local function bannerIn(self: HudCallouts): number
	return if self._motion == "Splat" then InkSplat.landEnd(BANNER_LAND) else BANNER_IN
end

-- (2026-10-09) A waiting line goes stale after BANNER_STALE, plus however much longer the Splat motion's way in and
-- out take (a line waits a whole banner).
local function bannerStale(self: HudCallouts): number
	if self._motion ~= "Splat" then
		return BANNER_STALE
	end
	return BANNER_STALE + (InkSplat.landEnd(BANNER_LAND) - BANNER_IN) + (InkSplat.dryEnd() - BANNER_OUT)
end

local function bannerOut(self: HudCallouts, showing: Showing?): number
	if showing ~= nil and showing.Cut then
		return BANNER_OUT -- a time call-out took the slot: out of its way quickly
	end
	return if self._motion == "Splat" then InkSplat.dryEnd() else BANNER_OUT
end

-- Queues a banner line. A chain line ("Chain": Double -> Triple Splat) replaces the chain line showing (with a
-- fresh pop) or waiting.
function HudCallouts.Banner(self: HudCallouts, text: string, kind: string?, now: number)
	if self._banner == nil or text == "" then
		return
	end
	local lineKind = kind or "Feat"
	if self._final and lineKind == "Streak" then
		return -- (2026-10-21, FinalGameplayHUD D10) the announcement plate shows every streak, the viewer's too
	end
	if handOff(self, text, lineKind, now) then
		return -- (2026-10-22) the announcement stack shows it
	end
	local showing = self._bannerShowing
	if lineKind == "Chain" then
		if showing ~= nil and showing.Kind == "Chain" and now < showing.Ends then
			showing.Text = text
			showing.PunchAt = now -- (2026-10-08) a punch and a fresh title slam, not a whole new entrance
			showing.Ends = now + bannerIn(self) + HudCallouts.BannerHold
			Ui.setText(self._bannerTitle, text)
			return
		end
		for _, item in self._bannerQueue do
			if item.Kind == "Chain" then
				item.Text = text
				item.At = now
				return
			end
		end
	end
	if #self._bannerQueue >= BANNER_QUEUE then
		table.remove(self._bannerQueue, 1)
	end
	table.insert(self._bannerQueue, { Text = text, Kind = lineKind, Hold = HudCallouts.BannerHold, Priority = 0, At = now })
end

-- (2026-10-09) The kill banner's Splat motion `now`: it lands as a splat turning into its tilt (droplets fly as it
-- hits), the title stamps, it holds still, then it dries (smaller, fading). A chain take-over punches it, throws new
-- droplets and stamps the title again.
local function stepBannerSplat(self: HudCallouts, banner: GuiObject, showing: Showing, now: number)
	local age = now - showing.Started
	local home = self._bannerHome
	local reduced = UiFx.IsReducedMotion()
	local pose = InkSplat.land(age, BANNER_LAND, 1, nil, reduced)
	local scale, alpha = pose.Scale, pose.Alpha
	local stampAge = age - InkSplat.scaled(BANNER_TITLE_AT)
	local punchAt = showing.PunchAt
	if punchAt ~= nil and now >= punchAt then
		scale *= InkSplat.punch(now - punchAt, 1.12, reduced)
		stampAge = now - punchAt
	end
	local drying = now > showing.Ends
	if drying then
		-- (a time call-out cut it: the same drying, over BANNER_OUT)
		local outAge = (now - showing.Ends) * (if showing.Cut then InkSplat.dryEnd() / BANNER_OUT else 1)
		local dry = InkSplat.dry(outAge, reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	setScale(banner, math.max(scale, 0.001))
	local rotation = home.Rotation + pose.Rotation
	if banner.Rotation ~= rotation then
		banner.Rotation = rotation
	end
	if banner.Position ~= home.Position then
		banner.Position = home.Position
	end
	local slash, slashSize = self._bannerSlash, home.SlashSize
	if slash ~= nil and slashSize ~= nil and slash.Size ~= slashSize then
		slash.Size = slashSize -- the art keeps its drawn shape: no squash
	end
	local title = self._bannerTitle
	if title ~= nil then
		local titleScale = if stampAge < 0 then 0.001 else InkSplat.land(stampAge, InkSplat.Presets.Stamp, 1, 1.6, reduced).Scale
		local titleUiScale = Ui.scaleOf(title, "SlamScale")
		if math.abs(titleUiScale.Scale - titleScale) > 1e-4 then
			titleUiScale.Scale = math.max(titleScale, 0.001)
		end
	end
	local amount = math.clamp(1 - alpha, 0, 1)
	if math.abs(amount - self._bannerFade) > 1e-3 then
		self._bannerFade = amount
		Fade.apply(banner, amount)
	end
	local spray = self._bannerSpray
	if spray ~= nil then
		local launchAt = math.max(showing.Started + InkSplat.scaled(BANNER_DROPS_AT), punchAt or -math.huge)
		if now >= launchAt and self._bannerSprayedAt < launchAt then
			self._bannerSprayedAt = launchAt
			local layer = self._root:FindFirstChild("InkFx")
			local origin = if layer ~= nil and layer:IsA("GuiObject") then layer.AbsolutePosition else Vector2.zero
			local centre = banner.AbsolutePosition + banner.AbsoluteSize / 2 - origin
			spray:Launch(now, centre, banner.AbsoluteSize.X * 0.42, self._bannerInk, {
				Count = 8,
				Distance = { 0.08, 0.35 },
				Size = { 12, 26 },
				Hold = 0.45,
			}, reduced)
		end
	end
	setVisible(banner, not (drying and alpha <= 0.002)) -- shown from its first frame (it fades in as it lands)
end

local function stepBanner(self: HudCallouts, now: number)
	local banner = self._banner
	if banner == nil then
		return
	end
	local showing = self._bannerShowing
	-- (2026-10-21, FinalGameplayHUD D23) the announcement plate and the countdown hold the spot: a line showing gives
	-- way (a flag plate cut in: one that only just popped in shows again after it), none starts meanwhile, and the wait
	-- behind a plate doesn't count toward going stale
	local plate = plateUp(self)
	if plate then
		self._plateFreeAt = now
	end
	local held = plate or (self._final and (self._countdownValue ~= nil or self._calloutPending ~= nil))
	if showing ~= nil and held and now < showing.Ends then
		if plate and now - showing.Started < bannerIn(self) + BANNER_REPLAY then
			table.insert(self._bannerQueue, 1, { Text = showing.Text, Kind = showing.Kind, Hold = HudCallouts.BannerHold, Priority = 0, At = now })
			if #self._bannerQueue > BANNER_QUEUE then
				table.remove(self._bannerQueue)
			end
		end
		showing.Ends = now
		showing.Cut = true
	end
	if showing ~= nil and now >= showing.Ends + bannerOut(self, showing) then
		self._bannerShowing = nil
		self._bannerFreeAt = now + BANNER_GAP
		showing = nil
	end
	-- (2026-10-06) the time call-out holds the slot: nothing starts until it has gone, and the wait behind it
	-- doesn't count toward a line going stale
	if showing == nil and not held and now >= self._bannerFreeAt and now >= self._calloutFreeAt then
		while #self._bannerQueue > 0 do
			local item = table.remove(self._bannerQueue, 1) :: Item
			if now - math.max(item.At, self._calloutFreeAt, self._plateFreeAt) <= bannerStale(self) then
				showing = { Text = item.Text, Kind = item.Kind, Started = now, Ends = now + bannerIn(self) + item.Hold, Priority = 0 }
				self._bannerShowing = showing
				Ui.setText(self._bannerTitle, item.Text)
				writeSpot(self) -- (2026-10-21) at once: the plate looks before its next line
				break
			end
		end
	end
	if showing == nil or not self._visible then
		setVisible(banner, false)
		return
	end
	if self._motion == "Splat" then
		stepBannerSplat(self, banner, showing, now)
		return
	end
	-- (2026-10-08, user request: "a smooth cool tween") In: it springs up from below, overshooting its size, rocking into
	-- its tilt, the art squashing and stretching like jelly while the title slams down from big. Up: a gentle float.
	-- Out: it shrinks away upward. A chain take-over (Double -> Triple) punches and slams the title again.
	local age = now - showing.Started
	local home = self._bannerHome
	local reduced = UiFx.IsReducedMotion()
	local scale, rotation, rise = 1, 0, 0
	local squash = 0
	local titleScale = 1
	if not reduced then
		local into = clamp01(age / BANNER_IN)
		scale = 0.15 + 0.85 * easeOutBack(into, 2.6) -- from a small pop (never 0: it shows the frame it starts)
		rise = (1 - easeOutCubic(into)) * BANNER_RISE
		rotation = -12 * math.exp(-age * 9) * math.cos(age * 20)
		squash = 0.2 * math.exp(-age * 8) * math.sin(age * 26)
		local slam = clamp01((age - TITLE_DELAY) / TITLE_SLAM)
		titleScale = if age < TITLE_DELAY then 0.001 else 1 + 0.75 * (1 - easeOutCubic(slam)) ^ 2
		local punchAt = showing.PunchAt
		if punchAt ~= nil then
			local p = now - punchAt
			if p >= 0 and p < PUNCH_TIME + TITLE_SLAM then
				local k = clamp01(p / PUNCH_TIME)
				scale *= 1 + 0.22 * (1 - easeOutCubic(k)) * math.cos(k * math.pi * 0.5)
				squash += 0.16 * math.exp(-p * 9) * math.sin(p * 30)
				rotation += 6 * math.exp(-p * 10) * math.sin(p * 24)
				local slam2 = clamp01(p / TITLE_SLAM)
				titleScale = 1 + 0.6 * (1 - easeOutCubic(slam2)) ^ 2
			end
		end
		-- while it holds: a gentle float
		local held = clamp01((age - BANNER_IN) / 0.3)
		rise += -0.004 * math.sin((age - BANNER_IN) * 2.6) * held
		rotation += 1.2 * math.sin((age - BANNER_IN) * 2.1) * held
	end
	if now > showing.Ends then
		local out = clamp01((now - showing.Ends) / BANNER_OUT)
		scale *= 1 - easeInCubic(out)
		rise -= easeInCubic(out) * BANNER_LIFT
		rotation += 8 * easeInCubic(out)
	end
	setScale(banner, math.max(scale, 0))
	banner.Rotation = home.Rotation + rotation
	local position = UDim2.new(home.Position.X.Scale, home.Position.X.Offset, home.Position.Y.Scale + rise, home.Position.Y.Offset)
	if banner.Position ~= position then
		banner.Position = position
	end
	local slash, slashSize = self._bannerSlash, home.SlashSize
	if slash ~= nil and slashSize ~= nil then
		local size = UDim2.new(slashSize.X.Scale * (1 + squash), slashSize.X.Offset, slashSize.Y.Scale * (1 - squash), slashSize.Y.Offset)
		if slash.Size ~= size then
			slash.Size = size
		end
	end
	local title = self._bannerTitle
	if title ~= nil then
		local titleUiScale = Ui.scaleOf(title, "SlamScale")
		if math.abs(titleUiScale.Scale - titleScale) > 1e-4 then
			titleUiScale.Scale = math.max(titleScale, 0.001)
		end
	end
	setVisible(banner, scale > 0.01)
end

------------------------------------------------------------------------------------------------
-- Countdown (the last ten seconds)
------------------------------------------------------------------------------------------------

-- The second shown with `remaining` seconds left (10 … 1), nil outside the last ten.
function HudCallouts.countdownValue(remaining: number?): number?
	if remaining == nil or remaining <= 0 or remaining > HudCallouts.CountdownFrom then
		return nil
	end
	return math.clamp(math.ceil(remaining - 1e-6), 1, HudCallouts.CountdownFrom)
end

-- (2026-10-16, GameplayHUDNew) The countdown ran out: the white ink ring bursts out of the box with droplets.
local function launchBurst(self: HudCallouts, countdown: GuiObject, now: number)
	local spray = self._quickSpray
	if spray == nil or not self._visible or UiFx.IsReducedMotion() then
		return
	end
	local layer = self._root:FindFirstChild("InkFx")
	local origin = if layer ~= nil and layer:IsA("GuiObject") then layer.AbsolutePosition else Vector2.zero
	local size = countdown.AbsoluteSize
	local centre = countdown.AbsolutePosition + size / 2 - origin
	spray:Launch(now * InkSplat.TimeScale, centre, size.Y * (120 / 175), WHITE, { Count = NEW_BURST_DROPS }, false)
end

-- (2026-10-16, GameplayHUDNew) The new countdown `now`: the box stamps on, pulses every second, its number stamps; at 0
-- it grows while it fades and the white ink ring bursts out (InkSplat.burst at x1.2).
local function stepCountdownNew(self: HudCallouts, countdown: GuiObject, value: number?, now: number)
	-- (2026-10-21, FinalGameplayHUD D23) the ring waits while the plate, a call-out or a kill-banner line is up (no
	-- burst meanwhile), and lands again when it comes back
	if self._final and (plateUp(self) or self._calloutShowing ~= nil or self._bannerShowing ~= nil) then
		self._countdownHeld = value ~= nil
		setVisible(countdown, false)
		self._fades[countdown] = nil
		setVisible(self._burstRing, false)
		return
	end
	if self._countdownHeld then
		self._countdownHeld = false
		self._countdownEntered = now
	end
	local burstAt = self._burstAt
	local burstAge = if value == nil and burstAt ~= nil then now - burstAt else nil
	if burstAge ~= nil and burstAge >= NEW_BURST then
		burstAge = nil
	end
	local ring = self._burstRing
	if ring ~= nil then
		local pose = if burstAt ~= nil and value == nil and self._visible and not UiFx.IsReducedMotion()
			then InkSplat.burst((now - burstAt) * InkSplat.TimeScale / NEW_RING_SPEED)
			else nil
		local line = ring:FindFirstChildOfClass("UIStroke")
		if pose ~= nil and pose.Alpha > 0.002 and line ~= nil then
			setNamedScale(ring, "BurstScale", pose.Scale)
			line.Transparency = 1 - pose.Alpha
			local height = ring.AbsoluteSize.Y
			line.Thickness = if height > 1 then math.max(1, height / NEW_RING_SIZE * NEW_RING_WIDTH) else 8
			setVisible(ring, true)
		else
			setVisible(ring, false)
		end
	end
	if (value == nil and burstAge == nil) or not self._visible then
		if value == nil and burstAge == nil then
			self._burstAt = nil -- no burst, or it is over
		end
		setVisible(countdown, false)
		self._fades[countdown] = nil
		return
	end
	setVisible(countdown, true)
	local look = HudCallouts.newCountdownLook(now - self._countdownEntered, now - self._countdownAt, burstAge, UiFx.IsReducedMotion())
	setScale(countdown, look.Scale)
	setRotation(countdown, (self._turns[countdown] or 0) + look.Rotation)
	setScale(self._number, look.Number)
	setScale(self._ring, 1)
	fadeTo(self, countdown, look.Alpha)
end

local function stepCountdown(self: HudCallouts, now: number, state: State)
	local countdown = self._countdown
	if countdown == nil then
		return
	end
	local value = if state.Live and not state.Overtime then HudCallouts.countdownValue(state.Remaining) else nil
	if value ~= self._countdownValue then
		local previous = self._countdownValue
		self._countdownValue = value
		self._countdownAt = now
		if value ~= nil and self._newCountdown then
			-- (2026-10-16, GameplayHUDNew) the ring in the clock's red the whole time; the number pale red from 3
			self._burstAt = nil
			Ui.setText(self._number, tostring(value))
			Ui.setTextColor(self._number, if value <= HudCallouts.RedFrom then HudCallouts.HotNumber else self._numberColor)
			local ring = self._ring
			if ring ~= nil and ring.ImageColor3 ~= self._ringTint then
				ring.ImageColor3 = self._ringTint
			end
			if previous == nil then
				self._countdownEntered = now
			end
		elseif value == nil and previous ~= nil and self._newCountdown then
			-- it ran out (not a new round's clock jumping back up): the box bursts
			local remaining = state.Remaining
			if not (remaining ~= nil and remaining > HudCallouts.CountdownFrom) then
				self._burstAt = now
				Ui.setText(self._number, "0")
				launchBurst(self, countdown, now)
			end
		elseif value ~= nil then
			local red = value <= HudCallouts.RedFrom
			Ui.setText(self._number, tostring(value))
			local gradient = self._redGradient
			if gradient ~= nil then
				-- (2026-10-11, HUD redesign) red from 3: the number in the damage numbers' red gradient
				Ui.setTextColor(self._number, if red then WHITE else self._numberColor)
				gradient.Enabled = red
			else
				Ui.setTextColor(self._number, if red then RED else self._numberColor)
			end
			local ring = self._ring
			if ring ~= nil then
				ring.ImageColor3 = if red then RED_RING else GREEN_RING
			end
			if previous == nil then
				self._countdownEntered = now -- the first second: the ring grows in with the number
			end
		end
	end
	if self._newCountdown then
		stepCountdownNew(self, countdown, value, now) -- (2026-10-16, GameplayHUDNew)
		return
	end
	if value == nil or not self._visible then
		hidePart(self, countdown)
		return
	end
	setVisible(countdown, true)
	if self._redesign then
		-- (2026-10-11, HUD redesign) a Panel landing when it first shows; each second the ring punches, the number stamps
		local look = HudCallouts.countdownLook(now - self._countdownEntered, now - self._countdownAt, UiFx.IsReducedMotion())
		setScale(countdown, look.Scale)
		setRotation(countdown, (self._turns[countdown] or 0) + look.Rotation)
		setScale(self._number, look.Inner)
		setScale(self._ring, 1)
		fadeTo(self, countdown, look.Alpha)
		return
	end
	local age = now - self._countdownAt
	if UiFx.IsReducedMotion() then
		setScale(self._number, 1)
		setScale(self._ring, 1)
		return
	end
	local pop = clamp01(age / NUMBER_POP)
	setScale(self._number, 1.45 - 0.45 * easeOutBack(pop, 2.4))
	local pulse = clamp01(age / RING_PULSE)
	local strength = if value <= HudCallouts.RedFrom then 0.16 else 0.1
	local grow = clamp01((now - self._countdownEntered) / RING_PULSE)
	local ring = if grow < 1 then 0.55 + 0.45 * easeOutBack(grow, 1.6) else 1 + strength * (1 - easeOutCubic(pulse))
	setScale(self._ring, ring)
end

------------------------------------------------------------------------------------------------
-- Time call-outs (1 minute / 30 seconds left)
------------------------------------------------------------------------------------------------

-- A call-out takes the slot now (a time call-out, or (2026-10-16) a team call-out): a quest call-out gives way, the
-- kill banner's line gives way.
local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (2026-10-21, FinalGameplayHUD) a flag line on the announcement plate keeps the spot: the call-out waits for it (the
	-- latest waiting wins); any other plate gives way to it (Announce cuts its line when SpotCallout turns on)
	if plateFlag(self) then
		self._calloutPending = showing
		writeSpot(self)
		return
	end
	self._calloutPending = nil
	-- (weekly quests) a quest call-out showing gives way and shows again after this one
	local quest = self._questShowing
	if quest ~= nil then
		self._questShowing = nil
		table.insert(self._questQueue, 1, quest)
		setVisible(self._questText, false)
		setVisible(self._questReward, false)
	end
	-- (2026-10-11, HUD redesign: calloutIn / calloutOut are the Panel landing and the drying there)
	self._calloutShowing = showing
	writeCallout(self, showing) -- (2026-10-16) the Label, or the new line
	-- (2026-10-06, user request) the call-out is more important: it takes the banner's slot. The line showing
	-- shrinks away now; one that only just popped in waits to show again after the call-out.
	self._calloutFreeAt = now + calloutIn(self) + HudCallouts.CalloutHold + calloutOut(self)
	local line = self._bannerShowing
	if line ~= nil and now < line.Ends then
		if now - line.Started < bannerIn(self) + BANNER_REPLAY then
			table.insert(self._bannerQueue, 1, { Text = line.Text, Kind = line.Kind, Hold = HudCallouts.BannerHold, Priority = 0, At = now })
			if #self._bannerQueue > BANNER_QUEUE then
				table.remove(self._bannerQueue)
			end
		end
		line.Ends = now
		line.Cut = true -- (2026-10-09) out of the call-out's way quickly
	end
	writeSpot(self) -- (2026-10-21) at once: the plate gives way before its next frame
end

local function showCallout(self: HudCallouts, seconds: number, now: number)
	local text = HudCallouts.MarkText[seconds]
	if self._callout == nil or text == nil then
		return
	end
	self._marksShown[seconds] = true
	startCallout(self, { Text = text, Kind = "Time", Started = now, Ends = now + calloutIn(self) + HudCallouts.CalloutHold, Priority = 0 }, now)
end

--[[
	(2026-10-16, GameplayHUDNew, D20) A team's call-out now, e.g. ("Magenta", the Magenta ink, "Took Your Flag!"): on the
	new call-out the word in that ink stamps in over a slime blob and the rest slides in (one line, centred); it takes
	the slot like a time call-out (the latest wins). A call-out with a Label shows the whole line there; a screen
	without a call-out shows it in the notification pill. `word` "" = the rest alone.
]]
function HudCallouts.TeamCallout(self: HudCallouts, word: string, ink: Color3?, rest: string, now: number)
	if self._final then
		return -- (2026-10-21, FinalGameplayHUD N9) the announcement plate shows the CTF flag lines
	end
	local cleanWord = if type(word) == "string" then word else ""
	local cleanRest = if type(rest) == "string" then rest else ""
	local text = if cleanWord ~= "" and cleanRest ~= "" then cleanWord .. " " .. cleanRest else cleanWord .. cleanRest
	if text == "" then
		return
	end
	if self._callout == nil then
		self:Notify(text, now)
		return
	end
	startCallout(self, {
		Text = text,
		Kind = "Team",
		Started = now,
		Ends = now + calloutIn(self) + HudCallouts.CalloutHold,
		Priority = 0,
		Word = if cleanRest ~= "" then cleanWord else "",
		Ink = if typeof(ink) == "Color3" then ink else nil,
		Rest = if cleanRest ~= "" then cleanRest else cleanWord,
	}, now)
end

-- The "N left" call-out now (the server's OneMinuteLeft); once per mark and round.
function HudCallouts.TimeCallout(self: HudCallouts, seconds: number, now: number)
	if self._marksShown[seconds] then
		return
	end
	showCallout(self, seconds, now)
end

------------------------------------------------------------------------------------------------
-- (weekly quests, 2026-10-10) "QUEST COMPLETE!" in the call-out's slot
------------------------------------------------------------------------------------------------

local function findQuest(self: HudCallouts, key: string): QuestItem?
	local showing = self._questShowing
	if showing ~= nil and showing.Key == key then
		return showing
	end
	for _, item in self._questQueue do
		if item.Key == key then
			return item
		end
	end
	return nil
end

-- Queues the call-out of a completed quest (its eruption just started): info { Key, Text, Amount, Kind }.
function HudCallouts.QuestComplete(self: HudCallouts, info: { [string]: any }, now: number)
	if type(info) ~= "table" then
		return
	end
	local key = if type(info.Key) == "string" then info.Key else tostring(now)
	local amount = if type(info.Amount) == "number" and info.Amount == info.Amount then math.max(0, info.Amount) else 0
	local kind = if type(info.Kind) == "string" then info.Kind else "Coins"
	if self._callout == nil then
		-- no call-out on this screen: the notification pill says it
		self:Notify(HudCallouts.QuestTitle .. " " .. HudCallouts.questRewardText(amount, kind), now, HudCallouts.QuestHold)
		return
	end
	if findQuest(self, key) ~= nil then
		return
	end
	if #self._questQueue >= QUEST_QUEUE then
		table.remove(self._questQueue, 1)
	end
	table.insert(self._questQueue, {
		Key = key,
		Text = if type(info.Text) == "string" then info.Text else "",
		Amount = amount,
		Kind = kind,
		Counted = 0,
		DoneAt = nil,
		At = now,
	})
end

-- Its coins landed so far (the reward tag counts up).
function HudCallouts.QuestCount(self: HudCallouts, key: string, counted: number, _now: number)
	local item = findQuest(self, key)
	if item ~= nil and type(counted) == "number" then
		item.Counted = math.clamp(math.max(item.Counted, counted), 0, item.Amount)
	end
end

-- Every coin is in: it shows the whole amount and goes a moment later.
function HudCallouts.QuestDone(self: HudCallouts, key: string, now: number)
	local item = findQuest(self, key)
	if item ~= nil then
		item.Counted = item.Amount
		item.DoneAt = item.DoneAt or now
	end
end

local function drainQuestInbox(self: HudCallouts, now: number)
	local inbox = self._questInbox
	if #inbox == 0 then
		return
	end
	local pending = table.clone(inbox)
	table.clear(inbox)
	for _, message in pending do
		if message.Kind == "Start" then
			self:QuestComplete(message.Info, now)
		elseif message.Kind == "Count" then
			self:QuestCount(message.Key, message.Counted, now)
		elseif message.Kind == "Done" then
			self:QuestDone(message.Key, now)
		end
	end
end

-- The call-out slot each frame: an ended call-out frees it, a quest call-out holds while its coins land (at least
-- QuestHold, at most QUEST_MAX), a waiting quest takes the free slot; its words follow the coins.
local function stepQuest(self: HudCallouts, now: number)
	local showing = self._calloutShowing
	local quest = self._questShowing
	if quest ~= nil and (showing == nil or showing.Kind ~= "Quest") then
		self._questShowing = nil
		quest = nil
	end
	if quest ~= nil and showing ~= nil then
		local active = showing :: Showing
		local doneAt = (quest :: QuestItem).DoneAt
		local ends = active.Started + calloutIn(self) + HudCallouts.QuestHold
		if doneAt == nil then
			ends = math.max(ends, now + 0.1) -- still counting
		else
			ends = math.max(ends, doneAt + QUEST_AFTER)
		end
		active.Ends = math.min(ends, active.Started + questMax(self))
		self._calloutFreeAt = active.Ends + calloutOut(self)
	end
	if showing ~= nil and now >= showing.Ends + calloutOut(self) then
		-- gone: the slot is free
		self._calloutShowing = nil
		self._questShowing = nil
		showing = nil
		quest = nil
	end
	if showing == nil and now >= self._calloutFreeAt and not plateUp(self) then -- (2026-10-21) not over a plate
		while #self._questQueue > 0 do
			local item = table.remove(self._questQueue, 1) :: QuestItem
			local doneAt = item.DoneAt
			if doneAt ~= nil and now - doneAt > QUEST_STALE then
				continue -- long over (the HUD was away): not shown late
			end
			quest = item
			self._questShowing = item
			local ends = now + calloutIn(self) + HudCallouts.QuestHold
			showing = { Text = HudCallouts.QuestTitle, Kind = "Quest", Started = now, Ends = ends, Priority = 0 }
			self._calloutShowing = showing
			self._calloutFreeAt = ends + calloutOut(self)
			writeCallout(self, showing :: Showing) -- (2026-10-16) the Label, or Rest alone on the new call-out
			if self._questText ~= nil then
				(self._questText :: TextLabel).Text = item.Text
			end
			self._questShown = ""
			-- like a time call-out it takes the banner's slot: the line showing gives way
			local line = self._bannerShowing
			if line ~= nil and now < line.Ends then
				line.Ends = now
				line.Cut = true
			end
			break
		end
	end
	if quest == nil or showing == nil then
		setVisible(self._questText, false)
		setVisible(self._questReward, false)
		return
	end
	local current = quest :: QuestItem
	local words = HudCallouts.questRewardText(current.Counted, current.Kind)
	if words ~= self._questShown and self._questReward ~= nil then
		self._questShown = words;
		(self._questReward :: TextLabel).Text = words
	end
	setVisible(self._questText, current.Text ~= "")
	setVisible(self._questReward, true)
end

-- (2026-10-16, GameplayHUDNew) Hides the new call-out; its words write their fades again when it next shows.
local function hideCalloutNew(self: HudCallouts, callout: GuiObject)
	setVisible(callout, false)
	setVisible(self._blob, false)
	for _, part in { callout, self._calloutTeam, self._calloutRest, self._questText, self._questReward } do
		if part ~= nil then
			self._fades[part :: GuiObject] = nil
		end
	end
end

-- (2026-10-16, GameplayHUDNew) The new call-out `now`: the team word stamps over its slime blob (droplets fly off it),
-- the rest slides in 70 px; after its hold it falls 26 px while it fades (the preview's drip away).
local function stepCalloutNew(self: HudCallouts, callout: GuiObject, showing: Showing, now: number)
	local reduced = UiFx.IsReducedMotion()
	local age = now - showing.Started
	local outAge = if now > showing.Ends then now - showing.Ends else nil
	local look = HudCallouts.newCalloutLook(age, outAge, reduced)
	local home = self._calloutHome
	local fall = look.Fall / NEW_CALLOUT_H * callout.Size.Y.Scale
	local position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + fall, home.Y.Offset)
	if callout.Position ~= position then
		callout.Position = position
	end
	local line = self._line
	local word = showing.Word or ""
	local team, rest = self._calloutTeam, self._calloutRest
	if team ~= nil and word ~= "" then
		setNamedScale(team, "SlamScale", look.TeamScale)
		setRotation(team, self._teamHome.Rotation + look.TeamRotation)
		fadeTo(self, team, look.Alpha)
	end
	if rest ~= nil and line ~= nil then
		local slide = look.RestSlide / (NEW_CALLOUT_H * self._calloutAspect)
		local at = UDim2.new(line.Rest.X.Scale + slide, line.Rest.X.Offset, line.Rest.Y.Scale, line.Rest.Y.Offset)
		if rest.Position ~= at then
			rest.Position = at
		end
		fadeTo(self, rest, look.Alpha * look.RestAlpha)
	end
	for _, label in { self._questText, self._questReward } do
		if label ~= nil and label.Visible then
			fadeTo(self, label :: GuiObject, look.Alpha)
		end
	end
	-- the slime blob and its droplets: team call-outs only (they have an ink)
	local blob = self._blob
	local ink = showing.Ink or WHITE
	if blob ~= nil and line ~= nil and word ~= "" and look.BlobAlpha > 0.002 then
		local blobHome = self._blobHome
		blob.ImageColor3 = ink
		blob.ImageTransparency = 1 - look.BlobAlpha
		blob.Position = UDim2.fromScale(line.BlobX, 0.5)
		blob.Size = UDim2.new(blobHome.X.Scale * look.BlobScale, 0, blobHome.Y.Scale * look.BlobScale, 0)
		setVisible(blob, true)
	else
		setVisible(blob, false)
	end
	local spray = self._quickSpray
	if spray ~= nil and line ~= nil and word ~= "" and self._calloutSprayed ~= showing.Started and not reduced then
		self._calloutSprayed = showing.Started
		local layer = self._root:FindFirstChild("InkFx")
		local origin = if layer ~= nil and layer:IsA("GuiObject") then layer.AbsolutePosition else Vector2.zero
		local size = callout.AbsoluteSize
		local centre = callout.AbsolutePosition + Vector2.new(size.X * line.BlobX, size.Y * 0.5) - origin
		spray:Launch((showing.Started + NEW_DROPS_AT) * InkSplat.TimeScale, centre, size.Y * NEW_DROPS_RADIUS / NEW_CALLOUT_H, ink, {
			Count = 7,
			Distance = { 0.6, 1.2 },
			Size = { 10, 18 },
		}, false)
	end
	setVisible(callout, not (outAge ~= nil and look.Alpha <= 0.002))
end

local function stepCallout(self: HudCallouts, now: number, state: State)
	local remaining = state.Remaining
	local last = self._lastRemaining
	if remaining ~= nil then
		for _, mark in HudCallouts.Marks do
			if remaining > mark + 1 then
				self._marksShown[mark] = nil -- a new round's clock: the mark may fire again
			elseif last ~= nil and last > mark and remaining <= mark and remaining > mark - MARK_LATE
				and state.Live and not state.Overtime and not self._marksShown[mark] then
				showCallout(self, mark, now)
			end
		end
	end
	self._lastRemaining = remaining
	local callout = self._callout
	if callout == nil then
		return
	end
	local pending = self._calloutPending
	if pending ~= nil and not plateFlag(self) then
		-- (2026-10-21, FinalGameplayHUD) the flag plate has gone: the call-out that waited for it starts now
		local hold = pending.Ends - pending.Started
		pending.Started = now
		pending.Ends = now + hold
		startCallout(self, pending, now)
	end
	stepQuest(self, now) -- (weekly quests) frees an ended call-out, holds a quest call-out while its coins land
	local showing = self._calloutShowing
	if showing ~= nil and now >= showing.Ends + calloutOut(self) then
		self._calloutShowing = nil
		showing = nil
	end
	if self._newCallout then
		-- (2026-10-16, GameplayHUDNew) the one-line call-out (Team + Rest)
		if showing == nil or not self._visible then
			hideCalloutNew(self, callout)
		else
			stepCalloutNew(self, callout, showing, now)
		end
		return
	end
	if showing == nil or not self._visible then
		hidePart(self, callout)
		return
	end
	if self._redesign then
		-- (2026-10-11, HUD redesign) a Panel landing where it sits, the words stamping in just after; it dries out
		local outAge = if now > showing.Ends then now - showing.Ends else nil
		local look = HudCallouts.calloutLook(now - showing.Started, outAge, UiFx.IsReducedMotion())
		local home = self._calloutHome
		if callout.Position ~= home then
			callout.Position = home
		end
		setScale(callout, look.Scale)
		setRotation(callout, (self._turns[callout] or 0) + look.Rotation)
		setNamedScale(self._calloutLabel, "SlamScale", look.Inner)
		fadeTo(self, callout, look.Alpha)
		setVisible(callout, not (outAge ~= nil and look.Alpha <= 0.002))
		return
	end
	local home = self._calloutHome
	local width = callout.Size.X.Scale
	local offset, scale = 0, 1
	if not UiFx.IsReducedMotion() then
		local into = clamp01((now - showing.Started) / CALLOUT_IN)
		offset = (1 - easeOutCubic(into)) * CALLOUT_SLIDE * width
		scale = 0.6 + 0.4 * easeOutBack(into, 1.9)
		if now > showing.Ends then
			local out = clamp01((now - showing.Ends) / CALLOUT_OUT)
			offset += easeInCubic(out) * CALLOUT_SLIDE * width
			scale *= 1 - easeInCubic(out)
		end
	elseif now > showing.Ends then
		scale = 0
	end
	callout.Position = UDim2.new(home.X.Scale + offset, home.X.Offset, home.Y.Scale, home.Y.Offset)
	setScale(callout, math.max(scale, 0))
	setVisible(callout, scale > 0.01)
end

------------------------------------------------------------------------------------------------
-- Notification pill (the special's prompt and the short call-outs)
------------------------------------------------------------------------------------------------

-- The prompt's line when the special is ready on a device whose special key is `key` ("" on touch).
function HudCallouts.specialText(key: string): string
	return if key ~= "" then "Special Ability! Press " .. key else "Special Ability Ready!"
end

-- (2026-10-21, FinalGameplayHUD) A notification as a call-out (Rest alone, centred; the latest wins); the same words
-- again while they show are shown longer.
local function noteCallout(self: HudCallouts, text: string, now: number, hold: number?)
	if self._callout == nil then
		return
	end
	local seconds = hold or HudCallouts.CalloutHold
	local showing = self._calloutShowing
	if showing ~= nil and showing.Kind == "Note" and showing.Text == text and now < showing.Ends then
		showing.Ends = math.max(showing.Ends, now + seconds)
		return
	end
	startCallout(self, { Text = text, Kind = "Note", Started = now, Ends = now + calloutIn(self) + seconds, Priority = 0 }, now)
end

-- Queues a small notification (`priority` 0; the special's is 2 and cuts in).
function HudCallouts.Notify(self: HudCallouts, text: string, now: number, hold: number?, priority: number?)
	if self._final then
		-- (2026-10-21, FinalGameplayHUD D14) no pill: the special's prompt is the announcements' lane B; the other
		-- notifications show in the call-out
		if (priority or 0) < 2 and text ~= "" then
			noteCallout(self, text, now, hold)
		end
		return
	end
	if self._prompt == nil or text == "" then
		return
	end
	local level = priority or 0
	local seconds = hold or HudCallouts.PromptHold
	local showing = self._promptShowing
	if showing ~= nil and showing.Text == text and now < showing.Ends then
		showing.Ends = math.max(showing.Ends, now + seconds) -- the same words again: shown longer
		return
	end
	for _, item in self._promptQueue do
		if item.Text == text then
			return
		end
	end
	local item: Item = { Text = text, Kind = if level >= 2 then SPECIAL_KIND else "Note", Hold = seconds, Priority = level, At = now }
	if level > 0 then
		table.insert(self._promptQueue, 1, item)
		-- a more important line cuts the current one short (after its minimum)
		if showing ~= nil and showing.Priority < level then
			local holding = now < showing.Ends
			showing.Ends = math.min(showing.Ends, math.max(now, showing.Started + PROMPT_MIN))
			if self._redesign and holding then
				showing.Cut = true -- (2026-10-11, HUD redesign) it clears out of the way in PROMPT_OUT, not the kit's drying
			end
		end
	else
		if #self._promptQueue >= PROMPT_QUEUE then
			table.remove(self._promptQueue, #self._promptQueue)
		end
		table.insert(self._promptQueue, item)
	end
end

-- The pill and its words fit `text` (the authored pill fits the authored words).
local function fitPrompt(self: HudCallouts, text: string)
	local pill, label = self._promptPill, self._promptLabel
	local home = self._promptHome
	local ratio = math.clamp(textWidth(text) / math.max(home.DesignWidth, 1), 0.2, 1.6)
	if label ~= nil then
		label.Size = UDim2.new(home.Label.X.Scale * ratio, home.Label.X.Offset, home.Label.Y.Scale, home.Label.Y.Offset)
	end
	if pill ~= nil then
		local share = home.Ratio
		local grow = (1 - share) + share * ratio
		pill.Size = UDim2.new(home.Pill.X.Scale * grow, home.Pill.X.Offset, home.Pill.Y.Scale, home.Pill.Y.Offset)
	end
	Ui.setText(label, text)
end

-- (2026-10-11, HUD redesign) The pill `now`: a Panel landing, the drying; while it shows the special's prompt, the
-- shine band sweeps it every SHINE_PERIOD (UIGradient turns in the frame's own 0..1 space: on the wide pill a small
-- turn leans the band SHINE_TILT degrees on screen).
local function stepPromptLook(self: HudCallouts, prompt: GuiObject, showing: Showing, now: number)
	local reduced = UiFx.IsReducedMotion()
	local age = now - showing.Started
	local outAge = if now > showing.Ends then now - showing.Ends else nil
	local look = HudCallouts.promptLook(age, outAge, showing.Cut, reduced)
	setScale(prompt, look.Scale)
	setRotation(prompt, (self._turns[prompt] or 0) + look.Rotation)
	fadeTo(self, prompt, look.Alpha)
	setVisible(prompt, not (outAge ~= nil and look.Alpha <= 0.002))
	local shine, band = self._shine, self._shineGradient
	if shine == nil or band == nil then
		return
	end
	local centre = if showing.Kind == SPECIAL_KIND and not reduced then HudCallouts.promptShine(age) else nil
	if centre == nil then
		setVisible(shine, false)
		return
	end
	local pill = self._promptPill
	local size = if pill ~= nil then pill.AbsoluteSize else Vector2.zero
	local aspect = if size.X > 1 and size.Y > 1 then size.Y / size.X else SHINE_ASPECT
	local turn = math.deg(math.atan(aspect * math.tan(math.rad(SHINE_TILT))))
	if math.abs(band.Rotation - turn) > 1e-3 then
		band.Rotation = turn
	end
	band.Offset = Vector2.new(centre - 0.5, 0)
	setVisible(shine, true)
end

local function stepPrompt(self: HudCallouts, now: number, state: State)
	-- the special became ready: the prompt (not for a special already ready when the HUD first looked)
	local ready = state.SpecialReady
	local was = self._specialWas
	if was ~= nil and ready and not was and not self._final then -- (2026-10-21) Final: lane B instead
		self:Notify(HudCallouts.specialText(state.SpecialKey), now, HudCallouts.SpecialHold, 2)
	elseif not ready then
		local showing = self._promptShowing
		if showing ~= nil and showing.Kind == SPECIAL_KIND and now < showing.Ends then
			showing.Ends = now -- used: the prompt goes away
		end
		for index = #self._promptQueue, 1, -1 do
			if self._promptQueue[index].Kind == SPECIAL_KIND then
				table.remove(self._promptQueue, index)
			end
		end
	end
	self._specialWas = ready
	local prompt = self._prompt
	if prompt == nil then
		return
	end
	local showing = self._promptShowing
	if showing ~= nil and now >= showing.Ends + promptOut(self, showing) then
		self._promptShowing = nil
		showing = nil
	end
	if showing == nil then
		local item = table.remove(self._promptQueue, 1)
		if item ~= nil then
			-- (2026-10-11, HUD redesign: promptIn is the Panel landing there)
			showing = { Text = item.Text, Kind = item.Kind, Started = now, Ends = now + promptIn(self) + item.Hold, Priority = item.Priority }
			self._promptShowing = showing
			fitPrompt(self, item.Text)
		end
	end
	if showing == nil or not self._visible then
		hidePart(self, prompt)
		setVisible(self._shine, false)
		return
	end
	if self._redesign then
		stepPromptLook(self, prompt, showing, now)
		return
	end
	local scale = 1
	if not UiFx.IsReducedMotion() then
		scale = 0.5 + 0.5 * easeOutBack(clamp01((now - showing.Started) / PROMPT_IN), 2)
	end
	if now > showing.Ends then
		scale *= 1 - easeInCubic(clamp01((now - showing.Ends) / PROMPT_OUT))
	end
	setScale(prompt, math.max(scale, 0))
	setVisible(prompt, scale > 0.01)
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function HudCallouts.Step(self: HudCallouts, frame: FrameInfo, state: State)
	local now = frame.Now
	self._now = now
	self._visible = state.Visible
	drainQuestInbox(self, now) -- (weekly quests) the eruption's moments since the last frame
	stepBanner(self, now)
	if self._bannerSpray ~= nil then
		(self._bannerSpray :: InkSplat.Spray):Step(now) -- (2026-10-09) the banner's droplets
	end
	if self._quickSpray ~= nil then
		(self._quickSpray :: InkSplat.Spray):Step(now * InkSplat.TimeScale) -- (2026-10-16) the new look's droplets, at 1x
	end
	stepCountdown(self, now, state)
	stepCallout(self, now, state)
	stepPrompt(self, now, state)
	writeSpot(self) -- (2026-10-21, FinalGameplayHUD) what this module holds of the shared spot
end

-- A new match: nothing waiting, nothing showing, the marks may fire again.
function HudCallouts.Reset(self: HudCallouts)
	if self._bannerSpray ~= nil then
		(self._bannerSpray :: InkSplat.Spray):Clear() -- (2026-10-09)
	end
	table.clear(self._bannerQueue)
	self._bannerShowing = nil
	self._bannerFreeAt = -math.huge
	self._countdownValue = nil
	self._calloutShowing = nil
	self._calloutFreeAt = -math.huge
	table.clear(self._marksShown)
	self._lastRemaining = nil
	table.clear(self._promptQueue)
	self._promptShowing = nil
	self._specialWas = nil
	for _, part in { self._banner, self._countdown, self._callout, self._prompt } do
		setVisible(part, false)
	end
	-- (2026-10-11, HUD redesign) the shine stops; each part writes its fade again when it next shows
	setVisible(self._shine, false)
	table.clear(self._fades)
	-- (2026-10-16, GameplayHUDNew) no burst, blob or droplets left over
	self._burstAt = nil
	setVisible(self._burstRing, false)
	setVisible(self._blob, false)
	self._line = nil
	self._calloutSprayed = -math.huge
	if self._quickSpray ~= nil then
		(self._quickSpray :: InkSplat.Spray):Clear()
	end
	-- (weekly quests) a new match: no quest call-out left over (an eruption still to play starts its own)
	table.clear(self._questQueue)
	table.clear(self._questInbox)
	self._questShowing = nil
	setVisible(self._questText, false)
	setVisible(self._questReward, false)
	-- (2026-10-21, FinalGameplayHUD) nothing waiting for the spot
	self._calloutPending = nil
	self._countdownHeld = false
	self._plateFreeAt = -math.huge
	writeSpot(self)
end

export type Inspection = {
	Banner: string?, -- the line showing (nil when none)
	BannerQueue: { string },
	Countdown: string?,
	CountdownRed: boolean,
	Callout: string?,
	Prompt: string?,
	PromptQueue: { string },
	-- (weekly quests) the quest call-out showing: { Title, Text, Reward } (nil when none), and the ones waiting
	Quest: { Title: string, Text: string, Reward: string }?,
	QuestQueue: { string },
	-- (2026-10-11, HUD redesign; nil without it) the redesign drives this screen; the pill's shine band showing
	Redesign: boolean?,
	PromptShine: boolean?,
	-- (2026-10-16, GameplayHUDNew; nil without it) the new looks: "HudNew"; the countdown ring's tint (hex), it is
	-- bursting (at 0); the team call-out's word, rest and ink (hex) while one shows
	CountdownLook: string?,
	CountdownRing: string?,
	CountdownBurst: boolean?,
	CalloutLook: string?,
	CalloutTeam: string?,
	CalloutRest: string?,
	CalloutInk: string?,
	-- (2026-10-21, FinalGameplayHUD; nil without it) a Final template; the call-out waiting for a flag plate; the ring
	-- waiting for the spot
	Final: boolean?,
	CalloutPending: string?,
	CountdownHeld: boolean?,
}

function HudCallouts.Inspect(self: HudCallouts): Inspection
	local bannerQueue, promptQueue = {}, {}
	for _, item in self._bannerQueue do
		table.insert(bannerQueue, item.Text)
	end
	for _, item in self._promptQueue do
		table.insert(promptQueue, item.Text)
	end
	local shown = function(gui: GuiObject?): boolean
		return gui ~= nil and gui.Visible
	end
	local number = Ui.textLabel(self._number)
	local questQueue = {}
	for _, item in self._questQueue do
		table.insert(questQueue, item.Text)
	end
	local quest: { Title: string, Text: string, Reward: string }? = nil
	if self._questShowing ~= nil and self._calloutShowing ~= nil and shown(self._callout) then
		quest = {
			Title = Ui.getText(if self._newCallout then self._calloutRest else self._calloutLabel), -- (2026-10-16) Rest on the new one
			Text = if self._questText ~= nil and (self._questText :: TextLabel).Visible then (self._questText :: TextLabel).Text else "",
			Reward = if self._questReward ~= nil and (self._questReward :: TextLabel).Visible then (self._questReward :: TextLabel).Text else "",
		}
	end
	-- (2026-10-11, HUD redesign) red: today's red text, or the red gradient
	local redGradient = self._redGradient
	local red = number ~= nil and (number.TextColor3 == RED or (redGradient ~= nil and redGradient.Enabled)
		or (self._newCountdown and number.TextColor3 == HudCallouts.HotNumber))
	local calloutShowing = if self._calloutShowing ~= nil and shown(self._callout) then self._calloutShowing :: Showing else nil
	local ring = self._ring
	return {
		Banner = if self._bannerShowing ~= nil and shown(self._banner) then (self._bannerShowing :: Showing).Text else nil,
		BannerQueue = bannerQueue,
		Countdown = if shown(self._countdown) then Ui.getText(self._number) else nil,
		CountdownRed = shown(self._countdown) and red,
		Callout = if self._calloutShowing ~= nil and shown(self._callout) then (self._calloutShowing :: Showing).Text else nil,
		Prompt = if self._promptShowing ~= nil and shown(self._prompt) then (self._promptShowing :: Showing).Text else nil,
		PromptQueue = promptQueue,
		Quest = quest,
		QuestQueue = questQueue,
		Redesign = if self._redesign then true else nil,
		PromptShine = if self._redesign then shown(self._prompt) and shown(self._shine) else nil,
		CountdownLook = if self._newCountdown then "HudNew" else nil,
		CountdownRing = if self._newCountdown and ring ~= nil then ring.ImageColor3:ToHex() else nil,
		CountdownBurst = if self._newCountdown then shown(self._countdown) and self._burstAt ~= nil else nil,
		CalloutLook = if self._newCallout then "HudNew" else nil,
		CalloutTeam = if self._newCallout and calloutShowing ~= nil and (calloutShowing.Word or "") ~= "" then calloutShowing.Word else nil,
		CalloutRest = if self._newCallout and calloutShowing ~= nil then Ui.getText(self._calloutRest) else nil,
		CalloutInk = if calloutShowing ~= nil and calloutShowing.Ink ~= nil then (calloutShowing.Ink :: Color3):ToHex() else nil,
		Final = if self._final then true else nil,
		CalloutPending = if self._calloutPending ~= nil then (self._calloutPending :: Showing).Text else nil,
		CountdownHeld = if self._final then self._countdownHeld else nil,
	}
end

function HudCallouts.Destroy(self: HudCallouts)
	if self._bannerSpray ~= nil then
		(self._bannerSpray :: InkSplat.Spray):Destroy() -- (2026-10-09)
		self._bannerSpray = nil
	end
	if self._banner ~= nil and self._motion == "Splat" then
		Fade.forget(self._banner :: GuiObject)
	end
	-- (2026-10-11, HUD redesign) the captured looks (before the quest labels go) and the runtime band / gradient
	if self._redesign then
		for _, part in { self._callout, self._countdown, self._prompt } do
			if part ~= nil then
				Fade.forget(part)
			end
		end
		table.clear(self._fades)
		if self._shine ~= nil then
			(self._shine :: Frame):Destroy()
			self._shine = nil
			self._shineGradient = nil
		end
		if self._redGradient ~= nil then
			(self._redGradient :: UIGradient):Destroy()
			self._redGradient = nil
		end
	end
	-- (2026-10-16, GameplayHUDNew) the captured looks, the runtime ring / blob, the 1x droplets
	for _, part in self._captured do
		Fade.forget(part)
	end
	table.clear(self._captured)
	table.clear(self._fades)
	if self._quickSpray ~= nil then
		(self._quickSpray :: InkSplat.Spray):Destroy()
		self._quickSpray = nil
	end
	if self._burstRing ~= nil then
		(self._burstRing :: Frame):Destroy()
		self._burstRing = nil
	end
	if self._blob ~= nil and self._blobMade then
		(self._blob :: ImageLabel):Destroy()
	end
	self._blob = nil
	table.clear(self._bannerQueue)
	table.clear(self._promptQueue)
	self._bannerShowing = nil
	self._calloutShowing = nil
	self._promptShowing = nil
	-- (weekly quests)
	for _, connection in self._questConnections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(self._questConnections)
	table.clear(self._questQueue)
	table.clear(self._questInbox)
	self._questShowing = nil
	for _, label in { self._questText, self._questReward } do
		if label ~= nil then
			label:Destroy()
		end
	end
	self._questText = nil
	self._questReward = nil
	-- (2026-10-21, FinalGameplayHUD) this module's side of the shared spot
	if self._final then
		for _, name in { "SpotCallout", "SpotBanner", "SpotCountdown" } do
			self._root:SetAttribute(name, nil)
		end
	end
	self._calloutPending = nil
end

return HudCallouts
