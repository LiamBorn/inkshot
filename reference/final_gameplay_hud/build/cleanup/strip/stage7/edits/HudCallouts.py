# (stage 7, 2026-10-29) HudCallouts: the old looks out. The kill banner's own drawing (Splat motion, the MotionStyle =
# "Goo" jelly, the chain take-over, its queue / spray / Fade), the SpecialPrompt notification pill (the special's prompt,
# its fit and shine), the 10-06 classic and 10-11 redesign countdown / call-out / pill motion (the Redesign attribute is
# no longer read), the Label call-out, the CTF team call-out (:TeamCallout, its ink word, slime blob, droplets) and
# HasBanner / specialText / inkGradient / calloutLook / countdownLook / promptLook / promptShine. The FinalV2 path
# (today's countdown and one-line call-out, the shared spot with Final.Announce, the hand-off of the kill-banner lines,
# HasPrompt on Final, the quest call-out) is unchanged write for write. Notes: strip/stage7/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.HudCallouts"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc / code block: "»" = a tab (T() can't keep a tab followed by 4+ spaces)."""
    return text.replace("»", "\t")


HEADER = D("""--[[
»HudCallouts — the Figma "Gameplay Polishing" pieces of the GameplayHUDScreen (user request 2026-10-06), on
»the screen's runtime clone, driven by MatchHud. Every part is optional (a screen without it skips it), and
»everything moves with the frame clock (UIScale / Position / Rotation and UI/Fade, no tweens: the screen
»transitions restore transparencies, and specs step a fake clock):

»  Screen.Countdown       the match's last 10 seconds: 10 … 1, each second stamping in (the look below)
»  Screen.Callout         "1 Minute Left!" / "30 Seconds Left!" when the time left crosses 60 s / 30 s (or
»                         the server's OneMinuteLeft call-out): one line on the frame (below); on a Final
»                         template also the HUD's short notifications
»  Screen.KillBanner      the viewer's feats (Models/KillFeats: Double Splat, Revenge, …): :Banner hands each
»                         line to the announcement stack (below); the part itself stays hidden
»Hidden while the HUD is (Visible = false: the map, a menu, splatted); the time call-outs only fire while the
»round runs (Live), never in overtime.

»»HudCallouts.new(screenRoot) -> HudCallouts?          nil when the screen has none of the parts
»»:Banner(text, kind?, now)    :Notify(text, now, hold?, priority?)    :TimeCallout(seconds, now)
»»:Step(frame, state)          state: { Visible, Remaining?, Live, Overtime, SpecialReady, SpecialKey }
»»:HasCallout() / :HasPrompt()    :Reset()    :Inspect()    :Destroy()
»(weekly quests, client helper 2026-10-10; reference/quests/PLAN.md §5.1, CONTRACT.md §6) Screen.Callout also shows
»"QUEST COMPLETE!" for the viewer's own completed quest, with the quest's text under the pill (QuestText) and the
»reward counting up as its coins land on a gold tag at the pill's corner (QuestReward, "+500 Coins"); both built
»here, hidden until then. It starts when the eruption does (QuestController.QuestEvents.Started: FXController's
»QuestBurst, so after a respawn too), counts with QuestEvents.Counted and stays until the coins are in (Finished) plus
»a moment (at least QuestHold, at most QUEST_MAX). It takes the slot like the time call-outs; a time call-out cuts in
»and the quest call-out comes back after it. Several queue. A screen without the call-out hands "QUEST COMPLETE! +500
»Coins" to :Notify ((2026-10-29) which shows nothing there: the notification pill went). Eruptions from the lobby
»puppet have no HUD.
»(2026-10-11, quest banner; reference/quest_toast_live/CHANGES.md) While QuestController's QuestToast is bound
»(QuestEvents.hasBanner: the "Quest Completed" banner on its own screen) none of this is queued: the banner shows it.
»»:QuestComplete(info, now)   info { Key, Text, Amount, Kind }   :QuestCount(key, counted, now)   :QuestDone(key, now)
»(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/PLAN.md M12 / M13; the preview's hud.js at 1x speed) The
»looks, each detected on its own part ((2026-10-29) the only ones left: a part without its look stays hidden):
»  Countdown  drawn when Countdown's RingTint attribute is a Color3 (that tint), or when the ScreenGui's Layout is
»             "GameplayHUDNew" and RingTint isn't false (the clock's red #ff4b4b). The ring (white art) wears the
»             tint the whole time it counts; the box stamps on (Stamp at half speed); every second the number stamps
»             from x1.6 and the box pulses x1.08; the number turns pale red (#ffd0d0) from 3; at 0 the box grows x1.5
»             while it fades (0.5 s) and a white ink ring bursts out of it with droplets. Its number is "Number" (or
»             the Figma import's "Count").
»  Callout    drawn when Callout has Team and Rest (text labels or designer text frames) and no Label: one line
»             centred on the frame, laid out from the words' text bounds (TextService, the FredokaOne line at the
»             labels' height): the words in Rest alone (Team stays hidden), sliding in 70 px; it holds CalloutHold
»             (from its start) and drips away (falls 26 px while it fades, 0.45 s).
»  HudCallouts.inkName(teamId, palette?) -> string   the palette's ink name ("Magenta"); TeamConfig has no helper.
»  The match HUD's Store:TeamName(teamId) already reads the team folder's DisplayName (the same name). (2026-10-29) No
»  game code calls it since 2026-10-28 (the CTF call-out words went with GameplayHUDNew.flagLine); kept for specs.
»(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/announce/CHANGES.md; PLAN §7, D10 / D14 / D23) On a
»Design = "Final" template (read when it binds) the announcement plate (GameplayHUDNew.Final.Announce, lane A) shares
»this spot: the plate, the call-out and the countdown ring show one at a time, through attributes on the Screen frame:
»this module writes SpotCallout / SpotBanner / SpotCountdown ((2026-10-29) SpotBanner always false: no kill-banner
»line shows here), Announce writes SpotPlate / SpotPlateFlag. Without Design = "Final" nothing below applies.
»  - the notifications (GO!, OVERTIME!, Toast / Banner texts) show in the call-out like the time call-outs (Rest
»    alone, centred); the special's prompt is Announce's lane B (D14)
»  - :Banner skips "Splat Streak xN" (D10)
»  - a call-out waits while a flag plate is up (any other plate gives way to it); a quest call-out waits for any plate
»  - the countdown ring waits while a plate or a call-out is up, and lands again after
»  - (2026-10-22, the user: the announcement takes the kill banner's look, in one stack) while the announcement stack
»    is bound (the Screen frame's AnnounceStack attribute) a kill-banner line goes to it, appended to the
»    AnnounceStackInbox attribute ("kind \\t now \\t text", one a line)
»(2026-10-29, old HUD cleanup stage 7: reference/final_gameplay_hud/build/cleanup/strip/stage7/NOTES.md) The old looks
»are gone: the kill banner's own drawing (its 10-09 Splat motion, the 10-08 jelly pop of MotionStyle = "Goo", the
»chain take-over, its queue and droplets), the SpecialPrompt notification pill (the special's "Press F" prompt, its
»fit and shine), the 10-06 countdown / call-out / pill motion and the 10-11 HUD redesign's Panel landings (the screen's
»Redesign attribute is no longer read), the Label call-out and the CTF team call-out (:TeamCallout's word in its ink,
»the slime blob, the droplets; no game caller since 2026-10-28), with HasBanner, specialText, inkGradient and the looks
»calloutLook / countdownLook / promptLook / promptShine. Only the deleted templates drew them
»(build/cleanup/backup/templates). Every template now gets the looks above or nothing, without an error and with
»nothing half-drawn: KillBanner and SpecialPrompt stay hidden from the bind, and so do a Countdown without a ring tint
»and a Callout with a Label. A kill-banner line shows only in the announcement stack (a Final template with
»Final.Announce bound; else nowhere). The notifications show only in a Final template's call-out: elsewhere
»:HasPrompt() is false and MatchHud keeps them on its toast line, as it does "1 MINUTE LEFT!" when :HasCallout() is
»false.
]]
""")

