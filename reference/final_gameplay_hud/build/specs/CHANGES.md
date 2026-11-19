# FinalGameplayHUD build: specs piece (2026-10-21)

Piece `specs` of the FinalGameplayHUD build (`../CONTRACT.md`). It retargets the specs that read the live match HUD
template so they pass **before** the swap (Trythis live: `UI.GameplayHUDScreen` Design = "Trythis", Version =
"TrythisCardsV1") and **after** it (Final live, Trythis parked as `Drafts.GameplayHUDScreen_TrythisCards`), following
the go-live skill's rule "retarget, don't delete". It also adds `Hud/FinalHud.spec`. No non-spec script was touched.

## What changed

| Spec (ServerStorage.Tests…) | Change |
|---|---|
| `Hud.GameplayHUDNew.spec` | `trythisTemplate()`: the live template while it says Design = "Trythis", else the parked `Drafts.GameplayHUDScreen_TrythisCards` (then the old draft name `GameplayHUDScreen_Trythis`), each checked for Design = "Trythis". Every Trythis case (the 20 roster cards, `Top.TimerPill`, `Leading` / `LeadingR`, the round map, the key hints, `CoinFeed`) then tests the rollback copy. Header note + the "no Trythis template" message. |
| `Hud.HudCues.spec` | "finds every cap on the gameplay screens" also walks `Drafts.GameplayHUDScreen_TrythisCards` and `Drafts.GameplayHUDScreen_Final`; a Design = "Final" template is checked like Trythis (the 4 key-hint caps + the round map's `Minimap.Keycap`). |
| `CrossPlatform.TouchLayout.spec` | New `hudTemplates()`: the live template, plus the Final draft before its swap or the parked Trythis copy after it. The INSPECT case and the EMOTE / BOARD / MELEE / SLIDE case run on each (failures name the template). On a Final template the copy runs on a 10 v 10 round (`roundStore()`), GameplayHUDNew (+ its Final binder) is stepped 3 s on Touch beside GameplayScreen (`stepFinal`), and the Final parts (`Timer`, `PointsL` / `PointsR`, `Top10`, `TagCounter`, `MapPlate`, `Announce`, `CoinFeed`, `Currency`) count as touch draws them: visible ones only, their hidden pieces dropped from the throw-away copy (`addFinalParts`; `HudGeometry.bounds` counts hidden children). The kill feed was already counted and rides to its `TouchPosition` (top right) through GameplayScreen. Trythis / older templates are measured exactly as before. |
| `SuperJump.Map.MapHint.spec` | Its HUD-loadout case runs on every template `hudTemplates()` lists (same rule as TouchLayout); failures name the template. |
| `Hud.MinimapRound.spec` | No change: it mounts detached cards only and never reads the HUD template. The Final template's round map (`MapStyle = "Round"`, `MapScreen.MapClip` CanvasGroup) is checked in `Hud/FinalHud`. |
| `Hud.HudRedesignCallouts.spec` (after the swap, from the lead's full suite) | Its two team call-out cases ("TeamCallout: 'Magenta' stamps in its ink…", "the other call-outs show in Rest alone…") read the live GameplayHUDNew-layout template; on Design = "Final" HudCallouts:TeamCallout shows nothing by design (the announcement plate shows the CTF flag lines, D10 / N9; Hud/FinalAnnounce covers it). New `teamCalloutTemplate()`: hudNewTemplate's template unless it is Final, then the parked `Drafts.GameplayHUDScreen_TrythisCards`; `newCopy(host, source?)` and `itCallout` for those two cases. The countdown / arc / feed cases keep testing the live Final template (they passed there). |
| `Hud.FinalHud.spec` (new) | See below. |

`Hud.GameplayHUDCards.spec` needed no change: its `cardTemplate()` takes the live template whenever `GunSlots` says
`SlotStyle = "Cards"` (Final keeps the card row), else `Drafts.GameplayHUDScreen_TrythisCards`.

### Hud/FinalHud (new)
On detached, script-free copies of the Final template (the draft `Drafts.GameplayHUDScreen_Final` before the swap, the
live one after it; the template cases skip with the reason while neither exists):
1. the template: every CONTRACT part (kept, new, as the binders read them), none of `Top` / `Leading` / `LeadingR`,
   `CoinFeedOld` / `Top10.CardTemplate` / `ModeLabel` hidden, Design "Final" / Version "FinalV1" / Layout
   "GameplayHUDNew" / Redesign true, GooFx and PhoneLayout not off, KillFeed FeedAnchor "BottomLeft" + FeedStyle
   "Strip", the round map, the arc gauge, the label / picture classes, AnchorPoint 0.5 everywhere (KeyBar's LightClip /
   Light excepted, as on Trythis);
2. at 1920 × 1080: the countdown centred (960, 356.5), 140 × 140 (D23); the map top left; the feed bottom left above
   the HP bar; its TouchPosition top right (D29);
3. GameplayHUDNew binds it: Inspect().Design "Final", the Final parts (Timer, 2 Points, TagCounter), every child that
   is in the place (Roster / Announce / Coins) bound with no Inspect error and **built from the template's own parts**
   (no runtime stand-ins: Announce `Built` false, Roster's `Built` parts false, Coins' "Template");
4. Trythis in MapAndKeys mode: 0 cards, 0 badges, 4 hints, a round map; the 4 hint buttons fire Settings / Board /
   Grenade / Lobby; the map flies off when opened and comes home;
5. the Trythis template (live before / parked after) binds no Final parts and keeps its 20 cards;
6. with GameplayScreen bound beside it (as MatchHud does), no binder warning or error (LogService, by prefix) through
   the intro, a score (3 : 1, yours leads), your 5-splat streak (the record's Streak + CombatantEliminated events +
   OnReward coins), the special coming off a lock (the ready banner), overtime (Match.Overtime + OvertimeStartedAt:
   "OVERTIME", "+m:ss"), the big map (Points and the tag counter hide and come back) and Touch (the feed rides to its
   TouchPosition and back); nothing carrying a `…Runtime` attribute is left after Destroy;
7. Final's pure helpers: `mmss` (D21 "01:51"), `overtimeText` (D22 "+0:12"), `clockColor`, `modeShort`, `sides` (D28).

## Checksums (bytes, `(h * 31 + byte) % 2^32`)

| Spec | Before | After |
|---|---|---|
| Hud.GameplayHUDNew.spec | 58106 1616508675 | 58652 1246283268 |
| Hud.HudCues.spec | 34456 2709068288 | 35226 2202436858 |
| CrossPlatform.TouchLayout.spec | 46010 579753081 | 54044 2167746541 (52978 1299590610 → 52992 3316060655 → this: the MapPlate entry dropped, then the drawn-pieces count) |
| SuperJump.Map.MapHint.spec | 16055 1847689703 | 17745 3689093451 |
| Hud.MinimapRound.spec | 23461 3494837206 | unchanged |
| Hud.HudRedesignCallouts.spec | 54807 2452969274 | 56599 3254730662 |
| Hud.FinalHud.spec | — (new) | 29384 2230669158 (26665 1774245070 → 27467 581195305 → 28901 4013890028 → 29290 3919572740 → this: matched to the draft, AbilityName, the anchor message) |

Copies: `before/` (pulled from Studio, checksums verified), `after/` (what Studio holds now), `pull/` (every spec that
reads the HUD template, for the audit), `tools/` (the edit payloads and `apply_edits.py`).

## How it was pushed
- `multi_edit` can't address a script whose name has a dot (`GameplayHUDNew.spec` resolves as a missing child
  `GameplayHUDNew` > `spec` and asks for a className to create one), so the same exact-string edits
  (`tools/edits_*.json`) ran through one guarded execute_luau: the current source had to match the pulled checksum,
  each old string had to occur exactly once, and the result had to match the local `after/` copy's checksum before
  `ScriptEditorService:UpdateSourceAsync`.
- `Hud.FinalHud.spec` (new): a placeholder created with `multi_edit` as `Hud.FinalHud`, its source set from the local
  file (checksum checked), then renamed to `FinalHud.spec`.

## Runs (filtered, Edit mode)
- Baseline before any change: GameplayHUDNew 18/0/0, HudCues 18/0/0, TouchLayout 25/0/0, MinimapRound 17/0/0,
  MapHint 4/0/0, GameplayHUDCards 20/0/0.
- After the retarget (Trythis live, no Final draft): GameplayHUDNew 18/0/0, HudCues 18/0/0, TouchLayout 25/0/0,
  MapHint 4/0/0 (unchanged counts); FinalHud 1 passed, 6 skipped ("no Final template yet").
- Dry run of FinalHud's scenario on a detached Trythis copy marked Design = "Final" (Top / Leading removed): no binder
  warning, nothing left after Destroy; Trythis MapAndKeys 0 cards / 0 badges / 4 hints / round; the children reported
  their runtime stand-ins (Roster Top10 / CardTemplate / Trophy / YouMark, Announce, Coins CoinFeed / Currency /
  FlyingCoins), which case 3 refuses on the real template.

## On the lead's draft (`Drafts.GameplayHUDScreen_Final`, 17:58; Final 34807 / 3380070493)
The part list was matched to the built tree: the Timer has no Gloss (Glow, Panel, Time, RollOld, RollNew, Mode,
ModeIcon); PointsL / R have Drop1-4, each with a Gloss; the M MAP plate is the round map's `Minimap.Pill` + `Keycap`
(no separate MapPlate; TouchLayout's FINAL_PARTS lost its "MapPlate"); GameplayHUDNew hides `ModeLabel` at runtime, so
FinalHud checks it after binding instead of in the template; the top 10 card's parts are found anywhere under
`CardTemplate` (Final.Roster nests Hit in the Well and finds Kills / Rank at any depth).
- First run (22:00): FinalHud 4 passed, 3 failed: (1) the parts other pieces are still baking (Top10, Announce,
  CoinFeed, Currency, FlyingCoins), (2) KillFeed still at the Trythis spot (0.884, 0.213) with no TouchPosition, (3) Roster
  built its own CardTemplate (no Top10 yet). Passed: MapAndKeys (0 cards / 0 badges / 4 hints / round), the Trythis
  template binds no Final parts, the whole scenario with no binder warning and nothing left behind, the pure helpers.
  HudCues 18/0 and MapHint 4/0 with the draft included. TouchLayout 23/2: the Announce layer the announce piece builds at
  runtime is a full-screen holder and counted as one screen-sized zone; fixed in the spec (a holder that draws nothing
  counts as the pieces it draws: `draws` / `addDrawn`).
- FinalHud's kill-feed check now names what it found and, when GameplayScreen.StripFeed has `LeftFrame`, compares the
  template's KillFeed Position / TouchPosition with it.
- Second run (22:07-22:09): Top10 and Announce are baked in and bind from the template. FinalHud 4 passed, 3 failed:
  the coins parts (CoinFeed Unit / Bonus1-4 / Hist1-2, Currency, FlyingCoins) not baked yet, so Coins builds its own
  Currency; KillFeed's centre still (1698, 230) with no TouchPosition (it needs StripFeed.LeftFrame: Position ≈
  (0.1203, 0.8421), TouchPosition ≈ (0.9145, 0.2217); reported to the lead). TouchLayout 25/0 with the draft included.

- Third run (22:51-22:53, the draft complete: the lead's KillFeed at StripFeed.LeftFrame + TouchPosition, CoinFeed and
  Currency from the import, coins' and roster's bakes done): FinalHud 6 passed, 1 failed, the only miss
  `Announce.LaneB.Unit.Name`: the announce piece built it as `AbilityName` (a child called "Name" hides the Name
  property; Final.Announce reads either), so FinalHud now accepts either name (`EITHER`). TouchLayout 25/0, HudCues 18/0,
  MapHint 4/0, GameplayHUDNew 18/0, all with the Final draft included.
- In the Top 3 session's full suite (18:33-18:48 local, 6557 / 4 / 94) FinalHud's part check failed while the draft
  was still being baked; the other failures there (e.g. Hud/DeathFlow) are not this piece's.
- Fourth run (22:55, AbilityName accepted): FinalHud 6 passed, 1 failed: the anchor rule. 10 parts the announce piece
  baked are not at 0.5, 0.5: `Announce.LaneA`, `LaneA.Unit`, `LaneA.Unit.Stretch` (0.4896, 0.55); `Announce.LaneB`,
  `LaneB.Unit`, `LaneB.Unit.Plate` (0.5, 0.5506); `LaneB.Unit.Shadow`, `NameEdge`, `AbilityName`, `Rest` (0, 0.5).
  Reported to the lead (re-bake at 0.5, or list them as exceptions like KeyBar's LightClip / Light). The failure now
  names the parts (29384 2230669158).

- 19:03 (local): FinalHud on the draft, the final Announce bake (Final.Announce 60115 / 3626252653): 6 passed, 1
  failed, the same 10 off-0.5 anchors.
- 19:08: the lead swapped Final live (UI.GameplayHUDScreen Version FinalV1, Trythis parked as
  Drafts.GameplayHUDScreen_TrythisCards) and runs the full suite (DevTools attribute FinalSuite), which covers these
  specs; filtered runs held at the lead's request.
- The lead's full suite on the live Final HUD: 6574 passed / 12 failed / 94 skipped; FinalHud passed in it (7/7: the
  announce piece's anchors were fixed before the swap). This piece's neighbour list passed
  (GameplayHUDCards, ItemRarity, CrosshairRig, UIKit, FinalHud, GameplayHUDNew, HudCues, TouchLayout, MapHint,
  MinimapRound); 2 Hud/HudRedesignCallouts team call-out cases failed on the live Final template (retargeted above,
  pushed 19:37 local; the Studio copy matched the 16:54 pull). Re-run on the live Final HUD: Hud/HudRedesignCallouts
  18 passed, 0 failed, 0 skipped. The others were the feed piece's StripFeed legacy cases (7), the known LobbySpawnShine flake (2)
  and the known TestingMap validation (1).

## Still owed
- Run `Hud/FinalHud` on the lead's draft once it exists (and adjust the CONTRACT path list to the built tree if a name
  differs: see "Open points").
- After the swap, the filters listed in "After the swap".

## Open points for the lead
- CONTRACT names vs the binder: the contract lists `Timer.Clock`, the Final binder reads `Timer.Time` (+ `RollOld`,
  `RollNew`, `Glow`); the binder also reads `PointsL/R.ScoreOld`, `TagCounter.KillsOld` / `StreakOld`, and Coins reads
  `Currency.Well`. FinalHud pins the names the binders read.
- HudKeycaps' only Map cap is `Minimap.Keycap`: if the Final template drops it in favour of `MapPlate.Key`, the M press
  stops showing (and HudCues / FinalHud fail) unless HudKeycaps gains a `MapPlate.Key` cap.

## After the swap (filters to run)
`Hud/FinalHud`, `Hud/GameplayHUDNew`, `Hud/HudCues`, `CrossPlatform/TouchLayout`, `SuperJump/Map/MapHint`,
`Hud/MinimapRound`; neighbours that read the live template without being retargeted: `Hud/GameplayHUDCards` (cards on
the live Final), `Hud/HudRedesignCallouts` (its countdown cases take the live GameplayHUDNew-layout template, so the
moved / reskinned Final countdown), `Data/ItemRarity` (the live WeaponName gradients), `Hud/CrosshairRig` (the live
Crosshair's GaugeStyle), `UIKit` (UiPreload reads `GameplayHUDScreen.Screen.IncomingShot.Indicator`).
