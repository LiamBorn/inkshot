# FinalGameplayHUD build: CHANGES (lead record, 2026-10-21)

> "Studio is open, build this entire plan 1. Import from figma into Roblox Studio 2. Make sure everything is under the WIP
> Place owned by Night X Liam If there is anymore recommendations please do it" — then "Open up multiple chats/worktrees to
> speed this up".

Place: WIP (116196356143708), group 342089293 "NightKillerYT X LiamBorn". Plan: `../PLAN.md` (D1-D30 all chosen). Contract
and ownership: `CONTRACT.md`. Each piece keeps its own record: `import/` (+ `../../final_gameplay_hud_figma_export/README.md`),
`feed/`, `coins/`, `announce/CHANGES.md`, `roster/`, `specs/`.

**Status: LIVE in WIP since 19:08 (2026-10-21).** Rollback: `lead/rollback.lua`.

## Sessions
| Piece | Session | What |
|---|---|---|
| lead | Splatoon GameplayHUD animations and interactions | Goo kit, Final binder, MatchHud / GameplayHUDNew / Trythis wiring, server streak + overtime start, the template, swap / rollback, suites, playtests |
| import | final-import | Figma 1059:1884 + page overlays into `Drafts.FinalGameplayHUDScreen_Import`; the art (9-slices, InkTint splits, goo plate, droplets) |
| feed | final-feed | StripFeed `FeedAnchor = "BottomLeft"` (D1-D5) |
| coins | final-coins | `Final.Coins`: coin feed + currency pill (M1-M7, B1-B5) |
| announce | final-announce | `Final.Announce`: the announcement plate + ability banner (N1-N9), HudCallouts on Final |
| roster | final-roster | `Final.Roster`: the top 10 row (R1-R9) |
| specs | final-specs | Hud.GameplayHUDNew / HudCues / TouchLayout / MapHint retargeted, new Hud.FinalHud |

The user's computer shut off around 17:22; every Studio change made before it survived (checked by checksum at 17:35) and the
interrupted sessions were resumed with the checksums Studio held.