FIELDS = D("""type Fields = {
»_root: Instance,
»_banner: GuiObject?, -- (2026-10-29) the KillBanner: hidden (its lines go to the announcement stack)
»_countdown: GuiObject?, -- (2026-10-29) a drawn one only (RingTint / Layout), else nil
»_ring: ImageLabel?,
»_number: GuiObject?,
»_numberColor: Color3,
»_countdownValue: number?,
»_countdownAt: number,
»_countdownEntered: number, -- when the countdown appeared (its ring grows in)
»_callout: GuiObject?, -- (2026-10-29) a drawn one only (Team + Rest, no Label), else nil
»_calloutHome: UDim2,
»_calloutShowing: Showing?,
»_calloutFreeAt: number, -- (2026-10-06) the slot is the call-out's until then (a waiting quest call-out starts after)
»_marksShown: { [number]: boolean },
»_lastRemaining: number?,
»_visible: boolean,
»_now: number,
»-- (weekly quests, 2026-10-10)
»_questQueue: { QuestItem },
»_questShowing: QuestItem?,
»_questInbox: { { [string]: any } },
»_questText: TextLabel?,
»_questReward: TextLabel?,
»_questConnections: { any },
»_questShown: string, -- the reward tag's words shown
»_turns: { [GuiObject]: number }, -- the countdown's authored Rotation
»_fades: { [GuiObject]: number }, -- the Fade amount last written per part (nil: write the next one)
»-- (2026-10-16, GameplayHUDNew)
»_ringTint: Color3,
»_burstAt: number?, -- the countdown hit 0: the box bursts from here
»_burstRing: Frame?, -- the white ink ring (runtime, Archivable = false)
»_calloutTeam: GuiObject?, -- (2026-10-29) kept hidden: no team word any more
»_calloutRest: GuiObject?,
»_teamHome: { Size: UDim2 }, -- (Team's height is the line's)
»_restHome: { Position: UDim2, Size: UDim2 },
»_calloutAspect: number, -- the call-out's width / height
»_quickSpray: InkSplat.Spray?, -- the burst's droplets at 1x (stepped on now x TimeScale)
»_line: { Rest: UDim2 }?, -- the showing line's layout
»_captured: { GuiObject }, -- parts this module captured for Fade (forgotten on Destroy)
»-- (2026-10-21, FinalGameplayHUD)
»_final: boolean, -- the screen's Design is "Final" (read when it bound): the plate shares the spot, no pill
»_calloutPending: Showing?, -- a call-out waiting for a flag plate to go
»_countdownHeld: boolean, -- the ring waited for the spot (it lands again when it comes back)
}
""")

