# Stage 5: Trythis' full top bar out (2026-10-29)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. The 4 before/ copies were staged from
`dump/view0151/src` with `tools/stage_before.py` and match the 02:20Z live dump (`dump/live1029/src`) byte for byte, as
do the read-only files I relied on (Final, Cards, GameplayScreen, MatchHud, FinalHud / StripFeed / FinalAnnounce /
HudCues / MapHint / GameplayHUDCards / HudRedesignCallouts / MinimapRound / FinalXPFeed specs).
Edit scripts: `edits/Trythis.py`, `edits/GameplayHUDNew.py`, `edits/GameplayHUDNew_spec.py`, `edits/TouchLayout_spec.py`.
Apply: `python3 -I tools/patch_stage.py stage5` (all four; names select some).

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew.Trythis` | 68414 / 860023408 / 1889 | 32267 / 3206988191 / 876 | -36,147 B: the Trythis top bar (clock pill, score pills, meter + tick, player cards, Leading / LeadingR badges) and what only it used |
| `MatchHud.Screens.GameplayHUDNew` | 55292 / 2992124561 / 1428 | 56404 / 1388029802 / 1440 | +1,112 B: a Design = "Trythis" template's top bar + badges join the bind-time hide list; Inspect stops copying Time / Cards / Leading; comments |
| `Tests.Hud.GameplayHUDNew.spec` | 28926 / 3175282322 / 632 | 34316 / 231787056 / 756 | 10 -> 11 cases: the Trythis pure case retargeted (renamed), + the Design = "Trythis" case |
| `Tests.CrossPlatform.TouchLayout.spec` | 54820 / 3409609922 / 1081 | 54493 / 1584677543 / 1075 | the dead RosterScale undo out; no case changes |

**Not written** (checked, no change needed):
- `Tests.Hud.FinalHud.spec`: the MapAndKeys case reads `Inspect().Trythis` CardCount (0), BadgeCount (0), HintCount (4)
  and MapRound (true). All four stay, with the same values on Final. Its warning-free run steps the same code.
- `Tests.Hud.StripFeed.spec` (stage 6's file; I was allowed only its two "Trythis parts" describes and left them as they
  are). "GameplayScreen hooks for the Trythis parts" tests GameplayScreen:OnRefused and GameplayScreen's round-map /
  Design = "Trythis" KeyBar stand-downs (no GameplayHUDNew bound). "MatchHud hooks for the Trythis parts" tests
  MatchHud.specialEdges, the event rows, the RELOAD shake, the Lobby / SubWeapon actions and the LobbyText / LobbyTone
  pair GameplayHUDNew's Step gets (MatchHud on a copy of the live template: Trythis in its map + hints mode, as before).
  All of that stays. Nothing to rebase.
- `Tests.Hud.FinalAnnounce.spec` (the coordinator: stage 7's): its Design = "Trythis" copy (:1169, `copy(host, false)`)
  feeds only `HudCallouts.new` in "HudCallouts without Design = Final" (:1457). The spec never loads Trythis.lua: it
  requires Final.Announce (which requires Goo, Fade, InkSplat), Final.Goo, HudCallouts, KillFeats, ScreenCloner,
  Transitions, UiFx, InkSplat. Stage 5 can't change its result.
- `Tests.Hud.HudCues.spec`: counts HudKeycaps' caps and finds the 4 hint caps + Minimap.Keycap on the live template
  (unchanged).
- `Tests.SuperJump.Map.MapHint.spec`: reads only `GameplayHUDNew.TouchSlots` and Cards (unchanged).
- `Tests.Hud.HudRedesignCallouts.spec`, `GameplayHUDCards.spec`, `MinimapRound.spec`, `QuestToast.spec`, `FeedModel.spec`,
  `FinalXPFeed.spec`: name Trythis in comments or warning prefixes only.
- GameplayScreen (stage 8), StripFeed.lua (stage 6), HudCallouts (stage 7), MatchHud, Final and its children, Cards: not
  touched. GameplayScreen's Design = "Trythis" KeyBar checks (:4584-4586, :4803-4804) stay (see "For later stages").

## The audit's list, checked item by item (report/OLD_BRANCHES.md §15)
Every line range matched the 68,414-byte file.
1. **Pure helpers (:166-217, :242-251): confirmed.** `SPLAT` + `land` / `dry` (the badges' InkSplat), `share` /
   `leadSide` / `fillSpan` (the meter, the badges), `clockSplit` (the clock's roll), `rosterScale` (the card rows).
   - Users: only stepClock / stepScores / stepCards / stepLead and GameplayHUDNew.spec's pure case. Final mentions
     clockSplit only in a comment (:46); its own clock compares prefixes itself (Final :588-590).
   - `strokeText` (:218-230) sits between them and stays (Final :533-534). So do `sweep`, `spring`, `pop`, `bump`,
     `shake`, `fade`, `outBack` / `outQuart` / `outCubic` / `u01` / `lerp` / `clamp`: stepMap and stepKeys use all of them.
2. **Card / Badge records (:448-510): confirmed.** Hint (:511-539) stays.
3. **bindCard / bindBadge / placeBadge (:625-724): confirmed.**
4. **Top parts in new() (:740-778, :810-878): confirmed**, plus:
   - the Top / TimerPill lookups and the guard (:727-731);
   - `_store = ctx.Store` (:735; only the top bar's steps read it);
   - `_top` / `_timer` (:738-739) and `_feed` (:779): the audit's range was :740-778.

   On Final, `top` was nil. So every one of those lookups ran on nil, `scaleOf(nil)` made nothing, and the badge loop
   found no Leading / LeadingR.
5. **Clock / scores / meter / cards / Leading! steps (:970-1525): confirmed.** sides, clockLabels, stepClock,
   teamScore, fillGradient, stepScores, cardInk, stepCards, stepLead. Step's other parts went with them: the
   `scores` / `inks` / side locals (:1824-1825), the four stages (:1827-1833) and the MapAndKeys skip (:1837-1840).
6. **Reset bits (:1849-1865): confirmed**, plus `self._fillPaint = {}` (:1869, the meter fills' paint keys).
7. **Inspect fields only the top bar set:** Time / ClockColor (stepClock), Scores / Share / ShareTarget (stepScores),
   Cards (stepCards), Leading / LeadInset (stepLead). None was ever set on Final. CardCount / BadgeCount stay, as 0
   (Decision 3).

Beyond the list, used only by the code above:
- **Constants:** `YELLOW` (:56) and `CARD_GREY` (:58). The design px `TOP_W` / `TOP_H`, `ROW_W` / `ROW_H`, `PILL_H`,
  `TIME_H`, `LEAD_H` (:61-66).
- **Exports:** `EnemyHpWindow`, `TrailHold`, `TrailRate`, `LeadInset` (:68-71), `TopAt` (:74), `LeadAt` (:77), and
  `RosterScale` / `RosterRoom` / `RosterRate` with the user's comment (:78-84).
- **Helpers:** `setRot` (:302-306) and `setColor` / `inkParts` / `paint` / `lighten` (:357-384).
- **Fields:** 43 of them (`_store`, `_top` ... `_feed`), from the Fields type and new()'s table.

`CLOCK_RED` stays: stepKeys flashes the G cap red with it (:1766).

## Trythis: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 2-46 | 4361 -> 2816 | Header rewritten: the round map card and the key hints, on Design "Final" or "Trythis". The dated stage-5 paragraph says what went (T1-T9, D1, D3-D7, RosterScale, KillFeed's LeadInset) and what a Trythis template gets. The Minimap / KeyBar part entries are verbatim. API: `new -> Trythis` (never nil); Inspect's CardCount / BadgeCount stay 0. Pure: strokeText, pop, bump, shake, sweep, spring |
| 53-86 | 1767 -> 962 | YELLOW, CARD_GREY, the design px, EnemyHpWindow / TrailHold / TrailRate / LeadInset / TopAt / LeadAt, RosterScale / RosterRoom / RosterRate out (one dated note). RUNTIME, WHITE, LABEL_IDLE, CLOCK_RED, OUTLINE_HEX, Cooldown, FlyScale, MapAt, KeysAt, KEY_TEXT verbatim |
| 90 | 24 -> 237 | a dated note above `export type Context`: Store, Lib's Ui / TimerModel / KillBarModel / Remaining and MapAndKeys are no longer read. The type body is unchanged; GameplayHUDNew still passes them |
| 166-217 | 2353 -> 235 | SPLAT, land, dry, share, leadSide, fillSpan, clockSplit out (one dated note, naming rosterScale too) |
| 242-251 | 471 -> 0 | rosterScale (its comment had split the spring's comment from the spring; they're adjacent again) |
| 302-306 | 128 -> 0 | setRot |
| 357-384 | 690 -> 167 | setColor, inkParts, paint, lighten (dated note) |
| 448-510 | 1217 -> 129 | the Card and Badge types (dated note) |
| 541-617 | 1959 -> 682 | Fields: `_store` and `_top` ... `_feed` out; the 33 map / keys fields verbatim |
| 625-878 | 7591 -> 1193 | bindCard, bindBadge, placeBadge out. new(): no Top / TimerPill lookups and no guard (never nil), no top-bar fields, no top-bar binding (dated note). Its kept table lines (:733-734, :736-737, :780-808) and the map + hints binding (:879-955) are byte-identical |
| 970-1525 | 21783 -> 310 | sides, clockLabels, stepClock, teamScore, fillGradient, stepScores, cardInk, stepCards, stepLead (dated note) |
| 1819-1846 | 1139 -> 705 | Step: `since` once, then the map and keys stages, each pcall'd with the same warn. No clock / scores / cards / leading stages and no `_top` skip (dated note) |
| 1848-1870 | 529 -> 293 | Reset: `_cooling`, `_mapOpen`, `_openAt / _closeAt` stay. The card / pill / badge loops, `_leader`, `_shareSet`, the clock strings, `_sec` and `_fillPaint` go |
| 1872-1879 | 238 -> 374 | Inspect: `CardCount = 0`, `BadgeCount = 0` (were `#self._cards` / `#self._badges`, 0 on Final); HintCount, MapRound unchanged |

