# FinalGameplayHUD: announce piece (2026-10-21)

Session "final-announce", started by the lead ("Splatoon GameplayHUD animations and interactions"). Scope: PLAN.md §7 N1-N9,
the "Colours (you, 10-21)" block, D9, D10, D12, D13, D14, D23, D27, D30; CONTRACT.md "announce" row.

## What is in Studio (WIP)

| Script | State | Length / checksum |
|---|---|---|
| `…MatchHud.Screens.GameplayHUDNew.Final.Announce` | NEW (mine) | see "Checksums" |
| `ServerStorage.Tests.Hud.FinalAnnounce.spec` | NEW (mine) | see "Checksums" |
| `…MatchHud.Screens.HudCallouts` | 21 multi_edit hunks, all gated on Design == "Final" (the lead approved) | see "Checksums" |
| `StarterGui.UI.GameplayHUDScreen.Screen.Announce` (the Final template; baked into the draft, which the lead then swapped live) | baked template parts (lead's ask, 17:58); LaneA rebaked grown 2026-10-22 | 54 parts, see "The baked template" and "Lane A grown for reading" |

The lead's `Final` (33572 / 3813217146 when checked) already requires `Announce` and calls it with the API below; it
runs in a game once the Final template (Design = "Final") is swapped in. The lead's MatchHud also drops the "Splat Streak"
banner line and the flag call-out / toast on Final; HudCallouts' own Final guards for those are belt and braces.

## Announce (lane A + lane B)

Ported from `preview/src/final.js` (annPush, startAnn, stepAnn, renderAnn, abPush, renderCountdown) on the lead's Goo kit
(`Final.Goo`: land with PlatePop at ts 2.2, dry at 1.6, wiggleCalm from land − 0.18, dropNudge, pop, rich, teamInk, rarity,
enabled).

- **Lane A, the event line** on the Figma Announcement plate (1213:823) at its Figma size: the coin plate's box (354 × 89)
  drawn 685 × 99 (×1.935 / ×1.112, droplets included, as drawn), top at y 253.25 (the top 10 at ×0.85), popping about
  (335.35, 54.45) of the box. One line in capitals centred on the bar (360.5, 51; its centre moves out with a stretch):
  FredokaOne at the Figma 24.4 px (Roblox TextSize = 1.155 × Figma px, the measured Fredoka Bold → FredokaOne rule), white,
  2 px #0A0A12 outline (UIStroke, BaseThickness 2) + a hard shadow 1.5 px down at 90 % (`LineShadow`). Wider than the bar
  less 16 px a side → down to 19.5 px → then the plate stretches from its middle. **Grown 2026-10-22** (see "Lane A grown
  for reading"): 856.25 × 108.9, words 30.5 px (24.4 at the least), outline 2.5 px, drop 1.9 px.
- **Words and colours (D30):** names in the player's ink (`store:InkColor`, FFA-safe), team words in `Goo.teamInk`, YOUR FLAG
  in your team's ink, the streak number and 1ST in `Goo.Gold` (#FFDE36), the rest white; RichText-escaped.
- **Lines:**
  - `"<NAME> IS ON A <N> SPLAT STREAK"`: every player, every multiple of 5 a streak passes (two splats in one frame
    still announce 10). Source: the Store's `Streak` field (the lead's server attribute, D11) and MatchHud's KillFeats
    (`feats:Streak(id)`), whichever is higher. A first sight (late join, new match) only remembers. Yours = priority 3.
  - `"<NAME> TOOK 1ST!"`: the top 10's order (KillBarModel.before: kills, deaths, assists, name, id) gets a new leader
    whose kills just went up (a leader who only died or left doesn't count); none in the first 20 s of a match, at most
    one every 6 s (a change inside the 6 s is skipped, as the preview does).
  - CTF flags: `Notify` Kind "Banner", Data.Id FlagTaken / FlagDropped / FlagReturned / FlagCaptured. Words = today's
    TeamCallout texts in capitals (GameplayHUDNew.FlagRest, copied as `Announce.FlagRest`): "PINK TOOK YOUR FLAG!",
    "LIME TOOK THE FLAG!", "PINK CAPTURED THE FLAG!", "PINK DROPPED THE FLAG!", "LIME FLAG RETURNED!". The word's team is
    GameplayHUDNew.flagLine's (the flag's team on a return, else the acting team). PLAN N9's examples ("… DROPPED YOUR
    FLAG!", "YOUR FLAG IS BACK!") are not today's texts; the brief said today's texts, so those stand (one table to change).
- **Motion (N1-N3):** plate and words move as one unit (`Unit`: UIScale "PlateScale" for the pop / dry, Size for the
  wiggle's squash, Rotation for its tilt): ×0.7 → 1.04 → 1, no turn; the wiggle (×1.02 / ×0.96, 1.6°); the droplets
  nudge out (Goo.dropNudge); the words fade in (0.06 s + 0.12 s); hold 2.2 s (flags 2.4 s); dry 0.256 s; the lane is free
  0.42 s after the dry starts (the preview's gap). Fades through UI/Fade (no CanvasGroup).
- **Queue:** one line at a time; flags 4 > your streak 3 > other streaks 2 = new 1st 2; a waiting line at least as important
  cuts the one showing once that has shown 0.8 s (also when it arrived earlier: the preview only checked on arrival);
  3 waiting at most (the newest lowest goes); lines start only while the HUD shows (not under the big map:
  `info.MapOpen`).
  - **How long a line waits (lead's live bug, ~21:30):** a 5-splat streak reached inside a run of multi-kill banners
    (Double / Triple / Quad Splat, each taking over the KillBanner) waited behind them, aged past the old 5 s life and was
    dropped, so the streak never showed. Now a waiting line ages only while another line holds the plate
    (`Announce.QueueLife` 5 s of that); time behind a call-out, a kill-banner line, the countdown or a hidden HUD doesn't
    count, and `Announce.WaitMax` (12 s from when it came) caps the whole wait. A streak behind a banner chain now shows
    the frame after the chain lets go of the spot.
- **Lane B, the ability banner (N8, D13, D14):** `:AbilityReady(key, abilityId, tier?, now)` for "X" / "G" (Z and unknown
  slots ignored; nothing while the map is open). The coin plate at ×0.8 with its middle on (960, 452); the row centred
  5 px right of the plate's middle: the icon (45 px dark #08080B disc in a ring of the tier's ink + a 2 px dark edge;
  X = the Abilities frame's `Icon_<id>` / `IconDefault`, G = the 3-D model via WeaponIcon, tinted with the fade), the
  name in the tier's gradient (`AbilityName` + UIGradient over a dark outlined `NameEdge`), " ready!" (`Rest`), the key cap
  (KeyHints "Special" / "Grenade" for the device; none on touch). Figma 26 px words. A row wider than the bar stretches the
  plate. Icon and key pop ×0.85 → 1.05 → 1; hold 1.7 s; a newer banner cuts the one showing and starts once it has dried
  (0.35 s); the same slot again replaces its waiting banner. The tier comes from the lead, else ItemRarity.of(id).
- **GooFx = false (D26):** no droplets and no wiggle; the pop and the dry stay.
- **Tree:** `Screen.Announce` (LaneA > Unit (PlateScale) > Stretch > Plate > Body, Drop1-Drop5; Unit > LineShadow, Line;
  LaneB > Unit (PlateScale) > Plate > Body, Drop1-Drop5; Unit > Icon (PopScale; Ring, Disc, Image), Shadow, NameEdge,
  AbilityName, Rest, Key (PopScale; Cap, Drop, Label)). The template's own parts are bound by these names; without them
  it builds its own at runtime (Archivable false, attribute AnnounceRuntime; a broken one is renamed AnnounceUnbound).
  Each lane has a UIAspectRatioConstraint like the import's parts.
  - **`AbilityName`, not the contract's `Name`:** a child named after a property of its parent hides behind it
    (`Unit.Name` is "Unit"; the project's import lesson). The binder still accepts a label called `Name`.
- **Art:** `Announce.Art` = `build/import/assets.json` "art": GooPlate `rbxassetid://74374829457671` (348.8 × 83.2) and
  GooDrop1-5 `82861791667539`, `99192177124592`, `78665537462969`, `106375472555456`, `84958567114631`, each picture's
  top-left 1 px up and left of its Group 516 layer (plate (0, 9) 346.59 × 80.1 in the coin plate's 354 × 89 box; droplets at
  (45, 0), (101, 15), (128, 66), (255, 22), (340, 42)). The plate stretches as a whole, like the approved videos, not as
  the 9-slice assets.json offers (the Figma Announcement is the coin plate stretched ×1.935 / ×1.112, ends included). An
  empty Image falls back to an orange stand-in.
- **Text:** TextScaled boxes sized to the line; never `TextWrapped = false` after it (that turns TextScaled off: probed
  in Studio 2026-10-21).
- **The line's drop shadow (the user's "fix the stroke & drop shadow with the announcement", ~22:10):** the lead measured
  Line (RichText) 204 × 16.5 vs LineShadow (plain) 196.5 × 16 in the same box: under TextScaled, RichText and plain text
  size differently, so the shadow came out narrower and drifted off the letters toward the ends (a doubled edge, worst on
  the right). LineShadow is now RichText and gets the line's own markup with every colour switched to #0A0A12
  (`Announce.shadowMarkup`), so both lay out the same; a template whose LineShadow is plain is switched at bind, and the
  live template was rebaked. Lane B was already consistent (AbilityName, NameEdge, Rest and its Shadow are all plain, in
  boxes of one height); the spec checks those pairs too.
- **Screen fades (lead, ~19:40: the top-10 cards drew invisible in real rounds):** UiScreens.Transitions records every
  part's look below 1 when the HUD's show / hide starts, drives it toward invisible and writes the recorded look back
  when it ends. Announce had both risks roster had: `Fade.capture` at bind (a capture mid-fade takes the faded looks as
  authored) and a cached `fadeTo` (a write-back during a hold was never rewritten). Now the authored looks are captured
  once at rest (`Transitions.IsRunning(gui)` false: at bind, else the first quiet Step; lines wait until then; Inspect
  `Ready`), a shown lane writes its looks every frame with no cache, and while a transition runs the alpha is multiplied
  by `Transitions.GetVisibility(gui)` so the plate fades with the HUD. Spec cases: a fade mid-hold + a stale write of 1
  that the next quiet Step undoes; binding during a show fade (bake, Play, new) that captures at the first quiet Step.
- **Anchors:** every part is anchored at (0.5, 0.5) (CONTRACT.md; Hud/FinalHud checks it). The lanes' boxes are centred on
  the plate's box (lane A at (966.5, 302.75), lane B at (960, 448.4) so the plate's middle sits on (960, 452)); the motion
  still pops and stretches about the plate's middle (lane A (335.35, 54.45) of 685 × 99, lane B (177, 49) of 354 × 89):
  `pivotPosition(q, kx, ky)` puts a 0.5-anchored part grown k times about q at q + (0.5 − q) × k (Unit every frame,
  Stretch / Plate per line). Lane B's words are 0.5-anchored boxes whose left edges sit where the row puts the words
  (TextXAlignment Left).

## Lane A grown for reading (the user via the lead, 2026-10-22)

The user: "Make Notification bar/Announcement more clearer to read, so increase the width and make the wording a little
bit bigger" (the game only; lane B stays as it is). The lead's numbers, all in `Final.Announce`'s lane A constants
(`A_GROW = (1.25, 1.1)`; `(1, 1)` is the Figma size):

| | Before (Figma size) | Now |
|---|---|---|
| Plate box (design px) | x 624, 685 × 99 | x 538.375, **856.25 × 108.9** (×1.25 / ×1.1 about the centre x 966.5; top kept at y 253.25) |
| Pivot / words' centre in the box | (335.35, 54.45) / (360.5, 51) | ×1.25 / ×1.1: (419.19, 59.9) / (450.63, 56.1): the same shares of the box |
| Words (Figma px; TextSize ×1.155) | 24.4, at least 19.5 | **30.5, at least 24.4** |
| Bar / room kept each end (`A_BAR`, `A_PAD`) | 573.2 / 16 | **716.5 / 20** (the stretch works off the new bar) |
| Outline (`A_OUTLINE`) / hard drop (`A_DROP`) | 2 / 1.5 px | **2.5 / 1.9 px** (UIStroke Thickness + BaseThickness) |

- The picture still stretches as a whole (the goo body and droplets keep their places in the plate's box); the motion,
  queue, colours (D30) and capitals are unchanged. LineShadow still lays out exactly like Line (the same RichText
  markup recoloured, Size, TextScaled; 1.9 px down at the same x).
- Lane B keeps its 2 px strokes and the 1.5 px drop (`SHADOW_DROP` is now the banner's alone).
- Letter spacing: Roblox TextLabels have no letter-spacing property, so the Figma 0.54 px (×1.25 = 0.675 px) still isn't
  drawn (as before).
- `Announce.bake(screen, "LaneA")` (new): rebakes one lane inside the earlier bake; it builds the whole tree away from the
  screen, moves that lane in, destroys the old one and leaves the other lane (and any edit to it) alone. Run on the live
  template: Screen children 28 → 28, Announce children 2, LaneB the same instance (same Position / Size, 37 parts), LaneA
  at Position (0.50339, 0.28491) Size (0.44596, 0.10083), aspect 7.8627; 54 parts, 0 not Archivable, 0 runtime-tagged,
  every label TextScaled, every GuiObject anchored at 0.5; the sample line's Line / LineShadow at (0.52628, 0.51515) /
  (0.52628, 0.53260), both 0.62764 × 0.32348, strokes 2.5 / 2.5.
- Seen on screen by the lead (2026-10-22, a real TDM join): "LIAM IS ON A 5 SPLAT STREAK" on the wider plate, the words
  larger and clean, LIAM in lime and 5 in gold (`build/lead/captures/check_announce_bigger.jpg`); the user has it.
- Rollback: set `A_GROW = Vector2.new(1, 1)`, `A_PAD = 16`, `A_SIZE, A_MIN = 24.4, 19.5`, `A_OUTLINE, A_DROP = 2, 1.5`,
  push, and run `Announce.bake(screen, "LaneA")` on the live template again (or push `before/Announce_64588.lua`
  (64588 / 1447478192) with `before/FinalAnnounce_52627.spec.lua` (52627 / 537911985) and rebake LaneA).

## The baked template (lead, 17:58)

The lead swapped the draft live after the first bake, so the Final template is now `StarterGui.UI.GameplayHUDScreen`
(Design Final, Version FinalV1; Trythis parked as `Drafts.GameplayHUDScreen_TrythisCards`); the last rebake (all anchors
0.5) went into it, touching only `Screen.Announce` (28 Screen children before and after).
`Announce.bake(screen)` builds the same tree as the template's own, editable parts: Archivable, no runtime attribute,
attributes `BakedBy = "Announce.bake"` + `Note` on the frame, the goo pictures, and a sample line ("LIAMBORN IS ON A 5
SPLAT STREAK", LIAMBORN in lime, 5 in gold) and banner ("Tidal Slam ready!" [X], Rare) showing where the binder draws them.
It replaces only its own earlier bake (it refuses an `Announce` it didn't make). Baked into
`StarterGui.UI.Drafts.GameplayHUDScreen_Final.Screen` with nothing else touched (the Screen's other children: 27 before and
after the rebake): 54 parts, 0 not Archivable, 0 runtime-tagged, every label TextScaled, 7 pictures.
At bind time the binder takes these parts (`Inspect().Built == false`), hides both lanes, re-captures their looks for the
fades and draws every line on them. An edit to a look (pictures, colours, fonts, strokes, a lane's Position / Size) carries
into the game; where the words sit on the bar and how far the plate stretches are recomputed per line.

## The shared spot (D23) and HudCallouts on Final

The plate, today's Callout, the KillBanner and the countdown ring sit in one spot and show one at a time. They agree
through attributes on the Screen frame (both modules see the same frame: HudCallouts' root = Announce's `screen`):

| Attribute | Written by | Meaning |
|---|---|---|
| `SpotCallout` | HudCallouts | a call-out shows (incl. its way out) or waits for a flag plate |
| `SpotBanner` | HudCallouts | a kill-banner line shows (incl. its way out) |
| `SpotCountdown` | HudCallouts | the last-10-s countdown runs (whether or not the ring is drawn) |
| `SpotPlate` / `SpotPlateFlag` | Announce | a lane-A line is up until it has dried away / it is a flag line |

- Announce: a line starts only without SpotCallout, and (a flag line excepted) without SpotBanner / SpotCountdown; a
  call-out or the countdown cuts a non-flag line showing; a line cut by a call-out within 0.8 s shows again after it.
- HudCallouts (only with the ScreenGui's `Design == "Final"`, read at bind):
  - no SpecialPrompt pill: the SpecialReady edge queues nothing and priority-2 Notify texts are dropped (lane B);
  - other `Notify` texts (GO!, OVERTIME!, Toast / Banner texts from MatchHud.ShowCallout) show in the Callout like time
    call-outs (Rest alone, centred; the same words again extend it); `HasPrompt()` stays true so MatchHud keeps routing
    toasts here (and not to GameplayScreen's toast line);
  - `:TeamCallout` does nothing (the plate shows the flag lines); `:Banner` skips Kind "Streak" ("Splat Streak xN", D10);
  - a kill-banner line never starts while a plate is up, the countdown runs or a call-out waits; one showing gives way
    when a flag plate comes in (re-queued if it only just popped in) or the countdown starts; its wait behind a plate
    doesn't count toward going stale;
  - a call-out waits while a flag plate is up (started when it has gone); any other plate gives way to it; a quest
    call-out waits for any plate;
  - the countdown ring waits while a plate, a call-out or a kill-banner line is up (no burst meanwhile) and stamps on
    again when it comes back.
- Without `Design == "Final"` none of this runs (the parked / live templates behave as before; the spec checks it).

## Checksums (bytes / (h*31+byte) mod 2^32)

| File | Before | After |
|---|---|---|
| HudCallouts | 96860 / 2276932097 | 105690 / 3942307649 (10-22: + the stack hand-off, 3 Final-gated hunks; 104528 / 1209144557: pushed after the lead's OK, re-applied after the 17:22 shutdown) |
| Final.Announce | (new) | 94205 / 1336179778 (10-22: lane A = the stack in the kill banner's look, the contrast rule; 66347 / 3230777235: lane A grown ×1.25 / ×1.1, words 30.5 px, bake(screen, "LaneA"), 2026-10-22; 64588 / 1447478192: LineShadow = Line's markup; 63825 / 2436474659: queue ageing; 62825 / 486744317: fade-safe looks; 61214 / 110156541: anchors 0.5; 60115 / 3626252653: the bake; 55695 / 4091000554 before it) |
| Tests.Hud.FinalAnnounce.spec | (new) | 72663 / 514789677 (10-22: the stack, contrast, hand-off and template cases, 27 cases; 55278 / 382508190: the grown box / sizes / fitLine numbers, strokes 2.5 vs lane B's 2, drops 1.9 / 1.5, the one-lane rebake, 2026-10-22; 52627 / 537911985: + the TextBounds case; 49272 / 74356873: + the banner-chain repro and the 12 s cap) |

Local copies: `before/HudCallouts.lua`, `after/` (Announce.lua, FinalAnnounce.spec.lua, HudCallouts.lua);
`tools/bake_announce.lua` = the bake (paste into execute_luau); `tools/hudcallouts_hunks.py` (+ `.json`) = the exact multi_edit hunks (apply: `python3 tools/hudcallouts_hunks.py
before/HudCallouts.lua after/HudCallouts.lua`).

## Specs (filtered runs, Edit mode, after the HudCallouts push)

| Spec | Before the push | After |
|---|---|---|
| `Hud/FinalAnnounce` (new, 16 cases: 13 Announce on a fake Screen + Store, 3 HudCallouts on a Design = "Final" copy of the live HUD) | 13 / 3 (the 3 needed the push) | **16 / 0** |
| `Hud/FinalAnnounce` after the bake (18 cases: + the bake on a fake Screen, + binding a copy of the Final template; the HudCallouts cases run on it), 18:56 after the Top 3 lock | | **18 / 0 / 0 skipped** |
| `Hud/FinalAnnounce` + `Hud/FinalHud` (the specs session's) after anchoring every part at 0.5 and rebaking the live Final template, ~19:10 | FinalHud 6 / 1 (10 parts not at 0.5) | **18 / 0** and **7 / 0** |
| `Hud/FinalAnnounce` (20 cases: + the two transition cases) + `Hud/FinalHud` after the fade-safe looks, 20:00 after the lead's playtest | | **20 / 0** and **7 / 0** |
| `Hud/FinalAnnounce` (22 cases: + the banner-chain repro, + the 12 s cap) + `Hud/FinalHud` after the queue ageing, ~21:50 | 21 / 1 with the first push (a line pushed in a Step was aged by the whole frame gap; fixed: it ages only for the time it really waited) | **22 / 0** and **7 / 0** |
| `Hud/FinalAnnounce` (23 cases: + LineShadow.TextBounds == Line.TextBounds on a laid-out probe screen, + lane B's pairs) + `Hud/FinalHud` after the shadow fix and a rebake, ~22:35 | | **23 / 0** and **7 / 0** |
| `Hud/FinalAnnounce` (23 cases; the tree, fitLine, bake and TextBounds cases carry the grown numbers + the one-lane rebake) + `Hud/FinalHud` after lane A grew and LaneA was rebaked in the live template, 2026-10-22 | | **23 / 0 / 0 skipped** and **7 / 0 / 0 skipped** |
| `Hud/FinalAnnounce` (27 cases: the stack, the contrast rule, the hand-off) + `Hud/FinalHud` + `Hud/HudRedesignCallouts` after the kill-banner stack went live and LaneA was rebaked, 2026-10-22 | FinalAnnounce 26 / 1 (the spec's own timeline) | **27 / 0**, **7 / 0**, **18 / 0** (and HudPolish 22 / 0, HudCues 18 / 0, QuestBurst 13 / 0, QuestToast 11 / 0) |
| `Hud/HudRedesignCallouts` | 18 / 0 | 18 / 0 |
| `Hud/HudPolish` | 22 / 0 | 22 / 0 |
| `Hud/HudCues` | 18 / 0 | 18 / 0 |
| `Quests/QuestBurst` | 13 / 0 | 13 / 0 |
| `Quests/QuestToast` | 11 / 0 | 11 / 0 |

These five are every Tests module that loads HudCallouts. No full suite (the lead runs it).

## Still owed / notes for the lead

- `Final` already wires Announce (checked: `new(childCtx)` reads `screen` / `store` / `gui` / `feats`; `Step(frame, info)`,
  `OnEvent`, `AbilityReady(key, item, tier, now)`, `Reset`, `Inspect`, `Destroy`). `screen` must be the same Screen frame
  HudCallouts binds (MatchHud's `root`), or the spot attributes don't meet.
- Fill `Announce.Art` with the import's GooPlate / GooDrop1-5 ids when `build/import/assets.json` lands (until then the
  orange stand-in draws).
- No screen capture of the lanes: Studio didn't answer screen_capture, and the user then declined the capture prompt.
  The look is checked by the spec's numbers only (box, pivot, sizes, colours, timing).
- Live checks (lead's playtest): the plate over the real top 10, flag lines in CTF, the ring / plate hand-over in the last
  10 s, the banner after a spawn lock and after a grenade cooldown, a call-out (GO! / OVERTIME!) in the Callout.

## Lane A in the kill banner's look + one shared stack (2026-10-22): BUILT + LIVE in WIP

The lead relayed the user's request, sent with a capture of the live "Double Splat" banner
(`ref/user_double_splat_2026-10-22.png`):

> "Replace the notification/announcement line with this one (See Image) 1. Everything that showed within the orange
> notification/announcement have it be put within the new one 2. If there is more than 1 announcement that gets shown
> have it successfully have a smooth tweening effect so it doesn't take up too much of the players screen"

The lead's brief, by part:
- **(A)** Lane A gets the KillBanner look, holding every lane A line with the D30 colours and a contrast rule. Words at
  least 30.5 px.
- **(B)** One stack for kill-banner and lane A lines:
  - the newest line at the main spot;
  - the older line moves to x0.72 / 85 % in a second row, in about 0.3 s;
  - at most 2 rows, and a third pushes the oldest out;
  - the countdown and call-outs work as today.
- **(C)** Lane B and the coin line stay orange.
- **(D)** Bake into UI.GameplayHUDScreen, add specs, and run FinalAnnounce, FinalHud and HudRedesignCallouts.

**History:** the lead paused it at the user's request; the notes below were written then, and the work later went live
(see "Resumed, then built and live" at the end of this section).
- The study and the design are done (below).
- No code was written, nothing was pushed, and nothing ran in Studio (it was in the user's Play session throughout).
- Live and local are unchanged:
  - Announce 66347 / 3230777235
  - FinalAnnounce.spec 55278 / 382508190
  - HudCallouts 104528 / 1209144557
- Pre-change copies: `before/Announce_66347.lua`, `before/FinalAnnounce_55278.spec.lua`, `before/HudCallouts_104528.lua`.

### The design so far (to build on the go)

**Hand-off.** On a Final template, `HudCallouts:Banner` gives its line to the stack. Announce sets the Screen
attribute `AnnounceStack = true` while it is bound. HudCallouts appends `kind \t now \t text` lines to
`AnnounceStackInbox`, and Announce drains them every Step. This is the same attribute contract as the Spot* attributes:
it is synchronous, needs no require, and works under FreshRequire. Without the stack, HudCallouts draws its KillBanner
as today. The change is one Final-gated hunk in `HudCallouts.Banner`, plus a small `handOff` helper.

**Row look.** The KillBanner's parts, read from an older inventory (`hud_redesign/inventory`):
- Slash `rbxassetid://85428065472457`, 1182 × 398 px (`gameplay_polishing_export/layers/Slash.png`).
- `Title` is a Frame turned −4.47°, with a white `Text` and a dark #0A0712 `Shadow` 3.4 px lower. Both are FredokaOne,
  TextScaled, with a 3.4 px dark stroke.
- The banner is 502 × 167 at Rotation 0; its InkColor attribute sets the droplets' ink (default BANNER_INK #9EE820).

How each row copies it:
- **Slices:** the slash is cut in three at art x 330 and 850. The splash ends keep their shape and the middle
  stretches for long lines.
- **Words:** 30.5 Figma px (TextSize 35.2), centred at 0.6 of the row's height. They tilt −4.47°, flattening as the
  middle stretches.
- **Outline and drop:** 2.5 px outline and a dark drop of about 2.6 px (the KillBanner's proportions).
- **Row height:** 100 design px. The two-row stack is then about 170 px, from y 253 to y 423, which clears lane B
  (top at y 416).
- **Tree:** the CONTRACT names stay (`LaneA.Unit.Stretch.Plate.Body` holding Left / Middle / Right, `Drop1-5`,
  `Unit.Line` / `LineShadow`), so Hud/FinalHud's required list still holds. Runtime clones `Unit2`-`Unit4` are made at
  rest, then captured for the fades.
- **Bake:** copies the art, font, stroke and tilt from the template's `Screen.KillBanner`.

**Motion.** HudCallouts' Splat motion (InkSplat, 1/4 speed):
- BANNER_LAND {0.2, 1.12, 0.09, 0.14, turn 18};
- the words stamp (Stamp from 1.6) at 0.06 plan s, then dry;
- a chain take-over punches, stamps the words again and moves the line up;
- the droplets are Drop1-5 on InkSplat.drop curves (8 → 5) in the plate ink; GooFx = false turns them off;
- the landing turn and the tilt shrink with the stretch, so long rows don't swing far.

**Stack:**
- **Main spot:** centre x 966.5, top y 253.25 (today's lane A).
- **Second row:** an older line eases (0.3 s, a back-out of 1.2) to x0.72 and 85 %, its middle 0.84 rows lower.
- **Limit:** at most 2 rows. A third pushes out the lowest-ranked, then oldest, line once it has shown 0.8 s; that line
  dries where it is.
- **Arrivals:** lines that come together start 0.5 s apart.
- **Ease-back:** the second row moves up when the main row leaves.
- **Priorities:** Flag 4 > yours 3 (your streak and your kill-banner lines) > others' streaks 2 = 1st 2. A line lands
  on top unless the main row outranks it; then it takes the second row. A line outranked by both rows waits.
- **Call-out and countdown:** they cut every line but a flag line, as today. QueueMax becomes 4 (one elimination can
  bring 4 feats).
- **Holds:** a line dries after its landing (0.92 s) plus its own hold: 1.55 s for kill-banner lines, 2.2 s, or
  2.4 s for flags.

**Contrast rule** (`readableInk` / `onPlate`, pure). It uses the OKLab distance from the plate ink (BANNER_INK, or the
KillBanner's InkColor). A coloured word closer than 0.2 is redrawn:
- names, team words and YOUR FLAG get a darker shade of their ink;
- the gold turns its hue toward amber.

Measured:

| Word colour | Was | Now |
|---|---|---|
| Lime #A6F01A | 0.024 | #61A500 (0.204) |
| Goo lime #A2F00C | 0.023 | #5DA500 (0.205) |
| Mint #18D48C | 0.138 | #00B36E |
| Lemon #F2E312 | 0.106 | #AA9A00 |
| Sun #FFD21A | 0.135 | #C89C00 |
| Gold #FFDE36 | 0.129 | #FFAC3C (0.201) |
| Pink / magenta, white (0.266), aqua, tangerine | pass | kept |

Previews on the real slash art are in `ref/contrast_options.jpg` and `ref/gold_options.jpg`.

**Open points for the lead:**
- **Row height:** 100 px, against the old KillBanner's 167. Bigger rows would overlap lane B when two rows show.
- **Text case:** the kill-banner lines keep their own words ("Double Splat") while lane A lines stay in capitals.
- **"Double Splat" size:** it gets smaller than today's banner (TextSize about 35 against about 46).

**On the go:**
1. Write Announce's lane A, the HudCallouts hunk, and the spec cases: two at once, the push-out, the ease-back, the
   priorities, the chain, the stagger, and the contrast rule.
2. Wait for Edit mode.
3. Push with checksum guards and bake LaneA (KillBanner side: nothing to bake).
4. Run Hud/FinalAnnounce, Hud/FinalHud and Hud/HudRedesignCallouts, then report the checksums.

### Resumed, then built and live (2026-10-22)

- **Studio:** the new id is 42a5d023-6816-4654-b4b1-d3f436360906, in Edit. Live checksums matched before anything was
  written: Announce 66347 / 3230777235, HudCallouts 104528 / 1209144557, spec 55278 / 382508190.
- **Live KillBanner, read this time:** 502.35 × 167.45, Rotation 0.
  - Slash 85428065472457, stored by Roblox at **1022 × 344** (an EditableImage read). The slices' ImageRects use those
    pixels; the source is 1182 × 398.
  - Title is a Frame turned −4.47° at (0.5097, 0.603), with Text (white) and Shadow (#0A0712, 3.4 px lower), both with
    a 3.4 px #0A0712 stroke.
  - No InkColor attribute.
- **Hud/FinalHud needs** the names `LaneA.Unit.Stretch.Plate.Body` / `Drop1-5` and `LaneA.Unit.Line`, every part
  anchored at 0.5, `Built` false, and `runtimeLeft` = 0 after Destroy. The draft keeps all of these: Destroy removes
  the stack's runtime row copies and any AnnounceRuntime part.

**Drafted in `work/`, not pushed:**
- `work/Announce.lua` (94205 / 1336179778): lane A as the stack, in the KillBanner's look (the design above).
- `work/FinalAnnounce.spec.lua` (71766 / 277944854). Lane A cases were rewritten for the slash and the stack, and new
  cases were added:
  - the contrast rule;
  - two at once (x0.72 / 85 % / 0.84 rows lower, the push-out);
  - priorities and the ease-back;
  - the kill-banner inbox and the chain take-over;
  - HudCallouts' hand-off and its fallback;
  - the repro rewritten for the stack.
- `work/HudCallouts.lua` (105690 / 3942307649): the three Final-gated hunks in `work/hudcallouts_stack_hunks.json`
  (header note, `handOff`, Banner hands over while `AnnounceStack` is set).
- A block-balance check matches the known-good files for all three. They have not been compiled.

**Briefly blocked:** Claude Code's auto-mode permission classifier refused the first compile check in Studio
("Modify Shared Resources"). Nothing was sent until the user allowed execute_luau and the script edits.

**Then, in Studio (WIP, Edit, no lock):**
1. **Compiled:** all three drafts compiled (loadstring).
2. **Pushed with checksum guards:**
   - Announce 66347 / 3230777235 → **94205 / 1336179778**;
   - FinalAnnounce.spec 55278 / 382508190 → 71766 / 277944854, then **72663 / 514789677** (see the fix below);
   - HudCallouts 104528 / 1209144557 → **105690 / 3942307649**, with the three hunks applied by multi_edit (exact
     strings) and compiled.
3. **LaneA baked** (`Announce.bake(screen, "LaneA")`) into `StarterGui.UI.GameplayHUDScreen.Screen.Announce`:
   - Screen children 28 → 28; Announce children 2; LaneB the same instance (same Position / Size, 37 parts);
   - LaneA at (0.50339, 0.28079), size (0.15468, 0.09259), aspect 2.9698;
   - 64 parts: 0 not Archivable, 0 runtime-tagged, all TextScaled, all anchored at 0.5;
   - the slices crop the template KillBanner's own slash (85428065472457): 0/285, 285/450, 735/287 of 1022 × 344;
   - the sample line is "LIAMBORN IS ON A 5 SPLAT STREAK", with LIAMBORN #5da500 (the darker lime) and 5 #ffac3c
     (amber), its words turned −1.87° on the 2.04× row.
4. **Specs** (filtered, Edit):

   | Spec | Result |
   |---|---|
   | Hud/FinalAnnounce, first run | 26 / 1 |
   | Hud/FinalAnnounce, after the fix | **27 / 0 / 0 skipped** |
   | Hud/FinalHud | **7 / 0** |
   | Hud/HudRedesignCallouts | **18 / 0** |
   | Hud/HudPolish | 22 / 0 |
   | Hud/HudCues | 18 / 0 |
   | Quests/QuestBurst | 13 / 0 |
   | Quests/QuestToast | 11 / 0 |

   The one failure was the spec's own timeline in the priority case: it forgot that your streak's hold ends at 6.32 s,
   and then bot_jeams' line rightly lands on top. The case now follows the real timeline and also checks the 0.8 s
   MinShow before a push-out.

**Rollback:**
1. Push `before/Announce_66347.lua`, `before/FinalAnnounce_55278.spec.lua` and `before/HudCallouts_104528.lua`, or
   undo the three hunks in `work/hudcallouts_stack_hunks.json`.
2. Run `Announce.bake(screen, "LaneA")` with the old module to get the orange plate back.

An older template's orange LaneA would still bind with the new module: its Body is one picture, stretched.

**Not seen on screen yet:** the lead verifies live (one line, then two at once).

## The ability banner removed, behind a switch (the user via the lead, 2026-10-22): LIVE in WIP

The user first asked to restyle lane B ("Fix this Ability Notification pop up to match the other notifications &
announcements"). They then changed it: "Just remove this ability Notification announcement … (The orange notification
on the middle of the screen, just remove it)".

- **The restyle was discarded and never pushed.** It is kept in `work/discarded_laneB_restyle/`: Announce
  92081 / 1915314908 and the spec 75700 / 1673223833, a kill-banner row 80 px tall at (960, 452).
- **Announce** 94205 / 1336179778 → **95662 / 959604348**:
  - On Design "Final", `AbilityReady` does nothing (no banner, no queue) unless Screen.Announce's **`AbilityBanner`**
    attribute is true. True brings today's orange banner back; switching it off at runtime clears the banner showing.
  - `Inspect().AbilityBanner` reports the switch.
  - A new bake sets the attribute to false and leaves its LaneB sample hidden.
- **Template** (`StarterGui.UI.GameplayHUDScreen.Screen.Announce`, edited, not rebaked):
  - `AbilityBanner = false` on the Announce frame, and **LaneB.Visible = false**, with its 37 parts kept for the switch
    and a rollback.
  - The binder still binds them, so no runtime stand-in appears.
  - Screen children 28 → 28; 64 parts in Announce; none runtime-tagged or non-Archivable; all anchored at 0.5.
- **Nothing replaces it:** HudCallouts already keeps the SpecialPrompt pill off on Final, and is unchanged
  (105690 / 3942307649).
- **Lane A** is unchanged as pushed (its second row at 0.84 rows).
- **Spec** 72663 / 514789677 → **75359 / 2514852693**:
  - a new case: off by default; the switch brings the banner back; switching off takes it away;
  - the ability-banner cases and the TextBounds probe turn the switch on;
  - the bake case and the Final template case check the switch is off and LaneB hidden, and that the switch brings
    the banner back on the template's own parts.
- **Specs** (filtered, Edit, after the playtest ended and the lock was free): Hud/FinalAnnounce **28 / 0 / 0
  skipped**, Hud/FinalHud **7 / 0**. HudRedesignCallouts was not needed (HudCallouts unchanged).
- **Rollback:**
  - for the banner, set `Screen.Announce.AbilityBanner = true` and `LaneB.Visible = true`;
  - for the code, push `before/Announce_94205.lua` and `before/FinalAnnounce_72663.spec.lua`.
- **Seen live by the lead** (2026-10-22 21:08-21:12, a real TDM join): over 30 s, through the match start and the
  ability coming off its spawn lock, ShownB was never true, AbilityBanner stayed false, and LaneB and the
  SpecialPrompt stayed hidden (`build/lead/captures/check_ability_banner_removed.jpg`). The user has it.

## 2026-10-29: roomier rows, no dots (the user: "not so cramped", "remove the little dots")
Rows are 130 px tall (was 100), with 34 px of the band kept clear beside the words (was 10). The slash picture is a
clean copy without its four baked droplets (rbxassetid://73709505667928), and the rows' landing spray is off. Both come
back with `Screen.Announce.Dots = true`. LaneA was rebaked to 386 × 130 design px. Specs: FinalAnnounce 29/0, Hud/
600/0/3. Checked on screen in a TDM round 2026-10-29 23:09-23:15Z: two rows, 0 droplets, slices on the clean picture.
Full record, sums, rollback and captures: `roomy/CHANGES.md`.