NEW_CALLOUT_LOOK = D("""export type NewCalloutLook = {
»Alpha: number, -- the whole line (0 hidden .. 1 shown)
»Fall: number, -- design px it has fallen (dripping away)
»RestSlide: number, -- design px the rest still sits to the right
»RestAlpha: number, -- of the line's alpha
}

-- The call-out `age` s after it starts and `outAge` s into its drip (nil: holding). Reduced motion: fades only.
-- (2026-10-29, old HUD cleanup stage 7) the team word's stamp and the slime blob went with the team call-out.
function HudCallouts.newCalloutLook(age: number, outAge: number?, reduced: boolean?): NewCalloutLook
»local alpha, fall = 1, 0
»local restSlide, restAlpha = 0, 1
»if reduced then
»»alpha = math.clamp(age / NEW_REDUCED_FADE, 0, 1)
»else
»»alpha = math.min(1, math.max(age, 0) / NEW_FADE_IN)
""") + L(560, 562) + D("""»end
""") + L(572, 581) + L(584, 585) + D("""»}
end
""")

TIMING = D("""------------------------------------------------------------------------------------------------
-- The call-out's timing
------------------------------------------------------------------------------------------------

-- The call-out's way in / out: (2026-10-16, GameplayHUDNew) its hold counts from its start (the preview's 2.6 s), then
-- it drips away. (2026-10-29, old HUD cleanup stage 7) the only call-out left: the classic slide and the 10-11 HUD
-- redesign's Panel landing went with their looks.
local function calloutIn(_self: HudCallouts): number
»return 0
end

local function calloutOut(_self: HudCallouts): number
»return HudCallouts.CalloutDrip
end

""") + L(708, 712)