Untouched (byte-identical, 33 top-level functions): pop, bump, shake, strokeText, sweep, spring, clamp, lerp, u01,
outCubic, outQuart, outBack, fade, mark, scaleOf, setScale, setVisible, setPos, setBg, child, gui, labels, setText,
mainLabel, fader, fadeTo, since, stepMap, held, stepKeys, `_press`, Refused, Destroy. `SKIP_FADE` is unchanged too.

## GameplayHUDNew: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 42-44 | 140 -> 600 | header: a dated stage-5 paragraph after stage 4's (Trythis keeps only the map and the hints; a Design = "Trythis" template binds it as Final does, its top bar and badges hidden at bind) |
| 612 | 108 -> 127 | the warning for a Trythis template without the Trythis module: "the round map and the key hints stay still" (was "the top bar stays still") |
| 752-754 | 248 -> 405 | the comment above `if trythis then`: + a dated sentence (MapAndKeys no longer read). The `Trythis.new({...})` call (:754-783) is byte-identical |
| 822-830 | 369 -> 835 | the hide list: the HUDNew branch's comment ("Trythis binds the KeyBar", it no longer binds Top). + `elseif not designFinal then` (a Design = "Trythis" template): Top.TimerPill / AllyScore / EnemyScore / Meter / Tick / Ally / Enemy, Leading, LeadingR (Decision 1) |
| 1325 | 118 -> 111 | Step: the `local try` comment |
| 1388-1393 | 147 -> 164 | Inspect: `out.Time`, `out.Cards`, `out.Leading` copies out (Trythis no longer sets them; nil on Final before too); Keys, CardCount, KeyCount stay |