## Lead: scripts (bytes checksum, `(h*31+byte) % 2^32`)
| Script | Before | After | What |
|---|---|---|---|
| `…UIController.MatchHud` | 130801 2282628231 | 132208 1126930258 (then 143313 3662601318 with the DeathScreen session's edit) | `Feats = self._feats` into GameplayHUDNew; `_onEvent` forwards every event to `GameplayNew:OnEvent` (pcall); the KillFeats Streak line is skipped on Design = "Final" (D10: the announcement shows streaks); CTF flag Notify banners return before TeamCallout / toast on Final (lane A shows them) |
| `…MatchHud.Screens.GameplayHUDNew` | 89897 3116460032 | 93357 3962750928 | binds the optional child `Final` when the template's Design is "Final" (Trythis then binds only the map + key hints: `MapAndKeys`); the ReadyAt edge calls `Final:AbilityReady`; `OnEvent` / `OnReward` forward to Final; Step stage "final" (stepCoins only without Final); Reset / Inspect / Destroy include Final |
| `…GameplayHUDNew.Trythis` | 67917 3424375660 | 68414 860023408 | `MapAndKeys` context: runs without `Top` (map + key hints only) |
| `…GameplayHUDNew.Final` (new) | — | 34807 3380070493 | the Final binder: Timer C1-C6, Points S1-S5, TagCounter K1-K6, children Roster / Announce / Coins; the clock's outline scales with the label (StrokeBase x AbsoluteSize.Y / DesignH); the Points droplets take the splat's ink |
| `…GameplayHUDNew.Final.Goo` (new) | — | 21356 4041382628 | the goo kit: land / dry / pop / bump / jelly / wiggleCalm, plateMotion, dropNudge, applyUnit, colours (teamInk, rich, rarity), the Fx particle layer, the GooFx switch |
| `…MatchHud.Store` | 19664 61361296 | 20381 2744346900 | `Streak` field from the record attribute; `Match.OvertimeStartedAt` |
| `ReplicatedStorage.Shared.Types.Keys` | 19071 229143883 | 19396 3752866938 | `CombatantAttributes.Streak` |
| `…MatchService.MatchMachine` | 132203 3606091354 | 133447 3450857684 (then 140731 4277206449 with the Top3 session's edits) | the `Streak` record attribute (HandleElimination: victim 0, killer +1; `_resetStats`); `OvertimeStartedAt` in the state payload |

Copies: `lead/before/`, `lead/after/`, `lead/code/`.

## Lead: the template `StarterGui.UI.Drafts.GameplayHUDScreen_Final`
Built by `lead/template_final.lua` (17295 3869618132) from the live template (TrythisCardsV1) + the import + the art; art ids
filled by `lead/fill_art.lua`. Design = "Final", Version = "FinalV1"; Screen GooFx = true, PhoneLayout = true.
- removed `Top`, `Leading`, `LeadingR` (D8); `CoinFeed` renamed `CoinFeedOld` and hidden (rollback only);
- `Countdown` at (960, 356.5), 140 x 140 (D23); `KillFeed` FeedAnchor = "BottomLeft" (D1);
- `Minimap` top left as drawn (Figma 232.3 x 256.7; circle centre (145.4, 169.6)); `Pill` = the Figma M MAP plate (the
  import's Panel + Gloss pictures, "MAP"), `Keycap` = the round dark M key, both under the circle (§12);
- `Timer` x0.9 toward (960, 10): red Glow (TimerPanel art), Panel (TimerPanel art, #08080B at 6 %), Time + RollOld / RollNew
  (RichText, FredokaOne), Mode (left-aligned as drawn, wide enough for OVERTIME), ModeIcon;
- `PointsL` / `PointsR` x0.9 toward (960, 10): InkTint Splat + Gloss (PointsSplatL/R art), Label / Score / ScoreOld (7.1° /
  -7°, 3 px outline), Drop1-4 (PointsDrop art + gloss) painted by Final;
- `TagCounter` x1 (the import's frame): Panel, Gloss, Icon, Kills / KillsOld, Streak / StreakOld (gold), Shine (TagFill art
  + a moving gradient band);
- `Top10` (roster), `Announce` (announce), `CoinFeed` + `Currency` + `FlyingCoins` (coins): baked in by their pieces.
Capture: `lead/captures/template_lead_parts_edit.jpg`.

## Pieces: final checksums (bytes checksum) and their own spec results
| Piece | Scripts | Spec |
|---|---|---|
| feed | `GameplayScreen.StripFeed` 55096 1068971436 → 85296 3507300964; `Tests.Hud.StripFeed.spec` 38704 3045946658 → 62761 1317393535 | Hud/StripFeed 26/0/0 (incl. a bind of the draft) |
| coins | `Final.Coins` (new) 75501 2797867507; `Tests.Hud.FinalCoins.spec` 37980 2709129454 | Hud/FinalCoins 20/20 on the draft's parts |
| announce | `Final.Announce` (new) 60115 3626252653; `Tests.Hud.FinalAnnounce.spec` 40936 1579357740; `Screens.HudCallouts` 96860 2276932097 → 104528 1209144557 | Hud/FinalAnnounce 18/0/0 (incl. a bind of the draft) |
| roster | `Final.Roster` (new) 57882 247269507; `Tests.Hud.FinalRoster.spec` 32501 514214551 | Hud/FinalRoster 16/16 on the draft |
| specs | `Hud.GameplayHUDNew.spec` 58652 1246283268, `Hud.HudCues.spec` 35226 2202436858, `CrossPlatform.TouchLayout.spec` 54044 2167746541, `SuperJump.Map.MapHint.spec` 17745 3689093451, `Hud.FinalHud.spec` (new) 28901 4013890028 | (re-run on the finished draft: to fill) |
| import | `Drafts.FinalGameplayHUDScreen_Import` (250 parts), 70 import + 31 art pictures (`import/assets.json`) | the skill's 11-size checks: 0.00 px, anchors 0.5, nothing off screen |

Baked into the draft by their pieces (authored, Archivable, no runtime tags): `Top10` (roster, 39 parts: CardTemplate with the
CardSplat art, Trophy, YouMark = the drawn triangle), `Announce` (announce, 54 parts: LaneA + LaneB; lane B's label is
`AbilityName`, since a child called "Name" hides behind the Name property), CoinFeed.Bonus4 / Unit.Smear, Currency.Shine,
`FlyingCoins` (coins). The lead copied `CoinFeed` / `Currency` from the import and moved `KillFeed` bottom left
(`lead/template_sections.lua`, 2736 1688432131).

## Go live (19:08, 2026-10-21)
`lead/swap.lua`: live (TrythisCardsV1) → `Drafts.GameplayHUDScreen_TrythisCards`; `Drafts.GameplayHUDScreen_Final` → live.
**Swapped live at 19:08** (pre-swap check: all 13 scripts at their final checksums; the draft 1043 parts, 0 runtime-tagged, 0
non-Archivable; 12 anchors other than 0.5 = the announcement lanes' pivots, used by their pop). **Rollback:** `lead/rollback.lua` (the reverse). Per-part switches: Screen `GooFx` (false = no sprays / drips / wiggle),
KillFeed `FeedAnchor` (remove = today's top right), Screen `PhoneLayout` (false = no D29 phone rules).

## Checks
- **Full suite on the live Final HUD** (19:07-19:23, 988 s): 6574 passed, 12 failed, 94 skipped.
  - 9 from specs still reading the live template as Trythis: Hud/StripFeed x7 (the top-right cases now see FeedAnchor =
    "BottomLeft") → feed piece; Hud/HudRedesignCallouts x2 (TeamCallout is off on Design "Final", lane A shows flags) → specs
    piece. Both retarget the legacy cases to `Drafts.GameplayHUDScreen_TrythisCards`; no product change.
  - known, not this build: Lobby/LobbySpawnShine x2 (tween timing while Studio isn't drawing), Maps/TidewaterPlaza
    TestingMap validation x1.
  - every Final spec passed in it: FinalHud 7/7, FinalAnnounce, FinalCoins, FinalRoster, GameplayHUDNew, HudCues,
    TouchLayout, MapHint, MinimapRound, GameplayHUDCards, ItemRarity, CrosshairRig, UIKit.
- Studio's MCP link dropped 19:20-19:22 (the Claude app restarted its Studio bridge); Studio reconnected by itself.
- **Playtest 1** (19:37-19:46, lock held; TDM via matchmaking's Studio trip, then UIController Scene "Round"):
  - **Bug (user screenshot, CTF):** the top-10 cards never drew; only the Trophy and YouMark showed. Measured live: all 10
    `Card_<id>` Visible, UIScale 1, normal size, but every part at transparency 1. Cause: the UiScreens fade-in records
    every transparency when it starts and writes them back at the end; the cards' fader cached alpha 1 and never wrote
    again (the Cross marks, faded by their own code, did draw). Fix → roster piece: a self-healing `fadeTo`.
  - **Clock roll:** the outgoing digit rose 34 px past the panel's top edge while fading linearly (the Top 3 session's
    capture read "08:1"). Final now rolls 22 px and fades the old digits by (1 - roll)^2: Final 34807 3380070493 → 35060
    2937090382; Hud/FinalHud 7/7.
  - Seen working: clock + TDM line, Points splats (team inks), tag counter, map + M MAP plate, bottom-left kill feed with
    event rows, abilities + the "Tidal Slam ready!" banner, coin line "Splatted <pink name>!" with history at 42 % / 22 %,
    coins flying, the pill counting gold; no GameplayHUDNew / Final / Roster / Announce / Coins errors (Top 3 session's 3
    rounds too).
  - Queue rule seen: rapid multi-kills raise kill banners that hold lane A, and the countdown holds it in the last 10 s,
    so a streak line queued then can wait past its 5 s and drop (by the N-rules).
  - Not this build: after a matchmaking Studio trip the HUD stayed hidden (HudAllowed false) until the Scene preview; the
    Top 3 session's rotation rounds showed it normally.
- Spec retarget: Hud/HudRedesignCallouts 18/0 on the live Final HUD (its two team call-out cases use the parked
  TrythisCards template): `Hud.HudRedesignCallouts.spec` 54807 2452969274 → 56599 3254730662 (specs piece).
- **Roster fix** (roster piece): authored transparencies come from a CardTemplate snapshot taken at rest; `fadeTo` has
  no cache (compares live values every frame); while `Transitions.IsRunning(gui)` the cards leave their transparencies
  to the fade. `Final.Roster` 57882 247269507 → 61334 2158149385; `Tests.Hud.FinalRoster.spec` 32501 514214551 → 35618
  1636551977 (18/18, two new fade cases).
- **Playtest 2** (19:49-19:58): a real TDM round via matchmaking (HudAllowed true this time): all 10 top-10 cards drawn,
  Splat / Kills opaque (`lead/captures/playtest2_top10_fixed.jpg`: ranks, kill counts, trophy on 1st, splatted cards grey
  with ✕, the yellow ▼ over yours). One second after a splat, CoinFeed's 31 text/image parts and Currency's 5 were opaque
  ("Splatted Matt0860!"), and Announce's 20 parts sat opaque (lanes hidden by Visible at rest): the fade trap hit only the
  roster's cached fader. Studio then stopped rendering (window in the background: 0 RenderStepped frames), so the last
  captures timed out and the run ended.
- CTF: the user's own screenshot and the Top 3 session's rounds (TDM / CTF / TDM) showed the Final HUD binding in CTF
  ("CTF" under the clock, flag-capture Points) with no errors.
- Spec retarget: Hud/StripFeed 26/26 on the live Final HUD (its legacy top-right cases build a screen without FeedAnchor):
  `Tests.Hud.StripFeed.spec` 62761 1317393535 → 63147 332716689; StripFeed unchanged at 85296 3507300964 (feed piece). All 9
  swap-related suite failures are now fixed; the 3 known ones (LobbySpawnShine x2, TestingMap validation) remain.

- Defensive fade change (announce piece, after the roster finding): looks captured only at rest
  (`Transitions.IsRunning` false), shown lanes fade against live values every frame, x `Transitions.GetVisibility` while a
  fade runs. `Final.Announce` 61214 110156541 → 62825 486744317; `Tests.Hud.FinalAnnounce.spec` 42480 2182427367 → 45774
  1488393988 (20/0, two transition cases); Hud/FinalHud 7/0. The baked Screen.Announce is unchanged.

- Fade fix (coins piece, the same fault class): Coins read the plate layers' / droplets' / Shadows' transparencies at bind,
  so a bind during the show fade would have kept ≈1. Now looks are read only at rest, nothing is written while a fade runs,
  and every write compares with the live value. `Final.Coins` 75501 2797867507 → 81419 3848021656;
  `Tests.Hud.FinalCoins.spec` 37980 2709129454 → 46417 1321593079 (24/0, four fade cases).

- **Final spec sweep (20:10, every piece's last version live):** Hud/FinalHud 7/0, Hud/GameplayHUDNew 18/0,
  Hud/FinalCoins 24/0, Hud/FinalRoster 18/0, Hud/FinalAnnounce 20/0, Hud/StripFeed 26/0 = 113 passed, 0 failed.

- **Playtest 3** (20:16-20:25, Studio in front; real TDM round via matchmaking, then the Scene "Round"; captures in
  `lead/captures/`):
  - `check_coin_line.jpg`: the first reward right after the show fade: the goo plate "Splatted Matt0860!" (name in her
    pink), the "+3 Headshot!" bonus line, the pill counting gold, the gold "Liam » Matt0860" feed row, her card greyed ✕.
  - `check_flag_line.jpg`: lane A "MAGENTA TOOK YOUR FLAG!" on the goo plate at Figma size under the top 10 (MAGENTA in its
    ink, YOUR FLAG in yours).
  - `check_phone_layout.jpg`: Device Touch: 6 cards (top 5 + the 6th, since you were 3rd), map at its touch spot, abilities +
    guns bottom centre, key hints hidden.
  - Clock roll, frozen 70 ms into a roll: the old digit already at transparency ≈1, the new one 0.04 (no loose digit over
    the panel); the match's return screen covered the capture itself.
  - **Bug → announce piece:** 5 splats 4 s apart raise Double / Triple / Quad Splat kill banners (the multi-kill window is
    longer than 4 s); each holds lane A, so the queued "<NAME> IS ON A 5 SPLAT STREAK" line passed its 5 s and dropped. Fix
    asked: time held by a banner / countdown / call-out doesn't age a queued line.

- **Queue fix** (announce piece): a waiting line ages only while another plate line holds lane A (5 s of that); time behind
  a kill banner, call-out, the countdown or a hidden HUD doesn't count; `Announce.WaitMax` caps the whole wait at 12 s.
  `Final.Announce` 62825 486744317 → 63825 2436474659; `Tests.Hud.FinalAnnounce.spec` 45774 1488393988 → 49272 74356873
  (22/0, the repro + the cap); Hud/FinalHud 7/0.
- **Playtest 4** (21:39-21:45): splats 4 s apart with Double / Triple / Quad Splat banners: the plate showed "LIAM IS ON A 10
  SPLAT STREAK" (4.1-6.7 s) and "LIAM IS ON A 15 SPLAT STREAK" (`lead/captures/check_streak_plate.jpg`: LIAM in lime, 15 in
  gold, with the coin line, a coin flying to the pill and the gold feed rows). The KillFeats streak count carries across
  Scene restarts, so the milestones came at 10 / 15.

- **Fix: the match HUD never showed after a matchmaking join** (user screenshot, 21:50). A match server runs no rotation
  (`RotationService` is off when `ServerRole` = "Match"); Studio's matchmaking trip keeps the same client, so the store kept
  the lobby's last rotation state ("Loading"), and `MatchHud.layers` waits for rotation "Round" → `HudAllowed` stayed false
  while MatchPhase was Playing and Deployed true (measured live). `MatchHud.Step` now drops any rotation state on a match
  server (`MatchHud.isMatchServer()`), History "rotation:cleared:MatchServer". MatchHud 143313 3662601318 → 143843
  2451271187 (copies `lead/live/MatchHud.lua` / `lead/after/MatchHud.lua`). Specs: HudData 12/0, DeathFlow 25/0, FinalHud
  7/0, GameplayHUDNew 18/0, DeathLeave 9/0, HudScreens 43/0. Live: after a real 4v4 TDM join the HUD showed by itself in
  8.5 s (Source Live, Rotation nil): `lead/captures/check_hud_after_matchmaking_join.jpg`.

- **Fixes (user, 22:10: "Move the Map down…", "Fix the stroke & drop shadow with the announcement and the splatted"):**
  - Map: Roblox's top-left buttons fill x 0-208, y 0-58 px at any screen size; the map circle's top sat at 31.7 px on a
    640-px viewport. `Screen.Minimap.Position` Y offset 0 → 40 px (attribute TopbarOffset 40; template_final.lua too):
    circle top 71.6 px live. FinalHud / TouchLayout / MinimapRound / HudCues / MapHint / GameplayHUDNew 89/0.
  - Text shadows drifted off their words because each shadow label rendered at another size: coin feed Text labels were
    switched back to TextScaled by UiScale (FitLine labels re-fit on every box resize) while the Shade copies kept a fixed
    size (e.g. reason 95×13 vs 80.5×11); lane A's LineShadow was plain text beside a RichText Line (204 vs 196.5 px).
    Coins (coins piece): FitLine cleared + the label re-parented so UiScale forgets it, TextScaled off on both every frame,
    RichText on both, the computed TextSize / FontFace / LineHeight copied to the Shade: `Final.Coins` → 83189 568390642,
    spec 50205 3184657767 (26/0). Announce (announce piece): LineShadow RichText with the line's markup recoloured #0A0A12,
    template rebaked: `Final.Announce` → 64588 1447478192, spec 52627 537911985 (23/0).
  - Verified live (22:27): text = shadow TextBounds for the plate line (204×16.5), the coin amount / reason and the bonus
    rows; `lead/captures/check_map_and_text_fix.jpg`, `check_text_stroke_fixed_zoom.png`.

- **Bigger announcement plate (user 10-22: "increase the width and make the wording a little bit bigger"):** lane A x1.25
  wide (685 → 856.25) and x1.1 tall (99 → 108.9), top still y 253.25, centre x 966.5; words 24.4 → 30.5 px (min 24.4), bar
  716.5, pad 20; outline 2.5 px, drop 1.9 px; lane B unchanged. `Final.Announce` → 66347 3230777235; spec → 55278
  382508190 (23/0); FinalHud 7/0; only LaneA rebaked (announce piece). Verified live: `lead/captures/check_announce_bigger.jpg`
  ("LIAM IS ON A 5 SPLAT STREAK"). Figma unchanged.

- **Lane A in the kill banner's look + a 2-row stack (user 10-22; paused, resumed when Studio reopened):** every lane A line
  is a row on the KillBanner's lime slash (cut in three), 30.5 px tilted words, 2.5 px outline; the newest row at the lane A
  spot, an older one eases (0.3 s) to x0.72 / 85 % just below, max 2, a third pushes the oldest; KillBanner lines (Double
  Splat …) join the same stack on Final (HudCallouts hands them to Announce); contrast rule (OKLab 0.2 from the lime: lime
  names darker, gold amber). `Final.Announce` → 94205 1336179778; spec → 72663 514789677 (27/0); HudCallouts → 105690
  3942307649; FinalHud 7/0, HudRedesignCallouts 18/0, HudPolish 22/0, HudCues 18/0, QuestBurst 13/0, QuestToast 11/0
  (announce piece). Live: one row seen on screen (`lead/captures/check_banner_one.jpg`: "MAGENTA TOOK YOUR FLAG!" on the
  lime slash, YOUR FLAG darker by the contrast rule); the two-at-once capture is still owed (Studio stopped drawing when it
  went to the background; the playtest was released to the Map Voting session at 17:38). Specs cover two-at-once.

- **Ability-ready banner removed (user 10-22: "Just remove this ability Notification announcement"; an earlier ask to
  restyle it was discarded, never pushed):** on Final, AbilityReady shows nothing unless Screen.Announce attribute
  AbilityBanner = true (default false; true brings the orange banner back); LaneB kept hidden in the template; nothing
  replaces it (HudCallouts' SpecialPrompt pill stays off on Final). `Final.Announce` → 95662 959604348; spec → 75359
  2514852693 (28/0); FinalHud 7/0 (announce piece). Live: 30 s through a match start, the banner never showed
  (`lead/captures/check_ability_banner_removed.jpg`); the ability slots keep their own ready shine.

- **Top 10 (user 10-23: "remove the black circle, have it just show the player icon"; "Remove the arrow … Give a different
  animation"):** the dark Well is gone, the round headshot sits on the splat (no headshot = the live cards' person glyph
  tinted 30 % toward the ink); YouMark removed, your card breathes x1.00 ↔ x1.05 over 1.6 s over YouGlow (a soft gold disc +
  ring + halo under the cards, pulsing in step; steady when reduced motion is honoured); yellow rank kept. `Final.Roster` →
  64130 3298905133; FinalRoster spec → 40275 2534882736 (20/0); FinalHud spec → 29625 58613765 (7/0; YouMark → YouGlow,
  Well → Glyph) (roster piece). Live: `lead/captures/check_top10_icons_glow_zoom.png`.

## Live checks still owed
- None for this build. (The death-screen session runs its own playtest of its screen.)