SET_UP_NEW = D("""-- The parts of the look: the ring's tint, the countdown's white ink ring (runtime) and its 1x droplets, the call-out's
-- words and their homes. (2026-10-29, old HUD cleanup stage 7) no team word, slime blob or call-out droplets any more.
local function setUpNew(self: HudCallouts)
»local root = self._root
»local countdown = self._countdown
»if countdown ~= nil then
»»if self._ring ~= nil then
»»»(self._ring :: ImageLabel).ImageColor3 = self._ringTint
»»end
»»self._turns[countdown] = countdown.Rotation
»»capture(self, countdown)
""") + L(896, 924) + D("""»local callout, team, rest = self._callout, self._calloutTeam, self._calloutRest
»if callout ~= nil and team ~= nil and rest ~= nil then
»»self._teamHome = { Size = team.Size }
»»self._restHome = { Position = rest.Position, Size = rest.Size }
""") + L(949, 954) + D("""»»capture(self, callout)
»end
»if countdown ~= nil then
»»self._quickSpray = InkSplat.Spray.new(InkSplat.layer(root, "InkFx", 15))
»end
end

-- Lays the call-out's one line out: its words alone in Rest, centred on the frame (Team stays hidden).
local function layoutCallout(self: HudCallouts, rest: string)
""") + L(991, 996) + D("""»local line = HudCallouts.calloutLine("", rest, height, self._calloutAspect)
""") + L(998, 1000) + D("""»-- a call-out without a team: the words alone, centred
»setAlign(restNode, Enum.TextXAlignment.Center)
»local restX = 0.5 + restWidth * (restNode.AnchorPoint.X - 0.5)
""") + L(1010, 1012) + D("""»setVisible(team, false) -- (2026-10-29, old HUD cleanup stage 7) no team word any more
»self._line = { Rest = restPosition }
end

-- Writes a call-out's words (Rest alone, centred).
local function writeCallout(self: HudCallouts, showing: Showing)
»layoutCallout(self, showing.Text)
end
""")

NEW_FN = D("""function HudCallouts.new(screenRoot: Instance): HudCallouts?
»local banner = Ui.gui(screenRoot, "KillBanner")
»local countdown = Ui.gui(screenRoot, "Countdown")
»local callout = Ui.gui(screenRoot, "Callout")
»local prompt = Ui.gui(screenRoot, "SpecialPrompt")
»if banner == nil and countdown == nil and callout == nil and prompt == nil then
»»return nil
»end
»-- (2026-10-29, old HUD cleanup stage 7) only today's looks are drawn: a countdown with a ring tint (RingTint, or
»-- Layout = "GameplayHUDNew"), a call-out with Team + Rest and no Label. All four parts are hidden at the end of the
»-- bind, and what nothing draws any more stays hidden: the kill banner, the pill, an older countdown or call-out
»local parts = { banner, countdown, callout, prompt }
»local gui = if screenRoot:IsA("ScreenGui") then screenRoot else screenRoot:FindFirstAncestorOfClass("ScreenGui")
»local tint = newCountdownTint(countdown, gui)
»if tint == nil then
»»countdown = nil -- an older countdown (no ring tint): not drawn
»end
»local team, rest = Ui.gui(callout, "Team"), Ui.gui(callout, "Rest")
»if team == nil or rest == nil or Ui.gui(callout, "Label") ~= nil then
»»callout = nil -- an older call-out (a Label): not drawn
»end
""") + L(1098, 1099) + D("""»local fields: Fields = {
»»_root = screenRoot,
»»_banner = banner,
""") + L(1113, 1120) + L(1122, 1126) + L(1142, 1143) + L(1149, 1155) + L(1157, 1158) + D("""»»_ringTint = tint or HudCallouts.RingTint,
""") + L(1164, 1165) + D("""»»_calloutTeam = if callout ~= nil then team else nil,
»»_calloutRest = if callout ~= nil then rest else nil,
»»_teamHome = { Size = UDim2.new() },
»»_restHome = { Position = UDim2.new(), Size = UDim2.new() },
""") + L(1177, 1177) + L(1179, 1184) + L(1186, 1215) + D("""»-- (2026-10-16, GameplayHUDNew) the countdown and the call-out of today's look
»setUpNew(self)
""") + L(1236, 1237) + D("""»for _, part in parts do
»»setVisible(part, false)
»end
»return self
end
""")

BANNER = D("""------------------------------------------------------------------------------------------------
-- Kill banner (handed over: no drawing of its own since 2026-10-29)
------------------------------------------------------------------------------------------------

--[[
»A kill-banner line: the viewer's feats (MatchHud: Models/KillFeats' lines; "Chain" for Double -> Triple Splat).
»(2026-10-22) On a Final template the announcement stack draws them (handOff: GameplayHUDNew.Final.Announce sets
»AnnounceStack while it is bound), never the streak's line (D10). (2026-10-29, old HUD cleanup stage 7) This module
»draws no kill banner any more (its Splat motion, the MotionStyle = "Goo" jelly, the chain take-over, the queue):
»without a stack (another template, or Announce not bound) a line shows nowhere and Screen.KillBanner stays hidden.
»The part stays in the template: Announce reads its look (the slash picture, the title's font and colours, the tilt,
»InkColor).
]]
function HudCallouts.Banner(self: HudCallouts, text: string, kind: string?, now: number)
""") + L(1285, 1291) + D("""»handOff(self, text, lineKind, now) -- (2026-10-22) the announcement stack shows it (false: nothing does)
end
""")