## Specs: what changed (before line numbers)
**Tests.Hud.GameplayHUDNew.spec**

| Lines | What |
|---|---|
| 24 | header: + a dated stage-5 sentence |
| 528-530 | + the case "(2026-10-29) a Design = \"Trythis\" template binds safely: ..." after stage 4's no-Design case |
| 591-631 | the Trythis pure case: share / leadSide / fillSpan / clockSplit / land / dry checks out. strokeText, sweep, pop and bump checks verbatim. + a check that the 7 removed helpers and the 9 removed numbers are nil. Renamed "pure helpers: RichText strokes, the sweep, curves; the top bar's are gone"; the describe's comment + a dated sentence |

**Tests.CrossPlatform.TouchLayout.spec**

| Lines | What |
|---|---|
| 26 | header: + a dated sentence (the roster rows and their RosterScale growth went) |
| 823-830 | `withLiveTouchHud`'s Top loop: the RosterScale undo out. Only Trythis' roster rows had a "RosterScale" UIScale, and nothing makes one now. The loop itself stays (it never runs on the live template, which has no Top), as stage 1 removed the dead Layout "GameplayNew" branch here |

## Decisions
1. **What a Design = "Trythis" template gets: stage 4's pattern (extend the bind-time hide list), not "bind it like
   Final".** Trythis binds its round map and its 4 key hints on it, exactly as on Final. GameplayHUDNew hides the top
   bar's parts and the two badges once at bind. No errors, and nothing is half-drawn.

   | Template | Gets | Hidden at bind |
   |---|---|---|
   | TrythisCards (Design Trythis, cards) | the round map (intro, big-map fly) and the 4 key hints (H1-H6), as on Final; the card row, HP bar, abilities, version; GameplayScreen's and HudCallouts' parts as before | Top.TimerPill / AllyScore / EnemyScore / Meter / Tick / Ally / Enemy, Leading, LeadingR (+ CoinFeed, stage 4) |
   | TrythisPlates (Design Trythis, plates) | as TrythisCards, without a gun row | as TrythisCards + GunSlots (stage 4) |
   | HUDNew (no Design) | unchanged since stage 4 | unchanged since stage 4 |
   | FinalV1 / FinalV2 (Design Final) | unchanged | nothing (it takes neither branch) |

   I simulated the bind on both Trythis .rbxm trees (`scratchpad/stage5/rbxl_props.js`, a property-reading copy of
   `tools/rbxl_dump.js`).
   - Every listed part exists and is authored `Visible = true`.
   - Top's only other child is a UIAspectRatioConstraint, and Top itself is transparent with no image. So after the
     bind nothing in Top shows.
   - After the bind, the Screen children left showing are: Abilities, Crosshair, GunSlots (Cards only), KeyBar,
     KillFeed, Minimap, ModeLabel (GameplayHUDNew hides it every Step), Player, ToastSlot, Top (empty) and Version.
   - Both templates' Minimap and KeyBar carry every part Trythis binds, exactly as FinalV1 does: the Round map's
     Outline / MapScreen / MapClip / Reveal / SweepA / SweepB / Pill / Keycap, and the 4 hint ImageButtons with
     Keycap / Label / Key / Flash (+ the G cap's LightClip). So Trythis binds the same parts as on Final.

   Why not "bind it like Final" (the Final binder too):
   - The Trythis templates have none of Final's parts (Timer, PointsL / PointsR, TagCounter, Top10, Announce, Currency,
     FlyingCoins, XPFeed, a Style "XP" CoinFeed). Final's children would build runtime stand-ins or stay unbound, and
     that combination is untested. The Trythis top bar would still need hiding.
   - MatchHud (:2123 streak banners, :2240 flag banners) and HudCallouts (:1237) key their Final behaviour off the
     template's `Design == "Final"`. A Trythis template with a Final binder would show the announcement plate and the
     old call-out / banner for the same events.

   Why once at bind is enough:
   - GameplayScreen's SetMapOpen toggles `Top` itself (:3338), never its children. Nothing else writes Visible on
     Top.TimerPill / AllyScore / EnemyScore / Meter / Tick / Ally / Enemy, Leading or LeadingR (greps below; HudMotion
     and HudKeycaps don't name them).
   - QuestToast's cover restores each part's own Visible (QuestToast :557-561, :799).
   - The new spec case proves this through a map open / close beside GameplayScreen.

   The branch is `elseif not designFinal`, so Final makes exactly stage 4's lookups. The live template has none of these
   parts anyway: FinalHud.spec's GONE check (Top, Leading, LeadingR), and the 02:20Z dump's tree, where Screen's 29
   children include no Top, Leading, LeadingR, AllyPoints or EnemyPoints (1,076 descendants).
2. **Trythis binds the map and the hints on every template; `Trythis.new` never returns nil; `ctx.MapAndKeys` is no
   longer read.** That was its MapAndKeys behaviour since 10-21, now its only one. GameplayHUDNew still calls it only on
   Design "Trythis" / "Final". A template with no round map and no hints gets a binder that binds nothing.
3. **Inspect.**
   - **Kept on Trythis:** CardCount and BadgeCount, as constants 0 (FinalHud.spec reads them; they were
     `#self._cards` / `#self._badges`, 0 on Final). HintCount, MapRound, Map, Keys and Grenade are unchanged.
   - **Gone:** Time, ClockColor, Scores, Share, ShareTarget, Cards, Leading, LeadInset (never set on Final), and
     GameplayHUDNew's copies of Time / Cards / Leading.
   - **No other reader:** the view, the live dump and the kits / snippets (`strip/playtest/kit.lua`,
     `PT_PolishRunner.lua`, `build/polish/playtest/snippets.lua`) read none of them.
4. **The `Trythis.new({...})` call in GameplayHUDNew is byte-identical.** It still passes Store, Lib.Ui / TimerModel /
   KillBarModel / Remaining and `MapAndKeys = designFinal`, which Trythis no longer reads. Keeping it makes the Final
   path a straight compare. Dropping them is a later tidy (Final's own Lib still needs TimerModel / KillBarModel /
   Remaining).
5. **Kept as they are (not top-bar code):**
   - `SKIP_FADE` still lists the cards' and badges' names. On FinalV1 the only ones under Minimap / KeyBar are `Reveal`
     and the 4 `Keycap.Flash`, so trimming it is probably write-identical, but it decides what the live map's and hints'
     faders collect.
   - `_coolFrom` and `_settingsDown` are set at bind and never read; `_device` is written and never read.
   - `KeysAt`'s comment ("just after the top bar").
6. **Specs.**
   - StripFeed.spec untouched (see "Not written").
   - TouchLayout.spec: only the dead branch.
   - GameplayHUDNew.spec gets the proof case, as stage 4 did.

## Live behaviour verified untouched, and how
**Function by function** (`scratchpad/stage4/funcs.py`, top-level functions by exact text):
- Trythis: 33 identical, 4 changed (new, Step, Reset, Inspect), 24 removed (all listed above), 0 new.
- GameplayHUDNew: 48 identical (stepPlayer, stepSlots, stepAbilities, stepVersion, Reset, Destroy, OnEvent, OnReward,
  Refused, makeCards, button, keyText, ...), 3 changed (new, Step, Inspect).
- Verbatim blocks in GameplayHUDNew's after copy (checked by exact substring):
  - `if trythis then self._try = Trythis.new({...}) end` (before :754-783);
  - Final.new + the card row (:784-818);
  - the CoinFeed / GunSlots hide and the hide loop (:831-843);
  - Step's head and map rule (:1303-1324) and its stage list (:1326-1351).
- Verbatim blocks in Trythis' after copy: the map + hints binding and `return self` (:879-955), the kept table fields in
  order, and Step's map / keys entries and pcall loop.

**The changed functions, traced on the live Final template:** Design "Final", Layout GameplayHUDNew; no Top / Leading /
LeadingR; a Round Minimap; the 4 hint ImageButtons.
- **`Trythis.new`:**
  - Before, it looked up Top (nil), and every top-bar lookup ran on nil (`child()` returns at once). `scaleOf(nil)`
    made nothing. `setVisible` / `setBg` on nil wrote nothing. The pill / meter / tick / card / row loops found
    nothing, and `child(root, "KillFeed")` only read. The guard passed on MapAndKeys. The badge loop's
    `gui(root, "Leading" / "LeadingR")` found nothing.
  - After, none of those lookups run. The map + hints code is the same text, so the same instances are made in the
    same order:
    - the UIScales Minimap.TrythisPose; Outline / MapScreen / Keycap TrythisPop; and per hint TrythisPose plus 2
      TrythisPop;
    - the same Reveal hide and the same 4 Flash `BackgroundTransparency` writes;
    - the same 4 button connections.
- **`Trythis.Step`:**
  - Before: `since(self, "Timer", now)` once, then two plain tables. The loop skipped clock / scores / cards / leading
    (`self._top == nil`) and pcall'd stepMap then stepKeys.
  - After: `since` once, then pcall stepMap, then pcall stepKeys. The same calls, order and arguments, with the same
    warn text on an error.
- **`Trythis.Reset`:** before, three loops over empty tables plus Lua field resets. After, the same three kept resets.
  No instance writes either way.
- **`Trythis.Inspect`:** the same table. `_inspect` held Map / Keys / Grenade only, before and after; CardCount 0,
  BadgeCount 0, HintCount 4, MapRound true.
- **`GameplayHUDNew.new`:** Final takes neither hide branch (`trythis` true, `designFinal` true). The retired list is
  stage 4's (AllyPoints, EnemyPoints; CoinFeed / GunSlots only without the Final / card binder), with the same lookups
  and 0 writes. The changed warn is on the Design = "Trythis" path only.
- **`GameplayHUDNew.Step`:** a comment. **`GameplayHUDNew.Inspect`:** three assignments of nil gone, so the same table.
- **Module load:** Trythis' top level makes no instance writes, before or after.
- **Final** calls only `TrythisLib.strokeText` (Final :533-534), which is byte-identical.

**The specs that run these paths (unchanged):** FinalHud.spec (binding; MapAndKeys reading CardCount / BadgeCount /
HintCount / MapRound; the warning-free intro / score / streak / ready / overtime / map / Touch run), GameplayHUDCards.spec,
FinalXPFeed.spec, TouchLayout.spec (stepFinal), StripFeed.spec (MatchHud on a live copy), and GameplayHUDNew.spec's
Final cases.

**Structural checks pass on all 4 after files:**
- `scratchpad/luacheck.py`: blocks, brackets, indentation;
- `scratchpad/unused.py`: unused locals;
- `scratchpad/coins_stage3/coinscheck.py`: blocks, brackets, free names, unused top-level locals.

Negative controls on the Trythis after copy (`scratchpad/stage5/neg/`), each caught:
- a missing `end` (luacheck + coinscheck);
- `stepClock` called after its removal, and `setRot` called after its removal (free name);
- a stray `YELLOW` local (unused);
- a stray `(` (both).

## Grep results (code only, comments / strings stripped: `scratchpad/stage5/greps.py`, output in `greps_out.txt`)
**after/: 0 hits** in all 4 files for the 88 removed names:
- exports: share, leadSide, fillSpan, clockSplit, land, dry, rosterScale, EnemyHpWindow, TrailHold, TrailRate, LeadInset,
  TopAt, LeadAt, RosterScale, RosterRoom, RosterRate;
- locals: YELLOW, CARD_GREY, TOP_W, TOP_H, ROW_W, ROW_H, PILL_H, TIME_H, LEAD_H, SPLAT, setRot, setColor, inkParts, paint,
  lighten, bindCard, bindBadge, placeBadge, sides, clockLabels, stepClock, teamScore, fillGradient, stepScores, cardInk,
  stepCards, stepLead;
- types: Card, Badge;
- fields: `_store`, `_top`, `_timer`, `_timerHome`, `_timerPose`, `_icon`, `_iconRot`, `_timerFlash`, `_time`, `_rollOld`,
  `_rollNew`, `_timeHome`, `_clockText`, `_clockPrev`, `_clockAt`, `_clockWhole`, `_secAt`, `_sec`, `_clockColor`,
  `_pills`, `_meter`, `_meterHome`, `_fills`, `_fillPaint`, `_shines`, `_shineAt`, `_span`, `_tick`, `_tickHome`,
  `_tickAt`, `_share`, `_shareV`, `_shareSet`, `_cards`, `_slots`, `_rows`, `_rosterK`, `_rosterPitch`, `_rosterCard`,
  `_badges`, `_leader`, `_inset`, `_feed`.

In the other 3 files, exports are checked through a Trythis alias, and locals / fields don't apply (they are private:
GameplayHUDNew has its own `_fillPaint`, ...).

