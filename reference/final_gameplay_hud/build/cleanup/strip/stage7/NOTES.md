# Stage 7: HudCallouts' old looks out (2026-10-29)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. Before copies: `dump/live1029/src` (the
02:20Z read-only dump of live Studio), staged with `tools/stage_before.py stage7 live1029 ...`. HudCallouts is the
105,690-byte file the audit read (105690 / 3942307649, CHANGES.md §6's sum). MatchHud is stage 4's after (148374 /
2521374069): verified, **not written**. Edit scripts: `edits/HudCallouts.py`, `edits/HudPolish_spec.py`,
`edits/QuestBurst_spec.py`, `edits/HudRedesignCallouts_spec.py`, `edits/FinalAnnounce_spec.py`. Apply:
`python3 -I tools/patch_stage.py stage7` (all five; or name them).

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.HudCallouts` | 105690 / 3942307649 / 2458 | 60864 / 3305414927 / 1385 | -44,826 B: the kill banner's drawing, the SpecialPrompt pill, the classic + 10-11 redesign looks, the Label call-out, the team call-out |
| `Tests.Hud.HudPolish.spec` | 36591 / 1102540955 / 866 | 34843 / 2055906318 / 817 | 13 -> 12 cases: the kill banner case out (+ its require and `state()`) |
| `Tests.Hud.HudRedesignCallouts.spec` | 22383 / 615527023 / 437 | 27256 / 3762360260 / 532 | 7 -> 9 cases: the RingTint case retargeted (renamed), + the live bind making no old parts, + an older template binding |
| `Tests.Quests.QuestBurst.spec` | 26847 / 1997687098 / 684 | 26556 / 891649413 / 676 | 13 -> 13: the HUD call-out case loses its kill-banner lines (same name) |
| `Tests.Hud.FinalAnnounce.spec` | 75359 / 2514852693 / 1477 | 76104 / 2615235951 / 1480 | 28 -> 28: its two HudCallouts describes (4 cases retargeted + renamed, 1 line in a 5th) |

**Not written** (checked, no change needed):
- `UIController.MatchHud`: every call site reaches kept code with the same signature (`HudCallouts.new`, `:Reset`
  :2063, `:Banner` :2126, `:HasCallout` / `:TimeCallout` :2218-2220 and :3094-3096, `:HasPrompt` :2913 and :3101,
  `:Notify` :3103, `:Step` :2977 (State unchanged), `:Inspect` :3301, `:Destroy` :3374, PreviewPolish :3125-3141).
  `TeamCallout` has had no MatchHud call site since stage 4. Only comments are stale (optional hunks below).
- `Tests.Quests.QuestToast.spec`: its HUD case ("stands down while the banner is bound, and comes back without it") binds
  the live template, whose call-out is drawn as before; the quest call-out code is unchanged.
- `Tests.CrossPlatform.TouchLayout.spec`, `Tests.Hud.FinalHud.spec`: they list KillBanner / SpecialPrompt / Callout /
  Countdown as template parts (the template is unchanged) and don't bind HudCallouts.
- `Final.Announce` (read only), GameplayScreen, GameplayHUDNew (stage 5's), HudMotion, every other file.

## The audit's list, checked item by item (report/OLD_BRANCHES.md §19)
The file is the 105,690-byte one; every range matched.
1. **Live on FinalV2: confirmed.** Redesign (only `_turns` and the Fade captures were live, both now set by setUpNew with
   the same values); the new countdown (newCountdownTint :858-871, stepCountdownNew :1524-1576); the one-line call-out
   (setUpNew :925-983, stepCalloutNew :1917-1978); Notify -> noteCallout on Final (:2085-2093); the spot (:1048-1085);
   HasPrompt true on Final (:1252-1255).
2. **Kill-banner drawing (:1261-1280, :1318-1384, :1428-1497) incl. MotionStyle "Goo" (:1436-1496): confirmed, out.**
   handOff (:1059-1068) stays byte-identical; Announce sets AnnounceStack at Announce.lua:1259 (live1029). Also out:
   Banner's queue / chain take-over (:1295-1315), the banner fields, its spray / Fade.capture / InkColor read in new()
   (:1216-1228), its Reset / Step / Destroy lines, the `_plateFreeAt` stale clock (read only by stepBanner).
3. **SpecialPrompt pill (:666-692, :778-814, :2094-2233): confirmed, out.** Also `specialText` (:2064-2067, the pill's
   words; FeedModel.specialText is FeedModel's own), PromptHold / SpecialHold, promptIn / promptOut (:713-723), the
   Item type and the Showing's Priority / Cut.
4. **Old countdown looks (:657-665, :767-777, :1608-1627, :1632-1659): confirmed, out**, with NUMBER_POP, RING_PULSE,
   GREEN_RING, RED_RING, RED, RED_TEXT, COUNTDOWN_STAMP_FROM, COUNTDOWN_PUNCH and the `stamped` helper.
5. **Label call-out, team word, slime blob (:452-499, :639-656, :956-982, :1714-1744, :1931-1937, :1951-1976,
   :2021-2057): confirmed, out**, except `inkName` (:455-487, kept: see Decision 6). Also out: `inkGradient` (:489-496),
   `shadowOf` (:852-856), the team / blob outputs of `newCalloutLook` (TeamScale, TeamRotation, BlobScale, BlobAlpha),
   the Showing's Word / Ink / Rest, Inspect's CalloutTeam / CalloutInk, NEW_BLOB_* / NEW_DROPS_* / NEW_GRADIENT_* /
   NEW_SHADOW_DARK / BLACK, `_calloutLabel`, `_teamGradient*`, `_teamShadowColor`, `_blob*`, `_calloutSprayed`.
6. **Pre-Redesign paths: confirmed, out**: calloutIn / calloutOut's CALLOUT_IN / CALLOUT_OUT branches (both now return
   the one-line call-out's 0 / CalloutDrip), CALLOUT_SLIDE, the classic slide (:2040-2057), pop (:2221-2229) and
   countdown pulse (:1647-1659), `hidePart`, `setUpRedesign`, `easeOutBack`, `easeInCubic`, PANEL and the HudMotion
   require (only `stamped` / `countdownLook` used it).
7. **Quest call-out (:399-450, :1754-1905): left in** (the brief): only the kill-banner line it cut when it took the
   slot (stepQuest :1882-1887; startCallout's :1691-1701 is the same for every call-out) and writeCallout's Label path
   went. `CALLOUT_IN` stays for questMax (`QUEST_MAX + (calloutIn - CALLOUT_IN)`: the same 5.12 s as before on the
   one-line call-out).
8. **Call sites (pre-stage-4 numbers in the audit; today's above)**: none reaches removed code; MatchHud unchanged.
9. **The named risk (the kill banner as Final.Announce's fallback): checked, decided** (Decision 3).

Found beyond the list:
- `HasBanner` had no caller anywhere (code, specs, kits): out.
- On FinalV2 three never-shown runtime parts were made at bind for the old looks: setUpRedesign's `RedGradient`
  (UIGradient under Countdown.Number.Text, Enabled false, only enabled by the old countdown) and `HudShine` (Frame +
  UICorner + UIGradient under SpecialPrompt.Pill, the pill's shine), setUpNew's `Blob` (ImageLabel under Callout, shown
  only for a team word, which never comes on Final). They go with their looks (Decision 5).
- `_teamGradientColor` / `_teamShadowColor` were written and never read (dead before this stage).

## HudCallouts: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 2-96 | 9527 -> 7114 | Header: what is drawn now (Countdown, Callout; KillBanner handed over, kept hidden), the API without HasBanner, the quest paragraph (no pill fallback), the 10-16 looks as the only ones (Callout: Rest alone), inkName's no-caller note, the Final paragraph without the banner / team / pill bullets, + the dated stage-7 paragraph. The 10-09 banner-motion and 10-11 redesign paragraphs went (recorded in the stage-7 one) |
| 106 | 113 -> 0 | the HudMotion require |
| 133-134 | 95 -> 216 | State: a dated note: SpecialReady / SpecialKey are no longer read (MatchHud still passes them) |
| 137-144 | 107 -> 0 | the Item type (the banner's and the pill's queues) |
| 156-169 | 578 -> 118 | Showing: Text, Kind, Started, Ends (PunchAt, Cut, Priority, Word, Ink, Rest out) |
| 174, 178-179 | 136 | BannerHold, PromptHold, SpecialHold |
| 186-271 | 5629 -> 2252 (with the blank lines around) | the constants: banner, pill, shine, old countdown, redesign stamp / Panel, blob / drops / gradient / shadow / BLACK out; CALLOUT_IN (commented: questMax), MARK_LATE, PROMPT_FONT (commented: the call-out line's font), the quest's, HIDDEN, WHITE and the 10-16 countdown / call-out numbers stay |
| 273-351 | 3575 -> 2223 | Fields: 33 old fields out; `_teamHome` = { Size } (the line height), `_restHome` = { Position, Size }, `_line` = { Rest } |
| 355-362 | 372 -> 0 | the Look type |
| 367-373, 379-382 | 249 | easeOutBack, easeInCubic |
| 443 | comment | textWidth: "the call-out's line" |
| 489-497 | 391 | inkGradient |
| 515 | comment | CalloutLine.TeamCentre: no blob |
| 536-589 | 2170 -> 1185 | NewCalloutLook / newCalloutLook: Alpha, Fall, RestSlide, RestAlpha only (their lines unchanged); the team stamp and the blob out; dated note |
| 624-724 | 4579 -> 877 | the redesign looks (stamped, calloutLook, countdownLook, promptLook, promptShine) and promptIn / promptOut out; calloutIn / calloutOut return 0 / CalloutDrip (their FinalV2 values); questMax byte-identical |
| 751-821 | 2397 -> 0 | hidePart, setUpRedesign |
| 852-858 | 408 -> 160 | shadowOf out; newCountdownTint's doc: RingTint = false = no countdown |
| 880-1046 | 6696 -> 3554 | setUpNew (the countdown half unchanged write for write, its ring block byte-identical; the call-out half without gradient / shadow / blob; the 1x spray for the countdown's burst), layoutCallout (Rest alone, Team hidden as before), writeCallout (Rest alone) |
| 1076-1085 | 433 -> 515 | writeSpot: SpotBanner written false (Decision 4) |
| 1087-1242 | 6269 -> 4509 | new(): the drawn countdown / call-out decided first (tint; Team + Rest, no Label), `_countdown` / `_callout` only drawn ones; the quest block byte-identical; setUpNew(self); all four template parts hidden at the end as before |
| 1244-1255 | 400 -> 425 | HasBanner out; HasPrompt = `_final and _callout ~= nil` |
| 1257-1498 | 10178 -> 1421 | the kill banner section: Banner keeps its first 7 lines (text, KillBanner present, Final drops Streak) and calls handOff; bannerIn / bannerStale / bannerOut, the queue, stepBannerSplat and stepBanner out |
| 1527-1529 | 273 -> 295 | stepCountdownNew: the hold test without `_bannerShowing` (always nil on FinalV2) |
| 1578-1660 | 3288 -> 1325 | stepCountdown: today's look only (its two branches byte-identical inside); the old branch, the redesign landing, the classic pop / pulse out |
| 1666-1667, 1685-1701 | 1096 -> 521 | startCallout: doc; the banner line's give-way out |
| 1711 | 142 -> 128 | showCallout: no Priority |
| 1714-1745 | 1333 -> 0 | TeamCallout (Decision 1) |
| 1874, 1877, 1882-1887 | -256 | stepQuest: no Priority; writeCallout's comment; the banner give-way out |
| 1909 | 31 -> 0 | hideCalloutNew: the blob hide |
| 1917-1918, 1931-1937, 1951-1976 | 1817 -> 366 (with context lines) | stepCalloutNew: doc; the team word, blob and droplets out (the rest, quest labels, fall and Visible lines unchanged) |
| 2012-2058 | 1716 -> 207 | stepCallout: the one-line call-out only (the Label's redesign landing and the classic slide out) |
| 2061-2068 | 415 -> 190 | section title; specialText out |
| 2081 | 126 -> 112 | noteCallout: no Priority |
| 2084-2230 | 5779 -> 968 | Notify: the Final branch only (byte-identical inside); the pill queue, fitPrompt, stepPromptLook, stepPrompt out |
| 2236-2297 | 2291 -> 1646 | Step (no stepBanner / banner spray / stepPrompt), Reset (no banner / pill / shine / blob / plate-clock lines) |
| 2298-2381 | 4315 -> 3055 | Inspection / Inspect: Banner, BannerQueue, Prompt, PromptQueue, Redesign, PromptShine, CalloutTeam, CalloutInk out; `red` = the pale red; CountdownLook / Ring / Burst / CalloutLook / CalloutRest on the drawn parts |
| 2383-2456 | 2161 -> 1164 | Destroy: the banner spray / Fade / redesign / blob / queue lines out |

## Decisions
1. **`:TeamCallout` is removed.** No game code calls it since stage 4 (MatchHud's D20 call-out went with
   GameplayHUDNew.flagLine); on Final it returned at once (N9: the plate shows the flag lines, Announce.flagLine). Its
   only callers were FinalAnnounce.spec's two describes (one asserted the no-op, one drew it on a Trythis copy), both
   retargeted. The team word, slime blob and droplets go with it. A no-op stub was rejected: nothing calls it, and it
   would advertise a feature that isn't there.
2. **What a template gets now: today's looks or nothing, without an error, nothing half-drawn.** The countdown is drawn
   only with a ring tint (RingTint Color3, or Layout "GameplayHUDNew" without RingTint = false); the call-out only with
   Team + Rest and no Label. All four parts (KillBanner, Countdown, Callout, SpecialPrompt) are hidden at bind as before,
   and nothing shows an undrawn one again (GameplayScreen also hides all four at its bind; UiScreens / Transitions write
   no Visible). `Redesign` and `MotionStyle` are no longer read here: a FinalV2-like template without Redesign draws
   exactly as with it. Off Final, `:HasPrompt()` is false, so MatchHud keeps GO! / OVERTIME! / the toasts on its toast
   line (GameplayScreen:SetToast; every rollback template has a ToastSlot), and a Label call-out gives
   `:HasCallout()` false, so "1 MINUTE LEFT!" goes there too.

   | Template (backup .rbxm) | Before | Now | Hidden at bind |
   |---|---|---|---|
   | FinalV1 / FinalV2 (Design Final, Layout GameplayHUDNew, Redesign) | countdown, one-line call-out, notifications in it, feats to the stack, the shared spot | unchanged | KillBanner, SpecialPrompt (as before) |
   | TrythisCards / TrythisPlates (Design Trythis), HUDNew (no Design) | the same countdown and call-out; the kill banner (feats); the pill (GO!, OVERTIME!, toasts, the special's "Press F" with its shine) | countdown and call-out as before; notifications on the toast line; no feats, no special prompt | KillBanner, SpecialPrompt |
   | GameplayNew (Layout GameplayNew), PreGameplayNew (Redesign, no Layout) | the 10-11 redesign countdown and Label call-out, the pill, the banner | nothing drawn here: "1 MINUTE LEFT!" and the notifications on the toast line; no countdown, no "30 Seconds Left!", no feats | all four |
   | PreRedesign, PrePolishing2, PreIcons (no Redesign) | the 10-06 classic looks | as GameplayNew | all four |
   | Group307 / 353 / 356 | none of the parts: `new` returns nil | unchanged | - |

   HudRedesignCallouts' new older-template case proves it on an older-style copy of the live template (it fails on the
   before code: the old call-out / pill show and a droplet layer is made).
3. **The kill-banner fallback goes.** HudCallouts drew its own banner on a Final template only when the Screen frame had
   no `AnnounceStack = true`, i.e. when Final.Announce had not bound. On FinalV2 that happens only if:
   - `GameplayHUDNew.Final`, `Final.Announce` or `Final.Goo` (Announce requires it unguarded) fails to load, or
     `Final.new` / `Announce.new` errors: each is pcall'd and warns (`[GameplayHUDNew] Final.new: ...`,
     `[GameplayHUDNew.Final] Announce.new: ...`); Announce builds its parts at runtime when the template lacks them, so a
     template change doesn't cause it;
   - GameplayHUDNew.new itself errors: then MatchHud's bind pcall aborts the whole GameplayHUDScreen build before
     `HudCallouts.new`, so there was no fallback either;
   - Announce:Destroy (only from MatchHud:Destroy, which destroys HudCallouts in the same call).

   Announce binds before HudCallouts (GameplayHUDNew.new comes first in MatchHud's build), so the attribute is there
   from HudCallouts' first line. In a working build the fallback never ran on FinalV2; it ran only in specs that bind
   HudCallouts without Announce (HudPolish's case, QuestBurst's banner lines, FinalAnnounce's no-stack checks). Decided:
   without a stack a line is dropped and the KillBanner stays hidden. In that failure the plate's own streak / flag /
   1st lines are missing too, so the feats going with them is consistent, and the old banner was a second drawing of
   the same lines in the same spot.
4. **`SpotBanner` is still written, always false**, so the FinalV2 attribute writes stay write for write (the first Step
   writes false, Destroy nil; Announce reads it as `== true`). It can go when Announce is next touched.
5. **The never-shown runtime parts go with their looks**: RedGradient (1), HudShine (Frame + UICorner + UIGradient, 3),
   Blob (1) are no longer made at bind on FinalV2. No code or spec looks them up (grep: the other "Blob" / "HudShine"
   hits are GameplayScreen's / HudMotion's / SplattedScreen's own parts under other parents). Precedent: stage 3 dropped
   156 hidden per-class frames from the live box (stage 4 kept one inert UIScale). Everything drawn is write for write.
   Proof: HudRedesignCallouts' new live-bind case (no instance named RedGradient / HudShine / Blob among what the bind
   makes on a live-template copy; it fails on the before code).
6. **The quest call-out and `inkName` stay** (the brief). Both listed for the user below.
7. **`calloutIn` / `calloutOut` stay as constant helpers** (0 / CalloutDrip, the one-line call-out's values): the quest
   code, showCallout, noteCallout and startCallout keep calling them unchanged.
8. **Inspect** loses Banner, BannerQueue, Prompt, PromptQueue, Redesign, PromptShine, CalloutTeam, CalloutInk. Readers:
   only the specs edited here (grep below); no kit or snippet reads MatchHud's `Inspect().Polish`.
9. **HudPolish's kill banner case is removed, not retargeted**: what still exists of it (feats one at a time, a chain
   taking over) is Final.Announce's, covered by FinalAnnounce.spec ("the kill banner's lines join the stack ...: a chain
   takes over on top"); HudCallouts' hand-off is covered there too.

## Live behaviour verified untouched, and how
**Template facts used:** `backup/templates/GameplayHUDScreen_FinalV1.rbxm` read with `tools/rbxl_dump.js` (FinalV2 =
FinalV1 + XPFeed + attributes), and `dump/live1029/tree.json`: the ScreenGui has Design Final, Layout GameplayHUDNew,
Redesign true, no MotionStyle; Screen has KillBanner (Title, Slash), SpecialPrompt (Pill, Label), Callout (Team, Rest:
text frames; no Label, no Blob, no QuestText), Countdown (Number text frame, Ring; no RingTint attribute); the Screen
frame has no Spot* / AnnounceStack authored. GameplayScreen (same `Screen` root, Splat motion) makes the `InkFx` layer
before HudCallouts binds, and Final.Announce sets AnnounceStack before it.

**Function by function** (`scratchpad/stage4/funcs.py`, top-level functions by exact text; per-function diffs
`scratchpad/stage7/fdiff.py`):
- **33 byte-identical:** HasCallout, QuestComplete, QuestCount, QuestDone, TimeCallout, calloutLine, countdownValue,
  inkName, newCountdownLook, questRewardText, capture, clamp01, commas, drainQuestInbox, easeOutCubic, fadeTo, findQuest,
  handOff, launchBurst, lineHeight, newCountdownTint, plateFlag, plateUp, questLabel, questMax, setAlign, setNamedScale,
  setRotation, setScale, setSpot, setVisible, textLabelsOf, textWidth.
- **24 changed**, each traced on FinalV2 (`_final` true, `_redesign` was true, `_newCountdown` / `_newCallout` were
  true, AnnounceStack true):
  - `new`: the same instance writes in the same order (the quest labels; the ring's ImageColor3 = #ff4b4b; the
    CountdownBurst ring with its UIAspectRatioConstraint / UICorner / UIStroke; the four parts hidden). Gone: reads,
    Fade.capture of KillBanner / SpecialPrompt (table only), the banner spray (it found InkFx: no write), and the
    RedGradient / HudShine / Blob (Decision 5). `_turns[countdown]` and the Fade bases of Countdown / Callout get the
    same values (nothing writes Rotation or a transparency between the old and new capture).
  - `Step`: the removed stepBanner / banner spray / stepPrompt wrote nothing on FinalV2 (no line ever queued: every
    Banner was handed off or a dropped Streak; the pill's queue is empty on Final; their hides compare first).
  - `stepCountdown` / `stepCountdownNew`: the `_newCountdown` branches only; the hold test lost `_bannerShowing ~= nil`
    (always nil). `elseif previous ~= nil` = the old `elseif value == nil and previous ~= nil` inside the change test.
  - `stepCallout` / `stepCalloutNew` / `hideCalloutNew` / `layoutCallout` / `writeCallout`: the `_newCallout` path
    with Word "" (only TeamCallout set a Word): the same Rest text / align / Size / Position, Team hidden, the rest's
    slide and fade, the quest labels' fade, the fall and Visible. The blob / team / spray branches needed a Word.
  - `newCalloutLook`: Alpha / Fall / RestSlide / RestAlpha computed by the same lines; only the team / blob outputs went.
  - `startCallout` / `stepQuest`: the banner line they cut was always nil; `showCallout` / `noteCallout` / `stepQuest`
    lost the dead Priority field; `calloutIn` / `calloutOut` return their FinalV2 values.
  - `Banner`: the same tests, then handOff (byte-identical) appends to AnnounceStackInbox exactly as before.
  - `Notify`: its Final branch byte-identical. `HasPrompt`: true either way on FinalV2.
  - `writeSpot`: SpotCallout / SpotBanner (false: `_bannerShowing` was always nil) / SpotCountdown, same order.
  - `Reset` / `Destroy` / `Inspect`: the removed lines touched only removed state or never-made parts; Inspect's kept
    fields read the same (CountdownRed: on FinalV2 the RED and RedGradient terms were always false; HudRedesignCallouts'
    countdown case asserts CountdownRed false at 9 on the live template).
- **24 removed:** HasBanner, TeamCallout, calloutLook, countdownLook, inkGradient, promptLook, promptShine, specialText,
  bannerIn, bannerOut, bannerStale, easeInCubic, easeOutBack, fitPrompt, hidePart, promptIn, promptOut, setUpRedesign,
  shadowOf, stamped, stepBanner, stepBannerSplat, stepPrompt, stepPromptLook: none was reached on FinalV2 with a write
  that shows (setUpRedesign's are Decision 5).

**The four things the brief named:**
| Path | Why it is the same |
|---|---|
| Call-outs (time, notifications, quest) | showCallout / noteCallout / startCallout / stepCallout / stepQuest / stepCalloutNew / layoutCallout: the same writes (above); calloutIn 0, calloutOut 0.45, questMax 5.12 as before |
| Countdown | stepCountdown's live branches and stepCountdownNew unchanged but one always-false term; launchBurst, newCountdownLook, newCountdownTint byte-identical |
| The spot shared with Announce | plateUp / plateFlag / setSpot byte-identical; writeSpot the same values; the call-out's pending wait, the ring's hold and Destroy's clearing unchanged |
| Kill lines handed to Announce | Banner's FinalV2 path and handOff unchanged: the same inbox text, the Streak still dropped |

**Specs that run these paths on the live template** (all kept green by construction; the coordinator's A/B run is the
check): HudRedesignCallouts (countdown: tint, stamp / pulse, pale red, burst; RingTint), FinalAnnounce (notifications as
call-outs, the pending call-out, the ring's hold, the hand-off and its inbox format, Announce + HudCallouts together,
the lead's 10-21 streak repro), QuestBurst / QuestToast (the quest call-out).

**Structural checks** (`scratchpad/luacheck.py`, `scratchpad/coins_stage3/coinscheck.py` with free names,
`scratchpad/unused.py`): all 5 after files pass (and every before file). Negative controls (`scratchpad/stage7/neg/`):
a missing `end` (both checkers), a call to `stepBanner` (free name), a stray `local PANEL` (unused), a stray `(` (both)
are caught; a read of `self._bannerShowing` is caught by the greps.

## Grep results (code only, comments / strings stripped: `scratchpad/stage7/greps.py`)
- **after/: 0 hits** in all 5 files for every removed name:
  - exports: BannerHold, PromptHold, SpecialHold, HasBanner, TeamCallout, inkGradient, calloutLook, countdownLook,
    promptLook, promptShine, specialText;
  - locals: HudMotion, BANNER_IN, BANNER_OUT, BANNER_RISE, BANNER_LIFT, TITLE_DELAY, TITLE_SLAM, PUNCH_TIME, BANNER_GAP,
    BANNER_STALE, BANNER_QUEUE, BANNER_REPLAY, CALLOUT_OUT, CALLOUT_SLIDE, PROMPT_IN, PROMPT_OUT, PROMPT_MIN,
    PROMPT_QUEUE, NUMBER_POP, RING_PULSE, GREEN_RING, RED_RING, RED, SPECIAL_KIND, BANNER_LAND, BANNER_TITLE_AT,
    BANNER_DROPS_AT, BANNER_INK, PANEL, CALLOUT_STAMP_AT, CALLOUT_STAMP_FROM, COUNTDOWN_STAMP_FROM, COUNTDOWN_PUNCH,
    SHINE_START / PERIOD / SWEEP / WIDTH / STRENGTH / TILT / ASPECT, RED_TEXT, NEW_BLOB_ALPHA / TIME / W / H,
    NEW_DROPS_AT / RADIUS, NEW_GRADIENT_LIGHT / DARK, NEW_SHADOW_DARK, BLACK, easeOutBack, easeInCubic, stamped,
    promptIn, promptOut, hidePart, setUpRedesign, shadowOf, bannerIn, bannerStale, bannerOut, stepBannerSplat,
    stepBanner, fitPrompt, stepPromptLook, stepPrompt;
  - types: Item, Look; Showing fields `.Word`, `.Ink`, `.PunchAt`, `.Cut`, `.Priority`;
  - fields: _bannerTitle, _bannerHome, _bannerSlash, _bannerQueue, _bannerShowing, _bannerFreeAt, _calloutLabel, _prompt,
    _promptPill, _promptLabel, _promptHome, _promptQueue, _promptShowing, _specialWas, _motion, _bannerSpray,
    _bannerSprayedAt, _bannerFade, _bannerInk, _redesign, _redGradient, _shine, _shineGradient, _newCountdown,
    _newCallout, _teamGradient, _teamGradientColor, _teamShadowColor, _blob, _blobMade, _blobHome, _calloutSprayed,
    _plateFreeAt.
- **The whole live1029 dump** (minus CoreGui and HudCallouts.lua; the after specs stand in for their dump copies),
  exports as `.Name` / `:Name` / `["Name"]`: only other modules' own members: `Announce.BannerHold` (Announce.lua :123,
  :1526, :1688, :2157) and `FeedModel.specialText` (FeedModel.lua :249, :310; FeedModel.spec :192-195). Before the spec
  edits: TeamCallout at FinalAnnounce.spec :1199 / :1467 and HudCallouts.specialText at :1466 (now gone).
- **Removed Inspect fields** (`callouts:Inspect().X`, `seen.X`, `Polish.X`): 0 readers after the spec edits. The other
  `.Banner` / `.BannerQueue` hits are Announce's own Inspect (lane B) and QuestToast's (its Screen.Banner, timeline).
- **Kits / snippets** (`strip/playtest/kit.lua`, `PT_PolishRunner.lua`, `build/polish/playtest/snippets.lua`): 0 hits.
- **HudCallouts members still used outside it:** new, HudCallouts / State / FrameInfo (types), QuestTitle, HotNumber,
  questRewardText, newCountdownLook, inkName (specs), all kept. `HudMotion`: HudCallouts no longer requires it.

## Spec cases (per filter)
| Filter | Change | Cases |
|---|---|---|
| Hud/ | +1 (HudPolish -1, HudRedesignCallouts +2; 5 renamed) | see below |
| Quests/ | ±0 | QuestBurst's call-out case keeps its name (banner lines out) |
| CrossPlatform/, UIKit/, Lobby/, SuperJump/, "Settings", Menus/ | none | no spec there binds HudCallouts |

- **Hud/HudPolish (13 -> 12):** removed "shows one feat at a time in the kill banner; a bigger chain takes over the one
  showing" (Decision 9); its `HudCallouts` require and `state()` helper went (only it used them); dated header note.
- **Hud/HudRedesignCallouts (7 -> 9):**
  - renamed "Countdown.RingTint picks the ring's colour; RingTint = false keeps the old look on the new layout" ->
    "...; (2026-10-29) RingTint = false: no countdown at all, it stays hidden": the copy's countdown authored visible,
    then 4 Steps through 9.9 / 5.5 / 2.5 / 0 s: hidden, Inspect().Countdown nil, SpotCountdown false;
  - added "(2026-10-29) on the live template the bind makes no red gradient, pill shine or slime blob, only today's
    parts" (Decision 5: the instances new after `HudCallouts.new` on a live-template copy include CountdownBurst and none
    named RedGradient / HudShine / Blob; KillBanner and SpecialPrompt hidden). Fails on the before code;
  - added "(2026-10-29) an older template (a Label call-out, no ring tint, no Redesign) binds: kill banner, pill,
    countdown and call-out stay hidden; nothing is made" (a live-template copy without Design / Layout / Redesign, a
    Label added to Callout, the four parts made visible; Banner / Notify / TimeCallout / QuestComplete and 41 Steps:
    all four stay hidden, HasCallout / HasPrompt false, no Countdown / Callout / Quest, the Screen's descendant count
    unchanged through Destroy, no Spot* / inbox attribute). Fails on the before code;
  - both new cases sit in a new describe "(2026-10-29) what a template binds (old HUD cleanup stage 7)" after the
    call-out describe; dated header note. The damage arc and points feed cases are untouched.
- **Quests/QuestBurst (13 -> 13):** "the HUD call-out: QUEST COMPLETE!, ..." loses its banner lines (a kill banner giving
  way, Banner nil while the quest shows, the banner waiting behind it); dated header note.
- **Hud/FinalAnnounce (28 -> 28):** in its two HudCallouts describes (every Announce case and "Announce with HudCallouts
  on a Final template" untouched):
  - "shows no special pill; notifications become call-outs; no team call-out; no streak banner line" -> "...;
    (2026-10-29) no kill-banner line without a stack": Prompt / PromptQueue checks -> the call-out stays empty / keeps
    GO! when the special's prompt comes; TeamCallout out; the chain line -> no inbox, SpotBanner false, KillBanner hidden;
  - "shares the spot with the plate: banner lines wait / give way, a call-out waits for a flag plate, the ring waits" ->
    "shares the spot with the plate: a call-out waits for a flag plate, the ring waits" (the banner half out);
  - "... (AnnounceStack); shows them itself without" -> "... (AnnounceStack); (2026-10-29) drops them without": the
    no-stack half checks the inbox unchanged, SpotBanner false, KillBanner hidden; the Banner / BannerQueue reads out;
  - "with Announce on the same screen: ...": `Inspect().Banner` nil -> `SpotBanner` false (same name);
  - "keeps the pill, the team call-out and the streak banner" -> "(2026-10-29) draws today's countdown and call-out; no
    pill, notifications or kill-banner line (HasPrompt false: MatchHud's toast line)" (on the Design = "Trythis" copy:
    HasCallout true, HasPrompt false, GO! / Banner show nothing, "1 Minute Left!" and the countdown "10" draw, no Spot*);
  - dated header note. Three of these fail on the before code (they assert the new behaviour).

## Risks
- **Not compiled or run here** (no Luau). The Studio compile and the Hud/ / Quests/ runs are the real check. Expected:
  Hud/ +1 and Quests/ unchanged; names: 1 removed (HudPolish), 2 added and 1 renamed (HudRedesignCallouts),
  4 renamed (FinalAnnounce).
- **The older-template case assumes** the live template's Callout has Team + Rest and Countdown no RingTint (true in
  live1029 / FinalV1), that nothing else is bound on the copy (no GameplayScreen: its InkFx would change the count), and
  that HudCallouts makes nothing for it (no quest labels: the call-out isn't drawn).
- **A concurrent edit:** HudRedesignCallouts.spec's points-feed case belongs to the CombatText session. My hunks sit at
  before lines 21-22, 205, 216-222 and 236-239 (the points feed describe is :388-436): if they change the same file,
  re-apply `edits/HudRedesignCallouts_spec.py` on their after copy (exact replace hunks; they must still match).
  No overlap with stages 5 / 6 (GameplayHUDNew, Trythis, GameplayHUDNew.spec, TouchLayout.spec, StripFeed*).
- **Failure-path change (Decision 3):** if Final.Announce ever fails to bind, the viewer's feats show nowhere (before:
  in the old KillBanner).
- **Rollbacks that now give less** (they need their .rbxm revived first: backup/README.md, CHANGES.md §7):
  | Rollback (template) | What it no longer gets from HudCallouts |
  |---|---|
  | `final_gameplay_hud/build/polish/rollback.lua` (FinalV1) | nothing (draws as FinalV2) |
  | `final_gameplay_hud/build/lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisCards / TrythisPlates), `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew) | the kill banner (feats), the pill (notifications move to the toast line, no special "Press F") |
  | `gameplay_hud_new/build/lead/code/rollback.lua`, `gameplay_new_live/code/rollback.lua` (GameplayNew / PreGameplayNew) | everything: the redesign countdown, the Label call-out (1 MINUTE LEFT! on the toast line, no 30 s call-out), the pill, the banner |
  | `hud_redesign/code/template/rollback.lua` (PreRedesign) | the same, in the 10-06 classic looks |
- **Switches that stop doing anything here:** the ScreenGui's MotionStyle = "Goo" (the banner's jelly; GameplayScreen
  still reads it for itself) and Redesign (MatchHud / GameplayScreen still read it); Countdown RingTint = false now
  means no countdown.
- **In a spec without GameplayScreen** the InkFx layer is now made by the countdown's spray instead of the banner's, a
  few lines later in the same `new` call (the live game: GameplayScreen makes it first, unchanged).

## The quick TDM playtest: what to look at (stage 7)
What the player sees from HudCallouts on FinalV2, all in the announcement spot under the top 10:
1. **GO!** at each round start (and OVERTIME! / toast texts): one line in the Callout (Rest alone, white), slides in
   70 px, holds 2.6 s, drips away (falls 26 px while fading); the announcement rows step aside meanwhile.
2. **"1 Minute Left!" / "30 Seconds Left!"** when the clock crosses 60 / 30 s (or the server's OneMinuteLeft).
3. **The countdown** in the last 10 s of a timed round: the red ring (#ff4b4b), 10 ... 1 stamping, pale red from 3, a
   white ink ring bursting at 0; it waits while a plate or a call-out is up.
4. **Kill feats** (Double / Triple Splat, Revenge, Shutdown, First Splat) on the announcement stack (Final.Announce),
   never in the KillBanner; streak lines are Announce's own.
5. **Never on screen:** Screen.KillBanner, Screen.SpecialPrompt (the special's readiness shows nothing here).

How to trigger and check (client, after K1 / K2; `K.UI` is the UIController DevBridge):
```lua
--==[ K20 | Client | stage 7: HudCallouts on FinalV2 (call-outs, feats hand-off, hidden parts) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local screen = P.PlayerGui:FindFirstChild("GameplayHUDScreen") and P.PlayerGui.GameplayHUDScreen:FindFirstChild("Screen")
local function shown(name) local p = screen and screen:FindFirstChild(name) return p ~= nil and p.Visible end
local function words() local r = screen.Callout:FindFirstChild("Rest") r = r and (r:FindFirstChild("Text") or r) return r and r.Text end
local out = {}
local function snap(tag)
	local i = K.I() or {}
	local pol = i.Polish or {}
	local ann = i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children and i.GameplayNew.Final.Children.Announce
	table.insert(out, { tag, Callout = pol.Callout, Look = pol.CalloutLook, Final = pol.Final, Words = words(),
		CalloutShown = shown("Callout"), KillBanner = shown("KillBanner"), SpecialPrompt = shown("SpecialPrompt"),
		SpotCallout = screen:GetAttribute("SpotCallout"), SpotBanner = screen:GetAttribute("SpotBanner"),
		Stack = screen:GetAttribute("AnnounceStack"), Line = type(ann) == "table" and ann.Line and ann.Line.Text or nil })
end
snap("rest")
K.UI:Invoke("Callout", { Kind = "Go" }) -- ShowCallout -> HasPrompt -> Notify -> the call-out
task.wait(0.4) snap("GO!")
task.wait(3.4) snap("GO! gone")
K.UI:Invoke("Polish", { TimeCallout = 30 }) -- (PreviewPolish resets the call-outs first)
task.wait(0.4) snap("30 s")
task.wait(3.4)
K.UI:Invoke("Polish", { Banner = "Revenge", Kind = "Revenge" }) -- a feat: handed to the announcement stack
task.wait(0.8) snap("feat")
local n, e = K.errors()
return K.J({ Snaps = out, Errors = n, LastErrors = e })
```
Expect: `Final` true, `Look` "HudNew"; "GO!" then "30 Seconds Left!" in `Callout` / `Words` with `CalloutShown` true and
`SpotCallout` true, then gone; `KillBanner` and `SpecialPrompt` false in every snap; `SpotBanner` false; `Stack` true;
after the feat, the stack's line reads "Revenge" (the Inspect path is GameplayHUDNew's: if stage 5 changes it, read
`Screen.Announce.LaneA` instead); 0 errors. The kit's scripted splats (S1 + S2) give real feats: two splats inside the
chain window should land "Double Splat" on the stack with the KillBanner still hidden. The countdown is optional (a
timed round's last 10 s); its drawing is covered by HudRedesignCallouts.

## For the user / the polish lead / later stages
1. **For the user (left on purpose):**
   - the **quest call-out** (QUEST COMPLETE! in the Callout): dead while QuestController's QuestToast is bound
     (QuestEvents.hasBanner), it is QuestToast's fallback, not an old HUD design. Its own "no call-out" fallback now
     shows nothing (it used the pill). Keep it or strip it with QuestToast's owner.
   - **`HudCallouts.inkName`**: no game caller since 2026-10-28 (only HudRedesignCallouts.spec's inkName case). A pure
     palette helper ("Magenta" for team 2 in LimeMagenta; TeamConfig has none): delete it or move it to TeamConfig.
2. **For the lead (no live change):** Decision 3 (feats vanish if Final.Announce fails to bind), Decision 5 (5 hidden
   runtime parts no longer made on FinalV2), the rollback table above.
3. **HudMotion (later stage):** HudCallouts no longer requires it. Still used: `punch` by GameplayScreen (:4451,
   :4453, the grenade), `stampEnd` by GameplayScreen (:2186, :4162), `stamp` by GameplayHUDNew (:397), `press` /
   `pressEnd` by GameplayHUDNew (:1241). `punchEnd` has no game caller (HudMotion.spec only). `Shine` as in stage 1.
4. **MatchHud:** still passes State.SpecialReady / SpecialKey (`KeyHints.text("Special", device)` every frame); nothing
   reads them now. Its toast line (SetToast) is dead on FinalV2 but is the notifications' only path on the rollback
   templates: decide it together with GameplayScreen's toast in stage 8.
5. **GameplayScreen (stage 8):** RUNTIME_PARTS still hides KillBanner / Countdown / Callout / SpecialPrompt at its bind
   (HudCallouts does too, so either can go alone); SpecialPrompt's TouchPosition still moves it on touch.
6. **The template (the lead's):** `Screen.SpecialPrompt` (Pill, Outline, Label) is shown by nothing now: removable
   together with GameplayScreen's entry and its TouchPosition. `Screen.KillBanner` must stay: Final.Announce reads its
   look at bind (killLook: Slash image / colour, Title font / colours / outline, Shadow ink, tilt, InkColor; Announce.bake
   copies it).
7. **Final.Announce (hands-off):** `SpotBanner` is now always false (Decision 4); its comments still describe
   HudCallouts drawing its own banner / the pill (:11-12, :24, :33, :40, :47-51, :1258).

## Optional hunks (not applied: comments only, in files this stage doesn't push or doesn't own)
```diff
--- UIController.MatchHud :44-47
-	Screens/HudCallouts (the kill banner for the viewer's feats from Models/KillFeats: Double Splat, Revenge, …;
-	the countdown of the match's last ten seconds, red from 3; "1 Minute Left!" / "30 Seconds Left!"; the
-	notification pill: the special's "Press F" and every short call-out, which no longer use the toast line
-	when the screen has the pill), the arrow of Screens/DamageArcs (the screen's IncomingShot.Indicator) and
+	Screens/HudCallouts (the countdown of the match's last ten seconds, red from 3; "1 Minute Left!" / "30 Seconds
+	Left!"; (2026-10-29, old HUD cleanup stage 7) on the Final HUD the short call-outs in its call-out (the toast line
+	stays empty) and the viewer's feats handed to the announcement stack; other templates use the toast line), the
+	arrow of Screens/DamageArcs (the screen's IncomingShot.Indicator) and
--- UIController.MatchHud :290
-	Callouts: HudCallouts.HudCallouts?, -- (2026-10-06) kill banner, countdown, time call-outs, notification pill
+	Callouts: HudCallouts.HudCallouts?, -- (2026-10-06) countdown, call-outs (2026-10-29: feats handed to Final.Announce)
--- UIController.MatchHud :892
-		-- (2026-10-06, Gameplay Polishing) the kill banner, countdown, call-outs and notification pill; the
+		-- (2026-10-06, Gameplay Polishing) the countdown and call-outs (2026-10-29: no kill banner / pill of their own); the
--- UIController.MatchHud :2119
-		-- (2026-10-06) the viewer's feats (Double Splat, Revenge, …) on the kill banner
+		-- (2026-10-06) the viewer's feats (Double Splat, Revenge, …): HudCallouts hands them to the announcement stack
--- UIController.MatchHud :2911 and :3102
-			-- (2026-10-06) a screen with the notification pill shows the call-outs there instead
+			-- (2026-10-06) a screen whose call-outs show the notifications (the Final HUD's call-out) keeps the toast line empty
-		-- (2026-10-06) the notification pill (the toast line stays empty)
+		-- (2026-10-06) the Final HUD's call-out (the toast line stays empty)
--- UIController.MatchHud :2970
-	-- (2026-10-06, Gameplay Polishing) the banner, countdown, call-outs and pill; the enemies' health bars
+	-- (2026-10-06, Gameplay Polishing) the countdown and call-outs; the enemies' health bars
--- MatchHud.Screens.GameplayHUDNew :6-7 (stage 5's file)
-	ink gauge, minimap card, banners, toast, overlays, the KeyBar's device / open-map visibility); HudCallouts draws
-	Countdown / Callout / SpecialPrompt, DamageArcs the IncomingShot arc.
+	ink gauge, minimap card, banners, toast, overlays, the KeyBar's device / open-map visibility); HudCallouts draws
+	Countdown / Callout (SpecialPrompt stays hidden since 2026-10-29), DamageArcs the IncomingShot arc.
--- MatchHud.Screens.GameplayScreen :55 (stage 8)
-	  KillBanner, Countdown, Callout, SpecialPrompt   hidden here, driven by Screens/HudCallouts (MatchHud)
+	  KillBanner, Countdown, Callout, SpecialPrompt   hidden here; Countdown / Callout driven by Screens/HudCallouts
--- Tests.Hud.FinalAnnounce.spec :1016 (an Announce case)
-			screen:SetAttribute("SpotBanner", true) -- HudCallouts draws its own banner (no stack bound there)
+			screen:SetAttribute("SpotBanner", true) -- a kill-banner line holding the spot (HudCallouts writes only false since 2026-10-29)
```