STEP_COUNTDOWN = D("""local function stepCountdown(self: HudCallouts, now: number, state: State)
""") + L(1579, 1587) + D("""»»if value ~= nil then
""") + L(1589, 1599) + D("""»»elseif previous ~= nil then
""") + L(1601, 1607) + D("""»»end
»end
»stepCountdownNew(self, countdown, value, now) -- (2026-10-16, GameplayHUDNew)
end
""")

STEP_CALLOUT_NEW_HEAD = D("""-- (2026-10-16, GameplayHUDNew) The call-out `now`: its words slide in 70 px; after its hold it falls 26 px while it
-- fades (the preview's drip away). (2026-10-29, old HUD cleanup stage 7) no team word, slime blob or droplets any more.
""")

NOTIFY = D("""--[[
»A short notification: GO!, OVERTIME!, the Toast / Banner texts (MatchHud:ShowCallout while :HasPrompt()), the quest
»call-out's line on a screen without a call-out; `priority` 2 = the special's prompt.
»(2026-10-21, FinalGameplayHUD D14) On a Final template they show in the call-out, all but the special's prompt (the
»announcements' lane B). (2026-10-29, old HUD cleanup stage 7) Nothing else shows them: the notification pill went
»(SpecialPrompt stays hidden), so on any other template this does nothing (:HasPrompt() is false there and MatchHud keeps
»them on its toast line).
]]
function HudCallouts.Notify(self: HudCallouts, text: string, now: number, hold: number?, priority: number?)
»if self._final then
»»-- (2026-10-21, FinalGameplayHUD D14) no pill: the special's prompt is the announcements' lane B; the other
»»-- notifications show in the call-out
»»if (priority or 0) < 2 and text ~= "" then
»»»noteCallout(self, text, now, hold)
»»end
»end
end
""")

STEP = D("""function HudCallouts.Step(self: HudCallouts, frame: FrameInfo, state: State)
»local now = frame.Now
»self._now = now
»self._visible = state.Visible
»drainQuestInbox(self, now) -- (weekly quests) the eruption's moments since the last frame
»if self._quickSpray ~= nil then
»»(self._quickSpray :: InkSplat.Spray):Step(now * InkSplat.TimeScale) -- (2026-10-16) the countdown burst's droplets, at 1x
»end
»stepCountdown(self, now, state)
»stepCallout(self, now, state)
»writeSpot(self) -- (2026-10-21, FinalGameplayHUD) what this module holds of the shared spot
end

-- A new match: nothing waiting, nothing showing, the marks may fire again.
function HudCallouts.Reset(self: HudCallouts)
""") + L(2262, 2266) + D("""»for _, part in { self._banner, self._countdown, self._callout } do
»»setVisible(part, false)
»end
»-- each part writes its fade again when it next shows
""") + L(2275, 2275) + D("""»-- (2026-10-16, GameplayHUDNew) no burst or droplets left over
""") + L(2277, 2278) + L(2280, 2280) + L(2282, 2293) + L(2295, 2297)

INSPECT = D("""export type Inspection = {
»Countdown: string?,
»CountdownRed: boolean,
»Callout: string?,
""") + L(2306, 2308) + D("""»-- (2026-10-16, GameplayHUDNew; nil without it) the looks: "HudNew"; the countdown ring's tint (hex), it is bursting
»-- (at 0); the call-out's words while one shows
""") + L(2314, 2317) + L(2319, 2319) + L(2321, 2325) + D("""»-- (2026-10-29, old HUD cleanup stage 7) Banner / BannerQueue, Prompt / PromptQueue / PromptShine, Redesign and
»-- CalloutTeam / CalloutInk went with the kill banner's drawing, the pill, the redesign's looks and the team call-out
}

function HudCallouts.Inspect(self: HudCallouts): Inspection
""") + L(2336, 2346) + D("""»»»Title = Ui.getText(self._calloutRest), -- (2026-10-16) the call-out's Rest
""") + L(2348, 2351) + D("""»-- red from RedFrom: the number's pale red
»local red = number ~= nil and number.TextColor3 == HudCallouts.HotNumber
""") + L(2356, 2357) + D("""»local drawn = self._countdown ~= nil
»return {
""") + L(2361, 2363) + L(2366, 2367) + D("""»»CountdownLook = if drawn then "HudNew" else nil,
»»CountdownRing = if drawn and ring ~= nil then ring.ImageColor3:ToHex() else nil,
»»CountdownBurst = if drawn then shown(self._countdown) and self._burstAt ~= nil else nil,
»»CalloutLook = if self._callout ~= nil then "HudNew" else nil,
»»CalloutRest = if calloutShowing ~= nil then Ui.getText(self._calloutRest) else nil,
""") + L(2377, 2382)