**The whole view** (minus CoreGui and Trythis.lua):
- Trythis is required by GameplayHUDNew (`Trythis`), Final (`TrythisLib`) and GameplayHUDNew.spec (`T`). The live dump
  agrees, and adds only FinalHud.spec's `Inspect().Trythis`.
- The removed exports through any alias: only GameplayHUDNew.spec :596-627, the rewritten case.
- `clockSplit`, `fillSpan`, `leadSide` anywhere: the same spec lines. `rosterScale`, `EnemyHpWindow`, `LeadInset`,
  `TopAt`, `LeadAt`, `RosterScale`, `RosterRoom`, `RosterRate` in code: 0.
  - LeadInset appears only as a string: KillFeed's attribute, which StripFeed reads and StripFeed.spec sets.
  - RosterScale appears only as a string: the UIScale name in TouchLayout.spec.
  - TrailHold / TrailRate elsewhere are GameplayHUDNew's own exports, and FlyScale elsewhere is QuestToast's.
- `KillBarModel.rankText`: Trythis' stepCards was one of its two callers; GameplayScreen :1630 (the V1 top-10 bar) is the
  other.

**Removed Inspect fields:**
- `.Trythis` is read only by FinalHud.spec :466, which reads CardCount, BadgeCount, HintCount and MapRound (:472-475).
- GameplayHUDNew's Time / Cards / Leading: no reader in the view, in the live dump (incl. the lead's newer
  HudScreens.spec, which names no Trythis / GameplayHUDNew symbol), or in the kits / snippets.

