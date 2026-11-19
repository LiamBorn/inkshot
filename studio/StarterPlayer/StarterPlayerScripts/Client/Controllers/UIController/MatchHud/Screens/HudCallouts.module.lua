--!strict
--[[
	HudCallouts — the Figma "Gameplay Polishing" pieces of the GameplayHUDScreen (user request 2026-10-06), on
	the screen's runtime clone, driven by MatchHud. Every part is optional (a screen without it skips it), and
	everything moves with the frame clock (UIScale / Position / Rotation and UI/Fade, no tweens: the screen
	transitions restore transparencies, and specs step a fake clock):

	  Screen.Countdown       the match's last 10 seconds: 10 … 1, each second stamping in (the look below)
	  Screen.Callout         "1 Minute Left!" / "30 Seconds Left!" when the time left crosses 60 s / 30 s (or
	                         the server's OneMinuteLeft call-out): one line on the frame (below); on a Final
	                         template also the HUD's short notifications
	  Screen.KillBanner      the viewer's feats (Models/KillFeats: Double Splat, Revenge, …): :Banner hands each
	                         line to the announcement stack (below); the part itself stays hidden
	Hidden while the HUD is (Visible = false: the map, a menu, splatted); the time call-outs only fire while the
	round runs (Live), never in overtime.

		HudCallouts.new(screenRoot) -> HudCallouts?          nil when the screen has none of the parts
		:Banner(text, kind?, now)    :Notify(text, now, hold?, priority?)    :TimeCallout(seconds, now)
		:Step(frame, state)          state: { Visible, Remaining?, Live, Overtime, SpecialReady, SpecialKey }
		:HasCallout() / :HasPrompt()    :Reset()    :Inspect()    :Destroy()
	(weekly quests, client helper 2026-10-10; reference/quests/PLAN.md §5.1, CONTRACT.md §6) Screen.Callout also shows
	"QUEST COMPLETE!" for the viewer's own completed quest, with the quest's text under the pill (QuestText) and the
	reward counting up as its coins land on a gold tag at the pill's corner (QuestReward, "+500 Coins"); both built
	here, hidden until then. It starts when the eruption does (QuestController.QuestEvents.Started: FXController's
	QuestBurst, so after a respawn too), counts with QuestEvents.Counted and stays until the coins are in (Finished) plus
	a moment (at least QuestHold, at most QUEST_MAX). It takes the slot like the time call-outs; a time call-out cuts in
	and the quest call-out comes back after it. Several queue. A screen without the call-out hands "QUEST COMPLETE! +500
	Coins" to :Notify ((2026-10-29) which shows nothing there: the notification pill went). Eruptions from the lobby
	puppet have no HUD.
	(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) While QuestController's QuestToast is bound
	(QuestEvents.hasBanner: the "Quest Completed" banner on its own screen) none of this is queued: the banner shows it.
		:QuestComplete(info, now)   info { Key, Text, Amount, Kind }   :QuestCount(key, counted, now)   :QuestDone(key, now)
	(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/PLAN.md M12 / M13; the preview's hud.js at 1x speed) The
	looks, each detected on its own part ((2026-10-29) the only ones left: a part without its look stays hidden):
	  Countdown  drawn when Countdown's RingTint attribute is a Color3 (that tint), or when the ScreenGui's Layout is
	             "GameplayHUDNew" and RingTint isn't false (the clock's red #ff4b4b). The ring (white art) wears the
	             tint the whole time it counts; the box stamps on (Stamp at half speed); every second the number stamps
	             from x1.6 and the box pulses x1.08; the number turns pale red (#ffd0d0) from 3; at 0 the box grows x1.5
	             while it fades (0.5 s) and a white ink ring bursts out of it with droplets. Its number is "Number" (or
	             the Figma import's "Count").
	  Callout    drawn when Callout has Team and Rest (text labels or designer text frames) and no Label: one line
	             centred on the frame, laid out from the words' text bounds (TextService, the FredokaOne line at the
	             labels' height): the words in Rest alone (Team stays hidden), sliding in 70 px; it holds CalloutHold
	             (from its start) and drips away (falls 26 px while it fades, 0.45 s).
	  (2026-10-29, old HUD cleanup stage 8a) HudCallouts.inkName (a team's ink name in a palette: "Magenta") went: no game
	  code called it since 2026-10-28 (the match HUD's Store:TeamName(teamId) reads the team folder's DisplayName).
	(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/announce/CHANGES.md; PLAN §7, D10 / D14 / D23) On a
	Design = "Final" template (read when it binds) the announcement plate (GameplayHUDNew.Final.Announce, lane A) shares
	this spot: the plate, the call-out and the countdown ring show one at a time, through attributes on the Screen frame:
	this module writes SpotCallout / SpotBanner / SpotCountdown ((2026-10-29) SpotBanner always false: no kill-banner
	line shows here), Announce writes SpotPlate / SpotPlateFlag. Without Design = "Final" nothing below applies.
	  - the notifications (GO!, OVERTIME!, Toast / Banner texts) show in the call-out like the time call-outs (Rest
	    alone, centred); the special's prompt is Announce's lane B (D14)
	  - :Banner skips "Splat Streak xN" (D10)
	  - a call-out waits while a flag plate is up (any other plate gives way to it); a quest call-out waits for any plate
	  - the countdown ring waits while a plate or a call-out is up, and lands again after
	  - (2026-10-22, the user: the announcement takes the kill banner's look, in one stack) while the announcement stack
	    is bound (the Screen frame's AnnounceStack attribute) a kill-banner line goes to it, appended to the
	    AnnounceStackInbox attribute ("kind \t now \t text", one a line)
	(2026-10-29, old HUD cleanup stage 7: reference/final_gameplay_hud/build/cleanup/strip/stage7/NOTES.md) The old looks
	are gone: the kill banner's own drawing (its 10-09 Splat motion, the 10-08 jelly pop of MotionStyle = "Goo", the
	chain take-over, its queue and droplets), the SpecialPrompt notification pill (the special's "Press F" prompt, its
	fit and shine), the 10-06 countdown / call-out / pill motion and the 10-11 HUD redesign's Panel landings (the screen's
	Redesign attribute is no longer read), the Label call-out and the CTF team call-out (:TeamCallout's word in its ink,
	the slime blob, the droplets; no game caller since 2026-10-28), with HasBanner, specialText, inkGradient and the looks
	calloutLook / countdownLook / promptLook / promptShine. Only the deleted templates drew them
	(build/cleanup/backup/templates). Every template now gets the looks above or nothing, without an error and with
	nothing half-drawn: KillBanner and SpecialPrompt stay hidden from the bind, and so do a Countdown without a ring tint
	and a Callout with a Label. A kill-banner line shows only in the announcement stack (a Final template with
	Final.Announce bound; else nowhere). The notifications show only in a Final template's call-out: elsewhere
	:HasPrompt() is false and MatchHud keeps them on its toast line, as it does "1 MINUTE LEFT!" when :HasCallout() is
	false.
	(2026-11-18, the FinalV5 build piece E: reference/gameplay_ui_build/round/CHANGES.md) On a Final template:
	  - the font is the template's own (the Callout's labels: FinalV5 Luckiest Guy, else FredokaOne), for the call-out's
	    measured line and the quest call-out's labels
	  - a Duel round banner that GameplayHUDNew.RoundEnd took (ROUND WON / LOST / DRAW, MATCH POINT: the Screen frame's
	    RoundEndTook / RoundEndTookAt) is not shown again as a band row (:Notify skips that toast)
	  - while the round-end words show (the Screen's RoundEndSpot) SpotCallout is on: the band's rows give way as for a
	    call-out; the countdown ring and a quest call-out wait
]]

local TextService = game:GetService("TextService")

local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local Format = require(game:GetService("ReplicatedStorage").Shared.Utilities.Format) -- (2026-11-13, Modular) the shared commas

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
	-- (2026-10-29, old HUD cleanup stage 7) not read any more (the pill's special prompt went); MatchHud still passes them
	SpecialReady: boolean,
	SpecialKey: string, -- the special's key on this device ("" on touch)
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
}

local HudCallouts = {}
HudCallouts.__index = HudCallouts

HudCallouts.CountdownFrom = 10
HudCallouts.RedFrom = 3 -- the countdown turns red from this second (user request: "3 seconds left")
HudCallouts.CalloutHold = 2.6
HudCallouts.Marks = table.freeze({ 60, 30 }) -- seconds left with a call-out
HudCallouts.MarkText = table.freeze({ [60] = "1 Minute Left!", [30] = "30 Seconds Left!" } :: { [number]: string })
-- (weekly quests, 2026-10-10)
HudCallouts.QuestTitle = "QUEST COMPLETE!"
HudCallouts.QuestHold = 2.6 -- seconds the quest call-out holds at least (after its slide in)

local CALLOUT_IN = 0.38 -- (the 10-06 slide's way in: only the quest call-out's QUEST_MAX still counts from it)
local MARK_LATE = 3 -- a mark crossed more than this long ago (a late join) is skipped
local PROMPT_FONT = Enum.Font.FredokaOne -- (the call-out line's TextService font; (2026-11-18) the template's: fontOf)
-- (weekly quests, 2026-10-10) the quest call-out
local QUEST_AFTER = 0.7 -- it stays this long after the last coin is in
local QUEST_MAX = 5.5 -- seconds it shows at most
local QUEST_STALE = 8 -- a quest call-out still waiting this long after its coins landed is dropped
local QUEST_QUEUE = 4
local QUEST_GOLD = Color3.fromRGB(255, 212, 70)
local QUEST_INK = Color3.fromRGB(10, 7, 18)
local QUEST_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
-- (2026-11-18, FinalV5 D29) the template fonts this measures with (TextService takes an Enum.Font)
local FONT_ENUMS: { [string]: Enum.Font } = { LuckiestGuy = Enum.Font.LuckiestGuy, FredokaOne = Enum.Font.FredokaOne }
local ROUND_TOOK_WINDOW = 1 -- s a banner's toast may follow GameplayHUDNew.RoundEnd taking it
local HIDDEN = 0.001
local WHITE = Color3.new(1, 1, 1)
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
local NEW_REDUCED_FADE = 0.12

type Fields = {
	_root: Instance,
	_banner: GuiObject?, -- (2026-10-29) the KillBanner: hidden (its lines go to the announcement stack)
	_countdown: GuiObject?, -- (2026-10-29) a drawn one only (RingTint / Layout), else nil
	_ring: ImageLabel?,
	_number: GuiObject?,
	_numberColor: Color3,
	_countdownValue: number?,
	_countdownAt: number,
	_countdownEntered: number, -- when the countdown appeared (its ring grows in)
	_callout: GuiObject?, -- (2026-10-29) a drawn one only (Team + Rest, no Label), else nil
	_calloutHome: UDim2,
	_calloutShowing: Showing?,
	_calloutFreeAt: number, -- (2026-10-06) the slot is the call-out's until then (a waiting quest call-out starts after)
	_marksShown: { [number]: boolean },
	_lastRemaining: number?,
	_visible: boolean,
	_now: number,
	-- (weekly quests, 2026-10-10)
	_questQueue: { QuestItem },
	_questShowing: QuestItem?,
	_questInbox: { { [string]: any } },
	_questText: TextLabel?,
	_questReward: TextLabel?,
	_questConnections: { any },
	_questShown: string, -- the reward tag's words shown
	_turns: { [GuiObject]: number }, -- the countdown's authored Rotation
	_fades: { [GuiObject]: number }, -- the Fade amount last written per part (nil: write the next one)
	-- (2026-10-16, GameplayHUDNew)
	_ringTint: Color3,
	_burstAt: number?, -- the countdown hit 0: the box bursts from here
	_burstRing: Frame?, -- the white ink ring (runtime, Archivable = false)
	_calloutTeam: GuiObject?, -- (2026-10-29) kept hidden: no team word any more
	_calloutRest: GuiObject?,
	_teamHome: { Size: UDim2 }, -- (Team's height is the line's)
	_restHome: { Position: UDim2, Size: UDim2 },
	_calloutAspect: number, -- the call-out's width / height
	_quickSpray: InkSplat.Spray?, -- the burst's droplets at 1x (stepped on now x TimeScale)
	_line: { Rest: UDim2 }?, -- the showing line's layout
	_captured: { GuiObject }, -- parts this module captured for Fade (forgotten on Destroy)
	-- (2026-10-21, FinalGameplayHUD)
	_final: boolean, -- the screen's Design is "Final" (read when it bound): the plate shares the spot, no pill
	_calloutPending: Showing?, -- a call-out waiting for a flag plate to go
	_countdownHeld: boolean, -- the ring waited for the spot (it lands again when it comes back)
	-- (2026-11-18, FinalV5 D29) the template's font: TextService's (the call-out's line) and the labels' (quest call-out)
	_font: Enum.Font,
	_face: Font,
}

export type HudCallouts = typeof(setmetatable({} :: Fields, HudCallouts))

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function easeOutCubic(t: number): number
	local u = 1 - t
	return 1 - u * u * u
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

-- (weekly quests) Thousands commas: 1500 -> "1,500". (2026-11-13, Modular) One copy, Shared.Utilities.Format (it was
-- this function, byte for byte; QuestDraw and MissionsTrack use it too).
local commas = Format.commas

-- (weekly quests) The reward tag: "+500 Coins" (the coins landed so far).
function HudCallouts.questRewardText(counted: number, kind: string?): string
	local word = if kind == nil or kind == "Coins" then "Coins" elseif kind == "Xp" then "XP" else kind
	return "+" .. commas(math.max(0, counted)) .. " " .. word
end

-- (weekly quests) A label of the quest call-out, built under Screen.Callout (hidden until a quest shows). (2026-11-18)
-- `face`: the template's font (default FredokaOne).
local function questLabel(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3, stroke: number, rotation: number, face: Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = size
	label.Rotation = rotation
	label.BackgroundTransparency = 1
	label.FontFace = face or QUEST_FONT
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

-- The width of `text` in FredokaOne at 100 px (the call-out's line). (2026-11-18) `font`: the template's (default
-- FredokaOne).
local function textWidth(text: string, font: Enum.Font?): number
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, font or PROMPT_FONT, Vector2.new(100000, 1000))
	end)
	return if ok then size.X else 50 * #text
end

-- (2026-11-18, FinalV5 D29) The template's font: the call-out's first label (Rest, else Team) names it (Luckiest Guy on
-- FinalV5); FredokaOne for any other or none. Returns TextService's font and the labels' Font.
function HudCallouts.fontOf(callout: Instance?): (Enum.Font, Font)
	local found: TextLabel? = nil
	for _, name in { "Rest", "Team" } do
		local part = if callout ~= nil then callout:FindFirstChild(name) else nil
		if part ~= nil then
			local label = if part:IsA("TextLabel") then part else part:FindFirstChildWhichIsA("TextLabel", true)
			if label ~= nil then
				found = label :: TextLabel
				break
			end
		end
	end
	if found ~= nil then
		local family = found.FontFace.Family
		local name = string.match(family, "([^/]+)%.json$")
		local enum = if name ~= nil then FONT_ENUMS[name] else nil
		if enum ~= nil and enum ~= PROMPT_FONT then
			return enum, Font.new(family)
		end
	end
	return PROMPT_FONT, QUEST_FONT
end

------------------------------------------------------------------------------------------------
-- (2026-10-16, GameplayHUDNew) the call-out's line and the new looks (pure)
------------------------------------------------------------------------------------------------

-- FredokaOne's line height per point of text size (TextService; ~1.2 on Roblox). (2026-11-18) per font.
local lineFactors: { [Enum.Font]: number } = {}
local function lineHeight(font: Enum.Font?): number
	local key = font or PROMPT_FONT
	local factor = lineFactors[key]
	if factor == nil then
		local ok, size = pcall(function(): Vector2
			return TextService:GetTextSize("Hg", 100, key, Vector2.new(100000, 1000))
		end)
		factor = if ok and size.Y > 0 then size.Y / 100 else 1
		lineFactors[key] = factor
	end
	return factor :: number
end

export type CalloutLine = {
	TeamRight: number, -- the team word's right edge (the call-out's width units: 0 = its left edge, 1 = its right)
	RestLeft: number, -- where the rest of the line starts
	TeamWidth: number,
	RestWidth: number,
	TeamCentre: number, -- the team word's middle
}

-- The call-out's one line, centred on the frame, in its width units: `word` (may be "") then " " .. `rest`, both drawn
-- `height` high (the labels' share of the frame's height) on a frame `aspect` (width / height) wide. The widths are the
-- FredokaOne line at that height (what the labels' TextBounds read once drawn). (2026-11-18) `font`: the template's
-- (HudCallouts.fontOf; default FredokaOne).
function HudCallouts.calloutLine(word: string, rest: string, height: number, aspect: number, font: Enum.Font?): CalloutLine
	local perPoint = height / math.max(aspect, 1e-3) / lineHeight(font) / 100 -- width units per TextService px at 100
	local teamWidth = if word ~= "" then textWidth(word, font) * perPoint else 0
	local space = if word ~= "" and rest ~= "" then textWidth(" ", font) * perPoint else 0
	local restWidth = if rest ~= "" then textWidth(rest, font) * perPoint else 0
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
	RestSlide: number, -- design px the rest still sits to the right
	RestAlpha: number, -- of the line's alpha
}

-- The call-out `age` s after it starts and `outAge` s into its drip (nil: holding). Reduced motion: fades only.
-- (2026-10-29, old HUD cleanup stage 7) the team word's stamp and the slime blob went with the team call-out.
function HudCallouts.newCalloutLook(age: number, outAge: number?, reduced: boolean?): NewCalloutLook
	local alpha, fall = 1, 0
	local restSlide, restAlpha = 0, 1
	if reduced then
		alpha = math.clamp(age / NEW_REDUCED_FADE, 0, 1)
	else
		alpha = math.min(1, math.max(age, 0) / NEW_FADE_IN)
		local slide = easeOutCubic(clamp01((age - NEW_REST_AT) / NEW_REST_IN))
		restSlide = NEW_REST_SLIDE * (1 - slide)
		restAlpha = slide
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
		RestSlide = restSlide,
		RestAlpha = restAlpha,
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
-- The call-out's timing
------------------------------------------------------------------------------------------------

-- The call-out's way in / out: (2026-10-16, GameplayHUDNew) its hold counts from its start (the preview's 2.6 s), then
-- it drips away. (2026-10-29, old HUD cleanup stage 7) the only call-out left: the classic slide and the 10-11 HUD
-- redesign's Panel landing went with their looks.
local function calloutIn(_self: HudCallouts): number
	return 0
end

local function calloutOut(_self: HudCallouts): number
	return HudCallouts.CalloutDrip
end

-- A quest call-out shows QUEST_MAX at most, plus however much longer the landing takes than the slide.
local function questMax(self: HudCallouts): number
	return QUEST_MAX + (calloutIn(self) - CALLOUT_IN)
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

-- The countdown's tint: Countdown.RingTint (a Color3; false = none: (2026-10-29) the countdown then stays hidden), else
-- the clock's red on the new layout.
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

-- The parts of the look: the ring's tint, the countdown's white ink ring (runtime) and its 1x droplets, the call-out's
-- words and their homes. (2026-10-29, old HUD cleanup stage 7) no team word, slime blob or call-out droplets any more.
local function setUpNew(self: HudCallouts)
	local root = self._root
	local countdown = self._countdown
	if countdown ~= nil then
		if self._ring ~= nil then
			(self._ring :: ImageLabel).ImageColor3 = self._ringTint
		end
		self._turns[countdown] = countdown.Rotation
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
	local callout, team, rest = self._callout, self._calloutTeam, self._calloutRest
	if callout ~= nil and team ~= nil and rest ~= nil then
		self._teamHome = { Size = team.Size }
		self._restHome = { Position = rest.Position, Size = rest.Size }
		local aspect = callout:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect ~= nil and aspect.AspectRatio > 0 then
			self._calloutAspect = aspect.AspectRatio
		elseif callout.AbsoluteSize.X > 1 and callout.AbsoluteSize.Y > 1 then
			self._calloutAspect = callout.AbsoluteSize.X / callout.AbsoluteSize.Y
		end
		capture(self, callout)
	end
	if countdown ~= nil then
		self._quickSpray = InkSplat.Spray.new(InkSplat.layer(root, "InkFx", 15))
	end
end

-- Lays the call-out's one line out: its words alone in Rest, centred on the frame (Team stays hidden).
local function layoutCallout(self: HudCallouts, rest: string)
	local team, restNode = self._calloutTeam, self._calloutRest
	if team == nil or restNode == nil then
		return
	end
	local teamHome, restHome = self._teamHome, self._restHome
	local height = if teamHome.Size.Y.Scale > 0 then teamHome.Size.Y.Scale else restHome.Size.Y.Scale
	local line = HudCallouts.calloutLine("", rest, height, self._calloutAspect, self._font)
	Ui.setText(restNode, rest)
	local restWidth = math.max(restHome.Size.X.Scale, line.RestWidth * 1.15)
	local restSize = UDim2.new(restWidth, 0, restHome.Size.Y.Scale, restHome.Size.Y.Offset)
	-- a call-out without a team: the words alone, centred
	setAlign(restNode, Enum.TextXAlignment.Center)
	local restX = 0.5 + restWidth * (restNode.AnchorPoint.X - 0.5)
	restNode.Size = restSize
	local restPosition = UDim2.new(restX, 0, restHome.Position.Y.Scale, restHome.Position.Y.Offset)
	restNode.Position = restPosition
	setVisible(team, false) -- (2026-10-29, old HUD cleanup stage 7) no team word any more
	self._line = { Rest = restPosition }
end

-- Writes a call-out's words (Rest alone, centred).
local function writeCallout(self: HudCallouts, showing: Showing)
	layoutCallout(self, showing.Text)
end

-- (2026-10-21, FinalGameplayHUD) The shared spot's attributes on the Screen frame (Announce writes SpotPlate*).
local function plateUp(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlate") == true
end

local function plateFlag(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlateFlag") == true
end

-- (2026-11-18, FinalV5) The round-end words show (GameplayHUDNew.RoundEnd: ROUND WON / LOST / DRAW, MATCH POINT).
local function roundEndUp(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("RoundEndSpot") == true
end

-- (2026-11-18, FinalV5) GameplayHUDNew.RoundEnd took this banner just now (its words replace the band row): forgets it.
local function roundEndTook(self: HudCallouts, text: string, now: number): boolean
	local root = self._root
	local took, at = root:GetAttribute("RoundEndTook"), root:GetAttribute("RoundEndTookAt")
	if not self._final or took ~= text or type(at) ~= "number" or math.abs(now - at) > ROUND_TOOK_WINDOW then
		return false
	end
	root:SetAttribute("RoundEndTook", nil)
	root:SetAttribute("RoundEndTookAt", nil)
	return true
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

-- What this module holds of the spot: a call-out (showing, or waiting for a flag plate), the last-10-s countdown.
-- (2026-10-29, old HUD cleanup stage 7) no kill-banner line of its own any more: SpotBanner stays false (Announce reads it).
local function writeSpot(self: HudCallouts)
	if not self._final then
		return
	end
	setSpot(self, "SpotCallout", self._calloutShowing ~= nil or self._calloutPending ~= nil or roundEndUp(self)) -- (2026-11-18) + the round-end words
	setSpot(self, "SpotBanner", false)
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
	-- (2026-10-29, old HUD cleanup stage 7) only today's looks are drawn: a countdown with a ring tint (RingTint, or
	-- Layout = "GameplayHUDNew"), a call-out with Team + Rest and no Label. All four parts are hidden at the end of the
	-- bind, and what nothing draws any more stays hidden: the kill banner, the pill, an older countdown or call-out
	local parts = { banner, countdown, callout, prompt }
	local gui = if screenRoot:IsA("ScreenGui") then screenRoot else screenRoot:FindFirstAncestorOfClass("ScreenGui")
	local tint = newCountdownTint(countdown, gui)
	if tint == nil then
		countdown = nil -- an older countdown (no ring tint): not drawn
	end
	local team, rest = Ui.gui(callout, "Team"), Ui.gui(callout, "Rest")
	if team == nil or rest == nil or Ui.gui(callout, "Label") ~= nil then
		callout = nil -- an older call-out (a Label): not drawn
	end
	local number = Ui.gui(countdown, "Number") or Ui.gui(countdown, "Count") -- (2026-10-16) the Figma import's name
	local numberLabel = Ui.textLabel(number)
	local font, face = HudCallouts.fontOf(callout) -- (2026-11-18, FinalV5 D29) the template's own
	local fields: Fields = {
		_root = screenRoot,
		_banner = banner,
		_countdown = countdown,
		_ring = Ui.image(countdown, "Ring"),
		_number = number,
		_numberColor = if numberLabel ~= nil then numberLabel.TextColor3 else Color3.new(1, 1, 1),
		_countdownValue = nil,
		_countdownAt = -math.huge,
		_countdownEntered = -math.huge,
		_callout = callout,
		_calloutHome = if callout ~= nil then callout.Position else UDim2.new(),
		_calloutShowing = nil,
		_calloutFreeAt = -math.huge,
		_marksShown = {},
		_lastRemaining = nil,
		_visible = false,
		_now = 0,
		_questQueue = {},
		_questShowing = nil,
		_questInbox = {},
		_questText = nil,
		_questReward = nil,
		_questConnections = {},
		_questShown = "",
		_turns = {},
		_fades = {},
		_ringTint = tint or HudCallouts.RingTint,
		_burstAt = nil,
		_burstRing = nil,
		_calloutTeam = if callout ~= nil then team else nil,
		_calloutRest = if callout ~= nil then rest else nil,
		_teamHome = { Size = UDim2.new() },
		_restHome = { Position = UDim2.new(), Size = UDim2.new() },
		_calloutAspect = 666 / 91,
		_quickSpray = nil,
		_line = nil,
		_captured = {},
		_final = false,
		_calloutPending = nil,
		_countdownHeld = false,
		_font = font,
		_face = face,
	}
	local self = setmetatable(fields, HudCallouts)
	-- (weekly quests, 2026-10-10) the quest call-out's lines under / on the call-out's pill, and its moments
	if callout ~= nil then
		local text = callout:FindFirstChild("QuestText")
		local reward = callout:FindFirstChild("QuestReward")
		self._questText = if text ~= nil and text:IsA("TextLabel") then text
			else questLabel(callout, "QuestText", UDim2.fromScale(0.5, 1.13), UDim2.fromScale(1.15, 0.36), Color3.new(1, 1, 1), 3, 0, self._face)
		self._questReward = if reward ~= nil and reward:IsA("TextLabel") then reward
			else questLabel(callout, "QuestReward", UDim2.fromScale(0.93, 0.02), UDim2.fromScale(0.45, 0.46), QUEST_GOLD, 4, -6, self._face)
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
	-- (2026-10-16, GameplayHUDNew) the countdown and the call-out of today's look
	setUpNew(self)
	-- (2026-10-21, FinalGameplayHUD) the Final template: the announcement plate shares the spot, no pill (lane B)
	self._final = gui ~= nil and gui:GetAttribute("Design") == "Final"
	for _, part in parts do
		setVisible(part, false)
	end
	return self
end

function HudCallouts.HasCallout(self: HudCallouts): boolean
	return self._callout ~= nil
end

function HudCallouts.HasPrompt(self: HudCallouts): boolean
	-- (2026-10-21, FinalGameplayHUD) on Final the call-out shows the notifications. (2026-10-29, old HUD cleanup stage 7)
	-- nothing else does: the notification pill went (without this MatchHud keeps them on its toast line)
	return self._final and self._callout ~= nil
end

------------------------------------------------------------------------------------------------
-- Kill banner (handed over: no drawing of its own since 2026-10-29)
------------------------------------------------------------------------------------------------

--[[
	A kill-banner line: the viewer's feats (MatchHud: Models/KillFeats' lines; "Chain" for Double -> Triple Splat).
	(2026-10-22) On a Final template the announcement stack draws them (handOff: GameplayHUDNew.Final.Announce sets
	AnnounceStack while it is bound), never the streak's line (D10). (2026-10-29, old HUD cleanup stage 7) This module
	draws no kill banner any more (its Splat motion, the MotionStyle = "Goo" jelly, the chain take-over, the queue):
	without a stack (another template, or Announce not bound) a line shows nowhere and Screen.KillBanner stays hidden.
	The part stays in the template: Announce reads its look (the slash picture, the title's font and colours, the tilt,
	InkColor).
]]
function HudCallouts.Banner(self: HudCallouts, text: string, kind: string?, now: number)
	if self._banner == nil or text == "" then
		return
	end
	local lineKind = kind or "Feat"
	if self._final and lineKind == "Streak" then
		return -- (2026-10-21, FinalGameplayHUD D10) the announcement plate shows every streak, the viewer's too
	end
	handOff(self, text, lineKind, now) -- (2026-10-22) the announcement stack shows it (false: nothing does)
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
	-- (2026-10-21, FinalGameplayHUD D23) the ring waits while the plate or a call-out is up (no burst meanwhile), and
	-- lands again when it comes back ((2026-10-29) a kill-banner line held it too: none shows here any more).
	-- (2026-11-18, FinalV5) and while the round-end words show
	if self._final and (plateUp(self) or self._calloutShowing ~= nil or roundEndUp(self)) then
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
		if value ~= nil then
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
		elseif previous ~= nil then
			-- it ran out (not a new round's clock jumping back up): the box bursts. (2026-11-12, audit client_ui_hud#21) only
			-- from its last second, or at 0 while the round still runs (into OVERTIME too): a round that stops being live with
			-- seconds left (an early win; GameplayScreen.remaining reads 0 once the phase is Ended) shows no "0"
			local remaining = state.Remaining
			local jumpedUp = remaining ~= nil and remaining > HudCallouts.CountdownFrom
			if not jumpedUp and (previous == 1 or (state.Live and remaining ~= nil and remaining <= 0)) then
				self._burstAt = now
				Ui.setText(self._number, "0")
				launchBurst(self, countdown, now)
			end
		end
	end
	stepCountdownNew(self, countdown, value, now) -- (2026-10-16, GameplayHUDNew)
end

------------------------------------------------------------------------------------------------
-- Time call-outs (1 minute / 30 seconds left)
------------------------------------------------------------------------------------------------

-- A call-out takes the slot now (a time call-out, or a notification on a Final template): a quest call-out gives way.
-- (2026-10-29, old HUD cleanup stage 7) no kill-banner line to give way any more (none shows here).
local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (2026-11-09, GameplayShowcase; reference/gameplay_showcase/build/CHANGES.md) on the Splat band every time and notification
	-- call-out is a row of the announcement stack in the band's look ("1 MINUTE LEFT!", "GO!", "OVERTIME!", the toasts), so
	-- every notification on screen wears the same design; a quest call-out and any other template keep the call-out
	local band = self._root:FindFirstChild("Announce")
	if (showing.Kind == "Time" or showing.Kind == "Note") and band ~= nil and band:GetAttribute("Look") == "Splat" then
		if handOff(self, showing.Text, "Notice", now) then
			return
		end
	end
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
	self._calloutShowing = showing
	writeCallout(self, showing) -- (2026-10-16) the one line
	-- (2026-10-06, user request) the call-out is more important: it takes the slot (a waiting quest call-out starts after)
	self._calloutFreeAt = now + calloutIn(self) + HudCallouts.CalloutHold + calloutOut(self)
	writeSpot(self) -- (2026-10-21) at once: the plate gives way before its next frame
end

local function showCallout(self: HudCallouts, seconds: number, now: number)
	local text = HudCallouts.MarkText[seconds]
	if self._callout == nil or text == nil then
		return
	end
	self._marksShown[seconds] = true
	startCallout(self, { Text = text, Kind = "Time", Started = now, Ends = now + calloutIn(self) + HudCallouts.CalloutHold }, now)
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
	-- (2026-11-12, audit client_ui_hud#20) a waiting quest call-out starts only while the HUD shows: under the map, a
	-- menu or the death screen it waits instead of running its clock out unseen (QUEST_STALE still drops a late one)
	if showing == nil and now >= self._calloutFreeAt and not plateUp(self) and not roundEndUp(self) and self._visible then -- (2026-10-21) not over a plate; (2026-11-18) nor the round-end words
		while #self._questQueue > 0 do
			local item = table.remove(self._questQueue, 1) :: QuestItem
			local doneAt = item.DoneAt
			if doneAt ~= nil and now - doneAt > QUEST_STALE then
				continue -- long over (the HUD was away): not shown late
			end
			quest = item
			self._questShowing = item
			local ends = now + calloutIn(self) + HudCallouts.QuestHold
			showing = { Text = HudCallouts.QuestTitle, Kind = "Quest", Started = now, Ends = ends }
			self._calloutShowing = showing
			self._calloutFreeAt = ends + calloutOut(self)
			writeCallout(self, showing :: Showing) -- (2026-10-16) Rest alone
			if self._questText ~= nil then
				(self._questText :: TextLabel).Text = item.Text
			end
			self._questShown = ""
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
	for _, part in { callout, self._calloutTeam, self._calloutRest, self._questText, self._questReward } do
		if part ~= nil then
			self._fades[part :: GuiObject] = nil
		end
	end
end

-- (2026-10-16, GameplayHUDNew) The call-out `now`: its words slide in 70 px; after its hold it falls 26 px while it
-- fades (the preview's drip away). (2026-10-29, old HUD cleanup stage 7) no team word, slime blob or droplets any more.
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
	local rest = self._calloutRest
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
	-- (2026-10-16, GameplayHUDNew) the one-line call-out (Team + Rest)
	if showing == nil or not self._visible then
		hideCalloutNew(self, callout)
	else
		stepCalloutNew(self, callout, showing, now)
	end
end

------------------------------------------------------------------------------------------------
-- Notifications (on a Final template: the call-out; the notification pill went 2026-10-29)
------------------------------------------------------------------------------------------------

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
	startCallout(self, { Text = text, Kind = "Note", Started = now, Ends = now + calloutIn(self) + seconds }, now)
end

--[[
	A short notification: GO!, OVERTIME!, the Toast / Banner texts (MatchHud:ShowCallout while :HasPrompt()), the quest
	call-out's line on a screen without a call-out; `priority` 2 = the special's prompt.
	(2026-10-21, FinalGameplayHUD D14) On a Final template they show in the call-out, all but the special's prompt (the
	announcements' lane B). (2026-10-29, old HUD cleanup stage 7) Nothing else shows them: the notification pill went
	(SpecialPrompt stays hidden), so on any other template this does nothing (:HasPrompt() is false there and MatchHud keeps
	them on its toast line).
]]
function HudCallouts.Notify(self: HudCallouts, text: string, now: number, hold: number?, priority: number?)
	if self._final then
		-- (2026-11-18, FinalV5 D14 / D15) a Duel round banner the round-end words took is not a band row too
		if roundEndTook(self, text, now) then
			return
		end
		-- (2026-10-21, FinalGameplayHUD D14) no pill: the special's prompt is the announcements' lane B; the other
		-- notifications show in the call-out
		if (priority or 0) < 2 and text ~= "" then
			noteCallout(self, text, now, hold)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function HudCallouts.Step(self: HudCallouts, frame: FrameInfo, state: State)
	local now = frame.Now
	self._now = now
	self._visible = state.Visible
	drainQuestInbox(self, now) -- (weekly quests) the eruption's moments since the last frame
	if self._quickSpray ~= nil then
		(self._quickSpray :: InkSplat.Spray):Step(now * InkSplat.TimeScale) -- (2026-10-16) the countdown burst's droplets, at 1x
	end
	stepCountdown(self, now, state)
	stepCallout(self, now, state)
	writeSpot(self) -- (2026-10-21, FinalGameplayHUD) what this module holds of the shared spot
end

-- A new match: nothing waiting, nothing showing, the marks may fire again.
function HudCallouts.Reset(self: HudCallouts)
	self._countdownValue = nil
	self._calloutShowing = nil
	self._calloutFreeAt = -math.huge
	table.clear(self._marksShown)
	self._lastRemaining = nil
	for _, part in { self._banner, self._countdown, self._callout } do
		setVisible(part, false)
	end
	-- each part writes its fade again when it next shows
	table.clear(self._fades)
	-- (2026-10-16, GameplayHUDNew) no burst or droplets left over
	self._burstAt = nil
	setVisible(self._burstRing, false)
	self._line = nil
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
	writeSpot(self)
end

export type Inspection = {
	Countdown: string?,
	CountdownRed: boolean,
	Callout: string?,
	-- (weekly quests) the quest call-out showing: { Title, Text, Reward } (nil when none), and the ones waiting
	Quest: { Title: string, Text: string, Reward: string }?,
	QuestQueue: { string },
	-- (2026-10-16, GameplayHUDNew; nil without it) the looks: "HudNew"; the countdown ring's tint (hex), it is bursting
	-- (at 0); the call-out's words while one shows
	CountdownLook: string?,
	CountdownRing: string?,
	CountdownBurst: boolean?,
	CalloutLook: string?,
	CalloutRest: string?,
	-- (2026-10-21, FinalGameplayHUD; nil without it) a Final template; the call-out waiting for a flag plate; the ring
	-- waiting for the spot
	Final: boolean?,
	CalloutPending: string?,
	CountdownHeld: boolean?,
	-- (2026-10-29, old HUD cleanup stage 7) Banner / BannerQueue, Prompt / PromptQueue / PromptShine, Redesign and
	-- CalloutTeam / CalloutInk went with the kill banner's drawing, the pill, the redesign's looks and the team call-out
}

function HudCallouts.Inspect(self: HudCallouts): Inspection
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
			Title = Ui.getText(self._calloutRest), -- (2026-10-16) the call-out's Rest
			Text = if self._questText ~= nil and (self._questText :: TextLabel).Visible then (self._questText :: TextLabel).Text else "",
			Reward = if self._questReward ~= nil and (self._questReward :: TextLabel).Visible then (self._questReward :: TextLabel).Text else "",
		}
	end
	-- red from RedFrom: the number's pale red
	local red = number ~= nil and number.TextColor3 == HudCallouts.HotNumber
	local calloutShowing = if self._calloutShowing ~= nil and shown(self._callout) then self._calloutShowing :: Showing else nil
	local ring = self._ring
	local drawn = self._countdown ~= nil
	return {
		Countdown = if shown(self._countdown) then Ui.getText(self._number) else nil,
		CountdownRed = shown(self._countdown) and red,
		Callout = if self._calloutShowing ~= nil and shown(self._callout) then (self._calloutShowing :: Showing).Text else nil,
		Quest = quest,
		QuestQueue = questQueue,
		CountdownLook = if drawn then "HudNew" else nil,
		CountdownRing = if drawn and ring ~= nil then ring.ImageColor3:ToHex() else nil,
		CountdownBurst = if drawn then shown(self._countdown) and self._burstAt ~= nil else nil,
		CalloutLook = if self._callout ~= nil then "HudNew" else nil,
		CalloutRest = if calloutShowing ~= nil then Ui.getText(self._calloutRest) else nil,
		Final = if self._final then true else nil,
		CalloutPending = if self._calloutPending ~= nil then (self._calloutPending :: Showing).Text else nil,
		CountdownHeld = if self._final then self._countdownHeld else nil,
	}
end

function HudCallouts.Destroy(self: HudCallouts)
	-- (2026-10-16, GameplayHUDNew) the captured looks, the runtime ring, the 1x droplets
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
	self._calloutShowing = nil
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