DESTROY = D("""function HudCallouts.Destroy(self: HudCallouts)
»-- (2026-10-16, GameplayHUDNew) the captured looks, the runtime ring, the 1x droplets
""") + L(2410, 2422) + L(2430, 2430) + L(2432, 2459)

EDITS = [
    # the header: what is drawn now, the history that still applies, a dated stage-7 paragraph
    ("replace", L(2, 96), HEADER),
    # HudMotion's stamp / punch were only the redesign's looks
    ("replace", L(105, 107), L(105, 105) + L(107, 107)),
    # State: SpecialReady / SpecialKey stay in the type (MatchHud passes them) but nothing reads them
    ("replace", L(133, 134), D("""»-- (2026-10-29, old HUD cleanup stage 7) not read any more (the pill's special prompt went); MatchHud still passes them
""") + L(133, 134)),
    # Item: the banner's and the pill's queues
    ("replace", L(136, 145), L(136, 136) + L(145, 145)),
    # Showing: the banner's PunchAt / Cut, the pill's Priority, the team call-out's Word / Ink / Rest
    ("replace", L(156, 169), D("""type Showing = {
»Text: string,
»Kind: string,
»Started: number,
»Ends: number, -- the hold ends (then the way out)
}
""")),
    # the banner's hold and the pill's holds
    ("replace", L(174, 180), L(175, 177) + L(180, 180)),
    # the constants: only the countdown's, the call-out's, the quest's and the shared ones stay
    ("replace", L(185, 272), L(185, 185) + D("""local CALLOUT_IN = 0.38 -- (the 10-06 slide's way in: only the quest call-out's QUEST_MAX still counts from it)
""") + L(200, 200) + D("""local PROMPT_FONT = Enum.Font.FredokaOne -- (the call-out line's TextService font)
""") + L(217, 224) + L(227, 227) + L(239, 239) + L(246, 264) + L(270, 270) + L(272, 272)),
    ("replace", L(273, 352), FIELDS + L(352, 352)),
    # the redesign's Look
    ("replace", L(354, 362), L(354, 354)),
    # easeOutBack / easeInCubic: the old banner, countdown, call-out and pill
    ("replace", L(366, 382), L(366, 366) + L(374, 378)),
    ("replace", L(443, 443), "-- The width of `text` in FredokaOne at 100 px (the call-out's line).\n"),
    # inkGradient: the team word's colours
    ("replace", L(487, 498), L(487, 488) + L(498, 498)),
    ("replace", L(515, 515), D("""»TeamCentre: number, -- the team word's middle
""")),
    ("replace", L(536, 589), NEW_CALLOUT_LOOK),
    # the redesign's looks (stamped, calloutLook, countdownLook, promptLook, promptShine) and the pill's timing
    ("replace", L(624, 724), TIMING),
    # hidePart and setUpRedesign
    ("replace", L(750, 822), L(750, 750) + L(822, 822)),
    # shadowOf: the team word's shadow
    ("replace", L(851, 858), L(851, 851) + D("""-- The countdown's tint: Countdown.RingTint (a Color3; false = none: (2026-10-29) the countdown then stays hidden), else
-- the clock's red on the new layout.
""")),
    ("replace", L(880, 1046), SET_UP_NEW),
    ("replace", L(1076, 1085), D("""-- What this module holds of the spot: a call-out (showing, or waiting for a flag plate), the last-10-s countdown.
-- (2026-10-29, old HUD cleanup stage 7) no kill-banner line of its own any more: SpotBanner stays false (Announce reads it).
local function writeSpot(self: HudCallouts)
»if not self._final then
»»return
»end
»setSpot(self, "SpotCallout", self._calloutShowing ~= nil or self._calloutPending ~= nil)
»setSpot(self, "SpotBanner", false)
»setSpot(self, "SpotCountdown", self._countdownValue ~= nil)
end
""")),
    ("replace", L(1087, 1242), NEW_FN),
    # HasBanner (no caller); HasPrompt: the pill went
    ("replace", L(1244, 1255), L(1248, 1252) + D("""»-- (2026-10-21, FinalGameplayHUD) on Final the call-out shows the notifications. (2026-10-29, old HUD cleanup stage 7)
»-- nothing else does: the notification pill went (without this MatchHud keeps them on its toast line)
»return self._final and self._callout ~= nil
end
""")),
    # the kill banner: its drawing (bannerIn / bannerStale / bannerOut, the queue, stepBannerSplat, stepBanner) out
    ("replace", L(1257, 1498), BANNER + "\n"),
    # the countdown ring no longer waits for a kill-banner line (none shows here)
    ("replace", L(1527, 1529), D("""»-- (2026-10-21, FinalGameplayHUD D23) the ring waits while the plate or a call-out is up (no burst meanwhile), and
»-- lands again when it comes back ((2026-10-29) a kill-banner line held it too: none shows here any more)
»if self._final and (plateUp(self) or self._calloutShowing ~= nil) then
""")),
    # stepCountdown: today's look only (the old pop / pulse and the redesign's Panel landing out)
    ("replace", L(1578, 1660), STEP_COUNTDOWN),
    # startCallout: the kill banner's line no longer gives way here
    ("replace", L(1666, 1667), D("""-- A call-out takes the slot now (a time call-out, or a notification on a Final template): a quest call-out gives way.
-- (2026-10-29, old HUD cleanup stage 7) no kill-banner line to give way any more (none shows here).
""")),
    ("replace", L(1685, 1701), D("""»self._calloutShowing = showing
»writeCallout(self, showing) -- (2026-10-16) the one line
»-- (2026-10-06, user request) the call-out is more important: it takes the slot (a waiting quest call-out starts after)
""") + L(1690, 1690)),
    ("replace", L(1711, 1711), D("""»startCallout(self, { Text = text, Kind = "Time", Started = now, Ends = now + calloutIn(self) + HudCallouts.CalloutHold }, now)
""")),
    # TeamCallout: no game caller since 2026-10-28; a no-op on Final
    ("replace", L(1713, 1746), L(1713, 1713) + L(1746, 1746)),
    # stepQuest: the quest call-out itself is unchanged; the banner line it cut is gone
    ("replace", L(1874, 1874), D("""»»»showing = { Text = HudCallouts.QuestTitle, Kind = "Quest", Started = now, Ends = ends }
""")),
    ("replace", L(1877, 1877), D("""»»»writeCallout(self, showing :: Showing) -- (2026-10-16) Rest alone
""")),
    ("replace", L(1881, 1888), L(1881, 1881) + L(1888, 1888)),
    # hideCalloutNew / stepCalloutNew: the blob, the team word and the droplets out
    ("replace", L(1907, 1910), L(1907, 1908) + L(1910, 1910)),
    ("replace", L(1917, 1918), STEP_CALLOUT_NEW_HEAD),
    ("replace", L(1930, 1937), L(1930, 1930) + D("""»local rest = self._calloutRest
""")),
    ("replace", L(1950, 1977), L(1950, 1950) + L(1977, 1977)),
    # stepCallout: the one-line call-out only (the Label's redesign landing and the classic slide out)
    ("replace", L(2012, 2058), D("""»-- (2026-10-16, GameplayHUDNew) the one-line call-out (Team + Rest)
»if showing == nil or not self._visible then
»»hideCalloutNew(self, callout)
»else
»»stepCalloutNew(self, callout, showing, now)
»end
end
""")),
    # the notification pill: specialText, the queue, fitPrompt, stepPromptLook, stepPrompt out; Notify on Final only
    ("replace", L(2061, 2068), "-- Notifications (on a Final template: the call-out; the notification pill went 2026-10-29)\n" + L(2062, 2063)),
    ("replace", L(2081, 2081), D("""»startCallout(self, { Text = text, Kind = "Note", Started = now, Ends = now + calloutIn(self) + seconds }, now)
""")),
    ("replace", L(2084, 2230), NOTIFY),
    ("replace", L(2236, 2297), STEP),
    ("replace", L(2298, 2382), INSPECT),
    ("replace", L(2383, 2459), DESTROY),
]