**Visible writers of the hidden parts** (`Top.<child>`, Leading, LeadingR) outside Trythis: none in code.
- GameplayScreen's top-bar code reads only the V1 Top.TopBar / Top.Roster / Top.GoalLabel. AdminUiConfig names only
  Top.TopBar / Top.Roster.

## Spec cases
**Tests.Hud.GameplayHUDNew.spec: 10 -> 11**
- **Changed (1, renamed):** "pure helpers: share, lead side, fill spans, clock roll, RichText strokes, the sweep,
  curves" -> "pure helpers: RichText strokes, the sweep, curves; the top bar's are gone". It keeps the strokeText /
  sweep / pop / bump checks and adds a nil check of share, leadSide, fillSpan, clockSplit, land, dry, rosterScale,
  EnemyHpWindow, TrailHold, TrailRate, LeadInset, TopAt, LeadAt, RosterScale, RosterRoom, RosterRate. A failure names
  the export.
- **Added (1):** "(2026-10-29) a Design = \"Trythis\" template binds safely: the round map and the 4 key hints as on
  Final; its top bar and Leading! badges stay hidden".
  - Setup: a copy of the live template with Design = "Trythis". Top.TimerPill / AllyScore / EnemyScore / Meter /
    Tick / Ally / Enemy, Leading and LeadingR are added as visible Frames. Actions record Settings / Board / Grenade /
    Lobby. GameplayScreen and GameplayHUDNew are stepped as MatchHud does, with SetMapOpen.
  - It checks:
    - it binds: Design "Trythis", no Final;
    - Inspect().Trythis: HintCount 4, MapRound true, CardCount 0, BadgeCount 0, no Time;
    - none of the 9 parts on screen, before and after a map open / close; CoinFeed and ModeLabel not on screen;
    - the Minimap and the 4 hint buttons shown, by their own Visible (the KeyBar's is GameplayScreen's);
    - the 4 hint clicks fire "Settings Board Grenade Lobby";
    - the big map: the circle hidden after 40 frames open, back home (X within 0.001) after 60 frames closed;
    - Top shown again by GameplayScreen, its children still hidden;
    - no "[GameplayHUDNew" warning (Trythis' "[GameplayHUDNew.Trythis]" counts); no HudNewRuntime left after Destroy.
  - It fails on the before code: Trythis bound its full top bar on such a copy, so it showed TimerPill, the pills, the
    meter + tick and LeadingR (the scores are 70 : 75), and BadgeCount was 2.
- **Unchanged (9):** every GameplayHUDNew case, including stage 4's two.

**Tests.CrossPlatform.TouchLayout.spec:** no case added, removed or renamed (the same `t.it` calls before and after).

| Filter | Expected change |
|---|---|
| Hud/ | +1 (GameplayHUDNew.spec). From stage 4's drawn 599 / 0 / 3: 600 / 0 / 3, plus whatever the lead's HudScreens / CombatText work changed since |
| CrossPlatform/ | 0 |
| SuperJump/, Quests/, UIKit/, Lobby/, "Settings", Menus/ | 0 |

## Risks
- **Not compiled or run here.** The Studio compile and the seeded Hud/ / CrossPlatform/ runs are the real check.
- **The new case's assumptions** (each already holds in a passing spec):
  - GameplayScreen binds and steps a Design = "Trythis" copy of the live template (StripFeed.spec's round-map case
    does);
  - `Ui.Fx.Activate` fires GameplayHUDNew's hint buttons (FinalHud.spec's MapAndKeys case does);
  - with no Motion, `since` is math.huge, so the map and the hints are past their intros;
  - the fly timings: hidden 0.28 s after an open, home 0.4 s after a close;
  - CoinFeed hidden without a Final binder (stage 4's rule).
- **Rollbacks that now give less** (CHANGES.md §7 / STRIP.md should say so). They still bind without an error and show
  nothing half-drawn:

  | Rollback (template) | What it no longer gets (stage 5) |
  |---|---|
  | `final_gameplay_hud/build/lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/swap.lua` (GameplayHUDScreen_TrythisCards) | the Trythis top bar (clock, score pills, meter, the 1-10 player cards) and the Leading! badges; the strip feed's LeadInset step-down under the right badge |
  | `gameplay_hud_trythis/build/weapons/rollback.lua` (GameplayHUDScreen_TrythisPlates) | the same |

- **Behaviour changed only on Design = "Trythis" templates (none in the place):**
  - Trythis binds the map and the hints there even without a Top.TimerPill (before: nil, nothing bound).
  - Nothing writes KillFeed's `LeadInset` any more.
- **Pre-existing, unchanged:** a Design = "Trythis" template with no Trythis module makes GameplayHUDNew.new return nil
  (no AllyPoints), so nothing of this binder binds. The warning names the map and the hints, which understates it.

## For the coordinator / the polish lead / later stages
1. **Polish lead's OK:** nothing needed for the live HUD (FinalV2 is unchanged write for write). The lead may want to
   know that the TrythisCards / TrythisPlates rollbacks lost their top bar ("Risks").
2. **Suggested live checks for this stage's code** (it is all map + hints now):
   - Inspect().GameplayNew.Trythis: HintCount 4, MapRound true, CardCount 0, BadgeCount 0;
   - the round map's intro, M: the fly out and back;
   - the hints visible; a Settings / Board click;
   - the G cap filling over a grenade's cooldown; L's tone.
3. **Stage 6 (StripFeed):** nothing writes KillFeed's `LeadInset` any more (Trythis' stepLead did, on a Trythis
   template's top-right feed).
   - StripFeed :10, :84 and :2000 still say GameplayHUDNew writes it.
   - The D7 spring and StripFeed.spec's "D7: the rows follow KillFeed's LeadInset ..." (:423) now follow an attribute only
     the spec writes.
4. **Stage 7 (HudCallouts):** FinalAnnounce.spec's Design = "Trythis" copy (:1169 / :1457) is HudCallouts' only.
   Stage 5 doesn't affect it (see "Not written").
5. **Stage 8 (GameplayScreen):** the Design = "Trythis" stand-downs (:4584-4586 no KeyBar pose / Grenade key,
   :4803-4804 stepAimKeyBar) and the Round-map ones (:4627-4628, :4858-4861) stay.
   - Trythis still moves the hints and the round map on Final and on Trythis templates. So the KeyBar check could
     become "always" (or "Final" too), which would end the V1 KeyBar landing on Final (STRIP.md stage 1, "For the
     user" 3).
   - That is a visible change on the live HUD: the lead's OK first.
6. **Stage 9 (KillBarModel bits):** `rankText` / `signature` are now used only by GameplayScreen's V1 top-10 bar (:1630,
   :1666).
7. **Tidy later:**
   - GameplayHUDNew's Trythis.new call can drop Store, Lib.Ui / TimerModel / KillBarModel / Remaining and
     `MapAndKeys`, and Trythis' Context type with them.
   - Trythis' `_coolFrom` / `_settingsDown` (never read) and `_device` (write-only).
   - `SKIP_FADE`'s card / badge names (check the live Minimap / KeyBar first).

## Optional hunks (not applied: comments only)
```diff
--- GameplayHUDNew.Trythis (after) :52
-Trythis.KeysAt = 1.0 -- (H1) just after the top bar
+Trythis.KeysAt = 1.0 -- (H1) 1 s after the match-start cue (it followed the top bar's assembly until 2026-10-29)
--- GameplayHUDNew.Trythis (after) :65
-	Lib: any, -- { Ui, TimerModel, KillBarModel, Remaining, HudKeycaps? }
+	Lib: any, -- { HudKeycaps? } read (Ui, TimerModel, KillBarModel, Remaining: passed, unread since 2026-10-29)
--- GameplayHUDNew.Final :46 (not this stage's file)
--- the clock's RichText outline and digit roll (Trythis.strokeText / clockSplit, pure)
+-- the clock's RichText outline (Trythis.strokeText, pure; the digit roll is Final's own: stepClock)
--- GameplayScreen :95 (stage 8) / StripFeed :10, :84, :2000 (stage 6): "KillFeed's LeadInset (GameplayHUDNew, D7)" /
--- "GameplayHUDNew writes LeadInset": nothing writes it since 2026-10-29
```
